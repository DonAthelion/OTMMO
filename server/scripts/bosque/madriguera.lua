-- Bosque del Tuerto (c): cofre de la Madriguera de la Loma (pasadizo por dentro de la loma, piso 7;
-- tools/map-editor/scripts/bosque_madriguera.mts). Una vez por personaje: 3 pociones de vida pequeñas y 80 de oro.
local AID, STORAGE = 46521, 47199
local cofre = Action()
function cofre.onUse(player, item)
	if player:getStorageValue(STORAGE) > 0 then
		player:sendCancelMessage("El cofre esta vacio. Ya lo abriste.")
		return true
	end
	player:setStorageValue(STORAGE, os.time())
	player:addItem(7876, 3)
	player:addMoney(80)
	item:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Algun contrabandista escondio aqui su reserva: 3 pociones de vida y 80 de oro.")
	return true
end
cofre:aid(AID)
cofre:register()
