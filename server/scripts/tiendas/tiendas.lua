-- Tiendas de mercader (vault OT-MMO/intercambio/tiendas-mercader.md), como los Merchant de Ragnarok Online. En los
-- puestos marcados de la plaza del mercado de Vigilia, quien lleve un «puesto de mercader» (objeto 6498, lo vende Oren)
-- monta una tienda de VENTA (sus objetos con precio) o de COMPRA («compro 50 lingotes a 20», con el oro reservado). Los
-- demás la abren con clic en el cartel que el cliente pinta sobre el vendedor (o clic derecho). Dura 24 h, hasta que se vende o se compra todo, o hasta que el
-- dueño la cierra o se aleja del puesto. «Salir y dejar la tienda» la deja abierta sin conexión: en su lugar queda un
-- NPC con su aspecto y su nombre. La Liga del Puerto se queda la comisión (T.COMISION %) de cada venta.
--
-- Lo que la tienda ENTREGA al dueño (el oro de lo vendido, lo que no se vendió, lo comprado y el oro sin gastar) llega
-- por carta de la Liga (correo/correo.lua, Correo.cartaSistema) al cerrarse. El comprador recibe en la mochila lo que
-- compra; quien vende a una tienda de compra cobra en el banco.
--
-- Seguridad de objetos y oro (el patrón de correo.lua): todo lo que SALE de un jugador va en una operación con número
-- (storage T.ST_OP). 1) Una transacción deja la reserva en la tabla y apunta la operación en otmmo_tienda_ops. 2) Se
-- toca la mochila (en memoria), ST_OP = n y player:save(). 3) Si ST_OP = n ya está en player_storage (el guardado de
-- Canary es una transacción con los objetos), otra transacción aplica la operación. Si el guardado falla o el servidor
-- cae, T.resolver (al arrancar y cada minuto) la aplica si el número llegó a guardarse y la deshace si no (y el jugador
-- ya no está). Cerrar una tienda es una sola transacción: estado 2 + las cartas.
--
-- Opcode extendido 141 (texto cp1252; | ^ ~ separan y se quitan de lo que escribe el jugador):
--   servidor → «P|n^x^y^z^estado^dueno^titulo^tipo^id~...»  puestos (estado L libre · A abierta); a todos al entrar y al cambiar
--              «S|n»  estás en el puesto libre n (0 = ya no) · «M|texto» aviso · «X» cierra las ventanas
--              «H|1» / «H|0»  llevas (o ya no) un puesto de mercader: el cliente marca los puestos libres solo entonces
--              «E|n^oro^puestos^comision^maxV^maxC|v1~v2~...|c1~c2~...»  montar tienda en el puesto n; puestos = cuántos
--                   puestos de mercader llevas; v = mochila: clave^itemId^cantidad^nombre^tier (clave = índice:itemId)
--                   c = lo que se puede pedir en una de compra: itemId^nombre
--              «V|id^tipo^titulo^dueno^horas^comision^oro^mia|l1~l2~...»  ver una tienda
--                   l (venta) = linea^itemId^cantidad^precio^nombre^tier · l (compra) = linea^itemId^quiere^precio^nombre^tienes
--              «G|id^tipo^titulo^horas^ganado^reservado^ausente»  tu tienda abierta («G|0»: ya no tienes)
--   cliente  → «E|n» montar · «O|n|tipo|titulo|l1~l2» abrir (venta: clave^cantidad^precio · compra: itemId^cantidad^precio)
--              «V|id» ver · «C|id|linea|n» comprar · «S|id|linea|n» venderle · «Q» cerrar la mía · «D» salir y dejarla
--              «P» pedir los puestos y mi tienda

Tiendas = Tiendas or {}
local T = Tiendas

T.OPCODE = 141
T.ST_OP = 48141
T.PUESTO = 6498
T.COMISION = 3 -- %
T.DURACION = 24 * 3600
T.MAX_VENTA, T.MAX_COMPRA = 8, 6
T.MAX_TITULO = 30
T.PRECIO_MAX = 1000000
T.ALCANCE = 3 -- el dueño conectado, a más de esto de su puesto: la tienda se cierra
T.VER = 4 -- distancia al puesto para ver una tienda
T.CENTRO = Position(1526, 1428, 7) -- tablón del mercado de la Plaza del Mercado (mercado/mercado.lua)
T.N_PUESTOS = 6
-- Lo que se puede pedir en una tienda de compra además de lo que lleves encima (materiales de oficio y pociones).
T.CATALOGO = { 5880, 3110, 5901, 3736, 3115, 5878, 3577, 5941, 266, 268, 7876, 3003, 3457 }
T.puestos = T.puestos or {} -- { Position } (los busca T.ponerPuestos al arrancar)
T.npcs = T.npcs or {} -- [id de tienda] = id del NPC (dueño sin conexión)

local function log(fmt, ...)
	logger.info("[Tiendas] " .. fmt, ...)
end

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["Á"] = "\193",
	["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["Ñ"] = "\209", ["¡"] = "\161", ["¿"] = "\191", ["·"] = "\183" }
local function cp(s)
	return (tostring(s or ""):gsub("[\194-\226][\128-\191]+", function(c) return CP[c] or c end))
end

local function limpio(s)
	return (tostring(s or ""):gsub("[|^~]", ""))
end

-- Lo que escribe el jugador (cp1252) → UTF-8 para la base de datos, en una línea y sin separadores.
local function u8(s)
	s = tostring(s or ""):gsub("[|^~%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return (s:gsub("[\128-\255]", function(c)
		local n = c:byte()
		if n < 160 then return "" end
		return string.char(192 + math.floor(n / 64), 128 + n % 64)
	end))
end

local function enviar(player, texto)
	player:sendExtendedOpcode(T.OPCODE, texto)
end

local function aviso(player, texto)
	enviar(player, "M|" .. limpio(cp(texto)))
end

local function q(s)
	return db.escapeString(s or "")
end

local function cada(sql, f)
	local r = db.storeQuery(sql)
	if not r then return {} end
	local l = {}
	repeat
		l[#l + 1] = f(r)
	until not Result.next(r)
	Result.free(r)
	return l
end

local function uno(sql, f)
	return cada(sql, f)[1]
end

local function filas()
	return uno("SELECT ROW_COUNT() AS `n`", function(r) return Result.getNumber(r, "n") end) or 0
end

-- Varias consultas en una transacción: f() devuelve true para confirmar; si devuelve otra cosa o falla, todo vuelve atrás.
local function transaccion(f)
	if not db.query("START TRANSACTION") then return false end
	local ok, r = pcall(f)
	if ok and r then
		return db.query("COMMIT") and true or false
	end
	db.query("ROLLBACK")
	if not ok then logger.error("[Tiendas] {}", tostring(r)) end
	return false
end

local function oroTexto(n)
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

-- -- Base de datos -----------------------------------------------------------------------------------------------
local function leerTienda(r)
	return {
		id = Result.getNumber(r, "id"), dueno = Result.getNumber(r, "dueno"), duenoNombre = Result.getString(r, "dueno_nombre"),
		puesto = Result.getNumber(r, "puesto"), tipo = Result.getString(r, "tipo"), titulo = Result.getString(r, "titulo"),
		estado = Result.getNumber(r, "estado"), hasta = Result.getNumber(r, "hasta"), ausente = Result.getNumber(r, "ausente"),
		aspecto = Result.getString(r, "aspecto"), ganado = Result.getNumber(r, "ganado"), reservado = Result.getNumber(r, "reservado"),
	}
end

function T.tienda(id)
	return uno(("SELECT * FROM `otmmo_tiendas` WHERE `id` = %d"):format(id), leerTienda)
end

function T.abiertas()
	return cada("SELECT * FROM `otmmo_tiendas` WHERE `estado` = 1 ORDER BY `id`", leerTienda)
end

local function deDueno(guid)
	return uno(("SELECT * FROM `otmmo_tiendas` WHERE `dueno` = %d AND `estado` IN (0, 1)"):format(guid), leerTienda)
end

local function enPuesto(n)
	return uno(("SELECT * FROM `otmmo_tiendas` WHERE `puesto` = %d AND `estado` IN (0, 1)"):format(n), leerTienda)
end

function T.lineas(id)
	return cada(("SELECT * FROM `otmmo_tienda_lineas` WHERE `tienda` = %d ORDER BY `orden`"):format(id), function(r)
		return { id = Result.getNumber(r, "id"), orden = Result.getNumber(r, "orden"), item = Result.getNumber(r, "item"),
			linea = Result.getString(r, "linea"), cantidad = Result.getNumber(r, "cantidad"), precio = Result.getNumber(r, "precio"),
			recibidos = Result.getString(r, "recibidos") }
	end)
end

local function storageGuardado(guid)
	return uno(("SELECT `value` FROM `player_storage` WHERE `player_id` = %d AND `key` = %d"):format(guid, T.ST_OP),
		function(r) return Result.getNumber(r, "value") end) or 0
end

local function siguienteOp(player)
	return math.max(0, player:getStorageValue(T.ST_OP)) + 1
end

-- Guarda al jugador con la operación n. true si quedó en la tabla (no vale lo que devuelve save: ver correo.lua).
local function confirmar(player, n)
	player:setStorageValue(T.ST_OP, n)
	if T.antesDeGuardar then T.antesDeGuardar(player, n) end -- solo para el arnés de pruebas (caída simulada)
	player:save()
	if T.trasGuardar then T.trasGuardar(player, n) end
	return storageGuardado(player:getGuid()) >= n
end

local function remarcar(player)
	local v = player:getStorageValue(T.ST_OP)
	if v > 0 then player:setStorageValue(T.ST_OP, v) end
	return v
end

local function neto(total)
	return total - math.floor(total * T.COMISION / 100)
end

-- -- Objetos -------------------------------------------------------------------------------------------------------
local function nombreTipo(id)
	local t = ItemType(id)
	local n = t and t:getName() or ""
	return n ~= "" and n or ("objeto " .. id)
end

local function apilable(id)
	return ItemType(id):isStackable()
end

-- Lo que se puede vender de la mochila, en un orden estable (la clave es el índice en esta lista y el id del objeto).
local function vendibles(player)
	local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
	local l = {}
	if not mochila or not mochila:isContainer() then return l end
	for _, it in ipairs(mochila:getItems(true)) do
		if not it:isContainer() and it:getId() ~= T.PUESTO and not (Correo.noViaja and Correo.noViaja(player, it)) then
			l[#l + 1] = it
		end
	end
	return l
end

local function cuantosPuestos(player)
	return player:getItemCount(T.PUESTO)
end

local function quitarOro(player, monto)
	if monto <= 0 then return true end
	if player:getMoney() + player:getBankBalance() < monto then return false end
	local banco = player:getBankBalance()
	if banco >= monto then
		player:setBankBalance(banco - monto)
		return true
	end
	if not player:removeMoney(monto - banco) then return false end
	player:setBankBalance(0)
	return true
end

-- -- Puestos y NPC del dueño sin conexión ------------------------------------------------------------------------------
local function cerca(pos, p, d)
	return pos.z == p.z and math.max(math.abs(pos.x - p.x), math.abs(pos.y - p.y)) <= d
end

local function puestoDe(pos)
	for n, p in ipairs(T.puestos) do
		if p.x == pos.x and p.y == pos.y and p.z == pos.z then return n end
	end
end

function T.textoPuestos()
	local porPuesto = {}
	for _, t in ipairs(T.abiertas()) do porPuesto[t.puesto] = t end
	local l = {}
	for n, p in ipairs(T.puestos) do
		local t = porPuesto[n]
		l[#l + 1] = table.concat({ n, p.x, p.y, p.z, t and "A" or "L", t and limpio(cp(t.duenoNombre)) or "", t and limpio(cp(t.titulo)) or "",
			t and t.tipo or "", t and t.id or 0 }, "^")
	end
	return "P|" .. table.concat(l, "~")
end

function T.avisarPuestos()
	local texto = T.textoPuestos()
	for _, p in ipairs(Game.getPlayers()) do
		enviar(p, texto)
	end
end

local function aspectoDe(player)
	local o = player:getOutfit()
	return table.concat({ o.lookType, o.lookHead, o.lookBody, o.lookLegs, o.lookFeet, o.lookAddons }, ",")
end

local function quitarNpc(id)
	local nid = T.npcs[id]
	T.npcs[id] = nil
	local c = nid and Creature(nid)
	if c then c:remove() end
end

-- El dueño se fue con la tienda abierta: en el puesto queda un NPC con su nombre y su aspecto (como un hireling).
function T.ponerNpc(t)
	quitarNpc(t.id)
	local pos = T.puestos[t.puesto]
	if not pos then return end
	local tipo = "Tienda " .. t.id
	local nt = Game.createNpcType(tipo)
	local a = {}
	for x in tostring(t.aspecto or ""):gmatch("%d+") do a[#a + 1] = tonumber(x) end
	local outfit = { lookType = a[1] or 128, lookHead = a[2] or 0, lookBody = a[3] or 0, lookLegs = a[4] or 0, lookFeet = a[5] or 0, lookAddons = a[6] or 0 }
	nt:register({ name = tipo, description = cp(t.duenoNombre .. ", con su tienda"), health = 100, maxHealth = 100,
		walkInterval = 0, walkRadius = 0, outfit = outfit, flags = { floorchange = false } })
	local npc = Npc(Game.generateNpc(tipo))
	if not npc then return end
	npc:setName(t.duenoNombre)
	Creature(npc):setOutfit(outfit)
	if npc:place(pos, false, true) then
		T.npcs[t.id] = npc:getId()
	end
end

-- -- Operaciones ------------------------------------------------------------------------------------------------------
local function nuevaOp(tienda, linea, guid, n, tipo, cant, total, datos)
	return db.query(("INSERT INTO `otmmo_tienda_ops` (`tienda`, `linea`, `jugador`, `op`, `tipo`, `n`, `total`, `datos`, `creado`) VALUES (%d, %d, %d, %d, %s, %d, %d, %s, %d)")
		:format(tienda, linea, guid, n, q(tipo), cant, total, q(datos or ""), os.time()))
end

local function leerOp(r)
	return { id = Result.getNumber(r, "id"), tienda = Result.getNumber(r, "tienda"), linea = Result.getNumber(r, "linea"),
		jugador = Result.getNumber(r, "jugador"), op = Result.getNumber(r, "op"), tipo = Result.getString(r, "tipo"),
		n = Result.getNumber(r, "n"), total = Result.getNumber(r, "total"), datos = Result.getString(r, "datos"),
		creado = Result.getNumber(r, "creado") }
end

local function opDe(tienda, guid, n)
	return uno(("SELECT * FROM `otmmo_tienda_ops` WHERE `tienda` = %d AND `jugador` = %d AND `op` = %d"):format(tienda, guid, n), leerOp)
end

-- Aplicar: lo que hizo la operación en la mochila ya está guardado. Deshacer: no lo está y ya no lo estará.
local function aplicar(o)
	return transaccion(function()
		if o.tipo == "A" then
			db.query(("UPDATE `otmmo_tiendas` SET `estado` = 1, `hasta` = %d WHERE `id` = %d AND `estado` = 0"):format(os.time() + T.DURACION, o.tienda))
		elseif o.tipo == "C" then
			db.query(("UPDATE `otmmo_tiendas` SET `ganado` = `ganado` + %d WHERE `id` = %d"):format(neto(o.total), o.tienda))
		elseif o.tipo == "V" then
			db.query(("UPDATE `otmmo_tienda_lineas` SET `recibidos` = TRIM(BOTH '\n' FROM CONCAT(`recibidos`, '\n', %s)) WHERE `id` = %d"):format(q(o.datos), o.linea))
		end
		db.query(("DELETE FROM `otmmo_tienda_ops` WHERE `id` = %d"):format(o.id))
		return filas() == 1
	end)
end

local function deshacer(o)
	return transaccion(function()
		if o.tipo == "A" then
			db.query(("DELETE FROM `otmmo_tienda_lineas` WHERE `tienda` = %d"):format(o.tienda))
			db.query(("DELETE FROM `otmmo_tiendas` WHERE `id` = %d AND `estado` = 0"):format(o.tienda))
		elseif o.tipo == "C" then
			db.query(("UPDATE `otmmo_tienda_lineas` SET `cantidad` = `cantidad` + %d WHERE `id` = %d"):format(o.n, o.linea))
		elseif o.tipo == "V" then
			db.query(("UPDATE `otmmo_tienda_lineas` SET `cantidad` = `cantidad` + %d WHERE `id` = %d"):format(o.n, o.linea))
			db.query(("UPDATE `otmmo_tiendas` SET `reservado` = `reservado` + %d WHERE `id` = %d"):format(o.total, o.tienda))
		end
		db.query(("DELETE FROM `otmmo_tienda_ops` WHERE `id` = %d"):format(o.id))
		return filas() == 1
	end)
end

-- -- Cerrar y liquidar ----------------------------------------------------------------------------------------------
local MOTIVOS = {
	cerrada = "La cerraste.", tiempo = "Se cumplieron las 24 horas.", vendida = "Lo vendiste todo.", comprada = "Ya compraste todo lo que pedías.",
	lejos = "Te alejaste del puesto.", salida = "Saliste del juego sin dejarla abierta.",
}

-- Cierra la tienda y manda al dueño lo suyo por correo, todo en una transacción. false si aún tiene operaciones a medias
-- (la ronda lo vuelve a intentar).
function T.liquidar(id, motivo)
	local t = T.tienda(id)
	if not t or t.estado ~= 1 then return false end
	if uno(("SELECT COUNT(*) AS `n` FROM `otmmo_tienda_ops` WHERE `tienda` = %d"):format(id), function(r) return Result.getNumber(r, "n") end) > 0 then
		return false
	end
	local objetos, oro, resumen = {}, 0, {}
	for _, l in ipairs(T.lineas(id)) do
		if t.tipo == "V" then
			if l.cantidad > 0 then
				local o = Correo.leerLinea(l.linea)
				if o then
					if apilable(o.id) then
						objetos[#objetos + 1] = (l.linea:gsub("^(%d+)\t%d+", "%1\t" .. l.cantidad))
					else
						objetos[#objetos + 1] = l.linea
					end
				end
			end
		else
			for linea in tostring(l.recibidos or ""):gmatch("[^\n]+") do objetos[#objetos + 1] = linea end
		end
	end
	if t.tipo == "V" then
		oro = t.ganado
		resumen[#resumen + 1] = ("Ganaste %s de oro (ya sin la comisión de la Liga)."):format(oroTexto(t.ganado))
		if #objetos > 0 then resumen[#resumen + 1] = "Te devolvemos lo que no se vendió." end
	else
		oro = t.reservado
		if #objetos > 0 then resumen[#resumen + 1] = "Aquí tienes lo que compraste." end
		if oro > 0 then resumen[#resumen + 1] = ("Te devolvemos %s de oro que no llegaste a gastar."):format(oroTexto(oro)) end
	end
	local asunto = t.tipo == "V" and "Tu tienda: lo vendido" or "Tu tienda: lo comprado"
	local cuerpo = ("«%s» se cerró. %s %s"):format(t.titulo, MOTIVOS[motivo] or "", table.concat(resumen, " "))
	local ok = transaccion(function()
		db.query(("UPDATE `otmmo_tiendas` SET `estado` = 2, `cerrada` = %d, `motivo` = %s WHERE `id` = %d AND `estado` = 1"):format(os.time(), q(motivo), id))
		if filas() ~= 1 then return false end
		local max = Correo.MAX_ADJ or 6
		local i, primera = 1, true
		repeat
			local trozo = {}
			for j = i, math.min(#objetos, i + max - 1) do trozo[#trozo + 1] = objetos[j] end
			i = i + max
			if #trozo > 0 or (primera and oro > 0) then
				if not Correo.cartaSistema(t.dueno, t.duenoNombre, asunto, cuerpo, trozo, primera and oro or 0) then return false end
				primera = false
			end
		until i > #objetos
		return true
	end)
	if not ok then return false end
	log("tienda {} de {} cerrada ({}): {} objetos y {} de oro por correo", id, t.duenoNombre, motivo, #objetos, oro)
	quitarNpc(id)
	local p = Player(t.dueno)
	if p then
		enviar(p, "G|0")
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Tu tienda se cerró. %s Lo tuyo te espera en el correo de la Liga."):format(MOTIVOS[motivo] or "")))
	end
	T.avisarPuestos()
	return true
end

-- ¿Se acabó? Venta sin nada que vender, o compra sin nada que comprar.
local function quizaAcabada(id)
	local t = T.tienda(id)
	if not t or t.estado ~= 1 then return end
	for _, l in ipairs(T.lineas(id)) do
		if l.cantidad > 0 then return end
	end
	T.liquidar(id, t.tipo == "V" and "vendida" or "comprada")
end

-- -- Ventanas ---------------------------------------------------------------------------------------------------------
local function horas(t)
	return math.max(0, math.ceil((t.hasta - os.time()) / 3600))
end

function T.enviarMia(player)
	local t = deDueno(player:getGuid())
	if not t or t.estado ~= 1 then return enviar(player, "G|0") end
	enviar(player, "G|" .. table.concat({ t.id, t.tipo, limpio(cp(t.titulo)), horas(t), t.ganado, t.reservado, t.ausente }, "^"))
end

local function contar(player, itemId)
	local n = 0
	for _, it in ipairs(vendibles(player)) do
		if it:getId() == itemId then n = n + (apilable(itemId) and it:getCount() or 1) end
	end
	return n
end

function T.ver(player, id)
	local t = id and T.tienda(id)
	if not t or t.estado ~= 1 then return aviso(player, "Esa tienda ya está cerrada.") end
	local pos = T.puestos[t.puesto]
	if not pos or not cerca(player:getPosition(), pos, T.VER) then return aviso(player, "Acércate a la tienda para verla.") end
	local l = {}
	for _, x in ipairs(T.lineas(id)) do
		if t.tipo == "V" then
			if x.cantidad > 0 then
				local o = Correo.leerLinea(x.linea)
				local nombre = o and Correo.nombreDe(o) or nombreTipo(x.item)
				l[#l + 1] = table.concat({ x.id, x.item, x.cantidad, x.precio, limpio(cp(nombre)), o and (tonumber(o.attrs.tier) or tonumber(o.attrs.calidad)) or 0 }, "^")
			end
		elseif x.cantidad > 0 then
			l[#l + 1] = table.concat({ x.id, x.item, x.cantidad, x.precio, limpio(cp(nombreTipo(x.item))), contar(player, x.item) }, "^")
		end
	end
	enviar(player, "V|" .. table.concat({ t.id, t.tipo, limpio(cp(t.titulo)), limpio(cp(t.duenoNombre)), horas(t), T.COMISION,
		player:getMoney() + player:getBankBalance(), t.dueno == player:getGuid() and 1 or 0 }, "^") .. "|" .. table.concat(l, "~"))
end

function T.editor(player, n)
	local pos = T.puestos[n]
	if not pos or not cerca(player:getPosition(), pos, 0) then return aviso(player, "Ponte en la casilla del puesto.") end
	if enPuesto(n) then return aviso(player, "Ese puesto ya está ocupado.") end
	if deDueno(player:getGuid()) then return aviso(player, "Ya tienes una tienda abierta.") end
	local v, vistos = {}, {}
	for i, it in ipairs(vendibles(player)) do
		v[#v + 1] = table.concat({ i .. ":" .. it:getId(), it:getId(), apilable(it:getId()) and it:getCount() or 1, limpio(cp(it:getName())),
			tonumber(it.getTier and it:getTier() or 0) or 0 }, "^")
		vistos[it:getId()] = true
	end
	-- para pedir en una de compra: el catálogo y lo apilable que lleves
	local c, deMochila = {}, {}
	for id in pairs(vistos) do
		if apilable(id) then deMochila[#deMochila + 1] = id end
	end
	table.sort(deMochila)
	local dados = {}
	for _, lista in ipairs({ T.CATALOGO, deMochila }) do
		for _, id in ipairs(lista) do
			if not dados[id] then c[#c + 1] = id .. "^" .. limpio(cp(nombreTipo(id))) end
			dados[id] = true
		end
	end
	enviar(player, "E|" .. table.concat({ n, player:getMoney() + player:getBankBalance(), cuantosPuestos(player), T.COMISION, T.MAX_VENTA, T.MAX_COMPRA }, "^")
		.. "|" .. table.concat(v, "~") .. "|" .. table.concat(c, "~"))
end

-- -- Abrir ---------------------------------------------------------------------------------------------------------------
function T.abrir(player, n, tipo, titulo, refs)
	local guid = player:getGuid()
	local pos = T.puestos[n]
	if not pos or not cerca(player:getPosition(), pos, 0) then return aviso(player, "Ponte en la casilla del puesto.") end
	if enPuesto(n) then return aviso(player, "Ese puesto ya está ocupado.") end
	if deDueno(guid) then return aviso(player, "Ya tienes una tienda abierta.") end
	if tipo ~= "V" and tipo ~= "C" then return aviso(player, "Elige si la tienda vende o compra.") end
	if cuantosPuestos(player) < 1 then return aviso(player, "Necesitas un puesto de mercader. Oren, el banquero de la Plaza del Faro, los vende.") end
	titulo = u8(titulo)
	if titulo == "" then titulo = tipo == "V" and ("Tienda de " .. player:getName()) or ("Compra " .. player:getName()) end
	if #titulo > T.MAX_TITULO * 2 then titulo = titulo:sub(1, T.MAX_TITULO * 2) end
	local lineas, quitar, reservado = {}, {}, 0
	if tipo == "V" then
		local lista = vendibles(player)
		local usados = {}
		for ref in tostring(refs or ""):gmatch("[^~]+") do
			local i, id, cant, precio = ref:match("^(%d+):(%d+)%^(%d+)%^(%d+)$")
			i, id, cant, precio = tonumber(i), tonumber(id), tonumber(cant), tonumber(precio)
			local it = i and lista[i]
			if not it or it:getId() ~= id then return aviso(player, "Tu mochila cambió: vuelve a montar la tienda.") end
			if usados[i] then return aviso(player, "Has puesto dos veces el mismo objeto.") end
			usados[i] = true
			local max = apilable(id) and it:getCount() or 1
			if cant < 1 or cant > max then return aviso(player, "No tienes tantos.") end
			if precio < 1 or precio > T.PRECIO_MAX then return aviso(player, "Cada precio, entre 1 y 1 000 000 de oro.") end
			lineas[#lineas + 1] = { item = id, linea = Correo.serializar(it, apilable(id) and cant or it:getSubType()), cantidad = apilable(id) and cant or 1, precio = precio }
			quitar[#quitar + 1] = { item = it, n = cant, apilable = apilable(id) }
		end
		if #lineas > T.MAX_VENTA then return aviso(player, ("Como mucho %d cosas en una tienda de venta."):format(T.MAX_VENTA)) end
	else
		for ref in tostring(refs or ""):gmatch("[^~]+") do
			local id, cant, precio = ref:match("^(%d+)%^(%d+)%^(%d+)$")
			id, cant, precio = tonumber(id), tonumber(cant), tonumber(precio)
			if not id or ItemType(id):getId() == 0 or not ItemType(id):isPickupable() then return aviso(player, "Eso no se puede pedir.") end
			if cant < 1 or cant > 1000 then return aviso(player, "Pide entre 1 y 1000 de cada cosa.") end
			if precio < 1 or precio > T.PRECIO_MAX then return aviso(player, "Cada precio, entre 1 y 1 000 000 de oro.") end
			lineas[#lineas + 1] = { item = id, linea = "", cantidad = cant, precio = precio }
			reservado = reservado + cant * precio
		end
		if #lineas > T.MAX_COMPRA then return aviso(player, ("Como mucho %d cosas en una tienda de compra."):format(T.MAX_COMPRA)) end
		if player:getMoney() + player:getBankBalance() < reservado then
			return aviso(player, ("Para comprar todo eso necesitas %s de oro, entre lo que llevas y tu banco."):format(oroTexto(reservado)))
		end
	end
	if #lineas == 0 then return aviso(player, "La tienda está vacía.") end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then return aviso(player, "No puedes montar una tienda en combate.") end
	local op, id = siguienteOp(player), nil
	-- 1) la tienda y sus líneas, pendientes (estado 0), y la operación
	local ok = transaccion(function()
		if not db.query(("INSERT INTO `otmmo_tiendas` (`dueno`, `dueno_nombre`, `cuenta`, `puesto`, `tipo`, `titulo`, `estado`, `creada`, `hasta`, `aspecto`, `reservado`) VALUES (%d, %s, %d, %d, %s, %s, 0, %d, 0, %s, %d)")
			:format(guid, q(player:getName()), player:getAccountId(), n, q(tipo), q(titulo), os.time(), q(aspectoDe(player)), reservado)) then
			return false
		end
		id = tonumber(db.lastInsertId())
		if not id or id <= 0 then return false end
		for i, l in ipairs(lineas) do
			if not db.query(("INSERT INTO `otmmo_tienda_lineas` (`tienda`, `orden`, `item`, `linea`, `cantidad`, `precio`, `recibidos`) VALUES (%d, %d, %d, %s, %d, %d, '')")
				:format(id, i, l.item, q(l.linea), l.cantidad, l.precio)) then
				return false
			end
		end
		return nuevaOp(id, 0, guid, op, "A", 0, reservado, "")
	end)
	if not ok then return aviso(player, "La Liga no puede registrar tu tienda ahora mismo. No se te cobró nada.") end
	-- 2) sale de la mochila (y el oro reservado)
	local hechos, fallo = {}, false
	for _, x in ipairs(quitar) do
		local r = x.apilable and x.item:remove(x.n) or (not x.apilable and x.item:remove())
		if not r then fallo = true break end
		hechos[#hechos + 1] = x
	end
	local puestoQuitado = not fallo and player:removeItem(T.PUESTO, 1)
	if not fallo and not puestoQuitado then fallo = true end
	if not fallo and not quitarOro(player, reservado) then fallo = true end
	if fallo then
		for i = 1, #hechos do -- nada se guardó aún: se devuelve tal cual (quitar y lineas van en el mismo orden)
			local it = Correo.crearObjeto(Correo.leerLinea(lineas[i].linea))
			if it then player:addItemEx(it, true) end
		end
		if puestoQuitado then player:addItem(T.PUESTO, 1) end
		local o = opDe(id, guid, op)
		if o then deshacer(o) end
		return aviso(player, "No se pudo montar la tienda. No se te cobró nada.")
	end
	-- 3) guardado con la operación; 4) abierta
	if confirmar(player, op) then
		local o = opDe(id, guid, op)
		if o then aplicar(o) end
	end
	log("{} monta la tienda {} ({}) en el puesto {}: {} líneas{}", player:getName(), id, tipo, n, #lineas,
		tipo == "C" and (", " .. reservado .. " de oro reservado") or "")
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	aviso(player, tipo == "V" and "Tienda abierta: los demás la ven con clic en el cartel que llevas encima." or "Tienda de compra abierta: el oro queda reservado.")
	T.avisarPuestos()
	T.enviarMia(player)
end

-- -- Comprar (tienda de venta) -----------------------------------------------------------------------------------------
function T.comprar(player, id, lineaId, n)
	local t = T.tienda(id)
	if not t or t.estado ~= 1 or t.tipo ~= "V" then return aviso(player, "Esa tienda ya está cerrada.") end
	local pos = T.puestos[t.puesto]
	if not pos or not cerca(player:getPosition(), pos, T.VER) then return aviso(player, "Acércate a la tienda.") end
	if t.dueno == player:getGuid() then return aviso(player, "Es tu tienda.") end
	local l
	for _, x in ipairs(T.lineas(id)) do if x.id == lineaId then l = x end end
	if not l or l.cantidad < 1 then return aviso(player, "Eso ya se vendió.") end
	n = math.floor(tonumber(n) or 0)
	local o = Correo.leerLinea(l.linea)
	if not o then return aviso(player, "Eso ya se vendió.") end
	local esApilable = apilable(o.id)
	if not esApilable then n = 1 end
	if n < 1 or n > l.cantidad then return aviso(player, "No quedan tantos.") end
	local total = n * l.precio
	if player:getMoney() + player:getBankBalance() < total then
		return aviso(player, ("Necesitas %s de oro, entre lo que llevas y tu banco."):format(oroTexto(total)))
	end
	local guid, op = player:getGuid(), siguienteOp(player)
	-- 1) se reservan las unidades y se apunta la operación
	local ok = transaccion(function()
		db.query(("UPDATE `otmmo_tienda_lineas` SET `cantidad` = `cantidad` - %d WHERE `id` = %d AND `tienda` = %d AND `cantidad` >= %d"):format(n, l.id, id, n))
		if filas() ~= 1 then return false end
		return nuevaOp(id, l.id, guid, op, "C", n, total, "")
	end)
	if not ok then return aviso(player, "Alguien se te adelantó: vuelve a mirar la tienda.") end
	local opr = opDe(id, guid, op)
	-- 2) a la mochila y el oro fuera (en memoria)
	if esApilable then o.n = n end
	local it = Correo.crearObjeto(o)
	if not it or player:addItemEx(it, false) ~= RETURNVALUE_NOERROR then
		if opr then deshacer(opr) end
		return aviso(player, "No te cabe en la mochila (sitio o peso).")
	end
	if not quitarOro(player, total) then
		if esApilable then player:removeItem(o.id, n) else it:remove() end
		if opr then deshacer(opr) end
		return aviso(player, "No te alcanza el oro.")
	end
	-- 3) guardado; 4) el oro, para el dueño
	if confirmar(player, op) and opr then
		aplicar(opr)
	end
	log("{} compra {} × {} en la tienda {} por {}", player:getName(), n, o.id, id, total)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Compras %s%s por %s de oro."):format(n > 1 and (n .. " ") or "", Correo.nombreDe(o), oroTexto(total))))
	local d = Player(t.dueno)
	if d then
		d:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("%s te compra %s%s por %s de oro."):format(player:getName(), n > 1 and (n .. " ") or "", Correo.nombreDe(o), oroTexto(total))))
		T.enviarMia(d)
	end
	T.ver(player, id)
	quizaAcabada(id)
end

-- -- Vender (a una tienda de compra) -------------------------------------------------------------------------------------
function T.vender(player, id, lineaId, n)
	local t = T.tienda(id)
	if not t or t.estado ~= 1 or t.tipo ~= "C" then return aviso(player, "Esa tienda ya está cerrada.") end
	local pos = T.puestos[t.puesto]
	if not pos or not cerca(player:getPosition(), pos, T.VER) then return aviso(player, "Acércate a la tienda.") end
	if t.dueno == player:getGuid() then return aviso(player, "Es tu tienda.") end
	local l
	for _, x in ipairs(T.lineas(id)) do if x.id == lineaId then l = x end end
	if not l or l.cantidad < 1 then return aviso(player, "Ya no compra eso.") end
	n = math.floor(tonumber(n) or 0)
	if n < 1 or n > l.cantidad then return aviso(player, "No compra tantos.") end
	-- lo que sale de la mochila, unidad a unidad, con sus atributos
	local tomar, falta = {}, n
	for _, it in ipairs(vendibles(player)) do
		if falta > 0 and it:getId() == l.item then
			local k = apilable(l.item) and math.min(falta, it:getCount()) or 1
			tomar[#tomar + 1] = { item = it, n = k, linea = Correo.serializar(it, apilable(l.item) and k or it:getSubType()) }
			falta = falta - k
		end
	end
	if falta > 0 then return aviso(player, "No tienes tantos en la mochila.") end
	local total = n * l.precio
	local guid, op = player:getGuid(), siguienteOp(player)
	local datos = {}
	for _, x in ipairs(tomar) do datos[#datos + 1] = x.linea end
	-- 1) se reserva lo que queda por comprar y el oro, y se apunta la operación
	local ok = transaccion(function()
		db.query(("UPDATE `otmmo_tienda_lineas` SET `cantidad` = `cantidad` - %d WHERE `id` = %d AND `tienda` = %d AND `cantidad` >= %d"):format(n, l.id, id, n))
		if filas() ~= 1 then return false end
		db.query(("UPDATE `otmmo_tiendas` SET `reservado` = `reservado` - %d WHERE `id` = %d AND `estado` = 1 AND `reservado` >= %d"):format(total, id, total))
		if filas() ~= 1 then return false end
		return nuevaOp(id, l.id, guid, op, "V", n, total, table.concat(datos, "\n"))
	end)
	if not ok then return aviso(player, "Alguien se te adelantó: vuelve a mirar la tienda.") end
	local opr = opDe(id, guid, op)
	-- 2) fuera de la mochila; el oro (menos la comisión), al banco
	local hechos = {}
	for _, x in ipairs(tomar) do
		local r = apilable(l.item) and x.item:remove(x.n) or (not apilable(l.item) and x.item:remove())
		if not r then
			for _, h in ipairs(hechos) do
				local it = Correo.crearObjeto(Correo.leerLinea(h.linea))
				if it then player:addItemEx(it, true) end
			end
			if opr then deshacer(opr) end
			return aviso(player, "No se pudo vender. No has perdido nada.")
		end
		hechos[#hechos + 1] = x
	end
	player:setBankBalance(player:getBankBalance() + neto(total))
	if confirmar(player, op) and opr then
		aplicar(opr)
	end
	log("{} vende {} × {} a la tienda {} por {}", player:getName(), n, l.item, id, total)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Vendes %d %s por %s de oro; tras la comisión de la Liga, %s van a tu banco.")
		:format(n, nombreTipo(l.item), oroTexto(total), oroTexto(neto(total)))))
	local d = Player(t.dueno)
	if d then
		d:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("%s te vende %d %s por %s de oro."):format(player:getName(), n, nombreTipo(l.item), oroTexto(total))))
		T.enviarMia(d)
	end
	T.ver(player, id)
	quizaAcabada(id)
end

-- -- Cerrar, salir y dejarla -------------------------------------------------------------------------------------------
function T.cerrar(player)
	local t = deDueno(player:getGuid())
	if not t or t.estado ~= 1 then return aviso(player, "No tienes ninguna tienda abierta.") end
	if not T.liquidar(t.id, "cerrada") then return aviso(player, "Hay una venta a medias: inténtalo en un momento.") end
end

function T.salirYDejar(player)
	local t = deDueno(player:getGuid())
	if not t or t.estado ~= 1 then return aviso(player, "No tienes ninguna tienda abierta.") end
	local pos = T.puestos[t.puesto]
	if not pos or not cerca(player:getPosition(), pos, T.ALCANCE) then return aviso(player, "Vuelve a tu puesto para dejar la tienda.") end
	if Hogar and Hogar.enCombate and Hogar.enCombate(player) then return aviso(player, "No puedes salir en combate.") end
	db.query(("UPDATE `otmmo_tiendas` SET `ausente` = 1, `aspecto` = %s WHERE `id` = %d AND `estado` = 1"):format(q(aspectoDe(player)), t.id))
	log("{} sale y deja abierta la tienda {}", player:getName(), t.id)
	enviar(player, "X")
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if p then p:remove(false) end -- salida normal (evento de salida y guardado)
	end, 300)
end

-- -- Resolver y ronda -----------------------------------------------------------------------------------------------------
-- Ver la cabecera. todo = al arrancar (nadie conectado): no espera a nadie.
function T.resolver(todo)
	local limite = todo and os.time() + 1 or os.time() - 20
	local hechas, deshechas, reintentar = 0, 0, {}
	for _, o in ipairs(cada(("SELECT * FROM `otmmo_tienda_ops` WHERE `creado` <= %d"):format(limite), leerOp)) do
		if storageGuardado(o.jugador) >= o.op then
			if aplicar(o) then hechas = hechas + 1 end
		elseif todo or not Player(o.jugador) then
			if deshacer(o) then deshechas = deshechas + 1 end
		else
			reintentar[o.jugador] = Player(o.jugador)
		end
	end
	for _, p in pairs(reintentar) do
		if remarcar(p) > 0 then p:save() end
	end
	if hechas + deshechas > 0 then
		log("operaciones a medias: {} completadas, {} deshechas", hechas, deshechas)
	end
end

local enPuestoLibre = {} -- [guid] = n del puesto libre que pisa (para no repetir «S»)
local llevaPuesto = {} -- [guid] = true si lleva un puesto de mercader (para no repetir «H»)

local function ronda()
	local ahora = os.time()
	for _, t in ipairs(T.abiertas()) do
		if t.hasta > 0 and t.hasta <= ahora then
			T.liquidar(t.id, "tiempo")
		elseif t.ausente == 0 then
			local p = Player(t.dueno)
			local pos = T.puestos[t.puesto]
			if not p then
				T.liquidar(t.id, "salida") -- salió con una venta a medias: se cierra en cuanto se resuelve
			elseif pos and not cerca(p:getPosition(), pos, T.ALCANCE) then
				T.liquidar(t.id, "lejos")
			end
		elseif not T.npcs[t.id] then
			T.ponerNpc(t)
		end
	end
	local ocupados = {}
	for _, t in ipairs(T.abiertas()) do ocupados[t.puesto] = true end
	local vistos = {}
	for _, p in ipairs(Game.getSpectators(T.CENTRO, false, true, 14, 14, 10, 10)) do
		vistos[p:getGuid()] = true
		local n = puestoDe(p:getPosition())
		local libre = n and not ocupados[n] and n or 0
		if enPuestoLibre[p:getGuid()] ~= libre then
			enPuestoLibre[p:getGuid()] = libre
			enviar(p, "S|" .. libre)
			if libre > 0 and Consejos and Consejos.aviso then Consejos.aviso(p, "tienda") end -- consejo del tutorial (consejos.lua)
		end
		-- «H|1»: lleva un puesto de mercader; solo entonces el cliente marca en el suelo los puestos libres
		local lleva = cuantosPuestos(p) > 0 or nil
		if llevaPuesto[p:getGuid()] ~= lleva then
			llevaPuesto[p:getGuid()] = lleva
			enviar(p, "H|" .. (lleva and "1" or "0"))
		end
	end
	-- quien estaba en un puesto libre y ya no está en la plaza (teletransporte, muerte, otro piso): «S|0», o el aviso
	-- «Estás en un puesto de mercader libre» se le quedaba en pantalla
	for guid, n in pairs(enPuestoLibre) do
		if not vistos[guid] then
			enPuestoLibre[guid] = nil
			local p = n > 0 and Player(guid)
			if p then enviar(p, "S|0") end
		end
	end
end

-- -- Puestos en el mapa ---------------------------------------------------------------------------------------------------
-- Casillas para los puestos alrededor del tablón del mercado: libres, sin casa ni escalera, con sus ocho vecinas libres
-- (en mitad de la plaza, sin cortar ningún paso) y a 3 o más una de otra. Pendiente: posiciones a confirmar con el usuario
-- (salen en el log); cuando estén decididas, se escriben aquí y se marcan en el mapa.
local function libre(pos)
	local t = Tile(pos)
	return t and t:getGround() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_FLOORCHANGE)
		and not t:hasFlag(TILESTATE_TELEPORT) and not t:getHouse() and t:getTopCreature() == nil and t:getItemCount() == 0
end

function T.ponerPuestos()
	T.puestos = {}
	local c = T.CENTRO
	for d = 2, 12 do
		for dy = -d, d do
			for dx = -d, d do
				if #T.puestos < T.N_PUESTOS and math.max(math.abs(dx), math.abs(dy)) == d then
					local p = Position(c.x + dx, c.y + dy, c.z)
					local ok = libre(p)
					for vy = -1, 1 do
						for vx = -1, 1 do
							if ok and (vx ~= 0 or vy ~= 0) and not libre(Position(p.x + vx, p.y + vy, p.z)) then ok = false end
						end
					end
					for _, o in ipairs(T.puestos) do
						if ok and math.max(math.abs(o.x - p.x), math.abs(o.y - p.y)) < 3 then ok = false end
					end
					if ok then T.puestos[#T.puestos + 1] = p end
				end
			end
		end
	end
	for n, p in ipairs(T.puestos) do log("puesto {} en {}", n, p:toString()) end
	if #T.puestos < T.N_PUESTOS then logger.warn("[Tiendas] solo {} puestos libres alrededor del tablón", #T.puestos) end
end

-- -- Eventos ----------------------------------------------------------------------------------------------------------------
local op = CreatureEvent("TiendasOpcode")
function op.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= T.OPCODE then return end
	local c, resto = buffer:match("^(%a)|?(.*)$")
	if c == "P" then
		enviar(player, T.textoPuestos())
		T.enviarMia(player)
	elseif c == "E" then
		T.editor(player, tonumber(resto))
	elseif c == "O" then
		local n, tipo, titulo, refs = resto:match("^(%d+)|([VC])|([^|]*)|?(.*)$")
		if n then T.abrir(player, tonumber(n), tipo, titulo, refs) end
	elseif c == "V" then
		T.ver(player, tonumber(resto))
	elseif c == "C" or c == "S" then
		local id, linea, n = resto:match("^(%d+)|(%d+)|(%d+)$")
		if id then
			if c == "C" then T.comprar(player, tonumber(id), tonumber(linea), tonumber(n)) else T.vender(player, tonumber(id), tonumber(linea), tonumber(n)) end
		end
	elseif c == "Q" then
		T.cerrar(player)
	elseif c == "D" then
		T.salirYDejar(player)
	end
end
op:register()

local entrar = CreatureEvent("TiendasLogin")
function entrar.onLogin(player)
	player:registerEvent("TiendasOpcode")
	local t = deDueno(player:getGuid())
	if t and t.estado == 1 and t.ausente == 1 then -- vuelve el dueño: fuera el NPC, la tienda sigue con él
		quitarNpc(t.id)
		db.query(("UPDATE `otmmo_tiendas` SET `ausente` = 0 WHERE `id` = %d"):format(t.id))
		local pos = T.puestos[t.puesto]
		if pos and not cerca(player:getPosition(), pos, T.ALCANCE) then
			player:teleportTo(pos, false)
		end
	end
	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if p then
			enviar(p, T.textoPuestos())
			T.enviarMia(p)
		end
	end, 2000)
	return true
end
entrar:register()

local salir = CreatureEvent("TiendasLogout")
function salir.onLogout(player)
	enPuestoLibre[player:getGuid()] = nil
	llevaPuesto[player:getGuid()] = nil
	remarcar(player) -- el guardado de la salida lleva la última operación (ver correo.lua)
	local t = deDueno(player:getGuid())
	if t and t.estado == 1 and t.ausente == 0 then
		T.liquidar(t.id, "salida")
	elseif t and t.ausente == 1 then
		local id = t.id
		addEvent(function() -- cuando el personaje ya no ocupa la casilla
			local x = T.tienda(id)
			if x and x.estado == 1 and x.ausente == 1 then T.ponerNpc(x) T.avisarPuestos() end
		end, 500)
	end
	return true
end
salir:register()

local reloj = GlobalEvent("TiendasRonda")
local vueltas = 0
function reloj.onThink(interval)
	vueltas = vueltas + 1
	ronda()
	if vueltas % 30 == 0 then T.resolver(false) end
	return true
end
reloj:interval(2000)
reloj:register()

local arranque = GlobalEvent("TiendasArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_tiendas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `dueno` INT NOT NULL, `dueno_nombre` VARBINARY(64) NOT NULL,
		`cuenta` INT NOT NULL, `puesto` TINYINT NOT NULL, `tipo` CHAR(1) NOT NULL, `titulo` VARBINARY(80) NOT NULL DEFAULT '',
		`estado` TINYINT NOT NULL DEFAULT 0, `creada` INT NOT NULL, `hasta` INT NOT NULL DEFAULT 0, `cerrada` INT NOT NULL DEFAULT 0,
		`motivo` VARCHAR(16) NOT NULL DEFAULT '', `ausente` TINYINT NOT NULL DEFAULT 0, `aspecto` VARCHAR(64) NOT NULL DEFAULT '',
		`ganado` BIGINT NOT NULL DEFAULT 0, `reservado` BIGINT NOT NULL DEFAULT 0,
		KEY `estado` (`estado`), KEY `dueno` (`dueno`, `estado`), KEY `puesto` (`puesto`, `estado`)) ENGINE=InnoDB]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_tienda_lineas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `tienda` INT NOT NULL, `orden` TINYINT NOT NULL, `item` INT NOT NULL,
		`linea` BLOB NOT NULL, `cantidad` INT NOT NULL, `precio` INT NOT NULL, `recibidos` BLOB NOT NULL,
		KEY `tienda` (`tienda`)) ENGINE=InnoDB]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_tienda_ops` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `tienda` INT NOT NULL, `linea` INT NOT NULL, `jugador` INT NOT NULL,
		`op` INT NOT NULL, `tipo` CHAR(1) NOT NULL, `n` INT NOT NULL, `total` BIGINT NOT NULL, `datos` BLOB NOT NULL,
		`creado` INT NOT NULL, KEY `tienda` (`tienda`), KEY `jugador` (`jugador`)) ENGINE=InnoDB]])
	T.resolver(true)
	addEvent(function() -- con el mapa ya cargado (como los buzones del correo)
		T.ponerPuestos()
		for _, t in ipairs(T.abiertas()) do
			if t.ausente == 1 then T.ponerNpc(t) end
		end
	end, 3000)
	return true
end
arranque:register()
