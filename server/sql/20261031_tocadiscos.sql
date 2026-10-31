-- Tocadiscos (plan Portador de Luz, parte 5). Misma definición que TABLAS en server/scripts/tocadiscos/tocadiscos.lua:
-- el juego las crea al arrancar con Tocadiscos.ACTIVO. El panel (/ot-admin/tocadiscos) solo lee el registro y lo que
-- suena, y escribe la lista negra y las órdenes (el juego las lee cada 5 s).

-- Qué se puso, quién y dónde (poner, cola, parar, siguiente, movido, error NNN, apagado por …).
CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_registro` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `fecha` INT NOT NULL, `player_id` INT NOT NULL, `nombre` VARCHAR(255) NOT NULL DEFAULT '',
	`accion` VARCHAR(40) NOT NULL, `video_id` VARCHAR(16) NOT NULL DEFAULT '', `x` INT NOT NULL, `y` INT NOT NULL, `z` TINYINT NOT NULL,
	`house_id` INT NOT NULL DEFAULT 0, KEY `fecha` (`fecha`), KEY `video` (`video_id`), KEY `jugador` (`player_id`, `fecha`))
	ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Lista negra: un vídeo aquí no se puede poner y deja de sonar en todos los tocadiscos.
CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_bloqueados` (
	`video_id` VARCHAR(16) NOT NULL PRIMARY KEY, `motivo` VARCHAR(255) NOT NULL DEFAULT '', `moderador` VARCHAR(100) NOT NULL DEFAULT '',
	`fecha` INT NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Lo que suena ahora (el juego la vacía al arrancar y la mantiene; el estado de verdad está en memoria).
CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_sonando` (
	`clave` VARCHAR(32) NOT NULL PRIMARY KEY, `x` INT NOT NULL, `y` INT NOT NULL, `z` TINYINT NOT NULL, `house_id` INT NOT NULL,
	`video_id` VARCHAR(16) NOT NULL, `player_id` INT NOT NULL, `nombre` VARCHAR(255) NOT NULL DEFAULT '', `inicio` INT NOT NULL,
	`cola` TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Órdenes del panel: «apagar» (clave = «x^y^z») y «bloqueos» (volver a leer la lista negra ya).
CREATE TABLE IF NOT EXISTS `otmmo_tocadiscos_ordenes` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `accion` VARCHAR(20) NOT NULL, `clave` VARCHAR(32) NOT NULL DEFAULT '',
	`moderador` VARCHAR(100) NOT NULL DEFAULT '', `fecha` INT NOT NULL, `hecho` TINYINT NOT NULL DEFAULT 0, KEY `cola` (`hecho`, `id`))
	ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
