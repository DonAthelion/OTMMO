-- Ventana «Mi casa» del cliente (client/otclient/modules/game_casa). Opcode extendido 176, texto «X|a^b».
-- Va aparte de casas.lua (alquiler, subastas y «!casa», que siguen igual) y usa su tabla global Casas (C.porId,
-- C.desalojar, C.MARGEN_IMPAGO). Este archivo se carga DESPUÉS de casas.lua (orden alfabético: «casas» < «ventana»).
--
-- La casa de la ventana es la del jugador (dueño) o aquella en la que es subinquilino. TODO se valida aquí con las reglas
-- del motor (House:canEditAccessList, House:kickPlayer); el cliente solo pide.
--   · invitados: dueño y subinquilinos.   · subinquilinos y puertas: solo el dueño (canEditAccessList del motor).
--   · echar: dueño y subinquilinos (como el hechizo «aleta grav» de Canary), y el motor no deja echar a alguien de más
--     rango (un subinquilino no echa al dueño).   · dejar la casa: solo el dueño, con la confirmación de la ventana.
--
-- Cómo trata Canary 3.6.1 las puertas (src/map/house/house.cpp, Door::canUse y HouseTile::queryAdd; probado en el arnés):
--   · PASAR por las casillas de la casa depende SOLO de la lista de invitados/subinquilinos (House::isInvited): quien no
--     está en ellas no entra ni con la puerta abierta (el motor lo devuelve a la entrada).
--   · ABRIR o CERRAR una puerta de la casa (usarla) lo puede el dueño, sus subinquilinos y quien esté en la lista de esa
--     puerta. Un invitado que no está en la lista de la puerta NO la abre, ni desde dentro (para salir se la abre otro, o
--     lo echan, que lo deja en la entrada). Lista de puerta VACÍA = solo dueño y subinquilinos; «*» = cualquiera.
--   Así que los tres estados de la ventana son:
--     abierta  -> lista «*»: cualquiera la abre o la cierra, pero solo entran los de la casa (invitados, subinquilinos,
--                 dueño). Un extraño puede abrirla y asomarse, no pasar.
--     cerrada  -> lista vacía: solo el dueño y los subinquilinos la abren; los invitados solo pasan si la dejan abierta.
--     propia   -> nombres / @Gremio: esos la abren (además de dueño y subinquilinos). Para pasar dentro siguen haciendo falta
--                 en invitados.
--   Las listas del motor solo guardan letras sin tilde, espacios, ' * @ # y saltos de línea (AccessList::parseList); como
--   mucho 100 líneas. «@Gremio» = todo el gremio (sus rangos de AHORA: un rango creado después no entra hasta reiniciar).
--
-- Cliente -> servidor
--   H|                     estado completo (C, L×2, P×puertas, Y)    W|            solo quién está dentro (Y)
--   A|lista^Nombre         añadir (lista: i invitados, s subinquilinos, número = puerta)
--   Q|lista^línea          quitar esa línea          G|lista        añadir «@MiGremio»
--   M|puerta^modo          abierta | cerrada | propia
--   E|Nombre               echar de la casa          X|idCasa       dejar la casa (ya confirmado en la ventana)
-- Servidor -> cliente
--   N|texto                no tienes casa que gestionar (la ventana lo enseña)
--   C|id^nombre^ciudad^barrio^alquiler^pagado^impago^portador^rol^gremio^max
--        pagado/impago/portador ya en texto («» = sin aviso); rol dueno|subinquilino; gremio = el tuyo o «»
--   L|lista^editable^entrada~entrada…   entrada = tipo + texto: j1Nombre (conectado) j0Nombre g@Gremio t* (todos) rRango@Gremio
--   P|puerta^etiqueta^x,y,z^modo^editable^entrada~entrada…
--   Y|Nombre*nivel*rol~…  (rol dueno|subinquilino|invitado)       A|texto  error      O|texto  hecho
--   F|                     fin de un estado completo

Casas = Casas or {}
local C = Casas
local V = {}
C.Ventana = V

V.OPCODE = 176
V.MAX_LISTA = 30          -- líneas por lista (el motor admite 100)
V.ESPERA_MS = 350         -- entre órdenes que cambian algo
V.ESPERA_ESTADO_MS = 900  -- entre peticiones de estado

local espera, esperaEstado = {}, {}

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function error_(player, texto)
	player:sendExtendedOpcode(V.OPCODE, "A|" .. cp(texto))
end

local function hecho(player, texto)
	player:sendExtendedOpcode(V.OPCODE, "O|" .. cp(texto))
end

local function leer(q, cols)
	local ok, r = pcall(db.storeQuery, q)
	if not ok or not r then
		return nil
	end
	local t = {}
	for k, tipo in pairs(cols) do
		t[k] = tipo == "s" and Result.getString(r, k) or Result.getNumber(r, k)
	end
	Result.free(r)
	return t
end

local function fecha(t)
	return os.date("!%d/%m %H:%M UTC", t)
end

local function oro(n)
	local s = tostring(math.floor(n))
	local r = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (r:gsub("^%.", ""))
end

--- La casa que este jugador gestiona: la suya o donde es subinquilino. Devuelve house, rol.
function V.casaDe(player)
	local guid = player:getGuid()
	for _, c in ipairs(C.LISTA or {}) do
		local h = House(c.id)
		if h and h:getOwnerGuid() == guid then
			return h, "dueno"
		end
	end
	-- subinquilino: edita invitados pero no subinquilinos (un GM con CanEditHouses es «dueño» de todas: no entra aquí)
	for _, c in ipairs(C.LISTA or {}) do
		local h = House(c.id)
		if h and h:getOwnerGuid() > 0 and h:canEditAccessList(GUEST_LIST, player) and not h:canEditAccessList(SUBOWNER_LIST, player) then
			return h, "subinquilino"
		end
	end
	return nil
end

-- ── Listas ────────────────────────────────────────────────────────────────────────────────────────────────────────
-- Líneas de una lista (sin comentarios) y si lleva la marca «#propia» (puerta con lista propia, aunque esté vacía:
-- el motor se salta las líneas que empiezan por #)
local MARCA = "#propia"
local function lineas(h, lista)
	local texto = h:getAccessList(lista)
	local l, marca = {}, false
	if type(texto) ~= "string" then
		return l, false
	end
	for linea in texto:gmatch("[^\n]+") do
		linea = linea:gsub("^%s+", ""):gsub("%s+$", "")
		if linea == MARCA then
			marca = true
		elseif linea ~= "" and linea:sub(1, 1) ~= "#" then
			l[#l + 1] = linea
		end
	end
	return l, marca
end

local function guardar(h, lista, l, marca)
	local texto = table.concat(l, "\n")
	if marca then
		texto = MARCA .. (texto ~= "" and ("\n" .. texto) or "")
	end
	h:setAccessList(lista, texto)
end

local function entrada(linea)
	if linea == "*" then
		return "t*"
	elseif linea:sub(1, 1) == "@" then
		return "g" .. linea
	elseif linea:find("@", 1, true) then
		return "r" .. linea
	end
	return (Player(linea) and "j1" or "j0") .. linea
end

local function codificar(l)
	local e = {}
	for i, linea in ipairs(l) do
		e[i] = entrada(linea)
	end
	return table.concat(e, "~")
end

-- Puertas de la casa: { id, pos, etiqueta } (la «Entrada» es la que está junto a la salida de la casa)
local function puertas(h)
	local l, salida, visto = {}, h:getExitPosition(), {}
	for _, p in ipairs(h:getDoors() or {}) do
		local pos = p:getPosition()
		local id = h:getDoorIdByPosition(pos)
		if id and not visto[id] then -- getDoors repite la misma puerta (el motor la añade al cargar el mapa y otra vez)
			visto[id] = true
			local junto = pos.z == salida.z and math.abs(pos.x - salida.x) <= 1 and math.abs(pos.y - salida.y) <= 1
			l[#l + 1] = { id = id, pos = pos, entrada = junto }
		end
	end
	table.sort(l, function(a, b)
		if a.entrada ~= b.entrada then
			return a.entrada
		end
		return a.id < b.id
	end)
	local n = 0
	for _, p in ipairs(l) do
		if p.entrada then
			p.etiqueta = "Entrada"
		else
			n = n + 1
			p.etiqueta = "Puerta " .. n
		end
	end
	return l
end

local function esPuerta(h, id)
	for _, p in ipairs(puertas(h)) do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function modoPuerta(l, marca)
	if marca then
		return "propia"
	elseif #l == 0 then
		return "cerrada"
	elseif #l == 1 and l[1] == "*" then
		return "abierta"
	end
	return "propia"
end

-- ── Estado para el cliente ────────────────────────────────────────────────────────────────────────────────────────
local function dentro(player, h)
	local l = {}
	for _, t in ipairs(h:getTiles() or {}) do
		for _, cr in ipairs(t:getCreatures() or {}) do
			local p = cr:getPlayer()
			if p then
				local rol = h:getOwnerGuid() == p:getGuid() and "dueno"
					or (h:canEditAccessList(GUEST_LIST, p) and "subinquilino") or "invitado"
				l[#l + 1] = ("%s*%d*%s"):format(p:getName(), p:getLevel(), rol)
			end
		end
	end
	player:sendExtendedOpcode(V.OPCODE, "Y|" .. table.concat(l, "~"))
end

function V.estado(player)
	local h, rol = V.casaDe(player)
	if not h then
		player:sendExtendedOpcode(V.OPCODE, "N|" .. cp("No tienes casa, ni eres subinquilino de ninguna. Las casas se alquilan por subasta en la web de Valdren."))
		return
	end
	local c = C.porId[h:getId()] or {}
	local f = leer(("SELECT `pagado_hasta`, `impago_desde`, `portador_margen` FROM `otmmo_casas` WHERE `id` = %d"):format(h:getId()),
		{ pagado_hasta = "n", impago_desde = "n", portador_margen = "n" }) or { pagado_hasta = 0, impago_desde = 0, portador_margen = 0 }
	local impago = f.impago_desde > 0 and ("Alquiler sin pagar: deja %s de oro en el banco antes del %s o la casa volverá a subasta.")
		:format(oro(c.alquiler or 0), fecha(f.impago_desde + (C.MARGEN_IMPAGO or 0))) or ""
	local portador = f.portador_margen > 0 and ("Tu Portador de Luz ha vencido: renuévalo antes del %s para conservar la casa.")
		:format(fecha(f.portador_margen)) or ""
	local g = player:getGuild()
	player:sendExtendedOpcode(V.OPCODE, cp(("C|%d^%s^%s^%s^%s^%s^%s^%s^%s^%s^%d"):format(h:getId(), h:getName(), c.ciudad or "", c.barrio or "",
		oro(c.alquiler or 0), f.pagado_hasta > 0 and fecha(f.pagado_hasta) or "", impago, portador, rol, g and g:getName() or "", V.MAX_LISTA)))
	player:sendExtendedOpcode(V.OPCODE, ("L|i^%d^%s"):format(h:canEditAccessList(GUEST_LIST, player) and 1 or 0, codificar(lineas(h, GUEST_LIST))))
	player:sendExtendedOpcode(V.OPCODE, ("L|s^%d^%s"):format(h:canEditAccessList(SUBOWNER_LIST, player) and 1 or 0, codificar(lineas(h, SUBOWNER_LIST))))
	for _, p in ipairs(puertas(h)) do
		local l, marca = lineas(h, p.id)
		local modo = modoPuerta(l, marca)
		player:sendExtendedOpcode(V.OPCODE, ("P|%d^%s^%d,%d,%d^%s^%d^%s"):format(p.id, p.etiqueta, p.pos.x, p.pos.y, p.pos.z, modo,
			h:canEditAccessList(p.id, player) and 1 or 0, modo == "propia" and codificar(l) or ""))
	end
	dentro(player, h)
	player:sendExtendedOpcode(V.OPCODE, "F|")
end

-- ── Órdenes ───────────────────────────────────────────────────────────────────────────────────────────────────────
-- «i», «s» o el número de una puerta de ESTA casa -> listId del motor (nil si no vale)
local function listaDe(h, s)
	if s == "i" then
		return GUEST_LIST
	elseif s == "s" then
		return SUBOWNER_LIST
	end
	local id = tonumber(s)
	return id and esPuerta(h, id) and id or nil
end

local function nombreLista(lista)
	return lista == GUEST_LIST and "invitados" or lista == SUBOWNER_LIST and "subinquilinos" or "la puerta"
end

local function sinPermiso(player, lista)
	error_(player, lista == GUEST_LIST and "Solo el dueño o sus subinquilinos pueden cambiar los invitados."
		or lista == SUBOWNER_LIST and "Solo el dueño puede cambiar los subinquilinos."
		or "Solo el dueño puede cambiar las puertas.")
end

local function esLista(lista)
	return lista == GUEST_LIST or lista == SUBOWNER_LIST
end

local function anadir(player, h, lista, l, linea, quien)
	if #l >= V.MAX_LISTA then
		error_(player, ("La lista de %s está llena (%d)."):format(nombreLista(lista), V.MAX_LISTA))
		return false
	end
	for _, x in ipairs(l) do
		if x:lower() == linea:lower() then
			error_(player, ("%s ya está en la lista."):format(quien))
			return false
		end
	end
	l[#l + 1] = linea
	guardar(h, lista, l, not esLista(lista)) -- en una puerta, añadir a alguien la deja con lista propia
	return true
end

local function ordenAnadir(player, h, s, nombre)
	local lista = listaDe(h, s)
	if not lista then
		return error_(player, "Esa lista no es de tu casa.")
	end
	if not h:canEditAccessList(lista, player) then
		return sinPermiso(player, lista)
	end
	nombre = (nombre or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if nombre == "" or #nombre > 30 or nombre:find("[^A-Za-z' ]") then
		return error_(player, "Escribe el nombre de un personaje (solo letras sin tilde, espacios y ').")
	end
	local f = leer(("SELECT `id`, `name` FROM `players` WHERE `name` = %s AND `deletion` = 0"):format(db.escapeString(nombre)), { id = "n", name = "s" })
	if not f then
		return error_(player, ("No hay ningún personaje llamado «%s»."):format(nombre))
	end
	if f.id == h:getOwnerGuid() then
		return error_(player, ("%s es el dueño: siempre puede entrar."):format(f.name))
	end
	local l, marca = lineas(h, lista)
	if not esLista(lista) and modoPuerta(l, marca) == "abierta" then
		l = {} -- una puerta abierta («*») pasa a lista propia
	end
	if anadir(player, h, lista, l, f.name, f.name) then
		hecho(player, ("%s añadido a %s."):format(f.name, nombreLista(lista)))
	end
end

local function ordenGremio(player, h, s)
	local lista = listaDe(h, s)
	if not lista then
		return error_(player, "Esa lista no es de tu casa.")
	end
	if not h:canEditAccessList(lista, player) then
		return sinPermiso(player, lista)
	end
	local g = player:getGuild()
	if not g then
		return error_(player, "No perteneces a ningún gremio.")
	end
	local nombre = g:getName()
	if nombre:find("[^A-Za-z' ]") then
		return error_(player, "El nombre de tu gremio no cabe en las listas de la casa (solo letras sin tilde).")
	end
	local l, marca = lineas(h, lista)
	if not esLista(lista) and modoPuerta(l, marca) == "abierta" then
		l = {}
	end
	if anadir(player, h, lista, l, "@" .. nombre, ("El gremio «%s»"):format(nombre)) then
		hecho(player, ("Todo el gremio «%s» añadido a %s."):format(nombre, nombreLista(lista)))
	end
end

local function ordenQuitar(player, h, s, linea)
	local lista = listaDe(h, s)
	if not lista then
		return error_(player, "Esa lista no es de tu casa.")
	end
	if not h:canEditAccessList(lista, player) then
		return sinPermiso(player, lista)
	end
	local l = lineas(h, lista)
	for i, x in ipairs(l) do
		if x:lower() == (linea or ""):lower() then
			table.remove(l, i)
			guardar(h, lista, l, not esLista(lista)) -- el motor echa al momento a quien se quede sin permiso para estar dentro
			return hecho(player, ("%s quitado de %s."):format(x, nombreLista(lista)))
		end
	end
	error_(player, "Eso ya no estaba en la lista.")
end

local function ordenModo(player, h, s, modo)
	local id = tonumber(s)
	local p = id and esPuerta(h, id)
	if not p then
		return error_(player, "Esa puerta no es de tu casa.")
	end
	if not h:canEditAccessList(id, player) then
		return sinPermiso(player, id)
	end
	local l, marca = lineas(h, id)
	if modo == "abierta" then
		guardar(h, id, { "*" })
	elseif modo == "cerrada" then
		guardar(h, id, {})
	elseif modo == "propia" then
		if modoPuerta(l, marca) ~= "propia" then
			-- se empieza con los invitados de ahora (sin «*»): luego se edita
			local base = {}
			for _, x in ipairs(lineas(h, GUEST_LIST)) do
				if x ~= "*" and #base < V.MAX_LISTA then
					base[#base + 1] = x
				end
			end
			guardar(h, id, base, true)
		end
	else
		return error_(player, "Modo de puerta desconocido.")
	end
	hecho(player, ("%s: %s."):format(p.etiqueta, modo == "abierta" and "la abre cualquiera; solo entran los de la casa"
		or modo == "cerrada" and "solo la abren el dueño y los subinquilinos" or "la abre su lista"))
end

local function ordenEchar(player, h, nombre)
	if not h:canEditAccessList(GUEST_LIST, player) then
		return error_(player, "Solo el dueño o sus subinquilinos pueden echar a alguien.")
	end
	local otro = Player(nombre or "")
	if not otro or otro:getId() == player:getId() then
		return error_(player, "Esa persona ya no está en la casa.")
	end
	local t = otro:getTile()
	local hc = t and t:getHouse()
	if not hc or hc:getId() ~= h:getId() then
		return error_(player, ("%s ya no está en la casa."):format(otro:getName()))
	end
	if not h:kickPlayer(player, otro) then
		return error_(player, ("No puedes echar a %s."):format(otro:getName()))
	end
	otro:sendTextMessage(MESSAGE_EVENT_ADVANCE, ("%s te ha pedido que salgas de «%s»."):format(player:getName(), h:getName()))
	hecho(player, ("%s ha salido de la casa."):format(otro:getName()))
end

local function ordenDejar(player, h, s)
	if h:getOwnerGuid() ~= player:getGuid() or not C.porId[h:getId()] then
		return error_(player, "Solo el dueño puede dejar la casa.")
	end
	if tonumber(s) ~= h:getId() then
		return error_(player, "La casa ha cambiado: vuelve a abrir la ventana.")
	end
	if C.desalojar(h:getId(), "dejada", "la has dejado tú") then
		hecho(player, "Has dejado la casa. Tus cosas te llegan por correo.")
	else
		error_(player, "No se pudo dejar la casa; inténtalo de nuevo.")
	end
end

local op = CreatureEvent("CasaVentanaOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= V.OPCODE or not C.ACTIVAS then
		return
	end
	local c, resto = (buffer or ""):match("^(%a)|?(.*)$")
	if not c then
		return
	end
	resto = resto:sub(1, 80)
	local guid, t = player:getGuid(), systemTime()
	if c == "H" or c == "W" then
		if esperaEstado[guid] and t - esperaEstado[guid] < V.ESPERA_ESTADO_MS then
			return
		end
		esperaEstado[guid] = t
		if c == "H" then
			return V.estado(player)
		end
		local h = V.casaDe(player)
		if h then
			dentro(player, h)
		end
		return
	end
	if espera[guid] and t - espera[guid] < V.ESPERA_MS then
		return error_(player, "Más despacio.")
	end
	espera[guid] = t
	local h = V.casaDe(player)
	if not h then
		return V.estado(player)
	end
	local a, b = resto:match("^(.-)%^(.*)$")
	if c == "A" then
		ordenAnadir(player, h, a, b)
	elseif c == "Q" then
		ordenQuitar(player, h, a, b)
	elseif c == "G" then
		ordenGremio(player, h, resto)
	elseif c == "M" then
		ordenModo(player, h, a, b)
	elseif c == "E" then
		ordenEchar(player, h, resto)
	elseif c == "X" then
		ordenDejar(player, h, resto)
		return V.estado(player)
	else
		return
	end
	esperaEstado[guid] = t
	V.estado(player)
end
op:register()

local entrar = CreatureEvent("CasaVentanaLogin")
function entrar.onLogin(player)
	player:registerEvent("CasaVentanaOpcode")
	player:registerEvent("CasaVentanaLogout")
	return true
end
entrar:register()

local salir = CreatureEvent("CasaVentanaLogout")
function salir.onLogout(player)
	espera[player:getGuid()] = nil
	esperaEstado[player:getGuid()] = nil
	return true
end
salir:register()
