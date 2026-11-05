-- Bosque del Tuerto (d): los leñadores del arroyo (tools/map-editor/scripts/bosque_lenadores.mts; posiciones y nodos en
-- bosque/lenadores_plano.lua). Cadena «Leña para el invierno», niveles 2-5, premio raro a elegir. Abel está en npcs/vigilia.lua.
local function campamento()
	local p = BosqueLenadores and BosqueLenadores.hoguera
	local t = p and Tile(Position(p[1], p[2], p[3]))
	return t ~= nil and t:getItemById(1998) ~= nil
end
local RARA = 2
local PREMIO = {
	[1] = { { 10386, "zapatos de Zaoan", RARA }, { 7992, "sombrero de mago", RARA } },
	[2] = { { 10386, "zapatos de Zaoan", RARA }, { 7992, "sombrero de mago", RARA } },
	[3] = { { 3550, "botas remendadas", RARA }, { 3575, "capucha de madera", RARA } },
	[4] = { { 3354, "yelmo de latón", RARA }, { 3359, "armadura de latón", RARA } },
}
local C = "Leña para el invierno"
Misiones = Misiones or {}
Misiones.LISTA = Misiones.LISTA or {}
for _, m in ipairs({
	{
		id = "len1", nombre = "Troncos marcados", zona = "Bosque del Tuerto", cadena = C,
		da = "Abel", recibe = "Abel", nivel = 2, nivelRec = 3, disponibleSi = campamento,
		objetivos = { { tipo = "recoger", objeto = "tronco", n = 5, texto = "Tala los 5 troncos marcados alrededor del campamento" } },
		recompensa = { exp = 120, oro = 20 },
		intro = "El invierno llega y la Aldea quiere leña. Marqué cinco troncos buenos alrededor del claro, con una cruz de pintura. Tálalos y te pago como a uno de los míos.",
		progreso = "Cinco troncos con una cruz de pintura, alrededor del claro.",
		final = "Buenos cortes. Con un poco más de práctica te hago leñador.",
	},
	{
		id = "len2", nombre = "Los lobos del aserradero", zona = "Bosque del Tuerto", cadena = C,
		da = "Abel", recibe = "Abel", nivel = 3, nivelRec = 4, previa = "len1",
		objetivos = { { tipo = "matar", monstruo = "Lobo", n = 6, texto = "Lobos" } },
		recompensa = { exp = 220, oro = 30 },
		intro = "Por las noches los lobos rondan el claro y los muchachos no quieren salir a por agua. Seis menos y volverán a reírse.",
		progreso = "Los lobos van en pareja: no te metas con más de dos a la vez.",
		final = "Esta noche se oye el arroyo y no los aullidos. Gracias.",
	},
	{
		id = "len3", nombre = "El carro hundido", zona = "Bosque del Tuerto", cadena = C,
		da = "Abel", recibe = "Abel", nivel = 4, nivelRec = 5, previa = "len2",
		objetivos = { { tipo = "recoger", objeto = "rueda", n = 1, texto = "Saca la rueda del carro del barro, junto al vado del arroyo (al sur del camino)" } },
		recompensa = { exp = 380, oro = 50, elegir = PREMIO },
		intro = "El carro de la leña se atascó en el vado, más abajo del puente, y se le salió una rueda. Si la sacas del barro antes de que se la lleve el agua, el viaje a la Aldea sigue en pie.",
		progreso = "El vado está siguiendo el arroyo hacia el sur, pasado el puente del camino.",
		final = "¡Entera! Toma, esto lo dejó un viajero a cambio de leña. A ti te sirve más que a mí.",
	},
}) do
	Misiones.LISTA[#Misiones.LISTA + 1] = m
end
