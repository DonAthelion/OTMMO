-- Prueba de server/scripts/combate/linea_vision.lua fuera del servidor (solo la parte pura).
-- Uso, desde la raíz del repo:
--   docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/linea_vision_test.lua
dofile("server/scripts/combate/linea_vision.lua")

local function mapa(columnas)
	local set = {}
	for _, c in ipairs(columnas) do
		set[c[1] .. ":" .. c[2]] = true
	end
	return function(x, y)
		return set[x .. ":" .. y] == true
	end
end

local L = LineaVision.libre
-- Jefe en (0,0). Columna en (3,0).
local col = mapa({ { 3, 0 } })
assert(not L(0, 0, 6, 0, col), "detrás de la columna, en línea recta: cubierto")
assert(L(0, 0, 2, 0, col), "delante de la columna: expuesto")
assert(L(0, 0, 3, 3, col), "a un lado: expuesto")
assert(L(0, 0, 0, 6, col), "otra dirección: expuesto")
assert(L(0, 0, 3, 0, col), "el destino no se tapa a sí mismo")
assert(not L(0, 0, 6, 1, col), "detrás y un poco al lado (la línea cruza la columna): cubierto")
assert(L(0, 0, 6, 3, col), "lejos del eje: expuesto")
-- Diagonales: una sola casilla en la esquina no cubre; las dos sí.
assert(L(0, 0, 2, 2, mapa({ { 1, 0 } })), "una esquina tapada: expuesto")
assert(not L(0, 0, 2, 2, mapa({ { 1, 0 }, { 0, 1 } })), "las dos esquinas tapadas: cubierto")
assert(not L(0, 0, 2, 2, mapa({ { 1, 1 } })), "columna en la diagonal: cubierto")
-- Las cuatro direcciones.
for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
	local c = mapa({ { 3 * d[1], 3 * d[2] } })
	assert(not L(0, 0, 6 * d[1], 6 * d[2], c), "detrás en dirección " .. d[1] .. "," .. d[2])
end
-- Recorrido sin extremos.
local pasos = LineaVision.recorrido(0, 0, 4, 0)
assert(#pasos == 3 and pasos[1][1] == 1 and pasos[3][1] == 3, "recorrido recto: 3 casillas intermedias")
-- Geometría real de la sala de prueba (server/scripts/combate/sala_prueba.lua): jefe en (1203,1005),
-- columnas en (1207,1003) y (1207,1007).
local sala = mapa({ { 1207, 1003 }, { 1207, 1007 } })
-- La sombra sigue la recta jefe → columna (pendiente 1/2), no «justo al lado» de la columna.
assert(not L(1203, 1005, 1209, 1002, sala), "sala: en la sombra de la columna norte: cubierto")
assert(not L(1203, 1005, 1211, 1001, sala), "sala: en la sombra de la columna norte, más lejos: cubierto")
assert(not L(1203, 1005, 1209, 1008, sala), "sala: en la sombra de la columna sur: cubierto")
assert(L(1203, 1005, 1209, 1003, sala), "sala: pegado a la columna pero fuera de su sombra: expuesto")
assert(L(1203, 1005, 1212, 1005, sala), "sala: en la entrada (entre columnas): expuesto")
assert(L(1203, 1005, 1206, 1003, sala), "sala: delante de la columna: expuesto")
print("linea_vision: todas las pruebas pasan")
