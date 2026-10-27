-- Enemigos de las Mesetas del Viento Roto (región 8, nivel 70-80, costa continental al norte, por el Portal 2). Plano:
-- vault OT-MMO/mapas/region-8/plano.md §5. Tramo 70-80: 58 000 de experiencia por hora, el 20 % de monstruos, ≈ 80
-- muertes por hora → ≈ 415 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño: los de la región 7 +20 %: PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_mesetas.mts). Sin el mapa publicado no hay
-- spawns; el Coloso del Trueno (Meseta de las Torres, cada 45 min) y la Bestia de las Fallas (piso 12 de las Fallas, cada
-- 30 min) se crean por reloj solo si su casilla existe.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo del juego usa): ogre brute 857, sparkion 877,
-- harpy 1604, gryphon 1220, stone rhino 936, elementalist 432 (gris, los Buscadores del Cónclave), cyclops 22, falcon
-- knight 1071, massive energy elemental 290, behemoth 55; jefes de mundo: hulking prehemoth 1553 y orclops doomhauler 934.
-- La regla de la región (mesetas/tormenta.lua): quien está Cargado hace un 20 % más de daño a estos monstruos (evento
-- «MesetasCargado», en todos los de la región y de la Batería).
-- Avisos nuevos: ninguno; se usan MUÉVETE, INTERRUMPE, DEFIÉNDETE y SEPÁRENSE, que el cliente publicado ya pinta.

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 70-80 (plano §10): pluma de grifo (harpy feathers 40585),
-- cuerno de rinoceronte (rhino horn 24389) y cristal de trueno (shard 7290)
local ORO = 3031
local PLUMA, CUERNO, CRISTAL = 40585, 24389, 7290

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function decirM(c, texto, tipo)
	c:say(cp(texto), tipo)
end

Mesetas = Mesetas or {}
Mesetas.PLUMA, Mesetas.CUERNO, Mesetas.CRISTAL = PLUMA, CUERNO, CRISTAL

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 22, armor = def.armadura or 22 }
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	if not def.pasivo then eventos[#eventos + 1] = "MesetasCargado" end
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
Mesetas.definir = definir

local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end

-- Costa de los Pecios y Llanos del Viento (70-73) -------------------------------------------------------------------
definir({
	nombre = "Ogro de los Pecios", descripcion = "un ogro de los pecios", experiencia = 380, vida = 1200, velocidad = 85,
	outfit = { lookType = 857 }, eventos = { "MesetasGarrotazo" },
	voces = { interval = 7000, chance = 10, { text = "*rebusca entre las tablas de un barco*", yell = false } },
	ataques = { melee(190) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 80 } },
})
definir({
	nombre = "Chispa Errante", descripcion = "una chispa errante", experiencia = 380, vida = 1050, velocidad = 120,
	outfit = { lookType = 877 }, raza = "energy", eventos = { "MesetasChispazo" }, luz = { level = 3, color = 143 },
	voces = { interval = 6000, chance = 12, { text = "*chisporrotea*", yell = false } },
	ataques = { melee(150), { name = "combat", interval = 2000, chance = 40, type = COMBAT_ENERGYDAMAGE, minDamage = -60, maxDamage = -180, range = 5, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 80 }, { type = COMBAT_EARTHDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 85000, maxCount = 80 }, { id = CRISTAL, chance = 6000 } },
})
definir({
	nombre = "Arpia del Viento", descripcion = "una arpía del viento", experiencia = 400, vida = 1150, velocidad = 130,
	outfit = { lookType = 1604 }, eventos = { "MesetasRafaga" },
	voces = { interval = 6000, chance = 12, { text = "*chilla contra el viento*", yell = false } },
	ataques = { melee(200) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 20 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 85 }, { id = PLUMA, chance = 12000 } },
})
definir({
	nombre = "Grifo de las Mesetas", descripcion = "un grifo de las mesetas", experiencia = 400, vida = 1300, velocidad = 125,
	outfit = { lookType = 1220 }, eventos = { "MesetasPicado" },
	voces = { interval = 7000, chance = 10, { text = "*bate las alas y levanta polvo*", yell = false } },
	ataques = { melee(210) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 15 }, { type = COMBAT_ICEDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 90000, maxCount = 85 }, { id = PLUMA, chance = 30000 } },
})
definir({
	nombre = "Rinoceronte de Piedra", descripcion = "un rinoceronte de piedra", experiencia = 410, vida = 1600, velocidad = 95,
	outfit = { lookType = 936 }, eventos = { "MesetasEmbestida" }, armadura = 32, defensa = 26,
	voces = { interval = 8000, chance = 10, { text = "*rasca el suelo con la pata*", yell = false } },
	ataques = { melee(220) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 90000, maxCount = 90 }, { id = CUERNO, chance = 25000 } },
})
definir({
	nombre = "Buscador del Conclave", descripcion = "un buscador del Cónclave", experiencia = 410, vida = 1350, velocidad = 110,
	outfit = { lookType = 432, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, eventos = { "MesetasSello" },
	voces = { interval = 6000, chance = 12, { text = "Las piezas no son vuestras.", yell = false }, { text = "La luz se paga.", yell = false } },
	ataques = { melee(180), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -70, maxDamage = -170, range = 5, shootEffect = CONST_ANI_DEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 95000, maxCount = 95 } },
})
-- Cañón, mesetas y Fallas (72-80) ----------------------------------------------------------------------------------
definir({
	nombre = "Ciclope de las Fallas", descripcion = "un cíclope de las fallas", experiencia = 420, vida = 1700, velocidad = 90,
	outfit = { lookType = 22 }, eventos = { "MesetasPedrada" },
	voces = { interval = 8000, chance = 10, { text = "*arranca una piedra de la pared*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_DEATHDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 90000, maxCount = 95 }, { id = CRISTAL, chance = 8000 } },
})
definir({
	nombre = "Centinela Perdido", descripcion = "un centinela perdido de la Guarnición", experiencia = 430, vida = 1750, velocidad = 100,
	outfit = { lookType = 1071 }, raza = "undead", eventos = { "MesetasFormacion" }, armadura = 34, defensa = 30,
	voces = { interval = 7000, chance = 12, { text = "Nadie sube a la Batería.", yell = false }, { text = "Orden del Mariscal.", yell = false } },
	ataques = { melee(240) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	botin = { { id = ORO, chance = 95000, maxCount = 100 } },
})
definir({
	nombre = "Elemental de Tormenta", descripcion = "un elemental de tormenta", experiencia = 440, vida = 1500, velocidad = 115,
	outfit = { lookType = 290 }, raza = "energy", eventos = { "MesetasPulso" }, luz = { level = 4, color = 143 },
	voces = { interval = 7000, chance = 12, { text = "*el aire huele a hierro*", yell = false } },
	ataques = { melee(170), { name = "combat", interval = 2000, chance = 50, type = COMBAT_ENERGYDAMAGE, minDamage = -90, maxDamage = -250, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	elementos = { { type = COMBAT_ENERGYDAMAGE, percent = 90 }, { type = COMBAT_EARTHDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 95000, maxCount = 100 }, { id = CRISTAL, chance = 15000 } },
})
definir({
	nombre = "Behemot del Trueno", descripcion = "un behemot del trueno", experiencia = 460, vida = 2100, velocidad = 90,
	outfit = { lookType = 55 }, eventos = { "MesetasPisoton" }, armadura = 36, defensa = 30,
	voces = { interval = 8000, chance = 10, { text = "*el suelo retumba*", yell = false } },
	ataques = { melee(270) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_ICEDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 110 }, { id = CUERNO, chance = 12000 } },
})
-- Jefes de mundo -----------------------------------------------------------------------------------------------------------
definir({
	nombre = "El Coloso del Trueno", descripcion = "el Coloso del Trueno", experiencia = 11000, vida = 34000, velocidad = 85,
	outfit = { lookType = 1553 }, jefe = true, defensa = 34, armadura = 34,
	eventos = { "ColosoPensar", "ColosoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*truena sin nubes*", yell = true } },
	ataques = { melee(290), { name = "combat", interval = 2000, chance = 40, type = COMBAT_ENERGYDAMAGE, minDamage = -100, maxDamage = -220, range = 6, shootEffect = CONST_ANI_ENERGY, target = true } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 520 }, { id = CRISTAL, chance = 100000, maxCount = 2 }, { id = CUERNO, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "La Bestia de las Fallas", descripcion = "la Bestia de las Fallas", experiencia = 6500, vida = 20000, velocidad = 70,
	outfit = { lookType = 934 }, jefe = true, defensa = 30, armadura = 32,
	eventos = { "BestiaPensar", "BestiaMuerte" },
	voces = { interval = 8000, chance = 15, { text = "*una campana suena bajo su piel*", yell = false } },
	ataques = { melee(260) },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 400 }, { id = CRISTAL, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Pararrayos Falso", descripcion = "un pararrayos falso que carga al Coloso", experiencia = 150, vida = 800, velocidad = 0,
	outfit = { lookType = 877 }, raza = "energy", ataques = {},
})

local function jugadoresCerca(pos, r)
	return Game.getSpectators(pos, false, true, r, r, r, r)
end
local function pisable(p)
	local t = Tile(p)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:getTopCreature()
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
-- zona r × r alrededor de un centro con aviso; al vencer, golpe por % de vida y efecto. forma: nil (cuadrado), "cruz" o
-- "anillo" (solo las casillas a distancia r)
local function zona(m, centro, r, ms, habilidad, tipoAviso, pct, tipoC, efecto, despues, forma)
	local cas = {}
	for dy = -r, r do for dx = -r, r do
		local d = math.max(math.abs(dx), math.abs(dy))
		local ok = (forma == "cruz" and (dx == 0 or dy == 0)) or (forma == "anillo" and d >= r - 1) or (forma == nil)
		if ok then local q = Position(centro.x + dx, centro.y + dy, centro.z); local t = Tile(q); if t and t:getGround() then cas[#cas + 1] = q end end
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
Mesetas.zona = zona
local function aturdir(pj, ms)
	local c = Condition(CONDITION_PARALYZE)
	c:setParameter(CONDITION_PARAM_TICKS, ms)
	c:setFormula(-1, 0, -1, 0)
	pj:addCondition(c)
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
-- empuja a un jugador n casillas en la dirección (dx, dy) mientras haya suelo libre
local function empujar(pj, dx, dy, n)
	local p = pj:getPosition()
	local destino
	for i = 1, n do
		local q = Position(p.x + dx * i, p.y + dy * i, p.z)
		if not pisable(q) then break end
		destino = q
	end
	if destino then pj:teleportTo(destino, true); destino:sendMagicEffect(CONST_ME_POFF) end
end
Mesetas.empujar = empujar

-- Ogro de los Pecios: «Garrotazo», aturde 1 s a su objetivo si está pegado, cada 14 s
local garrotazo = CreatureEvent("MesetasGarrotazo")
function garrotazo.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 and toca(creature, "garrote", 14000) then
		decirM(creature, "*levanta el garrote*", TALKTYPE_MONSTER_SAY)
		local id, tid = creature:getId(), t:getId()
		Avisos.anunciar({ encuentro = "garrote:" .. id, tipo = "DEFIENDETE", habilidad = "Garrotazo", ms = 1200, jugadores = { t } })
		addEvent(function()
			local m, pj = Creature(id), Player(tid)
			if m and pj and m:getPosition():getDistance(pj:getPosition()) <= 1 then
				doTargetCombatHealth(m, pj, COMBAT_PHYSICALDAMAGE, -60, -160, CONST_ME_STUN)
				aturdir(pj, 1000)
			end
		end, 1200)
	end
	return true
end
garrotazo:register()
-- Chispa Errante: «Chispazo», aviso 1,5 s sobre su objetivo; al vencer, un 18 % al objetivo y a cada jugador a ≤ 2 de él
local chispazo = CreatureEvent("MesetasChispazo")
function chispazo.onThink(creature)
	local t = creature:getTarget()
	if not (t and t:isPlayer()) or not toca(creature, "chispazo", 13000) then return true end
	decirM(creature, "*la chispa salta de uno a otro*", TALKTYPE_MONSTER_SAY)
	local id, tid = creature:getId(), t:getId()
	Avisos.anunciar({ encuentro = "chispazo:" .. id, tipo = "SEPARENSE", habilidad = "Chispazo: separaos", ms = 1500, jugadores = jugadoresCerca(t:getPosition(), 4) })
	addEvent(function()
		local m, pj = Creature(id), Player(tid)
		if not m or not pj then return end
		for _, o in ipairs(jugadoresCerca(pj:getPosition(), 2)) do
			local d = math.floor(o:getMaxHealth() * 0.18)
			doTargetCombatHealth(m, o, COMBAT_ENERGYDAMAGE, -d, -d, CONST_ME_ENERGYHIT)
		end
	end, 1500)
	return true
end
chispazo:register()
-- Arpía del Viento: «Ráfaga», empuja 2 casillas a su objetivo (lejos de ella) y le quita un 8 %, cada 12 s
local rafaga = CreatureEvent("MesetasRafaga")
function rafaga.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 3 and toca(creature, "rafaga", 12000) then
		decirM(creature, "*levanta una ráfaga con las alas*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		local d = math.floor(t:getMaxHealth() * 0.08)
		doTargetCombatHealth(creature, t, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_POFF)
		empujar(t, dx, dy, 2)
	end
	return true
end
rafaga:register()
-- Grifo: «Picado» en línea de 4 hacia el jugador más lejano a ≤ 6 (aviso 1,5 s), cada 14 s
local picado = CreatureEvent("MesetasPicado")
function picado.onThink(creature)
	if not creature:getTarget() or not toca(creature, "picado", 14000) or not (Cicatriz and Cicatriz.linea) then return true end
	local lejos, d = nil, -1
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 6)) do
		local dd = p:getPosition():getDistance(creature:getPosition())
		if dd > d then lejos, d = p, dd end
	end
	if lejos then
		decirM(creature, "*se lanza en picado*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), lejos:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "picado:" .. creature:getId(), "MUEVETE", "Picado", 18, CONST_ME_EXPLOSIONHIT)
	end
	return true
end
picado:register()
-- Rinoceronte de Piedra: «Embestida» en línea de 4 hacia su objetivo (aviso 1,5 s), cada 14 s
local embestida = CreatureEvent("MesetasEmbestida")
function embestida.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "embestida", 14000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*baja el cuerno y embiste*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "embestida:" .. creature:getId(), "MUEVETE", "Embestida", 20, CONST_ME_GROUNDSHAKER)
	end
	return true
end
embestida:register()
-- Buscador del Cónclave: «Sello», silencia 2 s a quien esté a ≤ 1 (aviso 1,5 s; si recibe un golpe durante el aviso, se
-- interrumpe). Cada 15 s
local sellando = {}
local sello = CreatureEvent("MesetasSello")
function sello.onThink(creature)
	if not creature:getTarget() or not toca(creature, "sello", 15000) then return true end
	local id = creature:getId()
	sellando[id] = creature:getHealth()
	decirM(creature, "*dibuja una lámpara apagada en el aire*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "sello:" .. id, tipo = "INTERRUMPE", habilidad = "Sello del Cónclave", ms = 1500, jugadores = jugadoresCerca(creature:getPosition(), 6) })
	addEvent(function()
		local m = Creature(id)
		local antes = sellando[id]
		sellando[id] = nil
		if not m then return end
		if antes and m:getHealth() < antes then decirM(m, "*el sello se borra*", TALKTYPE_MONSTER_SAY); return end
		for _, pj in ipairs(jugadoresCerca(m:getPosition(), 1)) do silenciar(pj, 2000, "El sello del Cónclave te cierra la boca: no puedes lanzar hechizos.") end
	end, 1500)
	return true
end
sello:register()
-- Cíclope de las Fallas: «Pedrada», marca la casilla de su objetivo y cae a los 2 s, cada 13 s
local pedrada = CreatureEvent("MesetasPedrada")
function pedrada.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and toca(creature, "pedrada", 13000) then
		decirM(creature, "*lanza una piedra enorme*", TALKTYPE_MONSTER_SAY)
		zona(creature, t:getPosition(), 0, 2000, "Pedrada", "MUEVETE", 24, COMBAT_PHYSICALDAMAGE, CONST_ME_STONES)
	end
	return true
end
pedrada:register()
-- Centinela Perdido: «Formación», recibe un 25 % menos de daño si hay otro centinela a ≤ 3
local formacion = CreatureEvent("MesetasFormacion")
function formacion.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then return primaryDamage, primaryType, secondaryDamage, secondaryType end
	for _, c in ipairs(Game.getSpectators(creature:getPosition(), false, false, 3, 3, 3, 3)) do
		if c:getId() ~= creature:getId() and c:isMonster() and c:getName():find("^Centinela") then
			if math.random(5) == 1 then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT) end
			return math.floor(primaryDamage * 0.75), primaryType, math.floor(secondaryDamage * 0.75), secondaryType
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
formacion:register()
-- Elemental de Tormenta: «Pulso» 3 × 3 a su alrededor (aviso 1,8 s), cada 15 s
local pulso = CreatureEvent("MesetasPulso")
function pulso.onThink(creature)
	if creature:getTarget() and toca(creature, "pulso", 15000) then
		decirM(creature, "*se carga de luz*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Pulso", "MUEVETE", 20, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA)
	end
	return true
end
pulso:register()
-- Behemot del Trueno: «Pisotón» 3 × 3 (aviso 1,8 s), cada 16 s
local pisoton = CreatureEvent("MesetasPisoton")
function pisoton.onThink(creature)
	if creature:getTarget() and toca(creature, "pisoton", 16000) then
		decirM(creature, "*levanta las patas delanteras*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Pisotón", "MUEVETE", 22, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
	end
	return true
end
pisoton:register()
-- la regla de la región: quien está Cargado (mesetas/tormenta.lua) hace un 20 % más de daño a estos monstruos
local cargado = CreatureEvent("MesetasCargado")
function cargado.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isPlayer() and Mesetas.cargado and Mesetas.cargado(attacker) then
		local f = 1 + (Mesetas.CARGADO_PCT or 20) / 100
		return math.floor(primaryDamage * f), primaryType, math.floor(secondaryDamage * f), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
cargado:register()

-- ── Jefes por reloj: solo si la casilla existe (mapa publicado) ─────────────────────────────────────────────────────────
local function sitio(clave)
	local p = MesetasPlano and MesetasPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	coloso = { nombre = "El Coloso del Trueno", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "Sobre la Meseta de las Torres truena sin nubes: el Coloso del Trueno ha despertado." },
	bestia = { nombre = "La Bestia de las Fallas", cada = 30 * 60, id = nil, proxima = 0 },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end
-- El Coloso del Trueno (S13): «Tronada» en cruz de 4 (aviso 2 s) cada 14 s; al 50 %, dos Pararrayos Falsos que lo cargan un
-- 2 % cada 3 s mientras vivan
local coloso = {}
local cpe = CreatureEvent("ColosoPensar")
function cpe.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = coloso[id] or { tronada = t + 6000, falsos = {} }
	coloso[id] = s
	if not s.mitad and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		s.mitad = true
		decirM(creature, "*clava dos rayos en la meseta*", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for _, d in ipairs({ { -4, 0 }, { 4, 0 } }) do
			local m = Game.createMonster("Pararrayos Falso", Position(p.x + d[1], p.y + d[2], p.z), false, true)
			if m then s.falsos[#s.falsos + 1] = m:getId() end
		end
		for _, pj in ipairs(jugadoresCerca(p, 10)) do pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Los Pararrayos Falsos cargan al Coloso: rompedlos primero.")) end
	end
	if s.mitad and t >= (s.cura or 0) then
		s.cura = t + 3000
		local vivos = 0
		for _, fid in ipairs(s.falsos) do if Creature(fid) then vivos = vivos + 1 end end
		if vivos > 0 then creature:addHealth(math.floor(creature:getMaxHealth() * 0.02 * vivos)); creature:getPosition():sendMagicEffect(CONST_ME_ENERGYHIT) end
	end
	if creature:getTarget() and t >= s.tronada then
		s.tronada = t + 14000
		decirM(creature, "*descarga una tronada*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 4, 2000, "Tronada", "MUEVETE", 22, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA, nil, "cruz")
	end
	return true
end
cpe:register()
local cpm = CreatureEvent("ColosoMuerte")
function cpm.onDeath(creature)
	local s = coloso[creature:getId()]
	for _, fid in ipairs(s and s.falsos or {}) do local f = Creature(fid); if f then f:remove() end end
	coloso[creature:getId()] = nil
	return morir("coloso")
end
cpm:register()
-- La Bestia de las Fallas (T8): «Derrumbe» en anillo a 2-3 (aviso 2 s) cada 12 s: hay que pegarse a ella o alejarse
local bpe = CreatureEvent("BestiaPensar")
function bpe.onThink(creature)
	if creature:getTarget() and toca(creature, "derrumbe", 12000) then
		decirM(creature, "*el techo de la falla cruje*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 3, 2000, "Derrumbe", "MUEVETE", 25, COMBAT_PHYSICALDAMAGE, CONST_ME_STONES, nil, "anillo")
	end
	return true
end
bpe:register()
local bpm = CreatureEvent("BestiaMuerte")
function bpm.onDeath(creature)
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 10)) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Bajo la piel de la Bestia suena una campana pequeña: la campana de cadencia del faro."))
	end
	return morir("bestia")
end
bpm:register()
local reloj = GlobalEvent("MesetasJefesReloj")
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
