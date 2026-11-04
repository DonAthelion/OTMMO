-- GENERADO por tools/map-editor/scripts/calzada_cartografa.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (la cartógrafa, Galería del Turbal) para los scripts del servidor.
CalzadaCartografa = {
	npc = { Maela = { 1483, 1759, 7 }, Iker = { 1352, 1712, 8 } },
	cofre = { 1338, 1736, 9 }, mesa = { 1482, 1758, 7 },
	nodos = { marca = { item = 2822, verbo = "Anotando la medida en el plano", pos = { { 1365, 1742, 8 }, { 1355, 1714, 8 }, { 1404, 1752, 8 } } } },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaCartografa.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
