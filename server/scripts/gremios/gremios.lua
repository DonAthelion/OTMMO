-- Gremios, paso 1 «Base» (vault OT-MMO/gremios/plan-gremios.md): fundar con el Registrador de Gremios de la Ciudad Alta
-- (registrador.lua), rangos con permisos y la ventana G del cliente (client/otclient/modules/game_gremio).
-- Usa lo de Canary: tablas guilds, guild_ranks, guild_membership y guild_invites (las mismas que lee la web), el canal
-- de gremio del motor y Guild:setMotd para la carta. Lo propio va en dos tablas pequeñas: otmmo_gremio_rangos
-- (permisos y nombre con tildes de cada rango) y otmmo_gremios (texto de reclutamiento, lo edita la web).
--
-- Nombres de rango: el motor pone guild_ranks.name tal cual al mirar a un jugador («... Líder of the ...») y el cliente
-- pinta cp1252, así que ahí va el nombre sin tildes (G.sinTildes). El de verdad, con tildes, va en
-- otmmo_gremio_rangos.nombre: es el que ven la ventana G y la web. El motor tampoco relee los rangos de un gremio ya
-- cargado: un nombre cambiado se ve al mirar cuando el gremio se vuelve a cargar (nadie conectado, o al reiniciar).
--
-- Rangos (guild_ranks.level): 3 Líder, 2 Oficial, 1 Miembro, 0 Recluta. Los nombres se pueden cambiar; el nivel no.
-- Quien entra lo hace como Recluta. Solo se actúa sobre rangos por DEBAJO del propio.
-- Permisos (bits): 1 invitar, 2 expulsar, 4 editar rangos (nombres, permisos y cambiar el rango de otros), 8 carta.
-- El Líder los tiene todos y no se le pueden quitar.
--
-- Opcode extendido 142:
--   servidor → «G|gid^nombre^carta^fundado^miRango^misPermisos^lider|id^nombre^nivel^permisos~...|nombre^nivel^voc^rango^enLinea~...|invitado~...»
--              «N|gid^nombre^miembros^lider~...|coste^nivel»  sin gremio: invitaciones y requisitos para fundar
--              «M|texto»  aviso para la ventana          «S»  ya no estás en el gremio (el cliente cierra el canal)
--              «K»  acabas de entrar a un gremio (el cliente abre el canal de gremio)
--   cliente  → «P» pedir · «V|nombre» invitar · «Q|nombre» retirar invitación · «X|nombre» expulsar · «R|nombre^rango» rango
--              «E|rango^nombre^permisos» editar rango · «C|texto» carta · «A|gid» aceptar · «D|gid» rechazar · «L» salir
-- Todo el texto va en UTF-8 en la BD y en cp1252 hacia el cliente (como el resto de los scripts).
--
-- Trampa del motor: Canary solo carga un gremio en memoria al cargar a un personaje que pertenece a él (el inicio de
-- sesión o Game.getOfflinePlayer). Al fundar, los tres están conectados; se carga el gremio cargando una copia
-- desconectada del líder por su nombre con un espacio al final (la BD compara sin espacios finales, el mapa de nombres
-- en línea no). Si fallara, el gremio queda en la BD y se activa al volver a entrar.

Gremios = Gremios or {}
local G = Gremios

G.OPCODE = 142 -- 30-oct: el 140 es del Admin Panel (admin.lua)
G.NIVEL = 20 -- nivel del líder para fundar
G.COSTE = 5000 -- oro (mochila y banco), lo paga el líder al cerrar el acta
G.FIRMAS = 2 -- fundadores además del líder
G.ACTA_SEGUNDOS = 15 * 60
G.MAX_CARTA = 255 -- guilds.motd
G.MAX_RANGO = 20

G.INVITAR, G.EXPULSAR, G.RANGOS, G.CARTA = 1, 2, 4, 8
G.TODOS = 15
G.RANGOS_INICIALES = { -- nivel → nombre y permisos al fundar
	[3] = { "Líder", 15 },
	[2] = { "Oficial", 1 + 2 + 8 },
	[1] = { "Miembro", 0 },
	[0] = { "Recluta", 0 },
}

-- Texto ---------------------------------------------------------------------------------------------------------------
-- UTF-8 → cp1252 (Latin-1; lo demás se cambia por «?») y al revés.
function G.cp(s)
	s = tostring(s or "")
	return (s:gsub("[\194-\195][\128-\191]", function(c)
		local a, b = c:byte(1, 2)
		return string.char((a - 192) * 64 + (b - 128))
	end):gsub("[\196-\244][\128-\191]+", "?"))
end

function G.u8(s)
	s = tostring(s or "")
	return (s:gsub("[\128-\255]", function(c)
		local n = c:byte()
		if n < 160 then
			return ""
		end
		return string.char(192 + math.floor(n / 64), 128 + n % 64)
	end))
end

-- UTF-8 → ASCII para lo que el motor manda tal cual al cliente (guild_ranks.name): «Capitán» → «Capitan».
local TILDES = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
	["Á"] = "A", ["É"] = "E", ["Í"] = "I", ["Ó"] = "O", ["Ú"] = "U", ["Ü"] = "U", ["Ñ"] = "N" }
function G.sinTildes(s)
	return (tostring(s or ""):gsub("[\192-\244][\128-\191]+", function(c) return TILDES[c] or "" end))
end

-- Los separadores del protocolo y los saltos de línea fuera; espacios juntos en uno.
local function limpio(s)
	return (tostring(s or ""):gsub("[%^~|\r\n\t]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Permisos como bits sin depender de la biblioteca bit.
local function tiene(per, b)
	return math.floor((per or 0) / b) % 2 == 1
end

local function cruzar(a, b) -- bits que están en a Y en b (solo los 4 del gremio)
	local r = 0
	for _, x in ipairs({ 1, 2, 4, 8 }) do
		if tiene(a, x) and tiene(b, x) then
			r = r + x
		end
	end
	return r
end

local function q(s)
	return db.escapeString(s)
end

local function partir(s, sep)
	local t = {}
	for x in ((s or "") .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do
		t[#t + 1] = x
	end
	return t
end

-- Nombre de gremio: letras sin tilde y espacios, 4-24, la primera en mayúscula. Sin tildes porque el motor manda el
-- nombre tal cual (canal de gremio, «mirar»): con UTF-8 en la BD saldría roto en el cliente.
function G.validarNombre(nombre)
	nombre = limpio(nombre)
	if #nombre < 4 or #nombre > 24 then
		return nil, "El nombre debe tener entre 4 y 24 letras."
	end
	if nombre:find("[^A-Za-z ]") then
		return nil, "Solo letras sin tilde y espacios: el nombre se ve en el canal y en todo el reino."
	end
	nombre = nombre:sub(1, 1):upper() .. nombre:sub(2)
	return nombre
end

-- BD -----------------------------------------------------------------------------------------------------------------
local function cursor(sql, cb)
	local r = db.storeQuery(sql)
	if not r then
		return
	end
	repeat
		cb(r)
	until not Result.next(r)
	Result.free(r)
end

local function uno(sql, cb)
	local r = db.storeQuery(sql)
	if not r then
		return nil
	end
	local v = cb(r)
	Result.free(r)
	return v
end

-- { gid, rango, nivel } del jugador (por guid) o nil
function G.miembro(guid)
	return uno("SELECT m.guild_id, m.rank_id, r.level FROM guild_membership m JOIN guild_ranks r ON r.id = m.rank_id WHERE m.player_id = " .. guid,
		function(r)
			return { gid = Result.getNumber(r, "guild_id"), rango = Result.getNumber(r, "rank_id"), nivel = Result.getNumber(r, "level") }
		end)
end

function G.rangos(gid)
	local l = {}
	cursor("SELECT r.id, r.name, r.level, p.permisos, p.nombre FROM guild_ranks r LEFT JOIN otmmo_gremio_rangos p ON p.rank_id = r.id WHERE r.guild_id = "
		.. gid .. " ORDER BY r.level DESC, r.id", function(r)
		local nivel = Result.getNumber(r, "level")
		local per = Result.getNumber(r, "permisos")
		if nivel >= 3 then
			per = G.TODOS
		elseif not Result.getString(r, "permisos") or Result.getString(r, "permisos") == "" then
			per = (G.RANGOS_INICIALES[nivel] or { "", 0 })[2]
		end
		local nombre = Result.getString(r, "nombre")
		if not nombre or nombre == "" then
			nombre = Result.getString(r, "name")
		end
		l[#l + 1] = { id = Result.getNumber(r, "id"), nombre = nombre, nivel = nivel, permisos = per }
	end)
	return l
end

local function rangoPorNivel(gid, nivel)
	for _, r in ipairs(G.rangos(gid)) do
		if r.nivel == nivel then
			return r
		end
	end
end

local function rangoPorId(gid, id)
	for _, r in ipairs(G.rangos(gid)) do
		if r.id == id then
			return r
		end
	end
end

function G.permisos(guid)
	local m = G.miembro(guid)
	if not m then
		return nil
	end
	local r = rangoPorId(m.gid, m.rango)
	m.permisos = r and r.permisos or 0
	return m
end

function G.gremio(gid)
	return uno("SELECT g.id, g.name, g.motd, g.creationdata, g.ownerid, p.name AS lider FROM guilds g LEFT JOIN players p ON p.id = g.ownerid WHERE g.id = " .. gid,
		function(r)
			return { id = gid, nombre = Result.getString(r, "name"), carta = Result.getString(r, "motd"), fundado = Result.getNumber(r, "creationdata"),
				dueno = Result.getNumber(r, "ownerid"), lider = Result.getString(r, "lider") or "" }
		end)
end

-- Personaje por nombre (aunque esté desconectado): { guid, nombre, cuenta } o nil
local function personaje(nombre)
	nombre = limpio(nombre)
	if nombre == "" then
		return nil
	end
	return uno("SELECT id, name, account_id FROM players WHERE name = " .. q(G.u8(nombre)) .. " AND deletion = 0", function(r)
		return { guid = Result.getNumber(r, "id"), nombre = Result.getString(r, "name"), cuenta = Result.getNumber(r, "account_id") }
	end)
end

local function miembrosDe(gid)
	local l = {}
	cursor("SELECT p.id, p.name, p.level, p.vocation, m.rank_id FROM guild_membership m JOIN players p ON p.id = m.player_id WHERE m.guild_id = " .. gid,
		function(r)
			l[#l + 1] = { guid = Result.getNumber(r, "id"), nombre = Result.getString(r, "name"), nivel = Result.getNumber(r, "level"),
				voc = Result.getNumber(r, "vocation"), rango = Result.getNumber(r, "rank_id") }
		end)
	return l
end

-- Gremio en memoria del motor (ver la trampa arriba). nil si no se pudo.
function G.cargar(gid)
	local g = Guild(gid)
	if g then
		return g
	end
	for _, m in ipairs(miembrosDe(gid)) do
		if not Player(m.nombre) then -- uno desconectado: cargarlo carga el gremio
			Game.getOfflinePlayer(m.guid)
			g = Guild(gid)
			if g then
				return g
			end
		end
	end
	local gr = G.gremio(gid)
	local lider = gr and uno("SELECT name FROM players WHERE id = " .. gr.dueno, function(r) return Result.getString(r, "name") end)
	if lider then
		Game.getOfflinePlayer(lider .. " ") -- todos conectados (al fundar): copia desconectada del líder
		g = Guild(gid)
	end
	if not g then
		logger.warn("[Gremios] el gremio {} no se pudo cargar en memoria: se activará al volver a entrar", gid)
	end
	return g
end

-- Envío ---------------------------------------------------------------------------------------------------------------
local function enviar(player, texto)
	player:sendExtendedOpcode(G.OPCODE, texto)
end

function G.aviso(player, texto)
	enviar(player, "M|" .. G.cp(texto))
end

function G.enviar(player)
	local m = G.permisos(player:getGuid())
	if not m then
		local l = {}
		cursor("SELECT g.id, g.name, p.name AS lider, (SELECT COUNT(*) FROM guild_membership x WHERE x.guild_id = g.id) AS n FROM guild_invites i"
			.. " JOIN guilds g ON g.id = i.guild_id LEFT JOIN players p ON p.id = g.ownerid WHERE i.player_id = " .. player:getGuid() .. " ORDER BY i.date DESC",
			function(r)
				l[#l + 1] = table.concat({ Result.getNumber(r, "id"), G.cp(Result.getString(r, "name")), Result.getNumber(r, "n"), G.cp(Result.getString(r, "lider") or "") }, "^")
			end)
		enviar(player, "N|" .. table.concat(l, "~") .. "|" .. G.COSTE .. "^" .. G.NIVEL)
		return
	end
	local g = G.gremio(m.gid)
	if not g then
		return
	end
	local rs = {}
	for _, r in ipairs(G.rangos(m.gid)) do
		rs[#rs + 1] = table.concat({ r.id, G.cp(r.nombre), r.nivel, r.permisos }, "^")
	end
	local ms = {}
	for _, x in ipairs(miembrosDe(m.gid)) do
		local p = Player(x.nombre)
		ms[#ms + 1] = table.concat({ G.cp(x.nombre), p and p:getLevel() or x.nivel, p and p:getVocation():getId() or x.voc, x.rango, p and 1 or 0 }, "^")
	end
	local inv = {}
	cursor("SELECT p.name FROM guild_invites i JOIN players p ON p.id = i.player_id WHERE i.guild_id = " .. m.gid .. " ORDER BY i.date", function(r)
		inv[#inv + 1] = G.cp(Result.getString(r, "name"))
	end)
	enviar(player, "G|" .. table.concat({ g.id, G.cp(g.nombre), G.cp(limpio(g.carta)), g.fundado, m.rango, m.permisos, G.cp(g.lider) }, "^")
		.. "|" .. table.concat(rs, "~") .. "|" .. table.concat(ms, "~") .. "|" .. table.concat(inv, "~"))
end

-- A todos los miembros conectados (y a quien se le pase aparte).
function G.refrescar(gid, ...)
	for _, x in ipairs(miembrosDe(gid)) do
		local p = Player(x.nombre)
		if p then
			G.enviar(p)
		end
	end
	for _, p in ipairs({ ... }) do
		if p then
			G.enviar(p)
		end
	end
end

local function avisarGremio(gid, texto, menos)
	for _, x in ipairs(miembrosDe(gid)) do
		local p = Player(x.nombre)
		if p and p:getGuid() ~= menos then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp(texto))
		end
	end
end

-- Quitar a un jugador conectado del gremio del motor. El canal se cierra antes desde el cliente («S»): si el motor le
-- quita el gremio primero, ya no encuentra el canal para sacarlo y seguiría recibiendo los mensajes hasta reconectar.
local function soltar(nombre)
	local p = Player(nombre)
	if not p then
		return
	end
	enviar(p, "S")
	addEvent(function(pid)
		local x = Player(pid)
		if x and not G.miembro(x:getGuid()) then
			x:setGuild(nil)
			G.enviar(x)
			if Logros and Logros.difundir then Logros.difundir(x) end
		end
	end, 1200, p:getId())
end

-- Meter a un jugador conectado en el gremio del motor con su rango.
local function enganchar(player, gid, nivel)
	local g = G.cargar(gid)
	if not g then
		return false
	end
	player:setGuild(g)
	player:setGuildLevel(nivel)
	local gr = G.gremio(gid)
	if gr then
		g:setMotd(G.cp(limpio(gr.carta)))
	end
	enviar(player, "K")
	if Logros and Logros.difundir then Logros.difundir(player) end
	return true
end

-- Fundar ------------------------------------------------------------------------------------------------------------
-- Crea el gremio con el líder y los fundadores (Oficiales). lider y fundadores: objetos Player conectados.
function G.fundar(lider, nombre, fundadores)
	if uno("SELECT id FROM guilds WHERE name = " .. q(nombre) .. " OR ownerid = " .. lider:getGuid(), function() return true end) then
		return nil -- nombre ya registrado (o el líder ya es dueño de otro): el INSERT fallaría por las claves únicas
	end
	db.query("INSERT INTO guilds (name, ownerid, creationdata, motd) VALUES (" .. q(nombre) .. ", " .. lider:getGuid() .. ", " .. os.time() .. ", '')")
	-- por nombre Y dueño: así nunca se mete a los fundadores en el gremio de otro
	local gid = uno("SELECT id FROM guilds WHERE name = " .. q(nombre) .. " AND ownerid = " .. lider:getGuid(), function(r) return Result.getNumber(r, "id") end)
	if not gid then
		return nil
	end
	-- el disparador oncreate_guilds de Canary crea 3 rangos en inglés (niveles 3, 2, 1): se renombran y se añade el 0
	for nivel, d in pairs(G.RANGOS_INICIALES) do
		local id = uno("SELECT id FROM guild_ranks WHERE guild_id = " .. gid .. " AND level = " .. nivel, function(r) return Result.getNumber(r, "id") end)
		if id then
			db.query("UPDATE guild_ranks SET name = " .. q(G.sinTildes(d[1])) .. " WHERE id = " .. id)
		else
			db.query("INSERT INTO guild_ranks (guild_id, name, level) VALUES (" .. gid .. ", " .. q(G.sinTildes(d[1])) .. ", " .. nivel .. ")")
			id = uno("SELECT id FROM guild_ranks WHERE guild_id = " .. gid .. " AND level = " .. nivel, function(r) return Result.getNumber(r, "id") end)
		end
		db.query("REPLACE INTO otmmo_gremio_rangos (rank_id, permisos, nombre) VALUES (" .. id .. ", " .. d[2] .. ", " .. q(d[1]) .. ")")
	end
	db.query("INSERT IGNORE INTO otmmo_gremios (guild_id) VALUES (" .. gid .. ")")
	local function alta(p, nivel)
		local r = rangoPorNivel(gid, nivel)
		db.query("DELETE FROM guild_invites WHERE player_id = " .. p:getGuid())
		db.query("INSERT INTO guild_membership (player_id, guild_id, rank_id) VALUES (" .. p:getGuid() .. ", " .. gid .. ", " .. r.id .. ")")
	end
	alta(lider, 3)
	for _, f in ipairs(fundadores) do
		alta(f, 2)
	end
	enganchar(lider, gid, 3)
	for _, f in ipairs(fundadores) do
		enganchar(f, gid, 2)
	end
	logger.info("[Gremios] fundado «{}» ({}) por {}", nombre, gid, lider:getName())
	G.refrescar(gid)
	return gid
end

-- Acciones de la ventana -------------------------------------------------------------------------------------------
local A = {}

function A.V(player, m, arg) -- invitar
	if not tiene(m.permisos, G.INVITAR) then
		return "Tu rango no puede invitar."
	end
	local t = personaje(arg)
	if not t then
		return "No hay ningún personaje llamado «" .. G.u8(limpio(arg)) .. "»."
	end
	if G.miembro(t.guid) then
		return t.nombre .. " ya pertenece a un gremio."
	end
	if uno("SELECT 1 AS x FROM guild_invites WHERE player_id = " .. t.guid .. " AND guild_id = " .. m.gid, function() return true end) then
		return t.nombre .. " ya tiene tu invitación."
	end
	db.query("INSERT INTO guild_invites (player_id, guild_id, date) VALUES (" .. t.guid .. ", " .. m.gid .. ", " .. os.time() .. ")")
	local g = G.gremio(m.gid)
	local p = Player(t.nombre)
	if p then
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp(player:getName() .. " te invita al gremio «" .. g.nombre .. "». Pulsa G para responder."))
		G.enviar(p)
		if Consejos and Consejos.aviso then Consejos.aviso(p, "gremio") end -- consejo del tutorial (consejos.lua)
	end
	G.refrescar(m.gid)
	return nil, "Invitación enviada a " .. t.nombre .. "."
end

function A.Q(player, m, arg) -- retirar invitación
	if not tiene(m.permisos, G.INVITAR) then
		return "Tu rango no puede invitar."
	end
	local t = personaje(arg)
	if not t then
		return "No hay ningún personaje con ese nombre."
	end
	db.query("DELETE FROM guild_invites WHERE player_id = " .. t.guid .. " AND guild_id = " .. m.gid)
	local p = Player(t.nombre)
	if p then
		G.enviar(p)
	end
	G.refrescar(m.gid)
	return nil, "Invitación a " .. t.nombre .. " retirada."
end

function A.X(player, m, arg) -- expulsar
	if not tiene(m.permisos, G.EXPULSAR) then
		return "Tu rango no puede expulsar."
	end
	local t = personaje(arg)
	local tm = t and G.miembro(t.guid)
	if not tm or tm.gid ~= m.gid then
		return "Ese personaje no es de tu gremio."
	end
	if tm.nivel >= m.nivel then
		return "Solo puedes expulsar a rangos por debajo del tuyo."
	end
	db.query("DELETE FROM guild_membership WHERE player_id = " .. t.guid)
	local g = G.gremio(m.gid)
	local p = Player(t.nombre)
	if p then
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp("Te han expulsado del gremio «" .. g.nombre .. "»."))
	end
	soltar(t.nombre)
	avisarGremio(m.gid, t.nombre .. " ya no pertenece al gremio.", nil)
	G.refrescar(m.gid)
	return nil, t.nombre .. " ha sido expulsado."
end

function A.R(player, m, arg) -- cambiar rango
	local a = partir(arg, "^")
	local t = personaje(a[1])
	local tm = t and G.miembro(t.guid)
	local r = rangoPorId(m.gid, tonumber(a[2]) or 0)
	if not tm or tm.gid ~= m.gid or not r then
		return "Ese personaje no es de tu gremio."
	end
	if t.guid == player:getGuid() then
		return "No puedes cambiar tu propio rango."
	end
	if r.nivel == 3 then -- ceder el liderazgo: solo el líder, y él pasa a Oficial
		if m.nivel ~= 3 then
			return "Solo el líder puede ceder el liderazgo."
		end
		local oficial = rangoPorNivel(m.gid, 2)
		db.query("UPDATE guild_membership SET rank_id = " .. r.id .. " WHERE player_id = " .. t.guid)
		db.query("UPDATE guild_membership SET rank_id = " .. oficial.id .. " WHERE player_id = " .. player:getGuid())
		db.query("UPDATE guilds SET ownerid = " .. t.guid .. " WHERE id = " .. m.gid)
		player:setGuildLevel(2)
		local p = Player(t.nombre)
		if p then
			p:setGuildLevel(3)
		end
		avisarGremio(m.gid, t.nombre .. " es el nuevo líder del gremio.", nil)
		G.refrescar(m.gid)
		return nil, "Has cedido el liderazgo a " .. t.nombre .. "."
	end
	if not tiene(m.permisos, G.RANGOS) then
		return "Tu rango no puede cambiar rangos."
	end
	if tm.nivel >= m.nivel or r.nivel >= m.nivel then
		return "Solo puedes mover a otros entre rangos por debajo del tuyo."
	end
	db.query("UPDATE guild_membership SET rank_id = " .. r.id .. " WHERE player_id = " .. t.guid)
	local p = Player(t.nombre)
	if p then
		p:setGuildLevel(r.nivel)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp("Ahora eres " .. r.nombre .. " de tu gremio."))
	end
	G.refrescar(m.gid)
	return nil, t.nombre .. " ahora es " .. r.nombre .. "."
end

function A.E(player, m, arg) -- editar rango: nombre y permisos
	if not tiene(m.permisos, G.RANGOS) then
		return "Tu rango no puede editar rangos."
	end
	local a = partir(arg, "^")
	local r = rangoPorId(m.gid, tonumber(a[1]) or 0)
	if not r then
		return "Ese rango no existe."
	end
	if r.nivel >= m.nivel then
		return "Solo puedes editar rangos por debajo del tuyo."
	end
	local nombre = G.u8(limpio(a[2]))
	if nombre == "" or #nombre > G.MAX_RANGO * 2 or #limpio(a[2]) > G.MAX_RANGO then
		return "El nombre del rango debe tener entre 1 y " .. G.MAX_RANGO .. " letras."
	end
	if limpio(a[2]):find("[^%a\192-\255 ]") then
		return "El nombre del rango solo lleva letras y espacios."
	end
	for _, o in ipairs(G.rangos(m.gid)) do
		if o.id ~= r.id and o.nombre:lower() == nombre:lower() then
			return "Ya hay un rango con ese nombre."
		end
	end
	-- nadie da permisos que no tiene
	local per = cruzar(tonumber(a[3]) or 0, m.permisos)
	db.query("UPDATE guild_ranks SET name = " .. q(G.sinTildes(nombre)) .. " WHERE id = " .. r.id)
	db.query("REPLACE INTO otmmo_gremio_rangos (rank_id, permisos, nombre) VALUES (" .. r.id .. ", " .. per .. ", " .. q(nombre) .. ")")
	G.refrescar(m.gid)
	return nil, "Rango «" .. nombre .. "» guardado."
end

function A.C(player, m, arg) -- carta
	if not tiene(m.permisos, G.CARTA) then
		return "Tu rango no puede escribir la carta."
	end
	local texto = limpio(arg)
	if #texto > G.MAX_CARTA then
		return "La carta admite " .. G.MAX_CARTA .. " caracteres como máximo."
	end
	local u = G.u8(texto)
	if #u > G.MAX_CARTA then -- tildes: 2 bytes en UTF-8
		return "La carta es demasiado larga."
	end
	db.query("UPDATE guilds SET motd = " .. q(u) .. " WHERE id = " .. m.gid)
	local g = Guild(m.gid)
	if g then
		g:setMotd(texto)
	end
	avisarGremio(m.gid, player:getName() .. " ha actualizado la carta del gremio.", player:getGuid())
	G.refrescar(m.gid)
	return nil, "Carta guardada."
end

function A.L(player, m) -- salir
	local g = G.gremio(m.gid)
	local n = #miembrosDe(m.gid)
	if m.nivel == 3 and n > 1 then
		return "Cede el liderazgo a otro miembro antes de salir."
	end
	db.query("DELETE FROM guild_membership WHERE player_id = " .. player:getGuid())
	soltar(player:getName())
	if n <= 1 then -- el último: el gremio se disuelve (cascada a rangos, invitaciones y tablas propias)
		db.query("DELETE FROM guilds WHERE id = " .. m.gid)
		logger.info("[Gremios] disuelto «{}» ({})", g.nombre, m.gid)
		return nil, "Has disuelto el gremio «" .. g.nombre .. "»."
	end
	avisarGremio(m.gid, player:getName() .. " ha dejado el gremio.", nil)
	G.refrescar(m.gid)
	return nil, "Has dejado el gremio «" .. g.nombre .. "»."
end

-- Sin gremio: aceptar o rechazar una invitación
local function responder(player, tipo, gid)
	if G.miembro(player:getGuid()) then
		return "Ya perteneces a un gremio."
	end
	local inv = uno("SELECT 1 AS x FROM guild_invites WHERE player_id = " .. player:getGuid() .. " AND guild_id = " .. gid, function() return true end)
	local g = G.gremio(gid)
	if not inv or not g then
		G.enviar(player)
		return "Esa invitación ya no está."
	end
	if tipo == "D" then
		db.query("DELETE FROM guild_invites WHERE player_id = " .. player:getGuid() .. " AND guild_id = " .. gid)
		G.enviar(player)
		G.refrescar(gid)
		return nil, "Invitación de «" .. g.nombre .. "» rechazada."
	end
	local r = rangoPorNivel(gid, 0) or rangoPorNivel(gid, 1)
	db.query("DELETE FROM guild_invites WHERE player_id = " .. player:getGuid())
	db.query("INSERT INTO guild_membership (player_id, guild_id, rank_id) VALUES (" .. player:getGuid() .. ", " .. gid .. ", " .. r.id .. ")")
	if not enganchar(player, gid, r.nivel) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp("El canal del gremio se activará la próxima vez que entres al juego."))
	end
	avisarGremio(gid, player:getName() .. " se ha unido al gremio.", player:getGuid())
	G.refrescar(gid)
	return nil, "Bienvenido a «" .. g.nombre .. "»."
end

-- Eventos ------------------------------------------------------------------------------------------------------------
local op = CreatureEvent("GremiosOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= G.OPCODE then
		return
	end
	local tipo, arg = buffer:sub(1, 1), buffer:sub(3)
	if tipo == "P" then
		return G.enviar(player)
	end
	local err, ok
	if tipo == "A" or tipo == "D" then
		err, ok = responder(player, tipo, tonumber(arg) or 0)
	else
		local m = G.permisos(player:getGuid())
		if not m then
			G.enviar(player)
			return
		end
		if A[tipo] then
			err, ok = A[tipo](player, m, arg)
		end
	end
	if err or ok then
		G.aviso(player, err or ok)
	end
end
op:register()

local entrar = CreatureEvent("GremiosLogin")
function entrar.onLogin(player)
	player:registerEvent("GremiosOpcode")
	local m = G.miembro(player:getGuid())
	local g = player:getGuild()
	if m and g then -- la carta: el motor no lee guilds.motd de la BD
		local gr = G.gremio(m.gid)
		if gr then
			g:setMotd(G.cp(limpio(gr.carta)))
		end
		addEvent(G.refrescar, 1000, m.gid) -- «en línea» en la ventana de los demás
	elseif not m then
		local n = uno("SELECT COUNT(*) AS n FROM guild_invites WHERE player_id = " .. player:getGuid(), function(r) return Result.getNumber(r, "n") end) or 0
		if n > 0 then
			addEvent(function(pid)
				local p = Player(pid)
				if p and not (BolaCristal and BolaCristal.vuelve and BolaCristal.vuelve(p)) then -- vuelve de mirar: sin repetir
					p:sendTextMessage(MESSAGE_EVENT_ADVANCE, G.cp(n == 1 and "Tienes una invitación de gremio. Pulsa G para verla."
						or ("Tienes " .. n .. " invitaciones de gremio. Pulsa G para verlas.")))
				end
			end, 3000, player:getId())
		end
	end
	return true
end
entrar:register()

local salir = CreatureEvent("GremiosLogout")
function salir.onLogout(player)
	local m = G.miembro(player:getGuid())
	if m then
		addEvent(G.refrescar, 1000, m.gid) -- ya desconectado: Player(nombre) da nil
	end
	return true
end
salir:register()

local arranque = GlobalEvent("GremiosArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_gremio_rangos` (`rank_id` INT NOT NULL, `permisos` INT NOT NULL DEFAULT 0,
		`nombre` VARCHAR(40) NOT NULL DEFAULT '',
		PRIMARY KEY (`rank_id`), CONSTRAINT `otmmo_gremio_rangos_fk` FOREIGN KEY (`rank_id`) REFERENCES `guild_ranks` (`id`) ON DELETE CASCADE)]])
	db.query("ALTER TABLE `otmmo_gremio_rangos` ADD COLUMN IF NOT EXISTS `nombre` VARCHAR(40) NOT NULL DEFAULT ''") -- tablas de antes del 28-oct
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_gremios` (`guild_id` INT NOT NULL, `reclutamiento` VARCHAR(600) NOT NULL DEFAULT '',
		`reclutando` TINYINT NOT NULL DEFAULT 0, PRIMARY KEY (`guild_id`),
		CONSTRAINT `otmmo_gremios_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE)]])
	return true
end
arranque:register()
