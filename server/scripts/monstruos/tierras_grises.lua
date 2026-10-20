-- Enemigos de Las Tierras Grises (fase 3, expediciones). Borde: Esqueleto Ceniciento; medio: Lobo Gris y
-- Bandido Gris; fondo: Coloso de Ceniza (élite). La dificultad de la expedición (Normal/Peligrosa/Mortal)
-- no cambia estos números: la aplica server/scripts/expedicion/expedicion.lua con el evento
-- «ExpedicionDa» (daño que reciben) y «ExpedicionRecibe» en el jugador (daño que hacen).
-- Canary carga los scripts en orden indefinido: este archivo no usa nada de los demás al cargarse.

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	mType:register({
		description = def.descripcion,
		experience = def.experiencia,
		outfit = def.outfit,
		health = def.vida,
		maxHealth = def.vida,
		race = def.raza or "blood",
		corpse = def.cadaver or 0,
		speed = def.velocidad or 85,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false,
			pushable = false, rewardBoss = false, illusionable = false,
			canPushItems = false, canPushCreatures = false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = {},
		attacks = def.ataques,
		defenses = { defense = def.defensa or 3, armor = def.armadura or 3 },
		elements = {},
		immunities = {},
		events = { "Amenaza", "AmenazaMuerte", "ExpedicionDa", "TablonMuerte", "ExpedicionBotin" },
	})
end

definir({
	nombre = "Esqueleto Ceniciento",
	descripcion = "un esqueleto ceniciento",
	experiencia = 35,
	outfit = { lookType = 33 },
	vida = 60,
	raza = "undead",
	cadaver = 5972,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -9 } },
})

definir({
	nombre = "Lobo Gris",
	descripcion = "un lobo gris",
	experiencia = 45,
	outfit = { lookType = 27 },
	vida = 80,
	velocidad = 110,
	cadaver = 5968,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -2, maxDamage = -14 } },
})

definir({
	nombre = "Bandido Gris",
	descripcion = "un bandido gris",
	experiencia = 70,
	outfit = { lookType = 129, lookHead = 78, lookBody = 78, lookLegs = 78, lookFeet = 78 },
	vida = 150,
	cadaver = 18050,
	defensa = 6, armadura = 6,
	voces = { interval = 6000, chance = 15, { text = "Tu bolsa o tu vida.", yell = false } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -4, maxDamage = -22 } },
})

definir({
	nombre = "Coloso de Ceniza",
	descripcion = "el coloso de ceniza",
	experiencia = 500,
	outfit = { lookType = 67 },
	vida = 1600,
	raza = "undead",
	cadaver = 6005,
	velocidad = 70,
	defensa = 15, armadura = 15,
	ataques = {
		{ name = "melee", interval = 2000, chance = 100, minDamage = -20, maxDamage = -65 },
		{ name = "combat", interval = 4000, chance = 25, type = COMBAT_PHYSICALDAMAGE, minDamage = -25, maxDamage = -50, radius = 2, effect = CONST_ME_GROUNDSHAKER, target = false },
	},
})
