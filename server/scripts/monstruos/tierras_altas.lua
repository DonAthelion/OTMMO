-- Enemigos de las Tierras Altas (área 10-20 al norte de Vigilia). Plano: vault OT-MMO/mapas/tierras-altas.
-- Experiencia de ficha según vault OT-MMO/progresion-1-100.md: tramo 10-20 ≈ 70 de base de media (de 40 a 140); al
-- jugador le llega ×0,35 (server/scripts/experiencia.lua) porque las misiones dan el 65 %. Vida y daño al estilo de
-- Tibia para niveles 10-20 (Guardián ~435-585 de vida, Druida ~245-295). Solo sueltan oro, materiales y trofeos: el
-- equipo sale de los dungeons y del crafteo (balance del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (construir_tierras_altas.mts). Garra Blanca no tiene spawn: aparece cada
-- 30 min en su guarida (abajo), solo si la casilla existe (antes de publicar el mapa no hace nada).

local ORO, CARNE, CUERO, HUESO, MADERA, MINERAL, TELA = 3031, 3577, 5878, 3115, 5901, 5880, 5909
local PATA_LOBO, PATA_OSO, DIENTE_ORCO, HIERRO = 5897, 5896, 10196, 3110

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 4, armor = def.armadura or 3 }
	for _, c in ipairs(def.curas or {}) do -- curas propias (Chamán): register_monster_type.lua las lee de defenses
		defensas[#defensas + 1] = c
	end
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
		race = def.raza or "blood",
		corpse = def.cadaver,
		speed = def.velocidad,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 }, -- la amenaza decide el objetivo
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = true, hostile = true, convinceable = false,
			pushable = false, rewardBoss = false, illusionable = false,
			canPushItems = def.jefe or false, canPushCreatures = def.jefe or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {},
		attacks = def.ataques,
		defenses = defensas,
		elements = def.elementos or {},
		immunities = def.inmunidades or {},
		events = eventos,
	})
end

local function melee(max)
	return { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
end

-- Pinar Blanco (10-13) ---------------------------------------------------------------------------------------------------
definir({
	nombre = "Lobo Invernal", descripcion = "un lobo invernal", experiencia = 40, vida = 90, velocidad = 95,
	outfit = { lookType = 52 }, cadaver = 5997,
	voces = { interval = 5000, chance = 10, { text = "Auuuu...", yell = false } },
	ataques = { melee(30) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 20 }, { type = COMBAT_FIREDAMAGE, percent = -10 } },
	botin = { { id = CARNE, chance = 60000, maxCount = 2 }, { id = CUERO, chance = 35000 }, { id = PATA_LOBO, chance = 8000 } },
})

definir({
	nombre = "Oso Pardo", descripcion = "un oso pardo", experiencia = 60, vida = 160, velocidad = 80,
	outfit = { lookType = 16 }, cadaver = 5975,
	voces = { interval = 5000, chance = 10, { text = "GRRRRR!", yell = true } },
	ataques = { melee(45) },
	botin = { { id = CARNE, chance = 80000, maxCount = 4 }, { id = CUERO, chance = 45000, maxCount = 2 }, { id = PATA_OSO, chance = 8000 } },
})

-- Desfiladero de los Colmillos (12-17): de sur a norte, orcos, lanceros, guerreros, chamanes y berserkers ---------------
definir({
	nombre = "Orco", descripcion = "un orco", experiencia = 45, vida = 110, velocidad = 80,
	outfit = { lookType = 5 }, cadaver = 5966, armadura = 4,
	voces = { interval = 6000, chance = 12, { text = "\161Grak!", yell = false }, { text = "\161Fuera del desfiladero!", yell = false } },
	ataques = { melee(40) },
	botin = { { id = ORO, chance = 80000, maxCount = 15 }, { id = CARNE, chance = 20000 }, { id = DIENTE_ORCO, chance = 5000 } },
})

definir({
	nombre = "Orco Lancero", descripcion = "un orco lancero", experiencia = 55, vida = 130, velocidad = 90,
	outfit = { lookType = 50 }, cadaver = 5996, armadura = 4, distancia = 4,
	voces = { interval = 6000, chance = 10, { text = "\161Lanza va!", yell = false } },
	ataques = {
		melee(25),
		{ name = "combat", interval = 2000, chance = 45, type = COMBAT_PHYSICALDAMAGE, minDamage = 0, maxDamage = -45, range = 7, shootEffect = CONST_ANI_SPEAR, target = true },
	},
	botin = { { id = ORO, chance = 85000, maxCount = 18 }, { id = MADERA, chance = 25000 }, { id = DIENTE_ORCO, chance = 6000 } },
})

definir({
	nombre = "Orco Guerrero", descripcion = "un orco guerrero", experiencia = 75, vida = 180, velocidad = 92,
	outfit = { lookType = 7 }, cadaver = 5979, defensa = 6, armadura = 6,
	voces = { interval = 6000, chance = 12, { text = "\161Por el clan de los Colmillos!", yell = true } },
	ataques = { melee(65) },
	botin = { { id = ORO, chance = 90000, maxCount = 25 }, { id = MINERAL, chance = 20000 }, { id = HIERRO, chance = 12000 }, { id = DIENTE_ORCO, chance = 8000 } },
})

definir({
	nombre = "Chaman Orco", descripcion = "un chamán orco", experiencia = 95, vida = 140, velocidad = 75,
	outfit = { lookType = 6 }, cadaver = 5978, armadura = 3, distancia = 4,
	voces = { interval = 6000, chance = 12, { text = "Los esp\237ritus del hielo me escuchan.", yell = false } },
	ataques = {
		melee(20),
		{ name = "combat", interval = 2000, chance = 40, type = COMBAT_ENERGYDAMAGE, minDamage = -15, maxDamage = -50, range = 7, shootEffect = CONST_ANI_ENERGY, effect = CONST_ME_ENERGYHIT, target = true },
	},
	curas = { { name = "combat", interval = 2000, chance = 25, type = COMBAT_HEALING, minDamage = 25, maxDamage = 45, effect = CONST_ME_MAGIC_BLUE } },
	botin = { { id = ORO, chance = 85000, maxCount = 22 }, { id = TELA, chance = 30000, maxCount = 2 }, { id = HUESO, chance = 25000 } },
})

definir({
	nombre = "Orco Berserker", descripcion = "un orco berserker", experiencia = 110, vida = 240, velocidad = 120,
	outfit = { lookType = 8 }, cadaver = 5980, defensa = 5, armadura = 5,
	voces = { interval = 6000, chance = 15, { text = "\161KRAAAH!", yell = true } },
	ataques = { melee(90) },
	botin = { { id = ORO, chance = 90000, maxCount = 35 }, { id = CARNE, chance = 25000 }, { id = HIERRO, chance = 15000 }, { id = DIENTE_ORCO, chance = 10000 } },
})

-- Cumbres de Escarcha (14-17) --------------------------------------------------------------------------------------------
definir({
	nombre = "Troll de Escarcha", descripcion = "un troll de escarcha", experiencia = 65, vida = 150, velocidad = 80,
	outfit = { lookType = 53 }, cadaver = 5998, armadura = 4,
	voces = { interval = 6000, chance = 10, { text = "Hielo... rompe...", yell = false } },
	ataques = {
		melee(45),
		{ name = "combat", interval = 2000, chance = 20, type = COMBAT_ICEDAMAGE, minDamage = -10, maxDamage = -30, range = 7, shootEffect = CONST_ANI_SMALLICE, target = true },
	},
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 50 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 75000, maxCount = 18 }, { id = HUESO, chance = 25000 }, { id = CUERO, chance = 15000 } },
})

-- Mina de Hondahierro (pisos 8-10, 15-20) --------------------------------------------------------------------------------
definir({
	nombre = "Orco Minero", descripcion = "un orco minero", experiencia = 60, vida = 150, velocidad = 85,
	outfit = { lookType = 5, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0 }, cadaver = 5966, armadura = 5,
	voces = { interval = 6000, chance = 10, { text = "\161Esta veta es del clan!", yell = false } },
	ataques = { melee(50) },
	botin = { { id = ORO, chance = 85000, maxCount = 20 }, { id = MINERAL, chance = 40000, maxCount = 3 }, { id = HIERRO, chance = 10000 } },
})

definir({
	nombre = "Escarabajo de Roca", descripcion = "un escarabajo de roca", experiencia = 70, vida = 170, velocidad = 78,
	outfit = { lookType = 45 }, cadaver = 5990, raza = "venom", defensa = 8, armadura = 8,
	ataques = { { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -50, condition = { type = CONDITION_POISON, totalDamage = 40, interval = 4000 } } },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 50 }, { type = COMBAT_PHYSICALDAMAGE, percent = 10 } },
	botin = { { id = ORO, chance = 60000, maxCount = 12 }, { id = MINERAL, chance = 30000, maxCount = 2 } },
})

definir({
	nombre = "Golem de Piedra", descripcion = "un gólem de piedra", experiencia = 140, vida = 320, velocidad = 70,
	outfit = { lookType = 67 }, cadaver = 6005, raza = "undead", defensa = 12, armadura = 12,
	voces = { interval = 8000, chance = 10, { text = "*crujido de piedra*", yell = false } },
	ataques = { melee(85) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_ENERGYDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = MINERAL, chance = 70000, maxCount = 4 }, { id = HIERRO, chance = 20000, maxCount = 2 }, { id = ORO, chance = 50000, maxCount = 20 } },
})

-- Jefe raro de las Cumbres: Garra Blanca (aparece cada 30 min en su guarida) -----------------------------------------
definir({
	nombre = "Garra Blanca", descripcion = "Garra Blanca, el oso de las cumbres", experiencia = 1800, vida = 2400, velocidad = 90,
	outfit = { lookType = 42 }, cadaver = 5987, defensa = 10, armadura = 8, jefe = true,
	eventos = { "GarraBlancaMuerte" },
	voces = { interval = 6000, chance = 20, { text = "GRRROOOAAARR!", yell = true } },
	ataques = {
		melee(120),
		{ name = "combat", interval = 4000, chance = 25, type = COMBAT_ICEDAMAGE, minDamage = -40, maxDamage = -90, length = 4, spread = 2, effect = CONST_ME_ICEAREA },
	},
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 60 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = {
		{ id = ORO, chance = 100000, maxCount = 120 }, { id = CUERO, chance = 100000, maxCount = 5 }, { id = CARNE, chance = 100000, maxCount = 6 },
		{ id = PATA_OSO, chance = 100000 },
	},
})

-- Dungeon de Gorruk (encuentros en server/scripts/gorruk/gorruk.lua) -------------------------------------------------
definir({
	nombre = "Rompehielo", descripcion = "Rompehielo, el troll gigante", experiencia = 600, vida = 1600, velocidad = 85,
	outfit = { lookType = 257 }, cadaver = 7330, defensa = 10, armadura = 8, jefe = true,
	voces = { interval = 7000, chance = 15, { text = "\161Rompehielo aplasta!", yell = true } },
	ataques = { melee(80), { name = "combat", interval = 3000, chance = 25, type = COMBAT_ICEDAMAGE, minDamage = -20, maxDamage = -50, range = 7, shootEffect = CONST_ANI_SMALLICE, target = true } },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 50 } },
})

definir({
	nombre = "Gorruk Rompehielos", descripcion = "Gorruk Rompehielos, caudillo de los Colmillos", experiencia = 4000, vida = 5200, velocidad = 95,
	outfit = { lookType = 2 }, cadaver = 6008, defensa = 14, armadura = 12, jefe = true,
	eventos = { "GorrukDanio", "GorrukMuerte" },
	voces = { interval = 8000, chance = 15, { text = "\161Esta monta\241a es de los Colmillos!", yell = true }, { text = "\161Los aplastar\233 contra el hielo!", yell = true } },
	ataques = { melee(110) },
})

-- Garra Blanca: reaparición cada 30 min en la guarida --------------------------------------------------------------------
local GUARIDA = Position(1400, 1100, 7) -- construccion.json: tierras_altas.guarida_garra_blanca
local CADA = 30 * 60 -- s
local garra = { id = nil, proxima = 0 }

local muerte = CreatureEvent("GarraBlancaMuerte")
function muerte.onDeath(creature)
	garra.id, garra.proxima = nil, os.time() + CADA
	return true
end
muerte:register()

local reloj = GlobalEvent("GarraBlancaReloj")
function reloj.onThink(interval)
	if (garra.id and Creature(garra.id)) or os.time() < garra.proxima then
		return true
	end
	local tile = Tile(GUARIDA)
	if not tile or not tile:getGround() then
		return true -- mapa sin publicar
	end
	local m = Game.createMonster("Garra Blanca", GUARIDA, false, true)
	if m then
		garra.id = m:getId()
		GUARIDA:sendMagicEffect(CONST_ME_ICEATTACK)
		for _, p in ipairs(Game.getSpectators(GUARIDA, false, true, 30, 30, 30, 30)) do
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Un rugido sacude las Cumbres de Escarcha: Garra Blanca ha despertado.")
		end
	end
	return true
end
reloj:interval(60000)
reloj:register()
