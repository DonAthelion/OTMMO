-- Maren, la tendera de Vigilia (fase 4): tienda NPC con la ventana de comercio de Tibia.
-- Vende lo básico (pociones, herramientas, mochila) y compra materiales a precio bajo: es la fuente de oro
-- mínima y el «suelo» de precios; el mercado entre jugadores (mercado.lua) debería pagar más.
-- No compra equipo ni lingotes: comprar lo fabricado abriría un bucle de oro (mineral → lingote → venta).
-- Se habla con «hola» y «comerciar» (también «hi» y «trade»).
-- ponytail: precios provisionales a mano; revisar con el usuario cuando haya datos de juego.

local NOMBRE = "Maren"
local POS = Position(1578, 1416, 7) -- su tienda en el puerto de Vigilia

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["·"] = "\183" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local npcType = Game.createNpcType(NOMBRE)
local npcConfig = {
	name = NOMBRE,
	description = cp("Maren, la tendera de Vigilia"),
	health = 100, maxHealth = 100,
	walkInterval = 0, walkRadius = 0,
	outfit = { lookType = 136, lookHead = 78, lookBody = 58, lookLegs = 95, lookFeet = 115 },
	voices = { interval = 30000, chance = 20, { text = cp("Pociones y herramientas para el camino.") } },
	flags = { floorchange = false },
}

-- buy = lo que paga el jugador · sell = lo que paga Maren
npcConfig.shop = {
	{ itemName = cp("poción de vida pequeña"), clientId = 7876, buy = 25 },
	{ itemName = cp("poción de vida"), clientId = 266, buy = 50 },
	{ itemName = cp("poción de maná"), clientId = 268, buy = 60 },
	{ itemName = "mochila", clientId = 2854, buy = 20 },
	{ itemName = "flecha", clientId = 3447, buy = 3 }, -- munición del Cazador (también sale de Carpintería)
	{ itemName = "carcaj", clientId = 35562, buy = 60 }, -- las flechas van dentro, en la mano derecha
	{ itemName = "pala", clientId = 3457, buy = 40, sell = 5 },
	{ itemName = "cuerda", clientId = 3003, buy = 40, sell = 5 },
	{ itemName = "mineral de hierro", clientId = 5880, sell = 3 },
	{ itemName = "madera", clientId = 5901, sell = 2 },
	{ itemName = "hierba estrella", clientId = 3736, sell = 3 },
	{ itemName = "hueso", clientId = 3115, sell = 2 },
	{ itemName = "cuero", clientId = 5878, sell = 3 },
	{ itemName = "carne", clientId = 3577, sell = 1 },
	{ itemName = "tela", clientId = 5909, sell = 3 },
}

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
npcType.onMove = function(npc, creature, from, to) npcHandler:onMove(npc, creature, from, to) end
npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
npcType.onCloseChannel = function(npc, player) npcHandler:onCloseChannel(npc, player) end

npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks, totalCost)
	npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end
npcType.onSellItem = function(npc, player, itemId, subtype, amount, ignore, name, totalCost)
	player:sendTextMessage(MESSAGE_TRADE, cp(("Vendes %dx %s por %d de oro."):format(amount, name, totalCost)))
end
npcType.onCheckItem = function(npc, player, clientId, subType) end

npcHandler:setMessage(MESSAGE_GREET, cp("Bienvenido, |PLAYERNAME|. ¿Quieres {comerciar}?"))
npcHandler:setMessage(MESSAGE_FAREWELL, cp("Buen camino, |PLAYERNAME|."))
npcHandler:setMessage(MESSAGE_WALKAWAY, cp("Vuelve cuando quieras."))
npcHandler:setMessage(MESSAGE_SENDTRADE, cp("Mira lo que tengo."))
npcHandler:setCallback(CALLBACK_GREET, function(npc, player) if Misiones then Misiones.alSaludar(player, NOMBRE) end return true end) -- misiones/

local foco = FocusModule:new()
npcHandler:addModule(foco, npcConfig.name, true, true, true)
-- Palabras en español, además de las de Tibia que registra el módulo. Solo el mensaje exacto («hola» o
-- «hola maren»): saludar a otros jugadores cerca de la tienda no debe abrir el diálogo.
local function exacto(keywords, message)
	local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!¡]+$", "")
	return m == keywords[1] or m == keywords[1] .. " maren"
end
local function palabras(lista, accion)
	for _, w in ipairs(lista) do
		keywordHandler:addKeyword({ cp(w), callback = exacto }, accion, { module = foco })
	end
end
palabras({ "hola", "buenas" }, FocusModule.onGreet)
palabras({ "adios", "adiós" }, FocusModule.onFarewell)
palabras({ "comerciar", "comprar", "vender", "tienda" }, FocusModule.onTradeRequest)

npcType:register(npcConfig)

local arranque = GlobalEvent("MarenArranque")
function arranque.onStartup()
	if not Game.createNpc(NOMBRE, POS) then
		logger.error("[Maren] no se pudo crear la tendera en {}", POS:toString())
	end
	return true
end
arranque:register()

EquipoFuentes = EquipoFuentes or {} -- columna «fuente» del panel de equipo
table.insert(EquipoFuentes, { "Tienda de Maren", { 35562 } })
