-- Enemigos de las Marismas de Cenagal (región 3, nivel 20-30, al sur de Vigilia). Plano aprobado: vault
-- OT-MMO/mapas/marismas-cenagal/plano.md §5. Tramo 20-30: 22 500 de experiencia por hora, el 20 % de monstruos,
-- ≈ 90 muertes por hora → ≈ 145 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño extrapolados del 10-20 (Guardián de nivel 25-30 ≈ 660-735 de vida): PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_cenagal.mts). Sin el mapa publicado no
-- hay spawns, así que estos tipos no salen en ningún sitio; Tragajuncos y Cosme se crean por reloj solo si su casilla
-- existe (antes de publicar el mapa no hacen nada).
-- Arte: 2014 Eco de Ceniza (OTSP Wraith, DawTorr, recoloreado), 2015 Sanguijuela Gigante (OTSP Taenia, Landera),
-- 2017 Escarabajo del Fango (OTSP Coleoptera, Madarada): arte/criaturas/ y CREDITOS.md. El resto, sprites de Tibia
-- (solo el dibujo: vida, daño y experiencia son los de esta tabla). La Escolopendra usa el centipede de Tibia (124)
-- porque su importación quedó pendiente.

local ORO, CARNE, CUERO, HUESO, TELA = 3031, 3577, 5878, 3115, 5909
local PIEL_CAIMAN, ANGUILA, SANGUIJUELA, RED, CERA, PLUMA = 5876, 3578, 17858, 31489, 9106, 17462

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 8, armor = def.armadura or 8 }
	for _, c in ipairs(def.curas or {}) do
		defensas[#defensas + 1] = c
	end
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
			targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 },
		voices = def.voces or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Cenagal = Cenagal or {}
Cenagal.definir = definir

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

-- Juncales del Norte (20-23) ----------------------------------------------------------------------------------------------
definir({
	nombre = "Sapo de Cieno", descripcion = "un sapo de cieno", experiencia = 90, vida = 230, velocidad = 90,
	outfit = { lookType = 222 }, cadaver = 6077, raza = "venom",
	voces = { interval = 6000, chance = 10, { text = "Croac.", yell = false } },
	ataques = { melee(55, { condition = veneno(30) }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 } },
	botin = { { id = ORO, chance = 70000, maxCount = 20 }, { id = CARNE, chance = 20000 } },
})
definir({
	nombre = "Garza Zancuda", descripcion = "una garza zancuda", experiencia = 100, vida = 210, velocidad = 110,
	outfit = { lookType = 530 }, cadaver = 17428,
	ataques = { melee(60) },
	botin = { { id = ORO, chance = 70000, maxCount = 22 }, { id = PLUMA, chance = 30000, maxCount = 2 } },
})
definir({
	nombre = "Sanguijuela Gigante", descripcion = "una sanguijuela gigante", experiencia = 110, vida = 260, velocidad = 80,
	outfit = { lookType = 2015 }, cadaver = 2127, raza = "venom",
	-- se cura la mitad de lo que pega: drenaje de vida (el motor devuelve lo drenado al atacante)
	ataques = { melee(25), { name = "combat", interval = 2000, chance = 60, type = COMBAT_LIFEDRAIN, minDamage = -10, maxDamage = -25, range = 1, target = true, effect = CONST_ME_DRAWBLOOD } },
	botin = { { id = ORO, chance = 60000, maxCount = 18 }, { id = SANGUIJUELA, chance = 25000 } },
})
definir({
	nombre = "Caiman de Ria", descripcion = "un caimán de ría", experiencia = 140, vida = 380, velocidad = 85,
	outfit = { lookType = 119 }, cadaver = 6046, defensa = 10, armadura = 10,
	ataques = { melee(85) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 75000, maxCount = 28 }, { id = PIEL_CAIMAN, chance = 22000 }, { id = CARNE, chance = 30000, maxCount = 2 } },
})

-- Turberas de Cenagal (22-26) ---------------------------------------------------------------------------------------------
definir({
	nombre = "Troll del Fango", descripcion = "un troll del fango", experiencia = 125, vida = 330, velocidad = 85,
	outfit = { lookType = 76 }, cadaver = 6018,
	voces = { interval = 6000, chance = 10, { text = "Barro... bueno...", yell = false } },
	ataques = { melee(70) },
	curas = { { name = "combat", interval = 3000, chance = 30, type = COMBAT_HEALING, minDamage = 15, maxDamage = 30, effect = CONST_ME_MAGIC_GREEN } },
	botin = { { id = ORO, chance = 80000, maxCount = 26 }, { id = HUESO, chance = 20000 }, { id = TELA, chance = 15000 } },
})
definir({
	nombre = "Ortiga Escupidora", descripcion = "una ortiga escupidora", experiencia = 95, vida = 240, velocidad = 0,
	outfit = { lookType = 221 }, cadaver = 6062, raza = "venom", distancia = 4,
	ataques = { { name = "combat", interval = 2000, chance = 80, type = COMBAT_EARTHDAMAGE, minDamage = -30, maxDamage = -60, range = 4, shootEffect = CONST_ANI_POISON, target = true, condition = veneno(40) } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = -20 }, { type = COMBAT_EARTHDAMAGE, percent = 80 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 50000, maxCount = 15 } },
})
definir({
	nombre = "Boca de Cieno", descripcion = "una boca de cieno", experiencia = 140, vida = 320, velocidad = 60,
	outfit = { lookType = 120 }, cadaver = 6047, raza = "venom",
	ataques = { melee(65), { name = "combat", interval = 2500, chance = 35, type = COMBAT_EARTHDAMAGE, minDamage = -25, maxDamage = -55, range = 3, shootEffect = CONST_ANI_POISON, target = true, condition = veneno(50) } },
	elementos = { { type = COMBAT_FIREDAMAGE, percent = -20 }, { type = COMBAT_EARTHDAMAGE, percent = 60 } },
	botin = { { id = ORO, chance = 70000, maxCount = 25 } },
})
definir({
	nombre = "Durmiente de la Turba", descripcion = "un durmiente de la turba", experiencia = 180, vida = 440, velocidad = 70,
	outfit = { lookType = 100 }, cadaver = 0, raza = "undead", eventos = { "DurmienteCeniza" },
	voces = { interval = 7000, chance = 12, { text = "...completas...", yell = false } },
	ataques = { melee(95) },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 }, { type = COMBAT_DEATHDAMAGE, percent = 50 } },
	botin = { { id = ORO, chance = 80000, maxCount = 32 }, { id = HUESO, chance = 30000 } },
})

-- Lodazal de los Ojos y cueva (24-28) -------------------------------------------------------------------------------------
definir({
	nombre = "Escolopendra del Fango", descripcion = "una escolopendra del fango", experiencia = 150, vida = 360, velocidad = 95,
	outfit = { lookType = 124 }, cadaver = 6050, raza = "venom",
	ataques = { melee(80, { condition = veneno(60) }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 50 } },
	botin = { { id = ORO, chance = 75000, maxCount = 30 } },
})
definir({
	nombre = "Limo de Turba", descripcion = "un limo de turba", experiencia = 160, vida = 320, velocidad = 70,
	outfit = { lookType = 19 }, cadaver = 2127, raza = "venom", eventos = { "LimoDividir" },
	ataques = { melee(60, { condition = veneno(30) }) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_EARTHDAMAGE, percent = 70 } },
	botin = { { id = ORO, chance = 60000, maxCount = 22 } },
})
definir({
	nombre = "Limo Menor", descripcion = "un limo menor", experiencia = 40, vida = 80, velocidad = 80,
	outfit = { lookType = 19 }, cadaver = 2127, raza = "venom",
	ataques = { melee(25) }, elementos = { { type = COMBAT_EARTHDAMAGE, percent = 70 } },
})
definir({
	nombre = "Escarabajo del Fango", descripcion = "un escarabajo del fango", experiencia = 170, vida = 470, velocidad = 80,
	outfit = { lookType = 2017 }, cadaver = 6050, raza = "venom", defensa = 14, armadura = 14,
	ataques = { melee(85) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 75000, maxCount = 35 } },
})

-- Canales de los Anguileros (24-27): la banda (ladrones corrientes, no tienen nada que ver con la ceniza) ---------------
local LOOK_BANDA = { lookType = 129, lookHead = 79, lookBody = 101, lookLegs = 102, lookFeet = 115, lookAddons = 1 }
definir({
	nombre = "Anguilero", descripcion = "un anguilero", experiencia = 140, vida = 340, velocidad = 90,
	outfit = LOOK_BANDA, cadaver = 18050,
	voces = { interval = 6000, chance = 12, { text = "\161Estas anguilas son nuestras!", yell = false }, { text = "Fuera de los canales.", yell = false } },
	ataques = { melee(75) },
	botin = { { id = ORO, chance = 85000, maxCount = 35 }, { id = ANGUILA, chance = 30000, maxCount = 2 }, { id = RED, chance = 8000 } },
})
definir({
	nombre = "Arponero Anguilero", descripcion = "un arponero anguilero", experiencia = 150, vida = 290, velocidad = 90,
	outfit = { lookType = 129, lookHead = 79, lookBody = 116, lookLegs = 102, lookFeet = 115, lookAddons = 2 }, cadaver = 18050, distancia = 4,
	ataques = { melee(30), { name = "combat", interval = 2000, chance = 50, type = COMBAT_PHYSICALDAMAGE, minDamage = -20, maxDamage = -55, range = 4, shootEffect = CONST_ANI_SPEAR, target = true },
		-- el arpón ralentiza 2 s
		{ name = "speed", interval = 4000, chance = 35, speedChange = -350, range = 4, shootEffect = CONST_ANI_SPEAR, effect = CONST_ME_MAGIC_RED, target = true, duration = 2000 } },
	botin = { { id = ORO, chance = 85000, maxCount = 35 }, { id = RED, chance = 8000 } },
})
definir({
	nombre = "Curandera de los Canales", descripcion = "una curandera de los canales", experiencia = 170, vida = 310, velocidad = 80,
	outfit = { lookType = 54 }, cadaver = 18254, distancia = 3,
	ataques = { melee(40), { name = "combat", interval = 2000, chance = 30, type = COMBAT_EARTHDAMAGE, minDamage = -15, maxDamage = -45, range = 5, shootEffect = CONST_ANI_EARTH, target = true } },
	curas = { { name = "combat", interval = 2000, chance = 30, type = COMBAT_HEALING, minDamage = 60, maxDamage = 100, effect = CONST_ME_MAGIC_BLUE } },
	botin = { { id = ORO, chance = 85000, maxCount = 38 }, { id = TELA, chance = 25000 } },
})

-- Bosque Ahogado (27-30) --------------------------------------------------------------------------------------------------
definir({
	nombre = "Ahogado", descripcion = "un ahogado", experiencia = 210, vida = 540, velocidad = 70,
	outfit = { lookType = 311 }, cadaver = 8961, raza = "undead",
	voces = { interval = 7000, chance = 10, { text = "Glu... glu...", yell = false } },
	ataques = { melee(105) },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 }, { type = COMBAT_ICEDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 85000, maxCount = 45 } },
})
definir({
	nombre = "Penitente Silente", descripcion = "un penitente silente", experiencia = 200, vida = 460, velocidad = 85,
	outfit = { lookType = 57 }, cadaver = 18090, defensa = 12, armadura = 10,
	ataques = { melee(95) },
	botin = { { id = ORO, chance = 85000, maxCount = 42 }, { id = CERA, chance = 20000 } },
})
definir({
	nombre = "Hermana Salmodiante", descripcion = "una hermana salmodiante", experiencia = 240, vida = 390, velocidad = 80,
	outfit = { lookType = 58 }, cadaver = 18210, distancia = 3, eventos = { "SalmodiaPensar" },
	ataques = { melee(50), { name = "combat", interval = 2500, chance = 30, type = COMBAT_HOLYDAMAGE, minDamage = -20, maxDamage = -50, range = 5, shootEffect = CONST_ANI_HOLY, target = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 48 }, { id = CERA, chance = 30000 } },
})
definir({
	nombre = "Fuego Fatuo", descripcion = "un fuego fatuo", experiencia = 120, vida = 200, velocidad = 100,
	outfit = { lookType = 294 }, cadaver = 6323, raza = "undead", distancia = 4, huye = 60,
	luz = { level = 3, color = 207 },
	ataques = { { name = "combat", interval = 2000, chance = 70, type = COMBAT_ENERGYDAMAGE, minDamage = -40, maxDamage = -70, range = 5, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 30 } },
	botin = { { id = ORO, chance = 60000, maxCount = 20 } },
})
definir({
	nombre = "Eco de Ceniza", descripcion = "un eco de ceniza", experiencia = 170, vida = 280, velocidad = 90,
	outfit = { lookType = 2014 }, cadaver = 0, raza = "undead",
	voces = { interval = 6000, chance = 14, { text = "...que suene... lo que aqui ya no...", yell = false }, { text = "*canta sin voz*", yell = false } },
	ataques = { melee(70) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 50 }, { type = COMBAT_HOLYDAMAGE, percent = -25 }, { type = COMBAT_FIREDAMAGE, percent = -10 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 60000, maxCount = 25 } },
})

-- Jefes de la región -----------------------------------------------------------------------------------------------------
definir({
	nombre = "Cosme Tres Dedos", descripcion = "Cosme Tres Dedos, jefe de los anguileros", experiencia = 900, vida = 1800, velocidad = 95,
	outfit = { lookType = 129, lookHead = 0, lookBody = 101, lookLegs = 94, lookFeet = 115, lookAddons = 3 }, cadaver = 18050, defensa = 14, armadura = 12, jefe = true,
	eventos = { "CosmeMuerte", "CosmePensar" },
	voces = { interval = 6000, chance = 18, { text = "\161Tres dedos me bastan para ti!", yell = true }, { text = "La turba se vende sola en Vigilia.", yell = false } },
	ataques = { melee(110) },
	botin = { { id = ORO, chance = 100000, maxCount = 150 }, { id = ANGUILA, chance = 100000, maxCount = 4 }, { id = RED, chance = 50000 } },
})
definir({
	nombre = "Tragajuncos", descripcion = "Tragajuncos, el que se traga a los turberos", experiencia = 2600, vida = 3400, velocidad = 85,
	outfit = { lookType = 299 }, cadaver = 8123, defensa = 14, armadura = 12, jefe = true,
	eventos = { "TragajuncosMuerte", "TragajuncosPensar", "TragajuncosDanio" },
	voces = { interval = 6000, chance = 20, { text = "GRRLLLUUUB!", yell = true } },
	ataques = { melee(140), { name = "combat", interval = 4000, chance = 25, type = COMBAT_EARTHDAMAGE, minDamage = -50, maxDamage = -110, length = 4, spread = 2, effect = CONST_ME_POISONAREA } },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 60 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 100000, maxCount = 220 }, { id = PIEL_CAIMAN, chance = 100000, maxCount = 4 } },
})

-- ── Habilidades ──────────────────────────────────────────────────────────────────────────────────────────────────────
-- Durmiente: al morir se deshace en ceniza (efecto de polvo y ceniza fría en el suelo)
local durmiente = CreatureEvent("DurmienteCeniza")
function durmiente.onDeath(creature)
	local p = creature:getPosition()
	p:sendMagicEffect(CONST_ME_POFF)
	local t = Tile(p)
	if t and t:getGround() then
		local c = Game.createItem(3134, 1, p)
		if c then
			c:decay()
		end
	end
	return true
end
durmiente:register()

-- Limo de Turba: al morir, dos limos menores
local limo = CreatureEvent("LimoDividir")
function limo.onDeath(creature)
	local p = creature:getPosition()
	for i = 1, 2 do
		local d = Position(p.x + (i == 1 and -1 or 1), p.y, p.z)
		local t = Tile(d)
		if not (t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)) then
			d = p
		end
		Game.createMonster("Limo Menor", d, false, true)
	end
	p:sendMagicEffect(CONST_ME_GREEN_RINGS)
	return true
end
limo:register()

-- Hermana Salmodiante: «Salmodia» interrumpible (Golpe Aturdidor). Si acaba, cura un 15 % a los aliados a 4 casillas.
-- Enseña a interrumpir antes de la Madre Sorda, que no se deja (abadia.lua).
local SALMODIA_CADA, SALMODIA_MS = 15000, 3000
local salmodias = {} -- [id] = { proxima, fin, aviso }
local function aliadosCerca(m, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(m:getPosition(), false, false, r, r, r, r)) do
		if c:isMonster() and not c:getMaster() then
			l[#l + 1] = c
		end
	end
	return l
end
Cenagal.salmodia = function(m, jugadores, encuentro, curaPct)
	local s = salmodias[m:getId()] or { proxima = systemTime() + 6000 }
	salmodias[m:getId()] = s
	local t = systemTime()
	if s.fin then
		if t >= s.fin then
			s.fin = nil
			Combate.quitarInterrumpible(m)
			for _, a in ipairs(aliadosCerca(m, 4)) do
				a:addHealth(math.floor(a:getMaxHealth() * (curaPct or 15) / 100))
				a:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			end
			m:say("...amen.", TALKTYPE_MONSTER_SAY)
		end
		return
	end
	if t < s.proxima or not m:getTarget() then
		return
	end
	s.fin, s.proxima = t + SALMODIA_MS, t + SALMODIA_CADA
	m:say("*salmodia*", TALKTYPE_MONSTER_SAY)
	local quienes = jugadores or {}
	if #quienes == 0 then
		for _, c in ipairs(Game.getSpectators(m:getPosition(), false, true, 7, 7, 5, 5)) do
			quienes[#quienes + 1] = c
		end
	end
	local id = Avisos.anunciar({ encuentro = encuentro or ("salmodia:" .. m:getId()), tipo = "INTERRUMPE", habilidad = "Salmodia", ms = SALMODIA_MS, jugadores = quienes })
	Combate.registrarInterrumpible(m, function(fuente)
		if not s.fin then
			return false
		end
		s.fin = nil
		Avisos.cancelar(id)
		m:getPosition():sendMagicEffect(CONST_ME_STUN)
		return true
	end)
end
local salmodia = CreatureEvent("SalmodiaPensar")
function salmodia.onThink(creature, interval)
	if creature:isMonster() and creature:getHealth() > 0 then
		Cenagal.salmodia(creature)
	end
	return true
end
salmodia:register()

-- ── Jefes por reloj (como Garra Blanca): solo si la casilla existe (mapa publicado) ───────────────────────────────────
local function sitio(clave)
	local p = CenagalPlano and CenagalPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	cosme = { nombre = "Cosme Tres Dedos", cada = 10 * 60, id = nil, proxima = 0, aviso = nil },
	tragajuncos = { nombre = "Tragajuncos", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "Algo enorme se revuelve en el agua negra del Bosque Ahogado: Tragajuncos ha despertado." },
}
local function morir(clave)
	return function(creature)
		local r = relojes[clave]
		r.id, r.proxima = nil, os.time() + r.cada
		return true
	end
end
local cm = CreatureEvent("CosmeMuerte")
cm.onDeath = morir("cosme")
cm:register()

-- Cosme: «Red» cada 12 s, inmoviliza 2 s a uno (aviso DEFIÉNDETE para ese jugador)
local redes = {}
local cp = CreatureEvent("CosmePensar")
function cp.onThink(creature)
	local t = creature:getTarget()
	if not t or not t:isPlayer() or systemTime() < (redes[creature:getId()] or 0) then
		return true
	end
	redes[creature:getId()] = systemTime() + 12000
	creature:say("\161Red!", TALKTYPE_MONSTER_YELL)
	local pid = t:getId()
	Avisos.anunciar({ encuentro = "cosme", tipo = "DEFIENDETE", habilidad = "Red de Cosme", ms = 1500, jugadores = { t } })
	addEvent(function()
		local p = Player(pid)
		if p then
			local c = Condition(CONDITION_ROOTED)
			c:setParameter(CONDITION_PARAM_TICKS, 2000)
			p:addCondition(c)
			p:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		end
	end, 1500)
	return true
end
cp:register()

-- Tragajuncos: «Tragar» (E5) cada 20 s: se traga a un jugador 6 s (pierde un 8 % por segundo); hacerle 400 de daño
-- lo suelta. Aviso nuevo ¡LIBÉRALO! (mientras el cliente publicado no lo tenga: AGRÚPENSE).
local TRAGAR = { cada = 20000, ms = 6000, liberar = 400, pct = 8 }
local tragado = {} -- [idJefe] = { pid, fin, danio, aviso, desde }
Cenagal.TIPO_LIBERALO = function()
	return Avisos.TIPOS.LIBERALO and "LIBERALO" or "AGRUPENSE"
end
local function soltar(jefe, motivo)
	local s = tragado[jefe:getId()]
	if not s then
		return
	end
	tragado[jefe:getId()] = nil
	Avisos.cancelar(s.aviso)
	local p = Player(s.pid)
	if p then
		p:teleportTo(jefe:getPosition(), true)
		p:getPosition():sendMagicEffect(CONST_ME_GREEN_RINGS)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, motivo)
	end
end
local tp = CreatureEvent("TragajuncosPensar")
function tp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = tragado[id]
	if s then
		local p = Player(s.pid)
		if not p or t >= s.fin then
			soltar(creature, "Tragajuncos te escupe, cubierto de cieno.")
		elseif t - s.ultimo >= 1000 then
			s.ultimo = t
			doTargetCombatHealth(creature, p, COMBAT_PHYSICALDAMAGE, -math.floor(p:getMaxHealth() * TRAGAR.pct / 100), -math.floor(p:getMaxHealth() * TRAGAR.pct / 100), CONST_ME_DRAWBLOOD)
			p:teleportTo(creature:getPosition(), true)
		end
		return true
	end
	local victima = creature:getTarget()
	if not victima or not victima:isPlayer() or t < (relojes.tragajuncos.tragar or 0) then
		return true
	end
	relojes.tragajuncos.tragar = t + TRAGAR.cada
	local cerca = {}
	for _, c in ipairs(Game.getSpectators(creature:getPosition(), false, true, 8, 8, 6, 6)) do
		cerca[#cerca + 1] = c
	end
	creature:say("*abre las fauces*", TALKTYPE_MONSTER_SAY)
	local aviso = Avisos.anunciar({ encuentro = "tragajuncos", tipo = Cenagal.TIPO_LIBERALO(), habilidad = "¡Tragajuncos se traga a " .. victima:getName() .. "! Hazle " .. TRAGAR.liberar .. " de daño", ms = TRAGAR.ms, jugadores = cerca })
	tragado[id] = { pid = victima:getId(), fin = t + TRAGAR.ms, danio = 0, aviso = aviso, ultimo = t }
	victima:teleportTo(creature:getPosition(), true)
	victima:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("Tragajuncos te ha tragado. Tus compañeros tienen que hacerle daño para soltarte."))
	return true
end
tp:register()
local td = CreatureEvent("TragajuncosDanio")
function td.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local s = tragado[creature:getId()]
	if s and primaryType ~= COMBAT_HEALING and attacker and attacker:getId() ~= s.pid then
		s.danio = s.danio + math.abs(primaryDamage) + math.abs(secondaryDamage)
		if s.danio >= TRAGAR.liberar then
			soltar(creature, "¡Te han liberado! Tragajuncos te escupe.")
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
td:register()
local tm = CreatureEvent("TragajuncosMuerte")
function tm.onDeath(creature)
	soltar(creature, "Tragajuncos ha muerto: sales de su vientre.")
	return morir("tragajuncos")(creature)
end
tm:register()

local reloj = GlobalEvent("CenagalJefesReloj")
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
