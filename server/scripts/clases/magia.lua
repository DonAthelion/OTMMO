-- Piezas comunes de los hechizos de las clases mágicas (tanda 2 del 23-oct: Druida, Brujo, Hechicero; diseño en el vault
-- OT-MMO/clases/hechizos-por-nivel.md): aliados cercanos, curas, repeticiones, maldiciones que bajan el daño de un
-- monstruo, silencio y bonos de daño del lanzador (los lee Talentos.alGolpear en talentos/efectos.lua).
-- Canary no carga los scripts en orden: aquí no se usa nada de otros archivos al cargar, solo dentro de funciones.

Magia = Magia or {}

-- Jugadores vivos a r casillas de pos (mismo piso, distancia real: getSpectators devuelve más allá del rango).
function Magia.aliados(pos, r)
	local l = {}
	for _, c in ipairs(Game.getSpectators(pos, false, true, r, r, r, r)) do
		local cp = c:getPosition()
		if c:getHealth() > 0 and cp.z == pos.z and math.max(math.abs(cp.x - pos.x), math.abs(cp.y - pos.y)) <= r then
			l[#l + 1] = c
		end
	end
	return l
end

-- Criatura del variant (objetivo del hechizo) o nil.
function Magia.objetivo(variant)
	local n = variant and variant:getNumber()
	return n and n > 0 and Creature(n) or nil
end

-- Jugador nombrado en el parámetro (hechizos con hasParams: «sauce lloron "Nombre»); sin nombre, el propio lanzador.
-- (needTarget + hasPlayerNameParam no deja lanzarlo sobre uno mismo sin nombre: Canary busca el nombre vacío.)
function Magia.aliadoDe(creature, variant, alcance)
	local nombre = variant and variant:getString() or ""
	local t = nombre == "" and creature or Player(nombre)
	if not t or not t:isPlayer() or t:getHealth() <= 0 then
		creature:sendCancelMessage(RETURNVALUE_PLAYERWITHTHISNAMEISNOTONLINE)
		creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		return nil
	end
	local a, b = t:getPosition(), creature:getPosition()
	if alcance and (a.z ~= b.z or a:getDistance(b) > alcance or not b:isSightClear(a)) then
		creature:sendCancelMessage(RETURNVALUE_TOOFARAWAY)
		creature:getPosition():sendMagicEffect(CONST_ME_POFF)
		return nil
	end
	return t
end

-- Cura de c a t entre min y max (pasa por la amenaza de las curas y los críticos de Pulso Verde).
function Magia.curar(c, t, min, max, efecto)
	doTargetCombatHealth(c, t, COMBAT_HEALING, math.floor(min), math.floor(max), efecto or CONST_ME_MAGIC_GREEN)
end

-- fn(i) n veces, una cada «cada» ms (la primera al momento si inmediato). Si fn devuelve false, para.
function Magia.repetir(n, cada, fn, inmediato)
	local function paso(i)
		if i > n then
			return
		end
		if fn(i) == false then
			return
		end
		addEvent(paso, cada, i + 1)
	end
	if inmediato then
		paso(1)
	else
		addEvent(paso, cada, 1)
	end
end

-- Daño de p a los enemigos a r casillas de centro (monstruos hostiles; nunca jugadores). Devuelve cuántos.
function Magia.area(p, centro, r, tipo, min, max, efecto, cada)
	local n = 0
	for _, m in ipairs(Control.enemigos(centro, r)) do
		doTargetCombatHealth(p, m, tipo, -math.floor(min), -math.floor(max), efecto or CONST_ME_NONE)
		if cada then
			cada(m)
		end
		n = n + 1
	end
	return n
end

-- Casillas a r de centro (para pintar efectos de área).
function Magia.pintar(centro, r, efecto)
	for dx = -r, r do
		for dy = -r, r do
			Position(centro.x + dx, centro.y + dy, centro.z):sendMagicEffect(efecto)
		end
	end
end

-- Maldiciones sobre monstruos: el daño que HACEN baja (Maldición de Debilidad, Maldición de Lentitud). La más fuerte manda.
local debiles = {} -- [monsterId] = { hasta, f }
function Magia.debilitar(m, ms, f)
	local e = debiles[m:getId()]
	if e and systemTime() < e.hasta and e.f <= f then
		e.hasta = math.max(e.hasta, systemTime() + ms)
		return
	end
	debiles[m:getId()] = { hasta = systemTime() + ms, f = f }
end

function Magia.factorAtaque(m)
	local e = m and debiles[m:getId()]
	if not e then
		return 1
	end
	if systemTime() > e.hasta then
		debiles[m:getId()] = nil
		return 1
	end
	return e.f
end

-- Silencio (Hechicero): el monstruo no lanza hechizos (sus golpes que no son cuerpo a cuerpo no hacen daño).
local mudos = {} -- [monsterId] = hasta
function Magia.silenciar(m, ms)
	mudos[m:getId()] = systemTime() + ms
end

function Magia.silenciado(m)
	local h = m and mudos[m:getId()]
	if h and systemTime() > h then
		mudos[m:getId()] = nil
		return false
	end
	return h ~= nil
end

-- Bonos de daño del lanzador (Pacto de Sangre, Despertar del Pozo...): [playerId][clave] = { hasta, mult }.
local bonos = {}
function Magia.bono(p, clave, ms, mult)
	bonos[p:getId()] = bonos[p:getId()] or {}
	bonos[p:getId()][clave] = { hasta = systemTime() + ms, mult = mult }
end

function Magia.conBono(p, clave)
	local b = bonos[p:getId()]
	local e = b and b[clave]
	return e and systemTime() < e.hasta or false
end

function Magia.multAtacante(p)
	local b = bonos[p:getId()]
	if not b then
		return 1
	end
	local f, ahora = 1, systemTime()
	for clave, e in pairs(b) do
		if ahora < e.hasta then
			f = f * e.mult
		else
			b[clave] = nil
		end
	end
	return f
end

-- Lo que recibe un jugador de un monstruo maldito o silenciado.
local defensa = CreatureEvent("MagiaDefensa")
function defensa.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	if not attacker or not attacker:isMonster() or ptipo == COMBAT_HEALING then
		return primary, ptipo, secondary, stipo
	end
	if origin ~= ORIGIN_MELEE and Magia.silenciado(attacker) then
		return 0, ptipo, 0, stipo
	end
	local f = Magia.factorAtaque(attacker)
	if f ~= 1 then
		primary, secondary = math.floor(primary * f), math.floor(secondary * f)
	end
	return primary, ptipo, secondary, stipo
end
defensa:register()

local entrar = CreatureEvent("MagiaLogin")
function entrar.onLogin(player)
	player:registerEvent("MagiaDefensa")
	return true
end
entrar:register()

local salir = CreatureEvent("MagiaLogout")
function salir.onLogout(player)
	bonos[player:getId()] = nil
	return true
end
salir:register()
