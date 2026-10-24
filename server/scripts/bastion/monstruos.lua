-- Enemigos del Bastión del Campanario Hundido (dungeon instanciada de la región 4, nivel 36-40; bastion.lua). Números
-- del plano (vault OT-MMO/mapas/costa-campanas/plano.md §6): PROVISIONALES, a probar con un grupo real. La experiencia
-- de ficha pasa por el ×0,35 de experiencia.lua; el grueso del tramo de dungeons lo pone el bono diario (bastion.lua).
-- Sprites de Tibia (solo el dibujo): Brea con el atuendo de pirata 155, el Archivero con el espectro 235 y el Capitán
-- Neral con el pirata 151 en los colores de la Liga (la alternativa barata del plano, hasta que haya arte propio).
-- Las habilidades de los raqueros (Garfio, Luz falsa, ¡Al abordaje!) son las de monstruos/costa.lua.

local ORO = 3031

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local eventos = { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false, staticAttackChance = 90,
			targetDistance = def.distancia or 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 }, voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques, defenses = { defense = def.defensa or 16, armor = def.armadura or 16 },
		elements = def.elementos or {}, immunities = def.inmunidades or { { type = "paralyze", condition = def.jefe or false } }, events = eventos,
	})
end
local function melee(min, max)
	return { name = "melee", interval = 2000, chance = 100, minDamage = -(min or 0), maxDamage = -max }
end
local NO_MUERTO = { { type = COMBAT_HOLYDAMAGE, percent = -20 }, { type = COMBAT_DEATHDAMAGE, percent = 50 } }

definir({
	nombre = "Raquero del Bastion", descripcion = "un raquero del Bastión", experiencia = 600, vida = 900, velocidad = 90,
	outfit = { lookType = 93 }, cadaver = 18202, ataques = { melee(0, 140) }, botin = { { id = ORO, chance = 85000, maxCount = 55 } },
})
definir({
	nombre = "Raquero de Garfio del Bastion", descripcion = "un raquero de garfio del Bastión", experiencia = 620, vida = 850, velocidad = 90,
	outfit = { lookType = 96 }, cadaver = 18198, eventos = { "CostaGarfio" }, ataques = { melee(0, 120) },
	botin = { { id = ORO, chance = 85000, maxCount = 55 } },
})
definir({
	nombre = "Farolero del Bastion", descripcion = "un farolero del Bastión", experiencia = 650, vida = 800, velocidad = 85, distancia = 4,
	outfit = { lookType = 97 }, cadaver = 18190, eventos = { "CostaFarolero", "CostaFaroleroMuerte" },
	ataques = { melee(0, 50), { name = "combat", interval = 2000, chance = 70, type = COMBAT_FIREDAMAGE, minDamage = -40, maxDamage = -100, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 55 } },
})
definir({
	nombre = "Eco de la Guarnicion del Bastion", descripcion = "un eco de la guarnición", experiencia = 600, vida = 700, velocidad = 90,
	outfit = { lookType = 196 }, cadaver = 0, raza = "undead", eventos = { "BastionEco" },
	voces = { interval = 7000, chance = 12, { text = "...tres... y uno...", yell = false } },
	ataques = { melee(0, 120) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
})
definir({
	nombre = "Amortajado del Bastion", descripcion = "un amortajado del Bastión", experiencia = 700, vida = 1100, velocidad = 60,
	outfit = { lookType = 65 }, cadaver = 6004, raza = "undead",
	ataques = { melee(0, 140), { name = "speed", interval = 5000, chance = 35, speedChange = -450, duration = 3000, range = 1, target = true, effect = CONST_ME_SMALLCLOUDS } },
	elementos = NO_MUERTO, botin = { { id = ORO, chance = 85000, maxCount = 60 } },
})
definir({
	nombre = "Gargola del Bastion", descripcion = "una gárgola caída del Bastión", experiencia = 680, vida = 1000, velocidad = 80,
	outfit = { lookType = 95 }, cadaver = 6027, raza = "undead", armadura = 25, defensa = 20,
	ataques = { melee(0, 130) }, inmunidades = { { type = "earth", combat = true, condition = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 60 } },
})
definir({
	nombre = "Contramaestre del Bastion", descripcion = "el contramaestre del Bastión", experiencia = 850, vida = 1300, velocidad = 95,
	outfit = { lookType = 98 }, cadaver = 18194, eventos = { "CostaAbordaje" },
	ataques = { melee(0, 160) }, botin = { { id = ORO, chance = 100000, maxCount = 80 } },
})
-- adds de los jefes
definir({
	nombre = "Raquero de Abordaje", descripcion = "un raquero de abordaje", experiencia = 400, vida = 650, velocidad = 100,
	outfit = { lookType = 93 }, cadaver = 0, ataques = { melee(0, 110) },
})
definir({
	nombre = "Raquero de Garfio de Abordaje", descripcion = "un raquero de garfio", experiencia = 400, vida = 700, velocidad = 100,
	outfit = { lookType = 96 }, cadaver = 0, eventos = { "CostaGarfio" }, ataques = { melee(0, 100) },
})
definir({
	nombre = "Eco del Archivo", descripcion = "un eco de la guarnición", experiencia = 400, vida = 600, velocidad = 90,
	outfit = { lookType = 196 }, cadaver = 0, raza = "undead", eventos = { "BastionEco" }, ataques = { melee(0, 100) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
})
-- jefes
definir({
	nombre = "Brea", descripcion = "Brea, la contramaestre de Neral", experiencia = 3000, vida = 6000, velocidad = 90,
	outfit = { lookType = 155, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 0, lookAddons = 1 }, cadaver = 18190, jefe = true,
	voces = { interval = 9000, chance = 10, { text = "\161Rueden los barriles!", yell = true } },
	ataques = { melee(60, 150) },
})
definir({
	nombre = "El Archivero", descripcion = "el Archivero del Bastión", experiencia = 4000, vida = 8000, velocidad = 80,
	outfit = { lookType = 235 }, cadaver = 0, jefe = true, raza = "undead", defensa = 18, armadura = 18,
	voces = { interval = 9000, chance = 10, { text = "Rumbo... anotado.", yell = false } },
	ataques = { melee(50, 140) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_HOLYDAMAGE, percent = -15 } },
})
definir({
	nombre = "Capitan Neral", descripcion = "el Capitán Neral, de la Liga del Puerto", experiencia = 8000, vida = 18000, velocidad = 90,
	outfit = { lookType = 151, lookHead = 0, lookBody = 86, lookLegs = 87, lookFeet = 115, lookAddons = 3 }, cadaver = 18190, jefe = true,
	defensa = 22, armadura = 20,
	voces = { interval = 9000, chance = 10, { text = "La Liga no paga. Yo cobro.", yell = false } },
	ataques = { melee(80, 180) },
})

-- Eco (D3b): cada golpe que da se repite 3 s después en la misma casilla (como la Madre Sorda). Si el objetivo sigue ahí,
-- vuelve a recibirlo. Lo de la Sala de las Cartas lo marca bastion.lua; esto es el golpe de los ecos de los packs.
local ecos = {}
local eco = CreatureEvent("BastionEco")
function eco.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or systemTime() < (ecos[creature:getId()] or 0) then
		return true
	end
	if creature:getPosition():getDistance(t:getPosition()) > 1 then
		return true
	end
	ecos[creature:getId()] = systemTime() + 6000
	local p, id = t:getPosition(), creature:getId()
	Avisos.zona({ encuentro = "eco:" .. id, tipo = Avisos.ZONAS.ECO and "ECO" or "SEPARENSE", ms = 3000, jugadores = { t }, casillas = { p } })
	addEvent(function()
		local m = Creature(id)
		local tl = Tile(p)
		local v = tl and tl:getTopCreature()
		p:sendMagicEffect(CONST_ME_MORTAREA)
		if v and v:isPlayer() then
			doTargetCombatHealth(m or v, v, COMBAT_DEATHDAMAGE, -60, -110, CONST_ME_MORTAREA)
		end
	end, 3000)
	return true
end
eco:register()
