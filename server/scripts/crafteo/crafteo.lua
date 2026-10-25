-- Crafteo (fase 4): profesiones, estaciones, recetas, calidad y antiduplicación. Plan: vault OT-MMO/fase4/fase4.md.
--
-- Estaciones en la plaza de Refugio (creadas al arrancar): yunque (Herrería), mesa de alquimia (Alquimia) y
-- banco de carpintero (Carpintería). Usarlas abre la ventana de crafteo del cliente (modules/game_crafteo).
-- El servidor manda; el cliente solo pide. Opcode extendido 103:
--   servidor -> cliente  «R|profesion|nombre|nivel|xp|xpNivel|xpSiguiente|r1~r2~...»   recetas de una estación
--                        receta: id^nombre^nivel^resultado^cantidad^ingredientes^xp^equipo
--                        ingredientes: «id:necesita:tiene,id:necesita:tiene»
--   cliente -> servidor  «F|receta|veces»  fabricar (cada una es una carga de 2 s que moverse interrumpe)
-- Antiduplicación: se quitan los ingredientes ANTES de crear el resultado; si no cabe, va al buzón.

Crafteo = {}

local OPCODE = 103
local CARGA = 2000
local NIVEL_MAX = 20

-- El cliente pinta cp1252 y este archivo es UTF-8.
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["¡"] = "\161", ["¿"] = "\191", ["·"] = "\183" }
local function cp(s)
	return (s:gsub("[\194-\226][\128-\191]+", function(c)
		return CP[c] or c
	end))
end

local PROFESIONES = {
	herreria = { nombre = "Herrería", storage = 47100, estacion = { item = 3458, pos = Position(1468, 1347, 7), aid = 46101 } },
	alquimia = { nombre = "Alquimia", storage = 47101, estacion = { item = 8995, pos = Position(1470, 1358, 7), aid = 46102 } },
	carpinteria = { nombre = "Carpintería", storage = 47102, estacion = { item = 2743, pos = Position(1474, 1347, 7), aid = 46103 } },
	sastreria = { nombre = "Sastrería", storage = 47103, estacion = { item = 24414, pos = Position(1480, 1347, 7), aid = 46104 } },
	cocina = { nombre = "Cocina", storage = 47104, estacion = { item = 2535, pos = Position(1480, 1358, 7), aid = 46105 } },
}

-- Puertas de los talleres (maps/vigilia/construccion.json «puertas_publicas»): se abren al arrancar para que
-- el clic en una estación camine hasta ella sin abrir la puerta antes. Quien la cierre, la cierra.
local PUERTAS_TALLERES = { { 1469, 1352 }, { 1475, 1352 }, { 1481, 1352 }, { 1470, 1354 }, { 1480, 1354 }, { 1484, 1353 } }

local M = { mineral = 5880, madera = 5901, hierba = 3736, hueso = 3115, lingote = 3110, mango = 5941, cuero = 5878, carne = 3577, tela = 5909 }

-- equipo = «arma» | «escudo» | «armadura»: tira calidad y aplica el bono al atributo que toca.
local RECETAS = {
	{ id = 1, prof = "herreria", nombre = "Lingote de hierro", nivel = 1, resultado = M.lingote, cantidad = 1, xp = 5, ing = { { M.mineral, 2 } } },
	{ id = 2, prof = "herreria", nombre = "Hacha de hierro", nivel = 2, resultado = 3274, cantidad = 1, xp = 20, equipo = "arma", ing = { { M.lingote, 3 }, { M.mango, 1 } } },
	{ id = 3, prof = "herreria", nombre = "Espada de hierro", nivel = 3, resultado = 3264, cantidad = 1, xp = 25, equipo = "arma", ing = { { M.lingote, 3 }, { M.mango, 1 } } },
	{ id = 4, prof = "herreria", nombre = "Yelmo de hierro", nivel = 4, resultado = 3353, cantidad = 1, xp = 25, equipo = "armadura", ing = { { M.lingote, 3 } } },
	{ id = 5, prof = "herreria", nombre = "Escudo de acero", nivel = 6, resultado = 3409, cantidad = 1, xp = 40, equipo = "escudo", ing = { { M.lingote, 5 }, { M.madera, 2 } } },
	{ id = 6, prof = "herreria", nombre = "Armadura de latón", nivel = 8, resultado = 3359, cantidad = 1, xp = 60, equipo = "armadura", ing = { { M.lingote, 6 } } }, -- la cota de mallas ya viene en el kit del Guardián
	{ id = 11, prof = "carpinteria", nombre = "Mango", nivel = 1, resultado = M.mango, cantidad = 1, xp = 5, ing = { { M.madera, 2 } } },
	{ id = 12, prof = "carpinteria", nombre = "Lanza", nivel = 2, resultado = 3277, cantidad = 1, xp = 15, equipo = "arma", ing = { { M.madera, 2 }, { M.lingote, 1 } } },
	{ id = 13, prof = "carpinteria", nombre = "Escudo de madera", nivel = 3, resultado = 3412, cantidad = 1, xp = 20, equipo = "escudo", ing = { { M.madera, 5 } } },
	{ id = 15, prof = "carpinteria", nombre = "Flechas", nivel = 1, resultado = 3447, cantidad = 20, xp = 4, ing = { { M.madera, 1 }, { M.hueso, 1 } } }, -- munición del Cazador
	{ id = 14, prof = "carpinteria", nombre = "Arco", nivel = 5, resultado = 3350, cantidad = 1, xp = 35, equipo = "arma", ing = { { M.madera, 6 }, { M.hierba, 1 } } },
	{ id = 21, prof = "alquimia", nombre = "Poción de vida pequeña", nivel = 1, resultado = 7876, cantidad = 1, xp = 6, ing = { { M.hierba, 2 } } },
	{ id = 22, prof = "alquimia", nombre = "Poción de vida", nivel = 4, resultado = 266, cantidad = 1, xp = 15, ing = { { M.hierba, 3 }, { M.hueso, 1 } } },
	{ id = 23, prof = "alquimia", nombre = "Poción de maná", nivel = 4, resultado = 268, cantidad = 1, xp = 15, ing = { { M.hierba, 3 }, { M.mineral, 1 } } },
	-- Sastrería: armadura ligera (Druida y Hechicero). El cuero lo sueltan los Lobos Grises.
	{ id = 31, prof = "sastreria", nombre = "Gorro de cuero", nivel = 1, resultado = 3355, cantidad = 1, xp = 10, equipo = "armadura", ing = { { M.cuero, 2 } } },
	{ id = 32, prof = "sastreria", nombre = "Botas de cuero", nivel = 2, resultado = 3552, cantidad = 1, xp = 15, equipo = "armadura", ing = { { M.cuero, 3 } } },
	{ id = 33, prof = "sastreria", nombre = "Pantalones de cuero", nivel = 3, resultado = 3559, cantidad = 1, xp = 20, equipo = "armadura", ing = { { M.cuero, 4 } } },
	{ id = 34, prof = "sastreria", nombre = "Armadura de cuero", nivel = 4, resultado = 3361, cantidad = 1, xp = 25, equipo = "armadura", ing = { { M.cuero, 6 } } },
	{ id = 35, prof = "sastreria", nombre = "Armadura tachonada", nivel = 8, resultado = 3378, cantidad = 1, xp = 45, equipo = "armadura", ing = { { M.cuero, 6 }, { M.lingote, 2 } } },
	-- tela para Hechicero y Druida (la sueltan bandidos y contrabandistas)
	{ id = 36, prof = "sastreria", nombre = "Túnica roja", nivel = 2, resultado = 3564, cantidad = 1, xp = 15, equipo = "armadura", ing = { { M.tela, 3 } } },
	{ id = 37, prof = "sastreria", nombre = "Sombrero de bruja", nivel = 4, resultado = 9653, cantidad = 1, xp = 25, equipo = "armadura", ing = { { M.tela, 3 }, { M.cuero, 1 } } },
	{ id = 38, prof = "sastreria", nombre = "Abrigo étnico", nivel = 8, resultado = 8064, cantidad = 1, xp = 45, equipo = "armadura", ing = { { M.tela, 6 }, { M.cuero, 2 } } },
	-- Cocina: platos que se comen (comida = efecto en server/scripts/crafteo/comida.lua, por actionid).
	{ id = 41, prof = "cocina", nombre = "Jamón asado", nivel = 1, resultado = 3582, cantidad = 1, xp = 6, comida = 46301, ing = { { M.carne, 2 } } },
	{ id = 42, prof = "cocina", nombre = "Caldo de huesos", nivel = 3, resultado = 9079, cantidad = 1, xp = 12, comida = 46302, ing = { { M.hueso, 2 }, { M.hierba, 2 } } },
	{ id = 43, prof = "cocina", nombre = "Asado del cazador", nivel = 5, resultado = 22187, cantidad = 1, xp = 20, comida = 46303, ing = { { M.carne, 3 }, { M.hierba, 2 } } },
}
local POR_ID = {}
for _, r in ipairs(RECETAS) do
	POR_ID[r.id] = r
end

-- Calidad: probabilidades a nivel 1 y a nivel 20 (se interpola) y bono al atributo.
local CALIDADES = {
	{ nombre = "común", n1 = 85, n20 = 40, bono = 0 },
	{ nombre = "poco común", n1 = 14, n20 = 40, bono = 1 },
	{ nombre = "rara", n1 = 1, n20 = 17, bono = 2 },
	{ nombre = "épica", n1 = 0, n20 = 3, bono = 3 },
}

-- Nivel de profesión a partir de la experiencia: para pasar del nivel n al n+1 hacen falta 25·n puntos.
local function xpParaNivel(n)
	return 25 * n * (n - 1) / 2
end

local function nivel(xp)
	local n = 1
	while n < NIVEL_MAX and xp >= xpParaNivel(n + 1) do
		n = n + 1
	end
	return n
end

local function xpDe(player, prof)
	return math.max(0, player:getStorageValue(PROFESIONES[prof].storage))
end

local function cuenta(player, id)
	return player:getItemCount(id)
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, cp(texto))
end

local function enviarRecetas(player, prof)
	local p = PROFESIONES[prof]
	local xp = xpDe(player, prof)
	local n = nivel(xp)
	local filas = {}
	for _, r in ipairs(RECETAS) do
		if r.prof == prof then
			local ing = {}
			for _, i in ipairs(r.ing) do
				ing[#ing + 1] = ("%d:%d:%d"):format(i[1], i[2], cuenta(player, i[1]))
			end
			filas[#filas + 1] = table.concat({ r.id, r.nombre, r.nivel, r.resultado, r.cantidad, table.concat(ing, ","), r.xp, r.equipo and 1 or 0 }, "^")
		end
	end
	player:sendExtendedOpcode(OPCODE, cp(("R|%s|%s|%d|%d|%d|%d|%s"):format(prof, p.nombre, n, xp, xpParaNivel(n),
		n < NIVEL_MAX and xpParaNivel(n + 1) or xpParaNivel(n), table.concat(filas, "~"))))
end

local function tirarCalidad(n)
	local t = (n - 1) / (NIVEL_MAX - 1)
	local tirada, acum = math.random() * 100, 0
	for i = #CALIDADES, 1, -1 do -- de la mejor a la peor: la común se queda con el resto
		local c = CALIDADES[i]
		acum = acum + c.n1 + (c.n20 - c.n1) * t
		if i > 1 and tirada < acum then
			return c
		end
	end
	return CALIDADES[1]
end

-- La calidad (poco común, rara, épica) la guarda Equipo en el objeto: el extra al atributo y el multiplicador de los
-- bonus salen de otmmo_calidades y se editan en el panel.
local function aplicarCalidad(item, receta, calidad, autor)
	local descripcion = ("Calidad %s. Hecho por %s."):format(calidad.nombre, autor)
	if calidad.bono > 0 and Equipo then
		Equipo.marcarCalidad(item, calidad.bono, receta.nombre:lower(), descripcion)
		return
	end
	item:setAttribute(ITEM_ATTRIBUTE_NAME, cp(receta.nombre:lower() .. " (" .. calidad.nombre .. ")"))
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(descripcion))
end

local function puedeFabricar(player, receta)
	local n = nivel(xpDe(player, receta.prof))
	if n < receta.nivel then
		return false, ("Necesitas %s nivel %d."):format(PROFESIONES[receta.prof].nombre, receta.nivel)
	end
	for _, i in ipairs(receta.ing) do
		if cuenta(player, i[1]) < i[2] then
			return false, "Te faltan materiales."
		end
	end
	local e = PROFESIONES[receta.prof].estacion.pos
	if player:getPosition():getDistance(e) > 2 or player:getPosition().z ~= e.z then
		return false, "Acércate a la estación."
	end
	return true
end

local function fabricarUna(player, receta)
	local ok, motivo = puedeFabricar(player, receta)
	if not ok then
		aviso(player, motivo)
		return false
	end
	-- 1) quitar ingredientes; si algo falla aquí, no se crea nada
	for _, i in ipairs(receta.ing) do
		if not player:removeItem(i[1], i[2]) then
			aviso(player, "Te faltan materiales.")
			return false
		end
	end
	-- 2) crear el resultado
	local antes = nivel(xpDe(player, receta.prof))
	local calidad = receta.equipo and tirarCalidad(antes) or nil
	local item
	if calidad then
		-- equipo: se crea con su calidad antes de dárselo (el tier del marco de color tiene que ir ya en el objeto)
		item = Game.createItem(receta.resultado, 1)
		if item then
			aplicarCalidad(item, receta, calidad, player:getName())
			if player:addItemEx(item, false) ~= RETURNVALUE_NOERROR then
				player:getInbox():addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT)
				aviso(player, "No cabía en tu mochila: está en tu buzón.")
			end
		end
	else
		item = player:addItem(receta.resultado, receta.cantidad, false)
		if not item then
			item = player:getInbox():addItem(receta.resultado, receta.cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
			aviso(player, "No cabía en tu mochila: está en tu buzón.")
		end
	end
	if item and receta.comida then
		item:setActionId(receta.comida)
		item:setAttribute(ITEM_ATTRIBUTE_NAME, cp(receta.nombre:lower()))
		item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(Comida and Comida.describir(receta.comida) or ""))
	end
	-- 3) experiencia de profesión y registro
	local ganada = Razas and Razas.xpOficio(player, receta.prof, receta.xp) or receta.xp -- +10 % de oficio racial
	local xp = xpDe(player, receta.prof) + ganada
	player:setStorageValue(PROFESIONES[receta.prof].storage, xp)
	local despues = nivel(xp)
	db.query(("INSERT INTO `otmmo_crafteo` (`player_id`, `receta`, `calidad`, `fecha`) VALUES (%d, %d, %s, %d)")
		:format(player:getGuid(), receta.id, db.escapeString(calidad and calidad.nombre or ""), os.time()))
	if Logros then Logros.evento(player, "crafteo") end
	player:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
	local fabricado = receta.nombre .. (calidad and (" (" .. calidad.nombre .. ")") or "")
	if calidad and calidad.bono > 0 and Equipo then
		fabricado = Equipo.nombreColor(fabricado, calidad.bono) -- nombre en el color de su calidad (cp ya aplicado)
	end
	aviso(player, ("Fabricas %s. +%d de %s."):format(fabricado, ganada, PROFESIONES[receta.prof].nombre))
	if despues > antes then
		aviso(player, ("¡%s sube a nivel %d!"):format(PROFESIONES[receta.prof].nombre, despues))
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end
	return true
end

local function fabricar(player, receta, veces)
	local ok, motivo = puedeFabricar(player, receta)
	if not ok then
		aviso(player, motivo)
		return
	end
	Lanzamiento.iniciar(player, nil, 0, receta.nombre, CARGA, function(p)
		local hecho = fabricarUna(p, receta)
		enviarRecetas(p, receta.prof)
		if hecho and veces > 1 then
			addEvent(function(id)
				local pp = Player(id)
				if pp then
					fabricar(pp, receta, veces - 1)
				end
			end, 100, p:getId())
		end
	end)
end

-- Eventos -----------------------------------------------------------------------------------------

local usar = Action()
function usar.onUse(player, item)
	for clave, p in pairs(PROFESIONES) do
		if p.estacion.aid == item:getActionId() then
			enviarRecetas(player, clave)
		end
	end
	return true
end
usar:aid(46101, 46102, 46103, 46104, 46105)
usar:register()

local opcode = CreatureEvent("CrafteoOpcode")
function opcode.onExtendedOpcode(player, op, buffer)
	if op ~= OPCODE then
		return
	end
	local id, veces = buffer:match("^F|(%d+)|(%d+)")
	local receta = POR_ID[tonumber(id)]
	if receta then
		fabricar(player, receta, math.max(1, math.min(10, tonumber(veces) or 1)))
	end
end
opcode:register()

local login = CreatureEvent("CrafteoLogin")
function login.onLogin(player)
	player:registerEvent("CrafteoOpcode")
	return true
end
login:register()

local arranque = GlobalEvent("CrafteoArranque")
function arranque.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `otmmo_crafteo` (
		`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		`player_id` INT NOT NULL, `receta` INT NOT NULL, `calidad` VARCHAR(16) NOT NULL, `fecha` INT NOT NULL,
		KEY `jugador` (`player_id`))]])
	for _, p in pairs(PROFESIONES) do
		local e = p.estacion
		local tile = Tile(e.pos)
		if tile and not tile:getItemById(e.item) then
			local it = Game.createItem(e.item, 1, e.pos)
			if it then
				it:setActionId(e.aid)
			end
		end
	end
	for _, xy in ipairs(PUERTAS_TALLERES) do
		local tile = Tile(Position(xy[1], xy[2], 7))
		for _, d in ipairs(KeyDoorTable) do
			local puerta = tile and tile:getItemById(d.closedDoor)
			if puerta then
				puerta:transform(d.openDoor)
				break
			end
		end
	end
	return true
end
arranque:register()

-- !oficios: nivel de cada profesión.
local cmd = TalkAction("!oficios")
function cmd.onSay(player)
	local partes = {}
	for _, clave in ipairs({ "herreria", "carpinteria", "alquimia", "sastreria", "cocina" }) do
		local xp = xpDe(player, clave)
		partes[#partes + 1] = ("%s %d"):format(PROFESIONES[clave].nombre, nivel(xp))
	end
	aviso(player, "Oficios: " .. table.concat(partes, " · ") .. ".")
	return true
end
cmd:groupType("normal")
cmd:register()

-- ponytail: !materiales da un montón de cada material, solo a los personajes de prueba; quitar antes de abrir.
local PROBADORES = { ["Prueba Uno"] = true, ["Prueba Dos"] = true }
local cmdMat = TalkAction("!materiales")
function cmdMat.onSay(player)
	if not MODO_PRUEBAS then -- modo_pruebas.lua: cerrado en la apertura
		return false
	end
	if not PROBADORES[player:getName()] then
		return false
	end
	-- la madera pesa 5 oz: poca, para que quepa
	for _, par in ipairs({ { M.mineral, 60 }, { M.madera, 10 }, { M.hierba, 20 }, { M.hueso, 5 }, { M.cuero, 20 }, { M.carne, 20 } }) do
		player:addItem(par[1], par[2])
	end
	aviso(player, "Materiales de prueba entregados.")
	return true
end
cmdMat:groupType("normal")
cmdMat:register()

-- Dónde se consigue cada pieza (columna «fuente» del panel de equipo)
EquipoFuentes = EquipoFuentes or {}
for _, r in ipairs(RECETAS) do
	if r.equipo then
		table.insert(EquipoFuentes, { "Crafteo: " .. PROFESIONES[r.prof].nombre, { r.resultado } })
	end
end
