-- Logros con títulos y perfil de jugador (pedido del 22-oct: «un sistema de logros con títulos» y que mirar a alguien
-- abra una ventana con su aspecto, nombre, título, últimos logros y su equipo si quiere mostrarlo).
-- Logros conseguidos: tabla otmmo_logros (player_id, logro, fecha). Contadores, título elegido y «mostrar equipo»: kv del
-- jugador (scope «otmmo-logros»). Cliente: client/otclient/modules/game_logros, opcode extendido 118:
--   servidor → «L|{lista,puntos,titulo,titulos,equipo}» estado propio · «G|{id,nombre,texto,puntos,titulo}» conseguido ·
--              «F|{perfil}» perfil de otro jugador (o el propio) al mirarlo
--   cliente  → «P» pedir estado · «T|id» elegir título («T|» sin título) · «E|0/1» mostrar equipo · «V|nombre» ver perfil
-- Los demás sistemas avisan con Logros.evento(player, tipo, dato) (misiones, crafteo, talentos, buscador, monturas);
-- niveles, jefes, muerte y zonas se miran aquí.

Logros = Logros or {}

local OPCODE = 118

-- { id, nombre, texto, categoría, puntos, título (opcional), meta (para la barra de progreso de los contadores) }
Logros.LISTA = {
	{ "nivel10", "Primeros pasos", "Llega a nivel 10.", "Progreso", 10 },
	{ "nivel20", "Curtido", "Llega a nivel 20.", "Progreso", 10 },
	{ "nivel50", "Veterano", "Llega a nivel 50.", "Progreso", 20, "el Veterano" },
	{ "nivel100", "Leyenda de Vigilia", "Llega a nivel 100.", "Progreso", 50, "la Leyenda" },
	{ "muerte1", "Así se aprende", "Muere por primera vez.", "Progreso", 5 },
	{ "rama", "Un camino propio", "Elige la rama de tu clase.", "Progreso", 10 },
	{ "talentos", "Maestría", "Gasta todos tus puntos de talento a nivel 20 o más.", "Progreso", 10 },
	{ "mision1", "Alguien tenía que hacerlo", "Completa tu primera misión.", "Misiones", 5 },
	{ "faro", "El Último Faro", "Completa la cadena «El Último Faro».", "Misiones", 10 },
	{ "tuerto_cadena", "La sombra del Tuerto", "Completa la cadena «La sombra del Tuerto».", "Misiones", 15, "Matatuertos" },
	{ "misiones25", "Mano de obra", "Completa 25 misiones.", "Misiones", 10, nil, 25 },
	{ "misiones50", "Imprescindible", "Completa 50 misiones.", "Misiones", 20, "el Imprescindible", 50 },
	{ "varg", "Varg el Tuerto", "Derrota a Varg el Tuerto en su fortaleza.", "Jefes", 15 },
	{ "rey_hueco", "El Rey Hueco", "Derrota al Rey Hueco en la Cripta.", "Jefes", 15, "Rompehuesos" },
	{ "gorruk", "Rompehielos roto", "Derrota a Gorruk Rompehielos.", "Jefes", 20, "el Valiente" },
	{ "garra_blanca", "Garra Blanca", "Derrota a Garra Blanca, el oso de las cumbres.", "Jefes", 20, "Cazaosos" },
	-- Raids (5-nov): los da el jefe final a todo el grupo de la raid (RAID_JEFES, abajo), no solo a quien remata.
	{ "raid_farero", "La primera luz", "Derrota al Primer Farero en su raid.", "Jefes", 50, "el Farero" },
	{ "raid_escollera", "Rompeanclas", "Derrota al Ancla Rota en la Escollera de la Ciudadela del Faro Muerto.", "Jefes", 50, "Rompeanclas" },
	{ "buscador1", "Desconocidos", "Entra en una mazmorra con el buscador de grupo.", "Grupo", 10 },
	{ "buscador10", "Siempre en la cola", "Entra 10 veces en mazmorras con el buscador.", "Grupo", 15, nil, 10 },
	{ "aldea", "Camino del Molino", "Llega al Arrabal del Molino.", "Exploración", 5 },
	{ "bosque", "Bajo los árboles", "Entra en el Bosque del Tuerto.", "Exploración", 5 },
	{ "tierras_altas", "Más allá del derrumbe", "Llega a las Tierras Altas.", "Exploración", 10 },
	{ "mina", "Hondahierro", "Baja a la Mina de Hondahierro.", "Exploración", 10 },
	{ "crafteo1", "Manos a la obra", "Fabrica tu primer objeto.", "Oficios", 5 },
	{ "crafteo50", "Artesano", "Fabrica 50 objetos.", "Oficios", 15, "el Artesano", 50 },
	{ "montura", "A caballo", "Consigue tu primera montura.", "Monturas", 10 },
	{ "montura_rara", "Domador", "Doma una montura rara.", "Monturas", 30, "el Domador" },
}
local POR_ID = {}
for i, l in ipairs(Logros.LISTA) do
	POR_ID[l[1]] = { id = l[1], nombre = l[2], texto = l[3], cat = l[4], puntos = l[5], titulo = l[6], meta = l[7], orden = i }
end
-- contador de cada logro con meta
local CONTADOR = { misiones25 = "misiones", misiones50 = "misiones", buscador10 = "buscador", crafteo50 = "crafteo" }
local JEFES = { ["Varg el Tuerto"] = "varg", ["Rey Hueco"] = "rey_hueco", ["Gorruk Rompehielos"] = "gorruk",
	["Garra Blanca"] = "garra_blanca" }
local NIVELES = { [10] = "nivel10", [20] = "nivel20", [50] = "nivel50", [100] = "nivel100" }
-- zonas (cajas x0, y0, x1, y1 y pisos): las mismas que el mapa del cliente (game_mapa) y construir_tierras_altas.mts
local ZONAS = {
	{ "mina", 1580, 1100, 1700, 1240, 8, 10 },
	{ "tierras_altas", 1330, 1040, 1700, 1262, 7, 7 },
	{ "aldea", 1355, 1365, 1445, 1420, 7, 7 },
	{ "bosque", 1100, 1280, 1330, 1520, 7, 8 },
}

local conseguidos = {} -- [guid] = { [id] = fecha }

-- UTF-8 → cp1252 (el cliente pinta cp1252)
local function cp(s)
	return (tostring(s):gsub("[\192-\223][\128-\191]", function(c)
		local b1, b2 = c:byte(1, 2)
		local code = (b1 - 192) * 64 + (b2 - 128)
		return code < 256 and string.char(code) or "?"
	end):gsub("\226\128[\147\148]", "-"):gsub("\194\183", "\183"))
end

local function json(v)
	local t = type(v)
	if t == "table" then
		local partes = {}
		if v[1] ~= nil or (next(v) == nil and getmetatable(v) == "lista") then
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
	player:sendExtendedOpcode(OPCODE, tipo .. "|" .. cp(json(datos)))
end

local function kv(player)
	return player:kv():scoped("otmmo-logros")
end

local function contador(player, clave)
	return tonumber(kv(player):get("c-" .. clave) or 0) or 0
end

local function cargar(player)
	local e = {}
	local q = db.storeQuery(("SELECT `logro`, `fecha` FROM `otmmo_logros` WHERE `player_id` = %d"):format(player:getGuid()))
	if q then
		repeat
			e[Result.getString(q, "logro")] = Result.getNumber(q, "fecha")
		until not Result.next(q)
		Result.free(q)
	end
	conseguidos[player:getGuid()] = e
end

local function puntosDe(e)
	local n = 0
	for id in pairs(e) do
		n = n + (POR_ID[id] and POR_ID[id].puntos or 0)
	end
	return n
end

function Logros.titulo(player)
	local t = kv(player):get("titulo")
	local l = t and POR_ID[t]
	local e = conseguidos[player:getGuid()]
	return (l and l.titulo and e and e[t]) and l.titulo or nil
end

-- Títulos bajo el nombre: «N|id|título|gremio» (cp1252, sin JSON). El cliente lo pide con «Q|id,id» al ver aparecer a
-- jugadores; aquí se empuja además al cambiar el título o el gremio (Logros.difundir) y al entrar.
local function paqueteNombre(p)
	local g = p:getGuild()
	return "N|" .. p:getId() .. "|" .. cp(Logros.titulo(p) or "") .. "|" .. cp(g and g:getName() or "")
end

function Logros.difundir(player)
	local paq = paqueteNombre(player)
	player:sendExtendedOpcode(OPCODE, paq)
	for _, c in ipairs(Game.getSpectators(player:getPosition(), false, true, 12, 12, 10, 10) or {}) do
		if c:getId() ~= player:getId() then
			c:sendExtendedOpcode(OPCODE, paq)
		end
	end
end

function Logros.enviarEstado(player)
	local e = conseguidos[player:getGuid()] or {}
	local l = lista()
	for _, def in ipairs(Logros.LISTA) do
		local d = POR_ID[def[1]]
		local fila = { id = d.id, nombre = d.nombre, texto = d.texto, cat = d.cat, puntos = d.puntos, titulo = d.titulo or "",
			fecha = e[d.id] or 0 }
		if d.meta then
			fila.meta, fila.progreso = d.meta, math.min(d.meta, contador(player, CONTADOR[d.id]))
		end
		l[#l + 1] = fila
	end
	local titulos = lista()
	for _, def in ipairs(Logros.LISTA) do
		local d = POR_ID[def[1]]
		if d.titulo and e[d.id] then
			titulos[#titulos + 1] = { id = d.id, titulo = d.titulo }
		end
	end
	enviar(player, "L", { lista = l, puntos = puntosDe(e), titulo = kv(player):get("titulo") or "", titulos = titulos,
		equipo = kv(player):get("mostrar-equipo") == true })
end

function Logros.dar(player, id)
	local d = POR_ID[id]
	local e = conseguidos[player:getGuid()]
	if not d or not e or e[id] then
		return false
	end
	e[id] = os.time()
	db.query(("INSERT IGNORE INTO `otmmo_logros` (`player_id`, `logro`, `fecha`) VALUES (%d, %s, %d)")
		:format(player:getGuid(), db.escapeString(id), e[id]))
	enviar(player, "G", { id = id, nombre = d.nombre, texto = d.texto, puntos = d.puntos, titulo = d.titulo or "" })
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Logro conseguido: %s (+%d puntos)%s"):format(d.nombre, d.puntos,
		d.titulo and (". Título nuevo: «" .. d.titulo .. "»") or "")))
	Logros.enviarEstado(player)
	return true
end

local function sumar(player, clave, n)
	local v = contador(player, clave) + (n or 1)
	kv(player):set("c-" .. clave, v)
	for id, c in pairs(CONTADOR) do
		if c == clave and v >= POR_ID[id].meta then
			Logros.dar(player, id)
		end
	end
	return v
end

-- Avisos de otros sistemas (llamadas con «if Logros then»).
function Logros.evento(player, tipo, dato)
	if not player or not conseguidos[player:getGuid()] then
		return
	end
	if tipo == "mision" then
		Logros.dar(player, "mision1")
		sumar(player, "misiones")
		if dato == "faro4" then
			Logros.dar(player, "faro")
		elseif dato == "bosque5" then
			Logros.dar(player, "tuerto_cadena")
		end
	elseif tipo == "crafteo" then
		Logros.dar(player, "crafteo1")
		sumar(player, "crafteo")
	elseif tipo == "buscador" then
		Logros.dar(player, "buscador1")
		sumar(player, "buscador")
	elseif tipo == "rama" then
		Logros.dar(player, "rama")
	elseif tipo == "talentos" then
		if player:getLevel() >= 20 then
			Logros.dar(player, "talentos")
		end
	elseif tipo == "montura" then
		Logros.dar(player, "montura")
		if dato then
			Logros.dar(player, "montura_rara")
		end
	end
end

-- Perfil: lo que ve quien mira a alguien. El equipo solo si el mirado lo permite (o se mira a sí mismo).
local SLOTS = { CONST_SLOT_HEAD, CONST_SLOT_NECKLACE, CONST_SLOT_BACKPACK, CONST_SLOT_ARMOR, CONST_SLOT_RIGHT, CONST_SLOT_LEFT,
	CONST_SLOT_LEGS, CONST_SLOT_FEET, CONST_SLOT_RING, CONST_SLOT_AMMO }
local CLASES = { [1] = "Hechicero", [2] = "Druida", [3] = "Cazador", [4] = "Guardián", [11] = "Brujo", [12] = "Bardo", [13] = "Gunslinger" }

local function ramaDe(target)
	if not Talentos or not Talentos.RAMAS then
		return ""
	end
	local espec = Talentos.espec and Talentos.espec(target)
	if not espec then
		return ""
	end
	for _, rs in pairs(Talentos.RAMAS) do
		for _, r in ipairs(rs) do
			if r.id == espec then
				return r.nombre
			end
		end
	end
	return ""
end

function Logros.enviarPerfil(player, target)
	local e = conseguidos[target:getGuid()] or {}
	local ultimos = {}
	for id, f in pairs(e) do
		ultimos[#ultimos + 1] = { id = id, f = f }
	end
	table.sort(ultimos, function(a, b) return a.f > b.f end)
	local l = lista()
	for i = 1, math.min(5, #ultimos) do
		local d = POR_ID[ultimos[i].id]
		if d then
			l[#l + 1] = { nombre = d.nombre, texto = d.texto, puntos = d.puntos, fecha = ultimos[i].f }
		end
	end
	local o = target:getOutfit()
	local muestra = target:getId() == player:getId() or kv(target):get("mostrar-equipo") == true
	local equipo = lista()
	if muestra then
		for i, slot in ipairs(SLOTS) do
			local it = target:getSlotItem(slot)
			if it then
				equipo[#equipo + 1] = { slot = i, id = it:getId(), nombre = it:getName(), calidad = it:getTier() or 0 }
			end
		end
	end
	enviar(player, "F", {
		nombre = target:getName(), nivel = target:getLevel(), clase = CLASES[target:getVocation():getBaseId()] or "Aventurero",
		rama = ramaDe(target), titulo = Logros.titulo(target) or "", puntos = puntosDe(e), logros = l,
		total = (function() local n = 0 for _ in pairs(e) do n = n + 1 end return n end)(), de = #Logros.LISTA,
		mostrar = muestra, propio = target:getId() == player:getId(),
		atuendo = { o.lookType, o.lookHead, o.lookBody, o.lookLegs, o.lookFeet, o.lookAddons, o.lookMount or 0 },
		equipo = equipo, puntuacion = muestra and Equipo.puntuacion(target) or nil,
	})
end

-- Mirar a un jugador (eventcallbacks/player/on_look.lua): título en el texto y el perfil por el opcode.
function Logros.alMirar(player, target, texto)
	local t = Logros.titulo(target)
	if t then
		local quien = target:getId() == player:getId() and "yourself" or target:getName():gsub("%p", "%%%0")
		texto = texto:gsub("^(You see " .. quien .. ")", "%1, " .. cp(t), 1)
	end
	if conseguidos[target:getGuid()] then
		Logros.enviarPerfil(player, target)
	end
	return texto
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local op = CreatureEvent("LogrosOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE or not conseguidos[player:getGuid()] then
		return
	end
	local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
	if tipo == "P" then
		Logros.enviarEstado(player)
	elseif tipo == "Q" then
		local n = 0
		for id in resto:gmatch("%d+") do
			n = n + 1
			if n > 40 then
				break
			end
			local t = Player(tonumber(id))
			if t and t:getPosition():getDistance(player:getPosition()) <= 20 then
				player:sendExtendedOpcode(OPCODE, paqueteNombre(t))
			end
		end
	elseif tipo == "T" then
		local d = POR_ID[resto]
		if resto == "" then
			kv(player):remove("titulo")
		elseif d and d.titulo and conseguidos[player:getGuid()][resto] then
			kv(player):set("titulo", resto)
		else
			return
		end
		Logros.enviarEstado(player)
		Logros.difundir(player)
	elseif tipo == "E" then
		kv(player):set("mostrar-equipo", resto == "1")
		Logros.enviarEstado(player)
	elseif tipo == "V" then
		local t = Player(resto)
		if t and t:getPosition():getDistance(player:getPosition()) <= 15 then
			Logros.enviarPerfil(player, t)
		elseif resto == "" then
			Logros.enviarPerfil(player, player)
		end
	end
end
op:register()

local avance = CreatureEvent("LogrosAvance")
function avance.onAdvance(player, skill, oldLevel, newLevel)
	if skill == SKILL_LEVEL then
		for n, id in pairs(NIVELES) do
			if newLevel >= n then
				Logros.dar(player, id)
			end
		end
	end
	return true
end
avance:register()

local muerte = CreatureEvent("LogrosMuerte")
function muerte.onDeath(player)
	Logros.dar(player, "muerte1")
	return true
end
muerte:register()

local entrar = CreatureEvent("LogrosLogin")
function entrar.onLogin(player)
	cargar(player)
	player:registerEvent("LogrosOpcode")
	player:registerEvent("LogrosAvance")
	player:registerEvent("LogrosMuerte")
	addEvent(function(pid)
		local p = Player(pid)
		if p then
			for n, id in pairs(NIVELES) do -- personajes que ya tenían el nivel antes de existir los logros
				if p:getLevel() >= n then
					Logros.dar(p, id)
				end
			end
			Logros.enviarEstado(p)
			Logros.difundir(p)
		end
	end, 2000, player:getId())
	return true
end
entrar:register()

local salir = CreatureEvent("LogrosLogout")
function salir.onLogout(player)
	conseguidos[player:getGuid()] = nil
	return true
end
salir:register()

-- Jefes finales de raid: el logro (y su título) es para todos los jugadores que estén cerca del jefe al morir (la copia
-- de la raid es suya; 30 casillas cubren la sala), no solo para quien da el último golpe.
local RAID_JEFES = { ["El Primer Farero"] = "raid_farero", ["El Ancla Rota"] = "raid_escollera" }
local matar = EventCallback("LogrosAlMatar")
function matar.playerOnKill(player, monster)
	local id = monster and JEFES[monster:getName()]
	if id then
		Logros.dar(player, id)
	end
	local raid = monster and RAID_JEFES[monster:getName()]
	if raid then
		for _, p in ipairs(Game.getSpectators(monster:getPosition(), false, true, 30, 30, 30, 30)) do
			Logros.dar(p, raid)
		end
	end
end
matar:register()

-- ponytail: repaso de zonas cada 5 s; si hay muchos jugadores, pasar a zonas del mapa (onEnterZone).
local zonas = GlobalEvent("LogrosZonas")
function zonas.onThink(interval)
	for _, p in ipairs(Game.getPlayers()) do
		local e = conseguidos[p:getGuid()]
		if e then
			local pos = p:getPosition()
			for _, z in ipairs(ZONAS) do
				if not e[z[1]] and pos.x >= z[2] and pos.x <= z[4] and pos.y >= z[3] and pos.y <= z[5] and pos.z >= z[6] and pos.z <= z[7] then
					Logros.dar(p, z[1])
					break
				end
			end
		end
	end
	return true
end
zonas:interval(5000)
zonas:register()

local arranque = GlobalEvent("LogrosArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_logros` (`player_id` INT NOT NULL, `logro` VARCHAR(32) NOT NULL,
		`fecha` INT NOT NULL DEFAULT 0, PRIMARY KEY (`player_id`, `logro`))]])
	return true
end
arranque:register()

-- !logro id: SOLO PRUEBAS (Prueba Uno/Dos), quitar antes de abrir como !fortaleza y !montura.
local prueba = TalkAction("!logro")
function prueba.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if player:getName() ~= "Prueba Uno" and player:getName() ~= "Prueba Dos" then
		return false
	end
	Logros.dar(player, param)
	return true
end
prueba:groupType("normal")
prueba:separator(" ")
prueba:register()
