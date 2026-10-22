-- Intercambio entre jugadores, como el de Eldervale (22-oct: el trade de Tibia «no me gusta para nada»). Clic derecho
-- sobre otro jugador → «Intercambiar»: el otro recibe la invitación (30 s); al aceptar los dos ven una ventana con su
-- mochila, lo que ofrecen y lo que reciben. Cada quien arma su oferta (objetos de la mochila, sin lo equipado, y oro);
-- cualquier cambio de oferta quita las dos aceptaciones; cuando los dos aceptan se cambia todo o nada.
-- Todo lo decide el servidor: el cliente (client/otclient/modules/game_intercambio) solo pide. Opcode 117 (JSON cp1252):
--   cliente → «I|nombre» invitar · «S»/«N» aceptar/rechazar la invitación · «O|clave|n» ofrecer n de un objeto ·
--             «G|oro» · «A» aceptar · «X» cancelar
--   servidor → «V|{de}» invitación · «T|{estado}» ventana · «F|motivo» cerrar · «M|texto» aviso
-- El oro sale del banco y luego de la mochila, y entra en el banco del otro (no ocupa sitio).

local OPCODE = 117
local DISTANCIA = 7 -- casillas, mismo piso, para invitar y al cerrar el trato
local INVITACION_S = 30
local MONEDAS = { [3031] = true, [3035] = true, [3043] = true }
local NO_SE_CAMBIA = { [8827] = true } -- Piedra de Hogar

local sesiones = {} -- [guid] = sesión (la misma tabla para los dos)
local invitaciones = {} -- [guid del invitado] = { de = guid, hasta = os.time() }

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["¡"] = "\161", ["¿"] = "\191" }
local function cp(s)
	return (tostring(s):gsub("[\194-\195][\128-\191]", function(c) return CP[c] or c end))
end

local function json(v)
	local t = type(v)
	if t == "table" then
		local partes = {}
		if v[1] ~= nil or getmetatable(v) == "lista" then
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
		return '"' .. v:gsub('[%c"\\]', function(c) return c == '"' and '\\"' or c == "\\" and "\\\\" or "" end) .. '"'
	elseif t == "number" then
		return tostring(math.floor(v))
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

local function cerca(a, b)
	local pa, pb = a:getPosition(), b:getPosition()
	return pa.z == pb.z and pa:getDistance(pb) <= DISTANCIA
end

local function dinero(player)
	return player:getMoney() + player:getBankBalance()
end

-- Mochila del jugador (sin lo equipado ni la mochila misma): apilables juntos por id («s<id>»), el resto uno a uno
-- («u<n>», con la referencia al objeto guardada en la sesión para moverlo tal cual, con su calidad y su nombre).
local function inventario(player)
	local entradas, refs = lista(), {}
	local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
	if not mochila or not mochila:isContainer() then
		return entradas, refs
	end
	local apilados, n = {}, 0
	for _, it in ipairs(mochila:getItems(true)) do
		local id = it:getId()
		local tipo = ItemType(id)
		if not MONEDAS[id] and not NO_SE_CAMBIA[id] and not it:isContainer() and it:canBeMoved() and tipo:isPickupable() then
			if tipo:isStackable() then
				local e = apilados[id]
				if not e then
					e = { k = "s" .. id, id = id, nombre = tipo:getName(), n = 0 }
					apilados[id] = e
					entradas[#entradas + 1] = e
				end
				e.n = e.n + it:getCount()
			else
				n = n + 1
				local k = "u" .. n
				refs[k] = it
				entradas[#entradas + 1] = { k = k, id = id, nombre = it:getName(), n = 1, tier = it:getTier() }
			end
		end
	end
	return entradas, refs
end

local function lado(s, player)
	return s.a.guid == player:getGuid() and s.a or s.b
end

local function otro(s, player)
	return s.a.guid == player:getGuid() and s.b or s.a
end

local function ofertaVisible(l)
	local items = lista()
	for _, e in ipairs(l.inv) do
		local n = l.oferta[e.k]
		if n and n > 0 then
			items[#items + 1] = { id = e.id, nombre = e.nombre, n = n, tier = e.tier }
		end
	end
	return { items = items, oro = l.oro }
end

local function pintar(s)
	for _, l in ipairs({ s.a, s.b }) do
		local p, o = Player(l.guid), (l == s.a and s.b or s.a)
		if p then
			local inv = lista()
			for _, e in ipairs(l.inv) do
				inv[#inv + 1] = { k = e.k, id = e.id, nombre = e.nombre, n = e.n, ofrecido = l.oferta[e.k] or 0, tier = e.tier }
			end
			enviar(p, "T", {
				ellos = o.nombre, ellosId = o.cid, inv = inv, mia = ofertaVisible(l), suya = ofertaVisible(o),
				acepte = l.acepto, acepto = o.acepto, dinero = dinero(p),
			})
		end
	end
end

local function cerrar(s, motivo)
	for _, l in ipairs({ s.a, s.b }) do
		sesiones[l.guid] = nil
		local p = Player(l.guid)
		if p then
			enviar(p, "F", motivo or "")
		end
	end
end

local function empezar(a, b)
	local function nuevo(p)
		local inv, refs = inventario(p)
		return { guid = p:getGuid(), cid = p:getId(), nombre = p:getName(), inv = inv, refs = refs, oferta = {}, oro = 0, acepto = false }
	end
	local s = { a = nuevo(a), b = nuevo(b) }
	sesiones[a:getGuid()], sesiones[b:getGuid()] = s, s
	pintar(s)
end

local function cambio(s)
	s.a.acepto, s.b.acepto = false, false
	pintar(s)
end

-- Comprueba que todo lo ofrecido sigue ahí y que el otro tiene sitio y capacidad. Devuelve nil o el motivo.
local function revisar(player, l, receptor, recibe)
	local peso, huecos = 0, 0
	for _, e in ipairs(l.inv) do
		local n = l.oferta[e.k] or 0
		if n > 0 then
			if e.k:sub(1, 1) == "s" then
				if player:getItemCount(e.id) < n then
					return player:getName() .. " ya no tiene lo que ofrecía.", "falta"
				end
				peso = peso + ItemType(e.id):getWeight(n)
				huecos = huecos + math.ceil(n / 100)
			else
				local it = l.refs[e.k]
				local dueno = it and it:isItem() and it:getTopParent()
				if not dueno or not dueno:isPlayer() or dueno:getGuid() ~= player:getGuid() then
					return player:getName() .. " ya no tiene lo que ofrecía.", "falta"
				end
				peso = peso + it:getWeight()
				huecos = huecos + 1
			end
		end
	end
	if l.oro > dinero(player) then
		return player:getName() .. " ya no tiene ese oro.", "falta"
	end
	local mochila = receptor:getSlotItem(CONST_SLOT_BACKPACK)
	if huecos > 0 and (not mochila or mochila:getEmptySlots(true) < huecos) then
		return receptor:getName() .. " no tiene sitio en la mochila."
	end
	if peso > 0 and peso > receptor:getFreeCapacity() + recibe then -- recibir 0 no pide capacidad (aunque vaya cargado)
		return receptor:getName() .. " no puede cargar tanto peso."
	end
	return nil, peso
end

local function pesoOferta(player, l)
	local peso = 0
	for _, e in ipairs(l.inv) do
		local n = l.oferta[e.k] or 0
		if n > 0 then
			peso = peso + (e.k:sub(1, 1) == "s" and ItemType(e.id):getWeight(n) or (l.refs[e.k] and l.refs[e.k]:isItem() and l.refs[e.k]:getWeight() or 0))
		end
	end
	return peso
end

local function mover(de, l, a)
	local mochila = a:getSlotItem(CONST_SLOT_BACKPACK)
	for _, e in ipairs(l.inv) do
		local n = l.oferta[e.k] or 0
		if n > 0 then
			if e.k:sub(1, 1) == "s" then
				if de:removeItem(e.id, n) then
					a:addItem(e.id, n, true)
				end
			else
				local it = l.refs[e.k]
				if not it:moveTo(mochila, 0) then
					it:moveTo(mochila) -- sin límite: el objeto nunca se pierde
				end
			end
		end
	end
	if l.oro > 0 then
		local banco = de:getBankBalance()
		if banco >= l.oro then
			de:setBankBalance(banco - l.oro)
		else
			de:setBankBalance(0)
			de:removeMoney(l.oro - banco)
		end
		a:setBankBalance(a:getBankBalance() + l.oro)
	end
end

local function trato(s)
	local pa, pb = Player(s.a.guid), Player(s.b.guid)
	if not pa or not pb then
		return cerrar(s, "El otro jugador se fue.")
	end
	if not cerca(pa, pb) then
		cambio(s)
		return aviso(pa, "Estan demasiado lejos para cerrar el trato."), aviso(pb, "Estan demasiado lejos para cerrar el trato.")
	end
	-- lo que cada uno entrega libera capacidad para lo que recibe
	local libreA, libreB = pesoOferta(pa, s.a), pesoOferta(pb, s.b)
	local motivo, tipo = revisar(pa, s.a, pb, libreB)
	if not motivo then
		motivo, tipo = revisar(pb, s.b, pa, libreA)
	end
	if motivo then
		if tipo == "falta" then -- la mochila cambió: se rehace la lista y las ofertas empiezan de cero
			s.a.inv, s.a.refs = inventario(pa)
			s.b.inv, s.b.refs = inventario(pb)
			s.a.oferta, s.b.oferta = {}, {}
		end
		cambio(s)
		aviso(pa, motivo)
		aviso(pb, motivo)
		return
	end
	mover(pa, s.a, pb)
	mover(pb, s.b, pa)
	logger.info("[Intercambio] {} <-> {} (oro {} / {})", pa:getName(), pb:getName(), s.a.oro, s.b.oro)
	pa:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	pb:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	cerrar(s, "ok")
end

local op = CreatureEvent("IntercambioOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE then
		return
	end
	local tipo, resto = buffer:sub(1, 1), buffer:sub(3)
	local guid = player:getGuid()
	local s = sesiones[guid]
	if tipo == "I" then
		local destino = Player(resto)
		if not destino or destino:getGuid() == guid then
			return aviso(player, "No encuentro a ese jugador.")
		end
		if s or sesiones[destino:getGuid()] then
			return aviso(player, s and "Ya estás en un intercambio." or (destino:getName() .. " ya está intercambiando."))
		end
		if not cerca(player, destino) then
			return aviso(player, "Acércate a " .. destino:getName() .. " para intercambiar.")
		end
		invitaciones[destino:getGuid()] = { de = guid, hasta = os.time() + INVITACION_S }
		enviar(destino, "V", { de = player:getName(), deId = player:getId(), segundos = INVITACION_S })
		aviso(player, "Invitaste a " .. destino:getName() .. " a intercambiar.")
	elseif tipo == "S" or tipo == "N" then
		local inv = invitaciones[guid]
		invitaciones[guid] = nil
		local de = inv and os.time() <= inv.hasta and Player(inv.de)
		if not de then
			return aviso(player, "La invitación ya no es válida.")
		end
		if tipo == "N" then
			return aviso(de, player:getName() .. " rechazó el intercambio.")
		end
		if sesiones[de:getGuid()] or s then
			return aviso(player, "Uno de los dos ya está intercambiando.")
		end
		if not cerca(player, de) then
			return aviso(player, "Acércate a " .. de:getName() .. " para intercambiar.")
		end
		empezar(de, player)
	elseif not s then
		return
	elseif tipo == "O" then
		local k, n = resto:match("^([su]%d+)|(%d+)$")
		local l = lado(s, player)
		for _, e in ipairs(l.inv) do
			if e.k == k then
				l.oferta[k] = math.max(0, math.min(e.n, tonumber(n)))
				return cambio(s)
			end
		end
	elseif tipo == "G" then
		local oro = math.floor(tonumber(resto) or 0)
		lado(s, player).oro = math.max(0, math.min(oro, dinero(player)))
		cambio(s)
	elseif tipo == "A" then
		local l, o = lado(s, player), otro(s, player)
		if next(l.oferta) == nil and next(o.oferta) == nil and l.oro == 0 and o.oro == 0 then
			return aviso(player, "Nadie ofrece nada todavía.")
		end
		l.acepto = true
		if o.acepto then
			trato(s)
		else
			pintar(s)
		end
	elseif tipo == "X" then
		cerrar(s, player:getName() .. " canceló el intercambio.")
	end
end
op:register()

local entrar = CreatureEvent("IntercambioLogin")
function entrar.onLogin(player)
	player:registerEvent("IntercambioOpcode")
	return true
end
entrar:register()

local salir = CreatureEvent("IntercambioLogout")
function salir.onLogout(player)
	local s = sesiones[player:getGuid()]
	if s then
		cerrar(s, player:getName() .. " salió del juego.")
	end
	invitaciones[player:getGuid()] = nil
	return true
end
salir:register()

-- Si se alejan, se cierra (cada 2 s).
local vigia = GlobalEvent("IntercambioDistancia")
function vigia.onThink(interval)
	local vistos = {}
	for _, s in pairs(sesiones) do
		if not vistos[s] then
			vistos[s] = true
			local pa, pb = Player(s.a.guid), Player(s.b.guid)
			if not pa or not pb then
				cerrar(s, "El otro jugador se fue.")
			elseif not cerca(pa, pb) then
				cerrar(s, "Se alejaron demasiado: intercambio cancelado.")
			end
		end
	end
	return true
end
vigia:interval(2000)
vigia:register()
