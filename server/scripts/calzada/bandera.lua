-- GENERADO por tools/map-editor/scripts/calzada_bandera.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (Los Sin Bandera) para los scripts del servidor.
CalzadaBandera = {
	npc = { Odila = { 1359, 1745, 5 }, Ferro = { 1407, 1702, 7 } },
	hoguera = { 1357, 1746, 5 },
	nodos = { pruebas = { item = 637, verbo = "Leyendo los papeles", pos = { { 1354, 1742, 5 }, { 1364, 1743, 5 }, { 1354, 1752, 5 } } }, arado = { item = 3451, verbo = "Cargando la reja del arado", pos = { { 1362, 1751, 5 } } }, lena = { item = 5901, verbo = "Encendiendo un fuego de señal", pos = { { 1398, 1766, 7 }, { 1394, 1778, 7 }, { 1402, 1756, 7 } } } },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaBandera.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
