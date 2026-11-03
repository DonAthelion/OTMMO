-- GENERADO por tools/map-editor/scripts/calzada_rastrojo.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (Colonos del Rastrojo) para los scripts del servidor.
CalzadaPlano = {
	npc = { Brigida = { 1451, 1593, 7 }, Tadeo = { 1454, 1599, 7 } },
	hoguera = { 1449, 1595, 7 },
	nodos = { semilla = { item = 3651, verbo = "Sembrando la parcela", pos = { { 1455, 1588, 7 }, { 1459, 1588, 7 }, { 1455, 1592, 7 }, { 1459, 1592, 7 }, { 1455, 1596, 7 }, { 1459, 1596, 7 } } }, riego = { item = 3653, verbo = "Regando la parcela", pos = { { 1457, 1588, 7 }, { 1461, 1588, 7 }, { 1457, 1592, 7 }, { 1461, 1592, 7 }, { 1457, 1596, 7 }, { 1461, 1596, 7 } } }, agua = { item = 3688, verbo = "Llenando el cubo", pos = { { 1414, 1692, 7 }, { 1419, 1695, 7 }, { 1432, 1704, 7 }, { 1437, 1707, 7 } } } },
}
-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaPlano.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
