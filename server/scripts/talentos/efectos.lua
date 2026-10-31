-- Efectos de los talentos (filas 1-7 de las 18 ramas; tools/talentos/*.json, vault OT-MMO/talentos/talentos.md).
-- Talentos.rango / Talentos.mult están en talentos.lua. Los que mejoran una habilidad existente viven en su hechizo
-- (clases/*.lua, talentos/firmas.lua, ramas_nuevas.lua) y los de amenaza en amenaza.lua (Talentos.multAmenaza*).
-- Aquí: atributos, escudos que absorben, críticos, «al golpear», «al recibir daño», «al matar», mascotas y lo que
-- pasa al lanzar (Talentos.alLanzar, desde Lanzamiento.permitir). Talentos filas 3-7 en efectos_filas.lua.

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
	-- Gunslinger (27-oct; tools/talentos/gunslinger.json)
	mano_firme = function(r) return { [CONDITION_PARAM_SKILL_DISTANCE] = r } end,
	ojo_entrenado = function(r) return { [CONDITION_PARAM_SKILL_DISTANCE] = r } end,
	brazo_retroceso = function(r) return { [CONDITION_PARAM_SKILL_DISTANCE] = r } end,
	cuero_forajido = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	abrigo_lona = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	mandil_fundicion = function(r) return { vida = ({ 3, 6, 10 })[r] } end,
	temple_tirador = function(r) return { mana = 2 * r } end,
	-- filas 3-7 (27-oct)
	fruto_del_roble = function(r) return { vida = 2 * r } end, -- Druida Sanación
	raiz_del_hogar = function(r) return { vida = 2 * r } end, -- Druida Amparo
	corteza_de_pedernal = function(r) return { vida = 2 * r } end, -- Druida Tormenta
	hielo_interior = function(r) return { vida = 2 * r } end, -- Hechicero Hielo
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
	local pe = Talentos.rango(player, "piel_escarchada") + Talentos.rango(player, "piel_centinela")
		+ Talentos.rango(player, "chaleco_cuero") + Talentos.rango(player, "hombros_yunque") -- Gunslinger -- «recibes 1-5 % menos daño»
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

-- Escudos que absorben daño (Golpe de Escudo, Corteza Protectora, Coral, Último Bastión...): uno por jugador. El nuevo
-- sustituye al viejo salvo que al viejo le quede más (así un escudo pequeño no borra uno grande).
-- de = id de quien lo puso (Estallido de Corteza: al romperse, el Druida que la puso hace daño alrededor).
local escudos = {} -- [playerId] = { resto, total, hasta (ms), clave, ms, de }
-- clave: qué escudo es, para el panel de estados del cliente (estados.lua, opcode 121).
function Talentos.escudo(player, cantidad, ms, clave, de)
	local viejo = Talentos.escudoDe(player)
	if viejo and viejo.resto > math.floor(cantidad) then
		viejo.hasta = math.max(viejo.hasta, systemTime() + ms)
		return
	end
	escudos[player:getId()] = { resto = math.floor(cantidad), total = math.floor(cantidad), hasta = systemTime() + ms,
		clave = clave or "escudo", ms = ms, de = de }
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

-- Fuego de los hechizos del jugador (Ardiendo de Bola de Fuego, Inflamar) o de un monstruo: ¿arde?
local SUBS_FUEGO = { 4910, 4975, 4994, 0 }
function Talentos.arde(c)
	for _, sub in ipairs(SUBS_FUEGO) do
		if c:getCondition(CONDITION_FIRE, CONDITIONID_COMBAT, sub) then
			return true
		end
	end
	return false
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

-- Quemadura corta (Piel de Brasa, Escudo de Brasas): 3 golpes de fuego cada 2 s a quien te golpea.
local function quemar(player, target)
	local c = Condition(CONDITION_FIRE, CONDITIONID_COMBAT)
	c:setParameter(CONDITION_PARAM_SUBID, 4994)
	c:setParameter(CONDITION_PARAM_OWNER, player:getId())
	c:setParameter(CONDITION_PARAM_DELAYED, true)
	c:addDamage(3, 2000, -math.floor(4 + player:getLevel() / 2))
	target:addCondition(c)
	target:getPosition():sendMagicEffect(CONST_ME_HITBYFIRE)
end

-- Contexto del golpe en curso: los hechizos que tienen su propio crítico (Estribillo en Redoble, Sobrecarga en
-- Descarga Arcana, Sangre Fría en Disparo Certero, Pudrición en los daños en el tiempo del Brujo) lo ponen alrededor
-- de su golpe: Talentos.conCritico(player, prob, function() ... end). doTargetCombatHealth y combat:execute llaman al
-- onHealthChange del objetivo en el acto, así que el contexto llega a alGolpear.
local critExtra = {} -- [playerId] = prob extra
function Talentos.conCritico(player, prob, fn)
	local pid = player:getId()
	local antes = critExtra[pid]
	critExtra[pid] = (antes or 0) + (prob or 0)
	local ok, err = pcall(fn)
	critExtra[pid] = antes
	if not ok then
		logger.error("[Talentos] conCritico: {}", tostring(err))
	end
end

local function critico(player)
	return Talentos.rango(player, "instinto_caza") + Talentos.rango(player, "ojo_del_depredador")
		+ Talentos.rango(player, "mente_ignea") + Talentos.rango(player, "ojo_del_pozo") + Talentos.rango(player, "ojo_trampero")
		+ Talentos.rango(player, "ojo_compartido"), -- Ojo Compartido (Bestias): tú y tus bestias
		Talentos.rango(player, "ojo_de_la_tormenta") * 2 + Talentos.rango(player, "timbre_agrio") -- Timbre Agrio: Bardo
end

local MAGIA = { [COMBAT_FIREDAMAGE] = true, [COMBAT_ICEDAMAGE] = true, [COMBAT_ENERGYDAMAGE] = true, [COMBAT_EARTHDAMAGE] = true, [COMBAT_DEATHDAMAGE] = true }

-- Inmóvil (Control.inmovil: raíz sin subid) o congelado: lo que pide Quebrar.
local function congelado(c)
	return c:hasCondition(CONDITION_ROOTED) or c:hasCondition(CONDITION_PARALYZE, 4960)
end

-- Ralentizado o inmóvil (Sangre Fría del Hielo): parálisis con cualquiera de nuestros subid o la del monstruo (0).
local function frenado(c)
	return c:hasCondition(CONDITION_PARALYZE) or c:hasCondition(CONDITION_PARALYZE, 4960) or c:hasCondition(CONDITION_PARALYZE, 4961)
		or c:hasCondition(CONDITION_ROOTED)
end

-- Multiplicador del daño crítico: ×1,5 y los «tus críticos hacen X % más daño».
local function multCritico(player, ptipo)
	local m = 1.5 * Talentos.mult(player, "ceniza_ardiente", 0.10) * Talentos.mult(player, "golpe_letal", 0.10)
		* Talentos.mult(player, "tormenta_creciente", 0.05) * Talentos.mult(player, "mano_verdugo", 0.10)
		* Talentos.mult(player, "bala_expansiva", 0.10) -- Bala Expansiva (Tirador)
	if ptipo == COMBAT_FIREDAMAGE then
		m = m * Talentos.mult(player, "calor_abrasador", 0.10) -- Calor Abrasador: solo el fuego
	end
	return m
end

local furia = {} -- [playerId] = true: Furia Creciente, el próximo golpe tras un crítico pega más

-- Golpe de un jugador a un monstruo (lo llama amenaza.lua antes de sumar la amenaza). Devuelve los daños nuevos.
function Talentos.alGolpear(player, target, primary, ptipo, secondary, stipo, origin)
	local m = 1
	local melee = ptipo == COMBAT_PHYSICALDAMAGE and origin == ORIGIN_MELEE
	if melee then
		local arma = player:getSlotItem(CONST_SLOT_LEFT) or player:getSlotItem(CONST_SLOT_RIGHT)
		if arma and bit.band(ItemType(arma:getId()):getSlotPosition(), SLOTP_TWO_HAND) ~= 0 then
			m = m * Talentos.mult(player, "sin_escudo", 0.03)
		end
		m = m * Talentos.mult(player, "furia_trovador", 0.02) -- Furia del Trovador (Canción de Guerra)
	end
	if origin == ORIGIN_RANGED then
		m = m * Talentos.mult(player, "flechas_templadas", 0.02)
	end
	if ptipo == COMBAT_ICEDAMAGE and target:hasCondition(CONDITION_PARALYZE) then
		m = m * Talentos.mult(player, "frio_penetrante", 0.02)
	end
	if ptipo == COMBAT_ICEDAMAGE then
		m = m * Talentos.mult(player, "corazon_invierno", 0.02) -- Corazón del Invierno
	elseif ptipo == COMBAT_ENERGYDAMAGE then
		m = m * Talentos.mult(player, "maestria_arcana", 0.02) -- Maestría Arcana
	end
	if target:getHealth() < target:getMaxHealth() * 0.3 then
		m = m * Talentos.mult(player, "remate", 0.10) -- Remate (Verdugo)
	end
	if not melee and Talentos.rango(player, "maestro_incendio") > 0 and Talentos.arde(target) then
		m = m * Talentos.mult(player, "maestro_incendio", 0.02) -- Maestro del Incendio: tus hechizos a los que arden
	end
	if Talentos.rango(player, "tierra_muerta") > 0 and Brujo and Brujo.marcado and Brujo.marcado(player, target) then
		m = m * Talentos.mult(player, "tierra_muerta", 0.02) -- Tierra Muerta: los que llevan tu Marca de Ceniza
	end
	if furia[player:getId()] then -- Furia Creciente: el golpe siguiente a un crítico
		furia[player:getId()] = nil
		m = m * Talentos.mult(player, "furia_creciente", 0.06)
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
	-- Hemorragia (Verdugo): los golpes normales pueden hacer sangrar 4 s (la mitad del golpe en 2 golpes).
	local hem = melee and Talentos.rango(player, "hemorragia") or 0
	if hem > 0 and math.random(100) <= 2 * hem then
		local c = Condition(CONDITION_BLEEDING, CONDITIONID_COMBAT)
		c:setParameter(CONDITION_PARAM_SUBID, 4924)
		c:setParameter(CONDITION_PARAM_OWNER, player:getId())
		c:setParameter(CONDITION_PARAM_DELAYED, true)
		c:addDamage(2, 2000, -math.max(1, math.floor(math.abs(primary) / 4)))
		target:addCondition(c)
		target:getPosition():sendMagicEffect(CONST_ME_DRAWBLOOD)
	end
	-- Recuperar Flechas (Puntería): la flecha del arco vuelve a la aljaba.
	local rf = origin == ORIGIN_RANGED and Talentos.rango(player, "recuperar_flechas") or 0
	if rf > 0 and math.random(100) <= 10 * rf then
		local aljaba = Cazador and Cazador.flechaCargada and Cazador.flechaCargada(player) -- la pila del carcaj (31-oct)
		if aljaba and aljaba:getCount() < 100 and ItemType(aljaba:getId()):getAmmoType() ~= 0 then
			aljaba:transform(aljaba:getId(), aljaba:getCount() + 1)
		end
	end
	local fisico, magico = critico(player)
	local prob = (MAGIA[ptipo] and (fisico + magico) or fisico) + (critExtra[player:getId()] or 0)
	if not melee and Talentos.rango(player, "quebrar") > 0 and congelado(target) then
		prob = prob + 10 * Talentos.rango(player, "quebrar") -- Quebrar: tus hechizos contra los congelados
	end
	local critico = prob > 0 and math.random(100) <= prob
	if critico then
		m = m * multCritico(player, ptipo)
		target:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE)
		if Talentos.rango(player, "furia_creciente") > 0 then
			furia[player:getId()] = true
		end
		local ig = ptipo == COMBAT_FIREDAMAGE and Talentos.rango(player, "ignicion") or 0
		if ig > 0 and math.random(100) <= ({ 33, 66, 100 })[ig] then -- Ignición: el crítico de fuego deja Ardiendo
			addEvent(function(pid, tid)
				local p, t = Player(pid), Creature(tid)
				if p and t and t:getHealth() > 0 then
					Talentos.ardiendo(p, t)
				end
			end, 0, player:getId(), target:getId())
		end
	end
	if m == 1 then
		return primary, secondary
	end
	primary, secondary = math.floor(primary * m), math.floor(secondary * m)
	if critico then -- rótulo «CRÍTICO» del cliente (client/otclient/modules/game_impacto, opcode 110)
		local total = math.abs(primary) + math.abs(secondary)
		player:sendExtendedOpcode(110, ("K|%d|%d"):format(target:getId(), total))
		local rs = Talentos.rango(player, "rescoldo") -- Rescoldo (Brasa): 1-3 de Reserva por cada 10 de daño crítico
		if rs > 0 and Brujo and Brujo.sumarReserva then
			Brujo.sumarReserva(player, math.floor(total / 10) * rs)
		end
	end
	return primary, secondary
end

-- Golpe de una invocación de un jugador (lobo, oso, demonios): lo llama amenaza.lua con el daño ya escalado por el
-- nivel del amo. Devuelve un multiplicador más y hace lo de «al golpear» de las mascotas.
local presas = {} -- [monsterId] = { hasta, mult, de } Presa Marcada (Orden de Caza): tus bestias le pegan más
function Talentos.marcarPresa(player, target, ms, mult)
	presas[target:getId()] = { hasta = systemTime() + ms, mult = mult, de = player:getId() }
end

function Talentos.alGolpearMascota(amo, mascota, target, danio)
	local m = 1
	local nombre = mascota:getName()
	local esBestia = Cazador and Cazador.esBestia and Cazador.esBestia(nombre)
	if esBestia then
		local pr = presas[target:getId()]
		if pr and pr.de == amo:getId() and systemTime() < pr.hasta then
			m = m * pr.mult
		end
		if Magia and Magia.conBono(amo, "estampida") then
			m = m * 1.5 -- Estampida
		end
		if Cazador.esOso and Cazador.esOso(nombre) then
			m = m * Talentos.mult(amo, "zarpazo_del_oso", 0.05)
		end
	else
		-- demonios del Brujo: Amo del Pozo (+2-10 % por cada 30 de nivel mágico)
		local ap = Talentos.rango(amo, "amo_pozo")
		if ap > 0 then
			m = m * (1 + 0.02 * ap * amo:getMagicLevel() / 30)
		end
		local ca = Talentos.rango(amo, "cadenas") -- Cadenas: el Carcelero frena lo que golpea
		if ca > 0 and Brujo and Brujo.esCarcelero and Brujo.esCarcelero(nombre) and Control then
			Control.lento(target, 2000, 0.04 * ca)
		end
	end
	local prob = (esBestia and Talentos.rango(amo, "ojo_compartido") or 0) + (esBestia and 0 or 2 * Talentos.rango(amo, "ojos_pozo"))
	if prob > 0 and math.random(100) <= prob then
		m = m * 1.5
		target:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE)
	end
	local vv = esBestia and Talentos.rango(amo, "vinculo_vital") or 0 -- Vínculo Vital: lo que pegan tus bestias te cura
	if vv > 0 then
		local cura = math.floor(math.abs(danio) * m * 0.02 * vv)
		if cura > 0 then
			addEvent(function(pid)
				local p = Player(pid)
				if p and p:getHealth() > 0 then
					p:addHealth(cura)
				end
			end, 0, amo:getId())
		end
	end
	return m
end

-- Cuándo se puede volver a usar un «una vez cada N»: [clave][playerId] = os.time()
local esperas = {}
local function libre(clave, p, segundos)
	esperas[clave] = esperas[clave] or {}
	local t = esperas[clave][p:getId()]
	if t and os.time() - t < segundos then
		return false
	end
	esperas[clave][p:getId()] = os.time()
	return true
end

-- Rama del jugador: algunos ids de talento se repiten en dos clases (ultimo_aliento: Druida Sanación y Brujo
-- Marchitez; sangre_fria: Cazador Puntería y Hechicero Hielo).
local function rama(p)
	return Talentos.espec(p)
end

local oraciones = {} -- [bardoId][aliadoId] = true: Última Oración pendiente (la próxima cura vale más)
local floraciones = {} -- [aliadoId] = { druida, hasta }: Espinas del Retoño (los que llevan Floración)
function Talentos.marcarFloracion(druida, aliado, ms)
	floraciones[aliado:getId()] = { druida = druida:getId(), hasta = systemTime() + ms }
end

-- Aliados (jugadores) a r casillas de c que tienen el talento id con rama esp: para los disparadores de «un compañero
-- baja del 20 %».
local function conTalento(c, r, id, esp)
	local l = {}
	for _, a in ipairs(Magia and Magia.aliados(c:getPosition(), r) or {}) do
		if a:isPlayer() and Talentos.rango(a, id) > 0 and (not esp or rama(a) == esp) then
			l[#l + 1] = a
		end
	end
	return l
end

-- El jugador cruza un umbral de vida hacia abajo (vida antes y después del golpe, en %): disparadores propios y de
-- los aliados cercanos.
local function alBajar(creature, antes, despues)
	local pct = function(x) return x * 100 / creature:getMaxHealth() end
	local a, d = pct(antes), pct(despues)
	local function cruza(u) return a >= u and d < u end
	local pid = creature:getId()
	-- Último Bastión (Protector): bajo el 30 %, escudo del 6-30 % de la vida máxima. Cada 60 s.
	local ub = Talentos.rango(creature, "ultimo_bastion")
	if ub > 0 and cruza(30) and libre("ultimo_bastion", creature, 60) then
		Talentos.escudo(creature, creature:getMaxHealth() * 0.06 * ub, 8000, "ultimo_bastion")
	end
	-- Último Verso (Canción de Guerra): bajo el 30 %, escudo del 10-30 %. Cada 60 s (el diseño no dice cada cuánto).
	local uv = Talentos.rango(creature, "ultimo_verso")
	if uv > 0 and cruza(30) and libre("ultimo_verso", creature, 60) then
		Talentos.escudo(creature, creature:getMaxHealth() * 0.10 * uv, 8000, "ultimo_verso")
	end
	-- Segundo Aliento (Verdugo): bajo el 35 %, recupera 10/15/20 %. Cada 60 s.
	local sa = Talentos.rango(creature, "segundo_aliento")
	if sa > 0 and cruza(35) and libre("segundo_aliento", creature, 60) then
		local v = math.floor(creature:getMaxHealth() * ({ 0.10, 0.15, 0.20 })[sa])
		addEvent(function() local c = Player(pid) if c and c:getHealth() > 0 then c:addHealth(v) c:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED) end end, 0)
	end
	-- Corazón del Pozo (Brasa): bajo el 20 %, llena la Reserva. Cada 6/5/4 min.
	local cp = Talentos.rango(creature, "corazon_pozo")
	if cp > 0 and cruza(20) and Brujo and libre("corazon_pozo", creature, ({ 360, 300, 240 })[cp]) then
		addEvent(function() local c = Player(pid) if c then Brujo.sumarReserva(c, Brujo.reservaMax(c)) c:getPosition():sendMagicEffect(CONST_ME_FIREAREA) end end, 0)
	end
	if cruza(20) then
		-- Último Aliento (Druida Sanación): un aliado cercano (o tú) bajo el 20 %: lo curas 15/30 % al instante. 1 vez/min.
		for _, dr in ipairs(conTalento(creature, 7, "ultimo_aliento", "sanacion")) do
			if libre("ultimo_aliento_d", dr, 60) then
				local v = math.floor(creature:getMaxHealth() * 0.15 * Talentos.rango(dr, "ultimo_aliento"))
				local did = dr:getId()
				addEvent(function() local c, x = Player(pid), Player(did) if c and x and c:getHealth() > 0 then Magia.curar(x, c, v, v, CONST_ME_MAGIC_GREEN) end end, 0)
				break
			end
		end
		-- Última Oración (Himno): la próxima cura del Bardo sobre ese compañero vale un 20-60 % más.
		for _, b in ipairs(conTalento(creature, 7, "ultima_oracion")) do
			oraciones[b:getId()] = oraciones[b:getId()] or {}
			oraciones[b:getId()][pid] = true
		end
	end
end

-- Golpe que mataría: Fénix Interior (Fuego, te deja con el 20 %) y Último Aliento (Marchitez, te deja con la Reserva).
-- Devuelve la vida con la que se queda o nil.
local function alMorir(creature)
	local fx = Talentos.rango(creature, "fenix_interior")
	if fx > 0 and libre("fenix_interior", creature, ({ 360, 300, 240 })[fx]) then
		creature:getPosition():sendMagicEffect(CONST_ME_FIREAREA)
		return math.max(1, math.floor(creature:getMaxHealth() * 0.2))
	end
	local ua = rama(creature) == "marchitez" and Talentos.rango(creature, "ultimo_aliento") or 0
	if ua > 0 and Brujo and Brujo.reserva(creature) > 0 and libre("ultimo_aliento_b", creature, ({ 360, 300, 240 })[ua]) then
		local v = Brujo.gastarReserva(creature, Brujo.reserva(creature))
		creature:getPosition():sendMagicEffect(CONST_ME_MORTAREA)
		return math.max(1, v)
	end
end

-- Lo que recibe un jugador: curas con crítico (Pulso Verde, Bendición Coral, Última Oración), escudo, reducciones
-- de daño, devoluciones (Represalia, Espinas del Retoño, Piel de Brasa) y los disparadores de vida baja.
local defensa = CreatureEvent("TalentosDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if ptipo == COMBAT_HEALING then
		if not attacker or not attacker:isPlayer() then
			return primary, ptipo, secondary, stipo
		end
		local m = 1
		local o = oraciones[attacker:getId()]
		if o and o[creature:getId()] then -- Última Oración
			o[creature:getId()] = nil
			m = m * Talentos.mult(attacker, "ultima_oracion", 0.20)
		end
		local pv = Talentos.rango(attacker, "pulso_verde")
		local bc = Talentos.rango(attacker, "bendicion_coral") -- Bendición Coral (Himno): curas dobles
		if (pv > 0 and math.random(100) <= 2 * pv) or (bc > 0 and math.random(100) <= 2 * bc) then
			creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
			m = m * 2
		end
		if m ~= 1 then
			return math.floor(primary * m), ptipo, math.floor(secondary * m), stipo
		end
		return primary, ptipo, secondary, stipo
	end
	-- El daño llega en NEGATIVO: Canary llama a healthchange antes de pasarlo a positivo (game.cpp, combatChangeHealth).
	-- Con math.max(0, daño - x) todo el daño físico a jugadores quedaba en 0 (bandidos sin daño, 22-oct).
	if primary + secondary >= 0 then
		return primary, ptipo, secondary, stipo
	end
	local f = 1
	local cuerpo = attacker and origin == ORIGIN_MELEE
	if ptipo == COMBAT_PHYSICALDAMAGE then
		local ph = Talentos.rango(creature, "piel_hierro")
		if ph > 0 then
			primary = math.min(0, primary + ph)
		end
		f = f * Talentos.mult(creature, "cuerpo_yunque", -0.01) -- Cuerpo de Yunque
		local rep = Talentos.rango(creature, "represalia")
		if rep > 0 and attacker and origin == ORIGIN_MELEE and math.random(100) <= 3 * rep then
			local v = math.floor(-primary / 2)
			if v > 0 then
				doTargetCombatHealth(creature, attacker, COMBAT_PHYSICALDAMAGE, -v, -v, CONST_ME_BLOCKHIT)
				local ca = Talentos.rango(creature, "contraataque") -- Contraataque: Represalia aturde 0,5/1 s
				if ca > 0 and attacker:getHealth() > 0 and Control then
					Control.inmovil(attacker, 500 * ca, 405)
				end
			end
		end
	elseif ptipo ~= COMBAT_HEALING then
		f = f * Talentos.mult(creature, "desvio_arcano", -0.02) -- Desvío Arcano: lo que no es físico
	end
	if Talentos.rango(creature, "velo_ceniza") > 0 and Brujo and Brujo.reserva(creature) > 0 then
		f = f * Talentos.mult(creature, "velo_ceniza", -0.01) -- Velo de Ceniza
	end
	if Talentos.rango(creature, "piel_demonio") > 0 and #creature:getSummons() > 0 then
		f = f * Talentos.mult(creature, "piel_demonio", -0.01) -- Piel de Demonio
	end
	if rama(creature) == "hielo" and attacker and attacker:isMonster() and frenado(attacker) then
		f = f * Talentos.mult(creature, "sangre_fria", -0.03) -- Sangre Fría (Hielo)
	end
	if f ~= 1 then
		primary, secondary = math.floor(primary * f), math.floor(secondary * f)
	end
	-- Vínculo de Sangre (Vínculo): parte del daño lo recibe tu invocación.
	local vs = Talentos.rango(creature, "vinculo_sangre")
	if vs > 0 then
		local d = Brujo and Brujo.demonioDe and Brujo.demonioDe(creature)
		if d and d:getHealth() > 1 then
			local parte = math.min(d:getHealth() - 1, math.floor(-(primary + secondary) * 0.03 * vs))
			if parte > 0 then
				primary = math.min(0, primary + parte)
				d:addHealth(-parte)
				d:getPosition():sendMagicEffect(CONST_ME_DRAWBLOOD)
			end
		end
	end
	-- Quemar al que te golpea cuerpo a cuerpo: Escudo de Brasas (Fuego) y Piel de Brasa (Brasa).
	local qb = cuerpo and attacker:isMonster() and (Talentos.rango(creature, "escudo_brasas") + Talentos.rango(creature, "piel_brasa")) or 0
	if qb > 0 and math.random(100) <= 6 * qb then
		quemar(creature, attacker)
	end
	-- Rencor (Protector): al recibir daño, Golpe de Escudo puede recargarse al instante.
	local rc = Talentos.rango(creature, "rencor")
	if rc > 0 and math.random(100) <= 2 * rc and creature:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 201) then
		creature:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 201)
		creature:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	end
	-- Espinas del Retoño (Sanación): el que lleva Floración devuelve parte del golpe cuerpo a cuerpo como tierra.
	local fl = floraciones[creature:getId()]
	if fl and cuerpo and attacker:isMonster() then
		local dr = Player(fl.druida)
		if not dr or systemTime() > fl.hasta then
			floraciones[creature:getId()] = nil
		elseif Talentos.rango(dr, "espinas_del_retono") > 0 then
			local v = math.floor(-(primary + secondary) * 0.06 * Talentos.rango(dr, "espinas_del_retono"))
			if v > 0 then
				doTargetCombatHealth(dr, attacker, COMBAT_EARTHDAMAGE, -v, -v, CONST_ME_SMALLPLANTS)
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
				-- Estallido de Corteza (Amparo): al romperse, daño de tierra alrededor por un 10-50 % de lo absorbido
				local dr = e.clave == "corteza" and e.de and Player(e.de)
				local ec = dr and Talentos.rango(dr, "estallido_de_corteza") or 0
				if ec > 0 then
					local v = e.total * 0.10 * ec
					local cid, did = creature:getId(), dr:getId()
					addEvent(function()
						local c, x = Creature(cid), Player(did)
						if c and x then
							Magia.pintar(c:getPosition(), 1, CONST_ME_SMALLPLANTS)
							Magia.area(x, c:getPosition(), 1, COMBAT_EARTHDAMAGE, v, v, CONST_ME_PLANTATTACK)
						end
					end, 0)
				end
			end
		end
	end
	local vida = creature:getHealth()
	local queda = vida + primary + secondary
	if queda <= 0 then
		local salva = alMorir(creature)
		if salva then
			logger.info("[Talentos] {} se salva de un golpe mortal ({} de dano): queda con {}", creature:getName(), -(primary + secondary), salva)
			return -(vida - math.min(vida, salva)), ptipo, 0, stipo
		end
	elseif queda < vida then
		alBajar(creature, vida, queda)
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

-- Al matar: Sed de Sangre (vida), Rocío Tormentoso (vida y maná), Rastro de Sangre (tú y tus bestias), Cosecha (Reserva
-- si llevaba tu Marca), Silencio Final (recarga de Nota Quebrada), Contagio (el fuego salta) y Contagio Gris.
-- EventCallback y no onKill: Canary avisa en el log de cada muerte si se usa el onKill viejo.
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
	local rs = Talentos.rango(player, "rastro_de_sangre") -- Rastro de Sangre (Bestias): 4/8/12 % de vida
	if rs > 0 then
		player:addHealth(math.floor(player:getMaxHealth() * 0.04 * rs))
		for _, s in ipairs(player:getSummons()) do
			s:addHealth(math.floor(s:getMaxHealth() * 0.04 * rs))
		end
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_RED)
	end
	local co = Talentos.rango(player, "cosecha") -- Cosecha (Marchitez): 5/10/15 % de la Reserva
	if co > 0 and Brujo and Brujo.marcado and Brujo.marcado(player, target) then
		Brujo.sumarReserva(player, Brujo.reservaMax(player) * 0.05 * co)
	end
	local sf = Talentos.rango(player, "silencio_final") -- Silencio Final (Disonancia): Nota Quebrada 1-3 s antes
	local cd = sf > 0 and player:getCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 355)
	if cd then
		Talentos.acortarEspera(player, 355, math.max(0, cd:getTicks() - 1000 * sf))
	end
	local cg = Talentos.rango(player, "contagio") -- Contagio (Fuego): si muere ardiendo, el fuego salta a 1-5 cercanos
	if cg > 0 and Talentos.arde(target) and Control then
		local pos = target:getPosition()
		for i, c in ipairs(Control.enemigos(pos, 3, { [target:getId()] = true })) do
			if i > cg then
				break
			end
			pos:sendDistanceEffect(c:getPosition(), CONST_ANI_FIRE)
			Talentos.ardiendo(player, c)
		end
	end
	return true
end
matar:register()

-- Al lanzar (Lanzamiento.permitir, al empezar cualquier hechizo): Claridad (Arcano: el siguiente no cuesta maná) y
-- Torrente Interior (Arcano: bajo el 20 % de maná recuperas de golpe). El motor cobra el maná al terminar
-- onCastSpell: se mira en el ciclo siguiente cuánto bajó.
local gratis = {} -- [playerId] = true: el próximo hechizo no cuesta maná
function Talentos.alLanzar(player)
	local cl, ti = Talentos.rango(player, "claridad"), Talentos.rango(player, "torrente_interior")
	if cl + ti == 0 then
		return
	end
	local pid, antes = player:getId(), player:getMana()
	addEvent(function()
		local p = Player(pid)
		if not p then
			return
		end
		local gasto = antes - p:getMana()
		if gasto <= 0 then
			return -- no se lanzó (sin objetivo, en espera...)
		end
		if gratis[pid] then
			gratis[pid] = nil
			p:addMana(gasto)
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		elseif cl > 0 and math.random(100) <= 4 * cl then
			gratis[pid] = true
			p:sendTextMessage(MESSAGE_STATUS, "Claridad: tu pr\243ximo hechizo no cuesta man\225.")
		end
		if ti > 0 and p:getMana() < p:getMaxMana() * 0.2 and libre("torrente_interior", p, 120) then
			p:addMana(math.floor(p:getMaxMana() * 0.10 * ti))
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	end, 0)
end

-- Maná del Bosque (Amparo): al lanzar una bendición o un escudo recuperas un 4-20 % de lo que costó.
function Talentos.manaBosque(player, coste)
	local r = player and player:isPlayer() and Talentos.rango(player, "mana_del_bosque") or 0
	if r > 0 then
		Talentos.devolverMana(player, coste * 0.04 * r)
	end
end

-- Amenaza: multiplicador de la que genera un golpe del jugador (amenaza.lua). Calma de la Tormenta: los hechizos
-- generan menos; Bastión Inquebrantable (Protector, fila 7): el doble.
function Talentos.multAmenaza(player, origin)
	local m = 1
	if origin ~= ORIGIN_MELEE then
		m = m * Talentos.mult(player, "calma_de_la_tormenta", -0.06)
	end
	if Magia and Magia.conBono(player, "bastion_amenaza") then
		m = m * 2
	end
	return m
end

-- Amenaza de las curas: Presencia Serena (Sanación), Voz Calma (Amparo) y Nota de Calma (Himno).
function Talentos.multAmenazaCura(player)
	return Talentos.mult(player, "presencia_serena", -0.06) * Talentos.mult(player, "voz_calma", -0.10)
		* Talentos.mult(player, "nota_calma", -0.05)
end

-- Amenaza que genera el golpe de una bestia (Lobo Alfa: +10-50 %; la amenaza es del Cazador, amenaza.lua).
function Talentos.multAmenazaMascota(amo, mascota)
	if Cazador and Cazador.esLobo and Cazador.esLobo(mascota:getName()) then
		return Talentos.mult(amo, "lobo_alfa", 0.10)
	end
	return 1
end

local entrar = CreatureEvent("TalentosEfectosLogin")
function entrar.onLogin(player)
	player:registerEvent("TalentosDefensa")
	return true
end
entrar:register()
