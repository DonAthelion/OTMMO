-- GENERADO por tools/map-editor/scripts/calzada_libres.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (los Libres de Hondahierro) para los scripts del servidor.
CalzadaLibres = {
	npc = { Tarn = { 1482, 1882, 7 }, Urak = { 1437, 1758, 8 } },
	hoguera = { 1481, 1883, 7 },
	nodos = { herramientas = { item = 2469, verbo = "Rebuscando entre las telarañas", pos = { { 1443, 1756, 8 }, { 1442, 1762, 8 }, { 1439, 1754, 8 } } } },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaLibres.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
