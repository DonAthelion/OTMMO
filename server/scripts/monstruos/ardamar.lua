-- Enemigos de las Ruinas de Ardamar (región 9, nivel 80-90, costa continental al oeste de las Mesetas, por el Paso del
-- Derrumbe). Plano: vault OT-MMO/mapas/region-9/plano.md §5. Tramo 80-90: 63 900 de experiencia por hora, el 20 % de
-- monstruos, ≈ 80 muertes por hora → ≈ 460 de ficha de media (al jugador le llega ×0,35, server/scripts/experiencia.lua).
-- Vida y daño: los de la región 8 +20 %: PROVISIONALES, medir con jugadores.
-- Solo sueltan oro, materiales y trofeos (regla del 21-oct). Nombres sin acentos (el cliente pinta cp1252).
-- Spawns: maps/vigilia/vigilia-monster.xml (tools/map-editor/scripts/construir_ardamar.mts). Sin el mapa publicado no hay
-- spawns; el Gran Chambelán (Plaza de las Proclamas, cada 45 min) y el Primer Jurado (piso 12 de las Catacumbas, cada 30
-- min) se crean por reloj solo si su casilla existe.
-- Arte: sprites de Tibia (solo el dibujo; lookTypes que ningún otro monstruo del juego usa, comprobado en el cliente):
-- wereboar 721, nomad 146, gloom wolf 716, blood priest 553 (gris), rhindeer 1606, lost soul 1268, white shade 560, eternal
-- guardian 345, crypt warden 1190, usurper knight 1317; el Alguacil de la Voz, lord azaram 1223; jefes de mundo: count
-- vlarkorth 1221 y sir baeloc 1222.
-- La regla de la región (ardamar/decretos.lua): en el decreto de Luto, quien golpea a estos monstruos comete falta (evento
-- «ArdamarLey», en todos los de la región y del Palacio); quien está Amparado recibe un 20 % menos de ellos.
-- Avisos nuevos: ninguno; se usan MUÉVETE, INTERRUMPE, DEFIÉNDETE y SEPÁRENSE, que el cliente publicado ya pinta.

-- materiales de Tibia que sirven de trofeo hasta que haya recetas 80-90 (plano §10): collar de colmillos de lobo (wolf tooth
-- chain 3012), colmillo de jabalí (tusk 3044) y polvo de hueso (pile of grave earth 11484)
local ORO = 3031
local COLLAR, COLMILLO, POLVO = 3012, 3044, 11484

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function decirM(c, texto, tipo)
	c:say(cp(texto), tipo)
end

Ardamar = Ardamar or {}
Ardamar.COLLAR, Ardamar.COLMILLO, Ardamar.POLVO = COLLAR, COLMILLO, POLVO

local function definir(def)
	local mType = Game.createMonsterType(def.nombre)
	local defensas = { defense = def.defensa or 24, armor = def.armadura or 24 }
	local eventos = def.pasivo and {} or { "Amenaza", "AmenazaMuerte" }
	for _, e in ipairs(def.eventos or {}) do
		eventos[#eventos + 1] = e
	end
	if not def.pasivo then eventos[#eventos + 1] = "ArdamarLey" end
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
Ardamar.definir = definir

local function melee(max, extra)
	local a = { name = "melee", interval = 2000, chance = 100, minDamage = 0, maxDamage = -max }
	for k, v in pairs(extra or {}) do
		a[k] = v
	end
	return a
end

-- Viñedos, Costa y Campiña (80-84) ---------------------------------------------------------------------------------
definir({
	nombre = "Jabali de los Vinedos", descripcion = "un jabalí de los viñedos", experiencia = 440, vida = 1550, velocidad = 110,
	outfit = { lookType = 721 }, eventos = { "ArdamarCarga" },
	voces = { interval = 7000, chance = 10, { text = "*hoza entre las cepas secas*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 10 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 90000, maxCount = 95 }, { id = COLMILLO, chance = 25000 } },
})
definir({
	nombre = "Salteador del Camino Real", descripcion = "un salteador del Camino Real", experiencia = 440, vida = 1400, velocidad = 115,
	outfit = { lookType = 146, lookHead = 79, lookBody = 59, lookLegs = 39, lookFeet = 76 }, eventos = { "ArdamarZancadilla" },
	voces = { interval = 6000, chance = 12, { text = "La Voz no manda en el camino.", yell = false }, { text = "La bolsa o el nombre.", yell = false } },
	ataques = { melee(200), { name = "combat", interval = 2000, chance = 30, type = COMBAT_PHYSICALDAMAGE, minDamage = -60, maxDamage = -180, range = 5, shootEffect = CONST_ANI_THROWINGKNIFE, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -10 } },
	botin = { { id = ORO, chance = 95000, maxCount = 110 } },
})
definir({
	nombre = "Lobo del Coto", descripcion = "un lobo del Coto Real", experiencia = 450, vida = 1450, velocidad = 130,
	outfit = { lookType = 716 }, eventos = { "ArdamarJauria" },
	voces = { interval = 7000, chance = 10, { text = "*aúlla entre los cipreses*", yell = false } },
	ataques = { melee(230) },
	elementos = { { type = COMBAT_ICEDAMAGE, percent = 15 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 85000, maxCount = 90 }, { id = COLLAR, chance = 20000 } },
})
definir({
	nombre = "Penitente del Conclave", descripcion = "un penitente del Cónclave", experiencia = 460, vida = 1600, velocidad = 105,
	outfit = { lookType = 553, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 114 }, eventos = { "ArdamarDiezmo" },
	voces = { interval = 6000, chance = 12, { text = "Tu nombre, para la luz.", yell = false }, { text = "La luz se paga.", yell = false } },
	ataques = { melee(200), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -80, maxDamage = -200, range = 5, shootEffect = CONST_ANI_DEATH, target = true } },
	elementos = { { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 95000, maxCount = 110 } },
})
definir({
	nombre = "Astado del Ocaso", descripcion = "un astado del ocaso", experiencia = 470, vida = 1900, velocidad = 100,
	outfit = { lookType = 1606 }, eventos = { "ArdamarCornada" }, armadura = 30, defensa = 26,
	voces = { interval = 8000, chance = 10, { text = "*rasca la corteza roja con las astas*", yell = false } },
	ataques = { melee(260) },
	elementos = { { type = COMBAT_EARTHDAMAGE, percent = 15 }, { type = COMBAT_FIREDAMAGE, percent = -15 } },
	botin = { { id = ORO, chance = 90000, maxCount = 100 } },
})
-- Arrabales, Coto, Colina y Catacumbas (82-90) ---------------------------------------------------------------------
definir({
	nombre = "Eco de Cortesano", descripcion = "el eco de un cortesano", experiencia = 480, vida = 1650, velocidad = 105,
	outfit = { lookType = 1268 }, raza = "undead", eventos = { "ArdamarRepeticion" },
	voces = { interval = 6000, chance = 12, { text = "Sí, señor Regente.", yell = false }, { text = "Siete contra cinco...", yell = false } },
	ataques = { melee(200), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -80, maxDamage = -210, range = 5, shootEffect = CONST_ANI_SUDDENDEATH, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 95000, maxCount = 110 }, { id = POLVO, chance = 6000 } },
})
definir({
	nombre = "Anima de Jurado", descripcion = "el ánima de un jurado", experiencia = 480, vida = 1700, velocidad = 100,
	outfit = { lookType = 560 }, raza = "undead", eventos = { "ArdamarVoto" },
	voces = { interval = 6000, chance = 12, { text = "Voto que sí.", yell = false }, { text = "Voto que no.", yell = false } },
	ataques = { melee(200), { name = "combat", interval = 2000, chance = 40, type = COMBAT_ICEDAMAGE, minDamage = -80, maxDamage = -220, range = 5, shootEffect = CONST_ANI_ICE, target = true } },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 25 }, { type = COMBAT_HOLYDAMAGE, percent = -25 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 95000, maxCount = 110 }, { id = POLVO, chance = 12000 } },
})
definir({
	nombre = "Estatua de la Avenida", descripcion = "una estatua de la Avenida", experiencia = 500, vida = 2400, velocidad = 80,
	outfit = { lookType = 345 }, raza = "undead", eventos = { "ArdamarPeana" }, armadura = 40, defensa = 32,
	voces = { interval = 8000, chance = 10, { text = "*la piedra cruje: alguien picó su nombre*", yell = false } },
	ataques = { melee(280) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 20 }, { type = COMBAT_EARTHDAMAGE, percent = 30 }, { type = COMBAT_ENERGYDAMAGE, percent = -15 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 120 } },
})
definir({
	nombre = "Guardian de las Catacumbas", descripcion = "un guardián de las Catacumbas", experiencia = 510, vida = 2300, velocidad = 100,
	outfit = { lookType = 1190 }, raza = "undead", eventos = { "ArdamarLosa" }, armadura = 36, defensa = 30,
	voces = { interval = 8000, chance = 10, { text = "*bate unas alas de lápida*", yell = false } },
	ataques = { melee(300) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_HOLYDAMAGE, percent = -20 } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 125 }, { id = POLVO, chance = 15000 } },
})
definir({
	nombre = "Caballero de la Regencia", descripcion = "un caballero de la Regencia", experiencia = 520, vida = 2500, velocidad = 105,
	outfit = { lookType = 1317, lookHead = 95, lookBody = 114, lookLegs = 79, lookFeet = 95 }, raza = "undead", eventos = { "ArdamarFormacion" }, armadura = 38, defensa = 32,
	voces = { interval = 7000, chance = 12, { text = "Por la Regencia.", yell = false }, { text = "Nadie sube al Palacio.", yell = false } },
	ataques = { melee(310) },
	elementos = { { type = COMBAT_PHYSICALDAMAGE, percent = 15 }, { type = COMBAT_DEATHDAMAGE, percent = -20 } },
	botin = { { id = ORO, chance = 100000, maxCount = 130 } },
})
-- la regla: el Alguacil de la Voz (sale a quien rompe un decreto, ardamar/decretos.lua)
definir({
	nombre = "Alguacil de la Voz", descripcion = "un alguacil de la Voz", experiencia = 300, vida = 2400, velocidad = 120,
	outfit = { lookType = 1223 }, raza = "undead", armadura = 30, defensa = 28,
	voces = { interval = 5000, chance = 15, { text = "En nombre de la Voz.", yell = false }, { text = "Señalado.", yell = false } },
	ataques = { melee(220) },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 60 } },
})
-- Jefes de mundo -----------------------------------------------------------------------------------------------------------
definir({
	nombre = "El Gran Chambelan", descripcion = "el Gran Chambelán de la Regencia", experiencia = 13000, vida = 41000, velocidad = 90,
	outfit = { lookType = 1221 }, jefe = true, defensa = 36, armadura = 36,
	eventos = { "ChambelanPensar", "ChambelanDanio", "ChambelanMuerte" },
	voces = { interval = 8000, chance = 15, { text = "¡Silencio en la sala! ¡Habla la Voz!", yell = true } },
	ataques = { melee(330), { name = "combat", interval = 2000, chance = 40, type = COMBAT_DEATHDAMAGE, minDamage = -120, maxDamage = -260, range = 6, shootEffect = CONST_ANI_SUDDENDEATH, target = true } },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 600 }, { id = POLVO, chance = 100000, maxCount = 2 }, { id = COLMILLO, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "El Primer Jurado", descripcion = "el Primer Jurado", experiencia = 7800, vida = 24000, velocidad = 80,
	outfit = { lookType = 1222 }, jefe = true, defensa = 32, armadura = 34,
	eventos = { "JuradoPensar", "JuradoMuerte" },
	voces = { interval = 8000, chance = 15, { text = "Siete contra cinco. Yo conté los votos.", yell = false } },
	ataques = { melee(300) },
	inmunidades = { { type = "paralyze", condition = true } },
	botin = { { id = ORO, chance = 100000, maxCount = 460 }, { id = POLVO, chance = 100000, maxCount = 2 } },
})
definir({
	nombre = "Ujier de la Regencia", descripcion = "un ujier que protege al Gran Chambelán", experiencia = 180, vida = 1800, velocidad = 0,
	outfit = { lookType = 1268 }, raza = "undead", ataques = {},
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
Ardamar.zona = zona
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
Ardamar.empujar = empujar

-- Jabalí: «Carga» en línea de 4 hacia su objetivo (aviso 1,5 s), cada 14 s
local carga = CreatureEvent("ArdamarCarga")
function carga.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 4 and toca(creature, "carga", 14000) and Cicatriz and Cicatriz.linea then
		decirM(creature, "*baja los colmillos y carga*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		Cicatriz.linea(creature, creature:getPosition(), dx, dy, 4, "carga:" .. creature:getId(), "MUEVETE", "Carga", 20, CONST_ME_GROUNDSHAKER)
	end
	return true
end
carga:register()
-- Salteador: «Zancadilla», aturde 1 s a su objetivo si está pegado, cada 14 s
local zancadilla = CreatureEvent("ArdamarZancadilla")
function zancadilla.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 and toca(creature, "zancadilla", 14000) then
		decirM(creature, "*mete el pie*", TALKTYPE_MONSTER_SAY)
		local id, tid = creature:getId(), t:getId()
		Avisos.anunciar({ encuentro = "zancadilla:" .. id, tipo = "DEFIENDETE", habilidad = "Zancadilla", ms = 1200, jugadores = { t } })
		addEvent(function()
			local m, pj = Creature(id), Player(tid)
			if m and pj and m:getPosition():getDistance(pj:getPosition()) <= 1 then
				doTargetCombatHealth(m, pj, COMBAT_PHYSICALDAMAGE, -70, -180, CONST_ME_STUN)
				aturdir(pj, 1000)
			end
		end, 1200)
	end
	return true
end
zancadilla:register()
-- Lobo del Coto: «Jauría», si hay otro lobo a ≤ 3, muerde a la vez: un 10 % más a su objetivo pegado, cada 12 s
local jauria = CreatureEvent("ArdamarJauria")
function jauria.onThink(creature)
	local t = creature:getTarget()
	if not (t and t:isPlayer()) or creature:getPosition():getDistance(t:getPosition()) > 1 or not toca(creature, "jauria", 12000) then return true end
	for _, c in ipairs(Game.getSpectators(creature:getPosition(), false, false, 3, 3, 3, 3)) do
		if c:getId() ~= creature:getId() and c:isMonster() and c:getName() == "Lobo del Coto" then
			decirM(creature, "*la jauría muerde a la vez*", TALKTYPE_MONSTER_SAY)
			local d = math.floor(t:getMaxHealth() * 0.10)
			doTargetCombatHealth(creature, t, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_DRAWBLOOD)
			break
		end
	end
	return true
end
jauria:register()
-- Penitente del Cónclave: «Diezmo», silencia 2 s a quien esté a ≤ 1 (aviso 1,5 s; si recibe un golpe durante el aviso, se
-- interrumpe). Cada 15 s
local cobrando = {}
local diezmo = CreatureEvent("ArdamarDiezmo")
function diezmo.onThink(creature)
	if not creature:getTarget() or not toca(creature, "diezmo", 15000) then return true end
	local id = creature:getId()
	cobrando[id] = creature:getHealth()
	decirM(creature, "*escribe un nombre en el aire*", TALKTYPE_MONSTER_SAY)
	Avisos.anunciar({ encuentro = "diezmo:" .. id, tipo = "INTERRUMPE", habilidad = "Diezmo del Cónclave", ms = 1500, jugadores = jugadoresCerca(creature:getPosition(), 6) })
	addEvent(function()
		local m = Creature(id)
		local antes = cobrando[id]
		cobrando[id] = nil
		if not m then return end
		if antes and m:getHealth() < antes then decirM(m, "*el nombre se borra*", TALKTYPE_MONSTER_SAY); return end
		for _, pj in ipairs(jugadoresCerca(m:getPosition(), 1)) do silenciar(pj, 2000, "El Penitente apunta tu nombre: no puedes lanzar hechizos.") end
	end, 1500)
	return true
end
diezmo:register()
-- Astado del Ocaso: «Cornada», empuja 2 casillas a su objetivo y le quita un 10 %, cada 12 s
local cornada = CreatureEvent("ArdamarCornada")
function cornada.onThink(creature)
	local t = creature:getTarget()
	if t and t:isPlayer() and creature:getPosition():getDistance(t:getPosition()) <= 1 and toca(creature, "cornada", 12000) then
		decirM(creature, "*embiste con las astas*", TALKTYPE_MONSTER_SAY)
		local dx, dy = dirHacia(creature:getPosition(), t:getPosition())
		local d = math.floor(t:getMaxHealth() * 0.10)
		doTargetCombatHealth(creature, t, COMBAT_PHYSICALDAMAGE, -d, -d, CONST_ME_POFF)
		empujar(t, dx, dy, 2)
	end
	return true
end
cornada:register()
-- Eco de Cortesano: «Repetición», marca su casilla (aviso 1,8 s) y la repite 3 s después en el mismo sitio, cada 15 s
local repeticion = CreatureEvent("ArdamarRepeticion")
function repeticion.onThink(creature)
	if creature:getTarget() and toca(creature, "repeticion", 15000) then
		decirM(creature, "*repite lo último que oyó*", TALKTYPE_MONSTER_SAY)
		local centro = creature:getPosition()
		zona(creature, centro, 1, 1800, "Repetición", "MUEVETE", 16, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA)
		local id = creature:getId()
		addEvent(function() local m = Creature(id); if m then zona(m, centro, 1, 1200, "Eco", "MUEVETE", 16, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA) end end, 3000)
	end
	return true
end
repeticion:register()
-- Ánima de Jurado: «Voto» 3 × 3 a su alrededor (aviso 1,8 s), cada 15 s
local voto = CreatureEvent("ArdamarVoto")
function voto.onThink(creature)
	if creature:getTarget() and toca(creature, "voto", 15000) then
		decirM(creature, "*levanta la mano para votar*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Voto", "MUEVETE", 20, COMBAT_ICEDAMAGE, CONST_ME_ICEAREA)
	end
	return true
end
voto:register()
-- Estatua de la Avenida: «Peana», recibe un 30 % menos de daño si no se ha movido en 4 s
local quieta = {}
local peana = CreatureEvent("ArdamarPeana")
function peana.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then return primaryDamage, primaryType, secondaryDamage, secondaryType end
	local id, p = creature:getId(), creature:getPosition()
	local q = quieta[id]
	if not q or q.pos ~= p then quieta[id] = { pos = p, desde = systemTime() }; return primaryDamage, primaryType, secondaryDamage, secondaryType end
	if systemTime() - q.desde >= 4000 then
		if math.random(5) == 1 then p:sendMagicEffect(CONST_ME_BLOCKHIT) end
		return math.floor(primaryDamage * 0.7), primaryType, math.floor(secondaryDamage * 0.7), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
peana:register()
-- Guardián de las Catacumbas: «Losa» 3 × 3 (aviso 1,8 s), cada 16 s
local losa = CreatureEvent("ArdamarLosa")
function losa.onThink(creature)
	if creature:getTarget() and toca(creature, "losa", 16000) then
		decirM(creature, "*levanta una losa con las alas*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 1, 1800, "Losa", "MUEVETE", 22, COMBAT_PHYSICALDAMAGE, CONST_ME_GROUNDSHAKER)
	end
	return true
end
losa:register()
-- Caballero de la Regencia: «Formación», recibe un 25 % menos de daño si hay otro caballero a ≤ 3
local formacion = CreatureEvent("ArdamarFormacion")
function formacion.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING then return primaryDamage, primaryType, secondaryDamage, secondaryType end
	for _, c in ipairs(Game.getSpectators(creature:getPosition(), false, false, 3, 3, 3, 3)) do
		if c:getId() ~= creature:getId() and c:isMonster() and c:getName():find("^Caballero") then
			if math.random(5) == 1 then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT) end
			return math.floor(primaryDamage * 0.75), primaryType, math.floor(secondaryDamage * 0.75), secondaryType
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
formacion:register()
-- la regla de la región: en el decreto de Luto, quien golpea a un monstruo de Ardamar comete falta (ardamar/decretos.lua)
local ley = CreatureEvent("ArdamarLey")
function ley.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isPlayer() and Ardamar.decreto and Ardamar.decreto() == "luto" and Ardamar.falta then
		Ardamar.falta(attacker, "golpeaste en Luto")
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
ley:register()

-- ── Jefes por reloj: solo si la casilla existe (mapa publicado) ─────────────────────────────────────────────────────────
local function sitio(clave)
	local p = ArdamarPlano and ArdamarPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local relojes = {
	chambelan = { nombre = "El Gran Chambelan", cada = 45 * 60, id = nil, proxima = 0,
		aviso = "En la Plaza de las Proclamas, los atriles callan a la vez: el Gran Chambelán ha vuelto a abrir la audiencia." },
	jurado = { nombre = "El Primer Jurado", cada = 30 * 60, id = nil, proxima = 0 },
}
local function morir(clave)
	local r = relojes[clave]
	r.id, r.proxima = nil, os.time() + r.cada
	return true
end
-- El Gran Chambelán (S13): «Protocolo» en cruz de 4 (aviso 2 s) cada 14 s; al 50 %, dos Ujieres que lo hacen inmune mientras
-- vivan
local chambelan = {}
local chp = CreatureEvent("ChambelanPensar")
function chp.onThink(creature)
	local id, t = creature:getId(), systemTime()
	local s = chambelan[id] or { protocolo = t + 6000, ujieres = {} }
	chambelan[id] = s
	if not s.mitad and creature:getHealth() <= creature:getMaxHealth() * 0.5 then
		s.mitad = true
		decirM(creature, "¡Ujieres! ¡Que nadie se acerque a la Voz!", TALKTYPE_MONSTER_YELL)
		local p = creature:getPosition()
		for _, d in ipairs({ { -4, 0 }, { 4, 0 } }) do
			local m = Game.createMonster("Ujier de la Regencia", Position(p.x + d[1], p.y + d[2], p.z), false, true)
			if m then s.ujieres[#s.ujieres + 1] = m:getId() end
		end
		for _, pj in ipairs(jugadoresCerca(p, 10)) do pj:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Los Ujieres protegen al Chambelán: mientras vivan no se le puede herir.")) end
	end
	if creature:getTarget() and t >= s.protocolo then
		s.protocolo = t + 14000
		decirM(creature, "*golpea el suelo con la vara: protocolo*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 4, 2000, "Protocolo", "MUEVETE", 22, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, nil, "cruz")
	end
	return true
end
chp:register()
local chd = CreatureEvent("ChambelanDanio")
function chd.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local s = chambelan[creature:getId()]
	if primaryType ~= COMBAT_HEALING and s and s.mitad then
		for _, uid in ipairs(s.ujieres) do
			if Creature(uid) then creature:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT); return 0, primaryType, 0, secondaryType end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
chd:register()
local chm = CreatureEvent("ChambelanMuerte")
function chm.onDeath(creature)
	local s = chambelan[creature:getId()]
	for _, uid in ipairs(s and s.ujieres or {}) do local u = Creature(uid); if u then u:remove() end end
	chambelan[creature:getId()] = nil
	return morir("chambelan")
end
chm:register()
-- El Primer Jurado (T7): «Sentencia» en anillo a 2-3 (aviso 2 s) cada 12 s: hay que pegarse a él o alejarse
local jpe = CreatureEvent("JuradoPensar")
function jpe.onThink(creature)
	if creature:getTarget() and toca(creature, "sentencia", 12000) then
		decirM(creature, "*dicta sentencia*", TALKTYPE_MONSTER_SAY)
		zona(creature, creature:getPosition(), 3, 2000, "Sentencia", "MUEVETE", 25, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, nil, "anillo")
	end
	return true
end
jpe:register()
local jpm = CreatureEvent("JuradoMuerte")
function jpm.onDeath(creature)
	for _, p in ipairs(jugadoresCerca(creature:getPosition(), 10)) do
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El Primer Jurado cae sobre su sarcófago. Dentro, alguien guardó un voto que no se contó."))
	end
	return morir("jurado")
end
jpm:register()
local reloj = GlobalEvent("ArdamarJefesReloj")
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
