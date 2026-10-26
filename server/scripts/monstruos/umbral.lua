-- Enemigos del Umbral de Brasa (región 10, nivel 90-100, costa continental al este de las Mesetas, por el Portillo de
-- Basalto). Plano: vault OT-MMO/mapas/region-10/plano.md §5. Tramo 90-100: 74 600 de experiencia por hora, el 20 % de
-- monstruos, ≈ 80 muertes por hora → ≈ 186 al jugador por muerte ≈ 530 de ficha de media (×0,35, server/scripts/experiencia.lua).
-- Vida y daño: los de la región 9 +15-20 %: PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_umbral.mts). Sin el mapa publicado no hay
-- spawns; el Fundidor del Cónclave (Plaza del Fundidor, cada 45 min) y la Madre del Carbón (piso 12 de los Túneles, cada 30
-- min) se crean por reloj solo si su casilla existe.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo del juego usa, comprobado con
-- scratchpad looks.txt contra server/scripts): hellhound 240, ember beast 498, magma crawler 492, lava golem 491, cult
-- believer 132 (gris), burning gladiator 541, lavafungus 1405, lavaworm 1394, lava lurker 1041, clay guardian 333, raging
-- fire 242; la Ascua Desbordada, fire devil 40; jefes de mundo: spellreaper inferniarch 1792 y gorger inferniarch 1797;
-- Moldes de Escoria: the plasmother 238.
-- La regla de la región (umbral/brasa.lua): matarlos suma medio punto de brasa; Templado = un 15 % menos de su daño. Algunas
-- habilidades suman brasa (Mordisco de brasa, Ofrenda).
-- JEFES DORMIDOS (plan de raids §7, regla común): los dos jefes de mundo aparecen quietos y sin atacar (setMoveLocked +
-- setSummonPassive) hasta que un jugador les hace daño; si se quedan solos 60 s vuelven a dormirse en su sitio con la vida
-- entera. Umbral.dormir / Umbral.despertar los usa también la Cámara del Noveno Sello (camara/camara.lua).
-- Avisos nuevos: ninguno; se usan MUÉVETE, INTERRUMPE, DEFIÉNDETE y SEPÁRENSE, que el cliente publicado ya pinta.

local ORO = 3031
local BABA, MAGMA, HONGO, CORAZON = 9637, 16130, 3731, 9636

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function decirM(c, texto, tipo)
	c:say(cp(texto), tipo)
end

Umbral = Umbral or {}
Umbral.BABA, Umbral.MAGMA, Umbral.HONGO, Umbral.CORAZON = BABA, MAGMA, HONGO, CORAZON

-- ── Jefes dormidos ─────────────────────────────────────────────────────────────────────────────────────────────────
local dormidos = {} -- [id] = true
function Umbral.dormir(m)
	if not m then return end
	m:setMoveLocked(true)
	m:setSummonPassive(true)
	pcall(function() m:setTarget(nil) end)
	pcall(function() m:setFollowCreature(nil) end)
	dormidos[m:getId()] = true
end
function Umbral.despertar(m, quien)
	if not m or not dormidos[m:getId()] then return false end
	dormidos[m:getId()] = nil
	m:setMoveLocked(false)
	m:setSummonPassive(false)
	if quien and quien:isPlayer() then m:selectTarget(quien) end
	return true
end
function Umbral.dormido(m)
	return m ~= nil and dormidos[m:getId()] == true
end

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 26, armor = def.armadura or 26 }
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "fire", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = not def.pasivo, hostile = not def.pasivo, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = true, canWalkOnPoison = false,
		},
		light = def.luz or { level = 2, color = 206 },
		voices = def.voces and (function(v) for _, x in ipairs(v) do x.text = cp(x.text) end return v end)(def.voces) or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Umbral.definir = definir

local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end
local FUEGO = { { type = COMBAT_FIREDAMAGE, percent = 40 }, { type = COMBAT_ICEDAMAGE, percent = -20 } }

-- Llanos, Playa y Bosque (90-95) -----------------------------------------------------------------------------------
definir({
	nombre = "Sabueso de Ceniza", descripcion = "un sabueso de ceniza", experiencia = 520, vida = 1750, velocidad = 130,
	outfit = { lookType = 240 }, eventos = { "UmbralMordisco" },
	voces = { interval = 7000, chance = 10, { text = "*olfatea la brasa que llevas*", yell = false } },
	ataques = { melee(260) }, elementos = FUEGO,
	botin = { { id = ORO, chance = 90000, maxCount = 110 }, { id = BABA, chance = 22000 } },
})
definir({
	nombre = "Bestia de Brasa", descripcion = "una bestia de brasa", experiencia = 530, vida = 1900, velocidad = 110,
	outfit = { lookType = 498 }, eventos = { "UmbralEstallido" },
	voces = { interval = 7000, chance = 10, { text = "*crepita por dentro*", yell = false } },
	ataques = { melee(250), { name = "combat", interval = 2000, chance = 30, type = COMBAT_FIREDAMAGE, minDamage = -70, maxDamage = -200, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = FUEGO,
	botin = { { id = ORO, chance = 90000, maxCount = 115 } },
})
definir({
	nombre = "Reptante de Magma", descripcion = "un reptante de magma", experiencia = 530, vida = 1850, velocidad = 100,
	outfit = { lookType = 492 }, eventos = { "UmbralColada" }, armadura = 32,
	voces = { interval = 8000, chance = 10, { text = "*gotea roca fundida*", yell = false } },
	ataques = { melee(260) }, elementos = FUEGO,
	botin = { { id = ORO, chance = 90000, maxCount = 115 }, { id = MAGMA, chance = 15000 } },
})
definir({
	nombre = "Hongo de Ceniza", descripcion = "un hongo de ceniza", experiencia = 520, vida = 1800, velocidad = 70,
	outfit = { lookType = 1405 }, raza = "venom", eventos = { "UmbralEsporas" },
	voces = { interval = 8000, chance = 10, { text = "*suelta una nube gris*", yell = false } },
	ataques = { melee(220), { name = "combat", interval = 2000, chance = 35, type = COMBAT_EARTHDAMAGE, minDamage = -80, maxDamage = -210, range = 5, shootEffect = CONST_ANI_EARTH, target = true } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = -25 }, { type = COMBAT_EARTHDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 90000, maxCount = 110 }, { id = HONGO, chance = 20000 } },
})
-- Sendas del Cónclave, Campos de Escoria y la Grieta (93-98) -------------------------------------------------------
definir({
	nombre = "Elector del Conclave", descripcion = "un Elector del Cónclave", experiencia = 540, vida = 1900, velocidad = 110, raza = "blood",
	outfit = { lookType = 132, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114, lookAddons = 1 }, eventos = { "UmbralOfrenda" },
	voces = { interval = 6000, chance = 12, { text = "La luz se paga. La paga uno.", yell = false }, { text = "¿Cómo te llamas?", yell = false } },
	ataques = { melee(230), { name = "combat", interval = 2000, chance = 40, type = COMBAT_FIREDAMAGE, minDamage = -90, maxDamage = -220, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 95000, maxCount = 125 } },
})
definir({
	nombre = "Portaantorchas del Conclave", descripcion = "un portaantorchas del Cónclave", experiencia = 550, vida = 2000, velocidad = 105, raza = "blood",
	outfit = { lookType = 541 }, eventos = { "UmbralPrender" },
	voces = { interval = 6000, chance = 12, { text = "Que arda lo que no paga.", yell = false } },
	ataques = { melee(240), { name = "combat", interval = 2000, chance = 45, type = COMBAT_FIREDAMAGE, minDamage = -100, maxDamage = -240, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 30 }, { type = COMBAT_HOLYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 95000, maxCount = 130 } },
})
definir({
	nombre = "Golem de Escoria", descripcion = "un gólem de escoria", experiencia = 580, vida = 2900, velocidad = 80,
	outfit = { lookType = 491 }, eventos = { "UmbralCostra" }, armadura = 40, defensa = 32,
	voces = { interval = 8000, chance = 10, { text = "*la costra cruje*", yell = false } },
	ataques = { melee(320) },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 60 }, { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_ICEDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 140 }, { id = MAGMA, chance = 20000 } },
})
definir({
	nombre = "Acechador de la Grieta", descripcion = "un acechador de la Grieta", experiencia = 580, vida = 2400, velocidad = 105,
	outfit = { lookType = 1041 }, eventos = { "UmbralZarpazo" },
	voces = { interval = 8000, chance = 10, { text = "*asoma del borde de la lava*", yell = false } },
	ataques = { melee(300) }, elementos = FUEGO,
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 135 }, { id = CORAZON, chance = 3000 } },
})
definir({
	nombre = "Igneo del Umbral", descripcion = "un ígneo del Umbral", experiencia = 570, vida = 2200, velocidad = 115,
	outfit = { lookType = 242 }, eventos = { "UmbralLlamarada" },
	voces = { interval = 7000, chance = 10, { text = "*la llama dice tres y dos*", yell = false } },
	ataques = { melee(240), { name = "combat", interval = 2000, chance = 45, type = COMBAT_FIREDAMAGE, minDamage = -110, maxDamage = -250, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 100 }, { type = COMBAT_ICEDAMAGE, percent = -30 } },
	inmunidades = { { type = "fire", combat = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 130 }, { id = CORAZON, chance = 4000 } },
})
definir({
	nombre = "Gusano de Lava", descripcion = "un gusano de lava", experiencia = 560, vida = 2100, velocidad = 90,
	outfit = { lookType = 1394 }, eventos = { "UmbralEmerger" },
	voces = { interval = 8000, chance = 10, { text = "*el suelo se abomba*", yell = false } },
	ataques = { melee(280) }, elementos = FUEGO,
	botin = { { id = ORO, chance = 95000, maxCount = 125 }, { id = MAGMA, chance = 12000 } },
})
definir({
	nombre = "Custodio de Basalto", descripcion = "un custodio de basalto", experiencia = 600, vida = 3000, velocidad = 85,
	outfit = { lookType = 333 }, raza = "undead", eventos = { "UmbralSello" }, armadura = 42, defensa = 34,
	voces = { interval = 8000, chance = 10, { text = "*la piedra recuerda un turno que nadie hizo*", yell = false } },
	ataques = { melee(330) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_FIREDAMAGE, percent = 30 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 145 } },
})
-- la regla: la Ascua Desbordada (sale a quien se desborda, umbral/brasa.lua)
definir({
	nombre = "Ascua Desbordada", descripcion = "una ascua desbordada", experiencia = 200, vida = 1500, velocidad = 120,
	outfit = { lookType = 40 }, armadura = 24,
	voces = { interval = 5000, chance = 15, { text = "*chisporrotea*", yell = false } },
	ataques = { melee(200), { name = "combat", interval = 2000, chance = 40, type = COMBAT_FIREDAMAGE, minDamage = -60, maxDamage = -160, range = 3, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = FUEGO,
	botin = { { id = ORO, chance = 100000, maxCount = 50 } },
})
-- Jefes de mundo -----------------------------------------------------------------------------------------------------------
definir({
	nombre = "El Fundidor del Conclave", descripcion = "el Fundidor del Cónclave, que funde las piezas de los faros", experiencia = 15000, vida = 48000, velocidad = 90,
	outfit = { lookType = 1792 }, jefe = true, defensa = 38, armadura = 38,
	eventos = { "FundidorPensar", "FundidorDanio", "FundidorMuerte" },
	voces = { interval = 8000, chance = 15, { text = "Nueve lentes. Una luz. Un portador.", yell = true } },
	ataques = { melee(360), { name = "combat", interval = 2000, chance = 40, type = COMBAT_FIREDAMAGE, minDamage = -130, maxDamage = -280, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = FUEGO, inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 700 }, { id = MAGMA, chance = 100000, maxCount = 2 }, { id = CORAZON, chance = 60000 } },
})
definir({
	nombre = "La Madre del Carbon", descripcion = "la Madre del Carbón, que incuba la brasa", experiencia = 9000, vida = 28000, velocidad = 70,
	outfit = { lookType = 1797 }, jefe = true, defensa = 34, armadura = 36,
	eventos = { "MadrePensar", "MadreDanio", "MadreMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*el nido late: tres y dos*", yell = false } },
	ataques = { melee(330) }, elementos = FUEGO,
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 520 }, { id = MAGMA, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Molde de Escoria", descripcion = "un molde de escoria que protege al Fundidor", experiencia = 200, vida = 2000, velocidad = 0,
	outfit = { lookType = 238 }, ataques = {},
})

local function jugadoresCerca(pos, r)
	return Game.getSpectators(pos, false, true, r, r, r, r)
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature()
end
local function dirHacia(a, b)
	local dx, dy = b.x - a.x, b.y - a.y
	if math.abs(dx) >= math.abs(dy) then return dx >= 0 and 1 or -1, 0 end
	return 0, dy >= 0 and 1 or -1
end
local esperas = {}
local function toca(c, clave, ms)
	local k = c:getId() .. clave
	if systemTime() < (esperas[k] or 0) then return false end
	esperas[k] = systemTime() + ms
	return true
end
-- zona r × r alrededor de un centro con aviso; al vencer, golpe por % de vida y efecto. forma: nil (cuadrado), "cruz" o
-- "anillo" (solo las casillas a distancia r)
local function zona(m, centro, r, ms, habilidad, tipoAviso, pct, tipoC, efecto, despues, forma)
	local cas = {}
	for dy = -r, r do for dx = -r, r do
		local d = math.max(math.abs(dx), math.abs(dy))
		local ok = (forma == "cruz" and (dx == 0 or dy == 0)) or (forma == "anillo" and d >= r - 1) or (forma == nil)
		if ok then local q = Position(centro.x + dx, centro.y + dy, centro.z); local t = Tile(q); if t and t:getGround() then cas[#cas + 1] = q end end
	end end
	local cerca = jugadoresCerca(centro, 8)
	Avisos.anunciar({ encuentro = habilidad .. ":" .. m:getId(), tipo = tipoAviso, habilidad = habilidad, ms = ms, jugadores = cerca })
	Avisos.zona({ encuentro = habilidad .. ":" .. m:getId(), tipo = "PELIGRO", ms = ms, jugadores = cerca, casillas = cas })
	local mid = m:getId()
	addEvent(function()
		local mm = Creature(mid)
		if not mm then return end
		for _, q in ipairs(cas) do
			q:sendMagicEffect(efecto)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				local d = math.floor(pj:getMaxHealth() * pct / 100)
				if d > 0 then doTargetCombatHealth(mm, pj, tipoC, -d, -d, efecto) end
				if despues then despues(pj) end
			end
		end
	end, ms)
end
Umbral.zona = zona
local function silenciar(pj, ms, texto)
	local s = Condition(CONDITION_MUTED)
	s:setParameter(CONDITION_PARAM_TICKS, ms)
	pj:addCondition(s)
	local s2 = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 1)
	s2:setParameter(CONDITION_PARAM_TICKS, ms)
	pj:addCondition(s2)
	pj:getPosition():sendMagicEffect(CONST_ME_SOUND_PURPLE)
	if texto then pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto)) end
end
local function brasa(pj, dec)
	if Umbral.cargar and Umbral.alRasoEn and Umbral.alRasoEn(pj:getPosition()) then Umbral.cargar(pj, dec) end
end

-- Sabueso: «Mordisco de brasa», a su objetivo pegado un 10 % y un punto de brasa, cada 12 s
local mordisco = CreatureEvent("UmbralMordisco")
function mordisco.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 and toca(creature, "mordisco", 12000) then
		decirM(creature, "*muerde y deja brasa en la herida*", TALKTYPE_MONSTER_SAY)
		local d = math.floor(t:getMaxHealth() * 0.10)
		doTargetCombatHealth(creature, t, COMBAT_FIREDAMAGE, -d, -d, CONST_ME_HITBYFIRE)
		brasa(t, 10)
	end
	return true
end
mordisco:register()
-- Bestia de Brasa: «Estallido» 3 × 3 a su alrededor (aviso 1,8 s), cada 15 s
local estallido = CreatureEvent("UmbralEstallido")
function estallido.onThink(creature)
	if creature:getTarget() and toca(creature, "estallido", 15000) then
		decirM(creature, "*se hincha de brasa*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Estallido", "MUEVETE", 20, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA)
	end
	return true
end
estallido:register()
-- Reptante de Magma: «Colada» en línea de 4 hacia su objetivo (aviso 1,8 s), cada 14 s
local colada = CreatureEvent("UmbralColada")
function colada.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "colada", 14000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*escupe una colada*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "colada:" .. creature:getId(), "MUEVETE", "Colada", 20, CONST_ME_FIREAREA)
	end
	return true
end
colada:register()
-- Hongo de Ceniza: «Esporas», silencia 2 s a quien esté a ≤ 1 (aviso 1,5 s: apártate), cada 15 s
local esporas = CreatureEvent("UmbralEsporas")
function esporas.onThink(creature)
	if not creature:getTarget() or not toca(creature, "esporas", 15000) then return true end
	local id = creature:getId()
	decirM(creature, "*se abre*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "esporas:" .. id, tipo = "MUEVETE", habilidad = "Esporas de ceniza", ms = 1500, jugadores = jugadoresCerca(creature:getPosition(), 6) })
	addEvent(function()
		local m = Creature(id)
		if not m then return end
		m:getPosition():sendMagicEffect(CONST_ME_POFF)
		for _, pj in ipairs(jugadoresCerca(m:getPosition(), 1)) do silenciar(pj, 2000, "Las esporas de ceniza te llenan la boca: no puedes lanzar hechizos.") end
	end, 1500)
	return true
end
esporas:register()
-- Elector del Cónclave: «Ofrenda», 1,5 s escribiendo nombres (aviso: interrúmpelo); si no recibe un golpe, dos puntos de
-- brasa a cada jugador a ≤ 3 («te apunta para la luz»). Cada 16 s
local ofreciendo = {}
local ofrenda = CreatureEvent("UmbralOfrenda")
function ofrenda.onThink(creature)
	if not creature:getTarget() or not toca(creature, "ofrenda", 16000) then return true end
	local id = creature:getId()
	ofreciendo[id] = creature:getHealth()
	decirM(creature, "*escribe tu nombre en una lista*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "ofrenda:" .. id, tipo = "INTERRUMPE", habilidad = "Ofrenda del Cónclave", ms = 1500, jugadores = jugadoresCerca(creature:getPosition(), 6) })
	addEvent(function()
		local m = Creature(id)
		local antes = ofreciendo[id]
		ofreciendo[id] = nil
		if not m then return end
		if antes and m:getHealth() < antes then decirM(m, "*la lista se le cae*", TALKTYPE_MONSTER_SAY); return end
		for _, pj in ipairs(jugadoresCerca(m:getPosition(), 3)) do
			brasa(pj, 20)
			pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Elector te apunta para la luz: dos puntos de brasa."))
		end
	end, 1500)
	return true
end
ofrenda:register()
-- Portaantorchas: «Prender» 3 × 3 bajo su objetivo (aviso 1,8 s), cada 15 s
local prender = CreatureEvent("UmbralPrender")
function prender.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "prender", 15000) then
		decirM(creature, "*lanza la antorcha*", TALKTYPE_MONSTER_SAY)
		zona(creature, t:getPosition(), 1, 1800, "Prender", "MUEVETE", 22, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA)
	end
	return true
end
prender:register()
-- Gólem de Escoria: «Costra», recibe un 30 % menos de daño mientras le quede más de la mitad de la vida
local costra = CreatureEvent("UmbralCostra")
function costra.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and creature:getHealth() > creature:getMaxHealth() * 0.5 then
		if math.random(5) == 1 then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT) end
		return math.floor(primaryDamage * 0.7), primaryType, math.floor(secondaryDamage * 0.7), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
costra:register()
-- Acechador de la Grieta: «Zarpazo», si su objetivo está a 2-5, lo arrastra a su lado y le quita un 10 %, cada 14 s
local zarpazo = CreatureEvent("UmbralZarpazo")
function zarpazo.onThink(creature)
	local t = creature:getTarget()
	if not (t and t:isPlayer()) then return true end
	local p, q = creature:getPosition(), t:getPosition()
	local d = p:getDistance(q)
	if d >= 2 and d <= 5 and q.z == p.z and toca(creature, "zarpazo", 14000) then
		decirM(creature, "*te engancha con la zarpa*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(p, q)
		local junto = Position(p.x + dx, p.y + dy, p.z)
		if pisable(junto) then t:teleportTo(junto, true); junto:sendMagicEffect(CONST_ME_POFF) end
		local dd = math.floor(t:getMaxHealth() * 0.10)
		doTargetCombatHealth(creature, t, COMBAT_FIREDAMAGE, -dd, -dd, CONST_ME_HITBYFIRE)
	end
	return true
end
zarpazo:register()
-- Ígneo: «Llamarada» en cruz de 3 (aviso 1,8 s), cada 14 s
local llamarada = CreatureEvent("UmbralLlamarada")
function llamarada.onThink(creature)
	if creature:getTarget() and toca(creature, "llamarada", 14000) then
		decirM(creature, "*se estira en cruz*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 3, 1800, "Llamarada", "MUEVETE", 22, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA, nil, "cruz")
	end
	return true
end
llamarada:register()
-- Gusano de Lava: «Emerger» 3 × 3 bajo su objetivo (aviso 1,8 s), cada 15 s
local emerger = CreatureEvent("UmbralEmerger")
function emerger.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "emerger", 15000) then
		decirM(creature, "*se hunde en la roca*", TALKTYPE_MONSTER_SAY)
		zona(creature, t:getPosition(), 1, 1800, "Emerger", "MUEVETE", 22, COMBAT_FIREDAMAGE, CONST_ME_GROUNDSHAKER)
	end
	return true
end
emerger:register()
-- Custodio de Basalto: «Sello», la primera vez que baja del 30 %, 3 s inmune y se cura un 10 %
local sellado = {}
local sello = CreatureEvent("UmbralSello")
function sello.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then return primaryDamage, primaryType, secondaryDamage, secondaryType end
	local id = creature:getId()
	local s = sellado[id]
	if s and systemTime() < s then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT); return 0, primaryType, 0, secondaryType end
	if s == nil and creature:getHealth() + primaryDamage <= creature:getMaxHealth() * 0.3 then
		sellado[id] = systemTime() + 3000
		decirM(creature, "*se sella en basalto*", TALKTYPE_MONSTER_SAY)
		creature:addHealth(math.floor(creature:getMaxHealth() * 0.10))
		creature:getPosition():sendMagicEffect(CONST_ME_STONES)
		return 0, primaryType, 0, secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
sello:register()

-- ── Jefes por reloj: solo si la casilla existe (mapa publicado); aparecen DORMIDOS ───────────────────────────────────
local function sitio(clave)
	local p = UmbralPlano and UmbralPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	fundidor = { nombre = "El Fundidor del Conclave", cada = 45 * 60, id = nil, proxima = 0, solo = nil,
		aviso = "En la Plaza del Fundidor, el yunque roto vuelve a sonar: el Fundidor del Cónclave espera a que alguien se atreva." },
	madre = { nombre = "La Madre del Carbon", cada = 30 * 60, id = nil, proxima = 0, solo = nil },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end
local function despertarSi(creature, attacker)
	if Umbral.dormido(creature) and attacker and (attacker:isPlayer() or (attacker:getMaster() and attacker:getMaster():isPlayer())) then
		Umbral.despertar(creature, attacker:isPlayer() and attacker or attacker:getMaster())
		decirM(creature, "*despierta*", TALKTYPE_MONSTER_YELL)
	end
end
-- El Fundidor del Cónclave (S13): «Colada» en cruz de 5 (aviso 2 s) cada 14 s; al 50 %, dos Moldes de Escoria que lo hacen
-- inmune mientras vivan
local fundidor = {}
local fpe = CreatureEvent("FundidorPensar")
function fpe.onThink(creature)
	if Umbral.dormido(creature) then return true end
	local id, t = creature:getId(), systemTime()
	local s = fundidor[id] or { colada = t + 6000, moldes = {} }
	fundidor[id] = s
	if not s.mitad and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		s.mitad = true
		decirM(creature, "¡Moldes! ¡Que la escoria me cubra!", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for _, d in ipairs({ { -4, 0 }, { 4, 0 } }) do
			local m = Game.createMonster("Molde de Escoria", Position(p.x + d[1], p.y + d[2], p.z), false, true)
			if m then s.moldes[#s.moldes + 1] = m:getId() end
		end
		for _, pj in ipairs(jugadoresCerca(p, 10)) do pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Los Moldes de Escoria protegen al Fundidor: mientras vivan no se le puede herir.")) end
	end
	if creature:getTarget() and t >= s.colada then
		s.colada = t + 14000
		decirM(creature, "*vuelca el crisol: colada*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 5, 2000, "Colada", "MUEVETE", 24, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA, nil, "cruz")
	end
	return true
end
fpe:register()
local fda = CreatureEvent("FundidorDanio")
function fda.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then return primaryDamage, primaryType, secondaryDamage, secondaryType end
	despertarSi(creature, attacker)
	if Umbral.dormido(creature) then return 0, primaryType, 0, secondaryType end   -- dormido: solo lo despierta (y lo hiere) un jugador
	local s = fundidor[creature:getId()]
	if s and s.mitad then
		for _, uid in ipairs(s.moldes) do
			if Creature(uid) then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT); return 0, primaryType, 0, secondaryType end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
fda:register()
local fmu = CreatureEvent("FundidorMuerte")
function fmu.onDeath(creature)
	local s = fundidor[creature:getId()]
	for _, uid in ipairs(s and s.moldes or {}) do local u = Creature(uid); if u then u:remove() end end
	fundidor[creature:getId()] = nil
	return morir("fundidor")
end
fmu:register()
-- La Madre del Carbón (T7): «Incubar» en anillo a 2-3 (aviso 2 s) cada 12 s; al 50 %, tres Gusanos de Lava
local madre = {}
local mpe = CreatureEvent("MadrePensar")
function mpe.onThink(creature)
	if Umbral.dormido(creature) then return true end
	local id = creature:getId()
	if not madre[id] and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		madre[id] = true
		decirM(creature, "*el nido se abre*", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for _, d in ipairs({ { -3, 0 }, { 3, 0 }, { 0, 3 } }) do Game.createMonster("Gusano de Lava", Position(p.x + d[1], p.y + d[2], p.z), false, true) end
	end
	if creature:getTarget() and toca(creature, "incubar", 12000) then
		decirM(creature, "*incuba brasa*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 3, 2000, "Incubar", "MUEVETE", 25, COMBAT_FIREDAMAGE, CONST_ME_FIREAREA, nil, "anillo")
	end
	return true
end
mpe:register()
local mda = CreatureEvent("MadreDanio")
function mda.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING then
		despertarSi(creature, attacker)
		if Umbral.dormido(creature) then return 0, primaryType, 0, secondaryType end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
mda:register()
local mmu = CreatureEvent("MadreMuerte")
function mmu.onDeath(creature)
	madre[creature:getId()] = nil
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 10)) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("La Madre del Carbón se apaga. Junto al nido, un altar con un sello de la Guardia que alguien escondió aquí hace mucho."))
	end
	return morir("madre")
end
mmu:register()
local reloj = GlobalEvent("UmbralJefesReloj")
function reloj.onThink(interval)
	for clave, r in pairs(relojes) do
		local pos = sitio(clave)
		local tile = pos and Tile(pos)
		local m = r.id and Creature(r.id)
		if m then
			-- despierto y sin nadie cerca 60 s: vuelve a dormirse en su sitio, con la vida entera (sin atajos ni pull)
			if not Umbral.dormido(m) and #jugadoresCerca(m:getPosition(), 12) == 0 then
				r.solo = r.solo or os.time()
				if os.time() - r.solo >= 60 then
					r.solo = nil
					if clave == "fundidor" then local s = fundidor[m:getId()]; for _, uid in ipairs(s and s.moldes or {}) do local u = Creature(uid); if u then u:remove() end end; fundidor[m:getId()] = nil end
					madre[m:getId()] = nil
					m:addHealth(m:getMaxHealth() - m:getHealth())
					m:teleportTo(pos, true)
					Umbral.dormir(m)
				end
			else
				r.solo = nil
				if Umbral.dormido(m) and m:getPosition():getDistance(pos) > 0 then m:teleportTo(pos, true) end
			end
		elseif tile and tile:getGround() and os.time() >= r.proxima then
			m = Game.createMonster(r.nombre, pos, false, true)
			if m then
				r.id = m:getId()
				Umbral.dormir(m)
				pos:sendMagicEffect(CONST_ME_POFF)
				if r.aviso then
					for _, p in ipairs(Game.getSpectators(pos, false, true, 40, 40, 40, 40)) do
						p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(r.aviso))
					end
				end
			end
		end
	end
	return true
end
reloj:interval(10000)
reloj:register()

-- !umbral ...: SOLO PRUEBAS (MODO_PRUEBAS o PRUEBA_JUEGO, y los «Qa …»). «estado»: los dos jefes de mundo (dormido, sitio,
-- vida); «ir fundidor|madre»: junto al jefe; «pegar N»: daño de JUGADOR al jefe de mundo más cercano (lo despierta);
-- «ya fundidor|madre»: que aparezca ahora
local prueba = TalkAction("!umbral")
function prueba.onSay(player, words, param)
	if not (MODO_PRUEBAS or PRUEBA_JUEGO) or not (player:getName():find("^Qa ") or player:getName():find("^Prueba ")) then
		return false
	end
	local que, a = param:match("^(%a+)%s*(%S*)$")
	local partes = {}
	if que == "ya" and relojes[a] then
		relojes[a].proxima = 0
	elseif que == "ir" and relojes[a] and relojes[a].id and Creature(relojes[a].id) then
		local q = Creature(relojes[a].id):getPosition()
		player:teleportTo(Position(q.x, q.y + 2, q.z))
	elseif que == "pegar" then
		for _, r in pairs(relojes) do
			local m = r.id and Creature(r.id)
			if m and m:getPosition():getDistance(player:getPosition()) <= 8 then
				local n = tonumber(a) or 500
				doTargetCombatHealth(player:getId(), m, COMBAT_PHYSICALDAMAGE, -n, -n, CONST_ME_DRAWBLOOD)
			end
		end
	end
	for clave, r in pairs(relojes) do
		local m = r.id and Creature(r.id)
		partes[#partes + 1] = ("%s: %s"):format(clave, m and ("%s %s %d%% obj=%s"):format(Umbral.dormido(m) and "dormido" or "despierto", m:getPosition():toString(), math.floor(100 * m:getHealth() / m:getMaxHealth()), m:getTarget() and m:getTarget():getName() or "-") or ("sin crear, próximo en " .. math.max(0, r.proxima - os.time()) .. " s"))
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Umbral: " .. table.concat(partes, " · ")))
	return false
end
prueba:separator(" ")
prueba:groupType("normal")
prueba:register()
