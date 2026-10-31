-- Lugares del mapa del juego (tecla M, client/otclient/modules/game_mapa): el cliente los pide con «P» por el opcode
-- 113 y se le mandan como «L|[{x,y,z,icono,nombre,detalle,npc}]». «npc» enlaza el lugar con las marcas de misión (misiones.lua): el
-- mapa pinta «!» o «?» sobre ese lugar. Íconos: los PNG de game_mapa/images (templo, banco, posada, tienda, taller,
-- portal, tablon, cueva, mazmorra, faro, vigia).
-- ponytail: lista a mano con las posiciones de los scripts (npcs/, mercado, portales); si crece, sacarla de construccion.json.
-- 27-oct: la lista va POR JUGADOR (Mapa.enviar): a los lugares fijos se suman las 11 paradas de la Liga del Puerto
-- (viaje.lua, V.DESTINOS) con «icono":"viaje"», «viaje»: 1 si el jugador ya la descubrió (storage 47970, Viaje.descubierto)
-- o 0 si no (el cliente la pinta en sombra), y «region»/«niveles». Se reenvía al descubrir una (viaje.lua, V.revisar).
-- Vault OT-MMO/mundo/viaje-rapido.md §Atlas.

local OPCODE = 113

local LUGARES = {
	-- Vigilia
	{ 1512, 1391, 7, "templo", "Templo del Último Faro", "Hermana Lys cura y guía; Corvo, maestro de clase, reinicia talentos", "Hermana Lys" },
	{ 1534, 1406, 7, "banco", "Banco de Oren", "Guarda tu oro", "Oren" },
	{ 1570, 1416, 7, "posada", "Taberna del Faro", "Brann: comida, cama y hogar para la Piedra de Hogar", "Brann" },
	{ 1578, 1416, 7, "tienda", "Tienda de Maren", "Pociones y provisiones", "Maren" },
	{ 1526, 1428, 7, "tablon", "Tablón del mercado", "Compra y vende con otros jugadores" },
	{ 1484, 1345, 7, "taller", "Barrio de los Oficios", "Un taller por oficio alrededor del Patio de los Oficios; Telmo y Brunna en el patio", "Telmo" },
	{ 1492, 1328, 7, "portal", "Paso del Norte", "El derrumbe que lleva a las Tierras Altas: lo abre Brunna (desde nivel 10)" },
	{ 1552, 1432, 7, "portal", "Portal de expediciones", "Tablón de expediciones a las Tierras Grises" },
	{ 1556, 1432, 7, "portal", "Portal de la Cripta", "Dungeon de nivel 22-26, de 1 a 4 jugadores, una vez al día" },
	{ 1560, 1432, 7, "portal", "Sala de prueba", "Prueba tu daño contra el Centinela" },
	{ 1606, 1467, 7, "faro", "El Último Faro", "La luz que da nombre a la ciudad" },
	{ 1395, 1348, 7, "portal", "Coliseo de Vigilia", "Arenas 2v2, 3v3 y 4v4: Dagna te apunta a la cola", "Dagna" },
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
	{ 1381, 1988, 7, "posada", "La Garza Tersa", "Sabela: comida, cama y hogar para la Piedra de Hogar", "Sabela" },
	{ 1409, 1986, 7, "tienda", "Hierbas de Mirela", "Antídoto y pociones; compra sanguijuelas y flores", "Mirela" },
	{ 1411, 2004, 7, "taller", "Curtiduría de Bastián", "Repara; compra pieles de caimán", "Bastian" },
	{ 1403, 1992, 7, "tablon", "Tablón de Juncobruma", "Encargos diarios", "tablon:juncobruma" },
	{ 1425, 1971, 7, "portal", "Muelle de Ulme", "Barca a Vigilia (tras la mision La Calzada Vieja)", "Ulme" },
	{ 1391, 2005, 7, "vigia", "Casa de la hermana Aldonza", "La última monja de la abadía", "Aldonza" },
	{ 1377, 2003, 7, "vigia", "Tienda de Fenna", "Cartógrafa de la Última Ruta", "Fenna" },
	{ 1313, 2046, 7, "vigia", "Campamento de los Turberos", "Ivo Juncal y los cortes de turba", "Ivo" },
	{ 1404, 2091, 7, "cueva", "Ojos del Fango", "Cueva de tres pisos, niveles 24 a 30. A oscuras" },
	{ 1527, 2080, 7, "mazmorra", "Palafito de Cosme", "Cosme Tres Dedos, jefe de los anguileros" },
	{ 1515, 2152, 7, "mazmorra", "Islote de Tragajuncos", "Jefe raro del Bosque Ahogado" },
	{ 1402, 2174, 7, "mazmorra", "Campanario de la Abadía", "Dungeon de grupo: la Abadía Sumergida y la Madre Sorda" },
	-- Costa de las Campanas (construir_costa.mts; costa/plano.lua)
	{ 1336, 1999, 7, "portal", "Senda del Salinero", "Camino a Salmuera y la Costa de las Campanas (niveles 30 a 40)" },
	{ 977, 1971, 7, "posada", "La Campana Rota", "Celia: comida, cama y hogar para la Piedra de Hogar", "Celia" },
	{ 997, 1966, 6, "vigia", "Campanario de Salmuera", "Jacinta, la campanera: las nueve cadencias", "Jacinta" },
	{ 989, 2008, 7, "taller", "Caseta del salinero", "Baltasar, maestro salinero", "Baltasar" },
	{ 974, 1984, 7, "vigia", "Casa de las Cartas", "Amaro Quintana, Cartógrafos de la Última Ruta", "Amaro" },
	{ 983, 1984, 7, "tienda", "Salazones y remedios", "Antídoto y pociones; compra algas", "Remedios" },
	{ 1005, 1984, 7, "taller", "Varadero de Tadeo", "Calafate: compra madera de pecio y escamas", "Tadeo" },
	{ 995, 1981, 7, "tablon", "Atril de Salmuera", "Encargos diarios", "tablon:salmuera" },
	{ 989, 1950, 7, "portal", "Muelle de la Liga", "Barco de Nuño a Vigilia (tras la misión Sal para Vigilia) y a Ardamar (tras llegar a pie)", "Nuno" },
	{ 883, 1969, 6, "vigia", "Atalaya Rota", "Torre del viejo reino en la Cornisa de las Gaviotas" },
	{ 899, 2097, 7, "cueva", "Gruta de los Náufragos", "Cueva de cuatro pisos, niveles 34 a 39. A oscuras" },
	{ 880, 2116, 7, "mazmorra", "Almacén de la Cala Negra", "Silvestre Tiznado y los Contrabandistas del Hollín" },
	{ 862, 2092, 7, "mazmorra", "Cementerio de Barcos", "Jefe raro: la Vieja Pinza" },
	{ 870, 2163, 7, "mazmorra", "El Bastión del Campanario Hundido", "Dungeon de grupo al final de la Escollera: el Capitán Neral" },
	{ 837, 1680, 7, "portal", "Puente de los Raqueros", "Camino costero a la Playa de los Naufragios (lo repara Tadeo)" },
	{ 1524, 1479, 7, "portal", "Barco de la Liga", "Poste del barco de Nuño a Salmuera" },
	-- Cicatriz de Vidrio (construir_cicatriz.mts; cicatriz/plano.lua)
	{ 932, 2198, 7, "portal", "Camino del Faro Caído", "Camino a Hollín Alto y la Cicatriz de Vidrio (niveles 40 a 50)" },
	{ 1076, 2712, 7, "posada", "El Martillo Tibio", "Orsa: comida, cama y hogar para la Piedra de Hogar", "Orsa" },
	{ 1104, 2719, 7, "taller", "Taller del Vidrio", "Quiteria, maestra vidriera", "Quiteria" },
	{ 1098, 2738, 7, "taller", "Herrería de Brandal", "Forja enana: compra materiales de la Cicatriz", "Brandal" },
	{ 1126, 2720, 7, "tienda", "Botica de Pelayo", "Pociones, antídoto y ungüento de quemaduras", "Pelayo" },
	{ 1122, 2735, 7, "vigia", "Despacho de la Liga", "Capitana Hesper: barco de cabotaje a Salmuera (tras La capitana que no zarpa)", "Hesper" },
	{ 1065, 2736, 7, "vigia", "Torre del mojón", "Gael, aprendiz de los Cartógrafos de la Última Ruta", "Gael" },
	{ 1091, 2766, 7, "vigia", "Cobertizo de los Libres", "Dagra, delegada de los Libres de Hondahierro", "Dagra" },
	{ 1106, 2733, 7, "tablon", "Atril de Hollín Alto", "Encargos diarios", "tablon:hollin" },
	{ 1110, 2735, 7, "portal", "Portal del Crisol", "Cerrado con una cortina de lona" },
	{ 1120, 3007, 7, "portal", "Muelle de Hollín Alto", "Barco de la Liga a Salmuera" },
	{ 1250, 2788, 7, "cueva", "Venas de Vidrio", "Cueva de cinco pisos, niveles 41 a 49. A oscuras" },
	{ 1207, 2739, 7, "mazmorra", "Lago de Vidrio", "Jefe raro: el Abuelo Cascajo (ábrele el caparazón con un Ojo de Sol)" },
	{ 1335, 2768, 7, "mazmorra", "Campamento del Hollín", "Zafra Sin Dedos, en los Hornos Muertos" },
	{ 1330, 2900, 6, "vigia", "Mirador del Sol Roto", "Sobre los riscos de la Cantera" },
	{ 1330, 2868, 7, "mazmorra", "La Fundición del Sol Roto", "Dungeon de grupo en la Cantera: Maese Urd" },
	{ 991, 1960, 7, "portal", "Barco a Hollín Alto", "Poste del barco de Hesper en Salmuera" },
	-- Isla de la Raíz Antigua (construir_raiz.mts; raiz/plano.lua)
	{ 1119, 3007, 7, "portal", "La Perseverante", "Barco de Hesper a la Isla de la Raíz Antigua (con la lente de cadencia)" },
	{ 539, 2868, 7, "portal", "Embarcadero de la Raíz", "La Perseverante: vuelta a Hollín Alto" },
	{ 458, 2850, 7, "posada", "El Tronco Verde", "Aralia: comida, cama y hogar para la Piedra de Hogar", "Aralia" },
	{ 477, 2846, 7, "vigia", "Casa del Hilo", "Madre Hiedra, custodia de los juramentos", "Madre Hiedra" },
	{ 499, 2836, 7, "vigia", "Guardia de la Raíz", "Enebro, jefe de los Guardabosques", "Enebro" },
	{ 512, 2846, 7, "tienda", "Herbolario de Saúco", "Pociones y antídoto; compra savia y hojas", "Sauco" },
	{ 481, 2877, 7, "taller", "Arquería de Brezo", "Flechas y virotes; compra madera y corteza", "Brezo" },
	{ 522, 2882, 7, "vigia", "Atalaya del mojón", "Tilo, aprendiz de los Cartógrafos de la Última Ruta", "Tilo" },
	{ 488, 2859, 7, "tablon", "Atril de Raízpuerto", "Encargos diarios", "tablon:raiz" },
	{ 496, 2860, 7, "portal", "Portal de la Raíz", "Cerrado por las raíces" },
	{ 330, 2840, 7, "vigia", "Claro de la Primera Piedra", "Cuatro Piedras de Juramento: el Lazo" },
	{ 310, 2650, 7, "cueva", "Senda de la Raíz Hueca", "Cueva de cinco pisos, niveles 51 a 58" },
	{ 205, 2740, 7, "mazmorra", "Campamento de los Olvidados", "Fresno el Olvidado, en las Calvas" },
	{ 340, 2880, 7, "mazmorra", "El Tronco Gimiente", "Jefe raro de los Claros" },
	{ 178, 2792, 7, "mazmorra", "El Santuario de los Juramentos", "Dungeon de grupo bajo la Raíz Antigua: el Guardián de Corteza" },
	-- Bóvedas de Micelio (construir_micelio.mts; micelio/plano.lua)
	{ 1622, 1471, 7, "portal", "Muelle del Faro", "La Perseverante al este: Bóvedas de Micelio (tras la semilla de la Raíz)" },
	{ 2046, 1503, 7, "portal", "Fondeadero de Esporas", "La Perseverante: vuelta al Muelle del Faro" },
	{ 2148, 1485, 7, "posada", "La Última Seta", "Zula: comida, cama y hogar para la Piedra de Hogar", "Zula" },
	{ 2167, 1481, 7, "vigia", "Casa de los Nombres", "Narga, caudilla de los Libres de Hondahierro", "Narga" },
	{ 2189, 1471, 7, "vigia", "Guardia Libre", "Olgar: Cobradores y Escultores", "Olgar" },
	{ 2202, 1481, 7, "tienda", "Botica de las candelas", "Mogra: pociones; compra hongos y chitina", "Mogra" },
	{ 2171, 1512, 7, "taller", "Herrería de hueso", "Hurk: flechas y virotes; compra piedra pálida y chitina", "Hurk" },
	{ 2212, 1517, 7, "vigia", "Mojón de los Cartógrafos", "Tarka, libre y cartógrafa de la Última Ruta", "Tarka" },
	{ 2179, 1499, 7, "tienda", "Cambio de Pagarés", "Gresh: oro o materiales por Pagarés", "Gresh" },
	{ 2178, 1494, 7, "tablon", "Atril de Candela Baja", "Encargos diarios", "tablon:candela" },
	{ 2094, 1294, 7, "vigia", "Faro de Levante", "Faro apagado: cadencia 2+1+1" },
	{ 2330, 1695, 7, "cueva", "Sima del Eco", "Cueva de cinco pisos, niveles 61 a 68" },
	{ 2378, 1336, 7, "mazmorra", "El Cobrador Mayor", "Jefe de mundo del Cráter" },
	{ 2410, 1338, 7, "mazmorra", "El Archivo de los Nombres", "Dungeon de grupo en el fondo del Cráter: el Tasador" },
	-- Mesetas del Viento Roto (construir_mesetas.mts; mesetas/plano.lua)
	{ 1564, 1432, 7, "portal", "Portal 2", "Al continente: Rocavento (tras la página de Edric)" },
	{ 1548, 669, 7, "portal", "Patio de las Luces", "Portal de vuelta al malecón de Vigilia" },
	{ 1458, 640, 7, "posada", "El Escudo Torcido", "Berta: comida, cama y hogar para la Piedra de Hogar", "Berta" },
	{ 1490, 601, 7, "vigia", "Torre de la Castellana", "Iria Montes, castellana de Rocavento", "Iria" },
	{ 1499, 626, 7, "vigia", "Cuartel de la Guarnición", "Ferro: caza y tormentas", "Ferro" },
	{ 1481, 667, 7, "taller", "Armería", "Nerea: flechas y virotes; compra plumas y cuernos", "Nerea" },
	{ 1512, 636, 7, "tienda", "Botica", "Bruno: pociones; compra cristales de trueno", "Bruno" },
	{ 1477, 636, 7, "vigia", "Biblioteca de la Guarnición", "Adelia, cronista de Rocavento", "Adelia" },
	{ 1522, 672, 7, "vigia", "Mojón de los Cartógrafos", "Lope, cartógrafo de la Última Ruta", "Lope" },
	{ 1489, 654, 7, "tienda", "Cambio del cobre", "Casimiro: oro o materiales por Chispas", "Casimiro" },
	{ 1488, 649, 7, "tablon", "Atril de Rocavento", "Encargos diarios", "tablon:rocavento" },
	{ 1300, 640, 7, "cueva", "Fallas del Trueno", "Cueva de cinco pisos, niveles 72 a 78" },
	{ 1672, 470, 6, "mazmorra", "El Coloso del Trueno", "Jefe de mundo de la Meseta de las Torres" },
	{ 1502, 316, 6, "mazmorra", "La Batería del Cielo", "Dungeon de grupo en la meseta del norte: el Mariscal Lorre" },
	{ 1736, 822, 7, "vigia", "Faro del Viento Roto", "Faro apagado: cadencia 5" },
	-- Ruinas de Ardamar (construir_ardamar.mts; ardamar/plano.lua)
	{ 1183, 560, 7, "portal", "Paso del Derrumbe", "A Ardamar (tras «Lo que queda de una luz»)" },
	{ 872, 678, 7, "posada", "La Corona Caída", "Leonor: comida, cama y hogar para la Piedra de Hogar", "Leonor" },
	{ 904, 639, 7, "vigia", "Cancillería de la Regencia", "Clemente, canciller de Ardamar", "Clemente" },
	{ 891, 674, 7, "vigia", "Archivo de la Cancillería", "Matilde, archivera", "Matilde" },
	{ 913, 664, 7, "vigia", "Cuartel de la Guardia de la Puerta", "Ramiro: caza y decretos", "Ramiro" },
	{ 895, 705, 7, "taller", "Armería", "Bernardo: flechas y virotes; compra colmillos", "Bernardo" },
	{ 926, 674, 7, "tienda", "Botica", "Inés: pociones; compra polvo de hueso", "Ines" },
	{ 936, 710, 7, "vigia", "Mojón de los Cartógrafos", "Vera, cartógrafa de la Última Ruta", "Vera" },
	{ 903, 692, 7, "tienda", "Escribanía de los Sellos", "Fabián: oro o materiales por sellos de cera", "Fabian" },
	{ 902, 687, 7, "tablon", "Atril de Ardamar", "Encargos diarios", "tablon:ardamar" },
	{ 852, 800, 7, "portal", "Muelle de la Liga (Puerta Vieja)", "Barco de Rodrigo a Salmuera (tras llegar a pie)", "Rodrigo" },
	{ 680, 640, 7, "cueva", "Catacumbas de los Jurados", "Cueva de cinco pisos, niveles 82 a 88" },
	{ 906, 470, 6, "mazmorra", "El Gran Chambelán", "Jefe de mundo de la Plaza de las Proclamas" },
	{ 906, 360, 6, "mazmorra", "El Palacio de las Voces", "Dungeon de grupo en la Ciudad Alta: el Regente de los Ecos" },
	{ 930, 858, 7, "vigia", "Faro de la Corona", "Faro apagado: cadencia 1+4" },
	-- Umbral de Brasa (construir_umbral.mts; umbral/plano.lua)
	{ 1786, 646, 7, "portal", "Portillo de Basalto", "Al Umbral de Brasa (tras «Lo que la Voz no dijo»)" },
	{ 2017, 643, 7, "posada", "La Vigía", "Brígida: comida, cama y hogar para la Piedra de Hogar", "Brigida" },
	{ 2060, 633, 7, "vigia", "Cuartel de la Guardia de la Grieta", "Odila, capitana de la Guardia", "Odila" },
	{ 2062, 667, 7, "vigia", "Sala de la Contención", "Albina: la brasa, el sello y el faro", "Albina" },
	{ 2031, 608, 7, "vigia", "Casa de Casilda", "Casilda, desertora del Cónclave", "Casilda" },
	{ 2008, 663, 7, "tienda", "Almacén de la Guardia", "Ezequiel: oro o materiales por ascuas contenidas", "Ezequiel" },
	{ 2075, 632, 7, "taller", "Armería", "Fermín: flechas y virotes; compra baba de sabueso y magma", "Fermin" },
	{ 2030, 634, 7, "tienda", "Botica", "Rosalía: pociones; compra hongos de ceniza", "Rosalia" },
	{ 2089, 632, 7, "vigia", "Mojón de los Cartógrafos", "Fausto, cartógrafo de la Última Ruta", "Fausto" },
	{ 2041, 653, 7, "tablon", "Atril de la Guardia", "Encargos diarios", "tablon:umbral" },
	{ 2270, 705, 7, "cueva", "Túneles del Carbón Vivo", "Cueva de cinco pisos, niveles 92 a 98" },
	{ 2072, 440, 7, "mazmorra", "Campamento del Cónclave", "Los Buscadores del Faro Muerto" },
	{ 2300, 450, 6, "mazmorra", "El Fundidor del Cónclave", "Jefe de mundo de la Meseta del Umbral" },
	{ 2230, 472, 6, "mazmorra", "La Cámara del Noveno Sello", "Dungeon de grupo bajo el Faro del Umbral: el Portaascuas" },
	{ 2228, 470, 6, "vigia", "Faro del Umbral", "Cadencia 3+2: el que se vuelve a encender" },
	-- Faros apagados de las regiones 3-6 (construir_faros_apagados.mts; faros/faros.lua)
	{ 1515, 2194, 7, "vigia", "Faro Anegado", "Faro apagado: cadencia 2+2" },
	{ 872, 2164, 7, "vigia", "Faro del Cabo Roto", "Faro apagado: cadencia 1+1+3" },
	{ 887, 2330, 7, "vigia", "Faro Caído", "Faro apagado: cadencia 4" },
	{ 188, 2781, 7, "vigia", "Faro de la Raíz", "Faro apagado: cadencia 1+2" },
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
				:format(l[1], l[2], l[3], l[4], esc(l[5]), esc(l[6]), esc(l[7] and Nombres and Nombres.ver(l[7]) or l[7] or "")) -- npc: nombre visible (nombres.lua), como las marcas de misiones.lua
		end
	end
	MENSAJE = ("L|[" .. table.concat(partes, ",") .. "]"):gsub("[\194-\195][\128-\191]", function(c) return CP[c] or "?" end)
end
-- Paradas de la Liga del Puerto para este jugador. Los textos de viaje.lua ya están en cp1252 (no pasan por CP).
Mapa = Mapa or {}
local function paradas(player)
	local V, partes = Viaje, {}
	for i, d in ipairs(V and V.DESTINOS or {}) do
		local t = Tile(Position(d.npc[1], d.npc[2], d.npc[3]))
		if t and t:getGround() then -- región sin publicar: no sale
			local si = V.descubierto(player, i)
			local detalle = si and ("Liga del Puerto \183 %s, niveles %s. Viaja aqu\237 desde cualquier agente de la Liga."):format(d.region, d.niveles)
				or ("Sin descubrir \183 %s, niveles %s. Llega hasta aqu\237 para viajar con la Liga del Puerto."):format(d.region, d.niveles)
			partes[#partes + 1] = ('{"x":%d,"y":%d,"z":%d,"icono":"viaje","nombre":"%s","detalle":"%s","npc":"","viaje":%d,"region":"%s","niveles":"%s"}')
				:format(d.npc[1], d.npc[2], d.npc[3], esc(d.nombre), esc(detalle), si and 1 or 0, esc(d.region), esc(d.niveles))
		end
	end
	return partes
end

--- Manda la lista del atlas a un jugador: lugares fijos + sus paradas de la Liga (encendidas o en sombra).
function Mapa.enviar(player)
	local p = paradas(player)
	if #p == 0 then
		return player:sendExtendedOpcode(OPCODE, MENSAJE)
	end
	local fijos = MENSAJE:sub(4, -2) -- sin «L|[» ni «]»
	player:sendExtendedOpcode(OPCODE, "L|[" .. fijos .. (fijos ~= "" and "," or "") .. table.concat(p, ",") .. "]")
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
		Mapa.enviar(player)
	end
end
pedir:register()

local entrar = CreatureEvent("MapaLogin")
function entrar.onLogin(player)
	player:registerEvent("MapaOpcode")
	return true
end
entrar:register()
