-- Piedra de Hogar (como la Hearthstone de WoW): 10 s de carga y vuelves a tu hogar. Moverte o recibir daño la
-- interrumpe; se recarga en 15 min. Solo en la isla (no en dungeons, expediciones ni salas de jefe) y fuera de combate.
-- El hogar es el templo de Vigilia hasta que un posadero (Brann, Aldo, Hilde) te lo cambia: «hogar». Si la pierdes, el
-- posadero te da otra: «piedra». Todos la reciben al entrar (kit y personajes viejos).
-- Objeto: el «charged ghost charm» de Tibia (8827, un orbe que brilla), renombrado en items.xml (scripts/generar-items.py).
-- Hasta el 22-oct era la «blank rune» (3147): quien la lleve recibe la nueva al entrar.

Hogar = {}

local PIEDRA, PIEDRA_VIEJA = 8827, 3147
local CARGA = 10 * 1000
local RECARGA = 15 * 60
local ST_HOGAR, ST_USO, ST_DADA = 47200, 47201, 47202
-- ponytail: caja de la isla (rehacer_vigilia.mts); Cripta, Fortaleza, sala y Tierras Grises quedan fuera.
-- Si se abren áreas nuevas fuera de la caja, añadir su caja aquí.
local ISLA = { { 1100, 1260, 1640, 1520 }, { 1330, 1040, 1700, 1262 }, { 1222, 1480, 1580, 2210 }, { 820, 1660, 1250, 2225 }, { 850, 2195, 1420, 3015 }, { 100, 2580, 556, 3030 }, { 2030, 1250, 2560, 1740 }, { 1180, 260, 1780, 880 }, { 560, 260, 1179, 880 }, { 1781, 300, 2390, 880 } } -- isla · Tierras Altas y su mina · Marismas de Cenagal con su tramo de tránsito y su cueva (construir_cenagal.mts + mover_cenagal.mts, dy 450) · Costa de las Campanas con la Senda del Salinero y el Puente de los Raqueros (construir_costa.mts) · Cicatriz de Vidrio con el Camino del Faro Caído y el del Muelle (construir_cicatriz.mts) · Isla de la Raíz Antigua (construir_raiz.mts) · Bóvedas de Micelio (construir_micelio.mts) · Mesetas del Viento Roto (construir_mesetas.mts) · Ruinas de Ardamar (construir_ardamar.mts) · Umbral de Brasa (construir_umbral.mts)

-- 1 = templo del pueblo del jugador; el resto, posadas (posadero = nombre del NPC que la ofrece)
Hogar.LUGARES = {
	{ nombre = "el templo de Vigilia" },
	{ nombre = "la taberna del Faro", pos = Position(1567, 1420, 7), posadero = "Brann" },
	{ nombre = "la posada del Molino", pos = Position(1387, 1383, 7), posadero = "Aldo" },
	{ nombre = "la posada de Fuerte Brasa", pos = Position(1485, 1219, 7), posadero = "Hilde" }, -- Tierras Altas
	{ nombre = "La Garza Tersa, en Juncobruma", pos = Position(1381, 1988, 7), posadero = "Sabela" }, -- Marismas de Cenagal (CenagalPlano.hogar)
	{ nombre = "La Campana Rota, en Salmuera", pos = Position(977, 1971, 7), posadero = "Celia" }, -- Costa de las Campanas (CostaPlano.hogar)
	{ nombre = "El Martillo Tibio, en Hollín Alto", pos = Position(1076, 2712, 7), posadero = "Orsa" }, -- Cicatriz de Vidrio (CicatrizPlano.hogar)
	{ nombre = "El Tronco Verde, en Raízpuerto", pos = Position(458, 2850, 7), posadero = "Aralia" }, -- Isla de la Raíz Antigua (RaizPlano.hogar), hogar n.º 8
	{ nombre = "La Última Seta, en Candela Baja", pos = Position(2148, 1485, 7), posadero = "Zula" }, -- Bóvedas de Micelio (MicelioPlano.hogar), hogar n.º 9
	{ nombre = "El Escudo Torcido, en Rocavento", pos = Position(1458, 640, 7), posadero = "Berta" }, -- Mesetas del Viento Roto (MesetasPlano.hogar), hogar n.º 10
	{ nombre = "La Corona Caída, en Puerta Vieja", pos = Position(872, 678, 7), posadero = "Leonor" }, -- Ruinas de Ardamar (ArdamarPlano.hogar), hogar n.º 11
	{ nombre = "La Vigía, en la Guardia de la Grieta", pos = Position(2017, 643, 7), posadero = "Brigida" }, -- Umbral de Brasa (UmbralPlano.hogar), hogar n.º 12
}

local function enIsla(p)
	for _, c in ipairs(ISLA) do
		if p.x >= c[1] and p.y >= c[2] and p.x <= c[3] and p.y <= c[4] then
			return true
		end
	end
	return false
end

-- El «en combate» de Canary dura pzLocked (60 s) tras cada golpe; aquí basta con 10 s sin pelear (como WoW).
local function enCombate(player)
	if player:isPzLocked() then
		return true
	end
	local c = player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT)
	return c ~= nil and c:getTicks() > configManager.getNumber(configKeys.PZ_LOCKED) - 10000
end

Hogar.enIsla, Hogar.enCombate = enIsla, enCombate -- también los usa el buscador de grupo (buscador.lua)

local function lugar(player)
	return Hogar.LUGARES[player:getStorageValue(ST_HOGAR)] or Hogar.LUGARES[1]
end

local function destino(player)
	return lugar(player).pos or player:getTown():getTemplePosition()
end

function Hogar.fijar(player, posadero)
	for i, l in ipairs(Hogar.LUGARES) do
		if l.posadero == posadero then
			player:setStorageValue(ST_HOGAR, i)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			return l.nombre
		end
	end
end

-- Da una piedra si no lleva ninguna. Devuelve true si se la dio.
function Hogar.darPiedra(player)
	if player:getItemCount(PIEDRA) > 0 then
		return false
	end
	local item = Game.createItem(PIEDRA, 1)
	if player:addItemEx(item, false) == RETURNVALUE_NOERROR then
		return true
	end
	local buzon = player:getInbox() -- el buzón solo acepta con FLAG_NOLIMIT (inbox.cpp)
	return buzon ~= nil and buzon:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR
end

-- Durante la carga, un anillo de luz dorada gira alrededor del personaje y el centro destella cada dos vueltas
-- (efectos elegidos viéndolos en el cliente el 22-oct; las chispas blancas parecían grietas sobre el mármol).
local ANILLO = { { 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 } }
local function anillo(pid, paso)
	local p = Player(pid)
	if not p or not Lanzamiento.cargando(p) then
		return
	end
	local pos = p:getPosition()
	local d = ANILLO[paso % #ANILLO + 1]
	Position(pos.x + d[1], pos.y + d[2], pos.z):sendMagicEffect(CONST_ME_YELLOW_RINGS)
	if paso % (2 * #ANILLO) == 0 then
		pos:sendMagicEffect(CONST_ME_HOLYAREA)
	end
	addEvent(anillo, 160, pid, paso + 1)
end

local piedra = Action()
function piedra.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local falta = player:getStorageValue(ST_USO) + RECARGA - os.time()
	if falta > 0 then
		player:sendCancelMessage(("La Piedra de Hogar se recarga: faltan %d min."):format(math.ceil(falta / 60)))
		return true
	end
	if enCombate(player) then
		player:sendCancelMessage("No puedes usarla en combate.")
		return true
	end
	if not enIsla(player:getPosition()) then
		player:sendCancelMessage("Aqui la piedra no responde. Sal primero por donde entraste.")
		return true
	end
	local ok = Lanzamiento.iniciar(player, nil, 0, "Piedra de Hogar", CARGA, function(p)
		p:setStorageValue(ST_USO, os.time())
		p:getPosition():sendMagicEffect(CONST_ME_PIXIE_GOING)
		p:teleportTo(destino(p))
		p:getPosition():sendMagicEffect(CONST_ME_PIXIE_COMING)
		p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Vuelves a " .. lugar(p).nombre .. ".")
	end, { danio = true })
	if ok then
		anillo(player:getId(), 0)
	end
	return true
end
piedra:id(PIEDRA)
piedra:register()

-- Un segundo después del login: a un personaje nuevo, send_first_items.lua le da antes la mochila.
local function entregar(playerId)
	local player = Player(playerId)
	if not player then
		return
	end
	local viejas = player:getItemCount(PIEDRA_VIEJA)
	if viejas > 0 then
		player:removeItem(PIEDRA_VIEJA, viejas)
		if Hogar.darPiedra(player) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Tu Piedra de Hogar ahora brilla: es la misma, con otro aspecto.")
		end
	end
	if player:getStorageValue(ST_DADA) >= 1 then
		return
	end
	player:setStorageValue(ST_DADA, 1)
	if Hogar.darPiedra(player) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Tienes una Piedra de Hogar: usala para volver al templo. Brann y Aldo pueden cambiar tu hogar.")
	end
end

local entrega = CreatureEvent("HogarLogin")
function entrega.onLogin(player)
	addEvent(entregar, 1000, player:getId())
	return true
end
entrega:register()
