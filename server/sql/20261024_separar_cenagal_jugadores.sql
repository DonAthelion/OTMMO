-- Región 3 (Marismas de Cenagal) separada 450 casillas al sur (tools/map-editor/scripts/mover_cenagal.mts, --dy 450).
-- Mueve a los personajes guardados DENTRO del rectángulo viejo de la región 3 (x 1222-1580, y 1517-1760, cualquier piso:
-- la cueva Ojos del Fango baja a los pisos 8-10) el mismo desplazamiento. El puente de la Calzada Vieja (x 1398-1402,
-- y <= 1520) y la Torre del Peaje NO se mueven, así que quien esté ahí se queda.
--
-- APLICAR SOLO con el servidor sin esos jugadores conectados (lo normal: servidor parado, o ver la comprobación 1),
-- JUSTO ANTES de arrancar con el mapa nuevo. Aplicarlo una sola vez: un segundo UPDATE los movería otros 450.
--
--   docker exec -i <contenedor-db> mariadb -u<usuario> -p <base> < server/sql/20261024_separar_cenagal_jugadores.sql

-- 1) Comprobación (informativa): quién está conectado dentro del rectángulo viejo. Debe dar 0 filas.
SELECT p.id, p.name, p.posx, p.posy, p.posz
FROM players p JOIN players_online o ON o.player_id = p.id
WHERE p.posx BETWEEN 1222 AND 1580 AND p.posy BETWEEN 1517 AND 1760
  AND NOT (p.posx BETWEEN 1398 AND 1402 AND p.posy <= 1520);

-- 2) Respaldo de las posiciones que se van a cambiar (se puede borrar cuando todo esté probado).
CREATE TABLE IF NOT EXISTS players_pos_antes_separar_cenagal AS
SELECT id, name, posx, posy, posz
FROM players
WHERE posx BETWEEN 1222 AND 1580 AND posy BETWEEN 1517 AND 1760
  AND NOT (posx BETWEEN 1398 AND 1402 AND posy <= 1520);

-- 3) El cambio.
START TRANSACTION;
UPDATE players
SET posy = posy + 450
WHERE posx BETWEEN 1222 AND 1580 AND posy BETWEEN 1517 AND 1760
  AND NOT (posx BETWEEN 1398 AND 1402 AND posy <= 1520);
SELECT ROW_COUNT() AS jugadores_movidos;
COMMIT;
