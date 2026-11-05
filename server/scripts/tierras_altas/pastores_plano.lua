-- GENERADO por tools/map-editor/scripts/altas_pastores.mts: no editar a mano (se sobrescribe).
-- Puntos de los Pastores del Collado (Tierras Altas, parte e) para los scripts del servidor.
AltasPastores = {
	npc = { Aldra = { 1430, 1146, 7 } },
	hoguera = { 1431, 1144, 7 },
	mirador = { 1422, 1111, 1430, 1119, 4 },
	nodos = { cabra = { item = 3105, verbo = "Siguiendo el rastro", pos = { { 1394, 1117, 6 }, { 1444, 1101, 6 }, { 1462, 1125, 6 }, { 1418, 1135, 6 } } } },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(AltasPastores.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
