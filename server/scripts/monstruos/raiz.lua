-- Enemigos de la Isla de la Raíz Antigua (región 6, nivel 50-60, al oeste-suroeste de la isla, solo en barco). Plano:
-- vault OT-MMO/mapas/region-6/plano.md §5. Tramo 50-60: 41 500 de experiencia por hora, el 20 % de monstruos, ≈ 80
-- muertes por hora → ≈ 297 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño extrapolados de la Cicatriz (+35 %): PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_raiz.mts). Sin el mapa publicado no
-- hay spawns; Fresno el Olvidado (cada 10 min), el Tronco Gimiente (cada 45 min) y el Nudo Viejo (piso 12 de la Senda,
-- cada 30 min) se crean por reloj solo si su casilla existe.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo usa salvo el Eco, que es el Eco de Ceniza
-- del plano): haunted treeling 310, dark faun 980, emerald damselfly 528, kollos 458, thornfire wolf 414, werebear 720,
-- salamander 529, elf scout 64, dryad 137, leaf golem 567, wilting leaf golem 573, elf arcanist 63, white deer 400. Los
-- «recolor» del plano quedan para cuando haya arte propio.
-- El Lazo (raiz/lazo.lua): el Olvidado reconoce a quien está Ligado (su Flecha del Hilo no le hace daño) y el Gemido
-- del Tronco Gimiente solo muerde a quien no lo está.
-- Avisos nuevos: ninguno; se usan MUÉVETE, INTERRUMPE y DEFIÉNDETE, que el cliente publicado ya pinta.

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 50-60 (plano §10): hojas de plata (some special
-- leaves), corteza dura (bear paw), hilo de seda (spider silk), pétalo de orquídea (frog leaf), musgo de savia (whisper moss)
-- el pétalo era el «frog leaf» 3693, una planta del suelo que no se puede recoger: desde el 27-oct, la «holy orchid» 5922
-- (items.xml propio «petalo de orquidea»), para que se pueda saquear y sirva al crafteo 50-60.
local ORO, HOJAS, CORTEZA, SEDA, PETALO, MUSGO = 3031, 120, 5896, 5879, 5922, 4827

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function decirM(c, texto, tipo)
	c:say(cp(texto), tipo)
end

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 18, armor = def.armadura or 18 }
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
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 },
		voices = def.voces and (function(v) for _, x in ipairs(v) do x.text = cp(x.text) end return v end)(def.voces) or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Raiz = Raiz or {}
Raiz.definir = definir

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

-- Ribera, Mil Troncos y Senda 8-9 (50-54) -----------------------------------------------------------------------------
definir({
	nombre = "Retono Arraigado", descripcion = "un retoño arraigado", experiencia = 240, vida = 700, velocidad = 80,
	outfit = { lookType = 310 }, cadaver = 0, raza = "venom", eventos = { "RaizRaices" },
	ataques = { melee(130) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 85000, maxCount = 60 }, { id = HOJAS, chance = 15000 } },
})
definir({
	nombre = "Zarcillo Errante", descripcion = "un zarcillo errante", experiencia = 250, vida = 650, velocidad = 95,
	outfit = { lookType = 980 }, cadaver = 0, eventos = { "RaizEspora" },
	voces = { interval = 7000, chance = 10, { text = "*las hojas susurran*", yell = false } },
	ataques = { melee(140) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 30 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 60 }, { id = HOJAS, chance = 15000 } },
})
definir({
	nombre = "Luciernaga Gigante", descripcion = "una luciérnaga gigante", experiencia = 240, vida = 600, velocidad = 110,
	outfit = { lookType = 528 }, cadaver = 0, raza = "venom", eventos = { "RaizMotas" }, luz = { level = 3, color = 210 },
	ataques = { melee(125, { type = COMBAT_ENERGYDAMAGE }) },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 30 }, { type = COMBAT_ICEDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 80000, maxCount = 55 } },
})
definir({
	nombre = "Mantis de Hoja", descripcion = "una mantis de hoja", experiencia = 270, vida = 800, velocidad = 100,
	outfit = { lookType = 458 }, cadaver = 0, raza = "venom", armadura = 25, defensa = 22,
	ataques = { melee(150, { condition = sangrado(60) }) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 65 } },
})
definir({
	nombre = "Lobo de Corteza", descripcion = "un lobo de corteza", experiencia = 255, vida = 820, velocidad = 105,
	outfit = { lookType = 414 }, cadaver = 0, eventos = { "RaizAullido" },
	voces = { interval = 6000, chance = 10, { text = "*aúlla entre los troncos*", yell = false } },
	ataques = { melee(150) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 20 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 60 }, { id = CORTEZA, chance = 12000 } },
})
definir({
	nombre = "Oso de Musgo", descripcion = "un oso de musgo", experiencia = 280, vida = 1100, velocidad = 85,
	outfit = { lookType = 720 }, cadaver = 0, eventos = { "CicatrizEmbestida" }, armadura = 22,
	ataques = { melee(165) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 25 }, { type = COMBAT_FIREDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 90000, maxCount = 70 }, { id = CORTEZA, chance = 20000 }, { id = MUSGO, chance = 12000 } },
})

-- Claros, Cañada, Calvas y Senda 10-12 (53-60) ---------------------------------------------------------------------------
definir({
	nombre = "Salamandra de Cascada", descripcion = "una salamandra de cascada", experiencia = 285, vida = 900, velocidad = 95,
	outfit = { lookType = 529 }, cadaver = 0, eventos = { "RaizChorro" },
	ataques = { melee(160, { type = COMBAT_ICEDAMAGE }) },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = -20 }, { type = COMBAT_ICEDAMAGE, percent = 50 } },
	inmunidades = { { type = "drown", combat = true, condition = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 70 } },
})
definir({
	nombre = "Olvidado", descripcion = "un olvidado", experiencia = 300, vida = 900, velocidad = 100, distancia = 4,
	outfit = { lookType = 64 }, cadaver = 0, eventos = { "RaizFlechaHilo" },
	voces = { interval = 6000, chance = 14, { text = "¿Quién eres?", yell = false }, { text = "...yo tenía un nombre...", yell = false } },
	ataques = { melee(80), { name = "combat", interval = 2000, chance = 70, type = COMBAT_PHYSICALDAMAGE, minDamage = -60, maxDamage = -170, range = 6, shootEffect = CONST_ANI_ARROW, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 75 }, { id = SEDA, chance = 10000 } },
})
definir({
	nombre = "Driada Marchita", descripcion = "una dríada marchita", experiencia = 310, vida = 760, velocidad = 90, distancia = 3,
	outfit = { lookType = 137 }, cadaver = 0, eventos = { "RaizCanto" },
	voces = { interval = 7000, chance = 12, { text = "*canta una nana sin palabras*", yell = false } },
	ataques = { melee(90), { name = "combat", interval = 2000, chance = 60, type = COMBAT_EARTHDAMAGE, minDamage = -70, maxDamage = -160, range = 5, shootEffect = CONST_ANI_EARTH, target = true } },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 90000, maxCount = 75 }, { id = PETALO, chance = 25000 }, { id = SEDA, chance = 10000 } },
})
definir({
	nombre = "Eco de Juramento", descripcion = "un eco de juramento", experiencia = 330, vida = 950, velocidad = 95,
	outfit = { lookType = 2014 }, cadaver = 0, raza = "undead", eventos = { "RaizCeniza" },
	voces = { interval = 7000, chance = 12, { text = "...y no volverá...", yell = false }, { text = "*repite tu último golpe*", yell = false } },
	ataques = { melee(175) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 40 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 80000, maxCount = 70 } },
})
definir({
	nombre = "Ent de Raiz", descripcion = "un ent de raíz", experiencia = 360, vida = 1300, velocidad = 60,
	outfit = { lookType = 567 }, cadaver = 0, eventos = { "CicatrizMartillazo" }, armadura = 28, defensa = 25,
	ataques = { melee(210) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 95000, maxCount = 90 }, { id = CORTEZA, chance = 25000 }, { id = MUSGO, chance = 15000 } },
})
definir({
	nombre = "Cierva Blanca", descripcion = "una cierva blanca", experiencia = 0, vida = 400, velocidad = 120, pasivo = true, huye = 400,
	outfit = { lookType = 400 }, cadaver = 0,
	voces = { interval = 9000, chance = 10, { text = "*te mira y no huye*", yell = false } },
})

-- Jefes de mundo -----------------------------------------------------------------------------------------------------------
definir({
	nombre = "Fresno el Olvidado", descripcion = "Fresno el Olvidado, el guardabosque sin nombre", experiencia = 3000, vida = 6500, velocidad = 105, distancia = 3,
	outfit = { lookType = 63 }, cadaver = 0, jefe = true, eventos = { "FresnoPensar", "FresnoMuerte" }, defensa = 25, armadura = 25,
	voces = { interval = 8000, chance = 15, { text = "Lo juré. No recuerdo qué. Pero lo juré.", yell = false } },
	ataques = { melee(120), { name = "combat", interval = 2000, chance = 70, type = COMBAT_PHYSICALDAMAGE, minDamage = -90, maxDamage = -200, range = 6, shootEffect = CONST_ANI_ARROW, target = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 260 }, { id = SEDA, chance = 60000, maxCount = 2 } },
})
definir({
	nombre = "Tronco Gimiente", descripcion = "el Tronco Gimiente", experiencia = 9000, vida = 24000, velocidad = 50,
	outfit = { lookType = 573 }, cadaver = 0, jefe = true, defensa = 30, armadura = 30,
	eventos = { "TroncoPensar", "TroncoDanio", "TroncoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*la corteza cruje como un gemido*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 50 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 420 }, { id = CORTEZA, chance = 100000, maxCount = 3 }, { id = MUSGO, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Nudo Viejo", descripcion = "el Nudo Viejo, un ent de raíz enorme", experiencia = 4500, vida = 9000, velocidad = 55,
	outfit = { lookType = 567 }, cadaver = 0, jefe = true, defensa = 28, armadura = 28,
	eventos = { "CicatrizMartillazo", "NudoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*todas las raíces tiran a la vez*", yell = false } },
	ataques = { melee(220) },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 320 }, { id = CORTEZA, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Retono del Tronco", descripcion = "un retoño del Tronco Gimiente", experiencia = 120, vida = 500, velocidad = 70,
	outfit = { lookType = 310 }, cadaver = 0, ataques = { melee(90) },
})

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
local esperas = {}
local function toca(c, clave, ms)
	local k = c:getId() .. clave
	if systemTime() < (esperas[k] or 0) then return false end
	esperas[k] = systemTime() + ms
	return true
end
local function ligado(p)
	return Raiz.ligado and Raiz.ligado(p) or false
end
-- zona 3 × 3 (o una casilla) con aviso; al vencer, golpe por % de vida y efecto
local function zona(m, centro, r, ms, habilidad, tipoAviso, pct, tipoC, efecto, despues)
	local cas = {}
	for dy = -r, r do for dx = -r, r do local q = Position(centro.x + dx, centro.y + dy, centro.z); if pisable(q) then cas[#cas + 1] = q end end end
	local cerca = jugadoresCerca(centro, 7)
	Avisos.anunciar({ encuentro = habilidad .. ":" .. m:getId(), tipo = tipoAviso, habilidad = habilidad, ms = ms, jugadores = cerca })
	Avisos.zona({ encuentro = habilidad .. ":" .. m:getId(), tipo = "PELIGRO", ms = ms, jugadores = cerca, casillas = cas })
	local mid = m:getId()
	addEvent(function()
		local mm = Creature(mid)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(efecto)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				local d = math.floor(pj:getMaxHealth() * pct / 100)
				if d > 0 then doTargetCombatHealth(mm or pj, pj, tipoC, -d, -d, efecto) end
				if despues then despues(pj) end
			end
		end
	end, ms)
end

-- Retoño Arraigado: «Raíz», inmoviliza 2 s al más lejano a ≤ 6 (aviso 1,5 s en el suelo), cada 14 s
local raices = CreatureEvent("RaizRaices")
function raices.onThink(creature)
	if not creature:getTarget() or not toca(creature, "raiz", 14000) then return true end
	local lejos, d = nil, -1
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 6)) do
		local dd = p:getPosition():getDistance(creature:getPosition())
		if dd > d then lejos, d = p, dd end
	end
	if not lejos then return true end
	decirM(creature, "*hunde las raíces*", TALKTYPE_MONSTER_SAY)
	zona(creature, lejos:getPosition(), 0, 1500, "Raíz", "MUEVETE", 4, COMBAT_EARTHDAMAGE, CONST_ME_SMALLPLANTS, function(pj)
		local c = Condition(CONDITION_PARALYZE)
		c:setParameter(CONDITION_PARAM_TICKS, 2000)
		c:setFormula(-0.9, 0, -0.9, 0)
		pj:addCondition(c)
		pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Las raices te sujetan los tobillos."))
	end)
	return true
end
raices:register()

-- Zarcillo Errante: escupe espora en línea de 5 hacia su objetivo (aviso 1,5 s), cada 13 s
local espora = CreatureEvent("RaizEspora")
function espora.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 5 and toca(creature, "espora", 13000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*escupe una nube de esporas*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 5, "espora:" .. creature:getId(), "MUEVETE", "Espora", 16, CONST_ME_POFF)
	end
	return true
end
espora:register()

-- Luciérnaga Gigante: motas de luz sobre su objetivo (3 × 3, aviso 1,5 s; el «ciega 2 s» del plano es daño de energía)
local motas = CreatureEvent("RaizMotas")
function motas.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "motas", 15000) then
		zona(creature, t:getPosition(), 1, 1500, "Motas de luz", "MUEVETE", 14, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA)
	end
	return true
end
motas:register()

-- Lobo de Corteza: aullido (aviso 1 s) que da +20 % de velocidad 6 s a los lobos de la manada a ≤ 6, cada 16 s
local aullido = CreatureEvent("RaizAullido")
function aullido.onThink(creature)
	if not creature:getTarget() or not toca(creature, "aullido", 16000) then return true end
	decirM(creature, "*AÚÚÚ*", TALKTYPE_MONSTER_YELL)
	local p = creature:getPosition()
	for _, c in ipairs(Game.getSpectators(p, false, false, 6, 6, 6, 6)) do
		if c:isMonster() and c:getName() == "Lobo de Corteza" then
			local h = Condition(CONDITION_HASTE)
			h:setParameter(CONDITION_PARAM_TICKS, 6000)
			h:setFormula(0.2, 0, 0.2, 0)
			c:addCondition(h)
			c:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
	end
	return true
end
aullido:register()

-- Salamandra de Cascada: línea de agua de 4 que empuja 2 casillas (aviso 1,8 s), cada 14 s
local chorro = CreatureEvent("RaizChorro")
function chorro.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "chorro", 14000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*escupe un chorro de agua turquesa*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "chorro:" .. creature:getId(), "MUEVETE", "Chorro", 18, CONST_ME_WATERSPLASH, function(pj)
			local q = pj:getPosition()
			for _ = 1, 2 do
				local s = Position(q.x + dx, q.y + dy, q.z)
				if not pisable(s) then break end
				pj:teleportTo(s, true)
				q = s
			end
		end)
	end
	return true
end
chorro:register()

-- Olvidado: «Flecha del Hilo» en línea de 6 (aviso 1,5 s), cada 15 s. A quien está Ligado a una piedra lo reconoce:
-- la flecha le pasa de largo («¿quién eres?»)
local function flechaHilo(creature, cadenas, pct, enc)
	local t = creature:getTarget()
	if not t or not t:isPlayer() then return end
	local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
	local desde = creature:getPosition()
	local cas = {}
	for i = 1, 6 do
		local q = Position(desde.x + dx * i, desde.y + dy * i, desde.z)
		if not pisable(q) then break end
		cas[#cas + 1] = q
	end
	if #cas == 0 then return end
	local cerca = jugadoresCerca(desde, 8)
	Avisos.anunciar({ encuentro = enc, tipo = "MUEVETE", habilidad = cadenas > 1 and "Flecha del Hilo (tres cadenas)" or "Flecha del Hilo", ms = cadenas > 1 and 2000 or 1500, jugadores = cerca })
	Avisos.zona({ encuentro = enc, tipo = "PELIGRO", ms = cadenas > 1 and 2000 or 1500, jugadores = cerca, casillas = cas })
	local mid = creature:getId()
	addEvent(function()
		local mm = Creature(mid)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_GREEN_RINGS)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				if ligado(pj) and cadenas == 1 then
					pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Olvidado baja el arco: «...te conozco... ¿de la piedra?»"))
				else
					local d = math.floor(pj:getMaxHealth() * pct / 100)
					doTargetCombatHealth(mm or pj, pj, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_DRAWBLOOD)
				end
			end
		end
	end, cadenas > 1 and 2000 or 1500)
end
local flecha = CreatureEvent("RaizFlechaHilo")
function flecha.onThink(creature)
	if creature:getTarget() and toca(creature, "flecha", 15000) then flechaHilo(creature, 1, 20, "flecha:" .. creature:getId()) end
	return true
end
flecha:register()

-- Dríada Marchita: «Canto» (aviso 1,5 s): silencio de 3 s a quien esté a ≤ 3 y cura un 8 % a los vecinos; si recibe un
-- golpe durante el aviso, se interrumpe. Cada 16 s
local cantando = {}
local canto = CreatureEvent("RaizCanto")
function canto.onThink(creature)
	if not creature:getTarget() or not toca(creature, "canto", 16000) then return true end
	local id, vida = creature:getId(), creature:getHealth()
	cantando[id] = vida
	decirM(creature, "*empieza a cantar*", TALKTYPE_MONSTER_SAY)
	local cerca = jugadoresCerca(creature:getPosition(), 6)
	Avisos.anunciar({ encuentro = "canto:" .. id, tipo = "INTERRUMPE", habilidad = "Canto", ms = 1500, jugadores = cerca })
	addEvent(function()
		local m = Creature(id)
		local antes = cantando[id]
		cantando[id] = nil
		if not m then return end
		if antes and m:getHealth() < antes then
			decirM(m, "*el canto se rompe*", TALKTYPE_MONSTER_SAY)
			return
		end
		local p = m:getPosition()
		for _, pj in ipairs(jugadoresCerca(p, 3)) do
			local s = Condition(CONDITION_MUTED)
			s:setParameter(CONDITION_PARAM_TICKS, 3000)
			pj:addCondition(s)
			local s2 = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 1)
			s2:setParameter(CONDITION_PARAM_TICKS, 3000)
			pj:addCondition(s2)
			pj:getPosition():sendMagicEffect(CONST_ME_SOUND_PURPLE)
			pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El canto de la driada te deja sin voz."))
		end
		for _, c in ipairs(Game.getSpectators(p, false, false, 3, 3, 3, 3)) do
			if c:isMonster() then c:addHealth(math.floor(c:getMaxHealth() * 0.08)); c:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN) end
		end
	end, 1500)
	return true
end
canto:register()

-- Eco de Juramento: deja un campo de ceniza 3 × 3 bajo su objetivo (aviso 1,5 s), cada 12 s
local ceniza = CreatureEvent("RaizCeniza")
function ceniza.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "ceniza", 12000) then
		zona(creature, t:getPosition(), 1, 1500, "Ceniza", "MUEVETE", 16, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
	end
	return true
end
ceniza:register()

-- ── Jefes por reloj: solo si la casilla existe (mapa publicado) ─────────────────────────────────────────────────────────
local function sitio(clave)
	local p = RaizPlano and RaizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	fresno = { nombre = "Fresno el Olvidado", cada = 10 * 60, id = nil, proxima = 0 },
	tronco = { nombre = "Tronco Gimiente", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "En los Claros, un tronco viejisimo empieza a gemir: el Tronco Gimiente ha despertado." },
	nudo_viejo = { nombre = "Nudo Viejo", cada = 30 * 60, id = nil, proxima = 0 },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end

-- Fresno el Olvidado (H8): Flecha del Hilo con tres cadenas (aviso 2 s, también a los Ligados) cada 12 s; al 50 %,
-- «Quién eres»: borra la señal de un jugador (3 s sin habilidades)
local fresno = {}
local fp = CreatureEvent("FresnoPensar")
function fp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = fresno[id] or { flecha = t + 6000 }
	fresno[id] = s
	if not s.quien and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		s.quien = true
		decirM(creature, "¿Quién eres? ¿Quién... soy?", TALKTYPE_MONSTER_YELL)
		local v = creature:getTarget()
		if v and v:isPlayer() then
			local c = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 1)
			c:setParameter(CONDITION_PARAM_TICKS, 3000)
			v:addCondition(c)
			local c2 = Condition(CONDITION_SPELLGROUPCOOLDOWN, CONDITIONID_DEFAULT, 1)
			c2:setParameter(CONDITION_PARAM_TICKS, 3000)
			v:addCondition(c2)
			v:getPosition():sendMagicEffect(CONST_ME_CONFUSION)
			v:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Fresno te mira sin verte. Por un momento no recuerdas tus habilidades."))
		end
	end
	if t >= s.flecha then
		s.flecha = t + 12000
		decirM(creature, "*tensa el arco tres veces*", TALKTYPE_MONSTER_SAY)
		flechaHilo(creature, 3, 30, "fresno")
	end
	return true
end
fp:register()
local fm = CreatureEvent("FresnoMuerte")
function fm.onDeath(creature)
	fresno[creature:getId()] = nil
	return morir("fresno")
end
fm:register()

-- Tronco Gimiente (S13): tres mudas de corteza (al 75, 50 y 25 %): inmune 10 s y levanta 3 retoños; si se matan los
-- retoños, la muda cae antes. «Gemido» cada 20 s: un 8 % de vida a quien esté a ≤ 8 y no esté Ligado
local tronco = {}
local tp = CreatureEvent("TroncoPensar")
function tp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = tronco[id] or { gemido = t + 8000, mudas = 0, inmune = 0, retonos = {} }
	tronco[id] = s
	local umbral = ({ 0.75, 0.5, 0.25 })[s.mudas + 1]
	if umbral and creature:getHealth() <= creature:getMaxHealth() * umbral then
		s.mudas = s.mudas + 1
		s.inmune = t + 10000
		decirM(creature, "*muda la corteza*", TALKTYPE_MONSTER_YELL)
		creature:getPosition():sendMagicEffect(CONST_ME_SMALLPLANTS)
		s.retonos = {}
		local p = creature:getPosition()
		for i, d in ipairs({ { -2, 0 }, { 2, 0 }, { 0, 2 } }) do
			local m = Game.createMonster("Retono del Tronco", Position(p.x + d[1], p.y + d[2], p.z), false, true)
			if m then s.retonos[i] = m:getId() end
		end
		for _, pj in ipairs(jugadoresCerca(p, 10)) do pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Tronco Gimiente muda la corteza: matad sus retonos para romperla.")) end
	end
	if s.inmune > t then
		local vivos = 0
		for _, rid in ipairs(s.retonos) do if Creature(rid) then vivos = vivos + 1 end end
		if vivos == 0 and #s.retonos > 0 then s.inmune = 0; decirM(creature, "*la corteza nueva se raja*", TALKTYPE_MONSTER_SAY) end
	end
	if t >= s.gemido then
		s.gemido = t + 20000
		decirM(creature, "*GIME*", TALKTYPE_MONSTER_YELL)
		for _, pj in ipairs(jugadoresCerca(creature:getPosition(), 8)) do
			if not ligado(pj) then
				local d = math.floor(pj:getMaxHealth() * 0.08)
				doTargetCombatHealth(creature, pj, COMBAT_DEATHDAMAGE, -d, -d, CONST_ME_SOUND_RED)
			end
		end
	end
	return true
end
tp:register()
local td = CreatureEvent("TroncoDanio")
function td.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local s = tronco[creature:getId()]
	if primaryType ~= COMBAT_HEALING and s and s.inmune > systemTime() then
		creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		return 0, primaryType, 0, secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
td:register()
local tm = CreatureEvent("TroncoMuerte")
function tm.onDeath(creature)
	local s = tronco[creature:getId()]
	for _, rid in ipairs(s and s.retonos or {}) do local r = Creature(rid); if r then r:remove() end end
	tronco[creature:getId()] = nil
	return morir("tronco")
end
tm:register()
local nm = CreatureEvent("NudoMuerte")
function nm.onDeath(creature)
	return morir("nudo_viejo")
end
nm:register()

local reloj = GlobalEvent("RaizJefesReloj")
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
						p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(r.aviso))
					end
				end
			end
		end
	end
	return true
end
reloj:interval(60000)
reloj:register()
