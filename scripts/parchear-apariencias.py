#!/usr/bin/env python3
"""Da «upgradeclassification 1» a las piezas de equipo que no la tienen en appearances.dat (servidor Y cliente).

Por qué: la calidad de un objeto (poco común, rara, épica…) viaja al cliente como «tier» y el cliente dibuja el marco
de color con él (server/scripts/equipo/equipo.lua, client/otclient/modules/gamelib/items.lua). Canary solo envía el
tier de los objetos con classification > 0, y el cliente solo lo lee si SU appearances también la tiene: los dos
archivos tienen que salir iguales o el protocolo se desincroniza. En Tibia no tienen classification los escudos, los
libros, los anillos, los amuletos y algunas piezas sueltas.

  python3 -I scripts/parchear-apariencias.py            # parchea los dos archivos (guarda el original en tools/map-editor/data/respaldos/apariencias la primera vez)
  python3 -I scripts/parchear-apariencias.py --comprobar

Edición quirúrgica del protobuf: solo se reescriben los objetos que cambian (se añade el campo 48 a sus «flags»); el
resto del archivo queda byte a byte. Volver a correrlo no cambia nada. Hay que correrlo otra vez si se copian assets
nuevos (después: recompilar el cliente web y reiniciar el servidor).
"""
import os
import re
import shutil
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SERVIDOR = RAIZ / "server/canary/data/items/appearances.dat"
CLIENTE = next((Path(os.environ.get("OTCLIENT") or RAIZ / "client/otclient") / "data/things/1525").glob("appearances-*.dat"))  # OTCLIENT=<worktree>
SEMILLA = RAIZ / "server/scripts/equipo/semilla.lua"
RESPALDO = RAIZ / "tools/map-editor/data/respaldos/apariencias"
CAMPO_FLAGS, CAMPO_CLASIF, CAMPO_APILABLE = 3, 48, 6
NUEVO = bytes([0x82, 0x03, 0x02, 0x08, 0x01])  # campo 48 (bytes, 2) = { upgrade_classification (1) = 1 }


def varint(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7F) << s
        s += 7
        if c < 0x80:
            return r, i


def a_varint(n):
    o = bytearray()
    while True:
        c = n & 0x7F
        n >>= 7
        o.append(c | (0x80 if n else 0))
        if not n:
            return bytes(o)


def campos(b):
    """(número, tipo, inicio del campo, inicio del valor, fin) de cada campo del mensaje b."""
    i = 0
    while i < len(b):
        ini = i
        k, i = varint(b, i)
        n, w = k >> 3, k & 7
        if w == 0:
            _, j = varint(b, i)
            yield n, w, ini, i, j
            i = j
        elif w == 2:
            ln, j = varint(b, i)
            yield n, w, ini, j, j + ln
            i = j + ln
        elif w == 5:
            yield n, w, ini, i, i + 4
            i += 4
        elif w == 1:
            yield n, w, ini, i, i + 8
            i += 8
        else:
            raise ValueError(f"tipo de campo {w} en {ini}")


def objetivo_ids():
    return {int(m.group(1)) for m in re.finditer(r"^\t\{ (\d+), ", SEMILLA.read_text(encoding="utf-8"), re.M)}


def parchear(datos: bytes, ids: set[int]):
    out, cambiados = bytearray(), []
    for n, w, ini, vi, fin in campos(datos):
        if n != 1 or w != 2:  # outfit, effect, missile…: tal cual
            out += datos[ini:fin]
            continue
        obj = datos[vi:fin]
        oid, flags = None, None
        for m, mw, mini, mvi, mfin in campos(obj):
            if m == 1 and mw == 0:
                oid = varint(obj, mvi)[0]
            elif m == CAMPO_FLAGS and mw == 2:
                flags = (mini, mvi, mfin)
        nuevo = None
        if oid in ids:
            fl = obj[flags[1]:flags[2]] if flags else b""
            nums = {f[0] for f in campos(fl)}
            apilable = any(f[0] == CAMPO_APILABLE and fl[f[3]] == 1 for f in campos(fl))
            if CAMPO_CLASIF not in nums and not apilable:
                fl2 = fl + NUEVO
                campo = a_varint((CAMPO_FLAGS << 3) | 2) + a_varint(len(fl2)) + fl2
                nuevo = (obj[:flags[0]] + campo + obj[flags[2]:]) if flags else obj + campo
                cambiados.append(oid)
        if nuevo is None:
            out += datos[ini:fin]
        else:
            out += a_varint((1 << 3) | 2) + a_varint(len(nuevo)) + nuevo
    return bytes(out), cambiados


def main():
    ids = objetivo_ids()
    orig = SERVIDOR.read_bytes()
    if CLIENTE.read_bytes() != orig:
        sys.exit(f"{SERVIDOR} y {CLIENTE} no son iguales: copia primero los assets en los dos sitios")
    nuevo, cambiados = parchear(orig, ids)
    print(f"{len(ids)} piezas de equipo; {len(cambiados)} sin classification -> 1")
    if "--comprobar" in sys.argv or not cambiados:
        return
    RESPALDO.mkdir(parents=True, exist_ok=True)   # fuera de data/: el cliente web empaqueta todo data/
    copia = RESPALDO / "appearances.dat.orig"
    if not copia.exists():
        shutil.copy2(SERVIDOR, copia)
    for f in (SERVIDOR, CLIENTE):
        f.write_bytes(nuevo)
    print(f"escritos {SERVIDOR} y {CLIENTE} ({len(orig)} -> {len(nuevo)} bytes); original en {copia}")


if __name__ == "__main__":
    main()
