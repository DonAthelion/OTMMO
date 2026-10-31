-- Habilidades propias de cada rama (se aprenden al elegirla en talentos.lua; needLearn). Diseño: tools/talentos/*.json.
-- Los nombres (cp1252) tienen que coincidir con firma.nombre de datos.lua: learnSpell/forgetSpell van por nombre.
-- ids 201-210 = orden de generar-talentos.py; el cliente los usa para la recarga (gamelib/spells.lua).
-- Canary no carga los scripts en orden: aquí solo se usa Talentos.* dentro de las funciones, nunca al cargar.
-- Con carga: guardar el id del objetivo y crear Variant(id) al terminar (el variant del lanzamiento no sirve después;
-- igual que Lluvia de Flechas en clases/cazador.lua).

local function deRama(player, espec)
	if Talentos.espec(player) ~= espec then
		player:sendCancelMessage("No conoces esa habilidad.")
		return false
	end
	return true
end

local function registrar(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo)
	spell:vocation(d.vocacion .. ";true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(Talentos and Talentos.NIVEL_ESPEC or 10)
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
	end
	if d.nombreJugador then
		-- Parámetro = nombre del aliado, resuelto en Lua (Magia.aliadoDe); sin él, uno mismo. SIN hasPlayerNameParam:
		-- con él Canary busca el nombre vacío y rechaza «floracion» a secas («A player with this name is not online»)
		-- antes de llegar a onCastSpell, que es justo lo que manda el botón de la barra.
		spell:hasParams(true)
		spell:allowOnSelf(true)
		spell:isAggressive(false)
	end
	spell:register()
end

local function objetivo(variant)
	local n = variant and variant:getNumber()
	return n and n > 0 and Creature(n) or nil
end

-- Daño en el tiempo (sangrado, quemadura) que cuenta como del jugador para la amenaza.
local function dot(player, target, tipo, subId, golpes, cada, valor, efecto)
	local c = Condition(tipo, CONDITIONID_COMBAT)
	c:setParameter(CONDITION_PARAM_SUBID, subId)
	c:setParameter(CONDITION_PARAM_OWNER, player:getId())
	c:setParameter(CONDITION_PARAM_DELAYED, true)
	c:addDamage(golpes, cada, -math.max(1, math.floor(valor)))
	target:addCondition(c)
	if efecto then
		target:getPosition():sendMagicEffect(efecto)
	end
end

-- 201 Protector · Golpe de Escudo: golpe con el triple de amenaza y escudo que absorbe 20 + 2/nivel durante 6 s.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_BLOCKHIT)
	combat:setParameter(COMBAT_PARAM_BLOCKARMOR, 1)
	function onGetFormulaValuesGolpeEscudo(player, level, maglevel)
		return -(8 + level * 1.6), -(14 + level * 2.4)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesGolpeEscudo")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "protector") then
			return false
		end
		local target = objetivo(variant)
		local vida = target and target:getHealth()
		if not combat:execute(player, variant) then
			return false
		end
		if target and target:isMonster() and Amenaza then -- triple: el daño ya sumó ×2 (Guardián); +2 veces el daño más
			Amenaza.sumar(target, player, math.max(0, vida - target:getHealth()) * 2 * 2)
			Amenaza.reevaluar(target)
		end
		local absorbe = (20 + player:getLevel() * 2) * Talentos.mult(player, "juramento_escudo", 0.10)
		Talentos.escudo(player, absorbe, 6000, "golpe_escudo")
		return true
	end
	registrar(spell, { nombre = "Golpe de Escudo", palabras = "golpe de escudo", grupo = "attack", vocacion = "guardian",
		id = 201, espera = 6, mana = 15, alcance = 1 })
end

-- 202 Verdugo · Tajo Sangriento: golpe físico + 6 s de sangrado por otro tanto del golpe.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_DRAWBLOOD)
	combat:setParameter(COMBAT_PARAM_BLOCKARMOR, 1)
	function onGetFormulaValuesTajo(player, level, maglevel)
		return -(12 + level * 2), -(20 + level * 3)
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesTajo")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "verdugo") then
			return false
		end
		local target = objetivo(variant)
		local vida = target and target:getHealth()
		if not combat:execute(player, variant) then
			return false
		end
		if target and target:getHealth() > 0 then
			local golpe = math.max(1, vida - target:getHealth())
			local segundos = 6 + Talentos.rango(player, "desgarro_profundo") -- Desgarro Profundo: +1/2/3 s (fila 3)
			local golpes = math.floor(segundos / 2)
			dot(player, target, CONDITION_BLEEDING, 4920, golpes, 2000,
				golpe / golpes * Talentos.mult(player, "filo_hambriento", 0.06), CONST_ME_DRAWBLOOD)
		end
		return true
	end
	registrar(spell, { nombre = "Tajo Sangriento", palabras = "tajo sangriento", grupo = "attack", vocacion = "guardian",
		id = 202, espera = 6, mana = 15, alcance = 1 })
end

-- 203 Bestias · Orden de Caza: el lobo salta junto al objetivo y lo muerde fuerte. Sin lobo no se puede.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "bestias") then
			return false
		end
		local lobo
		for _, s in ipairs(player:getSummons()) do
			if s:getName() == "Lobo Companero" then
				lobo = s
			end
		end
		local target = objetivo(variant)
		if not lobo or not target then
			player:sendCancelMessage("Necesitas a tu lobo (Llamar al Lobo).")
			return false
		end
		if lobo:getPosition():getDistance(target:getPosition()) > 1 then
			local libre = target:getPosition()
			for _, d in ipairs({ DIRECTION_NORTH, DIRECTION_EAST, DIRECTION_SOUTH, DIRECTION_WEST }) do
				local p = Position(libre)
				p:getNextPosition(d)
				local tile = Tile(p)
				if tile and tile:isWalkable() and not tile:getTopCreature() then
					lobo:getPosition():sendMagicEffect(CONST_ME_POFF)
					lobo:teleportTo(p)
					break
				end
			end
		end
		local l = player:getLevel()
		local m = Talentos.mult(player, "fauces_hambrientas", 0.04)
		local vida = target:getHealth()
		doTargetCombatHealth(player, target, COMBAT_PHYSICALDAMAGE, -math.floor((10 + l * 2) * m), -math.floor((16 + l * 3) * m), CONST_ME_DRAWBLOOD)
		lobo:setTarget(target)
		if target:getHealth() > 0 then
			local md = Talentos.rango(player, "mordida_desgarradora") -- fila 3: sangrado del 6-30 % del golpe en 6 s
			if md > 0 then
				dot(player, target, CONDITION_BLEEDING, 4925, 3, 2000, math.max(0, vida - target:getHealth()) * 0.06 * md / 3, CONST_ME_DRAWBLOOD)
			end
			local pm = Talentos.rango(player, "presa_marcada") -- fila 3: tus bestias le hacen un 5-15 % más 8 s
			if pm > 0 then
				Talentos.marcarPresa(player, target, 8000, 1 + 0.05 * pm)
				target:getPosition():sendMagicEffect(CONST_ME_YELLOW_RINGS)
			end
		end
		return true
	end
	registrar(spell, { nombre = "Orden de Caza", palabras = "orden de caza", grupo = "attack", vocacion = "cazador",
		id = 203, espera = 6, mana = 15, alcance = 7 })
end

-- Sangre Fría (Puntería, fila 5): tras Tiro Tensado, el siguiente Disparo Certero tiene un 33/66/100 % de crítico
-- (15 s). Lo consume Disparo Certero (clases/cazador.lua).
local tiroTensado = {} -- [playerId] = hasta (ms)
function Talentos.critTrasTiro(player)
	local h = tiroTensado[player:getId()]
	tiroTensado[player:getId()] = nil
	if h and systemTime() <= h then
		return ({ 33, 66, 100 })[Talentos.rango(player, "sangre_fria")] or 0
	end
	return 0
end

-- 204 Puntería · Tiro Tensado: 2 s tensando el arco (moverse lo corta) y una flecha muy fuerte. Gasta una flecha.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_HITAREA)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ARROW)
	function onGetFormulaValuesTiro(player, level, maglevel) -- Ojo Implacable (fila 6): +5-25 %
		local m = Talentos.mult(player, "ojo_implacable", 0.05)
		return -(25 + level * 4) * m, -(40 + level * 5) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesTiro")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "punteria") then
			return false
		end
		-- la flecha va en el carcaj (31-oct: antes se miraba la ranura de munición, siempre vacía, y no salía nunca)
		local municion = Cazador and Cazador.flechaCargada and Cazador.flechaCargada(player)
		if not municion then
			player:sendCancelMessage("No te quedan flechas.")
			return false
		end
		local id = variant:getNumber()
		local ms = 2000 - 200 * Talentos.rango(player, "respiracion_contenida")
		return Lanzamiento.iniciar(player, 204, 20, "Tiro Tensado", ms, function(p)
			local f = Cazador and Cazador.flechaCargada and Cazador.flechaCargada(p)
			if not f then
				p:addMana(20)
				return p:sendCancelMessage("No te quedan flechas.")
			end
			if Creature(id) then
				f:remove(1)
				combat:execute(p, Variant(id))
				if Talentos.rango(p, "sangre_fria") > 0 then -- Sangre Fría (fila 5): el próximo Disparo Certero, crítico
					tiroTensado[p:getId()] = systemTime() + 15000
				end
			end
		end)
	end
	registrar(spell, { nombre = "Tiro Tensado", palabras = "tiro tensado", grupo = "attack", vocacion = "cazador",
		id = 204, espera = 8, mana = 20, alcance = 7 })
end

-- 205 Sanación · Floración: cura al instante 15 + 2/nivel (+50 % si el aliado está bajo el 35 %) y 9 s de cura en el
-- tiempo. Se lanza como Curación Directa: floracion "Nombre
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "sanacion") then
			return false
		end
		local target = Magia.aliadoDe(player, variant, 5)
		if not target then
			return false
		end
		local l = player:getLevel()
		local cura = (15 + l * 2) * (target:getHealth() < target:getMaxHealth() * 0.35 and 1.5 or 1)
		local antes = target:getHealth()
		doTargetCombatHealth(player, target, COMBAT_HEALING, math.floor(cura), math.floor(cura * 1.15), CONST_ME_MAGIC_GREEN)
		local fp = Talentos.rango(player, "floracion_perenne") -- fila 6: escudo del 4-20 % de lo curado, 6 s
		if fp > 0 and target:getHealth() > antes then
			Talentos.escudo(target, (target:getHealth() - antes) * 0.04 * fp, 6000, "floracion")
		end
		Talentos.marcarFloracion(player, target, 9000) -- Espinas del Retoño (fila 4; talentos/efectos.lua)
		local hot = Condition(CONDITION_REGENERATION)
		hot:setParameter(CONDITION_PARAM_SUBID, 2)
		hot:setParameter(CONDITION_PARAM_TICKS, 9000)
		-- Brotes Tenaces (fila 5): la cura en el tiempo +6-30 %
		hot:setParameter(CONDITION_PARAM_HEALTHGAIN, math.floor((4 + math.floor(l / 2)) * Talentos.mult(player, "brotes_tenaces", 0.06)))
		hot:setParameter(CONDITION_PARAM_HEALTHTICKS, 1500)
		hot:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
		target:addCondition(hot)
		return true
	end
	registrar(spell, { nombre = "Floraci\243n", palabras = "floracion", grupo = "healing", vocacion = "druida",
		id = 205, espera = 4, mana = 20, nombreJugador = true })
end

-- 206 Amparo · Corteza Protectora: un aliado (o tú) absorbe 20 + 4/nivel de daño durante 12 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "amparo") then
			return false
		end
		local target = Magia.aliadoDe(player, variant, 5)
		if not target then
			return false
		end
		local absorbe = (20 + player:getLevel() * 4) * Talentos.mult(player, "corteza_gruesa", 0.04)
		Talentos.escudo(target, absorbe, 12000, "corteza", player:getId()) -- de: Estallido de Corteza (fila 3)
		local cp = Talentos.rango(player, "corteza_pronta") -- fila 5: espera 0,5-2,5 s menor
		if cp > 0 then
			Talentos.acortarEspera(player, 206, 6000 - 500 * cp)
		end
		Talentos.manaBosque(player, 20) -- Maná del Bosque (fila 6)
		local rapido = Talentos.rango(player, "corteza_ligera")
		if rapido > 0 then
			local h = Condition(CONDITION_HASTE)
			h:setParameter(CONDITION_PARAM_SUBID, 4921)
			h:setParameter(CONDITION_PARAM_TICKS, 12000)
			h:setParameter(CONDITION_PARAM_SPEED, 4 * rapido)
			target:addCondition(h)
		end
		target:getPosition():sendMagicEffect(CONST_ME_PLANTATTACK)
		return true
	end
	registrar(spell, { nombre = "Corteza Protectora", palabras = "corteza protectora", grupo = "support", vocacion = "druida",
		id = 206, espera = 6, mana = 20, nombreJugador = true })
end

-- 207 Tormenta · Furia del Cielo: 1 s de carga y un rayo de energía (unos 20 + 4/nivel).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_ENERGYHIT)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)
	function onGetFormulaValuesFuria(player, level, maglevel)
		local m = Talentos.mult(player, "chispa_salvaje", 0.03)
		return -(16 + level * 3) * m, -(24 + level * 5) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesFuria")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "tormenta") then
			return false
		end
		local id = variant:getNumber()
		local ms = 1000 - 200 * Talentos.rango(player, "carga_breve")
		return Lanzamiento.iniciar(player, 207, 20, "Furia del Cielo", ms, function(p)
			local t = Creature(id)
			if not t then
				return
			end
			local antes = t:getHealth()
			combat:execute(p, Variant(id))
			local hecho = math.max(0, antes - (Creature(id) and t:getHealth() or 0))
			local rt = Talentos.rango(p, "retumbo") -- fila 4: 6-30 % de alcanzar a otro enemigo cercano
			if rt > 0 and math.random(100) <= 6 * rt then
				local otro = Control.enemigos(t:getPosition(), 3, { [id] = true })[1]
				if otro then
					t:getPosition():sendDistanceEffect(otro:getPosition(), CONST_ANI_ENERGY)
					local a2 = otro:getHealth()
					combat:execute(p, Variant(otro:getId()))
					hecho = hecho + math.max(0, a2 - (Creature(otro:getId()) and otro:getHealth() or 0))
				end
			end
			local sr = Talentos.rango(p, "savia_de_rayo") -- fila 6: te cura el 1-5 % del daño
			if sr > 0 and hecho > 0 then
				p:addHealth(math.max(1, math.floor(hecho * 0.01 * sr)))
			end
		end)
	end
	registrar(spell, { nombre = "Furia del Cielo", palabras = "furia del cielo", grupo = "attack", vocacion = "druida",
		id = 207, espera = 3, mana = 20, alcance = 5 })
end

-- 208 Fuego · Bola de Fuego: 1,2 s de carga; daño de fuego y Ardiendo 6 s (fuego cada 2 s).
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_FIREDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_FIREAREA)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_FIRE)
	function onGetFormulaValuesBola(player, level, maglevel)
		local m = Talentos.mult(player, "brasas_vivas", 0.03)
		return -(20 + level * 3) * m, -(32 + level * 4) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesBola")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "fuego") then
			return false
		end
		local id = variant:getNumber()
		local ms = 1200 - 100 * Talentos.rango(player, "manos_ardientes")
		Talentos.devolverMana(player, 20 * 0.04 * Talentos.rango(player, "combustible")) -- Combustible (fila 4)
		return Lanzamiento.iniciar(player, 208, 20, "Bola de Fuego", ms, function(p)
			local target = Creature(id)
			if target and combat:execute(p, Variant(id)) and target:getHealth() > 0 then
				Talentos.ardiendo(p, target)
			end
		end)
	end
	registrar(spell, { nombre = "Bola de Fuego", palabras = "bola de fuego", grupo = "attack", vocacion = "hechicero",
		id = 208, espera = 4, mana = 20, alcance = 5 })
end

-- 209 Hielo · Lanza de Escarcha: 1,5 s de carga; daño de hielo y ralentiza un 40 % durante 4 s.
do
	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ICEDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_ICEATTACK)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ICE)
	function onGetFormulaValuesLanza(player, level, maglevel)
		local m = Talentos.mult(player, "filo_helado", 0.03)
		return -(18 + level * 3) * m, -(28 + level * 4) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesLanza")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "hielo") then
			return false
		end
		local id = variant:getNumber()
		local carga = 1500 - 100 * Talentos.rango(player, "ventisca_constante") -- Ventisca Constante (fila 5)
		return Lanzamiento.iniciar(player, 209, 20, "Lanza de Escarcha", carga, function(p)
			local target = Creature(id)
			if target and combat:execute(p, Variant(id)) and target:getHealth() > 0 then
				local lento = Condition(CONDITION_PARALYZE)
				lento:setParameter(CONDITION_PARAM_TICKS, 4000 + 1000 * Talentos.rango(p, "invierno_temprano"))
				lento:setFormula(-0.4, 0, -0.4, 0)
				target:addCondition(lento)
				local eq = Talentos.rango(p, "escarcha_quebradiza") -- fila 3: 10-30 % de congelarlo 2 s
				if eq > 0 and math.random(100) <= 10 * eq then
					Control.inmovil(target, 2000, CONST_ME_ICETORNADO)
				end
			end
		end)
	end
	registrar(spell, { nombre = "Lanza de Escarcha", palabras = "lanza de escarcha", grupo = "attack", vocacion = "hechicero",
		id = 209, espera = 3, mana = 20, alcance = 5 })
end

-- 210 Arcano · Descarga Arcana: 1 s de carga; cada uso suma una Carga Arcana (+20 % de daño y +50 % de coste, máx. 4,
-- se pierden a los 15 s sin lanzar). El maná se cobra aquí (spell:mana(0)) porque el coste cambia.
do
	local cargas = {} -- [playerId] = { n, hasta }
	Talentos.cargasArcanas = function(player)
		local c = cargas[player:getId()]
		return (c and c.hasta > os.time()) and c.n or 0
	end
	-- Chispa Errante (Arcano, fila 5): una Carga Arcana más (sin pasar de 4).
	Talentos.sumarCargaArcana = function(player)
		cargas[player:getId()] = { n = math.min(4, Talentos.cargasArcanas(player) + 1), hasta = os.time() + 15 }
		player:say(("Cargas arcanas: %d"):format(cargas[player:getId()].n), TALKTYPE_MONSTER_SAY)
	end
	-- Para el panel de estados (estados.lua): cargas y cuándo se pierden (os.time()), o nil.
	Talentos.cargasArcanasInfo = function(player)
		local c = cargas[player:getId()]
		if c and c.hasta > os.time() then
			return c.n, c.hasta
		end
	end

	local combat = Combat()
	combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
	combat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_PURPLEENERGY)
	combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)
	function onGetFormulaValuesDescarga(player, level, maglevel)
		local n = Talentos.cargasArcanas(player)
		local m = Talentos.mult(player, "pulso_arcano", 0.03) * (1 + (0.2 + 0.02 * Talentos.rango(player, "resonancia")) * n)
		return -(12 + level * 2) * m, -(20 + level * 3) * m
	end
	combat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesDescarga")

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local player = creature:getPlayer()
		if not player or not deRama(player, "arcano") then
			return false
		end
		local n = Talentos.cargasArcanas(player)
		local coste = math.floor(15 * (1 + 0.5 * n) * (1 - 0.03 * Talentos.rango(player, "economia_arcana")))
		if player:getMana() < coste then
			player:sendCancelMessage(RETURNVALUE_NOTENOUGHMANA)
			return false
		end
		player:addMana(-coste)
		player:addManaSpent(coste)
		local id = variant:getNumber()
		return Lanzamiento.iniciar(player, 210, coste, "Descarga Arcana", 1000, function(p)
			local ok = false
			-- Sobrecarga (fila 4): con 4 Cargas Arcanas, +4-20 % de crítico
			local extra = Talentos.cargasArcanas(p) >= 4 and 4 * Talentos.rango(p, "sobrecarga") or 0
			Talentos.conCritico(p, extra, function()
				ok = Creature(id) and combat:execute(p, Variant(id))
			end)
			if ok then
				cargas[p:getId()] = { n = math.min(4, Talentos.cargasArcanas(p) + 1), hasta = os.time() + 15 }
				p:say(("Cargas arcanas: %d"):format(cargas[p:getId()].n), TALKTYPE_MONSTER_SAY)
			end
		end)
	end
	registrar(spell, { nombre = "Descarga Arcana", palabras = "descarga arcana", grupo = "attack", vocacion = "hechicero",
		id = 210, espera = 2, mana = 0, alcance = 5 })
end
