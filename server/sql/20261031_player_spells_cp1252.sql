-- Hechizos con tilde en player_spells (31-oct). Idempotente: se puede correr las veces que haga falta.
--
-- Los nombres de hechizo son identificadores del motor en cp1252 («R\233quiem», como spell:name en server/scripts/clases),
-- no texto UTF-8. Con la columna VARCHAR utf8 de schema.sql, MariaDB rechaza el byte 0xE9 («Incorrect string value»)
-- y Canary deshace TODO el guardado del personaje (nivel, objetos, hechizos) mientras tenga aprendido uno con tilde.
-- 20261023_spell_names_binary.sql ya hacía el paso 1; este script lo repite (no hace nada si ya está) y además pasa a
-- cp1252 las filas que hubieran quedado en UTF-8 (p. ej. «Réquiem» guardado como C3 A9), para que el hechizo vuelva a
-- reconocerse en vez de perderse. No borra ningún hechizo: si un jugador tuviera las dos versiones, se queda la cp1252.
--
-- Aplicar (con el servidor encendido o apagado; mejor justo antes de un reinicio):
--   docker exec -i otmmo-db-1 sh -c 'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE"' < server/sql/20261031_player_spells_cp1252.sql

-- 1. Bytes tal cual (sin juego de caracteres). Si ya es VARBINARY(255), no cambia nada.
ALTER TABLE `player_spells` MODIFY `name` VARBINARY(255) NOT NULL;

-- 2. Filas en UTF-8 válido con algún carácter de más de un byte -> el mismo texto en cp1252 (latin1 de MariaDB = cp1252).
--    UPDATE IGNORE: si ese jugador ya tiene la fila cp1252, la UTF-8 se queda y se borra en el paso 3.
UPDATE IGNORE `player_spells`
   SET `name` = CAST(CONVERT(CONVERT(`name` USING utf8mb4) USING latin1) AS BINARY)
 WHERE CAST(CONVERT(`name` USING utf8mb4) AS BINARY) = `name`
   AND CHAR_LENGTH(CONVERT(`name` USING utf8mb4)) < LENGTH(`name`)
   AND CAST(CONVERT(CONVERT(`name` USING utf8mb4) USING latin1) AS BINARY) <> `name`;

-- 3. Duplicados UTF-8 que no se pudieron renombrar porque la versión cp1252 ya existía.
DELETE u FROM `player_spells` u
  JOIN `player_spells` c ON c.`player_id` = u.`player_id`
   AND c.`name` = CAST(CONVERT(CONVERT(u.`name` USING utf8mb4) USING latin1) AS BINARY)
 WHERE CAST(CONVERT(u.`name` USING utf8mb4) AS BINARY) = u.`name`
   AND CHAR_LENGTH(CONVERT(u.`name` USING utf8mb4)) < LENGTH(u.`name`)
   AND c.`name` <> u.`name`;

-- Comprobación: debe decir varbinary y 0 filas en UTF-8.
SELECT DATA_TYPE AS tipo FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'player_spells' AND COLUMN_NAME = 'name';
SELECT COUNT(*) AS filas_utf8 FROM `player_spells`
 WHERE CAST(CONVERT(`name` USING utf8mb4) AS BINARY) = `name` AND CHAR_LENGTH(CONVERT(`name` USING utf8mb4)) < LENGTH(`name`);
