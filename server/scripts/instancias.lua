-- Instancias: copias de dungeon cargadas a demanda desde una plantilla .otbm (vault OT-MMO/dungeons/instancias.md,
-- opción (c); reglas D37-D40 de dungeons/reglas-dungeons.md).
--
-- La plantilla se dibuja desde (0,0) y vive en server/world/instancias/<nombre>.otbm (en el contenedor:
-- data-canary/world/otmmo/instancias/). Cada copia ocupa un HUECO de 64 × 64 de la región reservada
-- x/y 4096-6143 (32 × 32 = 1 024 huecos); cada dungeon usa una o varias FILAS de 32 huecos. Los pisos z de la
-- plantilla van a su z real (las copias se separan en x/y, nunca en z: D26).
--
-- Ciclo de un hueco:  nuevo --cargar--> listo --abrir--> ocupado --cerrar--> sucio --recargar--> listo ...
--   · cargar/recargar = Game.loadMapChunk(plantilla, origen). Es ASÍNCRONO: el motor lo hace en el siguiente turno del
--     despachador y al acabar dispara el callback mapOnLoad(ruta). Como el callback solo da la ruta, hay UNA carga en
--     curso a la vez (cola). Recargar encima deja el hueco como la plantilla: borra objetos tirados, cadáveres,
--     puertas abiertas, barreras puestas por Lua; las criaturas NO se borran (se pasan a la casilla nueva): por eso
--     cerrar() saca a los jugadores y quita los monstruos antes.
--   · no hay descarga: un hueco cargado se queda en memoria hasta reiniciar (se recicla, no se libera).
--
-- No hace nada hasta que alguien llama a Instancias.registrar(): no registra eventos al cargarse (el callback mapOnLoad
-- se registra con la primera carga). Uso (lo hará la biblioteca de dungeon, paso 2):
--   Instancias.registrar("fortaleza", { plantilla = "fortaleza.otbm", filas = { 0 }, ancho = 56, alto = 56,
--                                       pisos = { 6, 9 }, llegada = { x = 4, y = 50, z = 7 }, precargar = 2 })
--   Instancias.abrir("fortaleza", function(copia, error) ... copia:pos(4, 50, 7) ... end)
--   Instancias.cerrar(copia, Position(salida))
--   Instancias.copiaEn(posicion)  -> la copia abierta que contiene esa posición (o nil)

Instancias = Instancias or {}
local I = Instancias

I.REGION = { x = 4096, y = 4096, lado = 2048 }
I.HUECO = 64
I.POR_FILA = I.REGION.lado / I.HUECO -- 32
I.RUTA = DATA_DIRECTORY .. "/world/otmmo/instancias/"
I.ESPERA_MAX = 15000 -- ms sin mapOnLoad = la carga se da por fallida

-- Huecos que no se usan: data-canary/scripts/actions/objects/world_board.lua (ejemplo de Canary) registra acciones por
-- POSICIÓN en 6 casillas de la región (4709,4186,7 · 4802,5088,7 · 4998,5000,7 · 4971,5300,5 · 5518,5126,6 ·
-- 5852,5295,5): un objeto usable de la plantilla que cayera justo ahí dejaría de funcionar. Quitar esta lista si se
-- borra ese script.
I.EVITAR = { ["1:9"] = true, ["15:11"] = true, ["14:14"] = true, ["18:13"] = true, ["16:22"] = true, ["18:27"] = true }

I.tipos = I.tipos or {} -- nombre -> definición
I.huecos = I.huecos or {} -- clave "fila:col" -> { fila, col, tipo, estado, copia, cargas }
I.cola = I.cola or {} -- cargas pendientes (FIFO)
I.enCurso = I.enCurso or nil
I.stats = I.stats or { cargas = 0, fallos = 0, msTotal = 0, msMax = 0 }

local function log(fmt, ...)
	logger.info("[Instancias] " .. fmt, ...)
end

local function clave(fila, col)
	return fila .. ":" .. col
end

local function origenDe(fila, col)
	return Position(I.REGION.x + col * I.HUECO, I.REGION.y + fila * I.HUECO, 0)
end

--- Hueco al que pertenece una posición (o nil si está fuera de la región).
function I.huecoEn(pos)
	local dx, dy = pos.x - I.REGION.x, pos.y - I.REGION.y
	if dx < 0 or dy < 0 or dx >= I.REGION.lado or dy >= I.REGION.lado then
		return nil
	end
	local fila, col = math.floor(dy / I.HUECO), math.floor(dx / I.HUECO)
	return I.huecos[clave(fila, col)], fila, col
end

function I.enRegion(pos)
	local dx, dy = pos.x - I.REGION.x, pos.y - I.REGION.y
	return dx >= 0 and dy >= 0 and dx < I.REGION.lado and dy < I.REGION.lado
end

-- ── Copia ─────────────────────────────────────────────────────────────────────────────────────────────────────────
local Copia = {}
Copia.__index = Copia

--- Posición absoluta de una casilla de la plantilla.
function Copia:pos(dx, dy, z)
	if type(dx) == "table" then
		dx, dy, z = dx.x, dx.y, dx.z
	end
	return Position(self.origen.x + dx, self.origen.y + dy, z)
end

--- Coordenadas de la plantilla de una posición absoluta.
function Copia:rel(p)
	return p.x - self.origen.x, p.y - self.origen.y, p.z
end

function Copia:contiene(p)
	local dx, dy = p.x - self.origen.x, p.y - self.origen.y
	return dx >= 0 and dy >= 0 and dx < I.HUECO and dy < I.HUECO
end

function Copia:jugadores()
	return self.zona:getPlayers()
end

function Copia:monstruos()
	return self.zona:getMonsters()
end

-- ── Carga (una a la vez) ──────────────────────────────────────────────────────────────────────────────────────────
local function terminar(t, ok, motivo)
	if t.vigia then
		stopEvent(t.vigia)
		t.vigia = nil
	end
	I.enCurso = nil
	local ms = systemTime() - t.inicio
	local h = I.huecos[t.clave]
	if ok then
		-- loadMapChunk no da error: si el archivo no existe, mapOnLoad llega igual. Se comprueba la casilla de llegada.
		local def = I.tipos[h.tipo]
		local l = def.llegada
		local tile = Tile(Position(t.origen.x + l.x, t.origen.y + l.y, l.z))
		if not tile or not tile:getGround() then
			ok, motivo = false, "la casilla de llegada no existe tras cargar (¿falta " .. t.ruta .. "?)"
		end
	end
	if ok then
		h.estado = "listo"
		h.cargas = (h.cargas or 0) + 1
		I.stats.cargas = I.stats.cargas + 1
		I.stats.msTotal = I.stats.msTotal + ms
		I.stats.msMax = math.max(I.stats.msMax, ms)
	else
		h.estado = "roto"
		I.stats.fallos = I.stats.fallos + 1
		log("carga FALLIDA {} en {} ({}): {}", h.tipo, t.clave, t.ruta, tostring(motivo))
	end
	for _, f in ipairs(t.esperando) do
		local okf, err = pcall(f, ok, ms)
		if not okf then
			log("error en la espera de {}: {}", t.clave, tostring(err))
		end
	end
	I.siguienteCarga()
end

function I._alCargar(ruta)
	local t = I.enCurso
	if t and ruta == t.ruta then
		terminar(t, true)
	end
end

local function registrarCallback()
	if I._cb then
		return
	end
	local cb = EventCallback("InstanciasMapOnLoad", true)
	function cb.mapOnLoad(ruta)
		I._alCargar(ruta)
	end
	cb:register()
	I._cb = cb
end

function I.siguienteCarga()
	if I.enCurso or #I.cola == 0 then
		return
	end
	local t = table.remove(I.cola, 1)
	I.enCurso = t
	t.inicio = systemTime()
	registrarCallback()
	Game.loadMapChunk(t.ruta, t.origen)
	t.vigia = addEvent(function()
		if I.enCurso == t then
			t.vigia = nil
			terminar(t, false, "sin mapOnLoad en " .. I.ESPERA_MAX .. " ms")
		end
	end, I.ESPERA_MAX)
end

--- Pone en cola la carga de la plantilla en un hueco; alTerminar(ok, ms) se llama al acabar.
local function cargar(h, alTerminar)
	local def = I.tipos[h.tipo]
	local k = clave(h.fila, h.col)
	for _, t in ipairs(I.cola) do -- ya en cola: se suma a la espera
		if t.clave == k then
			t.esperando[#t.esperando + 1] = alTerminar
			return
		end
	end
	h.estado = "cargando"
	I.cola[#I.cola + 1] = { clave = k, ruta = def.ruta, origen = origenDe(h.fila, h.col), esperando = { alTerminar } }
	I.siguienteCarga()
end

-- ── API ───────────────────────────────────────────────────────────────────────────────────────────────────────────
--- def: plantilla (archivo en I.RUTA o ruta completa), filas {n…} (0-31), cada (opcional: usar 1 columna de cada n), desfase
--- (opcional: cuál de esas n columnas, 0 por defecto), ancho, alto (≤ 64), pisos {zmin, zmax},
--- llegada {x, y, z} relativa (debe tener suelo: así se sabe que la carga fue bien), precargar (huecos listos al arrancar).
function I.registrar(nombre, def)
	assert(def.plantilla and def.filas and def.llegada, "Instancias.registrar: faltan plantilla, filas o llegada")
	def.nombre = nombre
	def.ruta = def.plantilla:find("/") and def.plantilla or (I.RUTA .. def.plantilla)
	def.ancho, def.alto = def.ancho or I.HUECO, def.alto or I.HUECO
	assert(def.ancho <= I.HUECO and def.alto <= I.HUECO, "Instancias.registrar: la plantilla no cabe en el hueco")
	def.pisos = def.pisos or { def.llegada.z, def.llegada.z }
	for _, fila in ipairs(def.filas) do
		assert(fila >= 0 and fila < I.POR_FILA, "Instancias.registrar: fila fuera de la región")
		for col = 0, I.POR_FILA - 1 do
			local k = clave(fila, col)
			local h = I.huecos[k]
			if h and h.tipo ~= nombre then
				error("Instancias.registrar: el hueco " .. k .. " ya es de " .. h.tipo)
			end
			if not h then
				-- cada = n: solo una columna de cada n (con plantillas de 56 de lado, cada = 2 deja ≥ 72 casillas entre
				-- copias vecinas en vez de 8: ni la vista del cliente ni la de los monstruos llegan a la de al lado, D38)
				-- desfase = d: la columna que se usa de cada n es la d (0 por defecto). La Batería del Cielo (región 8) usa las
				-- filas impares 1 y 3 con cada = 2 y desfase = 1: sus copias quedan en diagonal de las de las filas pares, a 8
				-- casillas en x y en y de la más cercana (fuera de la vista del cliente)
				local saltar = def.cada and def.cada > 1 and col % def.cada ~= (def.desfase or 0) % def.cada
				I.huecos[k] = { fila = fila, col = col, tipo = nombre, estado = (I.EVITAR[k] or saltar) and "evitado" or "nuevo", cargas = 0 }
			end
		end
	end
	I.tipos[nombre] = def
	return def
end

--- Deja `n` huecos del tipo cargados y listos (para que el primer grupo no espere). alTerminar() opcional.
function I.precargar(nombre, n, alTerminar)
	local def = I.tipos[nombre]
	n = n or def.precargar or 0
	local listos, pedidos = 0, 0
	for _, h in pairs(I.huecos) do
		if h.tipo == nombre and (h.estado == "listo" or h.estado == "cargando") then
			listos = listos + 1
		end
	end
	local faltan = n - listos
	if faltan <= 0 then
		if alTerminar then
			alTerminar()
		end
		return
	end
	local pendientes = 0
	for _, fila in ipairs(def.filas) do
		for col = 0, I.POR_FILA - 1 do
			local h = I.huecos[clave(fila, col)]
			if pedidos < faltan and h.estado == "nuevo" then
				pedidos, pendientes = pedidos + 1, pendientes + 1
				cargar(h, function()
					pendientes = pendientes - 1
					if pendientes == 0 and alTerminar then
						alTerminar()
					end
				end)
			end
		end
	end
end

local function elegirHueco(def)
	local nuevo
	for _, fila in ipairs(def.filas) do
		for col = 0, I.POR_FILA - 1 do
			local h = I.huecos[clave(fila, col)]
			if h.estado == "listo" then
				return h
			elseif h.estado == "nuevo" and not nuevo then
				nuevo = h
			end
		end
	end
	return nuevo
end

local function crearCopia(h)
	local def = I.tipos[h.tipo]
	local origen = origenDe(h.fila, h.col)
	local zona = Zone("instancia:" .. h.tipo .. ":" .. clave(h.fila, h.col))
	if not h.zonaHecha then
		zona:addArea(Position(origen.x, origen.y, def.pisos[1]), Position(origen.x + def.ancho - 1, origen.y + def.alto - 1, def.pisos[2]))
		h.zonaHecha = true
	end
	I.serie = (I.serie or 0) + 1
	local copia = setmetatable({ id = I.serie, tipo = h.tipo, fila = h.fila, col = h.col, origen = origen, zona = zona, abierta = os.time(), datos = {} }, Copia)
	h.estado, h.copia = "ocupado", copia
	return copia
end

--- Reserva un hueco y llama alListo(copia) cuando su casilla de llegada existe; alListo(nil, motivo) si no hay huecos o
--- la carga falla. El hueco se marca ocupado al instante (dos grupos no se llevan el mismo).
function I.abrir(nombre, alListo)
	local def = I.tipos[nombre]
	if not def then
		return alListo(nil, "tipo desconocido: " .. tostring(nombre))
	end
	local h = elegirHueco(def)
	if not h then
		return alListo(nil, "no quedan huecos libres para " .. nombre)
	end
	if h.estado == "listo" then
		return alListo(crearCopia(h))
	end
	h.estado = "reservado"
	cargar(h, function(ok)
		if not ok then
			return alListo(nil, "la carga de la plantilla falló")
		end
		alListo(crearCopia(h))
	end)
end

--- Cierra una copia: saca a los jugadores a `salida`, quita monstruos y NPC y recarga la plantilla (limpia el suelo).
--- El hueco vuelve a estar libre cuando termina la recarga. alTerminar(ok) opcional.
function I.cerrar(copia, salida, alTerminar)
	local h = I.huecos[clave(copia.fila, copia.col)]
	if not h or h.copia ~= copia then
		return false
	end
	for _, p in ipairs(copia.zona:getPlayers()) do
		p:teleportTo(salida or p:getTown():getTemplePosition())
	end
	copia.zona:removeMonsters()
	copia.zona:removeNpcs()
	copia.cerrada = os.time()
	h.copia, h.estado = nil, "sucio"
	cargar(h, function(ok)
		if alTerminar then
			alTerminar(ok)
		end
	end)
	return true
end

--- La copia abierta que contiene la posición (o nil).
function I.copiaEn(pos)
	local h = I.huecoEn(pos)
	return h and h.copia or nil
end

--- Para el login (paso 2): un jugador que aparece en la región y no está en una copia abierta (reinicio del servidor,
--- copia cerrada mientras estaba fuera) se manda a `destino` (o a su templo). Devuelve true si lo movió.
function I.rescatar(player, destino)
	local p = player:getPosition()
	if not I.enRegion(p) or I.copiaEn(p) then
		return false
	end
	player:teleportTo(destino or player:getTown():getTemplePosition())
	return true
end

function I.resumen()
	local c = {}
	for _, h in pairs(I.huecos) do
		c[h.estado] = (c[h.estado] or 0) + 1
	end
	local partes = {}
	for k, v in pairs(c) do
		partes[#partes + 1] = k .. "=" .. v
	end
	table.sort(partes)
	local s = I.stats
	return string.format("%s | cargas=%d fallos=%d media=%.1f ms max=%d ms cola=%d", table.concat(partes, " "), s.cargas, s.fallos,
		s.cargas > 0 and s.msTotal / s.cargas or 0, s.msMax, #I.cola)
end
