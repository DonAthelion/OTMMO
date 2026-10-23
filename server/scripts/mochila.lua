-- OT-MMO: todo personaje entra con una mochila en la espalda.
-- send_first_items.lua (Canary) ya se la da a los personajes nuevos en su primer login; esto cubre a los que, por lo que
-- sea (la tiraron, se perdió, personaje viejo), entran sin nada en la ranura de la espalda. Medio segundo después del
-- login: así corre después del kit inicial y antes de la Piedra de Hogar (hogar.lua, a 1 s), que necesita la mochila.
-- Nunca duplica: si la ranura tiene algo, no se toca.
local MOCHILA = 2854

local function revisar(playerId)
	local player = Player(playerId)
	if not player or player:getSlotItem(CONST_SLOT_BACKPACK) then
		return
	end
	if player:addItem(MOCHILA, 1, false, 1, CONST_SLOT_BACKPACK) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No llevabas mochila: te damos una nueva en la espalda.")
	end
end

local mochila = CreatureEvent("MochilaLogin")
function mochila.onLogin(player)
	addEvent(revisar, 500, player:getId())
	return true
end
mochila:register()
