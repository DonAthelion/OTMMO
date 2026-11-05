-- NPC de Vigilia: la sacerdotisa y el maestro de clase del templo, el banquero, el tabernero y, en la Aldea del
-- Molino, el posadero y la buhonera, Edda en la Torre del Linde, Brunna en los Talleres y los de las Tierras Altas
-- (Hilde, Ilse, Torvald, Greta, Osk, Dunmar; construir_tierras_altas.mts) y Gaspar en el establo. Posiciones en
-- maps/vigilia/construccion.json («npc»). Se habla con «hola» (o «hi») como con Maren.
-- ponytail: textos y precios provisionales; revisar con el usuario.

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u" }))
end

-- Crea un NPC con saludo/despedida en español y un callback para lo demás.
-- def = { nombre, descripcion, pos, outfit, voz, saludo, adios, tienda (opcional), responder(npc, player, msg, handler) }
local function crear(def)
	local npcType = Game.createNpcType(def.nombre)
	local config = {
		name = def.nombre, description = cp(def.descripcion), health = 100, maxHealth = 100,
		walkInterval = 0, walkRadius = 0, outfit = def.outfit, flags = { floorchange = false },
		voices = def.voz and { interval = 40000, chance = 20, { text = cp(def.voz) } } or nil,
		shop = def.tienda,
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
	npcHandler:setCallback(CALLBACK_GREET, function(npc, player) -- misiones: abre la ventana si hay algo que dar o entregar
		if Misiones then Misiones.alSaludar(player, def.nombre) end
		if def.alSaludar then def.alSaludar(npc, player) end
		return true
	end)
	if def.alQuitar then -- despedida o alejarse (npc_handler: removeInteraction)
		npcHandler:setCallback(CALLBACK_REMOVE_INTERACTION, function(npc, player)
			def.alQuitar(npc, player)
			return true
		end)
	end
	npcHandler:setMessage(MESSAGE_FAREWELL, cp(def.adios))
	npcHandler:setMessage(MESSAGE_WALKAWAY, cp(def.adios))
	if def.responder then
		npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, function(npc, player, type, msg)
			if not npcHandler:checkInteraction(npc, player) then
				return false
			end
			return def.responder(npc, player, sinAcentos(msg), npcHandler)
		end)
	end
	local foco = FocusModule:new()
	npcHandler:addModule(foco, config.name, true, true, def.tienda ~= nil)
	local function exacto(keywords, message)
		local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!\161]+$", "")
		return m == keywords[1] or m == keywords[1] .. " " .. def.nombre:lower()
	end
	for _, w in ipairs({ "hola", "buenas" }) do
		keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onGreet, { module = foco })
	end
	for _, w in ipairs({ "adios", "chao" }) do
		keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onFarewell, { module = foco })
	end
	if def.tienda then
		for _, w in ipairs({ "comerciar", "comprar", "tienda" }) do
			keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onTradeRequest, { module = foco })
		end
	end
	npcType:register(config)
	return def
end

local joyera = {} -- [creature id] = { lista, elegida } de la conversación con Ilda (gemas)

local function decir(npc, player, handler, texto)
	handler:say(cp(texto), npc, player)
	return true
end

-- Posaderos: cambian el hogar de la Piedra de Hogar y reponen la piedra perdida (server/scripts/hogar.lua).
local function posadero(npc, player, msg, h)
	if msg:find("hogar") then
		local lugar = Hogar.fijar(player, npc:getName())
		return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá aquí.")
	elseif msg:find("piedra") then
		if Hogar.darPiedra(player) then
			return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. No la pierdas.")
		end
		return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
	end
	return false
end

-- Rumores de Brann (Biblia §8, capa 1): rotan por día. Canon (§3, §5): el Rey Hueco es un rey que perdió su nombre, no
-- uno que se niega a morir; en el tramo 1-20 se oye de marcas raras, nunca qué es el Pozo.
local RUMORES = {
	"Dicen que bajo el puerto, en la cripta, hay un rey que ya no sabe su nombre. Repite algo, siempre lo mismo, como quien reza.",
	"Mi abuela juraba que una noche se apagaron ocho fuegos más allá del mar. Ocho. Y que solo el nuestro siguió encendido.",
	"Llegan cajas al malecón con una marca rara: nueve rayos alrededor de una llama. Nadie en el puerto admite que sean suyas.",
	"En las Tierras Grises un coloso de ceniza camina de noche. Los que vuelven de allí no hablan mucho.",
	"Anselmo, el farero, no baja del cabo ni para comer. Dice que la linterna pide más de lo que le dan.",
}
local function rumorDelDia(lista, desfase)
	lista = lista or RUMORES
	return lista[((tonumber(os.date("%j")) or 1) + (desfase or 0)) % #lista + 1]
end

-- Rumores de las otras posadas (Etapa B, cierre 23-oct): también rotan por día, cada posada con lo suyo. Solo cosas que
-- se oyen en el tramo 1-20 (§5): marcas raras, hierro que desaparece, faros apagados como cuento de viejos.
local RUMORES_ALDO = {
	"Los carreteros dicen que el Tuerto no compra armas: se las regalan. Alguien quiere que el camino del oeste siga cortado.",
	"Nela, la hija del molinero, anda preguntando por su perra a todo el que pasa. Si vas al bosque, mira bien.",
	"Por las noches se ve una luz en el cabo, la del faro, y algunas noches tiembla. Mi madre decía que cuando tiembla, alguien se olvida de algo.",
	"Los furtivos del sur venden perros rastreadores en el puerto. ¿Rastreadores de qué, si en el puerto no hay caza?",
	"Hace años el Paso del Norte se vino abajo. Brunna jura que no fue la montaña: que alguien lo voló para que no subiera nadie.",
}
local RUMORES_HILDE = {
	"Dunmar habla solo, ¿sabes? Le habla a un tal Bertel. Dice que en la mina hay marcas de tiza nuevas, y que él no las pinta.",
	"Los orcos no tienen fraguas para fundir tanto hierro, pero salen lingotes de esa mina. Alguien les enseñó, o les paga.",
	"Garra Blanca baja de las cumbres cada media hora, como si alguien la llamara. Osk dice que solo tiene hambre.",
	"Un mercader del puerto subió el otoño pasado a comprar todo el hierro de Torvald. Pagaba en plata y no quería recibo.",
	"Mi abuelo contaba que antes había fuegos en el horizonte, al norte, sobre el mar. Ocho. Yo nunca los vi.",
}

local pendientes = {} -- [playerId] = "reiniciar" o la entrada de Maestro.HECHIZOS que Corvo espera confirmar con «sí»
local establo = {} -- [playerId] = clave de Monturas.BASICAS que Gaspar espera confirmar con «sí»

local NPCS = {
	crear({
		nombre = "Hermana Lys", descripcion = "la Hermana Lys, guardiana del Último Faro", pos = Position(1512, 1381, 7),
		outfit = { lookType = 138, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0 },
		voz = "La llama del Faro guía a los que vuelven.",
		saludo = "La luz te reciba, |PLAYERNAME|. Puedo {sanarte} o contarte del {faro}.",
		adios = "Que el Faro te traiga de vuelta.",
		responder = function(npc, player, msg, h)
			if msg:find("sana") or msg:find("cura") then
				if player:isPzLocked() or player:hasCondition(CONDITION_INFIGHT) then
					return decir(npc, player, h, "Aún llevas la sangre del combate encima. Descansa un momento y vuelve.")
				end
				player:addHealth(player:getMaxHealth())
				player:addMana(player:getMaxMana())
				player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
				return decir(npc, player, h, "Ya está. Que la luz te acompañe.")
			elseif msg:find("faro") then
				return decir(npc, player, h, "Vigilia nació alrededor de este faro. Quien cae en las expediciones despierta aquí, a su luz.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Oren", descripcion = "Oren, el banquero de Vigilia", pos = Position(1534, 1406, 7),
		outfit = { lookType = 128, lookHead = 115, lookBody = 76, lookLegs = 95, lookFeet = 114, lookAddons = 1 },
		saludo = "Bienvenido al banco, |PLAYERNAME|. Puedes {depositar}, {retirar}, ver tu {saldo} o {comerciar}: la Liga me deja vender {puestos} de mercader.",
		adios = "Tu oro está a salvo.",
		-- puesto de mercader (tiendas/tiendas.lua): se gasta al montar una tienda en la plaza del mercado
		tienda = { { itemName = "puesto de mercader", clientId = 6498, buy = 500 } },
		responder = function(npc, player, msg, h)
			if msg:find("puesto") or msg:find("mercader") then
				return decir(npc, player, h, "Con un puesto de mercader montas tu tienda en una de las casillas marcadas de la plaza del mercado: vendes lo tuyo o compras lo que pidas, hasta 24 horas, aunque no estés. La Liga se queda un 3 % de cada venta y te manda lo tuyo por correo.")
			end
			if msg:find("saldo") then
				return decir(npc, player, h, ("Tienes %d de oro en el banco."):format(player:getBankBalance()))
			end
			local cuanto = tonumber(msg:match("(%d+)"))
			if msg:find("deposit") then
				local monto = msg:find("todo") and player:getMoney() or cuanto
				if not monto or monto <= 0 then
					return decir(npc, player, h, "Di «depositar todo» o «depositar» y la cantidad.")
				end
				if monto > player:getMoney() then
					return decir(npc, player, h, "No llevas tanto oro encima.")
				end
				if Bank.deposit(player, monto) then
					return decir(npc, player, h, ("Depositados %d. Tu saldo es %d."):format(monto, player:getBankBalance()))
				end
				return decir(npc, player, h, "No pude hacer el depósito.")
			elseif msg:find("retir") then
				if not cuanto or cuanto <= 0 then
					return decir(npc, player, h, "Di «retirar» y la cantidad.")
				end
				if cuanto > player:getBankBalance() then
					return decir(npc, player, h, "No tienes tanto en el banco.")
				end
				if Bank.withdraw(player, cuanto) then
					return decir(npc, player, h, ("Aquí tienes %d. Tu saldo es %d."):format(cuanto, player:getBankBalance()))
				end
				return decir(npc, player, h, "No pude darte el oro: mira si te cabe en la mochila.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Brann", descripcion = "Brann, el tabernero del Faro", pos = Position(1570, 1416, 7),
		outfit = { lookType = 128, lookHead = 78, lookBody = 58, lookLegs = 58, lookFeet = 76 },
		voz = "¡Pan caliente y jamón para el camino!",
		saludo = "¡Pasa, |PLAYERNAME|! ¿Quieres {comerciar}, que te cuente un {rumor} o hacer de esta taberna tu {hogar}?",
		adios = "¡Vuelve con historias!",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = cp("jamón"), clientId = 3582, buy = 8 },
			{ itemName = "pescado", clientId = 3578, buy = 6 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("rumor") then
				return decir(npc, player, h, rumorDelDia())
			end
			return posadero(npc, player, msg, h)
		end,
	}),
	-- El Último Faro (rehacer_vigilia.mts, FARO_C 1606,1467; casilla libre en el piso de abajo de la torre, zona
	-- protegida 15): el farero. Recibe la cadena «Nueve rayos» (misiones/datos_faro.lua) y da la del medallón.
	crear({
		nombre = "Anselmo", descripcion = "Anselmo, el farero del Último Faro", pos = Position(1606, 1467, 7),
		outfit = { lookType = 128, lookHead = 0, lookBody = 86, lookLegs = 86, lookFeet = 116, lookAddons = 0 },
		voz = "La linterna no se apaga. No mientras yo suba esas escaleras.",
		saludo = "Cierra la puerta, |PLAYERNAME|, que entra la sal. ¿Vienes por el {faro}, por la {linterna} o por esa {marca}?",
		adios = "Mira la luz al volver a casa. Siempre está ahí.",
		responder = function(npc, player, msg, h)
			if msg:find("linterna") then
				return decir(npc, player, h, "Cercos de hierro, cristal pulido, aceite y cadenas. Las piezas se gastan de una forma que mi maestro tampoco entendía. Se cambian, y basta. Si faltan, la luz tiembla.")
			elseif msg:find("marca") or msg:find("rayo") then
				return decir(npc, player, h, "Nueve rayos alrededor de una llama. Está en la placa de bronce de la puerta, tan vieja como la torre. Qué significa, ya nadie lo sabe.")
			elseif msg:find("fuego") then
				return decir(npc, player, h, "Mi abuelo decía que una noche se apagaron ocho fuegos más allá del mar. Cuentos de farero... supongo.")
			elseif (msg:find("tasacion") or msg:find("levante")) and player:getStorageValue(47260) == 1 then
				-- región 7 (misiones/datos_micelio.lua): tras H12 de la Raíz, Anselmo manda al este por medio de Hesper
				return decir(npc, player, h, "Levante... Mi maestro decía que el farero de Levante llevaba la cuenta de lo que pedía su luz. Una tasación. Hesper sabe llegar al este: el barco sale del muelle, ahí abajo, junto a esta torre.")
			elseif (msg:find("umbral") or msg:find("edric") or msg:find("faro") or msg:find("precio")) and player:getStorageValue(47410) == 1 then
				-- región 10 (misiones/datos_umbral.lua): tras «El Último Faro», el cierre de la campaña
				return decir(npc, player, h, "Tres y dos, al este. Y esta luz ya no tiembla. Edric lo sostuvo solo porque nadie le dejó repartirlo. ¿Quién tiene derecho a exigirle a otros el precio de salvar el mundo? Nadie. Se ofrece, y se reparte.")
			elseif (msg:find("umbral") or msg:find("edric") or msg:find("voto")) and player:getStorageValue(47364) == 1 then
				-- región 9 (misiones/datos_ardamar.lua): tras «Lo que la Voz no dijo», el rumbo a la región 10
				return decir(npc, player, h, "Edric dijo que no. Lo he leído dos veces y lo leeré más. Y el Cónclave quiere encender el Umbral pagando con alguien, como pagó él. No otra vez. No así.")
			elseif (msg:find("ardamar") or msg:find("corona")) and player:getStorageValue(47343) == 1 then
				-- región 8 (misiones/datos_mesetas.lua): tras «Lo que queda de una luz», el rumbo a la región 9
				return decir(npc, player, h, "La Corona de Ardamar tenía su propio faro. Si el sello de la orden es de su Regencia, allí empezó lo de aquella noche. No sé qué queda en Ardamar. Sé que alguien allí firmaba.")
			elseif (msg:find("continente") or msg:find("portal")) and player:getStorageValue(47270) == 1 then
				-- región 8 (misiones/datos_mesetas.lua): el Portal 2 del malecón lleva a Rocavento
				return decir(npc, player, h, "El Portal 2 del malecón se encendió cuando trajiste la página de Edric. Al otro lado hay una costa que truena. Dicen que allí había un faro, el del Viento Roto.")
			elseif msg:find("faro") then
				return decir(npc, player, h, "Vigilia nació alrededor de esta luz. Yo solo la mantengo encendida, y cada invierno cuesta más. Pregúntame por la {linterna}, si quieres, o por los {fuegos}.")
			end
			return false
		end,
	}),
	-- Maestro de clase: reinicia los talentos por oro (server/scripts/talentos/talentos.lua). Dos pasos: «olvidar» y «sí».
	-- También enseña los hechizos de clase de nivel 15-100 (clases/maestro.lua; precios en clases/maestro_precios.lua):
	-- Al decir «hechizos» (botón de la ventana del NPC; no al saludar, 26-oct) abre la ventana de entrenador (opcode 125, clases/maestro.lua); por texto,
	-- «aprender <nombre>» lo ofrece y «sí» lo compra. Esos textos ya vienen en cp1252.
	crear({
		nombre = "Corvo", descripcion = "Corvo, maestro de clase del templo", pos = Position(1502, 1382, 7),
		outfit = { lookType = 130, lookHead = 95, lookBody = 94, lookLegs = 95, lookFeet = 115, lookAddons = 1 },
		voz = "Cada camino se puede desandar. Tiene su precio.",
		saludo = "Hola, |PLAYERNAME|. Conozco los caminos de cada clase. Te enseño {hechizos} de tu clase y puedo ayudarte a {olvidar} tus {talentos}.",
		adios = "Que tu camino sea el bueno.",
		alQuitar = function(npc, player)
			Maestro.cerrarVentana(player)
		end,
		responder = function(npc, player, msg, h)
			if msg:find("talento") then
				return decir(npc, player, h, "A nivel 10 tu clase se divide en ramas: abre la ventana de talentos con la N. Si te equivocas, aquí se olvida, por oro.")
			elseif msg:find("olvid") or msg:find("reinici") then
				if not Talentos.espec(player) then
					return decir(npc, player, h, "Aún no has elegido camino. No hay nada que olvidar.")
				end
				pendientes[player:getId()] = "reiniciar"
				return decir(npc, player, h, ("Olvidarás tu rama y tus puntos, y elegirás de nuevo. Te costará %d de oro (encima o en el banco). ¿Lo hago? Di {sí}.")
					:format(Talentos.precioReinicio(player)))
			elseif Maestro.buscar(player, msg) then -- «aprender grito de guerra» (las palabras del hechizo solas lo lanzan)
				local e = Maestro.buscar(player, msg)
				local texto, espera = Maestro.ofrecer(player, e)
				pendientes[player:getId()] = espera and e or nil
				h:say(texto, npc, player)
				return true
			elseif msg:find("hechiz") or msg:find("aprend") or msg:find("ensen") then
				if Maestro.ventana(player, npc) then
					return decir(npc, player, h, "Elige en la lista lo que quieras aprender. También puedes decir {aprender} y el nombre.")
				end
				h:say(Maestro.texto(player), npc, player)
				return true
			elseif (msg == "si" or msg == "sí") and type(pendientes[player:getId()]) == "table" then
				local e = pendientes[player:getId()]
				pendientes[player:getId()] = nil
				local _, texto = Maestro.ensenar(player, e)
				h:say(texto, npc, player)
				return true
			elseif (msg == "si" or msg == "sí") and pendientes[player:getId()] then
				pendientes[player:getId()] = nil
				local ok, r = Talentos.reiniciar(player)
				if not ok then
					return decir(npc, player, h, r)
				end
				player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
				return decir(npc, player, h, ("Hecho, %d de oro. Tu camino vuelve a estar abierto: elígelo en la ventana de talentos (N)."):format(r))
			end
			return false
		end,
	}),
	-- Establo, a la entrada del Arrabal del Molino junto al camino (monturas/monturas.lua): vende las monturas básicas
	crear({
		nombre = "Gaspar", descripcion = "Gaspar, el caballerizo", pos = Position(1399, 1404, 7),
		outfit = { lookType = 128, lookHead = 78, lookBody = 59, lookLegs = 58, lookFeet = 95 },
		voz = "¡Caballos sanos y un burro con paciencia! A 20 pasos de aquí ya irás más rápido.",
		saludo = "Buenas, |PLAYERNAME|. ¿Buscas un {caballo} o un {burro}? También te explico cómo {montar}.",
		adios = "Que el camino te sea corto.",
		responder = function(npc, player, msg, h)
			local B = Monturas and Monturas.BASICAS
			if not B then
				return false
			end
			local clave = msg:find("alquiler") and "alquiler" or msg:find("tordo") and "tordo"
				or msg:find("castan") and "castano" or msg:find("burro") and "burro"
			if clave then
				establo[player:getId()] = clave
				return decir(npc, player, h, ("¿Te llevas el %s por %d de oro (encima o en el banco)? Di {sí}."):format(B[clave].nombre, B[clave].precio))
			elseif msg:find("caballo") then
				return decir(npc, player, h, ("Tengo el de {alquiler}, el {tordo} y el {castaño}, a %d de oro cada uno. Y un {burro} por %d, si no tienes prisa.")
					:format(B.alquiler.precio, B.burro.precio))
			elseif msg:find("montar") or msg:find("montura") then
				return decir(npc, player, h, ("Desde nivel %d. Usa la habilidad Montar y quédate quieto un momento: si te mueves o te golpean, se espanta. Montado vas más rápido, pero no puedes pelear: para atacar, baja con la misma habilidad.")
					:format(Monturas.NIVEL_BASICA))
			elseif msg == "si" and establo[player:getId()] then
				local m = B[establo[player:getId()]]
				establo[player:getId()] = nil
				local puede, porque = Monturas.razaPuede(player)
				if not puede then -- monturas solo para humanos (monturas/monturas.lua)
					return decir(npc, player, h, porque)
				end
				if player:getLevel() < Monturas.NIVEL_BASICA then
					return decir(npc, player, h, ("Vuelve cuando seas nivel %d: mis animales no cargan novatos."):format(Monturas.NIVEL_BASICA))
				end
				if player:hasMount(m.id) then
					return decir(npc, player, h, "Ese ya es tuyo. Llámalo con la habilidad Montar.")
				end
				if not player:removeMoneyBank(m.precio) then
					return decir(npc, player, h, ("No te alcanza: son %d de oro."):format(m.precio))
				end
				Monturas.dar(player, m.id)
				player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
				return decir(npc, player, h, ("Es tuyo: un %s. Llámalo con la habilidad Montar; te la dejé en la barra."):format(m.nombre))
			elseif msg == "no" then
				establo[player:getId()] = nil
				return decir(npc, player, h, "Como quieras. Aquí estaré.")
			end
			return false
		end,
	}),
	-- Aldea del Molino, a medio camino del Bosque del Tuerto (rehacer_vigilia.mts)
	crear({
		nombre = "Aldo", descripcion = "Aldo, el posadero del Molino", pos = Position(1386, 1379, 7),
		outfit = { lookType = 128, lookHead = 58, lookBody = 77, lookLegs = 76, lookFeet = 115 },
		voz = "Sopa caliente para quien vuelve del bosque.",
		saludo = "Bienvenido a la posada, |PLAYERNAME|. ¿Quieres {comerciar} algo de comer, saber del {bosque}, oír un {rumor} o hacer de la posada tu {hogar}?",
		adios = "Cuídate de los lobos.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = cp("jamón"), clientId = 3582, buy = 8 },
			{ itemName = cp("poción de vida pequeña"), clientId = 7876, buy = 30 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("bosque") then
				return decir(npc, player, h, "Al oeste, pasando la Torre del Linde. Lobos en la entrada, bandidos más adentro y, al fondo, la Fortaleza de los Bandidos. No vayas solo a la fortaleza.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumorDelDia(RUMORES_ALDO, 2))
			end
			return posadero(npc, player, msg, h)
		end,
	}),
	crear({
		nombre = "Mirta", descripcion = "Mirta, la buhonera", pos = Position(1403, 1387, 7),
		outfit = { lookType = 136, lookHead = 95, lookBody = 113, lookLegs = 96, lookFeet = 115 },
		voz = "¡Flechas, cuerda y pociones antes del bosque!",
		saludo = "¡Hola, |PLAYERNAME|! Lo justo para el camino. ¿Quieres {comerciar}?",
		adios = "¡Buena caza!",
		tienda = {
			{ itemName = cp("poción de vida pequeña"), clientId = 7876, buy = 28 },
			{ itemName = cp("poción de maná"), clientId = 268, buy = 65 },
			{ itemName = "flecha", clientId = 3447, buy = 4 },
			{ itemName = "cuerda", clientId = 3003, buy = 45 },
			{ itemName = "cuero", clientId = 5878, sell = 2 },
			{ itemName = "carne", clientId = 3577, sell = 1 },
		},
	}),
	-- Torre del Linde (rehacer_vigilia.mts, TORRE_LINDE 1313-1317 × 1386-1390): da la cadena del Bosque (misiones/)
	crear({
		nombre = "Edda", descripcion = "Edda, la vigía del linde", pos = Position(1319, 1389, 7),
		outfit = { lookType = 137, lookHead = 78, lookBody = 59, lookLegs = 59, lookFeet = 95 },
		voz = "Nada se mueve en ese bosque sin que yo lo vea.",
		saludo = "Alto, |PLAYERNAME|. Más allá empieza el Bosque del Tuerto. ¿Quieres saber del {bosque} o del {tuerto}?",
		adios = "Mantén los ojos abiertos.",
		responder = function(npc, player, msg, h)
			if msg:find("bosque") then
				return decir(npc, player, h, "Lobos en la entrada, furtivos con sus perros al sur y una cueva de contrabandistas al noroeste, bajo la colina.")
			elseif msg:find("tuerto") then
				return decir(npc, player, h, "Varg el Tuerto. Se hizo fuerte en la vieja fortaleza, al final del camino del oeste. No vayas solo.")
			end
			return false
		end,
	}),
	-- Paso del Norte: Brunna da la misión que abre el derrumbe (misiones/datos_tierras_altas.lua, paso_norte.lua)
	crear({
		nombre = "Brunna", descripcion = "Brunna, la zapadora del Barrio de los Oficios", pos = Position(1488, 1342, 7),
		outfit = { lookType = 136, lookHead = 115, lookBody = 76, lookLegs = 58, lookFeet = 115 },
		voz = "Un poco de pólvora y paciencia: así se abren las montañas.",
		saludo = "¿Qué hay, |PLAYERNAME|? Si es por el {paso}, el {derrumbe} sigue ahí.",
		adios = "Y no fumes cerca de mi pólvora.",
		responder = function(npc, player, msg, h)
			if msg:find("paso") or msg:find("derrumbe") then
				if PasoNorte and PasoNorte.abierto(player) then
					return decir(npc, player, h, "Para ti el paso está abierto: la Cornisa sube por el monte y la Lengua de Roca cruza el estrecho hasta Fuerte Brasa.")
				end
				return decir(npc, player, h, "El Paso del Norte se vino abajo hace años. Detrás están las Tierras Altas. Con pólvora y azufre lo vuelo, pero solo trabajo para quien Edda me mande.")
			end
			return false
		end,
	}),
	-- Colonos del Rastrojo (Calzada Vieja, calzada_rastrojo.mts; posiciones también en calzada/plano.lua): Brígida da la
	-- cadena «Tierra nueva» (misiones/datos_calzada.lua), Tadeo vende comida.
	crear({
		nombre = "Brigida", descripcion = "Brígida, la que manda en el campamento del Rastrojo", pos = Position(1451, 1593, 7),
		outfit = { lookType = 136, lookHead = 78, lookBody = 58, lookLegs = 96, lookFeet = 115 },
		voz = "Seis surcos. Con seis surcos pasamos el invierno.",
		saludo = "Bienvenido al Rastrojo, |PLAYERNAME|. Somos {colonos}: venimos a hacer {tierra} donde nadie la quería.",
		adios = "Mira dónde pisas, que ahí va el trigo.",
		responder = function(npc, player, msg, h)
			if msg:find("colono") or msg:find("rastrojo") then
				return decir(npc, player, h, "Doce familias salimos de Vigilia con un carro y un arado. Llegamos cinco. El resto se volvió al ver el bosque.")
			elseif msg:find("tierra") or msg:find("trigo") or msg:find("siembra") then
				return decir(npc, player, h, "La tierra es buena, mejor que la de la costa. Lo malo son los jabalíes, el pozo seco y los de la {montaña}.")
			elseif msg:find("monta") or msg:find("lomo") or msg:find("arado") or msg:find("desertor") then
				return decir(npc, player, h, "Arriba de El Lomo acampan unos soldados sin bandera. Una noche bajaron y se llevaron nuestro arado. No volvieron a bajar.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Tadeo", descripcion = "Tadeo, labrador del Rastrojo", pos = Position(1454, 1599, 7),
		outfit = { lookType = 128, lookHead = 0, lookBody = 58, lookLegs = 59, lookFeet = 115, lookAddons = 0 },
		voz = "El pozo da arena. Arena no se bebe.",
		saludo = "¿Hambre, |PLAYERNAME|? Tengo pan y lo que da el {campo}. Pide si quieres {comprar}.",
		adios = "Que llueva, que falta hace.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = cp("jamón"), clientId = 3582, buy = 8 },
			{ itemName = "manzana", clientId = 3585, buy = 3 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("campo") or msg:find("pozo") or msg:find("agua") then
				return decir(npc, player, h, "Cavamos el pozo y salió arena. El agua buena está en el arroyo de El Lomo, al sur, pasado el puente. Lejos para un viejo.")
			end
			return false
		end,
	}),
	-- Calzada Vieja (d): los Sin Bandera (cima de El Lomo, piso 5) y la Guardia que los busca (calzada, al sur del puente).
	-- Cadena «Sin bandera» con dos finales (misiones/datos_calzada.lua); posiciones: calzada/bandera.lua.
	crear({
		nombre = "Odila", descripcion = "Odila, que fue cabo de la Guardia de la Brasa", pos = Position(1359, 1745, 5),
		outfit = { lookType = 139, lookHead = 95, lookBody = 114, lookLegs = 114, lookFeet = 95, lookAddons = 0 },
		voz = "Aquí arriba se ve venir a cualquiera. Por eso estamos aquí.",
		saludo = "Despacio, |PLAYERNAME|. Esto es un campamento, no una taberna. Somos {desertores}, si tienes que saberlo.",
		adios = "Si bajas, no digas que nos has visto.",
		responder = function(npc, player, msg, h)
			if msg:find("desertor") or msg:find("bandera") or msg:find("guardia") then
				return decir(npc, player, h, "Nos mandaron a quemar un pueblo de la costa porque no pagaba el diezmo del Faro. Doce dijimos que no. Desde entonces no tenemos bandera.")
			elseif msg:find("arado") or msg:find("colono") then
				return decir(npc, player, h, "Sí, lo tenemos. Sin él no pueden sembrar y sin sembrar se van. Si se van, nadie sube al Lomo a buscarnos. Ya lo sé: no está bien.")
			elseif msg:find("ferro") or msg:find("sargento") then
				return decir(npc, player, h, "Ferro. Me enseñó a sostener una lanza. Ahora me buscaría con veinte.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ferro", descripcion = "el sargento Ferro, de la Guardia de la Brasa", pos = Position(1407, 1702, 7),
		outfit = { lookType = 131, lookHead = 95, lookBody = 94, lookLegs = 94, lookFeet = 95, lookAddons = 0 },
		voz = "Desertores. Doce. Una mujer al mando. Si los ves, avisa.",
		saludo = "Alto, |PLAYERNAME|. La Guardia de la Brasa busca a unos {desertores}. Dicen que andan por El Lomo.",
		adios = "La Brasa no olvida.",
		responder = function(npc, player, msg, h)
			if msg:find("desertor") or msg:find("lomo") or msg:find("odila") then
				return decir(npc, player, h, "Odila y once más. Dejaron sus puestos en la costa. La ley es la ley: quien deja la Brasa responde ante la Brasa.")
			end
			return false
		end,
	}),
	-- Calzada Vieja (e): la cartógrafa de la Liga del Puerto (boca este de la Galería del Turbal) y su ayudante, perdido en
	-- las Charcas (piso 8). Cadena «El mapa del Turbal» (misiones/datos_calzada.lua); posiciones: calzada/cartografa.lua.
	crear({
		nombre = "Maela", descripcion = "Maela, cartógrafa de la Liga del Puerto", pos = Position(1483, 1759, 7),
		outfit = { lookType = 137, lookHead = 115, lookBody = 86, lookLegs = 114, lookFeet = 115, lookAddons = 0 },
		voz = "Una cueva sin mapa es una trampa. Con mapa, es un camino.",
		saludo = "Hola, |PLAYERNAME|. Soy cartógrafa de la {Liga} del Puerto. Esta {cueva} pasa por debajo de la calzada entera.",
		adios = "Si bajas, cuenta los pasos.",
		responder = function(npc, player, msg, h)
			if msg:find("liga") or msg:find("puerto") then
				return decir(npc, player, h, "La Liga paga por caminos seguros. Si la Galería une las dos laderas de El Lomo, las caravanas se ahorran medio día.")
			elseif msg:find("cueva") or msg:find("galer") or msg:find("turbal") then
				return decir(npc, player, h, "La Galería del Turbal. Arañas, sapos y murciélagos en el primer piso. Abajo hay algo más grande: lo llaman la {Madre}.")
			elseif msg:find("madre") then
				return decir(npc, player, h, "Una araña del tamaño de un carro. Teje en la hondonada del piso de abajo. Mi ayudante bajó a medirla y no ha vuelto.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Iker", descripcion = "Iker, el ayudante de la cartógrafa", pos = Position(1352, 1712, 8),
		outfit = { lookType = 128, lookHead = 78, lookBody = 86, lookLegs = 58, lookFeet = 115, lookAddons = 0 },
		voz = "Treinta y dos pasos... no, treinta y tres...",
		saludo = "¡Por fin alguien! Me perdí siguiendo el agua de las {charcas}. Dile a Maela que estoy vivo.",
		adios = "Y no pises el musgo de la grieta: abajo hay un hueco.",
		responder = function(npc, player, msg, h)
			if msg:find("charca") or msg:find("agua") then
				return decir(npc, player, h, "El agua baja por una grieta hacia la hondonada. Ahí abajo vi a la Madre. Y detrás de ella, otra grieta más estrecha, con algo que brilla.")
			end
			return false
		end,
	}),
	-- Calzada Vieja (f): los Libres de Hondahierro, orcos escapados de la mina camino de Candela Baja (campamento junto al
	-- Lago Gris) y Urak, atrapado en la Sala del Turbal. No hablan nuestro idioma: todo son gestos. Cadena «Sin cadenas».
	crear({
		nombre = "Tarn", descripcion = "un orco grande con marcas de grilletes en las muñecas", pos = Position(1482, 1882, 7),
		outfit = { lookType = 7 },
		voz = "Hrrm. Krag dar.",
		saludo = "*El orco grande te mira de arriba abajo, levanta la mano abierta y luego se toca el pecho: no quiere pelea.*",
		adios = "*Tarn asiente una vez y vuelve a mirar el lago.*",
		responder = function(npc, player, msg, h)
			if msg:find("hondahierro") or msg:find("mina") or msg:find("grillete") then
				return decir(npc, player, h, "*Tarn se frota las muñecas, escupe al suelo y señala al norte, muy lejos. Luego apunta al este y hace como que camina.*")
			elseif msg:find("candela") then
				return decir(npc, player, h, "*Al oír el nombre, Tarn sonríe por primera vez y se golpea el pecho dos veces.*")
			end
			return decir(npc, player, h, "*Tarn ladea la cabeza. No te entiende, pero te señala la hoguera: puedes quedarte.*")
		end,
	}),
	crear({
		nombre = "Urak", descripcion = "un orco joven enredado en telarañas", pos = Position(1437, 1758, 8),
		outfit = { lookType = 5 },
		voz = "Hrm... hrm...",
		saludo = "*El orco joven forcejea con las telarañas. Al verte deja de moverse, asustado, y luego te tiende las manos atadas.*",
		adios = "*Urak se frota las muñecas y mira hacia la boca este de la cueva.*",
	}),
	-- Tierras Altas (e): Aldra, la pastora del collado, al pie sur del Macizo del Rompehielo (misiones/datos_pastores.lua).
	crear({
		nombre = "Aldra", descripcion = "Aldra, la pastora del collado", pos = Position(1430, 1146, 7),
		outfit = { lookType = 136, lookHead = 78, lookBody = 39, lookLegs = 57, lookFeet = 115, lookAddons = 0 },
		voz = "Diecinueve... veinte... no, faltan cuatro. Otra vez.",
		saludo = "Cuidado con la portilla, que el corral está vacío. Bueno, casi. Si buscas a mis {cabras}, ya somos dos.",
		adios = "Si ves pelo blanco entre las piedras, avísame.",
		responder = function(npc, player, msg, h)
			if msg:find("cabra") or msg:find("rebano") then
				return decir(npc, player, h, "Con la ventisca se suben al macizo. Siempre al macizo. Les gusta sufrir.")
			elseif msg:find("senal") or msg:find("rompehielo") or msg:find("macizo") then
				return decir(npc, player, h, "Arriba del todo hay un brasero, la {señal}. Mi hermano la encendía cada invierno. Cuando arde, la ventisca se calma: no me preguntes por qué.")
			elseif msg:find("rio") or msg:find("deshielo") then
				return decir(npc, player, h, "El río nace aquí mismo, del hielo del macizo. Baja hasta el molino viejo y luego al mar.")
			end
			return false
		end,
	}),
	-- Bosque del Tuerto (d): el capataz de los leñadores del arroyo (bosque/lenadores.lua).
	crear({
		nombre = "Abel", descripcion = "Abel, capataz de los leñadores del arroyo", pos = Position(1290, 1371, 7),
		outfit = { lookType = 128, lookHead = 78, lookBody = 59, lookLegs = 59, lookFeet = 115, lookAddons = 0 },
		voz = "Un hacha afilada vale más que dos brazos fuertes.",
		saludo = "Hola, |PLAYERNAME|. Aquí cortamos la {leña} de toda la Aldea. Si te sobran fuerzas, hay trabajo.",
		adios = "Mira por dónde caen los árboles.",
		responder = function(npc, player, msg, h)
			if msg:find("leña") or msg:find("lena") or msg:find("madera") then
				return decir(npc, player, h, "Roble del linde y pino de la loma. Lo bajamos en carro por el camino, cruzando el puente. Cuando el carro no se atasca, claro.")
			end
			return false
		end,
	}),
	-- Maestro de oficios de los Talleres (30-oct, profesión única: crafteo/crafteo.lua). Cambia la profesión por oro y
	-- con ella se pierde todo el nivel de la anterior; la ventana (opcode 103 «P|cambiar») confirma la elección.
	crear({
		nombre = "Telmo", descripcion = "Telmo, el maestro de oficios del Barrio de los Oficios", pos = Position(1484, 1345, 7),
		outfit = { lookType = 128, lookHead = 58, lookBody = 76, lookLegs = 58, lookFeet = 95, lookAddons = 0 },
		voz = "Un oficio se aprende en años y se olvida en un día. Piénsalo bien.",
		saludo = "Hola, |PLAYERNAME|. Cada uno ejerce un {oficio}: herrería, alquimia, carpintería o sastrería. La cocina es de todos. ¿Quieres {cambiar} el tuyo?",
		adios = "Que no se te enfríe la fragua.",
		alQuitar = function(npc, player)
			if Crafteo and Crafteo.cancelarCambio then Crafteo.cancelarCambio(player) end
		end,
		responder = function(npc, player, msg, h)
			if not (Crafteo and Crafteo.ofrecerCambio) then
				return false
			end
			if msg:find("cambi") or msg:find("profesi") then
				Crafteo.ofrecerCambio(player)
				local suya = Crafteo.profesion(player)
				if not suya then
					return decir(npc, player, h, "Aún no ejerces ninguno. Elige en la ventana: la primera elección no cuesta nada.")
				end
				return decir(npc, player, h, ("Elige el nuevo en la ventana. Te cuesta %d de oro y olvidas todo lo que sabes del tuyo: empiezas en el nivel 1."):format(Crafteo.PRECIO_CAMBIO))
			elseif msg:find("oficio") then
				return decir(npc, player, h, "Un oficio por cabeza: lo que no fabriques tú, cómpralo a quien lo fabrica, por correo, en mano o en las tiendas de la plaza. Si te equivocaste, lo puedes {cambiar}.")
			end
			return false
		end,
	}),
	-- Joyera del Barrio de los Oficios (3-nov, equipo/gemas.lua): quita gemas de lo que llevas puesto, por oro según la
	-- rareza y con un 20 % de que se rompa. Incrustar no la necesita: se usa la gema sobre la pieza.
	crear({
		nombre = "Ilda", descripcion = "Ilda, la joyera del Barrio de los Oficios", pos = Position(1487, 1345, 7),
		outfit = { lookType = 136, lookHead = 78, lookBody = 94, lookLegs = 79, lookFeet = 114, lookAddons = 0 },
		voz = "Una gema bien incrustada vale más que una espada nueva.",
		saludo = "Hola, |PLAYERNAME|. Incrustar no cuesta nada: usa la gema sobre la pieza o suéltala en su hueco. Yo {quito} gemas de lo que llevas puesto, pero a veces se rompen.",
		adios = "Cuida esas piedras.",
		alQuitar = function(npc, player) joyera[player:getId()] = nil end,
		responder = function(npc, player, msg, h)
			if not Gemas then return false end
			local pid, estado = player:getId(), joyera[player:getId()]
			if msg:find("quit") or msg:find("gema") then
				local l = Gemas.listaPuesta(player)
				if #l == 0 then
					joyera[pid] = nil
					return decir(npc, player, h, "No llevas ninguna gema puesta. Las piezas que llevas en la mochila, póntelas primero.")
				end
				local partes = {}
				for i, e in ipairs(l) do
					local _, r = Gemas.de(e.id)
					partes[#partes + 1] = ("{%d}: %s en %s (%d de oro)"):format(i, Gemas.nombre(e.id), e.pieza, Gemas.PRECIO_QUITAR[r])
				end
				joyera[pid] = { lista = l }
				return decir(npc, player, h, table.concat(partes, "; ") .. ". ¿Cuál quito? Dime el número.")
			end
			local n = tonumber(msg:match("^%s*(%d+)"))
			if estado and estado.lista and n then
				local e = estado.lista[n]
				if not e then return decir(npc, player, h, "No tengo ese número. Dime uno de la lista.") end
				local _, r = Gemas.de(e.id)
				estado.elegida = e
				return decir(npc, player, h, ("Quitar %s cuesta %d de oro y hay un %d %% de que se rompa. ¿{Sí}?"):format(Gemas.nombre(e.id), Gemas.PRECIO_QUITAR[r], Gemas.ROMPER))
			end
			if estado and estado.elegida and (msg:find("^%s*si") or msg:find("^%s*yes")) then
				local ok, x = Gemas.quitar(player, estado.elegida)
				joyera[pid] = nil
				if not ok then return decir(npc, player, h, x) end
				return decir(npc, player, h, x and "Lo siento... se ha partido al sacarla. Así es este oficio." or "Aquí la tienes, entera. Te la dejo en la mochila.")
			end
			return false
		end,
	}),
	-- Coliseo de Vigilia (Campo de Armas, al oeste del arroyo; generar_vigilia_barrios.mts): la maestra de armas abre la
	-- ventana de la cola PvP (pvp/cola.lua, opcode 133). Las partidas siguen siendo instancias (pvp/arena.lua).
	crear({
		nombre = "Dagna", descripcion = "Dagna, la maestra del Coliseo", pos = Position(1395, 1348, 7),
		outfit = { lookType = 139, lookHead = 95, lookBody = 113, lookLegs = 95, lookFeet = 113, lookAddons = 0 },
		voz = "¡Arena limpia y gradas llenas! Quien quiera sangre, que se apunte.",
		saludo = "Bienvenido al Coliseo, |PLAYERNAME|. ¿Quieres entrar en la {cola} de las {arenas}?",
		adios = "Que la ceniza no te ahogue.",
		responder = function(npc, player, msg, h)
			if msg:find("cola") or msg:find("arena") or msg:find("pvp") or msg:find("apunt") then
				if Pvp and Pvp.enviarEstado then
					Pvp.enviarEstado(player)
					return decir(npc, player, h, "Ahí tienes la ventana: elige modo y te aviso cuando haya rivales.")
				end
				return decir(npc, player, h, "Hoy no hay arenas abiertas.")
			end
			return false
		end,
	}),
	-- Tierras Altas: se crean solo si su casilla existe (antes de publicar el mapa no hay casilla y no se crean)
	crear({
		nombre = "Hilde", descripcion = "Hilde, la posadera de Fuerte Brasa", pos = Position(1485, 1216, 7), tierrasAltas = true,
		outfit = { lookType = 136, lookHead = 97, lookBody = 94, lookLegs = 114, lookFeet = 115 },
		voz = "Sopa caliente y una manta: lo único que no falta en el fuerte.",
		saludo = "Bienvenido a Fuerte Brasa, |PLAYERNAME|. ¿Quieres {comerciar}, saber del {fuerte}, oír un {rumor} o hacer de la posada tu {hogar}?",
		adios = "Que no te pille la ventisca.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = cp("jamón"), clientId = 3582, buy = 8 },
			{ itemName = cp("poción de vida pequeña"), clientId = 7876, buy = 30 },
			{ itemName = cp("poción de maná"), clientId = 268, buy = 65 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("fuerte") then
				return decir(npc, player, h, "La capitana Ilse levantó la empalizada cuando los orcos bajaron del desfiladero. Desde entonces, aquí nadie duerme del todo.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumorDelDia(RUMORES_HILDE, 4))
			end
			return posadero(npc, player, msg, h)
		end,
	}),
	crear({
		nombre = "Ilse", descripcion = "la capitana Ilse, de Fuerte Brasa", pos = Position(1505, 1223, 7), tierrasAltas = true,
		outfit = { lookType = 142, lookHead = 95, lookBody = 114, lookLegs = 114, lookFeet = 95, lookAddons = 1 },
		voz = "Ojos en el desfiladero. Siempre.",
		saludo = "Capitana Ilse. Si vienes a ayudar, |PLAYERNAME|, pregunta por los {colmillos} o por la {mina}.",
		adios = "Mantén la espada afilada.",
		responder = function(npc, player, msg, h)
			if msg:find("colmillo") then
				return decir(npc, player, h, "El clan de los Colmillos baja por el desfiladero, al norte. Cada campamento está más hondo y mejor armado que el anterior.")
			elseif msg:find("mina") then
				return decir(npc, player, h, "Hondahierro era nuestra mina. Ahora es de Gorruk Rompehielos. Dunmar, el último minero, acampa delante de la boca.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Torvald", descripcion = "Torvald, el herrero del fuerte", pos = Position(1484, 1234, 7), tierrasAltas = true,
		outfit = { lookType = 131, lookHead = 78, lookBody = 76, lookLegs = 76, lookFeet = 115 },
		voz = "Hierro orco: malo para espadas, bueno para herraduras.",
		saludo = "Hola, |PLAYERNAME|. Herramientas y algo de {comerciar}. Compro mineral y hierro.",
		adios = "Que el hierro te sea fiel.",
		tienda = {
			{ itemName = "cuerda", clientId = 3003, buy = 45 },
			{ itemName = "pala", clientId = 3457, buy = 40 },
			{ itemName = "pico", clientId = 3456, buy = 50 },
			{ itemName = "mineral", clientId = 5880, sell = 3 },
			{ itemName = "trozo de hierro", clientId = 3110, sell = 15 },
			{ itemName = "diente de orco", clientId = 10196, sell = 12 },
		},
	}),
	crear({
		nombre = "Greta", descripcion = "Greta, la proveedora del fuerte", pos = Position(1506, 1234, 7), tierrasAltas = true,
		outfit = { lookType = 136, lookHead = 79, lookBody = 63, lookLegs = 58, lookFeet = 95 },
		voz = "Flechas, pan y pociones. Lo demás, que lo traiga el deshielo.",
		saludo = "¡Buenas, |PLAYERNAME|! ¿Quieres {comerciar}? También compro pieles y patas.",
		adios = "Abrígate.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = cp("poción de vida pequeña"), clientId = 7876, buy = 30 },
			{ itemName = cp("poción de maná"), clientId = 268, buy = 65 },
			{ itemName = "flecha", clientId = 3447, buy = 4 },
			{ itemName = "cuero", clientId = 5878, sell = 2 },
			{ itemName = "carne", clientId = 3577, sell = 1 },
			{ itemName = "pata de lobo", clientId = 5897, sell = 10 },
			{ itemName = "pata de oso", clientId = 5896, sell = 15 },
		},
	}),
	crear({
		nombre = "Osk", descripcion = "Osk, el trampero del Pinar Blanco", pos = Position(1429, 1199, 7), tierrasAltas = true,
		outfit = { lookType = 129, lookHead = 78, lookBody = 59, lookLegs = 59, lookFeet = 95, lookAddons = 1 },
		voz = "En la nieve, las huellas no mienten.",
		saludo = "Shh. Habla bajo, |PLAYERNAME|, que espantas a los lobos. ¿Quieres saber del {pinar} o de las {cumbres}?",
		adios = "Pisa donde pisa el lobo.",
		responder = function(npc, player, msg, h)
			if msg:find("pinar") then
				return decir(npc, player, h, "Lobos invernales en manada y osos pardos que no duermen en invierno. Todo el Pinar Blanco es suyo hasta la costa.")
			elseif msg:find("cumbre") then
				return decir(npc, player, h, "Al noroeste, nieve hasta la rodilla y trolls de escarcha. Y en la hondonada, Garra Blanca: un oso del tamaño de una casa.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Dunmar", descripcion = "Dunmar, el último minero de Hondahierro", pos = Position(1562, 1186, 7), tierrasAltas = true,
		outfit = { lookType = 160, lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0 },
		voz = "Treinta años picando esa montaña. No se la voy a dejar a un orco.",
		saludo = "¿Otro valiente, |PLAYERNAME|? Pregunta por la {mina} o por {gorruk}.",
		adios = "Si bajas, mira siempre al techo.",
		responder = function(npc, player, msg, h)
			if msg:find("mina") then
				return decir(npc, player, h, "Tres pisos de galerías. Arriba, orcos mineros y escarabajos; más abajo, gólems que despertaron con tanto golpe.")
			elseif msg:find("gorruk") then
				return decir(npc, player, h, "Gorruk Rompehielos se sentó en el salón del fondo como si fuera un rey. Para llegar a él hace falta un grupo entero.")
			end
			return false
		end,
	}),

	-- Etapa B (cierre, 23-oct): las dos misiones memorables (misiones/datos_secundarias.lua) y el Guía de las Tierras
	-- Grises (B7). Casillas elegidas por cerrar_etapa_b.mts (construccion.json → etapa_b_cierre.npc).
	crear({
		nombre = "Nela", descripcion = "Nela, la hija del molinero", pos = Position(1398, 1394, 7),
		outfit = { lookType = 136, lookHead = 78, lookBody = 86, lookLegs = 96, lookFeet = 115 },
		voz = "¡Bruma! ¡Brumaaa! ...¿Alguien ha visto a mi perra?",
		saludo = "Hola, |PLAYERNAME|. ¿Vienes del {bosque}? ¿Has visto a {Bruma}?",
		adios = "Si la ves, dile que la estoy esperando.",
		responder = function(npc, player, msg, h)
			if msg:find("bruma") or msg:find("perr") then
				return decir(npc, player, h, "Es negra, con una mancha blanca en el ojo izquierdo. Si le silbas dos veces, viene. Bueno... venía.")
			elseif msg:find("bosque") then
				return decir(npc, player, h, "Mi padre no me deja pasar de la Torre del Linde. Dice que en el bosque hay gente peor que los lobos.")
			end
			return false
		end,
	}),
	-- Escondite del primer piso de la mina (zona protegida): solo existe con el mapa de la Etapa B publicado
	crear({
		nombre = "Ugra", descripcion = "Ugra, la orca de la tiza", pos = Position(1586, 1218, 8), tierrasAltas = true,
		outfit = { lookType = 5 },
		voz = "Flecha es camino. Cruz es orco. Flecha es camino...",
		saludo = "Shh. Habla bajo, |PLAYERNAME|. Aquí no llegan, pero oyen. ¿Vienes por las {marcas} o por {Bertel}?",
		adios = "Sigue las flechas. Nunca las cruces.",
		responder = function(npc, player, msg, h)
			if msg:find("marca") or msg:find("tiza") then
				return decir(npc, player, h, "Flecha es camino seguro. Cruz es orco. Círculo es agua. Lo pinto para los que se escapan. Pocos se escapan.")
			elseif msg:find("bertel") then
				return decir(npc, player, h, "Viejo, flaco, terco. Cantaba mientras picaba, aunque le pegaran. Me enseñó a marcar caminos con un trozo de yeso. Decía que la mina era suya y del viejo de la boca. Nunca de Gorruk.")
			elseif msg:find("gorruk") or msg:find("colmillo") then
				return decir(npc, player, h, "Gorruk no es mi jefe. Gorruk vende hierro a hombres de fuera, que pagan con armas. Los Colmillos pican, Gorruk cobra. Los que no pican, a las celdas.")
			end
			return false
		end,
	}),
	-- Guía del Campamento de las Tierras Grises (B7; diseño de la fase 3): explica por qué se vuelve a la ceniza. Canon
	-- §3/§5: la Noche de las Cenizas y los ocho fuegos son cuento de viejos para ella; la ceniza no es hollín. Nada del Pozo.
	crear({
		nombre = "Marga", descripcion = "Marga, la guía del Campamento", pos = Position(1046, 1002, 7),
		outfit = { lookType = 137, lookHead = 0, lookBody = 114, lookLegs = 114, lookFeet = 95 },
		voz = "Nadie entra en lo gris sin mirar atrás dos veces.",
		saludo = "Bienvenido al Campamento, |PLAYERNAME|. Soy la guía. Pregunta por las {tierras} grises, la {ceniza}, la {noche} en que todo cambió, el {coloso} o los {contratos}.",
		adios = "Vuelve antes de que se te olvide el camino.",
		responder = function(npc, player, msg, h)
			if msg:find("tierra") or msg:find("gris") then
				return decir(npc, player, h, "Antes eran campos de labor, aldeas y molinos del viejo reino. Hoy no crece nada y nadie vive ahí. Pero lo que quedó no se pudre: madera, hueso y mineral siguen ahí como el primer día. Por eso venimos.")
			elseif msg:find("ceniza") then
				return decir(npc, player, h, "No es hollín: no mancha, no arde y no huele a nada. A veces repite cosas. Pasos. Una voz que llama a alguien. Los esqueletos que la cruzan eran gente, y caminan como si buscaran algo que ya no recuerdan.")
			elseif msg:find("noche") then
				return decir(npc, player, h, "La Noche de las Cenizas, la llaman los viejos. Dicen que esa noche se apagaron ocho fuegos más allá del mar y que al amanecer esto ya era gris. Yo solo sé que el faro de Vigilia es lo único que se ve encendido desde aquí.")
			elseif msg:find("coloso") then
				return decir(npc, player, h, "El Coloso de Ceniza camina cuando le da la gana. No es un monstruo como los demás: es como si la ceniza se juntara y se acordara de tener forma. No lo enfrentes sin grupo.")
			elseif msg:find("contrato") or msg:find("tablon") then
				return decir(npc, player, h, "El tablón de al lado: huesos, leña, mineral, bandidos grises. Lo que traigas allá dentro lo pierdes si caes antes de volver a una zona segura. Elige la dificultad antes de salir.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("VigiliaNpcArranque")
function arranque.onStartup()
	for _, n in ipairs(NPCS) do
		local tile = Tile(n.pos)
		if n.tierrasAltas and not (tile and tile:getGround()) then
			-- mapa de las Tierras Altas sin publicar: no se crea (sin error en el registro)
		elseif not Game.createNpc(n.nombre, n.pos) then
			logger.error("[Vigilia] no se pudo crear a {} en {}", n.nombre, n.pos:toString())
		end
	end
	return true
end
arranque:register()
