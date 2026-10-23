-- Enemigos del Bosque del Tuerto (área de nivel 1-10 al oeste de Vigilia). Diseño: vault OT-MMO/area-1-10.
-- Vida, experiencia, daño y velocidad son los de Tibia (el servidor usa experiencia ×1): así subir de 1 a 10 tarda
-- lo mismo que en Tibia, unas 1,5 h. La armadura es baja como en el resto de enemigos propios (balance del 20-oct).
-- Solo sueltan materiales y oro: el equipo sale de los dungeons y del crafteo.
-- Nombres sin acentos: el cliente pinta cp1252 y Canary envía el nombre tal cual. Spawns: maps/vigilia/vigilia-monster.xml.

local ORO, CARNE, CUERO, HUESO, MADERA, MINERAL, TELA = 3031, 3577, 5878, 3115, 5901, 5880, 5909 -- tela: Sastrería de los magos

local function base(def)
	local mType = Game.createMonsterType(def.nombre)
	mType:register({
		description = def.descripcion,
		experience = def.experiencia,
		outfit = def.outfit,
		health = def.vida,
		maxHealth = def.vida,
		race = def.raza or "blood",
		corpse = def.cadaver,
		speed = def.velocidad,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 }, -- la amenaza decide el objetivo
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
			runHealth = def.huye or 0,
			healthHidden = false,
			isBlockable = false,
			canWalkOnEnergy = false,
			canWalkOnFire = false,
			canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin,
		attacks = def.ataques,
		defenses = { defense = def.defensa or 3, armor = def.armadura or 2 },
		elements = {},
		immunities = {},
		events = { "Amenaza", "AmenazaMuerte" },
	})
end

local function melee(max)
	return { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
end

-- Linde del Bosque (niveles 1-5): ratas y serpientes en la entrada, lobos en pareja más adentro -----------------------------------------------------------------------------
base({
	nombre = "Rata", descripcion = "una rata", experiencia = 5, vida = 20, velocidad = 70,
	outfit = { lookType = 21 }, cadaver = 5964,
	ataques = { melee(8) },
	botin = { { id = ORO, chance = 50000, maxCount = 3 }, { id = CARNE, chance = 20000 } },
})

base({
	nombre = "Lobo", descripcion = "un lobo", experiencia = 18, vida = 25, velocidad = 82,
	outfit = { lookType = 27 }, cadaver = 5968,
	voces = { interval = 5000, chance = 10, { text = "Grrr...", yell = false } },
	ataques = { melee(20) },
	botin = { { id = CARNE, chance = 60000, maxCount = 2 }, { id = CUERO, chance = 25000 } },
})

base({
	nombre = "Serpiente", descripcion = "una serpiente", experiencia = 10, vida = 15, velocidad = 60,
	outfit = { lookType = 28 }, cadaver = 3998,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -8, condition = { type = CONDITION_POISON, totalDamage = 15, interval = 4000 } } },
	botin = { { id = ORO, chance = 40000, maxCount = 3 } },
})

-- Campamento Furtivo (niveles 4-7) ---------------------------------------------------------------------------
base({
	nombre = "Cazador Furtivo", descripcion = "un cazador furtivo", experiencia = 70, vida = 90, velocidad = 99,
	outfit = { lookType = 129, lookHead = 60, lookBody = 118, lookLegs = 118, lookFeet = 116, lookAddons = 1 }, cadaver = 18206,
	distancia = 4,
	voces = { interval = 6000, chance = 10, { text = "Esta presa es m\237a.", yell = false } },
	ataques = {
		melee(20),
		{ name = "combat", interval = 2000, chance = 40, type = COMBAT_PHYSICALDAMAGE, minDamage = 0, maxDamage = -35, range = 7, shootEffect = CONST_ANI_ARROW, target = true },
	},
	botin = { { id = ORO, chance = 80000, maxCount = 15 }, { id = CUERO, chance = 40000 }, { id = CARNE, chance = 30000 } },
})

base({
	nombre = "Perro Rastreador", descripcion = "un perro rastreador", experiencia = 55, vida = 140, velocidad = 132,
	outfit = { lookType = 3 }, cadaver = 6009,
	ataques = { melee(50) },
	botin = { { id = CARNE, chance = 70000, maxCount = 2 }, { id = CUERO, chance = 30000 } },
})

-- Bosque Profundo (niveles 5-8) ------------------------------------------------------------------------------
base({
	nombre = "Bandido", descripcion = "un bandido", experiencia = 65, vida = 245, velocidad = 90,
	outfit = { lookType = 129, lookHead = 58, lookBody = 40, lookLegs = 24, lookFeet = 95 }, cadaver = 18050,
	armadura = 4,
	voces = { interval = 6000, chance = 15, { text = "El Tuerto cobra peaje.", yell = false }, { text = "Tu bolsa o tu vida.", yell = false } },
	ataques = { melee(45) },
	botin = { { id = ORO, chance = 90000, maxCount = 25 }, { id = CUERO, chance = 20000 }, { id = MADERA, chance = 15000 }, { id = TELA, chance = 25000, maxCount = 2 } },
})

-- Cueva de los Contrabandistas (piso 8, niveles 7-10) --------------------------------------------------------
base({
	nombre = "Rata Cavernaria", descripcion = "una rata cavernaria", experiencia = 10, vida = 30, velocidad = 75,
	outfit = { lookType = 56 }, cadaver = 5964,
	ataques = { melee(10) },
	botin = { { id = ORO, chance = 50000, maxCount = 4 }, { id = HUESO, chance = 15000 } },
})

base({
	nombre = "Contrabandista", descripcion = "un contrabandista", experiencia = 48, vida = 130, velocidad = 88,
	outfit = { lookType = 134, lookHead = 95, lookBody = 0, lookLegs = 113, lookFeet = 115 }, cadaver = 18226,
	armadura = 3,
	voces = { interval = 6000, chance = 10, { text = "Nadie sale de aqu\237 con la mercanc\237a.", yell = false } },
	ataques = { melee(60) },
	botin = { { id = ORO, chance = 95000, maxCount = 30 }, { id = MINERAL, chance = 30000, maxCount = 3 }, { id = MADERA, chance = 20000 }, { id = TELA, chance = 20000 } },
})

base({
	nombre = "Saqueador", descripcion = "un saqueador", experiencia = 60, vida = 135, velocidad = 95,
	outfit = { lookType = 131, lookHead = 38, lookBody = 38, lookLegs = 38, lookFeet = 38 }, cadaver = 18250,
	armadura = 3,
	voces = { interval = 6000, chance = 10, { text = "Todo lo que llevas ya es m\237o.", yell = false } },
	ataques = { melee(70) },
	botin = { { id = ORO, chance = 95000, maxCount = 35 }, { id = HUESO, chance = 25000 }, { id = MINERAL, chance = 15000, maxCount = 2 } },
})

-- Segundo piso de la Cueva de los Contrabandistas (piso 9, niveles 8-10; Etapa B, cierre 23-oct): el capataz guarda
-- el cuarto del fondo (callejón con cofre, regla K5). Sale cada 5 min (spawntime 300 en vigilia-monster.xml).
base({
	nombre = "Capataz del Muelle", descripcion = "el capataz del muelle", experiencia = 160, vida = 420, velocidad = 92,
	outfit = { lookType = 129, lookHead = 0, lookBody = 95, lookLegs = 114, lookFeet = 114, lookAddons = 1 }, cadaver = 18050,
	armadura = 6, defensa = 6,
	voces = { interval = 6000, chance = 12, { text = "La carga sale esta noche, con o sin ti.", yell = false }, { text = "Nadie toca las cajas marcadas.", yell = false } },
	ataques = { melee(85), { name = "combat", interval = 3000, chance = 20, type = COMBAT_PHYSICALDAMAGE, minDamage = -20, maxDamage = -55, range = 6, shootEffect = CONST_ANI_THROWINGKNIFE, target = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 60 }, { id = TELA, chance = 40000, maxCount = 2 }, { id = MINERAL, chance = 30000, maxCount = 3 } },
})

-- Bruma, la perra de Nela (misiones/datos_secundarias.lua, «La estaca del campamento»): sigue a quien la suelta, no
-- ataca y no da experiencia. Si muere, huye de vuelta al campamento (no deja cadáver).
do
	local mType = Game.createMonsterType("Bruma")
	mType:register({
		description = "Bruma, la perra de Nela", experience = 0, outfit = { lookType = 32 }, health = 180, maxHealth = 180,
		race = "blood", corpse = 0, speed = 120, manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = true, attackable = true, hostile = true, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = false, canPushCreatures = false,
			staticAttackChance = 90, targetDistance = 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 }, voices = { interval = 9000, chance = 10, { text = "*gime bajito*", yell = false } },
		loot = {}, attacks = {}, defenses = { defense = 4, armor = 4 }, elements = {}, immunities = {}, events = {},
	})
end
