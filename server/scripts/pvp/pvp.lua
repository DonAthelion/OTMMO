-- PvP instanciado: la BASE (vault OT-MMO/pvp/plan-pvp.md §5 paso 1, aprobado por el usuario el 26-oct; detalle en
-- OT-MMO/pvp/base.md). Aquí vive lo común a arenas y campos de batalla:
--   · Atributos Templanza (menos daño recibido de jugadores) y Ferocidad (más daño contra jugadores): los da el equipo
--     (columnas `templanza` y `ferocidad` de otmmo_equipo, equipo/equipo.lua → Equipo.pvp). Solo entre jugadores (o sus
--     invocaciones): contra monstruos no hacen nada. 1 punto = 1 %. Se aplican antes de la armadura, como la heroica.
--   · Monedas Puntos de batalla (CB) y Puntos de arena: saldo del personaje en storage (como los Emblemas del Faro), con
--     TOPE SEMANAL de lo que se gana (semana de lunes a domingo, hora del servidor).
--   · Rating por modalidad y temporada (tabla otmmo_pvp_rating; Elo sencillo: rating visible y MMR oculto para emparejar).
--   · Desertor: salir a mitad de partida deja 15 min sin poder volver a la cola.
-- La cola y la ventana están en pvp/cola.lua; las arenas en pvp/arena.lua.

Pvp = Pvp or {}
local P = Pvp

P.ST = {
	batalla = 47950, -- saldo de Puntos de batalla
	arena = 47951, -- saldo de Puntos de arena
	semana = 47952, -- semana a la que se refieren los dos contadores de abajo
	ganadoBatalla = 47953, -- Puntos de batalla ganados esta semana
	ganadoArena = 47954, -- Puntos de arena ganados esta semana
	desertor = 47955, -- os.time() hasta el que es desertor
}
P.SUB_PACIFICO = 47960 -- condición de espectador en la arena (se quita al salir y al entrar al juego)
P.SUB_AJUSTE = 47961 -- vida y maná extra del ajuste al tope del tramo (se quita al salir del campo y al entrar al juego)
P.TOPE = { batalla = 1500, arena = 800 } -- por semana (propuesta, a revisar)
P.NOMBRE_MONEDA = { batalla = "Puntos de batalla", arena = "Puntos de arena" }
P.DESERTOR_S = 15 * 60
P.TOPE_ATRIBUTO = { templanza = 50, ferocidad = 50 } -- % máximo que cuenta de cada uno
-- Temporada: unas 8 semanas (plan §3). La semana 1 empieza el lunes 26-oct-2026 a las 00:00 del servidor.
P.TEMPORADA = 1
P.EPOCA = os.time({ year = 2026, month = 10, day = 26, hour = 0, min = 0, sec = 0 })
P.SEMANAS_TEMPORADA = 8
P.RATING_INICIAL = 1500
P.K_RATING, P.K_MMR = 32, 24

local function log(fmt, ...)
	logger.info("[PvP] " .. fmt, ...)
end
P.log = log

function P.limpio(s)
	return Cine and Cine.limpio(s) or (tostring(s):gsub("[|^~]", ""))
end

function P.aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, P.limpio(texto))
end

-- ── Semana y temporada ──────────────────────────────────────────────────────────────────────────────────────────
function P.semana(t)
	return math.floor(((t or os.time()) - P.EPOCA) / (7 * 86400))
end

--- Semana de la temporada (1..8) y segundos que faltan para que se renueve el tope.
function P.semanaTemporada()
	local s = P.semana()
	local fin = P.EPOCA + (s + 1) * 7 * 86400
	return (s % P.SEMANAS_TEMPORADA) + 1, math.max(0, fin - os.time())
end

-- ── Monedas ─────────────────────────────────────────────────────────────────────────────────────────────────────
local function ponerAlDia(player)
	local s = P.semana()
	if player:getStorageValue(P.ST.semana) ~= s then
		player:setStorageValue(P.ST.semana, s)
		player:setStorageValue(P.ST.ganadoBatalla, 0)
		player:setStorageValue(P.ST.ganadoArena, 0)
	end
end

function P.saldo(player, moneda)
	return math.max(0, player:getStorageValue(P.ST[moneda]))
end

--- Lo ganado esta semana de esa moneda y su tope.
function P.ganado(player, moneda)
	ponerAlDia(player)
	local st = moneda == "batalla" and P.ST.ganadoBatalla or P.ST.ganadoArena
	return math.max(0, player:getStorageValue(st)), P.TOPE[moneda]
end

--- Suma n de la moneda sin pasar del tope semanal. Devuelve lo que se sumó de verdad (0 si ya estaba en el tope).
function P.sumar(player, moneda, n)
	local ganado, tope = P.ganado(player, moneda)
	local dar = math.max(0, math.min(n, tope - ganado))
	if dar > 0 then
		local st = moneda == "batalla" and P.ST.ganadoBatalla or P.ST.ganadoArena
		player:setStorageValue(st, ganado + dar)
		player:setStorageValue(P.ST[moneda], P.saldo(player, moneda) + dar)
	end
	return dar
end

--- Descuenta n si los tiene (true) o no toca nada (false). Para los vendedores PvP (paso 7).
function P.gastar(player, moneda, n)
	local s = P.saldo(player, moneda)
	if s < n then
		return false
	end
	player:setStorageValue(P.ST[moneda], s - n)
	return true
end

-- ── Desertor ────────────────────────────────────────────────────────────────────────────────────────────────────
function P.desertor(player)
	return math.max(0, player:getStorageValue(P.ST.desertor) - os.time())
end

function P.marcarDesertor(player)
	player:setStorageValue(P.ST.desertor, os.time() + P.DESERTOR_S)
	P.aviso(player, ("Abandonaste la partida: eres desertor %d min y no puedes volver a la cola."):format(P.DESERTOR_S / 60))
	log("{} desertor {} s", player:getName(), P.DESERTOR_S)
end

-- ── Rating por modalidad (tabla otmmo_pvp_rating) ───────────────────────────────────────────────────────────────
local cacheRating = {} -- [guid] = { [modo] = { rating, mmr, jugadas, ganadas, mejor } }

function P.rating(guid, modo)
	cacheRating[guid] = cacheRating[guid] or {}
	local r = cacheRating[guid][modo]
	if r then
		return r
	end
	r = { rating = P.RATING_INICIAL, mmr = P.RATING_INICIAL, jugadas = 0, ganadas = 0, mejor = P.RATING_INICIAL }
	local q = db.storeQuery(("SELECT `rating`, `mmr`, `jugadas`, `ganadas`, `mejor` FROM `otmmo_pvp_rating` WHERE `player_id` = %d AND `temporada` = %d AND `modo` = %s")
		:format(guid, P.TEMPORADA, db.escapeString(modo)))
	if q then
		r = { rating = Result.getNumber(q, "rating"), mmr = Result.getNumber(q, "mmr"), jugadas = Result.getNumber(q, "jugadas"),
			ganadas = Result.getNumber(q, "ganadas"), mejor = Result.getNumber(q, "mejor") }
		Result.free(q)
	end
	cacheRating[guid][modo] = r
	return r
end

local function guardarRating(guid, modo, r)
	db.query(("INSERT INTO `otmmo_pvp_rating` (`player_id`, `temporada`, `modo`, `rating`, `mmr`, `jugadas`, `ganadas`, `mejor`) VALUES (%d, %d, %s, %d, %d, %d, %d, %d) "
		.. "ON DUPLICATE KEY UPDATE `rating` = VALUES(`rating`), `mmr` = VALUES(`mmr`), `jugadas` = VALUES(`jugadas`), `ganadas` = VALUES(`ganadas`), `mejor` = VALUES(`mejor`)")
		:format(guid, P.TEMPORADA, db.escapeString(modo), r.rating, r.mmr, r.jugadas, r.ganadas, r.mejor))
end

local function media(guids, modo, campo)
	local s = 0
	for _, g in ipairs(guids) do
		s = s + P.rating(g, modo)[campo]
	end
	return #guids > 0 and s / #guids or P.RATING_INICIAL
end
P.mediaMmr = function(guids, modo)
	return media(guids, modo, "mmr")
end

--- Elo por equipos: resultado 1 (gana A), 0 (gana B) o 0.5 (empate). Devuelve { [guid] = { antes, despues } }.
-- El rating visible y el MMR se mueven con la expectativa que da el MMR de cada equipo (como WoW: quien gana a un equipo
-- más fuerte sube más).
function P.resolverRating(modo, guidsA, guidsB, resultado)
	local ma, mb = media(guidsA, modo, "mmr"), media(guidsB, modo, "mmr")
	local ea = 1 / (1 + 10 ^ ((mb - ma) / 400))
	local cambios = {}
	local function aplicar(guids, s, e)
		for _, g in ipairs(guids) do
			local r = P.rating(g, modo)
			local antes = r.rating
			r.rating = math.max(0, math.floor(r.rating + P.K_RATING * (s - e) + 0.5))
			r.mmr = math.max(0, math.floor(r.mmr + P.K_MMR * (s - e) + 0.5))
			r.jugadas = r.jugadas + 1
			if s == 1 then
				r.ganadas = r.ganadas + 1
			end
			r.mejor = math.max(r.mejor, r.rating)
			guardarRating(g, modo, r)
			cambios[g] = { antes = antes, despues = r.rating }
		end
	end
	aplicar(guidsA, resultado, ea)
	aplicar(guidsB, 1 - resultado, 1 - ea)
	return cambios
end

-- ── Atributos en el combate ─────────────────────────────────────────────────────────────────────────────────────
local function jugadorDe(c)
	if not c then
		return nil
	end
	if c:isPlayer() then
		return c:getPlayer()
	end
	local amo = c:getMaster()
	return amo and amo:isPlayer() and amo:getPlayer() or nil
end
P.jugadorDe = jugadorDe

--- Multiplicador del golpe de `atacante` (jugador) a `objetivo` (jugador). Parte pura: la usa el combate y la sonda.
function P.factor(ferocidad, templanza)
	local f = math.min(math.max(ferocidad or 0, 0), P.TOPE_ATRIBUTO.ferocidad)
	local t = math.min(math.max(templanza or 0, 0), P.TOPE_ATRIBUTO.templanza)
	return (1 + f / 100) * (1 - t / 100)
end

function P.atributos(player)
	if Equipo and Equipo.pvp then
		return Equipo.pvp(player)
	end
	return 0, 0
end

-- ── Ajuste de poder al tope del tramo (campos de batalla) ────────────────────────────────────────────────────────
-- Dentro de un campo, quien está por debajo del tope de su tramo (pvp/cola.lua, P.TRAMOS) pelea como si lo tuviera:
-- vida y maná máximos de ese nivel (lo que su vocación gana por nivel) y su daño y curación a jugadores multiplicados
-- por (tope / nivel) ^ AJUSTE_EXP, como mucho ×AJUSTE_MAX. Su equipo y sus talentos siguen contando.
-- El campo llama P.ajustar(player, tramo) al entrar y P.quitarAjuste(player) al salir.
P.TOPE_TRAMO = { 39, 59, 79, 99, 100 }
P.AJUSTE_EXP = 0.5 -- ponytail: perilla a calibrar en partidas reales (1 = lineal con el nivel, 0 = sin ajuste de daño)
P.AJUSTE_MAX = 2
local ajuste = {} -- [guid] = multiplicador de daño y curación

function P.multiplicadorAjuste(nivel, tope)
	if not tope or nivel >= tope then
		return 1
	end
	return math.min(P.AJUSTE_MAX, (tope / math.max(1, nivel)) ^ P.AJUSTE_EXP)
end

function P.quitarAjuste(player)
	ajuste[player:getGuid()] = nil
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, P.SUB_AJUSTE)
	local sobraV, sobraM = player:getHealth() - player:getMaxHealth(), player:getMana() - player:getMaxMana()
	if sobraV > 0 then
		player:addHealth(-sobraV)
	end
	if sobraM > 0 then
		player:addMana(-sobraM)
	end
end

function P.ajustar(player, tramo)
	P.quitarAjuste(player)
	local tope, nivel = P.TOPE_TRAMO[tramo], player:getLevel()
	if not tope or nivel >= tope then
		return
	end
	local voc = player:getVocation()
	local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
	c:setParameter(CONDITION_PARAM_SUBID, P.SUB_AJUSTE)
	c:setParameter(CONDITION_PARAM_TICKS, -1)
	c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTS, (tope - nivel) * voc:getHealthGain())
	c:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTS, (tope - nivel) * voc:getManaGain())
	player:addCondition(c)
	player:addHealth(player:getMaxHealth())
	player:addMana(player:getMaxMana())
	ajuste[player:getGuid()] = P.multiplicadorAjuste(nivel, tope)
	P.aviso(player, ("Campo de niveles %s: peleas como nivel %d."):format(P.TRAMOS and P.TRAMOS[tramo] or "?", tope))
end

function P.ajusteDe(player)
	return ajuste[player:getGuid()] or 1
end

local golpe = EventCallback("PvpAtributos")
function golpe.creatureOnCombat(caster, target, damage)
	if not (caster and target and damage) or not target:isPlayer() then
		return
	end
	local atacante = jugadorDe(caster)
	if not atacante then
		return
	end
	local aj = ajuste[atacante:getGuid()]
	if aj then -- daño y curación (también a sí mismo)
		for _, e in ipairs({ damage.primary, damage.secondary }) do
			if e and tonumber(e.value) and e.value ~= 0 then
				local v = math.floor(math.abs(e.value) * aj + 0.5)
				e.value = e.value < 0 and -v or v
			end
		end
	end
	if atacante == target then
		return
	end
	local _, fer = P.atributos(atacante)
	local tem = P.atributos(target)
	if fer == 0 and tem == 0 then
		return
	end
	local f = P.factor(fer, tem)
	for _, e in ipairs({ damage.primary, damage.secondary }) do
		if e and e.type ~= COMBAT_HEALING and tonumber(e.value) and e.value < 0 then
			e.value = -math.floor(-e.value * f + 0.5) -- valores negativos: redondeo al más cercano
		end
	end
end
golpe:register()

-- ── Tablas y arranque ───────────────────────────────────────────────────────────────────────────────────────────
local arranque = GlobalEvent("PvpArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_pvp_rating` (
		`player_id` INT NOT NULL,
		`temporada` SMALLINT UNSIGNED NOT NULL,
		`modo` VARCHAR(16) NOT NULL,
		`rating` SMALLINT UNSIGNED NOT NULL DEFAULT 1500,
		`mmr` SMALLINT UNSIGNED NOT NULL DEFAULT 1500,
		`jugadas` INT UNSIGNED NOT NULL DEFAULT 0,
		`ganadas` INT UNSIGNED NOT NULL DEFAULT 0,
		`mejor` SMALLINT UNSIGNED NOT NULL DEFAULT 1500,
		`actualizado` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
		PRIMARY KEY (`player_id`, `temporada`, `modo`),
		KEY `ranking` (`temporada`, `modo`, `rating`))]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_pvp_partidas` (
		`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`temporada` SMALLINT UNSIGNED NOT NULL,
		`modo` VARCHAR(16) NOT NULL,
		`mapa` VARCHAR(32) NOT NULL,
		`inicio` INT UNSIGNED NOT NULL,
		`duracion` INT UNSIGNED NOT NULL,
		`resultado` CHAR(1) NOT NULL,
		`equipo_a` VARCHAR(255) NOT NULL,
		`equipo_b` VARCHAR(255) NOT NULL,
		KEY `temporada` (`temporada`, `modo`))]])
	return true
end
arranque:register()

local salida = CreatureEvent("PvpLogout")
function salida.onLogout(player)
	cacheRating[player:getGuid()] = nil
	return true
end
salida:register()

local entrada = CreatureEvent("PvpLogin")
function entrada.onLogin(player)
	player:registerEvent("PvpLogout")
	-- por si el servidor se cayó con él de espectador en una arena
	player:removeCondition(CONDITION_PACIFIED, CONDITIONID_DEFAULT, P.SUB_PACIFICO)
	P.quitarAjuste(player) -- ídem dentro de un campo: quita la condición, recorta vida y maná y olvida el multiplicador
	return true
end
entrada:register()

-- !pvp: saldo y topes (para todos). Para probar (solo con MODO_PRUEBAS o en el arnés, personajes Prueba/Qa/Kit):
--   !pvp dar batalla|arena n · !pvp desertor · !pvp perdonar · !pvp atributos
local cmd = TalkAction("!pvp")
function cmd.onSay(player, words, param)
	param = (param or ""):lower()
	local nombre = player:getName()
	local probador = (MODO_PRUEBAS or PRUEBA_JUEGO) and (nombre:find("^Qa ") or nombre:find("^Prueba ") or nombre:find("^Kit"))
	local moneda, n = param:match("^dar (%a+) (%d+)$")
	if probador and moneda and P.TOPE[moneda] then
		local dado = P.sumar(player, moneda, tonumber(n))
		P.aviso(player, ("+%d %s (tope semanal: %d/%d)."):format(dado, P.NOMBRE_MONEDA[moneda], P.ganado(player, moneda)))
		return false
	elseif probador and param == "desertor" then
		P.marcarDesertor(player)
		return false
	elseif probador and param == "perdonar" then
		player:setStorageValue(P.ST.desertor, 0)
		P.aviso(player, "Ya no eres desertor.")
		return false
	elseif probador and param == "atributos" then
		local t, f = P.atributos(player)
		P.aviso(player, ("Templanza %d · Ferocidad %d."):format(t, f))
		return false
	end
	local gb, tb = P.ganado(player, "batalla")
	local ga, ta = P.ganado(player, "arena")
	local d = P.desertor(player)
	P.aviso(player, ("Puntos de batalla: %d (esta semana %d/%d) · Puntos de arena: %d (esta semana %d/%d)%s. Ventana PvP: tecla H.")
		:format(P.saldo(player, "batalla"), gb, tb, P.saldo(player, "arena"), ga, ta, d > 0 and (" · Desertor " .. math.ceil(d / 60) .. " min") or ""))
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
