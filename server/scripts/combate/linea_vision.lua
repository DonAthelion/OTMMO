-- LineaVision (LineOfSightManager): ¿hay cobertura entre el origen de un ataque y un jugador?
-- Geometría de casillas, sin depender de cómo se ven los sprites. La parte de cálculo es pura (no usa
-- el motor) para poder probarla fuera del servidor: tests/linea_vision_test.lua.
--
-- Reglas:
--   * Se traza la línea de centro a centro con Bresenham. Las casillas de origen y destino no cuentan.
--   * Una casilla tapa si `bloquea(x, y)` es verdadero (en el servidor: ver LineaVision.bloqueaCasilla).
--   * Diagonales: cuando Bresenham avanza en x e y a la vez, la línea pasa por la esquina entre dos
--     casillas ortogonales. Solo tapa si AMBAS tapan (una sola columna en la esquina no cubre: rozarla no
--     basta). Así no hay «coberturas fantasma» por un píxel de esquina.
--   * Distinto piso = siempre cubierto (el ataque no cambia de piso).
-- ponytail: sin alturas ni medias coberturas; cuando haya obstáculos bajos se añade un tipo «bajo».

LineaVision = {}

-- Casillas que atraviesa la línea de (x0,y0) a (x1,y1), sin los extremos. Cada paso diagonal añade
-- también sus dos esquinas ortogonales en `esquinas`.
function LineaVision.recorrido(x0, y0, x1, y1)
	local pasos, esquinas = {}, {}
	local dx, dy = math.abs(x1 - x0), math.abs(y1 - y0)
	local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
	local err = dx - dy
	local x, y = x0, y0
	while not (x == x1 and y == y1) do
		local e2 = 2 * err
		local px, py = x, y
		local movX, movY = e2 > -dy, e2 < dx
		if movX then
			err = err - dy
			x = x + sx
		end
		if movY then
			err = err + dx
			y = y + sy
		end
		if movX and movY then
			esquinas[#esquinas + 1] = { { px + sx, py }, { px, py + sy } }
		end
		if not (x == x1 and y == y1) then
			pasos[#pasos + 1] = { x, y }
		end
	end
	return pasos, esquinas
end

-- true si nada tapa la línea. `bloquea(x, y)` decide qué casilla tapa.
function LineaVision.libre(x0, y0, x1, y1, bloquea)
	local pasos, esquinas = LineaVision.recorrido(x0, y0, x1, y1)
	for _, p in ipairs(pasos) do
		if bloquea(p[1], p[2]) then
			return false
		end
	end
	for _, e in ipairs(esquinas) do
		local a, b = e[1], e[2]
		-- la esquina no es el destino ni el origen
		local aExtremo = (a[1] == x1 and a[2] == y1) or (a[1] == x0 and a[2] == y0)
		local bExtremo = (b[1] == x1 and b[2] == y1) or (b[1] == x0 and b[2] == y0)
		if not aExtremo and not bExtremo and bloquea(a[1], a[2]) and bloquea(b[1], b[2]) then
			return false
		end
	end
	return true
end

-- Parte del servidor ---------------------------------------------------------------------------------

LineaVision.AID_COBERTURA = 46400 -- objeto puesto a mano como cobertura (columna, roca, barricada)

-- Una casilla tapa si bloquea proyectiles (muros) o si tiene un objeto con el actionid de cobertura.
-- Las columnas de piedra de Tibia son sólidas pero NO bloquean proyectiles: por eso el actionid.
function LineaVision.bloqueaCasilla(x, y, z)
	local tile = Tile(Position(x, y, z))
	if not tile then
		return false
	end
	if tile:hasProperty(CONST_PROP_BLOCKPROJECTILE) then
		return true
	end
	for _, item in ipairs(tile:getItems() or {}) do
		if item:getActionId() == LineaVision.AID_COBERTURA then
			return true
		end
	end
	return false
end

-- ¿Está `objetivo` (Position) expuesto a un ataque que sale de `origen` (Position)?
function LineaVision.expuesto(origen, objetivo)
	if origen.z ~= objetivo.z then
		return false
	end
	return LineaVision.libre(origen.x, origen.y, objetivo.x, objetivo.y, function(x, y)
		return LineaVision.bloqueaCasilla(x, y, origen.z)
	end)
end
