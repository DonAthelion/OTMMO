-- NPC de las Mesetas del Viento Roto (región 8, vault OT-MMO/mapas/region-8/plano.md §4). Rocavento es la ciudad HUMANA de
-- la Guarnición de las Mesetas: los soldados que servían la Batería del Cielo y sus familias, tres generaciones después.
-- Tono: gente dura y orgullosa que carga con una vergüenza que nadie nombra. En Rocavento: Berta (posada El Escudo Torcido,
-- hogar n.º 10, voz de S1), Iria (castellana, voz de la cadena), Ferro (capitán de la Guarnición), Nerea (armera), Bruno
-- (boticario), Lope (Cartógrafos de la Última Ruta), Adelia (cronista) y Casimiro (cambio del cobre: Chispas).
-- Atuendos: los de jugador de Canary, PROVISIONALES hasta tener arte propio.
-- El Portal 2 (decisión 2 del plano): en el malecón de Vigilia (MesetasPlano.portal2), lo abre T12 de la región 7
-- (storage 47270, «Lo que se devuelve»); lleva al Patio de las Luces de Rocavento y el portal del Patio devuelve. Sin barco.
-- Posiciones: mesetas/plano.lua (MesetasPlano, generado por construir_mesetas.mts). Se crean SOLO si su casilla existe:
-- antes de publicar el mapa no hacen nada. También: la cuerda de las Fallas (Lago de Vidrio → Cañón del Viento).
-- El Pozo no se nombra en esta región (se nombró una vez en la 7); el Cónclave sí, de pasada (sus Buscadores).

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Mesetas = Mesetas or {}
Mesetas.ST_PORTAL = 47270    -- Micelio.ST_PAGINA: T12 de la región 7 («Lo que se devuelve») abre el Portal 2
Mesetas.ST_CARTA = 47340     -- 1 = «La carta que no llegó» (S1): Berta lee la carta de su abuelo
Mesetas.ST_ARDAMAR = 47343   -- 1 = «Lo que queda de una luz» (T12): Anselmo apunta el rumbo a Ardamar (región 9)
local AID_PORTAL2, AID_VUELTA, AID_CUERDA = 45400, 45401, 45403
local ITEM_PORTAL = 1949
local CHISPA = 22722
local PLUMA, CUERNO, CRISTAL = 40585, 24389, 7290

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
	return lista[((tonumber(os.date("%j")) or 1) + 7) % #lista + 1]
end
local function pos(nombre)
	local p = MesetasPlano and MesetasPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = MesetasPlano and MesetasPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local function ropa(tipo, cabeza, cuerpo, piernas, pies, extras)
	return { lookType = tipo, lookHead = cabeza, lookBody = cuerpo, lookLegs = piernas, lookFeet = pies, lookAddons = extras or 0 }
end

local RUMORES_BERTA = {
	"Cada seis minutos truena. Los niños de Rocavento cuentan hasta seis antes de aprender a contar hasta diez.",
	"El escudo de la puerta lo torció un rayo cuando mi madre era niña. Nadie lo endereza: dicen que da suerte.",
	"Los de la Guarnición que subieron con el Mariscal no bajaron nunca. Sus nombres siguen en el tablón de la plaza.",
	"Si ves a uno con una lámpara apagada pintada en la capa, no le vendas nada. Buscan algo que se cayó del cielo.",
}

local NPCS = {
	crear({
		nombre = "Berta", descripcion = "Berta, la posadera de El Escudo Torcido",
		outfit = ropa(136, 78, 76, 58, 115),
		voz = "Sopa caliente y una cama lejos del trueno.",
		saludo = "Bienvenido a El Escudo Torcido, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber del {escudo} o hacer de la posada tu {hogar}?",
		adios = "Que el rayo caiga lejos de ti.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("escudo") or msg:find("abuelo") or msg:find("carta") then
				if player:getStorageValue(Mesetas.ST_CARTA) == 1 then
					return decir(npc, player, h, "«No apunto contra la luz.» Eso escribió mi abuelo, y lo bajaron de la Batería por decirlo. No era un cobarde. Gracias por traerme la carta.")
				end
				return decir(npc, player, h, "Mi abuelo era artillero de la Guarnición. Le escribió una carta a mi abuela la noche del disparo y nunca llegó. Dicen que sigue en el puesto de guardia del Yunque.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_BERTA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Berta")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá junto al escudo torcido.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Huele a hierro: es de aquí.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Iria", descripcion = "Iria Montes, castellana de Rocavento",
		outfit = ropa(139, 0, 94, 94, 76, 1),
		voz = "Rocavento no se rinde al trueno.",
		saludo = "Torre de la Castellana, |PLAYERNAME|. Pregunta por la {Guarnición}, por el {faro} o por la {Batería}.",
		adios = "Vuelve entero. Aquí ya perdimos bastantes.",
		responder = function(npc, player, msg, h)
			if msg:find("guarnicion") then
				return decir(npc, player, h, "La Guarnición de las Mesetas servía la Batería del Cielo. La noche del disparo se partió en dos: los que subieron con el Mariscal y los que amurallaron esta ciudad. Yo vengo de los segundos.")
			elseif msg:find("faro") or msg:find("cabo") then
				return decir(npc, player, h, "En el Cabo del Viento Roto había un faro. No se apagó: lo derribaron. Desde aquí se veía la luz. Ahora solo se ve la piedra fundida.")
			elseif msg:find("bateria") or msg:find("mariscal") or msg:find("lorre") then
				return decir(npc, player, h, "La Batería sigue disparando sola cada seis minutos. Alguien la mantiene. Mi abuela decía su nombre en voz baja: Lorre, el Mariscal.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ferro", descripcion = "Ferro, capitán de la Guarnición de Rocavento",
		outfit = ropa(131, 0, 94, 94, 0),
		voz = "Cuenta hasta seis y muévete.",
		saludo = "Cuartel de la Guarnición, |PLAYERNAME|. Si vienes a cazar o a aprender a vivir con la {tormenta}, te escucho.",
		adios = "Y no te quedes quieto cuando truene.",
		responder = function(npc, player, msg, h)
			if msg:find("tormenta") or msg:find("rayo") then
				return decir(npc, player, h, "Cuando truene, mira el suelo: el rayo marca la casilla antes de caer. Muévete una y no te toca. O ánclate a un pararrayos y que se lo lleve el cobre.")
			elseif msg:find("pararrayos") or msg:find("cobre") or msg:find("ancla") then
				return decir(npc, player, h, "Los pararrayos los plantó la Guarnición hace tres generaciones. Hasta cuatro se anclan a cada uno. Cuantos más, más se carga, y al acabar reparte Chispas y te deja Cargado.")
			elseif msg:find("ilse") or msg:find("brasa") then
				return decir(npc, player, h, "Le escribo a la capitana Ilse, de Fuerte Brasa, cuando el portal deja pasar cartas. Ella guarda caminos; yo guardo un cielo que dispara.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Nerea", descripcion = "Nerea, la armera de Rocavento",
		outfit = ropa(142, 0, 114, 114, 76),
		voz = "Una punta de flecha bien hecha no tiembla con el viento.",
		saludo = "Armería, |PLAYERNAME|. ¿Quieres {comerciar}? Compro plumas de grifo y cuernos de rinoceronte.",
		adios = "Que el filo te dure.",
		tienda = {
			{ itemName = "arrow", clientId = 3447, buy = 3 },
			{ itemName = "bolt", clientId = 3446, buy = 4 },
			{ itemName = "harpy feathers", clientId = PLUMA, sell = 70 },
			{ itemName = "rhino horn", clientId = CUERNO, sell = 100 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("pluma") or msg:find("grifo") then
				return decir(npc, player, h, "Las plumas de grifo guían las flechas de la Guarnición desde siempre. Los grifos crían en los Llanos y en el Yunque.")
			elseif msg:find("cuerno") or msg:find("rinoceronte") then
				return decir(npc, player, h, "El cuerno de rinoceronte de piedra no se astilla. Con él se hacen los mangos que aguantan el rayo.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Bruno", descripcion = "Bruno, el boticario de Rocavento",
		outfit = ropa(144, 0, 82, 82, 76),
		voz = "Para las quemaduras de rayo, sal de tormenta y paciencia.",
		saludo = "Botica, |PLAYERNAME|. ¿Quieres {comerciar}? Compro cristales de {trueno}.",
		adios = "Que no tengas que volver por una quemadura.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 70 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
			{ itemName = "shard", clientId = CRISTAL, sell = 110 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("trueno") or msg:find("cristal") or msg:find("falla") then
				return decir(npc, player, h, "Los cristales de trueno crecen en las Fallas, donde la tormenta bajó a la roca. Molidos, cierran las quemaduras. Enteros, zumban.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Lope", descripcion = "Lope, cartógrafo de la Última Ruta",
		outfit = ropa(129, 0, 63, 63, 76),
		voz = "Cada mojón, un camino. Cada camino, una carta.",
		saludo = "Lope, de la Última Ruta, |PLAYERNAME|. Pregunta por el {faro}, el {portulano}, {Ardamar} o el {Umbral}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("cadencia") then
				return decir(npc, player, h, "El Faro del Viento Roto, en el cabo del sudeste. Cinco golpes seguidos: esa era su cadencia. La placa sigue en el muñón de la torre.")
			elseif msg:find("portulano") or msg:find("hoja") then
				return decir(npc, player, h, "Nueve hojas, nueve faros. Esta sería la séptima. Tarka, en Candela Baja, me manda las suyas por el portal.")
			elseif msg:find("ardamar") or msg:find("oeste") or msg:find("camino") or msg:find("derrumbe") then
				if player:getStorageValue(Mesetas.ST_ARDAMAR) == 1 then
					-- región 9: tras T12, los zapadores de Ferro abren el Paso del Derrumbe (npcs/ardamar.lua)
					return decir(npc, player, h, "Los zapadores de Ferro ya han abierto el derrumbe. Sigue el Camino de Ardamar hasta las Escarpas del oeste: al otro lado está la capital. Pregunta en la puerta por la Guardia.")
				end
				return decir(npc, player, h, "Al oeste, el Camino de Ardamar. Lo cerró un derrumbe hace años. Ardamar era la capital, y la Corona tenía su propio faro.")
			elseif msg:find("umbral") or msg:find("sendas") or msg:find("portillo") then
				if player:getStorageValue(47364) == 1 then
					-- región 10: tras T12 de la región 9, los zapadores de Ferro abren el Portillo de Basalto (npcs/umbral.lua)
					return decir(npc, player, h, "Los zapadores de Ferro han abierto el Portillo de Basalto, al final de las Sendas del este. Sal por la puerta este de Rocavento. Al otro lado está la Guardia de la Grieta.")
				end
				-- región 9 (S16 «El Umbral», misiones/datos_ardamar.lua): el rumbo a la región 10
				return decir(npc, player, h, "Al este, más allá de las sendas, hay basalto y una grieta que humea. Una torre encima. Los Buscadores del Cónclave van hacia allí desde hace meses. Lo llaman el Umbral.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Adelia", descripcion = "Adelia, cronista de la Guarnición",
		outfit = ropa(138, 0, 87, 87, 76),
		voz = "Lo que no se escribe, se repite.",
		saludo = "Biblioteca de la Guarnición, |PLAYERNAME|. Pregunta por los {partes}, por la {orden} o por la {Regencia}.",
		adios = "Si encuentras papeles, tráemelos. Aunque duelan.",
		responder = function(npc, player, msg, h)
			if msg:find("parte") then
				return decir(npc, player, h, "Los partes de guardia de la noche del disparo están incompletos. Faltan las tres últimas hojas. Alguien se las llevó a las mesetas.")
			elseif msg:find("orden") then
				return decir(npc, player, h, "La Guarnición no disparaba sin orden. Si disparó contra el faro, alguien la firmó. Esa orden no está aquí.")
			elseif msg:find("regencia") or msg:find("regente") then
				return decir(npc, player, h, "La Regencia gobernaba Ardamar cuando el rey faltaba. De ella no queda nada escrito aquí. Ni una sola hoja. Eso también es un dato.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Casimiro", descripcion = "Casimiro, el cambista del cobre",
		outfit = ropa(128, 0, 79, 79, 76),
		voz = "Una Chispa no es moneda. Pero se cambia.",
		saludo = "Cambio del cobre, |PLAYERNAME|. Di {cambiar} y te doy oro por cada Chispa, o {materiales} por tres.",
		adios = "Que el cobre te cargue y el rayo te esquive.",
		responder = function(npc, player, msg, h)
			if msg:find("material") then
				if player:getItemCount(CHISPA) < 3 then return decir(npc, player, h, "Tres Chispas por un lote de materiales. Te faltan.") end
				player:removeItem(CHISPA, 3)
				player:addItem(PLUMA, 1)
				player:addItem(CUERNO, 1)
				return decir(npc, player, h, "Una pluma de grifo y un cuerno de rinoceronte. Trato limpio.")
			elseif msg:find("cambiar") or msg:find("chispa") then
				local n = player:getItemCount(CHISPA)
				if n < 1 then return decir(npc, player, h, "No llevas Chispas. Las reparten los pararrayos al acabar la tormenta, a quien se ancla.") end
				player:removeItem(CHISPA, n)
				player:addMoney(n * 40)
				return decir(npc, player, h, ("%d Chispas, %d monedas. El cobre vuelve a los postes."):format(n, n * 40))
			end
			return false
		end,
	}),
}

local function crearPortal(p, aid, nombre, descripcion)
	local t = p and Tile(p)
	if not (t and t:getGround()) then return false end
	local it = t:getItemById(ITEM_PORTAL) or Game.createItem(ITEM_PORTAL, 1, p)
	if it then
		it:setActionId(aid)
		it:setAttribute(ITEM_ATTRIBUTE_NAME, nombre)
		it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(descripcion))
	end
	return it ~= nil
end

local arranque = GlobalEvent("MesetasNpcArranque")
function arranque.onStartup()
	if not MesetasPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Mesetas] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de las Mesetas sin publicar: el Portal 2 tampoco se enciende
	end
	local c = MesetasPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	crearPortal(punto("portal2"), AID_PORTAL2, "portal 2", "El Portal 2 del malecón: al continente, al Patio de las Luces de Rocavento. Solo tiene luz para quien devolvió la página de Edric.")
	crearPortal(punto("portal_vuelta"), AID_VUELTA, "portal de vuelta", "Devuelve al malecón de Vigilia.")
	logger.info("[Mesetas] {} NPC, Portal 2, portal de vuelta y cuerda listos", creados)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local d = punto("salida_cuerda")
	if player and d then
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por una veta de cobre como por una escala y sales al Cañón del Viento."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

local portal2 = MoveEvent()
function portal2.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	local d = punto("llegada_patio")
	if player:getStorageValue(Mesetas.ST_PORTAL) ~= 1 then
		player:teleportTo(fromPosition, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El portal no tiene luz todavía. Se enciende para quien devuelve a Vigilia la página de Edric (Bóvedas de Micelio)."))
		return true
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		player:teleportTo(fromPosition, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Con la sangre caliente el portal no te deja pasar. Respira primero."))
		return true
	end
	if d then
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El aire huele a hierro y a lluvia que no cae. Al otro lado, una muralla y un cielo que truena sin nubes: Rocavento."))
	end
	return true
end
portal2:type("stepin")
portal2:aid(AID_PORTAL2)
portal2:register()

local vuelta = MoveEvent()
function vuelta.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local d = punto("llegada_vigilia")
	if player and d then
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El trueno se apaga a tu espalda. Huele a sal y a brea: el malecón de Vigilia."))
	end
	return true
end
vuelta:type("stepin")
vuelta:aid(AID_VUELTA)
vuelta:register()
