-- Enemigos de la Cicatriz de Vidrio (región 5, nivel 40-50, al sur de la Costa). Plano: vault
-- OT-MMO/mapas/cicatriz/plano.md §5. Tramo 40-50: 33 200 de experiencia por hora, el 20 % de monstruos, ≈ 80 muertes
-- por hora → ≈ 237 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño extrapolados de la Costa (260-760 de vida, 60-140 de daño): PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_cicatriz.mts). Sin el mapa publicado no
-- hay spawns; Zafra Sin Dedos y el Abuelo Cascajo se crean por reloj solo si su casilla existe. El Cuervo de los Riscos
-- y el Corredor del Hollín son los de la Costa (monstruos/costa.lua). El «Eco de Ceniza Antiguo» es el Eco de Cenagal
-- (Wraith del OTSP, 2014) con los números de este tramo.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo usa): scarab 83, cyclops drone 280, cyclops
-- smith 277, fire elemental 49, energy elemental 293, earth elemental 301, crystal spider 263, drillworm 527, orc
-- leader 59, ancient scarab 79. Los «recolor» del plano quedan para cuando haya arte propio.
-- Avisos nuevos: ninguno; se usan MUÉVETE y DEFIÉNDETE, que el cliente publicado ya pinta.

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 40-50 (plano §10): élitro (fragmento de cristal verde),
-- glándula (seda de araña), brasa viva (corazón ardiente), fuelle (rueda dentada), esquirla (fragmento azul) y aceite de fundir (grumo de magma)
local ORO, ELITRO, GLANDULA, BRASA, FUELLE, ESQUIRLA, ACEITE = 3031, 16121, 5879, 9636, 8775, 16119, 16130

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 14, armor = def.armadura or 14 }
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = not def.pasivo, hostile = not def.pasivo, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = def.fuego or false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Cicatriz = Cicatriz or {}
Cicatriz.definir = definir

local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end
local function sangrado(total)
	return { type = CONDITION_BLEEDING, totalDamage = total, interval = 4000 }
end
local function veneno(total)
	return { type = CONDITION_POISON, totalDamage = total, interval = 4000 }
end

-- Llanura, Escoriales y Venas 8 (40-43) --------------------------------------------------------------------------------
definir({
	nombre = "Escarabajo de Cristal", descripcion = "un escarabajo de cristal", experiencia = 190, vida = 520, velocidad = 85,
	outfit = { lookType = 83 }, cadaver = 6024, armadura = 20, defensa = 18,
	ataques = { melee(95) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 80000, maxCount = 40 }, { id = ELITRO, chance = 20000 } },
})
definir({
	nombre = "Ciclope de Carga", descripcion = "un cíclope de carga", experiencia = 220, vida = 700, velocidad = 85,
	outfit = { lookType = 280 }, cadaver = 771, eventos = { "CicatrizEmbestida" },
	voces = { interval = 6000, chance = 10, { text = "Carga... carga...", yell = false } },
	ataques = { melee(120) },
	botin = { { id = ORO, chance = 85000, maxCount = 50 } },
})
definir({
	nombre = "Ciclope Fundidor", descripcion = "un cíclope fundidor", experiencia = 260, vida = 780, velocidad = 80,
	outfit = { lookType = 277 }, cadaver = 656, eventos = { "CicatrizMartillazo" }, armadura = 18,
	ataques = { melee(135) },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 30 }, { type = COMBAT_ICEDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 90000, maxCount = 60 }, { id = FUELLE, chance = 15000 }, { id = ACEITE, chance = 8000 } },
})
definir({
	nombre = "Contrabandista Fundidor", descripcion = "un contrabandista fundidor del Hollín", experiencia = 230, vida = 620, velocidad = 95, distancia = 4,
	outfit = { lookType = 129, lookHead = 114, lookBody = 114, lookLegs = 94, lookFeet = 114, lookAddons = 1 }, cadaver = 18046, eventos = { "CicatrizBombaHollin" },
	voces = { interval = 6000, chance = 10, { text = "La plata marcada paga doble.", yell = false } },
	ataques = { melee(60), { name = "combat", interval = 2000, chance = 65, type = COMBAT_PHYSICALDAMAGE, minDamage = -40, maxDamage = -115, range = 5, shootEffect = CONST_ANI_SMALLSTONE, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 55 } },
})
definir({
	nombre = "Arana de Cristal", descripcion = "una araña de cristal", experiencia = 260, vida = 700, velocidad = 100,
	outfit = { lookType = 263 }, cadaver = 7344, eventos = { "CicatrizTela" }, raza = "venom",
	ataques = { melee(120, { condition = veneno(50) }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 50 }, { id = GLANDULA, chance = 20000 } },
})

-- La Cicatriz, Hornos Muertos y Cantera (43-50) ------------------------------------------------------------------------
definir({
	nombre = "Elemental de Brasa", descripcion = "un elemental de brasa", experiencia = 240, vida = 600, velocidad = 90,
	outfit = { lookType = 49 }, cadaver = 8136, raza = "fire", fuego = true, eventos = { "CicatrizBrasa" },
	luz = { level = 3, color = 206 },
	ataques = { melee(110, { type = COMBAT_FIREDAMAGE }) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = -20 }, { type = COMBAT_ENERGYDAMAGE, percent = 10 } },
	inmunidades = { { type = "fire", combat = true, condition = true } },
	botin = { { id = ORO, chance = 80000, maxCount = 45 }, { id = BRASA, chance = 20000 } },
})
definir({
	nombre = "Elemental de Destello", descripcion = "un elemental de destello", experiencia = 270, vida = 640, velocidad = 95,
	outfit = { lookType = 293 }, cadaver = 8138, raza = "energy", eventos = { "CicatrizDestello" },
	luz = { level = 4, color = 215 },
	ataques = { melee(125, { type = COMBAT_ENERGYDAMAGE }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = -15 }, { type = COMBAT_ENERGYDAMAGE, percent = 50 } },
	botin = { { id = ORO, chance = 85000, maxCount = 55 } },
})
definir({
	nombre = "Golem de Vidrio", descripcion = "un gólem de vidrio", experiencia = 300, vida = 1100, velocidad = 70,
	outfit = { lookType = 301 }, cadaver = 8105, raza = "undead", armadura = 30, defensa = 25,
	-- «armadura 30» del plano: un 40 % menos de daño fuera de un Foco; dentro, +30 % (cicatriz/ojos.lua)
	eventos = { "CicatrizGolemDanio", "CicatrizGolemMuerte" },
	ataques = { melee(140) },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 65 }, { id = ESQUIRLA, chance = 18000 } },
})
definir({
	nombre = "Gusano de Fulgurita", descripcion = "un gusano de fulgurita", experiencia = 300, vida = 900, velocidad = 75,
	outfit = { lookType = 527 }, cadaver = 17425, eventos = { "CicatrizTaladro" },
	ataques = { melee(130) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 30 }, { type = COMBAT_ICEDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 90000, maxCount = 60 } },
})
definir({
	nombre = "Guardia Colmillo", descripcion = "un guardia colmillo", experiencia = 280, vida = 900, velocidad = 95,
	outfit = { lookType = 59 }, cadaver = 6001, eventos = { "CicatrizLatigo" },
	voces = { interval = 6000, chance = 10, { text = "\161A cavar!", yell = true } },
	ataques = { melee(140) },
	botin = { { id = ORO, chance = 90000, maxCount = 65 } },
})
definir({
	nombre = "Eco de Ceniza Antiguo", descripcion = "un eco de ceniza antiguo", experiencia = 220, vida = 400, velocidad = 90,
	outfit = { lookType = 2014 }, cadaver = 0, raza = "undead",
	voces = { interval = 7000, chance = 12, { text = "...que no se apague... el horno...", yell = false }, { text = "*canta sin voz*", yell = false } },
	ataques = { melee(95) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 }, { type = COMBAT_FIREDAMAGE, percent = -10 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 70000, maxCount = 40 } },
})

-- Jefes de mundo ----------------------------------------------------------------------------------------------------------
definir({
	nombre = "Zafra Sin Dedos", descripcion = "Zafra Sin Dedos, intermediario del Hollín", experiencia = 2200, vida = 4000, velocidad = 100,
	outfit = { lookType = 129, lookHead = 0, lookBody = 114, lookLegs = 0, lookFeet = 114, lookAddons = 3 }, cadaver = 18046, jefe = true,
	eventos = { "ZafraPensar", "ZafraMuerte" }, defensa = 22, armadura = 22,
	voces = { interval = 8000, chance = 15, { text = "Todo tiene precio. Hasta tu vista.", yell = false } },
	ataques = { melee(150) },
	botin = { { id = ORO, chance = 100000, maxCount = 220 } },
})
definir({
	nombre = "Abuelo Cascajo", descripcion = "el Abuelo Cascajo", experiencia = 4200, vida = 8500, velocidad = 70,
	outfit = { lookType = 79 }, cadaver = 6021, jefe = true, defensa = 28, armadura = 28,
	eventos = { "CascajoPensar", "CascajoDanio", "CascajoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*el caparaz\243n de vidrio cruje*", yell = false } },
	ataques = { melee(170) },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 320 }, { id = ELITRO, chance = 100000, maxCount = 3 } },
})

-- ── Habilidades ──────────────────────────────────────────────────────────────────────────────────────────────────────
local function jugadoresCerca(pos, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(pos, false, true, r, r, r, r)) do
		l[#l + 1] = c
	end
	return l
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)
end
local function dirHacia(a, b)
	local dx, dy = b.x - a.x, b.y - a.y
	if math.abs(dx) >= math.abs(dy) then return dx >= 0 and 1 or -1, 0 end
	return 0, dy >= 0 and 1 or -1
end
-- una línea de n casillas desde «desde» en la dirección (dx, dy): marca 1,8 s y golpea con el % a quien siga dentro
local function linea(m, desde, dx, dy, n, encuentro, tipoAviso, habilidad, pct, efecto, despues)
	local cas = {}
	for i = 1, n do
		local q = Position(desde.x + dx * i, desde.y + dy * i, desde.z)
		if not pisable(q) then break end
		cas[#cas + 1] = q
	end
	if #cas == 0 then return end
	local cerca = jugadoresCerca(desde, 8)
	Avisos.anunciar({ encuentro = encuentro, tipo = tipoAviso, habilidad = habilidad, ms = 1800, jugadores = cerca })
	Avisos.zona({ encuentro = encuentro, tipo = "PELIGRO", ms = 1800, jugadores = cerca, casillas = cas })
	local mid = m:getId()
	addEvent(function()
		local mm = Creature(mid)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(efecto)
			local t = Tile(q)
			for _, c in ipairs(t and t:getCreatures() or {}) do
				if c:isPlayer() then
					local d = math.floor(c:getMaxHealth() * pct / 100)
					doTargetCombatHealth(mm or c, c, COMBAT_PHYSICALDAMAGE, -d, -d, efecto)
					if despues then despues(c) end
				end
			end
		end
	end, 1800)
end
Cicatriz.linea = linea
local esperas = {} -- [id de criatura .. habilidad] = systemTime() de la próxima
local function toca(c, clave, ms)
	local k = c:getId() .. clave
	if systemTime() < (esperas[k] or 0) then return false end
	esperas[k] = systemTime() + ms
	return true
end

-- Cíclope de Carga: «Embestida», una línea de 3 hacia su objetivo cada 12 s (aviso 1,8 s)
local embestida = CreatureEvent("CicatrizEmbestida")
function embestida.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 3 and toca(creature, "emb", 12000) then
		creature:say("*baja la cabeza y embiste*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		linea(creature, creature:getPosition(), dx, dy, 3, "embestida:" .. creature:getId(), "MUEVETE", "Embestida", 18, CONST_ME_GROUNDSHAKER)
	end
	return true
end
embestida:register()

-- Cíclope Fundidor: «Martillazo» 3 × 3 sobre su objetivo cada 14 s (aviso 1,8 s); junto a una fragua (brasero o fuego), más
local martillazo = CreatureEvent("CicatrizMartillazo")
function martillazo.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or not toca(creature, "mart", 14000) then return true end
	local c, cas = t:getPosition(), {}
	for dy = -1, 1 do for dx = -1, 1 do local q = Position(c.x + dx, c.y + dy, c.z); if pisable(q) then cas[#cas + 1] = q end end end
	local fragua = false
	local p = creature:getPosition()
	for dy = -2, 2 do for dx = -2, 2 do local tt = Tile(Position(p.x + dx, p.y + dy, p.z)); if tt and (tt:getItemById(2110) or tt:getItemById(8524) or tt:getItemById(1998)) then fragua = true end end end
	local cerca = jugadoresCerca(c, 7)
	creature:say(fragua and "*aviva la fragua y levanta el martillo*" or "*levanta el martillo*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "martillazo:" .. creature:getId(), tipo = "MUEVETE", habilidad = "Martillazo", ms = 1800, jugadores = cerca })
	Avisos.zona({ encuentro = "martillazo:" .. creature:getId(), tipo = "PELIGRO", ms = 1800, jugadores = cerca, casillas = cas })
	local mid, pct = creature:getId(), fragua and 30 or 22
	addEvent(function()
		local m = Creature(mid)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_EXPLOSIONHIT)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				local d = math.floor(pj:getMaxHealth() * pct / 100)
				doTargetCombatHealth(m or pj, pj, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_EXPLOSIONHIT)
			end
		end
	end, 1800)
	return true
end
martillazo:register()

-- Contrabandista: «Bomba de hollín» 3 × 3 cada 15 s (el «ciega 2 s» del plano se queda en daño y humo, como en la Costa)
local bomba = CreatureEvent("CicatrizBombaHollin")
function bomba.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or not toca(creature, "bomba", 15000) then return true end
	local c, cas = t:getPosition(), {}
	for dy = -1, 1 do for dx = -1, 1 do local q = Position(c.x + dx, c.y + dy, c.z); if pisable(q) then cas[#cas + 1] = q end end end
	local cerca = jugadoresCerca(c, 7)
	Avisos.anunciar({ encuentro = "bomba:" .. creature:getId(), tipo = "MUEVETE", habilidad = "Bomba de hollín", ms = 1500, jugadores = cerca })
	Avisos.zona({ encuentro = "bomba:" .. creature:getId(), tipo = "PELIGRO", ms = 1500, jugadores = cerca, casillas = cas })
	local mid = creature:getId()
	addEvent(function()
		local m = Creature(mid)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_POFF)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then doTargetCombatHealth(m or pj, pj, COMBAT_EARTHDAMAGE, -90, -150, CONST_ME_POFF) end
		end
	end, 1500)
	return true
end
bomba:register()

-- Araña de Cristal: «Tela», a quien está pegado lo frena un 40 % 3 s (cada 10 s)
local tela = CreatureEvent("CicatrizTela")
function tela.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 and toca(creature, "tela", 10000) then
		local c = Condition(CONDITION_PARALYZE)
		c:setParameter(CONDITION_PARAM_TICKS, 3000)
		c:setFormula(-0.4, 0, -0.4, 0)
		t:addCondition(c)
		t:getPosition():sendMagicEffect(CONST_ME_STUN)
		creature:say("*teje una tela de vidrio*", TALKTYPE_MONSTER_SAY)
	end
	return true
end
tela:register()

-- Elemental de Brasa: deja un campo de brasa de 2 casillas que dura 6 s (cada 9 s)
local CAMPO = 2118
local brasa = CreatureEvent("CicatrizBrasa")
function brasa.onThink(creature)
	if not creature:getTarget() or not toca(creature, "brasa", 9000) then return true end
	local p = creature:getPosition()
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local q = Position(p.x + d[1], p.y + d[2], p.z)
		if pisable(q) and not Tile(q):getItemById(CAMPO) then
			if Game.createItem(CAMPO, 1, q) then
				addEvent(function() local tl = Tile(q); local f = tl and tl:getItemById(CAMPO); if f then f:remove() end end, 6000)
			end
		end
	end
	return true
end
brasa:register()

-- Elemental de Destello: cada 14 s, un destello en línea de 3 hacia su objetivo, con aviso (enseña el de los Ojos de Sol)
local destello = CreatureEvent("CicatrizDestello")
function destello.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 3 and toca(creature, "dest", 14000) then
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		linea(creature, creature:getPosition(), dx, dy, 3, "destello:" .. creature:getId(), "MUEVETE", "Destello", 20, CONST_ME_ENERGYHIT)
	end
	return true
end
destello:register()

-- Gusano de Fulgurita: «Taladro», línea de 4 que sale del suelo hacia su objetivo (aviso 1,8 s), cada 13 s
local taladro = CreatureEvent("CicatrizTaladro")
function taladro.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "tal", 13000) then
		creature:say("*se hunde en la roca*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		linea(creature, creature:getPosition(), dx, dy, 4, "taladro:" .. creature:getId(), "MUEVETE", "Taladro", 22, CONST_ME_STONES)
	end
	return true
end
taladro:register()

-- Guardia Colmillo: «Látigo», arrastra 2 casillas al objetivo que esté a 3-6 (aviso 1,5 s, el Garfio de la Costa), cada 14 s
local latigo = CreatureEvent("CicatrizLatigo")
function latigo.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or not (Costa and Costa.garfio) then return true end
	local d = creature:getPosition():getDistance(t:getPosition())
	if d >= 3 and d <= 6 and toca(creature, "lat", 14000) then
		creature:say(Cine.limpio("*hace restallar el látigo*"), TALKTYPE_MONSTER_SAY)
		Costa.garfio(creature, t, "latigo:" .. creature:getId(), 2)
	end
	return true
end
latigo:register()
-- (el «+20 % de daño con otros guardias cerca» del plano queda pendiente: el motor no deja tocar el golpe del monstruo)

-- Golem de Vidrio: muro fuera de un Foco (−40 %), blando dentro (+30 %); al morir suelta 2 esquirlas que cortan (sangrado)
local golem = CreatureEvent("CicatrizGolemDanio")
function golem.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	local f = (OjosSol and OjosSol.enFoco and OjosSol.enFoco(creature:getPosition())) and 1.3 or 0.6
	return math.floor(primaryDamage * f), primaryType, math.floor(secondaryDamage * f), secondaryType
end
golem:register()
local golemMuerte = CreatureEvent("CicatrizGolemMuerte")
function golemMuerte.onDeath(creature)
	local p = creature:getPosition()
	for _, c in ipairs(Game.getSpectators(p, false, true, 1, 1, 1, 1)) do
		local s = Condition(CONDITION_BLEEDING)
		s:setParameter(CONDITION_PARAM_DELAYED, true)
		s:addDamage(3, 1000, -25)
		c:addCondition(s)
		c:getPosition():sendMagicEffect(CONST_ME_DRAWBLOOD)
		c:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Las esquirlas del golem te cortan.")
	end
	p:sendMagicEffect(CONST_ME_BLOCKHIT)
	return true
end
golemMuerte:register()

-- ── Jefes por reloj (como en la Costa): solo si la casilla existe (mapa publicado) ─────────────────────────────────────
local function sitio(clave)
	local p = CicatrizPlano and CicatrizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	zafra = { nombre = "Zafra Sin Dedos", cada = 10 * 60, id = nil, proxima = 0 },
	cascajo = { nombre = "Abuelo Cascajo", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "A la orilla del Lago de Vidrio el suelo cruje: el Abuelo Cascajo ha salido de la placa." },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end

-- Zafra Sin Dedos (H8): al 60 % llama a 2 Corredores; «Trato» cada 12 s (nube 3 × 3, aviso 1,5 s; el «ciega 2 s» es humo)
local zafra = {}
local zp = CreatureEvent("ZafraPensar")
function zp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = zafra[id] or { trato = t + 6000 }
	zafra[id] = s
	if not s.llamo and creature:getHealth() <= creature:getMaxHealth() * 0.6 then
		s.llamo = true
		creature:say("\161Corredores! \161A cobrar!", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for i = 1, 2 do Game.createMonster("Corredor del Hollin", Position(p.x + (i == 1 and -1 or 1), p.y, p.z), false, true) end
	end
	local v = creature:getTarget()
	if not v or not v:isPlayer() or t < s.trato then return true end
	s.trato = t + 12000
	local c, cas = v:getPosition(), {}
	for dy = -1, 1 do for dx = -1, 1 do local q = Position(c.x + dx, c.y + dy, c.z); if pisable(q) then cas[#cas + 1] = q end end end
	local cerca = jugadoresCerca(c, 7)
	creature:say(Cine.limpio("*te ofrece la mano... con el puño lleno de hollín*"), TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "zafra", tipo = "MUEVETE", habilidad = "Trato", ms = 1500, jugadores = cerca })
	Avisos.zona({ encuentro = "zafra", tipo = "PELIGRO", ms = 1500, jugadores = cerca, casillas = cas })
	addEvent(function()
		local m = Creature(id)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_POFF)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then doTargetCombatHealth(m or pj, pj, COMBAT_EARTHDAMAGE, -150, -240, CONST_ME_POFF) end
		end
	end, 1500)
	return true
end
zp:register()
local zm = CreatureEvent("ZafraMuerte")
function zm.onDeath(creature)
	zafra[creature:getId()] = nil
	return morir("zafra")
end
zm:register()

-- Abuelo Cascajo (S13): «Caparazón de vidrio» inmune y devuelve el 30 % del daño; se abre 6 s cuando le da el destello
-- de un Ojo de Sol (alguien lo usa a ≤ 12 casillas: cicatriz/ojos.lua llama a Cicatriz.abrirCascajo). «Rueda»: línea de
-- 5 hacia su objetivo cada 16 s (aviso 1,8 s; aquí 2 s en el plano, se usa el de siempre).
local cascajo = {} -- [id] = { abierto = systemTime() de fin, rueda }
function Cicatriz.abrirCascajo(pos)
	for id, s in pairs(cascajo) do
		local c = Creature(id)
		if c and c:getPosition():getDistance(pos) <= 12 then
			s.abierto = systemTime() + 6000
			c:say(Cine.limpio("*el destello le parte el caparazón*"), TALKTYPE_MONSTER_YELL)
			c:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
			for _, p in ipairs(jugadoresCerca(c:getPosition(), 12)) do
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "\161El caparazon del Abuelo Cascajo se abre! Seis segundos.")
			end
			return true
		end
	end
	return false
end
local cp_ = CreatureEvent("CascajoPensar")
function cp_.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = cascajo[id] or { rueda = t + 8000, abierto = 0 }
	cascajo[id] = s
	if s.abierto > t then creature:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS) end
	local v = creature:getTarget()
	if v and v:isPlayer() and t >= s.rueda then
		s.rueda = t + 16000
		creature:say("*se enrosca y rueda*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), v:getPosition())
		linea(creature, creature:getPosition(), dx, dy, 5, "cascajo", "MUEVETE", "Rueda", 35, CONST_ME_GROUNDSHAKER)
	end
	return true
end
cp_:register()
local cd = CreatureEvent("CascajoDanio")
function cd.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local s = cascajo[creature:getId()]
	if primaryType == COMBAT_HEALING or (s and (s.abierto or 0) > systemTime()) then
		return primaryDamage, primaryType, secondaryDamage, secondaryType
	end
	if attacker and attacker:isPlayer() and primaryDamage < 0 then
		local d = math.floor(-primaryDamage * 0.3)
		if d > 0 then doTargetCombatHealth(creature, attacker, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_BLOCKHIT) end
	end
	creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
	return 0, primaryType, 0, secondaryType
end
cd:register()
local cm = CreatureEvent("CascajoMuerte")
function cm.onDeath(creature)
	cascajo[creature:getId()] = nil
	return morir("cascajo")
end
cm:register()

local reloj = GlobalEvent("CicatrizJefesReloj")
function reloj.onThink(interval)
	for clave, r in pairs(relojes) do
		local pos = sitio(clave)
		local tile = pos and Tile(pos)
		if tile and tile:getGround() and not (r.id and Creature(r.id)) and os.time() >= r.proxima then
			local m = Game.createMonster(r.nombre, pos, false, true)
			if m then
				r.id = m:getId()
				pos:sendMagicEffect(CONST_ME_POFF)
				if r.aviso then
					for _, p in ipairs(Game.getSpectators(pos, false, true, 40, 40, 40, 40)) do
						p:sendTextMessage(MESSAGE_EVENT_ADVANCE, r.aviso)
					end
				end
			end
		end
	end
	return true
end
reloj:interval(60000)
reloj:register()
