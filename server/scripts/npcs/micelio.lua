-- NPC de las Bóvedas de Micelio (región 7, vault OT-MMO/mapas/region-7/plano.md §4). Candela Baja es la ciudad de los
-- Libres de Hondahierro: orcos que se soltaron de la mina esclavista y fundaron un pueblo bajo setas faroles. Son NPC (no
-- hay razas jugables): looktypes de orco de Canary, PROVISIONALES hasta tener arte propio. Tono: víctimas que reconstruyen
-- su vida, no «monstruos amistosos». En Candela Baja: Zula (posada La Última Seta, hogar n.º 9, voz de S1), Narga
-- (caudilla de los Libres, Casa de los Nombres, voz de la cadena), Olgar (Guardia Libre), Mogra (micología y botica),
-- Hurk (herrería de hueso), Tarka (Cartógrafos de la Última Ruta) y Gresh (cambio de Pagarés). La capitana Hesper sigue
-- en Hollín Alto (npcs/cicatriz.lua): La Perseverante zarpa del Muelle del Faro de Vigilia SOLO tras H12 de la región 6
-- (Raiz.ST_SEMILLA) y vuelve desde el Fondeadero de Esporas (decisión del 25-oct: 80 de ida, 50 de vuelta).
-- Posiciones: micelio/plano.lua (MicelioPlano.npc, generado por construir_micelio.mts). Se crean SOLO si su casilla existe:
-- antes de publicar el mapa no hacen nada. También: la cuerda de la Sima (Lago Negro → Cantera).
-- Sin reacción por raza (§8.4): solo «forastero» y «conocido de los Libres». El Cónclave se nombra en T11 y el Pozo una
-- sola vez (misiones/datos_micelio.lua): aquí no se nombran.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Micelio = Micelio or {}
Micelio.ST_ZULA = 47271      -- 1 = «El nombre de mi madre» (S1): Zula recupera el nombre de su madre
Micelio.ST_PAGINA = 47270    -- 1 = «Lo que se devuelve» (T12): la página de Edric llegó a Anselmo; se abre el Portal 2
local ST_SEMILLA = 47260     -- Raiz.ST_SEMILLA: H12 de la región 6 («El hilo que se puede soltar»)
local IDA, VUELTA = 80, 50   -- decisión del 25-oct: 80 oro a las Bóvedas, 50 de vuelta
local AID_POSTE_FARO, AID_POSTE_FOND, AID_CUERDA = 45380, 45381, 45383
local PAGARE, CHITINA, PIEDRA = 22721, 24381, 10426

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

-- La Perseverante (Hesper), segundo rumbo: Muelle del Faro ↔ Fondeadero de Esporas, solo tras H12 de la región 6
local function viajar(player, destino, precio)
	if player:getStorageValue(ST_SEMILLA) ~= 1 then
		return "Ese rumbo todavía no tiene luz. Hesper abre el siguiente rumbo cuando la semilla de la Raíz llega a Vigilia."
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
Micelio.viajar = viajar
Micelio.IDA, Micelio.VUELTA = IDA, VUELTA
Micelio.TEXTO_IDA = "Las nubes huelen a pan. Abajo, una luz azul entre las rocas: las Bóvedas de Micelio."

local function pos(nombre)
	local p = MicelioPlano and MicelioPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = MicelioPlano and MicelioPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
local function conocido(player)
	return Misiones and Misiones.hecha and (Misiones.hecha(player, "mic3") or Misiones.hecha(player, "mics4")) or false
end

local RUMORES_ZULA = {
	"Las candelas se cultivan en el hundimiento: dan luz, tinte y caldo. Sin ellas, aquí no se ve ni la cuchara.",
	"Si te tasas en una de esas setas grandes, sacas más de cada bicho. Y te cobran. Siempre te cobran.",
	"Los Cobradores no tienen cara. Bueno, tienen, pero no te miran con ella.",
	"Mi madre cavó en las Bóvedas hasta que se le olvidó su nombre. Yo nací libre. Ella no llegó a verlo.",
}

local NPCS = {
	crear({
		nombre = "Zula", descripcion = "Zula, la posadera de La Última Seta",
		outfit = { lookType = 5 },
		voz = "Caldo de hongos y pan de esporas. Y una cama que no huele a mina.",
		saludo = "Bienvenido a La Última Seta, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber de la {seta} o hacer de la posada tu {hogar}?",
		adios = "Que la candela te alumbre el camino de vuelta.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("seta") or msg:find("madre") or msg:find("nombre") then
				if player:getStorageValue(Micelio.ST_ZULA) == 1 then
					return decir(npc, player, h, "Se llamaba Ruga. Ruga, hija de nadie, que cavaba cantando. Lo he clavado en el tablón de Narga. Gracias por bajar a buscarlo.")
				end
				return decir(npc, player, h, "La seta de la puerta fue la última que quedó encendida cuando nos soltamos. De ahí el nombre. Mi madre sí que se apagó: vendió su nombre para comer. Está en alguna página, ahí abajo.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_ZULA))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Zula")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá junto a la seta.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Huele a esporas: es de aquí.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Narga", descripcion = "Narga, caudilla de los Libres de Hondahierro",
		outfit = { lookType = 59 },
		voz = "Cada nombre que vuelve es un Libre más.",
		saludo = "Casa de los Nombres, |PLAYERNAME|. Aquí anotamos lo que sacamos de las Bóvedas. Pregunta por los {Libres}, las {Bóvedas} o la {tasación}.",
		adios = "Vuelve con algún nombre, si puedes.",
		responder = function(npc, player, msg, h)
			if msg:find("libre") or msg:find("hondahierro") then
				if conocido(player) then
					return decir(npc, player, h, "Ya eres conocido de los Libres. Cuando la mina dejó de rendir, el comprador del hierro nos trajo aquí a cavar. Los que nos soltamos hicimos este pueblo. Los demás siguen ahí abajo, o en una página.")
				end
				return decir(npc, player, h, "Somos los que se soltaron. Nos trajeron de Hondahierro y del Hollín para cavar las Bóvedas. Nadie aquí es un monstruo amistoso, forastero: somos gente a la que vendieron.")
			elseif msg:find("boveda") or msg:find("archivo") then
				return decir(npc, player, h, "Las Bóvedas guardan lo que muere cerca del micelio. Y algo más: lo que alguien vendió. En el fondo del Cráter hay una puerta que no abrimos nunca.")
			elseif msg:find("tasa") or msg:find("cuenta") then
				return decir(npc, player, h, "Aquí todo se mide y todo se debe. Las setas te tasan si se lo pides. Te dan más y te cobran. Es la ley de esta isla, no la nuestra.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Olgar", descripcion = "Olgar, de la Guardia Libre",
		outfit = { lookType = 50 },
		voz = "Los Cobradores no entran en Candela. Por ahora.",
		saludo = "Guardia Libre, |PLAYERNAME|. Si vienes a cazar {Cobradores} o {Escultores}, te escucho.",
		adios = "Vuelve entero. Y sin deudas.",
		responder = function(npc, player, msg, h)
			if msg:find("cobrador") then
				return decir(npc, player, h, "Los Cobradores salen a quien está Tasado. Uno por cabeza, nunca más de dos por grupo. Si te mata uno, te embarga un Pagaré. Si lo matas tú, te lo da.")
			elseif msg:find("escultor") or msg:find("cantera") then
				return decir(npc, player, h, "Los Escultores Sordos tallan marcas en el suelo que revientan a los tres segundos. Mira dónde pisas. No oyen: no los llames.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Mogra", descripcion = "Mogra, la micóloga de las candelas",
		outfit = { lookType = 6 },
		voz = "El micelio recuerda. Por eso hay que tratarlo con cuidado.",
		saludo = "Botica de las candelas, |PLAYERNAME|. ¿Quieres {comerciar}? Pregunta por el {micelio}, si te interesa.",
		adios = "Que las esporas no te encuentren.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 70 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = "humongous chunk", clientId = 16139, sell = 120 },
			{ itemName = "beetle carapace", clientId = CHITINA, sell = 90 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("micelio") or msg:find("hongo") or msg:find("candela") then
				return decir(npc, player, h, "El micelio guarda lo que muere cerca de él: un olor, una voz, un nombre. Las Bóvedas son un archivo vivo. Yo cultivo candelas para no oírlo.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Hurk", descripcion = "Hurk, el herrero de hueso",
		outfit = { lookType = 7 },
		voz = "Sin hierro se trabaja el hueso. Y el hueso no olvida el golpe.",
		saludo = "Herrería de hueso, |PLAYERNAME|. ¿Quieres {comerciar}? También compro {piedra} pálida y chitina.",
		adios = "Que el filo te dure más que la deuda.",
		tienda = {
			{ itemName = "arrow", clientId = 3447, buy = 3 },
			{ itemName = "bolt", clientId = 3446, buy = 4 },
			{ itemName = "piece of marble rock", clientId = PIEDRA, sell = 110 },
			{ itemName = "beetle carapace", clientId = CHITINA, sell = 90 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("piedra") or msg:find("chitina") or msg:find("hueso") then
				return decir(npc, player, h, "La piedra pálida sale de la Cantera, donde nos hacían tallar. La chitina, de los escarabajos. Con las dos hago lo que el hierro hacía en Hondahierro.")
			elseif msg:find("grillete") or msg:find("cautivo") then
				return decir(npc, player, h, "Todavía hay grilletes cerrados en la Llanura y en la Cantera. Cada uno que abres es uno que no vuelve a cerrarse.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Tarka", descripcion = "Tarka, libre y cartógrafa de la Última Ruta",
		outfit = { lookType = 8 },
		voz = "Cada mojón, un camino. Cada camino, una carta.",
		saludo = "Tarka, de la Última Ruta, |PLAYERNAME|. Aprendí cartografía después de soltarme. Pregunta por el {faro} o por {Tilo}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("levante") or msg:find("cadencia") then
				return decir(npc, player, h, "En el cabo noroeste está el Faro de Levante, apagado. Dos, uno y uno: esa era su cadencia. Si apuntas la placa, me traes una hoja del portulano.")
			elseif msg:find("corona") or msg:find("ardamar") then
				-- región 8 (S16 «El otro faro», misiones/datos_mesetas.lua)
				return decir(npc, player, h, "La Corona de Ardamar: uno y cuatro. Lo copié de un portulano que trajo un cautivo de la capital. Un faro en medio de una corte. Raro sitio para una luz.")
			elseif msg:find("tilo") then
				return decir(npc, player, h, "Tilo me escribe desde la Raíz. Dice que allí tallaron «y no volverá» en los juramentos. Aquí está la Cantera donde se tallaba.")
			elseif msg:find("portulano") or msg:find("hoja") then
				return decir(npc, player, h, "Nueve hojas, nueve faros. Las de los faros apagados se apuntan en sus placas. Si te falta alguna, búscala en la placa de cada faro.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Gresh", descripcion = "Gresh, el cambista de Pagarés",
		outfit = { lookType = 2 },
		voz = "Un Pagaré no es moneda. Pero se cambia.",
		saludo = "Cambio de Pagarés, |PLAYERNAME|. Di {cambiar} y te doy oro por cada Pagaré, o {materiales} por tres.",
		adios = "Que nadie te tase sin pedírselo.",
		responder = function(npc, player, msg, h)
			if msg:find("material") then
				if player:getItemCount(PAGARE) < 3 then return decir(npc, player, h, "Tres Pagarés por un lote de materiales. Te faltan.") end
				player:removeItem(PAGARE, 3)
				player:addItem(CHITINA, 2)
				player:addItem(PIEDRA, 1)
				return decir(npc, player, h, "Dos de chitina y una piedra pálida. Trato limpio.")
			elseif msg:find("cambiar") or msg:find("pagare") then
				local n = player:getItemCount(PAGARE)
				if n < 1 then return decir(npc, player, h, "No llevas Pagarés. Los sueltan los Cobradores, a quien está Tasado.") end
				player:removeItem(PAGARE, n)
				player:addMoney(n * 45)
				return decir(npc, player, h, ("%d Pagarés, %d monedas. Los quemo detrás: aquí no guardamos deudas."):format(n, n * 45))
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("MicelioNpcArranque")
function arranque.onStartup()
	if not MicelioPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Micelio] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de las Bóvedas sin publicar
	end
	local c = MicelioPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	for _, clave in ipairs({ "poste_faro", "poste_fond" }) do
		local p = punto(clave)
		local tt = p and Tile(p)
		if not (tt and tt:getItemById(2012)) then logger.warn("[Micelio] falta el {} de La Perseverante", clave) end
	end
	logger.info("[Micelio] {} NPC, cuerda y postes de La Perseverante listos", creados)
	return true
end
arranque:register()

local cuerda = MoveEvent()
function cuerda.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	local s = MicelioPlano and MicelioPlano.salida_cuerda
	if player and s then
		local d = Position(s[1], s[2], s[3])
		player:teleportTo(d)
		d:sendMagicEffect(CONST_ME_TELEPORT)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por una hifa gruesa como una soga y sales a la Cantera de las Tallas."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

local function poste(destino, precio)
	return function(player, item)
		local d = punto(destino)
		if not d then return true end
		local error = viajar(player, d, precio)
		if error then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Hesper (en la cubierta): " .. error))
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(destino == "llegada_fond" and Micelio.TEXTO_IDA
				or "La Perseverante deja atrás la luz azul. Al oeste, el Último Faro: tres y uno."))
		end
		return true
	end
end
local posteFaro = Action()
posteFaro.onUse = poste("llegada_fond", IDA)
posteFaro:aid(AID_POSTE_FARO)
posteFaro:register()
local posteFond = Action()
posteFond.onUse = poste("llegada_faro", VUELTA)
posteFond:aid(AID_POSTE_FOND)
posteFond:register()
