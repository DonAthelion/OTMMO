-- Enemigos de La Cripta del Rey Hueco (fase 2). Etapa B (22-oct): nivel 18-22 (desde el 24-oct la dungeon es 22-26; vida y daño se ajustan en dungeon_balance.lua), grupo de 4
-- (1 tanque, 1 sanador, 2 de daño). Números por encima de Gorruk (16-20): antes estaban pensados para nivel ~8. Las habilidades especiales (cono, carga, marcas, invocaciones)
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
	experiencia = 600, -- antes 150
	outfit = { lookType = 298 },
	vida = 1600, -- antes 600
	defensa = 12, armadura = 10,
	voces = { interval = 6000, chance = 20, { text = "Formen filas! La guardia no termina!", yell = true } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -25, maxDamage = -90 } }, -- antes 8-30
})

-- Encuentro 2: el Osario. Su carga en línea (telegrafiada) la lanza cripta.lua.
definir({
	nombre = "Campeon Caido",
	descripcion = "el campeon caido",
	experiencia = 900, -- antes 250
	outfit = { lookType = 306 }, -- aspecto del «undead gladiator»
	vida = 2200, -- antes 900
	defensa = 14, armadura = 12,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -30, maxDamage = -100 } }, -- antes 10-35
})

-- Invocación de la fase 2 del Rey Hueco.
definir({
	nombre = "Siervo Hueco",
	descripcion = "un siervo hueco",
	experiencia = 0,
	outfit = { lookType = 37 },
	vida = 400, -- antes 120
	velocidad = 90,
	defensa = 4, armadura = 4,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -15, maxDamage = -45 } }, -- antes 4-14
})

-- Jefe final. Sus fases, inmunidades y ataques especiales: Cripta.rey en cripta.lua.
definir({
	nombre = "Rey Hueco",
	descripcion = "el Rey Hueco",
	experiencia = 6000, -- antes 1200 (Gorruk: 4000)
	outfit = { lookType = 300 }, -- aspecto del «grim reaper»
	vida = 7500, -- antes 3000 (Gorruk: 5200)
	raza = "undead",
	velocidad = 70,
	defensa = 16, armadura = 14,
	empuja = true,
	eventos = { "ReyHuecoDanio", "ReyHuecoMuerte" },
	-- Canon (Biblia §3): Edric se sacrificó y perdió su identidad. No es un rey que se niega a morir: es un cascarón
	-- que repite ecos de un juramento sin entenderlo. Voces sin acentos (el nombre y las voces van tal cual al cliente).
	voces = { interval = 8000, chance = 15,
		{ text = "...que no se apague... la luz...", yell = true },
		{ text = "Lo jure... ya no se a quien...", yell = true },
		{ text = "Nadie pasa. Esa fue... la promesa.", yell = true } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = -40, maxDamage = -115 } }, -- antes 15-45
})
