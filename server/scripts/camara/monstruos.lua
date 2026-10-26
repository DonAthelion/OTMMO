-- Enemigos de la Cámara del Noveno Sello (dungeon instanciada de la región 10, nivel 96-100; camara.lua). Números del plano
-- (vault OT-MMO/mapas/region-10/plano.md §7, «×1,2 sobre el Palacio»): PROVISIONALES, a probar con un grupo real. La
-- experiencia de ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario.
-- Sprites de Tibia (solo el dibujo): el Carcelero de Ascuas con el fire overlord 243, la Lectora de Cadencias con la dawnfire
-- asura 150 y el Portaascuas con el atuendo de mago 145 (gris y brasa, con sus añadidos), hasta que tengan arte propio.
-- Chispa del Carcelero: magma bubble 1413; Lente Rota: crystal golem dañado 508; Ascua de Faro: lava creature 1414. Las
-- habilidades de los comunes son las de monstruos/umbral.lua (eventos por nombre).

local ORO = 3031

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = def.sinAmenaza and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "fire", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = def.atacable ~= false, hostile = def.atacable ~= false, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false, staticAttackChance = 90,
			targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = true, canWalkOnPoison = false,
		},
		light = def.luz or { level = 2, color = 206 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 26, armor = def.armadura or 26 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end
local FUEGO = { { type = COMBAT_FIREDAMAGE, percent = 40 }, { type = COMBAT_ICEDAMAGE, percent = -20 } }

definir({
	nombre = "Custodio de la Camara", descripcion = "un custodio de basalto de la Cámara", experiencia = 1800, vida = 3700, velocidad = 85,
	outfit = { lookType = 333 }, raza = "undead", eventos = { "UmbralSello" }, armadura = 42, defensa = 34, ataques = { melee(0, 380) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_FIREDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 90000, maxCount = 170 } },
})
definir({
	nombre = "Elector de la Camara", descripcion = "un Elector del Cónclave en la Cámara", experiencia = 1650, vida = 2900, velocidad = 110, raza = "blood",
	outfit = { lookType = 132, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114, lookAddons = 1 }, eventos = { "UmbralOfrenda" },
	ataques = { melee(0, 270), { name = "combat", interval = 2000, chance = 45, type = COMBAT_FIREDAMAGE, minDamage = -130, maxDamage = -300, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 160 } },
})
definir({
	nombre = "Igneo de la Camara", descripcion = "un ígneo de la Cámara", experiencia = 1650, vida = 2800, velocidad = 115,
	outfit = { lookType = 242 }, eventos = { "UmbralLlamarada" },
	ataques = { melee(0, 270), { name = "combat", interval = 2000, chance = 45, type = COMBAT_FIREDAMAGE, minDamage = -140, maxDamage = -310, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 100 }, { type = COMBAT_ICEDAMAGE, percent = -30 } },
	botin = { { id = ORO, chance = 90000, maxCount = 160 } },
})
definir({
	nombre = "Acechador de la Camara", descripcion = "un acechador de la Cámara", experiencia = 1750, vida = 3100, velocidad = 105,
	outfit = { lookType = 1041 }, eventos = { "UmbralZarpazo" }, ataques = { melee(0, 360) }, elementos = FUEGO,
	botin = { { id = ORO, chance = 90000, maxCount = 165 } },
})
definir({
	nombre = "Golem de la Camara", descripcion = "un gólem de escoria de la Cámara", experiencia = 1850, vida = 3900, velocidad = 80,
	outfit = { lookType = 491 }, eventos = { "UmbralCostra" }, armadura = 42, defensa = 34, ataques = { melee(0, 390) },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 60 }, { type = COMBAT_ICEDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 90000, maxCount = 175 } },
})
definir({
	nombre = "Portaantorchas de la Camara", descripcion = "un portaantorchas del Cónclave en la Cámara", experiencia = 1650, vida = 2900, velocidad = 105, raza = "blood",
	outfit = { lookType = 541 }, eventos = { "UmbralPrender" },
	ataques = { melee(0, 280), { name = "combat", interval = 2000, chance = 45, type = COMBAT_FIREDAMAGE, minDamage = -130, maxDamage = -300, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 160 } },
})
-- adds de los jefes
definir({
	nombre = "Chispa del Carcelero", descripcion = "una chispa que persigue a quien elige", experiencia = 300, vida = 900, velocidad = 140, sinAmenaza = true,
	outfit = { lookType = 1413 }, eventos = { "CamaraChispa" }, ataques = {},
	voces = { interval = 4000, chance = 25, { text = "*chisporrotea*", yell = false } },
})
definir({
	nombre = "Lente Rota", descripcion = "una lente rota que afina la cadencia", experiencia = 350, vida = 2200, velocidad = 0,
	outfit = { lookType = 508 }, raza = "energy", ataques = {},
})
definir({
	nombre = "Ascua de Faro", descripcion = "una de las ocho ascuas del Portaascuas", experiencia = 400, vida = 2600, velocidad = 0,
	outfit = { lookType = 1414 }, eventos = { "CamaraAscuaMuerte" }, ataques = {},
})
-- jefes
definir({
	nombre = "El Carcelero de Ascuas", descripcion = "el Carcelero de Ascuas, que encadena a los elegidos", experiencia = 15500, vida = 38000, velocidad = 80, jefe = true,
	outfit = { lookType = 243 }, defensa = 36, armadura = 36,
	voces = { interval = 8000, chance = 12, { text = "Uno se queda. Siempre uno.", yell = true } },
	ataques = { melee(130, 350), { name = "combat", interval = 2000, chance = 40, type = COMBAT_FIREDAMAGE, minDamage = -130, maxDamage = -270, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = FUEGO,
})
definir({
	nombre = "La Lectora de Cadencias", descripcion = "la Lectora de Cadencias, farera del Cónclave", experiencia = 18500, vida = 51000, velocidad = 75, jefe = true,
	outfit = { lookType = 150 }, defensa = 38, armadura = 38,
	voces = { interval = 8000, chance = 12, { text = "Tres y dos. Dos y dos. Cinco.", yell = false } },
	ataques = { melee(150, 350), { name = "combat", interval = 2000, chance = 45, type = COMBAT_ENERGYDAMAGE, minDamage = -140, maxDamage = -290, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 40 }, { type = COMBAT_ICEDAMAGE, percent = -15 } },
})
definir({
	nombre = "El Portaascuas", descripcion = "el Portaascuas, Severo, el último farero del Umbral", experiencia = 34000, vida = 89000, velocidad = 85, jefe = true, raza = "blood",
	outfit = { lookType = 145, lookHead = 114, lookBody = 114, lookLegs = 94, lookFeet = 94, lookAddons = 3 }, defensa = 40, armadura = 40,
	voces = { interval = 9000, chance = 12, { text = "La luz se paga. La paga uno.", yell = false } },
	ataques = { melee(170, 380), { name = "combat", interval = 2000, chance = 40, type = COMBAT_FIREDAMAGE, minDamage = -140, maxDamage = -300, range = 6, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = FUEGO,
})

-- Chispa del Carcelero: persigue a su presa; si la alcanza (pegada), estalla: un 25 % a ella y desaparece
local chispa = CreatureEvent("CamaraChispa")
function chispa.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 then
		local d = math.floor(t:getMaxHealth() * 0.25)
		doTargetCombatHealth(creature, t, COMBAT_FIREDAMAGE, -d, -d, CONST_ME_FIREAREA)
		t:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("La chispa del Carcelero te alcanza y estalla."))
		creature:remove()
	end
	return true
end
chispa:register()
