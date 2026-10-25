-- NPC de la Cicatriz de Vidrio (región 5, vault OT-MMO/mapas/cicatriz/plano.md §3). Hollín Alto es una ciudad ENANA
-- (cambio del 25-oct: las ciudades nuevas llevan la temática de las razas jugables): fundidores y vidrieros enanos que
-- viven de la forja, del vidrio de la Cicatriz y, sin decirlo, del contrabando. En Hollín Alto: Orsa (posada El Martillo
-- Tibio, hogar n.º 7), Brandal (herrero), Quiteria (vidriera, voz de la cadena), Pelayo (boticario), Zafra (cliente fijo
-- de la taberna), la capitana Hesper (Liga del Puerto, humana), Gael (aprendiz de los Cartógrafos, humano) y, fuera de la
-- puerta sur, Dagra (orca, Libres de Hondahierro). Posiciones: cicatriz/plano.lua (CicatrizPlano.npc, generado por
-- construir_cicatriz.mts). Se crean SOLO si su casilla existe: antes de publicar el mapa no hacen nada.
-- También: el barco de cabotaje de Hesper (muelle del sur ↔ Salmuera), la cuerda de las Venas y el Portal del Crisol
-- (cerrado con una cortina de lona). Mismo patrón que npcs/costa.lua. Textos sin palabras prohibidas (Biblia §5: ni
-- Pozo, ni memoria, ni Cónclave, ni Edric) y, por la decisión 3, de quien paga al Hollín solo «una lámpara apagada».
-- Aspecto: lookTypes de enano de Canary (69 dwarf, 70 dwarf guard, 66 dwarf geomancer, 160 dwarf miner) hasta que la
-- raza jugable tenga los suyos. ponytail: precios provisionales.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Cicatriz = Cicatriz or {}
Cicatriz.ST_BARCO = 47250    -- 1 = el barco de cabotaje de Hesper está abierto (al entregar «La capitana que no zarpa», H5)
Cicatriz.ST_TOBIAS = 47251   -- 1 = liberaste a Tobías en la Galería de los Cautivos (fundicion.lua); vuelve a la posada
Cicatriz.ST_LENTE = 47252    -- 1 = «Una luz que cruza el mar» (H12): la lente de cadencia está montada en La Perseverante
local PRECIO_BARCO = 40
local AID_CUERDA, AID_POSTE_MUELLE, AID_POSTE_SALMUERA, AID_PORTAL1 = 45340, 45341, 45342, 45343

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

-- Barco de cabotaje de la Liga (Hesper): muelle de Hollín Alto ↔ muelle de Salmuera, abierto desde H5
local function viajar(player, destino)
	if player:getStorageValue(Cicatriz.ST_BARCO) ~= 1 then
		return "La capitana Hesper no te conoce todavía. Habla con ella en el despacho de la Liga, en Hollín Alto."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre caliente no sube nadie a bordo. Respira primero."
	end
	if not player:removeMoneyBank(PRECIO_BARCO) then
		return ("Son %d monedas. La Liga no fía."):format(PRECIO_BARCO)
	end
	player:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_WATERSPLASH)
	return nil
end
Cicatriz.viajar = viajar

local function pos(nombre)
	local p = CicatrizPlano and CicatrizPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = CicatrizPlano and CicatrizPlano[clave]
	return p and Position(p[1], p[2], p[3])
end

local RUMORES_ORSA = {
	"En la Cicatriz el suelo suena al pisarlo. Si suena hueco, no sigas: debajo están las Venas.",
	"Los Ojos de Sol escupen luz cada pocos golpes de martillo. Quien los endereza hacia su cuenco, ablanda a los gólems.",
	"Los del Hollín beben aquí. Nadie les pregunta de dónde sale la plata con nueve rayos. Esa es nuestra vergüenza, enana o no.",
	"Dicen que el Sol Roto sigue encendido. Que alguien lo alimenta. Mi hermano Tobías bajó a saldar una deuda y no ha subido.",
}

local NPCS = {
	crear({
		nombre = "Orsa", descripcion = "Orsa, la posadera enana de El Martillo Tibio",
		outfit = { lookType = 69 },
		voz = "Cerveza negra, pan de piedra y cama seca. Y el martillo del hogar, siempre tibio.",
		saludo = "Pasa, |PLAYERNAME|, que en El Martillo Tibio nunca se apaga el fuego. ¿Quieres {comerciar}, oír un {rumor}, saber del {martillo} o hacer de la posada tu {hogar}?",
		adios = "Que la ceniza no te siga a casa.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = cp("poción de maná fuerte"), clientId = 237, buy = 100 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("martillo") or msg:find("tobias") or msg:find("hermano") then
				if player:getStorageValue(Cicatriz.ST_TOBIAS) == 1 then
					return decir(npc, player, h, "Tobías está en la trastienda, durmiendo como un yunque. Lo trajiste de vuelta. El martillo sigue tibio: ahora lo caliento por costumbre.")
				end
				return decir(npc, player, h, "Es el martillo de mi hermano Tobías. Lo caliento cada noche, para que lo encuentre tibio cuando vuelva. Bajó a la Fundición a pagar una deuda con el Hollín.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_ORSA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Orsa")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá junto al martillo.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Labrada aquí, que se nota.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Brandal", descripcion = "Brandal, maestro herrero de Hollín Alto",
		outfit = { lookType = 160 },
		voz = "\161Por la forja! El hierro de Hondahierro llega sucio y sale con marca.",
		saludo = "Habla rápido, |PLAYERNAME|, que el hierro se enfría. Compro lo que sirve para la {forja}. Pregunta por el {hierro} o por la {escoria}.",
		adios = "Golpe a golpe, como se hace el acero.",
		tienda = {
			{ itemName = "green crystal shard", clientId = 16121, sell = 70 },
			{ itemName = "gear wheel", clientId = 8775, sell = 120 },
			{ itemName = "magma clump", clientId = 16130, sell = 150 },
			{ itemName = "blue crystal shard", clientId = 16119, sell = 80 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("hierro") then
				return decir(npc, player, h, "El hierro llega de Hondahierro en carreta. Aquí lo fundimos en lingotes. Y algunos lingotes salen con nueve rayos que yo no grabé. Eso pregúntaselo al Hollín.")
			elseif msg:find("escoria") then
				return decir(npc, player, h, "La buena escoria se rompe limpia, como un pan. La mala se desmorona. En los Escoriales hay de las dos.")
			elseif msg:find("forja") then
				return decir(npc, player, h, "Una forja enana arde tres generaciones sin apagarse. La del Sol Roto lleva más que eso. Y no la alimenta un enano honrado.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Quiteria", descripcion = "Quiteria, maestra vidriera de Hollín Alto",
		outfit = { lookType = 66 },
		voz = "El vidrio se sopla. El de cadencia, además, se escucha.",
		saludo = "Bienvenido al Taller del Vidrio, |PLAYERNAME|. Pregunta por las {lentes}, la {cadencia} o por {Urd}, si te atreves.",
		adios = "Cuidado con los cortes. El vidrio de la Cicatriz no perdona.",
		responder = function(npc, player, msg, h)
			if msg:find("lente") then
				return decir(npc, player, h, "Las lentes de los nueve faros salían de aquí. De la Fundición del Sol Roto. Hoy soplamos vasos y frascos con lo que recogemos de la placa.")
			elseif msg:find("cadencia") then
				return decir(npc, player, h, "La ceniza guarda un ritmo y el vidrio lo fija. Eso decía mi maestra. Cómo se hacía, ya no lo sabe nadie... salvo uno.")
			elseif msg:find("urd") then
				return decir(npc, player, h, "Maese Urd, el fundidor mayor. Enano, vivo, con el brazo de vidrio. Mi maestra fue discípula suya. Dicen que nunca dejó de fundir.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Pelayo", descripcion = "Pelayo, el boticario enano de Hollín Alto",
		outfit = { lookType = 70 },
		voz = "Ungüento de quemaduras. Lo vas a necesitar.",
		saludo = "Hola, |PLAYERNAME|. Pociones, {antidoto} y {unguento} de quemaduras. Compro glándulas de araña y brasa viva.",
		adios = "Sopla la herida, no la frotes.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 50 },
			{ itemName = cp("poción de vida grande"), clientId = 239, buy = 190 },
			{ itemName = cp("poción de maná grande"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de vida fuerte"), clientId = 236, buy = 100 },
			{ itemName = "spider silk", clientId = 5879, sell = 60 },
			{ itemName = "fiery heart", clientId = 9636, sell = 110 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("antidoto") then
				return decir(npc, player, h, "Las arañas de cristal de las Venas muerden con veneno y tejen con vidrio. Antídoto y paciencia.")
			elseif msg:find("unguento") or msg:find("quemadura") then
				return decir(npc, player, h, "Los elementales de brasa dejan el suelo ardiendo. No te quedes encima. Y si te quedas, aquí estoy.")
			elseif msg:find("ceniza") or msg:find("hollin") then
				return decir(npc, player, h, "Ceniza no es hollín. La ceniza gris pesa y está fría. El hollín mancha y no pesa nada. Y el hollín, a veces, se levanta.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Zafra", descripcion = "Zafra, cliente fijo de El Martillo Tibio",
		outfit = { lookType = 129, lookHead = 0, lookBody = 114, lookLegs = 0, lookFeet = 114 },
		voz = "Otra jarra. La paga mi hermano.",
		saludo = "...¿Qué miras, |PLAYERNAME|? Aquí se bebe. Si buscas {trabajo}, no es conmigo.",
		adios = "Y no le digas a nadie que hablamos.",
		responder = function(npc, player, msg, h)
			if msg:find("trabajo") or msg:find("hermano") or msg:find("hollin") or msg:find("cuentas") then
				if Misiones and Misiones.hecha and Misiones.hecha(player, "cic8") then
					return decir(npc, player, h, "...Sin Dedos llevaba las cuentas. Yo solo cobraba lo que me daba. Esa lámpara apagada en los pagos... nunca supe de quién era. Ni quise.")
				end
				return decir(npc, player, h, "Mi hermano paga las jarras. De dónde saca la plata, no es asunto tuyo. Ni mío.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Hesper", descripcion = "Hesper, capitana de la Liga del Puerto",
		outfit = { lookType = 139, lookHead = 0, lookBody = 86, lookLegs = 87, lookFeet = 115, lookAddons = 1 },
		voz = "La Perseverante espera una luz que cruce la niebla.",
		saludo = "Capitana Hesper, de la Liga del Puerto. ¿El {barco} a Salmuera, |PLAYERNAME|? ¿O vienes a hablar del {mar}?",
		adios = "Mira la luz al volver. Que sea de verdad.",
		responder = function(npc, player, msg, h)
			if msg:find("barco") or msg:find("salmuera") or msg:find("viaje") then
				local v = CicatrizPlano and CicatrizPlano.llegada_salmuera
				local error = v and viajar(player, Position(v[1], v[2], v[3])) or (not v and "El barco no sale hoy.") or nil
				if error then return decir(npc, player, h, error) end
				return true
			elseif msg:find("perseverante") or msg:find("raiz") or msg:find("isla") then
				-- región 6 (npcs/raiz.lua): La Perseverante a la Isla de la Raíz Antigua, 60 de ida (decisión 15.6)
				local v = RaizPlano and RaizPlano.llegada_emb
				if not (v and Raiz and Raiz.viajar and Tile(Position(v[1], v[2], v[3]))) then
					return decir(npc, player, h, "La Perseverante espera tripulación. Al oeste hay tierra, pero aún no tengo carta para llegar.")
				end
				local error = Raiz.viajar(player, Position(v[1], v[2], v[3]), 60)
				if error then return decir(npc, player, h, error) end
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("La niebla se abre delante de la proa. Arriba, sobre las nubes, una copa verde enorme: la Raíz Antigua."))
				return true
			elseif msg:find("levante") or msg:find("rumbo") or msg == "este" or msg:find("boveda") then
				-- región 7 (npcs/micelio.lua): el siguiente rumbo de La Perseverante, al este, tras H12 de la región 6 (80 de ida)
				local v = MicelioPlano and MicelioPlano.llegada_fond
				if not (v and Micelio and Micelio.viajar and Tile(Position(v[1], v[2], v[3]))) then
					return decir(npc, player, h, "Al este de Vigilia hay otro mar. La Perseverante aún no tiene carta para él.")
				end
				if player:getStorageValue(47260) ~= 1 then
					return decir(npc, player, h, "Ese rumbo todavía no tiene luz. Termina lo de la Raíz y lleva su semilla a Vigilia: luego hablamos del este.")
				end
				local error = Micelio.viajar(player, Position(v[1], v[2], v[3]), Micelio.IDA)
				if error then return decir(npc, player, h, error) end
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(Micelio.TEXTO_IDA))
				return true
			elseif msg:find("mar") or msg:find("niebla") then
				if player:getStorageValue(47260) == 1 and MicelioPlano then
					return decir(npc, player, h, "La semilla llegó a Vigilia: el siguiente rumbo tiene luz. La Perseverante zarpa al este desde el Muelle del Faro, junto al Último Faro, ochenta monedas. O di {Levante} y te llevo desde aquí.")
				end
				if player:getStorageValue(Cicatriz.ST_LENTE) == 1 then
					if RaizPlano then
						return decir(npc, player, h, "Con tu lente en el farol, la niebla se abre. Al oeste hay una isla con una copa verde que asoma sobre las nubes. Di {Perseverante} y zarpamos: sesenta monedas, y la vuelta desde su embarcadero, cuarenta.")
					end
					return decir(npc, player, h, "Con tu lente en el farol, la niebla se abre. Al otro lado hay tierra. Cuando la Liga reúna tripulación, zarpamos.")
				end
				return decir(npc, player, h, "Tres barcos de la Liga se perdieron en la niebla del mar abierto. Sin una lente que fije el rumbo, no zarpo. No toda la Liga es lo que viste en la Costa.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Gael", descripcion = "Gael, aprendiz de los Cartógrafos de la Última Ruta",
		outfit = { lookType = 128, lookHead = 78, lookBody = 68, lookLegs = 58, lookFeet = 115, lookAddons = 0 },
		voz = "Cada mojón, una demora. Cada demora, una carta.",
		saludo = "Gael, de la Última Ruta, |PLAYERNAME|. Amaro me mandó a cartografiar el {camino} y los {mojones}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("lampara") or msg:find("cadencia") then
				return decir(npc, player, h, "La torre caída de la Posta era un faro: el Faro Caído. Queda la linterna rota y una placa. Cuatro golpes seguidos. El Sol Roto forjaba las lentes de los nueve.")
			elseif msg:find("camino") then
				return decir(npc, player, h, "El Camino del Faro Caído baja de las Rocas de la Campana hasta la Puerta de la Cicatriz. Posta, Cruce de las Fraguas, Tres Mojones. Lo demás es ceniza.")
			elseif msg:find("mojon") then
				return decir(npc, player, h, "Alguien limó la marca de nueve rayos de los Tres Mojones. No fue el tiempo: fue una lima.")
			elseif msg:find("tilo") or msg:find("talla") then
				return decir(npc, player, h, "Tilo, otro aprendiz de la Última Ruta, cruzó el mar con Hesper y volvió a la isla de la Raíz. Me escribe que allí las tallas también están cambiadas.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Dagra", descripcion = "Dagra, orca libre, delegada de los Libres de Hondahierro",
		outfit = { lookType = 6 },
		voz = "Ni una cadena más. Ni aquí ni en Hondahierro.",
		saludo = "Cobertizo de los Libres, |PLAYERNAME|. Si vienes a ayudar a los {cautivos}, pasa. Si vienes del {Hollin}, vete.",
		adios = "Que nadie te ponga grilletes.",
		responder = function(npc, player, msg, h)
			if msg:find("cautivo") then
				return decir(npc, player, h, "Mi gente cavó en las Venas. El Hollín los puso a cavar para la Fundición. Cada placa que traigas tiene un nombre, y yo se lo devuelvo.")
			elseif msg:find("hollin") then
				return decir(npc, player, h, "Nacieron aquí, en Hollín Alto. Enanos que fundían y vendían. Ahora compran gente. Los enanos honrados lo saben y callan.")
			elseif msg:find("ugra") then
				return decir(npc, player, h, "Ugra, en las Tierras Altas, es de los nuestros. Le mando el hierro que recuperes.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("CicatrizNpcArranque")
function arranque.onStartup()
	if not CicatrizPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Cicatriz] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de la Cicatriz sin publicar
	end
	local c = CicatrizPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	local portal = punto("portal1")
	local tp = portal and Tile(portal)
	if tp and tp:getGround() then
		local it = tp:getItemById(1949) or Game.createItem(1949, 1, portal)
		if it then
			it:setActionId(AID_PORTAL1)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, "Portal del Crisol")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Tapado con una cortina de lona. Al otro lado, dicen, solo hay niebla."))
		end
	end
	for _, clave in ipairs({ "poste_muelle", "poste_salmuera" }) do
		local p = punto(clave)
		local tt = p and Tile(p)
		if not (tt and tt:getItemById(2012)) then logger.warn("[Cicatriz] falta el {} del barco de Hesper", clave) end
	end
	logger.info("[Cicatriz] {} NPC, cuerda, Portal del Crisol y postes del barco listos", creados)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local s = CicatrizPlano and CicatrizPlano.salida_cuerda
	if player and s then
		local d = Position(s[1], s[2], s[3])
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por la cuerda de los cautivos y sales a la placa de la Cicatriz."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

-- Portal del Crisol (Portal 1 del atlas): cerrado hasta que la lente de cadencia abra el mar (H12); Raízpuerto (región 6)
-- aún no existe, así que incluso abierto devuelve al jugador con un aviso
local portal1 = MoveEvent()
function portal1.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	player:teleportTo(fromPosition, true)
	position:sendMagicEffect(CONST_ME_POFF)
	if player:getStorageValue(Cicatriz.ST_LENTE) == 1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(RaizPlano and "Tras la cortina, la niebla se abre un palmo... y vuelve a cerrarse. A la isla de la Raíz no se llega por portales: se pide. Pregunta a Hesper por La Perseverante."
			or "Tras la cortina, la niebla se abre un palmo... y vuelve a cerrarse. Al otro lado hay tierra, pero el camino aún no está hecho."))
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("La cortina de lona no se mueve. La Liga dice que al otro lado solo hay niebla."))
	end
	return true
end
portal1:type("stepin")
portal1:aid(AID_PORTAL1)
portal1:register()

local function poste(destino)
	return function(player, item)
		local d = punto(destino)
		if not d then return true end
		local error = viajar(player, d)
		if error then player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Hesper (a lo lejos): " .. error)) end
		return true
	end
end
local posteMuelle = Action()
posteMuelle.onUse = poste("llegada_salmuera")
posteMuelle:aid(AID_POSTE_MUELLE)
posteMuelle:register()
local posteSalmuera = Action()
posteSalmuera.onUse = poste("llegada_muelle")
posteSalmuera:aid(AID_POSTE_SALMUERA)
posteSalmuera:register()
