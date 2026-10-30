-- Raids (vault OT-MMO/raids/plan-raids.md; la primera, R1 El Primer Farero: raid/farero.lua y OT-MMO/raids/r1-primer-farero.md).
-- Lo común a toda raid: el INTERRUPTOR, el progreso guardado de la semana (raid ID, como en WoW), los emblemas del Umbral, el
-- reinicio semanal configurable y el opcode 127 (ventana de raid del cliente, modules/game_raid).
--
-- ⚠ INTERRUPTOR: Raid.ACTIVA = false. Mientras sea false no se registra ninguna raid (ni instancia, ni portal, ni tablas: el
-- servidor real carga este archivo en su próximo reinicio y no cambia nada). Se enciende cuando el usuario lo apruebe.
-- El Canary aislado de pruebas lo enciende cambiando esta línea en SU copia de los scripts (nunca aquí).
--
-- Progreso de la semana (plan §13.2, decisión del usuario): al matar el primer jefe quedas ATADO a ese progreso (raid ID)
-- hasta el reinicio semanal. Puedes salir y volver: los jefes muertos siguen muertos y los enemigos de las secciones
-- limpias no reaparecen. El progreso es del grupo: un grupo entra con el raid ID de sus miembros; si dos miembros están
-- atados a raid ID distintos de la misma semana, no se puede entrar (cada uno tendría que volver con su grupo). Sin límite
-- de intentos (§13.3). Se guarda en otmmo_raid_id (una fila por raid ID) y en el personaje (storage: id y semana).
-- Reinicio: martes 06:00 del servidor por defecto (§12.5), configurable en otmmo_raid_config (claves reinicio_dia, 1 = domingo
-- … 7 = sábado como os.date("*t").wday, y reinicio_hora); se relee cada minuto.
--
-- Opcode 127 (cliente modules/game_raid; plan §6 lo reserva para «raid»):
--   servidor → cliente  «I|clave|nombre|meta|jefe^muerto^mecánica;mecánica~…|restanteS|emblemas|estado|texto»
--                       ventana de la raid (al pisar el portal, con «!raid» y tras cada jefe). estado: L libre · A atado a
--                       este progreso · X atado a otro (texto = por qué no puedes entrar con este grupo)
--                       «U|…» lo mismo, pero solo actualiza la ventana si ya está abierta (tras cada jefe)
--                       «C»  cierra la ventana
--   cliente → servidor  «E» entrar (solo el líder: abre la sala de entrada de sala_dungeon.lua) · «P» pedir la ventana

Raid = Raid or {}
local R = Raid

R.ACTIVA = false -- ⚠ APAGADO hasta que el usuario lo apruebe (ver arriba)

R.OP = 127
R.ST_ID, R.ST_SEMANA, R.ST_EMBLEMAS = 47980, 47981, 47982
R.EMBLEMAS = { jefe = 1, final = 2 } -- Emblemas del Umbral (plan §13.8: «de R1/R2 → piezas 120»), por cabeza
R.INDICE = 120
R.CONFIG = { reinicio_dia = 3, reinicio_hora = 6 } -- martes 06:00 (os.date wday: 1 domingo … 7 sábado)
R.tipos = R.tipos or {} -- [clave] = { nombre, jefes = { { clave, nombre } }, ficha, final }

local function log(fmt, ...)
	logger.info("[Raid] " .. fmt, ...)
end

local function aviso(p, texto)
	p:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine and Cine.limpio(texto) or texto)
end
R.aviso = aviso

-- ── Semana y reinicio ───────────────────────────────────────────────────────────────────────────────────────────
local leidoEn = 0
function R.leerConfig()
	if os.time() - leidoEn < 60 then
		return R.CONFIG
	end
	leidoEn = os.time()
	pcall(function()
		local q = db.storeQuery("SELECT `clave`, `valor` FROM `otmmo_raid_config`")
		if q then
			repeat
				local k, v = Result.getString(q, "clave"), tonumber(Result.getString(q, "valor"))
				if v and (k == "reinicio_dia" and v >= 1 and v <= 7 or k == "reinicio_hora" and v >= 0 and v <= 23) then
					R.CONFIG[k] = math.floor(v)
				end
			until not Result.next(q)
			Result.free(q)
		end
	end)
	return R.CONFIG
end

--- Hora (os.time) del último reinicio semanal anterior o igual a t.
function R.ultimoReinicio(t)
	t = t or os.time()
	local c = R.leerConfig()
	local d = os.date("*t", t)
	local base = os.time({ year = d.year, month = d.month, day = d.day, hour = c.reinicio_hora, min = 0, sec = 0, isdst = d.isdst })
	local atras = (d.wday - c.reinicio_dia) % 7
	local r = base - atras * 86400
	if r > t then
		r = r - 7 * 86400
	end
	return r
end

--- Número de la semana de raid (cambia en cada reinicio): el día (desde 1970) del último reinicio.
function R.semana(t)
	return math.floor(R.ultimoReinicio(t) / 86400 + 0.5)
end

function R.restante(t)
	t = t or os.time()
	return R.ultimoReinicio(t) + 7 * 86400 - t
end

function R.tiempo(s)
	s = math.max(0, math.floor(s))
	local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
	if d > 0 then
		return ("%d d %d h"):format(d, h)
	end
	return ("%d h %d min"):format(h, m)
end

-- ── Raid ID ─────────────────────────────────────────────────────────────────────────────────────────────────────
-- Un personaje está atado si su storage de semana es la de ahora y el id existe y es de esa raid.
local cacheId = {} -- [id] = { raid, semana, jefes }

local function filaId(id)
	if cacheId[id] then
		return cacheId[id]
	end
	local f
	pcall(function()
		local q = db.storeQuery(("SELECT `raid`, `semana`, `jefes` FROM `otmmo_raid_id` WHERE `id` = %d"):format(id))
		if q then
			f = { raid = Result.getString(q, "raid"), semana = Result.getNumber(q, "semana"), jefes = Result.getNumber(q, "jefes") }
			Result.free(q)
		end
	end)
	cacheId[id] = f
	return f
end

--- Raid ID de esta semana del personaje para la raid `clave` (o nil).
function R.idDe(player, clave)
	local id, sem = player:getStorageValue(R.ST_ID), player:getStorageValue(R.ST_SEMANA)
	if id <= 0 or sem ~= R.semana() then
		return nil
	end
	local f = filaId(id)
	if not f or f.raid ~= clave or f.semana ~= sem then
		return nil
	end
	return id
end

function R.crearId(clave)
	local id
	db.query(("INSERT INTO `otmmo_raid_id` (`raid`, `semana`, `jefes`, `creada`) VALUES (%s, %d, 0, %d)"):format(db.escapeString(clave), R.semana(), os.time()))
	local q = db.storeQuery("SELECT LAST_INSERT_ID() AS `id`")
	if q then
		id = Result.getNumber(q, "id")
		Result.free(q)
	end
	if id and id > 0 then
		cacheId[id] = { raid = clave, semana = R.semana(), jefes = 0 }
		log("{}: nuevo raid ID {} (semana {})", clave, id, R.semana())
		return id
	end
end

function R.ligar(player, id)
	if player:getStorageValue(R.ST_ID) ~= id or player:getStorageValue(R.ST_SEMANA) ~= R.semana() then
		player:setStorageValue(R.ST_ID, id)
		player:setStorageValue(R.ST_SEMANA, R.semana())
		aviso(player, ("Quedas atado a este progreso de la raid hasta el reinicio semanal (%s)."):format(R.tiempo(R.restante())))
	end
end

--- Jefes muertos de un raid ID: { [n] = true } (bit n-1 del campo jefes).
function R.jefesMuertos(id)
	local f = id and filaId(id)
	local l = {}
	if f then
		for n = 1, 16 do
			if math.floor(f.jefes / 2 ^ (n - 1)) % 2 == 1 then
				l[n] = true
			end
		end
	end
	return l
end

function R.marcarJefe(id, n)
	local f = filaId(id)
	if not f then
		return
	end
	if math.floor(f.jefes / 2 ^ (n - 1)) % 2 == 0 then
		f.jefes = math.floor(f.jefes + 2 ^ (n - 1))
	end
	db.query(("UPDATE `otmmo_raid_id` SET `jefes` = %d WHERE `id` = %d"):format(f.jefes, id))
end

--- El raid ID con el que entra un grupo: el común de los atados (nil si ninguno lo está). Si hay dos distintos, nil y motivo.
function R.idDeGrupo(clave, jugadores)
	local id, de
	for _, p in ipairs(jugadores) do
		local x = R.idDe(p, clave)
		if x then
			if id and x ~= id then
				return nil, ("%s y %s están atados a progresos distintos de esta semana: cada uno debe volver con su grupo."):format(de, p:getName())
			end
			id, de = x, p:getName()
		end
	end
	return id
end

-- ── Emblemas del Umbral ─────────────────────────────────────────────────────────────────────────────────────────
function R.emblemas(player)
	return math.max(0, player:getStorageValue(R.ST_EMBLEMAS))
end

function R.darEmblemas(player, n)
	player:setStorageValue(R.ST_EMBLEMAS, R.emblemas(player) + n)
	aviso(player, ("+%d emblema%s del Umbral (tienes %d)."):format(n, n == 1 and "" or "s", R.emblemas(player)))
end

-- ── Ventana del cliente (opcode 127) ────────────────────────────────────────────────────────────────────────────
local function sinSep(s)
	return (Cine.limpio(tostring(s or "")):gsub("[|^~]", ""))
end

--- Registra una raid para la ventana: def = { nombre, meta, jefes = { { "nombre", { "mecánica", … } }, … }, portal, radio,
--- pedir(player) (abre la sala de entrada) }.
function R.registrar(clave, def)
	def.clave = clave
	R.tipos[clave] = def
end

--- Manda la ventana de la raid `clave` al jugador (estado de su progreso y el de su grupo). soloActualizar: «U».
function R.ventana(player, clave, texto, soloActualizar)
	local t = R.tipos[clave]
	if not t then
		return
	end
	local grupo = { player }
	local party = player:getParty()
	if party then
		grupo = { party:getLeader() }
		for _, m in ipairs(party:getMembers()) do
			grupo[#grupo + 1] = m
		end
	end
	local mio = R.idDe(player, clave)
	local delGrupo, porque = R.idDeGrupo(clave, grupo)
	local muertos = R.jefesMuertos(mio or delGrupo)
	local estado = "L"
	if porque then
		estado = "X"
	elseif mio then
		estado = "A"
	end
	local jefes = {}
	for n, j in ipairs(t.jefes) do
		local nombre, mec = j, ""
		if type(j) == "table" then
			nombre, mec = j[1], table.concat(j[2] or {}, ";")
		end
		jefes[#jefes + 1] = sinSep(nombre) .. "^" .. (muertos[n] and 1 or 0) .. "^" .. sinSep(mec)
	end
	player:sendExtendedOpcode(R.OP, table.concat({ soloActualizar and "U" or "I", clave, sinSep(t.nombre), sinSep(t.meta), table.concat(jefes, "~"),
		math.floor(R.restante()), R.emblemas(player), estado, sinSep(texto or porque or "") }, "|"))
end

local opcode = CreatureEvent("RaidOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= R.OP or not R.ACTIVA then
		return
	end
	local que, clave = buffer:match("^(%u)|?([%w_]*)$")
	clave = (clave ~= "" and clave) or R.ultima and R.ultima[player:getGuid()]
	local t = clave and R.tipos[clave]
	if not t then
		return
	end
	if que == "E" then
		player:sendExtendedOpcode(R.OP, "C")
		if t.pedir then
			t.pedir(player)
		end
	elseif que == "P" then
		R.ventana(player, clave)
	end
end
opcode:register()

R.ultima = R.ultima or {} -- [guid] = clave de la última ventana abierta (para «E» sin clave)

--- La abre el portal de cada raid.
function R.abrir(player, clave)
	R.ultima[player:getGuid()] = clave
	R.ventana(player, clave)
end

local login = CreatureEvent("RaidLogin")
function login.onLogin(player)
	player:registerEvent("RaidOpcode")
	return true
end
login:register()

-- !raid: progreso de la semana y emblemas (todas las raids registradas). «!raid entrar» junto al portal de una raid: lo
-- mismo que el botón Entrar de la ventana (para clientes sin el módulo game_raid).
local cmd = TalkAction("!raid")
function cmd.onSay(player, words, param)
	if not R.ACTIVA then
		return true
	end
	if (param or ""):lower():find("entrar") then
		local p = player:getPosition()
		for _, t in pairs(R.tipos) do
			if t.portal and p.z == t.portal.z and p:getDistance(t.portal) <= (t.radio or 5) and t.pedir then
				t.pedir(player)
				return false
			end
		end
		aviso(player, "Tienes que estar junto al portal de una raid.")
		return false
	end
	local l = {}
	for clave, t in pairs(R.tipos) do
		local id = R.idDe(player, clave)
		local n, total = 0, #t.jefes
		for _ in pairs(R.jefesMuertos(id)) do
			n = n + 1
		end
		l[#l + 1] = ("%s: %s"):format(t.nombre, id and ("%d de %d jefes esta semana"):format(n, total) or "sin progreso esta semana")
	end
	table.sort(l)
	aviso(player, ("%s. Emblemas del Umbral: %d. El progreso se reinicia en %s."):format(#l > 0 and table.concat(l, " · ") or "No hay raids",
		R.emblemas(player), R.tiempo(R.restante())))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()

local arranque = GlobalEvent("RaidArranque")
function arranque.onStartup()
	if not R.ACTIVA then
		log("APAGADA (Raid.ACTIVA = false): no se registra ninguna raid")
		return true
	end
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_raid_id` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `raid` VARCHAR(32) NOT NULL, `semana` INT NOT NULL,
		`jefes` INT NOT NULL DEFAULT 0, `creada` INT NOT NULL, KEY `raid_semana` (`raid`, `semana`))]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_raid_config` (`clave` VARCHAR(32) NOT NULL PRIMARY KEY, `valor` VARCHAR(64) NOT NULL)]])
	db.query("INSERT IGNORE INTO `otmmo_raid_config` (`clave`, `valor`) VALUES ('reinicio_dia', '3'), ('reinicio_hora', '6')")
	leidoEn = 0
	R.leerConfig()
	log("ENCENDIDA: reinicio semanal el día {} a las {}:00 (semana {}, faltan {})", R.CONFIG.reinicio_dia, R.CONFIG.reinicio_hora, R.semana(), R.tiempo(R.restante()))
	return true
end
arranque:register()
