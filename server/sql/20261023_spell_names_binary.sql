-- Spell names are engine identifiers in client cp1252, not database UTF-8 text.
-- Preserve their bytes on save/load; UTF-8 VARCHAR rejected Floracion's accented byte
-- and rolled back the entire player save transaction.
ALTER TABLE player_spells MODIFY name VARBINARY(255) NOT NULL;
