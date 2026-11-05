-- Anuncios del servidor: banner arriba al centro de la pantalla (cliente modules/game_anuncios, opcode 147).
-- Diseño: vault OT-MMO/panel/anuncios.md. Los crean el panel web (tools/panel, /ot-admin/anuncios), el Admin Panel del
-- juego (game_admin, tarjeta «Anuncios», opcode 140 «W|…» que reenvía admin.lua) y los reinicios programados
-- (tools/panel/reinicio-programado.py: un anuncio «mantenimiento» con cuenta atrás).
--
-- Tabla otmmo_anuncios (la crean este script y tools/panel/lib/anuncios.ts, MISMO DDL): una fila por anuncio. Se emite
-- cuando estado = 'pendiente' y proximo <= ahora (UNIX, UTC). Tras emitir: «una vez» pasa a 'emitido'; «diario» suma
-- 24 h a proximo y «intervalo» cada_min minutos, hasta «hasta» (0 = sin fin, solo diario). Una emisión que llega con
-- más de CADUCA s de retraso (servidor caído) no se emite: la de una vez queda 'caducado' y la repetible salta a la
-- siguiente. El texto de la BD está en UTF-8 (lo convierte a cp1252 texto_cp1252.lua al enviarlo).
--
-- Cliente (opcode 147):
--   cliente -> servidor «H»: el cliente tiene game_anuncios. A quien no lo dijo (cliente viejo en caché) se le manda
--                            el aviso como mensaje de texto clásico (MESSAGE_GAME_HIGHLIGHT), como antes.
--   servidor -> cliente «N|id|tipo|duración_s|cuenta_s|sonido|título|texto»: cuenta_s = segundos que faltan hasta el
--                            final de la cuenta atrás (0 = sin cuenta atrás). Al entrar se recibe el mantenimiento
--                            vigente (el reinicio que viene) con lo que le quede.
-- Discord: la primera emisión de cada anuncio (y cada una de los de una vez) va a la cola otmmo_discord_anuncios; el
-- bot (tools/bot/juego.js) la publica en #avisos con quién lo mandó y la hora.
-- Latido: otmmo_anuncios_estado.latido = os.time() cada LATIDO s. reinicio-programado.py lo mira: sin latido reciente
-- (servidor sin este script) sigue escribiendo en otmmo_avisos (dungeon_admin.lua) como antes.
-- Todo en pcall: un fallo aquí no puede romper nada más.

Anuncios = Anuncios or {}
local A = Anuncios

local OPCODE = 147
local OPCODE_ADMIN = 140 -- admin.lua (Admin Panel del juego)
local CICLO_MS = 5000
local LATIDO = 30
local CADUCA = 600
local ZONA = -7 * 3600 -- America/Mazatlan (UTC-7 fijo, sin horario de verano desde 2022): horas del Admin Panel
local TITULO_MAX, TEXTO_MAX = 40, 160

A.TIPOS = { "aviso", "evento", "mantenimiento", "celebracion" }
local ES_TIPO = { aviso = true, evento = true, mantenimiento = true, celebracion = true }
local ETIQUETA = { aviso = "Aviso", evento = "Evento", mantenimiento = "Mantenimiento", celebracion = "Celebración" }
A.SONIDOS = { "fanfarria", "campana", "acierto", "alerta", "cuerno" } -- client/otclient/data/sounds/anuncios/*.ogg
local ES_SONIDO = { fanfarria = true, campana = true, acierto = true, alerta = true, cuerno = true }
A.DURACION = { aviso = 8, evento = 10, mantenimiento = 10, celebracion = 8 }
A.SONIDO = { aviso = "campana", evento = "cuerno", mantenimiento = "alerta", celebracion = "fanfarria" }

A.clientes = A.clientes or {} -- [creatureId] = true: tiene game_anuncios
A.vigente = A.vigente or nil -- { fila, fin }: último mantenimiento con cuenta atrás

local function sql(q)
	local ok, err = pcall(db.query, q)
	if not ok then
		logger.error("[Anuncios] {}", tostring(err))
	end
	return ok
end

local DDL = [[CREATE TABLE IF NOT EXISTS `otmmo_anuncios` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `tipo` VARCHAR(16) NOT NULL, `titulo` VARCHAR(80) NOT NULL,
	`texto` VARCHAR(320) NOT NULL DEFAULT '', `duracion` INT NOT NULL DEFAULT 8, `sonido` VARCHAR(16) NOT NULL DEFAULT '',
	`destino` VARCHAR(8) NOT NULL DEFAULT 'todos', `destino_valor` VARCHAR(64) NOT NULL DEFAULT '',
	`nivel_min` INT NOT NULL DEFAULT 0, `cuenta` INT NOT NULL DEFAULT 0, `repetir` VARCHAR(10) NOT NULL DEFAULT 'no',
	`cada_min` INT NOT NULL DEFAULT 0, `hasta` INT NOT NULL DEFAULT 0, `proximo` INT NOT NULL,
	`estado` VARCHAR(12) NOT NULL DEFAULT 'pendiente', `emisiones` INT NOT NULL DEFAULT 0, `ultimo` INT NOT NULL DEFAULT 0,
	`alcance` INT NOT NULL DEFAULT 0, `espejo_discord` TINYINT NOT NULL DEFAULT 1, `origen` VARCHAR(12) NOT NULL DEFAULT 'panel',
	`creado_por` VARCHAR(100) NOT NULL DEFAULT '', `creado_por_id` VARCHAR(64) NOT NULL DEFAULT '', `creado` INT NOT NULL,
	KEY `cola` (`estado`, `proximo`), KEY `autor` (`creado_por_id`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
local DDL_ESTADO = [[CREATE TABLE IF NOT EXISTS `otmmo_anuncios_estado` (
	`clave` VARCHAR(32) NOT NULL PRIMARY KEY, `valor` MEDIUMTEXT NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
-- mismo DDL en tools/bot/bd.js
local DDL_DISCORD = [[CREATE TABLE IF NOT EXISTS `otmmo_discord_anuncios` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `anuncio_id` INT NOT NULL, `tipo` VARCHAR(16) NOT NULL,
	`titulo` VARCHAR(80) NOT NULL, `texto` VARCHAR(320) NOT NULL DEFAULT '', `por` VARCHAR(100) NOT NULL DEFAULT '',
	`destino` VARCHAR(100) NOT NULL DEFAULT '', `repite` VARCHAR(100) NOT NULL DEFAULT '', `fin` INT NOT NULL DEFAULT 0,
	`fecha` INT NOT NULL, `enviado` TINYINT(1) NOT NULL DEFAULT 0, KEY `pendientes` (`enviado`, `id`))
	ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

-- Texto ---------------------------------------------------------------------------------------------------------------
-- Una línea, sin «|» (separa campos del opcode) ni códigos de control.
local function limpio(s)
	s = tostring(s or ""):gsub("[%c]", " "):gsub("|", "/"):gsub("%s+", " ")
	return (s:gsub("^ ", ""):gsub(" $", ""))
end

local function largoUtf8(s)
	local _, n = s:gsub("[^\128-\191]", "")
	return n
end

local function cortarUtf8(s, n)
	if largoUtf8(s) <= n then
		return s
	end
	local i, c = 1, 0
	while i <= #s do
		c = c + 1
		if c > n then
			return s:sub(1, i - 1)
		end
		local b = s:byte(i)
		i = i + (b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1)
	end
	return s
end

-- Lo que teclea el Admin Panel llega en cp1252; la BD guarda UTF-8. (0x80-0x9F de cp1252: solo los habituales.)
local CP_ALTO = { [128] = "\226\130\172", [133] = "...", [145] = "'", [146] = "'", [147] = '"', [148] = '"',
	[150] = "-", [151] = "-" }
local function deCp1252(s)
	return (s:gsub("[\128-\255]", function(c)
		local b = c:byte()
		if b < 160 then
			return CP_ALTO[b] or "?"
		end
		return string.char(192 + math.floor(b / 64), 128 + b % 64)
	end))
end
local function esUtf8(s)
	return not s:find("[\128-\255]") or (s:gsub("[\194-\244][\128-\191]+", ""):find("[\128-\255]") == nil)
end

local function jsonTexto(s)
	return '"' .. tostring(s or ""):gsub('[%c"\\]', function(c)
		return c == '"' and '\\"' or c == "\\" and "\\\\" or " "
	end) .. '"'
end

-- Destino --------------------------------------------------------------------------------------------------------------
local function llega(p, f)
	if f.destino == "nivel" then
		return p:getLevel() >= (f.nivel_min or 0)
	end
	if f.destino == "zona" then
		return Zonas and Zonas.dentro and Zonas.dentro(p:getPosition(), f.destino_valor) or false
	end
	return true
end

local function textoDestino(f)
	if f.destino == "nivel" then
		return ("Nivel %d o más"):format(f.nivel_min or 0)
	end
	if f.destino == "zona" then
		return "Zona: " .. f.destino_valor
	end
	return ""
end

local function hhmm(t)
	return os.date("!%H:%M", t + ZONA)
end

local function textoRepite(f)
	if f.repetir == "diario" then
		return "Cada día a las " .. hhmm(f.proximo) .. (f.hasta > 0 and (" hasta el " .. os.date("!%d/%m", f.hasta + ZONA)) or "")
	end
	if f.repetir == "intervalo" then
		return ("Cada %d min hasta las %s"):format(f.cada_min, hhmm(f.hasta))
	end
	return ""
end

local function mmss(s)
	return ("%02d:%02d"):format(math.floor(s / 60), s % 60)
end

-- Envío ----------------------------------------------------------------------------------------------------------------
local function enviarA(p, f, fin)
	local cuenta = fin and math.max(0, fin - os.time()) or 0
	if A.clientes[p:getId()] then
		p:sendExtendedOpcode(OPCODE, ("N|%d|%s|%d|%d|%s|%s|%s"):format(f.id, f.tipo, f.duracion, cuenta, f.sonido,
			limpio(f.titulo), limpio(f.texto)))
	else
		local t = "[" .. ETIQUETA[f.tipo] .. "] " .. limpio(f.titulo) .. (f.texto ~= "" and (": " .. limpio(f.texto)) or "")
		p:sendTextMessage(MESSAGE_GAME_HIGHLIGHT, cuenta > 0 and (t .. " (" .. mmss(cuenta) .. ")") or t)
	end
end

local function aDiscord(f, fin)
	if f.espejo_discord ~= 1 then
		return
	end
	sql(("INSERT INTO `otmmo_discord_anuncios` (`anuncio_id`, `tipo`, `titulo`, `texto`, `por`, `destino`, `repite`, `fin`, `fecha`) VALUES (%d, %s, %s, %s, %s, %s, %s, %d, %d)")
		:format(f.id, db.escapeString(f.tipo), db.escapeString(f.titulo), db.escapeString(f.texto), db.escapeString(f.creado_por),
			db.escapeString(textoDestino(f)), db.escapeString(textoRepite(f)), fin or 0, os.time()))
end

local function emitir(f)
	local fin = f.cuenta > 0 and (os.time() + f.cuenta) or nil
	local n = 0
	for _, p in ipairs(Game.getPlayers()) do
		local ok, si = pcall(llega, p, f)
		if ok and si then
			local ok2, err = pcall(enviarA, p, f, fin)
			if ok2 then
				n = n + 1
			else
				logger.error("[Anuncios] envío a {}: {}", p:getName(), tostring(err))
			end
		end
	end
	if f.tipo == "mantenimiento" and fin then
		A.vigente = { fila = f, fin = fin }
	end
	if f.emisiones == 0 or f.repetir == "no" then
		aDiscord(f, fin)
	end
	logger.info("[Anuncios] #{} {} «{}» a {} jugador(es) ({})", f.id, f.tipo, f.titulo, n, f.destino)
	return n
end

-- Siguiente emisión de una repetible (o nil si se acabó).
local function siguiente(f, ahora)
	local paso = f.repetir == "diario" and 86400 or f.repetir == "intervalo" and math.max(1, f.cada_min) * 60 or nil
	if not paso then
		return nil
	end
	local p = f.proximo
	repeat
		p = p + paso
	until p > ahora
	if f.hasta > 0 and p > f.hasta then
		return nil
	end
	return p
end

local CAMPOS = "`id`, `tipo`, `titulo`, `texto`, `duracion`, `sonido`, `destino`, `destino_valor`, `nivel_min`, `cuenta`, `repetir`, `cada_min`, `hasta`, `proximo`, `emisiones`, `espejo_discord`, `creado_por`"
local function leerFila(q)
	local g, n = Result.getString, Result.getNumber
	local f = { id = n(q, "id"), tipo = g(q, "tipo"), titulo = g(q, "titulo"), texto = g(q, "texto"), duracion = n(q, "duracion"),
		sonido = g(q, "sonido"), destino = g(q, "destino"), destino_valor = g(q, "destino_valor"), nivel_min = n(q, "nivel_min"),
		cuenta = n(q, "cuenta"), repetir = g(q, "repetir"), cada_min = n(q, "cada_min"), hasta = n(q, "hasta"),
		proximo = n(q, "proximo"), emisiones = n(q, "emisiones"), espejo_discord = n(q, "espejo_discord"), creado_por = g(q, "creado_por") }
	if not ES_TIPO[f.tipo] then
		f.tipo = "aviso"
	end
	if not ES_SONIDO[f.sonido] then
		f.sonido = ""
	end
	f.duracion = math.max(5, math.min(30, f.duracion))
	return f
end

local ultimoLatido = 0
local function revisar()
	local ahora = os.time()
	if ahora - ultimoLatido >= LATIDO then
		ultimoLatido = ahora
		sql(("REPLACE INTO `otmmo_anuncios_estado` (`clave`, `valor`) VALUES ('latido', '%d')"):format(ahora))
	end
	local q = db.storeQuery(("SELECT %s FROM `otmmo_anuncios` WHERE `estado` = 'pendiente' AND `proximo` <= %d ORDER BY `proximo`, `id` LIMIT 10")
		:format(CAMPOS, ahora))
	if not q then
		return
	end
	local filas = {}
	repeat
		filas[#filas + 1] = leerFila(q)
	until not Result.next(q)
	Result.free(q)
	for _, f in ipairs(filas) do
		local tarde = ahora - f.proximo > CADUCA
		local sig = siguiente(f, ahora)
		local estado = sig and "pendiente" or (tarde and f.repetir == "no") and "caducado" or "emitido"
		-- se marca ANTES de emitir: si algo falla al emitir, no se repite cada 5 s
		sql(("UPDATE `otmmo_anuncios` SET `estado` = '%s', `proximo` = %d, `emisiones` = `emisiones` + %d, `ultimo` = %d WHERE `id` = %d AND `estado` = 'pendiente'")
			:format(estado, sig or f.proximo, tarde and 0 or 1, tarde and 0 or ahora, f.id))
		if not tarde then
			local ok, n = pcall(emitir, f)
			if ok then
				sql(("UPDATE `otmmo_anuncios` SET `alcance` = %d WHERE `id` = %d"):format(n, f.id))
			else
				logger.error("[Anuncios] emitir #{}: {}", f.id, tostring(n))
			end
		end
	end
end

local function ciclo()
	local ok, err = pcall(revisar)
	if not ok then
		logger.error("[Anuncios] ciclo: {}", tostring(err))
	end
	addEvent(ciclo, CICLO_MS)
end

-- Crear (Admin Panel del juego) -------------------------------------------------------------------------------------
-- Mismas reglas que tools/panel/lib/anuncios.ts (validar + límites). c = campos ya separados, en UTF-8.
local function contar(cond)
	local q = db.storeQuery("SELECT COUNT(*) AS n FROM `otmmo_anuncios` WHERE " .. cond)
	if not q then
		return 0
	end
	local n = Result.getNumber(q, "n")
	Result.free(q)
	return n
end

function A.crear(c, por, porId)
	local ahora = os.time()
	local tipo = ES_TIPO[c.tipo] and c.tipo or nil
	if not tipo then
		return nil, "Tipo no válido."
	end
	local titulo, texto = limpio(c.titulo), limpio(c.texto)
	if titulo == "" then
		return nil, "Falta el título."
	end
	if largoUtf8(titulo) > TITULO_MAX or largoUtf8(texto) > TEXTO_MAX then
		return nil, ("Título máx. %d y texto máx. %d caracteres."):format(TITULO_MAX, TEXTO_MAX)
	end
	local duracion = tonumber(c.duracion) or A.DURACION[tipo]
	if duracion < 5 or duracion > 30 then
		return nil, "La duración va de 5 a 30 s."
	end
	local sonido = c.sonido == "" and "" or (ES_SONIDO[c.sonido] and c.sonido or nil)
	if not sonido then
		return nil, "Sonido no válido."
	end
	local destino, valor, nivel = c.destino, "", 0
	if destino == "nivel" then
		nivel = tonumber(c.valor) or 0
		if nivel < 1 or nivel > 1000 then
			return nil, "Nivel mínimo no válido."
		end
	elseif destino == "zona" then
		valor = c.valor or ""
		if not (Zonas and Zonas.existe and Zonas.existe(valor)) then
			return nil, "Zona no válida."
		end
	elseif destino ~= "todos" then
		return nil, "Destinatarios no válidos."
	end
	local cuenta = 0
	if tipo == "mantenimiento" then
		cuenta = math.floor((tonumber(c.cuenta) or 0) * 60)
		if cuenta < 0 or cuenta > 60 * 60 then
			return nil, "La cuenta atrás va de 0 a 60 min."
		end
	end
	local proximo = ahora
	if c.hora and c.hora ~= "" then
		local hh, mm = c.hora:match("^(%d%d?):(%d%d)$")
		hh, mm = tonumber(hh), tonumber(mm)
		if not hh or hh > 23 or mm > 59 then
			return nil, "Hora no válida (HH:MM)."
		end
		local localAhora = ahora + ZONA
		proximo = localAhora - localAhora % 86400 + hh * 3600 + mm * 60 - ZONA
		if proximo <= ahora then
			proximo = proximo + 86400 -- ya pasó hoy: mañana
		end
	end
	local repetir, cada, hasta = c.repetir or "no", 0, 0
	if repetir == "diario" then
		hasta = 0
	elseif repetir == "intervalo" then
		cada = tonumber(c.cada) or 0
		local horas = tonumber(c.durante) or 0
		if cada < 5 or cada > 24 * 60 then
			return nil, "Cada N minutos: de 5 a 1440."
		end
		if horas <= 0 or horas > 7 * 24 then
			return nil, "Durante: de 1 a 168 horas."
		end
		hasta = proximo + math.floor(horas * 3600)
	elseif repetir ~= "no" then
		return nil, "Repetición no válida."
	end
	-- límites (los del panel): 1 cada 30 s y 20 al día por autor (mantenimiento exento); 10 programados en total
	local id = db.escapeString(porId)
	if tipo ~= "mantenimiento" then
		if contar(("`creado_por_id` = %s AND `creado` > %d"):format(id, ahora - 30)) > 0 then
			return nil, "Espera 30 s entre anuncios."
		end
		if contar(("`creado_por_id` = %s AND `creado` > %d AND `tipo` <> 'mantenimiento'"):format(id, ahora - 86400)) >= 20 then
			return nil, "Máximo 20 anuncios al día."
		end
	end
	if (proximo > ahora + 5 or repetir ~= "no") and contar(("`estado` = 'pendiente' AND (`proximo` > %d OR `repetir` <> 'no')"):format(ahora + 5)) >= 10 then
		return nil, "Ya hay 10 anuncios programados: cancela alguno."
	end
	local ok = sql(("INSERT INTO `otmmo_anuncios` (`tipo`, `titulo`, `texto`, `duracion`, `sonido`, `destino`, `destino_valor`, `nivel_min`, `cuenta`, `repetir`, `cada_min`, `hasta`, `proximo`, `origen`, `creado_por`, `creado_por_id`, `creado`) VALUES (%s, %s, %s, %d, %s, %s, %s, %d, %d, %s, %d, %d, %d, 'juego', %s, %s, %d)")
		:format(db.escapeString(tipo), db.escapeString(titulo), db.escapeString(texto), duracion, db.escapeString(sonido),
			db.escapeString(destino), db.escapeString(valor), nivel, cuenta, db.escapeString(repetir), cada, hasta, proximo,
			db.escapeString(por), id, ahora))
	if not ok then
		return nil, "No se pudo guardar."
	end
	logger.info("[Anuncios] {} creó un anuncio {} «{}» ({}, {})", por, tipo, titulo, destino, repetir)
	return proximo
end

function A.cancelar(id, por)
	sql(("UPDATE `otmmo_anuncios` SET `estado` = 'cancelado' WHERE `id` = %d AND `estado` = 'pendiente'"):format(id))
	if A.vigente and A.vigente.fila.id == id then
		A.vigente = nil
	end
	logger.info("[Anuncios] {} canceló el anuncio #{}", por, id)
end

-- Lista para el Admin Panel: programados y repetibles pendientes y los últimos emitidos.
local function lista()
	local q = db.storeQuery("SELECT `id`, `tipo`, `titulo`, `estado`, `proximo`, `repetir`, `cada_min`, `hasta`, `creado_por`, `ultimo` FROM `otmmo_anuncios` ORDER BY (`estado` = 'pendiente') DESC, `id` DESC LIMIT 12")
	local out = {}
	if q then
		repeat
			local estado = Result.getString(q, "estado")
			local f = { proximo = Result.getNumber(q, "proximo"), repetir = Result.getString(q, "repetir"),
				cada_min = Result.getNumber(q, "cada_min"), hasta = Result.getNumber(q, "hasta") }
			local cuando = estado == "pendiente" and (f.repetir ~= "no" and textoRepite(f) or ("A las " .. hhmm(f.proximo)))
				or (Result.getNumber(q, "ultimo") > 0 and (os.date("!%d/%m %H:%M", Result.getNumber(q, "ultimo") + ZONA)) or "")
			out[#out + 1] = ("[%d,%s,%s,%s,%s,%s]"):format(Result.getNumber(q, "id"), jsonTexto(Result.getString(q, "tipo")),
				jsonTexto(Result.getString(q, "titulo")), jsonTexto(estado), jsonTexto(cuando), jsonTexto(Result.getString(q, "creado_por")))
		until not Result.next(q)
		Result.free(q)
	end
	return "[" .. table.concat(out, ",") .. "]"
end

local function zonasJson()
	local out = {}
	for _, n in ipairs(Zonas and Zonas.nombres and Zonas.nombres() or {}) do
		out[#out + 1] = jsonTexto(n)
	end
	return "[" .. table.concat(out, ",") .. "]"
end

local function responder(player, ok, msg)
	player:sendExtendedOpcode(OPCODE_ADMIN, ('W|{"ok":%s,"msg":%s,"lista":%s,"zonas":%s,"ahora":%s}'):format(
		ok and "true" or "false", jsonTexto(msg or ""), lista(), zonasJson(), jsonTexto(hhmm(os.time()))))
end

-- admin.lua reenvía aquí «W|…» SOLO si el personaje es admin. Formatos (lo que sigue a «W|»):
--   «lista»
--   «crear|tipo|duración|sonido|destino|valor|cuenta_min|hora|repetir|cada_min|durante_h|título|texto» (cp1252)
--   «cancelar|id»
function A.admin(player, resto)
	local por, porId = player:getName() .. " (juego)", "gm:" .. player:getGuid()
	local accion = resto:match("^(%a+)")
	if accion == "crear" then
		local c = {}
		local partes = {}
		for campo in (resto:sub(7) .. "|"):gmatch("([^|]*)|") do
			partes[#partes + 1] = campo
		end
		if #partes < 12 then
			return responder(player, false, "Faltan campos.")
		end
		c.tipo, c.duracion, c.sonido, c.destino, c.valor, c.cuenta, c.hora, c.repetir, c.cada, c.durante = (unpack or table.unpack)(partes, 1, 10)
		c.titulo, c.texto = partes[11], table.concat(partes, " ", 12)
		for k, v in pairs(c) do
			if type(v) == "string" and not esUtf8(v) then
				c[k] = deCp1252(v)
			end
		end
		c.valor = cortarUtf8(c.valor or "", 64)
		local proximo, err = A.crear(c, por, porId)
		if not proximo then
			return responder(player, false, err)
		end
		return responder(player, true, proximo <= os.time() + 5 and "Enviado: sale en unos segundos." or ("Programado para las " .. hhmm(proximo) .. "."))
	end
	if accion == "cancelar" then
		local id = tonumber(resto:match("^cancelar|(%d+)$"))
		if id then
			A.cancelar(id, por)
		end
		return responder(player, true, "Cancelado.")
	end
	return responder(player, true, "")
end

-- Eventos ----------------------------------------------------------------------------------------------------------
local pedir = CreatureEvent("AnunciosOpcode")
function pedir.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE or buffer ~= "H" then
		return
	end
	A.clientes[player:getId()] = true
	local v = A.vigente
	if v and v.fin > os.time() then
		local ok, si = pcall(llega, player, v.fila)
		if ok and si then
			pcall(enviarA, player, v.fila, v.fin)
		end
	end
end
pedir:register()

local entrar = CreatureEvent("AnunciosLogin")
function entrar.onLogin(player)
	player:registerEvent("AnunciosOpcode")
	player:registerEvent("AnunciosLogout")
	return true
end
entrar:register()

local salir = CreatureEvent("AnunciosLogout")
function salir.onLogout(player)
	A.clientes[player:getId()] = nil
	return true
end
salir:register()

local arranque = GlobalEvent("AnunciosArranque")
function arranque.onStartup()
	sql(DDL)
	sql(DDL_ESTADO)
	sql(DDL_DISCORD)
	-- lista de zonas para el panel web (lib/anuncios.ts la lee de aquí)
	local nombres = {}
	for _, n in ipairs(Zonas and Zonas.nombres and Zonas.nombres() or {}) do
		nombres[#nombres + 1] = jsonTexto(n)
	end
	sql(("REPLACE INTO `otmmo_anuncios_estado` (`clave`, `valor`) VALUES ('zonas', %s)"):format(db.escapeString("[" .. table.concat(nombres, ",") .. "]")))
	addEvent(ciclo, 2000)
	return true
end
arranque:register()
