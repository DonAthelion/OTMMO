-- Razas jugables (25-oct): raza del personaje en una columna propia. Los personajes que ya existen quedan humanos.
-- Valores: 'humano', 'orco', 'elfo', 'enano' (server/scripts/razas/razas.lua y server/cuentas/cuentas.py).
-- Aplicar UNA vez, antes de desplegar la creación de personaje nueva (cuentas.py ya escribe la columna):
--
--   docker exec -i <contenedor-db> mariadb -u<usuario> -p <base> < server/sql/20261025_players_race.sql
--
-- Se puede aplicar con el servidor en marcha (ALTER instantáneo en MariaDB 11 al añadir una columna al final).
ALTER TABLE players ADD COLUMN IF NOT EXISTS race VARCHAR(16) NOT NULL DEFAULT 'humano';
