-- Crafteo (fase 4): profesiones, estaciones, recetas, calidad y antiduplicación. Plan: vault OT-MMO/fase4/fase4.md.
--
-- Estaciones en la plaza de Refugio (creadas al arrancar): yunque (Herrería), mesa de alquimia (Alquimia) y
-- banco de carpintero (Carpintería). Usarlas abre la ventana de crafteo del cliente (modules/game_crafteo).
-- El servidor manda; el cliente solo pide. Opcode extendido 103:
--   servidor -> cliente  «R|profesion|nombre|nivel|xp|xpNivel|xpSiguiente|r1~r2~...»   recetas de una estación
--                        receta: id^nombre^nivel^resultado^cantidad^ingredientes^xp^equipo^nivelPj^calidadMin^indice
--                        ingredientes: «id:necesita:tiene:nombre,...» (el nombre, desde el 27-oct; el cliente viejo lo ignora)
--                        nivelPj: nivel de personaje que pide (0 = ninguno); calidadMin: 2 = sale como mínimo poco común
--   cliente -> servidor  «F|receta|veces»  fabricar (cada una es una carga de 2 s que moverse interrumpe)
-- Antiduplicación: se quitan los ingredientes ANTES de crear el resultado; si no cabe, va al buzón.
--
-- Tramos (27-oct, vault OT-MMO/equipo/crafteo-110.md): 1-20 (oficio 1-8, sin nivel de personaje), 90-100 (oficio 15,
-- personaje 90: materiales refinados del Umbral de Brasa, pociones grandes y un plato) y el equipo de ÍNDICE 110 (oficio
-- 20, personaje 100), la tercera vía hacia la raid junto a las heroicas y Aurelia: mismas piezas de valor que las
-- heroicas (scripts/generar-items.py, PAREJAS_CRAFTEO), calidad mínima poco común, y piden lo refinado del 90-100,
-- corazones ardientes (el Portaascuas), cristales del Faro (jefes heroicos) y Emblemas del Faro (saldo, Heroica.saldo).
-- Los tramos 20-90 todavía no existen (oficio 9-14 libre para ellos).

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

local M = { mineral = 5880, madera = 5901, hierba = 3736, hueso = 3115, lingote = 3110, mango = 5941, cuero = 5878, carne = 3577, tela = 5909,
	-- región 10, Umbral de Brasa (monstruos/umbral.lua): baba de sabueso, grumo de magma, hongo de ceniza; corazón ardiente
	-- (el Portaascuas de la Cámara del Noveno Sello lo da siempre; jefes de mundo y algún monstruo, poco)
	baba = 9637, magma = 16130, hongo = 3731, corazon = 9636,
	-- refinados del tramo 90-100 (items.xml propios, scripts/generar-items.py) y el cristal de los jefes heroicos
	basalto = 5889, ignifuga = 5911, templado = 5948, ahumada = 11982, esencia = 44744, cristal = 24962,
	emblema = 22516 } -- el emblema del Faro no es objeto: se cobra del saldo (Heroica.saldo); el id es su icono

-- Nombres de los materiales para la ventana (van en el opcode: el cliente no los sabe en español).
local NOMBRE_MAT = { [M.mineral] = "Mineral de hierro", [M.madera] = "Madera", [M.hierba] = "Hierba estrella", [M.hueso] = "Hueso",
	[M.lingote] = "Lingote de hierro", [M.mango] = "Mango", [M.cuero] = "Cuero", [M.carne] = "Carne", [M.tela] = "Tela",
	[M.baba] = "Baba de sabueso", [M.magma] = "Grumo de magma", [M.hongo] = "Hongo de ceniza", [M.corazon] = "Corazón ardiente",
	[M.basalto] = "Lingote de basalto", [M.ignifuga] = "Tela ignífuga", [M.templado] = "Cuero templado", [M.ahumada] = "Madera ahumada",
	[M.esencia] = "Esencia de brasa", [M.cristal] = "Cristal del Faro", [M.emblema] = "Emblemas del Faro" }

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

	-- Tramo 90-100 (Umbral de Brasa): oficio 15 y personaje 90. Los refinados los gasta el equipo de índice 110.
	{ id = 51, prof = "herreria", nombre = "Lingote de basalto", nivel = 15, pj = 90, resultado = M.basalto, cantidad = 1, xp = 40, ing = { { M.lingote, 3 }, { M.magma, 2 } } },
	{ id = 52, prof = "sastreria", nombre = "Tela ignífuga", nivel = 15, pj = 90, resultado = M.ignifuga, cantidad = 1, xp = 40, ing = { { M.tela, 3 }, { M.baba, 2 } } },
	{ id = 53, prof = "sastreria", nombre = "Cuero templado", nivel = 15, pj = 90, resultado = M.templado, cantidad = 1, xp = 40, ing = { { M.cuero, 3 }, { M.magma, 1 }, { M.baba, 1 } } },
	{ id = 54, prof = "carpinteria", nombre = "Madera ahumada", nivel = 15, pj = 90, resultado = M.ahumada, cantidad = 1, xp = 40, ing = { { M.madera, 4 }, { M.magma, 1 }, { M.hongo, 1 } } },
	{ id = 55, prof = "alquimia", nombre = "Esencia de brasa", nivel = 15, pj = 90, resultado = M.esencia, cantidad = 1, xp = 40, ing = { { M.hongo, 2 }, { M.baba, 1 }, { M.hierba, 2 } } },
	{ id = 56, prof = "alquimia", nombre = "Gran poción de vida", nivel = 15, pj = 90, resultado = 239, cantidad = 3, xp = 30, ing = { { M.hierba, 4 }, { M.hongo, 1 } } },
	{ id = 57, prof = "alquimia", nombre = "Gran poción de maná", nivel = 15, pj = 90, resultado = 238, cantidad = 3, xp = 30, ing = { { M.hierba, 4 }, { M.hongo, 1 }, { M.mineral, 1 } } },
	{ id = 58, prof = "alquimia", nombre = "Poción de espíritu fuerte", nivel = 15, pj = 90, resultado = 7642, cantidad = 2, xp = 30, ing = { { M.hierba, 3 }, { M.hongo, 1 }, { M.baba, 1 } } },
	{ id = 59, prof = "cocina", nombre = "Asado de brasa", nivel = 15, pj = 90, resultado = 9081, cantidad = 1, xp = 30, comida = 46304, ing = { { M.carne, 3 }, { M.hongo, 2 } } },
}

-- Equipo de ÍNDICE 110 (oficio 20, personaje 100): las piezas «del Crisol», del valor de las heroicas (generar-items.py,
-- PAREJAS_CRAFTEO). Coste por ranura (en la escala de los precios de Aurelia): refinado de su oficio, esencia de brasa,
-- corazón ardiente, cristal del Faro y emblemas del Faro (saldo). PROVISIONAL: medir con jugadores.
local COSTE = { -- ranura = { refinado, esencia, corazón, cristal, emblemas, xp }
	cabeza = { 4, 1, 1, 4, 6, 120 }, cuerpo = { 6, 2, 2, 6, 8, 160 }, piernas = { 5, 2, 1, 5, 7, 140 }, pies = { 3, 1, 1, 4, 5, 100 },
	arma = { 6, 2, 2, 7, 10, 200 }, escudo = { 5, 1, 1, 5, 7, 140 },
}
local PIEZAS_110 = { -- id, prof, nombre, resultado, ranura, refinado, extra (otro material de otro oficio)
	{ 61, "sastreria", "Diadema del Crisol", 44637, "cabeza", M.ignifuga },
	{ 62, "sastreria", "Túnica del Crisol", 44619, "cuerpo", M.ignifuga },
	{ 63, "sastreria", "Calzas del Crisol", 44643, "piernas", M.ignifuga },
	{ 64, "sastreria", "Sandalias del Crisol", 44649, "pies", M.ignifuga },
	{ 65, "sastreria", "Casco del Crisol", 34156, "cabeza", M.templado },
	{ 66, "sastreria", "Jubón del Crisol", 31579, "cuerpo", M.templado },
	{ 67, "sastreria", "Perneras del Crisol", 36667, "piernas", M.templado },
	{ 68, "sastreria", "Botas del Crisol", 39161, "pies", M.templado },
	{ 69, "herreria", "Yelmo del Crisol", 49531, "cabeza", M.basalto },
	{ 70, "herreria", "Coraza del Crisol", 44621, "cuerpo", M.basalto },
	{ 71, "herreria", "Grebas del Crisol", 28720, "piernas", M.basalto },
	{ 72, "herreria", "Escarpes del Crisol", 30394, "pies", M.basalto },
	{ 73, "herreria", "Espada del Crisol", 34155, "arma", M.basalto, M.ahumada },  -- Guardián (una mano)
	{ 74, "herreria", "Escudo del Crisol", 28721, "escudo", M.basalto, M.ahumada }, -- Guardián
	{ 75, "carpinteria", "Varita del Crisol", 39162, "arma", M.ahumada, M.basalto }, -- Hechicero y Brujo
	{ 76, "carpinteria", "Vara del Crisol", 39163, "arma", M.ahumada, M.basalto },   -- Druida
	{ 77, "carpinteria", "Arco del Crisol", 28718, "arma", M.ahumada, M.templado },  -- Cazador
	-- Bardo: sus instrumentos del Faro (sin arte nuevo; mismo objeto que el de las heroicas, con el nombre del Crisol)
	{ 78, "carpinteria", "Bandurria del Crisol", 60112, "arma", M.ahumada, M.templado }, -- Canción de Guerra
	{ 79, "carpinteria", "Cuerno del Crisol", 60125, "arma", M.ahumada, M.basalto },     -- Disonancia
	{ 80, "carpinteria", "Arpa del Crisol", 60138, "arma", M.ahumada, M.templado },      -- Himno
}
for _, p in ipairs(PIEZAS_110) do
	local c = COSTE[p[5]]
	local ing = { { p[6], c[1] } }
	if p[7] then
		ing[#ing + 1] = { p[7], 1 }
	end
	for _, extra in ipairs({ { M.esencia, c[2] }, { M.corazon, c[3] }, { M.cristal, c[4] }, { M.emblema, c[5] } }) do
		ing[#ing + 1] = extra
	end
	RECETAS[#RECETAS + 1] = { id = p[1], prof = p[2], nombre = p[3], nivel = 20, pj = 100, resultado = p[4], cantidad = 1, xp = c[6],
		equipo = p[5] == "escudo" and "escudo" or (p[5] == "arma" and "arma" or "armadura"), calidadMin = 2, indice = 110, ing = ing }
end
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
	if id == M.emblema then
		return Heroica and Heroica.saldo(player) or 0
	end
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
				ing[#ing + 1] = ("%d:%d:%d:%s"):format(i[1], i[2], cuenta(player, i[1]), NOMBRE_MAT[i[1]] or "")
			end
			filas[#filas + 1] = table.concat({ r.id, r.nombre, r.nivel, r.resultado, r.cantidad, table.concat(ing, ","), r.xp, r.equipo and 1 or 0,
				r.pj or 0, r.calidadMin or 1, r.indice or 0 }, "^")
		end
	end
	player:sendExtendedOpcode(OPCODE, cp(("R|%s|%s|%d|%d|%d|%d|%s"):format(prof, p.nombre, n, xp, xpParaNivel(n),
		n < NIVEL_MAX and xpParaNivel(n + 1) or xpParaNivel(n), table.concat(filas, "~"))))
end

-- minimo = 2: la común no sale y el resto se reparte en proporción (a oficio 20: poco común 67, rara 28, épica 5, como el
-- botín de los jefes, 70/25/5).
local function tirarCalidad(n, minimo)
	minimo = minimo or 1
	local t = (n - 1) / (NIVEL_MAX - 1)
	local peso, total = {}, 0
	for i = minimo, #CALIDADES do
		local c = CALIDADES[i]
		peso[i] = c.n1 + (c.n20 - c.n1) * t
		total = total + peso[i]
	end
	local tirada, acum = math.random() * total, 0
	for i = #CALIDADES, minimo + 1, -1 do -- de la mejor a la peor: la más baja se queda con el resto
		acum = acum + peso[i]
		if tirada < acum then
			return CALIDADES[i]
		end
	end
	return CALIDADES[minimo]
end

-- La calidad (poco común, rara, épica) la guarda Equipo en el objeto: el extra al atributo y el multiplicador de los
-- bonus salen de otmmo_calidades y se editan en el panel.
local function aplicarCalidad(item, receta, calidad, autor)
	local descripcion = ("Calidad %s. Hecho por %s."):format(calidad.nombre, autor)
	if receta.indice then
		descripcion = ("Calidad %s. Hecho por %s · índice de objeto %d."):format(calidad.nombre, autor, receta.indice)
	end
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
	if receta.pj and player:getLevel() < receta.pj then
		return false, ("Necesitas nivel %d de personaje."):format(receta.pj)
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
	-- 1) quitar ingredientes; si algo falla aquí, no se crea nada. Los emblemas (saldo) se cobran primero y se devuelven
	-- si falla un objeto (los objetos que ya se quitaron no vuelven: no debería pasar, ya se miró todo en puedeFabricar).
	local emblemas = 0
	for _, i in ipairs(receta.ing) do
		if i[1] == M.emblema then
			if not (Heroica and Heroica.gastar(player, i[2])) then
				aviso(player, "Te faltan emblemas del Faro.")
				return false
			end
			emblemas = emblemas + i[2]
		end
	end
	for _, i in ipairs(receta.ing) do
		if i[1] ~= M.emblema and not player:removeItem(i[1], i[2]) then
			if emblemas > 0 then
				Heroica.sumar(player, emblemas)
			end
			aviso(player, "Te faltan materiales.")
			return false
		end
	end
	-- 2) crear el resultado
	local antes = nivel(xpDe(player, receta.prof))
	local calidad = receta.equipo and tirarCalidad(antes, receta.calidadMin) or nil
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
