-- Bosque del Tuerto (a): la Loma del Tuerto (tools/map-editor/scripts/bosque_loma.mts; vault
-- OT-MMO/mapas/bosque-tuerto-diversidad.md). Cartel de la primera cuerda del juego, la almenara de la torre vieja de la
-- cima (nodo «almenara») y la misión opcional de Edda que enseña a subir. Posiciones: maps/vigilia/loma-sitios.json.
BosqueLoma = {
	rampa = { 1230, 1360, 7 }, cuerda = { 1262, 1350, 7 }, cima = { 1238, 1349, 6 }, torre = { 1238, 1344, 5 },
	cartel = { 1265, 1351, 7 },
}
local L = BosqueLoma

-- Cartel de la cuerda (actionId 46520, puesto por el script del mapa)
local cartel = Action()
function cartel.onUse(player, item)
	player:popupFYI("Loma del Tuerto\n\nPor aqui se sube con una CUERDA: llevala en la mochila, haz clic en la cuerda y luego en el agujero de la roca.\n\nSe compra en Vigilia (Maren, 40 de oro). Sin cuerda, la rampa del suroeste sube igual.")
	return true
end
cartel:aid(46520)
cartel:register()

Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
Misiones.NODOS[#Misiones.NODOS + 1] = { clave = "almenara", item = 5901, verbo = "Encendiendo la almenara", pos = Position(L.torre[1], L.torre[2], L.torre[3]) }

local function loma()   -- la rampa del suroeste solo existe con el mapa de la parte (a)
	local t = Tile(Position(L.rampa[1], L.rampa[2], L.rampa[3]))
	return t ~= nil and t:getItemById(1956) ~= nil
end
Misiones.LISTA = Misiones.LISTA or {}
Misiones.LISTA[#Misiones.LISTA + 1] = {
	id = "loma1", nombre = "La almenara de la loma", zona = "Bosque del Tuerto",
	da = "Edda", recibe = "Edda", nivel = 3, nivelRec = 4, disponibleSi = loma,
	objetivos = {
		{ tipo = "llegar", area = { 1222, 1336, 1264, 1356, 5 }, texto = "Sube a la cima de la Loma del Tuerto (rampa del suroeste o cuerda del este)" },
		{ tipo = "recoger", objeto = "almenara", n = 1, texto = "Enciende la almenara de la torre vieja" },
	},
	recompensa = { exp = 220, oro = 30 },
	intro = "Antes de esta torre hubo otra, en lo alto de la loma del norte. Se cayó, pero la almenara sigue allí. Súbete y enciéndela: si veo el fuego desde aquí, sabré que sabes moverte por el bosque. Hay una rampa al suroeste; los que llevan cuerda suben por la cara este.",
	progreso = "La loma está al norte, sobre la cueva de los contrabandistas. Rampa al suroeste o cuerda al este.",
	final = "¡Ahí está el fuego! Desde arriba se ve medio bosque, ¿verdad? Ahora ya sabes que lo alto también se pisa.",
}
