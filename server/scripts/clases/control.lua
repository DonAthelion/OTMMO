-- Piezas comunes de los hechizos de control (tanda del 23-oct: Guardián, Cazador, Centinela, Trampero; diseño en el vault
-- OT-MMO/clases/hechizos-por-nivel.md): inmovilizar, ralentizar, atraer, buscar casilla libre, enemigos cercanos y
-- marcas que suben el daño recibido (las lee Talentos.alGolpear en talentos/efectos.lua).
-- Canary no carga los scripts en orden: aquí no se usa nada de otros archivos al cargar, solo dentro de funciones.

Control = Control or {}

local SUB_INMOVIL, SUB_LENTO = 4960, 4961

-- Inmóvil ms milisegundos (raíz + parálisis al 100 %). Devuelve false si es inmune.
function Control.inmovil(c, ms, efecto)
	if not c or c:getHealth() <= 0 then
		return false
	end
	-- ROOTED no deja andar (la parálisis sola deja la velocidad mínima del motor, 40); la parálisis lo muestra al cliente.
	-- ROOTED va SIN subid: el motor solo mira el subid 0 (Creature::hasCondition en internalMoveCreature/startAutoWalk);
	-- con el 4960 los monstruos seguían andando a 40 (visto en la prueba del 23-oct, tanda 2).
	local r = Condition(CONDITION_ROOTED)
	r:setParameter(CONDITION_PARAM_TICKS, math.floor(ms))
	c:addCondition(r)
	local p = Condition(CONDITION_PARALYZE)
	p:setParameter(CONDITION_PARAM_SUBID, SUB_INMOVIL)
	p:setParameter(CONDITION_PARAM_TICKS, math.floor(ms))
	p:setFormula(-1, 0, -1, 0)
	c:addCondition(p)
	if efecto then
		c:getPosition():sendMagicEffect(efecto)
	end
	-- los inmunes no se la quedan (hasCondition(tipo, subid): sin el subid busca el 0 y siempre daba false)
	return c:hasCondition(CONDITION_ROOTED) or c:hasCondition(CONDITION_PARALYZE, SUB_INMOVIL)
end

-- Ralentiza un «frac» (0,5 = la mitad de velocidad) durante ms.
-- Con la velocidad en CONDITION_PARAM_SPEED: en este Canary setFormula da la velocidad NUEVA como a × (base − 40) + b,
-- así que setFormula(-0,5…) dejaba al monstruo en el mínimo (40), no a la mitad (visto en la prueba del 23-oct).
function Control.lento(c, ms, frac)
	if not c or c:getHealth() <= 0 then
		return false
	end
	local p = Condition(CONDITION_PARALYZE)
	p:setParameter(CONDITION_PARAM_SUBID, SUB_LENTO)
	p:setParameter(CONDITION_PARAM_TICKS, math.floor(ms))
	p:setParameter(CONDITION_PARAM_SPEED, -math.max(1, math.floor(c:getBaseSpeed() * frac)))
	c:addCondition(p)
	return c:hasCondition(CONDITION_PARALYZE, SUB_LENTO)
end

-- Jefes: no se les arrastra ni se les encierra (los que empujan criaturas son los jefes de monstruos/*.lua).
function Control.esJefe(m)
	local t = m and m:isMonster() and m:getType()
	return t and (t:isRewardBoss() or t:canPushCreatures()) or false
end

-- Monstruos hostiles (no invocaciones de nadie) a r casillas de pos, del más cercano al más lejano.
function Control.enemigos(pos, r, excluir)
	local l = {}
	for _, c in ipairs(Game.getSpectators(pos, false, false, r, r, r, r)) do
		local cp = c:getPosition() -- getSpectators devuelve más allá del rango pedido: se filtra a mano
		if c:isMonster() and not c:getMaster() and c:getHealth() > 0 and (not excluir or not excluir[c:getId()])
			and cp.z == pos.z and math.max(math.abs(cp.x - pos.x), math.abs(cp.y - pos.y)) <= r then
			l[#l + 1] = c
		end
	end
	table.sort(l, function(a, b) return a:getPosition():getDistance(pos) < b:getPosition():getDistance(pos) end)
	return l
end

local function libre(c, p)
	local t = Tile(p)
	return t and t:getGround() and not t:getTopCreature() and t:queryAdd(c) == RETURNVALUE_NOERROR
		and not t:hasFlag(TILESTATE_FLOORCHANGE) and not t:hasFlag(TILESTATE_TELEPORT)
end
Control.libre = libre

-- Casilla libre al lado de «centro» para la criatura c; la más cercana a «hacia» (si se da).
function Control.casillaJunto(c, centro, hacia)
	local mejor, dist = nil, 99
	for dx = -1, 1 do
		for dy = -1, 1 do
			if dx ~= 0 or dy ~= 0 then
				local p = Position(centro.x + dx, centro.y + dy, centro.z)
				if libre(c, p) then
					local d = hacia and p:getDistance(hacia) or 0
					if d < dist then
						mejor, dist = p, d
					end
				end
			end
		end
	end
	return mejor
end

-- Trae al monstruo m a una casilla libre junto al jugador. Devuelve true si lo movió.
function Control.atraer(m, player, efecto)
	if Control.esJefe(m) then
		return false
	end
	local desde = m:getPosition()
	if desde:getDistance(player:getPosition()) <= 1 then
		return true
	end
	local p = Control.casillaJunto(m, player:getPosition(), desde)
	if not p then
		return false
	end
	desde:sendDistanceEffect(player:getPosition(), efecto or CONST_ANI_WHIRLWINDAXE)
	m:teleportTo(p, true)
	p:sendMagicEffect(CONST_ME_GROUNDSHAKER)
	return true
end

-- Casillas de la línea de «desde» hacia «hasta», n pasos (Bresenham), sin la de salida.
function Control.linea(desde, hasta, n)
	local l, dx, dy = {}, hasta.x - desde.x, hasta.y - desde.y
	local pasos = math.max(math.abs(dx), math.abs(dy))
	if pasos == 0 then
		return l
	end
	for i = 1, n do
		l[#l + 1] = Position(desde.x + math.floor(dx * i / pasos + 0.5), desde.y + math.floor(dy * i / pasos + 0.5), desde.z)
	end
	return l
end

-- Marcas que suben el daño que recibe una criatura (de quien sea, o solo del que la puso).
-- marcas[criatura][clave] = { hasta = ms, mult = 1.15, de = playerId|nil }
local marcas = {}
function Control.marcar(c, clave, ms, mult, de)
	local id = c:getId()
	marcas[id] = marcas[id] or {}
	marcas[id][clave] = { hasta = systemTime() + ms, mult = mult, de = de }
end

function Control.marcado(c, clave)
	local m = marcas[c:getId()]
	local e = m and m[clave]
	return e and systemTime() < e.hasta and e or nil
end

-- Multiplicador de daño de todas las marcas vivas de «objetivo» para un golpe de «atacante».
function Control.multMarcas(atacante, objetivo)
	local m = marcas[objetivo:getId()]
	if not m then
		return 1
	end
	local f, ahora, vivas = 1, systemTime(), false
	for clave, e in pairs(m) do
		if ahora < e.hasta then
			vivas = true
			if not e.de or e.de == atacante:getId() then
				f = f * e.mult
			end
		else
			m[clave] = nil
		end
	end
	if not vivas then
		marcas[objetivo:getId()] = nil
	end
	return f
end

-- Balas Perforantes (Gunslinger, 31-oct; vault OT-MMO/clases/gunslinger.md): las firmas de las tres ramas le rompen la
-- armadura al objetivo. Cada carga sube un PERFORADO.paso el daño FÍSICO que recibe de TODOS (jugadores y mascotas), hasta
-- PERFORADO.tope cargas, durante PERFORADO.ms (cada carga nueva lo renueva). Es UNA sola cuenta por monstruo: dos
-- Gunslinger no la suben al doble, la llenan antes. No hay otras reducciones de armadura en el juego (31-oct); va aparte
-- de las marcas (la Marca del Cazador sube todo el daño, también el mágico), así que como mucho se multiplican
-- ×1,15 (marca) × PERFORADO (físico). Lo ve todo el mundo: chispas de armadura al sumar y cada 2 s mientras dura.
Control.PERFORADO = { paso = 0.03, tope = 5, ms = 10000 }
local perforados = {} -- [creatureId] = { cargas, hasta }

function Control.perforar(c, n)
	if not c or not c:isMonster() or c:getHealth() <= 0 then
		return 0
	end
	local P, id, ahora = Control.PERFORADO, c:getId(), systemTime()
	local e = perforados[id]
	local nueva = not e or ahora >= e.hasta
	if nueva then
		e = { cargas = 0 }
		perforados[id] = e
	end
	e.cargas = math.min(P.tope, e.cargas + (n or 1))
	e.hasta = ahora + P.ms
	c:getPosition():sendMagicEffect(e.cargas >= P.tope and CONST_ME_EXPLOSIONHIT or CONST_ME_BLOCKHIT)
	if nueva then
		local function latido()
			local m, x = Creature(id), perforados[id]
			if not m or not x or systemTime() >= x.hasta then
				perforados[id] = nil
				return
			end
			m:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			addEvent(latido, 2000)
		end
		addEvent(latido, 2000)
	end
	return e.cargas
end

-- Multiplicador del daño físico que recibe c por las Balas Perforantes (1 si no tiene).
function Control.multPerforado(c)
	local e = perforados[c:getId()]
	if not e then
		return 1
	end
	if systemTime() >= e.hasta then
		perforados[c:getId()] = nil
		return 1
	end
	return 1 + Control.PERFORADO.paso * e.cargas
end

function Control.cargasPerforado(c)
	local e = perforados[c:getId()]
	return e and systemTime() < e.hasta and e.cargas or 0
end

-- Pone la espera de otro hechizo (spellId) en ms: las versiones «Gran …» comparten espera con la vieja.
function Control.espera(player, spellId, ms)
	if Talentos and Talentos.acortarEspera then
		Talentos.acortarEspera(player, spellId, ms)
	end
end

-- Cobra maná extra (el motor ya cobró el del hechizo al terminar onCastSpell): para la vieja que lanza la «Gran».
function Control.cobrarMana(player, n)
	addEvent(function(pid)
		local p = Player(pid)
		if p then
			p:addMana(-math.min(n, p:getMana()))
		end
	end, 0, player:getId())
end

-- Huir (Miedo del Brujo): n pasos de 0,5 s alejándose de «de» (posición fija), sin objetivo ni a quién seguir (si no, la
-- persecución lo devuelve al instante). Como Visión del Pozo (brujo.lua). Si no puede moverse, se queda quieto.
function Control.huir(m, de, n)
	local mid = m:getId()
	local function paso(k)
		local mm = Monster(mid)
		if not mm or mm:getHealth() <= 0 or k <= 0 then
			return
		end
		mm:setTarget(nil)
		mm:setFollowCreature(nil)
		local a = mm:getPosition()
		local sx = a.x > de.x and 1 or a.x < de.x and -1 or 0
		local sy = a.y > de.y and 1 or a.y < de.y and -1 or 0
		for _, d in ipairs({ { sx, sy }, { sx, 0 }, { 0, sy }, { sx ~= 0 and sx or 1, sy ~= 0 and sy or 1 } }) do
			if d[1] ~= 0 or d[2] ~= 0 then
				local t = Tile(Position(a.x + d[1], a.y + d[2], a.z))
				if t and not t:hasFlag(TILESTATE_PROTECTIONZONE) and mm:move(t, 0) == RETURNVALUE_NOERROR then
					break
				end
			end
		end
		if k % 2 == 0 then
			mm:getPosition():sendMagicEffect(CONST_ME_SMALLCLOUDS)
		end
		addEvent(paso, 500, k - 1)
	end
	paso(n)
end
