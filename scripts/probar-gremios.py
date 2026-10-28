#!/usr/bin/env python3
"""Arnés de pruebas de los gremios (server/scripts/gremios/) sin servidor: Lua real (lupa) sobre MariaDB de verdad.

Crea una base de datos de pruebas con el esquema de Canary (con su disparador oncreate_guilds) y simula del motor
lo que usan los scripts: jugadores conectados por nombre y por guid, Game.getOfflinePlayer (por guid o por nombre,
con la comparación de MariaDB) y la carga del gremio en memoria como IOLoginDataLoad::loadPlayerGuild. El Registrador
se prueba hablando con él (el callback por defecto del NpcHandler) y la ventana G con los opcodes.

    pip install lupa pymysql
    python3 scripts/probar-gremios.py --esquema server/canary/schema.sql [--host ... --usuario ... --clave ...]

Necesita permiso para crear y borrar la base de datos de pruebas (por defecto `otmmo_pruebas_gremios`).
"""
import argparse
import os
import sys

import lupa
import pymysql
from pymysql.converters import escape_string

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GREMIOS = os.path.join(RAIZ, "server", "scripts", "gremios", "gremios.lua")
REGISTRADOR = os.path.join(RAIZ, "server", "scripts", "gremios", "registrador.lua")

MOTOR = r"""
MESSAGE_EVENT_ADVANCE, MESSAGE_TRADE, CONST_ME_FIREWORK_YELLOW = 1, 2, 3
MESSAGE_GREET, MESSAGE_FAREWELL, MESSAGE_WALKAWAY = 1, 2, 3
CALLBACK_REMOVE_INTERACTION, CALLBACK_MESSAGE_DEFAULT = 1, 2
unpack = unpack or table.unpack
logger = { info = function() end, warn = function(...) AVISOS[#AVISOS + 1] = select(1, ...) end, error = function() end }
AVISOS = {}
OPCODES = {}   -- [nombre] = { ... } lo que recibe cada cliente
MENSAJES = {}  -- [nombre] = { ... } mensajes de texto
DICHO = {}     -- lo que dice el NPC
COLA = {}      -- addEvent

function addEvent(f, ms, ...)
	COLA[#COLA + 1] = { f = f, args = { ... } }
end
function pasar()
	while #COLA > 0 do
		local e = table.remove(COLA, 1)
		e.f(unpack(e.args))
	end
end

local function pos(x, y, z)
	local p = { x = x, y = y, z = z }
	p.getDistance = function(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
	p.sendMagicEffect = function() end
	p.toString = function(a) return ("(%d, %d, %d)"):format(a.x, a.y, a.z) end
	return p
end
Position = pos
Tile = function() return { getGround = function() return true end } end

-- -- Gremios en memoria (g_game.guilds) ------------------------------------------------------------------------
GREMIOS_MEM = {}
local Gremio = {}
Gremio.__index = Gremio
function Gremio:getId() return self.id end
function Gremio:getName() return self.nombre end
function Gremio:setMotd(t) self.motd = t end
function Gremio:getMotd() return self.motd end
function Gremio:rangoPorNivel(n) for _, r in ipairs(self.rangos) do if r.level == n then return r end end end
function Gremio:rangoPorId(id) for _, r in ipairs(self.rangos) do if r.id == id then return r end end end
function Guild(id) return GREMIOS_MEM[id] end

local function cargarGremio(gid) -- IOGuild::loadGuild
	local fila = consultar("SELECT name FROM guilds WHERE id = " .. gid)[1]
	if not fila then return nil end
	local g = setmetatable({ id = gid, nombre = fila.name, rangos = {}, motd = "" }, Gremio)
	for _, r in ipairs(consultar("SELECT id, name, level FROM guild_ranks WHERE guild_id = " .. gid)) do
		g.rangos[#g.rangos + 1] = { id = r.id, name = r.name, level = r.level }
	end
	GREMIOS_MEM[gid] = g
	return g
end

-- -- Jugadores --------------------------------------------------------------------------------------------------
local Jugador = {}
Jugador.__index = Jugador
CONECTADOS = {} -- [guid]

local function cargarJugador(fila, enLinea) -- IOLoginData::loadPlayer (lo que importa aquí)
	local p = setmetatable({ guid = fila.id, nombre = fila.name, cuenta = fila.account_id, nivel = fila.level,
		voc = fila.vocation, banco = fila.balance, oro = 0, enLinea = enLinea }, Jugador)
	local m = consultar("SELECT guild_id, rank_id FROM guild_membership WHERE player_id = " .. p.guid)[1]
	if m then -- IOLoginDataLoad::loadPlayerGuild
		local g = GREMIOS_MEM[m.guild_id] or cargarGremio(m.guild_id)
		p.gremio = g
		p.rango = g and g:rangoPorId(m.rank_id)
	end
	return p
end

function entrar(nombre, oro)
	local fila = consultar("SELECT * FROM players WHERE name = " .. db.escapeString(nombre))[1]
	local p = cargarJugador(fila, true)
	p.oro = oro or 0
	CONECTADOS[p.guid] = p
	OPCODES[p.nombre], MENSAJES[p.nombre] = OPCODES[p.nombre] or {}, MENSAJES[p.nombre] or {}
	EVENTOS.GremiosLogin.onLogin(p)
	return p
end

function salir(p)
	EVENTOS.GremiosLogout.onLogout(p)
	CONECTADOS[p.guid] = nil
end

function Player(x)
	if type(x) == "number" then return CONECTADOS[x] end
	if type(x) == "table" then return x end
	for _, p in pairs(CONECTADOS) do
		if p.nombre:lower() == tostring(x):lower() then return p end -- mappedPlayerNames: exacto en minúsculas
	end
	return nil
end

Game = {}
function Game.getOfflinePlayer(x)
	local enLinea = Player(x)
	if enLinea then return enLinea end
	local sql = type(x) == "number" and ("SELECT * FROM players WHERE id = " .. x)
		or ("SELECT * FROM players WHERE name = " .. db.escapeString(x)) -- la BD compara como MariaDB
	local fila = consultar(sql)[1]
	return fila and cargarJugador(fila, false) or nil
end
function Game.createNpcType() return { register = function() end } end
function Game.createNpc() return true end

function Jugador:getGuid() return self.guid end
function Jugador:getId() return self.guid end
function Jugador:getName() return self.nombre end
function Jugador:getLevel() return self.nivel end
function Jugador:getVocation() local v = self.voc return { getId = function() return v end } end
function Jugador:getAccountId() return self.cuenta end
function Jugador:getMoney() return self.oro end
function Jugador:removeMoney(n) if self.oro < n then return false end self.oro = self.oro - n return true end
function Jugador:getBankBalance() return self.banco end
function Jugador:setBankBalance(n) self.banco = n end
function Jugador:getPosition() return pos(1575, 1373, 6) end
function Jugador:registerEvent() end
function Jugador:sendTextMessage(_, t) local l = MENSAJES[self.nombre] l[#l + 1] = t end
function Jugador:sendExtendedOpcode(_, t) local l = OPCODES[self.nombre] l[#l + 1] = t end
function Jugador:getGuild() return self.gremio end
function Jugador:setGuild(g) self.gremio = g; self.rango = nil end
function Jugador:setGuildLevel(n)
	if not self.gremio then return nil end
	local r = self.gremio:rangoPorNivel(n)
	if not r then return false end
	self.rango = r
	return true
end
function Jugador:mirar() -- Player::getDescription: «... <rango> of the <gremio>»
	return self.rango and self.gremio and (self.rango.name .. " of the " .. self.gremio.nombre) or ""
end

-- -- NPC --------------------------------------------------------------------------------------------------------
KeywordHandler = { new = function() return { addKeyword = function() end } end }
NPC = {}
NpcHandler = { new = function()
	local h = { callbacks = {} }
	function h:setMessage() end
	function h:setCallback(t, f) self.callbacks[t] = f end
	function h:addModule() end
	function h:checkInteraction() return true end
	function h:say(t) DICHO[#DICHO + 1] = t end
	NPC.handler = h
	return h
end }
FocusModule = { new = function() return {} end }
function hablar(p, texto)
	DICHO = {}
	NPC.handler.callbacks[CALLBACK_MESSAGE_DEFAULT]({ getPosition = function() return pos(1575, 1372, 6) end }, p, 1, texto)
	return table.concat(DICHO, " / ")
end

-- -- Eventos ----------------------------------------------------------------------------------------------------
EVENTOS = {}
local function evento(nombre)
	local e = { nombre = nombre }
	e.register = function() EVENTOS[nombre] = e end
	return e
end
CreatureEvent = evento
GlobalEvent = evento
"""


class Base:
    def __init__(self, a):
        self.nombre = a.base
        raiz = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, charset="utf8mb4", autocommit=True)
        with raiz.cursor() as c:
            c.execute(f"DROP DATABASE IF EXISTS `{self.nombre}`")
            c.execute(f"CREATE DATABASE `{self.nombre}` CHARACTER SET utf8mb4")
        raiz.close()
        # use_unicode=False: los textos van y vienen como bytes, como en Canary
        self.c = pymysql.connect(host=a.host, user=a.usuario, password=a.clave, database=self.nombre, charset="utf8mb4",
                                 autocommit=True, use_unicode=False, client_flag=pymysql.constants.CLIENT.MULTI_STATEMENTS)
        esquema = open(a.esquema, encoding="utf-8").read()
        # DELIMITER es del cliente mysql: los disparadores van de uno en uno
        bloques, actual, delim = [], [], ";"
        for linea in esquema.splitlines():
            if linea.strip().startswith("DELIMITER"):
                delim = linea.split()[1]
                continue
            actual.append(linea)
            if linea.rstrip().endswith(delim):
                texto = "\n".join(actual).rstrip()
                bloques.append(texto[: -len(delim)])
                actual = []
        with self.c.cursor() as c:
            for b in bloques:
                if b.strip():
                    c.execute(b)
        self.res, self.sig, self.ultimo = {}, 1, 0

    def query(self, sql):
        try:
            with self.c.cursor() as c:
                c.execute(sql.encode("latin-1"))
                self.ultimo = c.lastrowid
            return True
        except pymysql.MySQLError as e:
            ERRORES_SQL.append((sql, str(e)))
            return False

    def filas(self, sql):
        with self.c.cursor(pymysql.cursors.DictCursor) as c:
            c.execute(sql.encode("latin-1"))
            filas = c.fetchall()
        def lua(v):
            return v.decode("latin-1") if isinstance(v, bytes) else v
        return [{(k.decode() if isinstance(k, bytes) else k): lua(v) for k, v in f.items()} for f in filas]

    def store(self, sql):
        try:
            filas = self.filas(sql)
        except pymysql.MySQLError as e:
            ERRORES_SQL.append((sql, str(e)))
            return False
        if not filas:
            return False
        r = self.sig
        self.sig += 1
        self.res[r] = [filas, 0]
        return r


ERRORES_SQL = []
FALLOS = []


def comprobar(nombre, cond, extra=""):
    print(("  ok   " if cond else "  MAL  ") + nombre + (f"  ({extra})" if extra and not cond else ""))
    if not cond:
        FALLOS.append(nombre)


def u(s):
    """Texto de Lua (bytes como latin-1) → str UTF-8 para comparar."""
    return s.encode("latin-1").decode("utf-8") if s is not None else None


def cp(s):
    """Lo que se espera ver en el cliente (cp1252) en forma de cadena de Lua."""
    return s.encode("cp1252").decode("latin-1")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--esquema", default=os.path.join(RAIZ, "server", "canary", "schema.sql"))
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--usuario", default=os.environ.get("USER_DB", "root"))
    ap.add_argument("--clave", default=os.environ.get("CLAVE_DB", ""))
    ap.add_argument("--base", default="otmmo_pruebas_gremios")
    a = ap.parse_args()

    base = Base(a)
    L = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
    g = L.globals()
    g.db = L.table_from({
        "query": lambda sql: base.query(sql),
        "storeQuery": lambda sql: base.store(sql),
        "escapeString": lambda s: "'" + escape_string(s) + "'",
        "lastInsertId": lambda: base.ultimo,
    })
    def valor(r, col, num):
        filas, i = base.res[r]
        v = filas[i].get(col)
        if num:
            return int(v) if v is not None else 0
        return "" if v is None else str(v)
    g.Result = L.table_from({
        "getNumber": lambda r, c: valor(r, c, True), "getString": lambda r, c: valor(r, c, False),
        "next": lambda r: (base.res[r].__setitem__(1, base.res[r][1] + 1) or base.res[r][1] < len(base.res[r][0])),
        "free": lambda r: base.res.pop(r, None),
    })
    g.consultar = lambda sql: L.table_from([L.table_from(f) for f in base.filas(sql)])
    L.execute(MOTOR)
    for ruta in (REGISTRADOR, GREMIOS):  # Canary no garantiza el orden: el registrador va primero a propósito
        L.execute(open(ruta, encoding="utf-8").read().encode("utf-8").decode("latin-1"))
    L.eval("EVENTOS.GremiosArranque.onStartup")()

    personajes = [("Ana", 11, 25), ("Bruno", 12, 30), ("Carla", 13, 22), ("Dario", 14, 10), ("Elena", 15, 40), ("Fede", 11, 12)]  # la 1 es la de ejemplo de Canary
    with base.c.cursor() as c:
        for cuenta in sorted({p[1] for p in personajes}):
            c.execute("INSERT INTO accounts (id, name, password, email) VALUES (%s, %s, '', %s)", (cuenta, f"c{cuenta}", f"c{cuenta}@x"))
        for nombre, cuenta, nivel in personajes:
            c.execute("INSERT INTO players (name, account_id, level, vocation, conditions, balance) VALUES (%s, %s, %s, 4, '', 1000)",
                      (nombre, cuenta, nivel))

    G = g.Gremios
    def jug(n, oro=0):
        return L.eval("entrar")(n, oro)
    def op(p, texto):
        L.eval("EVENTOS.GremiosOpcode.onExtendedOpcode")(p, 140, texto)
        L.eval("pasar")()
    def ultimo(p, prefijo):
        l = [x for x in g.OPCODES[p.nombre].values() if x.startswith(prefijo)]
        return l[-1] if l else None
    def aviso(p):
        m = ultimo(p, "M|")
        return u(m[2:].encode("latin-1").decode("cp1252").encode("utf-8").decode("latin-1")) if m else None
    def fila(sql):
        r = base.filas(sql)
        return r[0] if r else None
    hablar = L.eval("hablar")

    # 1 -----------------------------------------------------------------------------------------------------------------
    print("1. Fundar con el Registrador: acta, dos firmas de otras cuentas y cobro")
    ana, bruno, carla, fede = jug("Ana", 4500), jug("Bruno"), jug("Carla"), jug("Fede")
    t = hablar(ana, "fundar")
    comprobar("pide el nombre", "llamar" in t)
    t = hablar(ana, "Los Faroleros")
    comprobar("anota el acta", "Faroleros" in t, t)
    hablar(fede, "firmar"); t = hablar(fede, "si")
    comprobar("Fede, de la misma cuenta que Ana, no puede firmar", "misma cuenta" in t, t)
    comprobar("todavía no hay gremio", fila("SELECT COUNT(*) AS n FROM guilds")["n"] == 0)
    t = hablar(bruno, "firmar"); t = hablar(bruno, "sí")
    comprobar("primera firma", "Falta 1" in t, t)
    t = hablar(carla, "firmar"); t = hablar(carla, "si")
    comprobar("segunda firma: fundado", "ya figura en el registro" in t, t)
    L.eval("pasar")()
    gr = fila("SELECT * FROM guilds WHERE name = 'Los Faroleros'")
    comprobar("el gremio está en la BD", gr is not None)
    gid = gr["id"]
    comprobar("cobra 5000: 4500 de la mochila y 500 del banco", ana.oro == 0 and ana.banco == 500, f"oro {ana.oro} banco {ana.banco}")
    rangos = base.filas(f"SELECT r.level, r.name, x.nombre, x.permisos FROM guild_ranks r LEFT JOIN otmmo_gremio_rangos x ON x.rank_id = r.id WHERE r.guild_id = {gid} ORDER BY r.level DESC")
    comprobar("4 rangos", [r["level"] for r in rangos] == [3, 2, 1, 0], repr(rangos))
    comprobar("guild_ranks.name sin tildes (lo usa el motor)", rangos[0]["name"] == "Lider", repr(rangos[0]))
    comprobar("nombre con tildes en otmmo_gremio_rangos", u(rangos[0]["nombre"]) == "Líder", repr(rangos[0]))
    comprobar("permisos iniciales", [r["permisos"] for r in rangos] == [15, 11, 0, 0])
    niveles = {f["name"]: f["level"] for f in base.filas(f"SELECT p.name, r.level FROM guild_membership m JOIN players p ON p.id = m.player_id JOIN guild_ranks r ON r.id = m.rank_id WHERE m.guild_id = {gid}")}
    comprobar("Ana líder, Bruno y Carla oficiales", niveles == {"Ana": 3, "Bruno": 2, "Carla": 2}, repr(niveles))
    comprobar("el gremio está cargado en memoria", g.GREMIOS_MEM[gid] is not None)
    comprobar("los tres enganchados al gremio del motor", all(p.gremio is not None for p in (ana, bruno, carla)))
    comprobar("al mirar a Ana: «Lider of the Los Faroleros»", ana.mirar(ana) == "Lider of the Los Faroleros", ana.mirar(ana))
    comprobar("los tres reciben «K» (abrir canal)", all(ultimo(p, "K") for p in (ana, bruno, carla)))
    v = ultimo(ana, "G|")
    comprobar("la ventana G recibe «Líder» en cp1252", cp("Líder") in v, v[:80])

    # 2 -----------------------------------------------------------------------------------------------------------------
    print("2. Invitar, aceptar y permisos")
    dario = jug("Dario")
    op(dario, "V|Elena")
    comprobar("sin gremio no se puede invitar (se le manda «N»)", ultimo(dario, "N|") is not None)
    op(carla, "V|Dario")
    comprobar("un oficial invita", aviso(carla) == "Invitación enviada a Dario.", aviso(carla))
    comprobar("Dario ve la invitación", f"{gid}^Los Faroleros" in (ultimo(dario, "N|") or ""))
    op(dario, f"A|{gid}")
    comprobar("Dario entra como Recluta", fila(f"SELECT r.level FROM guild_membership m JOIN guild_ranks r ON r.id = m.rank_id WHERE m.player_id = {dario.guid}")["level"] == 0)
    comprobar("y queda en el gremio del motor", dario.gremio is not None and dario.rango.level == 0)
    op(dario, "V|Elena")
    comprobar("un Recluta no puede invitar", aviso(dario) == "Tu rango no puede invitar.", aviso(dario))
    op(dario, "X|Carla")
    comprobar("ni expulsar", aviso(dario) == "Tu rango no puede expulsar.")
    op(carla, f"V|Ana")
    comprobar("no se invita a quien ya tiene gremio", "ya pertenece" in aviso(carla))

    # 3 -----------------------------------------------------------------------------------------------------------------
    print("3. Rangos: cambiar, renombrar con tildes y no dar permisos que no se tienen")
    r = {x["level"]: x["id"] for x in base.filas(f"SELECT id, level FROM guild_ranks WHERE guild_id = {gid}")}
    op(carla, f"R|Dario^{r[1]}")
    comprobar("un oficial (sin permiso de rangos) no cambia rangos", aviso(carla) == "Tu rango no puede cambiar rangos.", aviso(carla))
    op(ana, f"R|Dario^{r[1]}")
    comprobar("la líder pasa a Dario a Miembro", dario.rango.level == 1, aviso(ana))
    op(ana, f"E|{r[2]}^{cp('Capitán')}^15")
    nombres = fila(f"SELECT r.name, x.nombre, x.permisos FROM guild_ranks r JOIN otmmo_gremio_rangos x ON x.rank_id = r.id WHERE r.id = {r[2]}")
    comprobar("renombrar: «Capitan» para el motor y «Capitán» para mostrar", nombres["name"] == "Capitan" and u(nombres["nombre"]) == "Capitán", repr(nombres))
    comprobar("permisos guardados", nombres["permisos"] == 15)
    op(bruno, f"E|{r[1]}^Socio^15")
    comprobar("Capitán (ahora con todos los permisos) edita Miembro", u(fila(f"SELECT nombre FROM otmmo_gremio_rangos WHERE rank_id = {r[1]}")["nombre"]) == "Socio", aviso(bruno))
    op(ana, f"E|{r[2]}^Oficial^3")
    op(bruno, f"E|{r[1]}^Socio^15")
    comprobar("con permisos 1+2, no puede editar rangos", aviso(bruno) == "Tu rango no puede editar rangos.", aviso(bruno))
    op(ana, f"E|{r[2]}^Oficial^7")
    op(bruno, f"E|{r[1]}^Socio^15")
    per = fila(f"SELECT permisos FROM otmmo_gremio_rangos WHERE rank_id = {r[1]}")["permisos"]
    comprobar("nadie da permisos que no tiene (pide 15, tiene 7: queda 7)", per == 7, per)
    op(bruno, f"E|{r[3]}^Jefa^15")
    comprobar("no se edita un rango igual o superior", "por debajo" in aviso(bruno), aviso(bruno))
    op(ana, f"E|{r[0]}^{cp('Socio')}^0")
    comprobar("dos rangos no se llaman igual", aviso(ana) == "Ya hay un rango con ese nombre.", aviso(ana))

    # 4 -----------------------------------------------------------------------------------------------------------------
    print("4. Carta, expulsar, ceder el liderazgo y salir")
    op(bruno, f"C|{cp('Reunión el sábado')}")
    comprobar("sin el permiso de carta (Oficial quedó en 7) no se escribe", aviso(bruno) == "Tu rango no puede escribir la carta.", aviso(bruno))
    op(ana, f"C|{cp('Reunión el sábado en la Ciudad Alta')}")
    comprobar("carta en UTF-8 en la BD", u(fila(f"SELECT motd FROM guilds WHERE id = {gid}")["motd"]) == "Reunión el sábado en la Ciudad Alta")
    comprobar("y en cp1252 en el motor (canal)", g.GREMIOS_MEM[gid].motd == cp("Reunión el sábado en la Ciudad Alta"))
    op(bruno, "X|Ana")
    comprobar("no se expulsa a un rango superior", "por debajo" in aviso(bruno))
    op(bruno, "X|Dario")
    L.eval("pasar")()
    comprobar("Bruno expulsa a Dario", fila(f"SELECT 1 AS x FROM guild_membership WHERE player_id = {dario.guid}") is None)
    comprobar("Dario recibe «S» (cerrar canal) y sale del gremio del motor", ultimo(dario, "S") is not None and dario.gremio is None)
    op(ana, "L")
    comprobar("la líder no sale sin ceder", aviso(ana) == "Cede el liderazgo a otro miembro antes de salir.")
    op(ana, f"R|Carla^{r[3]}")
    comprobar("Ana cede a Carla", fila(f"SELECT ownerid FROM guilds WHERE id = {gid}")["ownerid"] == carla.guid and carla.rango.level == 3 and ana.rango.level == 2, aviso(ana))
    op(ana, "L")
    L.eval("pasar")()
    comprobar("Ana sale", fila(f"SELECT 1 AS x FROM guild_membership WHERE player_id = {ana.guid}") is None and ana.gremio is None)

    # 5 -----------------------------------------------------------------------------------------------------------------
    print("5. Gremio cargado con todos conectados y al volver a entrar")
    L.eval("salir")(bruno)
    L.eval("pasar")()
    bruno = jug("Bruno")
    L.eval("pasar")()
    comprobar("al volver, Bruno está en el gremio con su rango", bruno.gremio is not None and bruno.rango.level == 2)
    comprobar("la carta del canal se lee de la BD al entrar", g.GREMIOS_MEM[gid].motd == cp("Reunión el sábado en la Ciudad Alta"))

    # 6 -----------------------------------------------------------------------------------------------------------------
    print("6. Disolver y nombre repetido")
    op(carla, f"R|Bruno^{r[3]}")
    op(carla, "L")
    op(bruno, "L")
    L.eval("pasar")()
    comprobar("el último en salir disuelve el gremio (cascada)", fila(f"SELECT 1 AS x FROM guilds WHERE id = {gid}") is None
              and fila(f"SELECT COUNT(*) AS n FROM guild_ranks WHERE guild_id = {gid}")["n"] == 0
              and fila("SELECT COUNT(*) AS n FROM otmmo_gremio_rangos")["n"] == 0)
    elena = jug("Elena", 5000)
    with base.c.cursor() as c:
        c.execute("INSERT INTO guilds (name, ownerid, creationdata) VALUES ('Los Duplicados', %s, 0)", (fede.guid,))
    t = hablar(elena, "fundar Los Duplicados")
    comprobar("no abre acta con un nombre ya registrado", "ya está registrado" in t, t)
    t = hablar(elena, "fundar Los Duplicados")
    comprobar("repetir «fundar X» mientras pide el nombre no toma «Fundar X» como nombre", "ya está registrado" in t, t)
    hablar(elena, "cancelar")
    hablar(elena, "fundar Otros Nombres")
    with base.c.cursor() as c:  # alguien lo registra a mano mientras el acta está abierta
        c.execute("INSERT INTO guilds (name, ownerid, creationdata) VALUES ('Otros Nombres', %s, 0)", (dario.guid,))
    hablar(ana, "firmar"); hablar(ana, "si")
    hablar(bruno, "firmar"); t = hablar(bruno, "si")
    comprobar("al cerrar, ve que el nombre ya está y no cobra", "ya figura en el registro. Rompo" in t and elena.oro == 5000, t)
    otros = fila("SELECT id FROM guilds WHERE name = 'Otros Nombres'")["id"]
    comprobar("y no mete a nadie en el gremio de otro", fila(f"SELECT COUNT(*) AS n FROM guild_membership WHERE guild_id = {otros}")["n"] == 0)

    print()
    if ERRORES_SQL:
        print("Errores de SQL:")
        for sql, e in ERRORES_SQL:
            print("  ", e, "<-", sql[:160])
    if FALLOS or ERRORES_SQL:
        print(f"{len(FALLOS)} comprobaciones fallan, {len(ERRORES_SQL)} errores de SQL")
        sys.exit(1)
    print("Todo bien.")
    with base.c.cursor() as c:
        c.execute(f"DROP DATABASE `{base.nombre}`")


if __name__ == "__main__":
    main()
