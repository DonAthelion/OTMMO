-- Lanzamientos con carga (channeling): el hechizo no sale al decir sus palabras, sino al terminar la carga.
-- Moverse, morir o desconectarse lo interrumpe: se devuelve el maná y se quita el tiempo de espera.
-- Todos los jugadores cercanos (y el que lanza) ven una barra sobre su cabeza; opcode extendido OPCODE
-- (modules/game_vitals):
--   "C|<idCriatura>|<nombre>|<ms>"  empieza una carga de <ms> milisegundos
--   "X|<idCriatura>|ok" / "|x"      termina (lanzado / interrumpido)
-- ponytail: quien llega a la vista a mitad de una carga no la ve; basta para cargas de 1-3 s.
-- Uso desde un hechizo:  return Lanzamiento.iniciar(player, spellId, mana, "Nova de Hielo", 1500, function(p) ... end)
-- opciones.danio = true: recibir daño también la interrumpe (recolectar, Piedra de Retorno).
-- spellId puede ser nil (cargas que no son hechizos): entonces no hay tiempo de espera que quitar.

Lanzamiento = {}

local OPCODE = 101
local PASO = 100 -- ms entre comprobaciones de movimiento
local activos = {} -- [playerId] = { fin, pos, nombre, spellId, mana }

-- Envía a los jugadores que ven al lanzador (el rango de la pantalla del cliente, más un margen).
local function avisar(player, msg)
	for _, espectador in ipairs(Game.getSpectators(player:getPosition(), false, true, 9, 9, 7, 7)) do
		espectador:sendExtendedOpcode(OPCODE, msg)
	end
end

local function terminar(player, ok)
	activos[player:getId()] = nil
	avisar(player, ("X|%d|%s"):format(player:getId(), ok and "ok" or "x"))
end

local function vigilar(playerId)
	local player = Player(playerId)
	local carga = activos[playerId]
	if not carga then
		return
	end
	if not player then
		activos[playerId] = nil
		return
	end
	local p = player:getPosition()
	local herido = carga.danio and player:getHealth() < carga.vida
	if player:getHealth() <= 0 or herido or p.x ~= carga.pos.x or p.y ~= carga.pos.y or p.z ~= carga.pos.z then
		terminar(player, false)
		if carga.mana > 0 then
			player:addMana(carga.mana)
		end
		if carga.spellId then
			player:removeCondition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, carga.spellId)
		end
		player:sendCancelMessage(herido and "Te han golpeado: interrumpido." or "Lanzamiento interrumpido.")
		return
	end
	carga.vida = player:getHealth() -- si te curan durante la carga, vale la vida nueva
	if systemTime() >= carga.fin then
		terminar(player, true)
		carga.alTerminar(player)
		return
	end
	addEvent(vigilar, PASO, playerId)
end

-- Devuelve true para que el motor cobre el maná y ponga el tiempo de espera al empezar la carga.
function Lanzamiento.iniciar(player, spellId, mana, nombre, ms, alTerminar, opciones)
	if activos[player:getId()] then
		player:sendCancelMessage("Ya estas lanzando un hechizo.")
		return false
	end
	activos[player:getId()] = {
		fin = systemTime() + ms, pos = player:getPosition(), nombre = nombre,
		spellId = spellId, mana = mana or 0, alTerminar = alTerminar,
		danio = opciones and opciones.danio, vida = player:getHealth(),
	}
	avisar(player, ("C|%d|%s|%d"):format(player:getId(), nombre, ms))
	addEvent(vigilar, PASO, player:getId())
	return true
end

function Lanzamiento.cargando(player)
	return activos[player:getId()] ~= nil
end

--- Carga en curso: nombre y ms que le quedan (nil si no carga). Lo usa el HUD de arena (pvp/arena.lua).
function Lanzamiento.carga(player)
	local c = activos[player:getId()]
	if not c then
		return nil
	end
	return c.nombre, math.max(0, c.fin - systemTime())
end

-- !carga: SOLO PRUEBAS, quitar antes de abrir (como !evento y !materiales). Carga de 3 s sin hechizo
-- para ver la barra sobre la cabeza sin gastar maná.
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local cmdCarga = TalkAction("!carga")
function cmdCarga.onSay(player)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] then
		return false
	end
	Lanzamiento.iniciar(player, nil, 0, "Prueba", 3000, function() end)
	return false
end
cmdCarga:separator(" ")
cmdCarga:groupType("normal")
cmdCarga:register()

-- Shared spell gate: never charge mana or start a second cooldown while channeling.
function Lanzamiento.permitir(creature)
    if Abatido and Abatido.es(creature) then -- abatido.lua: en el suelo no se lanza nada
        creature:sendCancelMessage("Est\225s abatido.")
        return false
    end
    if creature and creature:isPlayer() and Lanzamiento.cargando(creature) then
        creature:sendCancelMessage("Ya estas canalizando. Muevete para cancelar antes de lanzar otra magia.")
        return false
    end
    if creature and creature:isPlayer() and Talentos and Talentos.alLanzar then -- Claridad, Torrente Interior (talentos/efectos.lua)
        Talentos.alLanzar(creature)
    end
    return true
end

function Lanzamiento.cancelar(player)
    if activos[player:getId()] then terminar(player, false) end
end
local salida = CreatureEvent("LanzamientoLogout")
function salida.onLogout(player)
    Lanzamiento.cancelar(player)
    return true
end
salida:register()

local muerte = CreatureEvent("LanzamientoMuerte")
function muerte.onDeath(player)
    Lanzamiento.cancelar(player)
    return true
end
muerte:register()
local loginCarga = CreatureEvent("LanzamientoLogin")
function loginCarga.onLogin(player)
    player:registerEvent("LanzamientoMuerte")
    return true
end
loginCarga:register()
