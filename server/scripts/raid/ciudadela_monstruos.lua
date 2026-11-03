-- Enemigos de la Ciudadela del Faro Muerto (raid/ciudadela.lua; vault OT-MMO/raids/ciudadela.md). Nivel 100, raid de 20.
-- Los tipos se registran siempre (no cuestan nada si no se crean); la raid solo existe con Raid.ACTIVA y Ciudadela.ACTIVA.
-- Cifras PROVISIONALES (sin medir con bots de 20): un peldaño por encima del Primer Farero (índice 130 contra 120). Los de
-- pack son élite al crearse (dungeon_balance.lua); los jefes y sus adds no.
-- Sprites de Tibia (solo el dibujo) hasta que tengan arte propio.
-- Por ahora: Ala 1 · La Escollera (los Contrabandistas del Hollín al servicio del Cónclave).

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
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 32, armor = def.armadura or 32 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end
local function tiro(min, max, tipo, efecto, rango)
	return { name = "combat", interval = 2000, chance = 50, type = tipo, minDamage = -min, maxDamage = -max, range = rango or 6, shootEffect = efecto, target = true }
end
local BOTIN = { { id = ORO, chance = 90000, maxCount = 220 } }
local JEFE = { "CiudadelaJefeDanio", "CiudadelaJefeMuerte" }

-- ── Trash de la Escollera ───────────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "Grumete del Hollin", descripcion = "un grumete del Hollín, vendido al Cónclave", experiencia = 2300, vida = 5000, velocidad = 105,
	outfit = { lookType = 96 }, armadura = 40, defensa = 34, ataques = { melee(90, 440) }, botin = BOTIN,
})
definir({
	nombre = "Arponero del Hollin", descripcion = "un arponero del Hollín", experiencia = 2200, vida = 4000, velocidad = 105, distancia = 4,
	outfit = { lookType = 98 }, ataques = { melee(0, 240), tiro(160, 360, COMBAT_PHYSICALDAMAGE, CONST_ANI_SPEAR, 6) }, botin = BOTIN,
})
definir({
	nombre = "Calafate del Conclave", descripcion = "un calafate del Cónclave, que tapa las vías de agua y las heridas", experiencia = 2200, vida = 3900, velocidad = 100, distancia = 4,
	outfit = { lookType = 152, lookHead = 114, lookBody = 114, lookLegs = 79, lookFeet = 79, lookAddons = 1 },
	ataques = { melee(0, 220), tiro(140, 330, COMBAT_DEATHDAMAGE, CONST_ANI_DEATH, 6) }, botin = BOTIN,
})
definir({
	nombre = "Mastin de Brea", descripcion = "un mastín pringado de brea", experiencia = 2100, vida = 4300, velocidad = 145,
	outfit = { lookType = 240 }, ataques = { melee(70, 420, COMBAT_FIREDAMAGE) }, botin = BOTIN,
})
definir({
	nombre = "Centinela de Ceniza", descripcion = "un centinela de ceniza del Cónclave", experiencia = 2300, vida = 5200, velocidad = 95,
	outfit = { lookType = 134, lookHead = 114, lookBody = 114, lookLegs = 79, lookFeet = 79, lookAddons = 1 }, armadura = 46, defensa = 38,
	ataques = { melee(90, 450) }, elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 } }, botin = BOTIN,
})

-- ── J1 · Contramaestre Hollín ───────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "Contramaestre Hollin", descripcion = "el Contramaestre Hollín, que vendió la flota al Cónclave", experiencia = 40000, vida = 900000, velocidad = 95, jefe = true,
	outfit = { lookType = 151, lookHead = 114, lookBody = 79, lookLegs = 114, lookFeet = 79, lookAddons = 3 }, armadura = 50, defensa = 40,
	voces = { interval = 9000, chance = 12, { text = "\161A los ca\241ones! \161Que nadie suba a mi cubierta!", yell = false } },
	ataques = { melee(190, 500) }, eventos = JEFE,
})

-- ── J2 · La Marea Gris ──────────────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "La Marea Gris", descripcion = "la Marea Gris, ceniza del Pozo que sube con la luz del faro", experiencia = 45000, vida = 1000000, velocidad = 0, jefe = true,
	outfit = { lookType = 246 }, armadura = 40, defensa = 30, luz = { level = 4, color = 86 },
	voces = { interval = 10000, chance = 12, { text = "*la ceniza sube*", yell = false } },
	ataques = { tiro(150, 320, COMBAT_DEATHDAMAGE, CONST_ANI_DEATH, 7) }, eventos = JEFE,
})
definir({
	nombre = "Elemental de Ceniza", descripcion = "un elemental de ceniza que trepa a las plataformas", experiencia = 600, vida = 14000, velocidad = 60, sinAmenaza = true,
	outfit = { lookType = 1413 }, ataques = { melee(60, 260, COMBAT_DEATHDAMAGE) }, eventos = { "CiudadelaAddMuerte" },
})

-- ── J3 · El Ancla Rota ──────────────────────────────────────────────────────────────────────────────────────────
definir({
	nombre = "El Ancla Rota", descripcion = "el Ancla Rota, un gigante encadenado que el Cónclave usa de ariete", experiencia = 50000, vida = 1100000, velocidad = 80, jefe = true,
	outfit = { lookType = 55 }, armadura = 54, defensa = 44,
	voces = { interval = 10000, chance = 12, { text = "*las cadenas crujen*", yell = false } },
	ataques = { melee(210, 540) }, eventos = JEFE,
})
definir({
	nombre = "Cadena del Ancla", descripcion = "una de las cuatro cadenas que sujetan al Ancla Rota", vida = 1000000, velocidad = 0, sinAmenaza = true,
	outfit = { lookTypeEx = 5443 }, armadura = 0, defensa = 0, inmunidades = { { type = "paralyze", condition = true } },
	eventos = { "CiudadelaCadenaDanio" },
})
