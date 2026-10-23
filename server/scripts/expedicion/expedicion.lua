-- Expediciones (fase 3): Las Tierras Grises. Diseño: vault OT-MMO/fase3/fase3.md.
--
-- * Recolección: vetas, hierbas y troncos (creados al arrancar) se usan con una carga de 3 s que el daño corta.
-- * Bolsa de expedición: lo recolectado NO va a la mochila; va a una bolsa provisional del servidor
--   (tabla otmmo_expedicion). Se asegura (pasa a la mochila) al pisar una zona protegida: el Campamento
--   o Refugio. Al morir en la región se pierde un % que queda en el suelo, en una bolsa sobre el cadáver.
-- * Dificultad por jugador (Normal / Peligrosa / Mortal): multiplica el daño que recibe, el que hace
--   (los enemigos «aguantan» más), el rendimiento y lo que se pierde al morir.
-- * Eventos variables cada 10-15 min: Veta rica y Horda.
-- Todo lo periódico lo mueve un reloj de 1 s (Expedicion.tick).
-- Mensajes sin acentos: el cliente pinta cp1252 y este archivo es UTF-8.

Expedicion = {}

local CFG = {
	REGION = { 1049, 960, 1130, 1040, 7 }, -- igual que REGION en generar-mapa-vacio.py
	CAMPAMENTO = Position(1044, 1000, 7),
	-- Viaje Vigilia <-> Campamento (Refugio y su puente ya no existen): portales en el malecón y en el Campamento.
	PORTAL_IDA = Position(1552, 1432, 7), PORTAL_VUELTA = Position(1041, 1000, 7),
	ITEM_PORTAL = 1949, AID_IDA = 46030, AID_VUELTA = 46031,
	LIMITE_BOLSA = 100,
	CARGA_RECOLECTAR = 3000,
	CARGA_VOLVER = 10000,
	AGOTADO = { 180000, 300000 }, -- un nodo vuelve a dar material entre 3 y 5 min después
	EVENTO_CADA = { 10, 15 }, -- minutos
	VETA_RICA = 180000,
	HORDA = 300000,
	BOLSA_SUELO = 2853, -- «bag» con lo perdido al morir
	STORAGE_DIFICULTAD = 47001,
	NODOS_POR_TIPO = 15,
	-- ponytail: !evento para forzar un evento, solo para los personajes de prueba; quitar antes de abrir.
	PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true },
}

local DIFICULTAD = {
	{ nombre = "Normal", vida = 1.0, danio = 1.0, rend = 1.0, perdida = 0.30 },
	{ nombre = "Peligrosa", vida = 1.5, danio = 1.5, rend = 1.6, perdida = 0.50 },
	{ nombre = "Mortal", vida = 2.2, danio = 2.2, rend = 2.5, perdida = 0.80 },
}
local POR_NOMBRE = { normal = 1, peligrosa = 2, mortal = 3 }

local MATERIAL = { [5880] = "mineral de hierro", [3736] = "hierba estrella", [5901] = "madera", [5878] = "cuero", [3577] = "carne" }
-- Lo que sueltan los monstruos de la región, directo a la bolsa de quien los mata (como lo recolectado):
-- { material, probabilidad %, mínimo, máximo }. La dificultad multiplica la cantidad igual que al recolectar.
local BOTIN = {
	["Lobo Gris"] = { { 5878, 60, 1, 1 }, { 3577, 80, 1, 2 } },
	["Bandido Gris"] = { { 5878, 25, 1, 1 } },
}
local NODO = { -- actionid -> objeto del nodo, material y rendimiento base
	[46001] = { item = 1822, material = 5880, base = { 1, 2 }, nombre = "veta" },
	[46002] = { item = 3681, material = 3736, base = { 1, 3 }, nombre = "hierba" },
	[46003] = { item = 958, material = 5901, base = { 1, 2 }, nombre = "tronco" },
}

local bolsas = {} -- [guid] = { nombre = , items = { [material] = cantidad } }
local agotados = {} -- ["x:y"] = ms hasta el que no da material
local nodos = {} -- lista de { pos, aid }
local evento = nil -- { tipo, hasta, clave (veta rica) o ids (horda) }
local proximoEvento = 0

local function ahora()
	return systemTime()
end

local function clave(p)
	return p.x .. ":" .. p.y
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
end

function Expedicion.enRegion(p)
	local r = CFG.REGION
	return p.z == r[5] and p.x >= r[1] and p.x <= r[3] and p.y >= r[2] and p.y <= r[4]
end

local function enZonaSegura(player)
	local tile = Tile(player:getPosition())
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

-- 1 borde, 2 medio, 3 fondo: cuanto más lejos del campamento, más rinde.
local function anillo(p)
	if p.x < 1075 then
		return 1
	elseif p.x < 1100 then
		return 2
	end
	return 3
end

local function dificultad(player)
	local d = player:getStorageValue(CFG.STORAGE_DIFICULTAD)
	return DIFICULTAD[d] and d or 1
end

-- Bolsa de expedición ------------------------------------------------------------------------------

local function total(bolsa)
	local n = 0
	for _, c in pairs(bolsa.items) do
		n = n + c
	end
	return n
end

local function cargarBolsa(player)
	local bolsa = { nombre = player:getName(), items = {} }
	local q = db.storeQuery(("SELECT `material`, `cantidad` FROM `otmmo_expedicion` WHERE `player_id` = %d"):format(player:getGuid()))
	if q then
		repeat
			bolsa.items[Result.getNumber(q, "material")] = Result.getNumber(q, "cantidad")
		until not Result.next(q)
		Result.free(q)
	end
	bolsas[player:getGuid()] = bolsa
	return bolsa
end

local function bolsaDe(player)
	return bolsas[player:getGuid()] or cargarBolsa(player)
end

local function guardarMaterial(guid, material, cantidad)
	if cantidad > 0 then
		db.query(("REPLACE INTO `otmmo_expedicion` (`player_id`, `material`, `cantidad`) VALUES (%d, %d, %d)"):format(guid, material, cantidad))
	else
		db.query(("DELETE FROM `otmmo_expedicion` WHERE `player_id` = %d AND `material` = %d"):format(guid, material))
	end
end

local function describir(items)
	local partes = {}
	for material, c in pairs(items) do
		if c > 0 then
			partes[#partes + 1] = ("%d %s"):format(c, MATERIAL[material] or ("objeto " .. material))
		end
	end
	return #partes > 0 and table.concat(partes, ", ") or "vacia"
end

local function darObjetos(player, material, cantidad)
	while cantidad > 0 do
		local n = math.min(cantidad, 100)
		if not player:addItem(material, n, false) then
			player:getInbox():addItem(material, n, INDEX_WHEREEVER, FLAG_NOLIMIT)
		end
		cantidad = cantidad - n
	end
end

-- Pasa la bolsa a la mochila. Primero se borra de la base de datos y después se entrega: si algo falla
-- a mitad, se pierde material en vez de duplicarlo.
local function asegurar(player)
	local bolsa = bolsaDe(player)
	if total(bolsa) == 0 then
		return
	end
	local items = bolsa.items
	db.query(("DELETE FROM `otmmo_expedicion` WHERE `player_id` = %d"):format(player:getGuid()))
	bolsa.items = {}
	for material, c in pairs(items) do
		darObjetos(player, material, c)
	end
	player:save()
	aviso(player, "Aseguras tu bolsa de expedicion: " .. describir(items) .. ".")
end

-- Recolección ------------------------------------------------------------------------------------

local function recolectar(player, pos, aid)
	local nodo = NODO[aid]
	local bolsa = bolsaDe(player)
	local espacio = CFG.LIMITE_BOLSA - total(bolsa)
	if espacio <= 0 then
		aviso(player, ("Tu bolsa de expedicion esta llena (%d/%d). Vuelve al campamento a asegurarla."):format(total(bolsa), CFG.LIMITE_BOLSA))
		return
	end
	local d = DIFICULTAD[dificultad(player)]
	local rica = evento and evento.tipo == "veta" and evento.clave == clave(pos)
	local cantidad = math.random(nodo.base[1], nodo.base[2]) * anillo(pos) * d.rend * (rica and 3 or 1)
	cantidad = math.min(espacio, math.max(1, math.floor(cantidad)))
	bolsa.items[nodo.material] = (bolsa.items[nodo.material] or 0) + cantidad
	guardarMaterial(player:getGuid(), nodo.material, bolsa.items[nodo.material])
	agotados[clave(pos)] = ahora() + math.random(CFG.AGOTADO[1], CFG.AGOTADO[2])
	pos:sendMagicEffect(CONST_ME_POFF)
	if Tablon then
		Tablon.recolectado(player, nodo.material, cantidad)
	end
	aviso(player, ("Recolectas %d %s%s. Bolsa: %d/%d."):format(cantidad, MATERIAL[nodo.material], rica and " (veta rica)" or "", total(bolsa), CFG.LIMITE_BOLSA))
end

local botin = CreatureEvent("ExpedicionBotin")
function botin.onDeath(creature, corpse, killer, mostDamageKiller)
	local tabla = BOTIN[creature:getName()]
	local player = mostDamageKiller and mostDamageKiller:getPlayer() or (killer and killer:getPlayer())
	if not tabla or not player then
		return true
	end
	local bolsa = bolsaDe(player)
	local d = DIFICULTAD[dificultad(player)]
	local partes = {}
	for _, b in ipairs(tabla) do
		local espacio = CFG.LIMITE_BOLSA - total(bolsa)
		if espacio > 0 and math.random(100) <= b[2] then
			local n = math.min(espacio, math.max(1, math.floor(math.random(b[3], b[4]) * d.rend)))
			bolsa.items[b[1]] = (bolsa.items[b[1]] or 0) + n
			guardarMaterial(player:getGuid(), b[1], bolsa.items[b[1]])
			partes[#partes + 1] = ("%d %s"):format(n, MATERIAL[b[1]])
		end
	end
	if #partes > 0 then
		aviso(player, ("Despiezas: %s. Bolsa: %d/%d."):format(table.concat(partes, ", "), total(bolsa), CFG.LIMITE_BOLSA))
	end
	return true
end
botin:register()

local usar = Action()
function usar.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local pos = item:getPosition()
	local aid = item:getActionId()
	if (agotados[clave(pos)] or 0) > ahora() then
		aviso(player, "Aqui ya no queda nada. Vuelve mas tarde.")
		return true
	end
	if total(bolsaDe(player)) >= CFG.LIMITE_BOLSA then
		aviso(player, "Tu bolsa de expedicion esta llena. Vuelve al campamento a asegurarla.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Recolectando", CFG.CARGA_RECOLECTAR, function(p)
		if (agotados[clave(pos)] or 0) <= ahora() then -- otro pudo agotarlo durante la carga
			recolectar(p, pos, aid)
		else
			aviso(p, "Alguien se te adelanto.")
		end
	end, { danio = true })
	return true
end
usar:aid(46001, 46002, 46003)
usar:register()

-- Muerte en la región: se pierde un % de la bolsa, que queda en el suelo --------------------------

local muerte = CreatureEvent("ExpedicionMuerte")
function muerte.onDeath(creature)
	local player = creature:getPlayer()
	if not player or not Expedicion.enRegion(player:getPosition()) then
		return true
	end
	local bolsa = bolsaDe(player)
	if total(bolsa) == 0 then
		return true
	end
	local pct = DIFICULTAD[dificultad(player)].perdida
	local perdido = {}
	for material, c in pairs(bolsa.items) do
		local n = math.floor(c * pct)
		if n > 0 then
			perdido[material] = n
			bolsa.items[material] = c - n
			guardarMaterial(player:getGuid(), material, c - n)
		end
	end
	if next(perdido) then
		local saco = Game.createItem(CFG.BOLSA_SUELO, 1, player:getPosition())
		if saco then
			for material, n in pairs(perdido) do
				saco:addItem(material, n)
			end
		end
		aviso(player, ("Pierdes %d%% de tu bolsa (%s). Quedo en el suelo donde caiste."):format(math.floor(pct * 100), describir(perdido)))
	end
	return true
end
muerte:register()

-- Dificultad: el daño que recibe el jugador y el que hace (los enemigos aguantan más) ---------------

local function multiplicar(v, m)
	local r = v * m
	return r >= 0 and math.floor(r) or math.ceil(r)
end

local recibe = CreatureEvent("ExpedicionRecibe")
function recibe.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isMonster() and creature:isPlayer()
		and Expedicion.enRegion(creature:getPosition()) then
		local m = DIFICULTAD[dificultad(creature)].danio
		return multiplicar(primaryDamage, m), primaryType, multiplicar(secondaryDamage, m), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
recibe:register()

local da = CreatureEvent("ExpedicionDa")
function da.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType ~= COMBAT_HEALING and attacker and attacker:isPlayer() then
		local m = 1 / DIFICULTAD[dificultad(attacker)].vida
		return multiplicar(primaryDamage, m), primaryType, multiplicar(secondaryDamage, m), secondaryType
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
da:register()

-- Eventos variables ------------------------------------------------------------------------------

local function jugadoresEnRegion()
	local lista = {}
	for _, p in ipairs(Game.getPlayers()) do
		if Expedicion.enRegion(p:getPosition()) then
			lista[#lista + 1] = p
		end
	end
	return lista
end

local function anunciar(texto)
	for _, p in ipairs(Game.getPlayers()) do
		local pos = p:getPosition()
		if Expedicion.enRegion(pos) or pos:getDistance(CFG.CAMPAMENTO) <= 8 then
			aviso(p, texto)
		end
	end
end

local function rumbo(p)
	local dy = p.y - CFG.CAMPAMENTO.y
	local vertical = dy < -12 and "norte" or (dy > 12 and "sur" or "")
	local lejania = anillo(p) == 3 and "muy al este" or (anillo(p) == 2 and "al este" or "cerca del campamento")
	return vertical ~= "" and (lejania .. ", hacia el " .. vertical) or lejania
end

local function libre(p)
	local tile = Tile(p)
	return tile and tile:getGround() and not tile:hasFlag(TILESTATE_PROTECTIONZONE) and #(tile:getCreatures() or {}) == 0
		and not tile:hasFlag(TILESTATE_BLOCKSOLID)
end

local EVENTOS = {}

function EVENTOS.veta()
	local vetas = {}
	for _, n in ipairs(nodos) do
		if n.aid == 46001 and anillo(n.pos) >= 2 and (agotados[clave(n.pos)] or 0) <= ahora() then
			vetas[#vetas + 1] = n
		end
	end
	if #vetas == 0 then
		return false
	end
	local n = vetas[math.random(#vetas)]
	evento = { tipo = "veta", hasta = ahora() + CFG.VETA_RICA, clave = clave(n.pos), pos = n.pos }
	anunciar("Una veta rica brilla en las Tierras Grises, " .. rumbo(n.pos) .. ". Da el triple durante 3 minutos.")
	return true
end

function EVENTOS.horda(objetivo)
	local victimas = jugadoresEnRegion()
	objetivo = objetivo or victimas[math.random(math.max(1, #victimas))]
	if not objetivo then
		return false
	end
	local o = objetivo:getPosition()
	local ids = {}
	for i, nombre in ipairs({ "Esqueleto Ceniciento", "Esqueleto Ceniciento", "Esqueleto Ceniciento", "Lobo Gris", "Lobo Gris", "Bandido Gris" }) do
		local ang = (i / 6) * 2 * math.pi
		local p = Position(o.x + math.floor(6 * math.cos(ang) + 0.5), o.y + math.floor(6 * math.sin(ang) + 0.5), o.z)
		if libre(p) and Expedicion.enRegion(p) then
			local m = Game.createMonster(nombre, p, false, true)
			if m then
				ids[#ids + 1] = m:getId()
			end
		end
	end
	evento = { tipo = "horda", hasta = ahora() + CFG.HORDA, ids = ids }
	anunciar("Una horda de ceniza avanza hacia " .. objetivo:getName() .. "!")
	return true
end

local function terminarEvento()
	if evento and evento.tipo == "horda" then
		for _, id in ipairs(evento.ids) do
			local m = Creature(id)
			if m then
				m:getPosition():sendMagicEffect(CONST_ME_POFF)
				m:remove()
			end
		end
	end
	evento = nil
	proximoEvento = ahora() + math.random(CFG.EVENTO_CADA[1], CFG.EVENTO_CADA[2]) * 60000
end

local function tickEventos()
	if evento then
		if ahora() >= evento.hasta then
			if evento.tipo == "veta" then
				anunciar("La veta rica se apaga.")
			end
			terminarEvento()
		elseif evento.tipo == "veta" then
			evento.pos:sendMagicEffect(CONST_ME_MAGIC_GREEN)
		end
		return
	end
	if ahora() < proximoEvento then
		return
	end
	if #jugadoresEnRegion() == 0 then
		proximoEvento = ahora() + 60000 -- nadie que lo vea: se intenta en un minuto
		return
	end
	local tipos = { "veta", "horda" }
	if not EVENTOS[tipos[math.random(#tipos)]]() then
		proximoEvento = ahora() + 60000
	end
end

-- Reloj de 1 s: asegurar bolsas en zona segura y eventos --------------------------------------------

function Expedicion.tick()
	local ok, err = pcall(function()
		for guid, bolsa in pairs(bolsas) do
			local p = Player(bolsa.nombre)
			if not p then
				bolsas[guid] = nil -- se desconectó: queda en la base de datos
			elseif total(bolsa) > 0 and enZonaSegura(p) then
				asegurar(p)
			end
		end
		tickEventos()
	end)
	if not ok then
		logger.error("[Expedicion] {}", err)
	end
	addEvent(Expedicion.tick, 1000)
end

-- Nodos de recolección: posiciones fijas (pseudoaleatorias con semilla) dentro de la región -----------

local function crearNodos()
	local semilla = 20261020
	local function rnd(a, b)
		semilla = (semilla * 1103515245 + 12345) % 2147483648
		return a + semilla % (b - a + 1)
	end
	local r = CFG.REGION
	for aid, nodo in pairs(NODO) do
		local puestos, intentos = 0, 0
		while puestos < CFG.NODOS_POR_TIPO and intentos < 500 do
			intentos = intentos + 1
			local p = Position(rnd(r[1] + 3, r[3] - 1), rnd(r[2] + 1, r[4] - 1), r[5])
			local tile = Tile(p)
			if tile and tile:getGround() and tile:getItemCount() == 0 and #(tile:getCreatures() or {}) == 0 then
				local item = Game.createItem(nodo.item, 1, p)
				if item then
					item:setActionId(aid)
					nodos[#nodos + 1] = { pos = p, aid = aid }
					puestos = puestos + 1
				end
			end
		end
	end
	logger.info("[Expedicion] {} nodos de recoleccion en las Tierras Grises", #nodos)
end

local arranque = GlobalEvent("ExpedicionArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_expedicion` (
		`player_id` INT NOT NULL, `material` INT NOT NULL, `cantidad` INT NOT NULL,
		PRIMARY KEY (`player_id`, `material`))]])
	crearNodos()
	proximoEvento = ahora() + math.random(CFG.EVENTO_CADA[1], CFG.EVENTO_CADA[2]) * 60000
	addEvent(Expedicion.tick, 1000)
	return true
end
arranque:register()

local login = CreatureEvent("ExpedicionLogin")
function login.onLogin(player)
	player:registerEvent("ExpedicionMuerte")
	player:registerEvent("ExpedicionRecibe")
	cargarBolsa(player)
	return true
end
login:register()

-- Comandos -----------------------------------------------------------------------------------------

local cmdBolsa = TalkAction("!bolsa")
function cmdBolsa.onSay(player)
	local bolsa = bolsaDe(player)
	aviso(player, ("Bolsa de expedicion (%d/%d): %s. Dificultad: %s."):format(total(bolsa), CFG.LIMITE_BOLSA, describir(bolsa.items),
		DIFICULTAD[dificultad(player)].nombre))
	return true
end
cmdBolsa:groupType("normal")
cmdBolsa:register()

local function coma(x) -- decimales con coma en los avisos («x1,5»)
	return (("%.1f"):format(x):gsub("%.", ","))
end

local cmdDificultad = TalkAction("!expedicion")
function cmdDificultad.onSay(player, words, param)
	local n = POR_NOMBRE[(param or ""):lower():gsub("%s", "")]
	if not n then
		local d = DIFICULTAD[dificultad(player)]
		aviso(player, ("Dificultad actual: %s (enemigos x%s, rendimiento x%s, pierdes %d%% al morir). Usa !expedicion normal, peligrosa o mortal.")
			:format(d.nombre, coma(d.danio), coma(d.rend), math.floor(d.perdida * 100)))
		return true
	end
	if not enZonaSegura(player) then
		aviso(player, "Solo puedes cambiar la dificultad en una zona segura (el Campamento o Vigilia).")
		return true
	end
	if Tablon and Tablon.activo(player) then
		aviso(player, "Tienes un contrato del tablon: su rango fija la dificultad. Abandonalo para cambiarla.")
		return true
	end
	player:setStorageValue(CFG.STORAGE_DIFICULTAD, n)
	local d = DIFICULTAD[n]
	aviso(player, ("Dificultad de expedicion: %s. Enemigos x%s, rendimiento x%s, pierdes %d%% de la bolsa al morir.")
		:format(d.nombre, coma(d.danio), coma(d.rend), math.floor(d.perdida * 100)))
	return true
end
cmdDificultad:separator(" ")
cmdDificultad:groupType("normal")
cmdDificultad:register()

local cmdVolver = TalkAction("!volver")
function cmdVolver.onSay(player)
	if not Expedicion.enRegion(player:getPosition()) then
		aviso(player, "La Piedra de Retorno solo funciona en las Tierras Grises.")
		return true
	end
	Lanzamiento.iniciar(player, nil, 0, "Piedra de Retorno", CFG.CARGA_VOLVER, function(p)
		p:teleportTo(CFG.CAMPAMENTO)
		CFG.CAMPAMENTO:sendMagicEffect(CONST_ME_TELEPORT)
	end, { danio = true })
	return true
end
cmdVolver:groupType("normal")
cmdVolver:register()

local cmdEvento = TalkAction("!evento")
function cmdEvento.onSay(player, words, param)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not CFG.PROBADORES[player:getName()] then
		return false
	end
	terminarEvento()
	local tipo = (param or ""):gsub("%s", "")
	local ok = EVENTOS[tipo] and EVENTOS[tipo](tipo == "horda" and player or nil)
	aviso(player, ok and ("Evento " .. tipo .. " forzado.") or "Uso: !evento veta | !evento horda")
	return true
end
cmdEvento:separator(" ")
cmdEvento:groupType("normal")
cmdEvento:register()

-- Portales Vigilia <-> Campamento ---------------------------------------------------------------
local viaje = MoveEvent()
function viaje.onStepIn(creature, item)
	local player = creature:getPlayer()
	if not player then
		return true
	end
	if item:getActionId() == CFG.AID_IDA then
		player:teleportTo(CFG.CAMPAMENTO)
		aviso(player, "Llegas al Campamento, a las puertas de Las Tierras Grises.")
	else
		player:teleportTo(player:getTown():getTemplePosition())
	end
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	return true
end
viaje:type("stepin")
viaje:aid(CFG.AID_IDA, CFG.AID_VUELTA)
viaje:register()

local portalesArranque = GlobalEvent("ExpedicionPortales")
function portalesArranque.onStartup()
	for _, d in ipairs({ { CFG.PORTAL_IDA, CFG.AID_IDA }, { CFG.PORTAL_VUELTA, CFG.AID_VUELTA } }) do
		local t = d[1] and Tile(d[1])
		if t and not t:getItemById(CFG.ITEM_PORTAL) then
			local it = Game.createItem(CFG.ITEM_PORTAL, 1, d[1])
			if it then
				it:setActionId(d[2])
			end
		end
	end
	return true
end
portalesArranque:register()
