-- Ramas nuevas del 23-oct: Centinela (Guardián, control de masas) y Trampero (Cazador, control a distancia).
-- Diseño: vault OT-MMO/clases/hechizos-por-nivel.md y tools/talentos/{guardian,cazador}.json (árboles; datos.lua se
-- genera con scripts/generar-talentos.py).
--   * Firma (al elegir la rama, nivel 10; talentos.lua la aprende): 222 Escudo Lanzado · 223 Trampa de Cepo.
--   * Activas del árbol (las de «30/50/70» del diseño; filas 4, 5 y 7 = desde nivel 38, 48 y 68): se aprenden al poner
--     el punto y se olvidan al reiniciar (Talentos.sincronizarActivas): 242 Muro de Contención · 243 Grilletes ·
--     244 Zona Prohibida · 245 Trampa Explosiva · 246 Red · 247 Campo de Trampas.
-- Los nombres (cp1252) tienen que coincidir con datos.lua: learnSpell/forgetSpell y player_spells van por nombre.
-- Canary no carga los scripts en orden: Talentos, Control, Amenaza y Maestro solo se usan dentro de funciones.

Talentos = Talentos or {}

-- Activas del árbol que ya tienen hechizo: id del talento -> nombre del hechizo.
-- (las de las clases mágicas y Salva Implacable se añaden en clases/{druida,brujo,hechicero,cazador}.lua: por eso no se
-- reescribe la tabla, Canary no carga los scripts en orden)
Talentos.ACTIVAS = Talentos.ACTIVAS or {}
for id, nombre in pairs({
	muro_contencion = "Muro de Contenci\243n",
	grilletes = "Grilletes",
	zona_prohibida = "Zona Prohibida",
	trampa_explosiva = "Trampa Explosiva",
	red = "Red",
	campo_trampas = "Campo de Trampas",
}) do
	Talentos.ACTIVAS[id] = nombre
end

-- Activas desbloqueadas desde el Admin Panel (admin.lua) sin punto de talento: se recuerdan en el KV para no olvidarlas
-- al refrescar. desbloqueadaAdmin(player, nombre) pregunta; con «si» (true/false) la marca o la borra.
function Talentos.desbloqueadaAdmin(player, nombre, si)
	local kv = player:kv():scoped("admin-hechizos")
	if si == nil then
		return kv:get(nombre) == true
	end
	if si then kv:set(nombre, true) else kv:remove(nombre) end
end

-- Aprende las activas con punto y olvida las que ya no lo tienen (reinicio). La llama talentos.lua al refrescar.
function Talentos.sincronizarActivas(player)
	local cambio = false
	for id, nombre in pairs(Talentos.ACTIVAS) do
		local tiene = Talentos.rango(player, id) > 0
		if tiene and not player:hasLearnedSpell(nombre) then
			player:learnSpell(nombre)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Aprendes %s. Ya est\225 en tu libro de hechizos (P)."):format(nombre))
			if Maestro then
				Maestro.alBarra(player, nombre)
			end
			cambio = true
		elseif not tiene and player:hasLearnedSpell(nombre) and not Talentos.desbloqueadaAdmin(player, nombre) then
			player:forgetSpell(nombre)
			cambio = true
		end
	end
	if cambio and Maestro then
		Maestro.enviar(player)
	end
end

local function deRama(player, espec)
	if Talentos.espec(player) ~= espec then
		player:sendCancelMessage("No conoces esa habilidad.")
		return false
	end
	return true
end

local function reg(spell, d)
	spell:name(d.nombre)
	spell:words(d.palabras)
	spell:group(d.grupo or "attack")
	spell:vocation(d.vocacion .. ";true")
	spell:id(d.id)
	spell:cooldown(d.espera * 1000)
	spell:groupCooldown(1000)
	spell:level(Talentos.NIVEL_ESPEC or 10)
	spell:mana(d.mana)
	spell:needLearn(true)
	if d.alcance then
		spell:range(d.alcance)
		spell:needTarget(true)
		spell:blockWalls(true)
		spell:needWeapon(false)
	else
		spell:isSelfTarget(true)
		spell:isAggressive(false)
	end
	spell:register()
end

local function objetivo(variant)
	local n = variant and variant:getNumber()
	return n and n > 0 and Creature(n) or nil
end

-- Centinela ----------------------------------------------------------------------------------------------------------

-- 222 Escudo Lanzado: daño y aturde 1 s; rebota a 2 enemigos más (a 3 casillas del anterior), que también se aturden.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local t = objetivo(variant)
		if not p or not t or not deRama(p, "centinela") then
			return false
		end
		local l = p:getLevel()
		local m = Talentos.mult(p, "vista_centinela", 0.06)
		local min, max = (10 + l * 1.8) * m, (18 + l * 2.6) * m
		local aturde = 1000 + 500 * Talentos.rango(p, "golpe_seco")
		local saltos = 2 + Talentos.rango(p, "rebote_extra")
		local usados, previo, actual = { [t:getId()] = true }, p:getPosition(), t
		local aturdidos = 0
		for i = 0, saltos do
			previo:sendDistanceEffect(actual:getPosition(), CONST_ANI_WHIRLWINDCLUB)
			doTargetCombatHealth(p, actual, COMBAT_PHYSICALDAMAGE, -math.floor(min), -math.floor(max), CONST_ME_BLOCKHIT)
			if actual:getHealth() > 0 and Control.inmovil(actual, aturde, 405) then
				aturdidos = aturdidos + 1
			end
			if i == saltos then
				break
			end
			previo = actual:getPosition()
			local sig
			for _, c in ipairs(Control.enemigos(previo, 3, usados)) do
				if previo:isSightClear(c:getPosition()) then
					sig = c
					break
				end
			end
			if not sig then
				break
			end
			usados[sig:getId()] = true
			actual = sig
		end
		local espera = 8000 - 500 * Talentos.rango(p, "escudo_certero")
		local ua = Talentos.rango(p, "ultimo_aviso")
		if aturdidos > 0 and ua > 0 and math.random(100) <= 5 * ua then
			espera = 0 -- Último Aviso: se recarga al instante
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
		if espera < 8000 then
			Talentos.acortarEspera(p, 222, espera)
		end
		return true
	end
	reg(spell, { nombre = "Escudo Lanzado", palabras = "escudo lanzado", vocacion = "guardian", id = 222, espera = 8, mana = 15, alcance = 5 })
end

-- 242 Muro de Contención: 3 casillas de muro delante de ti (perpendicular a donde miras) durante 6 s.
local MURO = 2128 -- «magic wall»: bloquea el paso; se quita a mano al acabar
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "centinela") then
			return false
		end
		local pos, dir = p:getPosition(), p:getDirection()
		local frente = Position(pos.x, pos.y, pos.z)
		frente:getNextPosition(dir)
		local ex, ey = (dir == DIRECTION_NORTH or dir == DIRECTION_SOUTH) and 1 or 0, (dir == DIRECTION_EAST or dir == DIRECTION_WEST) and 1 or 0
		local puestos = {}
		for k = -1, 1 do
			local c = Position(frente.x + ex * k, frente.y + ey * k, frente.z)
			local tile = Tile(c)
			if tile and tile:getGround() and not tile:getTopCreature() and not tile:hasFlag(TILESTATE_BLOCKSOLID)
				and not tile:hasFlag(TILESTATE_PROTECTIONZONE) and not tile:hasFlag(TILESTATE_FLOORCHANGE) then
				if Game.createItem(MURO, 1, c) then
					puestos[#puestos + 1] = c
					c:sendMagicEffect(CONST_ME_GROUNDSHAKER)
				end
			end
		end
		if #puestos == 0 then
			p:sendCancelMessage("No hay sitio delante de ti.")
			pos:sendMagicEffect(CONST_ME_POFF)
			return false
		end
		logger.info("[Centinela] Muro de Contencion de {}: {} casillas", p:getName(), #puestos)
		addEvent(function()
			for _, c in ipairs(puestos) do
				local tile = Tile(c)
				local it = tile and tile:getItemById(MURO)
				if it then
					it:remove()
					c:sendMagicEffect(CONST_ME_POFF)
				end
			end
		end, 6000 + 500 * Talentos.rango(p, "cadenas_templadas"))
		return true
	end
	reg(spell, { nombre = "Muro de Contenci\243n", palabras = "muro de contencion", grupo = "support", vocacion = "guardian", id = 242, espera = 20, mana = 30 })
end

-- 243 Grilletes: los enemigos a 2 casillas quedan inmóviles 3 s (Guardia Inamovible: reciben más daño mientras).
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "centinela") then
			return false
		end
		local ms = 3000 + 500 * Talentos.rango(p, "cadenas_templadas")
		local gi = Talentos.rango(p, "guardia_inamovible")
		p:getPosition():sendMagicEffect(CONST_ME_GROUNDSHAKER)
		for _, m in ipairs(Control.enemigos(p:getPosition(), 2)) do
			if Control.inmovil(m, ms, CONST_ME_STUN) and gi > 0 then
				Control.marcar(m, "grilletes", ms, 1 + 0.04 * gi)
			end
		end
		return true
	end
	reg(spell, { nombre = "Grilletes", palabras = "grilletes", vocacion = "guardian", id = 243, espera = 25, mana = 35 })
end

-- 244 Zona Prohibida: los enemigos que estaban en el 5×5 a tu alrededor no pueden salir de él durante 8 s
-- (cada 200 ms, el que sale vuelve a su última casilla dentro). A los jefes no.
do
	local function dentro(c, centro)
		local p = c:getPosition()
		return p.z == centro.z and math.abs(p.x - centro.x) <= 2 and math.abs(p.y - centro.y) <= 2
	end
	local function vigilar(centro, presos, fin, n)
		if systemTime() > fin then
			return
		end
		for id, ultima in pairs(presos) do
			local m = Creature(id)
			if not m or m:getHealth() <= 0 then
				presos[id] = nil
			elseif dentro(m, centro) then
				presos[id] = m:getPosition()
			else
				logger.info("[Centinela] Zona Prohibida devuelve a {} a {}", m:getName(), ultima:toString())
				m:teleportTo(ultima, true)
				ultima:sendMagicEffect(CONST_ME_PURPLEENERGY)
			end
		end
		if n % 5 == 0 then -- el borde se ve cada segundo
			for k = -2, 2 do
				for _, c in ipairs({ Position(centro.x + k, centro.y - 2, centro.z), Position(centro.x + k, centro.y + 2, centro.z),
					Position(centro.x - 2, centro.y + k, centro.z), Position(centro.x + 2, centro.y + k, centro.z) }) do
					c:sendMagicEffect(CONST_ME_PURPLEENERGY)
				end
			end
		end
		addEvent(vigilar, 200, centro, presos, fin, n + 1)
	end

	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "centinela") then
			return false
		end
		local centro, presos, n = p:getPosition(), {}, 0
		for _, m in ipairs(Control.enemigos(centro, 2)) do
			if not Control.esJefe(m) then
				presos[m:getId()] = m:getPosition()
				n = n + 1
			end
		end
		logger.info("[Centinela] Zona Prohibida de {}: {} presos", p:getName(), n)
		vigilar(centro, presos, systemTime() + 8000, 0)
		return true
	end
	reg(spell, { nombre = "Zona Prohibida", palabras = "zona prohibida", grupo = "support", vocacion = "guardian", id = 244, espera = 60, mana = 50 })
end

-- Trampero: trampas en el suelo ------------------------------------------------------------------------------------
-- Un objeto «trap» (3482) con actionid propio (no se puede coger ni mover) y un repaso cada 200 ms mientras haya alguna:
-- el primer monstruo hostil que está en su casilla la hace saltar. Hasta 5 por jugador: la sexta quita la más vieja.
-- Desde el 31-oct también las de clase del Cazador (clases/cazador.lua, Talentos.ponerTrampa): «lazo» (inmoviliza 2,5 s,
-- a los jefes los frena) y «veneno» (nube de 3×3 que envenena el suelo 6 s). Los jefes no se quedan clavados en ninguna
-- trampa: el cepo también los frena en vez de sujetarlos.
local TRAMPA, CERRADA, AID = 3482, 3481, 47310
local trampas = {} -- lista de { pos, dueno, tipo = "cepo"|"explosiva"|"lazo"|"veneno", hasta }
local repasando = false

local function quitar(t, cerrar)
	local tile = Tile(t.pos)
	local it = tile and tile:getItemById(TRAMPA)
	if it then
		if cerrar then
			it:transform(CERRADA)
			addEvent(function(pos)
				local tl = Tile(pos)
				local c = tl and tl:getItemById(CERRADA)
				if c and c:getActionId() == AID then
					c:remove()
				end
			end, 2000, t.pos)
		else
			it:remove()
		end
	end
end

-- Presa Atrapada (Trampero): los presos de tus trampas reciben más daño tuyo.
local function presa(p, m, ms)
	local pa = p and Talentos.rango(p, "presa_atrapada") or 0
	if pa > 0 then
		Control.marcar(m, "trampa", ms, 1 + 0.04 * pa, p:getId())
	end
end

-- Nube de veneno de la Trampa de Veneno: 6 golpes, uno por segundo, a los enemigos de 3×3.
local function nube(t, p)
	local pid, centro, l = t.dueno, t.pos, p and p:getLevel() or 10
	local f = p and Talentos.mult(p, "dientes_hierro", 0.06) or 1
	local min, max = math.floor((5 + l * 0.7) * f), math.floor((9 + l * 1.0) * f)
	for i = 0, 5 do
		addEvent(function()
			local a = Player(pid)
			for dx = -1, 1 do
				for dy = -1, 1 do
					local c = Position(centro.x + dx, centro.y + dy, centro.z)
					c:sendMagicEffect(CONST_ME_POISONAREA)
					local tile = Tile(c)
					for _, x in ipairs(tile and tile:getCreatures() or {}) do
						if x:isMonster() and not x:getMaster() and x:getHealth() > 0 then
							doTargetCombatHealth(a or 0, x, COMBAT_EARTHDAMAGE, -min, -max, CONST_ME_HITBYPOISON)
						end
					end
				end
			end
		end, i * 1000)
	end
end

local function saltar(t, m)
	local p = Player(t.dueno)
	local l = p and p:getLevel() or 10
	local dientes = p and Talentos.mult(p, "dientes_hierro", 0.06) or 1
	logger.info("[Trampero] {} de {} salta con {}", t.tipo, p and p:getName() or "?", m:getName())
	if t.tipo == "lazo" then
		if Control.esJefe(m) then
			Control.lento(m, 3000, 0.5)
			m:getPosition():sendMagicEffect(CONST_ME_ROOTS)
		elseif Control.inmovil(m, 2500, CONST_ME_ROOTS) then
			presa(p, m, 2500)
		end
		quitar(t, true)
		return
	elseif t.tipo == "veneno" then
		t.pos:sendMagicEffect(CONST_ME_GREEN_RINGS)
		nube(t, p)
		quitar(t, false)
		return
	end
	if t.tipo == "explosiva" then
		local f = dientes * (p and Talentos.mult(p, "mecha_corta", 0.06) or 1)
		t.pos:sendMagicEffect(CONST_ME_EXPLOSIONAREA)
		for dx = -1, 1 do
			for dy = -1, 1 do
				local c = Position(t.pos.x + dx, t.pos.y + dy, t.pos.z)
				c:sendMagicEffect(CONST_ME_FIREAREA)
				local tile = Tile(c)
				for _, x in ipairs(tile and tile:getCreatures() or {}) do
					if x:isMonster() and not x:getMaster() then
						doTargetCombatHealth(p or 0, x, COMBAT_FIREDAMAGE, -math.floor((20 + l * 2.5) * f), -math.floor((35 + l * 3.5) * f), CONST_ME_HITBYFIRE)
					end
				end
			end
		end
		quitar(t, false)
		return
	end
	local min, max = (8 + l * 1.2) * dientes, (14 + l * 1.8) * dientes
	local vida = m:getHealth()
	doTargetCombatHealth(p or 0, m, COMBAT_PHYSICALDAMAGE, -math.floor(min), -math.floor(max), CONST_ME_DRAWBLOOD)
	local ms = 3000 + (p and 500 * Talentos.rango(p, "muelles_tensos") or 0)
	if m:getHealth() > 0 then
		if Control.esJefe(m) then -- 31-oct: a un jefe el cepo lo frena, no lo clava
			Control.lento(m, ms, 0.5)
		else
			Control.inmovil(m, ms, CONST_ME_STUN)
		end
		presa(p, m, ms)
		local puas = p and Talentos.rango(p, "puas") or 0
		if puas > 0 then -- Púas: 10-50 % del golpe en 3 sangrados (6 s)
			local c = Condition(CONDITION_BLEEDING, CONDITIONID_COMBAT)
			c:setParameter(CONDITION_PARAM_SUBID, 4963)
			c:setParameter(CONDITION_PARAM_OWNER, p:getId())
			c:setParameter(CONDITION_PARAM_DELAYED, true)
			c:addDamage(3, 2000, -math.max(1, math.floor((vida - m:getHealth()) * 0.1 * puas / 3)))
			m:addCondition(c)
		end
	end
	quitar(t, true)
end

local function repaso()
	local ahora, quedan = systemTime(), {}
	for _, t in ipairs(trampas) do
		local viva = true
		if ahora > t.hasta then
			quitar(t, false)
			viva = false
		elseif ahora >= t.armada then
			local tile = Tile(t.pos)
			for _, c in ipairs(tile and tile:getCreatures() or {}) do
				if c:isMonster() and not c:getMaster() and c:getHealth() > 0 then
					saltar(t, c)
					viva = false
					break
				end
			end
		end
		if viva then
			quedan[#quedan + 1] = t
		end
	end
	trampas = quedan
	if #trampas > 0 then
		addEvent(repaso, 200)
	else
		repasando = false
	end
end

-- Pone una trampa en pos; devuelve true si pudo.
local function poner(p, pos, tipo, ms)
	local tile = Tile(pos)
	if not tile or not tile:getGround() or tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_BLOCKSOLID)
		or tile:hasFlag(TILESTATE_FLOORCHANGE) or tile:getItemById(TRAMPA) then
		return false
	end
	local mias = {}
	for i, t in ipairs(trampas) do
		if t.dueno == p:getId() then
			mias[#mias + 1] = i
		end
	end
	if #mias >= 5 then
		quitar(trampas[mias[1]], false)
		table.remove(trampas, mias[1])
	end
	local it = Game.createItem(TRAMPA, 1, pos)
	if not it then
		return false
	end
	it:setAttribute(ITEM_ATTRIBUTE_ACTIONID, AID)
	local vida = ms + 10000 * Talentos.rango(p, "cebo")
	trampas[#trampas + 1] = { pos = Position(pos.x, pos.y, pos.z), dueno = p:getId(), tipo = tipo, hasta = systemTime() + vida, armada = systemTime() + 500 }
	pos:sendMagicEffect(CONST_ME_MAGIC_POWDER)
	if not repasando then
		repasando = true
		addEvent(repaso, 200)
	end
	return true
end

Talentos.ponerTrampa = poner -- trampas de clase del Cazador (clases/cazador.lua)

-- Las trampas no se cogen, no se mueven y no se usan.
local noMover = EventCallback("TramperoNoMover")
function noMover.playerOnMoveItem(player, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if item:getActionId() == AID then
		player:sendCancelMessage(RETURNVALUE_NOTMOVABLE)
		return false
	end
	return true
end
noMover:register()

-- 223 Trampa de Cepo: un cepo a tus pies (30 s); el primer enemigo que lo pisa recibe daño y queda inmóvil 3 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "trampero") then
			return false
		end
		if not poner(p, p:getPosition(), "cepo", 30000) then
			p:sendCancelMessage("Aqu\237 no se puede poner una trampa.")
			p:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		local mr = Talentos.rango(p, "mano_rapida")
		if mr > 0 then
			Talentos.acortarEspera(p, 223, 10000 - 1000 * mr)
		end
		return true
	end
	reg(spell, { nombre = "Trampa de Cepo", palabras = "trampa de cepo", grupo = "support", vocacion = "cazador", id = 223, espera = 10, mana = 15 })
end

-- 245 Trampa Explosiva: como el cepo, pero al pisarla estalla: fuego en 3×3.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "trampero") then
			return false
		end
		if not poner(p, p:getPosition(), "explosiva", 30000) then
			p:sendCancelMessage("Aqu\237 no se puede poner una trampa.")
			p:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		return true
	end
	reg(spell, { nombre = "Trampa Explosiva", palabras = "trampa explosiva", grupo = "support", vocacion = "cazador", id = 245, espera = 12, mana = 25 })
end

-- 246 Red: el objetivo queda inmóvil 4 s y los enemigos a 1 casilla de él, 2 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		local t = objetivo(variant)
		if not p or not t or not deRama(p, "trampero") then
			return false
		end
		local pa = Talentos.rango(p, "presa_atrapada")
		local function atrapar(c, ms)
			if Control.inmovil(c, ms, CONST_ME_STUN) and pa > 0 then
				Control.marcar(c, "trampa", ms, 1 + 0.04 * pa, p:getId())
			end
		end
		p:getPosition():sendDistanceEffect(t:getPosition(), CONST_ANI_LARGEROCK)
		atrapar(t, 4000 + 500 * Talentos.rango(p, "nudos_dobles"))
		for _, c in ipairs(Control.enemigos(t:getPosition(), 1, { [t:getId()] = true })) do
			atrapar(c, 2000)
		end
		return true
	end
	reg(spell, { nombre = "Red", palabras = "lanzar red", vocacion = "cazador", id = 246, espera = 15, mana = 25, alcance = 6 })
end

-- 247 Campo de Trampas: 4 cepos a 2 casillas de ti (norte, sur, este, oeste) que duran 20 s.
do
	local spell = Spell("instant")
	function spell.onCastSpell(creature, variant)
		if not Lanzamiento.permitir(creature) then return false end
		local p = creature:getPlayer()
		if not p or not deRama(p, "trampero") then
			return false
		end
		local pos, n = p:getPosition(), 0
		for _, d in ipairs({ { 0, -2 }, { 0, 2 }, { 2, 0 }, { -2, 0 } }) do
			if poner(p, Position(pos.x + d[1], pos.y + d[2], pos.z), "cepo", 20000) then
				n = n + 1
			end
		end
		if n == 0 then
			p:sendCancelMessage("Aqu\237 no se pueden poner trampas.")
			return false
		end
		logger.info("[Trampero] Campo de Trampas de {}: {} cepos", p:getName(), n)
		return true
	end
	reg(spell, { nombre = "Campo de Trampas", palabras = "campo de trampas", grupo = "support", vocacion = "cazador", id = 247, espera = 45, mana = 50 })
end
