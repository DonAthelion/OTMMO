-- Simulación de server/scripts/combate/sala_prueba.lua con un motor de mentira: reloj, mapa con dos
-- columnas, un Guardián y un Druida en la sala. Comprueba la rotación de habilidades, la cola de
-- «próximas», los avisos por rol, Muro de Escudos contra el Mazazo y la interrupción de la Maldición.
-- Uso, desde la raíz del repo:
--   docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/sala_prueba_test.lua

-- Constantes del motor: cualquier MAYÚSCULA desconocida vale su propio nombre.
setmetatable(_G, { __index = function(_, k)
	if type(k) == "string" and k:match("^[A-Z][A-Z0-9_]+$") then
		return k
	end
end })
AttrSubId_BloodRageProtector = 7

local reloj = 0
function systemTime() return reloj end
local eventos = {}
function addEvent(fn, ms) eventos[#eventos + 1] = { fn = fn, en = reloj + ms } end
logger = { info = function() end, warn = function() end }

local PosMT = {}
PosMT.__index = PosMT
function Position(x, y, z) return setmetatable({ x = x, y = y, z = z }, PosMT) end
function PosMT:sendMagicEffect() end
function PosMT:toString() return ("(%d,%d,%d)"):format(self.x, self.y, self.z) end

local columnas = { ["1207:1003"] = true, ["1207:1007"] = true }
function Tile(p)
	local tile = {}
	function tile:hasFlag() return columnas[p.x .. ":" .. p.y] == true end
	function tile:hasProperty() return false end
	function tile:getItemById() return nil end
	function tile:getItems()
		if columnas[p.x .. ":" .. p.y] then
			return { { getActionId = function() return 46400 end } }
		end
		return {}
	end
	return tile
end

-- Jugadores: mensajes por opcode y daño recibido.
local opcodes, danios, textos = {}, {}, {}
local criaturas = {}
local function jugador(id, nombre, voc, x, y)
	local p = { id = id, nombre = nombre, voc = voc, pos = Position(x, y, 7), condiciones = {} }
	function p:getId() return self.id end
	function p:getGuid() return self.id end
	function p:getName() return self.nombre end
	function p:getPosition() return self.pos end
	function p:getHealth() return 100 end
	function p:getMaxHealth() return 1000 end
	function p:getVocation() local v = self.voc return { getBaseId = function() return v end } end
	function p:getCondition(t, id, sub) return self.condiciones[sub] end
	function p:sendExtendedOpcode(op, s) opcodes[self.id] = opcodes[self.id] or {} table.insert(opcodes[self.id], s) end
	function p:sendTextMessage(_, s) textos[self.id] = textos[self.id] or {} table.insert(textos[self.id], s) end
	criaturas[id] = p
	return p
end
function Player(id) return criaturas[id] end
function Creature(id) return criaturas[id] end
function doTargetCombatHealth(origen, obj, tipo, min, max)
	danios[#danios + 1] = { quien = obj:getName(), min = -min, max = -max, tipo = tipo }
end

local guardian = jugador(1, "Tanque", 4, 1206, 1005) -- al lado del jefe, expuesto al grito
local druida = jugador(2, "Sanadora", 2, 1209, 1002) -- en la sombra de la columna norte
local enSala = { guardian, druida }

local jefeObj = { id = 9000 }
function jefeObj:getId() return self.id end
function jefeObj:getPosition() return Position(1203, 1005, 7) end
function jefeObj:getTarget() return guardian end
function jefeObj:say() end
function jefeObj:getName() return "Centinela" end
Game = {
	getSpectators = function() return enSala end,
	createMonster = function() criaturas[9000] = jefeObj return jefeObj end,
	createItem = function() return { setActionId = function() end } end,
	createMonsterType = function() return { register = function() end } end,
}
local function registrable()
	local e = {}
	setmetatable(e, { __index = function(_, k) return function() end end })
	return e
end
function TalkAction() return registrable() end
function CreatureEvent() return registrable() end
function MoveEvent() return registrable() end
local onStartup -- el arranque de la sala: se captura para lanzarlo a mano
function GlobalEvent()
	return setmetatable({}, {
		__newindex = function(t, k, v) if k == "onStartup" then onStartup = v end rawset(t, k, v) end,
		__index = function() return function() end end,
	})
end

dofile("server/scripts/combate/linea_vision.lua")
dofile("server/scripts/combate/avisos.lua")
dofile("server/scripts/combate/combate.lua")
dofile("server/scripts/combate/sala_prueba.lua")
onStartup()

-- Reloj: avanza en pasos de 250 ms ejecutando los eventos vencidos (el tick se reprograma con addEvent).
local function correr(hasta)
	while reloj < hasta do
		reloj = reloj + 250
		local pendientes = eventos
		eventos = {}
		for _, e in ipairs(pendientes) do
			if e.en <= reloj then e.fn() else eventos[#eventos + 1] = e end
		end
	end
end
local function cuenta(id, patron)
	local n = 0
	for _, s in ipairs(opcodes[id] or {}) do
		if s:match(patron) then n = n + 1 end
	end
	return n
end

-- 1) Al entrar: 3 barras de próximas en orden: Grito, Mazazo, Maldición.
correr(500)
local barras = {}
for _, s in ipairs(opcodes[1]) do
	local nombre, ms = s:match("^T|%d+|([^|]+)|(%d+)")  -- luego pueden venir |tipo|icono
	if nombre then barras[#barras + 1] = { nombre, tonumber(ms) } end
end
assert(#barras == 3, "3 próximas programadas, hay " .. #barras)
assert(barras[1][1] == "Grito Sepulcral" and barras[2][1] == "Mazazo del Monarca", "orden de la cola")
assert(barras[1][2] < barras[2][2] and barras[2][2] < barras[3][2], "tiempos crecientes")

-- 2) Grito: aviso ESCONDETE a los dos; el Guardián (expuesto) recibe daño, la Druida (a cubierto) no.
correr(6500 + 4250)
assert(cuenta(1, "^A|%d+|ESCONDETE|") == 1 and cuenta(2, "^A|%d+|ESCONDETE|") == 1, "grito avisa a todos")
assert(#danios == 1 and danios[1].quien == "Tanque", "solo el expuesto recibe el grito")
assert(danios[1].min == 250 and danios[1].max == 350, "grito: 25-35 % de 1000")
-- Al empezar la habilidad se programó otra: siguen 3 barras pendientes de verse (se mandó una nueva T).
assert(cuenta(1, "^T|") == 4, "se repuso la cola: " .. cuenta(1, "^T|"))

-- 3) Mazazo con Muro activo: ¡DEFIÉNDETE! solo al objetivo (el Guardián); la Druida ve la alerta secundaria.
guardian.condiciones[AttrSubId_BloodRageProtector] = true
correr(reloj + 6000 + 3250)
assert(cuenta(1, "^A|%d+|DEFIENDETE|") == 1, "el objetivo ve ¡DEFIÉNDETE!")
assert(cuenta(2, "^A|%d+|DEFIENDETE|") == 0 and cuenta(2, "^S|%d+|Mazazo del Monarca sobre Tanque|") == 1, "los demás ven la secundaria")
local m = danios[#danios]
assert(m.quien == "Tanque" and m.min == 450 and m.max == 550, "mazazo con muro: el motor reduce, el script no duplica")
guardian.condiciones[AttrSubId_BloodRageProtector] = nil

-- 4) Maldición: ¡INTERRUMPE! al tanque; la Druida ve «prepara curación». Golpe Aturdidor la corta.
local antes = #danios
correr(reloj + 6000 + 1000)
assert(cuenta(1, "^A|%d+|INTERRUMPE|") == 1, "el tanque ve ¡INTERRUMPE!")
assert(cuenta(2, "^S|%d+|Maldici") == 1, "la sanadora ve la alerta secundaria")
assert(Combate.interrumpir(jefeObj, guardian) == true, "el Golpe Aturdidor interrumpe")
correr(reloj + 3000)
assert(#danios == antes, "interrumpida: no hace daño")
assert(Combate.interrumpir(jefeObj, guardian) == false, "fuera de la canalización no hay nada que cortar")

-- 5) Siguiente vuelta: la Maldición sin interrumpir daña a todos (20-25 %).
correr(reloj + 2 * (6000 + 4000) + 6000 + 3500 + 500)
local ultimos = {}
for i = #danios - 1, #danios do ultimos[#ultimos + 1] = danios[i] end
assert(ultimos[1].min == 200 and ultimos[2].min == 200, "maldición no interrumpida: daña a los dos")

-- 6) El Grito no admite defensas: con Muro activo, el factor anula la reducción del motor (×2).
guardian.condiciones[AttrSubId_BloodRageProtector] = true
local f = Combate.factor(guardian, {})
assert(f == 2, "imparable con muro: factor 2")
local f2, usada = Combate.factor(guardian, { "muro" })
assert(f2 == 1 and usada == "Muro de Escudos", "defendible con muro")
assert(Combate.rol(guardian) == "tanque" and Combate.rol(druida) == "sanador", "roles por vocación base")

-- 7) La sala se vacía: todo cancelado y vuelta a ESPERA (llegan las C de las barras pendientes).
enSala = {}
local cAntes = cuenta(1, "^C|")
correr(reloj + 500)
assert(cuenta(1, "^C|") >= cAntes + 3, "al vaciarse, se cancelan las próximas")
print("sala_prueba: todas las pruebas pasan")
