-- Enemigos del Palacio de las Voces (dungeon instanciada de la región 9, nivel 86-90; palacio.lua). Números del plano
-- (vault OT-MMO/mapas/region-9/plano.md §7, «×1,2 sobre la Batería»): PROVISIONALES, a probar con un grupo real. La
-- experiencia de ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario.
-- Sprites de Tibia (solo el dibujo): el Heraldo con el soul-broken harbinger 1137, la Jurada Mayor con lady tenebris 433 y
-- el Regente de los Ecos con king zelos 1224, hasta que tengan arte propio. Pregonero: lost soul 1268; Jurado del Palacio:
-- white shade 560; Eco del Regente: king zelos 1224 en gris. Las habilidades de los comunes son las de monstruos/ardamar.lua
-- (eventos por nombre). Todos llevan «ArdamarLey» (la regla no se oye dentro del Palacio: no hace nada aquí).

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
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 24, armor = def.armadura or 24 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end

definir({
	nombre = "Caballero del Palacio", descripcion = "un caballero de la guardia del Palacio", experiencia = 1550, vida = 3100, velocidad = 105,
	outfit = { lookType = 1317, lookHead = 95, lookBody = 114, lookLegs = 79, lookFeet = 95 }, raza = "undead", eventos = { "ArdamarFormacion" }, armadura = 38, ataques = { melee(0, 330) },
	botin = { { id = ORO, chance = 90000, maxCount = 150 } },
})
definir({
	nombre = "Eco del Palacio", descripcion = "el eco de un cortesano del Palacio", experiencia = 1450, vida = 2500, velocidad = 105,
	outfit = { lookType = 1268 }, raza = "undead", eventos = { "ArdamarRepeticion" },
	ataques = { melee(0, 230), { name = "combat", interval = 2000, chance = 45, type = COMBAT_DEATHDAMAGE, minDamage = -120, maxDamage = -280, range = 5, shootEffect = CONST_ANI_SUDDENDEATH, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 90000, maxCount = 140 } },
})
definir({
	nombre = "Estatua del Palacio", descripcion = "una estatua del Palacio", experiencia = 1600, vida = 3600, velocidad = 80,
	outfit = { lookType = 345 }, raza = "undead", eventos = { "ArdamarPeana" }, armadura = 40, defensa = 34, ataques = { melee(0, 340) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_EARTHDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 90000, maxCount = 150 } },
})
definir({
	nombre = "Penitente del Palacio", descripcion = "un penitente del Cónclave en el Palacio", experiencia = 1450, vida = 2600, velocidad = 105,
	outfit = { lookType = 553, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, eventos = { "ArdamarDiezmo" }, ataques = { melee(0, 280) },
	botin = { { id = ORO, chance = 90000, maxCount = 140 } },
})
definir({
	nombre = "Anima del Palacio", descripcion = "el ánima de un jurado del Palacio", experiencia = 1500, vida = 2600, velocidad = 100,
	outfit = { lookType = 560 }, raza = "undead", eventos = { "ArdamarVoto" },
	ataques = { melee(0, 230), { name = "combat", interval = 2000, chance = 45, type = COMBAT_ICEDAMAGE, minDamage = -120, maxDamage = -280, range = 5, shootEffect = CONST_ANI_ICE, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 25 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 90000, maxCount = 140 } },
})
definir({
	nombre = "Guardian del Palacio", descripcion = "un guardián del Palacio", experiencia = 1750, vida = 3900, velocidad = 95,
	outfit = { lookType = 1190 }, raza = "undead", eventos = { "ArdamarLosa" }, armadura = 38, defensa = 32, ataques = { melee(0, 360) },
	botin = { { id = ORO, chance = 90000, maxCount = 160 } },
})
-- adds de los jefes
definir({
	nombre = "Pregonero", descripcion = "un pregonero del Heraldo", experiencia = 350, vida = 1300, velocidad = 120, sinAmenaza = true,
	outfit = { lookType = 1268 }, raza = "undead", eventos = { "PalacioPregonero" }, ataques = { melee(0, 120) },
	voces = { interval = 4000, chance = 25, { text = "¡Oíd, oíd!", yell = false } },
})
definir({
	nombre = "Jurado del Palacio", descripcion = "un jurado que vota con la Jurada Mayor", experiencia = 400, vida = 1900, velocidad = 0,
	outfit = { lookType = 560 }, raza = "undead", ataques = {},
})
definir({
	nombre = "Eco del Regente", descripcion = "un eco del Regente", experiencia = 400, vida = 2600, velocidad = 90,
	outfit = { lookType = 1224 }, raza = "undead", eventos = { "PalacioEcoMuerte" }, ataques = { melee(0, 180) },
})
-- jefes
definir({
	nombre = "El Heraldo de la Regencia", descripcion = "el Heraldo de la Regencia, que pregona los decretos", experiencia = 13000, vida = 32000, velocidad = 80, jefe = true,
	outfit = { lookType = 1137, lookHead = 79, lookBody = 114, lookLegs = 95, lookFeet = 114, lookAddons = 3 }, raza = "undead", defensa = 34, armadura = 34,
	voces = { interval = 8000, chance = 12, { text = "¡Oíd, oíd: habla la Voz!", yell = true } },
	ataques = { melee(110, 300), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -110, maxDamage = -230, range = 6, shootEffect = CONST_ANI_SUDDENDEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})
definir({
	nombre = "La Jurada Mayor", descripcion = "la Jurada Mayor de la Regencia", experiencia = 15500, vida = 43000, velocidad = 75, jefe = true,
	outfit = { lookType = 433 }, raza = "undead", defensa = 36, armadura = 36,
	voces = { interval = 8000, chance = 12, { text = "Siete contra cinco.", yell = false } },
	ataques = { melee(130, 310), { name = "combat", interval = 2000, chance = 45, type = COMBAT_ICEDAMAGE, minDamage = -120, maxDamage = -250, range = 6, shootEffect = CONST_ANI_ICE, target = true } },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 40 }, { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})
definir({
	nombre = "El Regente de los Ecos", descripcion = "el Regente de los Ecos, Aurelio de Ardamar", experiencia = 29000, vida = 74000, velocidad = 85, jefe = true,
	outfit = { lookType = 1224 }, raza = "undead", defensa = 38, armadura = 38,
	voces = { interval = 9000, chance = 12, { text = "La Voz no se calla.", yell = false } },
	ataques = { melee(150, 340), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -120, maxDamage = -260, range = 6, shootEffect = CONST_ANI_SUDDENDEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})

-- Pregonero: grita y empuja 1 casilla a los jugadores pegados a él (los saca de su sitio en la Quietud), cada 6 s
local esperas = {}
local pregonero = CreatureEvent("PalacioPregonero")
function pregonero.onThink(creature)
	local id = creature:getId()
	if systemTime() < (esperas[id] or 0) then return true end
	esperas[id] = systemTime() + 6000
	local p = creature:getPosition()
	for _, pj in ipairs(Game.getSpectators(p, false, true, 1, 1, 1, 1)) do
		local q = pj:getPosition()
		local dx, dy = q.x - p.x, q.y - p.y
		if (dx ~= 0 or dy ~= 0) and Ardamar and Ardamar.empujar then
			Ardamar.empujar(pj, dx ~= 0 and (dx > 0 and 1 or -1) or 0, dy ~= 0 and (dy > 0 and 1 or -1) or 0, 1)
			pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("El pregonero te aparta de un empujón."))
		end
	end
	return true
end
pregonero:register()
