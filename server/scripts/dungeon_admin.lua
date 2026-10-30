-- Administración de dungeons desde el panel (tools/panel, secciones «Dungeons» y «Reinicios»).
--   * otmmo_dungeon_estado: una fila por dungeon (habilitada la escribe el panel; copias_activas e iniciadas las escribe
--     este script). Cerrar una dungeon = la sala de entrada y el buscador la rechazan («cerrada por mantenimiento»); las
--     copias ya abiertas siguen hasta que terminen. El estado se relee de la BD cada CACHE s: no hace falta reiniciar.
--   * otmmo_dungeon_partidas: una fila por personaje y dungeon COMPLETADA (jefe final muerto). La escribe completada().
--   * otmmo_avisos: avisos de servidor que deja el ejecutor del host antes de un reinicio programado; aquí se emiten.
-- Las tablas las crea este script (CREATE TABLE IF NOT EXISTS). Un dungeon nuevo se da de alta con
-- DungeonAdmin.registrar(id, nombre) en su onStartup (o añadiéndolo a la lista de abajo); el panel lista lo que haya.
-- Nada de esto puede romper un dungeon: todo va en pcall y, si la BD falla, la dungeon sigue ABIERTA.

DungeonAdmin = DungeonAdmin or {}
local A = DungeonAdmin

local CACHE = 15 -- segundos entre lecturas del estado en BD
local AVISOS_MS = 5000
local VOCACION = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }

A.nombres = A.nombres or {} -- [id] = nombre de la ficha
A.estado = A.estado or {} -- [id] = habilitada (bool), copia de la BD
A.contadores = A.contadores or {} -- [id] = function() -> copias abiertas

local function sql(q)
	local ok, err = pcall(db.query, q)
	if not ok then
		logger.error("[DungeonAdmin] {}", tostring(err))
	end
	return ok
end

function A.registrar(id, nombre, contador)
	A.nombres[id] = nombre
	if contador then
		A.contadores[id] = contador
	end
	if A.listo then
		sql(("INSERT INTO `otmmo_dungeon_estado` (`id`, `nombre`, `habilitada`, `desde`) VALUES (%s, %s, 1, %d) ON DUPLICATE KEY UPDATE `nombre` = VALUES(`nombre`)")
			:format(db.escapeString(id), db.escapeString(nombre), os.time()))
	end
end

--- ¿Se puede entrar? (true si no se sabe: la BD caída no cierra nada). Devuelve también el motivo.
function A.abierta(id)
	if A.estado[id] == false then
		return false, "Cerrada por mantenimiento"
	end
	local base = id:match("^(.-)_heroica$") -- cerrar la normal cierra también su heroica
	if base and A.estado[base] == false then
		return false, "Cerrada por mantenimiento"
	end
	return true
end

--- Lo mismo a partir de la ficha de la sala (sala_dungeon.lua).
function A.abiertaFicha(ficha)
	for id, nombre in pairs(A.nombres) do
		if nombre == ficha.nombre then
			return A.abierta(id)
		end
	end
	return true
end

function A.entrada(id)
	sql(("UPDATE `otmmo_dungeon_estado` SET `iniciadas` = `iniciadas` + 1 WHERE `id` = %s"):format(db.escapeString(id)))
end

--- Jefe final muerto: una fila por personaje de la copia. inst.miembros = { [guid] = nombre }, inst.inicio en ms.
function A.completada(id, inst)
	if inst and inst.heroica then -- heroicas/heroicas.lua: las partidas heroicas van aparte («<id>_heroica»)
		id = id .. "_heroica"
	end
	local ok, err = pcall(function()
		local ahora = os.time()
		local dur = math.max(0, math.floor((systemTime() - (inst.inicio or systemTime())) / 1000))
		local n = 0
		for _ in pairs(inst.miembros) do
			n = n + 1
		end
		local partida = ahora * 1000 + ((inst.id or 0) % 1000)
		for guid, nombre in pairs(inst.miembros) do
			local p = Player(nombre)
			local voc = p and VOCACION[p:getVocation():getBaseId()] or ""
			sql(("INSERT INTO `otmmo_dungeon_partidas` (`partida`, `dungeon`, `fecha`, `duracion`, `tamano`, `player_id`, `personaje`, `vocacion`) VALUES (%d, %s, %d, %d, %d, %d, %s, %s)")
				:format(partida, db.escapeString(id), ahora, dur, n, guid, db.escapeString(nombre), db.escapeString(voc)))
		end
	end)
	if not ok then
		logger.error("[DungeonAdmin] completada({}): {}", tostring(id), tostring(err))
	end
	if Discord and Discord.dungeon then -- discord/discord.lua: crónica para #crónicas (el bot decide si es la primera)
		pcall(Discord.dungeon, id, inst)
	end
end

local function leerEstado()
	local q = db.storeQuery("SELECT `id`, `habilitada` FROM `otmmo_dungeon_estado`")
	if not q then
		return
	end
	local nuevo = {}
	repeat
		nuevo[Result.getString(q, "id")] = Result.getNumber(q, "habilitada") ~= 0
	until not Result.next(q)
	Result.free(q)
	A.estado = nuevo
end

local function copias()
	for id, f in pairs(A.contadores) do
		local ok, n = pcall(f)
		if ok and type(n) == "number" then
			sql(("UPDATE `otmmo_dungeon_estado` SET `copias_activas` = %d WHERE `id` = %s AND `copias_activas` <> %d")
				:format(n, db.escapeString(id), n))
		end
	end
end

local function cicloEstado()
	pcall(leerEstado)
	pcall(copias)
	addEvent(cicloEstado, CACHE * 1000)
end

-- Avisos de servidor (cuenta atrás de los reinicios programados): solo los posteriores al arranque.
local ultimoAviso = 0
local function cicloAvisos()
	local ok, err = pcall(function()
		local q = db.storeQuery(("SELECT `id`, `texto` FROM `otmmo_avisos` WHERE `id` > %d ORDER BY `id` LIMIT 10"):format(ultimoAviso))
		if q then
			repeat
				ultimoAviso = Result.getNumber(q, "id")
				Game.broadcastMessage(Result.getString(q, "texto"), MESSAGE_GAME_HIGHLIGHT)
			until not Result.next(q)
			Result.free(q)
		end
	end)
	if not ok then
		logger.error("[DungeonAdmin] avisos: {}", tostring(err))
	end
	addEvent(cicloAvisos, AVISOS_MS)
end

local arranque = GlobalEvent("DungeonAdminArranque")
function arranque.onStartup()
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_dungeon_estado` (
		`id` VARCHAR(32) NOT NULL PRIMARY KEY, `nombre` VARCHAR(64) NOT NULL, `habilitada` TINYINT NOT NULL DEFAULT 1,
		`copias_activas` INT NOT NULL DEFAULT 0, `iniciadas` INT NOT NULL DEFAULT 0, `desde` INT NOT NULL DEFAULT 0)]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_dungeon_partidas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `partida` BIGINT NOT NULL, `dungeon` VARCHAR(32) NOT NULL,
		`fecha` INT NOT NULL, `duracion` INT NOT NULL, `tamano` TINYINT NOT NULL, `player_id` INT NOT NULL,
		`personaje` VARCHAR(64) NOT NULL, `vocacion` VARCHAR(24) NOT NULL DEFAULT '',
		KEY `dungeon_fecha` (`dungeon`, `fecha`), KEY `jugador` (`player_id`))]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_avisos` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `texto` VARCHAR(200) NOT NULL, `creado` INT NOT NULL)]])
	A.listo = true
	for id, nombre in pairs(A.nombres) do
		A.registrar(id, nombre)
	end
	pcall(function()
		local q = db.storeQuery("SELECT COALESCE(MAX(`id`), 0) AS m FROM `otmmo_avisos`")
		if q then
			ultimoAviso = Result.getNumber(q, "m")
			Result.free(q)
		end
	end)
	addEvent(cicloEstado, 1000)
	addEvent(cicloAvisos, AVISOS_MS)
	return true
end
arranque:register()

-- Dungeons conocidas (ids = los del buscador; nombres = FICHA.nombre). Los contadores de copias abiertas los dan las
-- propias dungeons (Dungeon.abiertas: todas son ya de la biblioteca).
local function porTipo(tipo)
	return function()
		local n = 0
		for _, inst in pairs(Dungeon and Dungeon.abiertas or {}) do
			if inst.tipo == tipo then
				n = n + 1
			end
		end
		return n
	end
end
A.registrar("fortaleza", "La Fortaleza de los Bandidos", porTipo("fortaleza"))
A.registrar("abadia", "La Abadía Sumergida", porTipo("abadia"))
A.registrar("bastion", "El Bastión del Campanario Hundido", porTipo("bastion"))
A.registrar("fundicion", "La Fundición del Sol Roto", porTipo("fundicion"))
A.registrar("santuario", "El Santuario de los Juramentos", porTipo("santuario"))
A.registrar("archivo", "El Archivo de los Nombres", porTipo("archivo"))
A.registrar("bateria", "La Batería del Cielo", porTipo("bateria"))
A.registrar("palacio", "El Palacio de las Voces", porTipo("palacio"))
A.registrar("camara", "La Cámara del Noveno Sello", porTipo("camara"))
A.registrar("gorruk", "El salón de Gorruk", porTipo("gorruk"))
A.registrar("cripta", "La Cripta del Rey Hueco", porTipo("cripta")) -- instanciada desde el 27-oct (cripta-v2)

-- Versión heroica de cada una (heroicas/heroicas.lua): id «<id>_heroica», se cierra aparte en el panel.
local function heroicas(tipo)
	return function()
		local n = 0
		for _, inst in pairs(Dungeon and Dungeon.abiertas or {}) do
			if inst.tipo == tipo and inst.heroica then
				n = n + 1
			end
		end
		local M = ({ gorruk = Gorruk, cripta = Cripta })[tipo]
		for _, inst in pairs(M and M.instancias or {}) do
			if inst.heroica then
				n = n + 1
			end
		end
		return n
	end
end
for _, id in ipairs({ "fortaleza", "abadia", "bastion", "fundicion", "santuario", "archivo", "bateria", "palacio", "camara", "gorruk", "cripta" }) do
	A.registrar(id .. "_heroica", A.nombres[id] .. " (heroica)", heroicas(id))
end
