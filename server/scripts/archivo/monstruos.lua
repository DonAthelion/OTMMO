-- Enemigos del Archivo de los Nombres (dungeon instanciada de la región 7, nivel 66-70; archivo.lua). Números del plano
-- (vault OT-MMO/mapas/region-7/plano.md §7, «×1,3 sobre el Santuario»): PROVISIONALES, a probar con un grupo real. La
-- experiencia de ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario.
-- Sprites de Tibia (solo el dibujo): Hifa con el humorless fungus 517, el Fiel con Paiz the Pauperizer 362 y el Tasador
-- con el traje de viajero 289 en gris, hasta que tengan arte propio (el sombrero de ala ancha y la balanza de hueso de
-- Mensor). Las habilidades de los comunes son las de monstruos/micelio.lua (eventos por nombre).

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
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 20, armor = def.armadura or 20 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end

definir({
	nombre = "Escultor Sordo del Archivo", descripcion = "un escultor sordo del Archivo", experiencia = 1100, vida = 2200, velocidad = 90,
	outfit = { lookType = 990 }, eventos = { "MicelioTalla" }, ataques = { melee(0, 250) },
	botin = { { id = ORO, chance = 90000, maxCount = 110 } },
})
definir({
	nombre = "Ojo de Eco del Archivo", descripcion = "un ojo de eco del Archivo", experiencia = 1050, vida = 1700, velocidad = 0, distancia = 4,
	outfit = { lookType = 108 }, raza = "venom", eventos = { "MicelioRepite" },
	ataques = { { name = "combat", interval = 2000, chance = 80, type = COMBAT_ENERGYDAMAGE, minDamage = -100, maxDamage = -220, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 105 } },
})
definir({
	nombre = "Fantasma de Moho del Archivo", descripcion = "un fantasma de moho del Archivo", experiencia = 1050, vida = 1900, velocidad = 100,
	outfit = { lookType = 1298 }, raza = "undead", eventos = { "MicelioEcoGolpe" }, ataques = { melee(0, 220) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 30 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 85000, maxCount = 105 } },
})
definir({
	nombre = "Escarabajo Micobionte del Archivo", descripcion = "un escarabajo micobionte del Archivo", experiencia = 950, vida = 1900, velocidad = 95,
	outfit = { lookType = 1620 }, raza = "venom", eventos = { "MicelioCarga" }, armadura = 30, ataques = { melee(0, 200) },
	botin = { { id = ORO, chance = 85000, maxCount = 100 } },
})
definir({
	nombre = "Cobrador Menor del Archivo", descripcion = "un cobrador menor del Archivo", experiencia = 1000, vida = 2000, velocidad = 100,
	outfit = { lookType = 133, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, ataques = { melee(0, 215) },
	botin = { { id = ORO, chance = 90000, maxCount = 110 } },
})
definir({
	nombre = "Fungosaurio del Archivo", descripcion = "un fungosaurio del Archivo", experiencia = 1300, vida = 2800, velocidad = 80,
	outfit = { lookType = 1555 }, eventos = { "MicelioPisoton" }, armadura = 32, defensa = 28, ataques = { melee(0, 250) },
	botin = { { id = ORO, chance = 90000, maxCount = 115 } },
})
definir({
	nombre = "Hongo Hediondo del Archivo", descripcion = "un hongo hediondo del Archivo", experiencia = 1100, vida = 2300, velocidad = 60,
	outfit = { lookType = 499 }, raza = "venom", eventos = { "MicelioHedor" }, ataques = { melee(0, 220) },
	botin = { { id = ORO, chance = 90000, maxCount = 105 } },
})
-- adds de los jefes
definir({
	nombre = "Espora Lectora", descripcion = "una espora lectora que cura a Hifa", experiencia = 300, vida = 900, velocidad = 0,
	outfit = { lookType = 1773 }, raza = "venom", ataques = {},
})
definir({
	nombre = "Contrapeso", descripcion = "un contrapeso del Fiel", experiencia = 300, vida = 1200, velocidad = 0, sinAmenaza = true,
	outfit = { lookType = 133, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0 }, ataques = { melee(0, 80) },
})
definir({
	nombre = "Recibo", descripcion = "un recibo con tu nombre", experiencia = 200, vida = 2500, velocidad = 110,
	outfit = { lookType = 128 }, ataques = { melee(60, 200) },
})
-- jefes
definir({
	nombre = "Hifa la Archivera", descripcion = "Hifa la Archivera, el hongo que cuida el Archivo", experiencia = 9000, vida = 22000, velocidad = 70, jefe = true,
	outfit = { lookType = 517 }, raza = "venom", defensa = 30, armadura = 30,
	voces = { interval = 8000, chance = 12, { text = "Ficha, numero, estante.", yell = false } },
	ataques = { melee(90, 230), { name = "combat", interval = 2000, chance = 50, type = COMBAT_EARTHDAMAGE, minDamage = -80, maxDamage = -190, range = 6, shootEffect = CONST_ANI_EARTH, target = true } },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 50 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
})
definir({
	nombre = "El Fiel de la Balanza", descripcion = "el Fiel de la Balanza, que pesa lo que hay que cobrar", experiencia = 11000, vida = 30000, velocidad = 75, jefe = true,
	outfit = { lookType = 362 }, defensa = 32, armadura = 32,
	voces = { interval = 8000, chance = 12, { text = "Lo que pesa mas, se hunde.", yell = false } },
	ataques = { melee(110, 250) },
})
definir({
	nombre = "El Tasador", descripcion = "Ilario Mensor, el Tasador, farero y tasador de Levante", experiencia = 20000, vida = 52000, velocidad = 85, jefe = true,
	outfit = { lookType = 289, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 0, lookAddons = 2 }, defensa = 34, armadura = 34,
	voces = { interval = 9000, chance = 12, { text = "Todo tiene un precio.", yell = false } },
	ataques = { melee(120, 260), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -90, maxDamage = -200, range = 6, shootEffect = CONST_ANI_DEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})
