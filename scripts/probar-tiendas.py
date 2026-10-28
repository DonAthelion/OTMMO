#!/usr/bin/env python3
"""Arnés de pruebas de las tiendas de mercader (server/scripts/tiendas/tiendas.lua) sin servidor: Lua real (lupa) sobre
MariaDB de verdad, con correo/correo.lua real (las tiendas entregan por carta de la Liga).

Simula del motor lo que importa para la seguridad: el guardado del jugador escribe mochila, banco y storages en una
sola transacción (si falla no escribe nada, pero el storage queda por escrito, como en Canary) y una «caída» tira la
memoria y arranca otra vez desde la base de datos. Cada caso comprueba que no se crea ni se pierde nada: objetos y oro
en mochilas guardadas + en tiendas abiertas + en cartas + la comisión de la Liga.

    pip install lupa pymysql
    python3 scripts/probar-tiendas.py [--host ... --usuario ... --clave ...]

Necesita permiso para crear y borrar la base de datos de pruebas `otmmo_pruebas_tiendas`.
"""
import argparse
import os
import sys

import lupa
import pymysql
from pymysql.converters import escape_string

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = os.path.join(RAIZ, "server", "scripts")

MOTOR = r"""
RETURNVALUE_NOERROR, RETURNVALUE_NOTENOUGHROOM = 0, 1
MESSAGE_EVENT_ADVANCE, CONST_ME_MAGIC_BLUE, CONST_ME_MAGIC_GREEN, CONST_SLOT_BACKPACK = 1, 1, 1, 3
ITEM_ATTRIBUTE_NAME, ITEM_ATTRIBUTE_ARTICLE, ITEM_ATTRIBUTE_PLURALNAME, ITEM_ATTRIBUTE_DESCRIPTION = 1, 2, 3, 4
ITEM_ATTRIBUTE_TEXT, ITEM_ATTRIBUTE_WRITER, ITEM_ATTRIBUTE_DATE, ITEM_ATTRIBUTE_ATTACK = 5, 6, 7, 8
ITEM_ATTRIBUTE_DEFENSE, ITEM_ATTRIBUTE_EXTRADEFENSE, ITEM_ATTRIBUTE_ARMOR, ITEM_ATTRIBUTE_HITCHANCE = 9, 10, 11, 12
ITEM_ATTRIBUTE_SHOOTRANGE, ITEM_ATTRIBUTE_ACTIONID, ITEM_ATTRIBUTE_DURATION = 13, 14, 15
ITEM_ATTRIBUTE_UNIQUEID, ITEM_ATTRIBUTE_DECAYSTATE = 16, 17
TILESTATE_BLOCKSOLID, TILESTATE_FLOORCHANGE, TILESTATE_TELEPORT = 1, 2, 4

RELOJ = 1700000000
os.time = function() return RELOJ end
logger = { info = function() end, warn = function() end, error = function(f, a) ERRORES[#ERRORES + 1] = tostring(f) .. tostring(a) end }
ERRORES = {}
COLA = {}
function addEvent(f, ms, ...) COLA[#COLA + 1] = { f = f, a = { ... } } end
function pasar() while #COLA > 0 do local e = table.remove(COLA, 1) e.f(unpack(e.a)) end end
unpack = unpack or table.unpack

local function pos(x, y, z)
	return { x = x, y = y, z = z, sendMagicEffect = function() end, toString = function(p) return p.x .. "," .. p.y .. "," .. p.z end }
end
Position = pos
function Tile(p) return { getGround = function() return true end, hasFlag = function() return false end, getHouse = function() return nil end,
	getTopCreature = function() return nil end, getItemCount = function() return 0 end } end

local APILABLES = { [3031] = true, [5880] = true, [3110] = true }
local NOMBRES = { [3031] = "gold coin", [5880] = "iron ore", [3110] = "iron bar", [3264] = "sword", [6498] = "puesto de mercader" }
function ItemType(id)
	return { isStackable = function() return APILABLES[id] == true end, isPickupable = function() return true end,
		isMovable = function() return true end, getName = function() return NOMBRES[id] or ("cosa " .. id) end, getId = function() return id end }
end

local Objeto = {}
Objeto.__index = Objeto
function nuevoObjeto(id, n, attrs)
	return setmetatable({ id = id, n = n or 1, attrs = attrs or {}, custom = {} }, Objeto)
end
function Objeto:getId() return self.id end
function Objeto:getCount() return self.n end
function Objeto:getSubType() return APILABLES[self.id] and self.n or 1 end
function Objeto:getName() return NOMBRES[self.id] or "cosa" end
function Objeto:isContainer() return false end
function Objeto:canBeMoved() return true end
function Objeto:hasOwner() return false end
function Objeto:hasAttribute(a) return self.attrs[a] ~= nil end
function Objeto:getAttribute(a) return self.attrs[a] end
function Objeto:setAttribute(a, v) self.attrs[a] = v end
function Objeto:getCustomAttribute(k) return self.custom[k] end
function Objeto:setCustomAttribute(k, v) self.custom[k] = v end
function Objeto:getTier() return 0 end
function Objeto:getTopParent() return self.dueno end
function Objeto:getParent() return self.dueno and self.dueno.mochila end
function Objeto:remove(n)
	local m = self.dueno and self.dueno.mochila
	if not m then return false end
	for i, it in ipairs(m.lista) do
		if it == self then
			if n and n > 0 and n < self.n then self.n = self.n - n else table.remove(m.lista, i) self.dueno = nil end
			return true
		end
	end
	return false
end
Game = { createItem = function(id, n) return nuevoObjeto(id, n) end }

local J = {}
J.__index = J
CONECTADOS = {}
GUARDADO = {} -- [guid] = { objetos = { {id, n, attrs} }, banco }
NPCS = {}
function Player(x)
	if type(x) == "table" then return x end
	return CONECTADOS[x]
end
function Game.getPlayers() local l = {} for _, p in pairs(CONECTADOS) do l[#l + 1] = p end return l end
function Game.getSpectators() return Game.getPlayers() end
function Game.createNpcType(nombre) return { register = function(_, c) NPCS[nombre] = c end } end
function Game.generateNpc(nombre)
	local n = { tipo = nombre, id = 900000 + #NPCS + math.random(1, 99999) }
	function n:setName(s) self.nombre = s end
	function n:place(p) NPCS_PUESTOS[self.id] = self self.pos = p return self end
	function n:getId() return self.id end
	function n:setOutfit(o) self.outfit = o end
	function n:remove() NPCS_PUESTOS[self.id] = nil end
	return n
end
NPCS_PUESTOS = {}
function Npc(x) return x end
function Creature(x)
	if type(x) == "table" then return x end
	return NPCS_PUESTOS[x] or CONECTADOS[x]
end

local function copia(lista)
	local t = {}
	for _, it in ipairs(lista) do
		local a = {}
		for k, v in pairs(it.attrs) do a[k] = v end
		t[#t + 1] = { id = it.id, n = it.n, attrs = a }
	end
	return t
end

function entrar(guid, nombre, cuenta)
	local g = GUARDADO[guid]
	local p = setmetatable({ guid = guid, nombre = nombre, cuenta = cuenta, mochila = { lista = {}, sitio = 20 }, banco = g.banco,
		storage = {}, sucio = {}, pos = pos(100, 100, 7), op = {}, txt = {} }, J)
	p.mochila.isContainer = function() return true end
	p.mochila.getItems = function(m) local l = {} for _, it in ipairs(m.lista) do l[#l + 1] = it end return l end
	for _, o in ipairs(g.objetos) do
		local it = nuevoObjeto(o.id, o.n, o.attrs)
		it.dueno = p
		p.mochila.lista[#p.mochila.lista + 1] = it
	end
	for k, v in pairs(leerStorage(guid)) do p.storage[k] = v end
	CONECTADOS[guid] = p
	EVENTOS.TiendasLogin.onLogin(p)
	return p
end

function salir(p)
	EVENTOS.TiendasLogout.onLogout(p)
	p:save()
	CONECTADOS[p.guid] = nil
end

function J:getGuid() return self.guid end
function J:getId() return self.guid end
function J:getName() return self.nombre end
function J:getAccountId() return self.cuenta end
function J:isPlayer() return true end
function J:getPosition() return self.pos end
function J:teleportTo(p) self.pos = p end
function J:registerEvent() end
function J:getOutfit() return { lookType = 128, lookHead = 1, lookBody = 2, lookLegs = 3, lookFeet = 4, lookAddons = 0 } end
function J:sendExtendedOpcode(_, t) self.op[#self.op + 1] = t end
function J:sendTextMessage(_, t) self.txt[#self.txt + 1] = t end
function J:getStorageValue(k) return self.storage[k] or -1 end
function J:setStorageValue(k, v) self.storage[k] = v self.sucio[k] = true end
function J:getBankBalance() return self.banco end
function J:setBankBalance(v) self.banco = v end
function J:getSlotItem() return self.mochila end
function J:contar(id) local s = 0 for _, it in ipairs(self.mochila.lista) do if it.id == id then s = s + it.n end end return s end
function J:getMoney() return self:contar(3031) end
function J:getItemCount(id) return self:contar(id) end
function J:removeItem(id, n)
	if self:contar(id) < n then return false end
	for i = #self.mochila.lista, 1, -1 do
		local it = self.mochila.lista[i]
		if n > 0 and it.id == id then
			local k = math.min(n, it.n)
			it.n, n = it.n - k, n - k
			if it.n == 0 then table.remove(self.mochila.lista, i) end
		end
	end
	return true
end
function J:removeMoney(n) return self:removeItem(3031, n) end
function J:addItem(id, n) local it = nuevoObjeto(id, n or 1) return self:addItemEx(it) == RETURNVALUE_NOERROR end
function J:addItemEx(it)
	if APILABLES[it.id] then
		for _, o in ipairs(self.mochila.lista) do
			if o.id == it.id and o.n + it.n <= 100 then o.n = o.n + it.n return RETURNVALUE_NOERROR end
		end
	end
	if #self.mochila.lista >= self.mochila.sitio then return RETURNVALUE_NOTENOUGHROOM end
	it.dueno = self
	self.mochila.lista[#self.mochila.lista + 1] = it
	return RETURNVALUE_NOERROR
end
function J:remove() salir(self) end
FALLA_GUARDAR = {}
function J:save()
	local cambios = {}
	for k in pairs(self.sucio) do cambios[k] = self.storage[k] end
	self.sucio = {}
	if (FALLA_GUARDAR[self.guid] or 0) > 0 then
		FALLA_GUARDAR[self.guid] = FALLA_GUARDAR[self.guid] - 1
		return true
	end
	GUARDADO[self.guid] = { objetos = copia(self.mochila.lista), banco = self.banco }
	for k, v in pairs(cambios) do escribirStorage(self.guid, k, v) end
	return true
end

EVENTOS = {}
local function evento(nombre)
	local e = { nombre = nombre }
	e.register = function() EVENTOS[nombre] = e end
	e.id = function() end
	e.interval = function() end
	return e
end
Action = function() return evento("accion") end
CreatureEvent, GlobalEvent = evento, evento
function opcode(p, t) EVENTOS.TiendasOpcode.onExtendedOpcode(p, 141, t) end
"""


class Base:
    def __init__(self, a):
        self.nombre = a.base
        raiz = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, autocommit=True)
        with raiz.cursor() as c:
            c.execute(f"DROP DATABASE IF EXISTS `{self.nombre}`")
            c.execute(f"CREATE DATABASE `{self.nombre}` CHARACTER SET utf8mb4")
        self.raiz = raiz
        self.c = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, database=self.nombre, charset="utf8mb4",
                                 autocommit=True, use_unicode=False)
        with self.c.cursor() as c:
            c.execute("CREATE TABLE player_storage (player_id INT, `key` INT, value INT, PRIMARY KEY (player_id, `key`))")
            c.execute("CREATE TABLE players (id INT PRIMARY KEY, name VARCHAR(64), account_id INT, deletion INT DEFAULT 0)")
        self.res, self.sig, self.ultimo = {}, 1, 0

    def query(self, sql):
        try:
            with self.c.cursor() as c:
                c.execute(sql.encode("latin-1"))
                if c.lastrowid:
                    self.ultimo = c.lastrowid
            return True
        except pymysql.MySQLError as e:
            ERRORES_SQL.append((sql[:120], str(e)))
            return False

    def filas(self, sql):
        with self.c.cursor(pymysql.cursors.DictCursor) as c:
            c.execute(sql.encode("latin-1"))
            return [{(k.decode() if isinstance(k, bytes) else k): (v.decode("latin-1") if isinstance(v, bytes) else v) for k, v in f.items()}
                    for f in c.fetchall()]

    def store(self, sql):
        try:
            filas = self.filas(sql)
        except pymysql.MySQLError as e:
            ERRORES_SQL.append((sql[:120], str(e)))
            return False
        if not filas:
            return False
        r = self.sig
        self.sig += 1
        self.res[r] = [filas, 0]
        return r


ERRORES_SQL = []


class Mundo:
    def __init__(self, a):
        self.a = a
        self.db = Base(a)
        self.arrancar()

    def arrancar(self, guardado=None):
        L = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
        self.L = L
        db = self.db
        g = L.globals()
        g.db = L.table_from({"query": lambda s: db.query(s), "storeQuery": lambda s: db.store(s),
                             "escapeString": lambda s: "'" + escape_string(s) + "'", "lastInsertId": lambda: db.ultimo})
        def valor(r, c, num):
            filas, i = db.res[r]
            v = filas[i].get(c)
            if num:
                return int(v) if v is not None else 0
            return "" if v is None else str(v)
        g.Result = L.table_from({"getNumber": lambda r, c: valor(r, c, True), "getString": lambda r, c: valor(r, c, False),
                                 "next": lambda r: (db.res[r].__setitem__(1, db.res[r][1] + 1) or db.res[r][1] < len(db.res[r][0])),
                                 "free": lambda r: db.res.pop(r, None)})
        def leer_storage(guid):
            return L.table_from({f["key"]: f["value"] for f in db.filas(f"SELECT `key`, value FROM player_storage WHERE player_id = {guid}")})
        def escribir_storage(guid, k, v):
            db.query(f"REPLACE INTO player_storage VALUES ({guid}, {k}, {v})")
        g.leerStorage = leer_storage
        g.escribirStorage = escribir_storage
        L.execute(MOTOR)
        for guid, (banco, objetos) in (guardado or {}).items():
            g.GUARDADO[guid] = L.table_from({"banco": banco, "objetos": L.table_from(
                [L.table_from({"id": i, "n": n, "attrs": L.table_from(at)}) for i, n, at in objetos])})
        for ruta in ("correo/correo.lua", "tiendas/tiendas.lua"):
            L.execute(open(os.path.join(S, ruta), encoding="utf-8").read().encode("utf-8").decode("latin-1"))
        g.EVENTOS.CorreoArranque.onStartup()
        g.EVENTOS.TiendasArranque.onStartup()
        L.eval("pasar")()

    def caer(self):
        guardado = {}
        for guid, gd in self.L.globals().GUARDADO.items():
            guardado[guid] = [gd.banco, [(o.id, o.n, dict(o.attrs.items())) for _, o in gd.objetos.items()]]
        self.arrancar(guardado)

    def lua(self, s):
        return self.L.execute(s)

    def total(self):
        """Objetos y oro: mochilas guardadas + tiendas abiertas o pendientes + operaciones a medias + cartas + comisión."""
        cuenta = {}
        def suma(k, n):
            cuenta[k] = cuenta.get(k, 0) + n
        for _, gd in self.L.globals().GUARDADO.items():
            for _, o in gd.objetos.items():
                suma(o.id, o.n)
            suma("oro", gd.banco)
        for f in self.db.filas("SELECT t.tipo, t.ganado, t.reservado, t.estado, l.item, l.cantidad, l.linea, l.recibidos FROM otmmo_tienda_lineas l JOIN otmmo_tiendas t ON t.id = l.tienda WHERE t.estado IN (0, 1)"):
            if f["tipo"] == "V":
                suma(f["item"], f["cantidad"])
            for linea in (f["recibidos"] or "").split("\n"):
                if linea:
                    p = linea.split("\t")
                    suma(int(p[0]), int(p[1]))
        for f in self.db.filas("SELECT ganado, reservado FROM otmmo_tiendas WHERE estado IN (0, 1)"):
            suma("oro", f["ganado"] + f["reservado"])
        for f in self.db.filas("SELECT adjuntos, oro FROM otmmo_correo"):
            suma("oro", f["oro"])
            for linea in (f["adjuntos"] or "").split("\n"):
                if linea:
                    p = linea.split("\t")
                    suma(int(p[0]), int(p[1]))
        oro = cuenta.pop(3031, 0) + cuenta.pop("oro", 0)
        cuenta["oro"] = oro
        return cuenta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--usuario", default="root")
    ap.add_argument("--clave", default="")
    ap.add_argument("--base", default="otmmo_pruebas_tiendas")
    a = ap.parse_args()

    fallos = []
    def comprobar(nombre, ok, extra=""):
        print(("  ok   " if ok else "  MAL  ") + nombre + (f"  ({extra})" if extra and not ok else ""))
        if not ok:
            fallos.append(nombre)

    def nuevo():
        m = Mundo(a)
        with m.db.c.cursor() as c:
            c.executemany("INSERT INTO players VALUES (%s, %s, %s, 0)", [(1, "Ana", 10), (2, "Bruno", 20), (3, "Carla", 30)])
        m.lua("""
            GUARDADO[1] = { objetos = { {id=6498, n=2, attrs={}}, {id=5880, n=20, attrs={}}, {id=3264, n=1, attrs={[1]="espada de Ana"}}, {id=3031, n=100, attrs={}} }, banco = 0 }
            GUARDADO[2] = { objetos = { {id=3031, n=100, attrs={}}, {id=5880, n=10, attrs={}} }, banco = 1000 }
            GUARDADO[3] = { objetos = { {id=6498, n=1, attrs={}} }, banco = 500 }
        """)
        return m

    def ultimo(p, pre):
        l = [x for x in p.op.values() if x.startswith(pre)]
        return l[-1] if l else None

    def aviso(p):
        m = ultimo(p, "M|")
        return m[2:] if m else None

    def comision(m):
        return sum(int(f["c"] or 0) for f in m.db.filas("SELECT 0 AS c"))

    # 1 -----------------------------------------------------------------------------------------------------------------
    print("1. Montar una tienda de venta")
    m = nuevo()
    g = m.L.globals()
    inicial = m.total()
    comprobar("seis puestos alrededor del tablón", len(list(g.Tiendas.puestos.values())) == 6)
    ana = m.L.eval("entrar")(1, "Ana", 10)
    pos1 = g.Tiendas.puestos[1]
    m.lua("CONECTADOS[1].pos = Tiendas.puestos[1]")
    opc = m.L.eval("opcode")
    opc(ana, "E|1")
    e = ultimo(ana, "E|")
    comprobar("el editor lista la mochila (sin el puesto) y un puesto de mercader", e is not None and "^2^" in e.split("|")[1], e)
    v = e.split("|")[2].split("~")
    claves = {x.split("^")[1]: x.split("^")[0] for x in v}
    opc(ana, f"O|1|V|Hierro barato|{claves['5880']}^15^10~{claves['3264']}^1^500")
    t = m.db.filas("SELECT * FROM otmmo_tiendas")[0]
    comprobar("tienda abierta (estado 1) con 24 h", t["estado"] == 1 and t["hasta"] == 1700000000 + 86400, t)
    guardado = {o.id: o.n for _, o in g.GUARDADO[1].objetos.items()}
    comprobar("salen de la mochila guardada: 15 minerales, la espada y un puesto", guardado.get(5880) == 5 and 3264 not in guardado and guardado.get(6498) == 1, guardado)
    comprobar("todos reciben los puestos con la tienda", "^A^Ana^Hierro barato^V" in (ultimo(ana, "P|") or ""), ultimo(ana, "P|"))
    fin = m.total()
    fin[6498] = fin.get(6498, 0) + 1  # el puesto se gasta
    comprobar("se mantiene el total (menos el puesto gastado)", fin == inicial, f"{fin} != {inicial}")

    # 2 -----------------------------------------------------------------------------------------------------------------
    print("2. Comprar en ella")
    bruno = m.L.eval("entrar")(2, "Bruno", 20)
    m.lua("CONECTADOS[2].pos = Position(Tiendas.puestos[1].x + 2, Tiendas.puestos[1].y, 7)")
    tid = t["id"]
    opc(bruno, f"V|{tid}")
    vv = ultimo(bruno, "V|")
    lineas = {x.split("^")[1]: x.split("^")[0] for x in vv.split("|")[2].split("~")}
    opc(bruno, f"C|{tid}|{lineas['5880']}|5")
    bg = {o.id: o.n for _, o in g.GUARDADO[2].objetos.items()}
    comprobar("Bruno tiene 15 minerales y paga 50 (del banco)", bg.get(5880) == 15 and g.GUARDADO[2].banco == 950, (bg, g.GUARDADO[2].banco))
    comprobar("la tienda gana 49 (3 % de comisión: 1)", m.db.filas(f"SELECT ganado FROM otmmo_tiendas WHERE id = {tid}")[0]["ganado"] == 49)
    comprobar("quedan 10 minerales en la tienda", m.db.filas(f"SELECT cantidad FROM otmmo_tienda_lineas WHERE tienda = {tid} AND item = 5880")[0]["cantidad"] == 10)
    fin = m.total(); fin[6498] += 1; fin["oro"] += 1  # comisión
    comprobar("se mantiene el total (más la comisión)", fin == inicial, f"{fin} != {inicial}")
    opc(ana, f"C|{tid}|{lineas['5880']}|1")
    comprobar("la dueña no compra en su tienda", aviso(ana) == "Es tu tienda.", aviso(ana))
    opc(bruno, f"C|{tid}|{lineas['5880']}|11")
    comprobar("no se compran más de los que quedan", aviso(bruno) == "No quedan tantos.", aviso(bruno))

    # 3 -----------------------------------------------------------------------------------------------------------------
    print("3. Caídas a mitad de una compra")
    m.lua("Tiendas.antesDeGuardar = function() error('CAIDA') end")
    try:
        opc(bruno, f"C|{tid}|{lineas['5880']}|3")
    except lupa.LuaError:
        pass
    m.caer()
    g = m.L.globals()
    comprobar("antes del guardado: las unidades vuelven a la tienda", m.db.filas(f"SELECT cantidad FROM otmmo_tienda_lineas WHERE tienda = {tid} AND item = 5880")[0]["cantidad"] == 10)
    comprobar("y Bruno no pagó", g.GUARDADO[2].banco == 950)
    comprobar("sin operaciones a medias", m.db.filas("SELECT COUNT(*) AS n FROM otmmo_tienda_ops")[0]["n"] == 0)
    fin = m.total(); fin[6498] += 1; fin["oro"] += 1
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")
    bruno = m.L.eval("entrar")(2, "Bruno", 20)
    m.lua("CONECTADOS[2].pos = Position(Tiendas.puestos[1].x + 2, Tiendas.puestos[1].y, 7)")
    opc = m.L.eval("opcode")
    m.lua("Tiendas.trasGuardar = function() error('CAIDA') end")
    try:
        opc(bruno, f"C|{tid}|{lineas['5880']}|3")
    except lupa.LuaError:
        pass
    m.caer()
    g = m.L.globals()
    comprobar("después del guardado: la compra se completa al arrancar", m.db.filas(f"SELECT ganado FROM otmmo_tiendas WHERE id = {tid}")[0]["ganado"] == 49 + 30)
    bg = {o.id: o.n for _, o in g.GUARDADO[2].objetos.items()}
    comprobar("Bruno tiene sus 18 minerales", bg.get(5880) == 18, bg)
    fin = m.total(); fin[6498] += 1; fin["oro"] += 1 + 0  # 3 % de 30 = 0,9 → 0
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")

    # 4 -----------------------------------------------------------------------------------------------------------------
    print("4. Guardado fallido: la ronda lo reintenta")
    bruno = m.L.eval("entrar")(2, "Bruno", 20)
    m.lua("CONECTADOS[2].pos = Position(Tiendas.puestos[1].x + 2, Tiendas.puestos[1].y, 7); FALLA_GUARDAR[2] = 1")
    opc = m.L.eval("opcode")
    opc(bruno, f"C|{tid}|{lineas['5880']}|2")
    comprobar("con el guardado fallido, la operación queda pendiente", m.db.filas("SELECT COUNT(*) AS n FROM otmmo_tienda_ops")[0]["n"] == 1)
    m.lua("RELOJ = RELOJ + 60; Tiendas.resolver(false)")
    m.lua("RELOJ = RELOJ + 60; Tiendas.resolver(false)")
    comprobar("y se completa", m.db.filas("SELECT COUNT(*) AS n FROM otmmo_tienda_ops")[0]["n"] == 0 and m.db.filas(f"SELECT ganado FROM otmmo_tiendas WHERE id = {tid}")[0]["ganado"] == 79 + 20)
    fin = m.total(); fin[6498] += 1; fin["oro"] += 1
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")

    # 5 -----------------------------------------------------------------------------------------------------------------
    print("5. Cerrar: lo suyo llega por carta de la Liga")
    ana = m.L.eval("entrar")(1, "Ana", 10)
    m.lua("CONECTADOS[1].pos = Tiendas.puestos[1]")
    opc(ana, "Q")
    cartas = m.db.filas("SELECT remitente, remitente_nombre, adjuntos, oro, estado, asunto FROM otmmo_correo WHERE destinatario = 1")
    adj = "\n".join(c["adjuntos"] for c in cartas)
    comprobar("una carta de la Liga con 99 de oro, 5 minerales y la espada (con su nombre)", len(cartas) == 1 and cartas[0]["remitente"] == 0 and cartas[0]["oro"] == 99
              and "5880\t5" in adj and adj.count("3264\t1") == 1 and "nombre=" in adj, cartas)
    comprobar("la tienda queda cerrada", m.db.filas(f"SELECT estado, motivo FROM otmmo_tiendas WHERE id = {tid}")[0]["estado"] == 2)
    fin = m.total(); fin[6498] += 1; fin["oro"] += 1
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")
    cid = m.db.filas("SELECT id FROM otmmo_correo WHERE destinatario = 1")[0]["id"]
    m.lua(f"Correo.sesion[1] = Position(1,1,7); CONECTADOS[1].pos = Position(1,1,7); Correo.devolver(CONECTADOS[1], {cid})")
    comprobar("las cartas de la Liga no se devuelven", m.db.filas(f"SELECT destinatario FROM otmmo_correo WHERE id = {cid}")[0]["destinatario"] == 1)
    m.lua("RELOJ = RELOJ + 40 * 86400; Correo.caducar(); RELOJ = RELOJ - 40 * 86400")
    comprobar("ni caducan mientras traen algo", len(m.db.filas(f"SELECT id FROM otmmo_correo WHERE id = {cid}")) == 1)

    # 6 -----------------------------------------------------------------------------------------------------------------
    print("6. Tienda de compra")
    carla = m.L.eval("entrar")(3, "Carla", 30)
    m.lua("CONECTADOS[3].pos = Tiendas.puestos[2]")
    opc(carla, "O|2|C|Compro hierro|5880^10^12")
    tc = m.db.filas("SELECT * FROM otmmo_tiendas WHERE dueno = 3")[0]
    comprobar("abierta con 120 de oro reservado (del banco)", tc["estado"] == 1 and tc["reservado"] == 120 and g.GUARDADO[3].banco == 380, (tc, g.GUARDADO[3].banco))
    m.lua("CONECTADOS[2].pos = Position(Tiendas.puestos[2].x + 1, Tiendas.puestos[2].y, 7)")
    opc(bruno, f"V|{tc['id']}")
    lc = ultimo(bruno, "V|").split("|")[2].split("^")
    comprobar("Bruno ve que tiene 20 para vender", lc[5] == "20", lc)  # 10 + 5 + 3 + 2 comprados
    opc(bruno, f"S|{tc['id']}|{lc[0]}|4")
    comprobar("vende 4: 48, menos la comisión (1), a su banco", g.GUARDADO[2].banco == 1000 - 100 + 47, g.GUARDADO[2].banco)
    tc = m.db.filas(f"SELECT * FROM otmmo_tiendas WHERE id = {tc['id']}")[0]
    comprobar("quedan 72 reservados y 6 por comprar", tc["reservado"] == 72 and m.db.filas(f"SELECT cantidad FROM otmmo_tienda_lineas WHERE tienda = {tc['id']}")[0]["cantidad"] == 6)
    opc(bruno, f"S|{tc['id']}|{lc[0]}|7")
    comprobar("no se le venden más de los que pide", aviso(bruno) == "No compra tantos.", aviso(bruno))
    fin = m.total(); fin[6498] += 2; fin["oro"] += 2
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")
    opc(bruno, f"S|{tc['id']}|{lc[0]}|6")
    cartas = m.db.filas("SELECT adjuntos, oro FROM otmmo_correo WHERE destinatario = 3")
    comprobar("comprado todo: se cierra sola y Carla recibe los 10 minerales", len(cartas) == 1 and sum(int(l.split("\t")[1]) for l in cartas[0]["adjuntos"].split("\n")) == 10 and cartas[0]["oro"] == 0, cartas)
    fin = m.total(); fin[6498] += 2; fin["oro"] += 1 + 1 + 2  # 3 % de 72 = 2
    comprobar("se mantiene el total", fin == inicial, f"{fin} != {inicial}")

    # 7 -----------------------------------------------------------------------------------------------------------------
    print("7. Salir y dejar la tienda, volver y alejarse")
    m.lua("CONECTADOS[1].pos = Tiendas.puestos[3]")
    opc(ana, "E|3")
    v = ultimo(ana, "E|").split("|")[2].split("~")
    claves = {x.split("^")[1]: x.split("^")[0] for x in v}
    opc(ana, f"O|3|V||{claves['5880']}^5^7")
    ta = m.db.filas("SELECT * FROM otmmo_tiendas WHERE dueno = 1 AND estado = 1")[0]
    comprobar("sin título, se llama «Tienda de Ana»", ta["titulo"] == "Tienda de Ana", ta["titulo"])
    opc(ana, "D")
    m.L.eval("pasar")()
    comprobar("Ana sale del juego y queda un NPC con su nombre en el puesto", g.CONECTADOS[1] is None and any(n.nombre == "Ana" for _, n in g.NPCS_PUESTOS.items()))
    comprobar("la tienda sigue abierta", m.db.filas(f"SELECT estado, ausente FROM otmmo_tiendas WHERE id = {ta['id']}")[0]["ausente"] == 1)
    ana = m.L.eval("entrar")(1, "Ana", 10)
    comprobar("al volver, fuera el NPC y Ana junto a su puesto", len(list(g.NPCS_PUESTOS.items())) == 0 and m.db.filas(f"SELECT ausente FROM otmmo_tiendas WHERE id = {ta['id']}")[0]["ausente"] == 0)
    m.lua("CONECTADOS[1].pos = Position(Tiendas.puestos[3].x + 9, Tiendas.puestos[3].y, 7); EVENTOS.TiendasRonda.onThink(2000)")
    comprobar("si se aleja, la tienda se cierra", m.db.filas(f"SELECT estado, motivo FROM otmmo_tiendas WHERE id = {ta['id']}")[0]["motivo"] == "lejos")
    m.lua("CONECTADOS[1].pos = Tiendas.puestos[3]")
    opc(ana, "E|3")
    e = ultimo(ana, "E|")
    comprobar("el editor dice que no le quedan puestos", e.split("|")[1].split("^")[2] == "0", e)
    opc(ana, "O|3|V|Ultima|0^3031^1^7")
    comprobar("sin puestos de mercader no se monta", aviso(ana).startswith("Necesitas un puesto de mercader"), aviso(ana))

    print()
    if ERRORES_SQL or list(g.ERRORES.values()):
        print("Errores:", ERRORES_SQL[:5], list(g.ERRORES.values())[:5])
    with m.db.raiz.cursor() as c:
        c.execute(f"DROP DATABASE `{a.base}`")
    if fallos or ERRORES_SQL:
        print(f"{len(fallos)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
