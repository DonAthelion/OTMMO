-- Viaje rapido de la Liga del Puerto (vault OT-MMO/mundo/viaje-rapido.md). Cada ciudad o poblado con posada tiene un
-- agente de la Liga (barquero en los muelles, carretero o caravanero tierra adentro). Para viajar a un sitio hay que
-- DESCUBRIRLO antes: llegar andando (o por la ruta de la historia) y entrar en su recinto. Vigilia viene descubierta.
--   - Descubrir: cada segundo se mira si cada jugador esta dentro del recinto de un destino que aun no conoce; se marca
--     en el storage ST_DESC (un bit por destino, en el orden de V.DESTINOS: NO reordenar, solo anadir al final) y sale el
--     aviso "Destino descubierto" en el cliente (opcode 132 "D") y en el registro de mensajes.
--   - Viajar: se habla con el agente ("hola") y se abre la ventana de viaje (cliente modules/game_viaje). Por palabras
--     clave tambien funciona sin la ventana: "destinos", el nombre del sitio y "si". Cuesta oro segun la distancia
--     (V.coste: 10 a 200, en multiplos de 5) y no se puede en combate, abatido, en una instancia ni con PvP reciente
--     (V.PVP_S segundos desde el ultimo golpe dado o recibido entre jugadores). El oro se cobra al llegar.
--   - El destino es libre de nivel: el nivel recomendado solo se informa.
-- Opcode 132 (cliente modules/game_viaje):
--   servidor -> "A|agente^origen^oro^descubiertos^total|nombre^region^niveles^coste^estado^medio^x^y~..."  abre o refresca
--               (estado: A = aqui, D = descubierto, S = sin descubrir; coste 0 si no se puede elegir; medio M/C/X)
--               "M|texto" por que no se pudo - "T|destino^ms^medio^region" escena de viaje - "L|destino^region" llegada
--               "C" cancela el fundido - "D|nombre^region" destino descubierto - "X" cierra la ventana
--   cliente  -> "V|n" viajar al destino n - "P" pedir la lista (si esta junto a un agente)
-- Textos en cp1252 con escapes (\225 = a con tilde, etc.): este archivo es ASCII a proposito.
-- ponytail: precios, recintos y posiciones provisionales; revisar con el usuario (vault, "Decisiones a revisar").

Viaje = Viaje or {}
local V = Viaje

V.OPCODE = 132
V.ST_DESC = 47970            -- bits de los destinos descubiertos (bit i-1 = V.DESTINOS[i])
V.PVP_S = 120                -- segundos sin viajar tras un golpe entre jugadores
V.ALCANCE = 4                -- casillas al agente para poder pedir un viaje
V.FUNDIDO_MS = 3000          -- lo que dura la escena de viaje (barco o carro) antes del salto
V.COSTE = { base = 10, porCasilla = 0.07, min = 10, max = 200 }

local LIGA = { lookHead = 0, lookBody = 86, lookLegs = 87, lookFeet = 115 } -- colores de la Liga (Nuno, Rodrigo, Hesper)
local function ropa(lookType, addons, extra)
	local o = { lookType = lookType, lookHead = LIGA.lookHead, lookBody = LIGA.lookBody, lookLegs = LIGA.lookLegs, lookFeet = LIGA.lookFeet, lookAddons = addons or 0 }
	for k, v in pairs(extra or {}) do o[k] = v end
	return o
end

-- area = { x1, y1, x2, y2, z1, z2 }: el recinto que lo descubre (los rectangulos de la ciudad en zonas.lua, ampliados
-- hasta el muelle cuando hace falta). npc/llegada: casilla pedida; al arrancar se busca la libre mas cercana (radio 4).
-- masa: tierra firme en la que esta (para decir si el viaje es por mar o por camino). puerto: el agente es barquero.
V.DESTINOS = {
	{ id = "vigilia", nombre = "Vigilia", region = "Bosque del Tuerto", niveles = "1-10", masa = "isla", puerto = true, inicial = true,
		area = { 1370, 1292, 1645, 1495, 4, 7 }, npc = { 1612, 1468, 7 }, llegada = { 1611, 1470, 7 },
		agente = "Tomasa", descripcion = "Tomasa, barquera de la Liga del Puerto en el Muelle del Faro", outfit = ropa(136, 0),
		voz = "La Liga lleva a quien sepa d\243nde quiere bajar. Del Faro sale todo.",
		saludo = "Liga del Puerto, |PLAYERNAME|. Del Muelle del Faro sale barco a toda la costa que conozcas. Di {viajar} o {destinos}." },
	{ id = "molino", nombre = "Arrabal del Molino", region = "Bosque del Tuerto", niveles = "1-10", masa = "isla",
		area = { 1355, 1370, 1445, 1420, 4, 7 }, npc = { 1390, 1387, 7 }, llegada = { 1389, 1389, 7 },
		agente = "Benito", descripcion = "Benito, carretero de la Liga del Puerto", outfit = ropa(128, 0, { lookBody = 116, lookLegs = 87 }),
		voz = "Harina para el puerto, gente para donde haga falta. La carreta no espera.",
		saludo = "Buenas, |PLAYERNAME|. La carreta de la Liga sale de aqu\237 a donde ya hayas estado. Di {viajar} o {destinos}." },
	{ id = "brasa", nombre = "Fuerte Brasa", region = "Tierras Altas", niveles = "10-20", masa = "isla",
		area = { 1474, 1208, 1516, 1244, 4, 7 }, npc = { 1487, 1225, 7 }, llegada = { 1485, 1225, 7 },
		agente = "Rufo", descripcion = "Rufo, carretero de la Liga del Puerto en Fuerte Brasa", outfit = ropa(128, 1, { lookBody = 95 }),
		voz = "Bajar del paso cuesta menos que subirlo. Y con mantas.",
		saludo = "\161Arriba se pasa fr\237o, |PLAYERNAME|! La Liga baja y sube carros todos los d\237as. Di {viajar} o {destinos}." },
	{ id = "juncobruma", nombre = "Juncobruma", region = "Marismas de Cenagal", niveles = "20-30", masa = "isla", puerto = true,
		area = { 1369, 1965, 1431, 2017, 4, 7 }, npc = { 1419, 1971, 7 }, llegada = { 1421, 1973, 7 },
		agente = "Lucio", descripcion = "Lucio, barquero de la Liga del Puerto en Juncobruma", outfit = ropa(128, 0, { lookLegs = 101 }),
		voz = "Ulme lleva su barca. Yo llevo las de la Liga, que son m\225s y m\225s lejos.",
		saludo = "Liga del Puerto, |PLAYERNAME|. Con la marea buena salgo a cualquier puerto que conozcas. Di {viajar} o {destinos}." },
	{ id = "salmuera", nombre = "Salmuera", region = "Costa de las Campanas", niveles = "30-40", masa = "isla", puerto = true,
		area = { 964, 1945, 1017, 2004, 4, 7 }, npc = { 987, 1961, 7 }, llegada = { 989, 1961, 7 },
		agente = "Marcela", descripcion = "Marcela, barquera de la Liga del Puerto en Salmuera", outfit = ropa(136, 1),
		voz = "Si oyes la campana con niebla, no zarpo. Sin niebla, a donde digas.",
		saludo = "La Liga, |PLAYERNAME|. Desde Salmuera llevo a todo puerto que hayas pisado. Di {viajar} o {destinos}." },
	{ id = "hollin", nombre = "Holl\237n Alto", region = "Cicatriz de Vidrio", niveles = "40-50", masa = "isla",
		area = { 1060, 2700, 1140, 2770, 4, 7 }, npc = { 1074, 2718, 7 }, llegada = { 1072, 2719, 7 },
		agente = "Gunda", descripcion = "Gunda, caravanera enana de la Liga del Puerto", outfit = { lookType = 160, lookHead = 78, lookBody = 86, lookLegs = 87, lookFeet = 115, lookAddons = 0 },
		voz = "Mis mulas pisan vidrio sin cortarse. Las tuyas, no s\233.",
		saludo = "Holl\237n Alto, |PLAYERNAME|. La caravana de la Liga baja al muelle y sigue a donde hayas estado. Di {viajar} o {destinos}." },
	{ id = "raiz", nombre = "Ra\237zpuerto", region = "Isla de la Ra\237z Antigua", niveles = "50-60", masa = "raiz", puerto = true,
		area = { 440, 2830, 556, 2900, 4, 7 }, npc = { 532, 2866, 7 }, llegada = { 534, 2868, 7 },
		agente = "Mimbre", descripcion = "Mimbre, barquero elfo de la Liga del Puerto", outfit = { lookType = 62 },
		voz = "La Ra\237z no abre caminos que no se le piden. El mar, en cambio, se pide pagando.",
		saludo = "Bienvenido al embarcadero, |PLAYERNAME|. La Liga sale de aqu\237 a los puertos que ya conozcas. Di {viajar} o {destinos}." },
	{ id = "candela", nombre = "Candela Baja", region = "B\243vedas de Micelio", niveles = "60-70", masa = "micelio",
		area = { 2030, 1400, 2222, 1535, 4, 7 }, npc = { 2146, 1490, 7 }, llegada = { 2148, 1491, 7 },
		agente = "Krug", descripcion = "Krug, carretero de los Libres de Hondahierro para la Liga del Puerto", outfit = { lookType = 5 },
		voz = "La carreta baja al Fondeadero y all\237 espera el barco. Nadie va encadenado.",
		saludo = "Krug, |PLAYERNAME|. Te bajo en carreta al Fondeadero y la Liga te saca por mar. Di {viajar} o {destinos}." },
	{ id = "rocavento", nombre = "Rocavento", region = "Mesetas del Viento Roto", niveles = "70-80", masa = "continente",
		area = { 1398, 588, 1580, 712, 4, 7 }, npc = { 1457, 645, 7 }, llegada = { 1455, 646, 7 },
		agente = "Severino", descripcion = "Severino, caravanero de la Liga del Puerto en Rocavento", outfit = ropa(128, 2, { lookBody = 94 }),
		voz = "El viento se lleva los toldos, no las caravanas.",
		saludo = "A cubierto, |PLAYERNAME|. Las caravanas de la Liga cruzan las mesetas a donde ya hayas llegado. Di {viajar} o {destinos}." },
	{ id = "puertavieja", nombre = "Puerta Vieja", region = "Ruinas de Ardamar", niveles = "80-90", masa = "continente", puerto = true,
		area = { 786, 596, 1024, 808, 4, 7 }, npc = { 856, 796, 7 }, llegada = { 853, 796, 7 },
		agente = "Celestino", descripcion = "Celestino, barquero de la Liga del Puerto en Puerta Vieja", outfit = ropa(128, 1, { lookHead = 114 }),
		voz = "Rodrigo lleva la ruta de Salmuera. Yo, todas las dem\225s.",
		saludo = "Liga del Puerto, |PLAYERNAME|. Desde Ardamar salgo a todo puerto que hayas pisado. Di {viajar} o {destinos}." },
	{ id = "grieta", nombre = "Guardia de la Grieta", region = "Umbral de Brasa", niveles = "90-100", masa = "continente",
		area = { 1986, 596, 2104, 704, 4, 7 }, npc = { 2015, 648, 7 }, llegada = { 2013, 648, 7 },
		agente = "Olalla", descripcion = "Olalla, caravanera de la Liga del Puerto en la Guardia de la Grieta", outfit = ropa(136, 2, { lookBody = 114 }),
		voz = "Hasta aqu\237 llega la Liga. M\225s all\225, solo la Grieta.",
		saludo = "Has llegado lejos, |PLAYERNAME|. La caravana de la Liga vuelve a donde quieras de lo que conoces. Di {viajar} o {destinos}." },
}
local D = V.DESTINOS

local MEDIO = {
	M = { "Por mar", "Subes a bordo rumbo a %s." },
	C = { "Por camino", "La carreta sale hacia %s." },
	X = { "Camino y mar", "Carreta hasta el muelle y barco rumbo a %s." },
}

local function log(fmt, ...)
	logger.info("[Viaje] " .. fmt, ...)
end

local function limpio(s)
	return (tostring(s):gsub("[|^~]", ""))
end

local function sinAcentos(s)
	return (s:lower():gsub("[\225\233\237\243\250\241\252]", { ["\225"] = "a", ["\233"] = "e", ["\237"] = "i", ["\243"] = "o", ["\250"] = "u", ["\241"] = "n", ["\252"] = "u" }))
end

-- -- Descubiertos (bits) ------------------------------------------------------------------------------------------
local function mascara(player)
	return math.max(0, player:getStorageValue(V.ST_DESC))
end

function V.descubierto(player, i)
	return D[i].inicial or math.floor(mascara(player) / 2 ^ (i - 1)) % 2 == 1
end

local function descubrir(player, i)
	if V.descubierto(player, i) then
		return false
	end
	player:setStorageValue(V.ST_DESC, mascara(player) + 2 ^ (i - 1))
	return true
end

function V.cuantos(player)
	local n = 0
	for i = 1, #D do
		if V.descubierto(player, i) then n = n + 1 end
	end
	return n
end

-- -- Posiciones ---------------------------------------------------------------------------------------------------
local function libre(p, sinCriatura)
	local t = Tile(p)
	if not (t and t:getGround()) or t:hasFlag(TILESTATE_BLOCKSOLID) or t:hasFlag(TILESTATE_FLOORCHANGE) or t:getHouse() then
		return false
	end
	if t:hasFlag(TILESTATE_TELEPORT) or t:hasFlag(TILESTATE_MAGICFIELD) then
		return false
	end
	return not sinCriatura or t:getTopCreature() == nil
end

-- La casilla libre mas cercana a p (espiral de radio r), o nil.
local function cercana(p, r, sinCriatura)
	if libre(p, sinCriatura) then
		return p
	end
	for d = 1, r do
		for dy = -d, d do
			for dx = -d, d do
				if math.max(math.abs(dx), math.abs(dy)) == d then
					local q = Position(p.x + dx, p.y + dy, p.z)
					if libre(q, sinCriatura) then
						return q
					end
				end
			end
		end
	end
	return nil
end

local function P(t)
	return Position(t[1], t[2], t[3])
end

-- -- Coste y medio ------------------------------------------------------------------------------------------------
function V.coste(a, b)
	local pa, pb = D[a].llegada, D[b].llegada
	local d = math.sqrt((pa[1] - pb[1]) ^ 2 + (pa[2] - pb[2]) ^ 2)
	local c = V.COSTE.base + d * V.COSTE.porCasilla
	c = math.floor(c / 5 + 0.5) * 5
	return math.max(V.COSTE.min, math.min(V.COSTE.max, c))
end

function V.medio(a, b)
	local ambos = D[a].puerto and D[b].puerto
	if D[a].masa == D[b].masa then
		return ambos and "M" or "C"
	end
	return ambos and "M" or "X"
end

-- -- Impedimentos -------------------------------------------------------------------------------------------------
V.pvp = V.pvp or {} -- [guid] = os.time() del ultimo golpe entre jugadores

function V.agenteCerca(player)
	local pos = player:getPosition()
	for i, d in ipairs(D) do
		local n = d.npcP
		if n and n.z == pos.z and math.max(math.abs(n.x - pos.x), math.abs(n.y - pos.y)) <= V.ALCANCE then
			return i
		end
	end
	return nil
end

local function enInstancia(player)
	local pos = player:getPosition()
	if Instancias and Instancias.enRegion and Instancias.enRegion(pos) then
		return true
	end
	return Hogar and Hogar.enIsla and not Hogar.enIsla(pos)
end

-- Por que no puede viajar ahora (nil = puede). No mira el oro ni el destino.
function V.impedimento(player)
	if Abatido and Abatido.es and Abatido.es(player) then
		return "Est\225s abatido: as\237 no sube nadie."
	end
	if enInstancia(player) then
		return "Desde aqu\237 no sale ning\250n viaje. Vuelve primero por donde entraste."
	end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then
		return "Con la sangre caliente no viaja nadie. Sal del combate primero."
	end
	local t = V.pvp[player:getGuid()]
	local falta = t and (t + V.PVP_S - os.time()) or 0
	if falta > 0 then
		return ("Vienes de pelear con otro aventurero: espera %d s."):format(falta)
	end
	return nil
end

-- -- Mensajes al cliente ------------------------------------------------------------------------------------------
local function enviar(player, texto)
	player:sendExtendedOpcode(V.OPCODE, texto)
end

function V.lista(player, origen)
	local filas = {}
	for i, d in ipairs(D) do
		local estado, coste = "S", 0
		if i == origen then
			estado = "A"
		elseif V.descubierto(player, i) then
			estado, coste = "D", V.coste(origen, i)
		end
		filas[#filas + 1] = table.concat({ limpio(d.nombre), limpio(d.region), d.niveles, coste, estado, V.medio(origen, i), d.llegada[1], d.llegada[2] }, "^")
	end
	local oro = player:getMoney() + player:getBankBalance()
	local cab = table.concat({ limpio(D[origen].agente), origen, oro, V.cuantos(player), #D }, "^")
	enviar(player, "A|" .. cab .. "|" .. table.concat(filas, "~"))
end

local function rechazo(player, texto)
	player:sendCancelMessage(texto)
	enviar(player, "M|" .. limpio(texto))
end

-- -- Viajar -------------------------------------------------------------------------------------------------------
local enCurso = {} -- [guid] = true mientras dura el fundido

-- Comprueba y arranca el viaje del agente `origen` al destino `i`. Devuelve nil si arranca o el texto del porque no.
function V.viajar(player, origen, i)
	local guid = player:getGuid()
	if enCurso[guid] then
		return "Ya vas de camino."
	end
	if not origen then
		return "Habla con un agente de la Liga del Puerto."
	end
	if not D[i] then
		return "Ese destino no existe."
	end
	if i == origen then
		return "Ya est\225s en " .. D[i].nombre .. "."
	end
	if not V.descubierto(player, i) then
		return ("A %s no te llevo: la Liga solo vende pasaje a quien ya ha estado all\237."):format(D[i].nombre)
	end
	local no = V.impedimento(player)
	if no then
		return no
	end
	local precio = V.coste(origen, i)
	if player:getMoney() + player:getBankBalance() < precio then
		return ("Son %d monedas y no las llevas. La Liga no f\237a."):format(precio)
	end
	if not D[i].llegadaP then
		return "Ese destino no tiene d\243nde bajar ahora mismo."
	end
	local medio = V.medio(origen, i)
	enCurso[guid] = true
	enviar(player, "X")
	enviar(player, ("T|%s^%d^%s^%s"):format(limpio(D[i].nombre), V.FUNDIDO_MS, medio, limpio(D[i].region)))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, MEDIO[medio][2]:format(D[i].nombre))
	player:getPosition():sendMagicEffect(medio == "C" and CONST_ME_POFF or CONST_ME_WATERSPLASH)
	local pid = player:getId()
	addEvent(function()
		enCurso[guid] = nil
		local p = Player(pid)
		if not p then
			return
		end
		local motivo = V.impedimento(p)
		if not motivo and not p:removeMoneyBank(precio) then
			motivo = ("Son %d monedas y no las llevas. La Liga no f\237a."):format(precio)
		end
		if motivo then
			enviar(p, "C")
			p:sendCancelMessage("Viaje cancelado. " .. motivo)
			return
		end
		local destino = cercana(D[i].llegadaP, 3, true) or D[i].llegadaP
		p:getPosition():sendMagicEffect(CONST_ME_POFF)
		p:teleportTo(destino)
		destino:sendMagicEffect(medio == "C" and CONST_ME_GROUNDSHAKER or CONST_ME_WATERSPLASH)
		destino:sendMagicEffect(CONST_ME_YELLOW_RINGS)
		enviar(p, ("L|%s^%s"):format(limpio(D[i].nombre), limpio(D[i].region)))
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Llegas a %s. Pagas %d de oro a la Liga del Puerto."):format(D[i].nombre, precio))
		log("{} viaja de {} a {} por {} de oro", p:getName(), D[origen].id, D[i].id, precio)
	end, V.FUNDIDO_MS)
	return nil
end

-- -- Descubrir al entrar en el recinto ----------------------------------------------------------------------------
local function dentro(pos, a)
	return pos.x >= a[1] and pos.x <= a[3] and pos.y >= a[2] and pos.y <= a[4] and pos.z >= a[5] and pos.z <= a[6]
end

function V.revisar(player)
	if V.cuantos(player) >= #D then
		return
	end
	local pos = player:getPosition()
	for i, d in ipairs(D) do
		if not d.inicial and dentro(pos, d.area) and descubrir(player, i) then
			enviar(player, ("D|%s^%s"):format(limpio(d.nombre), limpio(d.region)))
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Destino descubierto: %s. La Liga del Puerto ya puede llevarte all\237."):format(d.nombre))
			log("{} descubre {}", player:getName(), d.id)
			if Mapa and Mapa.enviar then -- mapa.lua: el atlas (M) enciende la parada
				Mapa.enviar(player)
			end
		end
	end
end

local ronda = GlobalEvent("ViajeDescubrir")
function ronda.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		V.revisar(p)
	end
	return true
end
ronda:interval(1000)
ronda:register()

-- -- Agentes de la Liga (NPC por script) --------------------------------------------------------------------------
local pendiente = {} -- [playerId] = destino que espera un "si"

local function decir(npc, player, h, texto)
	h:say(texto, npc, player)
	return true
end

local function listaEnChat(player, origen)
	local l = {}
	for i, d in ipairs(D) do
		if i ~= origen and V.descubierto(player, i) then
			l[#l + 1] = ("{%s} (%d)"):format(d.nombre, V.coste(origen, i))
		end
	end
	if #l == 0 then
		return "Todav\237a no conoces otro sitio al que llevarte. Ve andando y luego vuelve."
	end
	return "Desde aqu\237: " .. table.concat(l, ", ") .. ". Di el nombre del sitio."
end

local function buscarDestino(msg)
	for i, d in ipairs(D) do
		local n = sinAcentos(d.nombre)
		if msg:find(n, 1, true) or msg:find(d.id, 1, true) then
			return i
		end
	end
	return nil
end

local function crear(def, origen)
	local npcType = Game.createNpcType(def.agente)
	local config = {
		name = def.agente, description = def.descripcion, health = 100, maxHealth = 100,
		walkInterval = 0, walkRadius = 0, outfit = def.outfit, flags = { floorchange = false },
		voices = { interval = 45000, chance = 15, { text = def.voz } },
	}
	local keywordHandler = KeywordHandler:new()
	local npcHandler = NpcHandler:new(keywordHandler)
	npcType.onThink = function(npc, interval) npcHandler:onThink(npc, interval) end
	npcType.onAppear = function(npc, creature) npcHandler:onAppear(npc, creature) end
	npcType.onDisappear = function(npc, creature) npcHandler:onDisappear(npc, creature) end
	npcType.onMove = function(npc, creature, from, to) npcHandler:onMove(npc, creature, from, to) end
	npcType.onSay = function(npc, creature, type, message) npcHandler:onSay(npc, creature, type, message) end
	npcType.onCloseChannel = function(npc, player) npcHandler:onCloseChannel(npc, player) end
	npcHandler:setMessage(MESSAGE_GREET, def.saludo)
	npcHandler:setMessage(MESSAGE_FAREWELL, "Buen camino.")
	npcHandler:setMessage(MESSAGE_WALKAWAY, "Buen camino.")
	npcHandler:setCallback(CALLBACK_GREET, function(npc, player)
		if Misiones then Misiones.alSaludar(player, def.agente) end
		V.lista(player, origen)
		return true
	end)
	npcHandler:setCallback(CALLBACK_REMOVE_INTERACTION, function(npc, player)
		pendiente[player:getId()] = nil
		enviar(player, "X")
		return true
	end)
	npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, function(npc, player, type, msg)
		if not npcHandler:checkInteraction(npc, player) then
			return false
		end
		msg = sinAcentos(msg)
		local pid = player:getId()
		if msg:find("^%s*si%s*$") or msg:find("^%s*vale") then
			local i = pendiente[pid]
			if not i then
				return decir(npc, player, npcHandler, "\191S\237 a qu\233? Dime primero a d\243nde.")
			end
			pendiente[pid] = nil
			local no = V.viajar(player, origen, i)
			return decir(npc, player, npcHandler, no or "\161Sube, que salimos!")
		elseif msg:find("^%s*no%s*$") then
			pendiente[pid] = nil
			return decir(npc, player, npcHandler, "Cuando quieras.")
		elseif msg:find("viaj") or msg:find("destino") or msg:find("carta") or msg:find("ruta") or msg:find("pasaje") then
			V.lista(player, origen)
			return decir(npc, player, npcHandler, listaEnChat(player, origen))
		end
		local i = buscarDestino(msg)
		if i then
			if i == origen then
				return decir(npc, player, npcHandler, "Ya est\225s en " .. D[i].nombre .. ".")
			elseif not V.descubierto(player, i) then
				return decir(npc, player, npcHandler, ("A %s no te llevo: la Liga solo vende pasaje a quien ya ha estado all\237."):format(D[i].nombre))
			end
			pendiente[pid] = i
			return decir(npc, player, npcHandler, ("A %s son %d monedas, %s. \191{S\237}?"):format(D[i].nombre, V.coste(origen, i), MEDIO[V.medio(origen, i)][1]:lower()))
		end
		return false
	end)
	local foco = FocusModule:new()
	npcHandler:addModule(foco, config.name, true, true, false)
	local function exacto(keywords, message)
		local m = message:lower():gsub("^%s+", ""):gsub("[%s%.!\161]+$", "")
		return m == keywords[1] or m == keywords[1] .. " " .. def.agente:lower()
	end
	for _, w in ipairs({ "hola", "buenas", "hi" }) do
		keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onGreet, { module = foco })
	end
	for _, w in ipairs({ "adios", "chao", "bye" }) do
		keywordHandler:addKeyword({ w, callback = exacto }, FocusModule.onFarewell, { module = foco })
	end
	npcType:register(config)
end

for i, d in ipairs(D) do
	crear(d, i)
end

local arranque = GlobalEvent("ViajeArranque")
function arranque.onStartup()
	local creados, faltan = 0, {}
	for _, d in ipairs(D) do
		local n = cercana(P(d.npc), 4, true)
		local l = n and cercana(P(d.llegada), 4, false)
		if n and l and not (l == n) then
			d.npcP, d.llegadaP = n, l
			if Game.createNpc(d.agente, n) then
				creados = creados + 1
				log("{} ({}) en {} - llegada {}{}", d.agente, d.id, n:toString(), l:toString(),
					(n == P(d.npc) and l == P(d.llegada)) and "" or " (movido desde lo pedido)")
			else
				faltan[#faltan + 1] = d.id
			end
		else
			faltan[#faltan + 1] = d.id
		end
	end
	if #faltan > 0 then
		logger.warn("[Viaje] sin agente ni llegada (no hay casilla libre): {}", table.concat(faltan, ", "))
	end
	log("{} agentes de la Liga del Puerto listos", creados)
	return true
end
arranque:register()

-- -- Escenas de entrada y salida (dungeons y arenas) y portales del mundo ---------------------------------------
-- "E|titulo^ms^clave^verbo": el cliente tapa el salto con la escena de esa dungeon o arena (clave = nombre de su
-- ilustracion en modules/game_viaje/images/dungeons/). Lo llaman dungeon.lua (meter, salir, cerrar),
-- cripta/cripta.lua y pvp/arena.lua justo antes de teleportar. El buscador entra por Dungeon.entrar: tambien la ve.
-- "Q|clave^x^y^z~...": portales de entrada de las dungeons; el cliente les pinta encima su portal animado.
V.ESCENA_MS = 2600
V.PORTAL_SOLIDO = 43691 -- portal de Tibia (unpass + usable) encima de cada entrada de dungeon
V.PORTALES = {
	{ "fortaleza", 1178, 1400, 7 }, { "gorruk", 1640, 1121, 10 }, { "cripta", 1556, 1432, 7 }, { "abadia", 1402, 2174, 7 },
	{ "bastion", 870, 2163, 7 }, { "fundicion", 1330, 2868, 7 }, { "santuario", 178, 2792, 7 }, { "archivo", 2410, 1338, 7 },
	{ "bateria", 1502, 316, 6 }, { "palacio", 906, 360, 6 }, { "camara", 2230, 472, 6 },
}

function V.escena(jugadores, verbo, titulo, clave)
	local t = Cine and Cine.limpio and Cine.limpio(titulo or "") or limpio(titulo or "")
	for _, p in ipairs(jugadores) do
		if p and p:isPlayer() then
			p:sendExtendedOpcode(V.OPCODE, ("E|%s^%d^%s^%s"):format(t, V.ESCENA_MS, limpio(clave or ""), limpio(verbo or "Entrando en")))
		end
	end
end

local function mensajePortales()
	local l = {}
	for _, q in ipairs(V.PORTALES) do
		l[#l + 1] = table.concat(q, "^")
	end
	return "Q|" .. table.concat(l, "~")
end

local revisarPortales = GlobalEvent("ViajePortales")
function revisarPortales.onStartup()
	addEvent(function()
		local faltan = {}
		for _, q in ipairs(V.PORTALES) do
			local pos = Position(q[2], q[3], q[4])
			local t = Tile(pos)
			local base = t and t:getItemById(1949)
			if base then
				-- 2-nov: el 1949 SE CONVIERTE en el portal (conserva el actionid). Antes se ponía el portal encima y el
				-- cliente quitaba el 1949 solo en su pantalla: el clic llegaba con la posición en la pila corrida y el
				-- servidor lo descartaba (otro objeto en esa posición), así que usar el portal no hacía nada.
				local sobra = t:getItemById(V.PORTAL_SOLIDO)
				if sobra then sobra:remove() end
				base:transform(V.PORTAL_SOLIDO)
			elseif not (t and t:getItemById(V.PORTAL_SOLIDO)) then
				faltan[#faltan + 1] = q[1]
			end
		end
		if #faltan > 0 then
			logger.warn("[Viaje] portales sin el objeto 1949 ni el portal en su casilla: {}", table.concat(faltan, ", "))
		else
			log("{} portales de dungeon con su portal animado", #V.PORTALES)
		end
	end, 15000)
	return true
end
revisarPortales:register()

-- Los portales de dungeon no se atraviesan: encima del 1949 (el que tiene el actionid de cada dungeon) va el portal de
-- Tibia 43691, que bloquea el paso y se usa con clic. El cliente lo tapa con el portal del color de su tramo.
-- Cada dungeon apunta su entrada en PortalesUso[actionid] (la misma función que su onStepIn).
local usarPortal = Action()
function usarPortal.onUse(player, item, fromPosition, target, toPosition)
	local entrar = PortalesUso and PortalesUso[item:getActionId()] -- el actionid del 1949 que se convirtió en portal
	if not entrar then return false end
	entrar(player, item, item:getPosition(), player:getPosition())
	return true
end
usarPortal:id(V.PORTAL_SOLIDO)
usarPortal:register()

-- -- PvP reciente, opcode y entrada -------------------------------------------------------------------------------
local function jugadorDe(c)
	if not c then return nil end
	if c:isPlayer() then return c end
	local m = c:getMaster()
	return m and m:isPlayer() and m or nil
end

local golpe = CreatureEvent("ViajePvp")
function golpe.onHealthChange(creature, attacker, primary, ptipo, secondary, stipo, origin)
	local a = jugadorDe(attacker)
	if a and creature:isPlayer() and a:getId() ~= creature:getId() and ptipo ~= COMBAT_HEALING and (primary ~= 0 or secondary ~= 0) then
		local t = os.time()
		V.pvp[a:getGuid()], V.pvp[creature:getGuid()] = t, t
	end
	return primary, ptipo, secondary, stipo
end
golpe:register()

local op = CreatureEvent("ViajeOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= V.OPCODE then
		return
	end
	local origen = V.agenteCerca(player)
	local c, arg = buffer:match("^(%a)|?(.*)$")
	if c == "P" then
		if origen then V.lista(player, origen) end
	elseif c == "V" then
		local no = V.viajar(player, origen, tonumber(arg))
		if no then rechazo(player, no) end
	end
end
op:register()

local entrar = CreatureEvent("ViajeLogin")
function entrar.onLogin(player)
	player:registerEvent("ViajeOpcode")
	player:registerEvent("ViajePvp")
	local pid = player:getId()
	addEvent(function() local p = Player(pid) if p then enviar(p, mensajePortales()) end end, 2000)
	return true
end
entrar:register()

local salir = CreatureEvent("ViajeLogout")
function salir.onLogout(player)
	pendiente[player:getId()] = nil
	return true
end
salir:register()
