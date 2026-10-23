-- Monstruos propios de El salón de Gorruk v2 (gorruk/gorruk.lua). Los demás (orcos, trolls, Rompehielo, Gorruk) están
-- en monstruos/tierras_altas.lua. Canary carga los scripts en orden indefinido: este archivo no usa nada de los demás al
-- cargarse. Nombres sin acentos (el cliente pinta cp1252); en las voces, «¡» va como \161.
-- Los eventos del jefe los registra gorruk.lua al crearlo (como Varg en la Fortaleza v2): aquí no se declaran.

local ORO, MINERAL, HIERRO = 3031, 5880, 3110

local function definir(def)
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
			summonable = false, attackable = true, hostile = true, convinceable = false,
			pushable = false, rewardBoss = false, illusionable = false,
			canPushItems = true, canPushCreatures = true,
			staticAttackChance = 90, targetDistance = 1, runHealth = 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = {}, -- el botín del jefe lo reparte gorruk.lua
		attacks = def.ataques,
		defenses = { defense = def.defensa or 10, armor = def.armadura or 8 },
		elements = def.elementos or {},
		immunities = {},
		events = { "Amenaza", "AmenazaMuerte" },
	})
end

-- J1 · el capataz de los esclavistas: manda las vagonetas por los carriles del patio de carga y, al 50 %, llama a los
-- mineros. Nivel 16-20 (Rompehielo 1 600 de vida, Gorruk 5 200).
definir({
	nombre = "Capataz Skarn", descripcion = "Skarn, el capataz de los Colmillos", experiencia = 900, vida = 1700, velocidad = 95,
	outfit = { lookType = 59 }, cadaver = 5980, defensa = 12, armadura = 10,
	voces = { interval = 7000, chance = 15, { text = "\161A picar, gusanos!", yell = true }, { text = "\161La veta no se pica sola!", yell = true } },
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -95 } },
})
