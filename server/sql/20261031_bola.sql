-- Bola de cristal (server/scripts/bola_cristal/bola_cristal.lua): lista de permitidos de cada personaje que transmite.
-- La crea también el script al arrancar con BolaCristal.ACTIVO = true (misma definición).
CREATE TABLE IF NOT EXISTS `otmmo_bola_permitidos` (
	`caster_id` INT NOT NULL, `permitido_id` INT NOT NULL, `fecha` INT NOT NULL DEFAULT 0,
	PRIMARY KEY (`caster_id`, `permitido_id`), KEY `permitido` (`permitido_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
