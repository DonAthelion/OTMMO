-- Casas de alquiler y subastas (parte 3 del Portador de Luz; vault OT-MMO/premium/plan-portador-y-casas.md).
--
-- INTERRUPTOR: Casas.ACTIVAS. false = no hace nada (ni tablas, ni pujas, ni alquileres, ni «!casa»). Encenderlo
-- DESPUÉS de publicar el mapa con las casas de los pueblos (tools/map-editor/scripts/construir_casas_pueblos.mts): sin
-- ese mapa, las casas 56-64 no existen y se saltan (con aviso en el log), las de Vigilia sí funcionarían.
--
-- Canary pone las casas (casillas, puertas, listas de acceso, expulsar) y guarda el dueño (houses.owner = personaje).
-- Lo nuestro: qué casas se alquilan (Casas.LISTA; las otras 46 de Vigilia siguen cerradas), subastas, alquiler semanal,
-- impagos, el margen del Portador de Luz y la mudanza al correo. Lo nativo de Canary se apaga en deploy/server/config.lua:
-- houseRentPeriod = "never" (sin alquiler ni cartas en inglés) y toggleCyclopediaHouseAuction = true (así NO se
-- registran !buyhouse, !sellhouse ni !leavehouse; el Cyclopedia del cliente no tiene ventana de casas). Si alguien
-- consiguiera una casa por fuera, el arranque lo deshace (ver «Reconciliar»).
--
-- Tablas (las crea el primero que llegue: este script al arrancar o la web al pujar; misma definición en
-- server/sql/20261031_casas.sql):
--   otmmo_casas            catálogo (lo escribe el arranque desde Casas.LISTA) + estado: dueño, pagado hasta, impago…
--   otmmo_casas_subastas   una fila por casa en subasta: puja más alta, pujador, fin.
--   otmmo_casas_pujas      COLA y registro: la web (o «!casa pujar») inserta en estado 0; este script la procesa cada
--                          3 s. El banco SOLO lo toca el servidor del juego: con el jugador conectado Canary tiene el
--                          saldo en memoria y pisaría cualquier UPDATE de la web.
--   otmmo_casas_historial  lo que pasa (subasta, ganada, alquiler, aviso, desalojo, portador) para la web y el staff.
--
-- Reglas: personaje de nivel Casas.NIVEL o más; una casa por CUENTA y una sola puja ganadora a la vez por cuenta (puede
-- subir la suya); las casas «portador» solo con Portador de Luz (Portador.esCuenta). La primera puja abre la subasta
-- (Casas.DURACION, 3 días); la puja mínima es una semana de alquiler y cada puja nueva sube al menos Casas.subida().
-- Una puja en los últimos Casas.PRORROGA segundos alarga el final hasta ese margen (sin «francotiradores»). El oro de la
-- puja que va ganando sale del banco (reservado); si alguien la supera, vuelve entero al banco al momento. Al cerrar, la
-- casa pasa al ganador, su puja se queda (es el precio) y se cobra la primera semana de alquiler.
-- Alquiler: cada 7 días, del banco del dueño. Si no llega: aviso por carta y en el juego, reintento cada minuto; a los
-- Casas.MARGEN_IMPAGO segundos sin pagar, desalojo. Portador de Luz vencido en una casa «portador»: margen de
-- Casas.MARGEN_PORTADOR (7 días) y desalojo si no renueva. Desalojo (y «!casa dejar»): todo lo movible de la casa va
-- al correo del dueño (Correo.cartaSistema, de 6 en 6 objetos) y la casa vuelve a estar libre para subasta.
-- Avisos a Discord por la cola de crónicas de discord.lua (tipos casa_subasta, casa_ganada y casa_libre).

Casas = Casas or {}
local C = Casas

C.ACTIVAS = true -- 31-oct: encendidas al publicar el mapa con las casas
C.NIVEL = 15
C.DURACION = 3 * 24 * 3600
C.PRORROGA = 5 * 60
C.SEMANA = 7 * 24 * 3600
C.MARGEN_IMPAGO = 3 * 24 * 3600
C.MARGEN_PORTADOR = 7 * 24 * 3600
C.AVISO_CADA = 24 * 3600     -- una carta de aviso de impago al día como mucho
C.TICK_MS = 3000             -- cola de pujas
C.REPASO_CADA = 20           -- ticks entre repasos de subastas, alquileres y Portador (60 s)
C.MAX_POR_CARTA = 6          -- Correo.MAX_ADJ
C.PUERTA_ESPERA_MS = 2000

-- Las casas que se alquilan (15-20 al empezar; decisión del 31-oct). id = houseid de vigilia-house.xml. Alquiler semanal
-- en oro ≈ 4 por casilla (×0,8 en los pueblos, ×1,5 en la Ciudad Alta), redondeado a 5; tamaño = size del XML.
-- portador = solo con Portador de Luz (las grandes y la Ciudad Alta). Fotos: tema/otmmo/casas/<id>-*.webp de la web.
C.LISTA = {
	{ id = 127, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 60, alquiler = 360, portador = true },
	{ id = 128, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 84, alquiler = 505, portador = true },
	{ id = 129, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 60, alquiler = 360, portador = true },
	{ id = 130, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 40, alquiler = 240, portador = true },
	{ id = 131, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 40, alquiler = 240, portador = true },
	{ id = 132, ciudad = "Vigilia", barrio = "Ciudad Alta", tamano = 40, alquiler = 240, portador = true },
	{ id = 105, ciudad = "Vigilia", barrio = "Arrabal del Molino", tamano = 72, alquiler = 290, portador = true },
	{ id = 122, ciudad = "Vigilia", barrio = "Arrabal del Molino", tamano = 64, alquiler = 255 },
	{ id = 101, ciudad = "Vigilia", barrio = "Barrio de los Oficios", tamano = 84, alquiler = 335, portador = true },
	{ id = 100, ciudad = "Vigilia", barrio = "Barrio de los Oficios", tamano = 63, alquiler = 250 },
	{ id = 14, ciudad = "Vigilia", barrio = "Centro", tamano = 60, alquiler = 240 },
	{ id = 44, ciudad = "Vigilia", barrio = "Centro", tamano = 60, alquiler = 240 },
	{ id = 66, ciudad = "Vigilia", barrio = "La Ribera", tamano = 84, alquiler = 335, portador = true },
	{ id = 55, ciudad = "Vigilia", barrio = "La Ribera", tamano = 64, alquiler = 255 },
	{ id = 47, ciudad = "Vigilia", barrio = "Poniente", tamano = 64, alquiler = 255 },
	{ id = 84, ciudad = "Vigilia", barrio = "Poniente", tamano = 50, alquiler = 200 },
	{ id = 37, ciudad = "Vigilia", barrio = "La Orilla", tamano = 126, alquiler = 505, portador = true },
	{ id = 26, ciudad = "Vigilia", barrio = "La Ribera", tamano = 36, alquiler = 145 },
	{ id = 33, ciudad = "Vigilia", barrio = "La Orilla", tamano = 48, alquiler = 190 },
	{ id = 56, ciudad = "Vigilia", barrio = "Arrabal del Molino", tamano = 24, alquiler = 75 },
	{ id = 57, ciudad = "Vigilia", barrio = "Arrabal del Molino", tamano = 19, alquiler = 60 },
	{ id = 58, ciudad = "Fuerte Brasa", barrio = "Fuera de la empalizada", tamano = 12, alquiler = 40 },
	{ id = 59, ciudad = "Fuerte Brasa", barrio = "Patio del fuerte", tamano = 35, alquiler = 110 },
	{ id = 60, ciudad = "Juncobruma", barrio = "Pasarela del muelle", tamano = 35, alquiler = 110 },
	{ id = 61, ciudad = "Juncobruma", barrio = "Plaza del tablón", tamano = 34, alquiler = 110 },
	{ id = 62, ciudad = "Salmuera", barrio = "Calle Mayor", tamano = 35, alquiler = 110 },
	{ id = 63, ciudad = "Salmuera", barrio = "Calle Mayor", tamano = 35, alquiler = 110 },
	{ id = 64, ciudad = "Hollín Alto", barrio = "Calle de las Forjas", tamano = 56, alquiler = 180 },
}
C.porId = {}
for i, c in ipairs(C.LISTA) do
	c.orden = i
	C.porId[c.id] = c
end

--- Subida mínima sobre la puja más alta: 5 % (al menos 10 de oro).
function C.subida(puja)
	return math.max(10, math.ceil(puja * 0.05))
end

local function log(fmt, ...)
	logger.info("[Casas] " .. fmt, ...)
end

local function sql(q)
	local ok, res = pcall(db.query, q)
	if not ok or not res then
		logger.error("[Casas] consulta fallida: {} ({})", tostring(res), q:sub(1, 160))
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

-- Lee una fila como tabla (cols = { nombre = "n"|"s" }).
local function leer(q, cols)
	local t
	local ok, r = pcall(db.storeQuery, q)
	if ok and r then
		t = {}
		for k, tipo in pairs(cols) do
			t[k] = tipo == "s" and Result.getString(r, k) or Result.getNumber(r, k)
		end
		Result.free(r)
	end
	return t
end

local function todas(q, cols)
	local l = {}
	filas(q, function(r)
		local t = {}
		for k, tipo in pairs(cols) do
			t[k] = tipo == "s" and Result.getString(r, k) or Result.getNumber(r, k)
		end
		l[#l + 1] = t
	end)
	return l
end

local function oro(n)
	local s = tostring(math.floor(n))
	local r = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (r:gsub("^%.", "")) .. " de oro"
end

local function fechaTexto(t)
	return os.date("!%d/%m %H:%M UTC", t)
end

local function nombreCasa(id)
	local h = House(id)
	return h and h:getName() or ("casa " .. id)
end

-- sendCancelMessage no pasa por texto_cp1252.lua (solo sendTextMessage): se convierte aquí
local function cancelar(player, texto)
	player:sendCancelMessage(Texto and Texto.cp1252 and Texto.cp1252(texto) or texto)
end

local function avisar(guid, texto)
	local p = Player(guid)
	if p then
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
	end
end

local function carta(guid, asunto, cuerpo, lineas)
	if not Correo or not Correo.cartaSistema then
		return false
	end
	local f = leer(("SELECT `name` FROM `players` WHERE `id` = %d"):format(guid), { name = "s" })
	if not f then
		return false
	end
	return Correo.cartaSistema(guid, f.name, asunto, cuerpo, lineas or {}, 0)
end

local function historial(casa, tipo, guid, cantidad, detalle)
	sql(("INSERT INTO `otmmo_casas_historial` (`casa_id`, `tipo`, `player_id`, `cantidad`, `fecha`, `detalle`) VALUES (%d, %s, %d, %d, %d, %s)")
		:format(casa, db.escapeString(tipo), guid or 0, cantidad or 0, os.time(), db.escapeString(detalle or "")))
end

local function cronica(tipo, casa, nombre, quien)
	if Discord and Discord.cronica then
		pcall(Discord.cronica, tipo, tostring(casa), nombre, quien and { quien } or {})
	end
end

-- ── Banco (solo aquí se toca) ────────────────────────────────────────────────────────────────────────────────────
-- Conectado: en memoria + guardado. Desconectado: UPDATE condicionado al saldo leído (como increaseBankBalance de Canary).
function C.saldo(guid)
	local p = Player(guid)
	if p then
		return p:getBankBalance()
	end
	local f = leer(("SELECT `balance` FROM `players` WHERE `id` = %d"):format(guid), { balance = "n" })
	return f and f.balance or 0
end

function C.cobrar(guid, cantidad)
	if cantidad <= 0 then
		return true
	end
	local p = Player(guid)
	if p then
		local b = p:getBankBalance()
		if b < cantidad then
			return false
		end
		p:setBankBalance(b - cantidad)
		p:save()
		return true
	end
	local b = C.saldo(guid)
	if b < cantidad then
		return false
	end
	if not sql(("UPDATE `players` SET `balance` = `balance` - %d WHERE `id` = %d AND `balance` = %d"):format(cantidad, guid, b)) then
		return false
	end
	return C.saldo(guid) == b - cantidad
end

function C.devolver(guid, cantidad)
	if cantidad <= 0 or guid <= 0 then
		return
	end
	local p = Player(guid)
	if p then
		p:setBankBalance(p:getBankBalance() + cantidad)
		p:save()
	else
		sql(("UPDATE `players` SET `balance` = `balance` + %d WHERE `id` = %d"):format(cantidad, guid))
	end
end

-- ── Tablas y catálogo ─────────────────────────────────────────────────────────────────────────────────────────────
function C.crearTablas()
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_casas` (
		`id` INT NOT NULL PRIMARY KEY, `nombre` VARCHAR(100) NOT NULL, `ciudad` VARCHAR(40) NOT NULL, `barrio` VARCHAR(60) NOT NULL DEFAULT '',
		`tamano` INT NOT NULL DEFAULT 0, `alquiler` INT NOT NULL DEFAULT 0, `solo_portador` TINYINT(1) NOT NULL DEFAULT 0,
		`abierta` TINYINT(1) NOT NULL DEFAULT 1, `orden` INT NOT NULL DEFAULT 0, `entrada` VARCHAR(20) NOT NULL DEFAULT '',
		`dueno` INT NOT NULL DEFAULT 0, `dueno_desde` INT NOT NULL DEFAULT 0, `pagado_hasta` INT NOT NULL DEFAULT 0,
		`impago_desde` INT NOT NULL DEFAULT 0, `ultimo_aviso` INT NOT NULL DEFAULT 0, `portador_margen` INT NOT NULL DEFAULT 0,
		`actualizado` INT NOT NULL DEFAULT 0, KEY `dueno` (`dueno`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_casas_subastas` (
		`casa_id` INT NOT NULL PRIMARY KEY, `inicio` INT NOT NULL, `fin` INT NOT NULL, `puja` INT NOT NULL,
		`pujador` INT NOT NULL, `pujador_cuenta` INT NOT NULL, `pujador_nombre` VARCHAR(255) NOT NULL, `pujas` INT NOT NULL DEFAULT 1,
		KEY `pujador_cuenta` (`pujador_cuenta`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_casas_pujas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `casa_id` INT NOT NULL, `player_id` INT NOT NULL, `account_id` INT NOT NULL,
		`cantidad` INT NOT NULL, `creado` INT NOT NULL, `estado` TINYINT NOT NULL DEFAULT 0, `motivo` VARCHAR(160) NOT NULL DEFAULT '',
		`procesado` INT NOT NULL DEFAULT 0, `origen` VARCHAR(8) NOT NULL DEFAULT 'web',
		KEY `cola` (`estado`, `id`), KEY `casa` (`casa_id`, `id`), KEY `cuenta` (`account_id`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	sql([[CREATE TABLE IF NOT EXISTS `otmmo_casas_historial` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `casa_id` INT NOT NULL, `tipo` VARCHAR(16) NOT NULL, `player_id` INT NOT NULL DEFAULT 0,
		`cantidad` INT NOT NULL DEFAULT 0, `fecha` INT NOT NULL, `detalle` VARCHAR(255) NOT NULL DEFAULT '',
		KEY `casa` (`casa_id`, `id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end
-- Estados de otmmo_casas_pujas
C.PENDIENTE, C.GANANDO, C.RECHAZADA, C.SUPERADA, C.GANADORA = 0, 1, 2, 3, 4

local function catalogo()
	local ids = {}
	for _, c in ipairs(C.LISTA) do
		local h = House(c.id)
		if not h then
			logger.warn("[Casas] la casa {} no está en el mapa: se salta (¿falta publicar el mapa con las casas de los pueblos?)", c.id)
		else
			ids[#ids + 1] = c.id
			local e = h:getExitPosition()
			sql(("INSERT INTO `otmmo_casas` (`id`, `nombre`, `ciudad`, `barrio`, `tamano`, `alquiler`, `solo_portador`, `abierta`, `orden`, `entrada`, `actualizado`)"
				.. " VALUES (%d, %s, %s, %s, %d, %d, %d, 1, %d, %s, %d) ON DUPLICATE KEY UPDATE `nombre` = VALUES(`nombre`), `ciudad` = VALUES(`ciudad`),"
				.. " `barrio` = VALUES(`barrio`), `tamano` = VALUES(`tamano`), `alquiler` = VALUES(`alquiler`), `solo_portador` = VALUES(`solo_portador`),"
				.. " `abierta` = 1, `orden` = VALUES(`orden`), `entrada` = VALUES(`entrada`), `actualizado` = VALUES(`actualizado`)")
				:format(c.id, db.escapeString(h:getName()), db.escapeString(c.ciudad), db.escapeString(c.barrio), c.tamano, c.alquiler,
					c.portador and 1 or 0, c.orden, db.escapeString(("%d,%d,%d"):format(e.x, e.y, e.z)), os.time()))
		end
	end
	-- lo que salió de la lista se cierra (si tiene dueño sigue siendo suyo; solo deja de salir a subasta)
	sql(("UPDATE `otmmo_casas` SET `abierta` = 0 WHERE `id` NOT IN (%s)"):format(#ids > 0 and table.concat(ids, ",") or "0"))
	return #ids
end

-- Texto de las puertas en español (Canary lo escribe en inglés al cargar y al cambiar de dueño).
function C.rotular(id)
	local h = House(id)
	local c = C.porId[id]
	if not h or not c then
		return
	end
	local dueno = h:getOwnerGuid()
	local texto
	if dueno > 0 then
		local f = leer(("SELECT `name` FROM `players` WHERE `id` = %d"):format(dueno), { name = "s" })
		texto = ("Es la casa «%s». Vive aquí %s."):format(h:getName(), f and f.name or "alguien")
	else
		texto = ("Es la casa «%s», libre. Se alquila por subasta en la web de Valdren (%s a la semana)%s."):format(
			h:getName(), oro(c.alquiler), c.portador and "; solo para Portadores de Luz" or "")
	end
	for _, puerta in ipairs(h:getDoors() or {}) do
		puerta:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, texto)
	end
end

-- ── Reconciliar: el dueño lo decide otmmo_casas.dueno ─────────────────────────────────────────────────────────────
local function reconciliar()
	for _, c in ipairs(C.LISTA) do
		local h = House(c.id)
		if h then
			local f = leer(("SELECT `dueno` FROM `otmmo_casas` WHERE `id` = %d"):format(c.id), { dueno = "n" })
			local nuestro, canary = f and f.dueno or 0, h:getOwnerGuid()
			if nuestro ~= canary then
				logger.warn("[Casas] casa {}: Canary dice dueño {} y otmmo_casas {}: se deja la de otmmo_casas", c.id, canary, nuestro)
				h:setHouseOwner(nuestro)
				historial(c.id, "reconciliar", canary, 0, ("Canary %d -> %d"):format(canary, nuestro))
			end
			C.rotular(c.id)
		end
	end
end

-- ── Pujas ─────────────────────────────────────────────────────────────────────────────────────────────────────────
local function subasta(id)
	return leer(("SELECT `casa_id`, `inicio`, `fin`, `puja`, `pujador`, `pujador_cuenta`, `pujador_nombre`, `pujas` FROM `otmmo_casas_subastas` WHERE `casa_id` = %d"):format(id),
		{ casa_id = "n", inicio = "n", fin = "n", puja = "n", pujador = "n", pujador_cuenta = "n", pujador_nombre = "s", pujas = "n" })
end

--- Puja mínima ahora mismo para la casa (sin subasta: una semana de alquiler).
function C.minimo(id)
	local c = C.porId[id]
	local s = subasta(id)
	if s then
		return s.puja + C.subida(s.puja), s
	end
	return c and c.alquiler or 0, nil
end

local function cuentaTieneCasa(cuenta)
	local f = leer(("SELECT COUNT(*) AS `n` FROM `houses` `h` JOIN `players` `p` ON `p`.`id` = `h`.`owner` WHERE `p`.`account_id` = %d"):format(cuenta), { n = "n" })
	local g = leer(("SELECT COUNT(*) AS `n` FROM `otmmo_casas` `c` JOIN `players` `p` ON `p`.`id` = `c`.`dueno` WHERE `p`.`account_id` = %d"):format(cuenta), { n = "n" })
	return (f and f.n or 0) + (g and g.n or 0) > 0
end

--- Comprueba una puja. Devuelve nil si vale, o el motivo (para el jugador) si no.
function C.validar(id, guid, cantidad)
	local c = C.porId[id]
	local h = House(id)
	if not c or not h then
		return "Esa casa no se alquila."
	end
	local fc = leer(("SELECT `abierta`, `dueno` FROM `otmmo_casas` WHERE `id` = %d"):format(id), { abierta = "n", dueno = "n" })
	if not fc or fc.abierta ~= 1 then
		return "Esa casa no se alquila."
	end
	if fc.dueno > 0 or h:getOwnerGuid() > 0 then
		return "Esa casa ya tiene dueño."
	end
	local p = leer(("SELECT `id`, `name`, `account_id`, `level`, `group_id`, `deletion` FROM `players` WHERE `id` = %d"):format(guid),
		{ id = "n", name = "s", account_id = "n", level = "n", group_id = "n", deletion = "n" })
	if not p or p.deletion ~= 0 then
		return "Ese personaje no existe."
	end
	if p.level < C.NIVEL then
		return ("Hace falta un personaje de nivel %d o más."):format(C.NIVEL)
	end
	if c.portador and not (Portador and Portador.esCuenta(p.account_id, true)) then
		return "Esta casa es solo para Portadores de Luz."
	end
	if cuentaTieneCasa(p.account_id) then
		return "Tu cuenta ya tiene una casa (una por cuenta)."
	end
	local otra = leer(("SELECT `casa_id` FROM `otmmo_casas_subastas` WHERE `pujador_cuenta` = %d AND `casa_id` <> %d LIMIT 1"):format(p.account_id, id), { casa_id = "n" })
	if otra then
		return ("Ya vas ganando la subasta de «%s»: solo una puja ganadora por cuenta."):format(nombreCasa(otra.casa_id))
	end
	local minimo, s = C.minimo(id)
	if s and s.pujador_cuenta == p.account_id and s.pujador ~= guid then
		return ("Ya vas ganando esta subasta con %s: sube la puja con ese mismo personaje."):format(s.pujador_nombre)
	end
	if cantidad < minimo or cantidad > 2000000000 then
		return ("La puja mínima ahora es %s."):format(oro(minimo))
	end
	local falta = (s and s.pujador == guid) and (cantidad - s.puja) or cantidad
	if C.saldo(guid) < falta then
		return ("No tienes %s en el banco con %s."):format(oro(falta), p.name)
	end
	return nil, p, s, falta
end

local function procesarPuja(b)
	local motivo, p, s, falta = C.validar(b.casa_id, b.player_id, b.cantidad)
	if not motivo and p.account_id ~= b.account_id then
		motivo = "Ese personaje no es de tu cuenta."
	end
	if not motivo and not C.cobrar(b.player_id, falta) then
		motivo = "No había oro suficiente en el banco."
	end
	local ahora = os.time()
	if motivo then
		sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `motivo` = %s, `procesado` = %d WHERE `id` = %d"):format(C.RECHAZADA, db.escapeString(motivo), ahora, b.id))
		avisar(b.player_id, ("Puja rechazada en «%s»: %s"):format(nombreCasa(b.casa_id), motivo))
		return
	end
	local nombre = nombreCasa(b.casa_id)
	if s then
		local fin = math.max(s.fin, ahora + C.PRORROGA)
		sql(("UPDATE `otmmo_casas_subastas` SET `puja` = %d, `pujador` = %d, `pujador_cuenta` = %d, `pujador_nombre` = %s, `pujas` = `pujas` + 1, `fin` = %d WHERE `casa_id` = %d")
			:format(b.cantidad, b.player_id, p.account_id, db.escapeString(p.name), fin, b.casa_id))
		if s.pujador ~= b.player_id then
			C.devolver(s.pujador, s.puja)
			sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `procesado` = %d WHERE `casa_id` = %d AND `player_id` = %d AND `estado` = %d")
				:format(C.SUPERADA, ahora, b.casa_id, s.pujador, C.GANANDO))
			carta(s.pujador, "Puja superada", ("Alguien ha pujado %s por «%s». Tus %s han vuelto a tu banco. La subasta termina el %s; puedes volver a pujar en la web."):format(
				oro(b.cantidad), nombre, oro(s.puja), fechaTexto(fin)))
			avisar(s.pujador, ("Te han superado en la subasta de «%s». Tus %s han vuelto a tu banco."):format(nombre, oro(s.puja)))
		else
			sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `procesado` = %d WHERE `casa_id` = %d AND `player_id` = %d AND `estado` = %d")
				:format(C.SUPERADA, ahora, b.casa_id, b.player_id, C.GANANDO))
		end
	else
		sql(("INSERT INTO `otmmo_casas_subastas` (`casa_id`, `inicio`, `fin`, `puja`, `pujador`, `pujador_cuenta`, `pujador_nombre`, `pujas`) VALUES (%d, %d, %d, %d, %d, %d, %s, 1)")
			:format(b.casa_id, ahora, ahora + C.DURACION, b.cantidad, b.player_id, p.account_id, db.escapeString(p.name)))
		historial(b.casa_id, "subasta", b.player_id, b.cantidad, "primera puja")
		cronica("casa_subasta", b.casa_id, nombre, nil)
	end
	sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `motivo` = '', `procesado` = %d WHERE `id` = %d"):format(C.GANANDO, ahora, b.id))
	avisar(b.player_id, ("Vas ganando la subasta de «%s» con %s (reservados de tu banco)."):format(nombre, oro(b.cantidad)))
	log("puja {}: {} ofrece {} por la casa {}", b.id, p.name, b.cantidad, b.casa_id)
end

function C.colaPujas()
	local l = todas(("SELECT `id`, `casa_id`, `player_id`, `account_id`, `cantidad` FROM `otmmo_casas_pujas` WHERE `estado` = %d ORDER BY `id` LIMIT 20"):format(C.PENDIENTE),
		{ id = "n", casa_id = "n", player_id = "n", account_id = "n", cantidad = "n" })
	for _, b in ipairs(l) do
		local ok, err = pcall(procesarPuja, b)
		if not ok then
			logger.error("[Casas] puja {}: {}", b.id, tostring(err))
			sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `motivo` = 'Error del servidor; inténtalo de nuevo.', `procesado` = %d WHERE `id` = %d AND `estado` = %d")
				:format(C.RECHAZADA, os.time(), b.id, C.PENDIENTE))
		end
	end
end

-- ── Asignar, cobrar, desalojar ────────────────────────────────────────────────────────────────────────────────────
local function cobrarAlquiler(id, guid, primera)
	local c = C.porId[id]
	local h = House(id)
	local ahora = os.time()
	if C.cobrar(guid, c.alquiler) then
		local f = leer(("SELECT `pagado_hasta` FROM `otmmo_casas` WHERE `id` = %d"):format(id), { pagado_hasta = "n" })
		local hasta = math.max(f and f.pagado_hasta or 0, ahora) + C.SEMANA
		sql(("UPDATE `otmmo_casas` SET `pagado_hasta` = %d, `impago_desde` = 0, `ultimo_aviso` = 0 WHERE `id` = %d"):format(hasta, id))
		historial(id, "alquiler", guid, c.alquiler, primera and "primera semana" or "")
		avisar(guid, ("Alquiler de «%s» pagado: %s de tu banco. Próximo cobro: %s."):format(h:getName(), oro(c.alquiler), fechaTexto(hasta)))
		return true
	end
	return false
end

-- Lista de líneas del correo con todo lo movible de la casa (los contenedores, vacíos y su contenido aparte).
local function recoger(item, lineas, quitar)
	if item:isContainer() then
		local cont = Container(item:getUniqueId())
		if cont then
			for i = cont:getSize() - 1, 0, -1 do
				local dentro = cont:getItem(i)
				if dentro then
					recoger(dentro, lineas, nil)
				end
			end
		end
	end
	lineas[#lineas + 1] = Correo.serializar(item, item:getCount() > 0 and item:getCount() or 1)
	if quitar then
		quitar[#quitar + 1] = item
	end
end

--- Saca todo lo movible de la casa al correo del dueño. Devuelve cuántos objetos (líneas) mandó.
function C.mudanza(id, guid, motivo)
	local h = House(id)
	if not h or guid <= 0 then
		return 0
	end
	local lineas, quitar = {}, {}
	for _, tile in ipairs(h:getTiles() or {}) do
		for _, item in ipairs(tile:getItems() or {}) do
			if item:getType():isMovable() then
				recoger(item, lineas, quitar)
			end
		end
	end
	local nombre = h:getName()
	local total = math.ceil(#lineas / C.MAX_POR_CARTA)
	for i = 1, total do
		local trozo = {}
		for j = (i - 1) * C.MAX_POR_CARTA + 1, math.min(#lineas, i * C.MAX_POR_CARTA) do
			trozo[#trozo + 1] = lineas[j]
		end
		local ok = carta(guid, ("Tus cosas de la casa (%d/%d)"):format(i, total),
			("La Liga del Puerto te trae lo que había en «%s» (%s). Recógelo en cualquier buzón."):format(nombre, motivo), trozo)
		if not ok then
			-- sin carta no se toca nada: lo que queda lo pasa Canary al depósito del dueño al quitarle la casa
			logger.error("[Casas] casa {}: no se pudo enviar la carta {}/{} de la mudanza", id, i, total)
			return (i - 1) * C.MAX_POR_CARTA
		end
	end
	for _, item in ipairs(quitar) do
		item:remove()
	end
	return #lineas
end

function C.desalojar(id, motivo, explicacion)
	local h = House(id)
	local f = leer(("SELECT `dueno` FROM `otmmo_casas` WHERE `id` = %d"):format(id), { dueno = "n" })
	local guid = (f and f.dueno > 0) and f.dueno or (h and h:getOwnerGuid() or 0)
	if not h then
		return false
	end
	local n = C.mudanza(id, guid, explicacion)
	h:setHouseOwner(0)
	sql(("UPDATE `otmmo_casas` SET `dueno` = 0, `dueno_desde` = 0, `pagado_hasta` = 0, `impago_desde` = 0, `ultimo_aviso` = 0, `portador_margen` = 0 WHERE `id` = %d"):format(id))
	historial(id, "desalojo", guid, n, motivo)
	if guid > 0 then
		carta(guid, motivo == "dejada" and "Has dejado la casa" or "Has perdido la casa", ("Ya no vives en «%s»: %s. %s"):format(h:getName(), explicacion,
			n > 0 and ("Tus %d objetos te llegan por correo."):format(n) or "No había nada tuyo dentro."))
		avisar(guid, ("Ya no vives en «%s»: %s."):format(h:getName(), explicacion))
	end
	C.rotular(id)
	cronica("casa_libre", id, h:getName(), nil)
	log("casa {} libre ({}): {} objetos al correo de {}", id, motivo, n, guid)
	return true
end

local function cerrarSubastas()
	local ahora = os.time()
	local l = todas(("SELECT `casa_id`, `puja`, `pujador`, `pujador_cuenta`, `pujador_nombre` FROM `otmmo_casas_subastas` WHERE `fin` <= %d"):format(ahora),
		{ casa_id = "n", puja = "n", pujador = "n", pujador_cuenta = "n", pujador_nombre = "s" })
	for _, s in ipairs(l) do
		local h = House(s.casa_id)
		if h then
			-- el ganador ya pagó (reservado); si entretanto su cuenta consiguió otra casa, se le devuelve y queda libre
			if h:getOwnerGuid() > 0 or cuentaTieneCasa(s.pujador_cuenta) then
				C.devolver(s.pujador, s.puja)
				sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `motivo` = 'La subasta se anuló.', `procesado` = %d WHERE `casa_id` = %d AND `estado` = %d")
					:format(C.SUPERADA, ahora, s.casa_id, C.GANANDO))
				historial(s.casa_id, "anulada", s.pujador, s.puja, "la cuenta ya tenía casa")
			else
				h:setHouseOwner(s.pujador)
				-- puertas abiertas («*») al estrenarla: si no, los invitados no podrían ni salir (ventana.lua, «Puertas»)
				for _, p in ipairs(h:getDoors() or {}) do
					local id = h:getDoorIdByPosition(p:getPosition())
					if id and id > 0 then h:setAccessList(id, "*") end
				end
				sql(("UPDATE `otmmo_casas` SET `dueno` = %d, `dueno_desde` = %d, `pagado_hasta` = %d, `impago_desde` = 0, `ultimo_aviso` = 0, `portador_margen` = 0 WHERE `id` = %d")
					:format(s.pujador, ahora, ahora, s.casa_id))
				sql(("UPDATE `otmmo_casas_pujas` SET `estado` = %d, `procesado` = %d WHERE `casa_id` = %d AND `estado` = %d")
					:format(C.GANADORA, ahora, s.casa_id, C.GANANDO))
				historial(s.casa_id, "ganada", s.pujador, s.puja, s.pujador_nombre)
				local c = C.porId[s.casa_id]
				carta(s.pujador, "Casa ganada", ("Has ganado la subasta de «%s» por %s. Es tuya desde hoy. El alquiler es de %s a la semana y se cobra de tu banco. Gestiónala desde el botón de la casa (invitados, subinquilinos, puertas) o con «!casa»."):format(
					h:getName(), oro(s.puja), oro(c.alquiler)))
				avisar(s.pujador, ("¡Has ganado «%s»! La casa ya es tuya."):format(h:getName()))
				cobrarAlquiler(s.casa_id, s.pujador, true)
				C.rotular(s.casa_id)
				cronica("casa_ganada", s.casa_id, h:getName(), s.pujador_nombre)
				log("casa {} ganada por {} ({} de oro)", s.casa_id, s.pujador_nombre, s.puja)
			end
		end
		sql(("DELETE FROM `otmmo_casas_subastas` WHERE `casa_id` = %d"):format(s.casa_id))
	end
end

local function alquileres()
	local ahora = os.time()
	local l = todas(("SELECT `id`, `dueno`, `pagado_hasta`, `impago_desde`, `ultimo_aviso` FROM `otmmo_casas` WHERE `dueno` > 0 AND `pagado_hasta` <= %d"):format(ahora),
		{ id = "n", dueno = "n", pagado_hasta = "n", impago_desde = "n", ultimo_aviso = "n" })
	for _, c in ipairs(l) do
		local cfg = C.porId[c.id]
		if cfg and House(c.id) and not cobrarAlquiler(c.id, c.dueno, false) then
			local desde = c.impago_desde > 0 and c.impago_desde or ahora
			if ahora - desde >= C.MARGEN_IMPAGO then
				C.desalojar(c.id, "impago", "el alquiler lleva sin pagarse desde el " .. fechaTexto(desde))
			elseif ahora - c.ultimo_aviso >= C.AVISO_CADA then
				sql(("UPDATE `otmmo_casas` SET `impago_desde` = %d, `ultimo_aviso` = %d WHERE `id` = %d"):format(desde, ahora, c.id))
				local limite = desde + C.MARGEN_IMPAGO
				carta(c.dueno, "Alquiler sin pagar", ("No hay %s en tu banco para el alquiler de «%s». Deja el oro en el banco antes del %s o la casa volverá a subasta y tus cosas te llegarán por correo."):format(
					oro(cfg.alquiler), nombreCasa(c.id), fechaTexto(limite)))
				avisar(c.dueno, ("No hay oro en tu banco para el alquiler de «%s». Tienes hasta el %s."):format(nombreCasa(c.id), fechaTexto(limite)))
				historial(c.id, "aviso", c.dueno, cfg.alquiler, "impago")
			end
		end
	end
end

local function portadores()
	local ahora = os.time()
	local l = todas("SELECT `c`.`id`, `c`.`dueno`, `c`.`portador_margen`, `p`.`account_id` FROM `otmmo_casas` `c` JOIN `players` `p` ON `p`.`id` = `c`.`dueno` WHERE `c`.`dueno` > 0 AND `c`.`solo_portador` = 1",
		{ id = "n", dueno = "n", portador_margen = "n", account_id = "n" })
	for _, c in ipairs(l) do
		local es = Portador and Portador.esCuenta(c.account_id)
		if es and c.portador_margen > 0 then
			sql(("UPDATE `otmmo_casas` SET `portador_margen` = 0 WHERE `id` = %d"):format(c.id))
			historial(c.id, "portador", c.dueno, 0, "renovado")
		elseif not es and c.portador_margen == 0 then
			local hasta = ahora + C.MARGEN_PORTADOR
			sql(("UPDATE `otmmo_casas` SET `portador_margen` = %d WHERE `id` = %d"):format(hasta, c.id))
			historial(c.id, "portador", c.dueno, 0, "vencido")
			carta(c.dueno, "Tu casa y el Portador de Luz", ("«%s» es una casa para Portadores de Luz y el tuyo ha vencido. Si lo renuevas antes del %s, la casa sigue siendo tuya; si no, volverá a subasta y tus cosas te llegarán por correo."):format(
				nombreCasa(c.id), fechaTexto(hasta)))
			avisar(c.dueno, ("Tu Portador de Luz ha vencido: renuévalo antes del %s para conservar «%s»."):format(fechaTexto(hasta), nombreCasa(c.id)))
		elseif not es and ahora >= c.portador_margen then
			C.desalojar(c.id, "portador", "tu Portador de Luz venció y pasó el margen de 7 días")
		end
	end
end

function C.repaso()
	sql(("UPDATE `otmmo_casas` SET `actualizado` = %d WHERE `abierta` = 1"):format(os.time())) -- la web lo usa de latido
	pcall(cerrarSubastas)
	pcall(alquileres)
	pcall(portadores)
end

-- ── Arranque y reloj ──────────────────────────────────────────────────────────────────────────────────────────────
local arranque = GlobalEvent("CasasArranque")
function arranque.onStartup()
	if not C.ACTIVAS then
		log("apagadas (Casas.ACTIVAS = false)")
		return true
	end
	if not Correo or not Correo.serializar then
		logger.error("[Casas] falta Correo.serializar (correo/correo.lua): las mudanzas no podrían mandar objetos")
	end
	C.crearTablas()
	local n = catalogo()
	reconciliar()
	log("activas: {} casas en alquiler (nivel {}+, subastas de {} h)", n, C.NIVEL, math.floor(C.DURACION / 3600))
	return true
end
arranque:register()

local ticks = 0
local reloj = GlobalEvent("CasasReloj")
function reloj.onThink(interval)
	if not C.ACTIVAS then
		return true
	end
	C.colaPujas()
	ticks = ticks + 1
	if ticks >= C.REPASO_CADA then
		ticks = 0
		C.repaso()
	end
	return true
end
reloj:interval(C.TICK_MS)
reloj:register()

-- ── !casa ─────────────────────────────────────────────────────────────────────────────────────────────────────────
local AYUDA = "Casas: «!casa» (la tuya), «!casa invitados», «!casa subinquilinos», «!casa puerta» (mirando a una puerta), «!casa echar NOMBRE», «!casa dejar», «!casa pujar CANTIDAD» (en la puerta de una casa libre). Subastas y fotos en la web de Valdren."
local espera = {}

local function casaAqui(player)
	local tile = player:getTile()
	local h = tile and tile:getHouse()
	if h then
		return h
	end
	-- delante de la puerta (en la salida) o pegado a ella
	local pos = player:getPosition()
	for _, c in ipairs(C.LISTA) do
		local hc = House(c.id)
		if hc then
			local e = hc:getExitPosition()
			if e.z == pos.z and math.abs(e.x - pos.x) <= 1 and math.abs(e.y - pos.y) <= 1 then
				return hc
			end
		end
	end
	return nil
end

local cmd = TalkAction("!casa")
function cmd.onSay(player, words, param)
	if not C.ACTIVAS then
		return false
	end
	local guid, t = player:getGuid(), systemTime()
	if espera[guid] and t - espera[guid] < C.PUERTA_ESPERA_MS then
		return true
	end
	espera[guid] = t
	local accion, resto = (param or ""):match("^%s*(%S*)%s*(.-)%s*$")
	accion = (accion or ""):lower()
	local h = casaAqui(player)

	if accion == "" or accion == "info" then
		local f = leer(("SELECT `id`, `pagado_hasta`, `impago_desde`, `portador_margen` FROM `otmmo_casas` WHERE `dueno` = %d"):format(guid),
			{ id = "n", pagado_hasta = "n", impago_desde = "n", portador_margen = "n" })
		if f then
			local c = C.porId[f.id]
			local extra = ""
			if f.impago_desde > 0 then
				extra = (" Alquiler SIN PAGAR: deja %s en el banco antes del %s."):format(oro(c.alquiler), fechaTexto(f.impago_desde + C.MARGEN_IMPAGO))
			end
			if f.portador_margen > 0 then
				extra = extra .. (" Portador de Luz vencido: renuévalo antes del %s."):format(fechaTexto(f.portador_margen))
			end
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Tu casa: «%s» (%s). Alquiler: %s a la semana, pagado hasta el %s.%s"):format(
				nombreCasa(f.id), c.ciudad, oro(c.alquiler), fechaTexto(f.pagado_hasta), extra))
		elseif h and C.porId[h:getId()] then
			local c = C.porId[h:getId()]
			local minimo, s = C.minimo(h:getId())
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, h:getOwnerGuid() > 0 and ("«%s» ya tiene dueño."):format(h:getName())
				or s and ("«%s»: subasta abierta, va ganando %s con %s. Puja mínima: %s. Termina el %s."):format(h:getName(), s.pujador_nombre, oro(s.puja), oro(minimo), fechaTexto(s.fin))
				or ("«%s» está libre: %s a la semana. Puja mínima: %s («!casa pujar %d» o en la web).%s"):format(h:getName(), oro(c.alquiler), oro(minimo), minimo,
					c.portador and " Solo Portadores de Luz." or ""))
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, AYUDA)
		end
		return true
	end

	if accion == "pujar" then
		if not h or not C.porId[h:getId()] then
			cancelar(player, "Ponte en la puerta de una casa que se alquile.")
			return true
		end
		local cantidad = tonumber((resto or ""):match("^(%d+)$"))
		if not cantidad then
			cancelar(player, ("Escribe «!casa pujar CANTIDAD». Puja mínima: %s."):format(oro((C.minimo(h:getId())))))
			return true
		end
		local motivo = C.validar(h:getId(), guid, cantidad)
		if motivo then
			cancelar(player, motivo)
			return true
		end
		sql(("INSERT INTO `otmmo_casas_pujas` (`casa_id`, `player_id`, `account_id`, `cantidad`, `creado`, `origen`) VALUES (%d, %d, %d, %d, %d, 'juego')")
			:format(h:getId(), guid, player:getAccountId(), cantidad, os.time()))
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Puja enviada. Se confirma en unos segundos.")
		return true
	end

	if not h then
		cancelar(player, "Tienes que estar dentro de una casa.")
		return true
	end

	if accion == "invitados" or accion == "subinquilinos" then
		local lista = accion == "invitados" and GUEST_LIST or SUBOWNER_LIST
		if h:canEditAccessList(lista, player) then
			player:setEditHouse(h, lista)
			player:sendHouseWindow(h, lista)
		else
			cancelar(player, accion == "invitados" and "Solo el dueño o sus subinquilinos pueden cambiar los invitados." or "Solo el dueño puede cambiar los subinquilinos.")
		end
		return true
	end

	if accion == "puerta" then
		local frente = player:getPosition()
		frente:getNextPosition(player:getDirection())
		local puerta = h:getDoorIdByPosition(frente)
		if not puerta then
			cancelar(player, "Mira hacia una puerta de la casa.")
			return true
		end
		if h:canEditAccessList(puerta, player) then
			player:setEditHouse(h, puerta)
			player:sendHouseWindow(h, puerta)
		else
			cancelar(player, "No puedes cambiar quién pasa por esta puerta.")
		end
		return true
	end

	if accion == "echar" then
		local otro = Player(resto)
		if not otro or not h:kickPlayer(player, otro) then
			cancelar(player, "No puedes echar a ese jugador.")
		end
		return true
	end

	if accion == "dejar" then
		if h:getOwnerGuid() ~= guid or not C.porId[h:getId()] then
			cancelar(player, "No es tu casa.")
			return true
		end
		if (resto or ""):lower() ~= "confirmar" then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("Vas a dejar «%s»: volverá a subasta y tus cosas de dentro te llegarán por correo. El alquiler pagado no se devuelve. Escribe «!casa dejar confirmar» para hacerlo."):format(h:getName()))
			return true
		end
		C.desalojar(h:getId(), "dejada", "la has dejado tú")
		return true
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, AYUDA)
	return true
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
