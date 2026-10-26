-- Enemigos de la Batería del Cielo (dungeon instanciada de la región 8, nivel 76-80; bateria.lua). Números del plano
-- (vault OT-MMO/mapas/region-8/plano.md §7, «×1,2 sobre el Archivo»): PROVISIONALES, a probar con un grupo real. La
-- experiencia de ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario.
-- Sprites de Tibia (solo el dibujo): la Veleta con la metal gargoyle 601, el Condensador con el energuardian 1063 y el
-- Mariscal Lorre con el traje Nightmare 268 en gris y negro, hasta que tengan arte propio. Remolino: spark of destruction
-- 879; Bobina: worker golem 304. Las habilidades de los comunes son las de monstruos/mesetas.lua (eventos por nombre).

local ORO = 3031

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = def.sinAmenaza and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	if def.atacable ~= false then eventos[#eventos + 1] = "MesetasCargado" end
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
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = { defense = def.defensa or 22, armor = def.armadura or 22 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max, tipo)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max, type = tipo }
end

definir({
	nombre = "Centinela de la Bateria", descripcion = "un centinela de la Batería", experiencia = 1300, vida = 2600, velocidad = 100,
	outfit = { lookType = 1071 }, raza = "undead", eventos = { "MesetasFormacion" }, armadura = 34, ataques = { melee(0, 280) },
	botin = { { id = ORO, chance = 90000, maxCount = 130 } },
})
definir({
	nombre = "Elemental de la Bateria", descripcion = "un elemental de la Batería", experiencia = 1250, vida = 2200, velocidad = 115,
	outfit = { lookType = 290 }, raza = "energy", eventos = { "MesetasPulso" },
	ataques = { melee(0, 200), { name = "combat", interval = 2000, chance = 50, type = COMBAT_ENERGYDAMAGE, minDamage = -110, maxDamage = -260, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 90 }, { type = COMBAT_EARTHDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 90000, maxCount = 125 } },
})
definir({
	nombre = "Grifo de la Bateria", descripcion = "un grifo de la Batería", experiencia = 1200, vida = 2100, velocidad = 125,
	outfit = { lookType = 1220 }, eventos = { "MesetasPicado" }, ataques = { melee(0, 250) },
	botin = { { id = ORO, chance = 90000, maxCount = 120 } },
})
definir({
	nombre = "Rinoceronte de la Bateria", descripcion = "un rinoceronte de la Batería", experiencia = 1250, vida = 2500, velocidad = 95,
	outfit = { lookType = 936 }, eventos = { "MesetasEmbestida" }, armadura = 34, ataques = { melee(0, 260) },
	botin = { { id = ORO, chance = 90000, maxCount = 120 } },
})
definir({
	nombre = "Buscador de la Bateria", descripcion = "un buscador del Cónclave en la Batería", experiencia = 1200, vida = 2200, velocidad = 110,
	outfit = { lookType = 432, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, eventos = { "MesetasSello" }, ataques = { melee(0, 240) },
	botin = { { id = ORO, chance = 90000, maxCount = 125 } },
})
definir({
	nombre = "Chispa de la Bateria", descripcion = "una chispa de la Batería", experiencia = 1100, vida = 1800, velocidad = 120,
	outfit = { lookType = 877 }, raza = "energy", eventos = { "MesetasChispazo" }, ataques = { melee(0, 200) },
	botin = { { id = ORO, chance = 85000, maxCount = 110 } },
})
definir({
	nombre = "Behemot de la Bateria", descripcion = "un behemot de la Batería", experiencia = 1500, vida = 3300, velocidad = 90,
	outfit = { lookType = 55 }, eventos = { "MesetasPisoton" }, armadura = 36, defensa = 32, ataques = { melee(0, 300) },
	botin = { { id = ORO, chance = 90000, maxCount = 135 } },
})
definir({
	nombre = "Arpia de la Bateria", descripcion = "una arpía de la Batería", experiencia = 1150, vida = 1900, velocidad = 130,
	outfit = { lookType = 1604 }, eventos = { "MesetasRafaga" }, ataques = { melee(0, 240) },
	botin = { { id = ORO, chance = 85000, maxCount = 115 } },
})
-- adds de los jefes
definir({
	nombre = "Remolino", descripcion = "un remolino de la Veleta", experiencia = 300, vida = 1000, velocidad = 160, sinAmenaza = true,
	outfit = { lookType = 879 }, raza = "energy", eventos = { "BateriaRemolino" }, ataques = { melee(0, 90) },
})
definir({
	nombre = "Bobina", descripcion = "una bobina que carga al Condensador", experiencia = 350, vida = 1500, velocidad = 0,
	outfit = { lookType = 304 }, ataques = {},
})
-- jefes
definir({
	nombre = "La Veleta", descripcion = "la Veleta, el autómata de la rosa de los vientos", experiencia = 11000, vida = 27000, velocidad = 70, jefe = true,
	outfit = { lookType = 601 }, defensa = 32, armadura = 34,
	voces = { interval = 8000, chance = 12, { text = "*chirria al girar*", yell = false } },
	ataques = { melee(100, 260), { name = "combat", interval = 2000, chance = 40, type = COMBAT_PHYSICALDAMAGE, minDamage = -90, maxDamage = -200, range = 6, shootEffect = CONST_ANI_WHIRLWINDSWORD, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
})
definir({
	nombre = "El Condensador", descripcion = "el Condensador, la bobina viva de la Batería", experiencia = 13000, vida = 36000, velocidad = 75, jefe = true,
	outfit = { lookType = 1063 }, raza = "energy", defensa = 34, armadura = 34,
	voces = { interval = 8000, chance = 12, { text = "Mas y menos.", yell = false } },
	ataques = { melee(120, 270), { name = "combat", interval = 2000, chance = 45, type = COMBAT_ENERGYDAMAGE, minDamage = -100, maxDamage = -220, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 60 }, { type = COMBAT_EARTHDAMAGE, percent = -15 } },
})
definir({
	nombre = "El Mariscal Lorre", descripcion = "el Mariscal Lorre, artillero de la Batería del Cielo", experiencia = 24000, vida = 62000, velocidad = 85, jefe = true,
	outfit = { lookType = 268, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 0, lookAddons = 3 }, raza = "undead", defensa = 36, armadura = 36,
	voces = { interval = 9000, chance = 12, { text = "Nadie vuelve a encender ese faro.", yell = false } },
	ataques = { melee(130, 290), { name = "combat", interval = 2000, chance = 40, type = COMBAT_ENERGYDAMAGE, minDamage = -100, maxDamage = -230, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})

-- Remolino: empuja 1 casilla a los jugadores pegados a él (los saca de detrás de los parapetos), cada 5 s
local esperas = {}
local remolino = CreatureEvent("BateriaRemolino")
function remolino.onThink(creature)
	local id = creature:getId()
	if systemTime() < (esperas[id] or 0) then return true end
	esperas[id] = systemTime() + 5000
	local p = creature:getPosition()
	for _, pj in ipairs(Game.getSpectators(p, false, true, 1, 1, 1, 1)) do
		local q = pj:getPosition()
		local dx, dy = q.x - p.x, q.y - p.y
		if (dx ~= 0 or dy ~= 0) and Mesetas and Mesetas.empujar then
			Mesetas.empujar(pj, dx ~= 0 and (dx > 0 and 1 or -1) or 0, dy ~= 0 and (dy > 0 and 1 or -1) or 0, 1)
			pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("Un remolino te arrastra."))
		end
	end
	return true
end
remolino:register()
