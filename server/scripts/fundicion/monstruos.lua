-- Enemigos de la Fundición del Sol Roto (dungeon instanciada de la región 5, nivel 46-50; fundicion.lua). Números del
-- plano (vault OT-MMO/mapas/cicatriz/plano.md §7): PROVISIONALES, a probar con un grupo real. La experiencia de ficha
-- pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario (fundicion.lua).
-- Sprites de Tibia (solo el dibujo): Hurgón con el cyclops smith 277, Vitra con un atuendo humano de vidriera (colores
-- ámbar) y Maese Urd, enano vivo (cambio del 25-oct: Hollín Alto es enano), con el dwarf geomancer 66 hasta que tenga
-- arte propio (el brazo de vidrio). Las habilidades de los comunes son las de monstruos/cicatriz.lua (eventos por nombre).

local ORO = 3031

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = def.sinAmenaza and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = def.atacable ~= false, hostile = def.atacable ~= false, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false, staticAttackChance = 90,
			targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = def.fuego or false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 18, armor = def.armadura or 18 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end

definir({
	nombre = "Ciclope de Carga de la Fundicion", descripcion = "un cíclope de carga de la Fundición", experiencia = 700, vida = 1200, velocidad = 85,
	outfit = { lookType = 280 }, cadaver = 771, eventos = { "CicatrizEmbestida" }, ataques = { melee(0, 150) },
	botin = { { id = ORO, chance = 85000, maxCount = 70 } },
})
definir({
	nombre = "Guardia Colmillo de la Fundicion", descripcion = "un guardia colmillo de la Fundición", experiencia = 820, vida = 1300, velocidad = 95,
	outfit = { lookType = 59 }, cadaver = 6001, eventos = { "CicatrizLatigo" }, ataques = { melee(0, 160) },
	botin = { { id = ORO, chance = 85000, maxCount = 75 } },
})
definir({
	nombre = "Contrabandista de la Fundicion", descripcion = "un contrabandista del Hollín", experiencia = 760, vida = 1000, velocidad = 95, distancia = 4,
	outfit = { lookType = 129, lookHead = 114, lookBody = 114, lookLegs = 94, lookFeet = 114, lookAddons = 1 }, cadaver = 18046, eventos = { "CicatrizBombaHollin" },
	ataques = { melee(0, 70), { name = "combat", interval = 2000, chance = 65, type = COMBAT_PHYSICALDAMAGE, minDamage = -50, maxDamage = -130, range = 5, shootEffect = CONST_ANI_SMALLSTONE, target = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 75 } },
})
definir({
	nombre = "Arana de Cristal de la Fundicion", descripcion = "una araña de cristal de la Fundición", experiencia = 740, vida = 1100, velocidad = 100,
	outfit = { lookType = 263 }, cadaver = 7344, raza = "venom", eventos = { "CicatrizTela" }, ataques = { melee(0, 130) },
	botin = { { id = ORO, chance = 85000, maxCount = 75 } },
})
definir({
	nombre = "Gusano de Fulgurita de la Fundicion", descripcion = "un gusano de fulgurita de la Fundición", experiencia = 800, vida = 1400, velocidad = 75,
	outfit = { lookType = 527 }, cadaver = 17425, eventos = { "CicatrizTaladro" }, ataques = { melee(0, 150) },
	botin = { { id = ORO, chance = 85000, maxCount = 80 } },
})
definir({
	nombre = "Golem de Vidrio de la Fundicion", descripcion = "un gólem de vidrio de la Fundición", experiencia = 900, vida = 1800, velocidad = 70,
	outfit = { lookType = 301 }, cadaver = 8105, raza = "undead", armadura = 30, defensa = 25, eventos = { "CicatrizGolemMuerte" },
	ataques = { melee(0, 160) }, botin = { { id = ORO, chance = 90000, maxCount = 85 } },
})
definir({
	nombre = "Elemental de Destello de la Fundicion", descripcion = "un elemental de destello de la Fundición", experiencia = 780, vida = 1100, velocidad = 95,
	outfit = { lookType = 293 }, cadaver = 8138, raza = "energy", eventos = { "CicatrizDestello" }, luz = { level = 4, color = 215 },
	ataques = { melee(0, 140, COMBAT_ENERGYDAMAGE) }, botin = { { id = ORO, chance = 85000, maxCount = 75 } },
})
definir({
	nombre = "Ciclope Fundidor de la Fundicion", descripcion = "un cíclope fundidor de la Fundición", experiencia = 900, vida = 1500, velocidad = 80,
	outfit = { lookType = 277 }, cadaver = 656, eventos = { "CicatrizMartillazo" }, ataques = { melee(0, 170) },
	botin = { { id = ORO, chance = 90000, maxCount = 85 } },
})
-- adds de los jefes
definir({
	nombre = "Ayudante de Hurgon", descripcion = "un ayudante del capataz", experiencia = 450, vida = 900, velocidad = 95,
	outfit = { lookType = 280 }, cadaver = 0, ataques = { melee(0, 120) },
})
definir({
	nombre = "Fundidor de Urd", descripcion = "un cíclope fundidor de Maese Urd", experiencia = 450, vida = 1100, velocidad = 85,
	outfit = { lookType = 277 }, cadaver = 0, ataques = { melee(0, 140) },
})
-- objetos vivos de Vitra: la burbuja (se revienta de un golpe) y la jaula (600 de vida)
definir({
	nombre = "Burbuja de Vidrio", descripcion = "una burbuja de vidrio fundido", experiencia = 0, vida = 1, velocidad = 60, sinAmenaza = true,
	outfit = { lookTypeEx = 2118 }, cadaver = 0, raza = "fire", ataques = {}, fuego = true,
})
definir({
	nombre = "Jaula de Vidrio", descripcion = "una jaula de vidrio", experiencia = 0, vida = 600, velocidad = 0, sinAmenaza = true,
	outfit = { lookTypeEx = 7809 }, cadaver = 0, raza = "undead", ataques = {}, defensa = 0, armadura = 0,
})
-- jefes
definir({
	nombre = "Hurgon", descripcion = "Hurgón, capataz de la Fundición", experiencia = 4500, vida = 9000, velocidad = 85, jefe = true,
	outfit = { lookType = 277 }, cadaver = 656, defensa = 25, armadura = 25,
	voces = { interval = 8000, chance = 12, { text = "\161A la carga!", yell = true } },
	ataques = { melee(70, 160) },
})
definir({
	nombre = "Vitra", descripcion = "Vitra, la vidriera de la Fundición", experiencia = 6000, vida = 11000, velocidad = 90, jefe = true, distancia = 4,
	outfit = { lookType = 138, lookHead = 79, lookBody = 79, lookLegs = 94, lookFeet = 114, lookAddons = 0 }, cadaver = 0, defensa = 22, armadura = 22,
	voces = { interval = 8000, chance = 12, { text = "Una buena pieza... no se sopla con prisa.", yell = false } },
	ataques = { melee(0, 80), { name = "combat", interval = 2000, chance = 80, type = COMBAT_FIREDAMAGE, minDamage = -60, maxDamage = -150, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
})
definir({
	nombre = "Maese Urd", descripcion = "Maese Urd, fundidor mayor del Sol Roto", experiencia = 12000, vida = 26000, velocidad = 80, jefe = true,
	outfit = { lookType = 66 }, cadaver = 6015, defensa = 30, armadura = 30,
	voces = { interval = 9000, chance = 12, { text = "El horno no se apaga. Nunca se apagó.", yell = false } },
	ataques = { melee(90, 190) },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 40 } },
})
