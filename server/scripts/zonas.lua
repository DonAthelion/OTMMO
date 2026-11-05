-- Cartel de zona (estilo WoW) y nombre de la zona junto al minimapa. Cliente: client/otclient/modules/game_zonas.
-- Opcode extendido 124, mismo patrón que mapa.lua (113): el cliente pide con «P» al empezar la partida y recibe
-- «Z|[[x1,y1,x2,y2,z1,z2,prioridad,"nombre","subtítulo",cartel], …]» en cp1252. El cliente calcula en qué zona está
-- al moverse y pinta el cartel solo al cambiar. Gana la de MAYOR prioridad; con la misma prioridad, la de menor área.
-- Rectángulos sacados de los ids de zona del mapa publicado (server/world/otmmo.otbm; ver otmmo-zones.xml).
-- cartel = 0: solo el nombre junto al minimapa (las mazmorras ya sacan su título con cine.lua al entrar).
-- Zonas de las copias de mazmorra: región x 4096-6143, y = 4096 + fila * 64 (ver instancias.lua).
-- ponytail: lista a mano; si crece, generarla desde construccion.json como cenagal/plano.lua.

local OPCODE = 124

-- { x1, y1, x2, y2, z1, z2, prioridad, nombre, subtítulo, cartel }
local ZONAS = {
	-- Vigilia
	{ 1370, 1292, 1645, 1495, 4, 7, 1, "Vigilia", "Ciudad del Último Faro", 1 },
	{ 1546, 1336, 1608, 1406, 4, 6, 2, "Ciudad Alta", "Vigilia", 1 },
	{ 1500, 1380, 1524, 1401, 7, 7, 3, "Templo del Último Faro", "Vigilia", 1 },
	{ 1500, 1402, 1524, 1421, 7, 7, 3, "Plaza del Faro", "Vigilia", 1 },
	{ 1515, 1426, 1537, 1452, 7, 7, 3, "Mercado", "Vigilia · tablón del mercado", 1 },
	{ 1372, 1318, 1414, 1356, 6, 7, 3, "Coliseo de Vigilia", "Campo de Armas · arenas PvP", 1 },
	{ 1527, 1403, 1539, 1422, 7, 8, 3, "Banco de Oren", "Vigilia", 1 },
	{ 1561, 1412, 1571, 1423, 6, 7, 3, "Taberna del Faro", "Vigilia", 1 },
	{ 1427, 1336, 1500, 1365, 7, 7, 2, "Barrio de los Oficios", "Vigilia · un taller por oficio", 1 },
	{ 1603, 1464, 1609, 1470, 4, 7, 3, "El Último Faro", "Vigilia", 1 },
	{ 1467, 1370, 1523, 1446, 8, 8, 2, "Cloaca de Vigilia", "Niveles 1 a 5", 1 },
	-- Campos y Aldea del Molino
	{ 1312, 1306, 1451, 1486, 7, 7, 1, "Campos de Vigilia", "Alrededores de la ciudad", 1 },
	{ 1355, 1370, 1445, 1420, 7, 7, 2, "Arrabal del Molino", "Vigilia · Camino del Molino", 1 },
	{ 1378, 1402, 1414, 1480, 7, 7, 2, "Arrabal del Molino", "Vigilia", 1 },
	-- Bosque del Tuerto
	{ 1142, 1327, 1311, 1474, 7, 7, 1, "Bosque del Tuerto", "Niveles 1 a 10", 1 },
	{ 1263, 1340, 1311, 1470, 7, 7, 2, "Linde del Bosque", "Bosque del Tuerto", 1 },
	{ 1212, 1427, 1232, 1447, 7, 7, 2, "Campamento furtivo", "Bosque del Tuerto · niveles 4 a 7", 1 },
	{ 1142, 1375, 1183, 1425, 7, 7, 2, "Fortaleza de los Bandidos", "Bosque del Tuerto", 1 },
	{ 1215, 1313, 1280, 1362, 8, 9, 2, "Cueva de los Contrabandistas", "Niveles 7 a 10", 1 },
	-- Tierras Altas
	{ 1350, 1064, 1663, 1262, 4, 7, 1, "Tierras Altas", "Niveles 10 a 20", 1 },
	{ 1488, 1262, 1496, 1326, 6, 7, 2, "Paso del Norte", "Tierras Altas", 1 },
	{ 1474, 1208, 1516, 1244, 7, 7, 3, "Fuerte Brasa", "Tierras Altas", 1 },
	{ 1365, 1140, 1465, 1258, 7, 7, 2, "Pinar Blanco", "Tierras Altas", 1 },
	{ 1345, 1057, 1469, 1144, 7, 7, 2, "Cumbres de Escarcha", "Tierras Altas", 1 },
	{ 1388, 1092, 1472, 1144, 4, 6, 2, "Macizo del Rompehielo", "Cumbres de Escarcha", 1 },
	{ 1505, 1102, 1542, 1195, 7, 7, 2, "Desfiladero de los Colmillos", "Niveles 12 a 17", 1 },
	{ 1584, 1118, 1685, 1232, 8, 10, 2, "Mina de Hondahierro", "Niveles 15 a 20", 1 },
	-- Calzada Vieja y Marismas de Cenagal
	{ 1349, 1487, 1445, 1970, 6, 7, 2, "Calzada Vieja", "Camino a las Marismas de Cenagal", 1 },
	{ 1235, 1516, 1567, 2202, 7, 7, 1, "Marismas de Cenagal", "Niveles 20 a 30", 1 },
	{ 1286, 1971, 1522, 2043, 7, 7, 2, "Juncales del Norte", "Marismas de Cenagal", 1 },
	{ 1369, 1969, 1431, 2017, 7, 7, 3, "Juncobruma", "Marismas de Cenagal · niveles 20 a 30", 1 },
	{ 1238, 2037, 1350, 2145, 7, 7, 2, "Turberas de Cenagal", "Marismas de Cenagal", 1 },
	{ 1353, 2045, 1454, 2124, 7, 7, 2, "Lodazal de los Ojos", "Marismas de Cenagal", 1 },
	{ 1455, 2045, 1559, 2141, 7, 7, 2, "Canales de los Anguileros", "Marismas de Cenagal", 1 },
	{ 1267, 2127, 1529, 2197, 7, 7, 2, "Bosque Ahogado", "Marismas de Cenagal", 1 },
	{ 1350, 2059, 1451, 2143, 8, 10, 2, "Ojos del Fango", "Niveles 24 a 30", 1 },
	-- Costa de las Campanas (construir_costa.mts; costa/plano.lua): solo se ven con el mapa publicado
	{ 830, 1936, 1024, 2200, 5, 7, 1, "Costa de las Campanas", "Niveles 30 a 40", 1 },
	{ 1025, 1984, 1340, 2008, 7, 7, 2, "Senda del Salinero", "Camino a la Costa de las Campanas", 1 },
	{ 832, 1670, 842, 2010, 7, 7, 2, "Puente de los Raqueros", "Camino costero al Brezal", 1 },
	{ 964, 1957, 1017, 2004, 6, 7, 3, "Salmuera", "Costa de las Campanas · niveles 30 a 40", 1 },
	{ 958, 2004, 1024, 2072, 7, 7, 2, "Salinas de la Cala", "Costa de las Campanas", 1 },
	{ 838, 1938, 962, 2004, 5, 6, 2, "Cornisa de las Gaviotas", "Costa de las Campanas", 1 },
	{ 878, 1964, 888, 1974, 5, 6, 3, "Atalaya Rota", "Cornisa de las Gaviotas", 1 },
	{ 900, 2010, 1022, 2120, 6, 6, 2, "Altos del Raque", "Costa de las Campanas", 1 },
	{ 843, 2004, 906, 2123, 7, 7, 2, "Playa de los Náufragos", "Costa de las Campanas", 1 },
	{ 826, 2110, 1024, 2200, 7, 7, 2, "Rocas de la Campana", "Costa de las Campanas · la niebla", 1 },
	{ 880, 2025, 1010, 2125, 8, 11, 2, "Gruta de los Náufragos", "Niveles 34 a 39", 1 },
	-- Cicatriz de Vidrio (construir_cicatriz.mts; cicatriz/plano.lua): solo se ven con el mapa publicado
	{ 1000, 2650, 1400, 3010, 5, 7, 1, "Cicatriz de Vidrio", "Niveles 40 a 50", 1 },
	{ 860, 2201, 1040, 2649, 7, 7, 2, "Camino del Faro Caído", "Camino a Hollín Alto · nivel 40", 1 },
	{ 1060, 2700, 1140, 2770, 6, 7, 3, "Hollín Alto", "Ciudad enana · niveles 40 a 50", 1 },
	{ 1000, 2650, 1059, 2764, 7, 7, 2, "Llanura de la Ceniza Gris", "Cicatriz de Vidrio", 1 },
	{ 1000, 2765, 1269, 2930, 7, 7, 2, "Escoriales", "Cicatriz de Vidrio", 1 },
	{ 1150, 2676, 1289, 2791, 7, 7, 2, "La Cicatriz", "El Lago de Vidrio y los Ojos de Sol", 1 },
	{ 1290, 2650, 1400, 2799, 6, 7, 2, "Hornos Muertos", "Cicatriz de Vidrio", 1 },
	{ 1270, 2800, 1400, 2930, 6, 7, 2, "Cantera del Sol Roto", "Cicatriz de Vidrio", 1 },
	{ 1180, 2715, 1310, 2845, 8, 12, 2, "Venas de Vidrio", "Niveles 41 a 49", 1 },
	{ 1110, 2931, 1130, 3010, 7, 7, 2, "Camino del Muelle", "Muelle de Hollín Alto", 1 },
	-- Isla de la Raíz Antigua (construir_raiz.mts; raiz/plano.lua): solo se ven con el mapa publicado
	{ 100, 2580, 556, 3030, 5, 7, 1, "Isla de la Raíz Antigua", "Niveles 50 a 60", 1 },
	{ 440, 2830, 532, 2900, 6, 7, 3, "Raízpuerto", "Ciudad elfa · niveles 50 a 60", 1 },
	{ 533, 2864, 556, 2872, 7, 7, 3, "Embarcadero de la Raíz", "La Perseverante amarra aquí", 1 },
	{ 300, 2900, 545, 3030, 7, 7, 2, "Ribera de las Lianas", "Isla de la Raíz Antigua", 1 },
	{ 255, 2580, 545, 2805, 6, 7, 2, "Bosque de los Mil Troncos", "Isla de la Raíz Antigua", 1 },
	{ 255, 2806, 440, 2899, 7, 7, 2, "Claros de los Juramentos", "Las Piedras de Juramento", 1 },
	{ 100, 2900, 299, 3030, 6, 7, 2, "Cañada de las Cascadas", "Isla de la Raíz Antigua", 1 },
	{ 100, 2580, 254, 2899, 7, 7, 2, "Las Calvas", "Donde la ceniza avanza", 1 },
	{ 160, 2635, 340, 2785, 8, 12, 2, "Senda de la Raíz Hueca", "Niveles 51 a 58", 1 },
	-- Bóvedas de Micelio (construir_micelio.mts; micelio/plano.lua): solo se ven con el mapa publicado
	{ 2030, 1250, 2560, 1740, 5, 7, 1, "Bóvedas de Micelio", "Niveles 60 a 70", 1 },
	{ 2130, 1465, 2222, 1535, 6, 7, 3, "Candela Baja", "Pueblo de los Libres de Hondahierro · niveles 60 a 70", 1 },
	{ 2030, 1400, 2150, 1625, 7, 7, 2, "Fondeadero de Esporas", "Bóvedas de Micelio", 1 },
	{ 2150, 1540, 2560, 1740, 7, 7, 2, "Llanura del Moho", "Bóvedas de Micelio", 1 },
	{ 2040, 1250, 2560, 1460, 5, 7, 2, "Bosque de Setas Altas", "Bóvedas de Micelio", 1 },
	{ 2400, 1380, 2560, 1600, 7, 7, 2, "Cantera de las Tallas", "Donde se tallaba lo que se cobra", 1 },
	{ 2345, 1275, 2465, 1370, 7, 7, 2, "Cráter del Archivo", "Bóvedas de Micelio", 1 },
	{ 2190, 1565, 2360, 1705, 8, 12, 2, "Sima del Eco", "Niveles 61 a 68", 1 },
	{ 1614, 1470, 1622, 1472, 7, 7, 3, "Muelle del Faro", "La Perseverante zarpa al este", 1 },
	-- Mesetas del Viento Roto (construir_mesetas.mts; mesetas/plano.lua): solo se ven con el mapa publicado
	{ 1180, 260, 1780, 880, 5, 7, 1, "Mesetas del Viento Roto", "Niveles 70 a 80 · el continente", 1 },
	{ 1398, 588, 1580, 712, 6, 7, 3, "Rocavento", "Ciudad de la Guarnición · niveles 70 a 80", 1 },
	{ 1540, 664, 1556, 684, 7, 7, 4, "Patio de las Luces", "Rocavento · el portal de Vigilia", 1 },
	{ 1180, 740, 1780, 880, 7, 7, 2, "Costa de los Pecios", "Mesetas del Viento Roto", 1 },
	{ 1180, 440, 1420, 760, 7, 7, 2, "Llanos del Viento", "Mesetas del Viento Roto", 1 },
	{ 1380, 430, 1612, 600, 7, 7, 2, "Cañón del Viento", "Mesetas del Viento Roto", 1 },
	{ 1210, 285, 1400, 475, 6, 6, 2, "Meseta del Yunque", "Mesetas del Viento Roto", 1 },
	{ 1585, 360, 1755, 605, 6, 6, 2, "Meseta de las Torres", "Mesetas del Viento Roto", 1 },
	{ 1410, 275, 1595, 435, 6, 6, 2, "Meseta de la Batería", "Donde se apuntó contra la luz", 1 },
	{ 1710, 798, 1762, 852, 7, 7, 3, "Cabo del Viento Roto", "El faro que derribaron", 1 },
	{ 1275, 515, 1445, 650, 8, 12, 2, "Fallas del Trueno", "Niveles 72 a 78", 1 },
	{ 1176, 556, 1212, 564, 7, 7, 3, "Paso del Derrumbe", "Al oeste, Ardamar", 1 },
	-- Ruinas de Ardamar (construir_ardamar.mts; ardamar/plano.lua): solo se ven con el mapa publicado
	{ 560, 260, 1179, 880, 5, 7, 1, "Ruinas de Ardamar", "Niveles 80 a 90 · la capital de la Regencia", 1 },
	{ 786, 596, 1024, 808, 6, 7, 3, "Puerta Vieja", "Ardamar, ciudad baja · niveles 80 a 90", 1 },
	{ 920, 797, 940, 866, 7, 7, 3, "Espigón de la Corona", "El faro donde empezó la sobrecarga", 1 },
	{ 560, 770, 1179, 880, 7, 7, 2, "Costa de la Corona", "Ruinas de Ardamar", 1 },
	{ 1030, 430, 1179, 790, 7, 7, 2, "Viñedos Muertos", "Ruinas de Ardamar", 1 },
	{ 560, 560, 790, 790, 7, 7, 2, "Campiña del Ocaso", "Ruinas de Ardamar", 1 },
	{ 560, 270, 790, 560, 7, 7, 2, "Coto Real", "Ruinas de Ardamar", 1 },
	{ 756, 566, 1056, 800, 7, 7, 2, "Arrabales de Ardamar", "Las casas que ya no tienen tejado", 1 },
	{ 776, 316, 1044, 590, 6, 6, 2, "Ciudad Alta", "Ardamar · el Palacio de las Voces", 1 },
	{ 640, 620, 830, 780, 8, 12, 2, "Catacumbas de los Jurados", "Niveles 82 a 88", 1 },
	{ 1752, 642, 1810, 650, 7, 7, 3, "Portillo de Basalto", "Al este, el Umbral de Brasa", 1 },
	-- Umbral de Brasa (construir_umbral.mts; umbral/plano.lua): solo se ven con el mapa publicado
	{ 1781, 300, 2390, 880, 5, 7, 1, "Umbral de Brasa", "Niveles 90 a 100 · donde se cierra la campaña", 1 },
	{ 1986, 596, 2104, 704, 6, 7, 3, "Guardia de la Grieta", "Niveles 90 a 100 · la posada La Vigía", 1 },
	{ 1781, 775, 2390, 880, 7, 7, 2, "Playa Negra", "Umbral de Brasa", 1 },
	{ 1781, 560, 1990, 775, 7, 7, 2, "Llanos de Ceniza", "Umbral de Brasa", 1 },
	{ 1781, 300, 1990, 560, 7, 7, 2, "Bosque Calcinado", "Umbral de Brasa", 1 },
	{ 1990, 300, 2150, 596, 7, 7, 2, "Sendas del Cónclave", "Donde acampan los Buscadores", 1 },
	{ 2160, 560, 2390, 800, 7, 7, 2, "Campos de Escoria", "Umbral de Brasa", 1 },
	{ 2130, 300, 2200, 860, 7, 7, 3, "La Grieta", "La lava no se pisa · dos puentes", 1 },
	{ 2196, 316, 2384, 570, 6, 6, 2, "Meseta del Umbral", "El Faro del Umbral, sobre la Grieta", 1 },
	{ 2220, 460, 2240, 480, 6, 6, 4, "Faro del Umbral", "Tres y dos · el único que se vuelve a encender", 1 },
	{ 2080, 690, 2300, 840, 8, 12, 2, "Túneles del Carbón Vivo", "Niveles 92 a 98", 1 },
	-- Copias de mazmorra (filas de 64 casillas desde y = 4096; cada copia ocupa «cada» filas)
	{ 4096, 4096, 6143, 4351, 0, 15, 5, "La Fortaleza de los Bandidos", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 4352, 6143, 4607, 0, 15, 5, "El salón de Gorruk", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 4608, 6143, 4863, 0, 15, 5, "La Cripta del Rey Hueco", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 5632, 6143, 5887, 0, 15, 5, "La Abadía Sumergida", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 5888, 6143, 6143, 0, 15, 5, "El Bastión del Campanario Hundido", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 5376, 6143, 5631, 0, 15, 5, "La Fundición del Sol Roto", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 5120, 6143, 5375, 0, 15, 5, "El Santuario de los Juramentos", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 4864, 6143, 5119, 0, 15, 5, "El Archivo de los Nombres", "Mazmorra · de 2 a 4 aventureros", 0 },
	-- la Batería del Cielo usa las filas IMPARES 1 y 3 (columnas impares) dentro del bloque de la Fortaleza: prioridad 6
	{ 4096, 4160, 6143, 4223, 0, 15, 6, "La Batería del Cielo", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 4288, 6143, 4351, 0, 15, 6, "La Batería del Cielo", "Mazmorra · de 2 a 4 aventureros", 0 },
	-- el Palacio de las Voces usa las filas IMPARES 5 y 7 (columnas impares) dentro del bloque de Gorruk: prioridad 6
	{ 4096, 4416, 6143, 4479, 0, 15, 6, "El Palacio de las Voces", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 4544, 6143, 4607, 0, 15, 6, "El Palacio de las Voces", "Mazmorra · de 2 a 4 aventureros", 0 },
	-- la Cámara del Noveno Sello usa las filas IMPARES 13 y 15 (columnas impares) dentro del bloque del Archivo: prioridad 6
	{ 4096, 4928, 6143, 4991, 0, 15, 6, "La Cámara del Noveno Sello", "Mazmorra · de 2 a 4 aventureros", 0 },
	{ 4096, 5056, 6143, 5119, 0, 15, 6, "La Cámara del Noveno Sello", "Mazmorra · de 2 a 4 aventureros", 0 },
}

local CP = { ["á"] = "\225", ["é"] = "\233", ["í"] = "\237", ["ó"] = "\243", ["ú"] = "\250", ["ñ"] = "\241",
	["Á"] = "\193", ["É"] = "\201", ["Í"] = "\205", ["Ó"] = "\211", ["Ú"] = "\218", ["Ñ"] = "\209", ["ü"] = "\252", ["·"] = "\183" }

local function esc(s)
	return (s:gsub('[%c"\\]', ""))
end

local MENSAJE
local function mensaje()
	if not MENSAJE then
		local partes = {}
		for _, z in ipairs(ZONAS) do
			partes[#partes + 1] = ('[%d,%d,%d,%d,%d,%d,%d,"%s","%s",%d]'):format(z[1], z[2], z[3], z[4], z[5], z[6], z[7], esc(z[8]), esc(z[9]), z[10])
		end
		MENSAJE = ("Z|[" .. table.concat(partes, ",") .. "]"):gsub("[\194-\195][\128-\191]", function(c) return CP[c] or "?" end)
	end
	return MENSAJE
end

local pedir = CreatureEvent("ZonasOpcode")
function pedir.onExtendedOpcode(player, op, buffer)
	if op == OPCODE and buffer == "P" then
		player:sendExtendedOpcode(OPCODE, mensaje())
	end
end
pedir:register()

local entrar = CreatureEvent("ZonasLogin")
function entrar.onLogin(player)
	player:registerEvent("ZonasOpcode")
	return true
end
entrar:register()

-- Zona de una posición (UTF-8): nombre y subtítulo de la de mayor prioridad (empate: la de menor área). La usa la bola de
-- cristal (bola_cristal.lua) para decir dónde está quien transmite.
Zonas = Zonas or {}
function Zonas.en(pos)
	local mejor, prio, area
	for _, z in ipairs(ZONAS) do
		if pos.x >= z[1] and pos.x <= z[3] and pos.y >= z[2] and pos.y <= z[4] and pos.z >= z[5] and pos.z <= z[6] then
			local a = (z[3] - z[1] + 1) * (z[4] - z[2] + 1)
			if not mejor or z[7] > prio or (z[7] == prio and a < area) then
				mejor, prio, area = z, z[7], a
			end
		end
	end
	if mejor then
		return mejor[8], mejor[9]
	end
end

-- Anuncios (anuncios.lua): destinatarios «zona». Una zona es la unión de los rectángulos que llevan ese nombre (las de
-- prioridad 1, p. ej. «Vigilia», ya contienen sus barrios).
function Zonas.dentro(pos, nombre)
	for _, z in ipairs(ZONAS) do
		if z[8] == nombre and pos.x >= z[1] and pos.x <= z[3] and pos.y >= z[2] and pos.y <= z[4] and pos.z >= z[5] and pos.z <= z[6] then
			return true
		end
	end
	return false
end

function Zonas.existe(nombre)
	for _, z in ipairs(ZONAS) do
		if z[8] == nombre then
			return true
		end
	end
	return false
end

-- Nombres sin repetir, en el orden de la lista (regiones antes que sus barrios).
function Zonas.nombres()
	local vistos, out = {}, {}
	for _, z in ipairs(ZONAS) do
		if not vistos[z[8]] then
			vistos[z[8]] = true
			out[#out + 1] = z[8]
		end
	end
	return out
end

-- Clima (clima.lua): los rectángulos { x1, y1, x2, y2, z1, z2 } de una zona, para precalcular sus regiones.
function Zonas.rectangulos(nombre)
	local out = {}
	for _, z in ipairs(ZONAS) do
		if z[8] == nombre then
			out[#out + 1] = { z[1], z[2], z[3], z[4], z[5], z[6] }
		end
	end
	return out
end
