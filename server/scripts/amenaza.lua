-- Sistema de amenaza (aggro), controlado por el servidor.
--
-- Cada monstruo con el evento "Amenaza" guarda una tabla jugador -> amenaza y ataca al que más tiene.
--   * Daño:      amenaza = daño × multiplicador de clase (Guardián ×2; Gunslinger ×1,25 desde el 31-oct: la pólvora hace
--                ruido y el que dispara ráfagas se expone; el talento de vida de la fila 1 de cada rama, Cuero de Forajido, Abrigo
--                de Lona o Mandil de Fundición, lo quita: -7/-14/-20 %).
--   * Curación:  amenaza = curación efectiva × 0,75 para CADA monstruo que pelea con el curado (22-oct, «los healers
--                deben generar mucho aggro al curar»; en WoW es ×0,5 repartida: aquí curar pesa más y el tanque
--                tiene que trabajar para sujetar a los monstruos).
--   * Provocar:  el Guardián pasa a tener 10 % más que el primero y el monstruo queda fijado en él 4 s.
--   * Golpe Aturdidor suma amenaza extra (como Hender Armadura en WoW): clases/guardian.lua.
-- Para quitarle el monstruo al objetivo actual hay que superarlo en un 10 % cuerpo a cuerpo y en un 30 % a distancia
-- (la regla 110 % / 130 % de WoW). Cada jugador ve su amenaza en el marco de objetivo (opcode 119, game_objetivo).
-- Los monstruos nunca cambian de objetivo por su cuenta (changeTarget.chance = 0 en su definición).

Amenaza = {}

local GUARDIAN, GUNSLINGER = 4, 13
local MULT_CLASE = { [GUARDIAN] = 2.0, [GUNSLINGER] = 1.25 }
local SORDA = { 1, 0.93, 0.86, 0.80 } -- por rango del talento de la fila 1 del Gunslinger (1,25 × 0,8 = 1)
local MULT_CURACION = 0.75
local MARGEN_CAMBIO, MARGEN_DISTANCIA = 1.10, 1.30
local BLOQUEO_PROVOCAR = 4000 -- ms
local DISTANCIA_MAX = 12 -- más lejos que esto, el jugador sale de la tabla

local tablas = {} -- [monsterId] = { [playerId] = amenaza }
local bloqueos = {} -- [monsterId] = { jugador = playerId, hasta = systemTime() en ms }

local function sigueEnPelea(monster, player)
	if not player or player:getHealth() <= 0 then
		return false
	end
	local a, b = monster:getPosition(), player:getPosition()
	return a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) <= DISTANCIA_MAX
end

local function limpiar(monster)
	local tabla = tablas[monster:getId()]
	if not tabla then
		return nil
	end
	for playerId in pairs(tabla) do
		if not sigueEnPelea(monster, Player(playerId)) then
			tabla[playerId] = nil
		end
	end
	return tabla
end

function Amenaza.reevaluar(monster)
	local tabla = limpiar(monster)
	if not tabla then
		return
	end

	local bloqueo = bloqueos[monster:getId()]
	if bloqueo then
		local fijado = Player(bloqueo.jugador)
		if systemTime() < bloqueo.hasta and fijado and tabla[bloqueo.jugador] then
			monster:selectTarget(fijado)
			return
		end
		bloqueos[monster:getId()] = nil
	end

	local mejorId, mejor = nil, -1
	for playerId, valor in pairs(tabla) do
		if valor > mejor then
			mejorId, mejor = playerId, valor
		end
	end
	if not mejorId then
		return
	end

	local actual = monster:getTarget()
	local actualId = actual and actual:isPlayer() and actual:getId() or nil
	local nuevo = Player(mejorId)
	local cerca = nuevo and nuevo:getPosition():getDistance(monster:getPosition()) <= 1
	if actualId and actualId ~= mejorId and tabla[actualId] and mejor <= tabla[actualId] * (cerca and MARGEN_CAMBIO or MARGEN_DISTANCIA) then
		return -- el nuevo no supera al actual por el margen: se queda donde está
	end
	if actualId ~= mejorId then
		monster:selectTarget(Player(mejorId))
	end
end

function Amenaza.sumar(monster, player, cantidad)
	if cantidad <= 0 then
		return
	end
	local id = monster:getId()
	tablas[id] = tablas[id] or {}
	tablas[id][player:getId()] = (tablas[id][player:getId()] or 0) + cantidad
end

-- ms: cuánto queda fijado en el Guardián (por defecto BLOQUEO_PROVOCAR; Desafío y Último Bastión lo alargan).
function Amenaza.provocar(monster, guardian, ms)
	local id = monster:getId()
	tablas[id] = tablas[id] or {}
	local primero = 0
	for _, valor in pairs(tablas[id]) do
		primero = math.max(primero, valor)
	end
	tablas[id][guardian:getId()] = math.max(primero * MARGEN_CAMBIO, (tablas[id][guardian:getId()] or 0) + 1)
	bloqueos[id] = { jugador = guardian:getId(), hasta = systemTime() + (ms or BLOQUEO_PROVOCAR) }
	monster:selectTarget(guardian)
end

function Amenaza.curacion(curandero, curado, cantidad)
	local enPelea = {}
	for monsterId, tabla in pairs(tablas) do
		if tabla[curado:getId()] then
			local monster = Monster(monsterId)
			if monster then
				enPelea[#enPelea + 1] = monster
			else
				tablas[monsterId], bloqueos[monsterId] = nil, nil
			end
		end
	end
	if #enPelea == 0 then
		return
	end
	local parte = cantidad * MULT_CURACION -- sin repartir: cada monstruo se la apunta entera
	for _, monster in ipairs(enPelea) do
		Amenaza.sumar(monster, curandero, parte)
		Amenaza.reevaluar(monster)
	end
end

-- Para !amenaza (depuración): la tabla de un monstruo, de mayor a menor.
function Amenaza.tabla(monster)
	local filas = {}
	for playerId, valor in pairs(limpiar(monster) or {}) do
		local p = Player(playerId)
		filas[#filas + 1] = { nombre = p and p:getName() or "?", valor = math.floor(valor) }
	end
	table.sort(filas, function(a, b)
		return a.valor > b.valor
	end)
	return filas
end

-- Eventos -----------------------------------------------------------------------------------------

local alRecibirDanio = CreatureEvent("Amenaza")
function alRecibirDanio.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	-- Invocación de un jugador (el lobo del Cazador): su daño crece con el nivel del amo y la amenaza es del amo.
	local amo = attacker and attacker:isMonster() and attacker:getMaster()
	local extra = 1 -- amenaza extra de este golpe (Lobo Alfa)
	if amo and amo:isPlayer() and primaryType ~= COMBAT_HEALING then
		local f = Brujo and Brujo.factorDemonio and Brujo.factorDemonio(attacker, amo) -- demonios del Brujo
		f = f or (Cazador and Cazador.factorLobo(amo)) or 1
		if Talentos and Talentos.alGolpearMascota and creature:isMonster() then -- talentos de mascota (efectos.lua)
			f = f * Talentos.alGolpearMascota(amo, attacker, creature, primaryDamage * f)
			extra = Talentos.multAmenazaMascota(amo, attacker)
		end
		primaryDamage, secondaryDamage = math.floor(primaryDamage * f), math.floor(secondaryDamage * f)
		attacker = amo
	elseif creature:isMonster() and attacker and attacker:isPlayer() and primaryType ~= COMBAT_HEALING and Talentos then
		-- críticos y «% más daño» de los talentos (server/scripts/talentos/efectos.lua)
		primaryDamage, secondaryDamage = Talentos.alGolpear(attacker, creature, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	end
	-- Balas Perforantes del Gunslinger (clases/control.lua): la armadura rota sube el daño FÍSICO de todo el grupo y de
	-- sus mascotas. Va aparte de las marcas (Marca del Cazador: todo el daño, de todos).
	if creature:isMonster() and attacker and primaryType ~= COMBAT_HEALING and Control and Control.multPerforado then
		local fp = Control.multPerforado(creature)
		if fp ~= 1 then
			if primaryType == COMBAT_PHYSICALDAMAGE then primaryDamage = math.floor(primaryDamage * fp) end
			if secondaryType == COMBAT_PHYSICALDAMAGE then secondaryDamage = math.floor(secondaryDamage * fp) end
		end
	end
	if not (amo and amo:isPlayer()) and attacker and attacker:isPlayer() and creature:isMonster() and origin ~= ORIGIN_CONDITION
		and Cazador and Cazador.alGolpear then
		Cazador.alGolpear(attacker) -- Paso del Rastreador: golpear (no el lobo ni un veneno) le quita la velocidad un momento
	end
	if creature:isMonster() and attacker and attacker:isPlayer() and primaryType ~= COMBAT_HEALING then
		local danio = math.abs(primaryDamage) + math.abs(secondaryDamage)
		local voz = Talentos and Talentos.mult(attacker, "voz_mando", 0.06) or 1 -- talento Voz de Mando
		if Talentos then -- Voz de Alarma (Centinela, +6 %/rango) y Paso Silencioso (Trampero, -5 %/rango)
			voz = voz * Talentos.mult(attacker, "voz_alarma", 0.06) * Talentos.mult(attacker, "paso_silencioso", -0.05)
				* SORDA[math.min(3, Talentos.rango(attacker, "cuero_forajido") + Talentos.rango(attacker, "abrigo_lona")
					+ Talentos.rango(attacker, "mandil_fundicion")) + 1] -- la fila 1 de vida de cada rama del Gunslinger
			if Talentos.multAmenaza then -- Calma de la Tormenta, Bastión Inquebrantable (talentos/efectos.lua)
				voz = voz * Talentos.multAmenaza(attacker, origin) * extra
			end
		end
		Amenaza.sumar(creature, attacker, danio * (MULT_CLASE[attacker:getVocation():getId()] or 1) * voz)
		Amenaza.reevaluar(creature)
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
alRecibirDanio:register()

local alMorir = CreatureEvent("AmenazaMuerte")
function alMorir.onDeath(creature)
	tablas[creature:getId()], bloqueos[creature:getId()] = nil, nil
	return true
end
alMorir:register()

local alCurar = CreatureEvent("AmenazaCuracion")
function alCurar.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING and attacker and attacker:isPlayer() then
		-- Solo cuenta la vida que de verdad se recuperó (curar a alguien lleno no genera amenaza).
		local efectiva = math.min(math.abs(primaryDamage), creature:getMaxHealth() - creature:getHealth())
		if Talentos and Talentos.multAmenazaCura then -- Presencia Serena, Voz Calma, Nota de Calma (talentos/efectos.lua)
			efectiva = efectiva * Talentos.multAmenazaCura(attacker)
		end
		Amenaza.curacion(attacker, creature, efectiva)
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
alCurar:register()

local alEntrar = CreatureEvent("AmenazaLogin")
function alEntrar.onLogin(player)
	player:registerEvent("AmenazaCuracion")
	return true
end
alEntrar:register()

-- !amenaza: muestra la tabla del monstruo que estás atacando (para probar y balancear).
local verAmenaza = TalkAction("!amenaza")
function verAmenaza.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	local objetivo = player:getTarget()
	if not objetivo or not objetivo:isMonster() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Ataca a un monstruo y vuelve a escribir !amenaza.")
		return true
	end
	local partes = {}
	for i, fila in ipairs(Amenaza.tabla(objetivo)) do
		partes[#partes + 1] = ("%d. %s: %d"):format(i, fila.nombre, fila.valor)
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, objetivo:getName() .. " | " .. (#partes > 0 and table.concat(partes, "  ") or "sin amenaza"))
	return true
end
verAmenaza:groupType("normal")
verAmenaza:register()

-- Medidor de amenaza: cada 0,5 s, a cada jugador que tiene como objetivo un monstruo con tabla, su % frente al que
-- está en cabeza y si es él quien lleva al monstruo. «A|pct|1» (1 = lo llevas tú), «A|-» si no hay dato.
local medidor = GlobalEvent("AmenazaMedidor")
local ultimo = {}
function medidor.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		local t = p:getTarget()
		local msg = "A|-"
		local tabla = t and t:isMonster() and tablas[t:getId()]
		if tabla and tabla[p:getId()] then
			local primero = 0
			for _, v in pairs(tabla) do
				primero = math.max(primero, v)
			end
			local objetivo = t:getTarget()
			local lleva = objetivo and objetivo:getId() == p:getId()
			msg = ("A|%d|%d"):format(primero > 0 and math.floor(tabla[p:getId()] * 100 / primero) or 0, lleva and 1 or 0)
		end
		if ultimo[p:getId()] ~= msg then
			ultimo[p:getId()] = msg
			p:sendExtendedOpcode(119, msg)
		end
	end
	return true
end
medidor:interval(500)
medidor:register()
