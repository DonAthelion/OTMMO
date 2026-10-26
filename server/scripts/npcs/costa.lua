-- NPC de la Costa de las Campanas (región 4, vault OT-MMO/mapas/costa-campanas/plano.md §3), todos en Salmuera:
-- Celia (posada La Campana Rota, hogar n.º 6), Baltasar (maestro salinero), Nuño (barquero de la Liga del Puerto),
-- Jacinta (campanera, en el mirador del campanario, piso 6), Amaro Quintana (Casa de las Cartas, Cartógrafos de la
-- Última Ruta), Tadeo (calafate) y Remedios (curandera). Posiciones: costa/plano.lua (CostaPlano.npc, generado por
-- construir_costa.mts). Se crean SOLO si su casilla existe: antes de publicar el mapa no hacen nada.
-- También: el barco de Nuño (y su poste en Vigilia), la cuerda de la Gruta y el tramo roto del Puente de los Raqueros.
-- Mismo patrón que npcs/cenagal.lua (se habla con «hola»). Textos sin palabras prohibidas (Biblia §5: ni Pozo, ni
-- memoria, ni Cónclave, ni Edric). ponytail: precios provisionales.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Costa = Costa or {}
Costa.ST_BARCO = 47240    -- 1 = el barco de Nuño está abierto (al entregar «Sal para Vigilia», datos_costa.lua)
Costa.ST_PUENTE = 47241   -- 1 = reparó el tramo roto del Puente de los Raqueros («El Puente de los Raqueros», S15)
Costa.ST_BADAJO = 47242   -- 1 = el badajo de La Gaviota Parda cuelga en la posada («La última guardia de La Gaviota Parda»)
local PRECIO_BARCO = 30
local AID_CUERDA, AID_POSTE, AID_PUENTE = 45320, 45321, 45322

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
	return lista[((tonumber(os.date("%j")) or 1) + 5) % #lista + 1]
end

-- Barco de la Liga del Puerto (Nuño): Salmuera ↔ Vigilia, abierto desde «Sal para Vigilia» (P2). Es el viaje rápido:
-- la primera llegada es a pie por la Senda del Salinero.
local function viajar(player, destino)
	if player:getStorageValue(Costa.ST_BARCO) ~= 1 then
		return "La Liga no te conoce todavía. Cuando Baltasar diga que la sal sale gracias a ti, te llevo."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre caliente no subes a mi barco. Respira primero."
	end
	if not player:removeMoneyBank(PRECIO_BARCO) then
		return ("Son %d monedas. La Liga no fía."):format(PRECIO_BARCO)
	end
	player:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_WATERSPLASH)
	return nil
end
Costa.viajar = viajar

local function pos(nombre)
	local p = CostaPlano and CostaPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end

local RUMORES_CELIA = {
	"En la niebla, las Rocas de la Campana se tragan a la gente. Toca las boyas: donde suena la campana, se abre la niebla.",
	"Los raqueros encienden faroles en los Altos. Desde el mar parecen el faro de Vigilia. Así encallan los barcos.",
	"Hay quien jura que bajo el agua, frente al cabo, una campana sigue sonando. Tres golpes y uno.",
	"La madera de pecio sale barata en Salmuera. Nadie pregunta de qué barco es. Esa es nuestra vergüenza.",
}

local NPCS = {
	crear({
		nombre = "Celia", descripcion = "Celia, la posadera de La Campana Rota",
		outfit = { lookType = 136, lookHead = 78, lookBody = 87, lookLegs = 87, lookFeet = 115 },
		voz = "Caldo de pescado y cama seca. Y la campana de la puerta, que no suena.",
		saludo = "Bienvenido a La Campana Rota, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber de la {campana} o hacer de la posada tu {hogar}?",
		adios = "Que la niebla te deje volver.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "pescado", clientId = 3578, buy = 6 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("poción de maná fuerte"), clientId = 237, buy = 100 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("campana") or msg:find("gaviota") or msg:find("marido") then
				if player:getStorageValue(Costa.ST_BADAJO) == 1 then
					return decir(npc, player, h, "El badajo de La Gaviota Parda cuelga ya bajo la campana de la puerta. No suena, pero está entera. Gracias por traérmelo.")
				end
				return decir(npc, player, h, "La campana de la puerta es la de La Gaviota Parda, el barco de mi marido. El mar me devolvió la campana, pero no el badajo. Ni a él.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_CELIA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Celia")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá aquí.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Que no se te caiga al mar.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Baltasar", descripcion = "Baltasar, el maestro salinero de Salmuera",
		outfit = { lookType = 129, lookHead = 0, lookBody = 79, lookLegs = 58, lookFeet = 115, lookAddons = 1 },
		voz = "Somos salineros, no raqueros. Que se sepa en Vigilia.",
		saludo = "Las eras no esperan, |PLAYERNAME|. Si vienes por la {sal}, bien. Si vienes por los {raqueros}, mejor.",
		adios = "Y no pises las eras con las botas sucias.",
		responder = function(npc, player, msg, h)
			if msg:find("sal") then
				return decir(npc, player, h, "La sal de la cala va a Vigilia, a la salazón de la Liga. Sin sal, el pescado de Brann se pudre en el muelle. Así de simple.")
			elseif msg:find("raquero") then
				return decir(npc, player, h, "Encienden luces falsas en los Altos para que los barcos encallen. Los barcos de la sal también. Y en Vigilia nos culpan a nosotros.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Nuno", descripcion = "Nuño, barquero de la Liga del Puerto",
		outfit = { lookType = 128, lookHead = 0, lookBody = 86, lookLegs = 87, lookFeet = 115, lookAddons = 0 },
		voz = "Vigilia por mar. La Liga paga el remo.",
		saludo = "¿Barco, |PLAYERNAME|? Te llevo a {vigilia} por " .. PRECIO_BARCO .. " monedas, si la Liga te conoce. Y a {Ardamar}, al norte, si ya has estado allí a pie. Pregunta por la {liga} si quieres.",
		adios = "Mira la luz al volver. La de verdad.",
		responder = function(npc, player, msg, h)
			if msg:find("ardamar") or msg:find("continente") or msg:find("norte") then
				-- región 9 (decisión 3 del plano): la salida «costa occidental y continente» es esta ruta, solo tras llegar a pie
				local d = Ardamar and Ardamar.punto and Ardamar.punto("llegada_puerto")
				local error = d and Ardamar.viajar(player, d) or (not d and "Al norte no sale ningún barco todavía.") or nil
				if error then return decir(npc, player, h, error) end
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio("La barca de la Liga cruza el estrecho hacia el norte. Hojas rojas en el agua y una ciudad de mármol: el muelle de Puerta Vieja."))
				return true
			elseif msg:find("vigilia") or msg:find("barco") or msg:find("viaje") then
				local v = CostaPlano and CostaPlano.llegada_vigilia
				local error = v and viajar(player, Position(v[1], v[2], v[3])) or (not v and "El barco no sale hoy.") or nil
				if error then return decir(npc, player, h, error) end
				return true
			elseif msg:find("liga") then
				return decir(npc, player, h, "La Liga del Puerto compra la sal y vende la ruta. Lo que no paga son sus deudas. Pero eso no lo has oído de mí.")
			elseif msg:find("neral") then
				return decir(npc, player, h, "...Era capitán de la Liga. Encalló en las Rocas hace doce años. Lo demás, pregúntaselo a otro.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Jacinta", descripcion = "Jacinta, la campanera de Salmuera",
		outfit = { lookType = 138, lookHead = 0, lookBody = 114, lookLegs = 87, lookFeet = 115 },
		voz = "Tres golpes y uno. Así suena la niebla.",
		saludo = "Desde aquí arriba se ve todo el cabo, |PLAYERNAME|. Pregunta por la {campana}, la {cadencia} o la {niebla}.",
		adios = "Si oyes una campana bajo el agua, no te asomes.",
		responder = function(npc, player, msg, h)
			if msg:find("campana") then
				return decir(npc, player, h, "La campana del Bastión tocaba en la niebla para que los barcos supieran dónde estaban. Cayó al mar con la torre. Las noches malas se oye todavía.")
			elseif msg:find("cadencia") then
				return decir(npc, player, h, "Un faro de verdad no solo brilla: late. Tres y uno, el de Vigilia. La campana del Bastión tocaba ese mismo ritmo. Una luz falsa solo brilla.")
			elseif msg:find("niebla") then
				return decir(npc, player, h, "En las Rocas la niebla se queda. Lo que vive en ella se deshace donde suena una campana. Por eso las boyas.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Amaro", descripcion = "Amaro Quintana, maestro cartógrafo de la Última Ruta",
		outfit = { lookType = 130, lookHead = 78, lookBody = 68, lookLegs = 58, lookFeet = 115, lookAddons = 1 },
		voz = "Una costa sin carta es una costa que mata.",
		saludo = "Casa de las Cartas, |PLAYERNAME|. Si traes noticias de la costa, siéntate. Pregunta por las {cartas}, la {ruta} o el {hollin}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("lampara") or msg:find("cadencia") then
				return decir(npc, player, h, "Aquí hubo una luz antes que la campana. Al final de la Escollera queda el marco de la lente: el Faro del Cabo Roto. Apunta su placa: uno, uno y tres.")
			elseif msg:find("carta") then
				return decir(npc, player, h, "Las cartas viejas de esta costa se las llevó el mar con el Bastión. Las pocas que quedan valen más que la sal de un año.")
			elseif msg:find("ruta") then
				return decir(npc, player, h, "La Última Ruta dibuja lo que la corona dejó de dibujar. Fenna, en Juncobruma, es de las nuestras. Aquí tenemos casa.")
			elseif msg:find("gael") or msg:find("lente") or msg:find("paramo") then
				return decir(npc, player, h, "Al sur, por el Camino del Faro Caído, la tierra se vuelve ceniza y luego vidrio. Mandé allí a Gael, mi aprendiz: lo encontrarás en Hollín Alto, la ciudad de los enanos fundidores.")
			elseif msg:find("hollin") then
				return decir(npc, player, h, "Contrabandistas. Compran todo lo que lleva nueve rayos y no preguntan qué es. Tienen un almacén en la Cala Negra, en la Playa.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Tadeo", descripcion = "Tadeo, carpintero de ribera de Salmuera",
		outfit = { lookType = 131, lookHead = 58, lookBody = 59, lookLegs = 58, lookFeet = 115 },
		voz = "Madera de pecio: seca, salada y sin dueño.",
		saludo = "Varadero de Tadeo, |PLAYERNAME|. Calafateo, reparo y {comerciar}. Pregunta por el {puente} si vienes del norte.",
		adios = "Que no se te abra la quilla.",
		tienda = {
			{ itemName = "cuerda", clientId = 3003, buy = 50 },
			{ itemName = "turtle shell", clientId = 5899, sell = 60 },
			{ itemName = "sea serpent scale", clientId = 9666, sell = 90 },
			{ itemName = "marsh stalker feather", clientId = 17462, sell = 20 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("puente") then
				if player:getStorageValue(Costa.ST_PUENTE) == 1 then
					return decir(npc, player, h, "El tramo que reparaste aguanta. Por ahí se llega al Brezal por la costa: largo, pero sin pisar las Marismas.")
				end
				return decir(npc, player, h, "El Puente de los Raqueros va por la costa hasta el Brezal, sobre el mar. Tiene un tramo roto cerca de la Playa. Con cabos y tablones se arregla.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Remedios", descripcion = "Remedios, la curandera de Salmuera",
		outfit = { lookType = 139, lookHead = 79, lookBody = 101, lookLegs = 101, lookFeet = 115 },
		voz = "Sal para las heridas y antídoto para los guivernos.",
		saludo = "Hola, |PLAYERNAME|. Pociones, {antidoto} y salazones. Compro algas de roca. Pregunta por el {sudario} si vas a las Rocas.",
		adios = "Lava las heridas con agua de mar. Escuece, pero cura.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 50 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("poción de vida grande"), clientId = 239, buy = 190 },
			{ itemName = cp("poción de maná fuerte"), clientId = 237, buy = 100 },
			{ itemName = cp("poción de maná grande"), clientId = 238, buy = 120 },
			{ itemName = "wyvern talisman", clientId = 9644, sell = 50 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("antidoto") then
				return decir(npc, player, h, "El aliento de los guivernos de la Cornisa pudre la sangre. Lleva antídoto o vuelve corriendo.")
			elseif msg:find("sudario") then
				return decir(npc, player, h, "Los amortajados son marineros cosidos en su hamaca. Si te pegas a uno, te envuelve y te frena. Pégales de lejos.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("CostaNpcArranque")
function arranque.onStartup()
	if not CostaPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Costa] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de la Costa sin publicar
	end
	local c = CostaPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	local rotos = 0
	for _, x in ipairs(CostaPlano.puente.x) do
		local tr = Tile(Position(x, CostaPlano.puente.roto, 7))
		if tr and tr:getGround() then tr:getGround():setActionId(AID_PUENTE); rotos = rotos + 1 end
	end
	local pv = CostaPlano.poste_vigilia
	local tv = pv and Tile(Position(pv[1], pv[2], pv[3]))
	if not (tv and tv:getItemById(2012)) then logger.warn("[Costa] falta el poste del barco de Nuño en Vigilia") end
	logger.info("[Costa] {} NPC, cuerda, {} casillas del tramo roto y poste del barco listos", creados, rotos)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local s = CostaPlano and CostaPlano.salida_cuerda
	if player and s then
		local d = Position(s[1], s[2], s[3])
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por la cuerda de los náufragos y sales a las Rocas de la Campana."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

-- Tramo roto del Puente de los Raqueros: solo pasa quien lo reparó (S15), en los dos sentidos (como el Paso del Norte)
function Costa.puenteAbierto(player)
	return player:getStorageValue(Costa.ST_PUENTE) == 1 or player:getGroup():getAccess()
end
local puente = MoveEvent()
function puente.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player or Costa.puenteAbierto(player) then
		return true
	end
	player:teleportTo(fromPosition, true)
	position:sendMagicEffect(CONST_ME_POFF)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Faltan tablones en este tramo del Puente de los Raqueros. Tadeo, el calafate de Salmuera, sabe cómo arreglarlo."))
	return true
end
puente:type("stepin")
puente:aid(AID_PUENTE)
puente:register()

local poste = Action()
function poste.onUse(player, item)
	local m = CostaPlano and CostaPlano.muelle
	if not m then return true end
	local error = viajar(player, Position(m[1], m[2], m[3]))
	if error then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Nuño (a lo lejos): " .. error)) end
	return true
end
poste:aid(AID_POSTE)
poste:register()
