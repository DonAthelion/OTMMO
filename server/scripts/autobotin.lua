-- Botín automático, activable por jugador. Al matar una criatura, si lo tienes activado, el oro y los objetos pasan a tu
-- mochila sin abrir el cadáver; lo que no cabe (o pesa de más) se queda en él y se avisa una sola vez.
-- Reutiliza el autobotín de Canary (Creature::onDeath -> Game::playerQuickLootCorpse, estado en el KV «features/autoloot»:
-- 0 apagado, 1 activo, 2 activo también con jefes de recompensa). Solo recoge quien tiene derecho al cadáver (dueño o
-- grupo). El botín de jefe de las dungeons NO pasa por el cadáver: lo reparte a dados botin_dados.lua.
-- Requiere autoLoot = true en config.lua. El mensaje «Loot of …» ya no sale (showLootMessage = false).
--
-- Interruptor: botón «Botín automático» del micromenú (cliente, game_autobotin + game_hud) o el comando !botin
-- (!botin on | off; sin parámetro alterna). El comando de Canary !autoloot [all|on|off] sigue funcionando.
-- Opcode extendido 126: servidor -> cliente «A|0» o «A|1» (estado); cliente -> servidor «P» (pedir estado), «T» (alternar),
-- «1» o «0» (fijar). Textos al cliente en cp1252 con escapes (\237 = í, \225 = á): el cliente no lee UTF-8.
-- Encendido, el cliente lo muestra además como un estado permanente arriba a la izquierda (game_estados).

local OPCODE = 126

local function activo(player)
	local v = player:getFeature(Features.AutoLoot)
	return v ~= nil and v ~= false and tonumber(v) ~= 0
end

local function enviar(player)
	player:sendExtendedOpcode(OPCODE, "A|" .. (activo(player) and "1" or "0"))
end

local function fijar(player, encendido, avisar)
	player:setFeature(Features.AutoLoot, encendido and 1 or 0)
	enviar(player)
	if avisar then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, encendido
			and "Bot\237n autom\225tico activado: lo que sueltan las criaturas va directo a tu mochila."
			or "Bot\237n autom\225tico desactivado: tendr\225s que abrir los cad\225veres.")
	end
end

local cmd = TalkAction("!botin")
function cmd.onSay(player, words, param)
	param = (param or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if param == "on" or param == "si" or param == "s\237" then -- «sí» llega en cp1252
		fijar(player, true, true)
	elseif param == "off" or param == "no" then
		fijar(player, false, true)
	elseif param == "" then
		fijar(player, not activo(player), true)
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Uso: !botin [on|off]. Sin par\225metro, alterna.")
	end
	return true
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()

local pide = CreatureEvent("AutobotinOpcode")
function pide.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	if buffer == "T" then
		fijar(player, not activo(player), true)
	elseif buffer == "1" or buffer == "0" then
		fijar(player, buffer == "1", true)
	else
		enviar(player)
	end
end
pide:register()

local entrar = CreatureEvent("AutobotinLogin")
function entrar.onLogin(player)
	player:registerEvent("AutobotinOpcode")
	return true
end
entrar:register()
