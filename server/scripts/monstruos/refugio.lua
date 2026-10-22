-- Enemigos de la isla de Refugio (Fase 1): sirven para probar los roles en grupo.
-- Todos usan la amenaza (evento "Amenaza", server/scripts/amenaza.lua) y nunca cambian de objetivo por su cuenta.
-- Nombres sin acentos: el cliente pinta cp1252 y Canary envía el nombre tal cual.

local function base(def)
	local mType = Game.createMonsterType(def.nombre)
	local monster = {
		description = def.descripcion,
		experience = def.experiencia,
		outfit = def.outfit,
		health = def.vida,
		maxHealth = def.vida,
		race = def.raza or "undead",
		corpse = def.cadaver,
		speed = def.velocidad or 80,
		manaCost = 0,
		-- La amenaza decide el objetivo: sin cambios aleatorios y empezando por el más cercano.
		changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false,
			attackable = true,
			hostile = true,
			convinceable = false,
			pushable = false,
			rewardBoss = false,
			illusionable = false,
			canPushItems = false,
			canPushCreatures = false,
			staticAttackChance = 90,
			targetDistance = def.distancia or 1,
			runHealth = 0,
			healthHidden = false,
			isBlockable = false,
			canWalkOnEnergy = false,
			canWalkOnFire = false,
			canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = {},
		attacks = def.ataques,
		defenses = { defense = def.defensa or 10, armor = def.armadura or 10 },
		elements = {},
		immunities = {},
		events = { "Amenaza", "AmenazaMuerte" },
	}
	mType:register(monster)
end

base({
	nombre = "Esqueleto Errante",
	descripcion = "un esqueleto errante",
	-- Etapa B (22-oct): solo se usa en la Cripta del Rey Hueco, que pasó a nivel 18-22. Antes: 30 de experiencia,
	-- 50 de vida, daño 0-8 y defensa/armadura 2.
	experiencia = 110,
	outfit = { lookType = 33 },
	-- balance 20-oct (2): con armadura 10 el Guardián nivel 7 (hacha, habilidad 10) le quitaba ~2 de vida
	-- por segundo y tardaba medio minuto en matarlo. Armadura y defensa casi nulas: el golpe entra entero.
	vida = 260,
	cadaver = 5972,
	velocidad = 75,
	defensa = 6,
	armadura = 5,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -60 } },
})

base({
	nombre = "Necrofago",
	descripcion = "un necrofago",
	experiencia = 60,
	outfit = { lookType = 18 },
	vida = 150,
	cadaver = 5976,
	velocidad = 85,
	defensa = 5,
	armadura = 5,
	ataques = {
		{ name = "melee", interval = 2000, chance = 100, minDamage = -3, maxDamage = -18 },
		{ name = "combat", interval = 2000, chance = 15, type = COMBAT_LIFEDRAIN, minDamage = -5, maxDamage = -12, range = 1, target = true },
	},
})

-- Élite para probar el grupo: pega fuerte, necesita tanque y sanador.
base({
	nombre = "Caballero Caido",
	descripcion = "un caballero caido",
	experiencia = 400,
	outfit = { lookType = 131, lookHead = 95, lookBody = 95, lookLegs = 95, lookFeet = 95 },
	vida = 1200,
	raza = "blood",
	cadaver = 18074,
	velocidad = 90,
	defensa = 20,
	armadura = 20,
	voces = { interval = 6000, chance = 15, { text = "El reino ya cayo. Ustedes tambien.", yell = false } },
	ataques = {
		{ name = "melee", interval = 2000, chance = 100, minDamage = -20, maxDamage = -70 },
		-- Golpe giratorio: daña a todos los que estén pegados a él (castiga al grupo amontonado).
		{ name = "combat", interval = 4000, chance = 25, type = COMBAT_PHYSICALDAMAGE, minDamage = -30, maxDamage = -55, radius = 1, effect = CONST_ME_GROUNDSHAKER, target = false },
	},
})
