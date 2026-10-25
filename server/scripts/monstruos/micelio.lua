-- Enemigos de las Bóvedas de Micelio (región 7, nivel 60-70, isla exterior al este, solo en barco). Plano: vault
-- OT-MMO/mapas/region-7/plano.md §5. Tramo 60-70: 49 700 de experiencia por hora, el 20 % de monstruos, ≈ 80 muertes
-- por hora → ≈ 355 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño extrapolados de la Raíz (+25 %): PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_micelio.mts). Sin el mapa publicado no
-- hay spawns; el Cobrador Mayor (Cráter, cada 45 min) y el Cuerpo Fructífero (piso 12 de la Sima, cada 30 min) se crean
-- por reloj solo si su casilla existe. Los Cobradores (élite) los pone micelio/recargo.lua junto a los Tasados.
-- No hay orcos hostiles en la isla (decisión 15.8): un orco con nombre es siempre un NPC amigo.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo usa, comprobados en el cliente el 25-oct):
-- meandering mushroom 1621, mycobiontic beetle 1620, mushroom sniffer 60, hideous fungus 499, mould phantom 1298, elder
-- bonelord 108, fungosaurus 1555, humongous fungus 488; Escultor Sordo con el barkless 990 y los Cobradores con las
-- túnicas de culto 133/194/193 hasta que haya arte propio (§5.2: «recolor gris sin cara», «humano con túnica y balanza»).
-- El Recargo (micelio/recargo.lua): el Cobrador Mayor solo cobra a los Tasados; el Olisqueador marca (+20 % de daño).
-- Avisos nuevos: ninguno; se usan MUÉVETE, INTERRUMPE, DEFIÉNDETE y SEPÁRENSE, que el cliente publicado ya pinta.

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 60-70 (plano §10): chitina (beetle carapace), piedra
-- pálida (piece of marble rock), micelio vivo (humongous chunk)
local ORO, CHITINA, PIEDRA, MICELIO = 3031, 24381, 10426, 16139

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function decirM(c, texto, tipo)
	c:say(cp(texto), tipo)
end

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 20, armor = def.armadura or 20 }
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	mType:register({
		description = def.descripcion, experience = def.experiencia, outfit = def.outfit,
		health = def.vida, maxHealth = def.vida, race = def.raza or "blood", corpse = def.cadaver or 0, speed = def.velocidad,
		manaCost = 0, changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = false, attackable = not def.pasivo, hostile = not def.pasivo, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = def.jefe or false, canPushCreatures = def.jefe or false,
			staticAttackChance = 90, targetDistance = def.distancia or 1, runHealth = def.huye or 0, healthHidden = false,
			isBlockable = false, canWalkOnEnergy = false, canWalkOnFire = false, canWalkOnPoison = false,
		},
		light = def.luz or { level = 0, color = 0 },
		voices = def.voces and (function(v) for _, x in ipairs(v) do x.text = cp(x.text) end return v end)(def.voces) or { interval = 5000, chance = 0 },
		loot = def.botin or {}, attacks = def.ataques or {}, defenses = defensas,
		elements = def.elementos or {}, immunities = def.inmunidades or {}, events = eventos,
	})
end
Micelio = Micelio or {}
Micelio.definir = definir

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

-- Fondeadero, Llanura y Sima 8-9 (60-64) ------------------------------------------------------------------------------
definir({
	nombre = "Seta Ambulante", descripcion = "una seta ambulante", experiencia = 300, vida = 900, velocidad = 75,
	outfit = { lookType = 1621 }, raza = "venom", eventos = { "MicelioEspora" },
	voces = { interval = 7000, chance = 10, { text = "*suelta un soplo de esporas*", yell = false } },
	ataques = { melee(150) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 85000, maxCount = 70 }, { id = MICELIO, chance = 8000 } },
})
definir({
	nombre = "Escarabajo Micobionte", descripcion = "un escarabajo micobionte", experiencia = 310, vida = 1000, velocidad = 95,
	outfit = { lookType = 1620 }, raza = "venom", eventos = { "MicelioCarga" }, armadura = 28, defensa = 22,
	ataques = { melee(160) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 70 }, { id = CHITINA, chance = 18000 } },
})
definir({
	nombre = "Olisqueador", descripcion = "un olisqueador", experiencia = 320, vida = 950, velocidad = 110,
	outfit = { lookType = 60 }, eventos = { "MicelioOlfato" },
	voces = { interval = 6000, chance = 12, { text = "*husmea el aire*", yell = false } },
	ataques = { melee(170) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 20 }, { type = COMBAT_ICEDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 70 } },
})
definir({
	nombre = "Hongo Hediondo", descripcion = "un hongo hediondo", experiencia = 340, vida = 1250, velocidad = 60,
	outfit = { lookType = 499 }, raza = "venom", eventos = { "MicelioHedor" },
	voces = { interval = 7000, chance = 10, { text = "*el aire se vuelve espeso*", yell = false } },
	ataques = { melee(190, { condition = veneno(80) }) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 60 }, { type = COMBAT_FIREDAMAGE, percent = -25 } },
	inmunidades = { { type = "poison", condition = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 75 }, { id = MICELIO, chance = 12000 } },
})
definir({
	nombre = "Cobrador Menor", descripcion = "un cobrador menor", experiencia = 330, vida = 1100, velocidad = 100,
	outfit = { lookType = 133, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 },
	voces = { interval = 6000, chance = 12, { text = "Todo tiene un precio.", yell = false }, { text = "Anoto tu nombre.", yell = false } },
	ataques = { melee(170) },
	botin = { { id = ORO, chance = 90000, maxCount = 80 } },
})

-- Llanura, Bosque, Cantera, Cráter y Sima 10-12 (63-70) ---------------------------------------------------------------
definir({
	nombre = "Fantasma de Moho", descripcion = "un fantasma de moho", experiencia = 360, vida = 1100, velocidad = 100,
	outfit = { lookType = 1298 }, raza = "undead", eventos = { "MicelioEcoGolpe" },
	voces = { interval = 7000, chance = 12, { text = "*repite tu último golpe*", yell = false } },
	ataques = { melee(195) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 30 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 80 } },
})
definir({
	nombre = "Ojo de Eco", descripcion = "un ojo de eco", experiencia = 370, vida = 1000, velocidad = 0, distancia = 4,
	outfit = { lookType = 108 }, raza = "venom", eventos = { "MicelioRepite" },
	voces = { interval = 7000, chance = 12, { text = "*parpadea con tu voz*", yell = false } },
	ataques = { { name = "combat", interval = 2000, chance = 80, type = COMBAT_ENERGYDAMAGE, minDamage = -90, maxDamage = -210, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 40 }, { type = COMBAT_EARTHDAMAGE, percent = -15 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 80 } },
})
definir({
	nombre = "Fungosaurio", descripcion = "un fungosaurio", experiencia = 390, vida = 1600, velocidad = 80,
	outfit = { lookType = 1555 }, eventos = { "MicelioPisoton" }, armadura = 30, defensa = 26,
	voces = { interval = 8000, chance = 10, { text = "*el suelo tiembla*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 40 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 95000, maxCount = 90 }, { id = CHITINA, chance = 25000 } },
})
definir({
	nombre = "Escultor Sordo", descripcion = "un escultor sordo", experiencia = 400, vida = 1350, velocidad = 90,
	outfit = { lookType = 990 }, eventos = { "MicelioTalla" },
	voces = { interval = 8000, chance = 10, { text = "*golpea la piedra sin oírla*", yell = false } },
	ataques = { melee(235) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_DEATHDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 95000, maxCount = 90 }, { id = PIEDRA, chance = 18000 } },
})
definir({
	nombre = "Cobrador", descripcion = "un cobrador", experiencia = 420, vida = 1500, velocidad = 115,
	outfit = { lookType = 194, lookHead = 0, lookBody = 114, lookLegs = 0, lookFeet = 114 },
	voces = { interval = 5000, chance = 15, { text = "Tu cuenta, por favor.", yell = false }, { text = "Lo que se mide, se debe.", yell = false } },
	ataques = { melee(240), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -60, maxDamage = -150, range = 5, shootEffect = CONST_ANI_DEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 100000, maxCount = 100 } },
})
-- Jefes de mundo -----------------------------------------------------------------------------------------------------------
definir({
	nombre = "Cobrador Mayor", descripcion = "el Cobrador Mayor", experiencia = 9500, vida = 28000, velocidad = 100,
	outfit = { lookType = 193, lookHead = 0, lookBody = 114, lookLegs = 0, lookFeet = 79 }, jefe = true, defensa = 32, armadura = 32,
	eventos = { "CobradorMayorPensar", "CobradorMayorMuerte" },
	voces = { interval = 8000, chance = 15, { text = "Se cobra a todos los que pidieron medida.", yell = false } },
	ataques = { melee(260), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -80, maxDamage = -180, range = 6, shootEffect = CONST_ANI_DEATH, target = true } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 450 }, { id = CHITINA, chance = 100000, maxCount = 3 }, { id = PIEDRA, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Cuerpo Fructifero", descripcion = "el Cuerpo Fructífero, un hongo enorme", experiencia = 5000, vida = 16000, velocidad = 40,
	outfit = { lookType = 488 }, raza = "venom", jefe = true, defensa = 28, armadura = 28,
	eventos = { "CuerpoPensar", "CuerpoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*todas las voces de la Sima hablan a la vez*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 60 }, { type = COMBAT_FIREDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true }, { type = "poison", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 340 }, { id = MICELIO, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Seta Hija", descripcion = "una seta hija", experiencia = 120, vida = 600, velocidad = 0,
	outfit = { lookType = 1621 }, raza = "venom", ataques = {},
})

local function jugadoresCerca(pos, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(pos, false, true, r, r, r, r)) do
		l[#l + 1] = c
	end
	return l
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID)
end
local function dirHacia(a, b)
	local dx, dy = b.x - a.x, b.y - a.y
	if math.abs(dx) >= math.abs(dy) then return dx >= 0 and 1 or -1, 0 end
	return 0, dy >= 0 and 1 or -1
end
local esperas = {}
local function toca(c, clave, ms)
	local k = c:getId() .. clave
	if systemTime() < (esperas[k] or 0) then return false end
	esperas[k] = systemTime() + ms
	return true
end
local function tasado(p)
	return Micelio.tasado and Micelio.tasado(p) or false
end
-- zona r × r alrededor de un centro (o una casilla) con aviso; al vencer, golpe por % de vida y efecto
local function zona(m, centro, r, ms, habilidad, tipoAviso, pct, tipoC, efecto, despues, cruz)
	local cas = {}
	for dy = -r, r do for dx = -r, r do
		if not cruz or dx == 0 or dy == 0 then local q = Position(centro.x + dx, centro.y + dy, centro.z); if pisable(q) then cas[#cas + 1] = q end end
	end end
	local cerca = jugadoresCerca(centro, 8)
	Avisos.anunciar({ encuentro = habilidad .. ":" .. m:getId(), tipo = tipoAviso, habilidad = habilidad, ms = ms, jugadores = cerca })
	Avisos.zona({ encuentro = habilidad .. ":" .. m:getId(), tipo = "PELIGRO", ms = ms, jugadores = cerca, casillas = cas })
	local mid = m:getId()
	addEvent(function()
		local mm = Creature(mid)
		if not mm then return end
		for _, q in ipairs(cas) do
			q:sendMagicEffect(efecto)
			local tl = Tile(q)
			local pj = tl and tl:getTopCreature()
			if pj and pj:isPlayer() then
				local d = math.floor(pj:getMaxHealth() * pct / 100)
				if d > 0 then doTargetCombatHealth(mm, pj, tipoC, -d, -d, efecto) end
				if despues then despues(pj) end
			end
		end
	end, ms)
end
local function silenciar(pj, ms, texto)
	local s = Condition(CONDITION_MUTED)
	s:setParameter(CONDITION_PARAM_TICKS, ms)
	pj:addCondition(s)
	local s2 = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 1)
	s2:setParameter(CONDITION_PARAM_TICKS, ms)
	pj:addCondition(s2)
	pj:getPosition():sendMagicEffect(CONST_ME_SOUND_PURPLE)
	if texto then pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto)) end
end
-- Seta Ambulante: «Espora», nube 3 × 3 a su alrededor que silencia 2 s (aviso 1,5 s); si recibe un golpe durante el aviso,
-- se interrumpe. Cada 15 s
local soplando = {}
local espora = CreatureEvent("MicelioEspora")
function espora.onThink(creature)
	if not creature:getTarget() or not toca(creature, "espora", 15000) then return true end
	local id = creature:getId()
	soplando[id] = creature:getHealth()
	decirM(creature, "*se hincha de esporas*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "espora:" .. id, tipo = "INTERRUMPE", habilidad = "Espora", ms = 1500, jugadores = jugadoresCerca(creature:getPosition(), 6) })
	addEvent(function()
		local m = Creature(id)
		local antes = soplando[id]
		soplando[id] = nil
		if not m then return end
		if antes and m:getHealth() < antes then decirM(m, "*la nube se deshace*", TALKTYPE_MONSTER_SAY); return end
		local p = m:getPosition()
		for dy = -1, 1 do for dx = -1, 1 do Position(p.x + dx, p.y + dy, p.z):sendMagicEffect(CONST_ME_POFF) end end
		for _, pj in ipairs(jugadoresCerca(p, 1)) do silenciar(pj, 2000, "Las esporas te llenan la boca: no puedes lanzar hechizos.") end
	end, 1500)
	return true
end
espora:register()
-- Escarabajo Micobionte: «Carga» en línea de 4 hacia su objetivo (aviso 1,5 s), cada 14 s
local carga = CreatureEvent("MicelioCarga")
function carga.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "carga", 14000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*baja la cabeza y carga*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "carga:" .. creature:getId(), "MUEVETE", "Carga", 18, CONST_ME_GROUNDSHAKER)
	end
	return true
end
carga:register()
-- Olisqueador: olfatea al más lejano a ≤ 7 y lo MARCA: +20 % de daño sobre él durante 6 s (micelio/recargo.lua lo
-- aplica). Cada 16 s
Micelio.marcados = Micelio.marcados or {}
local olfato = CreatureEvent("MicelioOlfato")
function olfato.onThink(creature)
	if not creature:getTarget() or not toca(creature, "olfato", 16000) then return true end
	local lejos, d = nil, -1
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 7)) do
		local dd = p:getPosition():getDistance(creature:getPosition())
		if dd > d then lejos, d = p, dd end
	end
	if not lejos then return true end
	decirM(creature, "*te ha olido*", TALKTYPE_MONSTER_SAY)
	Micelio.marcados[lejos:getGuid()] = os.time() + 6
	lejos:getPosition():sendMagicEffect(CONST_ME_STUN)
	Avisos.anunciar({ encuentro = "olfato:" .. creature:getId(), tipo = "DEFIENDETE", habilidad = "Olfato: marcado", ms = 6000, jugadores = { lejos } })
	lejos:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Un Olisqueador te ha marcado: durante 6 s recibes un 20 % más de daño."))
	return true
end
olfato:register()
-- Hongo Hediondo: «Hedor», veneno a quien esté a ≤ 2 casillas, cada 6 s
local hedor = CreatureEvent("MicelioHedor")
function hedor.onThink(creature)
	if not creature:getTarget() or not toca(creature, "hedor", 6000) then return true end
	local p = creature:getPosition()
	p:sendMagicEffect(CONST_ME_GREEN_RINGS)
	for _, pj in ipairs(jugadoresCerca(p, 2)) do
		local c = Condition(CONDITION_POISON)
		c:setParameter(CONDITION_PARAM_DELAYED, true)
		c:addDamage(5, 2000, -12)
		pj:addCondition(c)
	end
	return true
end
hedor:register()
-- Fantasma de Moho: repite el último golpe fuerte 3 s después: marca 3 × 3 sobre su objetivo (aviso de eco), cada 14 s
local eco = CreatureEvent("MicelioEcoGolpe")
function eco.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "eco", 14000) then
		decirM(creature, "*el moho repite el golpe*", TALKTYPE_MONSTER_SAY)
		zona(creature, t:getPosition(), 1, 3000, "Eco del golpe", "MUEVETE", 18, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
	end
	return true
end
eco:register()
-- Ojo de Eco: repite el último hechizo que se lanzó cerca (aquí: un destello en línea de 5 hacia su objetivo, aviso 1,5 s,
-- cada 12 s). No se mueve
local repite = CreatureEvent("MicelioRepite")
function repite.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 5 and toca(creature, "repite", 12000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*te devuelve tu propio hechizo*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 5, "repite:" .. creature:getId(), "MUEVETE", "Eco del hechizo", 16, CONST_ME_ENERGYHIT)
	end
	return true
end
repite:register()
-- Fungosaurio: «Pisotón» 3 × 3 a su alrededor (aviso 1,8 s), cada 16 s
local pisoton = CreatureEvent("MicelioPisoton")
function pisoton.onThink(creature)
	if creature:getTarget() and toca(creature, "pisoton", 16000) then
		decirM(creature, "*levanta las patas*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Pisotón", "MUEVETE", 20, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
	end
	return true
end
pisoton:register()
-- Escultor Sordo: «Talla» una marca en el suelo bajo su objetivo que explota a los 3 s (aviso visible), cada 13 s
local talla = CreatureEvent("MicelioTalla")
function talla.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "talla", 13000) then
		decirM(creature, "*talla una marca en el suelo*", TALKTYPE_MONSTER_SAY)
		zona(creature, t:getPosition(), 0, 3000, "Talla", "MUEVETE", 24, COMBAT_PHYSICALDAMAGE, CONST_ME_STONES)
	end
	return true
end
talla:register()

-- ── Jefes por reloj: solo si la casilla existe (mapa publicado) ─────────────────────────────────────────────────────────
local function sitio(clave)
	local p = MicelioPlano and MicelioPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	cobrador_mayor = { nombre = "Cobrador Mayor", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "En el Cráter del Archivo, alguien abre un libro de cuentas enorme: el Cobrador Mayor ha llegado." },
	cuerpo = { nombre = "Cuerpo Fructifero", cada = 30 * 60, id = nil, proxima = 0 },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end
-- Cobrador Mayor (S13): «Cobro» cada 20 s, aviso 2 s: cada Tasado a ≤ 10 pierde un 15 % de su vida; quien no está Tasado
-- no recibe el cobro
local cmp = CreatureEvent("CobradorMayorPensar")
function cmp.onThink(creature)
	if not creature:getTarget() or not toca(creature, "cobro", 20000) then return true end
	decirM(creature, "Se cobra a todos los que pidieron medida.", TALKTYPE_MONSTER_YELL)
	local p = creature:getPosition()
	local cerca = jugadoresCerca(p, 10)
	Avisos.anunciar({ encuentro = "cobro:" .. creature:getId(), tipo = "DEFIENDETE", habilidad = "Cobro: los Tasados pierden un 15 %", ms = 2000, jugadores = cerca })
	local id = creature:getId()
	addEvent(function()
		local m = Creature(id)
		if not m then return end
		for _, pj in ipairs(jugadoresCerca(m:getPosition(), 10)) do
			if tasado(pj) then
				local d = math.floor(pj:getMaxHealth() * 0.15)
				doTargetCombatHealth(m, pj, COMBAT_DEATHDAMAGE, -d, -d, CONST_ME_MORTAREA)
				pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Cobrador Mayor te cobra la cuenta."))
			end
		end
	end, 2000)
	return true
end
cmp:register()
local cmm = CreatureEvent("CobradorMayorMuerte")
function cmm.onDeath(creature)
	return morir("cobrador_mayor")
end
cmm:register()
-- Cuerpo Fructífero (T9): «Esporada» en cruz de 4 (aviso 2 s) cada 14 s; al 50 %, 4 Setas Hijas que lo curan un 2 % cada
-- 3 s mientras vivan
local cuerpo = {}
local cpe = CreatureEvent("CuerpoPensar")
function cpe.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = cuerpo[id] or { esporada = t + 6000, hijas = {} }
	cuerpo[id] = s
	if not s.mitad and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		s.mitad = true
		decirM(creature, "*brotan cuatro setas a su alrededor*", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for _, d in ipairs({ { -3, 0 }, { 3, 0 }, { 0, -3 }, { 0, 3 } }) do
			local m = Game.createMonster("Seta Hija", Position(p.x + d[1], p.y + d[2], p.z), false, true)
			if m then s.hijas[#s.hijas + 1] = m:getId() end
		end
		for _, pj in ipairs(jugadoresCerca(p, 10)) do pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Las Setas Hijas curan al Cuerpo Fructífero: matadlas primero.")) end
	end
	if s.mitad and t >= (s.cura or 0) then
		s.cura = t + 3000
		local vivas = 0
		for _, hid in ipairs(s.hijas) do if Creature(hid) then vivas = vivas + 1 end end
		if vivas > 0 then creature:addHealth(math.floor(creature:getMaxHealth() * 0.02 * vivas)); creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN) end
	end
	if creature:getTarget() and t >= s.esporada then
		s.esporada = t + 14000
		decirM(creature, "*suelta una esporada*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 4, 2000, "Esporada", "MUEVETE", 22, COMBAT_EARTHDAMAGE, CONST_ME_POFF, nil, true)
	end
	return true
end
cpe:register()
local cpm = CreatureEvent("CuerpoMuerte")
function cpm.onDeath(creature)
	local s = cuerpo[creature:getId()]
	for _, hid in ipairs(s and s.hijas or {}) do local h = Creature(hid); if h then h:remove() end end
	cuerpo[creature:getId()] = nil
	return morir("cuerpo")
end
cpm:register()
local reloj = GlobalEvent("MicelioJefesReloj")
function reloj.onThink(interval)
	for clave, r in pairs(relojes) do
		local pos = sitio(clave)
		local tile = pos and Tile(pos)
		if tile and tile:getGround() and not (r.id and Creature(r.id)) and os.time() >= r.proxima then
			local m = Game.createMonster(r.nombre, pos, false, true)
			if m then
				r.id = m:getId()
				pos:sendMagicEffect(CONST_ME_POFF)
				if r.aviso then
					for _, p in ipairs(Game.getSpectators(pos, false, true, 40, 40, 40, 40)) do
						p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(r.aviso))
					end
				end
			end
		end
	end
	return true
end
reloj:interval(60000)
reloj:register()
