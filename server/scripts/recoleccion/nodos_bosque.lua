-- GENERADO por tools/map-editor/scripts/bosque_recursos.mts: no editar a mano (se sobrescribe).
-- Nodos de recolección del Bosque del Tuerto (el mapa los lleva con su actionId; esto es para «Buscar recursos»).
Recoleccion = Recoleccion or {}
Recoleccion.NODOS = Recoleccion.NODOS or {}
for _, n in ipairs({
	{ "veta", 1254, 1336, 7 },
	{ "veta", 1239, 1352, 7 },
	{ "veta", 1219, 1350, 7 },
	{ "veta", 1235, 1335, 7 },
	{ "veta", 1237, 1364, 7 },
	{ "veta", 1253, 1362, 7 },
	{ "veta", 1265, 1344, 7 },
	{ "hierba", 1166, 1462, 7 },
	{ "hierba", 1205, 1453, 7 },
	{ "hierba", 1248, 1458, 7 },
	{ "hierba", 1296, 1455, 7 },
	{ "hierba", 1199, 1415, 7 },
	{ "hierba", 1173, 1450, 7 },
	{ "hierba", 1159, 1436, 7 },
	{ "hierba", 1238, 1466, 7 },
	{ "hierba", 1194, 1349, 7 },
	{ "hierba", 1260, 1337, 7 },
	{ "tronco", 1214, 1411, 7 },
	{ "tronco", 1297, 1462, 7 },
	{ "tronco", 1182, 1443, 7 },
	{ "tronco", 1258, 1364, 7 },
	{ "tronco", 1298, 1344, 7 },
	{ "tronco", 1251, 1445, 7 },
	{ "tronco", 1201, 1394, 7 },
	{ "tronco", 1255, 1420, 7 },
	{ "tronco", 1258, 1469, 7 },
	{ "tronco", 1166, 1469, 7 },
	{ "fibra", 1302, 1420, 7 },
	{ "fibra", 1290, 1424, 7 },
	{ "fibra", 1287, 1390, 7 },
	{ "fibra", 1269, 1352, 7 },
	{ "fibra", 1295, 1446, 7 },
	{ "fibra", 1292, 1412, 7 },
	{ "fibra", 1278, 1370, 7 },
	{ "fibra", 1272, 1331, 7 },
}) do
	Recoleccion.NODOS[#Recoleccion.NODOS + 1] = { clave = n[1], pos = Position(n[2], n[3], n[4]), zona = "Bosque del Tuerto" }
end
