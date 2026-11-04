-- Cofre de la sala secreta de la Galería del Turbal (Calzada Vieja, parte e; piso 9, al fondo de la grieta de la Hondonada).
-- Se abre UNA vez por personaje: oro y una gema rara al azar (equipo/gemas.lua). Posición: calzada/cartografa.lua.
local AID, STORAGE = 46510, 47137
local cofre = Action()
function cofre.onUse(player, item)
	if player:getStorageValue(STORAGE) > 0 then
		player:sendCancelMessage("El cofre esta vacio. Lo vaciaste tu.")
		return true
	end
	player:setStorageValue(STORAGE, os.time())
	player:addMoney(300)
	local tipo = math.random(#Gemas.TIPOS)
	player:addItem(Gemas.id(tipo, 2), 1)
	item:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Bajo el musgo hay una bolsa podrida: 300 de oro y una gema. Alguien la escondio aqui hace mucho.")
	return true
end
cofre:aid(AID)
cofre:register()
