-- Enemigos de la Fortaleza de los Bandidos (dungeon del área 1-10). Balance para un grupo de 2 a 4 de nivel 8-12
-- (Guardián ~435 de vida a nivel 10, Druida ~245, Hechicero ~225; el druida cura ~32 por segundo y el grupo
-- de 4 hace ~48 de daño por segundo). PROVISIONAL: falta la prueba con un grupo real. Las habilidades especiales (silbido del
-- Domador, hacha giratoria y jauría de Varg) no están aquí: las controla server/scripts/fortaleza/fortaleza.lua.
-- Nombres sin acentos: el cliente pinta cp1252 y Canary envía el nombre tal cual. En las voces, «¡» va como \161.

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
		race = "blood",
		corpse = def.cadaver,
		speed = def.velocidad or 95,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 }, -- la amenaza decide el objetivo
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false,
			pushable = false, rewardBoss = false, illusionable = false,
			canPushItems = true, canPushCreatures = def.empuja or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, -- el botín del jefe es personal y lo reparte fortaleza.lua
		attacks = def.ataques,
		defenses = { defense = def.defensa or 5, armor = def.armadura or 4 },
		elements = {},
		immunities = {},
		events = eventos,
	})
end

local ORO, CUERO, CARNE = 3031, 5878, 3577
local function melee(max)
	return { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
end

-- Encuentro 1: el patio de guardia
definir({
	nombre = "Bandido Veterano", descripcion = "un bandido veterano", experiencia = 100, vida = 260, velocidad = 92,
	outfit = { lookType = 129, lookHead = 114, lookBody = 40, lookLegs = 114, lookFeet = 95, lookAddons = 1 }, cadaver = 18050,
	voces = { interval = 6000, chance = 12, { text = "El Tuerto no deja entrar a nadie.", yell = false } },
	ataques = { melee(35) },
	botin = { { id = ORO, chance = 90000, maxCount = 20 }, { id = CUERO, chance = 15000 } },
})
definir({
	nombre = "Arquero Bandido", descripcion = "un arquero bandido", experiencia = 90, vida = 160, velocidad = 92,
	outfit = { lookType = 129, lookHead = 60, lookBody = 114, lookLegs = 114, lookFeet = 116, lookAddons = 1 }, cadaver = 18206,
	distancia = 4,
	ataques = {
		melee(15),
		{ name = "combat", interval = 2000, chance = 45, type = COMBAT_PHYSICALDAMAGE, minDamage = 0, maxDamage = -30, range = 7, shootEffect = CONST_ANI_ARROW, target = true },
	},
	botin = { { id = ORO, chance = 90000, maxCount = 20 } },
})
definir({
	nombre = "Sargento Garra", descripcion = "el sargento Garra", experiencia = 300, vida = 800, velocidad = 90,
	outfit = { lookType = 131, lookHead = 114, lookBody = 94, lookLegs = 114, lookFeet = 114, lookAddons = 1 }, cadaver = 18074,
	defensa = 10, armadura = 8, empuja = true,
	voces = { interval = 7000, chance = 20, { text = "\161A sus puestos, perros!", yell = true } },
	ataques = {
		melee(50),
		{ name = "combat", interval = 3000, chance = 20, type = COMBAT_PHYSICALDAMAGE, minDamage = -15, maxDamage = -40, range = 1, effect = CONST_ME_HITAREA, target = true },
	},
	botin = { { id = ORO, chance = 100000, maxCount = 50 } },
})

-- Encuentro 2: la perrera
definir({
	nombre = "Perro de Guerra", descripcion = "un perro de guerra", experiencia = 80, vida = 180, velocidad = 140,
	outfit = { lookType = 3 }, cadaver = 6009,
	ataques = { melee(30) },
	botin = { { id = CARNE, chance = 60000, maxCount = 2 }, { id = CUERO, chance = 30000 } },
})
definir({
	nombre = "Domador de Perros", descripcion = "el domador de perros", experiencia = 250, vida = 600, velocidad = 90,
	outfit = { lookType = 129, lookHead = 78, lookBody = 95, lookLegs = 95, lookFeet = 78, lookAddons = 2 }, cadaver = 18206,
	distancia = 3,
	voces = { interval = 6000, chance = 15, { text = "\161Muerde! \161Muerde!", yell = true } },
	ataques = {
		melee(30),
		{ name = "combat", interval = 2000, chance = 30, type = COMBAT_PHYSICALDAMAGE, minDamage = -10, maxDamage = -35, range = 6, shootEffect = CONST_ANI_WHIRLWINDCLUB, target = true },
	},
	botin = { { id = ORO, chance = 100000, maxCount = 40 } },
})

-- Jefe final: Varg el Tuerto. Hacha giratoria y jauría: fortaleza.lua (los eventos de los jefes los registra al crearlos).
definir({
	nombre = "Varg el Tuerto", descripcion = "Varg el Tuerto", experiencia = 1500, vida = 3500, velocidad = 85,
	outfit = { lookType = 129, lookHead = 114, lookBody = 94, lookLegs = 114, lookFeet = 114, lookAddons = 3 }, cadaver = 18050,
	defensa = 12, armadura = 10, empuja = true,
	voces = { interval = 8000, chance = 15, { text = "En mi bosque se paga peaje.", yell = true }, { text = "\161Un ojo me basta para verlos caer!", yell = true } },
	ataques = { melee(60) },
})

-- v2 (piloto-fortaleza.md §6): el Carcelero presenta la «Cadena» (la controla fortaleza.lua); el Contable y sus
-- matones guardan el almacén opcional. El Contable se queda detrás de los matones y tira monedas.
definir({
	nombre = "Carcelero", descripcion = "un carcelero", experiencia = 90, vida = 230, velocidad = 88,
	outfit = { lookType = 129, lookHead = 95, lookBody = 116, lookLegs = 95, lookFeet = 114, lookAddons = 2 }, cadaver = 18050,
	voces = { interval = 6000, chance = 12, { text = "Otra boca para la jaula.", yell = false } },
	ataques = { melee(30) },
	botin = { { id = ORO, chance = 90000, maxCount = 18 }, { id = CUERO, chance = 15000 } },
})
definir({
	nombre = "Maton", descripcion = "un matón", experiencia = 95, vida = 280, velocidad = 90,
	outfit = { lookType = 129, lookHead = 0, lookBody = 76, lookLegs = 94, lookFeet = 114, lookAddons = 1 }, cadaver = 18050,
	ataques = { melee(40) },
	botin = { { id = ORO, chance = 90000, maxCount = 20 } },
})
definir({
	nombre = "Contable", descripcion = "el Contable", experiencia = 160, vida = 320, velocidad = 85,
	outfit = { lookType = 128, lookHead = 78, lookBody = 79, lookLegs = 58, lookFeet = 76, lookAddons = 0 }, cadaver = 18206,
	distancia = 4, defensa = 6, armadura = 5,
	voces = { interval = 6000, chance = 20, { text = "\161Esto va en la cuenta!", yell = true } },
	ataques = {
		melee(15),
		{ name = "combat", interval = 2000, chance = 40, type = COMBAT_PHYSICALDAMAGE, minDamage = -8, maxDamage = -28, range = 6, shootEffect = CONST_ANI_SMALLSTONE, target = true },
	},
	botin = { { id = ORO, chance = 100000, maxCount = 45 } },
})
