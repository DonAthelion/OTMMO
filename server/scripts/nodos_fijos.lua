-- Objetos del mundo que no se pueden coger ni mover (4-nov): los nodos de «recoger» de las misiones (actionId 46410,
-- misiones/misiones.lua: trigo, juncos, papeles, leña, la reja del arado...), el cofre secreto del Turbal (46510) y la
-- mesa de la cartógrafa (46511). Antes cualquiera podía llevárselos y la misión dejaba de funcionar para los demás.
local FIJOS = { [46410] = true, [46510] = true, [46511] = true, [46521] = true, [46541] = true, [46542] = true, [46543] = true, [46544] = true, [46550] = true, [46551] = true, [46552] = true, [46553] = true } -- 46521: cofre de la Madriguera (bosque/madriguera.lua)

local fijo = EventCallback("NodosFijos")
function fijo.playerOnMoveItem(player, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if FIJOS[item:getActionId()] and fromPosition.x ~= CONTAINER_POSITION then
		player:sendCancelMessage(RETURNVALUE_NOTPOSSIBLE)
		return false
	end
	return true
end
fijo:register()
