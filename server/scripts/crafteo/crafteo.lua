-- Crafteo (fase 4): profesiones, estaciones, recetas, calidad y antiduplicación. Plan: vault OT-MMO/fase4/fase4.md.
--
-- Estaciones en la plaza de Refugio (creadas al arrancar): yunque (Herrería), mesa de alquimia (Alquimia) y
-- banco de carpintero (Carpintería). Usarlas abre la ventana de crafteo del cliente (modules/game_crafteo).
-- El servidor manda; el cliente solo pide. Opcode extendido 103:
--   servidor -> cliente  «R|profesion|nombre|nivel|xp|xpNivel|xpSiguiente|r1~r2~...»   recetas de una estación
--                        receta: id^nombre^nivel^resultado^cantidad^ingredientes^xp^equipo^nivelPj^calidadMin^indice^tramo
--                        ingredientes: «id:necesita:tiene:nombre,...» (el nombre, desde el 27-oct; el cliente viejo lo ignora)
--                        nivelPj: nivel de personaje que pide (0 = ninguno); calidadMin: 2 = sale como mínimo poco común
--                        tramo (desde el 27-oct): rótulo del grupo en la lista («Cenagal · personaje 20»)
--   cliente -> servidor  «F|receta|veces»  fabricar (cada una es una carga de 2 s que moverse interrumpe)
--   Minijuegos (5-nov): «M|receta|veces|asistido», «K|n|ms[|dir]», «G|ms,...», «X», «Q» y servidor -> cliente «S|...», «T|...»:
--                        ver «Minijuegos de crafteo», más abajo.
--   Profesión (30-oct): servidor -> cliente «P|modo|precio|actual|clave^nombre^nivel^resumen~...» abre la ventana para
--                        elegirla; modo = crear (aún no tiene), conservar (tenía varias: se queda con una) o cambiar (con
--                        Telmo, el maestro de oficios, pagando oro); actual = la que tiene ahora (vacío si ninguna)
--                        cliente -> servidor «E|clave» elegir (crear o conservar) · «C|clave» cambiar (tras hablar con Telmo)
-- Una sola profesión de fabricación por personaje (Herrería, Alquimia, Carpintería o Sastrería), elegida al crearlo
-- (server/cuentas/cuentas.py la guarda en el storage PROFESION_ELEGIDA). La Cocina es libre para todos. Lo que fabrica
-- otra profesión se consigue comerciando (correo, intercambio, tiendas). Vault OT-MMO/equipo/profesion-unica.md.
-- Antiduplicación: se quitan los ingredientes ANTES de crear el resultado; si no cabe, va al buzón.
--
-- Tramos (27-oct, vault OT-MMO/equipo/crafteo-110.md): 1-20 (oficio 1-8, sin nivel de personaje), 90-100 (oficio 15,
-- personaje 90: materiales refinados del Umbral de Brasa, pociones grandes y un plato) y el equipo de ÍNDICE 110 (oficio
-- 20, personaje 100), la tercera vía hacia la raid junto a las heroicas y Aurelia: mismas piezas de valor que las
-- heroicas (scripts/generar-items.py, PAREJAS_CRAFTEO), calidad mínima poco común, y piden lo refinado del 90-100,
-- corazones ardientes (el Portaascuas), cristales del Faro (jefes heroicos) y Emblemas del Faro (saldo, Heroica.saldo).
-- Tramos 20-90 (oficio 9-14, una región cada uno): TRAMOS, más abajo.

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
	herreria = { nombre = "Herrería", storage = 47100, estacion = { item = 3458, pos = Position(1433, 1344, 7), aid = 46101 } },
	alquimia = { nombre = "Alquimia", storage = 47101, estacion = { item = 8995, pos = Position(1463, 1344, 7), aid = 46102 } },
	carpinteria = { nombre = "Carpintería", storage = 47102, estacion = { item = 2743, pos = Position(1443, 1344, 7), aid = 46103 } },
	sastreria = { nombre = "Sastrería", storage = 47103, estacion = { item = 24414, pos = Position(1453, 1344, 7), aid = 46104 } },
	cocina = { nombre = "Cocina", storage = 47104, estacion = { item = 2535, pos = Position(1473, 1344, 7), aid = 46105 } },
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
	-- Fotos (server/scripts/fotos/fotos.lua): el «picture» 2639 con el atributo de marco. Solo aparece con Fotos.ACTIVAS.
	{ id = 16, prof = "carpinteria", nombre = "Marco de fotografía", nivel = 2, resultado = 2639, cantidad = 1, xp = 12, marco = true, ing = { { M.madera, 3 }, { M.tela, 1 } } },
	-- Tocadiscos (server/scripts/tocadiscos/tocadiscos.lua): la «santa music box» 20313 con el atributo de tocadiscos.
	-- Solo aparece con Tocadiscos.ACTIVO.
	{ id = 17, prof = "carpinteria", nombre = "Tocadiscos", nivel = 4, resultado = 20313, cantidad = 1, xp = 30, tocadiscos = true, ing = { { M.madera, 6 }, { M.lingote, 2 }, { M.tela, 1 } } },
	{ id = 21, prof = "alquimia", nombre = "Poción de vida pequeña", nivel = 1, resultado = 7876, cantidad = 1, xp = 6, ing = { { M.hierba, 2 } } },
	{ id = 22, prof = "alquimia", nombre = "Poción de vida", nivel = 4, resultado = 266, cantidad = 1, xp = 15, ing = { { M.hierba, 3 }, { M.hueso, 1 } } },
	{ id = 23, prof = "alquimia", nombre = "Poción de maná", nivel = 4, resultado = 268, cantidad = 1, xp = 15, ing = { { M.hierba, 3 }, { M.mineral, 1 } } },
	-- Bola de cristal (server/scripts/bola_cristal/bola_cristal.lua): la «crystal ball» 3076. Solo aparece con BolaCristal.ACTIVO.
	{ id = 24, prof = "alquimia", nombre = "Bola de cristal", nivel = 5, resultado = 3076, cantidad = 1, xp = 30, bola = true, ing = { { M.mineral, 4 }, { M.hierba, 3 }, { M.lingote, 1 } } },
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
	-- Gunslinger: sus armas del Faro (mismo objeto que el de las heroicas, con el nombre del Crisol)
	{ 81, "carpinteria", "Pistolas del Crisol", 60152, "arma", M.ahumada, M.basalto },   -- Pistolero
	{ 82, "carpinteria", "Rifle del Crisol", 60165, "arma", M.ahumada, M.templado },     -- Tirador
	{ 83, "carpinteria", "Metralleta del Crisol", 60178, "arma", M.ahumada, M.basalto }, -- Ráfaga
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
-- Tramos 20-90 (27-oct; vault OT-MMO/equipo/crafteo-tramos.md): uno por región (2 a 9), oficio 9-14 y el nivel de
-- personaje de la región. Cada uno: 3 refinados (Herrería, Sastrería, Alquimia) con los materiales que sueltan sus
-- monstruos, 2 pociones, 1 plato (comida.lua, regeneración) y el equipo: túnica (tela), jubón (cuero), coraza (placas),
-- arma del Guardián, arco, vara, varita, los 3 instrumentos del Bardo y las 3 armas del Gunslinger de ese nivel. El equipo vale el de misión «rara» de
-- la región al 90 % (scripts/generar-items.py, PAREJAS_TRAMOS): compite sin superar al de misión ni al épico del dungeon.
local TRAMOS = {
	{ clave = "ta", tramo = "Tierras Altas · personaje 13", oficio = 9, pj = 13, raro = 10196, esencia = 11680,
		mats = { [10196] = "Diente de orco", [5897] = "Pata de lobo", [5896] = "Pata de oso" },
		refinados = { { "herreria", "Hierro del norte", 5892, { { 3110, 2 }, { 10196, 1 } } }, { "sastreria", "Cuero de lobo", 10295, { { 5878, 2 }, { 5897, 1 } } }, { "alquimia", "Unto de oso", 11680, { { 5896, 1 }, { 3736, 2 } } } },
		pociones = { { 266, "Poción de vida", 3 }, { 268, "Poción de maná", 3 } }, comida = { 3602, "Hogaza del norte", { { 3577, 2 }, { 3736, 2 } }, 10 },
		equipo = {
			{ "sastreria", "Túnica del Norte", 3562, "cuerpo", 10295, nil },
			{ "sastreria", "Jubón del Norte", 6095, "cuerpo", 10295, nil },
			{ "herreria", "Coraza del Norte", 3397, "cuerpo", 5892, nil },
			{ "herreria", "Espada del Norte", 7385, "arma", 5892, 10295 },
			{ "carpinteria", "Arco del Norte", 8029, "carp", M.madera, 5892 },
			{ "carpinteria", "Vara del Norte", 17111, "carp", M.madera, 5892 },
			{ "carpinteria", "Varita del Norte", 21348, "carp", M.madera, 5892 },
			{ "carpinteria", "Tambor del Norte", 60102, "carp", M.madera, 5892 },
			{ "carpinteria", "Flauta del Norte", 60115, "carp", M.madera, 5892 },
			{ "carpinteria", "Arpa del Norte", 60128, "carp", M.madera, 5892 },
			{ "carpinteria", "Pistolas del Norte", 60142, "carp", M.madera, 5892 },
			{ "carpinteria", "Rifle del Norte", 60155, "carp", M.madera, 5892 },
			{ "carpinteria", "Metralleta del Norte", 60168, "carp", M.madera, 5892 } } },
	{ clave = "cenagal", tramo = "Cenagal · personaje 20", oficio = 10, pj = 20, raro = 9106, esencia = 11466,
		mats = { [5876] = "Piel de caimán", [3578] = "Anguila", [17858] = "Sanguijuela", [9106] = "Cera", [31489] = "Red" },
		refinados = { { "herreria", "Hierro de turbera", 16135, { { 3110, 2 }, { 9106, 1 } } }, { "sastreria", "Piel de caimán curtida", 10279, { { 5876, 2 }, { 5878, 1 } } }, { "alquimia", "Extracto de sanguijuela", 11466, { { 17858, 1 }, { 3736, 2 } } } },
		pociones = { { 266, "Poción de vida", 3 }, { 268, "Poción de maná", 3 } }, comida = { 10219, "Filete de anguila", { { 3578, 2 }, { 3736, 1 } }, 15 },
		equipo = {
			{ "sastreria", "Túnica de Turbera", 21164, "cuerpo", 10279, nil },
			{ "sastreria", "Jubón de Turbera", 8059, "cuerpo", 10279, nil },
			{ "herreria", "Coraza de Turbera", 3380, "cuerpo", 16135, nil },
			{ "herreria", "Hacha de Turbera", 3318, "arma", 16135, 10279 },
			{ "carpinteria", "Arco de Turbera", 12733, "carp", M.madera, 16135 },
			{ "carpinteria", "Vara de Turbera", 36674, "carp", M.madera, 16135 },
			{ "carpinteria", "Varita de Turbera", 21350, "carp", M.madera, 16135 },
			{ "carpinteria", "Bandurria de Turbera", 60103, "carp", M.madera, 16135 },
			{ "carpinteria", "Cuerno de Turbera", 60116, "carp", M.madera, 16135 },
			{ "carpinteria", "Lira de Turbera", 60129, "carp", M.madera, 16135 },
			{ "carpinteria", "Pistolas de Turbera", 60143, "carp", M.madera, 16135 },
			{ "carpinteria", "Rifle de Turbera", 60156, "carp", M.madera, 16135 },
			{ "carpinteria", "Metralleta de Turbera", 60169, "carp", M.madera, 16135 } } },
	{ clave = "costa", tramo = "Costa · personaje 30", oficio = 10, pj = 30, raro = 10275, esencia = 11512,
		mats = { [9666] = "Escama de serpiente", [9644] = "Glándula", [5899] = "Caparazón", [10275] = "Colmillo de gusano", [5895] = "Aleta", [3578] = "Pescado" },
		refinados = { { "herreria", "Placa de caparazón", 10404, { { 3110, 2 }, { 5899, 1 } } }, { "sastreria", "Escama curtida", 21800, { { 5878, 1 }, { 9666, 2 } } }, { "alquimia", "Aceite de glándula", 11512, { { 9644, 1 }, { 3736, 2 } } } },
		pociones = { { 266, "Poción de vida", 3 }, { 268, "Poción de maná", 3 } }, comida = { 3579, "Salmón ahumado", { { 3578, 2 }, { 5895, 1 } }, 20 },
		equipo = {
			{ "sastreria", "Túnica de Salmuera", 8038, "cuerpo", 21800, nil },
			{ "sastreria", "Jubón de Salmuera", 8057, "cuerpo", 21800, nil },
			{ "herreria", "Coraza de Salmuera", 19358, "cuerpo", 10404, nil },
			{ "herreria", "Maza de Salmuera", 3333, "arma", 10404, 21800 },
			{ "carpinteria", "Ballesta de Salmuera", 8021, "carp", M.madera, 10404 },
			{ "carpinteria", "Vara de Salmuera", 28716, "carp", M.madera, 10404 },
			{ "carpinteria", "Varita de Salmuera", 22183, "carp", M.madera, 10404 },
			{ "carpinteria", "Tambor de Salmuera", 60104, "carp", M.madera, 10404 },
			{ "carpinteria", "Flauta de Salmuera", 60117, "carp", M.madera, 10404 },
			{ "carpinteria", "Arpa de Salmuera", 60130, "carp", M.madera, 10404 },
			{ "carpinteria", "Pistolas de Salmuera", 60144, "carp", M.madera, 10404 },
			{ "carpinteria", "Rifle de Salmuera", 60157, "carp", M.madera, 10404 },
			{ "carpinteria", "Metralleta de Salmuera", 60170, "carp", M.madera, 10404 } } },
	{ clave = "cicatriz", tramo = "Cicatriz · personaje 40", oficio = 11, pj = 40, raro = 16121, esencia = 14054,
		mats = { [16121] = "Élitro", [5879] = "Glándula de seda", [9636] = "Brasa viva", [8775] = "Fuelle", [16119] = "Esquirla", [16130] = "Aceite de fundir" },
		refinados = { { "herreria", "Lingote de hollín", 16133, { { 3110, 2 }, { 16130, 1 } } }, { "sastreria", "Seda de vidrio", 5912, { { 5909, 1 }, { 5879, 2 } } }, { "alquimia", "Tintura de esquirla", 14054, { { 16119, 1 }, { 3736, 2 } } } },
		pociones = { { 236, "Poción de vida fuerte", 2 }, { 237, "Poción de maná fuerte", 2 } }, comida = { 3601, "Panecillo de hollín", { { 3577, 2 }, { 3736, 2 } }, 26 },
		equipo = {
			{ "sastreria", "Túnica de Hollín", 14086, "cuerpo", 5912, nil },
			{ "sastreria", "Jubón de Hollín", 22531, "cuerpo", 5912, nil },
			{ "herreria", "Coraza de Hollín", 8054, "cuerpo", 16133, nil },
			{ "herreria", "Espada de Hollín", 3334, "arma", 16133, 5912 },
			{ "carpinteria", "Ballesta de Hollín", 14247, "carp", M.madera, 16133 },
			{ "carpinteria", "Vara de Hollín", 36675, "carp", M.madera, 16133 },
			{ "carpinteria", "Varita de Hollín", 22765, "carp", M.madera, 16133 },
			{ "carpinteria", "Bandurria de Hollín", 60105, "carp", M.madera, 16133 },
			{ "carpinteria", "Cuerno de Hollín", 60118, "carp", M.madera, 16133 },
			{ "carpinteria", "Lira de Hollín", 60131, "carp", M.madera, 16133 },
			{ "carpinteria", "Pistolas de Hollín", 60145, "carp", M.madera, 16133 },
			{ "carpinteria", "Rifle de Hollín", 60158, "carp", M.madera, 16133 },
			{ "carpinteria", "Metralleta de Hollín", 60171, "carp", M.madera, 16133 } } },
	{ clave = "raiz", tramo = "Raíz Antigua · personaje 50", oficio = 12, pj = 50, raro = 5922, esencia = 31335,
		mats = { [120] = "Hojas de plata", [5896] = "Corteza dura", [5879] = "Hilo de seda", [5922] = "Pétalo de orquídea", [4827] = "Musgo de savia" },
		refinados = { { "herreria", "Plata de raíz", 32725, { { 3110, 2 }, { 5896, 1 } } }, { "sastreria", "Tela de hoja de plata", 5910, { { 5909, 1 }, { 120, 1 }, { 5879, 1 } } }, { "alquimia", "Savia de musgo", 31335, { { 4827, 1 }, { 5922, 1 }, { 3736, 1 } } } },
		pociones = { { 236, "Poción de vida fuerte", 2 }, { 237, "Poción de maná fuerte", 2 } }, comida = { 6277, "Pastel de raíces", { { 120, 1 }, { 3736, 2 }, { 3577, 1 } }, 32 },
		equipo = {
			{ "sastreria", "Túnica de Savia", 19391, "cuerpo", 5910, nil },
			{ "sastreria", "Jubón de Savia", 22533, "cuerpo", 5910, nil },
			{ "herreria", "Coraza de Savia", 8055, "cuerpo", 32725, nil },
			{ "herreria", "Hacha de Savia", 7389, "arma", 32725, 5910 },
			{ "carpinteria", "Arco de Savia", 8030, "carp", M.madera, 32725 },
			{ "carpinteria", "Vara de Savia", 49886, "carp", M.madera, 32725 },
			{ "carpinteria", "Varita de Savia", 25700, "carp", M.madera, 32725 },
			{ "carpinteria", "Tambor de Savia", 60106, "carp", M.madera, 32725 },
			{ "carpinteria", "Flauta de Savia", 60119, "carp", M.madera, 32725 },
			{ "carpinteria", "Arpa de Savia", 60132, "carp", M.madera, 32725 },
			{ "carpinteria", "Pistolas de Savia", 60146, "carp", M.madera, 32725 },
			{ "carpinteria", "Rifle de Savia", 60159, "carp", M.madera, 32725 },
			{ "carpinteria", "Metralleta de Savia", 60172, "carp", M.madera, 32725 } } },
	{ clave = "micelio", tramo = "Micelio · personaje 60", oficio = 12, pj = 60, raro = 16139, esencia = 35596,
		mats = { [24381] = "Chitina", [10426] = "Piedra pálida", [16139] = "Micelio vivo" },
		refinados = { { "herreria", "Placa de chitina", 39375, { { 3110, 2 }, { 24381, 1 } } }, { "sastreria", "Fieltro de micelio", 5913, { { 5909, 2 }, { 16139, 1 } } }, { "alquimia", "Polvo de espora", 35596, { { 10426, 1 }, { 3736, 2 } } } },
		pociones = { { 236, "Poción de vida fuerte", 2 }, { 237, "Poción de maná fuerte", 2 } }, comida = { 16103, "Pastel de setas", { { 3577, 2 }, { 24381, 1 } }, 38 },
		equipo = {
			{ "sastreria", "Túnica de Chitina", 29418, "cuerpo", 5913, nil },
			{ "sastreria", "Jubón de Chitina", 27648, "cuerpo", 5913, nil },
			{ "herreria", "Coraza de Chitina", 8056, "cuerpo", 39375, nil },
			{ "herreria", "Martillo de Chitina", 7422, "arma", 39375, 5913 },
			{ "carpinteria", "Arco de Chitina", 14246, "carp", M.madera, 39375 },
			{ "carpinteria", "Vara de Chitina", 49887, "carp", M.madera, 39375 },
			{ "carpinteria", "Varita de Chitina", 28825, "carp", M.madera, 39375 },
			{ "carpinteria", "Bandurria de Chitina", 60107, "carp", M.madera, 39375 },
			{ "carpinteria", "Flauta de Chitina", 60120, "carp", M.madera, 39375 },
			{ "carpinteria", "Lira de Chitina", 60133, "carp", M.madera, 39375 },
			{ "carpinteria", "Pistolas de Chitina", 60147, "carp", M.madera, 39375 },
			{ "carpinteria", "Rifle de Chitina", 60160, "carp", M.madera, 39375 },
			{ "carpinteria", "Metralleta de Chitina", 60173, "carp", M.madera, 39375 } } },
	{ clave = "mesetas", tramo = "Mesetas · personaje 70", oficio = 13, pj = 70, raro = 24389, esencia = 9654,
		mats = { [40585] = "Pluma de grifo", [24389] = "Cuerno de rinoceronte", [7290] = "Cristal de trueno" },
		refinados = { { "herreria", "Acero de cuerno", 10298, { { 3110, 2 }, { 24389, 1 } } }, { "sastreria", "Plumón de grifo", 11684, { { 5909, 1 }, { 5878, 1 }, { 40585, 1 } } }, { "alquimia", "Cristal molido", 9654, { { 7290, 1 }, { 3736, 2 } } } },
		pociones = { { 239, "Gran poción de vida", 2 }, { 238, "Gran poción de maná", 2 } }, comida = { 21146, "Filete del vendaval", { { 3577, 3 }, { 40585, 1 } }, 45 },
		equipo = {
			{ "sastreria", "Túnica del Vendaval", 22535, "cuerpo", 11684, nil },
			{ "sastreria", "Jubón del Vendaval", 32628, "cuerpo", 11684, nil },
			{ "herreria", "Coraza del Vendaval", 3388, "cuerpo", 10298, nil },
			{ "herreria", "Espada del Vendaval", 3288, "arma", 10298, 11684 },
			{ "carpinteria", "Arco del Vendaval", 22866, "carp", M.madera, 10298 },
			{ "carpinteria", "Vara del Vendaval", 47373, "carp", M.madera, 10298 },
			{ "carpinteria", "Varita del Vendaval", 29425, "carp", M.madera, 10298 },
			{ "carpinteria", "Tambor del Vendaval", 60108, "carp", M.madera, 10298 },
			{ "carpinteria", "Cuerno del Vendaval", 60121, "carp", M.madera, 10298 },
			{ "carpinteria", "Arpa del Vendaval", 60134, "carp", M.madera, 10298 },
			{ "carpinteria", "Pistolas del Vendaval", 60148, "carp", M.madera, 10298 },
			{ "carpinteria", "Rifle del Vendaval", 60161, "carp", M.madera, 10298 },
			{ "carpinteria", "Metralleta del Vendaval", 60174, "carp", M.madera, 10298 } } },
	{ clave = "ardamar", tramo = "Ardamar · personaje 80", oficio = 14, pj = 80, raro = 3012, esencia = 39376,
		mats = { [3012] = "Collar de colmillos", [3044] = "Colmillo de jabalí", [11484] = "Polvo de hueso" },
		refinados = { { "herreria", "Lingote de la Puerta", 9058, { { 3110, 2 }, { 3044, 1 } } }, { "sastreria", "Piel de lobo sombrío", 22007, { { 5878, 2 }, { 3012, 1 } } }, { "alquimia", "Ceniza de hueso", 39376, { { 11484, 2 }, { 3736, 1 } } } },
		pociones = { { 239, "Gran poción de vida", 2 }, { 238, "Gran poción de maná", 2 } }, comida = { 3607, "Queso de los Viñedos", { { 3577, 2 }, { 3736, 2 } }, 52 },
		equipo = {
			{ "sastreria", "Túnica de la Puerta", 22537, "cuerpo", 22007, nil },
			{ "sastreria", "Jubón de la Puerta", 40591, "cuerpo", 22007, nil },
			{ "herreria", "Coraza de la Puerta", 22520, "cuerpo", 9058, nil },
			{ "herreria", "Hacha de la Puerta", 7455, "arma", 9058, 22007 },
			{ "carpinteria", "Ballesta de la Puerta", 22867, "carp", M.madera, 9058 },
			{ "carpinteria", "Vara de la Puerta", 43886, "carp", M.madera, 9058 },
			{ "carpinteria", "Varita de la Puerta", 28826, "carp", M.madera, 9058 },
			{ "carpinteria", "Bandurria de la Puerta", 60109, "carp", M.madera, 9058 },
			{ "carpinteria", "Cuerno de la Puerta", 60122, "carp", M.madera, 9058 },
			{ "carpinteria", "Lira de la Puerta", 60135, "carp", M.madera, 9058 },
			{ "carpinteria", "Pistolas de la Puerta", 60149, "carp", M.madera, 9058 },
			{ "carpinteria", "Rifle de la Puerta", 60162, "carp", M.madera, 9058 },
			{ "carpinteria", "Metralleta de la Puerta", 60175, "carp", M.madera, 9058 } } },
	-- Umbral de Brasa (30-oct, auditoría del botín: el tramo 90-100 no tenía equipo de crafteo). Solo el equipo: sus refinados,
	-- pociones y plato son las recetas 51-59 (oficio 15). Pareja: la pieza de misión de nivel 92 (generar-items.py, PAREJAS_TRAMOS).
	{ clave = "umbral", tramo = "Umbral de Brasa · personaje 90", oficio = 15, pj = 90, raro = M.magma, esencia = M.esencia,
		equipo = {
			{ "sastreria", "Túnica de Brasa", 22536, "cuerpo", M.ignifuga, nil },
			{ "sastreria", "Jubón de Brasa", 16110, "cuerpo", M.templado, nil },
			{ "herreria", "Coraza de Brasa", 22519, "cuerpo", M.basalto, nil },
			{ "herreria", "Hacha de Brasa", 8097, "arma", M.basalto, M.templado },
			{ "carpinteria", "Ballesta de Brasa", 27456, "carp", M.madera, M.basalto },
			{ "carpinteria", "Vara de Brasa", 49884, "carp", M.madera, M.basalto },
			{ "carpinteria", "Varita de Brasa", 49883, "carp", M.madera, M.basalto },
			{ "carpinteria", "Tambor de Brasa", 60110, "carp", M.madera, M.basalto },
			{ "carpinteria", "Flauta de Brasa", 60123, "carp", M.madera, M.basalto },
			{ "carpinteria", "Arpa de Brasa", 60136, "carp", M.madera, M.basalto },
			{ "carpinteria", "Pistolas de Brasa", 60150, "carp", M.madera, M.basalto },
			{ "carpinteria", "Rifle de Brasa", 60163, "carp", M.madera, M.basalto },
			{ "carpinteria", "Metralleta de Brasa", 60176, "carp", M.madera, M.basalto } } },
}
-- Coste del equipo de un tramo: n.º de refinado, de esencia (el refinado de Alquimia) y del material raro de la región.
local COSTE_TRAMO = { cuerpo = { 5, 2, 2 }, arma = { 4, 2, 1 }, carp = { 6, 2, 1 } } -- carp: madera + 2 del refinado de Herrería
for n, t in ipairs(TRAMOS) do
	local base = 100 + (n - 1) * 20 -- ids de receta: 100-119 Tierras Altas, 120-139 Cenagal, ...
	local xp = 25 + n * 5
	for i, r in ipairs(t.refinados or {}) do
		RECETAS[#RECETAS + 1] = { id = base + i - 1, prof = r[1], nombre = r[2], nivel = t.oficio, pj = t.pj, resultado = r[3], cantidad = 1,
			xp = xp, ing = r[4], tramo = t.tramo }
	end
	for i, p in ipairs(t.pociones or {}) do
		RECETAS[#RECETAS + 1] = { id = base + 2 + i, prof = "alquimia", nombre = p[2], nivel = t.oficio, pj = t.pj, resultado = p[1],
			cantidad = p[3], xp = xp - 5, ing = { { M.hierba, 3 }, { t.esencia, 1 } }, tramo = t.tramo }
	end
	if t.comida then
		RECETAS[#RECETAS + 1] = { id = base + 5, prof = "cocina", nombre = t.comida[2], nivel = t.oficio, pj = t.pj, resultado = t.comida[1],
			cantidad = 1, xp = xp - 5, comida = 46310 + n - 1, ing = t.comida[3], tramo = t.tramo }
	end
	for i, e in ipairs(t.equipo) do
		local c = COSTE_TRAMO[e[4]]
		local ing = e[4] == "carp" and { { M.madera, c[1] }, { e[6], 2 } } or { { e[5], c[1] } }
		if e[4] == "arma" and e[6] then
			ing[#ing + 1] = { e[6], 2 }
		end
		ing[#ing + 1] = { t.esencia, c[2] }
		ing[#ing + 1] = { t.raro, c[3] }
		RECETAS[#RECETAS + 1] = { id = base + 5 + i, prof = e[1], nombre = e[2], nivel = t.oficio, pj = t.pj, resultado = e[3], cantidad = 1,
			xp = xp * 2, equipo = e[4] == "cuerpo" and "armadura" or "arma", ing = ing, tramo = t.tramo }
	end
	for id, nombre in pairs(t.mats or {}) do
		NOMBRE_MAT[id] = NOMBRE_MAT[id] or nombre
	end
	for _, r in ipairs(t.refinados or {}) do
		NOMBRE_MAT[r[3]] = r[2]
	end
end

-- Orden de la ventana: por tramo (nivel de personaje) y, dentro, como están escritas. Rótulo del tramo (va en el opcode).
for i, r in ipairs(RECETAS) do
	r.orden = i
	r.tramo = r.tramo or (r.indice and "Índice 110 · personaje 100") or (r.pj == 90 and "Umbral de Brasa · personaje 90") or "Oficio 1-20"
end
table.sort(RECETAS, function(a, b)
	if (a.pj or 0) ~= (b.pj or 0) then
		return (a.pj or 0) < (b.pj or 0)
	end
	return a.orden < b.orden
end)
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
	if prof ~= "cocina" and Crafteo.profesion(player) ~= prof then
		n = 0 -- no es la suya: ve las recetas, pero el cliente las pinta todas como bloqueadas
	end
	local filas = {}
	for _, r in ipairs(RECETAS) do
		if r.prof == prof and (not r.marco or (Fotos and Fotos.ACTIVAS)) and (not r.tocadiscos or (Tocadiscos and Tocadiscos.ACTIVO))
			and (not r.bola or (BolaCristal and BolaCristal.ACTIVO)) then
			local ing = {}
			for _, i in ipairs(r.ing) do
				ing[#ing + 1] = ("%d:%d:%d:%s"):format(i[1], i[2], cuenta(player, i[1]), NOMBRE_MAT[i[1]] or "")
			end
			filas[#filas + 1] = table.concat({ r.id, r.nombre, r.nivel, r.resultado, r.cantidad, table.concat(ing, ","), r.xp, r.equipo and 1 or 0,
				r.pj or 0, r.calidadMin or 1, r.indice or 0, r.tramo }, "^")
		end
	end
	player:sendExtendedOpcode(OPCODE, cp(("R|%s|%s|%d|%d|%d|%d|%s"):format(prof, p.nombre, n, xp, xpParaNivel(n),
		n < NIVEL_MAX and xpParaNivel(n + 1) or xpParaNivel(n), table.concat(filas, "~"))))
end

-- Minijuegos (5-nov, vault OT-MMO/crafteo/minijuegos.md §2): la puntuación (0-100) multiplica los pesos de poco común,
-- rara y épica y se renormaliza con la común tal cual. Saltar o < 40 = pesos de siempre: jugar nunca empeora.
local BANDAS = { -- desde, ×poco común, ×rara, ×épica, nombre
	{ 100, 3, 7, 15, "Perfecto" }, { 90, 2.2, 4.5, 8, "Excelente" }, { 70, 1.7, 2.8, 4, "Muy bien" },
	{ 40, 1.3, 1.7, 2, "Bien" }, { 0, 1, 1, 1, "Normal" } }

function Crafteo.banda(puntuacion)
	for _, b in ipairs(BANDAS) do
		if (puntuacion or 0) >= b[1] then
			return b
		end
	end
	return BANDAS[#BANDAS]
end

-- Pesos de cada calidad (índice 1-4) a ese nivel de oficio y puntuación (nil = saltado). Pura: la usa la prueba.
function Crafteo.pesosCalidad(n, minimo, puntuacion)
	minimo = minimo or 1
	local t = (n - 1) / (NIVEL_MAX - 1)
	local b = Crafteo.banda(puntuacion)
	local peso, total = {}, 0
	for i = minimo, #CALIDADES do
		local c = CALIDADES[i]
		peso[i] = (c.n1 + (c.n20 - c.n1) * t) * (i == 1 and 1 or b[i])
		total = total + peso[i]
	end
	return peso, total
end

-- minimo = 2: la común no sale y el resto se reparte en proporción (a oficio 20: poco común 67, rara 28, épica 5, como el
-- botín de los jefes, 70/25/5).
local function tirarCalidad(n, minimo, puntuacion)
	minimo = minimo or 1
	local peso, total = Crafteo.pesosCalidad(n, minimo, puntuacion)
	local tirada, acum = math.random() * total, 0
	for i = #CALIDADES, minimo + 1, -1 do -- de la mejor a la peor: la más baja se queda con el resto
		acum = acum + peso[i]
		if tirada < acum then
			return CALIDADES[i]
		end
	end
	return CALIDADES[minimo]
end
Crafteo.tirarCalidad = tirarCalidad -- para la sonda de pruebas (!qa calidades)

-- La calidad (poco común, rara, épica) la guarda Equipo en el objeto: el extra al atributo y el multiplicador de los
-- bonus salen de otmmo_calidades y se editan en el panel.
-- obra = true: «Obra maestra» (minijuego perfecto en la pieza jugada): cosmética, una línea en la descripción y el
-- atributo propio «obra» (el autor), que viaja con el objeto por comercio, correo y subastas.
local function aplicarCalidad(item, receta, calidad, autor, obra)
	local hecho = obra and ("Obra maestra de %s"):format(autor) or ("Hecho por %s"):format(autor)
	local descripcion = ("Calidad %s. %s."):format(calidad.nombre, hecho)
	if receta.indice then
		descripcion = ("Calidad %s. %s · índice de objeto %d."):format(calidad.nombre, hecho, receta.indice)
	end
	if obra then
		item:setCustomAttribute("obra", cp(autor))
	end
	if calidad.bono > 0 and Equipo then
		Equipo.marcarCalidad(item, calidad.bono, receta.nombre:lower(), descripcion)
		return
	end
	item:setAttribute(ITEM_ATTRIBUTE_NAME, cp(receta.nombre:lower() .. " (" .. calidad.nombre .. ")"))
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(descripcion))
end

local function puedeFabricar(player, receta)
	if receta.marco and not (Fotos and Fotos.ACTIVAS) then
		return false, "Esa receta todavía no está disponible."
	end
	if receta.tocadiscos and not (Tocadiscos and Tocadiscos.ACTIVO) then
		return false, "Esa receta todavía no está disponible."
	end
	if receta.bola and not (BolaCristal and BolaCristal.ACTIVO) then
		return false, "Esa receta todavía no está disponible."
	end
	if receta.prof ~= "cocina" then
		local suya = Crafteo.profesion(player)
		if not suya then
			Crafteo.ventanaProfesion(player)
			return false, "Elige tu profesión primero."
		elseif suya ~= receta.prof then
			return false, ("Tu profesión es %s. Lo de %s lo fabrican otros: cómpraselo o cámbialo; o cambia de profesión con Telmo, en los Talleres.")
				:format(PROFESIONES[suya].nombre, PROFESIONES[receta.prof].nombre)
		end
	end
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

-- Unidades extra de Alquimia y Cocina por puntuación (§4b.4, decidido 5-nov): ≥ 70 = +1, 100 = +2. Solo pociones y
-- platos: los refinados de Alquimia (esencias, untos...) y la bola de cristal no se multiplican.
local function extraPorPuntuacion(receta, puntuacion)
	if not puntuacion or receta.equipo or receta.bola then
		return 0
	end
	if not ((receta.prof == "alquimia" and receta.nombre:lower():find("poci")) or (receta.prof == "cocina" and receta.comida)) then
		return 0
	end
	return puntuacion >= 100 and 2 or (puntuacion >= 70 and 1 or 0)
end

-- res (minijuego; nil = saltado): { puntuacion = 0-100, jugada = true solo en la pieza que se jugó (la que puede ser
-- «Obra maestra»), quemado = true (Cocina: el plato se pierde, los ingredientes también) }.
local function fabricarUna(player, receta, res)
	res = res or {}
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
	local calidad = receta.equipo and tirarCalidad(antes, receta.calidadMin, res.puntuacion) or nil
	local obra = calidad and res.jugada and (res.puntuacion or 0) >= 100
	local cantidad = receta.cantidad + extraPorPuntuacion(receta, res.puntuacion)
	local item
	if res.quemado then
		item = nil -- Cocina quemada: no hay plato (saltar sigue siendo lo seguro)
	elseif calidad then
		-- equipo: se crea con su calidad antes de dárselo (el tier del marco de color tiene que ir ya en el objeto)
		item = Game.createItem(receta.resultado, 1)
		if item then
			aplicarCalidad(item, receta, calidad, player:getName(), obra)
			if player:addItemEx(item, false) ~= RETURNVALUE_NOERROR then
				player:getInbox():addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT)
				aviso(player, "No cabía en tu mochila: está en tu buzón.")
			end
		end
	else
		item = player:addItem(receta.resultado, cantidad, false)
		if not item then
			item = player:getInbox():addItem(receta.resultado, cantidad, INDEX_WHEREEVER, FLAG_NOLIMIT)
			aviso(player, "No cabía en tu mochila: está en tu buzón.")
		end
	end
	-- addItem con cantidad > 1 de algo que no se apila (platos: las unidades extra del minijuego) devuelve una TABLA de
	-- objetos, no uno: se marca cada uno (si no, el plato sale sin efecto y lo de abajo ni se ejecuta).
	for _, it in ipairs(type(item) == "table" and item or { item }) do
		if receta.marco and Fotos and Fotos.marcar then
			Fotos.marcar(it)
		end
		if receta.tocadiscos and Tocadiscos and Tocadiscos.marcar then
			Tocadiscos.marcar(it)
		end
		if receta.bola and BolaCristal and BolaCristal.marcar then
			BolaCristal.marcar(it)
		end
		if receta.comida then
			it:setActionId(receta.comida)
			it:setAttribute(ITEM_ATTRIBUTE_NAME, cp(receta.nombre:lower()))
			it:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, cp(Comida and Comida.describir(receta.comida) or ""))
		end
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
	if cantidad > receta.cantidad then
		fabricado = ("%s x%d (+%d por el minijuego)"):format(fabricado, cantidad, cantidad - receta.cantidad)
	end
	if res.puntuacion then
		logger.info("[Crafteo] {} fabrica {} (receta {}) puntuacion {} jugada {} calidad {} obra {} cantidad {}{}", player:getName(),
			receta.nombre, receta.id, res.puntuacion, tostring(res.jugada == true), calidad and calidad.nombre or "-", tostring(obra == true),
			cantidad, res.quemado and " QUEMADO" or "")
	end
	if res.quemado then
		aviso(player, ("Se te quema %s: no sale plato. +%d de %s."):format(receta.nombre:lower(), ganada, PROFESIONES[receta.prof].nombre))
	else
		aviso(player, ("Fabricas %s. +%d de %s.%s"):format(fabricado, ganada, PROFESIONES[receta.prof].nombre, obra and " ¡Obra maestra!" or ""))
	end
	if despues > antes then
		aviso(player, ("¡%s sube a nivel %d!"):format(PROFESIONES[receta.prof].nombre, despues))
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end
	return true
end

-- puntuacion: la heredada del minijuego de la primera pieza (xN, §5); nil = saltado (como siempre).
local function fabricar(player, receta, veces, puntuacion)
	local ok, motivo = puedeFabricar(player, receta)
	if not ok then
		aviso(player, motivo)
		return
	end
	Lanzamiento.iniciar(player, nil, 0, receta.nombre, CARGA, function(p)
		local hecho = fabricarUna(p, receta, puntuacion and { puntuacion = puntuacion } or nil)
		enviarRecetas(p, receta.prof)
		if hecho and veces > 1 then
			addEvent(function(id)
				local pp = Player(id)
				if pp then
					fabricar(pp, receta, veces - 1, puntuacion)
				end
			end, 100, p:getId())
		end
	end)
end

-- Minijuegos de crafteo (5-nov; vault OT-MMO/crafteo/minijuegos.md) ------------------------------------------------
-- Cinco juegos, uno por oficio. Opcionales: saltar = lo de siempre (F|receta|veces, la carga de 2 s). Protocolo (103):
--   cliente -> servidor  «M|receta|veces|asistido»  quiere jugar (si la receta no tiene minijuego, se fabrica normal)
--                        «K|0|ms»                   acuse: llegó «S» (mide el desfase de red; el cliente nuevo lo manda)
--                        «K|n|ms[|dir]»             entrada n (ms desde que llegó «S», reloj del cliente), al momento;
--                                                   dir (Carpintería): 1 arriba, 2 abajo, 3 izquierda, 4 derecha
--                        «G|ms,ms,...»               fin: los tiempos de todas las entradas (los mismos de los K)
--                        «X»  saltar a mitad (fabrica normal) · «Q»  cancelar (cerró la ventana: no fabrica nada)
--   servidor -> cliente  «S|receta|juego|golpes|lead|pausa|asistido|tol100|tol0|fila~fila~...»  empieza; el patrón lo
--                        decide el servidor (filas por juego, ver JUEGOS) · «T|puntuacion|banda|motivo» resultado
-- Anti-trampa (como Bardo.ritmo): el servidor anota cuándo llega cada K; los tiempos del cliente tienen que cuadrar con
-- esos dentro de JITTER tras quitar el desfase (medio, o el del acuse si solo hay una entrada), y la puntuación se
-- calcula con los tiempos del SERVIDOR menos ese desfase. Si no cuadra: puntuación 0 (calidad normal; no se castiga).
-- xN: se juega solo la primera; las demás heredan la puntuación (la «Obra maestra», solo en la jugada; el quemado, no).
--
-- Juegos (pausa significa algo distinto en cada uno; las filas del «S» también):
--   herreria «Al rojo»     5 golpes al vaivén; pausa = animación del golpe; fila «periodo:centro»
--   sastreria «Puntadas»   10 puntadas a pulso fijo; pausa = pulso (600 ms oficio 1 -> 450 oficio 11+); fila «t» (ms)
--   carpinteria «La veta»  8 flechas, una por ventana; pausa = ventana (ms); fila «dir:inicio»
--   alquimia «Matiz»       3 ingredientes al color pedido; pausa = ciclo de matiz (ms); fila «tono:h0» (grados)
--   cocina «En su punto»   1 gesto: retirar del fuego; fila «T:W:A:fase:centro:medio» (medidor, ver medidorCocina)
local JUEGOS = {
	herreria = { clave = "herreria", golpes = 5, exacto = true, lead = 800, pausa = 460, hueco = 460, tol100 = 40, tol0 = 250 },
	sastreria = { clave = "sastreria", golpes = 10, lead = 900, pausa = 600, hueco = 180, antes = 220, tol100 = 50, tol0 = 220 },
	carpinteria = { clave = "carpinteria", golpes = 8, lead = 900, pausa = 900, hueco = 150, tol100 = 110, tol0 = 450 },
	alquimia = { clave = "alquimia", golpes = 3, exacto = true, lead = 600, pausa = 3000, hueco = 400, tol100 = 125, tol0 = 500 },
	cocina = { clave = "cocina", golpes = 1, lead = 600, pausa = 0, hueco = 0, tol100 = 0, tol0 = 0 },
}
Crafteo.JUEGOS = JUEGOS
local JITTER_JUEGO = 200 -- ms: variación máxima de la red entre lo que dice el cliente y lo que vio el servidor
local MAX_DESFASE = 1000 -- ms: más desfase que esto no es red, es un cliente que retrasa sus golpes
local TOL_PERFECTO, TOL_CERO = 40, 250 -- Herrería (compatibilidad con la prueba del piloto)
local CADUCA = 20000
local sesiones = {} -- [playerId] = { receta, veces, juego, patron, inicio, servidor = { ms }, dirs, ack, asistido, semilla }
local racha = {} -- [playerId] = partidas seguidas con todos los golpes a < 5 ms (aviso de posible bot)

local function juegoDe(receta)
	local j = JUEGOS[receta.prof]
	if not j then
		return nil
	end
	if receta.equipo or ((receta.prof == "alquimia" or receta.prof == "cocina") and extraPorPuntuacion(receta, 100) > 0) then
		local copia = {}
		for k, v in pairs(j) do
			copia[k] = v
		end
		if j.clave == "sastreria" then -- más rápido cuanto más alta la receta
			copia.pausa = 600 - 15 * math.min(10, math.max(0, receta.nivel - 1))
		end
		copia.nivel = receta.nivel
		return copia
	end
	return nil -- materiales: sin minijuego (§5)
end

-- Park-Miller: determinista y sin desbordar el double (s·16807 < 2^46).
local function azar(s)
	s = (s * 16807) % 2147483647
	return s, s / 2147483647
end

-- Patrón de la Herrería: por golpe, periodo del vaivén (se acelera un poco) y punto caliente (300-700 milésimas).
function Crafteo.patron(semilla, golpes)
	local s, l = semilla, {}
	for i = 1, golpes do
		local u, v
		s, u = azar(s)
		s, v = azar(s)
		l[i] = { periodo = 1500 - 70 * (i - 1) + math.floor(u * 120) - 60, centro = 300 + math.floor(v * 400) }
	end
	return l
end

-- Medidor de la Cocina (0-1000) a tau ms del arranque: avance lineal en T ms con un temblor (seno de periodo W y
-- amplitud A ms; A·2π/W < 1, así nunca baja). Pura: el cliente lo dibuja con la misma fórmula.
local function medidorCocina(g, tau)
	if tau <= 0 then
		return 0
	end
	local f = math.rad(g.fase)
	return 1000 * (tau + g.A * math.sin(2 * math.pi * tau / g.W + f) - g.A * math.sin(f)) / g.T
end
Crafteo.medidorCocina = medidorCocina

-- ms (desde el arranque) en que el medidor llega a m: bisección (es monótono).
local function tiempoCocina(g, m)
	local a, b = 0, 3 * g.T
	for _ = 1, 40 do
		local c = (a + b) / 2
		if medidorCocina(g, c) < m then
			a = c
		else
			b = c
		end
	end
	return (a + b) / 2
end
Crafteo.tiempoCocina = tiempoCocina

-- Patrón de cualquier juego (pura: la prueba lo reproduce). asistido ensancha la zona de la Cocina (×1,5).
function Crafteo.patronDe(juego, semilla, asistido)
	if juego.clave == "herreria" then
		return Crafteo.patron(semilla, juego.golpes)
	end
	local s, l = semilla, {}
	local u, v, w, x
	if juego.clave == "sastreria" then
		for i = 1, juego.golpes do
			l[i] = { t = juego.lead + (i - 1) * juego.pausa }
		end
	elseif juego.clave == "carpinteria" then
		local antes = 0
		for i = 1, juego.golpes do
			s, u = azar(s)
			local d = 1 + math.floor(u * 4)
			if d == antes then
				d = d % 4 + 1 -- dos iguales seguidas no: la veta gira
			end
			antes = d
			l[i] = { dir = d, inicio = juego.lead + (i - 1) * juego.pausa }
		end
	elseif juego.clave == "alquimia" then
		s, u = azar(s)
		local h0, antes = math.floor(u * 360), -1
		for i = 1, juego.golpes do
			s, v = azar(s)
			local k = math.floor(v * 6)
			if k == antes then
				k = (k + 2 + math.floor(v * 1000) % 3) % 6 -- el siguiente, otro color
			end
			antes = k
			l[i] = { tono = 30 + 60 * k, h0 = h0 }
		end
	elseif juego.clave == "cocina" then
		s, u = azar(s)
		s, v = azar(s)
		s, w = azar(s)
		s, x = azar(s)
		local W = 700 + math.floor(v * 400)
		local medio = math.max(60, 110 - 3 * ((juego.nivel or 1) - 1)) -- platos altos: zona más estrecha
		l[1] = { T = 3200 + math.floor(u * 1000), W = W, A = math.floor(W * 0.55 / (2 * math.pi)), fase = math.floor(w * 360),
			centro = 560 + math.floor(x * 200), medio = math.floor(medio * (asistido and 1.5 or 1)) }
	end
	return l
end

local function filasPatron(juego, patron)
	local filas = {}
	for i, g in ipairs(patron) do
		if juego.clave == "herreria" then
			filas[i] = g.periodo .. ":" .. g.centro
		elseif juego.clave == "sastreria" then
			filas[i] = tostring(g.t)
		elseif juego.clave == "carpinteria" then
			filas[i] = g.dir .. ":" .. g.inicio
		elseif juego.clave == "alquimia" then
			filas[i] = g.tono .. ":" .. g.h0
		else
			filas[i] = table.concat({ g.T, g.W, g.A, g.fase, g.centro, g.medio }, ":")
		end
	end
	return table.concat(filas, "~")
end

-- ms entre tau (ms desde que arrancó el vaivén) y el paso más cercano del marcador por el centro.
local function errorGolpe(tau, periodo, centro)
	if tau < 0 then
		return math.huge
	end
	local th = math.acos(1 - 2 * centro / 1000) / (2 * math.pi) -- fracción del periodo del primer paso (subida)
	local f = tau / periodo
	local k, mejor = math.floor(f), math.huge
	for base = k - 1, k + 1 do
		for _, x in ipairs({ base + th, base + 1 - th }) do
			if x >= 0 then
				mejor = math.min(mejor, math.abs(f - x) * periodo)
			end
		end
	end
	return mejor
end

-- ms entre tau (desde el arranque del ciclo) y el instante más cercano en que el matiz pasa por el tono pedido.
local function errorMatiz(tau, g, ciclo)
	if tau < 0 then
		return math.huge
	end
	local fase = ((g.tono - g.h0) % 360) / 360 * ciclo
	local k, mejor = math.floor((tau - fase) / ciclo), math.huge
	for j = k - 1, k + 1 do
		mejor = math.min(mejor, math.abs(tau - (fase + j * ciclo)))
	end
	return mejor
end

local function puntosError(e, t100, t0)
	return e <= t100 and 100 or math.max(0, 100 * (t0 - e) / (t0 - t100))
end

-- Pura (prueba): tiempos (ms desde el inicio) -> puntuación 0-100, puntos y error (ms) de cada entrada, quemado
-- (Cocina). dirs: la dirección de cada entrada (Carpintería; la que llegó en el K, no la del G).
function Crafteo.puntuar(tiempos, patron, juego, asistido, dirs)
	local m = asistido and 1.5 or 1
	local t100, t0 = (juego.tol100 or TOL_PERFECTO) * m, (juego.tol0 or TOL_CERO) * m
	local clave = juego.clave or "herreria"
	local suma, todos, puntos, errores, castigo = 0, true, {}, {}, 0
	local n = #patron
	if clave == "herreria" or clave == "alquimia" then
		local arranque = juego.lead
		for i, g in ipairs(patron) do
			local t = tiempos[i] or -1
			local e = clave == "herreria" and errorGolpe(t - arranque, g.periodo, g.centro) or errorMatiz(t - juego.lead, g, juego.pausa)
			local p = puntosError(e, t100, t0)
			puntos[i], errores[i] = math.floor(p), e
			suma = suma + p
			todos = todos and p > 70
			arranque = t + juego.pausa
		end
	elseif clave == "sastreria" then
		-- cada pulsación cuenta para la marca libre más cercana (si está a menos de t0); marcas sin pulsar = 0
		for i = 1, n do
			puntos[i], errores[i] = 0, math.huge
		end
		for _, t in ipairs(tiempos) do
			local mejor, e = nil, math.huge
			for i, g in ipairs(patron) do
				local d = math.abs(t - g.t)
				if errores[i] == math.huge and d < e then
					mejor, e = i, d
				end
			end
			if mejor and e < t0 then
				puntos[mejor], errores[mejor] = math.floor(puntosError(e, t100, t0)), e
			end
		end
		for i = 1, n do
			suma = suma + puntos[i]
			todos = todos and puntos[i] > 70
		end
	elseif clave == "carpinteria" then
		-- cada pulsación va a la ventana en la que cae (la primera de cada ventana); dirección equivocada = 0 y −10
		local ventana = juego.pausa
		local medio = ventana / 2
		for i = 1, n do
			puntos[i], errores[i] = 0, math.huge
		end
		local usada = {}
		for j, t in ipairs(tiempos) do
			local i = math.floor((t - juego.lead) / ventana) + 1
			local g = patron[i]
			if g and not usada[i] then
				usada[i] = true
				local e = math.abs(t - (g.inicio + medio))
				if dirs and dirs[j] == g.dir then
					puntos[i] = math.floor(e <= t100 and 100 or math.max(50, 100 - 50 * (e - t100) / (medio - t100)))
					errores[i] = e
				else
					castigo = castigo + 10 -- rompe la veta
				end
			end
		end
		for i = 1, n do
			suma = suma + puntos[i]
			todos = todos and puntos[i] > 70
		end
	elseif clave == "cocina" then
		local g, t = patron[1], tiempos[1]
		if not t then
			return 0, { 0 }, { math.huge }, true -- no lo retiró: se quema
		end
		local medida = medidorCocina(g, t - juego.lead)
		local d = medida - g.centro
		errores[1] = math.abs(t - juego.lead - tiempoCocina(g, g.centro))
		if d > g.medio then
			puntos[1] = 0
			return 0, puntos, errores, true
		end
		local ad = math.abs(d)
		local p
		if ad <= g.medio * 0.3 then
			p = 100
		elseif ad <= g.medio then
			p = 100 - 30 * (ad - 0.3 * g.medio) / (0.7 * g.medio) -- dentro de la zona: 100 -> 70
		else
			p = math.max(0, 20 * (1 - (ad - g.medio) / 150)) -- crudo: 20 -> 0
		end
		puntos[1] = math.floor(p)
		return math.min(asistido and 89 or 100, puntos[1]), puntos, errores, false
	end
	local total = math.floor(suma / n) + (todos and 5 or 0) - castigo -- bono de racha: todas > 70
	total = math.max(0, math.min(asistido and 89 or 100, total)) -- asistido: como mucho «Muy bien»
	return total, puntos, errores, false
end

-- Pura (prueba): ¿los tiempos del cliente son plausibles? Devuelve ok, motivo y los tiempos con los que se puntúa
-- (los del servidor menos el desfase). ack = desfase medido con el acuse «K|0» (nil: cliente sin acuse).
function Crafteo.validar(cliente, servidor, total, juego, ack)
	local n = #cliente
	if n ~= #servidor or n > juego.golpes or (juego.exacto and n ~= juego.golpes) then
		return false, "faltan golpes"
	end
	if n == 0 then
		return true, nil, {}
	end
	local media = 0
	if n == 1 and ack then
		media = ack -- una sola entrada: la media no dice nada, manda el acuse
	else
		for i = 1, n do
			media = media + servidor[i] - cliente[i]
		end
		media = media / n
	end
	if ack and math.abs(media - ack) > JITTER_JUEGO then
		return false, "tiempos que no cuadran con la red"
	end
	if media < -JITTER_JUEGO / 2 then
		return false, "tiempos del futuro" -- el golpe no puede llegar antes de darlo
	end
	if media > MAX_DESFASE then
		return false, "golpes retrasados"
	end
	local corregidos = {}
	for i = 1, n do
		if math.abs(servidor[i] - cliente[i] - media) > JITTER_JUEGO then
			return false, "tiempos que no cuadran con la red"
		end
		if cliente[i] < (i == 1 and juego.lead - (juego.antes or 0) or cliente[i - 1] + (juego.hueco or juego.pausa)) then
			return false, "golpes demasiado seguidos"
		end
		corregidos[i] = servidor[i] - media
	end
	if cliente[n] > total + JITTER_JUEGO then
		return false, "tiempos del futuro"
	end
	return true, nil, corregidos
end

local function empezarJuego(player, receta, veces, asistido)
	local juego = juegoDe(receta)
	if not juego then
		return fabricar(player, receta, veces)
	end
	local ok, motivo = puedeFabricar(player, receta)
	if not ok then
		return aviso(player, motivo)
	end
	local pid = player:getId()
	if sesiones[pid] then
		return aviso(player, "Ya estás fabricando.")
	end
	local semilla = Crafteo.semillaPrueba or math.random(1, 2147483646) -- semillaPrueba: solo la sonda de pruebas
	local patron = Crafteo.patronDe(juego, semilla, asistido)
	local m = asistido and 1.5 or 1
	local sesion = { receta = receta, veces = veces, juego = juego, patron = patron, inicio = systemTime(), servidor = {},
		dirs = {}, asistido = asistido, semilla = semilla }
	sesiones[pid] = sesion
	player:sendExtendedOpcode(OPCODE, ("S|%d|%s|%d|%d|%d|%d|%d|%d|%s"):format(receta.id, juego.clave, juego.golpes, juego.lead,
		juego.pausa, asistido and 1 or 0, juego.tol100 * m, juego.tol0 * m, filasPatron(juego, patron)))
	addEvent(function()
		if sesiones[pid] == sesion then -- la misma partida (no otra que empezó después)
			sesiones[pid] = nil
			local p = Player(pid)
			if p then
				p:sendExtendedOpcode(OPCODE, "T|0|Normal|caducado")
				aviso(p, "El minijuego se agotó: no se fabricó nada.")
			end
		end
	end, CADUCA)
end

local function golpe(player, n, ms, dir)
	local s = sesiones[player:getId()]
	if not s then
		return
	end
	if n == 0 then
		if not s.ack then
			s.ack = systemTime() - s.inicio - math.max(0, ms or 0) -- acuse de «S»: el desfase de la red
		end
	elseif n == #s.servidor + 1 and n <= s.juego.golpes then
		s.servidor[n] = systemTime() - s.inicio
		s.dirs[n] = dir
	end
end

-- Sigue la serie xN con la puntuación heredada (la Cocina quemada hereda 0: el resto sale normal, no quemado).
local function seguirSerie(pid, s, puntuacion)
	if s.veces > 1 then
		addEvent(function()
			local p = Player(pid)
			if p then
				fabricar(p, s.receta, s.veces - 1, puntuacion)
			end
		end, 100)
	end
end

local function terminarJuego(player, lista)
	local pid = player:getId()
	local s = sesiones[pid]
	if not s then
		return
	end
	sesiones[pid] = nil
	local cliente = {}
	for x in (lista or ""):gmatch("%-?%d+") do
		cliente[#cliente + 1] = tonumber(x)
	end
	local ok, porque, corregidos = Crafteo.validar(cliente, s.servidor, systemTime() - s.inicio, s.juego, s.ack)
	local puntuacion, errores, quemado = 0, {}, false
	if ok then
		local puntos
		puntuacion, puntos, errores, quemado = Crafteo.puntuar(corregidos, s.patron, s.juego, s.asistido, s.dirs)
		local exacto = #errores > 0
		for _, e in ipairs(errores) do
			exacto = exacto and e < 5
		end
		racha[pid] = exacto and (racha[pid] or 0) + 1 or 0
		if racha[pid] >= 3 then -- §3.6: se acepta (el premio es calidad, no oro), pero queda para revisión
			logger.warn("[Crafteo] {}: {} minijuegos seguidos con error < 5 ms en todos los golpes (¿bot?)", player:getName(), racha[pid])
		end
	else
		logger.info("[Crafteo] {}: minijuego no plausible ({}) cliente {} servidor {} acuse {}", player:getName(), porque,
			table.concat(cliente, ","), table.concat(s.servidor, ","), tostring(s.ack))
	end
	local e = {}
	for i, x in ipairs(errores) do
		e[i] = x == math.huge and -1 or math.floor(x)
	end
	logger.info("[Crafteo] {} minijuego {} receta {} semilla {}: puntuacion {} ({}) errores {}{}", player:getName(), s.juego.clave,
		s.receta.id, s.semilla, puntuacion, ok and "valido" or porque, table.concat(e, ","), quemado and " QUEMADO" or "")
	local banda = quemado and "Quemado" or Crafteo.banda(puntuacion)[5]
	player:sendExtendedOpcode(OPCODE, cp(("T|%d|%s|%s"):format(puntuacion, banda, ok and "" or "no cuenta")))
	local hecho = fabricarUna(player, s.receta, { puntuacion = puntuacion, jugada = true, quemado = quemado })
	enviarRecetas(player, s.receta.prof)
	if hecho then
		seguirSerie(pid, s, puntuacion)
	end
end

-- Cocina: saltar o cerrar cuando ya se pasó del punto (según el reloj del servidor) no salva el plato: se quema.
local function yaQuemado(s)
	if s.juego.clave ~= "cocina" then
		return false
	end
	local g = s.patron[1]
	return systemTime() - s.inicio - (s.ack or 0) > s.juego.lead + tiempoCocina(g, g.centro + g.medio)
end

local function saltarJuego(player, fabricarIgual)
	local pid = player:getId()
	local s = sesiones[pid]
	sesiones[pid] = nil
	if not s then
		return
	end
	if yaQuemado(s) then
		logger.info("[Crafteo] {} minijuego cocina receta {} semilla {}: sale tarde ({}) QUEMADO", player:getName(), s.receta.id,
			s.semilla, fabricarIgual and "saltar" or "cerrar")
		player:sendExtendedOpcode(OPCODE, "T|0|Quemado|")
		if fabricarUna(player, s.receta, { puntuacion = 0, jugada = true, quemado = true }) and fabricarIgual then
			seguirSerie(pid, s, nil)
		end
		enviarRecetas(player, s.receta.prof)
	elseif fabricarIgual then
		fabricar(player, s.receta, s.veces)
	end
end

-- Profesión única (30-oct) ------------------------------------------------------------------------
-- Decisiones del usuario: una sola de Herrería, Alquimia, Carpintería o Sastrería, elegida al crear el personaje; la
-- Cocina, libre; se cambia con Telmo (maestro de oficios, npcs/vigilia.lua) pagando oro y perdiendo todo el nivel de la
-- anterior; quien ya tenía varias elige al entrar con cuál se queda (conserva esa, pierde las otras).
local PROFESION_ELEGIDA = 47106 -- storage: índice en OFICIOS (lo escribe también server/cuentas/cuentas.py al crear)
local OFICIOS = { "herreria", "alquimia", "carpinteria", "sastreria" }
local RESUMEN = {
	herreria = "Armaduras de placas, armas del Guardián y lingotes.",
	alquimia = "Pociones y esencias: las piden todas las demás.",
	carpinteria = "Arcos, varas, varitas, instrumentos y armas de fuego.",
	sastreria = "Túnicas de tela y jubones de cuero.",
}
Crafteo.PRECIO_CAMBIO = 500 -- PROVISIONAL: oro (encima o en el banco) por cambiar de profesión con Telmo
local cambios = {} -- [guid] = os.time() de cuando Telmo ofreció el cambio (vale 2 min y solo cerca de él)

function Crafteo.profesion(player)
	return OFICIOS[player:getStorageValue(PROFESION_ELEGIDA)]
end

local function practicadas(player)
	local l = {}
	for _, clave in ipairs(OFICIOS) do
		if xpDe(player, clave) > 0 then
			l[#l + 1] = clave
		end
	end
	return l
end

-- modo: «crear», «conservar» o «cambiar». Las cuatro opciones van con su nivel de oficio actual.
function Crafteo.ventanaProfesion(player, modo)
	local actual = Crafteo.profesion(player)
	modo = modo or (actual and "cambiar") or (#practicadas(player) > 1 and "conservar") or "crear"
	local filas = {}
	for _, clave in ipairs(OFICIOS) do
		local xp = xpDe(player, clave)
		filas[#filas + 1] = table.concat({ clave, PROFESIONES[clave].nombre, xp > 0 and nivel(xp) or 0, RESUMEN[clave] }, "^")
	end
	player:sendExtendedOpcode(OPCODE, cp(("P|%s|%d|%s|%s"):format(modo, modo == "cambiar" and Crafteo.PRECIO_CAMBIO or 0, actual or "",
		table.concat(filas, "~"))))
end

-- Deja solo «clave»: las otras tres vuelven a 0 de experiencia. La Cocina no se toca.
local function quedarse(player, clave, motivo)
	local perdidas = {}
	for _, o in ipairs(OFICIOS) do
		if o ~= clave and xpDe(player, o) > 0 then
			perdidas[#perdidas + 1] = ("%s %d"):format(PROFESIONES[o].nombre, nivel(xpDe(player, o)))
			player:setStorageValue(PROFESIONES[o].storage, 0)
		end
	end
	player:setStorageValue(PROFESION_ELEGIDA, ({ herreria = 1, alquimia = 2, carpinteria = 3, sastreria = 4 })[clave])
	player:save()
	logger.info("[Crafteo] {} profesión {} ({}); pierde: {}", player:getName(), clave, motivo, #perdidas > 0 and table.concat(perdidas, ", ") or "nada")
	return perdidas
end

function Crafteo.alEntrarSinProfesion(player)
	local l = practicadas(player)
	if #l == 1 then -- solo había practicado una: se queda con ella sin perder nada
		quedarse(player, l[1], "única practicada")
		aviso(player, ("Tu profesión es %s, la única que habías practicado. La Cocina es libre para todos."):format(PROFESIONES[l[1]].nombre))
		return
	end
	Crafteo.ventanaProfesion(player)
end

function Crafteo.elegirProfesion(player, clave)
	if not PROFESIONES[clave] or clave == "cocina" then
		return
	end
	if Crafteo.profesion(player) then
		return aviso(player, "Ya tienes profesión. Para cambiarla, habla con Telmo, el maestro de oficios de los Talleres.")
	end
	local perdidas = quedarse(player, clave, #practicadas(player) > 1 and "conservar" or "elegir")
	aviso(player, ("Tu profesión es %s.%s La Cocina es libre para todos."):format(PROFESIONES[clave].nombre,
		#perdidas > 0 and (" Olvidas: " .. table.concat(perdidas, ", ") .. ".") or ""))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	player:sendExtendedOpcode(OPCODE, "P|hecho")
end

-- Telmo lo llama al pedir el cambio: abre la ventana con el precio. Vale 2 minutos.
function Crafteo.ofrecerCambio(player)
	cambios[player:getGuid()] = os.time()
	Crafteo.ventanaProfesion(player, Crafteo.profesion(player) and "cambiar" or nil)
end

function Crafteo.cancelarCambio(player)
	cambios[player:getGuid()] = nil
	player:sendExtendedOpcode(OPCODE, "P|cerrar")
end

function Crafteo.cambiarProfesion(player, clave)
	local actual = Crafteo.profesion(player)
	if not actual then
		return Crafteo.elegirProfesion(player, clave)
	end
	local t = cambios[player:getGuid()]
	if not t or os.time() - t > 120 then
		return aviso(player, "Para cambiar de profesión, habla con Telmo, el maestro de oficios de los Talleres.")
	end
	if not PROFESIONES[clave] or clave == "cocina" or clave == actual then
		return
	end
	local telmo = Creature("Telmo")
	if not telmo or telmo:getPosition():getDistance(player:getPosition()) > 4 then
		return aviso(player, "Tienes que estar junto a Telmo.")
	end
	if not player:removeMoneyBank(Crafteo.PRECIO_CAMBIO) then
		return aviso(player, ("Cambiar de profesión cuesta %d de oro (encima o en el banco)."):format(Crafteo.PRECIO_CAMBIO))
	end
	cambios[player:getGuid()] = nil
	local perdidas = quedarse(player, clave, ("cambio desde %s por %d de oro"):format(actual, Crafteo.PRECIO_CAMBIO))
	aviso(player, ("Ahora tu profesión es %s (%d de oro).%s"):format(PROFESIONES[clave].nombre, Crafteo.PRECIO_CAMBIO,
		#perdidas > 0 and (" Olvidas: " .. table.concat(perdidas, ", ") .. ".") or ""))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	player:sendExtendedOpcode(OPCODE, "P|hecho")
end

-- Eventos -----------------------------------------------------------------------------------------

local usar = Action()
function usar.onUse(player, item)
	for clave, p in pairs(PROFESIONES) do
		if p.estacion.aid == item:getActionId() then
			enviarRecetas(player, clave)
			local suya = Crafteo.profesion(player)
			if clave ~= "cocina" and suya ~= clave then
				aviso(player, suya and ("Esta estación es de %s y tu profesión es %s: puedes ver sus recetas, no fabricarlas."):format(p.nombre, PROFESIONES[suya].nombre)
					or "Aún no tienes profesión: elígela en la ventana.")
				if not suya then
					Crafteo.ventanaProfesion(player)
				end
			end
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
	local que, clave = buffer:match("^([EC])|(%a+)$")
	if que == "E" then
		return Crafteo.elegirProfesion(player, clave)
	elseif que == "C" then
		return Crafteo.cambiarProfesion(player, clave)
	end
	local c = buffer:sub(1, 1)
	if c == "K" then
		local n, ms, dir = buffer:match("^K|(%d+)|(%-?%d+)|?(%d?)")
		return golpe(player, tonumber(n), tonumber(ms), tonumber(dir))
	elseif c == "G" then
		return terminarJuego(player, buffer:sub(3))
	elseif buffer == "X" or buffer == "Q" then
		return saltarJuego(player, buffer == "X")
	end
	local id, veces, asistido = buffer:match("^[FM]|(%d+)|(%d+)|?(%d?)")
	local receta = POR_ID[tonumber(id)]
	if receta then
		veces = math.max(1, math.min(10, tonumber(veces) or 1))
		if c == "M" then
			empezarJuego(player, receta, veces, asistido == "1")
		else
			fabricar(player, receta, veces)
		end
	end
end
opcode:register()

local login = CreatureEvent("CrafteoLogin")
function login.onLogin(player)
	player:registerEvent("CrafteoOpcode")
	local pid = player:getId()
	addEvent(function() -- tras cargar el cliente: sin profesión elegida, se elige (o se conserva una) en la ventana
		local p = Player(pid)
		if p and not Crafteo.profesion(p) then
			Crafteo.alEntrarSinProfesion(p)
		end
	end, 2500)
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
	local suya = Crafteo.profesion(player)
	aviso(player, "Oficios: " .. table.concat(partes, " · ") .. ". Profesión: " .. (suya and PROFESIONES[suya].nombre or "sin elegir") .. " (la Cocina es libre).")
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
