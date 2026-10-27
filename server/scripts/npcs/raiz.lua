-- NPC de la Isla de la Raíz Antigua (región 6, vault OT-MMO/mapas/region-6/plano.md §3). Raízpuerto es una ciudad ELFA
-- (decisión del usuario: cada ciudad nueva lleva la temática de una raza jugable): pasarelas, casas en los troncos y el
-- pacto de la Raíz. En Raízpuerto: Aralia (posada El Tronco Verde, hogar n.º 8), Madre Hiedra (custodia del Hilo, voz de
-- la cadena), Enebro (jefe de los Guardabosques), Sauco (herbolario), Brezo (arquería y cestería), Tilo (Cartógrafos de
-- la Última Ruta) y Zarza (emisaria). Fuera: Nogal, el hermano Olvidado de Aralia, en las Calvas (S1). La capitana
-- Hesper sigue en Hollín Alto (npcs/cicatriz.lua): La Perseverante zarpa del muelle de Hollín Alto con la lente de
-- cadencia (H12 de la región 5) y vuelve desde el Embarcadero de la Raíz (decisión 15.6: 60 de ida, 40 de vuelta).
-- Posiciones: raiz/plano.lua (RaizPlano.npc, generado por construir_raiz.mts). Se crean SOLO si su casilla existe: antes
-- de publicar el mapa no hacen nada. También: la cuerda de la Senda (piso 11 → Calvas) y el Portal de la Raíz (cerrado).
-- Reacción por raza (§8.4, sin experiencia extra): Madre Hiedra y Zarza reconocen a los elfos; Enebro y Brezo tienen una
-- línea para orcos y enanos. Textos sin palabras prohibidas (decisión 15.8: ni Pozo, ni Cónclave, ni Edric).
-- Aspecto: lookTypes de elfo de Canary (62 elf, 63 elf arcanist, 64 elf scout, 159 el elfo de la raza jugable).

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Raiz = Raiz or {}
Raiz.ST_SEMILLA = 47260      -- 1 = «El hilo que se puede soltar» (H12): la semilla de juramento va camino de Vigilia
Raiz.ST_NOGAL = 47261        -- 1 = «El tronco verde» (S1): Nogal recuerda su nombre y vuelve a la posada
local ST_LENTE = 47252       -- Cicatriz.ST_LENTE: la lente de cadencia en el farol de La Perseverante (H12 de la región 5)
local IDA, VUELTA = 60, 40   -- decisión 15.6: 60 oro a la isla, 40 de vuelta
local AID_POSTE_HOLLIN, AID_POSTE_EMB, AID_PORTAL_RAIZ, AID_CUERDA = 45360, 45361, 45363, 45364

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
local function raza(player)
	return Razas and Razas.de and Razas.de(player) or "humano"
end

-- La Perseverante (Hesper): muelle de Hollín Alto ↔ Embarcadero de la Raíz, solo con la lente de cadencia en el farol
local function viajar(player, destino, precio)
	if player:getStorageValue(ST_LENTE) ~= 1 then
		return "Sin cadencia no hay rumbo. La Perseverante no zarpa hasta que la lente de cadencia luzca en su farol."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre caliente no sube nadie a bordo. Respira primero."
	end
	if not player:removeMoneyBank(precio) then
		return ("Son %d monedas. La Liga no fía."):format(precio)
	end
	player:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_WATERSPLASH)
	return nil
end
Raiz.viajar = viajar

local function pos(nombre)
	local p = RaizPlano and RaizPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = RaizPlano and RaizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end

local RUMORES_ARALIA = {
	"El tronco de la posada está vivo. Cada año echa un brote nuevo en la base. Este año aún no.",
	"Los guardabosques dicen que en las Calvas la ceniza avanza. Que donde cae un juramento roto, la hierba se vuelve gris.",
	"Si juras en una piedra con un amigo al lado, el golpe que te dan se reparte. Es la costumbre más vieja de la isla.",
	"Mi hermano Nogal era guardabosques. Ahora es uno de los Olvidados. Sigue llevando mi cuerda en la muñeca, aunque no sepa de quién es.",
}

local NPCS = {
	crear({
		nombre = "Aralia", descripcion = "Aralia, la posadera elfa de El Tronco Verde",
		outfit = { lookType = 62 },
		voz = "Sopa de raíces y pan de bellota. Y una cama que huele a resina.",
		saludo = "Bienvenido a El Tronco Verde, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber del {tronco} o hacer de la posada tu {hogar}?",
		adios = "Que la Raíz te guarde el camino.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("poción de maná fuerte"), clientId = 237, buy = 100 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("tronco") or msg:find("brote") or msg:find("nogal") or msg:find("hermano") then
				if player:getStorageValue(Raiz.ST_NOGAL) == 1 then
					return decir(npc, player, h, "Nogal duerme en el cuarto de arriba. Se acordó de su nombre al ver la cuerda. Y el brote del tronco ha florecido: mira junto a la puerta.")
				end
				return decir(npc, player, h, "El tronco está vivo: lo juró mi abuela. Mi hermano Nogal era guardabosques y le cortaron el juramento. Ahora vaga por las Calvas sin nombre.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_ARALIA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Aralia")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá junto al tronco.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Huele a resina: es de aquí.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Madre Hiedra", descripcion = "Madre Hiedra, custodia del Hilo de la Raíz",
		outfit = { lookType = 63 },
		voz = "Se jura de buena gana. Se guarda entre todos.",
		saludo = "Habla bajo, |PLAYERNAME|: aquí se guardan los juramentos de la isla. Pregunta por el {pacto}, la {ceniza} o las {piedras}.",
		adios = "Todo juramento tiene su puerta de salida.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("lampara") or msg:find("luz") then
				return decir(npc, player, h, "El árbol era el faro. El pacto lo sostiene sin luz. Tilo te dirá dónde está la placa.")
			elseif msg:find("pacto") or msg:find("juramento") or msg:find("raiz") then
				if raza(player) == "elfo" then
					return decir(npc, player, h, "Tú ya lo sabes: la Raíz te espera. Cada elfo, al hacerse adulto, jura un recuerdo y la Raíz lo guarda. No se pierde: se presta. Y se puede pedir de vuelta.")
				end
				return decir(npc, player, h, "Cada elfo, al hacerse adulto, jura un recuerdo a la Raíz, que lo guarda. Nadie lo carga solo, y todo juramento se puede soltar. Eso nos sostiene.")
			elseif msg:find("ceniza") then
				return decir(npc, player, h, "La ceniza gris es un juramento roto. O tomado sin pedirlo. En las Calvas, la ceniza sí era de alguien.")
			elseif msg:find("piedra") then
				return decir(npc, player, h, "Las Piedras de Juramento están por toda la isla. Jura en una con alguien al lado y el golpe que recibas se repartirá. Si uno cae, el hilo se rompe y deja ceniza.")
			elseif msg:find("don") and raza(player) == "elfo" then
				return decir(npc, player, h, "El Don de la Raíz que llevas en las manos es la savia de tu juramento. Úsalo con quien lo necesite: así se devuelve.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Enebro", descripcion = "Enebro, jefe de los Guardabosques de la Raíz",
		outfit = { lookType = 64 },
		voz = "Los Olvidados eran de los nuestros. Lo siguen siendo.",
		saludo = "Guardia de la Raíz, |PLAYERNAME|. Si vienes a ayudar con los {Olvidados} o las {piedras}, te escucho.",
		adios = "Vuelve entero. Y con tu nombre.",
		responder = function(npc, player, msg, h)
			if msg:find("olvidado") then
				return decir(npc, player, h, "Son guardabosques a los que se les cortó el juramento. No recuerdan su nombre. No son monstruos: son vecinos. Si estás Ligado a una piedra, a veces te reconocen.")
			elseif msg:find("piedra") then
				return decir(npc, player, h, "Jura en una piedra y quédate cerca de los tuyos: el Lazo reparte el golpe. Solo, la piedra no te quita nada. Juntos, aguantáis más.")
			elseif msg:find("cadena") and (raza(player) == "orco" or raza(player) == "enano") then
				return decir(npc, player, h, "Tú sabes de cadenas. Hesper nos contó lo de los cautivos de Hondahierro. Aquí también se encadena: con una línea de más en un juramento.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Sauco", descripcion = "Saúco, el herbolario de Raízpuerto",
		outfit = { lookType = 159, lookHead = 82, lookBody = 87, lookLegs = 86, lookFeet = 115 },
		voz = "Aquí lo dado no se pierde: se guarda.",
		saludo = "Herbolario de Raízpuerto, |PLAYERNAME|. ¿Quieres {comerciar}? Pregunta por la {savia}, si te interesa.",
		adios = "Que la savia te cure lo que no se ve.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 70 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = "some special leaves", clientId = 120, sell = 60 },
			{ itemName = cp("pétalo de orquídea"), clientId = 5922, sell = 90 }, -- antes «frog leaf» 3693 (no se podía recoger)
			{ itemName = "whisper moss", clientId = 4827, sell = 110 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("savia") then
				return decir(npc, player, h, "La savia es lo que la Raíz devuelve del recuerdo jurado. No desaparece: se vuelve savia. Por eso aquí nada dado se pierde.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Brezo", descripcion = "Brezo, arquero y cestero de Raízpuerto",
		outfit = { lookType = 62 },
		voz = "Madera viva, cuerda de seda. Un arco que no se rompe.",
		saludo = "Arquería y cestería, |PLAYERNAME|. ¿Quieres {comerciar}? También compro {madera} viva.",
		adios = "Que tu cuerda no se afloje.",
		tienda = {
			{ itemName = "arrow", clientId = 3447, buy = 3 },
			{ itemName = "bolt", clientId = 3446, buy = 4 },
			{ itemName = "bear paw", clientId = 5896, sell = 100 },
			{ itemName = "spider silk", clientId = 5879, sell = 120 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("madera") then
				return decir(npc, player, h, "Aquí no se tala. Se pide a la Raíz y la Raíz da, una vez por estación. En los Claros la madera viva asoma sola.")
			elseif msg:find("cautivo") or msg:find("cadena") then
				if raza(player) == "orco" or raza(player) == "enano" then
					return decir(npc, player, h, "Oímos hablar de cautivos en el Hollín. Si alguna vez llevaste una cadena, aquí nadie te la pondrá.")
				end
				return decir(npc, player, h, "Oímos hablar de cautivos. Hesper dice que en el Hollín se compra a cualquiera.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Tilo", descripcion = "Tilo, aprendiz de los Cartógrafos de la Última Ruta",
		outfit = { lookType = 64 },
		voz = "Cada talla, un juramento. Cada juramento, una carta.",
		saludo = "Tilo, de la Última Ruta, |PLAYERNAME|. Crucé el mar y volví. Pregunta por las {tallas} o por {Gael}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("lampara") or msg:find("cadencia") then
				return decir(npc, player, h, "El árbol de la Raíz Antigua era el faro. Al pie de los árboles enormes queda el anillo de la lente: uno y dos. El faro se apagó; el pacto lo sostiene sin luz.")
			elseif msg:find("talla") then
				return decir(npc, player, h, "Las tallas de la Senda son juramentos escritos en la madera. Copié uno: el final está cambiado. «Y no volverá». El original dice «hasta que se pida soltar».")
			elseif msg:find("gael") then
				return decir(npc, player, h, "Gael me escribe desde Hollín Alto. Dice que los mojones del Camino del Faro Caído están limados. Aquí las tallas también.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Zarza", descripcion = "Zarza, emisaria de Raízpuerto",
		outfit = { lookType = 159, lookHead = 79, lookBody = 86, lookLegs = 85, lookFeet = 114 },
		voz = "Bienvenidos a la isla. Pedid antes de tomar.",
		saludo = "¡Has cruzado la niebla, |PLAYERNAME|! Soy Zarza. Fui a Vigilia y volví. Pregunta por la {isla} o por los {elfos}.",
		adios = "Pide antes de tomar. Es la única regla.",
		responder = function(npc, player, msg, h)
			if msg:find("isla") then
				return decir(npc, player, h, "Al norte, el Bosque de los Mil Troncos y la Senda de la Raíz Hueca. En el centro, los Claros de los Juramentos. Al suroeste, la Cañada de las Cascadas. Al oeste, las Calvas: no vayas sin estar listo.")
			elseif msg:find("elfo") then
				if raza(player) == "elfo" then
					return decir(npc, player, h, "¡Eres de los nuestros! La Raíz te espera. Ve a ver a Madre Hiedra: ella te reconocerá al instante.")
				end
				return decir(npc, player, h, "Somos el pueblo de la isla occidental. Pocos salimos. Yo salí a Vigilia y volví: el mundo de fuera olvida muy deprisa.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Nogal", descripcion = "un guardabosque olvidado",
		outfit = { lookType = 64 },
		voz = "...una cuerda... de alguien...",
		saludo = "...¿quién eres? ¿Quién... soy? Llevo una {cuerda} en la muñeca, |PLAYERNAME|.",
		adios = "...hasta que se pida soltar...",
		responder = function(npc, player, msg, h)
			if msg:find("cuerda") or msg:find("aralia") or msg:find("nogal") then
				if player:getStorageValue(Raiz.ST_NOGAL) == 1 then
					return decir(npc, player, h, "Nogal. Me llamo Nogal. Aralia me trenzó esta cuerda cuando éramos niños. Gracias por devolvérmelo.")
				end
				return decir(npc, player, h, "Esta cuerda... la trenzó alguien. Una niña con las manos llenas de resina. No recuerdo su nombre. ¿Tú sí?")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("RaizNpcArranque")
function arranque.onStartup()
	if not RaizPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Raiz] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de la Raíz sin publicar
	end
	local c = RaizPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	local portal = punto("portal_raiz")
	local tp = portal and Tile(portal)
	if tp and tp:getGround() then
		local it = tp:getItemById(1949) or Game.createItem(1949, 1, portal)
		if it then
			it:setActionId(AID_PORTAL_RAIZ)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, cp("Portal de la Raíz"))
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Las raíces lo tienen cerrado. La Raíz no abre caminos que no se le han pedido."))
		end
	end
	for _, clave in ipairs({ "poste_hollin", "poste_emb" }) do
		local p = punto(clave)
		local tt = p and Tile(p)
		if not (tt and tt:getItemById(2012)) then logger.warn("[Raiz] falta el {} de La Perseverante", clave) end
	end
	logger.info("[Raiz] {} NPC, cuerda, Portal de la Raíz y postes de La Perseverante listos", creados)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local s = RaizPlano and RaizPlano.salida_cuerda
	if player and s then
		local d = Position(s[1], s[2], s[3])
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por una raíz colgante y sales al borde de las Calvas."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

-- Portal de la Raíz: cerrado hasta el siguiente rumbo de La Perseverante (región 7); devuelve al jugador con un aviso
local portal = MoveEvent()
function portal.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	player:teleportTo(fromPosition, true)
	position:sendMagicEffect(CONST_ME_POFF)
	if player:getStorageValue(Raiz.ST_SEMILLA) == 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Las raíces se aflojan un palmo... y vuelven a cerrarse. Hesper habla de otro rumbo, al este, desde el Muelle del Faro de Vigilia: allí sí hay barco."))
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Las raíces no se mueven. La Raíz no abre caminos que no se le han pedido."))
	end
	return true
end
portal:type("stepin")
portal:aid(AID_PORTAL_RAIZ)
portal:register()

local function poste(destino, precio)
	return function(player, item)
		local d = punto(destino)
		if not d then return true end
		local error = viajar(player, d, precio)
		if error then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Hesper (a lo lejos): " .. error))
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(destino == "llegada_emb"
				and "La niebla se abre delante de la proa. Arriba, sobre las nubes, una copa verde enorme: la Raíz Antigua."
				or "La Perseverante deja atrás la copa verde. La niebla se cierra a popa."))
		end
		return true
	end
end
local posteHollin = Action()
posteHollin.onUse = poste("llegada_emb", IDA)
posteHollin:aid(AID_POSTE_HOLLIN)
posteHollin:register()
local posteEmb = Action()
posteEmb.onUse = poste("llegada_hollin", VUELTA)
posteEmb:aid(AID_POSTE_EMB)
posteEmb:register()
