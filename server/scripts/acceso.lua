-- Acceso cerrado (Roadmap 0.5): solo entran al mundo las cuentas con Discord ligado (otmmo_discord_vinculos) cuyo
-- Discord está en otmmo_testers. Esa lista la llenan el panel (/ot-admin → Testers, origen «panel») y el bot El Faro
-- con quien tenga el rol «Tester» (origen «rol», tools/bot/juego.js). Ligar el Discord: valdren-online.com/mi-cuenta.
-- Siempre entran: cuentas de GM o más y las del arnés de pruebas (qa-N@prueba.local).
-- La comprobación es al entrar (onLogin): el login-server es una imagen de terceros y no se toca. Quien no puede ve
-- el aviso y se le saca a los pocos segundos.
-- INTERRUPTOR: Acceso.CERRADO (se aplica al reiniciar).

Acceso = Acceso or {}
local A = Acceso

A.CERRADO = true
A.WEB = "valdren-online.com/mi-cuenta"

local function consulta(q)
	local ok, r = pcall(db.storeQuery, q)
	return ok and r or false
end

local creada = false
local function crearTabla()
	if creada then return end
	pcall(db.query, [[CREATE TABLE IF NOT EXISTS `otmmo_testers` (
		`discord_id` VARCHAR(24) NOT NULL PRIMARY KEY,
		`origen` VARCHAR(8) NOT NULL DEFAULT 'panel',
		`nombre` VARCHAR(64) NOT NULL DEFAULT '',
		`alta` INT NOT NULL DEFAULT 0
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	creada = true
end

-- nil = puede entrar; si no, el motivo (texto para el aviso, cp1252).
function A.motivo(player)
	if not A.CERRADO or player:getAccountType() >= ACCOUNT_TYPE_GAMEMASTER then return nil end
	crearTabla()
	local cuenta = player:getAccountId()
	local q = consulta(("SELECT `email` FROM `accounts` WHERE `id` = %d"):format(cuenta))
	if q then
		local correo = result.getString(q, "email") or ""
		result.free(q)
		if correo:match("^qa%-%d+@prueba%.local$") then return nil end -- solo las del arnés (qa-N); las Kit* también son @prueba.local
	end
	q = consulta(("SELECT t.`discord_id` FROM `otmmo_discord_vinculos` v JOIN `otmmo_testers` t ON t.`discord_id` = v.`discord_id` WHERE v.`account_id` = %d"):format(cuenta))
	if q then
		result.free(q)
		return nil
	end
	q = consulta(("SELECT 1 FROM `otmmo_discord_vinculos` WHERE `account_id` = %d"):format(cuenta))
	if q then
		result.free(q)
		return "Valdren est\225 en pruebas cerradas y tu Discord todav\237a no est\225 en la lista de testers.\n\nP\237delo en nuestro Discord: en cuanto tengas el rol Tester podr\225s entrar (si te lo acaban de dar, espera un minuto y vuelve a entrar)."
	end
	return "Valdren est\225 en pruebas cerradas.\n\nPara entrar, liga tu cuenta con Discord en " .. A.WEB .. " y pide acceso de tester en nuestro Discord."
end

local function sacar(cid)
	local p = Player(cid)
	if p then p:remove() end
end

local ev = CreatureEvent("AccesoCerrado")
function ev.onLogin(player)
	local m = A.motivo(player)
	if not m then return true end
	logger.info("[Acceso] {} (cuenta {}) no esta en la lista de testers", player:getName(), player:getAccountId())
	local raiz = Condition(CONDITION_ROOTED)
	raiz:setParameter(CONDITION_PARAM_TICKS, 10000)
	player:addCondition(raiz)
	player:popupFYI(m)
	addEvent(sacar, 6000, player:getId())
	return true
end
ev:register()
