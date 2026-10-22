-- Paso del Norte: la franja de escombros del derrumbe (1491-1494, 1327; acción 45201, la pone
-- tools/map-editor/scripts/construir_tierras_altas.mts) solo deja pasar a quien hizo la misión de Brunna («Fuego en el
-- derrumbe», misiones/datos_tierras_altas.lua), que deja el storage PASO.ST en 1. Los demás vuelven atrás con un aviso.
-- Antes de publicar el mapa de las Tierras Altas la franja no existe y esto no hace nada.

PasoNorte = { ST = 47210, AID = 45201 }

local AVISO = "Un derrumbe tapa el Paso del Norte. Brunna, la zapadora de los Talleres, sabe cómo abrirlo."

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241" }
local function cp(s)
	return (s:gsub("[\195][\128-\191]", function(c) return CP[c] or c end))
end

function PasoNorte.abierto(player)
	return player:getStorageValue(PasoNorte.ST) == 1 or player:getGroup():getAccess()
end

local franja = MoveEvent()
function franja.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player or PasoNorte.abierto(player) then
		return true
	end
	-- viene del sur (la calle): vuelve atrás; si viniera del norte (no debería), se le deja salir
	if fromPosition.y > position.y or fromPosition.z ~= position.z then
		player:teleportTo(fromPosition, true)
		position:sendMagicEffect(CONST_ME_POFF)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(AVISO))
	end
	return true
end
franja:type("stepin")
franja:aid(PasoNorte.AID)
franja:register()
