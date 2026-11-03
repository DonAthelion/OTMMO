-- Botín de jefe a dados, como en WoW («Need and Greed»). Lo llaman los tres dungeons (fortaleza, gorruk, cripta) al
-- morir el jefe. Decisiones del usuario (23-oct): el jefe suelta 2 piezas (3 si el grupo entró con 4) para el GRUPO, no
-- una por cabeza; tiran solo los que siguen vivos dentro de la copia; cada uno elige Necesidad, Codicia o Pasar en 30 s.
--
-- Reglas (el servidor es la autoridad; el cliente solo pinta y pide):
--   * Necesidad solo si la pieza es de tu clase (Equipo.info: tipo de armadura y armas por clase; anillos para todos).
--   * Dados 1-100 del servidor. Gana la Necesidad más alta; si nadie pidió Necesidad, la Codicia más alta.
--   * Empate en lo más alto: nueva tirada solo entre los empatados, hasta que haya uno.
--   * Quien no responde a tiempo, pasa. Si todos pasan, nadie se la lleva (como en WoW: «todos pasaron»).
--   * Una respuesta vale si llega dentro del plazo (+1,5 s de margen por la red), de un jugador elegible para ESA pieza
--     y una sola vez. Quien se desconecta antes del reparto no puede ganar.
--   * Cada pieza lleva su calidad (Equipo.tirarCalidad, probabilidades del panel) y se entrega con Equipo.dar
--     (mochila o buzón). Queda en otmmo_recompensas como el resto del botín.
--
-- Opcode extendido 122 (cliente: modules/game_botin):
--   «T|id|item|calidad|nombre|tipo|nivel|necesidad|motivo|ms|tooltip»   nueva pieza a tirar (necesidad 1/0; motivo si 0;
--                                                                     tipo = «Rara · Placas»: la calidad va ahí, no en el nombre)
--   «V|id|eleccion»                                  tu elección quedó registrada (N, C o P)
--   «E|id|respondieron|total»                        cuántos del grupo ya eligieron
--   «R|id|ganador|nombre^eleccion^tirada~…|texto»    resultado (ganador vacío = nadie); texto = línea para el chat
--   «X»                                              cierra todas (al entrar: no hay tiradas pendientes)
-- El cliente envía «N|id», «C|id» o «P|id».

BotinDados = {}

local OPCODE = 122
local PLAZO = 30 * 1000
local MARGEN = 1500
local NOMBRES = { N = "Necesidad", C = "Codicia", P = "Pasar" }

local tiradas = {} -- [id] = { id, item, nombre, calidad, jefe, inst, origen, elegibles = { [guid] = { nombre, necesidad } }, total, respuestas = {}, fin }
local siguienteId = 1

local function limpio(s)
	return Cine.limpio(s)
end

local function ahora()
	return systemTime()
end

-- Piezas que suelta el jefe según cuántos entraron (grupos de 2 a 4).
function BotinDados.cuantas(tamano)
	return (tamano or 0) >= 4 and 3 or 2
end

-- Lista de botín por clase de cada dungeon ({ [voc] = { { id, nombre } } }) -> lista única por objeto.
local function unir(pool)
	local vistos, lista = {}, {}
	for _, voc in ipairs({ 1, 2, 3, 4, 11, 12, 13 }) do
		for _, pieza in ipairs(pool[voc] or {}) do
			if not vistos[pieza[1]] then
				vistos[pieza[1]] = true
				lista[#lista + 1] = pieza
			end
		end
	end
	return lista
end

-- El Bardo (12, 27-oct) no tiene lista propia en cada dungeon: si hay un bardo en el grupo, su lista es el cuero del
-- Cazador (3) y, en lugar del arco, el instrumento del mismo tramo de la familia de su rama (Bardo.instrumento). Sin
-- bardos no se añade nada, para no restar probabilidad a las piezas de los demás.
local ARMAS -- armas que se cambian por instrumento; se arma al usarse (al cargar el archivo las constantes pueden faltar)
local function esArma(id)
	ARMAS = ARMAS or { [WEAPON_SWORD] = true, [WEAPON_CLUB] = true, [WEAPON_AXE] = true, [WEAPON_DISTANCE] = true, [WEAPON_WAND] = true }
	return ARMAS[ItemType(id):getWeaponType()] == true
end
-- Igual para el Gunslinger (13, 27-oct): el cuero del Cazador y, en lugar del arco (y de las flechas), el arma de fuego
-- del mismo tramo de la familia de su rama (Gunslinger.arma).
local function conClaseDeCuero(pool, jugadores, voc, clase, armaDe)
	if pool[voc] or not clase or not pool[3] then
		return pool
	end
	local quien
	for _, p in ipairs(jugadores) do
		if clase.es(p) then
			quien = p
			break
		end
	end
	if not quien then
		return pool
	end
	local suya, nivel = {}, nil
	for _, pieza in ipairs(pool[3]) do
		if esArma(pieza[1]) then
			local f = Equipo.info(pieza[1], 3)
			nivel = math.max(nivel or 0, f.nivel or 0)
		elseif voc ~= 13 or ItemType(pieza[1]):getWeaponType() ~= WEAPON_AMMO then
			suya[#suya + 1] = pieza
		end
	end
	if nivel then
		local id = armaDe(nivel > 0 and nivel or quien:getLevel(), clase.familiaRama(quien))
		suya[#suya + 1] = { id, ItemType(id):getName() }
	end
	local copia = {}
	for k, v in pairs(pool) do
		copia[k] = v
	end
	copia[voc] = suya
	return copia
end
local function conBardo(pool, jugadores)
	pool = conClaseDeCuero(pool, jugadores, 12, Bardo, Bardo and Bardo.instrumento)
	return conClaseDeCuero(pool, jugadores, 13, Gunslinger, Gunslinger and Gunslinger.arma)
end

-- La primera pieza es de la clase de alguien del grupo (elegido al azar; Equipo.info decide): siempre hay al menos una
-- que alguien puede pedir por Necesidad. El resto, al azar de todo el botín del jefe, sin repetir objeto.
local function elegirPiezas(pool, jugadores, n)
	local resto = unir(pool)
	local elegidas = {}
	local voc = jugadores[math.random(#jugadores)]:getVocation():getBaseId()
	local suyas = {}
	for i, pieza in ipairs(resto) do
		if Equipo.info(pieza[1], voc).deClase then
			suyas[#suyas + 1] = i
		end
	end
	if #suyas > 0 then
		local i = suyas[math.random(#suyas)]
		elegidas[1] = resto[i]
		table.remove(resto, i)
	end
	while #elegidas < n and #resto > 0 do
		local i = math.random(#resto)
		elegidas[#elegidas + 1] = resto[i]
		table.remove(resto, i)
	end
	return elegidas
end

-- Texto del tooltip: nombre en el color de su calidad + lo que el juego dice al mirar el objeto (tipo, clases, nivel,
-- bonus) + valores de la pieza. Se crea un objeto temporal solo para describirlo (se libera al acabar el script).
local function tooltip(id, calidad, nombre, player)
	local lineas = { Equipo.nombreColor(("%s (%s)"):format(nombre, calidad.nombre), calidad.n) }
	local item = Game.createItem(id, 1)
	if item then
		Equipo.marcarCalidad(item, calidad.n)
		local valores = {}
		for _, v in ipairs({ { ITEM_ATTRIBUTE_ATTACK, "Ataque" }, { ITEM_ATTRIBUTE_DEFENSE, "Defensa" }, { ITEM_ATTRIBUTE_ARMOR, "Armadura" } }) do
			local n = item:hasAttribute(v[1]) and item:getAttribute(v[1]) or 0
			if n > 0 then
				valores[#valores + 1] = v[2] .. " " .. n
			end
		end
		if #valores > 0 then
			lineas[#lineas + 1] = limpio(table.concat(valores, " · "))
		end
		local d = Equipo.describir(item, player):gsub("^\n", "")
		if d ~= "" then
			lineas[#lineas + 1] = d
		end
	end
	return table.concat(lineas, "\n") -- último campo del mensaje: puede llevar «|» ({q3|…}); el cliente lo toma entero
end

local function enviar(player, texto)
	player:sendExtendedOpcode(OPCODE, texto)
end

local function aTodos(t, texto)
	for _, e in pairs(t.elegibles) do
		local p = Player(e.nombre)
		if p then
			enviar(p, texto)
		end
	end
end

local function respondieron(t)
	local n = 0
	for _ in pairs(t.respuestas) do
		n = n + 1
	end
	return n
end

-- Dados entre los candidatos; empate en lo más alto = otra tirada solo entre ellos. Devuelve el ganador y, por
-- jugador, el texto de sus tiradas («54» o «54 · 87» si desempató).
local function dados(candidatos)
	local textos = {}
	local ronda = candidatos
	while true do
		local mejor, empatados = -1, {}
		for _, guid in ipairs(ronda) do
			local n = math.random(1, 100)
			textos[guid] = textos[guid] and (textos[guid] .. " · " .. n) or tostring(n)
			if n > mejor then
				mejor, empatados = n, { guid }
			elseif n == mejor then
				empatados[#empatados + 1] = guid
			end
		end
		if #empatados == 1 then
			return empatados[1], textos
		end
		ronda = empatados
	end
end

local function registrar(player, t)
	db.query(("INSERT INTO `otmmo_recompensas` (`player_id`, `instancia`, `jefe`, `item`, `cantidad`, `fecha`) VALUES (%d, %d, %s, %d, 1, %d)")
		:format(player:getGuid(), t.inst or 0, db.escapeString(t.jefe), t.item, os.time()))
end

local function resolver(id)
	local t = tiradas[id]
	if not t then
		return
	end
	tiradas[id] = nil
	-- candidatos: los que eligieron Necesidad (y siguen en línea); si no hay, los de Codicia
	local necesidad, codicia = {}, {}
	for guid, e in pairs(t.elegibles) do
		local r = t.respuestas[guid]
		if Player(e.nombre) then
			if r == "N" then
				necesidad[#necesidad + 1] = guid
			elseif r == "C" then
				codicia[#codicia + 1] = guid
			end
		end
	end
	if t.montura then -- si ya la tiene (o su raza no monta) no puede llevársela: gana el siguiente mejor tirador
		local function sinMontura(lista)
			local fuera = {}
			for _, guid in ipairs(lista) do
				local p = Player(t.elegibles[guid].nombre)
				if p and Monturas.puedeLlevar(p, t.item) then
					fuera[#fuera + 1] = guid
				end
			end
			return fuera
		end
		necesidad, codicia = sinMontura(necesidad), sinMontura(codicia)
	end
	table.sort(necesidad)
	table.sort(codicia)
	local candidatos = #necesidad > 0 and necesidad or codicia
	local ganador, textos = nil, {}
	if #candidatos > 0 then
		ganador, textos = dados(candidatos)
	end
	-- lista para la ventana (Necesidad primero, luego Codicia, luego los que pasaron) y línea para el chat
	local orden = { N = 1, C = 2, P = 3 }
	local filas = {}
	for guid, e in pairs(t.elegibles) do
		local r = t.respuestas[guid] or "P"
		local cuenta = (r == "N" and #necesidad > 0) or (r == "C" and #necesidad == 0)
		filas[#filas + 1] = { guid = guid, nombre = e.nombre, r = r, tirada = cuenta and textos[guid] or "" }
	end
	table.sort(filas, function(a, b)
		if orden[a.r] ~= orden[b.r] then
			return orden[a.r] < orden[b.r]
		end
		return a.nombre < b.nombre
	end)
	local lista, chat = {}, {}
	for _, f in ipairs(filas) do
		lista[#lista + 1] = table.concat({ limpio(f.nombre), f.r, limpio(f.tirada) }, "^")
		if f.r == "P" then
			chat[#chat + 1] = f.nombre .. " pasa"
		elseif f.tirada ~= "" then
			chat[#chat + 1] = ("%s %s %s"):format(f.nombre, NOMBRES[f.r], f.tirada)
		else
			chat[#chat + 1] = ("%s %s (no cuenta)"):format(f.nombre, NOMBRES[f.r])
		end
	end
	local pieza = ("%s (%s)"):format(t.nombre, t.calidad.nombre)
	local nombreGanador = ""
	local linea
	if ganador then
		local p = Player(t.elegibles[ganador].nombre)
		local item, buzon
		if t.gema then
			item = Gemas.dar(p, t.item)
		else
			item, buzon = Equipo.dar(p, t.item, t.calidad.n, t.nombre, ("Calidad %s. %s."):format(t.calidad.nombre, t.origen))
		end
		if item then
			registrar(p, t)
			p:save()
			nombreGanador = p:getName()
			linea = ("%s: %s. Gana %s%s."):format(pieza, table.concat(chat, ", "), nombreGanador, buzon and " (al buzón)" or "")
		else
			logger.error("[Botín] no se pudo entregar {} a {}", t.item, p:getName())
			linea = ("%s: %s. No se pudo entregar."):format(pieza, table.concat(chat, ", "))
		end
	else
		linea = ("%s: todos pasaron, nadie se la lleva."):format(pieza)
	end
	logger.info("[Botín] {} {}", t.jefe, linea)
	aTodos(t, table.concat({ "R", id, limpio(nombreGanador), table.concat(lista, "~"), limpio(linea) }, "|"))
end

-- Abre las tiradas. opciones = { jefe, inst (id de la instancia, para auditar), origen («Botín de Varg el Tuerto»),
-- jugadores = { Player… } (vivos dentro de la copia), pool = { [voc] = { { id, nombre } } }, piezas = n }.
-- Devuelve cuántas piezas salieron.
function BotinDados.repartir(o)
	if Heroica and Heroica.botin then -- heroicas/heroicas.lua: en una copia heroica el botín es el equipo de índice 110
		o = Heroica.botin(o)
	end
	-- se vuelven a buscar por nombre: un objeto viejo (p. ej. de un grupo tras morir y volver) no recibe mensajes
	local jugadores = {}
	for _, p in ipairs(o.jugadores or {}) do
		local fresco = Player(p:getName())
		if fresco then
			jugadores[#jugadores + 1] = fresco
		end
	end
	if #jugadores == 0 then
		return 0
	end
	local piezas = (o.piezas or 2) > 0 and elegirPiezas(conBardo(o.pool, jugadores), jugadores, o.piezas or 2) or {}
	-- Montura de botín (monturas/monturas.lua): una tirada propia y como máximo UNA por muerte, aparte de las piezas.
	local trofeo = Monturas and Monturas.sacarBotin and Monturas.sacarBotin(o.jefe)
	if trofeo then
		piezas[#piezas + 1] = { trofeo, ItemType(trofeo):getName(), montura = true }
	end
	-- Gema (equipo/gemas.lua): una tirada propia por muerte; heroica y raid con más probabilidad y rareza (o.gema).
	local gema = Gemas and Gemas.tirar(o.gema or "jefe")
	if gema then
		piezas[#piezas + 1] = { gema, (Gemas.de(gema).nombre), gema = true } -- la rareza la añade la tirada
	end
	for i, pieza in ipairs(piezas) do
		local calidad = pieza.montura and { n = 0, nombre = "montura" } or Equipo.tirarCalidad()
		if pieza.gema then
			local _, r = Gemas.de(pieza[1])
			calidad = { n = r, nombre = Gemas.RAREZAS[r] }
		end
		local t = {
			montura = pieza.montura, gema = pieza.gema,
			id = siguienteId, item = pieza[1], nombre = pieza[2], calidad = calidad, jefe = o.jefe, inst = o.inst,
			origen = o.origen or ("Botín de " .. o.jefe), elegibles = {}, respuestas = {}, mensajes = {}, total = #jugadores,
			fin = ahora() + PLAZO,
		}
		siguienteId = siguienteId + 1
		tiradas[t.id] = t
		local tipo = ItemType(pieza[1])
		for _, p in ipairs(jugadores) do
			local info = Equipo.info(pieza[1], p:getVocation():getBaseId())
			if pieza.montura then -- Necesidad: quien aún no la tiene y puede montar; el resto, Codicia o Pasar
				local puede = Monturas.puedeLlevar(p, pieza[1])
				info = { tipo = "Montura", nivel = Monturas.NIVEL_RARA, clases = "quien aún no tenga esta montura", deClase = puede }
			elseif pieza.gema then -- Necesidad: quien puede engarzarla (las de habilidad, solo las clases que la usan)
				local tg = Gemas.de(pieza[1])
				info = { tipo = "Gema", nivel = 0, clases = "las clases que usan esa habilidad",
					deClase = not tg.hab or (Habilidad and Habilidad.usa(p, tg.col)) or false }
			end
			t.elegibles[p:getGuid()] = { nombre = p:getName(), necesidad = info.deClase }
			local etiqueta = info.tipo ~= "" and info.tipo or (tipo:getWeaponType() ~= WEAPON_NONE and "Arma" or "Objeto")
			-- se guarda para volver a mandarla si el jugador se reconecta durante la tirada (con el tiempo que quede)
			t.mensajes[p:getGuid()] = {
				"T", t.id, pieza[1], calidad.n, limpio(pieza[2]), limpio(calidad.nombre:gsub("^%l", string.upper) .. " · " .. etiqueta),
				info.nivel, info.deClase and 1 or 0, info.deClase and "" or limpio("Solo " .. info.clases), PLAZO,
				pieza.montura and limpio(("%s\nMontura rara: úsala desde nivel %d para domarla."):format(pieza[2], Monturas.NIVEL_RARA))
					or tooltip(pieza[1], calidad, pieza[2], p),
			}
			enviar(p, table.concat(t.mensajes[p:getGuid()], "|"))
		end
		addEvent(resolver, PLAZO + MARGEN, t.id)
		logger.info("[Botín] {} suelta {} ({}) para {} jugadores", o.jefe, pieza[2], calidad.nombre, #jugadores)
	end
	return #piezas
end

local opcode = CreatureEvent("BotinDadosOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local r, id = buffer:match("^([NCP])|(%d+)$")
	local t = id and tiradas[tonumber(id)]
	if not t then
		return
	end
	local e = t.elegibles[player:getGuid()]
	if not e or t.respuestas[player:getGuid()] then
		return
	end
	if ahora() > t.fin + MARGEN then
		return player:sendTextMessage(MESSAGE_EVENT_ADVANCE, limpio("Se acabó el tiempo para esa pieza."))
	end
	if r == "N" and not e.necesidad then
		return player:sendTextMessage(MESSAGE_EVENT_ADVANCE, limpio("Esa pieza no es para tu clase: solo Codicia o Pasar."))
	end
	t.respuestas[player:getGuid()] = r
	enviar(player, ("V|%d|%s"):format(t.id, r))
	aTodos(t, ("E|%d|%d|%d"):format(t.id, respondieron(t), t.total))
	if respondieron(t) >= t.total then
		resolver(t.id)
	end
end
opcode:register()

-- Al reconectar: el cliente empieza sin ventanas; se le vuelven a mandar las piezas que aún no eligió.
local login = CreatureEvent("BotinDadosLogin")
function login.onLogin(player)
	player:registerEvent("BotinDadosOpcode")
	local guid, pid = player:getGuid(), player:getId()
	addEvent(function()
		local p = Player(pid)
		if not p then
			return
		end
		for _, t in pairs(tiradas) do
			local m = t.mensajes[guid]
			local resta = t.fin - ahora()
			if m and not t.respuestas[guid] and resta > 1000 then
				m[10] = resta
				enviar(p, table.concat(m, "|"))
			end
		end
	end, 2000)
	return true
end
login:register()
