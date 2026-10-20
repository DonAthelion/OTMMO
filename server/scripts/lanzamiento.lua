-- Lanzamientos con carga (channeling): el hechizo no sale al decir sus palabras, sino al terminar la carga.
-- Moverse, morir o desconectarse lo interrumpe: se devuelve el maná y se quita el tiempo de espera.
-- El cliente muestra la barra de lanzamiento con el opcode extendido OPCODE (modules/game_vitals):
--   "I|<nombre>|<ms>"  empieza una carga de <ms> milisegundos
--   "F|ok" / "F|x"     termina (lanzado / interrumpido)
-- Uso desde un hechizo:  return Lanzamiento.iniciar(player, spellId, mana, "Nova de Hielo", 1500, function(p) ... end)
-- opciones.danio = true: recibir daño también la interrumpe (recolectar, Piedra de Retorno).
-- spellId puede ser nil (cargas que no son hechizos): entonces no hay tiempo de espera que quitar.

Lanzamiento = {}

local OPCODE = 101
local PASO = 100 -- ms entre comprobaciones de movimiento
local activos = {} -- [playerId] = { fin, pos, nombre, spellId, mana }

local function terminar(player, ok)
	activos[player:getId()] = nil
	player:sendExtendedOpcode(OPCODE, ok and "F|ok" or "F|x")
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
	player:sendExtendedOpcode(OPCODE, ("I|%s|%d"):format(nombre, ms))
	addEvent(vigilar, PASO, player:getId())
	return true
end

function Lanzamiento.cargando(player)
	return activos[player:getId()] ~= nil
end
