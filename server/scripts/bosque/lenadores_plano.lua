-- GENERADO por tools/map-editor/scripts/bosque_lenadores.mts: no editar a mano (se sobrescribe).
BosqueLenadores = {
	npc = { Abel = { 1290, 1371, 7 } },
	hoguera = { 1289, 1373, 7 },
	nodos = {
		tronco = { item = 7957, verbo = "Talando el tronco marcado", pos = { { 1280, 1366, 7 }, { 1298, 1363, 7 }, { 1301, 1375, 7 }, { 1280, 1381, 7 }, { 1291, 1384, 7 } } },
		rueda = { item = 1941, verbo = "Sacando la rueda del barro", pos = { { 1296, 1423, 7 } } },
	},
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(BosqueLenadores.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
