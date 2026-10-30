#!/usr/bin/env python3
"""Arnés de pruebas del correo (server/scripts/correo/correo.lua) sin servidor: Lua real (lupa) y SQLite.

Simula lo que importa de Canary para la seguridad de los objetos: el guardado del jugador escribe mochila, banco y
storages en una sola transacción; si falla no escribe nada, pero el storage ya se da por escrito (como
PlayerStorage::clearDirty). Una «caída» tira todo lo que hay en memoria y arranca otra vez desde la tabla.
Cada caso comprueba que no se crea ni se pierde nada: objetos y oro en mochilas guardadas + en cartas + franqueo.

    pip install lupa
    python3 scripts/probar-correo.py
"""
import os
import re
import sqlite3
import sys

import lupa

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(RAIZ, "server", "scripts", "correo", "correo.lua")

ESQUEMA = """
CREATE TABLE otmmo_correo (
  id INTEGER PRIMARY KEY AUTOINCREMENT, remitente INT NOT NULL, remitente_nombre BLOB NOT NULL,
  destinatario INT NOT NULL, destinatario_nombre BLOB NOT NULL, asunto BLOB NOT NULL DEFAULT '',
  cuerpo BLOB NOT NULL DEFAULT '', adjuntos BLOB NOT NULL DEFAULT '', oro INT NOT NULL DEFAULT 0,
  creado INT NOT NULL, disponible INT NOT NULL, leido INT NOT NULL DEFAULT 0, avisado INT NOT NULL DEFAULT 0,
  devuelta INT NOT NULL DEFAULT 0, estado INT NOT NULL DEFAULT 0, op INT NOT NULL DEFAULT 0,
  rec_op INT NOT NULL DEFAULT 0, rec_jugador INT NOT NULL DEFAULT 0, rec_datos BLOB NOT NULL DEFAULT '',
  rec_oro INT NOT NULL DEFAULT 0);
CREATE TABLE player_storage (player_id INT, key INT, value INT, PRIMARY KEY (player_id, key));
CREATE TABLE players (id INT PRIMARY KEY, name TEXT, account_id INT, deletion INT DEFAULT 0);
"""

# Lo mínimo del motor que usa correo.lua. Los jugadores «guardados» viven en GUARDADO (lo que hay en la base de datos).
MOTOR = r"""
RETURNVALUE_NOERROR, RETURNVALUE_NOTENOUGHROOM = 0, 1
MESSAGE_EVENT_ADVANCE, CONST_ME_MAGIC_BLUE, CONST_ME_MAGIC_GREEN = 1, 1, 1
ITEM_ATTRIBUTE_NAME, ITEM_ATTRIBUTE_ARTICLE, ITEM_ATTRIBUTE_PLURALNAME, ITEM_ATTRIBUTE_DESCRIPTION = 1, 2, 3, 4
ITEM_ATTRIBUTE_TEXT, ITEM_ATTRIBUTE_WRITER, ITEM_ATTRIBUTE_DATE, ITEM_ATTRIBUTE_ATTACK = 5, 6, 7, 8
ITEM_ATTRIBUTE_DEFENSE, ITEM_ATTRIBUTE_EXTRADEFENSE, ITEM_ATTRIBUTE_ARMOR, ITEM_ATTRIBUTE_HITCHANCE = 9, 10, 11, 12
ITEM_ATTRIBUTE_SHOOTRANGE, ITEM_ATTRIBUTE_ACTIONID, ITEM_ATTRIBUTE_DURATION = 13, 14, 15
ITEM_ATTRIBUTE_UNIQUEID, ITEM_ATTRIBUTE_DECAYSTATE = 16, 17
TILESTATE_BLOCKSOLID, TILESTATE_FLOORCHANGE, TILESTATE_TELEPORT = 1, 2, 4

RELOJ = 1000000
os.time = function() return RELOJ end
logger = { info = function() end, warn = function() end }
SALIDA = {}

local APILABLES = { [3031] = true, [5880] = true }
local NOMBRES = { [3031] = "gold coin", [5880] = "iron ore", [3264] = "sword", [3357] = "plate armor" }
function ItemType(id)
	return { isStackable = function() return APILABLES[id] == true end, isPickupable = function() return true end,
		isMovable = function() return true end, getName = function() return NOMBRES[id] or ("cosa " .. id) end }
end

local Objeto = {}
Objeto.__index = Objeto
function nuevoObjeto(id, n, attrs)
	return setmetatable({ id = id, n = n or 1, attrs = attrs or {}, custom = {} }, Objeto)
end
function Objeto:getId() return self.id end
function Objeto:getCount() return self.n end
function Objeto:getSubType() return self.n end
function Objeto:getName() return NOMBRES[self.id] or "cosa" end
function Objeto:isContainer() return false end
function Objeto:canBeMoved() return true end
function Objeto:hasOwner() return false end
function Objeto:hasAttribute(a) return self.attrs[a] ~= nil end
function Objeto:getAttribute(a) return self.attrs[a] end
function Objeto:setAttribute(a, v) self.attrs[a] = v end
function Objeto:getCustomAttribute(k) return self.custom[k] end
function Objeto:setCustomAttribute(k, v) self.custom[k] = v end
function Objeto:getTier() return self.tier or 0 end
function Objeto:setTier(t) self.tier = t end
function Objeto:getTopParent() return self.dueno end
function Objeto:getParent() return self.dueno and self.dueno.mochila end
function Objeto:remove(n)
	local m = self.dueno and self.dueno.mochila
	if not m then return false end
	for i, it in ipairs(m.lista) do
		if it == self then
			if n and n > 0 and n < self.n then self.n = self.n - n else table.remove(m.lista, i); self.dueno = nil end
			return true
		end
	end
	return false
end

Game = { createItem = function(id, n) return nuevoObjeto(id, n) end }

local Jugador = {}
Jugador.__index = Jugador
CONECTADOS = {}
GUARDADO = {} -- [guid] = { objetos = { {id, n, attrs} }, banco = n }  (players + player_items en la base de datos)
function Player(guid) return CONECTADOS[guid] end

local function copiaObjetos(lista)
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
	local p = setmetatable({ guid = guid, nombre = nombre, cuenta = cuenta, mochila = { lista = {}, sitio = 8 },
		banco = g.banco, storage = {}, sucio = {} }, Jugador)
	p.mochila.isContainer = function() return true end
	for _, o in ipairs(g.objetos) do
		local it = nuevoObjeto(o.id, o.n, o.attrs)
		it.dueno = p
		p.mochila.lista[#p.mochila.lista + 1] = it
	end
	for k, v in pairs(leerStorage(guid)) do p.storage[k] = v end
	CONECTADOS[guid] = p
	return p
end

function Jugador:getGuid() return self.guid end
function Jugador:getId() return self.guid end
function Jugador:getName() return self.nombre end
function Jugador:getAccountId() return self.cuenta end
function Jugador:isPlayer() return true end
function Jugador:getPosition() return { x = 100, y = 100, z = 7, sendMagicEffect = function() end } end
function Jugador:sendExtendedOpcode(_, t) SALIDA[#SALIDA + 1] = self.nombre .. " " .. t end
function Jugador:sendTextMessage(_, t) SALIDA[#SALIDA + 1] = self.nombre .. " " .. t end
function Jugador:registerEvent() end
function Jugador:getStorageValue(k) return self.storage[k] or -1 end
function Jugador:setStorageValue(k, v) self.storage[k] = v; self.sucio[k] = true end
function Jugador:getBankBalance() return self.banco end
function Jugador:setBankBalance(v) self.banco = v end
function Jugador:getMoney()
	local s = 0
	for _, it in ipairs(self.mochila.lista) do if it.id == 3031 then s = s + it.n end end
	return s
end
function Jugador:removeItem(id, n)
	local total = 0
	for _, it in ipairs(self.mochila.lista) do if it.id == id then total = total + it.n end end
	if total < n then return false end
	for i = #self.mochila.lista, 1, -1 do
		local it = self.mochila.lista[i]
		if n > 0 and it.id == id then
			local q = math.min(n, it.n)
			it.n, n = it.n - q, n - q
			if it.n == 0 then table.remove(self.mochila.lista, i) end
		end
	end
	return true
end
function Jugador:removeMoney(n) return self:removeItem(3031, n) end
function Jugador:getContainerById(cid)
	if cid ~= 0 then return nil end
	local m = self.mochila
	return { getItem = function(_, i) return m.lista[i + 1] end }
end
function Jugador:getContainerIndex() return 0 end
function Jugador:addItemEx(it)
	if APILABLES[it.id] then
		for _, o in ipairs(self.mochila.lista) do
			if o.id == it.id and o.n + it.n <= 100 then o.n = o.n + it.n; return RETURNVALUE_NOERROR end
		end
	end
	if #self.mochila.lista >= self.mochila.sitio then return RETURNVALUE_NOTENOUGHROOM end
	it.dueno = self
	self.mochila.lista[#self.mochila.lista + 1] = it
	return RETURNVALUE_NOERROR
end
-- IOLoginData::savePlayer: todo o nada. FALLA_GUARDAR[guid] = n hace fallar los n siguientes.
FALLA_GUARDAR = {}
function Jugador:save()
	local cambios = {}
	for k in pairs(self.sucio) do cambios[k] = self.storage[k] end
	self.sucio = {} -- se da por escrito antes de saber si la transacción sale (como Canary)
	if (FALLA_GUARDAR[self.guid] or 0) > 0 then
		FALLA_GUARDAR[self.guid] = FALLA_GUARDAR[self.guid] - 1
		return true -- schedulePlayer: siempre «true»
	end
	GUARDADO[self.guid] = { objetos = copiaObjetos(self.mochila.lista), banco = self.banco }
	for k, v in pairs(cambios) do escribirStorage(self.guid, k, v) end
	return true
end

-- -- Eventos: se guardan para llamarlos a mano
EVENTOS = {}
local function evento(nombre)
	local e = { nombre = nombre }
	e.register = function() EVENTOS[nombre] = e end
	e.id = function() end
	e.interval = function() end
	return e
end
Action = function() return evento("accion") end
CreatureEvent = evento
GlobalEvent = evento
addEvent = function() end
Position = function(x, y, z) return { x = x, y = y, z = z } end
Tile = function() return nil end
"""


class Base:
    def __init__(self):
        self.c = sqlite3.connect(":memory:")
        self.c.text_factory = bytes
        self.c.executescript(ESQUEMA)
        self.resultados = {}
        self.sig = 1
        self.ultimo = 0

    @staticmethod
    def traducir(sql):
        sql = sql.replace("`", "")
        # TRIM(BOTH '\n' FROM CONCAT(a, '\n', b)) de MariaDB
        sql = re.sub(r"TRIM\(BOTH '\n' FROM CONCAT\((\w+), '\n', (\w+)\)\)", r"TRIM(\1 || char(10) || \2, char(10))", sql)
        return sql

    def query(self, sql):
        if sql.lstrip().upper().startswith("CREATE TABLE"):
            return True
        cur = self.c.execute(self.traducir(sql))
        self.ultimo = cur.lastrowid
        return True

    def store(self, sql):
        cur = self.c.execute(self.traducir(sql))
        filas = cur.fetchall()
        if not filas:
            return False
        cols = [d[0] for d in cur.description]
        r = self.sig
        self.sig += 1
        self.resultados[r] = [cols, filas, 0]
        return r

    def valor(self, r, col):
        cols, filas, i = self.resultados[r]
        return filas[i][cols.index(col)]

    def siguiente(self, r):
        self.resultados[r][2] += 1
        return self.resultados[r][2] < len(self.resultados[r][1])


class Mundo:
    def __init__(self):
        self.db = Base()
        self.L = None
        self.guardado = None

    def arrancar(self, guardado=None):
        """Arranca el servidor (también después de una caída): Lua nuevo, misma base de datos."""
        L = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
        self.L = L
        db = self.db
        g = L.globals()
        g.db = L.table_from({
            "query": lambda sql: db.query(sql),
            "storeQuery": lambda sql: db.store(sql),
            "escapeString": lambda s: "'" + s.replace("'", "''") + "'",
            "lastInsertId": lambda: db.ultimo,
        })
        def num(r, c):
            v = db.valor(r, c)
            return int(v) if v is not None else 0
        def txt(r, c):
            v = db.valor(r, c)
            return v.decode("latin-1") if isinstance(v, bytes) else ("" if v is None else str(v))
        g.Result = L.table_from({"getNumber": num, "getString": txt, "next": lambda r: db.siguiente(r),
                                 "free": lambda r: db.resultados.pop(r, None)})
        def leer_storage(guid):
            filas = db.c.execute("SELECT key, value FROM player_storage WHERE player_id = ?", (guid,)).fetchall()
            return L.table_from({k: v for k, v in filas})
        def escribir_storage(guid, k, v):
            db.c.execute("INSERT OR REPLACE INTO player_storage VALUES (?, ?, ?)", (guid, k, v))
        g.leerStorage = leer_storage
        g.escribirStorage = escribir_storage
        L.execute(MOTOR)
        for guid, (banco, objetos) in (guardado or {}).items():
            g.GUARDADO[guid] = L.table_from({"banco": banco, "objetos": L.table_from(
                [L.table_from({"id": i, "n": n, "attrs": L.table_from(a)}) for i, n, a in objetos])})
        L.execute(open(SCRIPT, encoding="utf-8").read().encode("utf-8").decode("latin-1"))
        L.eval("EVENTOS.CorreoArranque.onStartup")()
        return L

    def lua(self, codigo):
        return self.L.execute(codigo)

    def caer(self):
        """Caída: se pierde la memoria; queda la base de datos (GUARDADO + tablas)."""
        guardado = {}
        for guid, g in self.L.globals().GUARDADO.items():
            guardado[guid] = [g.banco, [(o.id, o.n, dict(o.attrs.items())) for _, o in g.objetos.items()]]
        self.arrancar(guardado)

    # -- recuento ----------------------------------------------------------------------------------------------------
    def total(self, franqueos):
        L = self.L
        cuenta = {}
        def suma(i, n):
            cuenta[i] = cuenta.get(i, 0) + n
        for guid, g in L.globals().GUARDADO.items():
            for _, o in g.objetos.items():
                suma(o.id, o.n)
            suma("banco", g.banco)
        for adj, oro, rec, roro in self.db.c.execute("SELECT adjuntos, oro, rec_datos, rec_oro FROM otmmo_correo"):
            for linea in (adj + b"\n" + rec).split(b"\n"):
                if linea:
                    p = linea.split(b"\t")
                    suma(int(p[0]), int(p[1]))
            suma("banco", oro + roro)
        oro = cuenta.pop(3031, 0) + cuenta.pop("banco", 0) + franqueos
        cuenta["oro"] = oro
        return cuenta


def nuevo_mundo():
    m = Mundo()
    m.db.c.executemany("INSERT INTO players VALUES (?, ?, ?, 0)", [(1, "Ana", 10), (2, "Bruno", 20), (3, "Alt", 10)])
    m.arrancar()
    m.lua("""
        GUARDADO[1] = { objetos = { {id=3264, n=1, attrs={}}, {id=5880, n=40, attrs={}}, {id=3031, n=500, attrs={}},
                                    {id=3357, n=1, attrs={[1]="coraza de Ana"}} }, banco = 1000 }
        GUARDADO[2] = { objetos = { {id=3031, n=50, attrs={}} }, banco = 0 }
        GUARDADO[3] = { objetos = {}, banco = 0 }
    """)
    return m


def correo(m):
    return m.L.globals().Correo


FALLOS = []


def comprobar(nombre, cond, extra=""):
    print(("  ok   " if cond else "  MAL  ") + nombre + (f"  ({extra})" if extra and not cond else ""))
    if not cond:
        FALLOS.append(nombre)


def guardado_de(m, guid):
    g = m.L.globals().GUARDADO[guid]
    return {o.id: o.n for _, o in g.objetos.items()}, g.banco


def caso(titulo):
    print(titulo)


def cartas(m, where="1=1"):
    return m.db.c.execute(f"SELECT id, estado, adjuntos, oro, rec_op FROM otmmo_correo WHERE {where}").fetchall()


def main():
    # 1 -----------------------------------------------------------------------------------------------------------------
    caso("1. Envío normal con objetos y oro entre cuentas: tarda 30 min y nada se duplica")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Bruno', 'hola', 'toma', 200, '0:0:3264:1~0:1:5880:15')")
    comprobar("la carta está visible (estado 1)", [c[1] for c in cartas(m)] == [1])
    objs, banco = guardado_de(m, 1)
    comprobar("la mochila guardada ya no tiene la espada", 3264 not in objs)
    comprobar("quedan 25 minerales guardados", objs.get(5880) == 25)
    comprobar("se mantiene el total (franqueo 15)", m.total(15) == inicial, f"{m.total(15)} != {inicial}")
    disp = m.db.c.execute("SELECT disponible - creado FROM otmmo_correo").fetchone()[0]
    comprobar("llega en 30 min", disp == 1800)

    # 2 -----------------------------------------------------------------------------------------------------------------
    caso("2. Caída al enviar, antes de guardar: la carta se borra y Ana conserva todo")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.antesDeGuardar = function() error('CAIDA') end")
    try:
        m.lua("Correo.enviar(ana, 'Bruno', 'hola', '', 100, '0:0:3264:1')")
    except lupa.LuaError:
        pass
    m.caer()
    comprobar("no queda ninguna carta", cartas(m) == [])
    objs, banco = guardado_de(m, 1)
    comprobar("Ana conserva la espada y el oro", objs.get(3264) == 1 and banco == 1000 and objs.get(3031) == 500)
    comprobar("se mantiene el total", m.total(0) == inicial)

    # 3 -----------------------------------------------------------------------------------------------------------------
    caso("3. Caída al enviar, después de guardar: la carta se completa al arrancar")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.trasGuardar = function() error('CAIDA') end")
    try:
        m.lua("Correo.enviar(ana, 'Bruno', 'hola', '', 100, '0:0:3264:1')")
    except lupa.LuaError:
        pass
    comprobar("antes de arrancar, la carta está pendiente", [c[1] for c in cartas(m)] == [0])
    m.caer()
    comprobar("al arrancar pasa a visible", [c[1] for c in cartas(m)] == [1])
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 4 -----------------------------------------------------------------------------------------------------------------
    caso("4. El guardado falla (conectada): la carta espera y la ronda la completa")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10); FALLA_GUARDAR[1] = 1")
    m.lua("Correo.enviar(ana, 'Bruno', 'hola', '', 0, '0:0:3264:1')")
    comprobar("con el guardado fallido la carta NO es visible", [c[1] for c in cartas(m)] == [0])
    m.lua("RELOJ = RELOJ + 60; Correo.resolver(false)")  # reintenta el guardado
    m.lua("RELOJ = RELOJ + 60; Correo.resolver(false)")  # lo ve en la tabla
    comprobar("tras reintentar, visible", [c[1] for c in cartas(m)] == [1])
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 5 -----------------------------------------------------------------------------------------------------------------
    caso("5. El guardado falla y Ana sale: el guardado de la salida lleva la operación")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10); FALLA_GUARDAR[1] = 1")
    m.lua("Correo.enviar(ana, 'Bruno', 'hola', '', 0, '0:0:3264:1')")
    m.lua("EVENTOS.CorreoLogout.onLogout(ana); ana:save(); CONECTADOS[1] = nil")
    m.lua("RELOJ = RELOJ + 60; Correo.resolver(false)")
    comprobar("la carta se completa (no se borra)", [c[1] for c in cartas(m)] == [1])
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 6 -----------------------------------------------------------------------------------------------------------------
    caso("6. Misma cuenta: llega al instante; recoger todo")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Alt', 'para mi', '', 300, '0:3:3357:1')")
    disp = m.db.c.execute("SELECT disponible - creado FROM otmmo_correo").fetchone()[0]
    comprobar("al instante", disp == 0)
    m.lua("CONECTADOS[1] = nil; alt = entrar(3, 'Alt', 10)")
    cid = cartas(m)[0][0]
    m.lua(f"Correo.recoger(alt, {cid}, 'todo')")
    objs, banco = guardado_de(m, 3)
    comprobar("Alt tiene la coraza (con su nombre) y 300 en el banco", objs.get(3357) == 1 and banco == 300)
    nombre = m.L.eval("GUARDADO[3].objetos[1].attrs[1]")
    comprobar("el nombre propio viaja con el objeto", nombre == "coraza de Ana", repr(nombre))
    comprobar("la carta queda vacía", cartas(m)[0][2] == b"" and cartas(m)[0][3] == 0)
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 7 -----------------------------------------------------------------------------------------------------------------
    caso("7. Caída al recoger, antes de guardar: lo recogido vuelve a la carta")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Alt', 'x', '', 300, '0:0:3264:1~0:1:5880:10')")
    m.lua("CONECTADOS[1] = nil; alt = entrar(3, 'Alt', 10)")
    cid = cartas(m)[0][0]
    m.lua("Correo.antesDeGuardar = function() error('CAIDA') end")
    try:
        m.lua(f"Correo.recoger(alt, {cid}, 'todo')")
    except lupa.LuaError:
        pass
    m.caer()
    c = cartas(m)[0]
    comprobar("la carta vuelve a tener los 2 objetos y el oro", len(c[2].split(b"\n")) == 2 and c[3] == 300 and c[4] == 0, repr(c))
    comprobar("Alt no tiene nada guardado", guardado_de(m, 3) == ({}, 0))
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 8 -----------------------------------------------------------------------------------------------------------------
    caso("8. Caída al recoger, después de guardar: la carta queda vacía")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Alt', 'x', '', 300, '0:0:3264:1')")
    m.lua("CONECTADOS[1] = nil; alt = entrar(3, 'Alt', 10)")
    cid = cartas(m)[0][0]
    m.lua("Correo.trasGuardar = function() error('CAIDA') end")
    try:
        m.lua(f"Correo.recoger(alt, {cid}, 'todo')")
    except lupa.LuaError:
        pass
    m.caer()
    c = cartas(m)[0]
    comprobar("carta vacía y sin operación pendiente", c[2] == b"" and c[3] == 0 and c[4] == 0, repr(c))
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 9 -----------------------------------------------------------------------------------------------------------------
    caso("9. Recoger dos veces la misma carta no duplica; sin sitio se queda en la carta")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Alt', 'x', '', 0, '0:0:3264:1~0:3:3357:1')")
    m.lua("CONECTADOS[1] = nil; alt = entrar(3, 'Alt', 10); alt.mochila.sitio = 1")
    cid = cartas(m)[0][0]
    m.lua(f"Correo.recoger(alt, {cid}, 'todo'); Correo.recoger(alt, {cid}, 'todo')")
    comprobar("solo uno en la mochila, el otro sigue en la carta", len(cartas(m)[0][2].split(b"\n")) == 1)
    m.lua("alt.mochila.sitio = 8")
    m.lua(f"Correo.recoger(alt, {cid}, '1'); Correo.recoger(alt, {cid}, '1')")
    objs, _ = guardado_de(m, 3)
    comprobar("al final, una espada y una coraza", objs.get(3264) == 1 and objs.get(3357) == 1, repr(objs))
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 10 ----------------------------------------------------------------------------------------------------------------
    caso("10. Devolver y caducar no pierden nada")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Bruno', 'x', '', 50, '0:0:3264:1')")
    m.lua("RELOJ = RELOJ + 1800; CONECTADOS[1] = nil; bruno = entrar(2, 'Bruno', 20)")
    cid = cartas(m)[0][0]
    m.lua(f"Correo.devolver(bruno, {cid})")
    dest, dev = m.db.c.execute("SELECT destinatario, devuelta FROM otmmo_correo").fetchone()
    comprobar("vuelve a Ana, marcada como devuelta", dest == 1 and dev == 1)
    m.lua("RELOJ = RELOJ + 40 * 86400; Correo.caducar()")
    comprobar("una devuelta con adjuntos no caduca", len(cartas(m)) == 1)
    comprobar("se mantiene el total", m.total(15) == inicial)

    # 11 ----------------------------------------------------------------------------------------------------------------
    caso("11. Envíos que no deben salir: oro de más, objeto movido, dos veces el mismo")
    m = nuevo_mundo()
    inicial = m.total(0)
    m.lua("ana = entrar(1, 'Ana', 10)")
    m.lua("Correo.enviar(ana, 'Bruno', 'x', '', 999999, '')")
    m.lua("RELOJ = RELOJ + 10; Correo.enviar(ana, 'Bruno', 'x', '', 0, '0:0:3357:1')")
    m.lua("RELOJ = RELOJ + 10; Correo.enviar(ana, 'Bruno', 'x', '', 0, '0:0:3264:1~0:0:3264:1')")
    m.lua("RELOJ = RELOJ + 10; Correo.enviar(ana, 'Ana', 'x', '', 0, '')")
    comprobar("ninguna carta", cartas(m) == [])
    comprobar("se mantiene el total", m.total(0) == inicial)

    print()
    if FALLOS:
        print(f"{len(FALLOS)} comprobaciones fallan")
        sys.exit(1)
    print("Todo bien.")


if __name__ == "__main__":
    main()
