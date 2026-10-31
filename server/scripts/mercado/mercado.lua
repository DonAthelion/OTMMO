-- Mercado de Vigilia (fase 4): un tablón de ventas entre jugadores, uno por ciudad.
-- Publicar saca el objeto de la mochila y lo deja en custodia del servidor (tabla `otmmo_mercado`).
-- Comprar paga el precio completo del lote; el vendedor cobra el precio menos la comisión (5 %), que
-- desaparece de la economía. Lo vendido, retirado o caducado (48 h) se liquida cuando el vendedor abre
-- el tablón: el oro y los objetos devueltos van a su mochila o, si no caben, a su buzón.
-- Opcode extendido 104:
--   servidor → «L|oro|o1~o2~...»   oferta: id^itemId^cantidad^precio^vendedor^nombre^mia^horasRestantes
--              «M|m1~m2~...»       mochila: clave^itemId^cantidad^nombre
--   cliente  → «A» (abrir/refrescar) · «V|clave|itemId|cantidad|precio» · «C|oferta» · «R|oferta»
-- estado: 0 en venta · 1 vendida · 2 retirada o caducada.  liquidada: 1 cuando el vendedor ya recibió lo suyo.

local OPCODE = 104
local CIUDAD = "refugio" -- ponytail: clave histórica de las filas de otmmo_mercado; no se renombra
local ITEM = 23548 -- «arena leaderboard», el mismo tablero de pie que el tablón de contratos
local POS = Position(1526, 1428, 7) -- tablón del mercado en la Plaza del Mercado (lo crea este script)
local AID = 46201
local COMISION = 5 -- %
local MAX_OFERTAS = 10
local CADUCA = 48 * 3600
local PRECIO_MAX = 1000000
local ORO = { 3031, 3035, 3043 } -- monedas: no se venden
local ATRIBUTOS = { -- lo que el crafteo escribe en un objeto; se guarda y se restaura tal cual
	{ "nombre", ITEM_ATTRIBUTE_NAME, true }, { "descripcion", ITEM_ATTRIBUTE_DESCRIPTION, true },
	{ "ataque", ITEM_ATTRIBUTE_ATTACK }, { "defensa", ITEM_ATTRIBUTE_DEFENSE }, { "armadura", ITEM_ATTRIBUTE_ARMOR },
	{ "aid", ITEM_ATTRIBUTE_ACTIONID }, -- los platos de la Cocina comen por actionid (crafteo/comida.lua)
}
local NUMERICOS = { "ataque", "defensa", "armadura", "aid" } -- -1 en la base = sin ese atributo

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["·"] = "\183" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function limpio(s)
	return (tostring(s):gsub("[|^~]", ""))
end

local function cerca(player)
	local p = player:getPosition()
	return p.z == POS.z and p:getDistance(POS) <= 3
end

-- Nombres en español de lo que más se vende (los de Tibia vienen en inglés).
-- ponytail: lista a mano; se amplía cuando aparezca otro objeto común en el mercado.
local NOMBRES = { [5880] = "mineral de hierro", [5901] = "madera", [3736] = "hierba estrella", [3115] = "hueso",
	[3110] = "lingote de hierro", [5941] = "mango", [7876] = "poción de vida pequeña", [266] = "poción de vida",
	[268] = "poción de maná", [3457] = "pala", [3003] = "cuerda", [5878] = "cuero", [3577] = "carne" }

local function tipoNombre(id)
	return NOMBRES[id] and cp(NOMBRES[id]) or ItemType(id):getName()
end

local function nombreDe(item)
	local n = item:hasAttribute(ITEM_ATTRIBUTE_NAME) and item:getAttribute(ITEM_ATTRIBUTE_NAME) or tipoNombre(item:getId())
	return limpio(n)
end

-- Objetos vendibles de la mochila, en un orden estable: la clave es su posición en esta lista.
local function vendibles(player)
	local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
	local lista = {}
	if not mochila or not mochila:isContainer() then
		return lista
	end
	for _, it in ipairs(mochila:getItems(true)) do
		if not it:isContainer() and not table.contains(ORO, it:getId()) and it:getType():isPickupable() then
			lista[#lista + 1] = it
		end
	end
	return lista
end

local function ponerAtributos(item, attrs)
	for _, a in ipairs(ATRIBUTOS) do
		local v = attrs[a[1]]
		if v ~= nil and v ~= "" then
			item:setAttribute(a[2], a[3] and v or tonumber(v))
		end
	end
	if (tonumber(attrs.calidad) or 0) > 0 then
		item:setCustomAttribute("calidad", tonumber(attrs.calidad))
		item:setCustomAttribute("eq", 1)
		item:setTier(tonumber(attrs.calidad)) -- marco de color en el cliente (equipo/equipo.lua)
	end
end

-- Entrega un objeto (con sus atributos guardados) en la mochila o, si no cabe, en el buzón. Con calidad se crea y se
-- marca ANTES de entregarlo: el tier del marco de color tiene que ir ya en el objeto cuando lo recibe el cliente.
local function dar(player, id, cantidad, attrs)
	if attrs and (tonumber(attrs.calidad) or 0) > 0 then
		local item = Game.createItem(id, cantidad)
		if not item then
			return false, false
		end
		ponerAtributos(item, attrs)
		if player:addItemEx(item, false) == RETURNVALUE_NOERROR then
			return true, false
		end
		return player:getInbox():addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR, true
	end
	local item = player:addItem(id, cantidad, false)
	local alBuzon = false
	if not item then
		item = player:getInbox():addItem(id, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
		alBuzon = true
	end
	if item and attrs then
		ponerAtributos(item, attrs)
	end
	return item ~= nil, alBuzon
end

local function darOro(player, monto)
	local buzon = false
	for i = #ORO, 1, -1 do
		local valor = 100 ^ (i - 1)
		local n = math.floor(monto / valor)
		monto = monto - n * valor
		while n > 0 do
			local lote = math.min(100, n)
			local _, b = dar(player, ORO[i], lote)
			buzon = buzon or b
			n = n - lote
		end
	end
	return buzon
end

local function attrsDe(item)
	local t = {}
	for _, a in ipairs(ATRIBUTOS) do
		if item:hasAttribute(a[2]) then
			t[a[1]] = item:getAttribute(a[2])
		end
	end
	t.calidad = tonumber(item:getCustomAttribute("calidad")) -- equipo/equipo.lua
	return t
end

-- Paga lo vendido y devuelve lo retirado/caducado que el vendedor aún no recibió.
local function liquidar(player)
	db.query(("UPDATE `otmmo_mercado` SET `estado` = 2 WHERE `estado` = 0 AND `creado` < %d"):format(os.time() - CADUCA))
	local q = db.storeQuery(("SELECT * FROM `otmmo_mercado` WHERE `vendedor` = %d AND `estado` > 0 AND `liquidada` = 0")
		:format(player:getGuid()))
	if not q then
		return
	end
	local filas = {}
	repeat
		filas[#filas + 1] = {
			id = Result.getNumber(q, "id"), estado = Result.getNumber(q, "estado"), item = Result.getNumber(q, "item_id"),
			cantidad = Result.getNumber(q, "cantidad"), precio = Result.getNumber(q, "precio"),
			attrs = {
				nombre = Result.getString(q, "nombre"), descripcion = Result.getString(q, "descripcion"),
				ataque = Result.getNumber(q, "ataque"), defensa = Result.getNumber(q, "defensa"), armadura = Result.getNumber(q, "armadura"), aid = Result.getNumber(q, "aid"), calidad = Result.getNumber(q, "calidad"),
			},
		}
	until not Result.next(q)
	Result.free(q)
	for _, f in ipairs(filas) do
		-- marcar primero: si algo fallara al entregar, no se paga dos veces
		db.query(("UPDATE `otmmo_mercado` SET `liquidada` = 1 WHERE `id` = %d"):format(f.id))
		for _, k in ipairs(NUMERICOS) do
			if f.attrs[k] == -1 then
				f.attrs[k] = nil
			end
		end
		if f.estado == 1 then
			local neto = f.precio - math.floor(f.precio * COMISION / 100)
			local buzon = darOro(player, neto)
			aviso(player, ("Vendiste %s x%d: cobras %d de oro (comisión %d %%)%s."):format(f.attrs.nombre ~= "" and f.attrs.nombre or tipoNombre(f.item),
				f.cantidad, neto, COMISION, buzon and ", en tu buzón" or ""))
		else
			local _, buzon = dar(player, f.item, f.cantidad, f.attrs)
			aviso(player, ("Te devuelven %s x%d%s."):format(f.attrs.nombre ~= "" and f.attrs.nombre or tipoNombre(f.item),
				f.cantidad, buzon and " en tu buzón" or ""))
		end
	end
end

local function enviar(player)
	local ofertas = {}
	local q = db.storeQuery(("SELECT `id`, `item_id`, `cantidad`, `precio`, `vendedor`, `vendedor_nombre`, `nombre`, `creado` FROM `otmmo_mercado` WHERE `ciudad` = %s AND `estado` = 0 ORDER BY `creado` DESC LIMIT 100")
		:format(db.escapeString(CIUDAD)))
	if q then
		repeat
			local item = Result.getNumber(q, "item_id")
			local nombre = Result.getString(q, "nombre")
			ofertas[#ofertas + 1] = table.concat({
				Result.getNumber(q, "id"), item, Result.getNumber(q, "cantidad"), Result.getNumber(q, "precio"),
				limpio(Result.getString(q, "vendedor_nombre")), nombre ~= "" and limpio(nombre) or limpio(tipoNombre(item)),
				Result.getNumber(q, "vendedor") == player:getGuid() and 1 or 0,
				math.max(0, math.ceil((Result.getNumber(q, "creado") + CADUCA - os.time()) / 3600)),
			}, "^")
		until not Result.next(q)
		Result.free(q)
	end
	player:sendExtendedOpcode(OPCODE, ("L|%d|%s"):format(player:getMoney() + player:getBankBalance(), cp(table.concat(ofertas, "~"))))
	local mochila = {}
	for i, it in ipairs(vendibles(player)) do
		mochila[#mochila + 1] = table.concat({ i, it:getId(), it:getCount(), nombreDe(it) }, "^")
	end
	player:sendExtendedOpcode(OPCODE, "M|" .. cp(table.concat(mochila, "~")))
end

local function activas(player)
	local q = db.storeQuery(("SELECT COUNT(*) AS `n` FROM `otmmo_mercado` WHERE `vendedor` = %d AND `estado` = 0"):format(player:getGuid()))
	local n = q and Result.getNumber(q, "n") or 0
	if q then
		Result.free(q)
	end
	return n
end

local function publicar(player, clave, itemId, cantidad, precio)
	if activas(player) >= MAX_OFERTAS then
		return aviso(player, ("Ya tienes %d ofertas en venta."):format(MAX_OFERTAS))
	end
	if not precio or precio < 1 or precio > PRECIO_MAX then
		return aviso(player, ("El precio va de 1 a %d de oro."):format(PRECIO_MAX))
	end
	local item = vendibles(player)[clave]
	if not item or item:getId() ~= itemId or not cantidad or cantidad < 1 or cantidad > item:getCount() then
		return aviso(player, "Ese objeto ya no está en tu mochila.")
	end
	local a = attrsDe(item)
	local nombre = a.nombre or ""
	-- 1) sacar el objeto; 2) guardarlo en custodia; si la base falla, se devuelve
	if not item:remove(cantidad) then
		return aviso(player, "No se pudo sacar el objeto.")
	end
	local ok = db.query(("INSERT INTO `otmmo_mercado` (`ciudad`, `vendedor`, `vendedor_nombre`, `item_id`, `cantidad`, `precio`, `nombre`, `descripcion`, `ataque`, `defensa`, `armadura`, `aid`, `calidad`, `creado`) VALUES (%s, %d, %s, %d, %d, %d, %s, %s, %d, %d, %d, %d, %d, %d)")
		:format(db.escapeString(CIUDAD), player:getGuid(), db.escapeString(player:getName()), itemId, cantidad, precio,
			db.escapeString(nombre), db.escapeString(a.descripcion or ""), a.ataque or -1, a.defensa or -1, a.armadura or -1, a.aid or -1, a.calidad or 0, os.time()))
	if not ok then
		dar(player, itemId, cantidad, a)
		return aviso(player, "El mercado no está disponible; te devolvemos el objeto.")
	end
	logger.info("[Mercado] {} publica {}x{} por {}", player:getName(), cantidad, itemId, precio)
	aviso(player, ("Publicas %s x%d por %d de oro."):format(nombre ~= "" and nombre or tipoNombre(itemId), cantidad, precio))
end

local function comprar(player, id)
	local q = db.storeQuery(("SELECT * FROM `otmmo_mercado` WHERE `id` = %d AND `estado` = 0 AND `ciudad` = %s"):format(id, db.escapeString(CIUDAD)))
	if not q then
		return aviso(player, "Esa oferta ya no está.")
	end
	local f = {
		item = Result.getNumber(q, "item_id"), cantidad = Result.getNumber(q, "cantidad"), precio = Result.getNumber(q, "precio"),
		vendedor = Result.getNumber(q, "vendedor"), creado = Result.getNumber(q, "creado"),
		attrs = {
			nombre = Result.getString(q, "nombre"), descripcion = Result.getString(q, "descripcion"),
			ataque = Result.getNumber(q, "ataque"), defensa = Result.getNumber(q, "defensa"), armadura = Result.getNumber(q, "armadura"), aid = Result.getNumber(q, "aid"), calidad = Result.getNumber(q, "calidad"),
		},
	}
	Result.free(q)
	if f.creado < os.time() - CADUCA then
		return aviso(player, "Esa oferta caducó.")
	end
	if f.vendedor == player:getGuid() then
		return aviso(player, "Es tu propia oferta: puedes retirarla.")
	end
	-- Todo esto corre en el mismo hilo del juego y las consultas son síncronas: nadie más puede comprar en medio.
	if not player:removeMoneyBank(f.precio) then
		return aviso(player, ("Te faltan %d de oro."):format(f.precio - player:getMoney() - player:getBankBalance()))
	end
	db.query(("UPDATE `otmmo_mercado` SET `estado` = 1, `comprador` = %d, `vendido` = %d WHERE `id` = %d"):format(player:getGuid(), os.time(), id))
	for _, k in ipairs(NUMERICOS) do
		if f.attrs[k] == -1 then
			f.attrs[k] = nil
		end
	end
	local _, buzon = dar(player, f.item, f.cantidad, f.attrs)
	logger.info("[Mercado] {} compra la oferta {} por {}", player:getName(), id, f.precio)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	aviso(player, ("Compras %s x%d por %d de oro%s."):format(f.attrs.nombre ~= "" and f.attrs.nombre or tipoNombre(f.item),
		f.cantidad, f.precio, buzon and "; está en tu buzón" or ""))
	local v = Player(f.vendedor)
	if v then
		aviso(v, "Se vendió una de tus ofertas: cóbrala en el Gran Mercado de Vigilia.")
	end
end

local function retirar(player, id)
	db.query(("UPDATE `otmmo_mercado` SET `estado` = 2 WHERE `id` = %d AND `vendedor` = %d AND `estado` = 0"):format(id, player:getGuid()))
end

-- Eventos -----------------------------------------------------------------------------------------

local usar = Action()
function usar.onUse(player)
	liquidar(player)
	enviar(player)
	return true
end
usar:aid(AID)
usar:register()

local opcode = CreatureEvent("MercadoOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	if not cerca(player) then
		return aviso(player, "Acércate al mercado.")
	end
	local p = buffer:split("|")
	if p[1] == "V" then
		publicar(player, tonumber(p[2]), tonumber(p[3]), tonumber(p[4]), tonumber(p[5]))
	elseif p[1] == "C" and tonumber(p[2]) then
		comprar(player, tonumber(p[2]))
	elseif p[1] == "R" and tonumber(p[2]) then
		retirar(player, tonumber(p[2]))
	end
	liquidar(player)
	enviar(player)
end
opcode:register()

local login = CreatureEvent("MercadoLogin")
function login.onLogin(player)
	player:registerEvent("MercadoOpcode")
	return true
end
login:register()

local arranque = GlobalEvent("MercadoArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_mercado` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`ciudad` VARCHAR(32) NOT NULL, `vendedor` INT NOT NULL, `vendedor_nombre` VARBINARY(255) NOT NULL,
		`item_id` INT NOT NULL, `cantidad` INT NOT NULL, `precio` INT NOT NULL,
		`nombre` VARBINARY(255) NOT NULL DEFAULT '', `descripcion` VARBINARY(255) NOT NULL DEFAULT '',
		`ataque` INT NOT NULL DEFAULT -1, `defensa` INT NOT NULL DEFAULT -1, `armadura` INT NOT NULL DEFAULT -1,
		`creado` INT NOT NULL, `estado` TINYINT NOT NULL DEFAULT 0, `liquidada` TINYINT NOT NULL DEFAULT 0,
		`comprador` INT NOT NULL DEFAULT 0, `vendido` INT NOT NULL DEFAULT 0,
		KEY `ciudad_estado` (`ciudad`, `estado`), KEY `vendedor` (`vendedor`, `estado`))]])
	db.query("ALTER TABLE `otmmo_mercado` ADD COLUMN IF NOT EXISTS `aid` INT NOT NULL DEFAULT -1")
	db.query("ALTER TABLE `otmmo_mercado` ADD COLUMN IF NOT EXISTS `calidad` TINYINT NOT NULL DEFAULT 0")
	local tile = Tile(POS)
	if tile and not tile:getItemById(ITEM) then
		local t = Game.createItem(ITEM, 1, POS)
		if t then
			t:setActionId(AID)
		end
	end
	return true
end
arranque:register()
