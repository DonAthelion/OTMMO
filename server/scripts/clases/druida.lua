-- Druida (vocación 2): sanador. Cura a un aliado, regenera al grupo y enraíza enemigos.

-- Curación Directa: cura a un aliado por su nombre (o a sí mismo).  Uso: curar "Nombre
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_HEALING)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_GREEN)
	combat:setParameter(COMBAT_PARAM_DISPEL, CONDITION_PARALYZE)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)

	function onGetFormulaValuesCurar(player, level, maglevel)
		return 25 + level * 3, 35 + level * 4
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesCurar")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		return combat:execute(creature, variant)
	end
	spell:name("Curacion Directa")
	spell:words("curar")
	spell:group("healing")
	spell:vocation("druida;true")
	spell:id(84)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(15)
	spell:needTarget(true)
	spell:hasParams(true)
	spell:hasPlayerNameParam(true)
	spell:allowOnSelf(true)
	spell:isAggressive(false)
	spell:register()
end

-- Regeneración: el druida y los jugadores a su alrededor recuperan vida durante 12 segundos. Tiene carga.
do
	local regen = Condition(CONDITION_REGENERATION)
	regen:setParameter(CONDITION_PARAM_SUBID, 1)
	regen:setParameter(CONDITION_PARAM_TICKS, 12000)
	regen:setParameter(CONDITION_PARAM_HEALTHGAIN, 8)
	regen:setParameter(CONDITION_PARAM_HEALTHTICKS, 2000)
	regen:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_GREEN)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)
	combat:setArea(createCombatArea(AREA_CIRCLE3X3))

	-- Solo jugadores: un área no agresiva también alcanzaría a los monstruos.
	function onTargetCreatureRegenerar(creature, target)
		if target:isPlayer() then
			target:addCondition(regen)
		end
		return true
	end

	combat:setCallback(CALLBACK_PARAM_TARGETCREATURE, "onTargetCreatureRegenerar")

	-- Con carga de 2 s (server/scripts/lanzamiento.lua): moverse la interrumpe.
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		local player = creature:getPlayer()
		if not player then
			return combat:execute(creature, variant)
		end
		return Lanzamiento.iniciar(player, 160, 25, "Regeneracion", 2000, function(p)
			combat:execute(p, variant)
		end)
	end
	spell:name("Regeneracion")
	spell:words("regenerar")
	spell:group("healing")
	spell:vocation("druida;true")
	spell:id(160)
	spell:cooldown(10 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(25)
	spell:isAggressive(false)
	spell:register()
end

-- Raíces: el objetivo queda inmóvil 3 segundos.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_EARTHDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_PLANTATTACK)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_EARTH)

	local raices = Condition(CONDITION_PARALYZE)
	raices:setParameter(CONDITION_PARAM_TICKS, 3000)
	raices:setFormula(-1, 0, -1, 0)
	combat:addCondition(raices)

	function onGetFormulaValuesRaices(player, level, maglevel)
		return -(3 + level), -(6 + level)
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesRaices")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		return combat:execute(creature, variant)
	end
	spell:name("Raices")
	spell:words("raices")
	spell:group("support")
	spell:vocation("druida;true")
	spell:id(113)
	spell:cooldown(12 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(15)
	spell:range(4)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:register()
end
