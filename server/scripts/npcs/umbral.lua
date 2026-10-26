-- NPC del Umbral de Brasa (región 10, la última de la campaña; vault OT-MMO/mapas/region-10/plano.md §4). La Guardia de la
-- Grieta es un pueblo HUMANO amurallado sobre el labio oeste de la Grieta: los descendientes de los custodios del Faro del
-- Umbral que NO se fueron con el Cónclave. Saben vigilar la luz; no saben encenderla sin que alguien pague. Tono: gente
-- cansada y terca, que comparte el pan y la guardia por turnos. En la Guardia: Brígida (posada La Vigía, hogar n.º 12, voz de
-- S1), Odila (capitana de la Guardia de la Grieta), Albina (hermana de la Sala de la Contención, voz de la cadena), Casilda
-- (desertora del Cónclave), Ezequiel (intendente del almacén: cambia ascuas contenidas), Fermín (armero), Rosalía
-- (boticaria) y Fausto (Cartógrafos de la Última Ruta). Atuendos: los de jugador de Canary, PROVISIONALES hasta tener arte.
-- El Portillo de Basalto (decisión 2 del plano): la compuerta de las Escarpas entre las Mesetas y el Umbral
-- (UmbralPlano.compuerta, actionid 45430 en el suelo) solo deja pasar con T12 de la región 9 (storage 47364). Al cruzar hacia
-- el este queda la llegada a pie (47400).
-- Posiciones: umbral/plano.lua (UmbralPlano, generado por construir_umbral.mts). Se crean SOLO si su casilla existe: antes de
-- publicar el mapa no hacen nada. También: la cuerda de los Túneles (Lago de Brasa → Campos de Escoria).

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Umbral = Umbral or {}
Umbral.ST_PASO = 47364      -- T12 de la región 9 («Lo que la Voz no dijo») abre el Portillo de Basalto
Umbral.ST_LLEGADA = 47400   -- 1 = ya cruzó el Portillo a pie
Umbral.ST_LAMPARA = 47401   -- 1 = «La lámpara de La Vigía» (S1): Brígida enciende la lámpara de su padre
Umbral.ST_FIN = 47410       -- 1 = «El Último Faro» (T12): la campaña está cerrada para este personaje
Umbral.ASCUA = 22724        -- ascua contenida (era «titanium token»; scripts/generar-items.py)
local AID_COMPUERTA, AID_CUERDA = 45430, 45431
local BABA, MAGMA, HONGO, CORAZON = 9637, 16130, 3731, 9636   -- baba de sabueso, grumo de magma, hongo de ceniza, corazón ardiente (Tibia: hellhound slobber, magma clump, fire mushroom, fiery heart)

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
local function pos(nombre)
	local p = UmbralPlano and UmbralPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = UmbralPlano and UmbralPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
Umbral.punto = punto
local function ropa(tipo, cabeza, cuerpo, piernas, pies, extras)
	return { lookType = tipo, lookHead = cabeza, lookBody = cuerpo, lookLegs = piernas, lookFeet = pies, lookAddons = extras or 0 }
end
local function fin(player)
	return player:getStorageValue(Umbral.ST_FIN) == 1
end

local RUMORES_BRIGIDA = {
	"Aquí la brasa se te mete en los huesos si andas solo. Por eso vamos de dos en dos hasta a por agua.",
	"Mi padre se fue con el Cónclave cuando yo tenía diez años. Dijo que volvería con luz. Volvió la ceniza.",
	"La Grieta no se apaga nunca. De noche se le ve el pulso: tres y dos, dicen los viejos. Yo no sé contar tan despacio.",
	"Los Buscadores pasan por los Llanos con las manos vacías y vuelven con trozos de cristal. Nadie les pregunta. Mal hecho.",
}

local NPCS = {
	crear({
		nombre = "Brigida", descripcion = "Brígida, la posadera de La Vigía",
		outfit = ropa(136, 0, 114, 94, 76),
		voz = "Guiso caliente y una cama lejos de la Grieta.",
		saludo = "Bienvenido a La Vigía, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber de mi {padre} o hacer de la posada tu {hogar}?",
		adios = "Que no te pese la brasa.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("padre") or msg:find("lampara") or msg:find("damian") then
				if player:getStorageValue(Umbral.ST_LAMPARA) == 1 then
					return decir(npc, player, h, "La lámpara de mi padre está otra vez en la ventana. Damián se fue a buscar una luz que no pidiera a nadie. No la encontró. Tú sí.")
				end
				return decir(npc, player, h, "Damián, mi padre, se fue con los Buscadores del Cónclave. Dicen que dejó un cuaderno en el Bosque Calcinado. Quiero saber qué pensaba al irse.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_BRIGIDA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Brigida")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá a la cama más caliente del Umbral.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Está tibia: es de aquí.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Odila", descripcion = "Odila, capitana de la Guardia de la Grieta",
		outfit = ropa(139, 0, 94, 114, 76),
		voz = "Turnos de cuatro. Nadie hace dos seguidos.",
		saludo = "Cuartel de la Guardia de la Grieta, |PLAYERNAME|. Pregunta por la {Guardia}, la {brasa} o el {Cónclave}.",
		adios = "Y no cargues la brasa tú solo.",
		responder = function(npc, player, msg, h)
			if msg:find("guardia") or msg:find("turno") then
				if fin(player) then
					return decir(npc, player, h, "La Guardia ya no vigila una torre apagada. Vigila una luz que arde. Y los turnos los hacemos todos: los de aquí, los de Ardamar, los de Vigilia. Tú estás en la lista.")
				end
				return decir(npc, player, h, "Somos lo que queda de los custodios del Umbral. Los que no se fueron con el Cónclave. Vigilamos la torre apagada, por turnos, desde hace tres generaciones.")
			elseif msg:find("brasa") or msg:find("linterna") then
				return decir(npc, player, h, "Al raso, la Grieta te carga de brasa. Si llegas a diez, te desbordas y quemas a los que tienes cerca. Descárgala en una linterna de contención. Si ibas acompañado, te pesó menos.")
			elseif msg:find("conclave") then
				return decir(npc, player, h, "Ex custodios que creen que la luz la tiene que pagar uno. Siempre uno. Su jefe se hace llamar el Portaascuas. Está bajo el faro, en la Cámara del Noveno Sello.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Albina", descripcion = "Albina, hermana de la Sala de la Contención",
		outfit = ropa(138, 0, 0, 114, 114),
		voz = "La brasa no se apaga: se reparte.",
		saludo = "Sala de la Contención, |PLAYERNAME|. Pregunta por la {contención}, por el {sello} o por el {faro}.",
		adios = "Ve con alguien. Siempre con alguien.",
		responder = function(npc, player, msg, h)
			if msg:find("contencion") then
				return decir(npc, player, h, "Aquí enseñamos lo único que sabemos: que la carga, entre varios, pesa menos. Pero eso no basta para encender un faro. O eso creíamos.")
			elseif msg:find("sello") or msg:find("noveno") then
				if fin(player) then
					return decir(npc, player, h, "El Noveno Sello era el del Umbral, no el de Vigilia. El contrapeso. Ahora lo sostenemos muchos y Vigilia ya no carga sola. Edric no tuvo esa suerte.")
				end
				return decir(npc, player, h, "El Noveno Sello está bajo el faro, en la Cámara. Era el del Umbral. Los viejos decían que fue el primero en encenderse y el último en apagarse.")
			elseif msg:find("faro") or msg:find("umbral") then
				return decir(npc, player, h, "Tres y dos. Esa era su cadencia. La torre sigue en pie en el borde de la Meseta, sobre la Grieta. Le falta quien la encienda sin que nadie pague solo.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Casilda", descripcion = "Casilda, desertora del Cónclave del Faro Muerto",
		outfit = ropa(137, 0, 114, 114, 114),
		voz = "Llevé la lámpara apagada en la capa veinte años. Pesa más quitada.",
		saludo = "...Casilda. Fui Buscadora del Cónclave, |PLAYERNAME|. Pregunta por el {Portaascuas}, las {listas} o las {piezas}.",
		adios = "Si los ves, no les digas tu nombre.",
		responder = function(npc, player, msg, h)
			if msg:find("portaascuas") or msg:find("severo") then
				return decir(npc, player, h, "Severo. El último farero del Umbral. Estaba aquí la Noche de las Cenizas y vio lo que hizo Edric en Vigilia. Aprendió la lección equivocada: que la luz la paga uno. Lleva en un brasero las ascuas de los ocho faros apagados.")
			elseif msg:find("lista") or msg:find("nombre") then
				return decir(npc, player, h, "Los Penitentes de Ardamar apuntaban nombres para el diezmo. Las listas llegan aquí. Severo elige de ellas a quien va a atar a la luz. La última lista tenía un nombre subrayado tres veces.")
			elseif msg:find("pieza") or msg:find("lente") then
				return decir(npc, player, h, "Los Buscadores recogen los trozos de las lentes de los faros apagados. Severo quiere hacer una sola lente con los nueve. Y una sola persona que la sostenga.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ezequiel", descripcion = "Ezequiel, intendente del almacén de la Guardia",
		outfit = ropa(128, 0, 94, 94, 76),
		voz = "Una ascua contenida no es moneda. Pero se cambia.",
		saludo = "Almacén de la Guardia, |PLAYERNAME|. Di {cambiar} y te doy oro por cada ascua contenida, o {materiales} por tres.",
		adios = "Que la brasa te pese poco.",
		responder = function(npc, player, msg, h)
			if msg:find("material") then
				if player:getItemCount(Umbral.ASCUA) < 3 then return decir(npc, player, h, "Tres ascuas por un lote de materiales. Te faltan.") end
				player:removeItem(Umbral.ASCUA, 3)
				player:addItem(BABA, 1)
				player:addItem(MAGMA, 1)
				return decir(npc, player, h, "Una baba de sabueso y un grumo de magma. Apunto la entrega en el libro de turnos.")
			elseif msg:find("cambiar") or msg:find("ascua") then
				local n = player:getItemCount(Umbral.ASCUA)
				if n < 1 then return decir(npc, player, h, "No llevas ascuas contenidas. Se ganan descargando la brasa en una linterna de contención.") end
				player:removeItem(Umbral.ASCUA, n)
				player:addMoney(n * 60)
				return decir(npc, player, h, ("%d ascuas, %d monedas. Las ascuas van a la Llama de la Guardia."):format(n, n * 60))
			end
			return false
		end,
	}),
	crear({
		nombre = "Fermin", descripcion = "Fermín, el armero de la Guardia",
		outfit = ropa(131, 0, 94, 114, 76),
		voz = "El hierro aguanta el fuego. La gente, menos.",
		saludo = "Armería, |PLAYERNAME|. ¿Quieres {comerciar}? Compro baba de {sabueso} y grumos de {magma}.",
		adios = "Que el filo te dure.",
		tienda = {
			{ itemName = "arrow", clientId = 3447, buy = 3 },
			{ itemName = "bolt", clientId = 3446, buy = 4 },
			{ itemName = "baba de sabueso", clientId = BABA, sell = 90 },
			{ itemName = "grumo de magma", clientId = MAGMA, sell = 100 },
			{ itemName = cp("corazón ardiente"), clientId = CORAZON, sell = 220 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("sabueso") or msg:find("baba") then
				return decir(npc, player, h, "Con la baba de los sabuesos de ceniza se templa el acero que no se raja con el calor. Los sabuesos son lo que quedó de los perros de la Guardia.")
			elseif msg:find("magma") or msg:find("grumo") or msg:find("escoria") then
				return decir(npc, player, h, "Los gólems de escoria son lo que el Cónclave dejó en los Campos cuando fundía. El grumo de magma de dentro sirve de crisol.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Rosalia", descripcion = "Rosalía, la boticaria de la Guardia",
		outfit = ropa(140, 0, 94, 94, 76),
		voz = "Para la quemadura, ungüento. Para la ceniza, nada.",
		saludo = "Botica, |PLAYERNAME|. ¿Quieres {comerciar}? Compro {hongos} de ceniza del Bosque Calcinado.",
		adios = "Que no vuelvas chamuscado.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 70 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
			{ itemName = "hongo de ceniza", clientId = HONGO, sell = 120 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("hongo") then
				return decir(npc, player, h, "Los hongos de ceniza crecen donde ardió el bosque. Molidos, cierran las quemaduras. Lo único que el fuego dejó crecer.")
			elseif msg:find("ceniza") then
				return decir(npc, player, h, "La ceniza gris no es hollín. El hollín mancha; la ceniza gris olvida. Si te toca la cara y de pronto no recuerdas un nombre, lávate y vuelve.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Fausto", descripcion = "Fausto, cartógrafo de la Última Ruta",
		outfit = ropa(129, 0, 63, 63, 76),
		voz = "Nueve hojas. Ocho ya tienen dueño.",
		saludo = "Fausto, de la Última Ruta, |PLAYERNAME|. Pregunta por el {faro}, el {portulano} o las {sendas}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("cadencia") then
				return decir(npc, player, h, "El Faro del Umbral, en el borde de la Meseta, sobre la Grieta. Tres y dos: esa es su cadencia. La placa sigue dentro de la torre.")
			elseif msg:find("portulano") or msg:find("hoja") then
				return decir(npc, player, h, "Nueve hojas, nueve faros. Esta es la novena. Vera me manda las suyas desde Ardamar; Lope, desde Rocavento.")
			elseif msg:find("senda") or msg:find("portillo") then
				return decir(npc, player, h, "El Portillo de Basalto lo abrieron los zapadores de Ferro, en Rocavento. Las Sendas del este llevan hasta aquí. A la vuelta, la Piedra de Hogar o el mismo camino.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("UmbralNpcArranque")
function arranque.onStartup()
	if not UmbralPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Umbral] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa del Umbral sin publicar: la compuerta tampoco existe
	end
	local c = UmbralPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	local n = 0
	for _, q in ipairs(UmbralPlano.compuerta) do
		local tc = Tile(Position(q[1], q[2], q[3]))
		if tc and tc:getGround() then tc:getGround():setActionId(AID_COMPUERTA); n = n + 1 end
	end
	logger.info("[Umbral] {} NPC, {} casillas de la compuerta del Portillo de Basalto y cuerda listos", creados, n)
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
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por una cuerda tiznada junto al Lago de Brasa y sales entre la escoria, al pie de la Meseta."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

-- la compuerta del Portillo de Basalto: deja pasar con T12 de la región 9; al cruzar hacia el este, la llegada a pie
local compuerta = MoveEvent()
function compuerta.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	if player:getStorageValue(Umbral.ST_PASO) ~= 1 then
		player:teleportTo(fromPosition, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Los cascotes del Portillo no dejan pasar: los zapadores de Ferro esperan la palabra de Anselmo (Ruinas de Ardamar, «Lo que la Voz no dijo»)."))
		return true
	end
	if player:getStorageValue(Umbral.ST_LLEGADA) ~= 1 and fromPosition.x < position.x then
		player:setStorageValue(Umbral.ST_LLEGADA, 1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Al otro lado del Portillo, basalto negro, ceniza que no se asienta y, al fondo, el resplandor de la Grieta: el Umbral de Brasa."))
	end
	return true
end
compuerta:type("stepin")
compuerta:aid(AID_COMPUERTA)
compuerta:register()
