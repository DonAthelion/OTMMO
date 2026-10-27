-- Efectos de los talentos (tramo 1: habilidades propias y filas 1-2; algunos de filas más altas que son el mismo tipo).
-- Talentos.rango / Talentos.mult están en talentos.lua. Los que mejoran una habilidad existente viven en su hechizo
-- (clases/*.lua) y los de amenaza en amenaza.lua. Aquí: atributos, escudos que absorben, críticos y «al matar».

local SUB_ATRIB, SUB_REGEN, SUB_DEFENSA = 4950, 4951, 4952 -- equipo.lua usa 4900+

-- Atributos pasivos: id → function(rango) → { vida = %, mana = %, [CONDITION_PARAM_SKILL_*] = n }. Se suman.
local ATRIBUTOS = {
	robustez = function(r) return { vida = 2 * r } end,
	piel_curtida = function(r) return { vida = 3 * r } end,
	corazon_brasa = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	piel_ceniza = function(r) return { vida = ({ 3, 6, 10 })[r] } end, -- Brujo (las tres ramas)
	piel_ceniza_v = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	piel_ceniza_b = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	manantial_interior = function(r) return { mana = 2 * r } end,
	animo_sereno = function(r) return { mana = 2 * r } end,
	reserva_profunda = function(r) return { mana = 4 * r } end,
	brazo_pesado = function(r) return { [CONDITION_PARAM_SKILL_SWORD] = r, [CONDITION_PARAM_SKILL_AXE] = r, [CONDITION_PARAM_SKILL_CLUB] = r } end,
	ojo_de_halcon = function(r) return { [CONDITION_PARAM_SKILL_DISTANCE] = r } end,
	escudo_firme = function(r) return { [CONDITION_PARAM_SKILL_SHIELD] = r } end,
	-- Centinela y Trampero (23-oct)
	brazo_escudo = function(r) return { [CONDITION_PARAM_SKILL_SHIELD] = r } end,
	aguante = function(r) return { vida = 2 * r } end,
	temple = function(r) return { mana = 2 * r } end,
	pulso_firme = function(r) return { [CONDITION_PARAM_SKILL_DISTANCE] = r } end,
	piel_rastreador = function(r) return { vida = 2 * r } end,
	-- Bardo (27-oct; tools/talentos/bardo.json)
	brazo_ritmico = function(r) return { [CONDITION_PARAM_SKILL_CLUB] = r } end,
	cuero_tensado = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	aguante_coral = function(r) return { vida = 2 * r } end,
	tension = function(r) return { [CONDITION_PARAM_SKILL_SHIELD] = r } end,
	voz_templada = function(r) return { mana = 2 * r } end,
	garganta_hierro = function(r) return { vida = 2 * r } end,
	cuerdas_tensas = function(r) return { mana = 2 * r } end,
	alma_serena = function(r) return { mana = 2 * r } end,
	piel_coral = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	voz_firme = function(r) return { vida = 2 * r } end,
}

function Talentos.aplicar(player)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUB_ATRIB)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUB_DEFENSA)
	player:removeCondition(CONDITION_REGENERATION, CONDITIONID_DEFAULT, SUB_REGEN)
	local suma = {}
	for id, f in pairs(ATRIBUTOS) do
		local r = Talentos.rango(player, id)
		if r > 0 then
			for k, v in pairs(f(r)) do
				suma[k] = (suma[k] or 0) + v
			end
		end
	end
	if next(suma) then
		local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		c:setParameter(CONDITION_PARAM_SUBID, SUB_ATRIB)
		c:setParameter(CONDITION_PARAM_TICKS, -1)
		for k, v in pairs(suma) do
			if k == "vida" then
				c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 100 + v)
			elseif k == "mana" then
				c:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTSPERCENT, 100 + v)
			else
				c:setParameter(k, v)
			end
		end
		player:addCondition(c)
	end
	local pe = Talentos.rango(player, "piel_escarchada") + Talentos.rango(player, "piel_centinela") -- «recibes 1-5 % menos daño»
	if pe > 0 then
		local d = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		d:setParameter(CONDITION_PARAM_SUBID, SUB_DEFENSA)
		d:setParameter(CONDITION_PARAM_TICKS, -1)
		d:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, 100 - pe)
		player:addCondition(d)
	end
	local mc = Talentos.rango(player, "mente_clara") -- «+1-5 de maná cada 2 s»
	if mc > 0 then
		local g = Condition(CONDITION_REGENERATION, CONDITIONID_DEFAULT)
		g:setParameter(CONDITION_PARAM_SUBID, SUB_REGEN)
		g:setParameter(CONDITION_PARAM_TICKS, -1)
		g:setParameter(CONDITION_PARAM_MANAGAIN, mc)
		g:setParameter(CONDITION_PARAM_MANATICKS, 2000)
		player:addCondition(g)
	end
end

-- Escudos que absorben daño (Golpe de Escudo, Corteza Protectora): uno por jugador, el nuevo sustituye al viejo.
local escudos = {} -- [playerId] = { resto, hasta (ms), clave, ms }
-- clave: qué escudo es, para el panel de estados del cliente (estados.lua, opcode 121).
function Talentos.escudo(player, cantidad, ms, clave)
	escudos[player:getId()] = { resto = math.floor(cantidad), hasta = systemTime() + ms, clave = clave or "escudo", ms = ms }
	player:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
end

-- El escudo vivo de un jugador (o nil): { resto, hasta, clave, ms }. Lo lee estados.lua.
function Talentos.escudoDe(player)
	local e = escudos[player:getId()]
	if e and (e.resto <= 0 or systemTime() > e.hasta) then
		escudos[player:getId()] = nil
		return nil
	end
	return e
end

-- Ardiendo (Bola de Fuego): 3 golpes de fuego cada 2 s; Combustión Lenta lo sube.
function Talentos.ardiendo(player, target)
	local c = Condition(CONDITION_FIRE, CONDITIONID_COMBAT)
	c:setParameter(CONDITION_PARAM_SUBID, 4910)
	c:setParameter(CONDITION_PARAM_OWNER, player:getId())
	c:setParameter(CONDITION_PARAM_DELAYED, true)
	c:addDamage(3, 2000, -math.floor((4 + player:getLevel() / 2) * Talentos.mult(player, "combustion_lenta", 0.05)))
	target:addCondition(c)
end

local function critico(player)
	return Talentos.rango(player, "instinto_caza") + Talentos.rango(player, "ojo_del_depredador")
		+ Talentos.rango(player, "mente_ignea") + Talentos.rango(player, "ojo_del_pozo") + Talentos.rango(player, "ojo_trampero"),
		Talentos.rango(player, "ojo_de_la_tormenta") * 2 + Talentos.rango(player, "timbre_agrio") -- Timbre Agrio: Bardo
end

local MAGIA = { [COMBAT_FIREDAMAGE] = true, [COMBAT_ICEDAMAGE] = true, [COMBAT_ENERGYDAMAGE] = true, [COMBAT_EARTHDAMAGE] = true, [COMBAT_DEATHDAMAGE] = true }

-- Golpe de un jugador a un monstruo (lo llama amenaza.lua antes de sumar la amenaza). Devuelve los daños nuevos.
function Talentos.alGolpear(player, target, primary, ptipo, secondary, stipo, origin)
	local m = 1
	if ptipo == COMBAT_PHYSICALDAMAGE and origin == ORIGIN_MELEE then
		local arma = player:getSlotItem(CONST_SLOT_LEFT) or player:getSlotItem(CONST_SLOT_RIGHT)
		if arma and bit.band(ItemType(arma:getId()):getSlotPosition(), SLOTP_TWO_HAND) ~= 0 then
			m = m * Talentos.mult(player, "sin_escudo", 0.03)
		end
	end
	if origin == ORIGIN_RANGED then
		m = m * Talentos.mult(player, "flechas_templadas", 0.02)
	end
	if ptipo == COMBAT_ICEDAMAGE and target:hasCondition(CONDITION_PARALYZE) then
		m = m * Talentos.mult(player, "frio_penetrante", 0.02)
	end
	if Control then -- Marca del Cazador, Grilletes (Guardia Inamovible), trampas (Presa Atrapada): clases/control.lua
		m = m * Control.multMarcas(player, target)
	end
	if Magia then -- Pacto de Sangre, Despertar del Pozo (clases/magia.lua); canciones del Bardo
		m = m * Magia.multAtacante(player)
	end
	if Bardo and Bardo.alGolpear then -- Golpe Sonoro (clases/bardo.lua)
		Bardo.alGolpear(player, target, ptipo, origin)
	end
	local fisico, magico = critico(player)
	local prob = MAGIA[ptipo] and (fisico + magico) or fisico
	local critico = prob > 0 and math.random(100) <= prob
	if critico then
		m = m * 1.5
		target:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE)
	end
	if m == 1 then
		return primary, secondary
	end
	primary, secondary = math.floor(primary * m), math.floor(secondary * m)
	if critico then -- rótulo «CRÍTICO» del cliente (client/otclient/modules/game_impacto, opcode 110)
		player:sendExtendedOpcode(110, ("K|%d|%d"):format(target:getId(), math.abs(primary) + math.abs(secondary)))
	end
	return primary, secondary
end

-- Lo que recibe un jugador: curas con crítico (Pulso Verde), escudo, Piel de Hierro, Represalia.
local defensa = CreatureEvent("TalentosDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo == COMBAT_HEALING then
		local pv = attacker and attacker:isPlayer() and Talentos.rango(attacker, "pulso_verde") or 0
		if pv > 0 and math.random(100) <= 2 * pv then
			creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			return primary * 2, ptipo, secondary, stipo
		end
		return primary, ptipo, secondary, stipo
	end
	-- El daño llega en NEGATIVO: Canary llama a healthchange antes de pasarlo a positivo (game.cpp, combatChangeHealth).
	-- Con math.max(0, daño - x) todo el daño físico a jugadores quedaba en 0 (bandidos sin daño, 22-oct).
	if ptipo == COMBAT_PHYSICALDAMAGE then
		local ph = Talentos.rango(creature, "piel_hierro")
		if ph > 0 then
			primary = math.min(0, primary + ph)
		end
		local rep = Talentos.rango(creature, "represalia")
		if rep > 0 and attacker and origin == ORIGIN_MELEE and math.random(100) <= 3 * rep then
			local v = math.floor(-primary / 2)
			if v > 0 then
				doTargetCombatHealth(creature, attacker, COMBAT_PHYSICALDAMAGE, -v, -v, CONST_ME_BLOCKHIT)
			end
		end
	end
	local e = escudos[creature:getId()]
	if e then
		if systemTime() > e.hasta then
			escudos[creature:getId()] = nil
		else
			local quita = math.min(e.resto, -primary)
			primary, e.resto = primary + quita, e.resto - quita
			if e.resto <= 0 then
				escudos[creature:getId()] = nil
			end
		end
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

-- Al matar: Sed de Sangre (vida) y Rocío Tormentoso (vida y maná). EventCallback y no onKill: Canary avisa en el log
-- de cada muerte si se usa el onKill viejo.
local matar = EventCallback("TalentosAlMatar")
function matar.playerOnKill(player, target)
	if not player or not target or not target:isMonster() or target:getMaster() then
		return true
	end
	local ss, rt = Talentos.rango(player, "sed_sangre"), Talentos.rango(player, "rocio_tormentoso")
	if ss + rt > 0 then
		player:addHealth(math.floor(player:getMaxHealth() * 0.02 * (ss + rt)))
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	end
	if rt > 0 then
		player:addMana(math.floor(player:getMaxMana() * 0.02 * rt))
	end
	return true
end
matar:register()

local entrar = CreatureEvent("TalentosEfectosLogin")
function entrar.onLogin(player)
	player:registerEvent("TalentosDefensa")
	return true
end
entrar:register()
