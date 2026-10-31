-- Casas de alquiler y subastas (server/scripts/casas/casas.lua, web plugin/otmmo/casas*.php). 31-oct-2026.
-- Las crea el juego al arrancar con Casas.ACTIVAS = true (CREATE TABLE IF NOT EXISTS, misma definición); este archivo
-- es la referencia y sirve para crearlas a mano antes. El catálogo (filas de otmmo_casas) lo escribe el juego desde
-- Casas.LISTA en cada arranque.
CREATE TABLE IF NOT EXISTS `otmmo_casas` (
	`id` INT NOT NULL PRIMARY KEY, `nombre` VARCHAR(100) NOT NULL, `ciudad` VARCHAR(40) NOT NULL, `barrio` VARCHAR(60) NOT NULL DEFAULT '',
	`tamano` INT NOT NULL DEFAULT 0, `alquiler` INT NOT NULL DEFAULT 0, `solo_portador` TINYINT(1) NOT NULL DEFAULT 0,
	`abierta` TINYINT(1) NOT NULL DEFAULT 1, `orden` INT NOT NULL DEFAULT 0, `entrada` VARCHAR(20) NOT NULL DEFAULT '',
	`dueno` INT NOT NULL DEFAULT 0, `dueno_desde` INT NOT NULL DEFAULT 0, `pagado_hasta` INT NOT NULL DEFAULT 0,
	`impago_desde` INT NOT NULL DEFAULT 0, `ultimo_aviso` INT NOT NULL DEFAULT 0, `portador_margen` INT NOT NULL DEFAULT 0,
	`actualizado` INT NOT NULL DEFAULT 0, KEY `dueno` (`dueno`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS `otmmo_casas_subastas` (
	`casa_id` INT NOT NULL PRIMARY KEY, `inicio` INT NOT NULL, `fin` INT NOT NULL, `puja` INT NOT NULL,
	`pujador` INT NOT NULL, `pujador_cuenta` INT NOT NULL, `pujador_nombre` VARCHAR(255) NOT NULL, `pujas` INT NOT NULL DEFAULT 1,
	KEY `pujador_cuenta` (`pujador_cuenta`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- estado: 0 pendiente (cola), 1 va ganando, 2 rechazada (motivo), 3 superada/anulada (oro devuelto), 4 ganadora
CREATE TABLE IF NOT EXISTS `otmmo_casas_pujas` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `casa_id` INT NOT NULL, `player_id` INT NOT NULL, `account_id` INT NOT NULL,
	`cantidad` INT NOT NULL, `creado` INT NOT NULL, `estado` TINYINT NOT NULL DEFAULT 0, `motivo` VARCHAR(160) NOT NULL DEFAULT '',
	`procesado` INT NOT NULL DEFAULT 0, `origen` VARCHAR(8) NOT NULL DEFAULT 'web',
	KEY `cola` (`estado`, `id`), KEY `casa` (`casa_id`, `id`), KEY `cuenta` (`account_id`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS `otmmo_casas_historial` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `casa_id` INT NOT NULL, `tipo` VARCHAR(16) NOT NULL, `player_id` INT NOT NULL DEFAULT 0,
	`cantidad` INT NOT NULL DEFAULT 0, `fecha` INT NOT NULL, `detalle` VARCHAR(255) NOT NULL DEFAULT '',
	KEY `casa` (`casa_id`, `id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Restos del mapa viejo (sedes de gremio 101-108, ya no están en otmmo-house.xml): opcional, Canary los ignora.
-- DELETE FROM `houses` WHERE `id` BETWEEN 101 AND 108 AND `owner` = 0;
