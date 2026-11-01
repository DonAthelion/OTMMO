-- Motor de misiones (datos en datos.lua; ventana, diario y seguimiento en client/otclient/modules/game_misiones).
-- Estado por jugador en la tabla otmmo_misiones: estado 1 = en curso (progreso «1:3,2:1»), 2 = entregada (fecha).
-- Opcode extendido 111 (JSON en cp1252):
--   servidor → «E|{activas, marcas}» estado · «V|{…}» abre la ventana de una misión · «M|texto» aviso
--   cliente  → «P» pedir estado · «A|id» aceptar · «C|id» completar · «X|id» abandonar
-- Los NPC llaman a Misiones.alSaludar al saludarlos (npcs/vigilia.lua, npcs/maren.lua); el tablón, al usarlo.
-- Muertes: EventCallback playerOnKill (Canary ya incluye a los del grupo con experiencia compartida).
-- Lugares («llegar»): un repaso cada 2 s de los jugadores con un objetivo de ese tipo en curso.
-- «recoger»: objetos del mundo (Misiones.NODOS en datos.lua) que se usan con una carga de 2 s; cada jugador los ve
-- disponibles (sin competir) y cada uno tiene su propia espera por objeto. «botin»: al matar al monstruo, si llevas la
-- misión, cae con «prob» %. Los dos cuentan en la misión sin dar objetos (no llenan la mochila).
-- Nivel de la misión («nivelRec», o «nivel»): color en la ventana y menos experiencia si el jugador la supera por 6+.

Misiones = Misiones or {}

local OPCODE = 111
local CERCA_NPC = 5 -- casillas para aceptar o entregar
local ORO = 3031

-- Tablones: un objeto del mundo que hace de «NPC» de los encargos (da / recibe = "tablon:<id>"). Se crean al arrancar.
-- Van aquí y no en datos.lua porque el Action se registra al cargar y Canary no carga los scripts en orden.
Misiones.TABLONES = {
	-- 19236 = «world board» de Tibia (tablero con papeles clavados), en la plaza junto al pozo (rehacer_vigilia.mts)
	aldea = { nombre = "Tablón de la Aldea", pos = Position(1395, 1389, 7), item = 19236, aid = 46401 },
	-- junto a la hoguera de Fuerte Brasa (construir_tierras_altas.mts); sin el mapa publicado no se crea
	fuerte = { nombre = "Tablón de Fuerte Brasa", pos = Position(1499, 1229, 7), item = 19236, aid = 46402 },
	-- Etapa B (cierre, 23-oct): en la plaza del mercado, junto al tablón del mercado (cerrar_etapa_b.mts lo pone en el
	-- mapa; si el mapa aún no lo trae, se crea al arrancar como los demás). Encargos: misiones/datos_secundarias.lua.
	-- 24-oct: atril (28268 «writing desk», escritorio con vela y pergaminos) para no repetir el tablón del mercado
	-- (23548) en la misma plaza; decorar_interiores.mts §11 lo pone en el mapa.
	-- Marismas de Cenagal: en la plaza de Juncobruma (construir_cenagal.mts); sin el mapa publicado no hay casilla y no se crea
	juncobruma = { nombre = "Tablón de Juncobruma", pos = Position(1403, 1992, 7), item = 19236, aid = 46404 },
	vigilia = { nombre = "Tablón de Vigilia", pos = Position(1510, 1417, 7), item = 28268, aid = 46403 },
	-- Costa de las Campanas: atril de la lonja de Salmuera (construir_costa.mts, CostaPlano.tablon); sin el mapa publicado no se crea
	salmuera = { nombre = "Atril de Salmuera", pos = Position(995, 1981, 7), item = 28268, aid = 46405 },
	-- Cicatriz de Vidrio: atril de la plaza del Crisol de Hollín Alto (construir_cicatriz.mts, CicatrizPlano.tablon); sin el mapa publicado no se crea
	hollin = { nombre = "Atril de Hollín Alto", pos = Position(1106, 2733, 7), item = 28268, aid = 46406 },
	-- Isla de la Raíz Antigua: atril de la plaza del Hilo de Raízpuerto (construir_raiz.mts, RaizPlano.tablon); sin el mapa publicado no se crea
	raiz = { nombre = "Atril de Raízpuerto", pos = Position(488, 2859, 7), item = 28268, aid = 46407 },
	-- Bóvedas de Micelio: atril de la plaza de las Candelas de Candela Baja (construir_micelio.mts, MicelioPlano.tablon); sin el mapa publicado no se crea
	candela = { nombre = "Atril de Candela Baja", pos = Position(2178, 1494, 7), item = 28268, aid = 46408 },
	-- Mesetas del Viento Roto: atril de la plaza mayor de Rocavento (construir_mesetas.mts, MesetasPlano.tablon); sin el mapa publicado no se crea
	rocavento = { nombre = "Atril de Rocavento", pos = Position(1488, 649, 7), item = 28268, aid = 46411 },
	-- Ruinas de Ardamar: atril de la Plaza de la Fuente de Puerta Vieja (construir_ardamar.mts, ArdamarPlano.tablon); sin el mapa publicado no se crea
	ardamar = { nombre = "Atril de Ardamar", pos = Position(902, 687, 7), item = 28268, aid = 46412 },
	-- Umbral de Brasa: atril de la plaza de la Guardia de la Grieta (construir_umbral.mts, UmbralPlano.tablon); sin el mapa publicado no se crea
	umbral = { nombre = "Atril de la Guardia", pos = Position(2041, 653, 7), item = 28268, aid = 46413 },
}

local estado = {} -- [guid] = { [id] = { estado, prog = { [i] = n }, fecha } }
local POR_ID = {}

-- UTF-8 → cp1252 (el cliente usa cp1252): todo Latin-1 más las comillas y rayas de cp1252.
local EXTRA = { [0x2014] = "\151", [0x2013] = "\150", [0x2026] = "\133", [0x201C] = "\147", [0x201D] = "\148",
	[0x2018] = "\145", [0x2019] = "\146" }
local function cp(s)
	return (tostring(s):gsub("[\192-\239][\128-\191]+", function(c)
		local b1, b2, b3 = c:byte(1, 3)
		local code
		if b1 < 224 then
			code = (b1 - 192) * 64 + (b2 - 128)
		elseif b3 then
			code = (b1 - 224) * 4096 + (b2 - 128) * 64 + (b3 - 128)
		end
		if code and code < 256 then
			return string.char(code)
		end
		return code and EXTRA[code] or "?"
	end))
end

-- JSON mínimo: tablas con [1] = listas, el resto objetos; cadenas escapadas.
local function json(v)
	local t = type(v)
	if t == "table" then
		local partes = {}
		if v[1] ~= nil or next(v) == nil and getmetatable(v) == "lista" then
			for _, x in ipairs(v) do
				partes[#partes + 1] = json(x)
			end
			return "[" .. table.concat(partes, ",") .. "]"
		end
		for k, x in pairs(v) do
			partes[#partes + 1] = json(tostring(k)) .. ":" .. json(x)
		end
		return "{" .. table.concat(partes, ",") .. "}"
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			return c == "\n" and "\\n" or c == '"' and '\\"' or c == "\\" and "\\\\" or ""
		end) .. '"'
	elseif t == "number" then
		return tostring(math.floor(v) == v and math.floor(v) or v)
	elseif t == "boolean" then
		return tostring(v)
	end
	return "null"
end

local function lista(t)
	return setmetatable(t or {}, { __metatable = "lista" })
end

local function enviar(player, tipo, datos)
	player:sendExtendedOpcode(OPCODE, tipo .. "|" .. cp(type(datos) == "string" and datos or json(datos)))
end

local function aviso(player, texto)
	enviar(player, "M", texto)
end

-- Estado ------------------------------------------------------------------------------------------------------------
local function de(player, id)
	local e = estado[player:getGuid()]
	return e and e[id]
end

local function guardar(player, id)
	local s = de(player, id)
	if not s then
		db.query(("DELETE FROM `otmmo_misiones` WHERE `player_id` = %d AND `mision` = %s"):format(player:getGuid(), db.escapeString(id)))
		return
	end
	local p = {}
	for i, n in pairs(s.prog) do
		p[#p + 1] = i .. ":" .. n
	end
	db.query(("INSERT INTO `otmmo_misiones` (`player_id`, `mision`, `estado`, `progreso`, `fecha`) VALUES (%d, %s, %d, %s, %d) "
		.. "ON DUPLICATE KEY UPDATE `estado` = VALUES(`estado`), `progreso` = VALUES(`progreso`), `fecha` = VALUES(`fecha`)")
		:format(player:getGuid(), db.escapeString(id), s.estado, db.escapeString(table.concat(p, ",")), s.fecha))
end

local function cargar(player)
	local e = {}
	local q = db.storeQuery(("SELECT `mision`, `estado`, `progreso`, `fecha` FROM `otmmo_misiones` WHERE `player_id` = %d"):format(player:getGuid()))
	if q then
		repeat
			local s = { estado = Result.getNumber(q, "estado"), prog = {}, fecha = Result.getNumber(q, "fecha") }
			for i, n in Result.getString(q, "progreso"):gmatch("(%d+):(%d+)") do
				s.prog[tonumber(i)] = tonumber(n)
			end
			e[Result.getString(q, "mision")] = s
		until not Result.next(q)
		Result.free(q)
	end
	estado[player:getGuid()] = e
end

local function hecha(player, id)
	local s = de(player, id)
	return s ~= nil and (s.estado == 2 or s.fecha > 0)
end

local function enCurso(player, m)
	local s = de(player, m.id)
	return s ~= nil and s.estado == 1
end

local function disponible(player, m)
	if player:getLevel() < m.nivel or (m.previa and not hecha(player, m.previa)) then
		return false
	end
	if m.disponibleSi and not m.disponibleSi(player) then -- condición propia (p. ej. que el mapa de la zona exista)
		return false
	end
	local s = de(player, m.id)
	if not s then
		return true
	end
	return s.estado == 2 and m.repetible == "diaria" and os.date("%Y%m%d", s.fecha) ~= os.date("%Y%m%d")
end

local function actual(player, m, i)
	local o = m.objetivos[i]
	if o.tipo == "traer" then
		return math.min(o.n, player:getItemCount(o.item))
	end
	local s = de(player, m.id)
	return math.min(o.n or 1, s and s.prog[i] or 0)
end

local function completa(player, m)
	for i, o in ipairs(m.objetivos) do
		if actual(player, m, i) < (o.n or 1) then
			return false
		end
	end
	return true
end

-- Nombre visible de quien da o recibe: un NPC o un tablón.
local function quien(clave)
	local t = clave:match("^tablon:(.+)$")
	if t then
		return Misiones.TABLONES[t] and Misiones.TABLONES[t].nombre or clave
	end
	return Nombres and Nombres.ver(clave) or clave -- nombres.lua: «Nuno» -> «Nuño» (el nombre que ve el cliente sobre el NPC)
end

-- «a Brann» / «en el tablón de la Aldea»: para «Entrega …» y «Vuelve …».
local function aQuien(clave)
	return clave:find("^tablon:") and ("en el " .. quien(clave):lower()) or ("a " .. quien(clave))
end

local function objetivosDe(player, m)
	local t = lista()
	for i, o in ipairs(m.objetivos) do
		t[#t + 1] = { texto = o.texto, actual = enCurso(player, m) and actual(player, m, i) or 0, total = o.n or 1 }
	end
	return t
end

-- Recompensas por clase: el Brujo (11) viste tela y usa varita, así que recibe las del Hechicero (1). El Bardo (12) viste
-- cuero: recibe las del Cazador (3), con el ARMA cambiada por el instrumento de su tramo y de la familia de su rama
-- (Bardo.instrumento, clases/bardo.lua). El Gunslinger (13), igual: las del Cazador con el arma de fuego de su tramo y de su
-- rama (Gunslinger.arma, clases/gunslinger.lua).
local function claseDe(player)
	local b = player:getVocation():getBaseId()
	return b == 11 and 1 or (b == 12 or b == 13) and 3 or b
end

local ARMAS -- armas que se cambian por instrumento; se arma al usarse (al cargar el archivo las constantes pueden faltar)
local function esArma(id)
	ARMAS = ARMAS or { [WEAPON_SWORD] = true, [WEAPON_CLUB] = true, [WEAPON_AXE] = true, [WEAPON_DISTANCE] = true, [WEAPON_WAND] = true }
	return ARMAS[ItemType(id):getWeaponType()] == true
end
local function paraClase(player, o)
	if o and Bardo and Bardo.es(player) and esArma(o[1]) then
		local f = Equipo and Equipo.info and Equipo.info(o[1], 3)
		local id = Bardo.instrumento(f and f.nivel > 0 and f.nivel or player:getLevel(), Bardo.familiaRama(player))
		return { id, ItemType(id):getName(), o[3] }
	end
	if o and Gunslinger and Gunslinger.es(player) and esArma(o[1]) then
		local f = Equipo and Equipo.info and Equipo.info(o[1], 3)
		local id = Gunslinger.arma(f and f.nivel > 0 and f.nivel or player:getLevel(), Gunslinger.familiaRama(player))
		return { id, ItemType(id):getName(), o[3] }
	end
	return o
end

-- Como WoW: rojo 5+ niveles por encima, naranja 3-4, amarillo ±2, verde hasta 5 por debajo, gris desde 6 por debajo
-- (y entonces da menos experiencia).
local function nivelDe(m)
	return m.nivelRec or m.nivel
end

local function colorDe(player, m)
	local d = nivelDe(m) - player:getLevel()
	return d >= 5 and "rojo" or d >= 3 and "naranja" or d >= -2 and "amarillo" or d >= -5 and "verde" or "gris"
end

local FACTOR_GRIS = { [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 }
local function expDe(player, m)
	local base = (m.recompensa or {}).exp or 0
	local d = player:getLevel() - nivelDe(m)
	return d <= 5 and base or math.floor(base * (FACTOR_GRIS[d] or 0.1))
end

-- Recompensa a elegir: «elegir» = lista para todos o { [vocación base] = lista }; cada opción { id, "nombre", calidad }.
local function opcionesDe(player, m)
	local e = (m.recompensa or {}).elegir
	if not e then
		return nil
	end
	local l = e[claseDe(player)] or (e[1] and type(e[1][1]) == "number" and e) or nil
	if l and ((Bardo and Bardo.es(player)) or (Gunslinger and Gunslinger.es(player))) then
		local c = {}
		for i, o in ipairs(l) do
			c[i] = paraClase(player, o)
		end
		return c
	end
	return l
end

local function recompensaDe(player, m)
	local r = m.recompensa or {}
	local objetos = lista()
	for _, o in ipairs(r.objetos or {}) do
		objetos[#objetos + 1] = { id = o[1], n = o[2], nombre = o[3] or ItemType(o[1]):getName() }
	end
	local pc = paraClase(player, r.porClase and r.porClase[claseDe(player)])
	if pc then
		objetos[#objetos + 1] = { id = pc[1], n = 1, nombre = pc[2], calidad = r.calidad or 0 }
	end
	local elegir = lista()
	for i, o in ipairs(opcionesDe(player, m) or {}) do
		elegir[#elegir + 1] = { n = i, id = o[1], nombre = o[2], calidad = o[3] or r.calidad or 0 }
	end
	return { exp = expDe(player, m), oro = r.oro or 0, objetos = objetos, elegir = elegir }
end

-- Dónde está cada objetivo, para las marcas del minimapa y del mapa (como WoW): zonas de los spawns del monstruo (del
-- XML de spawns del mundo, agrupando los que están a menos de 25 casillas), objetos de «recoger», área de «llegar» y
-- posición del NPC o tablón de «hablar» y de la entrega. tipo: caza, recoger, llegar, hablar, entregar.
local SPAWNS -- [nombre] = { {x, y, z, r}, ... }, se lee la primera vez que hace falta
local function agrupar(puntos)
	local grupos = {}
	for _, p in ipairs(puntos) do
		local g
		for _, q in ipairs(grupos) do
			if q.z == p[3] and math.abs(q.x - p[1]) <= 25 and math.abs(q.y - p[2]) <= 25 then
				g = q
				break
			end
		end
		if not g then
			g = { x = p[1], y = p[2], z = p[3], n = 0, sx = 0, sy = 0, pts = {} }
			grupos[#grupos + 1] = g
		end
		g.n, g.sx, g.sy = g.n + 1, g.sx + p[1], g.sy + p[2]
		g.x, g.y = math.floor(g.sx / g.n + 0.5), math.floor(g.sy / g.n + 0.5)
		g.pts[#g.pts + 1] = p
	end
	local out = {}
	for _, g in ipairs(grupos) do
		local r = 3
		for _, p in ipairs(g.pts) do
			r = math.max(r, math.max(math.abs(p[1] - g.x), math.abs(p[2] - g.y)) + (p[4] or 0))
		end
		out[#out + 1] = { x = g.x, y = g.y, z = g.z, r = r }
	end
	return out
end

local function zonasDe(nombre)
	if not SPAWNS then
		SPAWNS = {}
		local f = io.open("data-canary/world/otmmo/otmmo-monster.xml", "r")
		local xml = f and f:read("*a") or ""
		if f then
			f:close()
		end
		local puntos = {}
		for cx, cy, cz, r, cuerpo in xml:gmatch('<monster centerx="(%d+)" centery="(%d+)" centerz="(%d+)" radius="(%d+)">(.-)</monster>') do
			local vistos = {}
			for n in cuerpo:gmatch('name="([^"]+)"') do
				if not vistos[n] then
					vistos[n] = true
					puntos[n] = puntos[n] or {}
					table.insert(puntos[n], { tonumber(cx), tonumber(cy), tonumber(cz), tonumber(r) })
				end
			end
		end
		for n, l in pairs(puntos) do
			SPAWNS[n] = agrupar(l)
		end
	end
	return SPAWNS[nombre] or {}
end

local function posNpc(clave)
	local t = clave:match("^tablon:(.+)$")
	if t then
		return Misiones.TABLONES[t] and Misiones.TABLONES[t].pos
	end
	local npc = Npc(clave)
	return npc and npc:getPosition()
end

local function dondeDe(player, m, completaYa)
	local l = lista()
	local function poner(tipo, x, y, z, r)
		l[#l + 1] = { tipo = tipo, x = x, y = y, z = z, r = r or 0 }
	end
	if completaYa then
		local p = posNpc(m.recibe)
		if p then
			poner("entregar", p.x, p.y, p.z)
		end
		return l
	end
	for i, o in ipairs(m.objetivos) do
		if actual(player, m, i) < (o.n or 1) then
			if o.donde then -- puesto a mano en los datos (jefes de instancia, lugares sin spawn)
				poner(o.tipo == "hablar" and "hablar" or "caza", o.donde[1], o.donde[2], o.donde[3], o.donde[4] or 0)
			elseif o.tipo == "matar" or o.tipo == "botin" then
				for k, z in ipairs(zonasDe(o.monstruo)) do
					if k <= 3 then
						poner("caza", z.x, z.y, z.z, z.r)
					end
				end
			elseif o.tipo == "recoger" then
				local pts = {}
				for _, n in ipairs(Misiones.NODOS or {}) do
					if n.clave == o.objeto then
						pts[#pts + 1] = { n.pos.x, n.pos.y, n.pos.z, 1 }
					end
				end
				for k, z in ipairs(agrupar(pts)) do
					if k <= 3 then
						poner("recoger", z.x, z.y, z.z, z.r)
					end
				end
			elseif o.tipo == "llegar" then
				local a = o.area
				poner("llegar", math.floor((a[1] + a[3]) / 2), math.floor((a[2] + a[4]) / 2), a[5], math.floor(math.max(a[3] - a[1], a[4] - a[2]) / 2))
			elseif o.tipo == "hablar" then
				local p = posNpc(o.npc)
				if p then
					poner("hablar", p.x, p.y, p.z)
				end
			end
		end
	end
	return l
end

local NECESIDADES = {} -- [guid] = lo que necesita el jugador ahora (lo lee brillo.lua); se rehace tras cada cambio
function Misiones.enviarEstado(player)
	NECESIDADES[player:getGuid()] = nil
	local activas, marcas = lista(), {}
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			local lista_ = completa(player, m)
			activas[#activas + 1] = { id = m.id, nombre = m.nombre, zona = m.zona, cadena = m.cadena or "", color = colorDe(player, m), nivel = nivelDe(m),
				objetivos = objetivosDe(player, m), completa = lista_, recibe = aQuien(m.recibe),
				texto = lista_ and ("Entrega la misi\195\179n " .. aQuien(m.recibe) .. ".") or m.progreso,
				donde = dondeDe(player, m, lista_) }
			if lista_ then
				marcas[m.recibe] = "?"
			end
		elseif disponible(player, m) and marcas[m.da] ~= "?" then
			marcas[m.da] = "!"
		end
	end
	-- el cliente casa las marcas con el nombre que ve sobre el NPC (el visible de nombres.lua) y con el «npc» de mapa.lua
	local visibles = {}
	for k, v in pairs(marcas) do
		visibles[k:find("^tablon:") and k or quien(k)] = v
	end
	enviar(player, "E", { activas = activas, marcas = visibles })
end

local function ventana(player, m, modo)
	local texto = modo == "ofrecer" and m.intro or modo == "entregar" and m.final or m.progreso
	enviar(player, "V", { id = m.id, modo = modo, nombre = m.nombre, zona = m.zona, cadena = m.cadena or "", color = colorDe(player, m), nivel = nivelDe(m),
		npc = quien(modo == "ofrecer" and m.da or m.recibe), texto = texto, objetivos = objetivosDe(player, m),
		recompensa = recompensaDe(player, m), repetible = m.repetible or "" })
end

-- ¿Está el jugador junto a quien da/recibe? (NPC por nombre a CERCA_NPC casillas, o el tablón)
local function junto(player, clave)
	local t = clave:match("^tablon:(.+)$")
	local pos = player:getPosition()
	if t then
		local tb = Misiones.TABLONES[t]
		return tb and tb.pos.z == pos.z and tb.pos:getDistance(pos) <= 3
	end
	for _, c in ipairs(Game.getSpectators(pos, false, false, CERCA_NPC, CERCA_NPC, CERCA_NPC, CERCA_NPC)) do
		-- getSpectators busca por sectores y puede devolver algo más lejos: se mide la distancia de verdad
		if c:isNpc() and c:getName() == clave and c:getPosition():getDistance(pos) <= CERCA_NPC then
			return true
		end
	end
	return false
end

-- Al saludar a un NPC (o usar un tablón): cuenta «hablar con», y abre entregar > ofrecer > progreso.
function Misiones.alSaludar(player, clave)
	if not estado[player:getGuid()] then
		return
	end
	local cambio = false
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			local s = de(player, m.id)
			for i, o in ipairs(m.objetivos) do
				if o.tipo == "hablar" and o.npc == clave and (s.prog[i] or 0) < 1 then
					s.prog[i] = 1
					cambio = true
					guardar(player, m.id)
					player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(m.nombre .. ": " .. o.texto .. " (hecho)."))
				end
			end
		end
	end
	if cambio then
		Misiones.enviarEstado(player)
	end
	local opciones = {}
	for _, m in ipairs(Misiones.LISTA) do
		if m.recibe == clave and enCurso(player, m) then
            opciones[#opciones + 1] = { id = m.id, nombre = m.nombre,
                modo = completa(player, m) and "entregar" or "progreso" }
		end
        if m.da == clave and disponible(player, m) then
            opciones[#opciones + 1] = { id = m.id, nombre = m.nombre, modo = "ofrecer" }
        end
	end
    if #opciones == 1 then
        return ventana(player, POR_ID[opciones[1].id], opciones[1].modo)
    elseif #opciones > 1 then
        return enviar(player, "L", { npc = quien(clave), misiones = opciones })
    end
	enviar(player, "L", { npc = quien(clave), misiones = lista() })
	if clave:find("^tablon:") then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("No hay encargos nuevos para ti. Vuelve mañana."))
	end
end

-- Para los scripts de misiones con efectos propios (datos_secundarias.lua): estado y progreso de un objetivo.
function Misiones.enCurso(player, id)
	local m = POR_ID[id]
	return m ~= nil and estado[player:getGuid()] ~= nil and enCurso(player, m)
end

-- ¿la entregó alguna vez? (los NPC cambian de frase después: npcs/cicatriz.lua)
function Misiones.hecha(player, id)
	return estado[player:getGuid()] ~= nil and POR_ID[id] ~= nil and hecha(player, id)
end

function Misiones.progreso(player, id, i)
	local s = de(player, id)
	return s and s.prog[i] or 0
end

-- Devuelve un objetivo a 0 (p. ej. si la perra rescatada se escapa, hay que volver a soltarla).
function Misiones.reiniciarObjetivo(player, id, i)
	local s = de(player, id)
	if not s or s.estado ~= 1 or (s.prog[i] or 0) == 0 then
		return false
	end
	s.prog[i] = 0
	guardar(player, id)
	Misiones.enviarEstado(player)
	return true
end

-- Acciones del cliente -------------------------------------------------------------------------------------------------
local function aceptar(player, m)
	if not disponible(player, m) then
		return aviso(player, "Esa misi\195\179n no est\195\161 disponible.")
	end
	if not junto(player, m.da) then
		return aviso(player, "Ac\195\169rcate a " .. quien(m.da) .. ".")
	end
	local s = de(player, m.id)
	estado[player:getGuid()][m.id] = { estado = 1, prog = {}, fecha = s and s.fecha or 0 }
	guardar(player, m.id)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Misión aceptada: " .. m.nombre .. "."))
	Misiones.enviarEstado(player)
    Misiones.alSaludar(player, m.da)
end

local function darObjeto(player, id, n)
	local item = Game.createItem(id, n)
	if not item then
		return
	end
	if player:addItemEx(item, false) ~= RETURNVALUE_NOERROR then
		local buzon = player:getInbox() -- el buzón solo acepta con FLAG_NOLIMIT (inbox.cpp)
		if buzon then
			buzon:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT)
		end
	end
end

-- forzar (Admin Panel): sin acercarse a quien la recibe y, si hay recompensa a elegir, la primera.
local function completar(player, m, eleccion, forzar)
	if not enCurso(player, m) or not completa(player, m) then
		return aviso(player, "A\195\186n no has terminado esa misi\195\179n.")
	end
	if not forzar and not junto(player, m.recibe) then
		return aviso(player, "Ac\195\169rcate a " .. quien(m.recibe) .. ".")
	end
	local opciones = opcionesDe(player, m)
	local elegido = opciones and opciones[forzar and 1 or tonumber(eleccion) or 0]
	if opciones and not elegido then
		return aviso(player, "Elige una recompensa.")
	end
	for _, o in ipairs(m.objetivos) do
		if o.tipo == "traer" and not player:removeItem(o.item, o.n) then
			return aviso(player, "Te faltan objetos para entregar.")
		end
	end
	local r = m.recompensa or {}
	local exp = expDe(player, m)
	estado[player:getGuid()][m.id] = { estado = 2, prog = {}, fecha = os.time() }
	if Logros then Logros.evento(player, "mision", m.id) end
	guardar(player, m.id)
	if (r.oro or 0) > 0 then
		player:addMoney(r.oro)
	end
	for _, o in ipairs(r.objetos or {}) do
		darObjeto(player, o[1], o[2])
	end
	local pc = paraClase(player, r.porClase and r.porClase[claseDe(player)])
	if pc and Equipo and Equipo.dar then
		-- Equipo.dar ya convierte nombre y descripción a cp1252 (Cine.limpio): aquí van en UTF-8
		Equipo.dar(player, pc[1], r.calidad or 0, pc[2], "Recompensa de la misión " .. m.nombre .. ".")
	end
	if elegido and Equipo and Equipo.dar then
		Equipo.dar(player, elegido[1], elegido[3] or r.calidad or 0, elegido[2], "Recompensa de la misión " .. m.nombre .. ".")
	elseif elegido then
		darObjeto(player, elegido[1], 1)
	end
	if exp > 0 then
		player:addExperience(exp, true)
	end
	if m.alCompletar then -- efectos propios de una misión (p. ej. abrir el Paso del Norte)
		local ok, err = pcall(m.alCompletar, player)
		if not ok then
			logger.error("[Misiones] alCompletar de {}: {}", m.id, err)
		end
	end
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Misión completada: %s. +%d de experiencia%s.")
		:format(m.nombre, exp, (r.oro or 0) > 0 and (", +" .. r.oro .. " de oro") or "")))
	Misiones.enviarEstado(player)
	Misiones.alSaludar(player, m.recibe)
end

local function abandonar(player, m)
	local s = de(player, m.id)
	if not s or s.estado ~= 1 then
		return
	end
	-- un repetible ya entregado antes vuelve a «entregado» (conserva la fecha); si no, se borra
	estado[player:getGuid()][m.id] = s.fecha > 0 and { estado = 2, prog = {}, fecha = s.fecha } or nil
	guardar(player, m.id)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp("Misión abandonada: " .. m.nombre .. "."))
	Misiones.enviarEstado(player)
end

-- Progreso: muertes y lugares ------------------------------------------------------------------------------------------
local function sumar(player, m, i, n)
	local s = de(player, m.id)
	local o = m.objetivos[i]
	local antes = s.prog[i] or 0
	if antes >= (o.n or 1) then
		return
	end
	s.prog[i] = math.min(o.n or 1, antes + n)
	guardar(player, m.id)
	if o.alCumplir and s.prog[i] >= (o.n or 1) then -- efecto propio al cumplir un objetivo (p. ej. soltar a Bruma)
		local ok, err = pcall(o.alCumplir, player, m)
		if not ok then
			logger.error("[Misiones] alCumplir de {}: {}", m.id, err)
		end
	end
	if o.tipo == "matar" or o.tipo == "botin" or o.tipo == "recoger" then
		player:sendTextMessage(MESSAGE_STATUS, cp(("%s: %d/%d"):format(o.texto, s.prog[i], o.n)))
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(m.nombre .. ": " .. o.texto .. " (hecho)."))
	end
	if completa(player, m) then
		local destino = m.recibe:find("^tablon:") and ("al " .. quien(m.recibe):lower()) or ("con " .. quien(m.recibe))
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("%s: listo. Vuelve %s."):format(m.nombre, destino)))
	end
	Misiones.enviarEstado(player)
end

local function acreditar(player, nombre)
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			for i, o in ipairs(m.objetivos) do
				if o.monstruo == nombre and (o.tipo == "matar" or o.tipo == "botin" and math.random(100) <= (o.prob or 50)) then
					sumar(player, m, i, 1)
				end
			end
		end
	end
end

-- Canary llama a playerOnKill por cada jugador que hizo daño (y por todo el grupo si comparte experiencia). Aquí la
-- muerte cuenta además para los del grupo a 30 casillas en el mismo piso (el sanador que no pega), una vez por jugador.
local GRUPO_DIST = 30
local contados = {} -- [monsterId] = { [guid] = true }
local matar = EventCallback("MisionesAlMatar")
function matar.playerOnKill(player, monster)
	if not player or not monster or not monster:isMonster() or monster:getMaster() then
		return
	end
	local mid = monster:getId()
	local hechos = contados[mid]
	if not hechos then
		hechos = {}
		contados[mid] = hechos
		addEvent(function() contados[mid] = nil end, 1000)
	end
	local candidatos = { player }
	local party = player:getParty()
	if party then
		candidatos[#candidatos + 1] = party:getLeader()
		for _, p in ipairs(party:getMembers()) do
			candidatos[#candidatos + 1] = p
		end
	end
	local pos, nombre = monster:getPosition(), monster:getName()
	for _, p in ipairs(candidatos) do
		local g = p and p:getGuid()
		local pp = p and p:getPosition()
		if g and not hechos[g] and estado[g] and pp.z == pos.z and pp:getDistance(pos) <= GRUPO_DIST then
			hechos[g] = true
			acreditar(p, nombre)
		end
	end
end
matar:register()

local function dentro(pos, a)
	return pos.z == a[5] and pos.x >= a[1] and pos.x <= a[3] and pos.y >= a[2] and pos.y <= a[4]
end

-- ponytail: repaso de lugares cada 2 s; si hay muchos jugadores, pasar a un MoveEvent por zona.
local lugares = GlobalEvent("MisionesLugares")
function lugares.onThink(interval)
	for _, player in ipairs(Game.getPlayers()) do
		if estado[player:getGuid()] then
			local pos = player:getPosition()
			for _, m in ipairs(Misiones.LISTA) do
				if enCurso(player, m) then
					for i, o in ipairs(m.objetivos) do
						if o.tipo == "llegar" and actual(player, m, i) < 1 and dentro(pos, o.area) and (not o.si or o.si(player)) then
							sumar(player, m, i, 1)
						end
					end
				end
			end
		end
	end
	return true
end
lugares:interval(2000)
lugares:register()

-- Recoger: objetos del mundo (Misiones.NODOS en datos.lua: { clave, pos, item, verbo }). Todos los de una clave cuentan
-- para el mismo objetivo; cada jugador tiene su propia espera por objeto, así nadie le quita la planta a otro.
local AID_NODO = 46410
local ESPERA_NODO = 60 -- s hasta que el mismo objeto vuelve a servirle a ese jugador
local usados = {} -- [guid] = { [«x,y,z»] = os.time() }
local NODO_POR_POS = {}

local nodo = Action()
function nodo.onUse(player, item)
	local pos = item:getPosition()
	local clave = ("%d,%d,%d"):format(pos.x, pos.y, pos.z)
	local n = NODO_POR_POS[clave]
	if not n or not estado[player:getGuid()] then
		return false
	end
	local mision, obj
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			for i, o in ipairs(m.objetivos) do
				if o.tipo == "recoger" and o.objeto == n.clave and actual(player, m, i) < o.n then
					mision, obj = m, i
				end
			end
		end
	end
	if not mision then
		player:sendCancelMessage(cp("Ahora no te hace falta."))
		return true
	end
	local u = usados[player:getGuid()] or {}
	usados[player:getGuid()] = u
	if u[clave] and os.time() - u[clave] < (n.espera or ESPERA_NODO) then
		player:sendCancelMessage(cp("Aquí ya no queda nada. Prueba en otro sitio."))
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, cp(n.verbo or "Recogiendo"), 2000, function(p)
		if enCurso(p, mision) then
			u[clave] = os.time()
			pos:sendMagicEffect(CONST_ME_MAGIC_GREEN)
			sumar(p, mision, obj, 1)
		end
	end, { danio = true })
	return true
end
nodo:aid(AID_NODO)
nodo:register()

-- «recoger» desde otro script (objetos con su propia acción, p. ej. las campanas de boya de costa/niebla.lua, que además
-- despejan la niebla): suma 1 al objetivo «recoger» de esa clave si el jugador lo lleva. «lugar» («x,y,z») tiene su
-- espera por jugador (ESPERA_NODO o «espera»), así el mismo objeto no cuenta dos veces. Devuelve true si sumó.
function Misiones.recogerExterno(player, clave, lugar, espera)
	if not estado[player:getGuid()] then
		return false
	end
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			for i, o in ipairs(m.objetivos) do
				if o.tipo == "recoger" and o.objeto == clave and actual(player, m, i) < o.n then
					local u = usados[player:getGuid()] or {}
					usados[player:getGuid()] = u
					local k = clave .. "@" .. lugar
					if u[k] and os.time() - u[k] < (espera or ESPERA_NODO) then
						return false
					end
					u[k] = os.time()
					sumar(player, m, i, 1)
					return true
				end
			end
		end
	end
	return false
end

-- Para brillo.lua (marca de objetivos): qué necesita ahora el jugador. { rec = { [clave] = true } objetos de «recoger» sin
-- cumplir, lleg = { { area, si } } lugares de «llegar», caza = { [nombre] = true } monstruos de «matar»/«botin», traer =
-- { [id] = n } objetos de «traer» que aún le faltan, alguno = hay algo }. Se guarda hasta el siguiente enviarEstado.
function Misiones.necesidades(player)
	local g = player:getGuid()
	if not estado[g] then
		return nil
	end
	local nec = NECESIDADES[g]
	if nec then
		return nec
	end
	nec = { rec = {}, lleg = {}, caza = {}, traer = {}, alguno = false }
	for _, m in ipairs(Misiones.LISTA) do
		if enCurso(player, m) then
			for i, o in ipairs(m.objetivos) do
				if actual(player, m, i) < (o.n or 1) then
					if o.tipo == "recoger" then
						nec.rec[o.objeto] = true
					elseif o.tipo == "llegar" and o.area then
						nec.lleg[#nec.lleg + 1] = { o.area, o.si }
					elseif o.tipo == "matar" or o.tipo == "botin" then
						nec.caza[o.monstruo] = true
					elseif o.tipo == "traer" then
						nec.traer[o.item] = o.n
					end
					nec.alguno = true
				end
			end
		end
	end
	NECESIDADES[g] = nec
	return nec
end

-- ¿Ese nodo (clave «x,y,z») le sirve ahora al jugador? Falso mientras está en su espera de 60 s.
function Misiones.nodoServible(player, clave)
	local n = NODO_POR_POS[clave]
	local u = usados[player:getGuid()]
	return n ~= nil and not (u and u[clave] and os.time() - u[clave] < (n.espera or ESPERA_NODO))
end
Misiones.NODO_POR_POS = NODO_POR_POS

-- Eventos ---------------------------------------------------------------------------------------------------------------
local opcode = CreatureEvent("MisionesOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE or not estado[player:getGuid()] then
		return
	end
	local tipo, id, extra = buffer:sub(1, 1), buffer:sub(3):match("^([^|]*)|?(.*)$")
	local m = POR_ID[id]
	if tipo == "P" then
		Misiones.enviarEstado(player)
	elseif tipo == "N" then
        local npc = Creature(tonumber(id) or 0)
        if npc and npc:isNpc() and junto(player, npc:getName()) then
            Misiones.alSaludar(player, npc:getName())
        end
	elseif m and tipo == "V" then
        if enCurso(player, m) and junto(player, m.recibe) then
            ventana(player, m, completa(player, m) and "entregar" or "progreso")
        elseif disponible(player, m) and junto(player, m.da) then
            ventana(player, m, "ofrecer")
        end
    elseif m and tipo == "A" then
		aceptar(player, m)
	elseif m and tipo == "C" then
		completar(player, m, extra)
	elseif m and tipo == "X" then
		abandonar(player, m)
	end
end
opcode:register()

local entrar = CreatureEvent("MisionesLogin")
function entrar.onLogin(player)
	cargar(player)
	player:registerEvent("MisionesOpcode")
	addEvent(function(pid)
		local p = Player(pid)
		if p then
			Misiones.enviarEstado(p)
		end
	end, 1500, player:getId())
	return true
end
entrar:register()

local salir = CreatureEvent("MisionesLogout")
function salir.onLogout(player)
	estado[player:getGuid()] = nil
	NECESIDADES[player:getGuid()] = nil
	return true
end
salir:register()

-- Tablones: un objeto del mundo que da y recibe encargos.
local tablon = Action()
function tablon.onUse(player, item)
	for clave, t in pairs(Misiones.TABLONES) do
		if item:getActionId() == t.aid then
			Misiones.alSaludar(player, "tablon:" .. clave)
			return true
		end
	end
	return false
end
for _, t in pairs(Misiones.TABLONES) do
	tablon:aid(t.aid)
end
tablon:register()

-- Refuerzo de nodos (26-oct, «Arándanos del arroyo» se quedaba corta): cada jugador tiene su propia espera por objeto, así
-- que los nodos no compiten, pero hay que poder encontrar suficientes. Al arrancar: (1) los arbustos de arándanos que ya
-- trae el mapa junto al arroyo pasan a ser nodos (se veían iguales y no servían); (2) toda clave de «recoger» con nodos
-- en el mapa y n >= 2 se completa por script hasta REFUERZO × n (mínimo n + 3) con nodos nuevos en casillas libres a 2-6
-- casillas de los existentes (suelo, sin objetos encima, sin bloqueo, sin casa, sin cambio de piso). Sin tocar el mapa.
local sueloExterior = dofile("data-canary/scripts/otmmo/misiones/suelo_exterior.lua")
local REFUERZO = 2
local ADOPTAR = { arandano = 3699 } -- clave = objeto del mapa que también cuenta (dentro del recuadro de sus nodos + 8)
local ANILLO = {}
for r = 2, 6 do
	for dx = -r, r do
		for dy = -r, r do
			if math.max(math.abs(dx), math.abs(dy)) == r then
				ANILLO[#ANILLO + 1] = { dx, dy }
			end
		end
	end
end

local function libre(pos, ocupadas, soloExterior)
	if soloExterior and not sueloExterior(pos) then return false end
	local tile = Tile(pos)
	if not tile or not tile:getGround() or ocupadas[("%d,%d,%d"):format(pos.x, pos.y, pos.z)] then
		return false
	end
	if tile:getItemCount() > 1 or tile:getCreatureCount() > 0 or tile:hasFlag(TILESTATE_BLOCKSOLID) or tile:hasFlag(TILESTATE_HOUSE)
		or tile:hasFlag(TILESTATE_FLOORCHANGE) or tile:hasFlag(TILESTATE_TELEPORT) or tile:hasFlag(TILESTATE_PROTECTIONZONE) then
		return false
	end
	for dx = -1, 1 do -- ni pegado a otro nodo
		for dy = -1, 1 do
			if NODO_POR_POS[("%d,%d,%d"):format(pos.x + dx, pos.y + dy, pos.z)] then
				return false
			end
		end
	end
	return true
end

function Misiones.reforzarNodos()
	local pedido, por_clave = {}, {}
	for _, m in ipairs(Misiones.LISTA) do
		for _, o in ipairs(m.objetivos) do
			if o.tipo == "recoger" then
				pedido[o.objeto] = math.max(pedido[o.objeto] or 0, o.n or 1)
			end
		end
	end
	for _, n in ipairs(Misiones.NODOS or {}) do
		if NODO_POR_POS[("%d,%d,%d"):format(n.pos.x, n.pos.y, n.pos.z)] == n then
			por_clave[n.clave] = por_clave[n.clave] or {}
			table.insert(por_clave[n.clave], n)
		end
	end
	local ocupadas = {}
	for clave, lista_ in pairs(por_clave) do
		local item, adoptados, nuevos = lista_[1].item, 0, 0
		local id = ADOPTAR[clave]
		if id then
			local x1, y1, x2, y2, z = 1e9, 1e9, 0, 0, lista_[1].pos.z
			for _, n in ipairs(lista_) do
				x1, y1, x2, y2 = math.min(x1, n.pos.x), math.min(y1, n.pos.y), math.max(x2, n.pos.x), math.max(y2, n.pos.y)
			end
			for x = x1 - 8, x2 + 8 do
				for y = y1 - 8, y2 + 8 do
					local pos = Position(x, y, z)
					local tile = Tile(pos)
					local it = tile and tile:getItemById(id)
					if it and (clave ~= "arandano" or sueloExterior(pos)) and it:getActionId() == 0 and not NODO_POR_POS[("%d,%d,%d"):format(x, y, z)] then
						it:setActionId(AID_NODO)
						local n = { clave = clave, item = id, verbo = lista_[1].verbo, pos = pos, soloExterior = clave == "arandano" }
						NODO_POR_POS[("%d,%d,%d"):format(x, y, z)] = n
						Misiones.NODOS[#Misiones.NODOS + 1] = n
						table.insert(lista_, n)
						adoptados = adoptados + 1
					end
				end
			end
		end
		local n_pedido = pedido[clave] or 0
		local meta = n_pedido >= 2 and math.max(math.ceil(REFUERZO * n_pedido), n_pedido + 3) or 0
		local base = #lista_
		local i = 0
		while #lista_ < meta and i < #ANILLO * base do
			i = i + 1
			local a = lista_[(i - 1) % base + 1]
			local d = ANILLO[math.floor((i - 1) / base) + 1]
			local pos = Position(a.pos.x + d[1], a.pos.y + d[2], a.pos.z)
			if libre(pos, ocupadas, clave == "arandano") then
				local it = Game.createItem(item, 1, pos)
				if it then
					it:setActionId(AID_NODO)
					local n = { clave = clave, item = item, verbo = a.verbo, nombre = a.nombre, descripcion = a.descripcion, pos = pos, soloExterior = a.soloExterior }
					if n.nombre then
						it:setAttribute(ITEM_ATTRIBUTE_NAME, cp(n.nombre))
						if n.descripcion then
							it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(n.descripcion))
						end
					end
					NODO_POR_POS[("%d,%d,%d"):format(pos.x, pos.y, pos.z)] = n
					Misiones.NODOS[#Misiones.NODOS + 1] = n
					table.insert(lista_, n)
					nuevos = nuevos + 1
				end
			end
		end
		if #lista_ < meta then
			logger.warn("[Misiones] «{}»: pedido {}, solo {} de {} nodos (no hay más casillas libres cerca)", clave, n_pedido, #lista_, meta)
		end
	end
	Misiones.NODOS_LISTOS = true
end

local arranque = GlobalEvent("MisionesArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_misiones` (
		`player_id` INT NOT NULL, `mision` VARCHAR(32) NOT NULL,
		`estado` TINYINT NOT NULL DEFAULT 1, `progreso` VARCHAR(255) NOT NULL DEFAULT '', `fecha` INT NOT NULL DEFAULT 0,
		PRIMARY KEY (`player_id`, `mision`))]])
	for _, m in ipairs(Misiones.LISTA) do
		POR_ID[m.id] = m
	end
	for _, n in ipairs(Misiones.NODOS or {}) do
		local tile = Tile(n.pos)
		local it = tile and tile:getGround() and (not n.soloExterior or sueloExterior(n.pos)) and (tile:getItemById(n.item) or Game.createItem(n.item, 1, n.pos))
		if it then
			it:setActionId(AID_NODO)
			if n.nombre then -- nombre propio al mirarlo (si no, el de Tibia del objeto)
				it:setAttribute(ITEM_ATTRIBUTE_NAME, cp(n.nombre))
				if n.descripcion then
					it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(n.descripcion))
				end
			end
			NODO_POR_POS[("%d,%d,%d"):format(n.pos.x, n.pos.y, n.pos.z)] = n
		elseif tile and tile:getGround() then
			logger.warn("[Misiones] no se pudo poner el objeto «{}» en {}", n.clave, n.pos:toString())
		end -- sin casilla (área sin publicar, como las Tierras Altas): se omite en silencio
	end
	Misiones.reforzarNodos()
	for _, t in pairs(Misiones.TABLONES) do
		local tile = Tile(t.pos)
		local it = tile and (tile:getItemById(t.item) or Game.createItem(t.item, 1, t.pos))
		if it then
			it:setActionId(t.aid)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, cp(t.nombre:lower()))
			it:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "el")
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp("Encargos para quien quiera ganarse unas monedas. Úsalo para leerlos."))
		end
	end
	return true
end
arranque:register()

-- Administración (Admin Panel del cliente, game_admin; la llama server/scripts/admin.lua, que ya comprobó que el jugador
-- es admin: aquí NO se comprueban permisos). Todo sobre el propio personaje. Devuelve JSON en cp1252.
--   adminLista: [[id, nombre, zona, nivel, estado]] (estado 0 = no la tiene, 1 = en curso, 2 = entregada)
--   adminAccion: asignar | reiniciar | quitar | avanzar (i, +1) | cumplir (i, hasta el total) | marcar | entregar
local function estadoAdmin(player, id)
	local s = de(player, id)
	return s and (s.estado == 1 and 1 or 2) or 0
end

local function detalleAdmin(player, m)
	local d = { id = m.id, nombre = m.nombre, zona = m.zona or "", cadena = m.cadena or "", da = quien(m.da),
		recibe = quien(m.recibe), nivel = m.nivel or 1, previa = m.previa and POR_ID[m.previa] and POR_ID[m.previa].nombre or "",
		repetible = m.repetible or "", estado = estadoAdmin(player, m.id), objetivos = lista() }
	local curso = enCurso(player, m)
	for i, o in ipairs(m.objetivos) do
		d.objetivos[i] = { texto = o.texto, tipo = o.tipo, actual = curso and actual(player, m, i) or 0, total = o.n or 1 }
	end
	return d
end

-- Lleva un objetivo hasta «hasta» (o +1): «traer» da los objetos que faltan; el resto suma (alCumplir y avisos normales).
local function avanzarAdmin(player, m, i, hasta)
	local o = m.objetivos[i]
	if not o then
		return
	end
	local falta = (o.n or 1) - actual(player, m, i)
	local k = hasta and falta or math.min(1, falta)
	if k <= 0 then
		return
	end
	if o.tipo == "traer" then
		darObjeto(player, o.item, k)
	else
		sumar(player, m, i, k)
	end
end

function Misiones.adminLista(player)
	local t = lista()
	for _, m in ipairs(Misiones.LISTA) do
		t[#t + 1] = { m.id, m.nombre, m.zona or "", m.nivel or 1, estadoAdmin(player, m.id) }
	end
	return cp(json(t))
end

function Misiones.adminDetalle(player, id)
	local m = POR_ID[id]
	return m and cp(json(detalleAdmin(player, m)))
end

function Misiones.adminAccion(player, accion, id, i)
	local m, g = POR_ID[id], player:getGuid()
	if not m or not estado[g] then
		return nil
	end
	local s = de(player, id)
	if accion == "asignar" or accion == "reiniciar" then
		estado[g][id] = { estado = 1, prog = {}, fecha = s and s.fecha or 0 }
		guardar(player, id)
	elseif accion == "quitar" then
		estado[g][id] = nil
		guardar(player, id)
	elseif accion == "marcar" then
		estado[g][id] = { estado = 2, prog = {}, fecha = os.time() }
		guardar(player, id)
	elseif (accion == "avanzar" or accion == "cumplir") and enCurso(player, m) then
		avanzarAdmin(player, m, tonumber(i) or 0, accion == "cumplir")
	elseif accion == "entregar" then
		if not enCurso(player, m) then
			estado[g][id] = { estado = 1, prog = {}, fecha = s and s.fecha or 0 }
			guardar(player, id)
		end
		for n = 1, #m.objetivos do
			avanzarAdmin(player, m, n, true)
		end
		completar(player, m, nil, true)
	end
	Misiones.enviarEstado(player)
	return cp(json(detalleAdmin(player, m)))
end

