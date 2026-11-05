-- Clima dinámico por región (diseño y decisiones: vault OT-MMO/mundo/clima.md). El servidor decide el clima de cada
-- región (zonas de prioridad 1 de zonas.lua y la Calzada Vieja); cambia solo cada 20-40 min y lo dibuja el cliente
-- (client/otclient/modules/game_clima). Efectos de juego modestos y nunca letales:
--   · ventisca: más lento y frío lento, salvo al abrigo (fogata encendida a ≤ 3 casillas, techo o zona protegida);
--   · niebla: los monstruos cercanos te notan más tarde (monster:setAggroRange);
--   · tormenta: rayo cerca de un jugador al raso, con aviso de 1,5 s (anillos amarillos), nunca en zona protegida;
--   · lluvia, tormenta, temporal, nieve y ventisca: +1 en los nodos de hierba y fibra (recoleccion/recoleccion.lua).
--
-- Opcode 151: cliente -> servidor «P» (pide el clima de donde está); servidor -> cliente «C|tipo|región|segundos» al
-- cambiar de región o de clima («C|despejado||0» fuera de toda región) y «R|x|y|z» cuando cae un rayo.
-- Admin Panel del juego: opcode 140 «K|…» (admin.lua lo reenvía a Clima.admin solo si es admin). Panel web: escribe la
-- orden en otmmo_clima (orden, orden_min, orden_por) y el juego la recoge en ≤ 10 s. La portada (Atlas) lee la tabla.
-- Todo en pcall: un fallo aquí no puede romper nada más.

Clima = Clima or {}
local C = Clima

local OPCODE = 151
local OPCODE_ADMIN = 140
local CICLO_MS = 1000
local DUR_MIN, DUR_MAX = 20 * 60, 40 * 60
local FORZAR_MIN, FORZAR_MAX = 5, 240

-- Tipos: nombre para la gente y efectos de juego.
C.TIPOS = {
	despejado = { nombre = "Despejado" },
	lluvia = { nombre = "Lluvia", mojado = true },
	tormenta = { nombre = "Tormenta", mojado = true, rayos = true },
	temporal = { nombre = "Temporal", mojado = true },
	niebla = { nombre = "Niebla", aviso = { 4, 3 } },
	niebla_espesa = { nombre = "Niebla espesa", aviso = { 3, 2 } },
	nieve = { nombre = "Nieve", mojado = true },
	ventisca = { nombre = "Ventisca", mojado = true, frio = true },
	ceniza = { nombre = "Lluvia de ceniza" },
}
C.ORDEN = { "despejado", "lluvia", "tormenta", "temporal", "niebla", "niebla_espesa", "nieve", "ventisca", "ceniza" }

-- Regiones, en orden de prioridad (la Calzada Vieja, de prioridad 2 en zonas.lua, va antes que las Marismas que la
-- contienen). tabla = { tipo, peso }.
C.REGIONES = {
	{ id = "calzada-vieja", nombre = "Calzada Vieja", zonas = { "Calzada Vieja" },
		tabla = { { "despejado", 50 }, { "lluvia", 22 }, { "niebla", 16 }, { "tormenta", 12 } } },
	{ id = "vigilia", nombre = "Vigilia", zonas = { "Vigilia", "Campos de Vigilia" },
		tabla = { { "despejado", 55 }, { "lluvia", 20 }, { "niebla", 15 }, { "tormenta", 10 } } },
	{ id = "bosque-del-tuerto", nombre = "Bosque del Tuerto", zonas = { "Bosque del Tuerto" },
		tabla = { { "despejado", 50 }, { "lluvia", 22 }, { "niebla", 16 }, { "tormenta", 12 } } },
	{ id = "tierras-altas", nombre = "Tierras Altas", zonas = { "Tierras Altas" },
		tabla = { { "despejado", 50 }, { "nieve", 32 }, { "ventisca", 18 } } },
	{ id = "marismas-de-cenagal", nombre = "Marismas de Cenagal", zonas = { "Marismas de Cenagal" },
		tabla = { { "despejado", 40 }, { "niebla_espesa", 33 }, { "lluvia", 27 } } },
	{ id = "costa-de-las-campanas", nombre = "Costa de las Campanas", zonas = { "Costa de las Campanas" },
		tabla = { { "despejado", 50 }, { "temporal", 25 }, { "niebla", 25 } } },
	{ id = "cicatriz-de-vidrio", nombre = "Cicatriz de Vidrio", zonas = { "Cicatriz de Vidrio" },
		tabla = { { "despejado", 65 }, { "ceniza", 35 } } },
	{ id = "isla-de-la-raiz-antigua", nombre = "Isla de la Raíz Antigua", zonas = { "Isla de la Raíz Antigua" },
		tabla = { { "despejado", 45 }, { "lluvia", 30 }, { "niebla", 15 }, { "tormenta", 10 } } },
	{ id = "bovedas-de-micelio", nombre = "Bóvedas de Micelio", zonas = { "Bóvedas de Micelio" },
		tabla = { { "despejado", 55 }, { "niebla", 30 }, { "lluvia", 15 } } },
	-- sin rayos: la región ya tiene su regla «el cielo dispara» (Tormentas y Pararrayos, monstruos/mesetas.lua)
	{ id = "mesetas-del-viento-roto", nombre = "Mesetas del Viento Roto", zonas = { "Mesetas del Viento Roto" }, sinRayos = true,
		tabla = { { "despejado", 60 }, { "lluvia", 20 }, { "tormenta", 20 } } },
	{ id = "ruinas-de-ardamar", nombre = "Ruinas de Ardamar", zonas = { "Ruinas de Ardamar" },
		tabla = { { "despejado", 55 }, { "lluvia", 25 }, { "niebla", 20 } } },
	{ id = "umbral-de-brasa", nombre = "Umbral de Brasa", zonas = { "Umbral de Brasa" },
		tabla = { { "despejado", 55 }, { "ceniza", 45 } } },
}

-- Macizo del Rompehielo: encender la señal del mirador de la cumbre TERMINA la ventisca de las Tierras Altas.
-- Brasero «empty coal basin» (2114, actionId 46550) de la cima; su acción vive en tierras_altas/senal.lua (otra sesión),
-- que llama a Clima.terminar("Tierras Altas").
C.SENAL_ROMPEHIELO = { x = 1426, y = 1115, z = 4 }

-- Efectos
local LENTO_PCT, LENTO_MAX = 0.20, 60
local FRIO_PCT, FRIO_SUELO = 0.02, 0.30 -- 2 % de la vida máxima cada 6 s; no baja de 30 %
local RAYO_PCT = 0.12
local RAYO_CADA_MIN, RAYO_CADA_MAX = 25, 45
local RAYO_AVISO_MS = 1500
local FOGATAS = { [1996] = true, [1997] = true, [1998] = true, [1999] = true, [2000] = true, [2002] = true, [2003] = true }
local FOGATA_R = 3

C.estado = C.estado or {}     -- [id] = { tipo, desde, hasta, forzadoPor, proximoRayo }
C.jugadores = C.jugadores or {} -- [cid] = { region = id|false, tipo = tipo, avisado = bool }
C.lentos = C.lentos or {}     -- [cid] = velocidad quitada
C.nieblas = C.nieblas or {}   -- [monsterId] = { x, y } radio de aviso original

local porId = {}
for i, r in ipairs(C.REGIONES) do
	r.orden = i
	porId[r.id] = r
end
C.porId = porId

local rects -- { { x1, y1, x2, y2, z1, z2, region } } en orden de prioridad
local tick = 0

local function log(fmt, ...)
	logger.info("[Clima] " .. fmt, ...)
end

local function sql(q)
	local ok, err = pcall(db.query, q)
	if not ok then
		logger.error("[Clima] {}", tostring(err))
	end
	return ok
end

local function jsonTexto(s)
	return '"' .. tostring(s or ""):gsub('[%c"\\]', function(c)
		return c == '"' and '\\"' or c == "\\" and "\\\\" or " "
	end) .. '"'
end

-- Región ---------------------------------------------------------------------------------------------------------------
local function armarRects()
	rects = {}
	for _, r in ipairs(C.REGIONES) do
		for _, z in ipairs(r.zonas) do
			for _, q in ipairs(Zonas and Zonas.rectangulos and Zonas.rectangulos(z) or {}) do
				rects[#rects + 1] = { q[1], q[2], q[3], q[4], q[5], q[6], r }
			end
		end
	end
	log("{} regiones, {} rectángulos", #C.REGIONES, #rects)
end

function C.regionEn(pos)
	if not rects then armarRects() end
	for _, q in ipairs(rects) do
		if pos.x >= q[1] and pos.x <= q[3] and pos.y >= q[2] and pos.y <= q[4] and pos.z >= q[5] and pos.z <= q[6] then
			return q[7]
		end
	end
	return nil
end

function C.tipoEn(pos)
	local r = C.regionEn(pos)
	local e = r and C.estado[r.id]
	return e and e.tipo or "despejado", r
end

-- Casillas: zona protegida, techo, fogata ----------------------------------------------------------------------------------
local function enPZ(pos)
	local t = Tile(pos)
	return t ~= nil and t:hasFlag(TILESTATE_PROTECTIONZONE)
end

-- Bajo techo o dentro de una cueva: algo en cualquier piso de arriba, justo encima o en la casilla que el cliente dibuja
-- encima (el piso de arriba se pinta una casilla al noroeste por piso). Es la misma regla con la que el cliente esconde
-- los pisos de arriba y quita la lluvia (game_clima).
local function techo(pos)
	for d = 1, pos.z do
		for _, q in ipairs({ Position(pos.x, pos.y, pos.z - d), Position(pos.x + d, pos.y + d, pos.z - d) }) do
			local t = Tile(q)
			if t and (t:getGround() or t:getThingCount() > 0) then return true end
		end
	end
	return false
end

local function fogataCerca(pos)
	for dy = -FOGATA_R, FOGATA_R do
		for dx = -FOGATA_R, FOGATA_R do
			local t = Tile(Position(pos.x + dx, pos.y + dy, pos.z))
			if t then
				for _, it in ipairs(t:getItems() or {}) do
					if FOGATAS[it:getId()] then return true end
				end
			end
		end
	end
	return false
end

function C.alAbrigo(pos)
	return enPZ(pos) or techo(pos) or fogataCerca(pos)
end

-- Envío -----------------------------------------------------------------------------------------------------------------
local function restante(e)
	return e and math.max(0, e.hasta - os.time()) or 0
end

local function enviar(p, r)
	local e = r and C.estado[r.id]
	local tipo = e and e.tipo or "despejado"
	p:sendExtendedOpcode(OPCODE, ("C|%s|%s|%d"):format(tipo, r and r.nombre or "", restante(e)))
end

local function jugadoresDe(id)
	local out = {}
	for _, p in ipairs(Game.getPlayers()) do
		local j = C.jugadores[p:getId()]
		if j and j.region == id then out[#out + 1] = p end
	end
	return out
end

-- Lentitud de la ventisca ----------------------------------------------------------------------------------------------
local function quitarLento(p)
	local d = C.lentos[p:getId()]
	if d then
		C.lentos[p:getId()] = nil
		p:changeSpeed(d)
	end
end

local function ponerLento(p)
	if C.lentos[p:getId()] then return end
	local d = math.min(LENTO_MAX, math.floor(p:getBaseSpeed() * LENTO_PCT))
	if d > 0 then
		C.lentos[p:getId()] = d
		p:changeSpeed(-d)
	end
end

-- BD --------------------------------------------------------------------------------------------------------------------
local DDL = [[CREATE TABLE IF NOT EXISTS `otmmo_clima` (
	`region` VARCHAR(48) NOT NULL PRIMARY KEY, `nombre` VARCHAR(80) NOT NULL DEFAULT '', `tipo` VARCHAR(16) NOT NULL DEFAULT 'despejado',
	`desde` INT NOT NULL DEFAULT 0, `hasta` INT NOT NULL DEFAULT 0, `forzado_por` VARCHAR(100) NOT NULL DEFAULT '',
	`orden` VARCHAR(16) NOT NULL DEFAULT '', `orden_min` INT NOT NULL DEFAULT 0, `orden_por` VARCHAR(100) NOT NULL DEFAULT '',
	`orden_fecha` INT NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local function guardar(r)
	local e = C.estado[r.id]
	if not e then return end
	sql(("INSERT INTO `otmmo_clima` (`region`, `nombre`, `tipo`, `desde`, `hasta`, `forzado_por`) VALUES (%s, %s, %s, %d, %d, %s) ON DUPLICATE KEY UPDATE `nombre` = VALUES(`nombre`), `tipo` = VALUES(`tipo`), `desde` = VALUES(`desde`), `hasta` = VALUES(`hasta`), `forzado_por` = VALUES(`forzado_por`)")
		:format(db.escapeString(r.id), db.escapeString(r.nombre), db.escapeString(e.tipo), e.desde, e.hasta, db.escapeString(e.forzadoPor or "")))
end

-- Cambio de clima ------------------------------------------------------------------------------------------------------
local function sortear(r, evitar)
	local total = 0
	for _, t in ipairs(r.tabla) do
		if t[1] ~= evitar or #r.tabla == 1 then total = total + t[2] end
	end
	local x = math.random() * total
	for _, t in ipairs(r.tabla) do
		if t[1] ~= evitar or #r.tabla == 1 then
			x = x - t[2]
			if x <= 0 then return t[1] end
		end
	end
	return r.tabla[1][1]
end

local MENSAJE = {
	lluvia = "Empieza a llover.", tormenta = "Se desata una tormenta: cuidado con los rayos.",
	temporal = "Llega un temporal desde el mar.", niebla = "Se levanta la niebla.", niebla_espesa = "Una niebla espesa lo cubre todo.",
	nieve = "Empieza a nevar.", ventisca = "Se levanta una ventisca: busca una fogata o un techo.",
	ceniza = "Cae ceniza del cielo.", despejado = "El cielo se despeja.",
}

-- Pone el clima de una región y avisa a quien está en ella. segundos = duración; por = quien lo forzó (o nil).
function C.poner(id, tipo, segundos, por)
	local r = porId[id]
	if not r or not C.TIPOS[tipo] then return false end
	local antes = C.estado[id] and C.estado[id].tipo
	local ahora = os.time()
	C.estado[id] = { tipo = tipo, desde = ahora, hasta = ahora + (segundos or math.random(DUR_MIN, DUR_MAX)), forzadoPor = por,
		proximoRayo = ahora + math.random(8, 16) }
	guardar(r)
	for _, p in ipairs(jugadoresDe(id)) do
		local ok, err = pcall(function()
			local j = C.jugadores[p:getId()]
			j.tipo = tipo
			j.avisado = false
			enviar(p, r)
			if antes and antes ~= tipo then
				p:sendTextMessage(MESSAGE_STATUS, MENSAJE[tipo] or "")
			end
			if not C.TIPOS[tipo].frio then quitarLento(p) end
		end)
		if not ok then logger.error("[Clima] aviso a {}: {}", p:getName(), tostring(err)) end
	end
	log("{}: {} -> {} ({} min{})", r.nombre, tostring(antes), tipo, math.floor((C.estado[id].hasta - ahora) / 60), por and (", forzado por " .. por) or "")
	return true
end

function C.forzar(id, tipo, minutos, por)
	minutos = math.max(FORZAR_MIN, math.min(FORZAR_MAX, math.floor(tonumber(minutos) or 30)))
	return C.poner(id, tipo, minutos * 60, por or "admin")
end

-- Vuelve al ciclo normal: sortea ya un clima nuevo de su tabla.
function C.soltar(id)
	local r = porId[id]
	if not r then return false end
	local e = C.estado[id]
	return C.poner(id, sortear(r, e and e.tipo), nil, nil)
end

-- Región por id («tierras-altas») o por nombre («Tierras Altas»).
local function idDe(x)
	if porId[x] then return x end
	for _, r in ipairs(C.REGIONES) do
		if r.nombre == x then return r.id end
	end
	return nil
end
C.idDe = idDe

-- Clave del clima actual de una región (id o nombre), p. ej. "ventisca"; nil si la región no existe.
function C.actual(x)
	local id = idDe(x)
	if not id then return nil end
	return C.estado[id] and C.estado[id].tipo or "despejado"
end

-- Termina el clima de una región (id o nombre): despejado durante un ciclo normal. Lo usa la señal del Rompehielo.
function C.terminar(x)
	local id = idDe(x)
	local e = id and C.estado[id]
	if not porId[id] or not e or e.tipo == "despejado" then return false end
	return C.poner(id, "despejado", nil, nil)
end

function C.senalEncendida(player)
	local e = C.estado["tierras-altas"]
	local habia = e and e.tipo == "ventisca"
	C.terminar("tierras-altas")
	if habia then
		for _, p in ipairs(jugadoresDe("tierras-altas")) do
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("%s enciende la señal del Rompehielo: la ventisca amaina."):format(player and player:getName() or "Alguien"))
		end
	end
	return habia
end

-- Recolección: +1 en hierba y fibra con lluvia o nieve.
function C.bonoRecoleccion(player, clave)
	if clave ~= "hierba" and clave ~= "fibra" then return 0 end
	local pos = player:getPosition()
	if techo(pos) then return 0 end -- bajo techo o en una cueva no llueve
	local tipo = C.tipoEn(pos)
	return C.TIPOS[tipo] and C.TIPOS[tipo].mojado and 1 or 0
end

-- Rayos -----------------------------------------------------------------------------------------------------------------
local function impacto(x, y, z)
	local pos = Position(x, y, z)
	pos:sendMagicEffect(CONST_ME_BIGCLOUDS)
	pos:sendMagicEffect(CONST_ME_ENERGYAREA)
	for _, p in ipairs(Game.getSpectators(pos, false, true, 10, 10, 8, 8)) do
		p:sendExtendedOpcode(OPCODE, ("R|%d|%d|%d"):format(x, y, z))
	end
	local t = Tile(pos)
	if not t or t:hasFlag(TILESTATE_PROTECTIONZONE) then return end
	for _, c in ipairs(t:getCreatures() or {}) do
		if c:isPlayer() then
			local d = math.min(math.floor(c:getMaxHealth() * RAYO_PCT), c:getHealth() - 1)
			if d > 0 then
				doTargetCombatHealth(0, c, COMBAT_ENERGYDAMAGE, -d, -d, CONST_ME_ENERGYHIT)
				log("rayo a {} en {}: {} de daño", c:getName(), pos:toString(), d)
			end
		end
	end
end

local function casillaRayo(p)
	local base = p:getPosition()
	for _ = 1, 8 do
		local q = Position(base.x + math.random(-2, 2), base.y + math.random(-2, 2), base.z)
		local t = Tile(q)
		if t and t:getGround() and not t:hasFlag(TILESTATE_PROTECTIONZONE) and not techo(q) and not t:hasProperty(CONST_PROP_BLOCKSOLID) then
			return q
		end
	end
	return nil
end

-- Lanza un rayo en una región ahora (para el ciclo y para las pruebas). Devuelve la casilla o nil.
function C.rayo(id)
	local cand = {}
	for _, p in ipairs(jugadoresDe(id)) do
		local pos = p:getPosition()
		if not enPZ(pos) and not techo(pos) then cand[#cand + 1] = p end
	end
	if #cand == 0 then return nil end
	local p = cand[math.random(#cand)]
	local q = casillaRayo(p)
	if not q then return nil end
	log("rayo cerca de {}", p:getName())
	return C.marcarRayo(q)
end

-- Marca un rayo en una casilla (aviso de 1,5 s y luego el golpe). Nunca en zona protegida.
function C.marcarRayo(q)
	local t = Tile(q)
	if not t or t:hasFlag(TILESTATE_PROTECTIONZONE) then
		log("rayo en {}: no (sin casilla o zona protegida)", q.x .. "," .. q.y .. "," .. q.z)
		return nil
	end
	local x, y, z = q.x, q.y, q.z
	for i = 0, 2 do
		addEvent(function() Position(x, y, z):sendMagicEffect(CONST_ME_YELLOW_RINGS) end, i * 500)
	end
	addEvent(function()
		local ok, err = pcall(impacto, x, y, z)
		if not ok then logger.error("[Clima] rayo: {}", tostring(err)) end
	end, RAYO_AVISO_MS)
	log("rayo marcado en {},{},{}", x, y, z)
	return Position(x, y, z)
end

-- Niebla: radio de aviso de los monstruos ------------------------------------------------------------------------------
local function nieblaCerca(p, rango)
	for _, m in ipairs(Game.getSpectators(p:getPosition(), false, false, 9, 9, 7, 7)) do
		if m:isMonster() and not m:getMaster() and not C.nieblas[m:getId()] then
			local ok, ox, oy = pcall(m.getAggroRange, m)
			if ok and ox then
				local ok2 = pcall(m.setAggroRange, m, (ox > 0 and math.min(ox, rango[1])) or rango[1],
					(oy > 0 and math.min(oy, rango[2])) or rango[2])
				if ok2 then C.nieblas[m:getId()] = { ox, oy } end
			end
		end
	end
end

local function restaurarNieblas()
	for mid, o in pairs(C.nieblas) do
		local m = Monster(mid)
		if not m then
			C.nieblas[mid] = nil
		else
			local tipo = C.tipoEn(m:getPosition())
			if not C.TIPOS[tipo].aviso then
				pcall(m.setAggroRange, m, o[1] > 0 and o[1] or -1, o[2] > 0 and o[2] or -1)
				C.nieblas[mid] = nil
			end
		end
	end
end

-- Ciclo -----------------------------------------------------------------------------------------------------------------
local function seguir(p)
	local cid = p:getId()
	local r = C.regionEn(p:getPosition())
	local j = C.jugadores[cid]
	local id = r and r.id or false
	local tipo = r and C.estado[r.id] and C.estado[r.id].tipo or "despejado"
	if not j or j.region ~= id or j.tipo ~= tipo then
		C.jugadores[cid] = { region = id, tipo = tipo, avisado = j and j.region == id and j.avisado or false }
		enviar(p, r)
	end
	return r, tipo
end

local function efectos(p, tipo, frioAhora)
	local t = C.TIPOS[tipo]
	if t.frio then
		local pos = p:getPosition()
		if C.alAbrigo(pos) then
			quitarLento(p)
			return
		end
		ponerLento(p)
		local j = C.jugadores[p:getId()]
		if j and not j.avisado then
			j.avisado = true
			p:sendTextMessage(MESSAGE_STATUS, "La ventisca te cala: busca una fogata o un techo.")
		end
		if frioAhora then
			local max = p:getMaxHealth()
			local d = math.min(math.max(1, math.floor(max * FRIO_PCT)), p:getHealth() - math.floor(max * FRIO_SUELO))
			if d > 0 then
				doTargetCombatHealth(0, p, COMBAT_ICEDAMAGE, -d, -d, CONST_ME_ICEATTACK)
			end
		end
	else
		quitarLento(p)
	end
	if t.aviso and not techo(p:getPosition()) then -- la niebla no entra en casas ni cuevas
		nieblaCerca(p, t.aviso)
	end
end

local leerOrdenes

local function ciclo()
	tick = tick + 1
	local ahora = os.time()
	-- clima que caduca
	for _, r in ipairs(C.REGIONES) do
		local e = C.estado[r.id]
		if not e then
			C.poner(r.id, sortear(r), nil, nil)
		elseif ahora >= e.hasta then
			C.poner(r.id, sortear(r, e.tipo), nil, nil)
		end
	end
	-- jugadores: región, efectos cada 3 s, frío cada 6 s
	local efectosAhora = tick % 3 == 0
	local frioAhora = tick % 6 == 0
	local vivos = {}
	for _, p in ipairs(Game.getPlayers()) do
		vivos[p:getId()] = true
		local ok, err = pcall(function()
			local _, tipo = seguir(p)
			if efectosAhora then efectos(p, tipo, frioAhora) end
		end)
		if not ok then logger.error("[Clima] {}: {}", p:getName(), tostring(err)) end
	end
	for cid in pairs(C.jugadores) do
		if not vivos[cid] then C.jugadores[cid] = nil; C.lentos[cid] = nil end
	end
	-- rayos
	for _, r in ipairs(C.REGIONES) do
		local e = C.estado[r.id]
		if e and C.TIPOS[e.tipo].rayos and not r.sinRayos and ahora >= (e.proximoRayo or 0) then
			e.proximoRayo = ahora + math.random(RAYO_CADA_MIN, RAYO_CADA_MAX)
			pcall(C.rayo, r.id)
		end
	end
	if efectosAhora then pcall(restaurarNieblas) end
	if tick % 10 == 0 then pcall(leerOrdenes) end
end

local function vuelta()
	local ok, err = pcall(ciclo)
	if not ok then logger.error("[Clima] ciclo: {}", tostring(err)) end
	addEvent(vuelta, CICLO_MS)
end

-- Órdenes del panel web (otmmo_clima.orden): «<tipo>» fuerza orden_min minutos; «soltar» vuelve al ciclo normal.
leerOrdenes = function()
	local q = db.storeQuery("SELECT `region`, `orden`, `orden_min`, `orden_por` FROM `otmmo_clima` WHERE `orden` <> ''")
	if not q then return end
	local ordenes = {}
	repeat
		ordenes[#ordenes + 1] = { Result.getString(q, "region"), Result.getString(q, "orden"), Result.getNumber(q, "orden_min"), Result.getString(q, "orden_por") }
	until not Result.next(q)
	Result.free(q)
	for _, o in ipairs(ordenes) do
		sql(("UPDATE `otmmo_clima` SET `orden` = '' WHERE `region` = %s AND `orden` = %s"):format(db.escapeString(o[1]), db.escapeString(o[2])))
		if o[2] == "soltar" then
			C.soltar(o[1])
		elseif C.TIPOS[o[2]] then
			C.forzar(o[1], o[2], o[3], (o[4] ~= "" and o[4] or "panel") .. " (web)")
		end
		log("orden del panel: {} {} {} min por {}", o[1], o[2], o[3], o[4])
	end
end

-- Admin Panel del juego (opcode 140 «K|…», solo admin; lo comprueba admin.lua) -------------------------------------
local function estadoJson()
	local regiones = {}
	for _, r in ipairs(C.REGIONES) do
		local e = C.estado[r.id] or { tipo = "despejado", hasta = os.time() }
		local propios = {}
		for _, t in ipairs(r.tabla) do propios[#propios + 1] = jsonTexto(t[1]) end
		regiones[#regiones + 1] = ('{"id":%s,"n":%s,"t":%s,"r":%d,"f":%s,"o":[%s]}'):format(jsonTexto(r.id), jsonTexto(r.nombre),
			jsonTexto(e.tipo), restante(e), jsonTexto(e.forzadoPor or ""), table.concat(propios, ","))
	end
	local tipos = {}
	for _, t in ipairs(C.ORDEN) do tipos[#tipos + 1] = ("[%s,%s]"):format(jsonTexto(t), jsonTexto(C.TIPOS[t].nombre)) end
	return ('"regiones":[%s],"tipos":[%s]'):format(table.concat(regiones, ","), table.concat(tipos, ","))
end

local function responder(player, ok, msg)
	player:sendExtendedOpcode(OPCODE_ADMIN, ('K|{"ok":%s,"msg":%s,%s}'):format(ok and "true" or "false", jsonTexto(msg or ""), estadoJson()))
end

--   «lista» · «forzar|región|tipo|minutos» · «soltar|región»
function C.admin(player, resto)
	local accion, a, b, c = resto:match("^(%a+)|?([^|]*)|?([^|]*)|?(%d*)$")
	if accion == "forzar" then
		if not porId[a] or not C.TIPOS[b] then
			return responder(player, false, "Región o clima no válidos.")
		end
		C.forzar(a, b, c, player:getName() .. " (juego)")
		logger.info("[Admin] {} forzó el clima de {}: {} {} min", player:getName(), a, b, c)
		return responder(player, true, ("%s: %s."):format(porId[a].nombre, C.TIPOS[b].nombre))
	end
	if accion == "soltar" then
		if not porId[a] then return responder(player, false, "Región no válida.") end
		C.soltar(a)
		logger.info("[Admin] {} devolvió el clima de {} al ciclo normal", player:getName(), a)
		return responder(player, true, porId[a].nombre .. ": vuelve al ciclo normal.")
	end
	return responder(player, true, "")
end

-- Eventos ---------------------------------------------------------------------------------------------------------------
local pedir = CreatureEvent("ClimaOpcode")
function pedir.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer:sub(1, 2) == "D|" then -- diagnóstico del cliente (game_clima: lluvia de fuera)
		logger.info("[Clima] diag de {}: {}", player:getName(), buffer:sub(3, 400))
		return
	end
	if op ~= OPCODE or buffer ~= "P" then return end
	local ok, err = pcall(function()
		local r = C.regionEn(player:getPosition())
		C.jugadores[player:getId()] = { region = r and r.id or false, tipo = r and C.estado[r.id] and C.estado[r.id].tipo or "despejado", avisado = false }
		enviar(player, r)
	end)
	if not ok then logger.error("[Clima] P: {}", tostring(err)) end
end
pedir:register()

local entrar = CreatureEvent("ClimaLogin")
function entrar.onLogin(player)
	player:registerEvent("ClimaOpcode")
	player:registerEvent("ClimaLogout")
	return true
end
entrar:register()

local salir = CreatureEvent("ClimaLogout")
function salir.onLogout(player)
	C.jugadores[player:getId()] = nil
	C.lentos[player:getId()] = nil -- la velocidad no se guarda: al volver a entrar ya es la normal
	return true
end
salir:register()

local arranque = GlobalEvent("ClimaArranque")
function arranque.onStartup()
	sql(DDL)
	armarRects()
	-- el clima que quedó vigente antes del reinicio sigue hasta su hora
	local ahora = os.time()
	local q = db.storeQuery("SELECT `region`, `tipo`, `desde`, `hasta`, `forzado_por` FROM `otmmo_clima`")
	if q then
		repeat
			local id, tipo, hasta = Result.getString(q, "region"), Result.getString(q, "tipo"), Result.getNumber(q, "hasta")
			if porId[id] and C.TIPOS[tipo] and hasta > ahora + 30 then
				local por = Result.getString(q, "forzado_por")
				C.estado[id] = { tipo = tipo, desde = Result.getNumber(q, "desde"), hasta = hasta, forzadoPor = por ~= "" and por or nil,
					proximoRayo = ahora + math.random(8, 16) }
			end
		until not Result.next(q)
		Result.free(q)
	end
	for _, r in ipairs(C.REGIONES) do
		if not C.estado[r.id] then
			C.poner(r.id, sortear(r), nil, nil)
		else
			guardar(r)
		end
	end
	addEvent(vuelta, 3000)
	return true
end
arranque:register()
