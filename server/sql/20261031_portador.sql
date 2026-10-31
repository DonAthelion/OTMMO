-- Portador de Luz (31-oct, vault OT-MMO/premium/plan-portador-y-casas.md). La FUENTE DE VERDAD del estado es
-- accounts.lastday de Canary (fin del tiempo «premium» nativo, en segundos UNIX); premdays se recalcula a partir de él.
-- Estas tablas solo auditan y evitan duplicados. Las crean también quienes las escriben (CREATE IF NOT EXISTS con la
-- MISMA definición): server/cuentas/cuentas.py (Ko-fi), tools/bot/bd.js (Patreon, staff) y server/scripts/portador
-- (contador del bono). Aplicarla a mano no hace daño:
--
--   docker exec -i <contenedor-db> sh -c 'mariadb -uotmmo -p"$MARIADB_PASSWORD" otmmo' < server/sql/20261031_portador.sql

-- Registro de cada pago, canje o ajuste. UNIQUE (origen, referencia): el mismo pago no suma dos veces.
--   origen: kofi (referencia = kofi_transaction_id), patreon (discord_id:AAAAMMDD), codigo (el código), staff (id del
--   mensaje de Discord). account_id NULL = pago de Ko-fi sin cuenta: se generó un código (detalle lo dice).
--   dias: lo sumado (negativo si el staff quita; 0 si no sumó nada y hay que revisarlo).
CREATE TABLE IF NOT EXISTS otmmo_portador (
  id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  account_id INT NULL,
  origen VARCHAR(12) NOT NULL,
  referencia VARCHAR(100) NOT NULL,
  dias INT NOT NULL,
  fecha INT NOT NULL,
  detalle VARCHAR(255) NOT NULL DEFAULT '',
  UNIQUE KEY origen_ref (origen, referencia),
  KEY account_id (account_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Códigos de canje (un solo uso, con caducidad). origen: kofi (pago sin cuenta) o staff (/portador codigo).
-- avisado: el bot ya avisó al staff en #registro-bot de que hay que mandarlo (solo los de Ko-fi).
CREATE TABLE IF NOT EXISTS otmmo_portador_codigos (
  codigo VARCHAR(20) NOT NULL PRIMARY KEY,
  dias INT NOT NULL,
  creado INT NOT NULL,
  caduca INT NOT NULL,
  origen VARCHAR(12) NOT NULL,
  referencia VARCHAR(100) NOT NULL DEFAULT '',
  nota VARCHAR(255) NOT NULL DEFAULT '',
  avisado TINYINT(1) NOT NULL DEFAULT 0,
  canjeado_por INT NULL,
  canjeado_en INT NULL,
  KEY pendientes (canjeado_por, caduca)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Intentos fallidos de canje en la web (límite contra la fuerza bruta).
CREATE TABLE IF NOT EXISTS otmmo_portador_intentos (
  id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  account_id INT NOT NULL,
  ip VARCHAR(45) NOT NULL DEFAULT '',
  fecha INT NOT NULL,
  KEY account_id (account_id, fecha),
  KEY ip (ip, fecha)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bono de experiencia: segundos jugados en el «día» actual (dia = instante UNIX del último reinicio diario).
CREATE TABLE IF NOT EXISTS otmmo_portador_bono (
  account_id INT NOT NULL PRIMARY KEY,
  dia INT NOT NULL,
  segundos INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Cuentas con días puestos a mano SOLO en premdays (lastday = 0): Canary no las ve como premium (isPremium mira
-- lastday) y Portador de Luz las trata igual por compatibilidad. Esto las pasa a lastday para que haya una sola fuente.
-- (31-oct: solo la cuenta 6, 3650 días.) Revisar antes con:
--   SELECT id, premdays, lastday FROM accounts WHERE premdays > 0 AND lastday = 0;
UPDATE accounts SET lastday = UNIX_TIMESTAMP() + premdays * 86400 WHERE premdays > 0 AND lastday = 0;
