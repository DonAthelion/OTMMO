-- Discord (El Faro, tools/bot/juego.js): vincular la cuenta con «!discord CÓDIGO» y la cola de crónicas para #crónicas.
-- Nada de HTTP desde aquí: todo pasa por tablas de la BD que el bot lee y escribe.
--   * otmmo_discord_codigos  (la escribe el bot con /vincular): código de un solo uso con caducidad.
--   * otmmo_discord_vinculos (la escribe este script al canjear el código; /desvincular la borra): cuenta ↔ Discord.
--   * otmmo_discord_cronicas (cola): nivel 100, jefe de mundo muerto, dungeon o heroica completada. El bot la lee cada
--     pocos segundos, decide si es un «primero» (tabla otmmo_discord_primeros, suya) y la marca como enviada.
--   * otmmo_discord_kv «juego_discord»: la escribe el arranque si Discord.ACTIVO; con ella el bot enciende /vincular.
-- Las tablas tienen la misma definición que tools/bot/bd.js (quien arranque primero las crea).
-- Todo va en pcall: si la BD falla no se rompe nada del juego.
--
-- INTERRUPTOR: Discord.ACTIVO. false = «!discord» sale como chat normal, no se encola nada y el bot deja /vincular en
-- «llega con la próxima actualización». Se aplica al reiniciar el servidor.

Discord = Discord or {}
local D = Discord

D.ACTIVO = true
D.NIVEL_CRONICA = 100
D.ESPERA_MS = 3000 -- entre dos «!discord» del mismo jugador

-- Jefes de mundo (clave del tipo de monstruo, la de los spawns) → nombre para Discord (UTF-8, va a la BD).
D.JEFES = {
	["El Gran Chambelan"] = "El Gran Chambelán",
	["El Primer Jurado"] = "El Primer Jurado",
	["Zafra Sin Dedos"] = "Zafra Sin Dedos",
	["Abuelo Cascajo"] = "Abuelo Cascajo",
	["Silvestre Tiznado"] = "Silvestre Tiznado",
	["Vieja Pinza"] = "Vieja Pinza",
	["El Coloso del Trueno"] = "El Coloso del Trueno",
	["La Bestia de las Fallas"] = "La Bestia de las Fallas",
	["Cobrador Mayor"] = "El Cobrador Mayor",
	["Cuerpo Fructifero"] = "El Cuerpo Fructífero",
	["Fresno el Olvidado"] = "Fresno el Olvidado",
	["Tronco Gimiente"] = "Tronco Gimiente",
	["Nudo Viejo"] = "Nudo Viejo",
	["El Fundidor del Conclave"] = "El Fundidor del Cónclave",
	["La Madre del Carbon"] = "La Madre del Carbón",
	["Garra Blanca"] = "Garra Blanca",
}

local CLASE = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }

local function log(fmt, ...)
	logger.info("[Discord] " .. fmt, ...)
end

local function sql(q)
	local ok, res = pcall(db.query, q)
	if not ok or not res then
		logger.error("[Discord] consulta fallida: {}", tostring(res))
		return false
	end
	return true
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
end

local function crearTablas()
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_discord_codigos` (
		`codigo` VARCHAR(12) NOT NULL PRIMARY KEY, `discord_id` VARCHAR(24) NOT NULL, `expira` INT NOT NULL,
		KEY `discord_id` (`discord_id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_discord_vinculos` (
		`account_id` INT NOT NULL PRIMARY KEY, `discord_id` VARCHAR(24) NOT NULL, `fecha` INT NOT NULL,
		UNIQUE KEY `discord_id` (`discord_id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_discord_cronicas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `tipo` VARCHAR(16) NOT NULL, `clave` VARCHAR(64) NOT NULL,
		`nombre` VARCHAR(100) NOT NULL DEFAULT '', `jugadores` VARCHAR(255) NOT NULL DEFAULT '', `fecha` INT NOT NULL,
		`enviado` TINYINT(1) NOT NULL DEFAULT 0, KEY `pendientes` (`enviado`, `id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_discord_kv` (
		`clave` VARCHAR(64) NOT NULL PRIMARY KEY, `valor` TEXT NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end

--- Encola una crónica (tipo «nivel100», «jefe» o «dungeon»). jugadores: lista de nombres.
function D.cronica(tipo, clave, nombre, jugadores)
	if not D.ACTIVO then
		return
	end
	local lista = table.concat(jugadores or {}, ", ")
	if #lista > 255 then
		lista = lista:sub(1, 252) .. "..."
	end
	sql(("INSERT INTO `otmmo_discord_cronicas` (`tipo`, `clave`, `nombre`, `jugadores`, `fecha`) VALUES (%s, %s, %s, %s, %d)")
		:format(db.escapeString(tipo), db.escapeString(clave), db.escapeString(nombre or ""), db.escapeString(lista), os.time()))
end

--- dungeon_admin.lua (A.completada) lo llama al morir el jefe final. id ya lleva «_heroica» si lo es.
function D.dungeon(id, inst)
	if not D.ACTIVO or not inst then
		return
	end
	local nombres = {}
	for _, nombre in pairs(inst.miembros or {}) do
		nombres[#nombres + 1] = nombre
	end
	table.sort(nombres)
	D.cronica("dungeon", id, DungeonAdmin and DungeonAdmin.nombres[id] or id, nombres)
end

-- ── !discord CÓDIGO ─────────────────────────────────────────────────────────────────────────────────────────────
local ultimo = {} -- [guid] = ms del último intento

local cmd = TalkAction("!discord")
function cmd.onSay(player, words, param)
	if not D.ACTIVO then
		return false
	end
	local guid, t = player:getGuid(), systemTime()
	if ultimo[guid] and t - ultimo[guid] < D.ESPERA_MS then
		aviso(player, "Espera unos segundos antes de volver a intentarlo.")
		return true
	end
	ultimo[guid] = t
	local codigo = (param or ""):upper():gsub("%s+", "")
	if not codigo:match("^[A-Z0-9]+$") or #codigo < 4 or #codigo > 12 then
		aviso(player, "Para vincular tu cuenta con Discord: escribe /vincular en el servidor de Discord de Valdren y luego aquí !discord CÓDIGO.")
		return true
	end
	local ok, err = pcall(function()
		local q = db.storeQuery(("SELECT `discord_id` FROM `otmmo_discord_codigos` WHERE `codigo` = %s AND `expira` >= %d")
			:format(db.escapeString(codigo), os.time()))
		if not q then
			aviso(player, "Ese código no existe o ya caducó. Pide otro con /vincular en Discord.")
			return
		end
		local discordId = Result.getString(q, "discord_id")
		Result.free(q)
		local cuenta = player:getAccountId()
		-- un solo uso: se borra antes de vincular; una cuenta ↔ un Discord (lo anterior de cualquiera de los dos se quita)
		sql(("DELETE FROM `otmmo_discord_codigos` WHERE `codigo` = %s OR `discord_id` = %s"):format(db.escapeString(codigo), db.escapeString(discordId)))
		sql(("DELETE FROM `otmmo_discord_vinculos` WHERE `account_id` = %d OR `discord_id` = %s"):format(cuenta, db.escapeString(discordId)))
		if sql(("INSERT INTO `otmmo_discord_vinculos` (`account_id`, `discord_id`, `fecha`) VALUES (%d, %s, %d)")
				:format(cuenta, db.escapeString(discordId), os.time())) then
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			aviso(player, "Cuenta vinculada con Discord. En unos segundos tendrás el rol de tu clase en el servidor.")
			log("cuenta {} vinculada ({})", cuenta, player:getName())
		else
			aviso(player, "No se pudo vincular ahora. Inténtalo de nuevo en un rato.")
		end
	end)
	if not ok then
		logger.error("[Discord] !discord: {}", tostring(err))
		aviso(player, "No se pudo vincular ahora. Inténtalo de nuevo en un rato.")
	end
	return true
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()

-- ── Nivel 100 ───────────────────────────────────────────────────────────────────────────────────────────────────
local avance = CreatureEvent("DiscordAvance")
function avance.onAdvance(player, skill, antes, despues)
	if skill == SKILL_LEVEL and antes < D.NIVEL_CRONICA and despues >= D.NIVEL_CRONICA and D.ACTIVO then
		local clase = CLASE[player:getVocation():getBaseId()]
		if clase then
			D.cronica("nivel100", clase, player:getName(), { player:getName() })
		end
	end
	return true
end
avance:register()

local entrar = CreatureEvent("DiscordLogin")
function entrar.onLogin(player)
	player:registerEvent("DiscordAvance")
	return true
end
entrar:register()

-- ── Jefes de mundo ──────────────────────────────────────────────────────────────────────────────────────────────
do
	local hechos = {} -- [id del monstruo] = true: una crónica por muerte aunque lo maten varios
	local matar = EventCallback("DiscordJefesMundo")
	function matar.playerOnKill(player, monster)
		if not D.ACTIVO or not monster or not monster:isMonster() then
			return
		end
		local nombre = D.JEFES[monster:getName()]
		local mid = monster:getId()
		if not nombre or hechos[mid] then
			return
		end
		hechos[mid] = true
		addEvent(function() hechos[mid] = nil end, 5000)
		-- quienes estaban: los jugadores a 15 casillas en el mismo piso (el que lo remató siempre)
		local pos, nombres, vistos = monster:getPosition(), { player:getName() }, { [player:getGuid()] = true }
		for _, c in ipairs(Game.getSpectators(pos, false, true, 15, 15, 15, 15) or {}) do
			if c:isPlayer() and not vistos[c:getGuid()] then
				vistos[c:getGuid()] = true
				nombres[#nombres + 1] = c:getName()
			end
		end
		D.cronica("jefe", monster:getName(), nombre, nombres)
	end
	matar:register()
end

-- ── Arranque ────────────────────────────────────────────────────────────────────────────────────────────────────
local arranque = GlobalEvent("DiscordArranque")
function arranque.onStartup()
	if D.ACTIVO then
		crearTablas()
		sql(("REPLACE INTO `otmmo_discord_kv` (`clave`, `valor`) VALUES ('juego_discord', '%d')"):format(os.time()))
		sql(("DELETE FROM `otmmo_discord_codigos` WHERE `expira` < %d"):format(os.time()))
		log("activo: !discord y crónicas")
	else
		pcall(db.query, "DELETE FROM `otmmo_discord_kv` WHERE `clave` = 'juego_discord'")
	end
	return true
end
arranque:register()
