#!/bin/bash
# Crea 2 cuentas de prueba (dev1, dev2) con un personaje cada una, en Montag (town 1 de canary.otbm).
# La contraseña sale de DEV_PASSWORD en deploy/.env; nunca se versiona.
# Idempotente: si ya existen, no hace nada.
# ponytail: SHA1 sin sal porque es lo único que acepta login-server 1.1.4 (ver DECISIONS.md, deuda D-SEC-1).
set -euo pipefail
cd "$(dirname "$0")/../deploy"
set -a; . ./.env; set +a

docker compose --env-file .env exec -T db mariadb -uotmmo -p"$DB_PASSWORD" otmmo <<SQL
-- schema.sql de Canary trae la cuenta admin 'god' con contraseña conocida: la bloqueamos con una aleatoria.
UPDATE accounts SET password = SHA1(UUID()) WHERE name = 'god' AND password <> '';
INSERT IGNORE INTO accounts (name, email, password, type) VALUES
  ('dev1', 'dev1@local', SHA1('$DEV_PASSWORD'), 1),
  ('dev2', 'dev2@local', SHA1('$DEV_PASSWORD'), 1);
INSERT IGNORE INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience,
  looktype, lookhead, lookbody, looklegs, lookfeet, mana, manamax, town_id, conditions, cap, sex)
SELECT v.name, 1, a.id, 8, 0, 185, 185, 4200, v.looktype, 78, 106, 116, 95, 40, 40, 1, '', 470, v.sex
FROM (SELECT 'Prueba Uno' name, 'dev1' acc, 128 looktype, 1 sex UNION ALL SELECT 'Prueba Dos', 'dev2', 136, 0) v
JOIN accounts a ON a.name = v.acc;
SELECT a.name AS cuenta, p.name AS personaje, p.town_id FROM accounts a JOIN players p ON p.account_id = a.id WHERE a.name LIKE 'dev%';
SQL
