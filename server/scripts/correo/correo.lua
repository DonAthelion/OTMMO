-- Correo de la Liga del Puerto (vault OT-MMO/correo/correo.md). Cartas entre personajes con texto, hasta 6 objetos y oro,
-- sin pago contra entrega. Se usa en los BUZONES (objetos con type="mailbox" en items.xml: 3501 y compañía): el de la
-- Plaza del Faro ya está en el mapa; en las otras paradas de la Liga (viaje.lua) los pone este script al arrancar
-- (Correo.BUZONES, junto al agente). Al usar un buzón se abre la ventana (cliente modules/game_correo).
--
-- Entrega: solo texto, al instante; con objetos u oro, a los Correo.DEMORA segundos (30 min), salvo entre personajes de la
-- misma cuenta (al instante). Caducidad: Correo.CADUCA (30 días) desde que llega; la carta con adjuntos vuelve al
-- remitente («Devuelta»), la que no tiene nada se borra. Una devuelta con adjuntos no caduca (nada se pierde), ni una de
-- la Liga (C.cartaSistema, sin remitente: las tiendas de mercader) mientras traiga algo; esas tampoco se devuelven.
--
-- Seguridad de los objetos (que un objeto nunca exista dos veces ni desaparezca, aunque el servidor caiga a mitad):
-- cada operación que mueve cosas entre un jugador y la tabla lleva un número de operación por jugador, el storage
-- ST_OP. Canary guarda los objetos, el banco y los storages del jugador en UNA transacción (IOLoginData::savePlayer), así
-- que «storage guardado >= n» quiere decir «lo que hizo la operación n en la mochila está guardado».
--   Enviar:  1) INSERT de la carta en estado 0 (pendiente) con op = n · 2) se quitan objetos, oro y franqueo, ST_OP = n,
--            player:save() · 3) solo si ST_OP = n ya está en player_storage, UPDATE a estado 1 (visible para el
--            destinatario). Lo que devuelve player:save() no sirve: con el jugador conectado siempre es true.
--   Recoger: 1) se dan los objetos (en memoria) · 2) UPDATE de la carta, solo si sigue como se leyó: quita lo recogido de
--            `adjuntos` y lo deja en `rec_datos` con rec_op = n (se comprueba releyendo; si no cambió, lo dado se quita)
--            · 3) oro al banco, ST_OP = n, save · 4) si ST_OP = n está en la tabla, UPDATE que vacía rec_*.
--   Si el guardado falla o el servidor cae en medio, Correo.resolver() (al arrancar y cada minuto) mira el storage
--   GUARDADO del jugador: si alcanza la operación, se completa; si no y el jugador sigue conectado, vuelve a marcar
--   ST_OP y a guardar (al salir también se marca: el guardado de la salida lo lleva); si no está conectado, se deshace
--   (la carta pendiente se borra; lo recogido vuelve a la carta). Devolver, borrar y caducar son un único UPDATE/DELETE.
--   Arnés de pruebas sin servidor (caídas y guardados fallidos): scripts/probar-correo.py.
--
-- Opcode extendido 150 (texto cp1252; | ^ ~ separan y se quitan de lo que escribe el jugador):
--   servidor → «B|ciudad^oro^franqueo^franqueoPaquete^maxAdjuntos^maxCuerpo^demoraMin^maxAsunto|c1~c2~...|e1~e2~...|abrir»
--                  bandeja (abrir = 1 al usar el buzón; 0 = solo refrescar si ya está abierta); c = id^remitente^asunto^fecha^leida^nAdj^oro^devuelta^diasQueQuedan
--                  e = enviadas en camino: id^destinatario^asunto^minutosQueFaltan^nAdj^oro
--              «L|id^remitente^asunto^fecha^oro^devuelta^dias^cuerpo|a1~a2~...»  carta abierta; a = i^itemId^n^nombre^tier
--              «D|nombre^ok^cuenta^texto»  comprobación del destinatario (ok 1/0, cuenta 1 si es de tu misma cuenta)
--              «M|texto» aviso · «S|texto» enviada (limpia el borrador) · «N|n^remitente^asunto» carta nueva (aviso)
--              «I|n» cartas sin leer (estado en game_estados) · «X» cerrar la ventana
--   cliente  → «A» bandeja · «L|id» abrir · «R|id|todo» / «R|id|i» / «R|id|oro» recoger · «V|id» devolver · «B|id» borrar
--              «C|nombre» comprobar destinatario · «E|destino^asunto^cuerpo^oro|cid:slot:itemId:n~...» enviar

Correo = Correo or {}
local C = Correo

C.OPCODE = 150
C.ST_OP = 48150              -- número de la última operación de correo del jugador (ver arriba)
C.DEMORA = 30 * 60           -- segundos que tarda una carta con objetos u oro entre cuentas distintas
C.CADUCA = 30 * 24 * 3600    -- segundos desde que llega hasta que caduca
C.FRANQUEO = 5               -- carta de texto
C.FRANQUEO_PAQUETE = 15      -- con objetos u oro
C.MAX_ADJ = 6
C.MAX_ASUNTO = 40
C.MAX_CUERPO = 600
C.MAX_ORO = 10000000
C.MAX_BANDEJA = 60           -- cartas en la bandeja del destinatario (llegadas o en camino); llena = no recibe
C.ESPERA = 5                 -- segundos entre dos envíos del mismo personaje
C.POR_HORA = 30              -- cartas por hora y personaje
C.ALCANCE = 2                -- casillas al buzón
C.BUZON_IDS = { 3501, 3508, 23399, 23400, 23401 } -- items.xml: type="mailbox"
C.BUZON_NUEVO = 3501
C.MONEDAS = { [3031] = true, [3035] = true, [3043] = true }
C.NO_VIAJA = { [8827] = true } -- Piedra de Hogar

-- Buzones junto a cada agente de la Liga (viaje.lua, mismo orden que Viaje.DESTINOS). nil = no hace falta (ya hay uno
-- en el mapa cerca). La casilla se busca al arrancar alrededor de `cerca`: libre, junto a una pared y sin tapar paso
-- (ver buscarHueco). ponytail: posiciones a confirmar con el usuario; cuando estén en el mapa, se quitan de aquí.
C.EN_MAPA = { { 1528, 1414, 7 }, { 1526, 1415, 7 }, { 1517, 1452, 7 }, { 1480, 1339, 7 }, { 1560, 1423, 7 }, { 1577, 1474, 7 }, { 1433, 1399, 7 }, { 1451, 1446, 7 }, { 1395, 1439, 7 }, { 1403, 1352, 7 }, { 1494, 1371, 7 }, { 1467, 1427, 7 }, { 1441, 1420, 7 }, { 1436, 1352, 7 }, { 1479, 1396, 7 }, { 1397, 1471, 7 }, { 1395, 1405, 7 }, { 1484, 1446, 7 }, { 1495, 1414, 7 }, { 1466, 1352, 7 }, { 1455, 1396, 7 } } -- buzones que ya están en el mapa publicado (generar_vigilia_barrios.mts) (el 3501 de Tibia, sin arte encima)
C.posiciones = C.posiciones or {}  -- los de C.EN_MAPA + los que pone este script al arrancar
C.BUZONES = {
	vigilia = false,              -- el 3501 de la Plaza del Faro (1528, 1414, 7) ya está en el mapa
	molino = true, brasa = true, juncobruma = true, salmuera = true, hollin = true, raiz = true,
	candela = true, rocavento = true, puertavieja = true, grieta = true,
}

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["Ñ"] = "\209", ["¡"] = "\161", ["¿"] = "\191", ["·"] = "\183" }
local function cp(s)
	return (tostring(s):gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end

local function log(fmt, ...)
	logger.info("[Correo] " .. fmt, ...)
end

local function limpio(s)
	return (tostring(s or ""):gsub("[|^~]", ""))
end

local function enviar(player, texto)
	player:sendExtendedOpcode(C.OPCODE, texto)
end

local function aviso(player, texto)
	enviar(player, "M|" .. limpio(cp(texto)))
end

local function q(s)
	return db.escapeString(s or "")
end

-- Hex: los adjuntos se guardan como texto plano sin que un nombre con tabuladores o saltos rompa el formato.
local function hex(s)
	return (tostring(s or ""):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end
local function unhex(s)
	return (tostring(s or ""):gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end))
end

-- -- Objetos: serializar y restaurar ------------------------------------------------------------------------------
-- Lo que el juego escribe en un objeto (crafteo, calidad del equipo, libros) viaja con él.
local ATTRS = {
	{ "nombre", ITEM_ATTRIBUTE_NAME, true }, { "articulo", ITEM_ATTRIBUTE_ARTICLE, true },
	{ "plural", ITEM_ATTRIBUTE_PLURALNAME, true }, { "descripcion", ITEM_ATTRIBUTE_DESCRIPTION, true },
	{ "texto", ITEM_ATTRIBUTE_TEXT, true }, { "escritor", ITEM_ATTRIBUTE_WRITER, true },
	{ "fecha", ITEM_ATTRIBUTE_DATE }, { "ataque", ITEM_ATTRIBUTE_ATTACK }, { "defensa", ITEM_ATTRIBUTE_DEFENSE },
	{ "extradef", ITEM_ATTRIBUTE_EXTRADEFENSE }, { "armadura", ITEM_ATTRIBUTE_ARMOR },
	{ "golpe", ITEM_ATTRIBUTE_HITCHANCE }, { "alcance", ITEM_ATTRIBUTE_SHOOTRANGE },
	{ "aid", ITEM_ATTRIBUTE_ACTIONID }, { "duracion", ITEM_ATTRIBUTE_DURATION },
}

-- Una línea por objeto: id\tn\tclave=valor\t... (los textos en hex).
local function serializar(item, n)
	local partes = { tostring(item:getId()), tostring(n) }
	for _, a in ipairs(ATTRS) do
		if a[2] and item:hasAttribute(a[2]) then
			local v = item:getAttribute(a[2])
			if v ~= nil and v ~= "" and v ~= 0 then
				partes[#partes + 1] = a[1] .. "=" .. (a[3] and hex(v) or tostring(math.floor(tonumber(v) or 0)))
			end
		end
	end
	local cal = tonumber(item:getCustomAttribute("calidad")) or 0
	if cal > 0 then partes[#partes + 1] = "calidad=" .. cal end
	local tier = item.getTier and item:getTier() or 0
	if (tier or 0) > 0 then partes[#partes + 1] = "tier=" .. tier end
	-- gemas engarzadas (equipo/gemas.lua): ids por hueco, «60200,0,60213»; sin esto se perdían al viajar
	local gemas = tostring(item:getCustomAttribute("gemas") or ""):gsub("[^%d,]", "")
	if gemas:find("[1-9]") then partes[#partes + 1] = "gemas=" .. gemas end
	return table.concat(partes, "\t")
end

local function leerLinea(linea)
	local c = {}
	for x in (linea .. "\t"):gmatch("(.-)\t") do c[#c + 1] = x end
	local o = { id = tonumber(c[1]), n = tonumber(c[2]) or 1, attrs = {} }
	for i = 3, #c do
		local k, v = c[i]:match("^(%w+)=(.*)$")
		if k then o.attrs[k] = v end
	end
	return o.id and o or nil
end

local function leerAdjuntos(s)
	local l = {}
	for linea in tostring(s or ""):gmatch("[^\n]+") do
		local o = leerLinea(linea)
		if o then o.linea = linea; l[#l + 1] = o end
	end
	return l
end

local function unirAdjuntos(l)
	local t = {}
	for _, o in ipairs(l) do t[#t + 1] = o.linea end
	return table.concat(t, "\n")
end

-- Crea el objeto con sus atributos (sin darlo a nadie).
local function crear(o)
	local item = Game.createItem(o.id, o.n)
	if not item then return nil end
	for _, a in ipairs(ATTRS) do
		local v = o.attrs[a[1]]
		if v and a[2] then
			item:setAttribute(a[2], a[3] and unhex(v) or tonumber(v))
		end
	end
	local cal = tonumber(o.attrs.calidad) or 0
	if cal > 0 then
		item:setCustomAttribute("calidad", cal)
		item:setCustomAttribute("eq", 1)
	end
	local tier = tonumber(o.attrs.tier) or (cal > 0 and cal or 0)
	if tier > 0 and item.setTier then item:setTier(tier) end -- marco de color en el cliente (equipo/equipo.lua)
	if o.attrs.gemas and o.attrs.gemas:find("[1-9]") then item:setCustomAttribute("gemas", o.attrs.gemas) end
	return item
end

local function nombreTipo(id)
	local t = ItemType(id)
	return t and t:getName() or ("objeto " .. id)
end

local function nombreDe(o)
	return o.attrs.nombre and unhex(o.attrs.nombre) or nombreTipo(o.id)
end

-- Por qué un objeto no puede ir por correo (nil = puede).
local function noViaja(player, item)
	local id = item:getId()
	local t = ItemType(id)
	if C.MONEDAS[id] then return "El oro va en su casilla, no como objeto." end
	if C.NO_VIAJA[id] then return "La Piedra de Hogar no se manda por correo." end
	if item:isContainer() then return "Las bolsas y mochilas no viajan por correo." end
	if not t:isPickupable() or not item:canBeMoved() or not t:isMovable() then return "Eso no se puede mandar." end
	if item.hasOwner and item:hasOwner() then return "Ese objeto tiene dueño: no se puede mandar." end
	if (tonumber(item:getAttribute(ITEM_ATTRIBUTE_UNIQUEID)) or 0) > 0 then return "Ese objeto no se puede mandar." end
	if ITEM_ATTRIBUTE_STORE and item:hasAttribute(ITEM_ATTRIBUTE_STORE) then return "Los objetos de la tienda no se mandan." end
	if (tonumber(item:getAttribute(ITEM_ATTRIBUTE_DECAYSTATE)) or 0) ~= 0 then return "Ese objeto se está gastando: no se puede mandar." end
	local arriba = item:getTopParent()
	if not arriba or not arriba:isPlayer() or arriba:getGuid() ~= player:getGuid() then return "Ese objeto ya no está en tu mochila." end
	local padre = item:getParent()
	if not padre or not padre:isContainer() then return "Quítatelo primero: solo se mandan cosas de la mochila." end
	return nil
end

-- Para otros sistemas que guardan objetos con sus atributos (tiendas/tiendas.lua): el mismo formato que los adjuntos.
C.serializar, C.leerLinea, C.leerAdjuntos, C.crearObjeto, C.nombreDe, C.noViaja = serializar, leerLinea, leerAdjuntos, crear, nombreDe, noViaja

-- -- Utilidades de la tabla ---------------------------------------------------------------------------------------
local function cada(sql, f)
	local r = db.storeQuery(sql)
	if not r then return end
	local lista = {}
	repeat
		lista[#lista + 1] = f(r)
	until not Result.next(r)
	Result.free(r)
	return lista
end

local function uno(sql, f)
	local l = cada(sql, f)
	return l and l[1] or nil
end

local function carta(id)
	return uno(("SELECT * FROM `otmmo_correo` WHERE `id` = %d"):format(id), function(r)
		return {
			id = Result.getNumber(r, "id"), remitente = Result.getNumber(r, "remitente"), remitenteNombre = Result.getString(r, "remitente_nombre"),
			destinatario = Result.getNumber(r, "destinatario"), destinatarioNombre = Result.getString(r, "destinatario_nombre"),
			asunto = Result.getString(r, "asunto"), cuerpo = Result.getString(r, "cuerpo"), adjuntos = Result.getString(r, "adjuntos"),
			oro = Result.getNumber(r, "oro"), creado = Result.getNumber(r, "creado"), disponible = Result.getNumber(r, "disponible"),
			leido = Result.getNumber(r, "leido"), devuelta = Result.getNumber(r, "devuelta"), estado = Result.getNumber(r, "estado"),
			recOp = Result.getNumber(r, "rec_op"),
		}
	end)
end

local function storageGuardado(guid)
	return uno(("SELECT `value` FROM `player_storage` WHERE `player_id` = %d AND `key` = %d"):format(guid, C.ST_OP),
		function(r) return Result.getNumber(r, "value") end) or 0
end

local function siguienteOp(player)
	return math.max(0, player:getStorageValue(C.ST_OP)) + 1
end

-- Guarda al jugador con la operación n. true si quedó guardado (objetos + storage, en la misma transacción).
-- No vale lo que devuelve player:save(): con el jugador conectado Canary lo pasa a SaveManager::schedulePlayer, que
-- ignora si el guardado falló (y con toggleSaveAsync = true ni siquiera ha guardado aún). Se mira la tabla.
local function confirmar(player, n)
	player:setStorageValue(C.ST_OP, n)
	if C.antesDeGuardar then C.antesDeGuardar(player, n) end -- solo para el arnés de pruebas (caída simulada)
	player:save()
	if C.trasGuardar then C.trasGuardar(player, n) end
	return storageGuardado(player:getGuid()) >= n
end

-- Si un guardado falla, Canary ya ha dado el storage por escrito (PlayerStorage::clearDirty antes del rollback) y el
-- siguiente guardado no llevaría ST_OP. Volver a ponerlo lo marca otra vez para guardar (PlayerStorage::add).
local function remarcar(player)
	local v = player:getStorageValue(C.ST_OP)
	if v > 0 then player:setStorageValue(C.ST_OP, v) end
	return v
end

local function fecha(t)
	return os.date("%d/%m %H:%M", t)
end

local function dias(c)
	return math.max(0, math.ceil((c.disponible + C.CADUCA - os.time()) / 86400))
end

-- -- Buzones y sesión ---------------------------------------------------------------------------------------------
C.sesion = C.sesion or {} -- [guid] = posición del buzón usado

local function ciudad(pos)
	if Viaje and Viaje.DESTINOS then
		local mejor, md = nil, math.huge
		for _, d in ipairs(Viaje.DESTINOS) do
			local p = d.npcP or Position(d.npc[1], d.npc[2], d.npc[3])
			local dd = math.abs(p.x - pos.x) + math.abs(p.y - pos.y)
			if dd < md then mejor, md = d.nombre, dd end
		end
		if mejor and md < 150 then return mejor end
	end
	return "la Liga del Puerto"
end

local function cerca(player)
	local p = C.sesion[player:getGuid()]
	local yo = player:getPosition()
	return p and p.z == yo.z and math.max(math.abs(p.x - yo.x), math.abs(p.y - yo.y)) <= C.ALCANCE
end

-- -- Bandeja ------------------------------------------------------------------------------------------------------
local function sinLeer(guid)
	return uno(("SELECT COUNT(*) AS `n` FROM `otmmo_correo` WHERE `destinatario` = %d AND `estado` = 1 AND `leido` = 0 AND `disponible` <= %d")
		:format(guid, os.time()), function(r) return Result.getNumber(r, "n") end) or 0
end

local function enBandeja(guid)
	return uno(("SELECT COUNT(*) AS `n` FROM `otmmo_correo` WHERE `destinatario` = %d AND `estado` = 1"):format(guid),
		function(r) return Result.getNumber(r, "n") end) or 0
end

function C.icono(player)
	enviar(player, "I|" .. sinLeer(player:getGuid()))
end

function C.bandeja(player, abrirla)
	local guid, ahora = player:getGuid(), os.time()
	local recibidas = cada(("SELECT `id`, `remitente_nombre`, `asunto`, `disponible`, `leido`, `adjuntos`, `oro`, `devuelta` FROM `otmmo_correo` WHERE `destinatario` = %d AND `estado` = 1 AND `disponible` <= %d ORDER BY `disponible` DESC, `id` DESC LIMIT %d")
		:format(guid, ahora, C.MAX_BANDEJA), function(r)
		local c = { disponible = Result.getNumber(r, "disponible") }
		return table.concat({ Result.getNumber(r, "id"), limpio(Result.getString(r, "remitente_nombre")), limpio(Result.getString(r, "asunto")),
			fecha(c.disponible), Result.getNumber(r, "leido"), #leerAdjuntos(Result.getString(r, "adjuntos")), Result.getNumber(r, "oro"),
			Result.getNumber(r, "devuelta"), dias(c) }, "^")
	end) or {}
	local enCamino = cada(("SELECT `id`, `destinatario_nombre`, `asunto`, `disponible`, `adjuntos`, `oro` FROM `otmmo_correo` WHERE `remitente` = %d AND `estado` = 1 AND `disponible` > %d ORDER BY `disponible` LIMIT 20")
		:format(guid, ahora), function(r)
		return table.concat({ Result.getNumber(r, "id"), limpio(Result.getString(r, "destinatario_nombre")), limpio(Result.getString(r, "asunto")),
			math.max(1, math.ceil((Result.getNumber(r, "disponible") - ahora) / 60)), #leerAdjuntos(Result.getString(r, "adjuntos")), Result.getNumber(r, "oro") }, "^")
	end) or {}
	local pos = C.sesion[guid] or player:getPosition()
	local cab = table.concat({ limpio(cp(ciudad(pos))), player:getMoney() + player:getBankBalance(), C.FRANQUEO, C.FRANQUEO_PAQUETE,
		C.MAX_ADJ, C.MAX_CUERPO, math.floor(C.DEMORA / 60), C.MAX_ASUNTO }, "^")
	enviar(player, "B|" .. cab .. "|" .. table.concat(recibidas, "~") .. "|" .. table.concat(enCamino, "~") .. "|" .. (abrirla and 1 or 0))
	C.icono(player)
end

local function propia(player, id)
	local c = id and carta(id)
	if not c or c.estado ~= 1 or c.destinatario ~= player:getGuid() or c.disponible > os.time() then
		return nil
	end
	return c
end

function C.abrir(player, id)
	local c = propia(player, id)
	if not c then return aviso(player, "Esa carta ya no está en tu buzón.") end
	if c.leido == 0 then
		db.query(("UPDATE `otmmo_correo` SET `leido` = 1 WHERE `id` = %d"):format(c.id))
		C.icono(player)
	end
	local adj = {}
	for i, o in ipairs(leerAdjuntos(c.adjuntos)) do
		adj[#adj + 1] = table.concat({ i, o.id, o.n, limpio(nombreDe(o)), tonumber(o.attrs.tier) or tonumber(o.attrs.calidad) or 0 }, "^")
	end
	enviar(player, "L|" .. table.concat({ c.id, limpio(c.remitenteNombre), limpio(c.asunto), fecha(c.disponible), c.oro, c.devuelta,
		dias(c), limpio(c.cuerpo) }, "^") .. "|" .. table.concat(adj, "~"))
end

-- -- Destinatario -------------------------------------------------------------------------------------------------
local function buscarDestino(nombre)
	nombre = tostring(nombre or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if nombre == "" or #nombre > 40 then return nil end
	return uno(("SELECT `id`, `name`, `account_id` FROM `players` WHERE `name` = %s AND `deletion` = 0"):format(q(nombre)), function(r)
		return { guid = Result.getNumber(r, "id"), nombre = Result.getString(r, "name"), cuenta = Result.getNumber(r, "account_id") }
	end)
end

local function cuentaDe(player)
	return player:getAccountId()
end

function C.comprobar(player, nombre)
	local d = buscarDestino(nombre)
	if not d then
		return enviar(player, "D|" .. limpio(nombre) .. "^0^0^" .. cp("No hay nadie con ese nombre."))
	end
	if d.guid == player:getGuid() then
		return enviar(player, "D|" .. limpio(d.nombre) .. "^0^0^" .. cp("No puedes escribirte a ti mismo."))
	end
	local misma = d.cuenta == cuentaDe(player)
	enviar(player, "D|" .. limpio(d.nombre) .. "^1^" .. (misma and 1 or 0) .. "^" ..
		cp(misma and "Es de tu cuenta: todo llega al instante." or "Encontrado."))
end

-- -- Enviar -------------------------------------------------------------------------------------------------------
C.ritmo = C.ritmo or {} -- [guid] = { ultimo = t, hora = t0, n = n }

local function texto(s, max, saltos)
	s = tostring(s or ""):gsub("[|^~]", "")
	if saltos then
		s = s:gsub("\r", ""):gsub("[%z\1-\9\11-\31\127]", ""):gsub("\n\n\n+", "\n\n")
	else
		s = s:gsub("[%z\1-\31\127]", " ")
	end
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	if #s > max then s = s:sub(1, max) end
	return s
end

-- refs: lista de «cid:slot:itemId:n». Devuelve la lista de { item, n, linea, nombre } o nil y el motivo.
local function resolverAdjuntos(player, refs)
	local lista, vistos = {}, {}
	for ref in tostring(refs or ""):gmatch("[^~]+") do
		local cid, slot, id, n = ref:match("^(%d+):(%d+):(%d+):(%d+)$")
		cid, slot, id, n = tonumber(cid), tonumber(slot), tonumber(id), tonumber(n)
		if not cid then return nil, "Adjunto no válido." end
		local cont = player:getContainerById(cid)
		local item = cont and cont:getItem(player:getContainerIndex(cid) + slot)
		if not item or item:getId() ~= id then
			return nil, "Un adjunto ya no está donde estaba en tu mochila. Vuelve a ponerlo."
		end
		if vistos[cid .. ":" .. slot] then return nil, "Has puesto dos veces el mismo objeto." end
		vistos[cid .. ":" .. slot] = true
		local no = noViaja(player, item)
		if no then return nil, no end
		local cuenta = ItemType(id):isStackable() and item:getCount() or 1
		if n < 1 or n > cuenta then return nil, "No tienes tantos." end
		if not ItemType(id):isStackable() then n = item:getSubType() end -- cargas o 1
		lista[#lista + 1] = { item = item, n = n, apilable = ItemType(id):isStackable(), linea = serializar(item, n), nombre = item:getName() }
		if #lista > C.MAX_ADJ then return nil, ("Como mucho %d objetos por carta."):format(C.MAX_ADJ) end
	end
	return lista
end

local function quitarOro(player, monto)
	if monto <= 0 then return true end
	if player:getMoney() + player:getBankBalance() < monto then return false end
	local banco = player:getBankBalance()
	if banco >= monto then
		player:setBankBalance(banco - monto)
		return true
	end
	if not player:removeMoney(monto - banco) then return false end
	player:setBankBalance(0)
	return true
end

function C.enviar(player, destino, asunto, cuerpo, oro, refs)
	local guid, ahora = player:getGuid(), os.time()
	local r = C.ritmo[guid] or { ultimo = 0, hora = ahora, n = 0 }
	C.ritmo[guid] = r
	if ahora - r.ultimo < C.ESPERA then
		return aviso(player, "Espera un momento antes de mandar otra carta.")
	end
	if ahora - r.hora >= 3600 then r.hora, r.n = ahora, 0 end
	if r.n >= C.POR_HORA then
		return aviso(player, "La Liga no acepta más cartas tuyas esta hora.")
	end
	local d = buscarDestino(destino)
	if not d then return aviso(player, "No hay nadie con ese nombre.") end
	if d.guid == guid then return aviso(player, "No puedes escribirte a ti mismo.") end
	asunto = texto(asunto, C.MAX_ASUNTO, false)
	cuerpo = texto(cuerpo, C.MAX_CUERPO, true)
	oro = math.floor(tonumber(oro) or -1)
	if oro < 0 or oro > C.MAX_ORO then return aviso(player, "Esa cantidad de oro no vale.") end
	local adj, motivo = resolverAdjuntos(player, refs)
	if not adj then return aviso(player, motivo) end
	if asunto == "" and cuerpo == "" and #adj == 0 and oro == 0 then
		return aviso(player, "La carta está vacía.")
	end
	if asunto == "" then asunto = cp(#adj > 0 and "Paquete" or "Sin asunto") end
	if enBandeja(d.guid) >= C.MAX_BANDEJA then
		return aviso(player, ("El buzón de %s está lleno."):format(d.nombre))
	end
	local paquete = #adj > 0 or oro > 0
	local franqueo = paquete and C.FRANQUEO_PAQUETE or C.FRANQUEO
	if player:getMoney() + player:getBankBalance() < oro + franqueo then
		return aviso(player, ("Necesitas %d de oro (%d de franqueo)."):format(oro + franqueo, franqueo))
	end
	local misma = d.cuenta == cuentaDe(player)
	local llega = (paquete and not misma) and (ahora + C.DEMORA) or ahora
	local lineas = {}
	for _, a in ipairs(adj) do lineas[#lineas + 1] = a.linea end
	local n = siguienteOp(player)
	-- 1) la carta queda guardada, pendiente (nadie la ve)
	local ok = db.query(("INSERT INTO `otmmo_correo` (`remitente`, `remitente_nombre`, `destinatario`, `destinatario_nombre`, `asunto`, `cuerpo`, `adjuntos`, `oro`, `creado`, `disponible`, `estado`, `op`) VALUES (%d, %s, %d, %s, %s, %s, %s, %d, %d, %d, 0, %d)")
		:format(guid, q(player:getName()), d.guid, q(d.nombre), q(asunto), q(cuerpo), q(table.concat(lineas, "\n")), oro, ahora, llega, n))
	local id = ok and tonumber(db.lastInsertId()) or nil
	if not id or id <= 0 then
		return aviso(player, "La Liga no puede recibir cartas ahora mismo. No se te cobró nada.")
	end
	-- 2) sale de la mochila
	local quitados = {}
	local fallo = false
	for _, a in ipairs(adj) do
		local okq
		if a.apilable then okq = a.item:remove(a.n) else okq = a.item:remove() end
		if not okq then fallo = true break end
		quitados[#quitados + 1] = a
	end
	if not fallo and not quitarOro(player, oro + franqueo) then fallo = true end
	if fallo then
		for _, a in ipairs(quitados) do -- nada se guardó aún: se devuelve tal cual
			local it = crear(leerLinea(a.linea))
			if it then player:addItemEx(it, true) end
		end
		db.query(("DELETE FROM `otmmo_correo` WHERE `id` = %d AND `estado` = 0"):format(id))
		return aviso(player, "No se pudo preparar la carta. No se te cobró nada.")
	end
	-- 3) guardado del jugador con la operación n; 4) la carta pasa a visible
	if confirmar(player, n) then
		db.query(("UPDATE `otmmo_correo` SET `estado` = 1, `op` = 0 WHERE `id` = %d AND `estado` = 0"):format(id))
	end -- si no se pudo guardar, queda pendiente: Correo.resolver la completa cuando el guardado llegue
	r.ultimo, r.n = ahora, r.n + 1
	log("{} -> {}: carta {} ({} objetos, {} de oro, franqueo {}, llega en {} s)", player:getName(), d.nombre, id, #adj, oro, franqueo, llega - ahora)
	local min = math.ceil((llega - ahora) / 60)
	local cuando = llega > ahora and (min == 1 and "Llegará en 1 minuto." or ("Llegará en %d minutos."):format(min)) or "Ya está en su buzón."
	enviar(player, "S|" .. limpio(cp(("Carta para %s enviada. %s Franqueo: %d de oro."):format(d.nombre, cuando, franqueo))))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	if llega <= ahora then C.avisar(id) end
	C.bandeja(player)
end

-- -- Recoger ------------------------------------------------------------------------------------------------------
function C.recoger(player, id, que)
	local c = propia(player, id)
	if not c then return aviso(player, "Esa carta ya no está en tu buzón.") end
	if c.recOp ~= 0 then return aviso(player, "Esa carta se está entregando; prueba en un momento.") end
	local lista = leerAdjuntos(c.adjuntos)
	local elegidos = {}
	local conOro = false
	if que == "todo" then
		for i = 1, #lista do elegidos[i] = true end
		conOro = c.oro > 0
	elseif que == "oro" then
		conOro = c.oro > 0
	else
		local i = tonumber(que)
		if not i or not lista[i] then return aviso(player, "Ese adjunto ya no está.") end
		elegidos[i] = true
	end
	-- 1) en la mochila (en memoria) lo que quepa
	local dados, quedan, tomados, sinSitio = {}, {}, {}, 0
	for i, o in ipairs(lista) do
		if elegidos[i] then
			local it = crear(o)
			if it and player:addItemEx(it, false) == RETURNVALUE_NOERROR then
				dados[#dados + 1] = it
				tomados[#tomados + 1] = o
			else
				sinSitio = sinSitio + 1
				quedan[#quedan + 1] = o
			end
		else
			quedan[#quedan + 1] = o
		end
	end
	local oro = conOro and c.oro or 0
	if #tomados == 0 and oro == 0 then
		return aviso(player, sinSitio > 0 and "No te cabe en la mochila (sitio o peso)." or "No queda nada que recoger.")
	end
	local n = siguienteOp(player)
	-- 2) la carta guarda lo que se lleva, a la espera del guardado del jugador
	-- Solo si la carta sigue como se leyó (mismos adjuntos y oro): si no, la fila no cambia y se comprueba abajo.
	db.query(("UPDATE `otmmo_correo` SET `adjuntos` = %s, `oro` = `oro` - %d, `rec_op` = %d, `rec_jugador` = %d, `rec_datos` = %s, `rec_oro` = %d WHERE `id` = %d AND `rec_op` = 0 AND `estado` = 1 AND `destinatario` = %d AND `adjuntos` = %s AND `oro` = %d")
		:format(q(unirAdjuntos(quedan)), oro, n, player:getGuid(), q(unirAdjuntos(tomados)), oro, c.id, player:getGuid(), q(c.adjuntos), c.oro))
	local hecho = uno(("SELECT `rec_op` FROM `otmmo_correo` WHERE `id` = %d AND `rec_op` = %d AND `rec_jugador` = %d"):format(c.id, n, player:getGuid()),
		function(r) return Result.getNumber(r, "rec_op") end)
	if hecho ~= n then
		-- la carta no cambió: lo dado se quita (los apilables pudieron juntarse con otro montón de la mochila)
		for k, it in ipairs(dados) do
			local o = tomados[k]
			if ItemType(o.id):isStackable() then player:removeItem(o.id, o.n) else it:remove() end
		end
		return aviso(player, "La Liga no puede entregar ahora mismo.")
	end
	-- 3) oro al banco y guardado con la operación n
	if oro > 0 then player:setBankBalance(player:getBankBalance() + oro) end
	if confirmar(player, n) then
		db.query(("UPDATE `otmmo_correo` SET `rec_op` = 0, `rec_jugador` = 0, `rec_datos` = '', `rec_oro` = 0 WHERE `id` = %d AND `rec_op` = %d"):format(c.id, n))
	end
	local partes = {}
	for _, o in ipairs(tomados) do partes[#partes + 1] = (o.n > 1 and ItemType(o.id):isStackable()) and (o.n .. " " .. nombreDe(o)) or nombreDe(o) end
	if oro > 0 then partes[#partes + 1] = oro .. " de oro (al banco)" end
	log("{} recoge de la carta {}: {}", player:getName(), c.id, table.concat(partes, ", "))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Recoges: " .. table.concat(partes, ", ") .. "." .. (sinSitio > 0 and " Lo que no cabía sigue en la carta." or "")))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	C.abrir(player, c.id)
	C.bandeja(player)
end

-- -- Devolver, borrar ---------------------------------------------------------------------------------------------
local function devolver(c, motivo)
	return db.query(("UPDATE `otmmo_correo` SET `remitente` = %d, `remitente_nombre` = %s, `destinatario` = %d, `destinatario_nombre` = %s, `asunto` = %s, `devuelta` = 1, `leido` = 0, `avisado` = 0, `disponible` = %d WHERE `id` = %d AND `rec_op` = 0 AND `devuelta` = 0 AND `estado` = 1")
		:format(c.destinatario, q(c.destinatarioNombre), c.remitente, q(c.remitenteNombre), q(texto(cp(motivo) .. ": " .. c.asunto, 64, false)), os.time(), c.id))
end

function C.devolver(player, id)
	local c = propia(player, id)
	if not c then return aviso(player, "Esa carta ya no está en tu buzón.") end
	if c.devuelta == 1 then return aviso(player, "Ya es una carta devuelta: no puede volver otra vez.") end
	if c.remitente == 0 then return aviso(player, "Las cartas de la Liga no se devuelven: recoge lo que traen.") end
	if c.recOp ~= 0 then return aviso(player, "Esa carta se está entregando; prueba en un momento.") end
	if #leerAdjuntos(c.adjuntos) == 0 and c.oro == 0 then
		return aviso(player, "No le queda nada que devolver; puedes borrarla.")
	end
	devolver(c, "Devuelta")
	log("{} devuelve la carta {} a {}", player:getName(), c.id, c.remitenteNombre)
	aviso(player, ("Carta devuelta a %s."):format(c.remitenteNombre))
	C.avisar(c.id)
	enviar(player, "L|0")
	C.bandeja(player)
end

function C.borrar(player, id)
	local c = propia(player, id)
	if not c then return aviso(player, "Esa carta ya no está en tu buzón.") end
	if #leerAdjuntos(c.adjuntos) > 0 or c.oro > 0 or c.recOp ~= 0 then
		return aviso(player, "Recoge o devuelve los adjuntos antes de borrarla.")
	end
	db.query(("DELETE FROM `otmmo_correo` WHERE `id` = %d AND `destinatario` = %d AND `adjuntos` = '' AND `oro` = 0 AND `rec_op` = 0"):format(c.id, player:getGuid()))
	enviar(player, "L|0")
	C.bandeja(player)
end

-- -- Avisos de carta nueva ----------------------------------------------------------------------------------------
function C.avisar(id)
	local c = carta(id)
	if not c or c.estado ~= 1 or c.disponible > os.time() then return end
	db.query(("UPDATE `otmmo_correo` SET `avisado` = 1 WHERE `id` = %d"):format(id))
	local p = Player(c.destinatario)
	if p then
		enviar(p, "N|" .. sinLeer(c.destinatario) .. "^" .. limpio(c.remitenteNombre) .. "^" .. limpio(c.asunto))
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Carta nueva de %s en la Liga del Puerto. Ábrela en cualquier buzón."):format(c.remitenteNombre)))
		if Consejos and Consejos.aviso then Consejos.aviso(p, "correo") end -- consejo del tutorial (consejos.lua)
		if C.sesion[c.destinatario] and cerca(p) then C.bandeja(p) end
	end
end

local function avisarLlegadas()
	local ids = cada(("SELECT `id` FROM `otmmo_correo` WHERE `estado` = 1 AND `avisado` = 0 AND `disponible` <= %d LIMIT 200"):format(os.time()),
		function(r) return Result.getNumber(r, "id") end) or {}
	for _, id in ipairs(ids) do C.avisar(id) end
end

-- -- Resolver operaciones a medias y caducar ----------------------------------------------------------------------
-- Ver la cabecera. `todo` = al arrancar (nadie conectado): no espera a nadie.
function C.resolver(todo)
	local hechas, deshechas = 0, 0
	local reintentar = {} -- [guid] = jugador conectado con una operación sin guardar
	local limite = todo and os.time() + 1 or os.time() - 20
	local pend = cada(("SELECT `id`, `remitente`, `op` FROM `otmmo_correo` WHERE `estado` = 0 AND `creado` <= %d"):format(limite), function(r)
		return { id = Result.getNumber(r, "id"), guid = Result.getNumber(r, "remitente"), op = Result.getNumber(r, "op") }
	end) or {}
	for _, p in ipairs(pend) do
		if storageGuardado(p.guid) >= p.op then
			db.query(("UPDATE `otmmo_correo` SET `estado` = 1, `op` = 0 WHERE `id` = %d AND `estado` = 0"):format(p.id))
			hechas = hechas + 1
		elseif todo or not Player(p.guid) then
			db.query(("DELETE FROM `otmmo_correo` WHERE `id` = %d AND `estado` = 0"):format(p.id))
			deshechas = deshechas + 1
		else
			reintentar[p.guid] = Player(p.guid)
		end
	end
	local rec = cada("SELECT `id`, `rec_jugador`, `rec_op` FROM `otmmo_correo` WHERE `rec_op` > 0", function(r)
		return { id = Result.getNumber(r, "id"), guid = Result.getNumber(r, "rec_jugador"), op = Result.getNumber(r, "rec_op") }
	end) or {}
	for _, p in ipairs(rec) do
		if storageGuardado(p.guid) >= p.op then
			db.query(("UPDATE `otmmo_correo` SET `rec_op` = 0, `rec_jugador` = 0, `rec_datos` = '', `rec_oro` = 0 WHERE `id` = %d AND `rec_op` = %d"):format(p.id, p.op))
			hechas = hechas + 1
		elseif todo or not Player(p.guid) then
			-- lo recogido no llegó a guardarse con el jugador: vuelve a la carta
			db.query(("UPDATE `otmmo_correo` SET `adjuntos` = TRIM(BOTH '\n' FROM CONCAT(`adjuntos`, '\n', `rec_datos`)), `oro` = `oro` + `rec_oro`, `rec_op` = 0, `rec_jugador` = 0, `rec_datos` = '', `rec_oro` = 0 WHERE `id` = %d AND `rec_op` = %d")
				:format(p.id, p.op))
			deshechas = deshechas + 1
		else
			reintentar[p.guid] = Player(p.guid)
		end
	end
	-- conectados: se vuelve a guardar con ST_OP marcado; la próxima ronda ve si llegó a la tabla
	for _, jugador in pairs(reintentar) do
		if remarcar(jugador) > 0 then jugador:save() end
	end
	if hechas + deshechas > 0 then
		log("operaciones a medias: {} completadas, {} deshechas", hechas, deshechas)
	end
end

function C.caducar()
	local tope = os.time() - C.CADUCA
	local viejas = cada(("SELECT `id` FROM `otmmo_correo` WHERE `estado` = 1 AND `rec_op` = 0 AND `disponible` <= %d LIMIT 500"):format(tope),
		function(r) return Result.getNumber(r, "id") end) or {}
	local vueltas, borradas = 0, 0
	for _, id in ipairs(viejas) do
		local c = carta(id)
		if c then
			local conAlgo = #leerAdjuntos(c.adjuntos) > 0 or c.oro > 0
			if conAlgo and c.devuelta == 0 and c.remitente ~= 0 then
				devolver(c, "Caducada")
				vueltas = vueltas + 1
			elseif not conAlgo then
				db.query(("DELETE FROM `otmmo_correo` WHERE `id` = %d AND `rec_op` = 0"):format(id))
				borradas = borradas + 1
			end -- devuelta, o de la Liga, con adjuntos: se queda (no se pierde nada)
		end
	end
	if vueltas + borradas > 0 then
		log("caducidad: {} devueltas al remitente, {} borradas", vueltas, borradas)
	end
end

-- -- Cartas de la Liga (sin remitente) -------------------------------------------------------------------------
-- Las usa quien entrega cosas por correo sin que salgan de la mochila de nadie (tiendas/tiendas.lua): llegan al
-- instante, no se devuelven y no caducan mientras traigan algo. lineas = adjuntos en el formato de C.serializar (como
-- mucho C.MAX_ADJ). Un solo INSERT: quien llama lo mete en SU transacción. true si la base de datos lo aceptó.
function C.cartaSistema(guid, nombre, asunto, cuerpo, lineas, oro)
	local ahora = os.time()
	return db.query(("INSERT INTO `otmmo_correo` (`remitente`, `remitente_nombre`, `destinatario`, `destinatario_nombre`, `asunto`, `cuerpo`, `adjuntos`, `oro`, `creado`, `disponible`, `estado`, `op`) VALUES (0, %s, %d, %s, %s, %s, %s, %d, %d, %d, 1, 0)")
		:format(q("Liga del Puerto"), guid, q(nombre), q(texto(asunto, C.MAX_ASUNTO, false)), q(texto(cuerpo, C.MAX_CUERPO, true)),
			q(table.concat(lineas or {}, "\n")), math.max(0, math.floor(oro or 0)), ahora, ahora))
end

-- Una línea de adjunto (formato de `adjuntos`) para un objeto: la usa casas/casas.lua para mandar al correo lo que había
-- en una casa al dejarla o al desalojarla (con C.cartaSistema).
C.serializar = serializar

-- -- Eventos ------------------------------------------------------------------------------------------------------
local usar = Action()
function usar.onUse(player, item)
	C.sesion[player:getGuid()] = item:getPosition()
	C.bandeja(player, true)
	return true
end
for _, id in ipairs(C.BUZON_IDS) do usar:id(id) end
usar:register()

local op = CreatureEvent("CorreoOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= C.OPCODE then return end
	local c, resto = buffer:match("^(%a)|?(.*)$")
	if not c then return end
	if not cerca(player) then
		enviar(player, "X")
		return aviso(player, "Acércate a un buzón de la Liga del Puerto.")
	end
	if c == "A" then
		C.bandeja(player)
	elseif c == "L" then
		C.abrir(player, tonumber(resto))
	elseif c == "R" then
		local id, que = resto:match("^(%d+)|(%w+)$")
		if id then C.recoger(player, tonumber(id), que) end
	elseif c == "V" then
		C.devolver(player, tonumber(resto))
	elseif c == "B" then
		C.borrar(player, tonumber(resto))
	elseif c == "C" then
		C.comprobar(player, resto)
	elseif c == "E" then
		local cab, refs = resto:match("^([^|]*)|?(.*)$")
		local f = {}
		for x in ((cab or "") .. "^"):gmatch("(.-)%^") do f[#f + 1] = x end
		if #f < 4 then return aviso(player, "Carta mal formada.") end
		C.enviar(player, f[1], f[2], f[3], f[4], refs)
	end
end
op:register()

local entrar = CreatureEvent("CorreoLogin")
function entrar.onLogin(player)
	player:registerEvent("CorreoOpcode")
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if not p then return end
		local n = sinLeer(p:getGuid())
		enviar(p, "I|" .. n)
		if n > 0 then
			enviar(p, "N|" .. n .. "^^")
			if BolaCristal and BolaCristal.vuelve and BolaCristal.vuelve(p) then return end -- vuelve de mirar por la bola
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(n == 1 and "Tienes una carta sin leer en la Liga del Puerto." or
				("Tienes %d cartas sin leer en la Liga del Puerto."):format(n)))
			if Consejos and Consejos.aviso then Consejos.aviso(p, "correo") end
		end
	end, 3000)
	return true
end
entrar:register()

local salir = CreatureEvent("CorreoLogout")
function salir.onLogout(player)
	C.sesion[player:getGuid()] = nil
	remarcar(player) -- el guardado de la salida lleva siempre la última operación (ver remarcar)
	return true
end
salir:register()

local ronda = GlobalEvent("CorreoRonda")
local vueltas = 0
function ronda.onThink(interval)
	vueltas = vueltas + 1
	avisarLlegadas()
	if vueltas % 4 == 0 then C.resolver(false) end
	if vueltas % 40 == 0 then C.caducar() end
	return true
end
ronda:interval(15000)
ronda:register()

-- Casilla para un buzón nuevo cerca de p: libre, sin casa ni escalera, pegada a algo que bloquea (pared, mostrador)
-- por un lado y con al menos tres vecinas libres, para no cerrar un paso de una casilla.
local function libre(pos)
	local t = Tile(pos)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_FLOORCHANGE)
		and not t:hasFlag(TILESTATE_TELEPORT) and not t:getHouse() and t:getTopCreature() == nil and t:getItemCount() == 0
end

-- Los buzones son el 3501 de Tibia («Royal Tibia Mail.»): al mirarlos, que digan de quién son.
local function nombrarBuzon(it)
	it:setAttribute(ITEM_ATTRIBUTE_NAME, cp("buzón de la Liga del Puerto"))
	it:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "un")
	it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Úsalo para leer y mandar cartas. Los paquetes tardan media hora, salvo entre personajes de tu misma cuenta."))
end

local function bloquea(pos)
	local t = Tile(pos)
	return not t or not t:getGround() or t:hasFlag(TILESTATE_BLOCKSOLID)
end

local function buscarHueco(p, evitar)
	for d = 1, 4 do
		for dy = -d, d do
			for dx = -d, d do
				if math.max(math.abs(dx), math.abs(dy)) == d then
					local q2 = Position(p.x + dx, p.y + dy, p.z)
					local nada = true
					for _, e in ipairs(evitar) do if e and e.x == q2.x and e.y == q2.y and e.z == q2.z then nada = false end end
					if nada and libre(q2) then
						local paredes, libres = 0, 0
						for _, v in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
							local w = Position(q2.x + v[1], q2.y + v[2], q2.z)
							if bloquea(w) then paredes = paredes + 1 elseif libre(w) then libres = libres + 1 end
						end
						-- una pared y tres libres: no corta ningún paso
						if paredes == 1 and libres == 3 then return q2 end
					end
				end
			end
		end
	end
	return nil
end

local arranque = GlobalEvent("CorreoArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_correo` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`remitente` INT NOT NULL, `remitente_nombre` VARBINARY(64) NOT NULL,
		`destinatario` INT NOT NULL, `destinatario_nombre` VARBINARY(64) NOT NULL,
		`asunto` VARBINARY(80) NOT NULL DEFAULT '', `cuerpo` VARBINARY(1024) NOT NULL DEFAULT '',
		`adjuntos` BLOB NOT NULL DEFAULT '', `oro` INT NOT NULL DEFAULT 0,
		`creado` INT NOT NULL, `disponible` INT NOT NULL,
		`leido` TINYINT NOT NULL DEFAULT 0, `avisado` TINYINT NOT NULL DEFAULT 0, `devuelta` TINYINT NOT NULL DEFAULT 0,
		`estado` TINYINT NOT NULL DEFAULT 0, `op` INT NOT NULL DEFAULT 0,
		`rec_op` INT NOT NULL DEFAULT 0, `rec_jugador` INT NOT NULL DEFAULT 0, `rec_datos` BLOB NOT NULL DEFAULT '', `rec_oro` INT NOT NULL DEFAULT 0,
		KEY `bandeja` (`destinatario`, `estado`, `disponible`), KEY `remitente` (`remitente`, `estado`),
		KEY `avisos` (`estado`, `avisado`, `disponible`)) ENGINE=InnoDB]])
	C.resolver(true)
	C.caducar()
	-- buzones en las paradas de la Liga (después de ViajeArranque, que coloca a los agentes)
	addEvent(function()
		if not (Viaje and Viaje.DESTINOS) then return end
		local puestos, faltan = 0, {}
		C.posiciones = {}
		for _, b in ipairs(C.EN_MAPA) do
			C.posiciones[#C.posiciones + 1] = b
			local t = Tile(Position(b[1], b[2], b[3]))
			local it
			if t then for _, id in ipairs(C.BUZON_IDS) do it = t:getItemById(id); if it then break end end end
			if it then nombrarBuzon(it) end
		end
		for _, d in ipairs(Viaje.DESTINOS) do
			if C.BUZONES[d.id] then
				local base = d.npcP or Position(d.npc[1], d.npc[2], d.npc[3])
				local hueco = buscarHueco(base, { d.npcP, d.llegadaP })
				local it = hueco and Game.createItem(C.BUZON_NUEVO, 1, hueco)
				if it then
					nombrarBuzon(it)
					puestos = puestos + 1
					C.posiciones[#C.posiciones + 1] = { hueco.x, hueco.y, hueco.z }
					log("buzón de {} en {}", d.id, hueco:toString())
				else
					faltan[#faltan + 1] = d.id
				end
			end
		end
		if #faltan > 0 then logger.warn("[Correo] sin sitio para el buzón: {}", table.concat(faltan, ", ")) end
		log("{} buzones de la Liga puestos junto a sus agentes", puestos)
	end, 3000)
	return true
end
arranque:register()
