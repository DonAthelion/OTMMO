-- Enemigos de R1 · El Primer Farero (raid/farero.lua; vault OT-MMO/raids/r1-primer-farero.md). Nivel 100, raid de 10.
-- Los tipos se registran siempre (no cuestan nada si no se crean); la raid solo existe con Raid.ACTIVA (raid/raid.lua).
-- Cifras PROVISIONALES medidas con los bots de 10 (la nota del vault tiene la tabla). Los de pack son élite al crearse
-- (dungeon_balance.lua: vida × 3 y daño × 1,8 antes de la armadura, el general DB.ELITE); los jefes y sus adds no.
-- Sprites de Tibia (solo el dibujo) hasta que tengan arte propio: la guardia del primer turno con atuendos de soldado,
-- mago y cazador en gris y brasa; el Mastín de Brasa con el hellhound; el Acólito de Ceniza y sus apagadores con el chaos
-- acolyte; el Celador con el darklight evoker; el Primer Farero con el atuendo de sacerdote del sol (es la apariencia que
-- se puede ganar al matarlo: Sun Priest 1023/1024).

local ORO = 3031

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = def.sinAmenaza and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia or 0, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad or 100,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = def.atacable ~= false, hostile = def.atacable ~= false, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false, staticAttackChance = 90,
			targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = true, canWalkOnPoison = false,
		},
		light = def.luz or { level = 2, color = 206 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 30, armor = def.armadura or 30 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end
local function tiro(min, max, tipo, efecto, rango)
	return { name = "combat", interval = 2000, chance = 50, type = tipo, minDamage = -min, maxDamage = -max, range = rango or 6, shootEffect = efecto, target = true }
end
local FUEGO = { { type = COMBAT_FIREDAMAGE, percent = 30 }, { type = COMBAT_ICEDAMAGE, percent = -15 } }
local BOTIN = { { id = ORO, chance = 90000, maxCount = 180 } }

-- ── La guardia del primer turno (trash) ─────────────────────────────────────────────────────────────────────────
definir({
	nombre = "Centinela del Faro", descripcion = "un centinela del primer turno del Faro", experiencia = 2000, vida = 4400, velocidad = 95,
	outfit = { lookType = 134, lookHead = 94, lookBody = 114, lookLegs = 94, lookFeet = 114, lookAddons = 1 }, armadura = 44, defensa = 36,
	ataques = { melee(80, 400) }, elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 } }, botin = BOTIN,
})
definir({
	nombre = "Ballestero del Faro", descripcion = "un ballestero del primer turno del Faro", experiencia = 1900, vida = 3500, velocidad = 105, distancia = 4,
	outfit = { lookType = 129, lookHead = 94, lookBody = 76, lookLegs = 114, lookFeet = 114, lookAddons = 2 },
	ataques = { melee(0, 220), tiro(140, 320, COMBAT_PHYSICALDAMAGE, CONST_ANI_BOLT, 7) }, botin = BOTIN,
})
definir({
	nombre = "Capellan del Faro", descripcion = "un capellán del primer turno, que reza por quien sostiene la luz", experiencia = 1900, vida = 3400, velocidad = 100, distancia = 4,
	outfit = { lookType = 130, lookHead = 79, lookBody = 79, lookLegs = 94, lookFeet = 94, lookAddons = 1 },
	ataques = { melee(0, 200), tiro(120, 300, COMBAT_HOLYDAMAGE, CONST_ANI_HOLY, 6) }, botin = BOTIN,
})
definir({
	nombre = "Mastin de Brasa", descripcion = "un mastín de brasa de la guardia del Faro", experiencia = 1850, vida = 3800, velocidad = 140, raza = "fire",
	outfit = { lookType = 240 }, ataques = { melee(60, 380, COMBAT_FIREDAMAGE) }, elementos = FUEGO, botin = BOTIN,
})
definir({
	nombre = "Portalampara", descripcion = "un portalámpara del primer turno", experiencia = 1900, vida = 3600, velocidad = 100, raza = "fire", distancia = 3,
	outfit = { lookType = 49 }, ataques = { melee(0, 240), tiro(150, 330, COMBAT_FIREDAMAGE, CONST_ANI_FIRE, 6) }, elementos = FUEGO, botin = BOTIN,
})
definir({
	nombre = "Corista de Ceniza", descripcion = "una corista del coro de ceniza", experiencia = 1900, vida = 3300, velocidad = 100, distancia = 4,
	outfit = { lookType = 141, lookHead = 114, lookBody = 114, lookLegs = 0, lookFeet = 0, lookAddons = 1 },
	ataques = { melee(0, 200), tiro(140, 310, COMBAT_DEATHDAMAGE, CONST_ANI_DEATH, 6) }, botin = BOTIN,
})

-- ── J1 · Los Guardianes de Brasa ────────────────────────────────────────────────────────────────────────────────
local CUSTODIO = { vida = 120000, velocidad = 90, jefe = true, armadura = 48, defensa = 40, elementos = FUEGO, eventos = { "FareroJefeDanio", "FareroJefeMuerte" } }
definir({
	nombre = "Custodio Diestro", descripcion = "el Custodio Diestro, que guarda el puesto del este", experiencia = 20000, vida = CUSTODIO.vida, velocidad = CUSTODIO.velocidad,
	jefe = true, armadura = CUSTODIO.armadura, defensa = CUSTODIO.defensa, elementos = CUSTODIO.elementos, eventos = CUSTODIO.eventos,
	outfit = { lookType = 1206, lookHead = 94, lookBody = 94, lookLegs = 114, lookFeet = 114, lookAddons = 3 },
	voces = { interval = 9000, chance = 12, { text = "Uno en cada puesto. Nunca juntos.", yell = false } },
	ataques = { melee(150, 420) },
})
definir({
	nombre = "Custodio Siniestro", descripcion = "el Custodio Siniestro, que guarda el puesto del oeste", experiencia = 20000, vida = CUSTODIO.vida, velocidad = CUSTODIO.velocidad,
	jefe = true, armadura = CUSTODIO.armadura, defensa = CUSTODIO.defensa, elementos = CUSTODIO.elementos, eventos = CUSTODIO.eventos,
	outfit = { lookType = 1206, lookHead = 114, lookBody = 114, lookLegs = 94, lookFeet = 94, lookAddons = 3 },
	voces = { interval = 9000, chance = 12, { text = "La luz no se deja sola.", yell = false } },
	ataques = { melee(150, 420) },
})

-- ── J2 · Los Siete Braseros ─────────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "Llama de la Rueda", descripcion = "la llama de la Rueda: cuántos braseros siguen encendidos", vida = 7, velocidad = 0, atacable = false, sinAmenaza = true,
	outfit = { lookTypeEx = 2110 }, luz = { level = 6, color = 206 }, inmunidades = { { type = "paralyze", condition = true } },
})
definir({
	nombre = "Acolito Apagador", descripcion = "un acólito que apaga braseros con su cántico", experiencia = 1200, vida = 16000, velocidad = 0, sinAmenaza = true,
	outfit = { lookType = 664, lookHead = 114, lookBody = 0, lookLegs = 114, lookFeet = 0, lookAddons = 0 }, ataques = {},
	eventos = { "FareroAddMuerte" },
})
definir({
	nombre = "Celador de la Rueda", descripcion = "el Celador de la Rueda, que manda apagar la luz", experiencia = 9000, vida = 70000, velocidad = 80, jefe = true,
	outfit = { lookType = 1675, lookHead = 114, lookBody = 114, lookLegs = 0, lookFeet = 79, lookAddons = 3 }, armadura = 40, defensa = 34,
	voces = { interval = 8000, chance = 15, { text = "Una a una. Como se apagaron los ocho.", yell = false } },
	ataques = { melee(120, 360), tiro(150, 300, COMBAT_ICEDAMAGE, CONST_ANI_ICE, 6) }, eventos = { "FareroAddMuerte" },
})

-- ── J3 · El Acólito de Ceniza ───────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "Acolito de Ceniza", descripcion = "el Acólito de Ceniza, primera voz del coro del sacrificio", experiencia = 30000, vida = 420000, velocidad = 85, jefe = true,
	outfit = { lookType = 665, lookHead = 114, lookBody = 114, lookLegs = 79, lookFeet = 79, lookAddons = 3 }, armadura = 46, defensa = 38, elementos = FUEGO,
	voces = { interval = 9000, chance = 12, { text = "El coro canta lo que uno paga.", yell = false } },
	ataques = { melee(170, 460) }, eventos = { "FareroJefeDanio", "FareroJefeMuerte" },
})
definir({
	nombre = "Tizon de Ceniza", descripcion = "un tizón que camina hacia el Acólito", experiencia = 300, vida = 9000, velocidad = 55, raza = "fire", sinAmenaza = true,
	outfit = { lookType = 1413 }, ataques = {}, elementos = FUEGO, eventos = { "FareroAddMuerte" },
})

-- ── J4 · El Primer Farero ───────────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "El Primer Farero", descripcion = "el Primer Farero, custodio del primer sacrificio", experiencia = 60000, vida = 640000, velocidad = 85, jefe = true,
	outfit = { lookType = 1023, lookHead = 79, lookBody = 94, lookLegs = 79, lookFeet = 94, lookAddons = 3 }, armadura = 48, defensa = 40, elementos = FUEGO,
	luz = { level = 7, color = 206 },
	voces = { interval = 10000, chance = 12, { text = "La luz la paga uno. Siempre fue as\237.", yell = false } },
	ataques = { melee(180, 480), tiro(160, 320, COMBAT_FIREDAMAGE, CONST_ANI_FIRE, 6) }, eventos = { "FareroJefeDanio", "FareroJefeMuerte" },
})
