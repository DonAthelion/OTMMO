-- Gemas (3-nov; plan: vault OT-MMO/equipo/plan-estadisticas-gemas-almas.md §2). Decisiones del usuario:
--   · caen listas (jefes, élites, misiones); 13 tipos × 4 rarezas = 52 objetos, ids 60200-60251 (arte: scripts/arte_propio.py,
--     arte/gemas; nombres en items.xml: scripts/generar-items.py gemas());
--   · se ponen USANDO la gema sobre la pieza (en la mochila o puesta): entra en el primer hueco libre que la admita;
--   · las de habilidad solo se pueden poner si tu clase usa esa habilidad, y solo cuentan para quien la usa;
--   · velocidad, Temple y Saña solo entran en el hueco prismático (◆), el último de algunas piezas épicas y legendarias;
--   · las quita la joyera de Vigilia (npcs/vigilia.lua): oro según la rareza y un 20 % de que se rompa.
-- En la pieza: atributo propio «gemas» = ids separados por coma, uno por hueco (0 = vacío). equipo/equipo.lua suma
-- Gemas.bonus() a los del equipo puesto (con los topes de §4.4) y añade Gemas.texto() al mirar la pieza.

Gemas = Gemas or {}
local G = Gemas

G.PRIMERA = 60200
G.RAREZAS = { "poco común", "rara", "épica", "legendaria" }
G.PRECIO_QUITAR = { 50, 200, 800, 3000 }
G.ROMPER = 20 -- % al quitarla

-- col = columna de bonus (las de equipo.lua; critico y danio_critico en centésimas de %, como Canary); hab = de habilidad
G.TIPOS = {
	{ col = "nivel_magico", nombre = "amatista arcana", texto = "nivel mágico", v = { 1, 1, 2, 3 }, hab = true },
	{ col = "distancia", nombre = "esmeralda del rastreador", texto = "distancia", v = { 1, 2, 3, 4 }, hab = true },
	{ col = "cuerpo", nombre = "ámbar de batalla", texto = "cuerpo a cuerpo", v = { 1, 2, 3, 4 }, hab = true },
	{ col = "escudo", nombre = "piedra de baluarte", texto = "escudo", v = { 1, 2, 3, 4 }, hab = true },
	{ col = "vida", nombre = "rubí vital", texto = "vida", v = { 15, 30, 50, 80 } },
	{ col = "mana", nombre = "zafiro de maná", texto = "maná", v = { 15, 30, 50, 80 } },
	{ col = "critico", nombre = "topacio certero", texto = "probabilidad de crítico", v = { 50, 100, 150, 200 }, pct = true },
	{ col = "danio_critico", nombre = "diamante cruel", texto = "daño crítico", v = { 300, 500, 800, 1200 }, pct = true },
	{ col = "regen_vida", nombre = "turmalina de vida", texto = "vida cada 3 s", v = { 2, 4, 7, 10 } },
	{ col = "regen_mana", nombre = "aguamarina de maná", texto = "maná cada 3 s", v = { 2, 4, 7, 10 } },
	{ col = "velocidad", nombre = "cristal del viento", texto = "velocidad", v = { 5, 10, 15, 20 }, prisma = true },
	{ col = "templanza", nombre = "cristal de temple", texto = "% menos daño de jugadores", v = { 2, 3, 5, 7 }, prisma = true },
	{ col = "ferocidad", nombre = "cristal de saña", texto = "% más daño a jugadores", v = { 2, 3, 5, 7 }, prisma = true },
}
G.ULTIMA = G.PRIMERA + #G.TIPOS * 4 - 1

-- Huecos por ranura y calidad (0 común, 1 poco común … 4 legendaria); «p» = el último es prismático.
local HUECOS = {
	cuerpo = { 0, 1, 1, "2p", "3p" }, arma2 = { 0, 1, 2, "2p", "3p" }, arma1 = { 0, 0, 1, "2p", "2p" },
	piernas = { 0, 1, 1, 2, "2p" }, cabeza = { 0, 0, 1, 1, "2p" }, mano2 = { 0, 0, 1, 1, "2p" },
	pies = { 0, 0, 0, 1, "1p" }, anillo = { 0, 0, 1, 1, "1p" }, collar = { 0, 0, 0, 1, "1p" },
}

local function cp(s)
	return Texto and Texto.cp1252 and Texto.cp1252(s) or s
end

--- tipo (fila de G.TIPOS), rareza (1-4) de un id de gema, o nil.
function G.de(id)
	if id < G.PRIMERA or id > G.ULTIMA then return nil end
	local i = id - G.PRIMERA
	return G.TIPOS[math.floor(i / 4) + 1], i % 4 + 1
end

function G.id(nTipo, rareza)
	return G.PRIMERA + (nTipo - 1) * 4 + (rareza - 1)
end

function G.nombre(id)
	local t, r = G.de(id)
	return t and ("%s (%s)"):format(t.nombre, G.RAREZAS[r]) or ""
end

local function valorTexto(t, v)
	if t.pct then return ("+%s %% %s"):format((("%.1f"):format(v / 100)):gsub("%.0$", ""), t.texto) end
	if t.col == "templanza" or t.col == "ferocidad" then return ("%d%s"):format(v, t.texto) end
	return ("+%d %s"):format(v, t.texto)
end

function G.efecto(id)
	local t, r = G.de(id)
	return t and valorTexto(t, t.v[r]) or ""
end

--- Texto al mirar una gema (equipo.lua lo añade en Equipo.describir): rareza en su color, efecto y cómo se usa.
function G.descripcion(id, player)
	local t, r = G.de(id)
	local donde = t.prisma and "Solo entra en un hueco prismático." or (t.hab and "Solo la pueden incrustar las clases que usan esa habilidad." or "Entra en cualquier hueco.")
	local rareza = Equipo.nombreColor(G.RAREZAS[r]:gsub("^%l", string.upper), r)
	return rareza .. cp((": %s. Úsala sobre una pieza de equipo para incrustarla. %s"):format(G.efecto(id), donde))
end

--- Número de huecos de la pieza y si el último es prismático.
function G.huecos(item)
	return G.huecosDe(item:getId(), tonumber(item:getCustomAttribute("calidad")) or 0)
end

--- Lo mismo para un id de pieza con esa calidad (0 común … 4 legendaria), sin crearla (ventana de admin).
function G.huecosDe(id, calidad)
	local f = Equipo and Equipo.fila and Equipo.fila(id)
	if not f then return 0, false end
	local clave = f.ranura
	if clave == "mano" then
		local it = ItemType(id)
		if it:getWeaponType() == WEAPON_SHIELD or f.tipo == "libro" or f.tipo == "escudo" or it:isContainer() then
			clave = "mano2"
		else
			clave = bit.band(it:getSlotPosition(), SLOTP_TWO_HAND) ~= 0 and "arma2" or "arma1"
		end
	end
	local fila = HUECOS[clave]
	if not fila then return 0, false end
	local h = tostring(fila[math.max(0, math.min(4, calidad)) + 1])
	return tonumber((h:gsub("p", ""))), h:find("p") ~= nil
end

--- Ids de las gemas puestas, uno por hueco (0 = vacío).
function G.puestas(item)
	local n = G.huecos(item)
	local t, s = {}, tostring(item:getCustomAttribute("gemas") or "")
	for x in s:gmatch("%d+") do t[#t + 1] = tonumber(x) end
	for i = 1, n do t[i] = t[i] or 0 end
	for i = #t, n + 1, -1 do t[i] = nil end -- la pieza bajó de huecos (no debería pasar): lo que sobra no cuenta
	return t
end

local function guardar(item, t)
	item:setCustomAttribute("gemas", table.concat(t, ","))
end

--- Si la clase de `player` usa la habilidad de la gema (las demás valen para todos).
local function laUsa(player, t)
	return not t.hab or (Habilidad and Habilidad.usa and Habilidad.usa(player, t.col))
end

--- Bonus que dan las gemas de la pieza a `player` (las de habilidad que su clase no usa no cuentan).
function G.bonus(item, player)
	local b = {}
	for _, id in ipairs(G.puestas(item)) do
		local t, r = G.de(id)
		if t and laUsa(player, t) then b[t.col] = (b[t.col] or 0) + t.v[r] end
	end
	return b
end

--- Línea para el «mirar»: «Huecos: rubí vital (rara) +30 vida · vacío · ◆ vacío».
function G.texto(item, player)
	local n, prisma = G.huecos(item)
	if n == 0 then return nil end
	local partes = {}
	for i, id in ipairs(G.puestas(item)) do
		local marca = (prisma and i == n) and "prismático: " or ""
		if id == 0 then
			partes[#partes + 1] = marca .. "vacío"
		else
			local t = G.de(id)
			local txt = ("%s%s %s"):format(marca, G.nombre(id), G.efecto(id))
			if t and player and not laUsa(player, t) then txt = txt .. " (no cuenta para tu clase)" end
			partes[#partes + 1] = txt
		end
	end
	return cp("Huecos: " .. table.concat(partes, " · ") .. ".")
end

-- Poner: usar la gema sobre la pieza ----------------------------------------------------------------------------

local function avisar(player, s)
	player:sendCancelMessage(cp(s))
	return true
end

--- Engarza la gema `item` en la pieza `target` (la llama el «usar con»; true si se gestionó, con o sin éxito).
-- `pedido` (opcional, ventana Incrustaciones del cliente): el hueco donde soltó la gema.
function G.engarzar(player, item, target, pedido)
	local t = G.de(item:getId())
	if not t then return false end
	if not target or not target.isItem or not target:isItem() or target:getTopParent() ~= player then
		return avisar(player, "Usa la gema sobre una pieza de equipo que lleves encima.")
	end
	local n, prisma = G.huecos(target)
	if n == 0 then
		return avisar(player, "Esa pieza no tiene huecos para gemas.")
	end
	if not laUsa(player, t) then
		return avisar(player, "Esta gema no sirve a tu clase.")
	end
	local ok, motivo = Equipo.permite(player, target:getId())
	if t.hab and not ok then
		return avisar(player, "No puedes llevar esa pieza: " .. tostring(motivo))
	end
	local puestas, hueco = G.puestas(target), nil
	if pedido then
		local esPrisma = prisma and pedido == n
		if pedido < 1 or pedido > n or puestas[pedido] ~= 0 then
			return avisar(player, "Ese hueco no está libre.")
		end
		if t.prisma and not esPrisma then
			return avisar(player, "Esta gema solo entra en un hueco prismático.")
		end
		hueco = pedido
	end
	for i = 1, (hueco and 0 or n) do
		local esPrisma = prisma and i == n
		if puestas[i] == 0 and (not t.prisma or esPrisma) then
			hueco = i
			if not esPrisma then break end -- las normales prefieren un hueco normal
		end
	end
	if not hueco then
		return avisar(player, t.prisma and "Esta gema solo entra en un hueco prismático libre." or "La pieza no tiene huecos libres.")
	end
	puestas[hueco] = item:getId()
	guardar(target, puestas)
	local nombre = G.nombre(item:getId())
	item:remove(1)
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(("Incrustas %s en %s: %s."):format(nombre, target:getName(), G.efecto(puestas[hueco]))))
	if Equipo.refrescar then Equipo.refrescar(player) end
	return true
end

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	return G.engarzar(player, item, target)
end
for id = G.PRIMERA, G.ULTIMA do
	usar:id(id)
end
usar:allowFarUse(false)
usar:register()

--- Pone `ids` (uno por hueco, 0 = vacío) en una pieza recién creada, sin mirar la clase (lo da un admin). Respeta los
--- huecos: las prismáticas solo en el prismático; lo que no cabe se descarta. Devuelve cuántas quedaron puestas.
function G.poner(item, ids)
	local n, prisma = G.huecos(item)
	local t, puestas = {}, 0
	for i = 1, n do
		local id = tonumber(ids[i]) or 0
		local tipo = id > 0 and G.de(id)
		if tipo and (not tipo.prisma or (prisma and i == n)) then
			t[i], puestas = id, puestas + 1
		else
			t[i] = 0
		end
	end
	if n > 0 then guardar(item, t) end
	return puestas
end

-- Quitar: la joyera de Vigilia -----------------------------------------------------------------------------------

--- Gemas en lo que lleva puesto: { { slot, hueco, id, pieza } } (en el orden de las ranuras).
function G.listaPuesta(player)
	local l = {}
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local it = player:getSlotItem(slot)
		if it and slot ~= CONST_SLOT_BACKPACK then
			for i, id in ipairs(G.puestas(it)) do
				if id ~= 0 then l[#l + 1] = { slot = slot, hueco = i, id = id, pieza = it:getName() } end
			end
		end
	end
	return l
end

--- Quita la gema `e` (de G.listaPuesta). Devuelve true, rota (bool) o false, motivo.
function G.quitar(player, e)
	local it = player:getSlotItem(e.slot)
	if not it then return false, "Ya no llevas esa pieza puesta." end
	local puestas = G.puestas(it)
	if puestas[e.hueco] ~= e.id then return false, "Esa gema ya no está ahí." end
	local _, r = G.de(e.id)
	local precio = G.PRECIO_QUITAR[r]
	if not player:removeMoneyBank(precio) then return false, ("Cuesta %d de oro y no los llevas."):format(precio) end
	puestas[e.hueco] = 0
	guardar(it, puestas)
	local rota = math.random(100) <= G.ROMPER
	if not rota then G.dar(player, e.id) end
	if Equipo.refrescar then Equipo.refrescar(player) end
	logger.info("[Gemas] {} quitó {} de {} ({} oro){}", player:getName(), G.nombre(e.id), e.pieza, precio, rota and " y SE ROMPIÓ" or "")
	return true, rota
end

-- Dar y sortear ---------------------------------------------------------------------------------------------------

--- Crea la gema con su marco de rareza (el tier tiene que ir antes de entrar en la mochila) y su nombre con acentos
--- (items.xml va sin ellos) y se la da (o al buzón).
function G.crear(id)
	local _, r = G.de(id)
	local gema = r and Game.createItem(id, 1)
	if not gema then return nil end
	gema:setTier(r)
	gema:setAttribute(ITEM_ATTRIBUTE_NAME, cp(G.nombre(id)))
	return gema
end

function G.dar(player, id)
	local gema = G.crear(id)
	if not gema then return nil end
	if player:addItemEx(gema, false) == RETURNVALUE_NOERROR then return gema end
	local buzon = player:getInbox()
	if buzon and buzon:addItemEx(gema, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR then return gema end
end

-- Probabilidad de que caiga una gema y reparto de rarezas por fuente (§2, «Fuentes»).
G.FUENTES = {
	elite = { prob = 5, rarezas = { 80, 18, 2, 0 } },
	jefe = { prob = 25, rarezas = { 60, 30, 10, 0 } },
	heroica = { prob = 50, rarezas = { 0, 60, 37, 3 } },
	raid = { prob = 100, rarezas = { 0, 0, 80, 20 } },
}

--- Id de una gema al azar para esa fuente, o nil si no cae.
function G.tirar(fuente)
	local f = G.FUENTES[fuente]
	if not f or math.random(100) > f.prob then return nil end
	local x, r = math.random(100), 1
	for i, p in ipairs(f.rarezas) do
		x = x - p
		if x <= 0 then r = i break end
	end
	return G.id(math.random(#G.TIPOS), r)
end
