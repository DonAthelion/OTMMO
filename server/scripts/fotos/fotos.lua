-- Fotos del juego en marcos de las casas y galería web con votos (plan Portador de Luz, parte 4; vault
-- OT-MMO/premium/plan-portador-y-casas.md). 31-oct-2026.
--
-- INTERRUPTOR: Fotos.ACTIVAS. false = no hace nada (ni tablas, ni opcode, ni marcos, ni receta de Carpintería).
-- Encenderlo DESPUÉS de levantar el servicio de fotos (server/fotos, ruta /fotos/ del Caddy de otmmo-web) y de publicar
-- el cliente con game_fotos: sin servicio, el cliente no puede subir; sin cliente nuevo, nadie ve las fotos colgadas.
--
-- Quién hace qué:
--   · Cliente (game_fotos): hace la foto, pide aquí un permiso de subida (opcode 160 «T») y la sube por HTTP al servicio
--     (server/fotos/fotos.py), que la valida, la vuelve a codificar y la guarda en otmmo_fotos (estado 0, pendiente).
--   · Este script: el marco. Es el «picture» 2639 de Tibia (colgable) con el atributo propio «marco»; lo fabrica la
--     Carpintería (crafteo.lua, receta «Marco de fotografía»). Solo se cuelga en una pared (casilla con gancho) de una
--     casa donde el jugador es dueño o subinquilino (house:canEditAccessList(GUEST_LIST)), y solo ellos lo descuelgan.
--     Usarlo colgado (dueño o subinquilino) abre «Elegir foto» con SUS fotos pendientes o aprobadas (las rechazadas no):
--     la foto elegida queda en el atributo «foto» del objeto. Los demás, al usarlo o mirarlo, la ven en grande.
--   · Los clientes cercanos ven la foto pintada en la pared: buscan los 2639 que tienen en pantalla, preguntan aquí qué
--     foto lleva cada uno (opcode «Q») y la descargan del servicio (textura del marco ya deformada para la pared).
--   · Moderación: el panel (/ot-admin/fotos) aprueba, rechaza con motivo o borra. Este script avisa al autor de los
--     rechazos (carta de la Liga del Puerto + aviso si está conectado) y de las aprobadas (aviso al estar conectado).
--
-- Opcode 160 (texto, campos con ^ y filas con ~):
--   cliente → servidor  T (permiso de subida) · L (mis fotos) · P|x^y^z^id (colgar; id 0 = quitar) · D|id (borrar mía)
--                       Q|x^y^z~x^y^z… (qué foto lleva cada marco)
--   servidor → cliente  C|url^marco^limite (al entrar: el módulo se enciende) · T|permiso · L|x^y^z|filas
--                       (pos vacía = solo la lista) · M|x^y^z^id^clave^titulo^autor~… · V|clave^titulo^autor^fecha · A|aviso

Fotos = Fotos or {}
local F = Fotos

F.ACTIVAS = true -- 31-oct: publicado
F.OPCODE = 160
F.URL = "https://play.valdren-online.com/fotos" -- servicio de fotos (deploy/web/Caddyfile: handle /fotos/*)
F.MARCO = 2639           -- «picture» de Tibia: colgable, con variantes para gancho al sur y al este
F.NOMBRE = "marco de fotografía"
F.LIMITE = 30            -- fotos vivas por personaje (server/fotos/fotos.py POR_PERSONAJE)
F.PERMISO_DURA = 600     -- segundos que vale un permiso de subida
F.PERMISO_CADA_MS = 8000 -- un permiso cada 8 s por personaje como mucho
F.CONSULTA_CADA_MS = 400
F.MAX_CONSULTA = 40      -- marcos por consulta «Q»
F.RONDA_MS = 60000       -- avisos de aprobadas y rechazadas

local function log(fmt, ...)
	logger.info("[Fotos] " .. fmt, ...)
end

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function sql(q)
	local ok, res = pcall(db.query, q)
	if not ok or not res then
		logger.error("[Fotos] consulta fallida: {} ({})", tostring(res), q:sub(1, 160))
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

-- Sin los separadores del protocolo.
local function limpio(s)
	return (tostring(s or ""):gsub("[|^~\r\n]", " "))
end

local function enviar(player, texto)
	player:sendExtendedOpcode(F.OPCODE, texto)
end

local function aviso(player, texto)
	enviar(player, "A|" .. limpio(texto))
end

local function clavePos(p)
	return ("%d^%d^%d"):format(p.x, p.y, p.z)
end

local function leerPos(s)
	local x, y, z = (s or ""):match("^(%d+)%^(%d+)%^(%d+)")
	if not x then
		return nil
	end
	return Position(tonumber(x), tonumber(y), tonumber(z))
end

-- ── El marco ──────────────────────────────────────────────────────────────────────────────────────────────────────
function F.esMarco(item)
	return item and item.getId and item:getId() == F.MARCO and item:getCustomAttribute("marco") ~= nil
end

--- Convierte un objeto 2639 recién creado en un marco (lo llama crafteo.lua al fabricarlo).
function F.marcar(item)
	if not item or item:getId() ~= F.MARCO then
		return
	end
	item:setCustomAttribute("marco", 1)
	item:setAttribute(ITEM_ATTRIBUTE_NAME, cp(F.NOMBRE))
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Cuélgalo en una pared de tu casa y úsalo para elegir una de tus fotos."))
end

-- La casa de un marco colgado: la casilla de la pared puede no ser de la casa; entonces, la del suelo de delante
-- (al sur de una pared con gancho al sur, al este de una con gancho al este).
local function casaDe(pos)
	for _, d in ipairs({ { 0, 0 }, { 0, 1 }, { 1, 0 } }) do
		local t = Tile(Position(pos.x + d[1], pos.y + d[2], pos.z))
		local h = t and t:getHouse()
		if h then
			return h
		end
	end
	return nil
end

local function puedeEditar(player, pos)
	local h = casaDe(pos)
	return h ~= nil and h:canEditAccessList(GUEST_LIST, player)
end

local function marcoEn(pos)
	local t = Tile(pos)
	if not t then
		return nil
	end
	for _, it in ipairs(t:getItems() or {}) do
		if F.esMarco(it) then
			return it
		end
	end
	return nil
end

local function fotoDe(item)
	return tonumber(item:getCustomAttribute("foto")) or 0
end

-- { [id] = { clave, titulo, autor, creado, autorId } } de las fotos vivas (pendientes o aprobadas)
local function infoFotos(ids)
	local lista, vistos = {}, {}
	for _, id in ipairs(ids) do
		if id > 0 and not vistos[id] then
			vistos[id] = true
			lista[#lista + 1] = tostring(math.floor(id))
		end
	end
	local info = {}
	if #lista == 0 then
		return info
	end
	filas(("SELECT `f`.`id`, `f`.`clave`, `f`.`titulo`, `f`.`creado`, `f`.`player_id`, `p`.`name` FROM `otmmo_fotos` `f`"
		.. " JOIN `players` `p` ON `p`.`id` = `f`.`player_id` WHERE `f`.`id` IN (%s) AND `f`.`estado` IN (0, 1)"):format(table.concat(lista, ",")),
		function(r)
			info[Result.getNumber(r, "id")] = { clave = Result.getString(r, "clave"), titulo = Result.getString(r, "titulo"),
				autor = Result.getString(r, "name"), creado = Result.getNumber(r, "creado"), autorId = Result.getNumber(r, "player_id") }
		end)
	return info
end

local function lineaMarco(pos, id, i)
	if not i then
		return clavePos(pos) .. "^0^^^"
	end
	return table.concat({ clavePos(pos), id, i.clave, limpio(i.titulo), limpio(i.autor) }, "^")
end

-- Avisa a los que tienen la casilla en pantalla (el cliente vuelve a pintar ese marco).
local function difundir(pos, linea)
	for _, c in ipairs(Game.getSpectators(pos, false, true, 9, 9, 7, 7) or {}) do
		enviar(c, "M|" .. linea)
	end
end

local function fechaCorta(t)
	return os.date("%d/%m/%Y", t)
end

local function ver(player, item)
	local id = fotoDe(item)
	local i = id > 0 and infoFotos({ id })[id] or nil
	if not i then
		return false
	end
	enviar(player, table.concat({ "V|" .. i.clave, limpio(i.titulo), limpio(i.autor), fechaCorta(i.creado) }, "^"))
	return true
end

-- ── Mis fotos ─────────────────────────────────────────────────────────────────────────────────────────────────────
-- estado: 0 pendiente, 1 aprobada, 2 rechazada (con motivo, no se puede colgar)
local function lista(player, pos)
	local t = {}
	filas(("SELECT `id`, `clave`, `titulo`, `estado`, `creado`, `motivo`, `votos` FROM `otmmo_fotos` WHERE `player_id` = %d AND `estado` IN (0, 1, 2)"
		.. " ORDER BY `id` DESC LIMIT 40"):format(player:getGuid()), function(r)
		t[#t + 1] = table.concat({ Result.getNumber(r, "id"), Result.getString(r, "clave"), limpio(Result.getString(r, "titulo")),
			Result.getNumber(r, "estado"), fechaCorta(Result.getNumber(r, "creado")), limpio(Result.getString(r, "motivo")),
			Result.getNumber(r, "votos") }, "^")
	end)
	local actual = 0
	if pos then
		local m = marcoEn(pos)
		actual = m and fotoDe(m) or 0
	end
	enviar(player, ("L|%s|%d|%s"):format(pos and clavePos(pos) or "", actual, table.concat(t, "~")))
end

local function aleatorio()
	local b
	local f = io.open("/dev/urandom", "rb")
	if f then
		b = f:read(16)
		f:close()
	end
	if not b or #b < 16 then
		local t = {}
		for i = 1, 16 do
			t[i] = string.char(math.random(0, 255))
		end
		b = table.concat(t)
	end
	return (b:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local ultimoPermiso, ultimaConsulta = {}, {}

local function permiso(player)
	local guid, t = player:getGuid(), systemTime()
	if ultimoPermiso[guid] and t - ultimoPermiso[guid] < F.PERMISO_CADA_MS then
		return aviso(player, "Espera unos segundos antes de guardar otra foto.")
	end
	ultimoPermiso[guid] = t
	local tok = aleatorio()
	local ahora = os.time()
	if not sql(("INSERT INTO `otmmo_fotos_tokens` (`token`, `player_id`, `account_id`, `creado`, `caduca`) VALUES (SHA2(%s, 256), %d, %d, %d, %d)")
		:format(db.escapeString(tok), guid, player:getAccountId(), ahora, ahora + F.PERMISO_DURA)) then
		return aviso(player, "Ahora mismo no se pueden guardar fotos. Prueba más tarde.")
	end
	enviar(player, "T|" .. tok)
end

local function colgar(player, pos, id)
	local m = pos and marcoEn(pos)
	if not m then
		return aviso(player, "Ahí no hay un marco de fotografía.")
	end
	local yo = player:getPosition()
	if yo.z ~= pos.z or yo:getDistance(pos) > 8 then
		return aviso(player, "Acércate al marco.")
	end
	if not puedeEditar(player, pos) then
		return aviso(player, "Solo el dueño de la casa o sus subinquilinos pueden cambiar la foto.")
	end
	if id == 0 then
		m:removeCustomAttribute("foto")
		difundir(pos, lineaMarco(pos, 0, nil))
		aviso(player, "Has quitado la foto del marco.")
		return lista(player, pos)
	end
	local i = infoFotos({ id })[id]
	if not i or i.autorId ~= player:getGuid() then
		return aviso(player, "Esa foto no es tuya o ya no se puede colgar.")
	end
	m:setCustomAttribute("foto", id)
	difundir(pos, lineaMarco(pos, id, i))
	aviso(player, ("Has colgado «%s»."):format(i.titulo ~= "" and i.titulo or "tu foto"))
	lista(player, pos)
end

local function borrar(player, id)
	if id <= 0 then
		return
	end
	sql(("UPDATE `otmmo_fotos` SET `estado` = 3, `moderador` = 'autor', `moderado` = %d WHERE `id` = %d AND `player_id` = %d AND `estado` IN (0, 1, 2)")
		:format(os.time(), id, player:getGuid()))
	aviso(player, "Foto borrada.")
	lista(player, nil)
end

local function consultar(player, resto)
	local guid, t = player:getGuid(), systemTime()
	if ultimaConsulta[guid] and t - ultimaConsulta[guid] < F.CONSULTA_CADA_MS then
		return
	end
	ultimaConsulta[guid] = t
	local yo = player:getPosition()
	local marcos, ids = {}, {}
	for s in (resto .. "~"):gmatch("(.-)~") do
		local p = leerPos(s)
		if p and p.z == yo.z and math.abs(p.x - yo.x) <= 12 and math.abs(p.y - yo.y) <= 10 then
			local m = marcoEn(p)
			if m then
				local id = fotoDe(m)
				marcos[#marcos + 1] = { p, id }
				ids[#ids + 1] = id
			end
		end
		if #marcos >= F.MAX_CONSULTA then
			break
		end
	end
	if #marcos == 0 then
		return
	end
	local info = infoFotos(ids)
	local t2 = {}
	for _, x in ipairs(marcos) do
		t2[#t2 + 1] = lineaMarco(x[1], x[2], info[x[2]])
	end
	enviar(player, "M|" .. table.concat(t2, "~"))
end

-- ── Avisos de moderación ──────────────────────────────────────────────────────────────────────────────────────────
-- avisado: 0 = falta avisar. Rechazadas: carta (llega aunque esté desconectado) + aviso si está. Aprobadas: solo aviso,
-- así que esperan a que el autor esté conectado (también se miran al entrar).
local function avisarModeracion(soloGuid)
	local filtro = soloGuid and (" AND `f`.`player_id` = %d"):format(soloGuid) or ""
	local hechas = {}
	filas("SELECT `f`.`id`, `f`.`player_id`, `f`.`titulo`, `f`.`estado`, `f`.`motivo`, `p`.`name` FROM `otmmo_fotos` `f` JOIN `players` `p` ON `p`.`id` = `f`.`player_id`"
		.. " WHERE `f`.`avisado` = 0 AND `f`.`estado` IN (1, 2)" .. filtro .. " ORDER BY `f`.`id` LIMIT 30", function(r)
		local guid, estado = Result.getNumber(r, "player_id"), Result.getNumber(r, "estado")
		local titulo = Result.getString(r, "titulo")
		titulo = titulo ~= "" and ("«" .. titulo .. "»") or "sin título"
		local p = Player(guid)
		if estado == 2 then
			local motivo = Result.getString(r, "motivo")
			if Correo and Correo.cartaSistema then
				Correo.cartaSistema(guid, Result.getString(r, "name"), "Tu foto no sale en la galería",
					("El staff ha revisado tu foto %s y no la publica en la galería de la web.\n\nMotivo: %s\n\nYa no se puede colgar en un marco. Puedes borrarla desde «Elegir foto» para hacer sitio."):format(
						titulo, motivo ~= "" and motivo or "no cumple las normas de la galería."), {}, 0)
			end
			if p then
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("El staff no publica tu foto %s en la galería. Te ha llegado una carta con el motivo."):format(titulo))
			end
			hechas[#hechas + 1] = Result.getNumber(r, "id")
		elseif p then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Tu foto %s ya está en la galería de la web. ¡Que la voten!"):format(titulo))
			hechas[#hechas + 1] = Result.getNumber(r, "id")
		end
	end)
	if #hechas > 0 then
		sql(("UPDATE `otmmo_fotos` SET `avisado` = 1 WHERE `id` IN (%s)"):format(table.concat(hechas, ",")))
	end
end

-- ── Arranque y eventos (solo con el interruptor encendido) ────────────────────────────────────────────────────────
if not F.ACTIVAS then
	return
end

local TABLAS = {
	[[CREATE TABLE IF NOT EXISTS `otmmo_fotos` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `clave` CHAR(32) NOT NULL, `player_id` INT NOT NULL, `account_id` INT NOT NULL,
	`titulo` VARCHAR(60) NOT NULL DEFAULT '', `creado` INT NOT NULL, `ancho` SMALLINT NOT NULL DEFAULT 0, `alto` SMALLINT NOT NULL DEFAULT 0,
	`bytes` INT NOT NULL DEFAULT 0, `estado` TINYINT NOT NULL DEFAULT 0, `motivo` VARCHAR(255) NOT NULL DEFAULT '',
	`moderador` VARCHAR(100) NOT NULL DEFAULT '', `moderado` INT NOT NULL DEFAULT 0, `votos` INT NOT NULL DEFAULT 0,
	`avisado` TINYINT NOT NULL DEFAULT 0, `discord` TINYINT NOT NULL DEFAULT 0, `archivos` TINYINT NOT NULL DEFAULT 1,
	UNIQUE KEY `clave` (`clave`), KEY `autor` (`player_id`, `estado`), KEY `cuenta` (`account_id`, `creado`),
	KEY `cola` (`estado`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	[[CREATE TABLE IF NOT EXISTS `otmmo_fotos_votos` (
	`foto_id` INT NOT NULL, `account_id` INT NOT NULL, `fecha` INT NOT NULL,
	PRIMARY KEY (`foto_id`, `account_id`), KEY `fecha` (`fecha`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	[[CREATE TABLE IF NOT EXISTS `otmmo_fotos_tokens` (
	`token` CHAR(64) NOT NULL PRIMARY KEY, `player_id` INT NOT NULL, `account_id` INT NOT NULL, `creado` INT NOT NULL,
	`caduca` INT NOT NULL, `usado` TINYINT NOT NULL DEFAULT 0, KEY `caduca` (`caduca`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
}
for _, t in ipairs(TABLAS) do
	sql(t)
end
log("encendidas: marco {}, servicio {}", F.MARCO, F.URL)

local op = CreatureEvent("FotosOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= F.OPCODE then
		return
	end
	local c, resto = buffer:match("^(%a)|?(.*)$")
	if c == "C" then -- 31-oct: el cliente pide la configuración (la del login se pierde si llega antes del saludo de opcodes)
		enviar(player, ("C|%s^%d^%d"):format(F.URL, F.MARCO, F.LIMITE))
	elseif c == "T" then
		permiso(player)
	elseif c == "L" then
		lista(player, nil)
	elseif c == "P" then
		local pos = leerPos(resto)
		colgar(player, pos, tonumber(resto:match("%^(%d+)$")) or 0)
	elseif c == "D" then
		borrar(player, tonumber(resto) or 0)
	elseif c == "Q" then
		consultar(player, resto)
	end
end
op:register()

local entrar = CreatureEvent("FotosLogin")
function entrar.onLogin(player)
	player:registerEvent("FotosOpcode")
	enviar(player, ("C|%s^%d^%d"):format(F.URL, F.MARCO, F.LIMITE))
	local guid = player:getGuid()
	addEvent(function()
		if Player(guid) then
			avisarModeracion(guid)
		end
	end, 5000)
	return true
end
entrar:register()

local salir = CreatureEvent("FotosLogout")
function salir.onLogout(player)
	ultimoPermiso[player:getGuid()], ultimaConsulta[player:getGuid()] = nil, nil
	return true
end
salir:register()

local ronda = GlobalEvent("FotosRonda")
function ronda.onThink(interval)
	avisarModeracion(nil)
	return true
end
ronda:interval(F.RONDA_MS)
ronda:register()

-- Usar: el dueño o un subinquilino elige la foto; los demás la ven en grande.
local usar = Action()
function usar.onUse(player, item, fromPosition)
	-- 31-oct: un 2639 sin la marca (p. ej. llegado por correo, que no guarda atributos propios) la recibe al usarlo colgado
	-- en una casa donde quien lo usa puede editar; fuera de una casa sigue siendo el cuadro de Tibia
	if item and item.getId and item:getId() == F.MARCO and item:getCustomAttribute("marco") == nil then
		local p = item:getPosition()
		if p.x ~= CONTAINER_POSITION and puedeEditar(player, p) then
			F.marcar(item)
		end
	end
	if not F.esMarco(item) then
		return false
	end
	local pos = item:getPosition()
	if pos.x == CONTAINER_POSITION or item:getTopParent() == player then
		aviso(player, "Cuelga el marco en una pared de tu casa y úsalo para elegir la foto.")
		return true
	end
	if puedeEditar(player, pos) then
		lista(player, pos)
	elseif not ver(player, item) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Un marco de fotografía vacío.")
	end
	return true
end
usar:id(F.MARCO)
usar:register()

-- (un EventCallback por tipo de evento: cada objeto guarda un solo tipo)
local cbMirar = EventCallback("FotosMarcoMirar")

-- Mirar un marco colgado con foto: título y autor, y la foto en grande.
function cbMirar.playerOnLook(player, thing, position, distance)
	if not thing or not thing.isItem or not thing:isItem() or not F.esMarco(thing) or position.x == CONTAINER_POSITION then
		return
	end
	local id = fotoDe(thing)
	local i = id > 0 and infoFotos({ id })[id] or nil
	if i then
		player:sendTextMessage(MESSAGE_LOOK, ("Fotografía %s, de %s (%s)."):format(i.titulo ~= "" and ("«" .. i.titulo .. "»") or "sin título", i.autor, fechaCorta(i.creado)))
		ver(player, thing)
	end
end

cbMirar:register()

-- Solo en una pared de tu casa (dueño o subinquilino) y solo ellos lo descuelgan.
local cbMover = EventCallback("FotosMarcoMover")
function cbMover.playerOnMoveItem(player, item, count, fromPos, toPos, fromCylinder, toCylinder)
	if not F.esMarco(item) then
		return true
	end
	if fromPos.x ~= CONTAINER_POSITION and casaDe(fromPos) and not puedeEditar(player, fromPos) then
		player:sendCancelMessage(cp("Solo el dueño de la casa o sus subinquilinos pueden descolgar el marco."))
		return false
	end
	if toPos.x ~= CONTAINER_POSITION then
		local t = Tile(toPos)
		if not (t and t:hasFlag(TILESTATE_SUPPORTS_HANGABLE) and puedeEditar(player, toPos)) then
			player:sendCancelMessage(cp("El marco solo se cuelga en una pared de tu casa (dueño o subinquilino)."))
			return false
		end
	end
	return true
end

cbMover:register()

-- Al moverlo, los de alrededor dejan de verlo en la pared vieja y lo ven en la nueva (con su foto).
local cbMovido = EventCallback("FotosMarcoMovido")
function cbMovido.playerOnItemMoved(player, item, count, fromPos, toPos, fromCylinder, toCylinder)
	if not F.esMarco(item) then
		return
	end
	if fromPos.x ~= CONTAINER_POSITION then
		difundir(fromPos, lineaMarco(fromPos, 0, nil))
	end
	if toPos.x ~= CONTAINER_POSITION then
		local id = fotoDe(item)
		difundir(toPos, lineaMarco(toPos, id, id > 0 and infoFotos({ id })[id] or nil))
	end
end
cbMovido:register()
