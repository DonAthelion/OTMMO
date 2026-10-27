-- Hechicero (vocación 1): daño mágico a distancia y en área; se protege con escudo de maná.
Hechicero = Hechicero or {}

-- Chispa Errante (Arcano, fila 5): Proyectil Arcano (y el Gran) puede dar una Carga Arcana (talentos/firmas.lua).
function Hechicero.chispa(p)
	local r = Talentos.rango(p, "chispa_errante")
	if r > 0 and Talentos.sumarCargaArcana and math.random(100) <= 4 * r then
		Talentos.sumarCargaArcana(p)
	end
end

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
		if creature:isPlayer() and Maestro and Maestro.mejora(creature, "Proyectil Arcano") then
			return Hechicero.granProyectil(creature, variant, true) -- ya sabe Gran Proyectil Arcano (al final del archivo)
		end
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then -- Economía Arcana: 3-15 % menos maná
			Talentos.devolverMana(creature, 10 * 0.03 * Talentos.rango(creature, "economia_arcana"))
			Hechicero.chispa(creature)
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
		local fe = creature and creature:isPlayer() and Talentos.rango(creature, "frio_eterno") or 0 -- Frío Eterno (fila 6)
		if fe > 0 and target:isMonster() and math.random(100) <= 15 * fe then
			Control.inmovil(target, 2000, CONST_ME_ICETORNADO)
		end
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
		if Maestro and Maestro.mejora(player, "Nova de Hielo") then
			return Hechicero.granNova(player, variant, true) -- ya sabe Gran Nova de Hielo (al final del archivo)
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
		local af = Talentos.mult(player, "escudo_afinado", 0.10) -- Escudo Afinado (Arcano, fila 3): +10-50 %
		escudo:setParameter(CONDITION_PARAM_MANASHIELD, math.floor(math.min(player:getMaxMana(), 50 + player:getLevel() * 5) * af))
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

-- Hechizos de clase de nivel 5-100 (tanda 2 del 23-oct; diseño: vault OT-MMO/clases/hechizos-por-nivel.md): el arsenal
-- más grande, daño elemental y control. Sin runas (decisión del 23-oct: Esfera Inestable en el nivel 20). Se aprenden con
-- el maestro de clase (needLearn; precios en maestro_precios.lua). Ids 271-287 y Prisa Arcana 291 (clases/prisa.lua);
-- ramas 318-326 (más abajo). Cliente: gamelib/spells.lua. Piezas en clases/magia.lua y clases/control.lua.

local function regH(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo or "attack")
	spell:vocation("hechicero;true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(d.nivel or (Talentos.NIVEL_ESPEC or 10))
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
		spell:needWeapon(false)
	else
		spell:isSelfTarget(true)
		if d.grupo == "support" then
			spell:isAggressive(false)
		end
	end
	spell:register()
end

local function ob(variant) -- Magia aún puede no estar cargado: solo dentro de funciones
	return Magia.objetivo(variant)
end

local function nv(c)
	return c:getLevel()
end

-- 271 Luz Arcana (nv 5): luz alrededor durante 10 min.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local c = Condition(CONDITION_LIGHT)
		c:setParameter(CONDITION_PARAM_LIGHT_LEVEL, 8)
		c:setParameter(CONDITION_PARAM_LIGHT_COLOR, 215)
		c:setParameter(CONDITION_PARAM_TICKS, 10 * 60 * 1000)
		creature:addCondition(c)
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return true
	end
	regH(spell, { nombre = "Luz Arcana", palabras = "luz arcana", grupo = "support", id = 271, nivel = 5, espera = 2, mana = 10 })
end

-- 272 Chispa (nv 8): rayo rápido y barato: 8 + 1,5 por nivel a 14 + 2 por nivel de energía.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local l = nv(creature)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_ENERGY)
		doTargetCombatHealth(creature, t, COMBAT_ENERGYDAMAGE, -math.floor(8 + 1.5 * l), -math.floor(14 + 2 * l), CONST_ME_ENERGYHIT)
		return true
	end
	regH(spell, { nombre = "Chispa", palabras = "chispa", id = 272, nivel = 8, espera = 1, mana = 8, alcance = 5 })
end

-- 273 Muro de Fuego (nv 12): 5 casillas de fuego delante de ti (de lado a donde miras) durante 6 s: 6 + 1 por nivel de
-- fuego por segundo a los enemigos que estén encima.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pos, dir = creature:getPosition(), creature:getDirection()
		local frente = Position(pos.x, pos.y, pos.z)
		frente:getNextPosition(dir, 2)
		local lx, ly = 0, 0
		if dir == DIRECTION_NORTH or dir == DIRECTION_SOUTH then lx = 1 else ly = 1 end
		local casillas = {}
		for i = -2, 2 do
			casillas[#casillas + 1] = Position(frente.x + lx * i, frente.y + ly * i, frente.z)
		end
		local pid, l = creature:getId(), nv(creature)
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			for _, c in ipairs(casillas) do
				c:sendMagicEffect(CONST_ME_FIREAREA)
				local tile = Tile(c)
				for _, m in ipairs(tile and tile:getCreatures() or {}) do
					if m:isMonster() and not m:getMaster() then
						doTargetCombatHealth(p, m, COMBAT_FIREDAMAGE, -(6 + l), -(6 + l), CONST_ME_HITBYFIRE)
					end
				end
			end
		end, true)
		return true
	end
	regH(spell, { nombre = "Muro de Fuego", palabras = "muro de fuego", id = 273, nivel = 12, espera = 12, mana = 30 })
end

-- 274 Parpadeo (nv 15): saltas hasta 4 casillas hacia donde miras (hasta la primera que no se pueda pisar).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pos = creature:getPosition()
		local destino, p = nil, Position(pos.x, pos.y, pos.z)
		for _ = 1, 4 do
			p:getNextPosition(creature:getDirection())
			if not Control.libre(creature, p) or not pos:isSightClear(p) then
				break
			end
			destino = Position(p.x, p.y, p.z)
		end
		if not destino then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			pos:sendMagicEffect(CONST_ME_POFF)
			return false
		end
		pos:sendMagicEffect(CONST_ME_ENERGYAREA)
		creature:teleportTo(destino, true)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end
	regH(spell, { nombre = "Parpadeo", palabras = "parpadeo", grupo = "support", id = 274, nivel = 15, espera = 15, mana = 20 })
end

-- 275 Ralentizar (nv 18): el objetivo va un 40 % más despacio durante 6 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		Control.lento(t, 6000, 0.4)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_SMALLICE)
		t:getPosition():sendMagicEffect(CONST_ME_ICEATTACK)
		return true
	end
	regH(spell, { nombre = "Ralentizar", palabras = "ralentizar", grupo = "support", id = 275, nivel = 18, espera = 10, mana = 15, alcance = 6 })
end

-- 276 Esfera Inestable (nv 20 ✦): un orbe lento (0,25 s por casilla) que al llegar estalla en 3×3: 20 + 3 por nivel a
-- 32 + 4 por nivel de energía.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local pid, tid, l, centro = creature:getId(), t:getId(), nv(creature), t:getPosition()
		creature:getPosition():sendDistanceEffect(centro, CONST_ANI_ENERGYBALL)
		addEvent(function()
			local p, tt = Player(pid), Creature(tid)
			if not p then
				return
			end
			local c = tt and tt:getPosition() or centro
			Magia.pintar(c, 1, CONST_ME_ENERGYAREA)
			Magia.area(p, c, 1, COMBAT_ENERGYDAMAGE, 20 + 3 * l, 32 + 4 * l, CONST_ME_ENERGYHIT)
		end, 250 * math.max(1, creature:getPosition():getDistance(centro)))
		return true
	end
	regH(spell, { nombre = "Esfera Inestable", palabras = "esfera inestable", id = 276, nivel = 20, espera = 10, mana = 30, alcance = 6 })
end

-- 277 Cadena de Rayos (nv 25): 15 + 2 por nivel a 25 + 3 por nivel de energía al objetivo y salta a 2 enemigos más
-- (a 3 casillas del anterior), un 20 % menos en cada salto.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local l, f, usados, desde = nv(creature), 1, {}, creature:getPosition()
		for _ = 1, 3 do
			desde:sendDistanceEffect(t:getPosition(), CONST_ANI_ENERGY)
			usados[t:getId()] = true
			doTargetCombatHealth(creature, t, COMBAT_ENERGYDAMAGE, -math.floor((15 + 2 * l) * f), -math.floor((25 + 3 * l) * f), CONST_ME_ENERGYHIT)
			desde = t:getPosition()
			t = Control.enemigos(desde, 3, usados)[1]
			if not t then
				break
			end
			f = f * 0.8
		end
		return true
	end
	regH(spell, { nombre = "Cadena de Rayos", palabras = "cadena de rayos", id = 277, nivel = 25, espera = 10, mana = 35, alcance = 5 })
end

-- 278 Gran Proyectil Arcano (nv 30): reemplaza a Proyectil Arcano. La palabra vieja lanzada por quien sabe este hace lo
-- mismo y comparten espera (maestro.lua).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 404)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)
	function onGetFormulaValuesGranProyectil(player, level, maglevel)
		return -(28 + level * 3.5), -(42 + level * 4.5)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGranProyectil")

	function Hechicero.granProyectil(creature, variant, desdeViejo)
		if desdeViejo and creature:getMana() < 18 then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		local ok = combat:execute(creature, variant)
		if ok and creature:isPlayer() then
			Talentos.devolverMana(creature, 18 * 0.03 * Talentos.rango(creature, "economia_arcana"))
			Hechicero.chispa(creature)
			Control.espera(creature, 88, 2000)
			Control.espera(creature, 278, 2000)
			if desdeViejo then
				Control.cobrarMana(creature, 8) -- el viejo cuesta 10; el Gran, 18
			end
		end
		return ok
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		return Hechicero.granProyectil(creature, variant, false)
	end
	spell:name("Gran Proyectil Arcano")
	spell:words("gran proyectil arcano")
	spell:group("attack")
	spell:vocation("hechicero;true")
	spell:id(278)
	spell:cooldown(2 * 1000)
	spell:groupCooldown(1000)
	spell:level(30)
	spell:mana(18)
	spell:needLearn(true)
	spell:range(4)
	spell:needCasterTargetOrDirection(true)
	spell:blockWalls(true)
	spell:register()
end

-- 279 Silencio (nv 35): el objetivo no puede lanzar hechizos 4 s (sus golpes a distancia y de magia no hacen daño;
-- el cuerpo a cuerpo, sí).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		Magia.silenciar(t, 4000)
		t:getPosition():sendMagicEffect(CONST_ME_SOUND_WHITE)
		return true
	end
	regH(spell, { nombre = "Silencio", palabras = "silencio", grupo = "support", id = 279, nivel = 35, espera = 25, mana = 25, alcance = 6 })
end

-- 280 Meteoro (nv 40 ✦): marca el suelo del objetivo y 1,5 s después cae: 40 + 4 por nivel a 60 + 6 por nivel de fuego en
-- 5×5. Quien se aparta a tiempo se libra.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local pid, centro, l = creature:getId(), t:getPosition(), nv(creature)
		Magia.pintar(centro, 2, CONST_ME_YELLOW_RINGS)
		addEvent(function()
			local p = Player(pid)
			if not p then
				return
			end
			Position(centro.x - 4, centro.y - 4, centro.z):sendDistanceEffect(centro, CONST_ANI_FIRE)
			Magia.pintar(centro, 2, CONST_ME_FIREAREA)
			Magia.area(p, centro, 2, COMBAT_FIREDAMAGE, 40 + 4 * l, 60 + 6 * l, CONST_ME_HITBYFIRE)
		end, 1500)
		return true
	end
	regH(spell, { nombre = "Meteoro", palabras = "meteoro", id = 280, nivel = 40, espera = 20, mana = 60, alcance = 6 })
end

-- 281 Polimorfia (nv 45): el objetivo es una oveja 8 s: no ataca ni se mueve. Cualquier daño lo rompe. No en jefes.
local ovejas = {} -- [monsterId] = hasta
do
	local function deshacer(m)
		ovejas[m:getId()] = nil
		m:removeCondition(CONDITION_OUTFIT, CONDITIONID_COMBAT, 4974)
		m:removeCondition(CONDITION_ROOTED, CONDITIONID_COMBAT, 0) -- Control.inmovil la pone sin subid
		m:removeCondition(CONDITION_PARALYZE, CONDITIONID_COMBAT, 4960)
		m:getPosition():sendMagicEffect(CONST_ME_POFF)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		if Control.esJefe(t) then
			creature:sendCancelMessage("Es demasiado poderoso.")
			return false
		end
		local o = Condition(CONDITION_OUTFIT)
		o:setParameter(CONDITION_PARAM_SUBID, 4974)
		o:setParameter(CONDITION_PARAM_TICKS, 8000)
		o:setOutfit({ lookType = 14 }) -- oveja
		t:addCondition(o)
		Control.inmovil(t, 8000)
		local mid, hasta = t:getId(), systemTime() + 8000
		ovejas[mid] = hasta
		t:registerEvent("HechiceroOveja")
		t:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		Magia.repetir(40, 200, function() -- sin presa mientras es oveja
			local m = Monster(mid)
			if not m or ovejas[mid] ~= hasta then
				return false
			end
			if systemTime() > hasta then
				ovejas[mid] = nil
				return false
			end
			m:setTarget(nil)
			m:setFollowCreature(nil)
		end, true)
		return true
	end
	regH(spell, { nombre = "Polimorfia", palabras = "polimorfia", grupo = "support", id = 281, nivel = 45, espera = 30, mana = 30, alcance = 6 })

	local ev = CreatureEvent("HechiceroOveja")
	function ev.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
		local h = ovejas[creature:getId()]
		if h and ptipo ~= COMBAT_HEALING and primary + secondary < 0 then
			if systemTime() <= h then
				deshacer(creature)
			else
				ovejas[creature:getId()] = nil
			end
		end
		return primary, ptipo, secondary, stipo
	end
	ev:register()
end

-- 282 Barrera de Maná (nv 50): 10 s en los que el daño sale de tu maná (todo el que tengas) y recibes un 20 % menos.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		local e = Condition(CONDITION_MANASHIELD)
		e:setParameter(CONDITION_PARAM_TICKS, 10000)
		e:setParameter(CONDITION_PARAM_MANASHIELD, p:getMaxMana())
		p:addCondition(e)
		local a = Condition(CONDITION_ATTRIBUTES)
		a:setParameter(CONDITION_PARAM_SUBID, 4976)
		a:setParameter(CONDITION_PARAM_TICKS, 10000)
		a:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, 80)
		a:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
		p:addCondition(a)
		p:getPosition():sendMagicEffect(CONST_ME_ENERGYAREA)
		return true
	end
	regH(spell, { nombre = "Barrera de Man\225", palabras = "barrera de mana", grupo = "support", id = 282, nivel = 50, espera = 60, mana = 40 })
end

-- 283 Gran Nova de Hielo (nv 60 ✦): reemplaza a Nova de Hielo: más daño y los alcanzados quedan congelados (inmóviles)
-- 2 s. Misma carga de 1,5 s; la palabra vieja lanzada por quien sabe esta hace lo mismo y comparten espera.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, 403)
	combat:setArea(createCombatArea(AREA_CIRCLE3X3))
	function onTargetCreatureGranNova(creature, target)
		if target:isMonster() then
			Control.inmovil(target, 2000 + 1000 * (creature and creature:isPlayer() and Talentos.rango(creature, "invierno_temprano") or 0))
		end
		return true
	end
	combat:setCallback(CALLBACK_PARAM_TARGETCREATURE, "onTargetCreatureGranNova")
	function onGetFormulaValuesGranNova(player, level, maglevel)
		local m = Talentos.mult(player, "aliento_gelido", 0.05)
		return -(20 + level * 3) * m, -(32 + level * 4) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGranNova")

	function Hechicero.granNova(player, variant, desdeViejo)
		if desdeViejo and player:getMana() < 45 then
			player:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		if desdeViejo then
			Control.cobrarMana(player, 15) -- la vieja cuesta 30; la Gran, 45
		end
		Control.espera(player, 118, 12000)
		Control.espera(player, 283, 12000)
		return Lanzamiento.iniciar(player, desdeViejo and 118 or 283, 45, "Gran Nova de Hielo", 1500, function(p)
			combat:execute(p, variant)
		end)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return combat:execute(creature, variant)
		end
		return Hechicero.granNova(p, variant, false)
	end
	regH(spell, { nombre = "Gran Nova de Hielo", palabras = "gran nova de hielo", id = 283, nivel = 60, espera = 12, mana = 45 })
end

-- 284 Espejo (nv 70): una imagen tuya a tu lado durante 6 s; los enemigos a 5 casillas la atacan a ella.
local IMAGEN = "Imagen Arcana"
do
	local mType = Game.createMonsterType(IMAGEN)
	mType:register({
		description = "una imagen arcana", experience = 0, outfit = { lookType = 130 }, health = 100, maxHealth = 100,
		race = "energy", corpse = 0, speed = 0, manaCost = 0,
		changeTarget = { interval = 4000, chance = 0 },
		flags = { summonable = true, attackable = true, hostile = true, convinceable = false, pushable = false, rewardBoss = false,
			illusionable = false, canPushItems = false, canPushCreatures = false, staticAttackChance = 100, targetDistance = 1,
			runHealth = 0, healthHidden = false, isBlockable = false },
		loot = {}, attacks = {}, defenses = { defense = 0, armor = 0 }, elements = {}, immunities = {}, events = {},
	})

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local pos = p and Control.casillaJunto(p, p:getPosition())
		if not pos then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		local img = Game.createMonster(IMAGEN, pos, true, true, p)
		if not img then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		img:setOutfit(p:getOutfit())
		img:setMaxHealth(p:getMaxHealth())
		img:addHealth(p:getMaxHealth())
		pos:sendMagicEffect(CONST_ME_ENERGYAREA)
		local iid, pid = img:getId(), p:getId()
		Magia.repetir(30, 200, function(i)
			local im, pl = Creature(iid), Player(pid)
			if not im then
				return false
			end
			if i >= 30 or not pl then
				im:getPosition():sendMagicEffect(CONST_ME_POFF)
				im:remove()
				return false
			end
			for _, m in ipairs(Control.enemigos(im:getPosition(), 5)) do
				local t = m:getTarget()
				if not t or t:getId() ~= iid then
					m:selectTarget(im)
				end
			end
		end, true)
		return true
	end
	regH(spell, { nombre = "Espejo", palabras = "espejo", grupo = "support", id = 284, nivel = 70, espera = 45, mana = 35 })
end

-- 285 Tormenta Elemental (nv 80): 6 s a tu alrededor (5×5): cada segundo fuego, hielo o rayo, 15 + 2 por nivel a
-- 25 + 3 por nivel (el hielo ralentiza un 30 %).
do
	local TIPOS = {
		{ COMBAT_FIREDAMAGE, CONST_ME_FIREAREA, CONST_ME_HITBYFIRE },
		{ COMBAT_ICEDAMAGE, CONST_ME_ICEAREA, CONST_ME_ICEATTACK },
		{ COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYAREA, CONST_ME_ENERGYHIT },
	}
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local pid, l = creature:getId(), nv(creature)
		Magia.repetir(6, 1000, function(i)
			local p = Player(pid)
			if not p then
				return false
			end
			local t, c = TIPOS[(i - 1) % 3 + 1], p:getPosition()
			Magia.pintar(c, 2, t[2])
			Magia.area(p, c, 2, t[1], 15 + 2 * l, 25 + 3 * l, t[3], function(m)
				if t[1] == COMBAT_ICEDAMAGE then
					Control.lento(m, 1500, 0.3)
				end
			end)
		end, true)
		return true
	end
	regH(spell, { nombre = "Tormenta Elemental", palabras = "tormenta elemental", id = 285, nivel = 80, espera = 30, mana = 80 })
end

-- 286 Robo de Maná (nv 90): 30 + 3 por nivel a 45 + 4 por nivel de energía al objetivo y recuperas el 20 % de tu maná.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local l = nv(creature)
		t:getPosition():sendDistanceEffect(creature:getPosition(), CONST_ANI_ENERGY)
		doTargetCombatHealth(creature, t, COMBAT_ENERGYDAMAGE, -(30 + 3 * l), -(45 + 4 * l), CONST_ME_ENERGYHIT)
		creature:addMana(math.floor(creature:getMaxMana() * 0.2))
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		return true
	end
	regH(spell, { nombre = "Robo de Man\225", palabras = "robo de mana", id = 286, nivel = 90, espera = 30, mana = 0, alcance = 5 })
end

-- 287 Cataclismo (nv 100 ✦): carga 2 s y gasta TODO tu maná (mínimo la mitad): 80 + 8 por nivel a 120 + 10 por nivel de
-- fuego y energía a los enemigos a 3 casillas (7×7).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p then
			return false
		end
		if p:getMana() < p:getMaxMana() / 2 then
			p:sendCancelMessage("Necesitas al menos la mitad de tu man\225.")
			return false
		end
		local todo = p:getMana()
		p:addMana(-todo)
		return Lanzamiento.iniciar(p, 287, todo, "Cataclismo", 2000, function(pl)
			local l, c = pl:getLevel(), pl:getPosition()
			Magia.pintar(c, 3, CONST_ME_FIREAREA)
			Magia.area(pl, c, 3, COMBAT_FIREDAMAGE, (80 + 8 * l) / 2, (120 + 10 * l) / 2, CONST_ME_HITBYFIRE)
			Magia.area(pl, c, 3, COMBAT_ENERGYDAMAGE, (80 + 8 * l) / 2, (120 + 10 * l) / 2, CONST_ME_ENERGYHIT)
		end)
	end
	regH(spell, { nombre = "Cataclismo", palabras = "cataclismo", id = 287, nivel = 100, espera = 180, mana = 0 })
end

-- Ramas (activas del árbol, filas 4/5/7 = los «30/50/70» del diseño; se aprenden al poner el punto: ramas_nuevas.lua) --
Talentos = Talentos or {}
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for id, nombre in pairs({ inflamar = "Inflamar", combustion = "Combusti\243n", lluvia_fuego = "Lluvia de Fuego",
	prision_hielo = "Prisi\243n de Hielo", ventisca = "Ventisca", cometa_hielo = "Cometa de Hielo", onda_arcana = "Onda Arcana",
	distorsion = "Distorsi\243n", singularidad = "Singularidad" }) do
	Talentos.ACTIVAS[id] = nombre
end

local SUB_INFLAMAR = 4975

-- Fuego · 318 Inflamar: el objetivo arde 6 golpes, uno cada 1,5 s, de 5 + 1 por nivel de fuego.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local c = Condition(CONDITION_FIRE, CONDITIONID_COMBAT)
		c:setParameter(CONDITION_PARAM_SUBID, SUB_INFLAMAR)
		c:setParameter(CONDITION_PARAM_OWNER, creature:getId())
		c:setParameter(CONDITION_PARAM_DELAYED, true)
		c:addDamage(6, 1500, -(5 + nv(creature)))
		t:addCondition(c)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_FIRE)
		t:getPosition():sendMagicEffect(CONST_ME_HITBYFIRE)
		return true
	end
	regH(spell, { nombre = "Inflamar", palabras = "inflamar", id = 318, espera = 8, mana = 25, alcance = 5 })
end

-- Fuego · 319 Combustión: cada enemigo que arde (Inflamar, Ardiendo de Bola de Fuego u otro fuego) a 6 casillas estalla:
-- 20 + 3 por nivel a 30 + 4 por nivel de fuego en 3×3 a su alrededor, y deja de arder.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local l, n = nv(creature), 0
		for _, m in ipairs(Control.enemigos(creature:getPosition(), 6)) do
			for _, sub in ipairs({ SUB_INFLAMAR, 4910, 0 }) do
				if m:getCondition(CONDITION_FIRE, CONDITIONID_COMBAT, sub) then
					m:removeCondition(CONDITION_FIRE, CONDITIONID_COMBAT, sub, true)
					local c = m:getPosition()
					Magia.pintar(c, 1, CONST_ME_FIREAREA)
					Magia.area(creature, c, 1, COMBAT_FIREDAMAGE, 20 + 3 * l, 30 + 4 * l, CONST_ME_HITBYFIRE)
					n = n + 1
					break
				end
			end
		end
		if n == 0 then
			creature:sendCancelMessage("No hay enemigos ardiendo cerca.")
			creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		end
		return true
	end
	regH(spell, { nombre = "Combusti\243n", palabras = "combustion", id = 319, espera = 15, mana = 40 })
end

-- Fuego · 320 Lluvia de Fuego: carga 2 s; 4 oleadas (una por segundo) de 20 + 3 por nivel a 30 + 4 por nivel de fuego en
-- 5×5 sobre donde estaba el objetivo.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p, t = creature:getPlayer(), ob(variant)
		if not p or not t then
			return false
		end
		local centro, l = t:getPosition(), nv(p)
		return Lanzamiento.iniciar(p, 320, 80, "Lluvia de Fuego", 2000, function(pl)
			local pid = pl:getId()
			Magia.repetir(4, 1000, function()
				local q = Player(pid)
				if not q then
					return false
				end
				Magia.pintar(centro, 2, CONST_ME_FIREAREA)
				Magia.area(q, centro, 2, COMBAT_FIREDAMAGE, 20 + 3 * l, 30 + 4 * l, CONST_ME_HITBYFIRE)
			end, true)
		end)
	end
	regH(spell, { nombre = "Lluvia de Fuego", palabras = "lluvia de fuego", id = 320, espera = 45, mana = 80, alcance = 6 })
end

-- Hielo · 321 Prisión de Hielo: 15 + 2 por nivel de hielo y el objetivo queda inmóvil 4 s (los jefes, 1 s).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local l = nv(creature)
		creature:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_SMALLICE)
		doTargetCombatHealth(creature, t, COMBAT_ICEDAMAGE, -(15 + 2 * l), -(15 + 2 * l), CONST_ME_ICEATTACK)
		if t:getHealth() > 0 then
			Control.inmovil(t, Control.esJefe(t) and 1000 or 4000, CONST_ME_ICETORNADO)
		end
		return true
	end
	regH(spell, { nombre = "Prisi\243n de Hielo", palabras = "prision de hielo", grupo = "support", id = 321, espera = 15, mana = 30, alcance = 5 })
end

-- Hielo · 322 Ventisca: 6 s en 5×5 sobre el objetivo: 10 + 1 por nivel a 16 + 2 por nivel de hielo por segundo; ralentiza 60 %.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local pid, centro, l = creature:getId(), t:getPosition(), nv(creature)
		Magia.repetir(6, 1000, function()
			local p = Player(pid)
			if not p then
				return false
			end
			Magia.pintar(centro, 2, CONST_ME_ICETORNADO)
			Magia.area(p, centro, 2, COMBAT_ICEDAMAGE, 10 + l, 16 + 2 * l, CONST_ME_ICEATTACK, function(m)
				Control.lento(m, 1500, 0.6)
			end)
		end, true)
		return true
	end
	regH(spell, { nombre = "Ventisca", palabras = "ventisca", id = 322, espera = 25, mana = 50, alcance = 5 })
end

-- Hielo · 323 Cometa de Hielo: carga 1,5 s; 60 + 6 por nivel a 90 + 8 por nivel de hielo en 3×3 sobre el objetivo y los
-- alcanzados quedan inmóviles 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p, t = creature:getPlayer(), ob(variant)
		if not p or not t then
			return false
		end
		local tid, l, centro = t:getId(), nv(p), t:getPosition()
		return Lanzamiento.iniciar(p, 323, 80, "Cometa de Hielo", 1500, function(pl)
			local tt = Creature(tid)
			local c = tt and tt:getPosition() or centro
			pl:getPosition():sendDistanceEffect(c, CONST_ANI_ICE)
			Magia.pintar(c, 1, CONST_ME_ICEAREA)
			Magia.area(pl, c, 1, COMBAT_ICEDAMAGE, 60 + 6 * l, 90 + 8 * l, CONST_ME_ICEATTACK, function(m)
				if m:getHealth() > 0 then
					Control.inmovil(m, 2000)
				end
			end)
		end)
	end
	regH(spell, { nombre = "Cometa de Hielo", palabras = "cometa de hielo", id = 323, espera = 60, mana = 80, alcance = 6 })
end

-- Arcano · 324 Onda Arcana: los enemigos a 2 casillas: 18 + 2 por nivel a 28 + 3 por nivel de energía; ralentiza 30 % 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local l, c = nv(creature), creature:getPosition()
		Magia.pintar(c, 2, CONST_ME_PURPLEENERGY)
		Magia.area(creature, c, 2, COMBAT_ENERGYDAMAGE, 18 + 2 * l, 28 + 3 * l, CONST_ME_ENERGYHIT, function(m)
			Control.lento(m, 2000, 0.3)
		end)
		return true
	end
	regH(spell, { nombre = "Onda Arcana", palabras = "onda arcana", id = 324, espera = 12, mana = 30 })
end

-- Arcano · 325 Distorsión: el objetivo aparece a 4 casillas de ti en la dirección contraria a ti y pierde a su presa.
-- (Si no hay sitio, lo más lejos que se pueda.) No en jefes.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t or not t:isMonster() then
			return false
		end
		if Control.esJefe(t) then
			creature:sendCancelMessage("Es demasiado poderoso.")
			return false
		end
		local yo, a = creature:getPosition(), t:getPosition()
		local sx = a.x > yo.x and 1 or a.x < yo.x and -1 or 0
		local sy = a.y > yo.y and 1 or a.y < yo.y and -1 or 0
		if sx == 0 and sy == 0 then
			sx = 1
		end
		local destino
		for d = 4, 1, -1 do
			local p = Position(yo.x + sx * d, yo.y + sy * d, yo.z)
			if Control.libre(t, p) then
				destino = p
				break
			end
		end
		if not destino then
			creature:sendCancelMessage(RETURNVALUE_NOTENOUGHROOM)
			return false
		end
		a:sendMagicEffect(CONST_ME_PURPLEENERGY)
		t:teleportTo(destino, true)
		t:setTarget(nil)
		t:setFollowCreature(nil)
		destino:sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end
	regH(spell, { nombre = "Distorsi\243n", palabras = "distorsion", grupo = "support", id = 325, espera = 20, mana = 30, alcance = 5 })
end

-- Arcano · 326 Singularidad: atrae a los enemigos a 4 casillas del objetivo a su lado; 1 s después, 40 + 5 por nivel a
-- 60 + 7 por nivel de energía a todos los que estén a 1 casilla de él.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local t = ob(variant)
		if not t then
			return false
		end
		local centro = t:getPosition()
		for _, m in ipairs(Control.enemigos(centro, 4, { [t:getId()] = true })) do
			if not Control.esJefe(m) and m:getPosition():getDistance(centro) > 1 then
				local p = Control.casillaJunto(m, centro, m:getPosition())
				if p then
					m:getPosition():sendDistanceEffect(p, CONST_ANI_ENERGY)
					m:teleportTo(p, true)
				end
			end
		end
		Magia.pintar(centro, 1, CONST_ME_PURPLEENERGY)
		local pid, l = creature:getId(), nv(creature)
		addEvent(function()
			local p = Player(pid)
			if p then
				Magia.pintar(centro, 1, CONST_ME_ENERGYAREA)
				Magia.area(p, centro, 1, COMBAT_ENERGYDAMAGE, 40 + 5 * l, 60 + 7 * l, CONST_ME_ENERGYHIT)
			end
		end, 1000)
		return true
	end
	regH(spell, { nombre = "Singularidad", palabras = "singularidad", id = 326, espera = 60, mana = 60, alcance = 6 })
end
