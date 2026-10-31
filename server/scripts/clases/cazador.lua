-- Cazador (vocación 3): daño a distancia con arco y un lobo que lo acompaña. Las flechas se gastan (van en la
-- ranura de munición; Maren las vende y Carpintería las fabrica).
-- Los id de hechizo reutilizan los de Tibia solo para que el cliente muestre icono y tiempo de espera.
-- Diseño: vault OT-MMO/area-1-10 (decisiones del 21-oct: cazador con mascota, lobo, flechas que se gastan).
-- Identidad frente al Gunslinger (31-oct, vault OT-MMO/clases/cazador.md): CONSTANCIA Y CONTROL. Daño parejo y paciente
-- desde más lejos (+1 de alcance con sus arcos, scripts/generar-items.py), trampas que sujetan y envenenan el suelo
-- (Trampa de Lazo, Trampa de Veneno), la Marca para el grupo y el Paso del Rastreador para recolocarse.

local LOBO = "Lobo Companero"

local function loboDe(player)
	for _, s in ipairs(player:getSummons()) do
		if s:getName() == LOBO then
			return s
		end
	end
	return nil
end

-- Modos de la mascota, como en WoW (pedido del 22-oct): 0 defensivo (por defecto: ataca lo que atacas y a quien te ataque
-- a ti o al lobo), 1 pasivo (no ataca y te sigue; lo hace el motor con monster:setSummonPassive), 2 agresivo (ataca a
-- cualquier enemigo cercano). El cliente (modules/game_mascota) lo cambia por el opcode 114 «M|n» y recibe «E|modo|lobo».
-- Vale para cualquier mascota cuyo nombre esté en Mascota.NOMBRES (el lobo aquí; los demonios en clases/brujo.lua).
Mascota = Mascota or {}
Mascota.OPCODE, Mascota.ST = 114, 47220
Mascota.NOMBRES = Mascota.NOMBRES or {}
Mascota.NOMBRES[LOBO] = true

local function mascotaDe(player)
	for _, s in ipairs(player:getSummons()) do
		if Mascota.NOMBRES[s:getName()] then
			return s
		end
	end
end
local MODOS = { [0] = "Defensivo", [1] = "Pasivo", [2] = "Agresivo" }

local function modoDe(player)
	local m = player:getStorageValue(Mascota.ST)
	return MODOS[m] and m or 0
end

local function avisarMascota(player)
	player:sendExtendedOpcode(Mascota.OPCODE, ("E|%d|%d"):format(modoDe(player), mascotaDe(player) and 1 or 0))
end

function Mascota.aplicar(player, lobo)
	lobo = lobo or mascotaDe(player)
	if lobo and lobo.setSummonPassive then -- el binario viejo no lo tiene: entonces el pasivo no hace nada
		lobo:setSummonPassive(modoDe(player) == 1)
	end
	avisarMascota(player)
end

-- Disparo Certero: flecha potente a un objetivo a distancia. No gasta flecha (es una habilidad, no el arco).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_HITAREA)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, 101) -- OTSP «Flecha de plumas rojas» (arte/otsp/seleccion.json; antes CONST_ANI_SIMPLEARROW)

	function onGetFormulaValuesDisparo(player, level, maglevel) -- talentos: Ojo del Rastreador, Puntas Afiladas
		local m = Talentos.mult(player, "ojo_del_rastreador", 0.03) * Talentos.mult(player, "puntas_afiladas", 0.04)
		return -(14 + level * 2) * m, -(24 + level * 3) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesDisparo")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if creature:isPlayer() and Maestro and Maestro.mejora(creature, "Disparo Certero") then
			return Cazador.granDisparo(creature, variant) -- ya sabe Gran Disparo Certero (al final del archivo)
		end
		if creature:isPlayer() and not Cazador.enAlcance(creature, Creature(variant:getNumber()), 6) then
			return false -- alcance 6 (+2 con Ojo de Halcón): el hechizo se registra con 8
		end
		local ok = false
		local extra = creature:isPlayer() and Talentos.critTrasTiro and Talentos.critTrasTiro(creature) or 0 -- Sangre Fría
		Talentos.conCritico(creature, extra, function()
			ok = combat:execute(creature, variant)
		end)
		if ok and creature:isPlayer() then -- Puntería Serena: 15/30/45 % menos maná
			Talentos.devolverMana(creature, 10 * 0.15 * Talentos.rango(creature, "punteria_serena"))
			Cazador.rodilla(creature, Creature(variant:getNumber()))
		end
		return ok
	end
	spell:name("Disparo Certero")
	spell:words("disparo certero")
	spell:group("attack")
	spell:vocation("cazador;true")
	spell:id(111)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(10)
	spell:range(8) -- 6 + Ojo de Halcón (Cazador.enAlcance)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:needWeapon(false)
	spell:register()
end

-- Lluvia de Flechas: área 3×3 sobre el objetivo y lo ralentiza 3 s. Tiene carga de 1,5 s.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_GROUNDSHAKER)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ARROW)
	combat:setArea(createCombatArea(AREA_SQUARE1X1))

	local lento = Condition(CONDITION_PARALYZE)
	lento:setParameter(CONDITION_PARAM_TICKS, 3000)
	lento:setFormula(-0.4, 0, -0.4, 0)
	combat:addCondition(lento)

	-- Lluvia Densa (Puntería, fila 3): +10/20/30 % y con 3 puntos cubre 5×5 (combatGrande)
	local combatGrande = Combat()
	combatGrande:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combatGrande:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_GROUNDSHAKER)
	combatGrande:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ARROW)
	combatGrande:setArea(createCombatArea({ { 1, 1, 1, 1, 1 }, { 1, 1, 1, 1, 1 }, { 1, 1, 3, 1, 1 }, { 1, 1, 1, 1, 1 }, { 1, 1, 1, 1, 1 } }))
	combatGrande:addCondition(lento)

	function onGetFormulaValuesLluvia(player, level, maglevel)
		local m = Talentos.mult(player, "ojo_del_rastreador", 0.03) * Talentos.mult(player, "lluvia_densa", 0.10)
		return -(8 + level * 2) * m, -(15 + level * 3) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesLluvia")
	function onGetFormulaValuesLluviaGrande(player, level, maglevel) -- Canary quita la global al cargarla: una por combate
		local m = Talentos.mult(player, "ojo_del_rastreador", 0.03) * Talentos.mult(player, "lluvia_densa", 0.10)
		return -(8 + level * 2) * m, -(15 + level * 3) * m
	end
	combatGrande:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesLluviaGrande")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		local target = creature:getTarget()
		if not player or not target then
			return combat:execute(creature, variant)
		end
		if not Cazador.enAlcance(player, target, 6) then
			return false -- alcance 6 (+2 con Ojo de Halcón): el hechizo se registra con 8
		end
		local targetId = target:getId()
		return Lanzamiento.iniciar(player, 124, 30, "Lluvia de Flechas", 1500, function(p)
			local t = Creature(targetId)
			if t then
				local c = Talentos.rango(p, "lluvia_densa") >= 3 and combatGrande or combat
				c:execute(p, Variant(t:getPosition()))
			end
		end)
	end
	spell:name("Lluvia de Flechas")
	spell:words("lluvia de flechas")
	spell:group("attack")
	spell:vocation("cazador;true")
	spell:id(124)
	spell:cooldown(10 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(30)
	spell:range(8) -- 6 + Ojo de Halcón (Cazador.enAlcance)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:register()
end

-- Llamar al Lobo: aparece el lobo compañero (uno solo). Si ya está contigo, lo cura un 40 % y lo trae a tu lado.
-- Vida y daño crecen con el nivel del Cazador (ver Cazador.ajustarLobo).
Cazador = {}

local OSO = "Oso Compa\241ero" -- Llamada del Oso (Bestias, fila 4); nombre nuevo, ya con ñ
function Cazador.esLobo(n) return n == LOBO end
function Cazador.esOso(n) return n == OSO end
function Cazador.esBestia(n) return n == LOBO or n == OSO end

-- Tiro a la Rodilla (Puntería, fila 3): Disparo Certero (y el Gran) frena un 15/30/45 % 3 s.
function Cazador.rodilla(p, t)
	local r = Talentos.rango(p, "tiro_a_la_rodilla")
	if r > 0 and t and t:getHealth() > 0 then
		Control.lento(t, 3000, 0.15 * r)
	end
end

-- El melee del lobo es fijo en su tipo: amenaza.lua lo escala con esto al golpear (nivel 10 ≈ ×2,1) y suma la
-- amenaza al Cazador.
function Cazador.factorLobo(amo)
	return (1 + amo:getLevel() / 9) * Talentos.mult(amo, "colmillos_afilados", 0.04)
end

-- Mordisco de las bestias (31-oct). Antes era el melee del motor (6-16 el lobo, 8-18 el oso), que la armadura del
-- objetivo resta ANTES de que amenaza.lua lo escale con el nivel del amo: contra armadura 15 o más (los monstruos desde
-- el nivel 30) el lobo no hacía nada. Ahora muerde por script cada 2 s si está al lado de su objetivo, y la armadura se
-- resta DESPUÉS de escalar, como a cualquier golpe de un jugador: final = crudo × factor - armadura.
local MORDISCO = { [LOBO] = { 6, 16 }, [OSO] = { 8, 18 } }
local ultimoMordisco = {} -- [summonId] = ms
function Cazador.morder(bestia, amo)
	local d = MORDISCO[bestia:getName()]
	local t = d and bestia:getTarget()
	if not t or t:getHealth() <= 0 or (ultimoMordisco[bestia:getId()] or 0) + 2000 > systemTime() then
		return
	end
	local a, b = bestia:getPosition(), t:getPosition()
	if a.z ~= b.z or math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) > 1 then
		return
	end
	ultimoMordisco[bestia:getId()] = systemTime()
	local armadura = t:isMonster() and t:getType():armor() or 0
	local bloqueo = armadura > 3 and math.random(math.floor(armadura / 2), armadura - (armadura % 2 + 1)) or (armadura > 0 and 1 or 0)
	local f = math.max(1, Cazador.factorLobo(amo)) -- amenaza.lua multiplica por esto: se le quita aquí la armadura escalada
	local crudo = math.max(0, math.random(d[1], d[2]) - bloqueo / f)
	if crudo >= 1 then
		doTargetCombatHealth(bestia, t, COMBAT_PHYSICALDAMAGE, -math.floor(crudo), -math.floor(crudo), CONST_ME_BITE, ORIGIN_MELEE)
	else
		b:sendMagicEffect(CONST_ME_BLOCKHIT)
	end
end

function Cazador.ajustarLobo(lobo, player)
	local vida = math.floor((60 + player:getLevel() * 12) * Talentos.mult(player, "pelaje_grueso", 0.06))
	lobo:setMaxHealth(vida)
	lobo:addHealth(vida)
end

do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return false
		end
		local lobo = loboDe(player)
		if lobo then
			lobo:addHealth(math.floor(lobo:getMaxHealth() * 0.4 * Talentos.mult(player, "lazos_de_sangre", 0.15)))
			Talentos.acortarEspera(player, 194, 20000 - 2000 * Talentos.rango(player, "lazos_de_sangre"))
			if lobo:getPosition():getDistance(player:getPosition()) > 2 then
				lobo:teleportTo(player:getPosition(), true)
			end
			lobo:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			return true
		end
		local tile = Tile(player:getPosition())
		if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
			player:sendCancelMessage(Cine.limpio("El lobo no entra en una zona protegida: llámalo fuera."))
			return false
		end
		lobo = Game.createMonster(LOBO, player:getPosition(), true, false, player)
		if not lobo then
			player:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		Cazador.ajustarLobo(lobo, player)
		lobo:registerEvent("CazadorBestia")
		Mascota.aplicar(player, lobo)
		Talentos.acortarEspera(player, 194, 20000 - 2000 * Talentos.rango(player, "lazos_de_sangre"))
		lobo:changeSpeed(math.max(player:getSpeed() - lobo:getBaseSpeed(), 0))
		lobo:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end
	spell:name("Llamar al Lobo")
	spell:words("llamar lobo")
	spell:group("support")
	spell:vocation("cazador;true")
	spell:id(194)
	spell:cooldown(20 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(40)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:register()
end

-- Flechas del arco: el motor solo las busca en el CARCAJ de la mano derecha (Player::getQuiverAmmoOfType; con
-- enablePlayerPutItemInAmmoSlot = false no caben en la ranura de munición). Antes del 31-oct Tiro Tensado, Recuperar
-- Flechas y Crear Flechas miraban la ranura de munición, que siempre está vacía: Tiro Tensado no salía nunca.
function Cazador.carcaj(p)
	local q = p:getSlotItem(CONST_SLOT_RIGHT)
	if q and q:isContainer() and ItemType(q:getId()):isQuiver() then
		return q
	end
end

-- La pila de munición que dispara el arco (la de la ranura de munición, si alguna vez la hay, o la primera del carcaj).
function Cazador.flechaCargada(p)
	local a = p:getSlotItem(CONST_SLOT_AMMO)
	if a and ItemType(a:getId()):getWeaponType() == WEAPON_AMMO then
		return a
	end
	local q = Cazador.carcaj(p)
	for i = 0, q and q:getSize() - 1 or -1 do
		local it = q:getItem(i)
		if it and ItemType(it:getId()):getWeaponType() == WEAPON_AMMO then
			return it
		end
	end
end

-- Crear Flechas: 30 flechas desde nivel 1 para que el Cazador no se quede sin munición (pedido del 22-oct). Van al
-- carcaj (31-oct) si lo lleva; si no, a la mochila.
do
	local FLECHA, N = 3447, 30
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return false
		end
		local carcaj = Cazador.carcaj(player)
		if carcaj and carcaj:addItem(FLECHA, N) then
			-- al carcaj (se junta con la pila que ya hubiera)
		elseif not player:addItem(FLECHA, N, false) then
			player:sendCancelMessage(Cine.limpio("No te caben más flechas."))
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return true
	end
	spell:name("Crear Flechas")
	spell:words("crear flechas")
	spell:group("support")
	spell:vocation("cazador;true")
	spell:id(211)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(40)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:register()
end

-- El lobo compañero: un monstruo invocado (sigue al Cazador y ataca a su objetivo). Daño según el nivel del amo.
do
	local mType = Game.createMonsterType(LOBO)
	mType:register({
		description = "un lobo companero",
		experience = 0,
		outfit = { lookType = 27 },
		health = 100,
		maxHealth = 100,
		race = "blood",
		corpse = 5968,
		speed = 110,
		manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 },
		strategiesTarget = { nearest = 100 },
		flags = {
			summonable = true, attackable = true, hostile = true, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = false, canPushCreatures = false,
			staticAttackChance = 90, targetDistance = 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = true, canWalkOnFire = true, canWalkOnPoison = true,
		},
		light = { level = 0, color = 0 },
		voices = { interval = 8000, chance = 8, { text = "Grrr...", yell = false } },
		loot = {},
		attacks = {}, -- muerde por script (Cazador.morder): el melee del motor lo paraba la armadura
		defenses = { defense = 8, armor = 6 },
		elements = {},
		immunities = {},
		events = {},
	})
end

-- Modos de la mascota: el cliente los cambia y cada medio segundo el lobo defensivo o agresivo busca a quién morder si
-- no tiene objetivo y el amo tampoco (si el amo ataca, el motor ya hace que el lobo lo siga).
do
	local op = CreatureEvent("MascotaOpcode")
	function op.onExtendedOpcode(player, opcode, buffer)
		if opcode ~= Mascota.OPCODE then
			return
		end
		local n = tonumber(buffer:match("^M|(%d)$") or "")
		if n and MODOS[n] then
			player:setStorageValue(Mascota.ST, n)
			Mascota.aplicar(player)
			player:sendTextMessage(MESSAGE_STATUS, "Lobo: " .. MODOS[n] .. ".")
		elseif buffer == "P" then
			avisarMascota(player)
		end
	end
	op:register()

	local entrar = CreatureEvent("MascotaLogin")
	function entrar.onLogin(player)
		player:registerEvent("MascotaOpcode")
		return true
	end
	entrar:register()

	local conLobo = {} -- [playerId] = true si el cliente ya sabe que hay lobo
	local repaso = GlobalEvent("MascotaRepaso")
	function repaso.onThink(interval)
		for _, p in ipairs(Game.getPlayers()) do
			local lobo = mascotaDe(p)
			if (conLobo[p:getId()] or false) ~= (lobo ~= nil) then
				conLobo[p:getId()] = lobo ~= nil or nil
				avisarMascota(p)
			end
			for _, s in ipairs(p:getSummons()) do -- las bestias del Cazador muerden por script (Cazador.morder)
				if Cazador.esBestia(s:getName()) then
					Cazador.morder(s, p)
				end
			end
			local modo = lobo and modoDe(p)
			if lobo and modo ~= 1 and not lobo:getTarget() and not p:getTarget() then
				local pos, mejor, dist = lobo:getPosition(), nil, 99
				for _, c in ipairs(Game.getSpectators(pos, false, false, 7, 7, 5, 5)) do
					if c:isMonster() and not c:getMaster() then
						local t = c:getTarget()
						if modo == 2 or (t and (t:getId() == p:getId() or t:getId() == lobo:getId())) then
							local d = pos:getDistance(c:getPosition())
							if d < dist then
								mejor, dist = c, d
							end
						end
					end
				end
				if mejor then
					lobo:selectTarget(mejor)
				end
			end
		end
		return true
	end
	repaso:interval(500)
	repaso:register()
end

-- Hechizos de clase de nivel 15-100 (tanda del 23-oct; diseño: vault OT-MMO/clases/hechizos-por-nivel.md). Se aprenden
-- con el maestro de clase (needLearn; precios en maestro_precios.lua). Todo a distancia, marcas y control.
-- Ids 233-241 (cliente: gamelib/spells.lua). Control.* en clases/control.lua.

-- Ojo de Halcón (239): +2 de alcance a los hechizos de arco del Cazador durante 15 s. Los hechizos se registran con el
-- alcance + 2 y se comprueba aquí el de verdad (el motor solo sabe un alcance fijo por hechizo).
local ojo = {} -- [playerId] = hasta (ms)
function Cazador.alcanceExtra(player)
	local h = ojo[player:getId()]
	return h and systemTime() < h and 2 or 0
end

function Cazador.enAlcance(player, t, base)
	if not t then
		return false
	end
	if player:getPosition():getDistance(t:getPosition()) > base + Cazador.alcanceExtra(player) then
		player:sendCancelMessage(RETURNVALUE_TOOFARAWAY)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	return true
end

local function regC(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo or "attack")
	spell:vocation("cazador;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel)
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.alcance then
		spell:range(d.alcance + 2) -- + Ojo de Halcón; el alcance real lo mira Cazador.enAlcance
		spell:needTarget(true)
		spell:blockWalls(true)
		spell:needWeapon(false)
	end
	if d.solo then
		spell:isSelfTarget(true)
		spell:isAggressive(false)
	end
	spell:register()
end

local function objetivoC(variant)
	local n = variant and variant:getNumber()
	return n and n > 0 and Creature(n) or nil
end

-- Flecha física del Cazador a t (cuenta como suya para amenaza, talentos y marcas).
local function flecha(player, t, min, max, anim, efecto)
	player:getPosition():sendDistanceEffect(t:getPosition(), anim or 101)
	doTargetCombatHealth(player, t, COMBAT_PHYSICALDAMAGE, -math.floor(min), -math.floor(max), efecto or CONST_ME_HITAREA)
end
Cazador.flecha = flecha

-- 233 Salto Atrás (nv 15): retrocedes hasta 3 casillas, lejos de tu objetivo (o de espaldas a donde miras).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pos, t = creature:getPosition(), creature:getTarget()
		local sx, sy
		if t and t:getPosition().z == pos.z and t:getPosition():getDistance(pos) > 0 then
			local tp = t:getPosition()
			sx, sy = (pos.x > tp.x and 1) or (pos.x < tp.x and -1) or 0, (pos.y > tp.y and 1) or (pos.y < tp.y and -1) or 0
		else
			local frente = Position(pos.x, pos.y, pos.z)
			frente:getNextPosition(creature:getDirection())
			sx, sy = pos.x - frente.x, pos.y - frente.y
		end
		local destino
		for i = 1, 3 do
			local p = Position(pos.x + sx * i, pos.y + sy * i, pos.z)
			if not Control.libre(creature, p) then
				break
			end
			destino = p
		end
		if not destino then
			creature:sendCancelMessage("No tienes sitio detr\225s.")
			pos:sendMagicEffect(CONST_ME_POFF)
			return false
		end
		pos:sendMagicEffect(CONST_ME_POFF)
		creature:teleportTo(destino, false)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end
	regC(spell, { nombre = "Salto Atr\225s", palabras = "salto atras", grupo = "support", id = 233, nivel = 15, espera = 12, mana = 15, solo = true })
end

-- 234 Marca del Cazador (nv 20 ✦): el objetivo recibe un 15 % más de daño de todos durante 10 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		if not Cazador.enAlcance(creature, t, 7) then
			return false
		end
		Control.marcar(t, "cazador", 10000, 1.15)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_SNIPERARROW)
		t:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS)
		return true
	end
	regC(spell, { nombre = "Marca del Cazador", palabras = "marca del cazador", grupo = "support", id = 234, nivel = 20, espera = 15, mana = 15, alcance = 7 })
end

-- 235 Disparo Conmocionante (nv 25): daño y ralentiza al objetivo a la mitad 4 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		if not Cazador.enAlcance(creature, t, 6) then
			return false
		end
		local l = creature:getLevel()
		flecha(creature, t, 10 + l * 1.6, 18 + l * 2.4, CONST_ANI_ONYXARROW, CONST_ME_STUN)
		if t:getHealth() > 0 then
			Control.lento(t, 4000, 0.5)
		end
		return true
	end
	regC(spell, { nombre = "Disparo Conmocionante", palabras = "disparo conmocionante", id = 235, nivel = 25, espera = 10, mana = 20, alcance = 6 })
end

-- 236 Gran Disparo Certero (nv 30): reemplaza a Disparo Certero (más daño, mismo coste y espera). La palabra vieja
-- lanzada por quien sabe este hace lo mismo (maestro.lua).
function Cazador.granDisparo(creature, variant)
	local t = objetivoC(variant)
	if not Cazador.enAlcance(creature, t, 6) then
		return false
	end
	local l = creature:getLevel()
	local m = Talentos.mult(creature, "ojo_del_rastreador", 0.03) * Talentos.mult(creature, "puntas_afiladas", 0.04)
	local extra = creature:isPlayer() and Talentos.critTrasTiro and Talentos.critTrasTiro(creature) or 0 -- Sangre Fría
	Talentos.conCritico(creature, extra, function()
		flecha(creature, t, (20 + l * 2.8) * m, (34 + l * 4) * m, 101, CONST_ME_HITAREA)
	end)
	if creature:isPlayer() then
		Cazador.rodilla(creature, t)
		Talentos.devolverMana(creature, 15 * 0.15 * Talentos.rango(creature, "punteria_serena"))
		Control.espera(creature, 111, 2000)
		Control.espera(creature, 236, 2000)
	end
	return true
end
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return Cazador.granDisparo(creature, variant)
	end
	regC(spell, { nombre = "Gran Disparo Certero", palabras = "gran disparo certero", id = 236, nivel = 30, espera = 2, mana = 15, alcance = 6 })
end

-- 237 Disparo Múltiple (nv 40 ✦): una flecha al objetivo y otra a cada uno de los 2 enemigos más cercanos a ti.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		local base = 6 + Cazador.alcanceExtra(creature)
		if not Cazador.enAlcance(creature, t, 6) then
			return false
		end
		local l, pos = creature:getLevel(), creature:getPosition()
		local blancos, usados = { t }, { [t:getId()] = true }
		for _, m in ipairs(Control.enemigos(pos, base, usados)) do
			if #blancos >= 3 then
				break
			end
			if pos:isSightClear(m:getPosition()) then
				blancos[#blancos + 1] = m
			end
		end
		for _, b in ipairs(blancos) do
			flecha(creature, b, 12 + l * 2, 20 + l * 3, CONST_ANI_ARROW)
		end
		return true
	end
	regC(spell, { nombre = "Disparo M\250ltiple", palabras = "disparo multiple", id = 237, nivel = 40, espera = 8, mana = 30, alcance = 6 })
end

-- 238 Flecha Envenenada (nv 50): daño y veneno: 5 golpes, uno cada 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		if not Cazador.enAlcance(creature, t, 6) then
			return false
		end
		local l = creature:getLevel()
		flecha(creature, t, 8 + l, 14 + l * 1.5, CONST_ANI_POISONARROW, CONST_ME_HITBYPOISON)
		if t:getHealth() > 0 then
			local c = Condition(CONDITION_POISON, CONDITIONID_COMBAT)
			c:setParameter(CONDITION_PARAM_SUBID, 4962)
			c:setParameter(CONDITION_PARAM_OWNER, creature:getId())
			c:setParameter(CONDITION_PARAM_DELAYED, true)
			c:addDamage(5, 2000, -math.floor(3 + l * 0.6))
			t:addCondition(c)
		end
		return true
	end
	regC(spell, { nombre = "Flecha Envenenada", palabras = "flecha envenenada", id = 238, nivel = 50, espera = 10, mana = 25, alcance = 6 })
end

-- 239 Ojo de Halcón (nv 60 ✦): +2 de alcance a tus hechizos de arco durante 15 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		ojo[creature:getId()] = systemTime() + 15000
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return true
	end
	regC(spell, { nombre = "Ojo de Halc\243n", palabras = "ojo de halcon", grupo = "support", id = 239, nivel = 60, espera = 60, mana = 30, solo = true })
end

-- 240 Andanada (nv 80): 5 flechas seguidas al mismo objetivo (una cada 0,4 s), cada una al 60 % de Disparo Certero.
-- Si el objetivo muere o se aleja, las que faltan no salen.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		if not Cazador.enAlcance(creature, t, 6) then
			return false
		end
		local pid, tid = creature:getId(), t:getId()
		for i = 0, 4 do
			addEvent(function()
				local p, ob = Player(pid), Creature(tid)
				if not p or not ob or ob:getHealth() <= 0 then
					return
				end
				local d = p:getPosition():getDistance(ob:getPosition())
				if d > 6 + Cazador.alcanceExtra(p) or not p:getPosition():isSightClear(ob:getPosition()) then
					return
				end
				local l = p:getLevel()
				flecha(p, ob, (14 + l * 2) * 0.6, (24 + l * 3) * 0.6, CONST_ANI_ARROW)
			end, i * 400)
		end
		return true
	end
	regC(spell, { nombre = "Andanada", palabras = "andanada", id = 240, nivel = 80, espera = 25, mana = 50, alcance = 6 })
end

-- 241 Flecha del Último Faro (nv 100 ✦): 2 s de carga y una flecha que atraviesa 8 casillas en línea hacia el objetivo:
-- gran daño a todos los enemigos de la línea.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		local t = objetivoC(variant)
		if not player or not Cazador.enAlcance(player, t, 7) then
			return false
		end
		local destino = t:getPosition()
		return Lanzamiento.iniciar(player, 241, 80, "Flecha del \218ltimo Faro", 2000, function(p)
			local desde = p:getPosition()
			local linea = Control.linea(desde, destino, 8)
			if #linea == 0 then
				return
			end
			desde:sendDistanceEffect(linea[#linea], CONST_ANI_BURSTARROW)
			local l = p:getLevel()
			for _, c in ipairs(linea) do
				local tile = Tile(c)
				if tile then
					c:sendMagicEffect(CONST_ME_HOLYDAMAGE)
					for _, m in ipairs(tile:getCreatures() or {}) do
						if m:isMonster() and not m:getMaster() then
							doTargetCombatHealth(p, m, COMBAT_PHYSICALDAMAGE, -(60 + l * 6), -(90 + l * 8), CONST_ME_HITAREA)
						end
					end
				end
			end
		end)
	end
	regC(spell, { nombre = "Flecha del \218ltimo Faro", palabras = "flecha del ultimo faro", id = 241, nivel = 100, espera = 120, mana = 80, alcance = 7 })
end

-- 414 Trampa de Lazo (nv 12): dejas a tus pies un lazo (30 s). El primer enemigo que lo pisa queda inmóvil 2,5 s; a un
-- jefe no lo sujeta: lo frena un 50 % 3 s. No hace daño: es para que la presa no llegue (los cepos los arma
-- talentos/ramas_nuevas.lua, con los del Trampero: hasta 5 por jugador entre todos).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not Talentos.ponerTrampa or not Talentos.ponerTrampa(p, p:getPosition(), "lazo", 30000) then
			creature:sendCancelMessage("Aqu\237 no se puede poner una trampa.")
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		return true
	end
	regC(spell, { nombre = "Trampa de Lazo", palabras = "trampa de lazo", grupo = "support", id = 414, nivel = 12, espera = 15, mana = 20, solo = true })
end

-- 415 Trampa de Veneno (nv 35): una trampa a tus pies (30 s). Al pisarla revienta en una nube que envenena el suelo en
-- 3×3 durante 6 s: cada segundo, daño de tierra a cada enemigo que esté dentro (también a los jefes).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not Talentos.ponerTrampa or not Talentos.ponerTrampa(p, p:getPosition(), "veneno", 30000) then
			creature:sendCancelMessage("Aqu\237 no se puede poner una trampa.")
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		return true
	end
	regC(spell, { nombre = "Trampa de Veneno", palabras = "trampa de veneno", grupo = "support", id = 415, nivel = 35, espera = 18, mana = 30, solo = true })
end

-- 416 Paso del Rastreador (nv 20): la «prisa» del Cazador. 30 s en los que corres un 50 % más rápido MIENTRAS NO
-- GOLPEAS: cada flecha o hechizo que hace daño te quita la velocidad y vuelve 1,5 s después del último golpe (el lobo y
-- los venenos no cuentan). Para recolocarte entre disparos, no para huir disparando.
do
	local SUB, DURA, F, PAUSA = 4978, 30000, 0.5, 1500
	local paso = {} -- [pid] = { hasta, golpe, on, vigila }

	local function quitar(p)
		p:removeCondition(CONDITION_HASTE, CONDITIONID_COMBAT, SUB)
	end

	function Cazador.alGolpear(p)
		local e = paso[p:getId()]
		if e then
			e.golpe = systemTime()
			if e.on then
				quitar(p)
				e.on = false
			end
		end
	end

	local function vigilar(pid)
		local p, e = Player(pid), paso[pid]
		if not p or not e then
			paso[pid] = nil
			return
		end
		local ahora = systemTime()
		if ahora >= e.hasta then
			if e.on then quitar(p) end
			paso[pid] = nil
			return
		end
		if not e.on and ahora - e.golpe >= PAUSA then
			local c = Condition(CONDITION_HASTE)
			c:setParameter(CONDITION_PARAM_SUBID, SUB)
			c:setParameter(CONDITION_PARAM_TICKS, e.hasta - ahora)
			c:setParameter(CONDITION_PARAM_SPEED, math.floor(p:getBaseSpeed() * F))
			p:addCondition(c)
			e.on = true
		end
		addEvent(vigilar, 250, pid)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then return false end
		local e = paso[p:getId()]
		if e then
			e.hasta = systemTime() + DURA
			if e.on then -- renueva la duración de la que ya corre
				quitar(p)
				e.on = false
			end
		else
			paso[p:getId()] = { hasta = systemTime() + DURA, golpe = 0, on = false }
			addEvent(vigilar, 0, p:getId())
		end
		p:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		return true
	end
	regC(spell, { nombre = "Paso del Rastreador", palabras = "paso del rastreador", grupo = "support", id = 416, nivel = 20, espera = 2, mana = 40, solo = true })
end

-- Puntería · 327 Salva Implacable (activa de la fila 7; antes se llamaba «Andanada», igual que el hechizo de clase 240):
-- canalizada 6 s, quieto: una flecha por segundo a tu objetivo, cada una como un Disparo Certero al 70 %. Cada una gasta
-- una flecha (de la aljaba o de la mochila). Moverte, perder el objetivo o quedarte sin flechas la corta (lo disparado se queda).
Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
Talentos.ACTIVAS.salva_implacable = "Salva Implacable"
do
	local FLECHA = 3447
	-- de la aljaba o, si no, de la mochila (como el arco: Crear Flechas las deja en la mochila si la aljaba está vacía)
	local function gastarFlecha(p)
		return p:getItemCount(FLECHA) > 0 and p:removeItem(FLECHA, 1)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivoC(variant)
		if not Cazador.enAlcance(creature, t, 7) then
			return false
		end
		if creature:getItemCount(FLECHA) == 0 then
			creature:sendCancelMessage("No te quedan flechas.")
			return false
		end
		local pid, tid, pos = creature:getId(), t:getId(), creature:getPosition()
		local disparadas = 0
		for i = 0, 5 do
			addEvent(function()
				local p, ob = Player(pid), Creature(tid)
				if not p or not ob or ob:getHealth() <= 0 or disparadas < i then
					return
				end
				local ahora = p:getPosition()
				if ahora.x ~= pos.x or ahora.y ~= pos.y or ahora.z ~= pos.z then
					p:sendCancelMessage("Salva interrumpida.")
					return
				end
				local d = ahora:getDistance(ob:getPosition())
				if d > 7 + Cazador.alcanceExtra(p) or not ahora:isSightClear(ob:getPosition()) or not gastarFlecha(p) then
					return
				end
				disparadas = disparadas + 1
				local l = p:getLevel()
				local m = Talentos.mult(p, "ojo_implacable", 0.05)
				flecha(p, ob, (14 + l * 2) * 0.7 * m, (24 + l * 3) * 0.7 * m, CONST_ANI_ARROW)
			end, i * 1000)
		end
		return true
	end
	regC(spell, { nombre = "Salva Implacable", palabras = "salva implacable", id = 327, nivel = 10, espera = 60, mana = 50, alcance = 7 })
end

-- Bestias y Puntería: activas del árbol (filas 4 y 7) y lo que reciben las bestias. Ids 332-334 (cliente:
-- gamelib/spells.lua). Diseño: tools/talentos/cazador.json.
Talentos.ACTIVAS.llamada_del_oso = "Llamada del Oso"
Talentos.ACTIVAS.estampida = "Estampida"
Talentos.ACTIVAS.disparo_perforante = "Disparo Perforante"

local function deRamaC(p, rama)
	if Talentos.espec(p) ~= rama then
		p:sendCancelMessage("No conoces esa habilidad.")
		return false
	end
	return true
end

local function osoDe(player)
	for _, s in ipairs(player:getSummons()) do
		if s:getName() == OSO then
			return s
		end
	end
end
Cazador.osoDe = osoDe

-- El oso compañero: como el lobo, más vida y algo menos de daño (lo escala Cazador.factorLobo en amenaza.lua).
do
	local mType = Game.createMonsterType(OSO)
	mType:register({
		description = "un oso compa\241ero", experience = 0, outfit = { lookType = 16 }, health = 100, maxHealth = 100,
		race = "blood", corpse = 5896, speed = 100, manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 }, strategiesTarget = { nearest = 100 },
		flags = {
			summonable = true, attackable = true, hostile = true, convinceable = false, pushable = false,
			rewardBoss = false, illusionable = false, canPushItems = false, canPushCreatures = false,
			staticAttackChance = 90, targetDistance = 1, runHealth = 0, healthHidden = false, isBlockable = false,
			canWalkOnEnergy = true, canWalkOnFire = true, canWalkOnPoison = true,
		},
		light = { level = 0, color = 0 }, voices = { interval = 8000, chance = 8, { text = "GRRROAR!", yell = true } },
		loot = {}, attacks = {}, -- muerde por script, como el lobo (Cazador.morder)
		defenses = { defense = 14, armor = 12 }, elements = {}, immunities = {}, events = {},
	})
end

-- Lo que reciben las bestias: Lobo Alfa (fila 5) quita un 2-10 % al lobo.
do
	local ev = CreatureEvent("CazadorBestia")
	function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local amo = creature:getMaster()
		if ptipo ~= COMBAT_HEALING and amo and amo:isPlayer() and creature:getName() == LOBO then
			local f = Talentos.mult(amo, "lobo_alfa", -0.02)
			return math.floor(primary * f), ptipo, math.floor(secondary * f), stipo
		end
		return primary, ptipo, secondary, stipo
	end
	ev:register()
end

-- Bestias · 332 Llamada del Oso: un oso pelea a tu lado 30 s (vida y daño según tu nivel, como el lobo; Zarpazo del Oso,
-- fila 5: +5-25 % de vida y daño) y al llegar provoca a los enemigos de 3×3: pasan a atacarlo (hasta que otro jugador
-- les quite la amenaza: las tablas de amenaza son de jugadores). Señor de la Manada (fila 6): ya no se va, y si ya está,
-- la llamada lo cura y lo trae.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRamaC(p, "bestias") then return false end
		local manada = Talentos.rango(p, "senor_de_la_manada") > 0
		local oso = osoDe(p)
		if oso then
			if not manada then
				oso:remove() -- sin Señor de la Manada, uno nuevo sustituye al anterior
			else
				oso:addHealth(oso:getMaxHealth())
				oso:teleportTo(p:getPosition(), true)
				oso:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
				return true
			end
		end
		local tile = Tile(p:getPosition())
		if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
			p:sendCancelMessage(Cine.limpio("El oso no entra en una zona protegida: llámalo fuera."))
			return false
		end
		oso = Game.createMonster(OSO, p:getPosition(), true, false, p)
		if not oso then
			p:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		local vida = math.floor((90 + p:getLevel() * 16) * Talentos.mult(p, "zarpazo_del_oso", 0.05))
		oso:setMaxHealth(vida)
		oso:addHealth(vida)
		oso:changeSpeed(math.max(p:getSpeed() - oso:getBaseSpeed(), 0))
		oso:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
		for _, m in ipairs(Control.enemigos(oso:getPosition(), 1)) do
			m:selectTarget(oso)
			m:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		end
		if not manada then
			local oid = oso:getId()
			addEvent(function()
				local o = Creature(oid)
				if o then
					o:getPosition():sendMagicEffect(CONST_ME_POFF)
					o:remove()
				end
			end, 30000)
		end
		return true
	end
	regC(spell, { nombre = "Llamada del Oso", palabras = "llamada del oso", grupo = "support", id = 332, nivel = 10, espera = 60, mana = 40, solo = true })
end

-- Bestias · 333 Estampida: 10 s en los que tus bestias hacen un 50 % más de daño (Talentos.alGolpearMascota) y cada
-- 2 s golpean a todos los enemigos que tienen al lado (físico según tu nivel).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRamaC(p, "bestias") then return false end
		local hay = false
		for _, s in ipairs(p:getSummons()) do
			if Cazador.esBestia(s:getName()) then hay = true end
		end
		if not hay then
			p:sendCancelMessage("Necesitas a tus bestias (Llamar al Lobo, Llamada del Oso).")
			return false
		end
		Magia.bono(p, "estampida", 10000, 1)
		local pid = p:getId()
		Magia.repetir(5, 2000, function()
			local a = Player(pid)
			if not a then return false end
			local l = a:getLevel()
			for _, s in ipairs(a:getSummons()) do
				if Cazador.esBestia(s:getName()) then
					Magia.pintar(s:getPosition(), 1, CONST_ME_GROUNDSHAKER)
					Magia.area(a, s:getPosition(), 1, COMBAT_PHYSICALDAMAGE, 8 + l * 1.5, 14 + l * 2.2, CONST_ME_DRAWBLOOD)
				end
			end
		end, true)
		return true
	end
	regC(spell, { nombre = "Estampida", palabras = "estampida", grupo = "attack", id = 333, nivel = 10, espera = 90, mana = 60, solo = true })
end

-- Puntería · 334 Disparo Perforante: una flecha atraviesa en línea 6 casillas hacia el objetivo y daña a todos los
-- enemigos (Punta de Acero, fila 5: +5-25 % y 1-5 s menos de espera; Ojo Implacable, fila 6: +5-25 %). Gasta una flecha.
do
	local FLECHA = 3447
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local t = objetivoC(variant)
		if not p or not deRamaC(p, "punteria") or not Cazador.enAlcance(p, t, 6) then return false end
		if p:getItemCount(FLECHA) == 0 then
			p:sendCancelMessage("No te quedan flechas.")
			return false
		end
		p:removeItem(FLECHA, 1)
		local desde, l = p:getPosition(), p:getLevel()
		local m = Talentos.mult(p, "punta_de_acero", 0.05) * Talentos.mult(p, "ojo_implacable", 0.05)
		local linea = Control.linea(desde, t:getPosition(), 6 + Cazador.alcanceExtra(p))
		if #linea > 0 then
			desde:sendDistanceEffect(linea[#linea], CONST_ANI_PIERCINGBOLT)
		end
		local hechos = {}
		for _, c in ipairs(linea) do
			local tile = Tile(c)
			if not tile or tile:hasFlag(TILESTATE_BLOCKSOLID) then
				break
			end
			c:sendMagicEffect(CONST_ME_HITAREA)
			for _, e in ipairs(tile:getCreatures() or {}) do
				if e:isMonster() and not e:getMaster() and not hechos[e:getId()] then
					hechos[e:getId()] = true
					doTargetCombatHealth(p, e, COMBAT_PHYSICALDAMAGE, -math.floor((18 + l * 3) * m), -math.floor((30 + l * 4) * m), CONST_ME_DRAWBLOOD)
				end
			end
		end
		local pa = Talentos.rango(p, "punta_de_acero")
		if pa > 0 then
			Talentos.acortarEspera(p, 334, 12000 - 1000 * pa)
		end
		return true
	end
	regC(spell, { nombre = "Disparo Perforante", palabras = "disparo perforante", id = 334, nivel = 10, espera = 12, mana = 35, alcance = 6 })
end

