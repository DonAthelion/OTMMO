-- Casa de subastas de Vigilia (vault OT-MMO/mercado/casa-de-subastas.md). Sustituye al tablón de precio fijo
-- (mercado/mercado.lua, retirado): mismo objeto 23548 con actionid 46201 en la Plaza del Mercado (1526,1428,7) y mismo
-- opcode 104. Pujas al estilo WoW: puja inicial, compra directa opcional, 12/24/48 h, cierre seco (sin prórroga).
--
-- Reglas (decisiones del usuario, 5-nov): depósito 0,5 % de la base por cada 12 h (mín. 1, máx. 500) que solo se
-- pierde si no se vende (vendida: se devuelve con el cobro; cancelada o caducada: se pierde) · el oro de la puja se
-- RETIENE al pujar y vuelve al instante por carta de la Liga al ser superado · no se puja ni se compra lo propio ni lo
-- de otro personaje de la misma cuenta (ni contra su puja) · puja mínima +5 % (mín. +1) · comisión 5 % al vendedor ·
-- 12 subastas por personaje · todo se ENTREGA por Correo.cartaSistema, con los atributos completos (calidad, tier y
-- gemas: Correo.serializar). Historial de precios por objeto (mediana y última de las últimas S.HISTORIAL ventas de
-- ese item id y calidad) en el detalle y al elegir qué vender.
--
-- Seguridad del oro y los objetos (el patrón de correo.lua y tiendas.lua): lo que SALE de un jugador va en una
-- operación con número (storage S.ST_OP). 1) Una transacción deja la subasta como se quiere y apunta la operación en
-- otmmo_subastas_ops (con lo necesario para deshacerla). 2) Se toca la mochila/oro en memoria, ST_OP = n, save.
-- 3) Si ST_OP = n llegó a player_storage (el guardado de Canary va en una transacción con los objetos), se aplica:
-- cartas de devolución, entregas. Si no, S.resolver (al arrancar y cada minuto) la aplica cuando llegue o la deshace si el
-- jugador ya no está. Una subasta con una operación a medias no acepta pujas ni se cierra hasta resolverla.
--
-- Opcode extendido 104 (texto cp1252; | ^ ~ separan y se quitan de lo que escribe el jugador):
--   servidor → «O» abrir la ventana · «X» cerrarla · «N|texto» aviso
--              «Y|oro^activas^max^comision^incremento^depMil^depMin^depMax^cdMinPct^precioMax^nivelVender»
--              «R|total|pagina|paginas|f1~f2…»  f = id^itemId^cant^nombre^calidad^nivel^segundos^pujaActual^nPujas^
--                   compraDirecta^vendedor^mia^soyPostor^tier^sub^gemas^pujaMinima
--              «K|todas^c1^c2^c3^c4^c5^c6^c7»  cuántas hay por categoría con los filtros actuales (salvo la categoría)
--              «D|id|n^mediana^ultima|linea\nlinea…»  detalle (tooltip) de una subasta
--              «M|m1~m2…»  mochila vendible: clave^itemId^cant^nombre^calidad^nivel^sub^gemas^tier^resumen
--              «H|itemId^calidad^n^mediana^ultima»  historial para el objeto que se va a vender
--              «S|s1~s2…»  mis subastas: id^itemId^cant^nombre^calidad^estado^segundos^puja^compraDirecta^nota^nPujas^
--                   rol (V vendo · P voy ganando)^tier^pujaMinima
--   cliente  → «A» abrir/refrescar · «Q|nombre^cat^sub^calMin^nivMin^nivMax^pMin^pMax^soloCD^orden^dir^pagina^sinPujas^mias»
--              «V|clave|itemId|cant|horas|pujaIni|compraDir» publicar · «P|id|monto» pujar · «C|id» comprar ya
--              «X|id» cancelar · «T|id» detalle · «H|clave» historial de un objeto de la mochila

Subastas = Subastas or {}
local S = Subastas

S.OPCODE = 104
S.ST_OP = 48104
S.ITEM = 23548 -- «arena leaderboard», el tablero de pie del antiguo tablón
S.POS = Position(1526, 1428, 7) -- la casilla del tablón: tiendas.lua (T.CENTRO) también la usa
S.AID = 46201
S.ALCANCE = 3
S.HORAS = { [12] = true, [24] = true, [48] = true }
S.COMISION = 5 -- %
S.INCREMENTO = 5 -- % sobre la puja actual (mín. 1 oro)
S.DEP_MIL = 5 -- 0,5 % por cada 12 h
S.DEP_MIN, S.DEP_MAX = 1, 500
S.CD_MIN_PCT = 120 -- la compra directa, al menos la puja inicial × 1,2
S.MAX_ACTIVAS = 12
S.PRECIO_MAX = 10000000 -- = Correo.MAX_ORO
S.NIVEL_VENDER = 10
S.ESPERA_MS = 1000
S.POR_PAGINA = 20
S.HISTORIAL = 10
S.MIGRADA_HORAS = 48
S.MONEDAS = { [3031] = true, [3035] = true, [3043] = true }

-- estado: 0 activa · 1 vendida · 2 caducada sin postor · 3 cancelada · 8 comprándose (op C a medias) · 9 publicándose
S.CATEGORIAS = { "Armas", "Armaduras", "Anillos y amuletos", "Gemas", "Materiales", "Consumibles", "Otros" }
S.SUB = {
	[1] = "Una mano", [2] = "Dos manos", [3] = "Distancia", [4] = "Varita o bastón", [5] = "Munición",
	[11] = "Casco", [12] = "Peto", [13] = "Piernas", [14] = "Botas", [15] = "Escudo", [16] = "Libro",
	[21] = "Anillo", [22] = "Amuleto", [31] = "Gema", [41] = "Material", [51] = "Consumible",
}
S.CALIDADES = { [0] = "Común", "Poco común", "Rara", "Épica", "Legendaria" }
-- Nombres en español de lo que más se vende (los de Tibia vienen en inglés), los mismos que tenía el tablón.
S.NOMBRES = { [5880] = "mineral de hierro", [5901] = "madera", [3736] = "hierba estrella", [3115] = "hueso",
	[3110] = "lingote de hierro", [5941] = "mango", [7876] = "poción de vida pequeña", [266] = "poción de vida",
	[268] = "poción de maná", [3457] = "pala", [3003] = "cuerda", [5878] = "cuero", [3577] = "carne",
	[940] = "pan de turba", [3740] = "flor de ciénaga", [3737] = "junco" } -- materiales de las Marismas (recoleccion.lua)
S.CONSUMIBLES = { [7876] = true, [266] = true, [268] = true, [5941] = true, -- pociones y comida común (Canary no marca la comida)
	[3577] = true, [3578] = true, [3582] = true, [3583] = true, [3585] = true, [3600] = true, [3601] = true, [3606] = true, [3607] = true }

S.ritmo = S.ritmo or {} -- [guid] = systemTime() de la última acción
S.filtros = S.filtros or {} -- [guid] = última búsqueda (para refrescar tras una acción)

local function log(fmt, ...)
	logger.info("[Subastas] " .. fmt, ...)
end

local function cp(s)
	s = tostring(s or "")
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

local function limpio(s)
	return (tostring(s or ""):gsub("[|^~%c]", ""))
end

local function q(s)
	return db.escapeString(s or "")
end

local function hex(s)
	return (tostring(s or ""):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end
local function unhex(s)
	return (tostring(s or ""):gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end))
end

local function enviar(player, texto)
	player:sendExtendedOpcode(S.OPCODE, cp(texto))
end

local function aviso(player, texto)
	enviar(player, "N|" .. limpio(cp(texto)))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function oroTexto(n)
	local s = tostring(math.floor(n or 0))
	return (s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", ""))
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

local function numero(sql)
	return uno(sql, function(r) return Result.getNumber(r, "n") end) or 0
end

local function filas()
	return numero("SELECT ROW_COUNT() AS `n`")
end

local function transaccion(f)
	if not db.query("START TRANSACTION") then return false end
	local ok, r = pcall(f)
	if ok and r then
		return db.query("COMMIT") and true or false
	end
	db.query("ROLLBACK")
	if not ok then logger.error("[Subastas] {}", tostring(r)) end
	return false
end

-- -- Reglas de dinero ------------------------------------------------------------------------------------------------
function S.deposito(base, horas)
	return math.max(S.DEP_MIN, math.min(S.DEP_MAX, math.floor(base * S.DEP_MIL / 1000 * horas / 12 + 0.5)))
end

function S.comision(precio)
	return math.floor(precio * S.COMISION / 100)
end

local function pujaMinima(s)
	if s.nPujas == 0 or s.postor == 0 then return s.pujaInicial end
	return s.pujaActual + math.max(1, math.ceil(s.pujaActual * S.INCREMENTO / 100))
end
S.pujaMinima = pujaMinima

local function quitarOro(player, monto)
	if monto <= 0 then return true end
	if player:getMoney() + player:getBankBalance() < monto then return false end
	return player:removeMoneyBank(monto)
end

local function devolverOro(player, monto)
	if monto > 0 then player:setBankBalance(player:getBankBalance() + monto) end
end

local function oroDe(player)
	return player:getMoney() + player:getBankBalance()
end

-- -- Operaciones numeradas (correo.lua) --------------------------------------------------------------------------------
local function storageGuardado(guid)
	return uno(("SELECT `value` FROM `player_storage` WHERE `player_id` = %d AND `key` = %d"):format(guid, S.ST_OP),
		function(r) return Result.getNumber(r, "value") end) or 0
end

local function siguienteOp(player)
	return math.max(0, player:getStorageValue(S.ST_OP)) + 1
end

local function confirmar(player, n)
	player:setStorageValue(S.ST_OP, n)
	if S.antesDeGuardar then S.antesDeGuardar(player, n) end -- solo para el arnés de pruebas
	player:save()
	return storageGuardado(player:getGuid()) >= n
end

local function remarcar(player)
	local v = player:getStorageValue(S.ST_OP)
	if v > 0 then player:setStorageValue(S.ST_OP, v) end
	return v
end

local function nuevaOp(subasta, guid, n, tipo, monto, datos)
	return db.query(("INSERT INTO `otmmo_subastas_ops` (`subasta`, `jugador`, `op`, `tipo`, `monto`, `datos`, `creado`) VALUES (%d, %d, %d, %s, %d, %s, %d)")
		:format(subasta, guid, n, q(tipo), monto, q(datos or ""), os.time()))
end

local function leerOp(r)
	return { id = Result.getNumber(r, "id"), subasta = Result.getNumber(r, "subasta"), jugador = Result.getNumber(r, "jugador"),
		op = Result.getNumber(r, "op"), tipo = Result.getString(r, "tipo"), monto = Result.getNumber(r, "monto"),
		datos = Result.getString(r, "datos"), creado = Result.getNumber(r, "creado") }
end

local function opDe(subasta, guid, n)
	return uno(("SELECT * FROM `otmmo_subastas_ops` WHERE `subasta` = %d AND `jugador` = %d AND `op` = %d"):format(subasta, guid, n), leerOp)
end

local function opsPendientes(subasta)
	return numero(("SELECT COUNT(*) AS `n` FROM `otmmo_subastas_ops` WHERE `subasta` = %d"):format(subasta))
end

-- -- Filas ------------------------------------------------------------------------------------------------------------
local function leer(r)
	return {
		id = Result.getNumber(r, "id"), vendedor = Result.getNumber(r, "vendedor"), vendedorNombre = Result.getString(r, "vendedor_nombre"),
		cuenta = Result.getNumber(r, "cuenta"), item = Result.getNumber(r, "item_id"), cantidad = Result.getNumber(r, "cantidad"),
		nombre = Result.getString(r, "nombre"), attrs = Result.getString(r, "attrs"), categoria = Result.getNumber(r, "categoria"),
		sub = Result.getNumber(r, "subcategoria"), calidad = Result.getNumber(r, "calidad"), nivel = Result.getNumber(r, "nivel_req"),
		gemas = Result.getNumber(r, "gemas"), tier = Result.getNumber(r, "tier"),
		pujaInicial = Result.getNumber(r, "puja_inicial"), compra = Result.getNumber(r, "compra_directa"),
		pujaActual = Result.getNumber(r, "puja_actual"), postor = Result.getNumber(r, "postor"),
		postorNombre = Result.getString(r, "postor_nombre"), postorCuenta = Result.getNumber(r, "postor_cuenta"),
		nPujas = Result.getNumber(r, "n_pujas"), deposito = Result.getNumber(r, "deposito"), horas = Result.getNumber(r, "horas"),
		creado = Result.getNumber(r, "creado"), vence = Result.getNumber(r, "vence"), estado = Result.getNumber(r, "estado"),
		precioFinal = Result.getNumber(r, "precio_final"), cerradaEn = Result.getNumber(r, "cerrada_en"),
	}
end

function S.subasta(id)
	return uno(("SELECT * FROM `otmmo_subastas` WHERE `id` = %d"):format(id), leer)
end

-- -- Objetos ----------------------------------------------------------------------------------------------------------
local function tipoNombre(id)
	if S.NOMBRES[id] then return S.NOMBRES[id] end
	local t = ItemType(id)
	local n = t and t:getName() or ""
	return n ~= "" and n or ("objeto " .. id)
end

local function nombreItem(item)
	local n = item:hasAttribute(ITEM_ATTRIBUTE_NAME) and item:getAttribute(ITEM_ATTRIBUTE_NAME) or ""
	n = tostring(n or "")
	return limpio(cp(n ~= "" and n or tipoNombre(item:getId())))
end

local SIN_ACENTO = { [225] = "a", [224] = "a", [228] = "a", [233] = "e", [232] = "e", [235] = "e", [237] = "i", [236] = "i",
	[239] = "i", [243] = "o", [242] = "o", [246] = "o", [250] = "u", [249] = "u", [252] = "u", [241] = "n", [231] = "c",
	[193] = "a", [201] = "e", [205] = "i", [211] = "o", [218] = "u", [220] = "u", [209] = "n" }
-- Texto de búsqueda: minúsculas, sin acentos, solo letras, números y espacios (cp1252 o UTF-8 de entrada).
function S.normalizar(s)
	s = cp(s):lower()
	s = s:gsub("[\128-\255]", function(c) return SIN_ACENTO[c:byte()] or "" end)
	return (s:gsub("[^%w ]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local function bandera(sp, nombre)
	local v = rawget(_G, nombre)
	return v and bit.band(sp, v) ~= 0
end

local function arma(nombre, wt)
	local v = rawget(_G, nombre)
	return v ~= nil and wt == v
end

-- Categoría y subcategoría de un objeto (se guardan al publicar; no se recalculan al buscar).
function S.clasificar(id, aid)
	if Gemas and Gemas.de and Gemas.de(id) then return 4, 31 end
	local t = ItemType(id)
	local wt, sp = t:getWeaponType(), t:getSlotPosition()
	local f = Equipo and Equipo.fila and Equipo.fila(id)
	if arma("WEAPON_SHIELD", wt) or (f and f.tipo == "escudo") then return 2, 15 end
	if f and f.tipo == "libro" then return 2, 16 end
	if arma("WEAPON_AMMO", wt) or arma("WEAPON_MISSILE", wt) then return 1, 5 end
	if arma("WEAPON_DISTANCE", wt) then return 1, 3 end
	if arma("WEAPON_WAND", wt) then return 1, 4 end
	if arma("WEAPON_SWORD", wt) or arma("WEAPON_CLUB", wt) or arma("WEAPON_AXE", wt) or arma("WEAPON_FIST", wt) or (f and f.tipo == "arma") then
		return 1, bandera(sp, "SLOTP_TWO_HAND") and 2 or 1
	end
	if bandera(sp, "SLOTP_HEAD") then return 2, 11 end
	if bandera(sp, "SLOTP_ARMOR") then return 2, 12 end
	if bandera(sp, "SLOTP_LEGS") then return 2, 13 end
	if bandera(sp, "SLOTP_FEET") then return 2, 14 end
	if bandera(sp, "SLOTP_RING") then return 3, 21 end
	if bandera(sp, "SLOTP_NECKLACE") then return 3, 22 end
	if S.CONSUMIBLES[id] or t:isRune() or t:isFluidContainer() or (aid or 0) > 0 then return 6, 51 end
	if t:isStackable() then return 5, 41 end
	return 7, 0
end

function S.nivelDe(id)
	local f = Equipo and Equipo.fila and Equipo.fila(id)
	if f and (f.nivel or 0) > 0 then return f.nivel end
	local t = ItemType(id)
	return t.getRequiredLevel and t:getRequiredLevel() or 0
end

local function contarGemas(s)
	local n = 0
	for x in tostring(s or ""):gmatch("%d+") do
		if tonumber(x) > 0 then n = n + 1 end
	end
	return n
end

-- Lo que se puede subastar de la mochila, en un orden estable (la clave es la posición en esta lista).
local function vendibles(player)
	local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
	local l = {}
	if not mochila or not mochila:isContainer() then return l end
	for _, it in ipairs(mochila:getItems(true)) do
		if not it:isContainer() and not S.MONEDAS[it:getId()] and it:getType():isPickupable()
			and not (Correo and Correo.noViaja and Correo.noViaja(player, it)) then
			l[#l + 1] = it
		end
	end
	return l
end

-- Datos de un objeto para la lista: calidad, tier, gemas, nivel, categoría.
local function ficha(item)
	local id = item:getId()
	local calidad = tonumber(item:getCustomAttribute("calidad")) or 0
	local tier = item.getTier and item:getTier() or 0
	if (tier or 0) == 0 then tier = calidad end
	local aid = item:getActionId()
	local cat, sub = S.clasificar(id, aid)
	return { id = id, calidad = calidad, tier = tier, gemas = contarGemas(item:getCustomAttribute("gemas")), nivel = S.nivelDe(id),
		cat = cat, sub = sub, nombre = nombreItem(item) }
end

local function valorPrincipal(item)
	local t = item:getType()
	local function v(attr, base)
		if item:hasAttribute(attr) then return tonumber(item:getAttribute(attr)) or 0 end
		return base
	end
	local arm = v(ITEM_ATTRIBUTE_ARMOR, t:getArmor())
	local atk = v(ITEM_ATTRIBUTE_ATTACK, t:getAttack())
	local def = v(ITEM_ATTRIBUTE_DEFENSE, t:getDefense())
	if arma("WEAPON_SHIELD", t:getWeaponType()) and def > 0 then return "Defensa " .. def end
	if atk > 0 then return ("Ataque %d%s"):format(atk, def > 0 and (" · Defensa " .. def) or "") end
	if arm > 0 then return "Armadura " .. arm end
	if def > 0 then return "Defensa " .. def end
	return nil
end

-- «Épica · Nivel 28 · Armadura 14 · 2 gemas»
local function resumen(item, f)
	local partes = {}
	if f.calidad > 0 then partes[#partes + 1] = S.CALIDADES[f.calidad] or "" end
	if f.sub > 0 then partes[#partes + 1] = S.SUB[f.sub] end
	if f.nivel > 0 then partes[#partes + 1] = "Nivel " .. f.nivel end
	local vp = valorPrincipal(item)
	if vp then partes[#partes + 1] = vp end
	if f.gemas > 0 then partes[#partes + 1] = f.gemas == 1 and "1 gema" or (f.gemas .. " gemas") end
	if item:getCount() > 1 then partes[#partes + 1] = "x" .. item:getCount() end
	return table.concat(partes, " · ")
end

-- -- Historial de precios ---------------------------------------------------------------------------------------------
-- Precio por unidad de las últimas S.HISTORIAL ventas de ese objeto con esa calidad: n, mediana, última.
function S.historial(itemId, calidad)
	local precios = cada(("SELECT `precio_final`, `cantidad` FROM `otmmo_subastas` WHERE `item_id` = %d AND `calidad` = %d AND `estado` = 1 ORDER BY `cerrada_en` DESC, `id` DESC LIMIT %d")
		:format(itemId, calidad or 0, S.HISTORIAL), function(r)
		return math.floor(Result.getNumber(r, "precio_final") / math.max(1, Result.getNumber(r, "cantidad")))
	end)
	if #precios == 0 then return 0, 0, 0 end
	local ultima = precios[1]
	table.sort(precios)
	local n = #precios
	local mediana = n % 2 == 1 and precios[(n + 1) / 2] or math.floor((precios[n / 2] + precios[n / 2 + 1]) / 2)
	return n, mediana, ultima
end

-- -- Entregas por carta de la Liga -------------------------------------------------------------------------------------
-- Dentro de la transacción de quien llama. El oro de más de Correo.MAX_ORO va en varias cartas.
local function carta(guid, nombre, asunto, cuerpo, lineas, oro)
	local max = (Correo and Correo.MAX_ORO) or 10000000
	oro = math.max(0, math.floor(oro or 0))
	local primera = true
	repeat
		local o = math.min(oro, max)
		if not Correo.cartaSistema(guid, nombre, asunto, cuerpo, primera and (lineas or {}) or {}, o) then return false end
		oro = oro - o
		primera = false
	until oro <= 0
	return true
end

local function nombreDe(s)
	return s.nombre ~= "" and s.nombre or tipoNombre(s.item)
end

local function lote(s)
	return s.cantidad > 1 and ("%s x%d"):format(nombreDe(s), s.cantidad) or nombreDe(s)
end

local function avisarJugador(guid, texto)
	local p = Player(guid)
	if p then
		aviso(p, texto)
		if Correo and Correo.icono then Correo.icono(p) end
	end
end

-- Cierre de una subasta (vence o compra ya): estado, el objeto a quien toca y el oro al vendedor. cierreSQL va DENTRO
-- de la transacción de quien llama; `desde` = estado en que tiene que estar (0 al vencer, 8 al confirmar una compra ya).
local function cierreSQL(s, desde, motivo)
	local vendida = s.postor ~= 0
	local precio = s.pujaActual
	local neto = precio - S.comision(precio)
	db.query(("UPDATE `otmmo_subastas` SET `estado` = %d, `precio_final` = %d, `cerrada_en` = %d, `entregada` = 1 WHERE `id` = %d AND `estado` = %d")
		:format(vendida and 1 or 2, vendida and precio or 0, os.time(), s.id, desde))
	if filas() ~= 1 then return false end
	if vendida then
		if not carta(s.postor, s.postorNombre, "Subasta ganada", ("Ganaste la subasta de %s por %s de oro (%s). Aquí lo tienes."):format(lote(s),
			oroTexto(precio), motivo == "compra" and "compra directa" or "al cerrar"), { s.attrs }, 0) then return false end
		return carta(s.vendedor, s.vendedorNombre, "Subasta vendida", ("Vendiste %s por %s de oro. Comisión de la Liga (%d %%): %s. Te devolvemos el depósito (%s). Cobras %s."):format(
			lote(s), oroTexto(precio), S.COMISION, oroTexto(S.comision(precio)), oroTexto(s.deposito), oroTexto(neto + s.deposito)), {}, neto + s.deposito)
	end
	return carta(s.vendedor, s.vendedorNombre, "Subasta caducada", ("Nadie pujó por %s. Te lo devolvemos; el depósito (%s) se pierde."):format(lote(s), oroTexto(s.deposito)),
		{ s.attrs }, 0)
end

local function avisarCierre(s, motivo)
	if s.postor ~= 0 then
		log("subasta {} cerrada ({}): {} x{} de {} a {} por {} (comisión {}, depósito {} devuelto)", s.id, motivo, s.item, s.cantidad, s.vendedorNombre,
			s.postorNombre, s.pujaActual, S.comision(s.pujaActual), s.deposito)
		avisarJugador(s.postor, ("Ganaste la subasta de %s por %s de oro: está en el correo."):format(lote(s), oroTexto(s.pujaActual)))
		avisarJugador(s.vendedor, ("Vendiste %s por %s de oro: el cobro está en el correo."):format(lote(s), oroTexto(s.pujaActual)))
	else
		log("subasta {} caducada sin postor: {} x{} vuelve a {} (depósito {} perdido)", s.id, s.item, s.cantidad, s.vendedorNombre, s.deposito)
		avisarJugador(s.vendedor, ("Tu subasta de %s caducó sin pujas: el objeto está en el correo."):format(lote(s)))
	end
end

local function cerrar(s, desde, motivo)
	if not transaccion(function() return cierreSQL(s, desde, motivo) end) then return false end
	avisarCierre(s, motivo)
	return true
end

function S.cerrarVencidas()
	local n = 0
	for _, s in ipairs(cada(("SELECT * FROM `otmmo_subastas` WHERE (`estado` = 0 AND `vence` <= %d) OR `estado` = 8 ORDER BY `vence` LIMIT 200"):format(os.time()), leer)) do
		-- 8 sin operación pendiente = compra ya confirmada cuyo cierre no llegó a hacerse (no debería pasar)
		if opsPendientes(s.id) == 0 and cerrar(s, s.estado, s.estado == 8 and "compra" or "vence") then n = n + 1 end
	end
	return n
end

-- -- Aplicar / deshacer operaciones ------------------------------------------------------------------------------------
local function datosPrev(s, nueva)
	return table.concat({ s.postor, s.pujaActual, hex(s.postorNombre), s.postorCuenta, nueva, s.nPujas }, "^")
end

local function leerPrev(d)
	local f = {}
	for x in (tostring(d or "") .. "^"):gmatch("(.-)%^") do f[#f + 1] = x end
	return { postor = tonumber(f[1]) or 0, puja = tonumber(f[2]) or 0, nombre = unhex(f[3] or ""), cuenta = tonumber(f[4]) or 0,
		nueva = tonumber(f[5]) or 0, nPujas = tonumber(f[6]) or 0 }
end

local function aplicar(o)
	local s = S.subasta(o.subasta)
	local prev = leerPrev(o.datos)
	local avisos, cerrada = {}, nil
	local ok = transaccion(function()
		if o.tipo == "V" then
			db.query(("UPDATE `otmmo_subastas` SET `estado` = 0, `vence` = %d + `horas` * 3600 WHERE `id` = %d AND `estado` = 9"):format(os.time(), o.subasta))
		elseif o.tipo == "P" or o.tipo == "C" then
			if prev.postor ~= 0 and prev.postor ~= o.jugador and prev.puja > 0 then
				if not carta(prev.postor, prev.nombre, "Puja superada", ("Te superaron la puja por %s. Te devolvemos tus %s de oro."):format(s and lote(s) or "una subasta",
					oroTexto(prev.puja)), {}, prev.puja) then return false end
				avisos[#avisos + 1] = { prev.postor, ("Te superaron la puja por %s: tus %s de oro están en el correo."):format(s and lote(s) or "una subasta", oroTexto(prev.puja)) }
			end
			db.query(("INSERT INTO `otmmo_subastas_pujas` (`subasta`, `jugador`, `jugador_nombre`, `monto`, `compra`, `momento`) VALUES (%d, %d, %s, %d, %d, %d)")
				:format(o.subasta, o.jugador, q(s and s.postorNombre or ""), prev.nueva, o.tipo == "C" and 1 or 0, os.time()))
		end
		db.query(("DELETE FROM `otmmo_subastas_ops` WHERE `id` = %d"):format(o.id))
		if filas() ~= 1 then return false end
		if o.tipo == "C" then -- la compra ya cierra en la misma transacción
			cerrada = S.subasta(o.subasta)
			return cerrada ~= nil and cierreSQL(cerrada, 8, "compra")
		end
		return true
	end)
	if not ok then return false end
	for _, a in ipairs(avisos) do avisarJugador(a[1], a[2]) end
	if cerrada then avisarCierre(cerrada, "compra") end
	return true
end

local function deshacer(o)
	local prev = leerPrev(o.datos)
	return transaccion(function()
		if o.tipo == "V" then
			db.query(("DELETE FROM `otmmo_subastas` WHERE `id` = %d AND `estado` = 9"):format(o.subasta))
		elseif o.tipo == "P" or o.tipo == "C" then
			db.query(("UPDATE `otmmo_subastas` SET `estado` = 0, `postor` = %d, `puja_actual` = %d, `postor_nombre` = %s, `postor_cuenta` = %d, `n_pujas` = %d WHERE `id` = %d AND `postor` = %d AND `estado` IN (0, 8)")
				:format(prev.postor, prev.puja, q(prev.nombre), prev.cuenta, prev.nPujas, o.subasta, o.jugador))
		end
		db.query(("DELETE FROM `otmmo_subastas_ops` WHERE `id` = %d"):format(o.id))
		return filas() == 1
	end)
end

function S.resolver(todo)
	local limite = todo and os.time() + 1 or os.time() - 20
	local hechas, deshechas, reintentar = 0, 0, {}
	for _, o in ipairs(cada(("SELECT * FROM `otmmo_subastas_ops` WHERE `creado` <= %d"):format(limite), leerOp)) do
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

-- -- Comprobaciones comunes -------------------------------------------------------------------------------------------
local function cerca(player)
	local p = player:getPosition()
	return p.z == S.POS.z and math.max(math.abs(p.x - S.POS.x), math.abs(p.y - S.POS.y)) <= S.ALCANCE
end

local function aTiempo(player)
	local g, ahora = player:getGuid(), systemTime()
	if S.ritmo[g] and ahora - S.ritmo[g] < S.ESPERA_MS then
		aviso(player, "Espera un momento entre dos acciones.")
		return false
	end
	S.ritmo[g] = ahora
	return true
end

local function activas(guid)
	return numero(("SELECT COUNT(*) AS `n` FROM `otmmo_subastas` WHERE `vendedor` = %d AND `estado` IN (0, 8, 9)"):format(guid))
end

-- -- Publicar ---------------------------------------------------------------------------------------------------------
function S.publicar(player, clave, itemId, cantidad, horas, ini, cd)
	ini, cd, cantidad = math.floor(tonumber(ini) or 0), math.floor(tonumber(cd) or 0), math.floor(tonumber(cantidad) or 0)
	if player:getLevel() < S.NIVEL_VENDER then
		return aviso(player, ("Necesitas nivel %d para vender en la casa de subastas."):format(S.NIVEL_VENDER))
	end
	if activas(player:getGuid()) >= S.MAX_ACTIVAS then
		return aviso(player, ("Ya tienes %d subastas activas."):format(S.MAX_ACTIVAS))
	end
	if not S.HORAS[horas] then return aviso(player, "La duración es de 12, 24 o 48 horas.") end
	if ini < 1 or ini > S.PRECIO_MAX then
		return aviso(player, ("La puja inicial va de 1 a %s de oro."):format(oroTexto(S.PRECIO_MAX)))
	end
	if cd ~= 0 and (cd < math.ceil(ini * S.CD_MIN_PCT / 100) or cd > S.PRECIO_MAX) then
		return aviso(player, ("La compra directa tiene que ser al menos %s (la puja inicial + 20 %%) y como mucho %s."):format(
			oroTexto(math.ceil(ini * S.CD_MIN_PCT / 100)), oroTexto(S.PRECIO_MAX)))
	end
	local item = vendibles(player)[tonumber(clave) or 0]
	if not item or item:getId() ~= itemId then return aviso(player, "Ese objeto ya no está en tu mochila.") end
	local apilable = ItemType(itemId):isStackable()
	if not apilable then cantidad = 1 end
	if cantidad < 1 or cantidad > item:getCount() then return aviso(player, "No tienes tantos.") end
	local deposito = S.deposito(cd > 0 and cd or ini, horas)
	if oroDe(player) < deposito then
		return aviso(player, ("El depósito es de %s de oro y no te alcanza."):format(oroTexto(deposito)))
	end
	local f = ficha(item)
	local linea = Correo.serializar(item, apilable and cantidad or item:getSubType())
	local guid, op, ahora = player:getGuid(), siguienteOp(player), os.time()
	local id
	-- 1) la subasta, «publicándose», y la operación
	local ok = transaccion(function()
		if not db.query(("INSERT INTO `otmmo_subastas` (`vendedor`, `vendedor_nombre`, `cuenta`, `item_id`, `cantidad`, `nombre`, `nombre_busq`, `attrs`, `categoria`, `subcategoria`, `calidad`, `nivel_req`, `gemas`, `tier`, `puja_inicial`, `compra_directa`, `deposito`, `horas`, `creado`, `vence`, `estado`) VALUES (%d, %s, %d, %d, %d, %s, %s, %s, %d, %d, %d, %d, %d, %d, %d, %d, %d, %d, %d, %d, 9)")
			:format(guid, q(player:getName()), player:getAccountId(), itemId, cantidad, q(f.nombre), q(S.normalizar(f.nombre)), q(linea),
				f.cat, f.sub, f.calidad, f.nivel, f.gemas, f.tier, ini, cd, deposito, horas, ahora, ahora + horas * 3600)) then return false end
		id = tonumber(db.lastInsertId())
		return id and nuevaOp(id, guid, op, "V", deposito, "")
	end)
	if not ok then return aviso(player, "La casa de subastas no está disponible ahora mismo.") end
	local o = opDe(id, guid, op)
	-- 2) el depósito y el objeto, fuera (en memoria)
	if not quitarOro(player, deposito) then
		if o then deshacer(o) end
		return aviso(player, "No te alcanza para el depósito.")
	end
	local quitado = apilable and item:remove(cantidad) or (not apilable and item:remove())
	if not quitado then
		devolverOro(player, deposito)
		if o then deshacer(o) end
		return aviso(player, "No se pudo sacar el objeto de la mochila.")
	end
	-- 3) guardado; 4) la subasta, visible
	if confirmar(player, op) and o then aplicar(o) end
	log("{} publica la subasta {}: {} x{} · inicial {} · directa {} · {} h · depósito {} · gemas {}", player:getName(), id, itemId, cantidad, ini, cd, horas, deposito, f.gemas)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	aviso(player, ("Publicas %s%s por %d h (depósito %s de oro)."):format(f.nombre, cantidad > 1 and (" x" .. cantidad) or "", horas, oroTexto(deposito)))
end

-- -- Pujar y comprar ya -----------------------------------------------------------------------------------------------
local function puedePujar(player, s)
	if not s or s.estado ~= 0 or s.vence <= os.time() then return "Esa subasta ya cerró." end
	if s.vendedor == player:getGuid() then return "Es tu propia subasta." end
	if s.cuenta ~= 0 and s.cuenta == player:getAccountId() then return "Es una subasta de otro personaje de tu cuenta: no puedes pujar." end
	if s.postor ~= 0 and s.postor ~= player:getGuid() and s.postorCuenta ~= 0 and s.postorCuenta == player:getAccountId() then
		return "Otro personaje de tu cuenta va ganando esta subasta: no puedes pujar contra él."
	end
	if opsPendientes(s.id) > 0 then return "Hay una puja confirmándose en esa subasta: vuelve a intentarlo en un momento." end
	return nil
end

-- Deja la subasta con el jugador como postor por `nueva` (tipo P) o comprándose a la compra directa (tipo C) y le cobra.
local function tomar(player, s, nueva, tipo)
	local guid, op = player:getGuid(), siguienteOp(player)
	local cobro = (s.postor == guid) and (nueva - s.pujaActual) or nueva -- sobre su propia puja, solo la diferencia
	if oroDe(player) < cobro then
		return aviso(player, ("Necesitas %s de oro, entre lo que llevas y tu banco."):format(oroTexto(cobro)))
	end
	local ok = transaccion(function()
		db.query(("UPDATE `otmmo_subastas` SET `estado` = %d, `puja_actual` = %d, `postor` = %d, `postor_nombre` = %s, `postor_cuenta` = %d, `n_pujas` = `n_pujas` + 1 WHERE `id` = %d AND `estado` = 0 AND `vence` > %d AND `postor` = %d AND `puja_actual` = %d")
			:format(tipo == "C" and 8 or 0, nueva, guid, q(player:getName()), player:getAccountId(), s.id, os.time(), s.postor, s.pujaActual))
		if filas() ~= 1 then return false end
		return nuevaOp(s.id, guid, op, tipo, cobro, datosPrev(s, nueva))
	end)
	if not ok then return aviso(player, "Alguien se te adelantó: vuelve a mirar la subasta.") end
	local o = opDe(s.id, guid, op)
	if not quitarOro(player, cobro) then
		if o then deshacer(o) end
		return aviso(player, "No te alcanza el oro.")
	end
	if confirmar(player, op) and o then aplicar(o) end
	if tipo == "C" then
		log("{} compra ya la subasta {} por {} (cobrado {})", player:getName(), s.id, nueva, cobro)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		aviso(player, ("Compras %s por %s de oro: te llega por correo."):format(lote(s), oroTexto(nueva)))
	else
		log("{} puja {} en la subasta {} (retenido {}; antes {} de {})", player:getName(), nueva, s.id, cobro, s.pujaActual, s.postorNombre)
		aviso(player, ("Pujas %s de oro por %s. El oro queda retenido; si te superan, vuelve por correo."):format(oroTexto(nueva), lote(s)))
		if s.vendedor ~= guid then avisarJugador(s.vendedor, ("Nueva puja de %s por tu %s."):format(oroTexto(nueva), lote(s))) end
	end
end

function S.pujar(player, id, monto)
	local s = S.subasta(id)
	local no = puedePujar(player, s)
	if no then return aviso(player, no) end
	monto = math.floor(tonumber(monto) or 0)
	if s.compra > 0 and monto >= s.compra then return S.comprar(player, id) end -- llegar a la compra directa es comprar
	local minima = pujaMinima(s)
	if monto < minima then return aviso(player, ("La puja mínima es %s de oro."):format(oroTexto(minima))) end
	if monto > S.PRECIO_MAX then return aviso(player, ("Como mucho %s de oro."):format(oroTexto(S.PRECIO_MAX))) end
	tomar(player, s, monto, "P")
end

function S.comprar(player, id)
	local s = S.subasta(id)
	local no = puedePujar(player, s)
	if no then return aviso(player, no) end
	if s.compra <= 0 then return aviso(player, "Esa subasta no tiene compra directa.") end
	if s.pujaActual >= s.compra then return aviso(player, "La puja ya alcanzó la compra directa.") end
	tomar(player, s, s.compra, "C")
end

function S.cancelar(player, id)
	local s = S.subasta(id)
	if not s or s.vendedor ~= player:getGuid() or s.estado ~= 0 then return aviso(player, "Esa subasta ya no está activa.") end
	if s.nPujas > 0 or s.postor ~= 0 then return aviso(player, "Ya tiene pujas: no se puede cancelar.") end
	if opsPendientes(s.id) > 0 then return aviso(player, "Hay una operación a medias en esa subasta: prueba en un momento.") end
	local ok = transaccion(function()
		db.query(("UPDATE `otmmo_subastas` SET `estado` = 3, `cerrada_en` = %d, `entregada` = 1 WHERE `id` = %d AND `estado` = 0 AND `postor` = 0 AND `n_pujas` = 0")
			:format(os.time(), s.id))
		if filas() ~= 1 then return false end
		return carta(s.vendedor, s.vendedorNombre, "Subasta cancelada", ("Cancelaste la subasta de %s. Te lo devolvemos; el depósito (%s) se pierde."):format(lote(s), oroTexto(s.deposito)), { s.attrs }, 0)
	end)
	if not ok then return aviso(player, "No se pudo cancelar: vuelve a intentarlo.") end
	log("{} cancela la subasta {} (depósito {} perdido)", player:getName(), s.id, s.deposito)
	if Correo and Correo.icono then Correo.icono(player) end
	aviso(player, ("Cancelas la subasta de %s: el objeto está en el correo."):format(lote(s)))
end

-- -- Ventana ----------------------------------------------------------------------------------------------------------
local function segundos(s)
	return math.max(0, s.vence - os.time())
end

function S.enviarEstado(player)
	enviar(player, "Y|" .. table.concat({ oroDe(player), activas(player:getGuid()), S.MAX_ACTIVAS, S.COMISION, S.INCREMENTO, S.DEP_MIL,
		S.DEP_MIN, S.DEP_MAX, S.CD_MIN_PCT, S.PRECIO_MAX, S.NIVEL_VENDER }, "^"))
end

function S.enviarMochila(player)
	local l = {}
	for i, it in ipairs(vendibles(player)) do
		local f = ficha(it)
		l[#l + 1] = table.concat({ i, f.id, it:getCount(), f.nombre, f.calidad, f.nivel, f.sub > 0 and S.SUB[f.sub] or "", f.gemas, f.tier, limpio(resumen(it, f)) }, "^")
	end
	enviar(player, "M|" .. table.concat(l, "~"))
end

local ORDEN = {
	tiempo = "`vence`", puja = "GREATEST(`puja_actual`, `puja_inicial`)", compra = "IF(`compra_directa` = 0, 2147483647, `compra_directa`)",
	unidad = "IF(`compra_directa` > 0, `compra_directa`, GREATEST(`puja_actual`, `puja_inicial`)) / `cantidad`",
	nivel = "`nivel_req`", calidad = "`calidad`", nombre = "`nombre_busq`",
}

local function leerFiltros(texto)
	local f = {}
	for x in (tostring(texto or "") .. "^"):gmatch("(.-)%^") do f[#f + 1] = x end
	local n = function(i) return math.max(0, math.floor(tonumber(f[i]) or 0)) end
	return { nombre = S.normalizar(f[1] or ""), cat = n(2), sub = n(3), cal = n(4), nivMin = n(5), nivMax = n(6), pMin = n(7), pMax = n(8),
		soloCD = f[9] == "1", orden = ORDEN[f[10] or ""] and f[10] or "tiempo", dir = f[11] == "desc" and "DESC" or "ASC",
		pagina = math.max(1, n(12)), sinPujas = f[13] == "1", mias = f[14] == "1" }
end

local function condiciones(player, f, conCategoria)
	local w = { ("`estado` = 0 AND `vence` > %d"):format(os.time()) }
	if f.nombre ~= "" then w[#w + 1] = "`nombre_busq` LIKE " .. q("%" .. f.nombre .. "%") end
	if conCategoria and f.cat > 0 then w[#w + 1] = "`categoria` = " .. f.cat end
	if conCategoria and f.sub > 0 then w[#w + 1] = "`subcategoria` = " .. f.sub end
	if f.cal > 0 then w[#w + 1] = "`calidad` >= " .. f.cal end
	if f.nivMin > 0 then w[#w + 1] = "`nivel_req` >= " .. f.nivMin end
	if f.nivMax > 0 then w[#w + 1] = "`nivel_req` <= " .. f.nivMax end
	if f.pMin > 0 then w[#w + 1] = "GREATEST(`puja_actual`, `puja_inicial`) >= " .. f.pMin end
	if f.pMax > 0 then w[#w + 1] = "GREATEST(`puja_actual`, `puja_inicial`) <= " .. f.pMax end
	if f.soloCD then w[#w + 1] = "`compra_directa` > 0" end
	if f.sinPujas then w[#w + 1] = "`n_pujas` = 0" end
	if f.mias then w[#w + 1] = "`vendedor` = " .. player:getGuid() end
	return table.concat(w, " AND ")
end

function S.buscar(player, f)
	f = f or S.filtros[player:getGuid()] or leerFiltros("")
	S.filtros[player:getGuid()] = f
	local donde = condiciones(player, f, true)
	local total = numero("SELECT COUNT(*) AS `n` FROM `otmmo_subastas` WHERE " .. donde)
	local paginas = math.max(1, math.ceil(total / S.POR_PAGINA))
	local pagina = math.min(f.pagina, paginas)
	local guid = player:getGuid()
	local l = cada(("SELECT * FROM `otmmo_subastas` WHERE %s ORDER BY %s %s, `id` ASC LIMIT %d OFFSET %d"):format(donde, ORDEN[f.orden], f.dir,
		S.POR_PAGINA, (pagina - 1) * S.POR_PAGINA), leer)
	local out = {}
	for _, s in ipairs(l) do
		out[#out + 1] = table.concat({ s.id, s.item, s.cantidad, limpio(nombreDe(s)), s.calidad, s.nivel, segundos(s), s.pujaActual, s.nPujas, s.compra,
			limpio(s.vendedorNombre), s.vendedor == guid and 1 or 0, s.postor == guid and 1 or 0, s.tier, S.SUB[s.sub] or "", s.gemas, pujaMinima(s) }, "^")
	end
	enviar(player, ("R|%d|%d|%d|%s"):format(total, pagina, paginas, table.concat(out, "~")))
	-- por categoría, con los mismos filtros salvo la categoría
	local cuenta, todas = {}, 0
	for _, c in ipairs(cada("SELECT `categoria` AS `c`, COUNT(*) AS `n` FROM `otmmo_subastas` WHERE " .. condiciones(player, f, false) .. " GROUP BY `categoria`",
		function(r) return { Result.getNumber(r, "c"), Result.getNumber(r, "n") } end)) do
		cuenta[c[1]] = c[2]
		todas = todas + c[2]
	end
	local k = { todas }
	for i = 1, #S.CATEGORIAS do k[#k + 1] = cuenta[i] or 0 end
	enviar(player, "K|" .. table.concat(k, "^"))
end

function S.enviarMias(player)
	local guid = player:getGuid()
	local l = {}
	local vendo = cada(("SELECT * FROM `otmmo_subastas` WHERE `vendedor` = %d AND (`estado` IN (0, 8, 9) OR `cerrada_en` > %d) ORDER BY `estado` = 0 DESC, `vence` ASC LIMIT 40")
		:format(guid, os.time() - 3 * 86400), leer)
	for _, s in ipairs(vendo) do
		local nota
		if s.estado == 0 or s.estado == 8 or s.estado == 9 then
			nota = s.postor ~= 0 and ("Mejor postor: " .. s.postorNombre) or "Sin pujas"
		elseif s.estado == 1 then
			nota = "Vendida a " .. s.postorNombre
		elseif s.estado == 2 then
			nota = "Caducó sin pujas, enviado al correo"
		else
			nota = "Cancelada, devuelta al correo"
		end
		l[#l + 1] = table.concat({ s.id, s.item, s.cantidad, limpio(nombreDe(s)), s.calidad, s.estado, s.estado == 0 and segundos(s) or 0,
			s.estado == 1 and s.precioFinal or math.max(s.pujaActual, s.pujaInicial), s.compra, limpio(nota), s.nPujas, "V", s.tier, pujaMinima(s) }, "^")
	end
	for _, s in ipairs(cada(("SELECT * FROM `otmmo_subastas` WHERE `postor` = %d AND `vendedor` <> %d AND `estado` = 0 ORDER BY `vence` LIMIT 40"):format(guid, guid), leer)) do
		l[#l + 1] = table.concat({ s.id, s.item, s.cantidad, limpio(nombreDe(s)), s.calidad, s.estado, segundos(s), s.pujaActual, s.compra,
			limpio("Vas ganando · de " .. s.vendedorNombre), s.nPujas, "P", s.tier, pujaMinima(s) }, "^")
	end
	enviar(player, "S|" .. table.concat(l, "~"))
end

local function quitarMarcas(s)
	return (tostring(s or ""):gsub("{q%d|(.-)}", "%1"))
end

function S.detalle(player, id)
	local s = S.subasta(id)
	if not s then return end
	local lineas = { limpio(nombreDe(s)) .. (s.cantidad > 1 and (" x" .. s.cantidad) or "") }
	local o = Correo.leerLinea(s.attrs)
	local item = o and Correo.crearObjeto(o)
	if item then
		local f = { calidad = s.calidad, sub = s.sub, nivel = s.nivel, gemas = s.gemas }
		local r = resumen(item, f)
		if r ~= "" then lineas[#lineas + 1] = r end
		if item:hasAttribute(ITEM_ATTRIBUTE_DESCRIPTION) and tostring(item:getAttribute(ITEM_ATTRIBUTE_DESCRIPTION)) ~= "" then
			lineas[#lineas + 1] = limpio(cp(item:getAttribute(ITEM_ATTRIBUTE_DESCRIPTION)))
		end
		local d = Equipo and Equipo.describir and Equipo.describir(item, player) or ""
		for l in quitarMarcas(d):gmatch("[^\n]+") do lineas[#lineas + 1] = limpio(l) end
	end
	lineas[#lineas + 1] = "Vende: " .. limpio(s.vendedorNombre)
	local n, mediana, ultima = S.historial(s.item, s.calidad)
	if n > 0 then
		lineas[#lineas + 1] = ("Últimas %d ventas: mediana %s c/u · última %s c/u"):format(n, oroTexto(mediana), oroTexto(ultima))
	else
		lineas[#lineas + 1] = "Sin ventas registradas de este objeto."
	end
	enviar(player, ("D|%d|%d^%d^%d|%s"):format(s.id, n, mediana, ultima, table.concat(lineas, "\n")))
end

function S.enviarHistorial(player, clave)
	local item = vendibles(player)[tonumber(clave) or 0]
	if not item then return end
	local cal = tonumber(item:getCustomAttribute("calidad")) or 0
	local n, mediana, ultima = S.historial(item:getId(), cal)
	enviar(player, ("H|%d^%d^%d^%d^%d"):format(item:getId(), cal, n, mediana, ultima))
end

function S.refrescar(player, conMochila)
	S.enviarEstado(player)
	if conMochila then S.enviarMochila(player) end
	S.enviarMias(player)
	S.buscar(player)
end

function S.abrir(player)
	S.resolver(false)
	S.cerrarVencidas()
	enviar(player, "O")
	S.refrescar(player, true)
end

-- -- Migración del tablón (otmmo_mercado → otmmo_subastas) ------------------------------------------------------------
local function tablaExiste(nombre)
	return numero(("SELECT COUNT(*) AS `n` FROM information_schema.`TABLES` WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = %s"):format(q(nombre))) > 0
end

-- Línea de adjunto (formato de Correo.serializar) desde las columnas del tablón viejo.
local function lineaVieja(r)
	local partes = { tostring(r.item), tostring(r.cantidad) }
	if r.nombre ~= "" then partes[#partes + 1] = "nombre=" .. hex(r.nombre) end
	if r.descripcion ~= "" then partes[#partes + 1] = "descripcion=" .. hex(r.descripcion) end
	for _, k in ipairs({ "ataque", "defensa", "armadura", "aid" }) do
		if r[k] and r[k] > 0 then partes[#partes + 1] = k .. "=" .. r[k] end
	end
	if r.calidad > 0 then
		partes[#partes + 1] = "calidad=" .. r.calidad
		partes[#partes + 1] = "tier=" .. r.calidad
	end
	return table.concat(partes, "\t")
end

function S.migrar()
	if not tablaExiste("otmmo_mercado") then return 0 end
	if not tablaExiste("otmmo_correo") then -- el correo aún no creó su tabla: más tarde
		addEvent(S.migrar, 5000)
		return 0
	end
	db.query("ALTER TABLE `otmmo_mercado` ADD COLUMN IF NOT EXISTS `aid` INT NOT NULL DEFAULT -1")
	db.query("ALTER TABLE `otmmo_mercado` ADD COLUMN IF NOT EXISTS `calidad` TINYINT NOT NULL DEFAULT 0")
	db.query("ALTER TABLE `otmmo_mercado` ADD COLUMN IF NOT EXISTS `migrada` TINYINT NOT NULL DEFAULT 0")
	local viejas = cada("SELECT m.*, IFNULL(p.`account_id`, 0) AS `cuenta` FROM `otmmo_mercado` m LEFT JOIN `players` p ON p.`id` = m.`vendedor` WHERE m.`migrada` = 0", function(r)
		return { id = Result.getNumber(r, "id"), vendedor = Result.getNumber(r, "vendedor"), vendedorNombre = Result.getString(r, "vendedor_nombre"),
			cuenta = Result.getNumber(r, "cuenta"), item = Result.getNumber(r, "item_id"), cantidad = Result.getNumber(r, "cantidad"),
			precio = Result.getNumber(r, "precio"), nombre = Result.getString(r, "nombre"), descripcion = Result.getString(r, "descripcion"),
			ataque = Result.getNumber(r, "ataque"), defensa = Result.getNumber(r, "defensa"), armadura = Result.getNumber(r, "armadura"),
			aid = Result.getNumber(r, "aid"), calidad = Result.getNumber(r, "calidad"), estado = Result.getNumber(r, "estado"),
			liquidada = Result.getNumber(r, "liquidada") }
	end)
	local subastadas, liquidadas, fallos, esperadas = 0, 0, 0, 0
	for _, r in ipairs(viejas) do
		if r.estado == 0 then esperadas = esperadas + 1 end
		local linea = lineaVieja(r)
		local nombre = limpio(cp(r.nombre ~= "" and r.nombre or tipoNombre(r.item)))
		local ok = transaccion(function()
			if r.estado == 0 then
				local cat, sub = S.clasificar(r.item, r.aid > 0 and r.aid or 0)
				local ahora = os.time()
				if not db.query(("INSERT INTO `otmmo_subastas` (`vendedor`, `vendedor_nombre`, `cuenta`, `item_id`, `cantidad`, `nombre`, `nombre_busq`, `attrs`, `categoria`, `subcategoria`, `calidad`, `nivel_req`, `gemas`, `tier`, `puja_inicial`, `compra_directa`, `deposito`, `horas`, `creado`, `vence`, `estado`, `migrada`) VALUES (%d, %s, %d, %d, %d, %s, %s, %s, %d, %d, %d, %d, 0, %d, %d, %d, 0, %d, %d, %d, 0, %d)")
					:format(r.vendedor, q(r.vendedorNombre), r.cuenta, r.item, r.cantidad, q(nombre), q(S.normalizar(nombre)), q(linea), cat, sub, r.calidad,
						S.nivelDe(r.item), r.calidad, r.precio, r.precio, S.MIGRADA_HORAS, ahora, ahora + S.MIGRADA_HORAS * 3600, r.id)) then return false end
			elseif r.liquidada == 0 then
				if r.estado == 1 then
					local neto = r.precio - S.comision(r.precio)
					if not carta(r.vendedor, r.vendedorNombre, "Venta del tablón", ("Vendiste %s x%d en el antiguo tablón del mercado. Cobras %s de oro (comisión %d %%)."):format(
						nombre, r.cantidad, oroTexto(neto), S.COMISION), {}, neto) then return false end
				else
					if not carta(r.vendedor, r.vendedorNombre, "Oferta del tablón", ("Te devolvemos %s x%d, que tenías retirado o caducado en el antiguo tablón del mercado."):format(
						nombre, r.cantidad), { linea }, 0) then return false end
				end
			end
			db.query(("UPDATE `otmmo_mercado` SET `migrada` = 1, `liquidada` = 1 WHERE `id` = %d AND `migrada` = 0"):format(r.id))
			return filas() == 1
		end)
		if ok then
			if r.estado == 0 then subastadas = subastadas + 1 elseif r.liquidada == 0 then liquidadas = liquidadas + 1 end
		else
			fallos = fallos + 1
		end
	end
	local pendientes = numero("SELECT COUNT(*) AS `n` FROM `otmmo_mercado` WHERE `migrada` = 0")
	local enCasa = numero("SELECT COUNT(*) AS `n` FROM `otmmo_subastas` WHERE `migrada` > 0")
	local enTablon = numero("SELECT COUNT(*) AS `n` FROM `otmmo_mercado` WHERE `estado` = 0")
	log("migración del tablón: {} ofertas a subasta, {} liquidadas por correo, {} fallos; comprobación: {} sin migrar, {} subastas migradas / {} ofertas", subastadas,
		liquidadas, fallos, pendientes, enCasa, enTablon)
	if pendientes == 0 and enCasa >= enTablon then
		local destino = tablaExiste("otmmo_mercado_viejo") and ("otmmo_mercado_viejo_" .. os.time()) or "otmmo_mercado_viejo"
		if db.query(("RENAME TABLE `otmmo_mercado` TO `%s`"):format(destino)) then
			log("otmmo_mercado renombrada a {} (copia de seguridad, no se borra)", destino)
		end
	end
	return subastadas
end

-- -- Eventos ----------------------------------------------------------------------------------------------------------
local usar = Action()
function usar.onUse(player)
	if not cerca(player) then return true end
	S.abrir(player)
	return true
end
usar:aid(S.AID)
usar:register()

local opcode = CreatureEvent("SubastasOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= S.OPCODE then return end
	if not cerca(player) then
		enviar(player, "X")
		return aviso(player, "Acércate al tablón de la casa de subastas.")
	end
	local p = tostring(buffer or ""):split("|")
	local c = p[1]
	if c == "A" then
		S.abrir(player)
	elseif c == "Q" then
		S.buscar(player, leerFiltros(p[2]))
	elseif c == "T" then
		S.detalle(player, tonumber(p[2]) or 0)
	elseif c == "H" then
		S.enviarHistorial(player, p[2])
	elseif c == "V" or c == "P" or c == "C" or c == "X" then
		if not aTiempo(player) then return end
		S.resolver(false)
		S.cerrarVencidas()
		if c == "V" then
			S.publicar(player, tonumber(p[2]), tonumber(p[3]) or 0, tonumber(p[4]), tonumber(p[5]), p[6], p[7])
		elseif c == "P" then
			S.pujar(player, tonumber(p[2]) or 0, p[3])
		elseif c == "C" then
			S.comprar(player, tonumber(p[2]) or 0)
		else
			S.cancelar(player, tonumber(p[2]) or 0)
		end
		S.refrescar(player, c == "V" or c == "X")
	end
end
opcode:register()

local login = CreatureEvent("SubastasLogin")
function login.onLogin(player)
	player:registerEvent("SubastasOpcode")
	return true
end
login:register()

local salida = CreatureEvent("SubastasSalida")
function salida.onLogout(player)
	S.ritmo[player:getGuid()] = nil
	S.filtros[player:getGuid()] = nil
	remarcar(player) -- una operación sin guardar viaja con el guardado de la salida
	return true
end
salida:register()

local ronda = GlobalEvent("SubastasRonda")
function ronda.onThink()
	S.resolver(false)
	S.cerrarVencidas()
	return true
end
ronda:interval(60000)
ronda:register()

local arranque = GlobalEvent("SubastasArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_subastas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`vendedor` INT NOT NULL, `vendedor_nombre` VARBINARY(255) NOT NULL, `cuenta` INT NOT NULL DEFAULT 0,
		`item_id` INT NOT NULL, `cantidad` INT NOT NULL DEFAULT 1,
		`nombre` VARBINARY(255) NOT NULL DEFAULT '', `nombre_busq` VARCHAR(255) NOT NULL DEFAULT '', `attrs` TEXT NOT NULL,
		`categoria` TINYINT NOT NULL DEFAULT 0, `subcategoria` TINYINT NOT NULL DEFAULT 0, `calidad` TINYINT NOT NULL DEFAULT 0,
		`nivel_req` SMALLINT NOT NULL DEFAULT 0, `gemas` TINYINT NOT NULL DEFAULT 0, `tier` TINYINT NOT NULL DEFAULT 0,
		`puja_inicial` INT NOT NULL, `compra_directa` INT NOT NULL DEFAULT 0, `puja_actual` INT NOT NULL DEFAULT 0,
		`postor` INT NOT NULL DEFAULT 0, `postor_nombre` VARBINARY(255) NOT NULL DEFAULT '', `postor_cuenta` INT NOT NULL DEFAULT 0,
		`n_pujas` INT NOT NULL DEFAULT 0, `deposito` INT NOT NULL DEFAULT 0, `horas` TINYINT NOT NULL DEFAULT 24,
		`creado` INT NOT NULL, `vence` INT NOT NULL, `estado` TINYINT NOT NULL DEFAULT 0,
		`precio_final` INT NOT NULL DEFAULT 0, `cerrada_en` INT NOT NULL DEFAULT 0, `entregada` TINYINT NOT NULL DEFAULT 0,
		`migrada` INT NOT NULL DEFAULT 0,
		KEY `estado_vence` (`estado`, `vence`), KEY `busqueda` (`estado`, `categoria`, `nivel_req`, `calidad`),
		KEY `vendedor` (`vendedor`, `estado`), KEY `postor` (`postor`, `estado`), KEY `historial` (`item_id`, `calidad`, `estado`, `cerrada_en`))]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_subastas_pujas` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `subasta` INT NOT NULL, `jugador` INT NOT NULL,
		`jugador_nombre` VARBINARY(255) NOT NULL DEFAULT '', `monto` INT NOT NULL, `compra` TINYINT NOT NULL DEFAULT 0, `momento` INT NOT NULL,
		KEY `subasta` (`subasta`), KEY `jugador` (`jugador`))]])
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_subastas_ops` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `subasta` INT NOT NULL, `jugador` INT NOT NULL, `op` INT NOT NULL,
		`tipo` CHAR(1) NOT NULL, `monto` INT NOT NULL DEFAULT 0, `datos` VARBINARY(512) NOT NULL DEFAULT '', `creado` INT NOT NULL,
		KEY `subasta` (`subasta`), KEY `jugador` (`jugador`, `op`))]])
	local tile = Tile(S.POS)
	if tile and not tile:getItemById(S.ITEM) then
		local t = Game.createItem(S.ITEM, 1, S.POS)
		if t then t:setActionId(S.AID) end
	elseif tile then
		local t = tile:getItemById(S.ITEM)
		if t and t:getActionId() ~= S.AID then t:setActionId(S.AID) end
	end
	S.resolver(true)
	addEvent(S.migrar, 3000)
	return true
end
arranque:register()
