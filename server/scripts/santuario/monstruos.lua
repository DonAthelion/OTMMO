-- Enemigos del Santuario de los Juramentos (dungeon instanciada de la región 6, nivel 56-60; santuario.lua). Números del
-- plano (vault OT-MMO/mapas/region-6/plano.md §7): PROVISIONALES, a probar con un grupo real. La experiencia de ficha
-- pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario (santuario.lua).
-- Sprites de Tibia (solo el dibujo): Cardo con el elf scout 64, Mirra con el elf arcanist 63 y el Guardián de Corteza
-- con el wilting leaf golem 573, hasta que tengan arte propio (las tijeras de Cardo, la corteza gris del Guardián). Las
-- habilidades de los comunes son las de monstruos/raiz.lua y monstruos/cicatriz.lua (eventos por nombre).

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
	nombre = "Retono Arraigado del Santuario", descripcion = "un retoño arraigado del Santuario", experiencia = 850, vida = 1500, velocidad = 80,
	outfit = { lookType = 310 }, raza = "venom", eventos = { "RaizRaices" }, ataques = { melee(0, 170) },
	botin = { { id = ORO, chance = 85000, maxCount = 85 } },
})
definir({
	nombre = "Zarcillo Errante del Santuario", descripcion = "un zarcillo errante del Santuario", experiencia = 850, vida = 1400, velocidad = 95,
	outfit = { lookType = 980 }, eventos = { "RaizEspora" }, ataques = { melee(0, 175) },
	botin = { { id = ORO, chance = 85000, maxCount = 85 } },
})
definir({
	nombre = "Oso de Musgo del Santuario", descripcion = "un oso de musgo del Santuario", experiencia = 1000, vida = 2100, velocidad = 85,
	outfit = { lookType = 720 }, eventos = { "CicatrizEmbestida" }, armadura = 25, ataques = { melee(0, 200) },
	botin = { { id = ORO, chance = 90000, maxCount = 95 } },
})
definir({
	nombre = "Olvidado del Santuario", descripcion = "un olvidado del Santuario", experiencia = 950, vida = 1500, velocidad = 100, distancia = 4,
	outfit = { lookType = 64 }, eventos = { "RaizFlechaHilo" },
	ataques = { melee(0, 90), { name = "combat", interval = 2000, chance = 70, type = COMBAT_PHYSICALDAMAGE, minDamage = -70, maxDamage = -190, range = 6, shootEffect = CONST_ANI_ARROW, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 95 } },
})
definir({
	nombre = "Driada Marchita del Santuario", descripcion = "una dríada marchita del Santuario", experiencia = 950, vida = 1300, velocidad = 90, distancia = 3,
	outfit = { lookType = 137 }, eventos = { "RaizCanto" },
	ataques = { melee(0, 100), { name = "combat", interval = 2000, chance = 60, type = COMBAT_EARTHDAMAGE, minDamage = -80, maxDamage = -180, range = 5, shootEffect = CONST_ANI_EARTH, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 95 } },
})
definir({
	nombre = "Lobo de Corteza del Santuario", descripcion = "un lobo de corteza del Santuario", experiencia = 900, vida = 1500, velocidad = 105,
	outfit = { lookType = 414 }, eventos = { "RaizAullido" }, ataques = { melee(0, 185) },
	botin = { { id = ORO, chance = 85000, maxCount = 90 } },
})
definir({
	nombre = "Eco de Juramento del Santuario", descripcion = "un eco de juramento del Santuario", experiencia = 1050, vida = 1700, velocidad = 95,
	outfit = { lookType = 2014 }, raza = "undead", eventos = { "RaizCeniza" }, ataques = { melee(0, 205) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 30 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 85000, maxCount = 95 } },
})
definir({
	nombre = "Ent de Raiz del Santuario", descripcion = "un ent de raíz del Santuario", experiencia = 1200, vida = 2400, velocidad = 60,
	outfit = { lookType = 567 }, eventos = { "CicatrizMartillazo" }, armadura = 30, defensa = 28, ataques = { melee(0, 230) },
	botin = { { id = ORO, chance = 90000, maxCount = 105 } },
})
-- adds de los jefes
definir({
	nombre = "Zarcillo de Cardo", descripcion = "un zarcillo de la siembra de Cardo", experiencia = 0, vida = 200, velocidad = 0, sinAmenaza = true,
	outfit = { lookType = 980 }, ataques = { melee(0, 60) },
})
definir({
	nombre = "Eco del Telar", descripcion = "un eco que se levanta del telar", experiencia = 400, vida = 1100, velocidad = 95,
	outfit = { lookType = 2014 }, raza = "undead", ataques = { melee(0, 160) },
})
definir({
	nombre = "Retono del Guardian", descripcion = "un retoño de la muda del Guardián", experiencia = 300, vida = 900, velocidad = 70,
	outfit = { lookType = 310 }, ataques = { melee(0, 120) },
})
-- jefes
definir({
	nombre = "Cardo el Podador", descripcion = "Cardo el Podador, el que cortaba los hilos", experiencia = 6000, vida = 12000, velocidad = 90, jefe = true,
	outfit = { lookType = 64 }, defensa = 28, armadura = 28,
	voces = { interval = 8000, chance = 12, { text = "Una linea de mas... aqui... o aqui...", yell = false } },
	ataques = { melee(80, 200) },
})
definir({
	nombre = "Mirra la Tejedora", descripcion = "Mirra la Tejedora, la que tejía lo que le dictaban", experiencia = 7500, vida = 15000, velocidad = 85, jefe = true, distancia = 3,
	outfit = { lookType = 63 }, defensa = 25, armadura = 25,
	voces = { interval = 8000, chance = 12, { text = "Hoja, estrella, ola... o era ola, hoja...", yell = false } },
	ataques = { melee(0, 110), { name = "combat", interval = 2000, chance = 80, type = COMBAT_EARTHDAMAGE, minDamage = -80, maxDamage = -190, range = 6, shootEffect = CONST_ANI_EARTH, target = true } },
})
definir({
	nombre = "Guardian de Corteza", descripcion = "el Guardián de Corteza, que juró no soltar nunca la Raíz", experiencia = 15000, vida = 35000, velocidad = 70, jefe = true,
	outfit = { lookType = 573 }, defensa = 32, armadura = 32,
	voces = { interval = 9000, chance = 12, { text = "No suelto. No puedo soltar.", yell = false } },
	ataques = { melee(110, 240) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
})
