-- Enemigos de la Abadía Sumergida (dungeon instanciada de la región 3, nivel 26-30; abadia.lua). Números del plano
-- (vault OT-MMO/mapas/marismas-cenagal/plano.md §6): PROVISIONALES, a probar con un grupo real. La experiencia de
-- ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario (abadia.lua).
-- Arte: Madre Sorda 2013 (arte propio, arte/criaturas/madre_sorda), Eco 2014 (OTSP Wraith recoloreado, CREDITOS.md);
-- Sacristán y Campanero con monk 57 / dark monk 225 de Tibia.

local ORO, CERA = 3031, 9106

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false, staticAttackChance = 90,
			targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques, defenses = { defense = def.defensa or 12, armor = def.armadura or 12 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max }
end

definir({
	nombre = "Penitente de la Abadia", descripcion = "un penitente de la abadía", experiencia = 350, vida = 600, velocidad = 85,
	outfit = { lookType = 57, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, cadaver = 18090,
	ataques = { melee(0, 110) }, botin = { { id = ORO, chance = 80000, maxCount = 40 }, { id = CERA, chance = 25000 } },
})
definir({
	nombre = "Hermana de la Abadia", descripcion = "una hermana de la abadía", experiencia = 380, vida = 450, velocidad = 80,
	outfit = { lookType = 58 }, cadaver = 18210, distancia = 3, -- la Salmodia la lleva abadia.lua (con los jugadores de la copia)
	ataques = { melee(0, 60), { name = "combat", interval = 2500, chance = 30, type = COMBAT_HOLYDAMAGE, minDamage = -20, maxDamage = -60, range = 5, shootEffect = CONST_ANI_HOLY, target = true } },
	botin = { { id = ORO, chance = 80000, maxCount = 45 }, { id = CERA, chance = 35000 } },
})
definir({
	nombre = "Ahogado de la Nave", descripcion = "un ahogado de la nave", experiencia = 400, vida = 700, velocidad = 70,
	outfit = { lookType = 311 }, cadaver = 8961, raza = "undead",
	ataques = { melee(0, 120) }, elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 80000, maxCount = 45 } },
})
definir({
	nombre = "Ahogado de la Sala", descripcion = "un ahogado de la sala capitular", experiencia = 150, vida = 700, velocidad = 70,
	outfit = { lookType = 311 }, cadaver = 0, raza = "undead",
	ataques = { melee(0, 90) }, elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
})
definir({
	nombre = "Eco de la Abadia", descripcion = "un eco de ceniza", experiencia = 150, vida = 300, velocidad = 90,
	outfit = { lookType = 2014 }, cadaver = 0, raza = "undead",
	voces = { interval = 6000, chance = 15, { text = "*canta completas sin voz*", yell = false } },
	ataques = { melee(0, 80) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
})
definir({
	nombre = "El Sacristan", descripcion = "el Sacristán de la abadía", experiencia = 2000, vida = 3200, velocidad = 85,
	outfit = { lookType = 57, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0 }, cadaver = 18090, jefe = true,
	ataques = { melee(40, 120) },
})
definir({
	nombre = "El Campanero", descripcion = "el Campanero de la abadía", experiencia = 3000, vida = 4500, velocidad = 80,
	outfit = { lookType = 225 }, cadaver = 18090, jefe = true, defensa = 16, armadura = 14,
	ataques = { melee(50, 140) },
})
definir({
	nombre = "Madre Sorda", descripcion = "la Madre Sorda, abadesa de la Vigilia del Junco", experiencia = 9000, vida = 12000, velocidad = 75,
	outfit = { lookType = 2013 }, cadaver = 0, jefe = true, defensa = 18, armadura = 16,
	voces = { interval = 9000, chance = 10, { text = "No los oigo. No los oigo.", yell = false } },
	ataques = { melee(60, 150) },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = 10 }, { type = COMBAT_DEATHDAMAGE, percent = 20 } },
})
