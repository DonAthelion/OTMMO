-- NPC de las Marismas de Cenagal (región 3, vault OT-MMO/mapas/marismas-cenagal/plano.md §3): Ruy (Torre del Peaje),
-- y en Juncobruma Sabela (posada La Garza Tersa, hogar n.º 5), Mirela (hierbas), Bastian (curtidor), Ulme (barca),
-- la hermana Aldonza, Fenna (cartógrafa de la Última Ruta) e Ivo Juncal (Campamento de los Turberos). Posiciones:
-- cenagal/plano.lua (CenagalPlano.npc, generado por construir_cenagal.mts). Se crean SOLO si su casilla existe: antes
-- de publicar el mapa no hacen nada. También: la barca de Ulme (y su poste en Vigilia) y la cuerda de la cueva.
-- Mismo patrón que npcs/vigilia.lua (se habla con «hola»). Textos sin palabras prohibidas (Biblia §5: ni Pozo, ni
-- memoria, ni Cónclave, ni Edric). ponytail: precios provisionales.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u" }))
end

Cenagal = Cenagal or {}
Cenagal.ST_BARCA = 47220   -- 1 = la barca de Ulme está abierta (al entregar «La Calzada Vieja», datos_cenagal.lua)
Cenagal.ST_GARZA = 47221   -- 1 = la garza volvió a la posada («La garza tersa»)
local PRECIO_BARCA = 20
local AID_POSTE, AID_CUERDA = 45311, 45310

local function crear(def)
	local npcType = Game.createNpcType(def.nombre)
	local config = {
		name = def.nombre, description = cp(def.descripcion), health = 100, maxHealth = 100,
		walkInterval = 0, walkRadius = 0, outfit = def.outfit, flags = { floorchange = false },
		voices = def.voz and { interval = 40000, chance = 20, { text = cp(def.voz) } } or nil, shop = def.tienda,
	}
	local keywordHandler = KeywordHandler:new()
	local npcHandler = NpcHandler:new(keywordHandler)
	npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
	npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
	npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
	npcType.onMove = function(npc, creature, from, to) npcHandler:onMove(npc, creature, from, to) end
	npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
	npcType.onCloseChannel = function(npc, player) npcHandler:onCloseChannel(npc, player) end
	if def.tienda then
		npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks, totalCost)
			npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
		end
		npcType.onSellItem = function(npc, player, itemId, subtype, amount, ignore, name, totalCost)
			player:sendTextMessage(MESSAGE_TRADE, cp(("Vendes %dx %s por %d de oro."):format(amount, name, totalCost)))
		end
		npcType.onCheckItem = function() end
		npcHandler:setMessage(MESSAGE_SENDTRADE, cp("Mira lo que tengo."))
	end
	npcHandler:setMessage(MESSAGE_GREET, cp(def.saludo))
	npcHandler:setCallback(CALLBACK_GREET, function(npc, player)
		if Misiones then Misiones.alSaludar(player, def.nombre) end
		return true
	end)
	npcHandler:setMessage(MESSAGE_FAREWELL, cp(def.adios))
	npcHandler:setMessage(MESSAGE_WALKAWAY, cp(def.adios))
	if def.responder then
		npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, function(npc, player, type, msg)
			if not npcHandler:checkInteraction(npc, player) then return false end
			return def.responder(npc, player, sinAcentos(msg), npcHandler)
		end)
	end
	local foco = FocusModule:new()
	npcHandler:addModule(foco, config.name, true, true, def.tienda ~= nil)
	local function exacto(keywords, message)
		local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!\161]+$", "")
		return m == keywords[1] or m == keywords[1] .. " " .. def.nombre:lower()
	end
	for _, w in ipairs({ "hola", "buenas" }) do keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onGreet, { module = foco }) end
	for _, w in ipairs({ "adios", "chao" }) do keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onFarewell, { module = foco }) end
	if def.tienda then
		for _, w in ipairs({ "comerciar", "comprar", "tienda" }) do keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onTradeRequest, { module = foco }) end
	end
	npcType:register(config)
	return def
end
local function decir(npc, player, handler, texto)
	handler:say(cp(texto), npc, player)
	return true
end
local function rumor(lista)
	return lista[((tonumber(os.date("%j")) or 1) + 3) % #lista + 1]
end

-- Barca de Ulme: Juncobruma ↔ Vigilia, abierta desde «La Calzada Vieja» (P2). No sustituye la primera llegada a pie.
local function viajar(player, destino)
	if player:getStorageValue(Cenagal.ST_BARCA) ~= 1 then
		return "Todavía no te conozco. Cuando Ruy diga que eres de fiar, te llevo."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre tan caliente no subes a mi barca. Respira primero."
	end
	if not player:removeMoneyBank(PRECIO_BARCA) then
		return ("Son %d monedas. Sin oro no hay remo."):format(PRECIO_BARCA)
	end
	player:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_WATERSPLASH)
	return nil
end
Cenagal.viajar = viajar

local function pos(nombre)
	local p = CenagalPlano and CenagalPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end

local RUMORES_SABELA = {
	"La turba de los cortes hondos sale gris. Los viejos dicen que no hay que cortar tan abajo.",
	"Los anguileros venden en el malecón de Vigilia lo que nos roban aquí. Turba, anguila, redes.",
	"De noche, en el Bosque Ahogado, hay quien jura que se oye cantar. Yo cierro los postigos.",
	"La hermana Aldonza fue monja en la abadía. Se marchó antes de que se hundiera, y no habla de por qué.",
}

local NPCS = {
	crear({
		nombre = "Ruy", descripcion = "Ruy, el peajero de la Calzada Vieja",
		outfit = { lookType = 128, lookHead = 78, lookBody = 59, lookLegs = 58, lookFeet = 95, lookAddons = 0 },
		voz = "Peaje de la Liga del Puerto. Bueno, era. Ahora solo miro.",
		saludo = "Torre del Peaje, |PLAYERNAME|. Pregunta por la {calzada}, la {turba} o los {caimanes}.",
		adios = "Mira el agua al cruzar. Siempre mira el agua.",
		responder = function(npc, player, msg, h)
			if msg:find("calzada") then
				return decir(npc, player, h, "La Calzada Vieja la levantaron los monjes de la abadía. Piedra y tablón sobre la ría. Al sur, Juncobruma.")
			elseif msg:find("turba") then
				return decir(npc, player, h, "La turba no ha cambiado de sitio: ha cambiado ella. Llega gris a Vigilia y no prende.")
			elseif msg:find("caiman") then
				return decir(npc, player, h, "Suben a la orilla de la ría a tomar el sol. Y a comerse a los que no miran.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Sabela", descripcion = "Sabela, la posadera de La Garza Tersa",
		outfit = { lookType = 136, lookHead = 0, lookBody = 86, lookLegs = 79, lookFeet = 115 },
		voz = "Sopa de anguila y cama seca. En la ciénaga, eso es un lujo.",
		saludo = "Bienvenido a La Garza Tersa, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber de la {garza} o hacer de la posada tu {hogar}?",
		adios = "Que no se te mojen las botas.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "pescado", clientId = 3578, buy = 6 },
			{ itemName = cp("poción de vida"), clientId = 7876, buy = 30 },
			{ itemName = cp("poción de maná"), clientId = 268, buy = 65 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("garza") then
				if player:getStorageValue(Cenagal.ST_GARZA) == 1 then
					return decir(npc, player, h, "Ahí la tienes, en su jaula abierta junto al fuego. Tersa y blanca, como siempre. Mientras viva, aquí tienes sopa gratis.")
				end
				return decir(npc, player, h, "Mi garza blanca da nombre a la casa. Hace días que no vuelve. Alguien la ha visto con los anguileros...")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_SABELA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Sabela")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá aquí.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. No la pierdas en el barro.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Mirela", descripcion = "Mirela, la herbolaria de Juncobruma",
		outfit = { lookType = 138, lookHead = 79, lookBody = 101, lookLegs = 101, lookFeet = 115 },
		voz = "Lo que muerde en la ciénaga, la ciénaga lo cura.",
		saludo = "Hola, |PLAYERNAME|. Hierbas, {antidoto} y pociones. Pregunta por la {ceniza} si te atreves. Compro sanguijuelas y flores.",
		adios = "Lleva antídoto. Siempre.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 50 },
			{ itemName = cp("poción de vida"), clientId = 7876, buy = 30 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("poción de maná"), clientId = 268, buy = 65 },
			{ itemName = cp("poción de maná fuerte"), clientId = 237, buy = 100 },
			{ itemName = "sanguijuela", clientId = 17858, sell = 12 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("antidoto") then
				return decir(npc, player, h, "Sapos, ortigas, escolopendras: aquí todo envenena. Un antídoto te ahorra el camino de vuelta.")
			elseif msg:find("ceniza") then
				return decir(npc, player, h, "La eché al fuego: no ardió. Pesa más de lo que debería y no mancha los dedos. Eso no es hollín.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Bastian", descripcion = "Bastián, el curtidor de Juncobruma",
		outfit = { lookType = 131, lookHead = 58, lookBody = 59, lookLegs = 58, lookFeet = 115 },
		voz = "Piel de caimán: dura, fea y no se pudre.",
		saludo = "Hola, |PLAYERNAME|. Curto, coso y {comerciar}. Compro pieles de caimán y cuero.",
		adios = "Que la piel te dure más que a ellos.",
		tienda = {
			{ itemName = cp("piel de caimán"), clientId = 5876, sell = 30 },
			{ itemName = "cuero", clientId = 5878, sell = 6 },
			{ itemName = "red", clientId = 31489, sell = 10 },
			{ itemName = "cuerda", clientId = 3003, buy = 50 },
		},
	}),
	crear({
		nombre = "Ulme", descripcion = "Ulme, el barquero de Juncobruma",
		outfit = { lookType = 128, lookHead = 0, lookBody = 86, lookLegs = 101, lookFeet = 115, lookAddons = 0 },
		voz = "Vigilia, ida rápida. Sin caimanes por el camino.",
		saludo = "¿Barca, |PLAYERNAME|? Te llevo a {vigilia} por " .. PRECIO_BARCA .. " monedas. También sé de los {anguileros}.",
		adios = "Remo y remo.",
		responder = function(npc, player, msg, h)
			if msg:find("vigilia") or msg:find("barca") or msg:find("viaje") then
				local v = CenagalPlano and CenagalPlano.llegada_vigilia
				local error = v and viajar(player, Position(v[1], v[2], v[3])) or (not v and "La barca no sale hoy.") or nil
				if error then return decir(npc, player, h, error) end
				return true
			elseif msg:find("anguilero") then
				return decir(npc, player, h, "Ladrones de canal. Roban redes, anguilas y turba, y lo venden en Vigilia. Nada más misterioso que la avaricia.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Aldonza", descripcion = "la hermana Aldonza, la última monja de la abadía",
		outfit = { lookType = 138, lookHead = 0, lookBody = 0, lookLegs = 114, lookFeet = 114 },
		voz = "A completas se cantaba. Ahora se calla.",
		saludo = "Que la luz te guarde, |PLAYERNAME|. Si vienes por la {abadia}, siéntate. Si vienes por la {madre}, no.",
		adios = "No apagues las velas al salir.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("lampara") or msg:find("cadencia") then
				return decir(npc, player, h, "Mi madre decía que la lámpara de la abadía era de otra luz, una que no se ve. Al este, en el agua, hay una torre con la linterna rota: el Faro Anegado. Dos y dos, decía.")
			elseif msg:find("abadia") then
				return decir(npc, player, h, "La Vigilia del Junco. Cuidábamos una lámpara en la sala capitular y tocábamos a completas. Luego la ciénaga se la tragó. O la dejamos tragar.")
			elseif msg:find("madre") then
				return decir(npc, player, h, "La abadesa. Dejó de querer oír. Hay cosas que no se curan tapándose los oídos.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Fenna", descripcion = "Fenna, cartógrafa de la Última Ruta",
		outfit = { lookType = 137, lookHead = 78, lookBody = 68, lookLegs = 58, lookFeet = 115, lookAddons = 1 },
		voz = "Lo que no está en un mapa no existe. Hasta que lo dibujas.",
		saludo = "Fenna, de los cartógrafos de la {ruta}. ¿Vienes a ayudar con el {mapa} de esta ciénaga, |PLAYERNAME|?",
		adios = "Si ves algo raro, apúntalo. Con fecha.",
		responder = function(npc, player, msg, h)
			if msg:find("ruta") then
				return decir(npc, player, h, "La Última Ruta: dibujamos lo que la corona dejó de dibujar. Costas, faros, caminos que nadie anda. Esta ciénaga no estaba en ningún mapa. La abadía, sí.")
			elseif msg:find("mapa") then
				return decir(npc, player, h, "Los ojos del fango están en línea con la abadía. Eso no lo hace el agua sola. Quiero medirlo.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ivo", descripcion = "Ivo Juncal, jefe de los turberos",
		outfit = { lookType = 129, lookHead = 78, lookBody = 58, lookLegs = 58, lookFeet = 115, lookAddons = 1 },
		voz = "Turba que no arde no vale nada. Y la de abajo no arde.",
		saludo = "Campamento de los turberos, |PLAYERNAME|. Si sabes manejar una pala, hay {trabajo}. Pregunta por los {cortes} o por los {secaderos}.",
		adios = "No bajes solo a los cortes hondos.",
		responder = function(npc, player, msg, h)
			if msg:find("corte") then
				return decir(npc, player, h, "Cortamos en escalones. Los de arriba dan turba negra, buena. En los hondos sale gris, fría. Y hay cuerpos en la turba que se levantan.")
			elseif msg:find("trabajo") then
				return decir(npc, player, h, "Panes de turba para Vigilia y alguien que limpie los cortes de trolls. Pregúntame cuando quieras.")
			elseif msg:find("secadero") then
				return decir(npc, player, h, "Los bastidores de madera, junto a la hoguera. La turba se seca ahí antes de mandarla a Vigilia. Si las garzas nos dejan.")
			elseif msg:find("otero") or msg:find("garza") then
				return decir(npc, player, h, "El Otero de las Garzas, al sur, entre las Turberas y el Bosque Ahogado. La única loma en toda la ciénaga. Las garzas anidan arriba.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("CenagalNpcArranque")
function arranque.onStartup()
	if not CenagalPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Cenagal] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de Cenagal sin publicar
	end
	-- cuerda de la cueva (solo subir): el suelo de cuerda del piso 10 lleva al Bosque Ahogado
	local c = CenagalPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	-- poste del barquero en Vigilia: lo pone el mapa (construir_cenagal.mts, actionid 45311); aquí solo se comprueba
	local pv = CenagalPlano.poste_vigilia
	local tv = pv and Tile(Position(pv[1], pv[2], pv[3]))
	if not (tv and tv:getItemById(2012)) then logger.warn("[Cenagal] falta el poste de la barca en Vigilia") end
	logger.info("[Cenagal] {} NPC, cuerda y poste de la barca listos", creados)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local s = CenagalPlano and CenagalPlano.salida_cuerda
	if player and s then
		local d = Position(s[1], s[2], s[3])
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por la cuerda de los turberos y sales al Bosque Ahogado."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

local poste = Action()
function poste.onUse(player, item)
	local m = CenagalPlano and CenagalPlano.muelle
	if not m then return true end
	local error = viajar(player, Position(m[1], m[2], m[3]))
	if error then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Ulme (a lo lejos): " .. error)) end
	return true
end
poste:aid(AID_POSTE)
poste:register()
