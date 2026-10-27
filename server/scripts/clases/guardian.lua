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
	spell:name("Provocaci\243n") -- con tilde desde el 27-oct (migración de player_spells: talentos/migraciones.lua)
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
		if creature:isPlayer() and Maestro and Maestro.mejora(creature, "Golpe Aturdidor") then
			return Guardian.granGolpe(creature, variant, true) -- ya sabe Gran Golpe Aturdidor (más abajo)
		end
		local objetivo = creature:getTarget()
		local ok = combat:execute(creature, variant)
		Guardian.aplastar(creature, objetivo, ok, 2000)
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

-- Hechizos de clase de nivel 15-100 (tanda del 23-oct; diseño: vault OT-MMO/clases/hechizos-por-nivel.md). Se aprenden
-- con el maestro de clase (needLearn; precios en maestro_precios.lua). Control de masas y amenaza.
-- Ids 224-232 (el cliente los usa para el ícono y la recarga: gamelib/spells.lua). Control.* en clases/control.lua.
Guardian = Guardian or {}

-- Golpe Aplastante (Protector, fila 3): Golpe Aturdidor (y el Gran) aturde 0,5/1 s más.
function Guardian.aplastar(creature, t, ok, base)
	local r = ok and creature:isPlayer() and Talentos.rango(creature, "golpe_aplastante") or 0
	if r > 0 and t and t:getHealth() > 0 then
		Control.inmovil(t, base + 500 * r)
	end
end

local function reg(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo or "support")
	spell:vocation("guardian;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel)
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
	end
	if d.nombreJugador then
		spell:hasParams(true)
		spell:hasPlayerNameParam(true)
		spell:isAggressive(false)
	end
	if d.solo then
		spell:isSelfTarget(true)
		spell:isAggressive(false)
	end
	spell:register()
end

local function objetivo(variant)
	local n = variant and variant:getNumber()
	return n and n > 0 and Creature(n) or nil
end

-- Provoca a todos los enemigos a r casillas (como Provocación, con bloqueo de ms). Devuelve cuántos.
local function provocarArea(player, r, ms, efecto)
	local n = 0
	for _, m in ipairs(Control.enemigos(player:getPosition(), r)) do
		Amenaza.provocar(m, player, ms)
		if efecto then
			m:getPosition():sendMagicEffect(efecto)
		end
		n = n + 1
	end
	return n
end

-- 224 Grito de Guerra (nv 15): todos los enemigos a 3 casillas pasan a atacarte (4 s fijados).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		creature:getPosition():sendMagicEffect(CONST_ME_SOUND_RED)
		provocarArea(creature, 3, 4000, CONST_ME_MAGIC_RED)
		return true
	end
	reg(spell, { nombre = "Grito de Guerra", palabras = "grito de guerra", id = 224, nivel = 15, espera = 15, mana = 25, solo = true })
end

-- 225 Embestida (nv 20 ✦): cargas hasta el enemigo (5 casillas), lo derribas 1,5 s y te fija como objetivo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivo(variant)
		if not t then
			return false
		end
		local desde = creature:getPosition()
		if desde:getDistance(t:getPosition()) > 1 then
			local p = Control.casillaJunto(creature, t:getPosition(), desde)
			if not p then
				creature:sendCancelMessage("No hay sitio junto a tu objetivo.")
				desde:sendMagicEffect(CONST_ME_POFF)
				return false
			end
			desde:sendDistanceEffect(p, CONST_ANI_WHIRLWINDSWORD)
			creature:teleportTo(p, true)
		end
		local l = creature:getLevel()
		doTargetCombatHealth(creature, t, COMBAT_PHYSICALDAMAGE, -(8 + l), -(14 + l * 2), CONST_ME_GROUNDSHAKER)
		if t:getHealth() > 0 then
			Control.inmovil(t, 1500, 405)
			if t:isMonster() then
				Amenaza.provocar(t, creature)
			end
		end
		return true
	end
	reg(spell, { nombre = "Embestida", palabras = "embestida", grupo = "attack", id = 225, nivel = 20, espera = 15, mana = 20, alcance = 5 })
end

-- 226 Interponerse (nv 25): saltas junto a un aliado y durante 6 s recibes tú el daño que le hacen; los monstruos que
-- le pegaban pasan a atacarte. Uso: interponerse "Nombre
local amparados = {} -- [aliadoId] = { guardian = id, hasta = ms }
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local aliado = objetivo(variant)
		if not aliado or not aliado:isPlayer() or aliado:getId() == creature:getId() then
			creature:sendCancelMessage("Interponerse es para un aliado: interponerse \"Nombre")
			return false
		end
		if aliado:getPosition():getDistance(creature:getPosition()) > 1 then
			local p = Control.casillaJunto(creature, aliado:getPosition(), creature:getPosition())
			if p then
				creature:getPosition():sendDistanceEffect(p, CONST_ANI_WHIRLWINDCLUB)
				creature:teleportTo(p, true)
			end
		end
		amparados[aliado:getId()] = { guardian = creature:getId(), hasta = systemTime() + 6000 }
		for _, m in ipairs(Control.enemigos(aliado:getPosition(), 7)) do
			local t = m:getTarget()
			if t and t:getId() == aliado:getId() then
				Amenaza.provocar(m, creature)
			end
		end
		aliado:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
		creature:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS)
		return true
	end
	reg(spell, { nombre = "Interponerse", palabras = "interponerse", id = 226, nivel = 25, espera = 25, mana = 20, alcance = 5, nombreJugador = true })

	-- El daño que recibe el amparado lo cobra el Guardián (si sigue vivo y a 7 casillas).
	local desvio = CreatureEvent("GuardianInterponerse")
	function desvio.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local a = amparados[creature:getId()]
		if not a or ptipo == COMBAT_HEALING or primary + secondary >= 0 then
			return primary, ptipo, secondary, stipo
		end
		local g = Player(a.guardian)
		if systemTime() > a.hasta or not g or g:getHealth() <= 0 or g:getPosition():getDistance(creature:getPosition()) > 7 then
			amparados[creature:getId()] = nil
			return primary, ptipo, secondary, stipo
		end
		local total = -(primary + secondary)
		logger.info("[Guardian] Interponerse: {} recibe {} de dano por {}", g:getName(), total, creature:getName())
		doTargetCombatHealth(attacker or 0, g, ptipo, -total, -total, CONST_ME_BLOCKHIT)
		return 0, ptipo, 0, stipo
	end
	desvio:register()
end

-- 227 Gran Golpe Aturdidor (nv 30): reemplaza a Golpe Aturdidor; más daño y aturde 3 s. Comparte espera con el viejo,
-- y el viejo lanzado por quien ya sabe este hace lo mismo (el hueco de la barra sigue valiendo; maestro.lua).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 405)
	combat:setParameter(COMBAT_PARAM_BLOCKARMOR, 1)
	local aturdido = Condition(CONDITION_PARALYZE)
	aturdido:setParameter(CONDITION_PARAM_TICKS, 3000)
	aturdido:setFormula(-1, 0, -1, 0)
	combat:addCondition(aturdido)
	local raiz = Condition(CONDITION_ROOTED) -- sin ella el aturdido aún anda a la velocidad mínima (40)
	raiz:setParameter(CONDITION_PARAM_TICKS, 3000)
	combat:addCondition(raiz)
	function onGetFormulaValuesGranGolpe(player, level, maglevel)
		return -(14 + level * 2.6), -(24 + level * 3.8)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGranGolpe")

	-- desdeViejo: lo lanza la palabra vieja (61, 15 de maná): se cobra la diferencia.
	function Guardian.granGolpe(creature, variant, desdeViejo)
		if desdeViejo and creature:getMana() < 20 then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		local t = objetivo(variant)
		local ok = combat:execute(creature, variant)
		Guardian.aplastar(creature, t, ok, 3000)
		if ok and t and t:isMonster() then
			Amenaza.sumar(t, creature, 40 + creature:getLevel() * 5)
			Amenaza.reevaluar(t)
		end
		if ok and Combate then
			Combate.interrumpir(t, creature)
		end
		if ok then
			Control.espera(creature, desdeViejo and 61 or 227, 12000)
			Control.espera(creature, desdeViejo and 227 or 61, 12000)
			if desdeViejo then
				Control.cobrarMana(creature, 5)
			end
		end
		return ok
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return Guardian.granGolpe(creature, variant, false)
	end
	reg(spell, { nombre = "Gran Golpe Aturdidor", palabras = "gran golpe aturdidor", grupo = "attack", id = 227, nivel = 30, espera = 12, mana = 20, alcance = 1 })
end

-- 228 Cadena (nv 40 ✦): atrae a un enemigo lejano (6 casillas) a tu lado y lo provoca. A los jefes no.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivo(variant)
		if not t or not t:isMonster() then
			return false
		end
		if Control.esJefe(t) then
			creature:sendCancelMessage("Es demasiado grande para arrastrarlo.")
			return false
		end
		if not Control.atraer(t, creature, CONST_ANI_WHIRLWINDAXE) then
			creature:sendCancelMessage("No hay sitio a tu lado.")
			return false
		end
		Amenaza.provocar(t, creature)
		return true
	end
	reg(spell, { nombre = "Cadena", palabras = "lanzar cadena", grupo = "attack", id = 228, nivel = 40, espera = 15, mana = 25, alcance = 6 })
end

-- 229 Pisotón (nv 50): daño físico en 5×5 a tu alrededor y aturde 1,5 s.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_GROUNDSHAKER)
	combat:setArea(createCombatArea(AREA_CIRCLE2X2))
	local aturdido = Condition(CONDITION_PARALYZE)
	aturdido:setParameter(CONDITION_PARAM_TICKS, 1500)
	aturdido:setFormula(-1, 0, -1, 0)
	combat:addCondition(aturdido)
	local raiz = Condition(CONDITION_ROOTED) -- sin ella el aturdido aún anda a la velocidad mínima (40)
	raiz:setParameter(CONDITION_PARAM_TICKS, 1500)
	combat:addCondition(raiz)
	function onGetFormulaValuesPisoton(player, level, maglevel)
		return -(10 + level * 1.5), -(18 + level * 2.2)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesPisoton")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return combat:execute(creature, variant)
	end
	reg(spell, { nombre = "Pisot\243n", palabras = "pisoton", grupo = "attack", id = 229, nivel = 50, espera = 20, mana = 35 })
end

-- 230 Desafío (nv 60 ✦): todos los enemigos a 5 casillas te atacan, fijados 6 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		creature:getPosition():sendMagicEffect(CONST_ME_SOUND_PURPLE)
		provocarArea(creature, 5, 6000, CONST_ME_MAGIC_RED)
		return true
	end
	reg(spell, { nombre = "Desaf\237o", palabras = "desafio", id = 230, nivel = 60, espera = 45, mana = 40, solo = true })
end

-- 231 Remolino de Cadenas (nv 80): junta a tu lado a todos los enemigos a 4 casillas (no jefes) y los provoca.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		creature:getPosition():sendMagicEffect(CONST_ME_GROUNDSHAKER)
		for _, m in ipairs(Control.enemigos(creature:getPosition(), 4)) do
			Control.atraer(m, creature, CONST_ANI_WHIRLWINDAXE)
			Amenaza.provocar(m, creature)
		end
		return true
	end
	reg(spell, { nombre = "Remolino de Cadenas", palabras = "remolino de cadenas", grupo = "attack", id = 231, nivel = 80, espera = 40, mana = 50, solo = true })
end

-- 232 Último Bastión (nv 100 ✦): 8 s en los que ningún golpe te baja de 1 de vida y todos los enemigos a 7 casillas
-- quedan fijados en ti.
local bastion = {} -- [playerId] = hasta (ms)
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		bastion[creature:getId()] = systemTime() + 8000
		creature:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		provocarArea(creature, 7, 8000, CONST_ME_MAGIC_RED)
		return true
	end
	reg(spell, { nombre = "\218ltimo Basti\243n", palabras = "ultimo bastion", id = 232, nivel = 100, espera = 180, mana = 60, solo = true })

	local aguante = CreatureEvent("GuardianBastion")
	function aguante.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local hasta = bastion[creature:getId()]
		if not hasta or ptipo == COMBAT_HEALING then
			return primary, ptipo, secondary, stipo
		end
		if systemTime() > hasta then
			bastion[creature:getId()] = nil
			return primary, ptipo, secondary, stipo
		end
		local vida = creature:getHealth()
		if -(primary + secondary) >= vida then
			logger.info("[Guardian] Ultimo Bastion salva a {} ({} de dano, vida {})", creature:getName(), -(primary + secondary), vida)
			creature:getPosition():sendMagicEffect(CONST_ME_HOLYDAMAGE)
			return -(vida - 1), ptipo, 0, stipo
		end
		return primary, ptipo, secondary, stipo
	end
	aguante:register()
end

local entrarG = CreatureEvent("GuardianHechizosLogin")
function entrarG.onLogin(player)
	player:registerEvent("GuardianInterponerse")
	player:registerEvent("GuardianBastion")
	return true
end
entrarG:register()

-- Activas del árbol de talentos (filas 4 y 7; ramas_nuevas.lua las aprende al poner el punto y las olvida al reiniciar).
-- Ids 328-331 (cliente: gamelib/spells.lua). Diseño: tools/talentos/guardian.json.
Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for id, nombre in pairs({ muralla_viva = "Muralla Viva", bastion_inquebrantable = "Basti\243n Inquebrantable",
	torbellino_acero = "Torbellino de Acero", golpe_gracia = "Golpe de Gracia" }) do
	Talentos.ACTIVAS[id] = nombre
end

local function deRama(p, rama)
	if Talentos.espec(p) ~= rama then
		p:sendCancelMessage("No conoces esa habilidad.")
		return false
	end
	return true
end

-- Protector · 328 Muralla Viva: tú y los aliados a 2 casillas recibís un 20 % menos de daño 8 s (Amparo del Muro, fila 5:
-- 4/8/12 % más).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if not deRama(creature, "protector") then return false end
		local pct = 80 - 4 * Talentos.rango(creature, "amparo_muro")
		for _, a in ipairs(Magia.aliados(creature:getPosition(), 2)) do
			if a:isPlayer() then
				local c = Condition(CONDITION_ATTRIBUTES)
				c:setParameter(CONDITION_PARAM_SUBID, 4995)
				c:setParameter(CONDITION_PARAM_TICKS, 8000)
				c:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, pct)
				c:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
				a:addCondition(c)
				a:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			end
		end
		Magia.pintar(creature:getPosition(), 2, CONST_ME_GROUNDSHAKER)
		return true
	end
	reg(spell, { nombre = "Muralla Viva", palabras = "muralla viva", id = 328, nivel = 10, espera = 60, mana = 40, solo = true })
end

-- Protector · 329 Bastión Inquebrantable: 8 s en los que ningún golpe te baja de 1 de vida (el mismo aguante que Último
-- Bastión, GuardianBastion) y generas el doble de amenaza (Talentos.multAmenaza).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if not deRama(creature, "protector") then return false end
		bastion[creature:getId()] = systemTime() + 8000
		Magia.bono(creature, "bastion_amenaza", 8000, 1)
		creature:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
		return true
	end
	reg(spell, { nombre = "Basti\243n Inquebrantable", palabras = "bastion inquebrantable", id = 329, nivel = 10, espera = 180, mana = 60, solo = true })
end

-- Verdugo · 330 Torbellino de Acero: daño físico a los enemigos de alrededor (Carnicero, fila 5: +5-25 %); los que
-- sangran sangran 2 s más (un golpe de sangrado más).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		if not deRama(creature, "verdugo") then return false end
		local l, m = creature:getLevel(), Talentos.mult(creature, "carnicero", 0.05)
		local pos = creature:getPosition()
		Magia.pintar(pos, 1, CONST_ME_HITAREA)
		for _, e in ipairs(Control.enemigos(pos, 1)) do
			local sangra = e:getCondition(CONDITION_BLEEDING, CONDITIONID_COMBAT, 4920) or e:getCondition(CONDITION_BLEEDING, CONDITIONID_COMBAT, 4924)
			doTargetCombatHealth(creature, e, COMBAT_PHYSICALDAMAGE, -math.floor((12 + l * 2) * m), -math.floor((20 + l * 3) * m), CONST_ME_DRAWBLOOD)
			if sangra and e:getHealth() > 0 then
				local c = Condition(CONDITION_BLEEDING, CONDITIONID_COMBAT)
				c:setParameter(CONDITION_PARAM_SUBID, 4923)
				c:setParameter(CONDITION_PARAM_OWNER, creature:getId())
				c:setParameter(CONDITION_PARAM_DELAYED, true)
				c:addDamage(1, 2000, -math.floor(6 + l))
				e:addCondition(c)
			end
		end
		return true
	end
	reg(spell, { nombre = "Torbellino de Acero", palabras = "torbellino de acero", grupo = "attack", id = 330, nivel = 10, espera = 12, mana = 35 })
end

-- Verdugo · 331 Golpe de Gracia: golpe brutal; triple daño si el enemigo está bajo el 30 % de vida, y si lo mata la
-- habilidad no tiene espera.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = objetivo(variant)
		if not t or not deRama(creature, "verdugo") then return false end
		local l = creature:getLevel()
		local x = t:getHealth() < t:getMaxHealth() * 0.3 and 3 or 1
		doTargetCombatHealth(creature, t, COMBAT_PHYSICALDAMAGE, -math.floor((12 + l * 2) * x), -math.floor((20 + l * 3) * x), CONST_ME_DRAWBLOOD)
		if not Creature(t:getId()) or t:getHealth() <= 0 then
			Talentos.acortarEspera(creature, 331, 0)
			creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
		end
		return true
	end
	reg(spell, { nombre = "Golpe de Gracia", palabras = "golpe de gracia", grupo = "attack", id = 331, nivel = 10, espera = 20, mana = 30, alcance = 1 })
end

