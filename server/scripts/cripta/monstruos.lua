-- Enemigos de La Cripta del Rey Hueco (fase 2). Balance pensado para un grupo de 4 de nivel ~8
-- (Guardián, Druida, Hechicero y uno más). Las habilidades especiales (cono, carga, marcas, invocaciones)
-- no están aquí: las controla server/scripts/cripta/cripta.lua.
-- Canary carga los scripts en orden indefinido: este archivo no usa nada de los demás al cargarse.
-- Nombres sin acentos: el cliente pinta cp1252 y Canary envía el nombre tal cual.

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion,
		experience = def.experiencia,
		outfit = def.outfit,
		health = def.vida,
		maxHealth = def.vida,
		race = def.raza or "undead",
		corpse = def.cadaver or 5972,
		speed = def.velocidad or 85,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 }, -- la amenaza decide el objetivo
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false,
			pushable = false, rewardBoss = false, illusionable = false,
			canPushItems = true, canPushCreatures = def.empuja or false,
			staticAttackChance = 90, targetDistance = 1, runHealth = 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = {}, -- el botín del jefe es individual y lo reparte cripta.lua
		attacks = def.ataques,
		defenses = { defense = def.defensa or 5, armor = def.armadura or 5 },
		elements = {},
		immunities = {},
		events = eventos,
	})
end

-- Encuentro 1: la Guardia de Huesos (los 6 esqueletos son «Esqueleto Errante» de monstruos/refugio.lua)
definir({
	nombre = "Capitan Osario",
	descripcion = "el capitan osario",
	experiencia = 150,
	outfit = { lookType = 298 },
	vida = 600,
	defensa = 8, armadura = 8,
	voces = { interval = 6000, chance = 20, { text = "Formen filas, huesos!", yell = true } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -8, maxDamage = -30 } },
})

-- Encuentro 2: el Osario. Su carga en línea (telegrafiada) la lanza cripta.lua.
definir({
	nombre = "Campeon Caido",
	descripcion = "el campeon caido",
	experiencia = 250,
	outfit = { lookType = 306 }, -- aspecto del «undead gladiator»
	vida = 900,
	defensa = 10, armadura = 10,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -10, maxDamage = -35 } },
})

-- Invocación de la fase 2 del Rey Hueco.
definir({
	nombre = "Siervo Hueco",
	descripcion = "un siervo hueco",
	experiencia = 0,
	outfit = { lookType = 37 },
	vida = 120,
	velocidad = 90,
	defensa = 2, armadura = 2,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -4, maxDamage = -14 } },
})

-- Jefe final. Sus fases, inmunidades y ataques especiales: Cripta.rey en cripta.lua.
definir({
	nombre = "Rey Hueco",
	descripcion = "el Rey Hueco",
	experiencia = 1200,
	outfit = { lookType = 300 }, -- aspecto del «grim reaper»
	vida = 3000,
	raza = "undead",
	velocidad = 70,
	defensa = 12, armadura = 12,
	empuja = true,
	eventos = { "ReyHuecoDanio", "ReyHuecoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "Mi reino no termina con mi carne.", yell = true } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -15, maxDamage = -45 } },
})
