-- Marismas (b): cofre de la garcera, en la cima del Otero de las Garzas (piso 5; tools/map-editor/scripts/cenagal_otero.mts).
-- Una vez por personaje: oro, pociones y una gema.
local AID, STORAGE = 46553, 47997
local cofre = Action()
function cofre.onUse(player, item)
	if player:getStorageValue(STORAGE) > 0 then
		player:sendCancelMessage("El cofre esta vacio. Ya lo abriste.")
		return true
	end
	player:setStorageValue(STORAGE, os.time())
	player:addMoney(500)
	player:addItem(7876, 4)
	player:addItem(Gemas.id(math.random(#Gemas.TIPOS), 2), 1)
	item:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Entre las ramas de la garcera, el hatillo de un turbero: 500 de oro, 4 pociones de vida y una gema.")
	return true
end
cofre:aid(AID)
cofre:register()
