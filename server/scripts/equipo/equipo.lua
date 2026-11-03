-- Equipo por clase y bonus de los objetos. Los datos viven en la base (otmmo_equipo, otmmo_calidades), se editan en el
-- panel (/ot-admin/equipo) y el servidor los relee solo cada pocos segundos: un ajuste llega al juego sin reiniciar y
-- afecta a todas las copias ya repartidas.
-- Decisiones del 21-oct: reparto por tipo de armadura como en WoW (tela: Hechicero y Druida; cuero: Cazador; placas:
-- Guardián; cada clase con sus armas; anillos y amuletos para todos) y bonus fijos por objeto + calidad del drop.
-- Semilla: equipo/semilla.lua, generada por scripts/generar-items.py, que además quita de items.xml la vocación, el
-- nivel y los bonus de Tibia para que esta tabla sea la única que manda.

Equipo = {}
EquipoFuentes = EquipoFuentes or {} -- { { "dónde se consigue", { ids } } }: lo llenan el kit, las tiendas, el crafteo y los dungeons

local CLASES = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }
local TIPOS = { tela = "Tela", cuero = "Cuero", placas = "Placas", arma = "Arma", escudo = "Escudo", libro = "Libro", accesorio = "Accesorio" }
-- Bonus que da una condición, una por bonus: cambiar un anillo no toca la vida que da la armadura.
local STATS = {
	{ col = "nivel_magico", texto = "nivel mágico", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_STAT_MAGICPOINTS },
	{ col = "distancia", texto = "distancia", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_SKILL_DISTANCE },
	{ col = "cuerpo", texto = "cuerpo a cuerpo", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_SKILL_MELEE },
	{ col = "escudo", texto = "escudo", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_SKILL_SHIELD },
	{ col = "vida", texto = "vida", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_STAT_MAXHITPOINTS },
	{ col = "mana", texto = "maná", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_STAT_MAXMANAPOINTS },
	{ col = "velocidad", texto = "velocidad", tipo = CONDITION_HASTE, param = CONDITION_PARAM_SPEED },
}
-- Bonus que suman al valor de la propia pieza (se escriben en el objeto al equiparlo o al mirarlo).
local PIEZA = {
	{ col = "armadura", texto = "armadura", attr = ITEM_ATTRIBUTE_ARMOR, base = "getArmor" },
	{ col = "defensa", texto = "defensa", attr = ITEM_ATTRIBUTE_DEFENSE, base = "getDefense" },
	{ col = "ataque", texto = "ataque", attr = ITEM_ATTRIBUTE_ATTACK, base = "getAttack" },
}
-- Atributos PvP (vault OT-MMO/pvp/plan-pvp.md §1.6, pvp/atributos.md): solo cuentan ENTRE JUGADORES. No son una condición:
-- se suman como los demás bonus y pvp/pvp.lua los lee con Equipo.pvp(player) en el combate. 1 punto = 1 %.
local PVP = {
	{ col = "templanza", texto = "templanza" }, -- menos daño recibido de jugadores
	{ col = "ferocidad", texto = "ferocidad" }, -- más daño contra jugadores
}
local SUBID = 4900 -- + índice en STATS
-- Bonus que solo dan las gemas (equipo/gemas.lua), con su tope total (plan §4.4). Crítico en centésimas de % (Canary).
local EXTRA = {
	{ col = "critico", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_SKILL_CRITICAL_HIT_CHANCE, tope = 3000 },
	{ col = "danio_critico", tipo = CONDITION_ATTRIBUTES, param = CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE, tope = 7500 },
	{ col = "regen_vida", tipo = CONDITION_REGENERATION, param = CONDITION_PARAM_HEALTHGAIN, ticks = CONDITION_PARAM_HEALTHTICKS },
	{ col = "regen_mana", tipo = CONDITION_REGENERATION, param = CONDITION_PARAM_MANAGAIN, ticks = CONDITION_PARAM_MANATICKS },
}
local SUBID_EXTRA = 4920 -- + índice en EXTRA
local TOPE = { templanza = 20, ferocidad = 15 } -- totales (equipo + gemas)
local TOPE_VELOCIDAD_GEMAS = 40
local RANURAS = {
	cabeza = { [CONST_SLOT_HEAD] = true }, collar = { [CONST_SLOT_NECKLACE] = true }, cuerpo = { [CONST_SLOT_ARMOR] = true },
	piernas = { [CONST_SLOT_LEGS] = true }, pies = { [CONST_SLOT_FEET] = true }, anillo = { [CONST_SLOT_RING] = true },
	mano = { [CONST_SLOT_LEFT] = true, [CONST_SLOT_RIGHT] = true }, municion = { [CONST_SLOT_AMMO] = true },
}
local SLOTS = { CONST_SLOT_HEAD, CONST_SLOT_NECKLACE, CONST_SLOT_ARMOR, CONST_SLOT_RIGHT, CONST_SLOT_LEFT, CONST_SLOT_LEGS,
	CONST_SLOT_FEET, CONST_SLOT_RING, CONST_SLOT_AMMO }
local REVISION = 5000 -- ms entre revisiones (cambios del panel y anillos que caducan)

local datos = {} -- [item_id] = fila
local calidades = {} -- [n] = { n, nombre, probabilidad, multiplicador (%), extra }
local version = nil
local firmas = {} -- [creature id] = firma del equipo ya aplicado
local aplicado = {} -- [creature id] = { [col] = total }
local pendiente = {} -- [creature id] = true si hay una revisión programada
local suscritos = {} -- [creature id] = true: abrió la ventana Personaje (opcode 143, al final del archivo)
local enviarStats -- se define con el opcode 143

local function limpio(s)
	return Cine and Cine.limpio(s) or s
end

local function mayuscula(s)
	return (s:gsub("^é", "É"):gsub("^%l", string.upper))
end

local function listaClases(f)
	local t = {}
	for _, id in ipairs({ 1, 2, 3, 4, 11, 12, 13 }) do
		if f.clases[id] then
			t[#t + 1] = CLASES[id]
		end
	end
	if #t <= 1 then
		return t[1] or ""
	end
	return table.concat(t, ", ", 1, #t - 1) .. " y " .. t[#t]
end

-- Datos --------------------------------------------------------------------------------------------------------

local function leerVersion()
	local q = db.storeQuery([[SELECT
		(SELECT CONCAT(COUNT(*), '.', IFNULL(UNIX_TIMESTAMP(MAX(`actualizado`)), 0)) FROM `otmmo_equipo`) AS `e`,
		(SELECT CONCAT(COUNT(*), '.', IFNULL(UNIX_TIMESTAMP(MAX(`actualizado`)), 0)) FROM `otmmo_calidades`) AS `c`]])
	if not q then
		return nil
	end
	local v = Result.getString(q, "e") .. "|" .. Result.getString(q, "c")
	Result.free(q)
	return v
end

local function cargar()
	local nuevos = {}
	local q = db.storeQuery("SELECT * FROM `otmmo_equipo`")
	if q then
		repeat
			local f = { tipo = Result.getString(q, "tipo"), ranura = Result.getString(q, "ranura"), nivel = Result.getNumber(q, "nivel"), clases = {},
				nombre = Result.getString(q, "nombre") }
			for c in Result.getString(q, "clases"):gmatch("%d+") do
				f.clases[tonumber(c)] = true
				f.conClases = true
			end
			for _, s in ipairs(STATS) do
				f[s.col] = Result.getNumber(q, s.col)
			end
			for _, s in ipairs(PIEZA) do
				f[s.col] = Result.getNumber(q, s.col)
			end
			for _, s in ipairs(PVP) do
				f[s.col] = Result.getNumber(q, s.col)
			end
			nuevos[Result.getNumber(q, "item_id")] = f
		until not Result.next(q)
		Result.free(q)
	end
	local cal = {}
	q = db.storeQuery("SELECT * FROM `otmmo_calidades` ORDER BY `id`")
	if q then
		repeat
			local n = Result.getNumber(q, "id")
			cal[n] = { n = n, nombre = Result.getString(q, "nombre"), probabilidad = Result.getNumber(q, "probabilidad"),
				multiplicador = Result.getNumber(q, "multiplicador"), extra = Result.getNumber(q, "extra") }
		until not Result.next(q)
		Result.free(q)
	end
	datos, calidades = nuevos, cal
end

local function crearTablas()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_equipo` (
		`item_id` INT UNSIGNED NOT NULL PRIMARY KEY,
		`nombre` VARCHAR(80) NOT NULL,
		`ranura` VARCHAR(12) NOT NULL,
		`tipo` VARCHAR(12) NOT NULL DEFAULT '',
		`clases` VARCHAR(16) NOT NULL DEFAULT '',
		`nivel` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
		`nivel_magico` SMALLINT NOT NULL DEFAULT 0, `distancia` SMALLINT NOT NULL DEFAULT 0, `cuerpo` SMALLINT NOT NULL DEFAULT 0,
		`escudo` SMALLINT NOT NULL DEFAULT 0, `vida` SMALLINT NOT NULL DEFAULT 0, `mana` SMALLINT NOT NULL DEFAULT 0,
		`velocidad` SMALLINT NOT NULL DEFAULT 0, `armadura` SMALLINT NOT NULL DEFAULT 0, `defensa` SMALLINT NOT NULL DEFAULT 0,
		`ataque` SMALLINT NOT NULL DEFAULT 0,
		`base_armadura` SMALLINT NOT NULL DEFAULT 0, `base_ataque` SMALLINT NOT NULL DEFAULT 0, `base_defensa` SMALLINT NOT NULL DEFAULT 0,
		`fuente` VARCHAR(255) NULL,
		`notas` VARCHAR(255) NOT NULL DEFAULT '',
		`actualizado` TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
		`actualizado_por` VARCHAR(80) NULL,
		KEY `tipo` (`tipo`), KEY `ranura` (`ranura`))]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_calidades` (
		`id` TINYINT UNSIGNED NOT NULL PRIMARY KEY,
		`nombre` VARCHAR(20) NOT NULL,
		`probabilidad` SMALLINT UNSIGNED NOT NULL,
		`multiplicador` SMALLINT UNSIGNED NOT NULL DEFAULT 100,
		`extra` SMALLINT NOT NULL DEFAULT 0,
		`actualizado` TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
		`actualizado_por` VARCHAR(80) NULL)]])
	-- columnas de los atributos PvP (26-oct): en tablas ya creadas se añaden; el panel aún no las edita
	db.query([[ALTER TABLE `otmmo_equipo` ADD COLUMN IF NOT EXISTS `templanza` SMALLINT NOT NULL DEFAULT 0,
		ADD COLUMN IF NOT EXISTS `ferocidad` SMALLINT NOT NULL DEFAULT 0]])
	-- Probabilidad (%) al caer de un dungeon; multiplicador (%) de los bonus del objeto; extra al valor principal de la
	-- pieza (armadura, ataque o defensa), como el +1/+2/+3 que ya daban la Fortaleza y el crafteo.
	db.query([[INSERT IGNORE INTO `otmmo_calidades` (`id`, `nombre`, `probabilidad`, `multiplicador`, `extra`) VALUES
		(1, 'poco común', 70, 100, 1), (2, 'rara', 25, 125, 2), (3, 'épica', 5, 150, 3)]])
	-- Legendaria (3-nov, plan de estadísticas §1): solo raid. Probabilidad 0: tirarCalidad no la saca nunca (solo 1-3); la
	-- dan las raids a propósito (Equipo.dar(player, id, 4)). Marco dorado en el cliente (tier 4, rarity_frames.png).
	db.query([[INSERT IGNORE INTO `otmmo_calidades` (`id`, `nombre`, `probabilidad`, `multiplicador`, `extra`) VALUES
		(4, 'legendaria', 0, 180, 4)]])
end

-- La semilla solo crea filas nuevas; en las que ya existen actualiza el nombre, la ranura y los valores base de Tibia
-- (informativos) sin tocar lo que decidió el panel. «actualizado = actualizado» evita marcarlas como editadas.
local function sembrar()
	local orden = { "item_id", "nombre", "ranura", "tipo", "clases", "nivel", "nivel_magico", "distancia", "cuerpo", "escudo",
		"vida", "mana", "velocidad", "armadura", "defensa", "ataque", "base_armadura", "base_ataque", "base_defensa" }
	local cols = "`" .. table.concat(orden, "`, `") .. "`"
	local lote = {}
	local function enviar()
		if #lote == 0 then
			return
		end
		db.query(("INSERT INTO `otmmo_equipo` (%s) VALUES %s ON DUPLICATE KEY UPDATE `nombre` = VALUES(`nombre`), `ranura` = VALUES(`ranura`), "
			.. "`base_armadura` = VALUES(`base_armadura`), `base_ataque` = VALUES(`base_ataque`), `base_defensa` = VALUES(`base_defensa`), "
			.. "`actualizado` = `actualizado`"):format(cols, table.concat(lote, ", ")))
		lote = {}
	end
	for _, f in ipairs(EquipoSemilla or {}) do
		local v = {}
		for i, x in ipairs(f) do
			v[i] = type(x) == "string" and db.escapeString(x) or tostring(x)
		end
		lote[#lote + 1] = "(" .. table.concat(v, ", ") .. ")"
		if #lote >= 200 then
			enviar()
		end
	end
	enviar()
end

-- Valores decididos después de sembrar la tabla (EquipoMigracion en semilla.lua, generada por scripts/generar-items.py):
-- se aplican UNA vez, solo a las filas que nadie ha editado en el panel (actualizado_por vacío o puesto por una migración
-- anterior: desde «botin-tramos», 30-oct, una migración puede corregir lo que puso otra). Después manda el panel.
local function migrar()
	local m = EquipoMigracion
	if not m or not m.filas then
		return
	end
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_equipo_migraciones` (
		`nombre` VARCHAR(64) NOT NULL PRIMARY KEY,
		`filas` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
		`fecha` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)]])
	local q = db.storeQuery(("SELECT 1 FROM `otmmo_equipo_migraciones` WHERE `nombre` = %s"):format(db.escapeString(m.nombre)))
	if q then
		Result.free(q)
		return
	end
	local cols = { "tipo", "clases", "nivel", "nivel_magico", "distancia", "cuerpo", "escudo", "vida", "mana", "velocidad",
		"armadura", "defensa", "ataque" }
	for _, f in ipairs(m.filas) do
		local set = {}
		for i, c in ipairs(cols) do
			local v = f[i + 1]
			set[#set + 1] = ("`%s` = %s"):format(c, type(v) == "string" and db.escapeString(v) or tostring(v))
		end
		db.query(("UPDATE `otmmo_equipo` SET %s, `actualizado_por` = %s WHERE `item_id` = %d AND (`actualizado_por` IS NULL OR `actualizado_por` LIKE 'migración %%')")
			:format(table.concat(set, ", "), db.escapeString("migración " .. m.nombre), f[1]))
	end
	db.query(("INSERT INTO `otmmo_equipo_migraciones` (`nombre`, `filas`) VALUES (%s, %d)"):format(db.escapeString(m.nombre), #m.filas))
	logger.info("[Equipo] migración {}: {} piezas", m.nombre, #m.filas)
end

-- El Bardo (27-oct) viste cuero, como el Cazador: una vez, se le añade a TODAS las piezas de cuero que ya admiten al
-- Cazador (también a las editadas en el panel: es una regla de clase, no un valor; «actualizado = actualizado» no las
-- marca como tocadas). Las piezas nuevas ya traen «3,12» en la semilla (scripts/generar-items.py).
local function migrarBardo()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_equipo_migraciones` (
		`nombre` VARCHAR(64) NOT NULL PRIMARY KEY,
		`filas` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
		`fecha` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)]])
	local q = db.storeQuery("SELECT 1 FROM `otmmo_equipo_migraciones` WHERE `nombre` = 'bardo-cuero'")
	if q then
		Result.free(q)
		return
	end
	db.query([[UPDATE `otmmo_equipo` SET `clases` = CONCAT(`clases`, ',12'), `actualizado` = `actualizado`
		WHERE `tipo` = 'cuero' AND FIND_IN_SET('3', `clases`) AND NOT FIND_IN_SET('12', `clases`)]])
	db.query("INSERT INTO `otmmo_equipo_migraciones` (`nombre`, `filas`) VALUES ('bardo-cuero', 0)")
	logger.info("[Equipo] migración bardo-cuero: el Bardo viste el cuero del Cazador")
end

-- El Gunslinger (27-oct) también viste el cuero del Cazador: la misma migración, una vez, con su id (13).
local function migrarGunslinger()
	local q = db.storeQuery("SELECT 1 FROM `otmmo_equipo_migraciones` WHERE `nombre` = 'gunslinger-cuero'")
	if q then
		Result.free(q)
		return
	end
	db.query([[UPDATE `otmmo_equipo` SET `clases` = CONCAT(`clases`, ',13'), `actualizado` = `actualizado`
		WHERE `tipo` = 'cuero' AND FIND_IN_SET('3', `clases`) AND NOT FIND_IN_SET('13', `clases`)]])
	db.query("INSERT INTO `otmmo_equipo_migraciones` (`nombre`, `filas`) VALUES ('gunslinger-cuero', 0)")
	logger.info("[Equipo] migración gunslinger-cuero: el Gunslinger viste el cuero del Cazador")
end

local function escribirFuentes()
	local porId = {}
	for _, f in ipairs(EquipoFuentes) do
		for _, id in ipairs((not f.si or f.si()) and f[2] or {}) do -- f.si: solo si está activa (p. ej. una raid apagada)
			porId[id] = porId[id] or {}
			if not table.contains(porId[id], f[1]) then
				table.insert(porId[id], f[1])
			end
		end
	end
	db.query("UPDATE `otmmo_equipo` SET `fuente` = NULL, `actualizado` = `actualizado` WHERE `fuente` IS NOT NULL")
	for id, lista in pairs(porId) do
		db.query(("UPDATE `otmmo_equipo` SET `fuente` = %s, `actualizado` = `actualizado` WHERE `item_id` = %d")
			:format(db.escapeString(table.concat(lista, " · "):sub(1, 255)), id))
	end
end

-- Reglas -------------------------------------------------------------------------------------------------------

-- ¿Puede este jugador usar este objeto? Los objetos que no están en la tabla los puede usar cualquiera.
function Equipo.permite(player, itemId)
	local f = datos[itemId]
	if not f or player:getGroup():getAccess() then
		return true
	end
	if f.conClases and not f.clases[player:getVocation():getBaseId()] then
		local lista = listaClases(f)
		return false, ("Solo %s %s usar esto."):format(lista, lista:find(" y ") and "pueden" or "puede")
	end
	if player:getLevel() < f.nivel then
		return false, ("Necesitas nivel %d para usar esto."):format(f.nivel)
	end
	return true
end

-- Todo el catálogo ([item_id] = fila, con nombre en español): lo usa el Admin Panel (admin.lua, «Artículos»).
function Equipo.catalogo()
	return datos
end

-- Ficha de un objeto para otros sistemas (botin_dados.lua): tipo en español, nivel, clases que pueden usarlo y si la
-- vocación base dada es una de ellas. Los objetos que no están en la tabla los puede usar cualquiera.
function Equipo.info(itemId, vocBase)
	local f = datos[itemId]
	if not f then
		return { tipo = "", nivel = 0, clases = "Todas las clases", deClase = true }
	end
	local deClase = not f.conClases or f.clases[vocBase or 0] == true
	return { tipo = TIPOS[f.tipo] or "", nivel = f.nivel, clases = f.conClases and listaClases(f) or "Todas las clases", deClase = deClase }
end

local function calidadDe(item)
	local n = tonumber(item:getCustomAttribute("calidad"))
	return n and calidades[n] or nil
end

local function principal(tipo)
	if tipo:getWeaponType() == WEAPON_SHIELD then
		return "defensa"
	elseif tipo:getAttack() > 0 or tipo:getWeaponType() == WEAPON_DISTANCE then -- en el arco, el ataque se suma al de la flecha
		return "ataque"
	elseif tipo:getArmor() > 0 then
		return "armadura"
	end
end

local function bonusDe(f, c)
	local m = c and c.multiplicador or 100
	local t = {}
	for _, s in ipairs(STATS) do
		local v = f[s.col]
		-- en enteros (multiplicador en %, redondeo al más cercano): 10 × 115 % = 11,5 → 12. La calidad no agranda un castigo.
		t[s.col] = v > 0 and math.floor((v * m + 50) / 100) or v
	end
	for _, s in ipairs(PVP) do
		local v = f[s.col] or 0
		t[s.col] = v > 0 and math.floor((v * m + 50) / 100) or v
	end
	return t
end

-- Escribe en la pieza su armadura/defensa/ataque con los bonus del panel y el extra de la calidad.
function Equipo.ajustarPieza(item)
	local f = item and item:isItem() and datos[item:getId()]
	if not f then
		return
	end
	local c = calidadDe(item)
	-- el tier viaja al cliente y dibuja el marco de color de la calidad (config.lua: sin efectos de la Forja)
	if c and item:getTier() ~= c.n then
		item:setTier(c.n)
	end
	local marcada = item:getCustomAttribute("eq") ~= nil
	local tipo = ItemType(item:getId())
	local p = principal(tipo)
	local toca = false
	for _, s in ipairs(PIEZA) do
		local suma = f[s.col] + ((c and s.col == p) and c.extra or 0)
		if suma ~= 0 then
			item:setAttribute(s.attr, math.max(0, tipo[s.base](tipo) + suma))
			toca = true
		elseif marcada and item:hasAttribute(s.attr) then
			item:removeAttribute(s.attr)
		end
	end
	if toca and not marcada then
		item:setCustomAttribute("eq", 1)
	end
end

local function cuenta(player)
	local t, firma, gemaVel = {}, { version or "" }, 0
	for _, slot in ipairs(SLOTS) do
		local item = player:getSlotItem(slot)
		local f = item and datos[item:getId()]
		if f and RANURAS[f.ranura] and RANURAS[f.ranura][slot] and Equipo.permite(player, item:getId()) then
			local c = calidadDe(item)
			for col, v in pairs(bonusDe(f, c)) do
				t[col] = (t[col] or 0) + v
			end
			if Gemas then
				for col, v in pairs(Gemas.bonus(item, player)) do
					if col == "velocidad" then gemaVel = gemaVel + v else t[col] = (t[col] or 0) + v end
				end
			end
			firma[#firma + 1] = slot .. ":" .. item:getId() .. ":" .. (c and c.n or 0) .. ":" .. tostring(item:getCustomAttribute("gemas") or "")
		end
	end
	t.velocidad = (t.velocidad or 0) + math.min(gemaVel, TOPE_VELOCIDAD_GEMAS)
	for col, tope in pairs(TOPE) do
		if t[col] then t[col] = math.min(t[col], tope) end
	end
	for _, e in ipairs(EXTRA) do
		if e.tope and t[e.col] then t[e.col] = math.min(t[e.col], e.tope) end
	end
	return t, table.concat(firma, ",")
end

local function aplicar(player)
	local t, firma = cuenta(player)
	local pid = player:getId()
	if firmas[pid] == firma then
		return
	end
	firmas[pid] = firma
	local antes = aplicado[pid] or {}
	for i, s in ipairs(STATS) do
		local v = t[s.col] or 0
		if v ~= (antes[s.col] or 0) then
			player:removeCondition(s.tipo, CONDITIONID_DEFAULT, SUBID + i)
			if v ~= 0 then
				local cond = Condition(s.tipo, CONDITIONID_DEFAULT)
				cond:setParameter(CONDITION_PARAM_SUBID, SUBID + i)
				cond:setParameter(CONDITION_PARAM_TICKS, -1)
				cond:setParameter(s.param, v)
				player:addCondition(cond)
			end
		end
	end
	for i, e in ipairs(EXTRA) do
		local v = t[e.col] or 0
		if v ~= (antes[e.col] or 0) then
			player:removeCondition(e.tipo, CONDITIONID_DEFAULT, SUBID_EXTRA + i)
			if v > 0 then
				local cond = Condition(e.tipo, CONDITIONID_DEFAULT)
				cond:setParameter(CONDITION_PARAM_SUBID, SUBID_EXTRA + i)
				cond:setParameter(CONDITION_PARAM_TICKS, -1)
				cond:setParameter(e.param, v)
				if e.ticks then cond:setParameter(e.ticks, 3000) end
				player:addCondition(cond)
			end
		end
	end
	aplicado[pid] = t
	if suscritos[pid] then
		addEvent(function() -- tras aplicar las condiciones, para que los totales ya las incluyan
			local p = Player(pid)
			if p then enviarStats(p) end
		end, 0)
	end
end

--- Templanza y ferocidad que lleva puestas (las piezas que puede usar, con su calidad). pvp/pvp.lua lo usa en el combate.
function Equipo.pvp(player)
	local t = aplicado[player:getId()]
	if not t then
		return 0, 0
	end
	return t.templanza or 0, t.ferocidad or 0
end

-- Lo que no puede llevar se le pasa a la mochila (p. ej. tras cambiar la tabla en el panel o si se equipó por un atajo).
local function quitarNoPermitidos(player)
	local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
	for _, slot in ipairs(SLOTS) do
		local item = player:getSlotItem(slot)
		if item and datos[item:getId()] then
			local ok, motivo = Equipo.permite(player, item:getId())
			if not ok then
				if mochila and item:moveTo(mochila) then
					player:sendTextMessage(MESSAGE_EVENT_ADVANCE, limpio(("Te quitas %s: %s"):format(ItemType(item:getId()):getName(), motivo)))
				end
			end
		end
	end
end

local function revisar(pid)
	pendiente[pid] = nil
	local player = Player(pid)
	if not player then
		return
	end
	quitarNoPermitidos(player)
	for _, slot in ipairs(SLOTS) do
		Equipo.ajustarPieza(player:getSlotItem(slot))
	end
	aplicar(player)
end

local function programar(player)
	local pid = player:getId()
	if not pendiente[pid] then
		pendiente[pid] = true
		addEvent(revisar, 50, pid)
	end
end

--- Fila de la tabla de una pieza (o nil). La usa equipo/gemas.lua para los huecos.
function Equipo.fila(itemId)
	return datos[itemId]
end

--- Vuelve a aplicar los bonus del equipo puesto (p. ej. tras poner o quitar una gema).
function Equipo.refrescar(player)
	firmas[player:getId()] = nil
	programar(player)
end

-- Calidad de los drops ---------------------------------------------------------------------------------------

function Equipo.tirarCalidad()
	local total = 0
	for _, c in pairs(calidades) do
		total = total + c.probabilidad
	end
	local r, acum = math.random() * math.max(total, 1), 0
	for n = 1, 3 do
		local c = calidades[n]
		if c then
			acum = acum + c.probabilidad
			if r < acum then
				return c
			end
		end
	end
	return calidades[1] or { n = 1, nombre = "poco común", multiplicador = 100, extra = 1 }
end

-- Marca un objeto con su calidad (n = 1 poco común, 2 rara, 3 épica), le pone nombre y descripción en español.
function Equipo.marcarCalidad(item, n, nombre, descripcion)
	if not item or not item.setCustomAttribute then
		return
	end
	local c = calidades[n]
	item:setCustomAttribute("calidad", n)
	if nombre then
		item:setAttribute(ITEM_ATTRIBUTE_NAME, limpio(("%s (%s)"):format(nombre, c and c.nombre or "calidad " .. n)))
	end
	if descripcion then
		item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, limpio(descripcion))
	end
	Equipo.ajustarPieza(item)
end

-- Da una pieza con su calidad. La pieza se crea y se marca ANTES de entrar en la mochila: el tier viaja al cliente
-- cuando el objeto aparece y cambiarlo después no le llega (el marco saldría sin color). Sin sitio, al buzón.
-- Devuelve el objeto y si fue al buzón.
function Equipo.dar(player, id, n, nombre, descripcion)
	local item = Game.createItem(id, 1)
	if not item then
		return nil
	end
	if (n or 0) > 0 then
		Equipo.marcarCalidad(item, n, nombre, descripcion)
	end
	if player:addItemEx(item, false) == RETURNVALUE_NOERROR then
		return item, false
	end
	local buzon = player:getInbox()   -- el buzón solo acepta con FLAG_NOLIMIT (inbox.cpp)
	if buzon and buzon:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR then
		return item, true
	end
	return nil
end

function Equipo.nombreCalidad(n)
	return calidades[n] and calidades[n].nombre or ""
end

-- Texto con el nombre en el color de su calidad: «{q3|arco élfico (épica)}» (el cliente lo pinta; ver
-- client/otclient/modules/gamelib/items.lua). Ya pasado a cp1252: no volver a pasarlo por limpio (quita el «|»).
function Equipo.nombreColor(nombre, n)
	local t = limpio(nombre)
	return (n or 0) > 0 and ("{q%d|%s}"):format(n, t) or t
end

-- Texto que se añade al mirar el objeto.
function Equipo.describir(item, player)
	if item and item:isItem() and Gemas and Gemas.de(item:getId()) then
		return "\n" .. Gemas.descripcion(item:getId(), player)
	end
	local f = item and item:isItem() and datos[item:getId()]
	if not f then
		return ""
	end
	local partes = {}
	if TIPOS[f.tipo] then
		partes[#partes + 1] = TIPOS[f.tipo]
	end
	partes[#partes + 1] = f.conClases and listaClases(f) or "Todas las clases"
	if f.nivel > 0 then
		partes[#partes + 1] = "nivel " .. f.nivel
	end
	local lineas = { limpio(table.concat(partes, " · ") .. ".") }   -- cada línea ya en cp1252
	local c = calidadDe(item)
	local b, lista = bonusDe(f, c), {}
	for _, s in ipairs(STATS) do
		local v = b[s.col]
		if v ~= 0 then
			lista[#lista + 1] = ("%s%d %s"):format(v > 0 and "+" or "", v, s.texto)
		end
	end
	local bonus = limpio(table.concat(lista, ", "))
	if c then
		lineas[#lineas + 1] = Equipo.nombreColor(mayuscula(c.nombre), c.n) .. (#lista > 0 and (": " .. bonus .. ".") or ".")
	elseif #lista > 0 then
		lineas[#lineas + 1] = "Bonus: " .. bonus .. "."
	end
	local pvp = {}
	for _, s in ipairs(PVP) do
		local v = b[s.col] or 0
		if v ~= 0 then
			pvp[#pvp + 1] = ("%s%d %s"):format(v > 0 and "+" or "", v, s.texto)
		end
	end
	if #pvp > 0 then -- en su propia línea: el jugador ve de un vistazo que es equipo PvP
		lineas[#lineas + 1] = limpio("Contra jugadores: " .. table.concat(pvp, ", ") .. " (1 = 1 %).")
	end
	local huecos = Gemas and Gemas.texto(item, player)
	if huecos then
		lineas[#lineas + 1] = huecos
	end
	local ok, motivo = Equipo.permite(player, item:getId())
	if not ok then
		lineas[#lineas + 1] = limpio(motivo)
	end
	return "\n" .. table.concat(lineas, "\n")
end

-- Eventos ------------------------------------------------------------------------------------------------------

local alMover = EventCallback("EquipoAlMover")
function alMover.playerOnMoveItem(player, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	-- ranuras del personaje: x = 0xFFFF, y = ranura (1-10); la 3 es la mochila (meter cosas dentro no es equipar)
	if toPosition.x ~= CONTAINER_POSITION or toPosition.y < CONST_SLOT_HEAD or toPosition.y > CONST_SLOT_AMMO or toPosition.y == CONST_SLOT_BACKPACK then
		return true
	end
	local ok, motivo = Equipo.permite(player, item:getId())
	if not ok then
		player:sendCancelMessage(limpio(motivo))
		return false
	end
	return true
end
alMover:register()

local alCambiar = EventCallback("EquipoInventario")
function alCambiar.playerOnInventoryUpdate(player, item, slot, equip)
	programar(player)
end
alCambiar:register()

local entrar = CreatureEvent("EquipoLogin")
function entrar.onLogin(player)
	firmas[player:getId()], aplicado[player:getId()] = nil, nil
	player:registerEvent("EquipoOpcode")
	programar(player)
	return true
end
entrar:register()

local salir = CreatureEvent("EquipoLogout")
function salir.onLogout(player)
	local pid = player:getId()
	firmas[pid], aplicado[pid], pendiente[pid], suscritos[pid] = nil, nil, nil, nil
	return true
end
salir:register()

local arranque = GlobalEvent("EquipoArranque")
function arranque.onStartup()
	crearTablas()
	sembrar()
	migrar()
	migrarBardo()
	migrarGunslinger()
	escribirFuentes()
	cargar()
	version = leerVersion()
	local n = 0
	for _ in pairs(datos) do
		n = n + 1
	end
	logger.info("[Equipo] {} piezas en otmmo_equipo", n)
	return true
end
arranque:register()

-- Cambios del panel: se relee la tabla y se reaplica a todos. Sin cambios, solo se comprueba la firma de cada uno
-- (cubre anillos que caducan y piezas que se transforman sin evento de equipar).
local revision = GlobalEvent("EquipoRevision")
function revision.onThink(interval)
	local v = leerVersion()
	if v and v ~= version then
		cargar()
		version = v
		firmas = {}
		logger.info("[Equipo] tabla actualizada desde el panel")
	end
	for _, player in ipairs(Game.getPlayers()) do
		if v ~= nil and firmas[player:getId()] == nil then
			revisar(player:getId())
		else
			aplicar(player)
		end
	end
	return true
end
revision:interval(REVISION)
revision:register()

-- Ventana Personaje (cliente game_hud) -------------------------------------------------------------------------
-- Opcode extendido 143 (el 141 es de tiendas/tiendas.lua). Cliente → «P» (pedir). Servidor → «C|<json>» catálogo para comparar al pasar el ratón (en trozos:
-- un mensaje no pasa de 64 KB), una vez por sesión; «D|<json>» stats con lo que pone el equipo y la puntuación, al pedirlo
-- y cada vez que cambia lo equipado.
local OPCODE = 143
local TROZO = 300 -- piezas por mensaje del catálogo

local function json(v)
	local t = type(v)
	if t == "table" then
		local partes = {}
		if v[1] ~= nil then
			for _, x in ipairs(v) do
				partes[#partes + 1] = json(x)
			end
			return "[" .. table.concat(partes, ",") .. "]"
		end
		for k, x in pairs(v) do
			partes[#partes + 1] = '"' .. tostring(k) .. '":' .. json(x)
		end
		return "{" .. table.concat(partes, ",") .. "}"
	elseif t == "number" then
		return tostring(math.floor(v))
	end
	return '"' .. tostring(v):gsub('[%c"\\]', "") .. '"'
end

-- Armadura, defensa o ataque de una pieza tal como la lleva (con lo que le escribió ajustarPieza).
local function valorPieza(item, s)
	if item:hasAttribute(s.attr) then
		return item:getAttribute(s.attr)
	end
	local tipo = ItemType(item:getId())
	return tipo[s.base](tipo)
end

-- Puntuación de equipo (como el nivel de objeto de WoW): media de nivel de pieza × calidad de lo que lleva puesto y puede
-- usar. Sin piezas de la tabla, 0. ponytail: fórmula provisional; si se queda corta, pesar por ranura.
function Equipo.puntuacion(player)
	local suma, n = 0, 0
	for _, slot in ipairs(SLOTS) do
		local item = player:getSlotItem(slot)
		local f = item and datos[item:getId()]
		if f and RANURAS[f.ranura] and RANURAS[f.ranura][slot] and Equipo.permite(player, item:getId()) then
			local c = calidadDe(item)
			-- índice de objeto (EquipoIndice, semilla.lua): heroicas y Crisol 110, raid 120; el resto, su nivel
			local indice = EquipoIndice and EquipoIndice[item:getId()] or f.nivel
			suma, n = suma + indice * (c and c.multiplicador or 100) / 100, n + 1
		end
	end
	return n > 0 and math.floor(suma / n + 0.5) or 0
end

function enviarStats(player)
	local e = cuenta(player)
	local cuerpo = 0
	for _, sk in ipairs({ SKILL_SWORD, SKILL_AXE, SKILL_CLUB, SKILL_FIST }) do
		cuerpo = math.max(cuerpo, player:getEffectiveSkillLevel(sk))
	end
	-- t = total, e = lo que pone el equipo (el cliente saca la base restando)
	local s = {
		nivel_magico = { t = player:getMagicLevel(), e = e.nivel_magico or 0 },
		distancia = { t = player:getEffectiveSkillLevel(SKILL_DISTANCE), e = e.distancia or 0 },
		cuerpo = { t = cuerpo, e = e.cuerpo or 0 },
		escudo = { t = player:getEffectiveSkillLevel(SKILL_SHIELD), e = e.escudo or 0 },
		vida = { t = player:getMaxHealth(), e = e.vida or 0 },
		mana = { t = player:getMaxMana(), e = e.mana or 0 },
		velocidad = { t = player:getSpeed(), e = e.velocidad or 0 },
		templanza = { t = e.templanza or 0, e = e.templanza or 0 },
		ferocidad = { t = e.ferocidad or 0, e = e.ferocidad or 0 },
	}
	for _, p in ipairs(PIEZA) do
		local v = 0
		for _, slot in ipairs(SLOTS) do
			local item = player:getSlotItem(slot)
			if item then
				v = v + valorPieza(item, p)
			end
		end
		s[p.col] = { t = v, e = v }
	end
	player:sendExtendedOpcode(OPCODE, "D|" .. json({ s = s, p = Equipo.puntuacion(player) }))
end

-- Catálogo: [id] = { r = ranura, n = nivel, k = clases ("1,3"), b = bonus base (sin calidad), v = armadura/defensa/ataque
-- de la pieza sin calidad } y q = { [calidad] = { m = multiplicador %, x = extra } }. Solo piezas con algo que comparar.
local function enviarCatalogo(player)
	local q = {}
	for n, c in pairs(calidades) do
		q[tostring(n)] = { m = c.multiplicador, x = c.extra }
	end
	player:sendExtendedOpcode(OPCODE, "C|" .. json({ q = q }))
	local trozo, n = {}, 0
	local function soltar()
		if n > 0 then
			player:sendExtendedOpcode(OPCODE, "C|" .. json({ i = trozo }))
			trozo, n = {}, 0
		end
	end
	for id, f in pairs(datos) do
		local b, v, algo = {}, {}, false
		for _, s in ipairs(STATS) do
			if f[s.col] ~= 0 then b[s.col], algo = f[s.col], true end
		end
		for _, s in ipairs(PVP) do
			if (f[s.col] or 0) ~= 0 then b[s.col], algo = f[s.col], true end
		end
		local tipo = ItemType(id)
		for _, s in ipairs(PIEZA) do
			local x = tipo[s.base](tipo) + f[s.col]
			if x ~= 0 then v[s.col], algo = x, true end
		end
		v.p = principal(tipo) -- a cuál de los tres suma el extra de la calidad
		if algo then
			local k = {}
			for c in pairs(f.clases) do k[#k + 1] = c end
			trozo[tostring(id)] = { r = f.ranura, n = f.nivel, k = table.concat(k, ","), b = b, v = v }
			n = n + 1
			if n >= TROZO then soltar() end
		end
	end
	soltar()
end

local opcode = CreatureEvent("EquipoOpcode")
-- Casillas de la bolsa (2-nov): ocupadas / total de la mochila de la espalda y TODAS las bolsas de dentro, abiertas o
-- no (el cliente solo conoce las abiertas). «B» → «B|{"u":ocupadas,"t":total}».
local function casillas(contenedor, cuenta)
	cuenta.t = cuenta.t + contenedor:getCapacity()
	cuenta.u = cuenta.u + contenedor:getSize()
	for i = 0, contenedor:getSize() - 1 do
		local item = contenedor:getItem(i)
		if item and item:isContainer() then
			casillas(item, cuenta)
		end
	end
	return cuenta
end

-- Incrustaciones (3-nov, ventana del cliente): posiciones de objeto como las manda el cliente (x 65535: y < 64 = ranura,
-- y >= 64 = contenedor y - 64, z = casilla). «G|x,y,z;…» → «G|{"x,y,z":{n huecos, p prismático 0/1, g [{i,t,e,r}], nm nombre}}»;
-- «E|gema x,y,z;pieza x,y,z;hueco» incrusta la gema en ese hueco y responde la pieza con «G|».
local function itemEn(player, x, y, z)
	if x ~= 65535 then return nil end
	if y < 64 then return player:getSlotItem(y) end
	local c = player:getContainerById(y - 64)
	return c and c:getItem(z)
end

local function enviarGemas(player, claves)
	local r, n = {}, 0
	for _, k in ipairs(claves) do
		local x, y, z = k:match("^(%d+),(%d+),(%d+)$")
		local item = x and itemEn(player, tonumber(x), tonumber(y), tonumber(z))
		if item and Gemas and Gemas.huecos then
			local h, prisma = Gemas.huecos(item)
			local g = {}
			for i, id in ipairs(h > 0 and Gemas.puestas(item) or {}) do
				local t, rz = Gemas.de(id)
				g[i] = t and { i = id, t = t.nombre, e = Gemas.efecto(id), r = rz } or { i = 0 }
			end
			r[k] = { n = h, p = prisma and 1 or 0, g = h > 0 and g or nil, nm = item:getName() }
			n = n + 1
		end
	end
	if n > 0 then player:sendExtendedOpcode(OPCODE, "G|" .. json(r)) end
end

function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local tipo, resto = buffer:match("^(%a)|(.*)$")
	if tipo == "G" then
		local claves = {}
		for k in resto:gmatch("[^;]+") do
			if #claves < 120 then claves[#claves + 1] = k end
		end
		return enviarGemas(player, claves)
	elseif tipo == "E" then
		local gx, gy, gz, px, py, pz, h = resto:match("^(%d+),(%d+),(%d+);(%d+),(%d+),(%d+);(%d+)$")
		local gema = gx and itemEn(player, tonumber(gx), tonumber(gy), tonumber(gz))
		local pieza = gema and itemEn(player, tonumber(px), tonumber(py), tonumber(pz))
		if gema and pieza and Gemas.de(gema:getId()) then
			Gemas.engarzar(player, gema, pieza, tonumber(h))
		end
		return enviarGemas(player, { ("%s,%s,%s"):format(px or 0, py or 0, pz or 0) })
	end
	if buffer == "B" then
		local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
		local c = (mochila and mochila:isContainer()) and casillas(mochila, { u = 0, t = 0 }) or { u = 0, t = 0 }
		player:sendExtendedOpcode(OPCODE, string.format('B|{"u":%d,"t":%d}', c.u, c.t))
		return
	end
	if buffer ~= "P" then
		return
	end
	if not suscritos[player:getId()] then
		suscritos[player:getId()] = true
		enviarCatalogo(player)
	end
	enviarStats(player)
end
opcode:register()

-- Para probar (quitar antes de abrir): !equipo recargar | !equipo <id> (la fila tal como la ve el servidor)
-- | !equipo dar <id> [calidad 1-3]. Solo Prueba Uno/Dos y los personajes de las cuentas kit-*.
local cmd = TalkAction("!equipo")
function cmd.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	local nombre = player:getName()
	if not player:getGroup():getAccess() and nombre ~= "Prueba Uno" and nombre ~= "Prueba Dos" and not nombre:find("^Kit") then
		return true
	end
	local id, n = param:match("^dar (%d+) ?(%d?)$")
	if id then
		local item, buzon = Equipo.dar(player, tonumber(id), tonumber(n) or 0, ItemType(tonumber(id)):getName(), "Objeto de prueba.")
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, item and (buzon and limpio("Hecho (en el buzón).") or "Hecho.") or "No se pudo.")
		return false
	end
	if param == "recargar" then
		cargar()
		version = leerVersion()
		firmas = {}
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Equipo recargado.")
		return false
	end
	local f = datos[tonumber(param) or 0]
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, f and limpio(("%s · %s · clases %s · nivel %d"):format(param, f.tipo, listaClases(f), f.nivel)) or "Sin fila.")
	return false
end
cmd:separator(" ")
cmd:groupType("normal")
cmd:register()
