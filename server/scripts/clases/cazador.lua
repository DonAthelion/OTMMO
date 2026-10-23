-- Cazador (vocación 3): daño a distancia con arco y un lobo que lo acompaña. Las flechas se gastan (van en la
-- ranura de munición; Maren las vende y Carpintería las fabrica).
-- Los id de hechizo reutilizan los de Tibia solo para que el cliente muestre icono y tiempo de espera.
-- Diseño: vault OT-MMO/area-1-10 (decisiones del 21-oct: cazador con mascota, lobo, flechas que se gastan).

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
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then -- Puntería Serena: 15/30/45 % menos maná
			Talentos.devolverMana(creature, 10 * 0.15 * Talentos.rango(creature, "punteria_serena"))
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
	spell:range(6)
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

	function onGetFormulaValuesLluvia(player, level, maglevel)
		local m = Talentos.mult(player, "ojo_del_rastreador", 0.03)
		return -(8 + level * 2) * m, -(15 + level * 3) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesLluvia")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		local target = creature:getTarget()
		if not player or not target then
			return combat:execute(creature, variant)
		end
		local targetId = target:getId()
		return Lanzamiento.iniciar(player, 124, 30, "Lluvia de Flechas", 1500, function(p)
			local t = Creature(targetId)
			if t then
				combat:execute(p, Variant(t:getPosition()))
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
	spell:range(6)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:register()
end

-- Llamar al Lobo: aparece el lobo compañero (uno solo). Si ya está contigo, lo cura un 40 % y lo trae a tu lado.
-- Vida y daño crecen con el nivel del Cazador (ver Cazador.ajustarLobo).
Cazador = {}

-- El melee del lobo es fijo en su tipo: amenaza.lua lo escala con esto al golpear (nivel 10 ≈ ×2,1) y suma la
-- amenaza al Cazador.
function Cazador.factorLobo(amo)
	return (1 + amo:getLevel() / 9) * Talentos.mult(amo, "colmillos_afilados", 0.04)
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

-- Crear Flechas: 30 flechas desde nivel 1 para que el Cazador no se quede sin munición (pedido del 22-oct). Van a la
-- aljaba si ya lleva flechas ahí (hasta 100); si no, a la mochila.
do
	local FLECHA, N = 3447, 30
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return false
		end
		local aljaba = player:getSlotItem(CONST_SLOT_AMMO)
		if aljaba and aljaba:getId() == FLECHA and aljaba:getCount() + N <= 100 then
			aljaba:transform(FLECHA, aljaba:getCount() + N)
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
		attacks = { { name = "melee", interval = 2000, chance = 100, minDamage = -6, maxDamage = -16 } },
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
