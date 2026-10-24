-- Enemigos de la Costa de las Campanas (región 4, nivel 30-40, al oeste de las Marismas). Plano aprobado: vault
-- OT-MMO/mapas/costa-campanas/plano.md §5. Tramo 30-40: 27 500 de experiencia por hora, el 20 % de monstruos,
-- ≈ 85 muertes por hora → ≈ 185 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño extrapolados de Cenagal (200-540 de vida, 40-105 de daño): PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_costa.mts). Sin el mapa publicado no
-- hay spawns; Silvestre Tiznado y la Vieja Pinza se crean por reloj solo si su casilla existe, y los Ecos de la
-- Guarnición los pone costa/niebla.lua dentro de la niebla de las Rocas.
-- Arte: todo con sprites de Tibia (solo el dibujo); el Cuervo de los Riscos usa la paloma gris 531 mientras
-- no se importe el Crow del OTSP (plano §5), y el Capitán Neral, el pirata 151 (la alternativa barata del plano).

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 30-40 (plano §9): escama de serpiente, talismán de
-- guiverno (la «glándula»), caparazón de tortuga, colmillo de gusano y aleta de pez
local ORO, CARNE, HUESO, ESCAMA, PLUMA, PESCADO = 3031, 3577, 3115, 9666, 17462, 3578
local GLANDULA, CAPARAZON, COLMILLO, ALETA = 9644, 5899, 10275, 5895

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 12, armor = def.armadura or 12 }
	for _, c in ipairs(def.curas or {}) do
		defensas[#defensas + 1] = c
	end
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = not def.pasivo, hostile = not def.pasivo, convinceable = false, pushable = def.pasivo or false,
			rewardBoss = false, illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Costa = Costa or {}
Costa.definir = definir

local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end
local function veneno(total)
	return { type = CONDITION_POISON, totalDamage = total, interval = 4000 }
end
local function sangrado(total)
	return { type = CONDITION_BLEEDING, totalDamage = total, interval = 4000 }
end

-- Decorado vivo ---------------------------------------------------------------------------------------------------------
definir({
	nombre = "Gaviota", descripcion = "una gaviota", experiencia = 0, vida = 25, velocidad = 140, pasivo = true,
	outfit = { lookType = 223 }, cadaver = 0,
	voces = { interval = 7000, chance = 15, { text = "\161Kiaa!", yell = false } },
})

-- Salinas de la Cala (30-32) --------------------------------------------------------------------------------------------
definir({
	nombre = "Cangrejo Rojo", descripcion = "un cangrejo rojo", experiencia = 150, vida = 420, velocidad = 90,
	outfit = { lookType = 200 }, cadaver = 6075, defensa = 16, armadura = 16,
	ataques = { melee(80, { condition = sangrado(30) }) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 20 }, { type = COMBAT_ENERGYDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 75000, maxCount = 30 }, { id = ALETA, chance = 15000 } },
})
definir({
	nombre = "Tortuga Espinosa", descripcion = "una tortuga espinosa", experiencia = 160, vida = 520, velocidad = 60,
	outfit = { lookType = 198 }, cadaver = 6073, defensa = 20, armadura = 20,
	ataques = { melee(75) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 75000, maxCount = 32 }, { id = CAPARAZON, chance = 12000 } },
})

-- Cornisa de las Gaviotas (31-34, piso 6) -------------------------------------------------------------------------------
definir({
	nombre = "Cuervo de los Riscos", descripcion = "un cuervo de los riscos", experiencia = 130, vida = 300, velocidad = 120,
	outfit = { lookType = 531 }, cadaver = 17429,
	ataques = { melee(70, { condition = sangrado(25) }) },
	botin = { { id = ORO, chance = 70000, maxCount = 25 }, { id = PLUMA, chance = 30000, maxCount = 2 } },
})
definir({
	nombre = "Guiverno de los Riscos", descripcion = "un guiverno de los riscos", experiencia = 240, vida = 620, velocidad = 95,
	outfit = { lookType = 239 }, cadaver = 6301, raza = "venom",
	-- «Aliento»: cono de veneno de 3 casillas (el aviso de 1,8 s del plano queda para cuando haya marca de zona en el mundo)
	ataques = { melee(120), { name = "combat", interval = 4000, chance = 30, type = COMBAT_EARTHDAMAGE, minDamage = -60, maxDamage = -110, length = 3, spread = 2, effect = CONST_ME_POISONAREA, condition = veneno(60) } },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 80 }, { type = COMBAT_ICEDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 80000, maxCount = 45 }, { id = GLANDULA, chance = 20000 } },
})
definir({
	nombre = "Gargola de la Atalaya", descripcion = "una gárgola de la atalaya", experiencia = 200, vida = 560, velocidad = 80,
	outfit = { lookType = 95 }, cadaver = 6027, raza = "undead", armadura = 22, defensa = 18,
	ataques = { melee(95) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	inmunidades = { { type = "earth", combat = true, condition = true } },
	botin = { { id = ORO, chance = 80000, maxCount = 40 } },
})

-- Altos del Raque y Playa de los Naufragios (32-37) -------------------------------------------------------------------
definir({
	nombre = "Raquero", descripcion = "un raquero", experiencia = 170, vida = 480, velocidad = 90,
	outfit = { lookType = 93 }, cadaver = 18202,
	voces = { interval = 6000, chance = 10, { text = "Lo que trae el mar es nuestro.", yell = false } },
	ataques = { melee(100) },
	botin = { { id = ORO, chance = 85000, maxCount = 40 }, { id = PESCADO, chance = 10000 } },
})
definir({
	nombre = "Raquero de Garfio", descripcion = "un raquero de garfio", experiencia = 190, vida = 450, velocidad = 90,
	outfit = { lookType = 96 }, cadaver = 18198, eventos = { "CostaGarfio" },
	ataques = { melee(90) },
	botin = { { id = ORO, chance = 85000, maxCount = 42 } },
})
definir({
	nombre = "Farolero Raquero", descripcion = "un farolero raquero", experiencia = 210, vida = 430, velocidad = 85,
	outfit = { lookType = 97 }, cadaver = 18190, distancia = 4, eventos = { "CostaFarolero", "CostaFaroleroMuerte" },
	ataques = { melee(40), { name = "combat", interval = 2000, chance = 70, type = COMBAT_FIREDAMAGE, minDamage = -30, maxDamage = -70, range = 5, shootEffect = CONST_ANI_FIRE, target = true } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 85000, maxCount = 45 } },
})
definir({
	nombre = "Contramaestre Raquero", descripcion = "un contramaestre raquero", experiencia = 260, vida = 700, velocidad = 95,
	outfit = { lookType = 98 }, cadaver = 18194, eventos = { "CostaAbordaje" }, defensa = 16, armadura = 16,
	voces = { interval = 6000, chance = 12, { text = "\161Al abordaje!", yell = true } },
	ataques = { melee(130) },
	botin = { { id = ORO, chance = 100000, maxCount = 70 } },
})
definir({
	nombre = "Corredor del Hollin", descripcion = "un corredor del Hollín", experiencia = 200, vida = 460, velocidad = 110,
	outfit = { lookType = 152, lookHead = 114, lookBody = 114, lookLegs = 0, lookFeet = 114 }, cadaver = 18046,
	-- bolsa de hollín: nube de 3 × 3 alrededor (el «ciega 2 s» del plano se queda en daño y humo hasta que haya estado de ceguera)
	ataques = { melee(110, { condition = veneno(40) }), { name = "combat", interval = 5000, chance = 25, type = COMBAT_EARTHDAMAGE, minDamage = -40, maxDamage = -80, radius = 1, target = false, effect = CONST_ME_POFF } },
	botin = { { id = ORO, chance = 85000, maxCount = 45 } },
})

-- Rocas de la Campana y Gruta de los Náufragos (34-40) -------------------------------------------------------------------
definir({
	nombre = "Serpiente Marina Joven", descripcion = "una serpiente marina joven", experiencia = 260, vida = 760, velocidad = 90,
	outfit = { lookType = 317 }, cadaver = 8965,
	-- «Coletazo»: línea de 4 casillas
	ataques = { melee(140), { name = "combat", interval = 4500, chance = 30, type = COMBAT_PHYSICALDAMAGE, minDamage = -70, maxDamage = -130, length = 4, spread = 0, effect = CONST_ME_WATERSPLASH } },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 30 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 90000, maxCount = 55 }, { id = ESCAMA, chance = 20000 } },
})
definir({
	nombre = "Naufrago Descarnado", descripcion = "un náufrago descarnado", experiencia = 160, vida = 380, velocidad = 80,
	outfit = { lookType = 195 }, cadaver = 6070, raza = "undead",
	ataques = { melee(85) },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 }, { type = COMBAT_DEATHDAMAGE, percent = 50 } },
	botin = { { id = ORO, chance = 80000, maxCount = 32 }, { id = HUESO, chance = 20000 } },
})
definir({
	nombre = "Amortajado", descripcion = "un amortajado", experiencia = 230, vida = 640, velocidad = 60,
	outfit = { lookType = 65 }, cadaver = 6004, raza = "undead",
	-- «Sudario»: a quien está pegado lo frena 3 s (el silencio del plano, hasta que haya estado de silencio)
	ataques = { melee(110), { name = "speed", interval = 5000, chance = 30, speedChange = -400, duration = 3000, range = 1, target = true, effect = CONST_ME_SMALLCLOUDS } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 }, { type = COMBAT_FIREDAMAGE, percent = -10 }, { type = COMBAT_DEATHDAMAGE, percent = 50 } },
	botin = { { id = ORO, chance = 85000, maxCount = 48 } },
})
definir({
	nombre = "Eco de la Guarnicion", descripcion = "un eco de la guarnición", experiencia = 220, vida = 380, velocidad = 90,
	outfit = { lookType = 196 }, cadaver = 0, raza = "undead",
	voces = { interval = 7000, chance = 12, { text = "...tres... y uno...", yell = false } },
	ataques = { melee(90) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 70000, maxCount = 35 } },
})
definir({
	nombre = "Murcielago de Gruta", descripcion = "un murciélago de gruta", experiencia = 120, vida = 260, velocidad = 130, huye = 52,
	outfit = { lookType = 122 }, cadaver = 6053,
	ataques = { melee(60) },
	botin = { { id = ORO, chance = 60000, maxCount = 20 } },
})
definir({
	nombre = "Gusano de Pecio", descripcion = "un gusano de pecio", experiencia = 180, vida = 520, velocidad = 70,
	outfit = { lookType = 192 }, cadaver = 6069, raza = "venom",
	ataques = { melee(90, { condition = veneno(50) }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 60 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 75000, maxCount = 36 }, { id = COLMILLO, chance = 15000 } },
})

-- Jefes de mundo ----------------------------------------------------------------------------------------------------------
definir({
	nombre = "Silvestre Tiznado", descripcion = "Silvestre Tiznado, agente del Hollín", experiencia = 1400, vida = 2600, velocidad = 100,
	outfit = { lookType = 152, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0, lookAddons = 3 }, cadaver = 18046, jefe = true,
	eventos = { "SilvestrePensar", "SilvestreMuerte" },
	voces = { interval = 8000, chance = 15, { text = "Esto no lo compras con tu oro.", yell = false } },
	ataques = { melee(140) }, defensa = 18, armadura = 18,
	botin = { { id = ORO, chance = 100000, maxCount = 160 } },
})
definir({
	nombre = "Vieja Pinza", descripcion = "la Vieja Pinza", experiencia = 3400, vida = 5200, velocidad = 80,
	outfit = { lookType = 383 }, cadaver = 0, jefe = true, defensa = 25, armadura = 25,
	eventos = { "PinzaPensar", "PinzaDanio", "PinzaMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*chasquea las pinzas*", yell = false } },
	ataques = { melee(170) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 30 }, { type = COMBAT_ENERGYDAMAGE, percent = -10 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 260 }, { id = CAPARAZON, chance = 100000, maxCount = 2 } },
})

-- ── Habilidades ──────────────────────────────────────────────────────────────────────────────────────────────────────
local function jugadoresCerca(pos, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(pos, false, true, r, r, r, r)) do
		l[#l + 1] = c
	end
	return l
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature()
end

-- Garfio (Raquero de Garfio, también Brea y Neral en el Bastión): cada 10 s, al objetivo que esté a 3-6 casillas lo
-- arrastra 2 casillas hacia el raquero, con 1,5 s de aviso DEFIÉNDETE. Enseña lo que harán los jefes del Bastión.
local garfios = {}
function Costa.garfio(m, victima, encuentro, casillas)
	local vid, mid = victima:getId(), m:getId()
	Avisos.anunciar({ encuentro = encuentro or ("garfio:" .. mid), tipo = "DEFIENDETE", habilidad = "Garfio", ms = 1500, jugadores = { victima } })
	m:say("*lanza el garfio*", TALKTYPE_MONSTER_SAY)
	addEvent(function()
		local mm, v = Creature(mid), Player(vid)
		if not mm or not v then return end
		local a, b = v:getPosition(), mm:getPosition()
		for _ = 1, casillas or 2 do
			local dx, dy = b.x - a.x, b.y - a.y
			local n = Position(a.x + (dx ~= 0 and (dx > 0 and 1 or -1) or 0), a.y + (dy ~= 0 and (dy > 0 and 1 or -1) or 0), a.z)
			if n == b or not pisable(n) then break end
			a = n
		end
		if a ~= v:getPosition() then
			v:teleportTo(a, true)
			a:sendMagicEffect(CONST_ME_BLOCKHIT)
		end
	end, 1500)
end
local garfio = CreatureEvent("CostaGarfio")
function garfio.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or systemTime() < (garfios[creature:getId()] or 0) then
		return true
	end
	local d = creature:getPosition():getDistance(t:getPosition())
	if d >= 3 and d <= 6 then
		garfios[creature:getId()] = systemTime() + 10000
		Costa.garfio(creature, t)
	end
	return true
end
garfio:register()

-- Farolero: «Luz falsa» cada 20 s enciende un farol en el suelo a su lado (20 s). Mientras arde, cura un 4 % cada 2 s a
-- los raqueros a 3 casillas. Se apaga USÁNDOLO (1 s, Action con actionid 45324) o al morir el farolero.
Costa.AID_FAROL_FALSO = 45324
local FAROL = 2915
local faroles = {} -- [idFarolero] = { pos, fin, prox }
local function apagarFarol(id)
	local f = faroles[id]
	if not f or not f.pos then return end
	local t = Tile(f.pos)
	local it = t and t:getItemById(FAROL)
	if it then it:remove() end
	f.pos:sendMagicEffect(CONST_ME_POFF)
	f.pos = nil
end
Costa.apagarFarol = apagarFarol
local farolero = CreatureEvent("CostaFarolero")
function farolero.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local f = faroles[id] or { prox = t + 6000 }
	faroles[id] = f
	if f.pos then
		if t >= f.fin then
			apagarFarol(id)
		elseif t >= (f.cura or 0) then
			f.cura = t + 2000
			for _, c in ipairs(Game.getSpectators(f.pos, false, false, 3, 3, 3, 3)) do
				if c:isMonster() and c:getName():find("Raquero") then
					c:addHealth(math.floor(c:getMaxHealth() * 0.04))
				end
			end
			f.pos:sendMagicEffect(CONST_ME_FIREATTACK)
		end
		return true
	end
	if not creature:getTarget() or t < f.prox then
		return true
	end
	f.prox = t + 20000
	local p = creature:getPosition()
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local q = Position(p.x + d[1], p.y + d[2], p.z)
		if pisable(q) then
			local it = Game.createItem(FAROL, 1, q)
			if it then
				it:setActionId(Costa.AID_FAROL_FALSO)
				f.pos, f.fin = q, t + 20000
				creature:say("*enciende un farol*", TALKTYPE_MONSTER_SAY)
				q:sendMagicEffect(CONST_ME_FIREAREA)
				Avisos.anunciar({ encuentro = "farol:" .. id, tipo = "INTERRUMPE", habilidad = "Luz falsa: apaga el farol (úsalo)", ms = 3000, jugadores = jugadoresCerca(q, 7) })
			end
			break
		end
	end
	return true
end
farolero:register()
local farolMuerte = CreatureEvent("CostaFaroleroMuerte")
function farolMuerte.onDeath(creature)
	apagarFarol(creature:getId())
	faroles[creature:getId()] = nil
	return true
end
farolMuerte:register()
local apagar = Action()
function apagar.onUse(player, item)
	local pos = item:getPosition()
	if player:getPosition():getDistance(pos) > 1 then
		player:sendCancelMessage("Acercate al farol.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Apagando el farol", 1000, function(p)
		for id, f in pairs(faroles) do
			if f.pos and f.pos == pos then apagarFarol(id) end
		end
	end)
	return true
end
apagar:aid(Costa.AID_FAROL_FALSO)
apagar:register()

-- Contramaestre: «¡Al abordaje!» cada 15 s: +20 % de velocidad a los raqueros a 4 casillas durante 6 s
local abordajes = {}
local abordaje = CreatureEvent("CostaAbordaje")
function abordaje.onThink(creature)
	if not creature:getTarget() or systemTime() < (abordajes[creature:getId()] or 0) then
		return true
	end
	abordajes[creature:getId()] = systemTime() + 15000
	creature:say("\161Al abordaje!", TALKTYPE_MONSTER_YELL)
	for _, c in ipairs(Game.getSpectators(creature:getPosition(), false, false, 4, 4, 4, 4)) do
		if c:isMonster() and c:getName():find("Raquero") then
			local h = Condition(CONDITION_HASTE)
			h:setParameter(CONDITION_PARAM_TICKS, 6000)
			h:setParameter(CONDITION_PARAM_SPEED, math.floor(c:getBaseSpeed() * 0.2))
			c:addCondition(h)
			c:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		end
	end
	return true
end
abordaje:register()

-- ── Jefes por reloj (como Garra Blanca): solo si la casilla existe (mapa publicado) ───────────────────────────────────
local function sitio(clave)
	local p = CostaPlano and CostaPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	silvestre = { nombre = "Silvestre Tiznado", cada = 10 * 60, id = nil, proxima = 0 },
	vieja_pinza = { nombre = "Vieja Pinza", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "Entre los cascos del Cementerio de Barcos algo enorme chasquea las pinzas: la Vieja Pinza ha salido del agua." },
}
local function morir(clave)
	return function()
		local r = relojes[clave]
		r.id, r.proxima = nil, os.time() + r.cada
		return true
	end
end

-- Silvestre Tiznado: «Hollín» cada 12 s (nube 3 × 3 en su objetivo, 1,5 s de aviso MUÉVETE) y al 50 % llama a 2 Corredores
local silv = {}
local sp = CreatureEvent("SilvestrePensar")
function sp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = silv[id] or { hollin = t + 6000 }
	silv[id] = s
	if not s.llamo and creature:getHealth() <= creature:getMaxHealth() / 2 then
		s.llamo = true
		creature:say("\161A mí, corredores!", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for i = 1, 2 do
			Game.createMonster("Corredor del Hollin", Position(p.x + (i == 1 and -1 or 1), p.y, p.z), false, true)
		end
	end
	local v = creature:getTarget()
	if not v or not v:isPlayer() or t < s.hollin then
		return true
	end
	s.hollin = t + 12000
	local c, cas = v:getPosition(), {}
	for dy = -1, 1 do
		for dx = -1, 1 do
			local q = Position(c.x + dx, c.y + dy, c.z)
			local tl = Tile(q)
			if tl and tl:getGround() then cas[#cas + 1] = q end
		end
	end
	local cerca = jugadoresCerca(c, 7)
	Avisos.anunciar({ encuentro = "silvestre", tipo = "MUEVETE", habilidad = "Hollín", ms = 1500, jugadores = cerca })
	Avisos.zona({ encuentro = "silvestre", tipo = "PELIGRO", ms = 1500, jugadores = cerca, casillas = cas })
	addEvent(function()
		local m = Creature(id)
		for _, q in ipairs(cas) do
			q:sendMagicEffect(CONST_ME_POFF)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				doTargetCombatHealth(m or pj, pj, COMBAT_EARTHDAMAGE, -120, -200, CONST_ME_POFF)
			end
		end
	end, 1500)
	return true
end
sp:register()
local sm = CreatureEvent("SilvestreMuerte")
function sm.onDeath(creature)
	silv[creature:getId()] = nil
	return morir("silvestre")()
end
sm:register()

-- Vieja Pinza: «Embestida» (barra de quiebre, F4) cada 25 s: canaliza 8 s con Aguante 4 (2 si hay dos jugadores o
-- menos). Cada control que la corte (Golpe Aturdidor y lo que llame a Combate.interrumpir) resta 1. A 0: volcada 6 s
-- (no se mueve ni ataca) y recibe +50 % de daño. Si la barra acaba: 50 % de la vida a todos a 6 casillas.
-- Aviso nuevo CONTROLA (mientras el cliente publicado no lo tenga, INTERRUMPE).
local EMB = { cada = 25000, ms = 8000, volcada = 6000, pct = 50 }
local pinza = {} -- [id] = { prox, fin, aguante, aviso, volcada }
local function tipoAviso(nuevo, viejo) return Avisos.TIPOS[nuevo] and nuevo or viejo end
local function armarAguante(m, s)
	Combate.registrarInterrumpible(m, function()
		if not s.fin then return false end
		s.aguante = s.aguante - 1
		m:getPosition():sendMagicEffect(CONST_ME_STUN)
		if s.aguante <= 0 then
			s.fin = nil
			Avisos.cancelar(s.aviso)
			s.volcada = systemTime() + EMB.volcada
			local r = Condition(CONDITION_ROOTED)
			r:setParameter(CONDITION_PARAM_TICKS, EMB.volcada)
			m:addCondition(r)
			m:say("*queda volcada panza arriba*", TALKTYPE_MONSTER_SAY)
			for _, p in ipairs(jugadoresCerca(m:getPosition(), 8)) do
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "\161La Vieja Pinza esta volcada! Ahora recibe mas dano.")
			end
		else
			for _, p in ipairs(jugadoresCerca(m:getPosition(), 8)) do
				p:sendTextMessage(MESSAGE_STATUS, ("Aguante de la Vieja Pinza: %d"):format(s.aguante))
			end
			armarAguante(m, s)
		end
		return true
	end)
end
local pp = CreatureEvent("PinzaPensar")
function pp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = pinza[id] or { prox = t + 10000 }
	pinza[id] = s
	if (s.volcada or 0) > t then
		return true
	end
	if s.fin then
		if t >= s.fin then
			s.fin = nil
			Combate.quitarInterrumpible(creature)
			creature:say("\161EMBESTIDA!", TALKTYPE_MONSTER_YELL)
			for _, p in ipairs(jugadoresCerca(creature:getPosition(), 6)) do
				local d = math.floor(p:getMaxHealth() * EMB.pct / 100)
				doTargetCombatHealth(creature, p, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_GROUNDSHAKER)
			end
		end
		return true
	end
	if not creature:getTarget() or t < s.prox then
		return true
	end
	s.prox = t + EMB.cada
	local cerca = jugadoresCerca(creature:getPosition(), 8)
	s.fin, s.aguante = t + EMB.ms, #cerca <= 2 and 2 or 4
	creature:say("*se encoge y clava las patas en la arena*", TALKTYPE_MONSTER_SAY)
	s.aviso = Avisos.anunciar({ encuentro = "pinza", tipo = tipoAviso("CONTROLA", "INTERRUMPE"), habilidad = ("Embestida: córtala %d veces"):format(s.aguante), ms = EMB.ms, jugadores = cerca })
	armarAguante(creature, s)
	return true
end
pp:register()
local pd = CreatureEvent("PinzaDanio")
function pd.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local s = pinza[creature:getId()]
	if s and (s.volcada or 0) > systemTime() and primaryType ~= COMBAT_HEALING then
		return math.floor(primaryDamage * 1.5), primaryType, math.floor(secondaryDamage * 1.5), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
pd:register()
local pm = CreatureEvent("PinzaMuerte")
function pm.onDeath(creature)
	pinza[creature:getId()] = nil
	return morir("vieja_pinza")()
end
pm:register()

local reloj = GlobalEvent("CostaJefesReloj")
function reloj.onThink(interval)
	for clave, r in pairs(relojes) do
		local pos = sitio(clave)
		local tile = pos and Tile(pos)
		if tile and tile:getGround() and not (r.id and Creature(r.id)) and os.time() >= r.proxima then
			local m = Game.createMonster(r.nombre, pos, false, true)
			if m then
				r.id = m:getId()
				pos:sendMagicEffect(CONST_ME_WATERSPLASH)
				if r.aviso then
					for _, p in ipairs(Game.getSpectators(pos, false, true, 40, 40, 40, 40)) do
						p:sendTextMessage(MESSAGE_EVENT_ADVANCE, r.aviso)
					end
				end
			end
		end
	end
	return true
end
reloj:interval(60000)
reloj:register()
