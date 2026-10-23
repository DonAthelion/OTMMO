-- Hechicero (vocación 1): daño mágico a distancia y en área; se protege con escudo de maná.

-- Proyectil Arcano: daño de energía a un objetivo a distancia.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 404) -- OTSP «Estallido arcano» (arte/otsp/seleccion.json; antes CONST_ME_ENERGYAREA)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)

	function onGetFormulaValuesProyectil(player, level, maglevel)
		return -(15 + level * 2), -(25 + level * 3)
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesProyectil")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then -- Economía Arcana: 3-15 % menos maná
			Talentos.devolverMana(creature, 10 * 0.03 * Talentos.rango(creature, "economia_arcana"))
		end
		return ok
	end
	spell:name("Proyectil Arcano")
	spell:words("proyectil arcano")
	spell:group("attack")
	spell:vocation("hechicero;true")
	spell:id(88)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(10)
	spell:range(4)
	spell:needCasterTargetOrDirection(true)
	spell:blockWalls(true)
	spell:register()
end

-- Nova de Hielo: daño de hielo alrededor del hechicero y ralentiza 3 segundos. Tiene carga.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 403) -- OTSP «Remolino de escarcha» (arte/otsp/seleccion.json; antes CONST_ME_ICEAREA)
	combat:setArea(createCombatArea(AREA_CIRCLE3X3))

	local lento = Condition(CONDITION_PARALYZE)
	lento:setParameter(CONDITION_PARAM_TICKS, 3000)
	lento:setFormula(-0.5, 0, -0.5, 0)

	-- La ralentización va por objetivo: Invierno Temprano la alarga 1 s por rango.
	function onTargetCreatureNova(creature, target)
		local r = creature and creature:isPlayer() and Talentos.rango(creature, "invierno_temprano") or 0
		if r > 0 then
			local c = lento:clone()
			c:setParameter(CONDITION_PARAM_TICKS, 3000 + 1000 * r)
			target:addCondition(c)
		else
			target:addCondition(lento)
		end
		return true
	end
	combat:setCallback(CALLBACK_PARAM_TARGETCREATURE, "onTargetCreatureNova")

	function onGetFormulaValuesNova(player, level, maglevel) -- talento: Aliento Gélido
		local m = Talentos.mult(player, "aliento_gelido", 0.05)
		return -(10 + level * 2) * m, -(18 + level * 3) * m
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesNova")

	-- Con carga de 1,5 s (server/scripts/lanzamiento.lua): moverse la interrumpe.
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return combat:execute(creature, variant)
		end
		return Lanzamiento.iniciar(player, 118, 30, "Nova de Hielo", 1500, function(p)
			combat:execute(p, variant)
		end)
	end
	spell:name("Nova de Hielo")
	spell:words("nova de hielo")
	spell:group("attack")
	spell:vocation("hechicero;true")
	spell:id(118)
	spell:cooldown(10 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(30)
	spell:isSelfTarget(true)
	spell:register()
end

-- Escudo Arcano: el daño se descuenta del maná en lugar de la vida, durante 60 segundos.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_BLUE)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player then
			return false
		end
		local escudo = Condition(CONDITION_MANASHIELD)
		escudo:setParameter(CONDITION_PARAM_TICKS, 60000)
		escudo:setParameter(CONDITION_PARAM_MANASHIELD, math.min(player:getMaxMana(), 50 + player:getLevel() * 5))
		player:addCondition(escudo)
		return combat:execute(creature, variant)
	end
	spell:name("Escudo Arcano")
	spell:words("escudo arcano")
	spell:group("support")
	spell:vocation("hechicero;true")
	spell:id(44)
	spell:cooldown(30 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(25)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:register()
end
