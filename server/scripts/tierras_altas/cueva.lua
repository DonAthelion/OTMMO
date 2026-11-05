-- Tierras Altas (b): cofre de la sala secreta de la Cueva de Hielo (por dentro del Macizo del Rompehielo, piso 6, al
-- fondo de la grieta de la galería; tools/map-editor/scripts/altas_cueva.mts). Una vez por personaje: oro y una gema rara.
local AID, STORAGE = 46551, 47995
local cofre = Action()
function cofre.onUse(player, item)
	if player:getStorageValue(STORAGE) > 0 then
		player:sendCancelMessage("El cofre esta vacio. Ya lo abriste.")
		return true
	end
	player:setStorageValue(STORAGE, os.time())
	player:addMoney(400)
	player:addItem(Gemas.id(math.random(#Gemas.TIPOS), 2), 1)
	item:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Bajo una capa de escarcha, el petate de un explorador que no volvio: 400 de oro y una gema.")
	return true
end
cofre:aid(AID)
cofre:register()
