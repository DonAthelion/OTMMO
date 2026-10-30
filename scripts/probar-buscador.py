#!/usr/bin/env python3
"""Arnés de pruebas de «solo las mazmorras descubiertas» del buscador (server/scripts/buscador.lua) sin servidor.

Lua real (lupa) sobre MariaDB de verdad, con las tablas otmmo_recompensas y otmmo_dungeon_partidas tal como las crean
cripta.lua y dungeon_admin.lua. Las fichas de las 11 mazmorras salen de sus propios scripts (nombre, nivel, encuentros,
jefe) y los portales de viaje.lua (V.PORTALES); los jefes heroicos, de heroicas.lua (H.CONFIG). Así la siembra se prueba
con los mismos nombres que escriben las mazmorras.

    pip install lupa pymysql
    python3 scripts/probar-buscador.py [--host ... --usuario ... --clave ...]

Necesita permiso para crear y borrar la base de datos de pruebas `otmmo_pruebas_buscador`.
"""
import argparse
import os
import re
import sys

import lupa
import pymysql
from pymysql.converters import escape_string

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = os.path.join(RAIZ, "server", "scripts")
IDS = ["fortaleza", "gorruk", "cripta", "abadia", "bastion", "fundicion", "santuario", "archivo", "bateria", "palacio", "camara"]
MODULO = {"fortaleza": "Fortaleza", "gorruk": "Gorruk", "cripta": "Cripta", "abadia": "Abadia", "bastion": "Bastion",
          "fundicion": "Fundicion", "santuario": "Santuario", "archivo": "Archivo", "bateria": "Bateria", "palacio": "Palacio",
          "camara": "Camara"}


def leer(ruta):
    return open(ruta, encoding="utf-8").read()


def lua_str(s):
    """Texto UTF-8 de Python → literal de Lua con los bytes tal cual (lupa en latin-1)."""
    return '"' + s.encode("utf-8").decode("latin-1").replace("\\", "\\\\").replace('"', '\\"') + '"'


def fichas():
    viaje = leer(os.path.join(S, "viaje.lua"))
    portales = {m[0]: (int(m[1]), int(m[2]), int(m[3])) for m in re.findall(r'\{ "(\w+)", (\d+), (\d+), (\d+) \}', viaje[viaje.index("V.PORTALES"):])}
    heroica = leer(os.path.join(S, "heroicas", "heroicas.lua"))
    lua = []
    for d in IDS:
        src = leer(os.path.join(S, d, d + ".lua"))
        f = src[src.index("local FICHA = {"):][:3000]
        nombre = re.search(r'local NOMBRE = "([^"]+)"', src)
        nombre = nombre.group(1) if nombre else d.capitalize()
        nivel = re.search(r"nivel = \{ (\d+), (\d+) \}", f).groups()
        enc = re.findall(r'"([^"]+)"', re.search(r"encuentros = \{([^}]*)\}", f).group(1))
        jefe = re.search(r'jefe = \{ "([^"]+)"', f).group(1)
        x, y, z = portales[d]
        lua.append(f"{MODULO[d]} = {{ disponible = function() return true end, FICHA = {{ nombre = {lua_str(nombre)}, nivel = {{ {nivel[0]}, {nivel[1]} }},"
                   f" encuentros = {{ {', '.join(lua_str(e) for e in enc)} }}, jefe = {{ {lua_str(jefe)} }}, portal = Position({x}, {y}, {z}),"
                   f" entrar = function() end }} }}")
        jefes = re.findall(r'\["([^"]+)"\]', re.search(d + r" = \{ vida.*?jefes = \{(.*?)\} \} \},", heroica).group(1))
        lua.append(f"Heroica.CONFIG.{d} = {{ jefes = {{ {', '.join('[' + lua_str(j) + '] = {}' for j in jefes)} }} }}")
    return "\n".join(lua)


MOTOR = r"""
MESSAGE_EVENT_ADVANCE = 1
logger = { info = function() end, warn = function() end, error = function() end }
COLA = {}
function addEvent(f, ms, ...) COLA[#COLA + 1] = { f = f, a = { ... } } end
function pasar() while #COLA > 0 do local e = table.remove(COLA, 1) e.f(table.unpack(e.a)) end end
function systemTime() return 0 end
function Position(x, y, z)
	return { x = x, y = y, z = z, getDistance = function(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end }
end
EVENTOS = {}
local function evento(n)
	local e = {}
	e.register = function() EVENTOS[n] = e end
	e.interval = function() end
	return e
end
CreatureEvent, GlobalEvent = evento, evento

Heroica = { ST = {}, CONFIG = {} }
for i, id in ipairs({ "fortaleza", "gorruk", "cripta", "abadia", "bastion", "fundicion", "santuario", "archivo", "bateria", "palacio", "camara" }) do
	Heroica.ST[id] = 47900 + i
end
function Heroica.ficha(id, base) if not base then return nil end local f = {} for k, v in pairs(base) do f[k] = v end f.nombre = base.nombre .. " (heroica)" f.nivel = { 100, 100 } return f end
function Heroica.restante() return 0 end
function Heroica.saldo() return 7 end

local J = {}
J.__index = J
CONECTADOS = {}
function Player(x) return CONECTADOS[x] end
function Game.getPlayers() local l = {} for _, p in pairs(CONECTADOS) do l[#l + 1] = p end return l end
function nuevo(guid, nombre, nivel, storage)
	local p = setmetatable({ guid = guid, nombre = nombre, nivel = nivel, st = storage or {}, pos = Position(1500, 1400, 7), op = {}, txt = {} }, J)
	CONECTADOS[guid] = p
	EVENTOS.BuscadorLogin.onLogin(p)
	return p
end
function J:getGuid() return self.guid end
function J:getId() return self.guid end
function J:getName() return self.nombre end
function J:getLevel() return self.nivel end
function J:getVocation() return { getBaseId = function() return 4 end } end
function J:getParty() return nil end
function J:getPosition() return self.pos end
function J:registerEvent() end
function J:getStorageValue(k) return self.st[k] or -1 end
function J:setStorageValue(k, v) self.st[k] = v end
function J:sendExtendedOpcode(_, t) self.op[#self.op + 1] = t end
function J:sendTextMessage(_, t) self.txt[#self.txt + 1] = t end
function opcode(p, t) EVENTOS.BuscadorOpcode.onExtendedOpcode(p, 112, t) end
"""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--usuario", default="root")
    ap.add_argument("--clave", default="")
    ap.add_argument("--base", default="otmmo_pruebas_buscador")
    a = ap.parse_args()

    raiz = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, autocommit=True)
    with raiz.cursor() as c:
        c.execute(f"DROP DATABASE IF EXISTS `{a.base}`")
        c.execute(f"CREATE DATABASE `{a.base}` CHARACTER SET utf8mb4")
    db = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, database=a.base, charset="utf8mb4", autocommit=True, use_unicode=False)
    # las mismas tablas que crean cripta.lua y dungeon_admin.lua
    for archivo, tabla in (("cripta/cripta.lua", "otmmo_recompensas"), ("dungeon_admin.lua", "otmmo_dungeon_partidas")):
        src = leer(os.path.join(S, archivo))
        sql = re.search(r"\[\[(CREATE TABLE IF NOT EXISTS `" + tabla + r"`.*?)\]\]", src, re.S).group(1)
        with db.cursor() as c:
            c.execute(sql)

    res, sig = {}, [1]
    def store(sql):
        with db.cursor(pymysql.cursors.DictCursor) as c:
            c.execute(sql.encode("latin-1"))
            filas = c.fetchall()
        if not filas:
            return False
        r = sig[0]
        sig[0] += 1
        res[r] = [[{k: (v.decode("latin-1") if isinstance(v, bytes) else v) for k, v in f.items()} for f in filas], 0]
        return r
    def avanzar(r):
        res[r][1] += 1
        return res[r][1] < len(res[r][0])

    L = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
    g = L.globals()
    g.Game = L.table()
    g.db = L.table_from({"storeQuery": store, "escapeString": lambda s: "'" + escape_string(s) + "'", "query": lambda s: True})
    g.Result = L.table_from({"getString": lambda r, c: str(res[r][0][res[r][1]][c]), "next": avanzar, "free": lambda r: res.pop(r, None)})
    L.execute(MOTOR)
    L.execute(fichas())
    L.execute(leer(os.path.join(S, "buscador.lua")).encode("utf-8").decode("latin-1"))

    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)
    def descubiertas(p):
        return {d for d in IDS if L.eval("Buscador.descubierta")(p, d)}
    def ultimo(p, pre):
        l = [x for x in p.op.values() if x.startswith(pre)]
        return l[-1] if l else None

    with db.cursor() as c:
        filas = [  # (jugador, jefe tal como lo apuntan las mazmorras)
            (1, "Varg el Tuerto"), (1, "Capitán Osario (heroica)"), (1, "Bodega del Raque"), (1, "Sala opcional"),
            (1, "Aurelia (emblemas)"), (3, "El Domador"), (3, "Almacén de lingotes"),
        ]
        for pid, jefe in filas:
            c.execute("INSERT INTO otmmo_recompensas (player_id, instancia, jefe, item, cantidad, fecha) VALUES (%s, 1, %s, 3031, 1, 0)", (pid, jefe))
        for pid, d in ((1, "abadia"), (1, "santuario_heroica")):
            c.execute("INSERT INTO otmmo_dungeon_partidas (partida, dungeon, fecha, duracion, tamano, player_id, personaje) VALUES (1, %s, 0, 0, 4, %s, 'x')", (d, pid))

    print("1. Siembra al entrar: lo que ya hizo cuenta como descubierto")
    ana = L.eval("nuevo")(1, "Ana", 100, L.table_from({47911: 1700000000}))  # bloqueo de heroica de la Cámara
    esperado = {"fortaleza", "cripta", "bastion", "abadia", "santuario", "camara"}
    comprobar("jefe normal, jefe heroico, cofre único, partidas y bloqueo de heroica", descubiertas(ana) == esperado, sorted(descubiertas(ana)))
    comprobar("«Sala opcional» y lo comprado a Aurelia no siembran nada", "archivo" not in descubiertas(ana) and "bateria" not in descubiertas(ana))
    bruno = L.eval("nuevo")(2, "Bruno", 10)
    comprobar("sin historia: nada, y el storage queda en 0 (no se siembra otra vez)", descubiertas(bruno) == set() and bruno.st[47971] == 0)
    carla = L.eval("nuevo")(3, "Carla", 20)
    comprobar("«El Domador» (Fortaleza) y el almacén de Gorruk", descubiertas(carla) == {"fortaleza", "gorruk"}, sorted(descubiertas(carla)))

    print("2. El buscador solo manda las descubiertas")
    L.eval("opcode")(ana, "P")
    e = ultimo(ana, "E|")
    cab, acts = e.split("|")[1].split("^"), e.split("|")[2]
    ids = [x.split("^")[0] for x in acts.split("~") if x]
    comprobar("6 normales y sus 6 heroicas", sorted(ids) == sorted(list(esperado) + [d + "_heroica" for d in esperado]), ids)
    comprobar("cuántas faltan: 5 (sin nombres)", cab[5] == "5" and "Archivo" not in e and "archivo" not in acts, cab)
    L.eval("opcode")(bruno, "P")
    comprobar("sin ninguna: lista vacía y 11 por descubrir", ultimo(bruno, "E|").split("|")[2] == "" and ultimo(bruno, "E|").split("|")[1].split("^")[5] == "11")

    print("3. Descubrir al llegar al portal")
    L.execute("CONECTADOS[2].pos = Position(906 + 4, 360 - 3, 6)")  # a 4 casillas del portal del Palacio
    L.eval("EVENTOS.BuscadorDescubrir.onThink")(2000)
    comprobar("Bruno descubre el Palacio", "palacio" in descubiertas(bruno))
    d = ultimo(bruno, "D|")
    comprobar("cartel «D|nombre^región^id»", d is not None and d.endswith("^Ruinas de Ardamar^palacio"), d)
    L.eval("pasar")()
    comprobar("y el aviso del centro", any("Has descubierto" in t for t in bruno.txt.values()))
    comprobar("el buscador se actualiza solo", "palacio^" in ultimo(bruno, "E|"))
    antes = len(bruno.op)
    L.eval("EVENTOS.BuscadorDescubrir.onThink")(2000)
    comprobar("no se repite el cartel", len([x for x in list(bruno.op.values())[antes:] if x.startswith("D|")]) == 0)
    L.execute("CONECTADOS[2].pos = Position(2230, 472, 7)")  # encima del portal de la Cámara, pero un piso más abajo
    L.eval("EVENTOS.BuscadorDescubrir.onThink")(2000)
    comprobar("en otro piso no cuenta", "camara" not in descubiertas(bruno))
    L.execute("CONECTADOS[2].pos = Position(2230 + 6, 472, 6)")
    L.eval("EVENTOS.BuscadorDescubrir.onThink")(2000)
    comprobar("a 6 casillas, tampoco", "camara" not in descubiertas(bruno))

    print("4. No se puede apuntar a una sin descubrir")
    L.eval("opcode")(bruno, "B|P|archivo")
    comprobar("«Sin descubrir»", ultimo(bruno, "M|") == "M|Sin descubrir", ultimo(bruno, "M|"))
    L.eval("opcode")(bruno, "B|P|palacio")
    comprobar("la descubierta sí pasa ese filtro (le falta nivel)", ultimo(bruno, "M|") == "M|Necesitas nivel %s" % re.search(r"nivel = \{ (\d+)", leer(os.path.join(S, "palacio", "palacio.lua"))[leer(os.path.join(S, "palacio", "palacio.lua")).index("local FICHA = {"):]).group(1), ultimo(bruno, "M|"))

    with raiz.cursor() as c:
        c.execute(f"DROP DATABASE `{a.base}`")
    print()
    if fallos:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
