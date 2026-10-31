-- Migración de nombres de hechizos (27-oct). player_spells guarda los hechizos aprendidos por NOMBRE (VARBINARY en
-- cp1252, server/sql/20261023_spell_names_binary.sql): si un hechizo cambia de nombre, quien lo tenía aprendido lo
-- perdería. Al arrancar se renombran las filas viejas (idempotente: si ya no queda ninguna, no hace nada). Las barras
-- de acción del cliente guardan las PALABRAS («provocar», «curar»...), que no cambian.
-- Nombres viejos sin tilde -> nuevos (cp1252 con escapes, como spell:name en clases/*.lua).

local RENOMBRES = {
	{ "Provocacion", "Provocaci\243n" },
	{ "Curacion Directa", "Curaci\243n Directa" },
	{ "Regeneracion", "Regeneraci\243n" },
	{ "Raices", "Ra\237ces" },
}

-- 31-oct: los nombres con tilde («R\233quiem») solo se guardan si `player_spells`.`name` es binaria. En VARCHAR utf8
-- (schema.sql de Canary antes del 31-oct) MariaDB rechaza el byte y se deshace TODO el guardado del personaje. Aquí solo
-- se avisa en el log; el arreglo es server/sql/20261031_player_spells_cp1252.sql (idempotente).
local function comprobarColumna()
	local q = db.storeQuery("SELECT `DATA_TYPE` AS `t` FROM information_schema.`COLUMNS` WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = 'player_spells' AND `COLUMN_NAME` = 'name'")
	if not q then
		return
	end
	local tipo = (Result.getString(q, "t") or ""):lower()
	Result.free(q)
	if tipo ~= "varbinary" and tipo ~= "binary" then
		logger.error("[Migraciones] player_spells.name es {}: los hechizos con tilde harán fallar el guardado de quien los aprenda. Aplicar server/sql/20261031_player_spells_cp1252.sql", tipo)
	end
end

local arranque = GlobalEvent("MigracionNombresHechizos")
function arranque.onStartup()
	comprobarColumna()
	for _, r in ipairs(RENOMBRES) do
		local viejo, nuevo = db.escapeString(r[1]), db.escapeString(r[2])
		local q = db.storeQuery(("SELECT COUNT(*) AS `n` FROM `player_spells` WHERE `name` = %s"):format(viejo))
		local n = 0
		if q then
			n = Result.getNumber(q, "n")
			Result.free(q)
		end
		if n > 0 then
			-- quien ya tuviera el nuevo (no debería) se queda con una sola fila
			db.query(("UPDATE IGNORE `player_spells` SET `name` = %s WHERE `name` = %s"):format(nuevo, viejo))
			db.query(("DELETE FROM `player_spells` WHERE `name` = %s"):format(viejo))
			logger.info("[Migraciones] hechizo {} -> {}: {} filas", r[1], r[2], n)
		end
	end
	-- 31-oct: el Cazador ya no tiene la Prisa; quien la compró tiene ahora su Paso del Rastreador (clases/cazador.lua).
	-- Solo las filas de personajes de vocación 3; el Guardián sigue con la Prisa.
	local q = db.storeQuery("SELECT COUNT(*) AS `n` FROM `player_spells` s JOIN `players` p ON p.`id` = s.`player_id` WHERE s.`name` = 'Prisa' AND p.`vocation` = 3")
	local n = 0
	if q then
		n = Result.getNumber(q, "n")
		Result.free(q)
	end
	if n > 0 then
		db.query("UPDATE IGNORE `player_spells` s JOIN `players` p ON p.`id` = s.`player_id` SET s.`name` = 'Paso del Rastreador' WHERE s.`name` = 'Prisa' AND p.`vocation` = 3")
		db.query("DELETE s FROM `player_spells` s JOIN `players` p ON p.`id` = s.`player_id` WHERE s.`name` = 'Prisa' AND p.`vocation` = 3")
		logger.info("[Migraciones] Cazador: Prisa -> Paso del Rastreador: {} filas", n)
	end
	return true
end
arranque:register()
