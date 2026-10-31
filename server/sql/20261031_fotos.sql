-- Fotos del juego, marcos en las casas y galería con votos (plan Portador de Luz, parte 4). 31-oct-2026.
-- Las crean al arrancar el servicio de fotos (server/fotos/fotos.py) y el juego con Fotos.ACTIVAS = true
-- (server/scripts/fotos/fotos.lua), con esta misma definición (CREATE TABLE IF NOT EXISTS). Este archivo es la
-- referencia y sirve para crearlas a mano antes.
--
-- estado: 0 pendiente de revisar, 1 aprobada (sale en la web), 2 rechazada (motivo; no se puede colgar),
--         3 borrada (por su autor o por el staff; el servicio borra los archivos)
-- avisado: el juego ya le dijo al autor que se la rechazaron (carta + aviso). discord: 1 = el bot ya la publicó.
-- archivos: 1 mientras los archivos siguen en disco (el servicio los borra de las borradas y de las rechazadas
-- de hace más de 7 días).
CREATE TABLE IF NOT EXISTS `otmmo_fotos` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `clave` CHAR(32) NOT NULL, `player_id` INT NOT NULL, `account_id` INT NOT NULL,
	`titulo` VARCHAR(60) NOT NULL DEFAULT '', `creado` INT NOT NULL, `ancho` SMALLINT NOT NULL DEFAULT 0, `alto` SMALLINT NOT NULL DEFAULT 0,
	`bytes` INT NOT NULL DEFAULT 0, `estado` TINYINT NOT NULL DEFAULT 0, `motivo` VARCHAR(255) NOT NULL DEFAULT '',
	`moderador` VARCHAR(100) NOT NULL DEFAULT '', `moderado` INT NOT NULL DEFAULT 0, `votos` INT NOT NULL DEFAULT 0,
	`avisado` TINYINT NOT NULL DEFAULT 0, `discord` TINYINT NOT NULL DEFAULT 0, `archivos` TINYINT NOT NULL DEFAULT 1,
	UNIQUE KEY `clave` (`clave`), KEY `autor` (`player_id`, `estado`), KEY `cuenta` (`account_id`, `creado`),
	KEY `cola` (`estado`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Un voto por cuenta y foto (la web no deja votar las propias).
CREATE TABLE IF NOT EXISTS `otmmo_fotos_votos` (
	`foto_id` INT NOT NULL, `account_id` INT NOT NULL, `fecha` INT NOT NULL,
	PRIMARY KEY (`foto_id`, `account_id`), KEY `fecha` (`fecha`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Permisos de subida: los da el juego al personaje conectado (opcode 160 «T»), valen una vez y 10 minutos. Se guarda
-- el SHA-256 del permiso, nunca el permiso.
CREATE TABLE IF NOT EXISTS `otmmo_fotos_tokens` (
	`token` CHAR(64) NOT NULL PRIMARY KEY, `player_id` INT NOT NULL, `account_id` INT NOT NULL, `creado` INT NOT NULL,
	`caduca` INT NOT NULL, `usado` TINYINT NOT NULL DEFAULT 0, KEY `caduca` (`caduca`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
