-- Enemigos de la Calzada Vieja (nivel 12-18): la Galería del Turbal (cueva bajo El Lomo) y el Jabalí del Rastrojo
-- (campos de los colonos, tools/map-editor/scripts/calzada_rastrojo.mts). Plano: vault
-- OT-MMO/mapas/diversidad-zonas.md (paso 3). Cifras entre el Oso Pardo (60/160) y el Orco Berserker (110/240):
-- PROVISIONALES, medir con jugadores. Solo oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/calzada_turbal.mts). Arte: sprites de Tibia
-- (solo el dibujo). La élite (Madre del Turbal) llega con la cadena de la cartógrafa.

local ORO, CARNE, TELA_ARANA, CUERO = 3031, 3577, 5879, 5878

-- ponytail: copia del definir de cenagal.lua (el orden de carga de los scripts no está garantizado)
local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = false, canPushCreatures = false, staticAttackChance = 90,
			targetDistance = 1, runHealth = def.huye or 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques, defenses = { defense = def.defensa or 8, armor = def.armadura or 8 },
		elements = def.elementos or {}, immunities = {}, events = { "Amenaza", "AmenazaMuerte" },
	})
end
local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end

definir({
	nombre = "Murcielago del Turbal", descripcion = "un murciélago del turbal", experiencia = 55, vida = 130, velocidad = 125,
	outfit = { lookType = 122 }, cadaver = 6053, huye = 20,
	voces = { interval = 6000, chance = 10, { text = "Iiiik!", yell = false } },
	ataques = { melee(35) },
	botin = { { id = ORO, chance = 60000, maxCount = 12 } },
})
definir({
	nombre = "Sapo del Turbal", descripcion = "un sapo del turbal", experiencia = 70, vida = 180, velocidad = 85,
	outfit = { lookType = 222 }, cadaver = 6077, raza = "venom",
	voces = { interval = 6000, chance = 10, { text = "Croac.", yell = false } },
	ataques = { melee(42, { condition = { type = CONDITION_POISON, totalDamage = 20, interval = 4000 } }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 70000, maxCount = 15 }, { id = CARNE, chance = 15000 } },
})
definir({
	nombre = "Arana del Turbal", descripcion = "una araña del turbal", experiencia = 95, vida = 220, velocidad = 100,
	outfit = { lookType = 36 }, cadaver = 5974, raza = "venom", armadura = 10,
	ataques = { melee(50, { condition = { type = CONDITION_POISON, totalDamage = 35, interval = 4000 } }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 50 }, { type = COMBAT_FIREDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 75000, maxCount = 20 }, { id = TELA_ARANA, chance = 12000 } },
})
definir({
	nombre = "Jabali del Rastrojo", descripcion = "un jabalí del rastrojo", experiencia = 65, vida = 170, velocidad = 95,
	outfit = { lookType = 380 }, cadaver = 12321,
	voces = { interval = 6000, chance = 10, { text = "Grunf!", yell = false } },
	ataques = { melee(45) },
	botin = { { id = ORO, chance = 65000, maxCount = 14 }, { id = CARNE, chance = 40000, maxCount = 2 }, { id = CUERO, chance = 15000 } },
})

-- Élite de la Galería del Turbal (parte e, cadena «El mapa del Turbal»): Hondonada del piso 9, reaparece a los 10 min.
-- Para 1 personaje de nivel 16-18 con pociones o 2 de nivel 14. Cifras PROVISIONALES.
definir({
	nombre = "Madre del Turbal", descripcion = "la madre del turbal", experiencia = 900, vida = 1800, velocidad = 110,
	outfit = { lookType = 38 }, cadaver = 5977, raza = "venom", armadura = 16, defensa = 14,
	voces = { interval = 5000, chance = 15, { text = "Sssss...", yell = false } },
	ataques = {
		melee(85, { condition = { type = CONDITION_POISON, totalDamage = 60, interval = 4000 } }),
		{ name = "combat", interval = 3000, chance = 35, type = COMBAT_EARTHDAMAGE, minDamage = -30, maxDamage = -70, range = 5, shootEffect = CONST_ANI_POISON, target = true },
		{ name = "speed", interval = 6000, chance = 25, speedChange = -300, range = 5, shootEffect = CONST_ANI_SNOWBALL, effect = CONST_ME_POFF, target = true, duration = 3000 },
	},
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 70 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 100000, maxCount = 120 }, { id = TELA_ARANA, chance = 100000, maxCount = 3 } },
})

-- El Lobo de Turbera (parte f, cadena «Sin cadenas»): acecha a los Libres de Hondahierro junto al Lago Gris; uno solo,
-- reaparece a los 5 min. Más fuerte que un jabalí, sin llegar a élite. Cifras PROVISIONALES.
definir({
	nombre = "Lobo de Turbera", descripcion = "el lobo de turbera", experiencia = 320, vida = 750, velocidad = 120,
	outfit = { lookType = 27 }, cadaver = 5968, armadura = 12, defensa = 12,
	voces = { interval = 5000, chance = 15, { text = "Grrrr...", yell = false } },
	ataques = { melee(70), { name = "speed", interval = 5000, chance = 20, speedChange = -250, range = 1, effect = CONST_ME_POFF, target = true, duration = 2000 } },
	botin = { { id = ORO, chance = 100000, maxCount = 60 }, { id = CARNE, chance = 100000, maxCount = 3 }, { id = CUERO, chance = 60000, maxCount = 2 } },
})
