-- Lugares del mapa del juego (tecla M, client/otclient/modules/game_mapa): el cliente los pide con «P» por el opcode
-- 113 y se le mandan como «L|[{x,y,z,icono,nombre,detalle,npc}]». «npc» enlaza el lugar con las marcas de misión (misiones.lua): el
-- mapa pinta «!» o «?» sobre ese lugar. Íconos: los PNG de game_mapa/images (templo, banco, posada, tienda, taller,
-- portal, tablon, cueva, mazmorra, faro, vigia).
-- ponytail: lista a mano con las posiciones de los scripts (npcs/, mercado, portales); si crece, sacarla de construccion.json.

local OPCODE = 113

local LUGARES = {
	-- Vigilia
	{ 1512, 1397, 7, "templo", "Templo del Último Faro", "Hermana Lys cura y guía; Corvo, maestro de clase, reinicia talentos", "Hermana Lys" },
	{ 1534, 1406, 7, "banco", "Banco de Oren", "Guarda tu oro", "Oren" },
	{ 1570, 1416, 7, "posada", "Taberna del Faro", "Brann: comida, cama y hogar para la Piedra de Hogar", "Brann" },
	{ 1578, 1416, 7, "tienda", "Tienda de Maren", "Pociones y provisiones", "Maren" },
	{ 1504, 1417, 7, "tablon", "Tablón del mercado", "Compra y vende con otros jugadores" },
	{ 1475, 1353, 7, "taller", "Talleres", "Las cinco estaciones de crafteo; Brunna, la zapadora, al lado", "Brunna" },
	{ 1492, 1328, 7, "portal", "Paso del Norte", "El derrumbe que lleva a las Tierras Altas: lo abre Brunna (desde nivel 10)" },
	{ 1552, 1432, 7, "portal", "Portal de expediciones", "Tablón de expediciones a las Tierras Grises" },
	{ 1556, 1432, 7, "portal", "Portal de la Cripta", "Dungeon de 1 a 4 jugadores, una vez al día" },
	{ 1560, 1432, 7, "portal", "Sala de prueba", "Prueba tu daño contra el Centinela" },
	{ 1606, 1467, 7, "faro", "El Último Faro", "La luz que da nombre a la ciudad" },
	{ 1490, 1386, 7, "cueva", "Cloaca de Vigilia", "Ratas para los primeros niveles: usa la rejilla para bajar" },
	-- Aldea del Molino
	{ 1386, 1379, 7, "posada", "Posada del Molino", "Aldo: comida, cama y hogar para la Piedra de Hogar", "Aldo" },
	{ 1403, 1387, 7, "tienda", "Puesto de Mirta", "Flechas, cuerda y pociones", "Mirta" },
	{ 1395, 1389, 7, "tablon", "Tablón de la Aldea", "Encargos diarios", "tablon:aldea" },
	-- Bosque del Tuerto
	{ 1319, 1389, 7, "vigia", "Torre del Linde", "Edda vigila la entrada del bosque", "Edda" },
	{ 1244, 1362, 7, "cueva", "Cueva de los Contrabandistas", "Niveles 7 a 10" },
	{ 1222, 1437, 7, "cueva", "Campamento de los furtivos", "Cazadores furtivos y perros rastreadores" },
	{ 1178, 1400, 7, "mazmorra", "Fortaleza del Tuerto", "Dungeon de grupo: Varg el Tuerto" },
	-- Tierras Altas (construir_tierras_altas.mts): solo se mandan cuando el mapa está publicado (ver construir())
	{ 1505, 1223, 7, "vigia", "Fuerte Brasa", "La capitana Ilse da las misiones del fuerte", "Ilse" },
	{ 1485, 1216, 7, "posada", "Posada de Fuerte Brasa", "Hilde: comida, cama y hogar para la Piedra de Hogar", "Hilde" },
	{ 1506, 1234, 7, "tienda", "Provisiones de Greta", "Pociones, flechas; compra pieles y patas", "Greta" },
	{ 1484, 1234, 7, "taller", "Herrería de Torvald", "Herramientas; compra mineral y hierro", "Torvald" },
	{ 1499, 1229, 7, "tablon", "Tablón de Fuerte Brasa", "Encargos diarios", "tablon:fuerte" },
	{ 1429, 1199, 7, "vigia", "Cabaña del trampero", "Osk conoce el Pinar Blanco y las cumbres", "Osk" },
	{ 1562, 1186, 7, "vigia", "Campamento minero", "Dunmar, el último minero de Hondahierro", "Dunmar" },
	{ 1522, 1156, 7, "cueva", "Desfiladero de los Colmillos", "Campamentos orcos, niveles 12 a 17" },
	{ 1400, 1100, 7, "mazmorra", "Guarida de Garra Blanca", "Jefe raro de las Cumbres de Escarcha" },
	{ 1606, 1195, 7, "cueva", "Mina de Hondahierro", "Tres pisos, niveles 15 a 20" },
	{ 1640, 1121, 10, "mazmorra", "El salón de Gorruk", "Dungeon de grupo al fondo de la mina: Gorruk Rompehielos" },
	-- Marismas de Cenagal (construir_cenagal.mts; cenagal/plano.lua): solo se mandan con el mapa publicado
	{ 1400, 1486, 7, "portal", "Calzada Vieja", "Camino a Juncobruma y las Marismas de Cenagal (niveles 20 a 30)" },
	{ 1395, 1503, 7, "vigia", "Torre del Peaje", "Ruy, el peajero, da la cadena de la turba gris", "Ruy" },
	{ 1381, 1538, 7, "posada", "La Garza Tersa", "Sabela: comida, cama y hogar para la Piedra de Hogar", "Sabela" },
	{ 1409, 1536, 7, "tienda", "Hierbas de Mirela", "Antídoto y pociones; compra sanguijuelas y flores", "Mirela" },
	{ 1411, 1554, 7, "taller", "Curtiduría de Bastián", "Repara; compra pieles de caimán", "Bastian" },
	{ 1403, 1542, 7, "tablon", "Tablón de Juncobruma", "Encargos diarios", "tablon:juncobruma" },
	{ 1425, 1521, 7, "portal", "Muelle de Ulme", "Barca a Vigilia (tras la mision La Calzada Vieja)", "Ulme" },
	{ 1391, 1555, 7, "vigia", "Casa de la hermana Aldonza", "La última monja de la abadía", "Aldonza" },
	{ 1377, 1553, 7, "vigia", "Tienda de Fenna", "Cartógrafa de la Última Ruta", "Fenna" },
	{ 1313, 1596, 7, "vigia", "Campamento de los Turberos", "Ivo Juncal y los cortes de turba", "Ivo" },
	{ 1404, 1641, 7, "cueva", "Ojos del Fango", "Cueva de tres pisos, niveles 24 a 30. A oscuras" },
	{ 1527, 1630, 7, "mazmorra", "Palafito de Cosme", "Cosme Tres Dedos, jefe de los anguileros" },
	{ 1515, 1702, 7, "mazmorra", "Islote de Tragajuncos", "Jefe raro del Bosque Ahogado" },
	{ 1402, 1724, 7, "mazmorra", "Campanario de la Abadía", "Dungeon de grupo: la Abadía Sumergida y la Madre Sorda" },
}

local function esc(s)
	return (s:gsub('[%c"\\]', ""))
end

-- JSON una vez al cargar, en cp1252 como todo lo que va al cliente.
local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241", ["Ú"] = "\218" }
-- Al arrancar: solo los lugares cuya casilla existe (las áreas sin publicar no salen en el mapa).
local MENSAJE = "L|[]"
local function construir()
	local partes = {}
	for _, l in ipairs(LUGARES) do
		local t = Tile(Position(l[1], l[2], l[3]))
		if t and t:getGround() then
			partes[#partes + 1] = ('{"x":%d,"y":%d,"z":%d,"icono":"%s","nombre":"%s","detalle":"%s","npc":"%s"}')
				:format(l[1], l[2], l[3], l[4], esc(l[5]), esc(l[6]), esc(l[7] or ""))
		end
	end
	MENSAJE = ("L|[" .. table.concat(partes, ",") .. "]"):gsub("[\194-\195][\128-\191]", function(c) return CP[c] or "?" end)
end
local arranque = GlobalEvent("MapaArranque")
function arranque.onStartup()
	construir()
	return true
end
arranque:register()

-- El cliente pide la lista con «P» al empezar la partida (y al recargar el módulo).
local pedir = CreatureEvent("MapaOpcode")
function pedir.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "P" then
		player:sendExtendedOpcode(OPCODE, MENSAJE)
	end
end
pedir:register()

local entrar = CreatureEvent("MapaLogin")
function entrar.onLogin(player)
	player:registerEvent("MapaOpcode")
	return true
end
entrar:register()
