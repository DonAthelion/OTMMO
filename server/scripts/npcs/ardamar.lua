-- NPC de las Ruinas de Ardamar (región 9, vault OT-MMO/mapas/region-9/plano.md §4). Ardamar es la capital HUMANA de la
-- Regencia: Puerta Vieja, la ciudad baja viva, obedece cada día los decretos que dicta la Voz desde el Palacio; la Ciudad
-- Alta está en ruinas. Tono: una ciudad educada, limpia y asustada, que obedece por costumbre. En Puerta Vieja: Leonor
-- (posada La Corona Caída, hogar n.º 11, voz de S1), Matilde (archivera de la Cancillería, voz de la cadena), Clemente
-- (canciller: cree que el Regente vive), Ramiro (capitán de la Guardia de la Puerta), Ines (boticaria), Bernardo (armero),
-- Vera (Cartógrafos de la Última Ruta), Fabian (escribano de los sellos: cambia sellos de cera) y Rodrigo (patrón de la
-- Liga en el muelle: barco a Salmuera). Atuendos: los de jugador de Canary, PROVISIONALES hasta tener arte propio.
-- El Paso del Derrumbe (decisión 2 del plano): la compuerta de cascotes de las Escarpas entre las Mesetas y Ardamar
-- (ArdamarPlano.compuerta, actionid 45420 en el suelo) solo deja pasar con T12 de la región 8 (storage 47343). Al cruzar
-- queda la llegada a pie (47350), que abre el barco de Nuño en Salmuera (npcs/costa.lua) y el de Rodrigo aquí.
-- Posiciones: ardamar/plano.lua (ArdamarPlano, generado por construir_ardamar.mts). Se crean SOLO si su casilla existe:
-- antes de publicar el mapa no hacen nada. También: la cuerda de las Catacumbas (Osario Inundado → Coto Real).
-- El Pozo no se nombra aquí (solo el Regente, al caer); el Cónclave sí (sus Penitentes cobran «el diezmo de la luz»).

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["«"] = "\171", ["»"] = "\187" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end
local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n" }))
end

Ardamar = Ardamar or {}
Ardamar.ST_PASO = 47343      -- Mesetas.ST_ARDAMAR: T12 de la región 8 («Lo que queda de una luz») abre el Paso del Derrumbe
Ardamar.ST_LLEGADA = 47350   -- 1 = ya cruzó el Paso a pie: abre los barcos Salmuera ↔ Puerta Vieja
Ardamar.ST_NOMBRE = 47351    -- 1 = «El nombre tachado» (S1): Leonor recupera el nombre de su abuela
Ardamar.ST_UMBRAL = 47364    -- 1 = «Lo que la Voz no dijo» (T12): el rumbo al Umbral (región 10)
Ardamar.PRECIO_BARCO = 120
local AID_COMPUERTA, AID_CUERDA = 45420, 45421
local SELLO = 22723
local PIEL, COLMILLO, POLVO = 3012, 3044, 11484   -- collar de colmillos de lobo, colmillo de jabalí, polvo de hueso (Tibia: wolf tooth chain, tusk, pile of grave earth)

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
	return lista[((tonumber(os.date("%j")) or 1) + 9) % #lista + 1]
end
local function pos(nombre)
	local p = ArdamarPlano and ArdamarPlano.npc[nombre]
	return p and Position(p[1], p[2], p[3])
end
local function punto(clave)
	local p = ArdamarPlano and ArdamarPlano[clave]
	return p and Position(p[1], p[2], p[3])
end
Ardamar.punto = punto
local function ropa(tipo, cabeza, cuerpo, piernas, pies, extras)
	return { lookType = tipo, lookHead = cabeza, lookBody = cuerpo, lookLegs = piernas, lookFeet = pies, lookAddons = extras or 0 }
end

-- Barco de la Liga (decisión 3): Puerta Vieja ↔ Salmuera, solo para quien ya cruzó el Paso a pie
local function viajar(player, destino)
	if player:getStorageValue(Ardamar.ST_LLEGADA) ~= 1 then
		return "La Liga no lleva a nadie a Ardamar que no haya llegado a pie primero. Así lo quiere la Voz."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre caliente no subes a mi barco. Respira primero."
	end
	if not player:removeMoneyBank(Ardamar.PRECIO_BARCO) then
		return ("Son %d monedas. La Liga no fía, ni aquí ni en Salmuera."):format(Ardamar.PRECIO_BARCO)
	end
	player:getPosition():sendMagicEffect(CONST_ME_WATERSPLASH)
	player:teleportTo(destino)
	destino:sendMagicEffect(CONST_ME_WATERSPLASH)
	return nil
end
Ardamar.viajar = viajar

local RUMORES_LEONOR = {
	"Cada cinco minutos la Voz dicta algo. En la ciudad no la oímos: aquí dentro solo se oye la cuchara.",
	"La corona del letrero se cayó la Noche de las Cenizas. Mi abuela decía que no se cuelga lo que no se ha ganado.",
	"Las hojas de los árboles de la Campiña están rojas desde antes de que naciera mi madre. No caen. No brotan.",
	"Los de la lámpara apagada pintada en la capa no piden dinero: piden tu nombre. No se lo des.",
}

local NPCS = {
	crear({
		nombre = "Leonor", descripcion = "Leonor, la posadera de La Corona Caída",
		outfit = ropa(136, 78, 94, 58, 115),
		voz = "Guiso caliente y una cama donde no se oye la Voz.",
		saludo = "Bienvenido a La Corona Caída, |PLAYERNAME|. ¿Quieres {comerciar}, oír un {rumor}, saber de mi {abuela} o hacer de la posada tu {hogar}?",
		adios = "Que la Voz no te nombre.",
		tienda = {
			{ itemName = "pan", clientId = 3600, buy = 4 },
			{ itemName = "jamon", clientId = 3582, buy = 10 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("abuela") or msg:find("nombre") or msg:find("padron") then
				if player:getStorageValue(Ardamar.ST_NOMBRE) == 1 then
					return decir(npc, player, h, "Aurora. Se llamaba Aurora, y votó que no. Ya está otra vez en el padrón, con su letra. Gracias.")
				end
				return decir(npc, player, h, "A mi abuela la borraron del padrón por un decreto. No sé ni cómo se llamaba: aquí se dice «la de la posada». Dicen que el acta está en las Catacumbas.")
			elseif msg:find("rumor") then
				return decir(npc, player, h, rumor(RUMORES_LEONOR))
			elseif msg:find("hogar") then
				local lugar = Hogar and Hogar.fijar(player, "Leonor")
				return lugar and decir(npc, player, h, "Hecho: tu hogar es " .. lugar .. ". La Piedra de Hogar te traerá bajo la corona que no cuelga.")
			elseif msg:find("piedra") then
				if Hogar and Hogar.darPiedra(player) then
					return decir(npc, player, h, "Toma, una Piedra de Hogar nueva. Huele a hoja seca: es de aquí.")
				end
				return decir(npc, player, h, "Ya llevas una Piedra de Hogar encima.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Matilde", descripcion = "Matilde, archivera de la Cancillería",
		outfit = ropa(138, 0, 79, 79, 76),
		voz = "Lo que la Voz dicta, alguien lo copia. Lo que nadie copia, desaparece.",
		saludo = "Archivo de la Cancillería, |PLAYERNAME|. Pregunta por la {Voz}, por el {Jurado} o por la {Regencia}.",
		adios = "Si encuentras papeles, tráemelos. Sobre todo los que alguien quiso quemar.",
		responder = function(npc, player, msg, h)
			if msg:find("voz") then
				return decir(npc, player, h, "Cada cinco minutos, la Voz dicta un decreto desde el Palacio. Clemente lo copia y yo lo archivo. Llevo treinta años archivando. Nadie ha subido nunca a ver quién habla.")
			elseif msg:find("jurado") then
				return decir(npc, player, h, "La Regencia tenía un Jurado de doce. Sus actas están en las Catacumbas, bajo el mausoleo de la Campiña. Aquí no queda ni una.")
			elseif msg:find("regencia") or msg:find("regente") then
				return decir(npc, player, h, "La Regencia gobernaba cuando el rey faltaba. Edric faltó la Noche de las Cenizas y no volvió. Desde entonces, la Regencia es lo único que queda. Y la Voz.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Clemente", descripcion = "Clemente, canciller de la Regencia",
		outfit = ropa(133, 0, 87, 87, 76, 1),
		voz = "La Voz ha hablado. La Cancillería obedece.",
		saludo = "Cancillería de la Regencia, |PLAYERNAME|. Si vienes por los {decretos}, la {Voz} o el {Regente}, habla con respeto.",
		adios = "Que la Voz te encuentre obediente.",
		responder = function(npc, player, msg, h)
			if msg:find("decreto") then
				return decir(npc, player, h, "Quietud, Séquito y Luto. Tres decretos, siempre los mismos, desde hace generaciones. Dentro de la muralla no se oyen; fuera, la Guardia los hace cumplir. Cúmplelos y la Cancillería te dará su sello.")
			elseif msg:find("voz") or msg:find("regente") then
				if player:getStorageValue(Ardamar.ST_UMBRAL) == 1 then
					return decir(npc, player, h, "...He quemado los decretos de hoy. Mañana no habrá que copiar ninguno. No sé gobernar sin que me dicten. Aprenderé.")
				end
				return decir(npc, player, h, "El Regente vive en el Palacio y dicta su ley. Que nadie le haya visto en tres generaciones no significa nada. La Voz es su voz.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ramiro", descripcion = "Ramiro, capitán de la Guardia de la Puerta",
		outfit = ropa(131, 0, 87, 87, 0),
		voz = "Fuera de la muralla, la ley la pone la Voz.",
		saludo = "Cuartel de la Guardia de la Puerta, |PLAYERNAME|. Si vienes a cazar o a aprender los {decretos}, te escucho.",
		adios = "Y cuando la Voz hable, obedece. O escóndete.",
		responder = function(npc, player, msg, h)
			if msg:find("decreto") or msg:find("ley") then
				return decir(npc, player, h, "Quietud: no te muevas. Séquito: no vayas solo, o quédate junto a un pendón. Luto: no golpees. Si rompes uno, sale un Alguacil. Si cumples, te dan un sello y la Voz te ampara un rato.")
			elseif msg:find("pendon") then
				return decir(npc, player, h, "Los pendones de la Regencia están por toda la campiña y en la Colina. Junto a uno no vas solo, dice la Voz. Nueve en total.")
			elseif msg:find("alguacil") then
				return decir(npc, player, h, "Los Alguaciles salen de la nada cuando alguien rompe un decreto. No hablan. No se cansan. Pero caen como cualquiera.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Ines", descripcion = "Inés, la boticaria de Puerta Vieja",
		outfit = ropa(140, 0, 94, 94, 76),
		voz = "Para el miedo no tengo nada. Para lo demás, sí.",
		saludo = "Botica, |PLAYERNAME|. ¿Quieres {comerciar}? Compro polvo de {hueso} de las Catacumbas.",
		adios = "Que no tengas que volver por una herida.",
		tienda = {
			{ itemName = cp("antídoto"), clientId = 7644, buy = 70 },
			{ itemName = cp("gran poción de vida"), clientId = 239, buy = 190 },
			{ itemName = cp("gran poción de maná"), clientId = 238, buy = 120 },
			{ itemName = cp("poción de espíritu fuerte"), clientId = 7642, buy = 250 },
			{ itemName = "polvo de hueso", clientId = POLVO, sell = 120 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("hueso") or msg:find("urna") or msg:find("catacumba") then
				return decir(npc, player, h, "El polvo de hueso de las urnas del Jurado cierra las heridas que no quieren cerrar. No me preguntes por qué. Es lo único bueno que dejaron.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Bernardo", descripcion = "Bernardo, el armero de Puerta Vieja",
		outfit = ropa(128, 0, 114, 114, 76),
		voz = "Una flecha bien hecha no pide permiso a la Voz.",
		saludo = "Armería, |PLAYERNAME|. ¿Quieres {comerciar}? Compro collares de colmillos de {lobo} y colmillos de {jabali}.",
		adios = "Que el filo te dure.",
		tienda = {
			{ itemName = "arrow", clientId = 3447, buy = 3 },
			{ itemName = "bolt", clientId = 3446, buy = 4 },
			{ itemName = "collar de colmillos", clientId = PIEL, sell = 80 },
			{ itemName = "colmillo de jabali", clientId = COLMILLO, sell = 90 },
		},
		responder = function(npc, player, msg, h)
			if msg:find("lobo") or msg:find("collar") then
				return decir(npc, player, h, "Los lobos del Coto Real eran los perros de caza de la corte. Cuando la corte se acabó, siguieron cazando. Sin dueño.")
			elseif msg:find("jabali") or msg:find("colmillo") then
				return decir(npc, player, h, "Los jabalíes se comen lo que queda de los viñedos. Lo que queda es poco y está seco. Por eso están de tan mal humor.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Vera", descripcion = "Vera, cartógrafa de la Última Ruta",
		outfit = ropa(137, 0, 63, 63, 76),
		voz = "Cada camino que nadie pisa, un camino que se olvida.",
		saludo = "Vera, de la Última Ruta, |PLAYERNAME|. Pregunta por el {faro}, el {portulano} o el {Umbral}.",
		adios = "Apunta lo que veas. Con fecha y con rumbo.",
		responder = function(npc, player, msg, h)
			if msg:find("faro") or msg:find("cadencia") or msg:find("corona") then
				return decir(npc, player, h, "El Faro de la Corona, en la punta del espigón. Uno y cuatro: esa era su cadencia. La placa sigue dentro, junto a la lente.")
			elseif msg:find("portulano") or msg:find("hoja") then
				return decir(npc, player, h, "Nueve hojas, nueve faros. Esta sería la octava. Lope me manda las suyas desde Rocavento por el Camino de Ardamar.")
			elseif msg:find("umbral") then
				return decir(npc, player, h, "Más allá de las Mesetas, al este, dicen que hay basalto y una grieta que humea. Lope sabe más: él vigila las sendas del este.")
			end
			return false
		end,
	}),
	crear({
		nombre = "Fabian", descripcion = "Fabián, escribano de los sellos",
		outfit = ropa(129, 0, 79, 79, 76),
		voz = "Un sello de cera no es moneda. Pero se cambia.",
		saludo = "Escribanía de los Sellos, |PLAYERNAME|. Di {cambiar} y te doy oro por cada sello de cera, o {materiales} por tres.",
		adios = "Que la Voz te ampare y no te nombre.",
		responder = function(npc, player, msg, h)
			if msg:find("material") then
				if player:getItemCount(SELLO) < 3 then return decir(npc, player, h, "Tres sellos por un lote de materiales. Te faltan.") end
				player:removeItem(SELLO, 3)
				player:addItem(PIEL, 1)
				player:addItem(COLMILLO, 1)
				return decir(npc, player, h, "Un collar de colmillos de lobo y un colmillo de jabalí. Con recibo, como todo aquí.")
			elseif msg:find("cambiar") or msg:find("sello") then
				local n = player:getItemCount(SELLO)
				if n < 1 then return decir(npc, player, h, "No llevas sellos de cera. Se los gana quien cumple un decreto entero fuera de la muralla.") end
				player:removeItem(SELLO, n)
				player:addMoney(n * 50)
				return decir(npc, player, h, ("%d sellos, %d monedas. La cera vuelve a la Cancillería."):format(n, n * 50))
			end
			return false
		end,
	}),
	crear({
		nombre = "Rodrigo", descripcion = "Rodrigo, patrón de la Liga del Puerto en Puerta Vieja",
		outfit = ropa(128, 0, 86, 87, 115),
		voz = "Salmuera por mar. La Liga paga el remo.",
		saludo = "¿Barco, |PLAYERNAME|? Te llevo a {Salmuera} por " .. Ardamar.PRECIO_BARCO .. " monedas, si ya llegaste a pie. Pregunta por la {Liga} si quieres.",
		adios = "Mira el faro al zarpar. Está apagado, pero mira igual.",
		responder = function(npc, player, msg, h)
			if msg:find("salmuera") or msg:find("barco") or msg:find("viaje") then
				local d = punto("llegada_salmuera")
				local error = d and viajar(player, d) or (not d and "El barco no sale hoy.") or nil
				if error then return decir(npc, player, h, error) end
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("La barca de la Liga cruza el estrecho hacia el sur. Huele a sal y a brea: el muelle norte de Salmuera."))
				return true
			elseif msg:find("liga") then
				return decir(npc, player, h, "La Liga del Puerto tiene muelle aquí desde antes de la Noche de las Cenizas. A la Voz no le gustan los barcos: no puede dictarle nada al mar.")
			end
			return false
		end,
	}),
}

local arranque = GlobalEvent("ArdamarNpcArranque")
function arranque.onStartup()
	if not ArdamarPlano then
		return true
	end
	local creados = 0
	for _, n in ipairs(NPCS) do
		local p = pos(n.nombre)
		local tile = p and Tile(p)
		if tile and tile:getGround() then
			if Game.createNpc(n.nombre, p) then creados = creados + 1 else logger.error("[Ardamar] no se pudo crear a {} en {}", n.nombre, p:toString()) end
		end
	end
	if creados == 0 then
		return true -- mapa de Ardamar sin publicar: la compuerta tampoco existe
	end
	local c = ArdamarPlano.cuerda
	local t = Tile(Position(c[1], c[2], c[3]))
	if t and t:getGround() then t:getGround():setActionId(AID_CUERDA) end
	local n = 0
	for _, q in ipairs(ArdamarPlano.compuerta) do
		local tc = Tile(Position(q[1], q[2], q[3]))
		if tc and tc:getGround() then tc:getGround():setActionId(AID_COMPUERTA); n = n + 1 end
	end
	logger.info("[Ardamar] {} NPC, {} casillas de la compuerta del Paso del Derrumbe y cuerda listos", creados, n)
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
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Trepas por una cuerda vieja entre los huesos y sales entre los cipreses del Coto Real."))
	end
	return true
end
cuerda:type("stepin")
cuerda:aid(AID_CUERDA)
cuerda:register()

-- la compuerta del Paso del Derrumbe: deja pasar con T12 de la región 8; al cruzar hacia el oeste, la llegada a pie
local compuerta = MoveEvent()
function compuerta.onStepIn(creature, item, position, fromPosition)
	local player = creature:getPlayer()
	if not player then return true end
	if player:getStorageValue(Ardamar.ST_PASO) ~= 1 then
		player:teleportTo(fromPosition, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("El derrumbe no deja pasar: los zapadores de Rocavento esperan la palabra de Lope (Mesetas del Viento Roto)."))
		return true
	end
	if player:getStorageValue(Ardamar.ST_LLEGADA) ~= 1 and fromPosition.x > position.x then
		player:setStorageValue(Ardamar.ST_LLEGADA, 1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Al otro lado del derrumbe, hojas que no terminan de caer y una ciudad de mármol que todavía obedece: Ardamar. (Ya puedes volver en barco desde Salmuera.)"))
	end
	return true
end
compuerta:type("stepin")
compuerta:aid(AID_COMPUERTA)
compuerta:register()
