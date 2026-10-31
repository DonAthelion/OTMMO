-- Tocadiscos: música de YouTube por proximidad dentro de las casas (plan Portador de Luz, parte 5; vault
-- OT-MMO/premium/plan-portador-y-casas.md). 31-oct-2026.
--
-- INTERRUPTOR: Tocadiscos.ACTIVO. false = no hace nada (ni tablas, ni opcode, ni receta de Carpintería, ni «/tocadiscos»).
-- Encenderlo DESPUÉS de publicar: el cliente con game_tocadiscos (web y Windows), la página del reproductor
-- (web/tocadiscos, ruta /tocadiscos/ del Caddy de otmmo-web, SIN aislamiento COEP) y el launcher con el puente.
--
-- Quién hace qué:
--   · Este script: el objeto, quién puede ponerlo y usarlo, qué suena en cada tocadiscos (vídeo, quién lo puso, desde
--     cuándo, cola corta) y a quién se lo dice. NO reproduce nada ni habla con YouTube: solo guarda el id del vídeo.
--   · Cliente (game_tocadiscos): calcula el volumen por distancia y se lo pasa al reproductor (en el navegador, la capa
--     HTML de web/tocadiscos/puente.js; en Windows, ValdrenLauncher) por un archivo del directorio de escritura.
--   · El reproductor de YouTube SIEMPRE se ve (mínimo 200×200, términos de la API de YouTube): no hay audio escondido.
--
-- El objeto: la «santa music box» de Tibia, 20313 parado / 20314 sonando, con el atributo propio «tocadiscos». Lo
-- fabrica la Carpintería (crafteo.lua, receta «Tocadiscos»). Solo se coloca en el suelo de una casa donde el jugador es
-- dueño o subinquilino (house:canEditAccessList(GUEST_LIST), como el marco de fotos) y solo ellos lo mueven y lo usan.
-- Un tocadiscos sonando por casa.
--
-- Se oye en Tocadiscos.RADIO casillas del mismo piso; fuera de la casa, amortiguado (Tocadiscos.FUERA del volumen; 0 =
-- solo dentro). El servidor dice a cada cliente si está dentro o fuera; la distancia la mide el cliente al moverse.
--
-- Sincronía: el servidor manda los ms que lleva sonando EN EL MOMENTO de mandarlo (no la hora de inicio): así no hace
-- falta que el reloj del jugador esté en hora. El cliente suma lo que tarde en pasárselo al reproductor.
--
-- Fin de la canción: YouTube no le dice la duración al servidor. El primer oyente que la sabe la manda («D»); con ella
-- el servidor pasa a la siguiente de la cola cuando toca. Directos (duración 0) suenan hasta que alguien los pare.
--
-- Moderación (registro y lista negra): tablas otmmo_tocadiscos_* (ver TABLAS; misma definición en
-- server/sql/20261031_tocadiscos.sql). El panel (/ot-admin/tocadiscos) bloquea vídeos y apaga tocadiscos escribiendo en
-- otmmo_tocadiscos_bloqueados y otmmo_tocadiscos_ordenes; este script lo lee cada pocos segundos. En el juego, el staff
-- tiene «/tocadiscos» (ver más abajo).
--
-- Opcode 165 (texto, campos con ^ y filas con ~):
--   cliente → servidor  P|x^y^z^enlace (poner ya) · C|x^y^z^enlace (a la cola) · S|x^y^z (parar y vaciar la cola)
--                       N|x^y^z (siguiente) · K|x^y^z^n (quitar el n.º n de la cola) · W|x^y^z (abrir la ventana)
--                       D|x^y^z^seq^segundos (duración) · E|x^y^z^seq^código (el reproductor no puede con ese vídeo)
--                       H (hola: al empezar la partida; vuelve «I» y se le cuenta otra vez lo que suena)
--   servidor → cliente  I|radio^fuera^cola (al entrar: el módulo se enciende; fuera en %)
--                       T|x^y^z^vid^autor^transcurrido_ms^dentro^seq (suena; al entrar en el radio o al cambiar)
--                       F|x^y^z^dentro (entra o sale de la casa) · X|x^y^z (deja de oírse: parado o fuera del radio)
--                       V|x^y^z|vid^autor^transcurrido_ms^duracion^seq|vid^autor~… (ventana: lo que suena y la cola)
--                       A|aviso (error) · O|aviso (hecho)

Tocadiscos = Tocadiscos or {}
local T = Tocadiscos

T.ACTIVO = true -- 31-oct: publicado
T.OPCODE = 165
T.PARADO = 20313
T.SONANDO = 20314
T.NOMBRE = "tocadiscos"
T.RADIO = 8               -- casillas, mismo piso
T.FUERA = 35              -- % del volumen fuera de la casa (0 = solo se oye dentro)
T.COLA = 5                -- canciones en cola como mucho
T.CAMBIO_MS = 4000        -- un cambio (poner, cola, siguiente, parar) cada 4 s por jugador
T.CAMBIOS_HORA = 60       -- y 60 por hora y jugador
T.DURACION_MAX = 3 * 3600 -- una duración mayor se toma como esta
T.TICK_MS = 1000
T.ORDENES_CADA = 5        -- ticks entre lecturas de órdenes del panel
T.BLOQUEOS_CADA = 30      -- ticks entre recargas de la lista negra
T.ENLACE_MAX = 300

local function log(fmt, ...)
	logger.info("[Tocadiscos] " .. fmt, ...)
end

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function sql(q)
	local ok, res = pcall(db.query, q)
	if not ok or not res then
		logger.error("[Tocadiscos] consulta fallida: {} ({})", tostring(res), q:sub(1, 160))
		return false
	end
	return true
end

local function filas(q, f)
	local ok, r = pcall(db.storeQuery, q)
	if not ok or not r then
		return
	end
	repeat
		f(r)
	until not Result.next(r)
	Result.free(r)
end

local function limpio(s)
	return (tostring(s or ""):gsub("[|^~\r\n]", " "))
end

local function enviar(player, texto)
	player:sendExtendedOpcode(T.OPCODE, texto)
end

local function aviso(player, texto)
	enviar(player, "A|" .. limpio(texto))
end

-- lo que salió bien (el cliente lo pinta en oro, no en rojo)
local function bien(player, texto)
	enviar(player, "O|" .. limpio(texto))
end

local function clavePos(p)
	return ("%d^%d^%d"):format(p.x, p.y, p.z)
end

local function leerPos(s)
	local x, y, z, resto = (s or ""):match("^(%d+)%^(%d+)%^(%d+)%^?(.*)$")
	if not x then
		return nil
	end
	return Position(tonumber(x), tonumber(y), tonumber(z)), resto
end

-- ── Enlaces de YouTube ────────────────────────────────────────────────────────────────────────────────────────────
-- Solo youtube.com (www, m, music) y youtu.be; de ahí sale el id de 11 caracteres. El reproductor monta su propia URL
-- con ese id: nada de lo que escribe el jugador llega a ninguna página.
local HOSTS = { ["youtube.com"] = true, ["www.youtube.com"] = true, ["m.youtube.com"] = true, ["music.youtube.com"] = true }

function T.idDeEnlace(s)
	s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" or #s > T.ENLACE_MAX then
		return nil
	end
	local resto = s:gsub("^[Hh][Tt][Tt][Pp][Ss]?://", "")
	local host, ruta = resto:match("^([^/%?#]+)(.*)$")
	if not host then
		return nil
	end
	host = host:lower()
	local id
	if host == "youtu.be" or host == "www.youtu.be" then
		id = ruta:match("^/([%w_-]+)")
	elseif HOSTS[host] then
		local q = ruta:match("^/watch%?([^#]*)")
		if q then
			id = ("&" .. q):match("&v=([%w_-]+)")
		else
			id = ruta:match("^/shorts/([%w_-]+)") or ruta:match("^/embed/([%w_-]+)") or ruta:match("^/live/([%w_-]+)")
		end
	end
	if id and #id == 11 then
		return id
	end
	return nil
end

-- ── El objeto ─────────────────────────────────────────────────────────────────────────────────────────────────────
function T.esTocadiscos(item)
	if not item or not item.getId then
		return false
	end
	local id = item:getId()
	return (id == T.PARADO or id == T.SONANDO) and item:getCustomAttribute("tocadiscos") ~= nil
end

--- Convierte un 20313 recién creado en un tocadiscos (lo llama crafteo.lua al fabricarlo).
function T.marcar(item)
	if not item or item:getId() ~= T.PARADO then
		return
	end
	item:setCustomAttribute("tocadiscos", 1)
	item:setAttribute(ITEM_ATTRIBUTE_NAME, cp(T.NOMBRE))
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Colócalo en el suelo de tu casa y úsalo para poner música de YouTube."))
end

local function casaDe(pos)
	local t = Tile(pos)
	return t and t:getHouse() or nil
end

local function puedeEditar(player, pos)
	local h = casaDe(pos)
	return h ~= nil and h:canEditAccessList(GUEST_LIST, player)
end

local function tocadiscosEn(pos)
	local t = Tile(pos)
	if not t then
		return nil
	end
	for _, it in ipairs(t:getItems() or {}) do
		if T.esTocadiscos(it) then
			return it
		end
	end
	return nil
end

-- ── Estado ────────────────────────────────────────────────────────────────────────────────────────────────────────
-- activos[clave] = { pos, casa (id), vid, autor, guid, inicio (ms), seq, dur (s, 0 = no se sabe), cola = { {vid, autor,
-- guid} }, oyentes = { [guid] = dentro } }
local activos = {}
local seqGlobal = 0
local bloqueados = {}          -- [vid] = motivo
local ultimoCambio, cambiosHora = {}, {}

local function ahoraMs()
	return systemTime()
end

local function lineaT(a, dentro)
	return table.concat({ "T|" .. clavePos(a.pos), a.vid, limpio(a.autor), math.max(0, ahoraMs() - a.inicio), dentro and 1 or 0, a.seq }, "^")
end

local function lineaVentana(clave, a, pos)
	local actual, cola = "", {}
	if a then
		actual = table.concat({ a.vid, limpio(a.autor), math.max(0, ahoraMs() - a.inicio), a.dur, a.seq }, "^")
		for _, c in ipairs(a.cola) do
			cola[#cola + 1] = c.vid .. "^" .. limpio(c.autor)
		end
	end
	return ("V|%s|%s|%s"):format(clavePos(pos), actual, table.concat(cola, "~"))
end

local function registrar(player, accion, vid, pos, casa)
	sql(("INSERT INTO `otmmo_tocadiscos_registro` (`fecha`, `player_id`, `nombre`, `accion`, `video_id`, `x`, `y`, `z`, `house_id`) VALUES (%d, %d, %s, %s, %s, %d, %d, %d, %d)")
		:format(os.time(), player and player:getGuid() or 0, db.escapeString(player and player:getName() or "staff"), db.escapeString(accion),
			db.escapeString(vid or ""), pos.x, pos.y, pos.z, casa or 0))
end

local function guardarSonando(a)
	sql(("REPLACE INTO `otmmo_tocadiscos_sonando` (`clave`, `x`, `y`, `z`, `house_id`, `video_id`, `player_id`, `nombre`, `inicio`, `cola`) VALUES (%s, %d, %d, %d, %d, %s, %d, %s, %d, %d)")
		:format(db.escapeString(clavePos(a.pos)), a.pos.x, a.pos.y, a.pos.z, a.casa, db.escapeString(a.vid), a.guid, db.escapeString(a.autor),
			math.floor(a.inicio / 1000), #a.cola))
end

local function transformar(pos, id)
	local it = tocadiscosEn(pos)
	if it and it:getId() ~= id then
		it:transform(id)
	end
end

-- Para todo: avisa a los oyentes, devuelve el objeto a «parado» y lo quita de la tabla de lo que suena.
local function parar(clave, motivo)
	local a = activos[clave]
	if not a then
		return
	end
	activos[clave] = nil
	for guid in pairs(a.oyentes) do
		local p = Player(guid)
		if p then
			enviar(p, "X|" .. clavePos(a.pos))
			if motivo and puedeEditar(p, a.pos) then
				aviso(p, motivo)
			end
		end
	end
	transformar(a.pos, T.PARADO)
	sql(("DELETE FROM `otmmo_tocadiscos_sonando` WHERE `clave` = %s"):format(db.escapeString(clave)))
end

-- Empieza la siguiente canción (o la primera). Los oyentes la reciben en el próximo repaso (como mucho 1 s).
local function empezar(a, c)
	seqGlobal = seqGlobal + 1
	a.vid, a.autor, a.guid, a.inicio, a.seq, a.dur = c.vid, c.autor, c.guid, ahoraMs(), seqGlobal, 0
	a.oyentes = {} -- se les vuelve a mandar «T» con la canción nueva
	transformar(a.pos, T.SONANDO)
	guardarSonando(a)
end

local function siguiente(clave)
	local a = activos[clave]
	if not a then
		return
	end
	local c = table.remove(a.cola, 1)
	if not c then
		return parar(clave, nil)
	end
	-- avisa a los que ya oían de que cambia (si no, el cliente sigue con la anterior hasta el repaso)
	for guid in pairs(a.oyentes) do
		local p = Player(guid)
		if p then
			enviar(p, "X|" .. clavePos(a.pos))
		end
	end
	empezar(a, c)
end

-- ── Acciones del jugador ──────────────────────────────────────────────────────────────────────────────────────────
local function ventana(player, pos)
	local clave = clavePos(pos)
	enviar(player, lineaVentana(clave, activos[clave], pos))
end

-- Comprobaciones comunes: hay tocadiscos, está cerca y es de su casa. Devuelve el objeto y la casa.
local function comprobar(player, pos)
	local it = pos and tocadiscosEn(pos)
	if not it then
		aviso(player, "Ahí no hay un tocadiscos.")
		return nil
	end
	local yo = player:getPosition()
	if yo.z ~= pos.z or yo:getDistance(pos) > T.RADIO then
		aviso(player, "Acércate al tocadiscos.")
		return nil
	end
	if not puedeEditar(player, pos) then
		aviso(player, "Solo el dueño de la casa o sus subinquilinos pueden usar el tocadiscos.")
		return nil
	end
	return it, casaDe(pos)
end

local function frenar(player)
	local guid, t = player:getGuid(), ahoraMs()
	if ultimoCambio[guid] and t - ultimoCambio[guid] < T.CAMBIO_MS then
		aviso(player, "Espera unos segundos antes de volver a cambiar la música.")
		return true
	end
	local h = cambiosHora[guid]
	if not h or t - h.desde > 3600000 then
		h = { desde = t, n = 0 }
		cambiosHora[guid] = h
	end
	if h.n >= T.CAMBIOS_HORA then
		aviso(player, "Has cambiado la música muchas veces en la última hora. Prueba más tarde.")
		return true
	end
	h.n = h.n + 1
	ultimoCambio[guid] = t
	return false
end

-- modo: «ya» (sustituye lo que suena) o «cola»
local function poner(player, pos, enlace, modo)
	local it, casa = comprobar(player, pos)
	if not it then
		return
	end
	local vid = T.idDeEnlace(enlace)
	if not vid then
		return aviso(player, "Ese enlace no es de YouTube. Pega uno de youtube.com o youtu.be.")
	end
	if bloqueados[vid] then
		return aviso(player, "Ese vídeo no se puede poner en los tocadiscos.")
	end
	local clave = clavePos(pos)
	for k, a in pairs(activos) do
		if k ~= clave and a.casa == casa:getId() then
			return aviso(player, "Ya suena otro tocadiscos en esta casa. Páralo antes.")
		end
	end
	if frenar(player) then
		return
	end
	local c = { vid = vid, autor = player:getName(), guid = player:getGuid() }
	local a = activos[clave]
	if a and modo == "cola" then
		if #a.cola >= T.COLA then
			return aviso(player, ("La cola está llena (%d canciones)."):format(T.COLA))
		end
		a.cola[#a.cola + 1] = c
		guardarSonando(a)
		registrar(player, "cola", vid, pos, a.casa)
		bien(player, "Añadida a la cola.")
	else
		if not a then
			a = { pos = pos, casa = casa:getId(), cola = {}, oyentes = {} }
			activos[clave] = a
		else
			for guid in pairs(a.oyentes) do
				local p = Player(guid)
				if p then
					enviar(p, "X|" .. clave)
				end
			end
		end
		empezar(a, c)
		registrar(player, "poner", vid, pos, a.casa)
	end
	ventana(player, pos)
end

local function pararJugador(player, pos)
	if not comprobar(player, pos) then
		return
	end
	local clave = clavePos(pos)
	if not activos[clave] then
		return ventana(player, pos)
	end
	if frenar(player) then
		return
	end
	registrar(player, "parar", activos[clave].vid, pos, activos[clave].casa)
	parar(clave, nil)
	ventana(player, pos)
end

local function saltar(player, pos)
	if not comprobar(player, pos) then
		return
	end
	local clave = clavePos(pos)
	if not activos[clave] or frenar(player) then
		return ventana(player, pos)
	end
	registrar(player, "siguiente", activos[clave].vid, pos, activos[clave].casa)
	siguiente(clave)
	ventana(player, pos)
end

local function quitarDeCola(player, pos, n)
	if not comprobar(player, pos) then
		return
	end
	local a = activos[clavePos(pos)]
	if a and a.cola[n] then
		table.remove(a.cola, n)
		guardarSonando(a)
	end
	ventana(player, pos)
end

local function esOyente(player, a)
	return a and a.oyentes[player:getGuid()] ~= nil
end

local function duracion(player, pos, seq, seg)
	local a = pos and activos[clavePos(pos)]
	if not a or a.seq ~= seq or a.dur > 0 or not esOyente(player, a) then
		return
	end
	if seg and seg > 0 then
		a.dur = math.min(seg, T.DURACION_MAX)
	end
end

local ERRORES = { ["2"] = "el enlace no es válido", ["5"] = "el reproductor no puede con ese vídeo", ["100"] = "el vídeo no existe o es privado",
	["101"] = "su autor no deja reproducirlo fuera de YouTube", ["150"] = "su autor no deja reproducirlo fuera de YouTube",
	["153"] = "YouTube no deja reproducirlo aquí" }

-- El reproductor no puede con el vídeo. Solo se hace caso a quien puede usar el tocadiscos (si no, cualquiera
-- saltaría canciones ajenas diciendo que fallan).
local function errorVideo(player, pos, seq, codigo)
	local a = pos and activos[clavePos(pos)]
	if not a or a.seq ~= seq or not puedeEditar(player, pos) then
		return
	end
	local motivo = ERRORES[codigo] or ("error " .. codigo)
	aviso(player, ("No se puede reproducir ese vídeo: %s."):format(motivo))
	registrar(player, "error " .. codigo, a.vid, pos, a.casa)
	siguiente(clavePos(pos))
end

-- ── Repaso cada segundo ───────────────────────────────────────────────────────────────────────────────────────────
local function repasar(clave, a, t)
	if not tocadiscosEn(a.pos) then
		return parar(clave, nil)
	end
	if a.dur > 0 and t > a.inicio + a.dur * 1000 + 1500 then
		siguiente(clave)
		a = activos[clave]
		if not a then
			return
		end
	end
	local nuevos = {}
	for _, p in ipairs(Game.getSpectators(a.pos, false, true, T.RADIO, T.RADIO, T.RADIO, T.RADIO) or {}) do
		local pp = p:getPosition()
		if pp.z == a.pos.z then
			local h = casaDe(pp)
			local dentro = h ~= nil and h:getId() == a.casa
			if dentro or T.FUERA > 0 then
				local guid = p:getGuid()
				nuevos[guid] = dentro
				local antes = a.oyentes[guid]
				if antes == nil then
					enviar(p, lineaT(a, dentro))
				elseif antes ~= dentro then
					enviar(p, ("F|%s^%d"):format(clavePos(a.pos), dentro and 1 or 0))
				end
			end
		end
	end
	for guid in pairs(a.oyentes) do
		if nuevos[guid] == nil then
			local p = Player(guid)
			if p then
				enviar(p, "X|" .. clavePos(a.pos))
			end
		end
	end
	a.oyentes = nuevos
end

local function cargarBloqueos()
	local b = {}
	filas("SELECT `video_id`, `motivo` FROM `otmmo_tocadiscos_bloqueados`", function(r)
		b[Result.getString(r, "video_id")] = Result.getString(r, "motivo")
	end)
	bloqueados = b
	-- lo bloqueado deja de sonar y sale de las colas
	for clave, a in pairs(activos) do
		for i = #a.cola, 1, -1 do
			if bloqueados[a.cola[i].vid] then
				table.remove(a.cola, i)
			end
		end
		if bloqueados[a.vid] then
			siguiente(clave)
		end
	end
end

function T.bloquear(vid, motivo, moderador)
	sql(("REPLACE INTO `otmmo_tocadiscos_bloqueados` (`video_id`, `motivo`, `moderador`, `fecha`) VALUES (%s, %s, %s, %d)")
		:format(db.escapeString(vid), db.escapeString(motivo or ""), db.escapeString(moderador or ""), os.time()))
	cargarBloqueos()
end

function T.apagar(clave, quien)
	local a = activos[clave]
	if not a then
		return false
	end
	registrar(nil, "apagado por " .. (quien or "staff"), a.vid, a.pos, a.casa)
	a.cola = {}
	parar(clave, "El staff ha apagado este tocadiscos.")
	return true
end

-- Órdenes del panel: apagar un tocadiscos (por clave «x^y^z») o volver a leer la lista negra.
local function leerOrdenes()
	local hechas, recargar = {}, false
	filas("SELECT `id`, `accion`, `clave`, `moderador` FROM `otmmo_tocadiscos_ordenes` WHERE `hecho` = 0 ORDER BY `id` LIMIT 20", function(r)
		local accion = Result.getString(r, "accion")
		if accion == "apagar" then
			T.apagar(Result.getString(r, "clave"), Result.getString(r, "moderador"))
		elseif accion == "bloqueos" then
			recargar = true
		end
		hechas[#hechas + 1] = Result.getNumber(r, "id")
	end)
	if #hechas > 0 then
		sql(("UPDATE `otmmo_tocadiscos_ordenes` SET `hecho` = 1 WHERE `id` IN (%s)"):format(table.concat(hechas, ",")))
	end
	return recargar
end

-- ── Arranque y eventos (solo con el interruptor encendido) ────────────────────────────────────────────────────────
if not T.ACTIVO then
	return
end

local TABLAS = {
	[[CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_registro` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `fecha` INT NOT NULL, `player_id` INT NOT NULL, `nombre` VARCHAR(255) NOT NULL DEFAULT '',
	`accion` VARCHAR(40) NOT NULL, `video_id` VARCHAR(16) NOT NULL DEFAULT '', `x` INT NOT NULL, `y` INT NOT NULL, `z` TINYINT NOT NULL,
	`house_id` INT NOT NULL DEFAULT 0, KEY `fecha` (`fecha`), KEY `video` (`video_id`), KEY `jugador` (`player_id`, `fecha`))
	ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	[[CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_bloqueados` (
	`video_id` VARCHAR(16) NOT NULL PRIMARY KEY, `motivo` VARCHAR(255) NOT NULL DEFAULT '', `moderador` VARCHAR(100) NOT NULL DEFAULT '',
	`fecha` INT NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	[[CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_sonando` (
	`clave` VARCHAR(32) NOT NULL PRIMARY KEY, `x` INT NOT NULL, `y` INT NOT NULL, `z` TINYINT NOT NULL, `house_id` INT NOT NULL,
	`video_id` VARCHAR(16) NOT NULL, `player_id` INT NOT NULL, `nombre` VARCHAR(255) NOT NULL DEFAULT '', `inicio` INT NOT NULL,
	`cola` TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	[[CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_ordenes` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `accion` VARCHAR(20) NOT NULL, `clave` VARCHAR(32) NOT NULL DEFAULT '',
	`moderador` VARCHAR(100) NOT NULL DEFAULT '', `fecha` INT NOT NULL, `hecho` TINYINT NOT NULL DEFAULT 0, KEY `cola` (`hecho`, `id`))
	ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
}
for _, t in ipairs(TABLAS) do
	sql(t)
end
-- tras un reinicio no suena nada (el estado vive en memoria): lo que quedara en la tabla es de antes
sql("DELETE FROM `otmmo_tocadiscos_sonando`")
sql("UPDATE `otmmo_tocadiscos_ordenes` SET `hecho` = 1 WHERE `hecho` = 0")
cargarBloqueos()
log("encendido: objeto {}/{}, radio {}, fuera {}%", T.PARADO, T.SONANDO, T.RADIO, T.FUERA)

local op = CreatureEvent("TocadiscosOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= T.OPCODE then
		return
	end
	local c, resto = buffer:match("^(%a)|?(.*)$")
	if c == "H" then
		-- el cliente acaba de entrar (también al reconectar, que en Canary no pasa por onLogin): se le vuelve a
		-- encender el módulo y a contar lo que suena cerca
		enviar(player, ("I|%d^%d^%d"):format(T.RADIO, T.FUERA, T.COLA))
		for _, a in pairs(activos) do
			a.oyentes[player:getGuid()] = nil
		end
		return
	end
	local pos, mas = leerPos(resto)
	if not pos then
		return
	end
	if c == "P" then
		poner(player, pos, mas, "ya")
	elseif c == "C" then
		poner(player, pos, mas, "cola")
	elseif c == "S" then
		pararJugador(player, pos)
	elseif c == "N" then
		saltar(player, pos)
	elseif c == "K" then
		quitarDeCola(player, pos, tonumber(mas) or 0)
	elseif c == "W" then
		if comprobar(player, pos) then
			ventana(player, pos)
		end
	elseif c == "D" then
		local seq, seg = mas:match("^(%d+)%^(%d+)")
		duracion(player, pos, tonumber(seq), tonumber(seg))
	elseif c == "E" then
		local seq, cod = mas:match("^(%d+)%^(%d+)")
		errorVideo(player, pos, tonumber(seq), cod or "0")
	end
end
op:register()

local entrar = CreatureEvent("TocadiscosLogin")
function entrar.onLogin(player)
	player:registerEvent("TocadiscosOpcode")
	enviar(player, ("I|%d^%d^%d"):format(T.RADIO, T.FUERA, T.COLA))
	return true
end
entrar:register()

local salir = CreatureEvent("TocadiscosLogout")
function salir.onLogout(player)
	local guid = player:getGuid()
	ultimoCambio[guid], cambiosHora[guid] = nil, nil
	for _, a in pairs(activos) do
		a.oyentes[guid] = nil
	end
	return true
end
salir:register()

local ticks = 0
local ronda = GlobalEvent("TocadiscosRonda")
function ronda.onThink(interval)
	ticks = ticks + 1
	if ticks % T.ORDENES_CADA == 0 then
		if leerOrdenes() then
			cargarBloqueos()
		end
	end
	if ticks % T.BLOQUEOS_CADA == 0 then
		cargarBloqueos()
	end
	local t = ahoraMs()
	local claves = {}
	for clave in pairs(activos) do
		claves[#claves + 1] = clave
	end
	for _, clave in ipairs(claves) do
		local a = activos[clave]
		if a then
			repasar(clave, a, t)
		end
	end
	return true
end
ronda:interval(T.TICK_MS)
ronda:register()

-- Usar: el dueño o un subinquilino abre la ventana; los demás ven qué suena.
local usar = Action()
function usar.onUse(player, item, fromPosition)
	-- 31-oct: un 20313 sin la marca (p. ej. llegado por correo, que no guarda atributos propios) la recibe al usarlo en el
	-- suelo de una casa donde quien lo usa puede editar; fuera de una casa sigue siendo la caja de música de Tibia
	if item and item.getId and item:getId() == T.PARADO and item:getCustomAttribute("tocadiscos") == nil then
		local p = item:getPosition()
		if p.x ~= CONTAINER_POSITION and puedeEditar(player, p) then
			T.marcar(item)
		end
	end
	if not T.esTocadiscos(item) then
		return false
	end
	local pos = item:getPosition()
	if pos.x == CONTAINER_POSITION or item:getTopParent() == player then
		aviso(player, "Coloca el tocadiscos en el suelo de tu casa y úsalo para poner música.")
		return true
	end
	local a = activos[clavePos(pos)]
	if not a and item:getId() == T.SONANDO then
		item:transform(T.PARADO) -- quedó «sonando» de antes de un reinicio
	end
	if puedeEditar(player, pos) then
		ventana(player, pos)
	elseif a then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Suena una canción que ha puesto %s."):format(a.autor))
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Un tocadiscos en silencio.")
	end
	return true
end
usar:id(T.PARADO, T.SONANDO)
usar:register()

-- Solo en el suelo de tu casa (dueño o subinquilino) y solo ellos lo mueven.
local cbMover = EventCallback("TocadiscosMover")
function cbMover.playerOnMoveItem(player, item, count, fromPos, toPos, fromCylinder, toCylinder)
	if not T.esTocadiscos(item) then
		return true
	end
	if fromPos.x ~= CONTAINER_POSITION and casaDe(fromPos) and not puedeEditar(player, fromPos) then
		player:sendCancelMessage(cp("Solo el dueño de la casa o sus subinquilinos pueden mover el tocadiscos."))
		return false
	end
	if toPos.x ~= CONTAINER_POSITION and not puedeEditar(player, toPos) then
		player:sendCancelMessage(cp("El tocadiscos solo se coloca dentro de tu casa (dueño o subinquilino)."))
		return false
	end
	return true
end
cbMover:register()

-- Al moverlo deja de sonar (también si se lo lleva a la mochila).
local cbMovido = EventCallback("TocadiscosMovido")
function cbMovido.playerOnItemMoved(player, item, count, fromPos, toPos, fromCylinder, toCylinder)
	if not T.esTocadiscos(item) then
		return
	end
	if fromPos.x ~= CONTAINER_POSITION and activos[clavePos(fromPos)] then
		local a = activos[clavePos(fromPos)]
		registrar(player, "movido", a.vid, fromPos, a.casa)
		a.cola = {}
		parar(clavePos(fromPos), nil)
	end
	if item:getId() == T.SONANDO then
		item:transform(T.PARADO)
	end
end
cbMovido:register()

-- /tocadiscos (staff): lista lo que suena · apagar [x y z] (sin posición: el más cercano) · bloquear enlace|id [motivo]
-- · desbloquear id
local cmd = TalkAction("/tocadiscos")
function cmd.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	local que, resto = (param or ""):match("^%s*(%S*)%s*(.-)%s*$")
	if que == "" or que == "lista" then
		local n = 0
		for clave, a in pairs(activos) do
			n = n + 1
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("%s · casa %d · %s · puesto por %s · %d s · cola %d"):format(clave:gsub("%^", ","), a.casa, a.vid,
				a.autor, math.floor((ahoraMs() - a.inicio) / 1000), #a.cola))
		end
		if n == 0 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No suena ningún tocadiscos.")
		end
	elseif que == "apagar" then
		local x, y, z = resto:match("^(%d+)[%s,]+(%d+)[%s,]+(%d+)$")
		local clave
		if x then
			clave = ("%d^%d^%d"):format(x, y, z)
		else
			local yo, mejor = player:getPosition(), nil
			for k, a in pairs(activos) do
				local d = a.pos.z == yo.z and yo:getDistance(a.pos) or 999
				if d <= 15 and (not mejor or d < mejor) then
					mejor, clave = d, k
				end
			end
		end
		if clave and T.apagar(clave, player:getName()) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Tocadiscos apagado.")
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "No hay ningún tocadiscos sonando ahí (o a 15 casillas).")
		end
	elseif que == "bloquear" then
		local enlace, motivo = resto:match("^(%S+)%s*(.*)$")
		local vid = enlace and (T.idDeEnlace(enlace) or (enlace:match("^[%w_-]+$") and #enlace == 11 and enlace))
		if not vid then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Uso: /tocadiscos bloquear enlace-o-id [motivo]")
		else
			T.bloquear(vid, motivo, player:getName())
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Vídeo %s bloqueado en los tocadiscos."):format(vid))
		end
	elseif que == "desbloquear" then
		local vid = T.idDeEnlace(resto) or resto
		sql(("DELETE FROM `otmmo_tocadiscos_bloqueados` WHERE `video_id` = %s"):format(db.escapeString(vid)))
		cargarBloqueos()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Vídeo %s desbloqueado."):format(vid))
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "/tocadiscos [lista] · apagar [x y z] · bloquear enlace [motivo] · desbloquear id")
	end
	return true
end
cmd:separator(" ")
cmd:groupType("gamemaster")
cmd:register()
