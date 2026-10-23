-- Guardián (vocación 4): tanque. Provoca, aguanta y controla.
-- Los id de hechizo reutilizan los de Tibia solo para que el cliente muestre icono y tiempo de espera.

-- Provocación: los enemigos alrededor pasan a atacar al Guardián.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MAGIC_RED)
	combat:setArea(createCombatArea(AREA_CIRCLE3X3))

	function onTargetCreatureProvocar(creature, target)
		if target:isMonster() then
			Amenaza.provocar(target, creature) -- server/scripts/amenaza.lua
		end
		return doChallengeCreature(creature, target)
	end

	combat:setCallback(CALLBACK_PARAM_TARGETCREATURE, "onTargetCreatureProvocar")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return combat:execute(creature, variant)
	end
	spell:name("Provocacion")
	spell:words("provocar")
	spell:group("support")
	spell:vocation("guardian;true")
	spell:id(93)
	spell:cooldown(8 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(10)
	spell:isAggressive(false)
	spell:register()
end

-- Muro de Escudos: recibe la mitad del daño durante 6 segundos.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_BLOCKHIT)
	combat:setParameter(COMBAT_PARAM_AGGRESSIVE, false)

	local muro = Condition(CONDITION_ATTRIBUTES)
	muro:setParameter(CONDITION_PARAM_SUBID, AttrSubId_BloodRageProtector)
	muro:setParameter(CONDITION_PARAM_TICKS, 6000)
	muro:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, 50)
	muro:setParameter(CONDITION_PARAM_BUFF_SPELL, true)

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if not combat:execute(creature, variant) then
			return false
		end
		local c = muro:clone() -- Muro Templado: +1/2/3 s
		c:setParameter(CONDITION_PARAM_TICKS, 6000 + 1000 * (creature:isPlayer() and Talentos.rango(creature, "muro_templado") or 0))
		creature:addCondition(c)
		return true
	end
	spell:name("Muro de Escudos")
	spell:words("muro de escudos")
	spell:group("support")
	spell:vocation("guardian;true")
	spell:id(132)
	spell:cooldown(20 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(20)
	spell:isSelfTarget(true)
	spell:isAggressive(false)
	spell:register()
end

-- Golpe Aturdidor: golpe cuerpo a cuerpo que deja al objetivo inmóvil 2 segundos.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 405) -- OTSP «Chispas de aturdimiento» (arte/otsp/seleccion.json; antes CONST_ME_STUN)
	combat:setParameter(COMBAT_PARAM_BLOCKARMOR, 1)

	local aturdido = Condition(CONDITION_PARALYZE)
	aturdido:setParameter(CONDITION_PARAM_TICKS, 2000)
	aturdido:setFormula(-1, 0, -1, 0)
	combat:addCondition(aturdido)

	function onGetFormulaValuesGolpe(player, level, maglevel)
		return -(10 + level * 2), -(18 + level * 3)
	end

	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGolpe")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local objetivo = creature:getTarget()
		local ok = combat:execute(creature, variant)
		if ok and objetivo and objetivo:isMonster() and Amenaza then -- amenaza extra, como Hender Armadura en WoW
			Amenaza.sumar(objetivo, creature, 30 + creature:getLevel() * 4)
			Amenaza.reevaluar(objetivo)
		end
		if ok and Combate then -- corta la canalización del objetivo si el encuentro la declaró interrumpible
			Combate.interrumpir(creature:getTarget(), creature) -- server/scripts/combate/combate.lua
		end
		return ok
	end
	spell:name("Golpe Aturdidor")
	spell:words("golpe aturdidor")
	spell:group("attack")
	spell:vocation("guardian;true")
	spell:id(61)
	spell:cooldown(8 * 1000)
	spell:groupCooldown(1000)
	spell:level(1)
	spell:mana(15)
	spell:range(1)
	spell:needTarget(true)
	spell:blockWalls(true)
	spell:register()
end
