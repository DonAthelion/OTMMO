#!/usr/bin/env python3
"""Cliente de prueba mínimo del protocolo de juego de Canary 15.25 (perfil «Current»), para el Canary AISLADO de
tools/map-editor/probar-juego.sh. No dibuja nada ni descifra lo que manda el servidor: lo que pasa en el juego lo
registra la sonda (tools/map-editor/sonda/prueba_juego.lua) en el log del servidor con «[QA]».

  python3 -I cliente_prueba.py ESCENARIO.json HOST PUERTO MODULO_RSA_HEX

Escenario: {"jugadores": [{"nombre": "Qa Uno", "sesion": "token"}], "pasos": [[quien, accion, ...], ...]}
  ["Qa Uno", "decir", "texto"]                        habla (TALKTYPE_SAY): «hola» a un NPC, «!qa …»
  ["Qa Uno", "npc", "texto"]                          habla en el canal del NPC (TALKTYPE_PRIVATE_PN), como el
                                                      cliente tras el saludo: las palabras clave («vigilia», «hogar»)
  ["Qa Uno", "op", 111, "A|faro1"]                    opcode extendido (misiones 111, botín 122)
  ["Qa Uno", "usar", x, y, z, item_id]                usa el objeto de esa casilla (nodos de «recoger», portales)
  ["*", "esperar", segundos]                          pausa
  ["Qa Uno", "andar", "n"]                            un paso (n, e, s, o), como las flechas del cliente
  ["Qa Uno", "salir"] / ["Qa Uno", "entrar"]          cierra / vuelve a abrir su conexión
Formato de cada paquete (protocolo actual): [u16 bloques de 8][u32 secuencia][XTEA(u8 relleno, datos, relleno)].
"""
import json
import socket
import struct
import sys
import threading
import time
import zlib  # noqa: F401  (el servidor comprime; aquí solo se descarta lo recibido)

VERSION = 1525
OS = 5  # CLIENTOS_NEW_WINDOWS: suma de secuencia (como el cliente web)


def xtea_cifrar(datos: bytes, k):
    out = bytearray()
    for i in range(0, len(datos), 8):
        v0, v1 = struct.unpack_from("<2I", datos, i)
        s = 0
        for _ in range(32):
            v0 = (v0 + ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (s + k[s & 3]))) & 0xFFFFFFFF
            s = (s + 0x9E3779B9) & 0xFFFFFFFF
            v1 = (v1 + ((((v0 << 4) ^ (v0 >> 5)) + v0) ^ (s + k[(s >> 11) & 3]))) & 0xFFFFFFFF
        out += struct.pack("<2I", v0, v1)
    return bytes(out)


def cadena(t: str) -> bytes:
    b = t.encode("cp1252", "replace")
    return struct.pack("<H", len(b)) + b


def adler(b: bytes) -> int:
    return zlib.adler32(b) & 0xFFFFFFFF


class Cliente:
    def __init__(self, nombre, sesion, host, puerto, n):
        self.nombre, self.sesion, self.host, self.puerto, self.n = nombre, sesion, host, puerto, n
        self.s = None
        self.seq = 0
        self.vivo = False

    def leer_exacto(self, n):
        b = b""
        while len(b) < n:
            c = self.s.recv(n - len(b))
            if not c:
                raise ConnectionError("el servidor cerró la conexión")
            b += c
        return b

    def entrar(self):
        self.s = socket.create_connection((self.host, self.puerto), 10)
        cab = self.leer_exacto(2)
        bloques = struct.unpack("<H", cab)[0]
        cuerpo = self.leer_exacto(bloques * 8 + 4)
        i = cuerpo.index(b"\x1f")
        ts, rnd = struct.unpack_from("<IB", cuerpo, i + 1)
        self.k = [0x11111111, 0x22222222, 0x33333333, 0x44444444]
        rsa = b"\x00" + struct.pack("<4I", *self.k) + b"\x00" + cadena(self.sesion) + cadena(self.nombre) + struct.pack("<IB", ts, rnd)
        rsa = rsa + b"\x00" * (128 - len(rsa))
        c = pow(int.from_bytes(rsa, "big"), 65537, self.n).to_bytes(128, "big")
        datos = struct.pack("<HHI", OS, VERSION, VERSION) + cadena("15.25") + cadena("") + b"\x00" + c
        interior = b"\x0a" + datos
        relleno = (-(len(interior) + 1)) % 8
        interior = bytes([relleno]) + interior + b"\x00" * relleno
        cuerpo = struct.pack("<I", adler(interior)) + interior
        self.s.sendall(struct.pack("<H", len(interior) // 8) + cuerpo)
        self.seq = 0
        self.vivo = True
        self.s.settimeout(None)
        threading.Thread(target=self.vaciar, daemon=True).start()
        threading.Thread(target=self.latido, daemon=True).start()

    def vaciar(self):
        try:
            while self.vivo:
                if not self.s.recv(65536):
                    break
        except OSError:
            pass
        if self.vivo:
            print(f"[cliente] {self.nombre}: conexión cerrada por el servidor", flush=True)
        self.vivo = False

    def latido(self):
        while self.vivo:
            time.sleep(5)
            if self.vivo:
                self.enviar(b"\x1e")

    def enviar(self, datos: bytes):
        relleno = (-(len(datos) + 1)) % 8
        interior = bytes([relleno]) + datos + b"\x00" * relleno
        self.seq += 1
        cuerpo = struct.pack("<I", self.seq) + xtea_cifrar(interior, self.k)
        try:
            self.s.sendall(struct.pack("<H", len(interior) // 8) + cuerpo)
        except OSError as e:
            print(f"[cliente] {self.nombre}: no se pudo enviar ({e})", flush=True)
            self.vivo = False

    def decir(self, texto):
        self.enviar(b"\x96\x01" + cadena(texto))

    def npc(self, texto):
        self.enviar(b"\x96\x0c" + cadena(texto))  # TALKTYPE_PRIVATE_PN = 12

    def op(self, opcode, texto):
        self.enviar(b"\x32" + bytes([opcode]) + cadena(texto))

    def andar(self, d):
        self.enviar(bytes([{"n": 0x65, "e": 0x66, "s": 0x67, "o": 0x68}[d]]))

    def usar(self, x, y, z, item):
        # El servidor busca el objeto por su posición en la pila (suelo, bordes, criaturas, objetos) y este cliente no
        # dibuja el mapa: se prueba de la 1 a la 4; las que caen en un borde no hacen nada.
        for sp in range(1, 5):
            self.enviar(b"\x82" + struct.pack("<HHBHBB", x, y, z, item, sp, 0))
            time.sleep(0.15)

    def mover(self, x, y, z, item, tx, ty, tz):
        # Arrastrar un objeto del suelo a otra casilla (0x78). Como en usar(), se prueba la posición en la pila 1-4.
        for sp in range(1, 5):
            self.enviar(b"\x78" + struct.pack("<HHBHBHHBB", x, y, z, item, sp, tx, ty, tz, 1))
            time.sleep(0.15)

    def salir(self):
        self.enviar(b"\x14")  # logout
        time.sleep(1)
        self.vivo = False
        try:
            self.s.close()
        except OSError:
            pass


def main():
    esc = json.load(open(sys.argv[1], encoding="utf-8"))
    host, puerto, n = sys.argv[2], int(sys.argv[3]), int(sys.argv[4], 16)
    clientes = {j["nombre"]: Cliente(j["nombre"], j["sesion"], host, puerto, n) for j in esc["jugadores"]}
    for c in clientes.values():
        c.entrar()
        print(f"[cliente] {c.nombre}: dentro", flush=True)
        time.sleep(1.5)
    time.sleep(2)
    for paso in esc["pasos"]:
        quien, accion, *resto = paso
        if accion == "esperar":
            time.sleep(float(resto[0]))
            continue
        c = clientes[quien]
        print(f"[cliente] {quien}: {accion} {resto}", flush=True)
        if accion == "decir":
            c.decir(resto[0])
        elif accion == "npc":
            c.npc(resto[0])
        elif accion == "op":
            c.op(int(resto[0]), resto[1])
        elif accion == "usar":
            c.usar(*[int(v) for v in resto])
        elif accion == "mover":
            c.mover(*[int(v) for v in resto[:7]])
        elif accion == "andar":
            c.andar(resto[0])
        elif accion == "salir":
            c.salir()
        elif accion == "entrar":
            c.entrar()
        time.sleep(0.05 if accion == "op" and int(resto[0]) == 122 else float(esc.get("pausa", 0.6)))
    time.sleep(float(esc.get("final", 3)))
    for c in clientes.values():
        if c.vivo:
            c.salir()


if __name__ == "__main__":
    main()
