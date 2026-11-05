-- Tierras Altas (c): cofre del nido de los vigías, en la punta norte de la cresta este del Desfiladero de los Colmillos
-- (piso 6; tools/map-editor/scripts/altas_crestas.mts). Una vez por personaje: oro, pociones y una gema.
local AID, STORAGE = 46552, 47996
local cofre = Action()
function cofre.onUse(player, item)
	if player:getStorageValue(STORAGE) > 0 then
		player:sendCancelMessage("El cofre esta vacio. Ya lo abriste.")
		return true
	end
	player:setStorageValue(STORAGE, os.time())
	player:addMoney(250)
	player:addItem(7876, 3)
	player:addItem(Gemas.id(math.random(#Gemas.TIPOS), 1), 1)
	item:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "El botin de los vigias orcos: 250 de oro, 3 pociones de vida y una gema.")
	return true
end
cofre:aid(AID)
cofre:register()
