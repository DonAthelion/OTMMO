-- Sala de prueba del primer Boss Warning (§35 paso 5): el Centinela de Prueba prepara «Grito Sepulcral»,
-- avisa «¡ESCÓNDETE!» con cuenta atrás y, al terminar, el servidor comprueba con LineaVision quién quedó
-- tapado por una columna. El tapado no recibe daño; el expuesto sí.
-- Sala aislada en (1200..1214, 1000..1010, 7), fuera de la isla (scripts/generar-mapa-vacio.py, SALA_PRUEBA).
-- Se entra con !sala (solo personajes de prueba) y se sale con !sala otra vez.
-- Máquina de estados: ESPERA (nadie en la sala) → CICLO (barra «próximo grito») → AVISO (canalización)
-- → resolución → CICLO. Si la sala se vacía, se cancela todo y vuelve a ESPERA.
-- ponytail: una sola sala y un solo jefe; el BossEncounterManager general sale de aquí cuando haya dos.

local CFG = {
	SALA = { 1200, 1000, 1214, 1010, 7 },
	JEFE = Position(1203, 1005, 7),
	ENTRADA = Position(1212, 1005, 7),
	COLUMNAS = { Position(1207, 1003, 7), Position(1207, 1007, 7) },
	ITEM_COLUMNA = 2152, -- «stone pillar»: sólida pero no bloquea proyectiles; la cobertura la da el actionid
	CADA = 12000, -- ms entre gritos
	CANALIZA = 4000, -- ms de aviso ¡ESCÓNDETE!
	DANIO = { 25, 35 }, -- % de la vida máxima: castiga igual a un nivel 7 que a un nivel 50
	LUCES = { Position(1200, 1000, 7), Position(1214, 1000, 7), Position(1200, 1010, 7), Position(1214, 1010, 7), Position(1207, 1000, 7), Position(1207, 1010, 7) },
	ITEM_LUZ = 171, -- «coal basin», como en la Cripta
	PASO = 250, -- ms del reloj de la sala
	PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true },
}
local NOMBRE = "Centinela de Prueba"
local ENCUENTRO = "sala_prueba"

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["¡"] = "\161" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local estado = { nombre = "ESPERA", jefe = nil, hasta = 0, aviso = nil, barra = nil }

local function ahora()
	return systemTime()
end

local function enSala(p)
	local s = CFG.SALA
	return p.z == s[5] and p.x >= s[1] and p.x <= s[3] and p.y >= s[2] and p.y <= s[4]
end

local function jugadoresEnSala()
	local lista = {}
	for _, c in ipairs(Game.getSpectators(CFG.JEFE, false, true, 12, 12, 8, 8)) do
		if enSala(c:getPosition()) and c:getHealth() > 0 then
			lista[#lista + 1] = c
		end
	end
	return lista
end

local function jefe()
	local j = estado.jefe and Creature(estado.jefe)
	if not j then
		j = Game.createMonster(NOMBRE, CFG.JEFE, false, true)
		estado.jefe = j and j:getId() or nil
	end
	return j
end

local function aEspera()
	Avisos.limpiarEncuentro(ENCUENTRO)
	estado.nombre, estado.aviso, estado.barra = "ESPERA", nil, nil
end

local function aCiclo(jugadores)
	estado.nombre, estado.hasta = "CICLO", ahora() + CFG.CADA
	estado.barra = Avisos.temporizador({ encuentro = ENCUENTRO, habilidad = "Grito Sepulcral", ms = CFG.CADA, jugadores = jugadores })
end

-- Casillas de la sala tapadas desde el jefe: se pintan en verde durante el aviso. Las calcula la misma
-- función que resuelve el golpe, así lo que se ve y lo que cuenta no pueden diferir.
local function casillasSeguras(origen)
	local s, lista = CFG.SALA, {}
	for y = s[2], s[4] do
		for x = s[1], s[3] do
			local p = Position(x, y, s[5])
			local tile = Tile(p)
			if tile and not tile:hasFlag(TILESTATE_BLOCKSOLID) and not LineaVision.expuesto(origen, p) then
				lista[#lista + 1] = p
			end
		end
	end
	return lista
end

local function resolver(j, jugadores)
	local origen = j:getPosition()
	origen:sendMagicEffect(CONST_ME_MORTAREA)
	for _, p in ipairs(jugadores) do
		if LineaVision.expuesto(origen, p:getPosition()) then
			local m = p:getMaxHealth()
			doTargetCombatHealth(j, p, COMBAT_DEATHDAMAGE, -math.floor(m * CFG.DANIO[1] / 100), -math.floor(m * CFG.DANIO[2] / 100), CONST_ME_MORTAREA)
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Grito Sepulcral te alcanzó: no estabas a cubierto."))
			logger.info("[SalaPrueba] {} expuesto en {}", p:getName(), p:getPosition():toString())
		else
			p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Te cubriste tras la columna: el grito no te alcanza."))
			logger.info("[SalaPrueba] {} a cubierto en {}", p:getName(), p:getPosition():toString())
		end
	end
end

local function tick()
	for _, p in ipairs(CFG.LUCES) do
		local t = Tile(p)
		if t and not t:getItemById(CFG.ITEM_LUZ) then
			Game.createItem(CFG.ITEM_LUZ, 1, p)
		end
	end
	addEvent(tick, CFG.PASO)
	local jugadores = jugadoresEnSala()
	if #jugadores == 0 then
		if estado.nombre ~= "ESPERA" then
			aEspera()
		end
		return
	end
	local j = jefe()
	if not j then
		return
	end
	if estado.nombre == "ESPERA" then
		aCiclo(jugadores)
	elseif estado.nombre == "CICLO" and ahora() >= estado.hasta then
		Avisos.cancelar(estado.barra)
		estado.nombre, estado.hasta = "AVISO", ahora() + CFG.CANALIZA
		estado.aviso = Avisos.anunciar({ encuentro = ENCUENTRO, tipo = "ESCONDETE", habilidad = "Grito Sepulcral", ms = CFG.CANALIZA, jugadores = jugadores })
		j:say(cp("¡Grito Sepulcral!"), TALKTYPE_MONSTER_YELL)
		estado.seguras = casillasSeguras(j:getPosition())
	elseif estado.nombre == "AVISO" then
		if ahora() >= estado.hasta then
			Avisos.cancelar(estado.aviso)
			resolver(j, jugadores)
			aCiclo(jugadores)
		elseif (estado.hasta - ahora()) % 1000 < CFG.PASO then
			j:getPosition():sendMagicEffect(CONST_ME_REDSMOKE) -- canalizando
			for _, p in ipairs(estado.seguras or {}) do
				p:sendMagicEffect(CONST_ME_MAGIC_GREEN) -- aquí estás a cubierto
			end
		end
	end
end

-- Jefe de prueba: no se mueve ni pega cuerpo a cuerpo; solo grita. Mucha vida para no morir por accidente.
local mType = Game.createMonsterType(NOMBRE)
mType:register({
	description = "el centinela de prueba",
	experience = 0,
	outfit = { lookType = 33 }, -- esqueleto (el mismo que el Esqueleto Ceniciento)
	health = 50000, maxHealth = 50000,
	race = "undead", corpse = 0, speed = 0, manaCost = 0,
	changeTarget = { interval = 4000, chance = 0 },
	strategiesTarget = { nearest = 100 },
	flags = {
		summonable = false, attackable = true, hostile = true, convinceable = false,
		pushable = false, rewardBoss = false, illusionable = false,
		canPushItems = false, canPushCreatures = false,
		staticAttackChance = 100, targetDistance = 1, runHealth = 0, healthHidden = false,
		isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
	},
	light = { level = 0, color = 0 },
	voices = { interval = 5000, chance = 0 },
	loot = {}, attacks = {}, defenses = { defense = 5, armor = 5 },
	elements = {}, immunities = {}, events = {},
})

local arranque = GlobalEvent("SalaPruebaArranque")
function arranque.onStartup()
	for _, p in ipairs(CFG.COLUMNAS) do
		local tile = Tile(p)
		if tile and not tile:getItemById(CFG.ITEM_COLUMNA) then
			local c = Game.createItem(CFG.ITEM_COLUMNA, 1, p)
			if c then
				c:setActionId(LineaVision.AID_COBERTURA)
			end
		elseif not tile then
			logger.warn("[SalaPrueba] falta la casilla {}: regenera el mapa (scripts/generar-mapa-vacio.py)", p:toString())
		end
	end
	for _, p in ipairs(CFG.LUCES) do
		local t = Tile(p)
		if t and not t:getItemById(CFG.ITEM_LUZ) then
			Game.createItem(CFG.ITEM_LUZ, 1, p)
		end
	end
	addEvent(tick, CFG.PASO)
	return true
end
arranque:register()

-- !sala: SOLO PRUEBAS, quitar antes de abrir (como !evento y !materiales).
local cmd = TalkAction("!sala")
function cmd.onSay(player)
	if not CFG.PROBADORES[player:getName()] then
		return false
	end
	if enSala(player:getPosition()) then
		player:teleportTo(player:getTown():getTemplePosition())
	else
		player:teleportTo(CFG.ENTRADA)
	end
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
