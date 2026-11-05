-- Tierras Altas (a): la señal del mirador en la cima del Macizo del Rompehielo (tools/map-editor/scripts/altas_macizo.mts;
-- brasero vacío 2114, actionId 46550, en 1426,1115,4). Durante una VENTISCA en las Tierras Altas, quien la enciende la
-- termina para toda la región (Clima.terminar, server/scripts/clima/*) y se lleva un premio; fuera de la ventisca solo da
-- calor y luz un rato. El brasero arde 5 min y vuelve a apagarse.
local AID, VACIO, ENCENDIDO, ARDE = 46550, 2114, 2110, 5 * 60 * 1000
local REGION = "Tierras Altas"

local function apagar(x, y, z)
	local t = Tile(Position(x, y, z))
	local b = t and t:getItemById(ENCENDIDO)
	if b then b:transform(VACIO); b:setActionId(AID) end
end

local senal = Action()
function senal.onUse(player, item)
	if item:getId() ~= VACIO then
		player:sendCancelMessage("La señal ya arde.")
		return true
	end
	local ventisca = Clima and Clima.actual and Clima.actual(REGION) == "ventisca"
	local pos = item:getPosition()
	item:transform(ENCENDIDO)
	item:setActionId(AID)
	pos:sendMagicEffect(CONST_ME_HITBYFIRE)
	addEvent(apagar, ARDE, pos.x, pos.y, pos.z)
	if ventisca then
		if Clima.terminar then Clima.terminar(REGION) end
		player:addExperience(1500, true)
		player:addMoney(150)
		Game.broadcastMessage(("%s ha encendido la señal del Rompehielo: la ventisca amaina en las Tierras Altas."):format(player:getName()), MESSAGE_EVENT_ADVANCE)
	else
		player:sendTextMessage(MESSAGE_LOOK, "Enciendes la señal. Desde aquí arriba se ve medio mundo.")
	end
	return true
end
senal:aid(AID)
senal:register()
