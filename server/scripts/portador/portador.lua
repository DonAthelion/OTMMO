-- Portador de Luz (31-oct, vault OT-MMO/premium/plan-portador-y-casas.md). Nunca «Premium» en lo que ve el jugador.
-- FUENTE DE VERDAD: accounts.lastday de Canary (fin de los días premium nativos). La escriben, fuera del juego, el
-- webhook de Ko-fi (server/cuentas/cuentas.py), el bot (Patreon y staff, tools/bot/portador.js) y el canje de códigos
-- de la web (plugin/otmmo/lib.php). Aquí se LEE de la BD (caché de 1 min), no con player:isPremium(): Canary carga la
-- cuenta al entrar y no vería unos días sumados con el jugador en línea hasta que vuelva a entrar.
--
-- Ventajas que se aplican aquí:
--   * Personajes: con Portador de Luz la cuenta tiene 5 (límite en cuentas.py y en la web). Al vencer, quedan libres
--     los 2 de MÁS NIVEL (empate: el más antiguo); con los demás no se puede entrar (no se borran). El login-server
--     (opentibiabr 1.1.4) no deja marcar personajes en la lista, así que el aviso sale al intentar entrar: ventana con
--     el motivo y fuera a los pocos segundos, sin poder moverse.
--   * Bono de experiencia: +10 % a la experiencia de MONSTRUOS (ver «Enganche» más abajo) durante las 2 primeras horas de juego
--     de cada día del Portador (contador por cuenta en otmmo_portador_bono, se reinicia a la hora del reinicio diario,
--     globalServerSaveTime). Lo recibe él y todo su grupo aunque no paguen, sin acumular (varios Portadores = +10 %).
--   * Casas (parte 3): Portador.es(player) / Portador.esCuenta(accountId) ya sirven para preguntarlo.
--
-- El estado en el panel de estados del cliente (estados.lua, clave «luz_portador») sale solo con MOSTRAR_ESTADO = true:
-- el cliente aún no tiene esa clave en game_estados.lua y la pintaría como «Efecto» con un icono genérico. Mientras,
-- el jugador lo ve con un aviso al entrar y otro cuando se le acaba el bono del día.

Portador = Portador or {}
local P = Portador

P.LIBRES = 2 -- personajes sin Portador de Luz
P.BONO = 1.10
P.BONO_SEGUNDOS = 2 * 3600
P.MOSTRAR_ESTADO = false
P.ESPERA_BLOQUEO_MS = 6000

local CACHE_MS = 60000
local TICK_MS = 30000

local function log(fmt, ...)
	logger.info("[Portador] " .. fmt, ...)
end

-- ── Enganche en la experiencia de Canary ─────────────────────────────────────────────────────────────────────────
-- Player:onGainExperience (data/events/scripts/player.lua) multiplica la experiencia de MONSTRUOS por
-- self:getFinalBonusStamina() (las misiones y los jugadores salen antes); aquí se redefine ese método:
--   * Canary daba ×1,5 a las cuentas premium con la stamina por encima de 39 h. Portador de Luz usa los días premium
--     nativos y la Biblia no deja ventajas de poder: ese +50 % desaparece para todos. El ×0,5 con 14 h o menos se queda.
--   * Se añade el bono del Portador (×1,10, P.multXp). Al entrar, login.lua de Canary lo usa también para el «XP boost»
--     que muestra el cliente.
-- No se engancha en experiencia.lua (EventCallback playerOnGainExperience): en este Canary el valor que devuelve ese
-- callback se descarta (EventCallback::execute solo devuelve si la llamada fue bien), así que no cambia nada.
-- (Las otras puertas «premium» nativas de Canary se listan en el vault: mercado, segundo hueco de presa, atuendos...)
function Player.getFinalBonusStamina(self)
	local stamina = 1
	if configManager.getBoolean(configKeys.STAMINA_SYSTEM) and self:getStamina() <= 840 then
		stamina = 0.5
	end
	return stamina * P.multXp(self)
end

-- ── Estado (accounts.lastday) ──────────────────────────────────────────────────────────────────────────────────────
local cache = {} -- [accountId] = { hasta = lastday, t = systemTime() }

function P.hastaCuenta(accountId, fresco)
	local c = cache[accountId]
	if c and not fresco and systemTime() - c.t < CACHE_MS then
		return c.hasta
	end
	local hasta = 0
	local ok, q = pcall(db.storeQuery, ("SELECT `lastday`, `premdays` FROM `accounts` WHERE `id` = %d"):format(accountId))
	if ok and q then
		hasta = Result.getNumber(q, "lastday") or 0
		-- Días puestos a mano solo en premdays (sin lastday): cuentan hasta que se pasen a lastday con
		-- server/sql/20261031_portador.sql. Canary no los ve (isPremium mira lastday), pero antes daban 5 personajes.
		local dias = Result.getNumber(q, "premdays") or 0
		if hasta == 0 and dias > 0 then
			hasta = os.time() + dias * 86400
		end
		Result.free(q)
	elseif c then
		hasta = c.hasta -- si la BD falla, lo último que se supo
	end
	cache[accountId] = { hasta = hasta, t = systemTime() }
	return hasta
end

function P.esCuenta(accountId, fresco)
	return P.hastaCuenta(accountId, fresco) > os.time()
end

--- ¿Es Portador de Luz? (para las casas y lo que venga). El staff no cuenta: no lleva el bono.
function P.es(player, fresco)
	return player and P.esCuenta(player:getAccountId(), fresco) or false
end

local function esStaff(player)
	return player:getAccountType() >= ACCOUNT_TYPE_GAMEMASTER or player:getGroup():getAccess()
end

-- ── Día del bono (empieza a la hora del reinicio diario) ───────────────────────────────────────────────────────────
local function horaReinicio()
	local h, m = tostring(configManager.getString(configKeys.GLOBAL_SERVER_SAVE_TIME) or ""):match("^(%d+):(%d+)")
	return tonumber(h) or 6, tonumber(m) or 0
end

function P.diaActual(ahora)
	ahora = ahora or os.time()
	local t = os.date("*t", ahora)
	t.hour, t.min = horaReinicio()
	t.sec = 0
	local inicio = os.time(t)
	if inicio > ahora then
		inicio = os.time({ year = t.year, month = t.month, day = t.day - 1, hour = t.hour, min = t.min, sec = 0 })
	end
	return inicio
end

-- ── Contador del bono ─────────────────────────────────────────────────────────────────────────────────────────────
local bono = {} -- [accountId] = { dia, segundos, t = systemTime() de la última suma, avisado }

local function cargarBono(accountId)
	local dia = P.diaActual()
	local b = { dia = dia, segundos = 0, t = systemTime() }
	local ok, q = pcall(db.storeQuery, ("SELECT `dia`, `segundos` FROM `otmmo_portador_bono` WHERE `account_id` = %d"):format(accountId))
	if ok and q then
		if Result.getNumber(q, "dia") == dia then
			b.segundos = Result.getNumber(q, "segundos") or 0
		end
		Result.free(q)
	end
	b.avisado = b.segundos >= P.BONO_SEGUNDOS
	bono[accountId] = b
	return b
end

local function guardarBono(accountId, b)
	pcall(db.asyncQuery, ("INSERT INTO `otmmo_portador_bono` (`account_id`, `dia`, `segundos`) VALUES (%d, %d, %d)"
		.. " ON DUPLICATE KEY UPDATE `dia` = VALUES(`dia`), `segundos` = VALUES(`segundos`)"):format(accountId, b.dia, b.segundos))
end

--- ms de bono que le quedan HOY a este jugador como Portador (0 si no es Portador o ya lo gastó).
function P.bonoPropio(player)
	if not P.es(player) then
		return 0
	end
	local acc = player:getAccountId()
	local b = bono[acc] or cargarBono(acc)
	if b.dia ~= P.diaActual() then
		b.dia, b.segundos, b.t, b.avisado = P.diaActual(), 0, systemTime(), false
	end
	local resta = (P.BONO_SEGUNDOS - b.segundos) * 1000 - (systemTime() - b.t)
	return math.max(0, resta)
end

--- ms de bono que recibe (el suyo o el de algún Portador de su grupo en línea; no se acumulan). 0 = sin bono.
function P.bonoDe(player)
	local mejor = P.bonoPropio(player)
	local party = player:getParty()
	if party then
		local gente = party:getMembers() or {}
		gente[#gente + 1] = party:getLeader()
		for _, m in ipairs(gente) do
			if m and m:getId() ~= player:getId() then
				mejor = math.max(mejor, P.bonoPropio(m))
			end
		end
	end
	return mejor
end

--- Multiplicador del bono (solo experiencia de monstruos, vía Player.getFinalBonusStamina).
function P.multXp(player)
	return P.bonoDe(player) > 0 and P.BONO or 1
end

--- Para estados.lua: ms que quedan y el total, o nil.
function P.estado(player)
	if not P.MOSTRAR_ESTADO then
		return nil
	end
	local ms = P.bonoDe(player)
	if ms <= 0 then
		return nil
	end
	return ms, P.BONO_SEGUNDOS * 1000
end

local function texto(ms)
	local min = math.ceil(ms / 60000)
	if min >= 60 then
		local h, m = math.floor(min / 60), min % 60
		return m > 0 and ("%d h %d min"):format(h, m) or ("%d h"):format(h)
	end
	return ("%d min"):format(min)
end

local repaso = GlobalEvent("PortadorBono")
function repaso.onThink(interval)
	local ahora, dia = systemTime(), P.diaActual()
	local vistas = {}
	for _, p in ipairs(Game.getPlayers()) do
		local acc = p:getAccountId()
		if not vistas[acc] and P.es(p) then
			vistas[acc] = true
			local b = bono[acc] or cargarBono(acc)
			if b.dia ~= dia then
				b.dia, b.segundos, b.avisado = dia, 0, false
			else
				-- tope por si el contador estuvo parado (Portador renovado con el personaje en línea)
				local paso = math.min(ahora - b.t, TICK_MS * 2)
				b.segundos = math.min(P.BONO_SEGUNDOS + 3600, b.segundos + math.floor(paso / 1000 + 0.5))
			end
			b.t = ahora
			guardarBono(acc, b)
			if b.segundos >= P.BONO_SEGUNDOS and not b.avisado then
				b.avisado = true
				p:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Portador de Luz: se acabó tu bono de experiencia de hoy. Vuelve con el próximo reinicio diario.")
			end
		end
	end
	return true
end
repaso:interval(TICK_MS)
repaso:register()

-- ── Personajes bloqueados al vencer ───────────────────────────────────────────────────────────────────────────────
--- ¿Este personaje queda fuera del límite de una cuenta sin Portador de Luz? Libres: los LIBRES de más nivel.
function P.bloqueado(player)
	if esStaff(player) or P.es(player, true) then
		return false
	end
	local ok, q = pcall(db.storeQuery, ("SELECT `id` FROM `players` WHERE `account_id` = %d AND `deletion` = 0"
		.. " ORDER BY `level` DESC, `experience` DESC, `id` ASC"):format(player:getAccountId()))
	if not ok or not q then
		return false -- si la BD falla, se deja entrar
	end
	local n, puesto = 0, nil
	repeat
		n = n + 1
		if Result.getNumber(q, "id") == player:getGuid() then
			puesto = n
		end
	until not Result.next(q)
	Result.free(q)
	return puesto ~= nil and puesto > P.LIBRES
end

local entrar = CreatureEvent("PortadorLogin")
function entrar.onLogin(player)
	if P.bloqueado(player) then
		log("{} bloqueado: cuenta {} sin Portador de Luz y con más de {} personajes", player:getName(), player:getAccountId(), P.LIBRES)
		player:setMoveLocked(true)
		local msg = ("Este personaje está bloqueado.\n\nSin Portador de Luz una cuenta juega con %d personajes: los %d de más nivel. "
			.. "Los demás no se borran: vuelven en cuanto renueves Portador de Luz (en «Mi cuenta» de la web o en Discord).\n\n"
			.. "Sales del juego en unos segundos."):format(P.LIBRES, P.LIBRES)
		player:popupFYI(msg)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Personaje bloqueado: sin Portador de Luz solo se juega con los 2 de más nivel.")
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				p:remove()
			end
		end, P.ESPERA_BLOQUEO_MS, player:getId())
		return true
	end
	if P.es(player, true) then
		local vuelve = BolaCristal and BolaCristal.vuelve and BolaCristal.vuelve(player) -- vuelve de mirar: sin repetir el aviso
		local acc = player:getAccountId()
		local b = cargarBono(acc)
		local resta = P.bonoPropio(player)
		local hasta = os.date("%d/%m/%Y", P.hastaCuenta(acc))
		if vuelve then
			-- nada
		elseif resta > 0 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Portador de Luz hasta el %s. Bono de experiencia: +10 %% para ti y tu grupo, te quedan %s hoy."):format(hasta, texto(resta)))
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Portador de Luz hasta el %s. Ya usaste el bono de experiencia de hoy: vuelve con el próximo reinicio diario."):format(hasta))
		end
		b.t = systemTime()
	end
	return true
end
entrar:register()

local arranque = GlobalEvent("PortadorArranque")
function arranque.onStartup()
	local ok = pcall(db.query, [[CREATE TABLE IF NOT EXISTS `otmmo_portador_bono` (
		`account_id` INT NOT NULL PRIMARY KEY, `dia` INT NOT NULL, `segundos` INT NOT NULL DEFAULT 0
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	local h, m = horaReinicio()
	log("activo: bono +10 % las 2 primeras horas del día (empieza a las {}:{}){}", h, ("%02d"):format(m), ok and "" or " - sin tabla del bono")
	return true
end
arranque:register()
