#!/usr/bin/env python3
"""Arnés del INTERRUPTOR de las raids (server/scripts/raid/, Raid.ACTIVA) sin servidor.

Carga raid.lua, farero.lua, farero_monstruos.lua y farero_plano.lua (Lua real, lupa) sobre un motor de mentira que apunta
todo lo que el script hace en el mundo: consultas a la base de datos, objetos creados en el mapa, instancias definidas,
raids registradas, fuentes de equipo y action ids de los MoveEvent. Lo carga dos veces, en el orden de Canary (por
nombre, farero antes que raid):
  - tal cual (Raid.ACTIVA = false): al arrancar no debe tocar nada del mundo real;
  - encendida (la línea cambiada en SU copia, como el Canary aislado de pruebas): debe registrar la raid entera.
Además comprueba que los action ids de la raid no los usa ningún otro script.

    pip install lupa
    python3 scripts/probar-raid.py
"""
import glob
import os
import re
import sys

import lupa

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = os.path.join(RAIZ, "server", "scripts")
ARCHIVOS = ["raid/farero.lua", "raid/farero_monstruos.lua", "raid/farero_plano.lua", "raid/raid.lua"]  # orden de nombre

MOTOR = r"""
EFECTOS = {}
local function apunta(...) EFECTOS[#EFECTOS + 1] = table.concat({ ... }, " ") end
logger = { info = function() end, warn = function() end, error = function(f) apunta("error", f) end }
db = { query = function(q) apunta("db", q:sub(1, 60)) return true end, storeQuery = function(q) apunta("db", q:sub(1, 60)) return false end,
	escapeString = function(s) return "'" .. s .. "'" end }
Result = { getString = function() return "" end, next = function() return false end, free = function() end }
function Position(x, y, z) return { x = x, y = y, z = z, toString = function() return x .. "," .. y .. "," .. z end } end
function Tile() return { getGround = function() return true end, hasFlag = function() return false end, getItemById = function() return nil end } end
Game = { createItem = function(id) apunta("item", id) return { setActionId = function(_, a) apunta("aid", a) end } end,
	createMonsterType = function(n) return { register = function() end, name = n } end }
Dungeon = { definir = function(clave) apunta("instancia", clave) end }
DungeonAdmin = { registrar = function(clave) apunta("admin", clave) end }
REGISTROS = { aids = {}, eventos = {} }
local function evento(tipo)
	return function(nombre)
		local e = { nombre = nombre or tipo }
		e.register = function() table.insert(REGISTROS.eventos, tipo .. ":" .. tostring(nombre)) GLOBALES_EV[e.nombre] = e end
		e.type = function() end
		e.aid = function(_, a) table.insert(REGISTROS.aids, a) end
		e.interval = function() end
		e.separator = function() end
		e.groupType = function() end
		return e
	end
end
GLOBALES_EV = {}
EventCallback, CreatureEvent, GlobalEvent, TalkAction = evento("callback"), evento("creature"), evento("global"), evento("talk")
MoveEvent = function() return evento("move")("move" .. (#REGISTROS.eventos + 1)) end
Action = function() return evento("action")("action" .. (#REGISTROS.eventos + 1)) end
EquipoFuentes = {}
Cine = { limpio = function(s) return s end }
CONST_ME_NONE, TILESTATE_BLOCKSOLID, COMBAT_HEALING, MESSAGE_EVENT_ADVANCE = 0, 1, 2, 3
setmetatable(_G, { __index = function(_, k)
	if type(k) == "string" and k:match("^[A-Z_][A-Z0-9_]+$") then return 0 end -- constantes del motor que no importan aquí
end })
"""


def cargar(encendida):
    L = lupa.LuaRuntime(encoding="utf-8")
    L.execute(MOTOR)
    for a in ARCHIVOS:
        src = open(os.path.join(S, a), encoding="utf-8").read()
        if encendida and a == "raid/raid.lua":
            assert "R.ACTIVA = false" in src
            src = src.replace("R.ACTIVA = false", "R.ACTIVA = true", 1)
        L.execute(src)
    g = L.globals()
    for nombre in ("RaidArranque", "FareroArranque"):
        g.GLOBALES_EV[nombre].onStartup()
    return L, g


def main():
    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)

    print("1. Apagada (Raid.ACTIVA = false, como está en el repositorio)")
    L, g = cargar(False)
    efectos = list(g.EFECTOS.values())
    comprobar("al arrancar no toca la base de datos ni el mapa", efectos == [], efectos[:5])
    comprobar("no define la instancia ni registra la raid", not any(e.startswith(("instancia", "admin")) for e in efectos) and len(list(g.Raid.tipos.items())) == 0)
    fuentes = [f for f in g.EquipoFuentes.values() if "Farero" in f[1]]
    activas = [f for f in fuentes if (f.si is None or f.si())]
    comprobar("las 19 piezas del Farero no salen como fuente de equipo", len(fuentes) == 19 and activas == [], f"{len(fuentes)} fuentes, {len(activas)} activas")
    L.execute("OPCODES = {}")
    jugador = L.eval("{ sendExtendedOpcode = function(_, op, t) table.insert(OPCODES, t) end, getGuid = function() return 1 end }")
    g.GLOBALES_EV.RaidOpcode.onExtendedOpcode(jugador, 127, "P|raid_farero")
    comprobar("el opcode 127 no contesta", len(list(g.OPCODES.values())) == 0)
    r = g.GLOBALES_EV["!raid"].onSay(jugador, "!raid", "")
    comprobar("«!raid» pasa como texto normal", r is True)

    print("2. Encendida (solo en la copia del arnés)")
    L, g = cargar(True)
    efectos = list(g.EFECTOS.values())
    comprobar("crea sus tablas", any(e.startswith("db CREATE TABLE IF NOT EXISTS `otmmo_raid_id`") for e in efectos), efectos[:3])
    comprobar("pone el portal con su action id", "item 1949" in efectos and "aid 45470" in efectos, efectos)
    comprobar("define la instancia y la registra", "instancia raid_farero" in efectos and "admin raid_farero" in efectos)
    comprobar("y el Farero queda en Raid.tipos", g.Raid.tipos.raid_farero is not None)
    fuentes = [f for f in g.EquipoFuentes.values() if "Farero" in f[1]]
    comprobar("las piezas sí salen como fuente", all(f.si is None or f.si() for f in fuentes))

    print("3. Los action ids de la raid no son de nadie más")
    aids = sorted(set(int(a) for a in g.REGISTROS.aids.values()))
    otros = {}
    for f in glob.glob(os.path.join(S, "**", "*.lua"), recursive=True):
        if "/raid/" in f:
            continue
        txt = open(f, encoding="utf-8", errors="replace").read()
        for a in aids:
            if re.search(rf"\b{a}\b", txt):
                otros.setdefault(a, []).append(os.path.relpath(f, S))
    comprobar(f"action ids de la raid {aids} libres", not otros, otros)

    print()
    if fallos:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
