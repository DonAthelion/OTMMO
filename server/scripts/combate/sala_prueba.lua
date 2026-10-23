-- Sala de prueba del Boss Warning System: el Centinela de Prueba rota tres habilidades, cada una con su aviso.
--   Grito Sepulcral   ¡ESCÓNDETE!   4 s  → LineaVision decide quién quedó tapado por una columna.
--   Mazazo del Monarca ¡DEFIÉNDETE! 3 s  → golpe fuerte al objetivo; Muro de Escudos lo reduce (lo declara).
--   Maldición          ¡INTERRUMPE!  3 s  → Golpe Aturdidor la corta; si nadie la corta, daña a toda la sala.
-- Avisos por rol (Combate.rol): el afectado ve el aviso principal; los demás, una alerta secundaria.
-- Las «próximas habilidades» son una cola de las 3 siguientes YA programadas: su hora es la que usará el
-- encuentro, así barra y golpe salen de la misma fuente.
-- Sala aislada en (1200..1214, 1000..1010, 7) (scripts/generar-mapa-vacio.py, SALA_PRUEBA). Se entra y sale
-- con !sala (solo personajes de prueba). Si la sala se vacía, se cancela todo y vuelve a ESPERA.
-- ponytail: una sola sala y un solo jefe; el BossEncounterManager general sale de aquí cuando haya dos.

local CFG = {
	SALA = { 1200, 1000, 1214, 1010, 7 },
	JEFE = Position(1203, 1005, 7),
	ENTRADA = Position(1212, 1005, 7),
	-- Portales para cualquier jugador (servidor de desarrollo): malecón de Vigilia → sala, y salida en la sala.
	PORTAL_IDA = Position(1560, 1432, 7), PORTAL_VUELTA = Position(1214, 1005, 7),
	ITEM_PORTAL = 1949, AID_IDA = 45010, AID_VUELTA = 45011,
	COLUMNAS = { Position(1207, 1003, 7), Position(1207, 1007, 7) },
	ITEM_COLUMNA = 2152, -- «stone pillar»: sólida pero no bloquea proyectiles; la cobertura la da el actionid
	ESPACIO = 6000, -- ms entre el final de una habilidad y el inicio de la siguiente
	PROXIMAS = 3, -- barras de «próximas habilidades» visibles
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

-- estado.nombre: ESPERA | CICLO (esperando la próxima de la cola) | CANAL (una habilidad avisando)
local estado = { nombre = "ESPERA", jefe = nil, cola = {}, actual = nil, siguiente = 1 }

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

local function avisar(texto, jugadores)
	for _, p in ipairs(jugadores) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
	end
end

-- Casillas transitables de la sala (para pintar el suelo en los telegrafiados).
local function casillasSala()
	local s, lista = CFG.SALA, {}
	for y = s[2], s[4] do
		for x = s[1], s[3] do
			local p = Position(x, y, s[5])
			local tile = Tile(p)
			if tile and not tile:hasFlag(TILESTATE_BLOCKSOLID) then
				lista[#lista + 1] = p
			end
		end
	end
	return lista
end

-- Objetivo del Mazazo: el objetivo actual del jefe si está en la sala; si no, el tanque; si no, cualquiera.
local function objetivoMazazo(j, jugadores)
	local t = j:getTarget()
	for _, p in ipairs(jugadores) do
		if t and p:getId() == t:getId() then
			return p
		end
	end
	for _, p in ipairs(jugadores) do
		if Combate.rol(p) == "tanque" then
			return p
		end
	end
	return jugadores[1]
end

-- Habilidades del Centinela. inicio() anuncia (y puede guardar datos en `c`), paso() corre cada segundo
-- mientras canaliza, fin() resuelve. Los valores son de prueba y configurables aquí mismo.
local HABILIDADES = {
	{
		nombre = "Grito Sepulcral", tipo = "ESCONDETE", icono = "grito", canaliza = 4000, danio = { 25, 35 },
		inicio = function(h, j, jugadores, c)
			-- En el suelo: rojo lo expuesto, verde lo tapado. Calculado con la misma LineaVision que el golpe.
			local origen = j:getPosition()
			local seguras, peligro = {}, {}
			for _, p in ipairs(casillasSala()) do
				if LineaVision.expuesto(origen, p) then
					peligro[#peligro + 1] = p
				else
					seguras[#seguras + 1] = p
				end
			end
			c.avisos = {
				Avisos.anunciar({ encuentro = ENCUENTRO, tipo = "ESCONDETE", habilidad = h.nombre, icono = h.icono, ms = h.canaliza, jugadores = jugadores }),
				Avisos.zona({ encuentro = ENCUENTRO, tipo = "PELIGRO", ms = h.canaliza, casillas = peligro, jugadores = jugadores }),
				Avisos.zona({ encuentro = ENCUENTRO, tipo = "SEGURO", ms = h.canaliza, casillas = seguras, jugadores = jugadores }),
			}
		end,
		paso = function(h, j, jugadores, c)
		end,
		fin = function(h, j, jugadores, c)
			local origen = j:getPosition()
			origen:sendMagicEffect(CONST_ME_MORTAREA)
			for _, p in ipairs(jugadores) do
				if LineaVision.expuesto(origen, p:getPosition()) then
					Combate.golpe(j, p, h.danio, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, {}) -- imparable: solo vale esconderse
					avisar("El Grito Sepulcral te alcanzó: no estabas a cubierto.", { p })
					logger.info("[SalaPrueba] Grito: {} expuesto en {}", p:getName(), p:getPosition():toString())
				else
					p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
					avisar("Te cubriste tras la columna: el grito no te alcanza.", { p })
					logger.info("[SalaPrueba] Grito: {} a cubierto en {}", p:getName(), p:getPosition():toString())
				end
			end
		end,
	},
	{
		nombre = "Mazazo del Monarca", tipo = "DEFIENDETE", icono = "mazazo", canaliza = 3000, danio = { 45, 55 }, defensas = { "muro" },
		inicio = function(h, j, jugadores, c)
			local obj = objetivoMazazo(j, jugadores)
			c.objetivo = obj:getId()
			local otros = {}
			for _, p in ipairs(jugadores) do
				if p:getId() ~= obj:getId() then
					otros[#otros + 1] = p
				end
			end
			c.avisos = {
				Avisos.anunciar({ encuentro = ENCUENTRO, tipo = "DEFIENDETE", habilidad = h.nombre, icono = h.icono, ms = h.canaliza, jugadores = { obj } }),
				Avisos.secundario({ encuentro = ENCUENTRO, texto = h.nombre .. " sobre " .. obj:getName(), ms = h.canaliza, jugadores = otros }),
				Avisos.zona({ encuentro = ENCUENTRO, tipo = "DEFIENDETE", ms = h.canaliza, sigue = obj, radio = 1, jugadores = jugadores }),
			}
		end,
		paso = function(h, j, jugadores, c)
		end,
		fin = function(h, j, jugadores, c)
			local obj = Player(c.objetivo)
			if not obj or not enSala(obj:getPosition()) then
				return -- se fue de la sala: el golpe cae en el vacío
			end
			local usada = Combate.golpe(j, obj, h.danio, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER, h.defensas)
			if usada then
				avisar(("%s absorbe parte del Mazazo."):format(usada), { obj })
			else
				avisar("El Mazazo te golpea de lleno: no te defendiste.", { obj })
			end
			logger.info("[SalaPrueba] Mazazo: {} {}", obj:getName(), usada and ("defendido con " .. usada) or "sin defensa")
		end,
	},
	{
		nombre = "Maldición", tipo = "INTERRUMPE", icono = "maldicion", canaliza = 3000, danio = { 20, 25 },
		inicio = function(h, j, jugadores, c)
			local cortan, otros = {}, {}
			for _, p in ipairs(jugadores) do
				local rol = Combate.rol(p)
				if rol == "tanque" or rol == "danio" then
					cortan[#cortan + 1] = p
				else
					otros[#otros + 1] = p
				end
			end
			if #cortan == 0 then -- nadie puede cortarla: que todos lo sepan igual
				cortan, otros = jugadores, {}
			end
			c.avisos = {
				Avisos.anunciar({ encuentro = ENCUENTRO, tipo = "INTERRUMPE", habilidad = h.nombre, icono = h.icono, ms = h.canaliza, jugadores = cortan }),
				Avisos.secundario({ encuentro = ENCUENTRO, texto = h.nombre .. ": prepara curación", ms = h.canaliza, jugadores = otros }),
				-- alcanza a toda la sala: el suelo entero se tiñe de morado
				Avisos.zona({ encuentro = ENCUENTRO, tipo = "INTERRUMPE", ms = h.canaliza, casillas = casillasSala(), jugadores = jugadores }),
			}
			Combate.registrarInterrumpible(j, function(fuente)
				c.interrumpida = fuente and fuente:getName() or "alguien"
				return true
			end)
		end,
		paso = function(h, j, jugadores, c)
			j:getPosition():sendMagicEffect(CONST_ME_PURPLEENERGY)
		end,
		fin = function(h, j, jugadores, c)
			Combate.quitarInterrumpible(j)
			if c.interrumpida then
				return -- ya se resolvió al interrumpir
			end
			j:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
			for _, p in ipairs(jugadores) do
				Combate.golpe(j, p, h.danio, COMBAT_DEATHDAMAGE, CONST_ME_SMALLCLOUDS, {})
			end
			avisar("Nadie interrumpió la Maldición: os alcanza a todos.", jugadores)
			logger.info("[SalaPrueba] Maldicion: no interrumpida, {} jugadores dañados", #jugadores)
		end,
	},
}

-- Cola de próximas: { habilidad, en (ms del servidor), barra }. Siempre CFG.PROXIMAS programadas.
local function programar(jugadores)
	local ultima = estado.cola[#estado.cola]
	local en = ultima and (ultima.en + HABILIDADES[ultima.h].canaliza + CFG.ESPACIO) or (ahora() + CFG.ESPACIO)
	if estado.actual and not ultima then
		en = estado.actual.hasta + CFG.ESPACIO
	end
	local h = estado.siguiente
	estado.siguiente = h % #HABILIDADES + 1
	estado.cola[#estado.cola + 1] = {
		h = h, en = en,
		barra = Avisos.temporizador({ encuentro = ENCUENTRO, habilidad = HABILIDADES[h].nombre, tipo = HABILIDADES[h].tipo, icono = HABILIDADES[h].icono, ms = en - ahora(), jugadores = jugadores }),
	}
end

local function aEspera()
	Avisos.limpiarEncuentro(ENCUENTRO)
	local j = estado.jefe and Creature(estado.jefe)
	if j then
		Combate.quitarInterrumpible(j)
	end
	estado.nombre, estado.cola, estado.actual, estado.siguiente = "ESPERA", {}, nil, 1
end

local function aCiclo(jugadores)
	estado.nombre = "CICLO"
	while #estado.cola < CFG.PROXIMAS do
		programar(jugadores)
	end
end

local function tick()
	for _, d in ipairs({ { CFG.PORTAL_IDA, CFG.AID_IDA }, { CFG.PORTAL_VUELTA, CFG.AID_VUELTA } }) do
		local t = Tile(d[1])
		if t and not t:getItemById(CFG.ITEM_PORTAL) then
			local it = Game.createItem(CFG.ITEM_PORTAL, 1, d[1])
			if it then
				it:setActionId(d[2])
			end
		end
	end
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
	elseif estado.nombre == "CICLO" and estado.cola[1] and ahora() >= estado.cola[1].en then
		local sig = table.remove(estado.cola, 1)
		Avisos.cancelar(sig.barra)
		local h = HABILIDADES[sig.h]
		local c = {}
		estado.nombre, estado.actual = "CANAL", { h = h, c = c, hasta = ahora() + h.canaliza }
		j:say(cp("¡" .. h.nombre .. "!"), TALKTYPE_MONSTER_YELL)
		h.inicio(h, j, jugadores, c)
		programar(jugadores) -- la cola vuelve a tener CFG.PROXIMAS
	elseif estado.nombre == "CANAL" then
		local a = estado.actual
		if a.c.interrumpida then
			for _, id in ipairs(a.c.avisos or {}) do
				Avisos.cancelar(id)
			end
			j:getPosition():sendMagicEffect(CONST_ME_STUN)
			avisar(("%s interrumpe la %s."):format(a.c.interrumpida, a.h.nombre), jugadores)
			logger.info("[SalaPrueba] {} interrumpida por {}", a.h.nombre, a.c.interrumpida)
			a.h.fin(a.h, j, jugadores, a.c)
			estado.nombre, estado.actual = "CICLO", nil
		elseif ahora() >= a.hasta then
			for _, id in ipairs(a.c.avisos or {}) do
				Avisos.cancelar(id)
			end
			a.h.fin(a.h, j, jugadores, a.c)
			estado.nombre, estado.actual = "CICLO", nil
		elseif (a.hasta - ahora()) % 1000 < CFG.PASO then
			j:getPosition():sendMagicEffect(CONST_ME_REDSMOKE) -- canalizando
			a.h.paso(a.h, j, jugadores, a.c)
		end
	end
end

-- Jefe de prueba: no se mueve ni pega cuerpo a cuerpo; solo usa sus tres habilidades. Mucha vida para no
-- morir por accidente.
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
	for _, d in ipairs({ { CFG.PORTAL_IDA, CFG.AID_IDA }, { CFG.PORTAL_VUELTA, CFG.AID_VUELTA } }) do
		local t = Tile(d[1])
		if t and not t:getItemById(CFG.ITEM_PORTAL) then
			local it = Game.createItem(CFG.ITEM_PORTAL, 1, d[1])
			if it then
				it:setActionId(d[2])
			end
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
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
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

local portales = MoveEvent()
function portales.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then
		return true
	end
	if item:getActionId() == CFG.AID_IDA and not MODO_PRUEBAS then -- modo_pruebas.lua: en la apertura no lleva a la sala
		player:teleportTo(fromPosition, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "El portal no responde.")
		return true
	elseif item:getActionId() == CFG.AID_IDA then
		player:teleportTo(CFG.ENTRADA)
	else
		player:teleportTo(player:getTown():getTemplePosition())
	end
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	return true
end
portales:type("stepin")
portales:aid(CFG.AID_IDA, CFG.AID_VUELTA)
portales:register()
