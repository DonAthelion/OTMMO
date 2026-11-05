// Base de datos del juego (la misma de la web): un solo pool para todo el bot y las tablas propias de Discord.
// Sin DB_HOST no hay BD: los módulos que la necesitan lo dicen y el resto del bot sigue.
// Las tablas otmmo_discord_codigos, otmmo_discord_vinculos y otmmo_discord_cronicas las crea TAMBIÉN el juego
// (server/scripts/discord/discord.lua) con la misma definición: quien arranque primero las deja hechas.
const mysql = require('mysql2/promise');
const ajustes = require('./ajustes');

let pool = null;

const TABLAS = [
  // Acciones de moderación (/aviso, /silenciar, /expulsar, /banear); /historial las lee.
  `CREATE TABLE IF NOT EXISTS otmmo_discord_moderacion (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    tipo VARCHAR(16) NOT NULL,
    usuario_id VARCHAR(24) NOT NULL,
    usuario VARCHAR(64) NOT NULL DEFAULT '',
    staff_id VARCHAR(24) NOT NULL,
    staff VARCHAR(64) NOT NULL DEFAULT '',
    motivo VARCHAR(512) NOT NULL DEFAULT '',
    duracion INT NULL,
    dm TINYINT(1) NOT NULL DEFAULT 0,
    fecha INT NOT NULL,
    KEY usuario_id (usuario_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Sorteos y grupos con botones: su estado vive aquí para sobrevivir a un reinicio del bot.
  `CREATE TABLE IF NOT EXISTS otmmo_discord_eventos (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    tipo VARCHAR(16) NOT NULL,
    canal_id VARCHAR(24) NOT NULL DEFAULT '',
    mensaje_id VARCHAR(24) NOT NULL DEFAULT '',
    autor_id VARCHAR(24) NOT NULL DEFAULT '',
    datos MEDIUMTEXT NOT NULL,
    cierra INT NOT NULL,
    cerrado TINYINT(1) NOT NULL DEFAULT 0,
    KEY abiertos (cerrado, cierra)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Valores sueltos del bot (récord de jugadores, id del mensaje de estado...).
  `CREATE TABLE IF NOT EXISTS otmmo_discord_kv (
    clave VARCHAR(64) NOT NULL PRIMARY KEY,
    valor TEXT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // /vincular: código de un solo uso. El juego lo consume con «!discord CÓDIGO».
  `CREATE TABLE IF NOT EXISTS otmmo_discord_codigos (
    codigo VARCHAR(12) NOT NULL PRIMARY KEY,
    discord_id VARCHAR(24) NOT NULL,
    expira INT NOT NULL,
    KEY discord_id (discord_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Acceso cerrado (server/scripts/acceso.lua): quién puede entrar al mundo. origen «panel» (alta a mano en /ot-admin)
  // o «rol» (lo mantiene juego.js con el rol Tester: alta al tenerlo, baja al perderlo).
  `CREATE TABLE IF NOT EXISTS otmmo_testers (
    discord_id VARCHAR(24) NOT NULL PRIMARY KEY,
    origen VARCHAR(8) NOT NULL DEFAULT 'panel',
    nombre VARCHAR(64) NOT NULL DEFAULT '',
    alta INT NOT NULL DEFAULT 0
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Cuenta del juego ↔ usuario de Discord (una y una). La escribe el juego; /desvincular la borra.
  `CREATE TABLE IF NOT EXISTS otmmo_discord_vinculos (
    account_id INT NOT NULL PRIMARY KEY,
    discord_id VARCHAR(24) NOT NULL,
    fecha INT NOT NULL,
    UNIQUE KEY discord_id (discord_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Cola de crónicas: el juego escribe (nivel 100, jefe de mundo, dungeon completada) y el bot la lee y marca enviado.
  `CREATE TABLE IF NOT EXISTS otmmo_discord_cronicas (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    tipo VARCHAR(16) NOT NULL,
    clave VARCHAR(64) NOT NULL,
    nombre VARCHAR(100) NOT NULL DEFAULT '',
    jugadores VARCHAR(255) NOT NULL DEFAULT '',
    fecha INT NOT NULL,
    enviado TINYINT(1) NOT NULL DEFAULT 0,
    KEY pendientes (enviado, id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Portador de Luz: registro de pagos y canjes y códigos de canje. Misma definición en server/sql/20261031_portador.sql
  // y server/cuentas/cuentas.py (quien arranque primero las crea).
  `CREATE TABLE IF NOT EXISTS otmmo_portador (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, account_id INT NULL, origen VARCHAR(12) NOT NULL,
    referencia VARCHAR(100) NOT NULL, dias INT NOT NULL, fecha INT NOT NULL, detalle VARCHAR(255) NOT NULL DEFAULT '',
    UNIQUE KEY origen_ref (origen, referencia), KEY account_id (account_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  `CREATE TABLE IF NOT EXISTS otmmo_portador_codigos (
    codigo VARCHAR(20) NOT NULL PRIMARY KEY, dias INT NOT NULL, creado INT NOT NULL, caduca INT NOT NULL,
    origen VARCHAR(12) NOT NULL, referencia VARCHAR(100) NOT NULL DEFAULT '', nota VARCHAR(255) NOT NULL DEFAULT '',
    avisado TINYINT(1) NOT NULL DEFAULT 0, canjeado_por INT NULL, canjeado_en INT NULL,
    KEY pendientes (canjeado_por, caduca)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // Cola de anuncios del servidor para #avisos: la escribe el juego (server/scripts/anuncios.lua, mismo DDL) al emitir
  // un anuncio (los repetibles, solo la primera vez); el bot la lee y marca enviado (1) o descartado (2).
  `CREATE TABLE IF NOT EXISTS otmmo_discord_anuncios (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, anuncio_id INT NOT NULL, tipo VARCHAR(16) NOT NULL,
    titulo VARCHAR(80) NOT NULL, texto VARCHAR(320) NOT NULL DEFAULT '', por VARCHAR(100) NOT NULL DEFAULT '',
    destino VARCHAR(100) NOT NULL DEFAULT '', repite VARCHAR(100) NOT NULL DEFAULT '', fin INT NOT NULL DEFAULT 0,
    fecha INT NOT NULL, enviado TINYINT(1) NOT NULL DEFAULT 0, KEY pendientes (enviado, id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
  // «Primeros» ya anunciados (o que ya existían al encender las crónicas): nivel100:<clase>, dungeon:<id>.
  `CREATE TABLE IF NOT EXISTS otmmo_discord_primeros (
    clave VARCHAR(80) NOT NULL PRIMARY KEY,
    fecha INT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
];

async function abrir() {
  if (pool) return pool;
  if (!process.env.DB_HOST) return null;
  for (const k of ['DB_USER', 'DB_PASSWORD', 'DB_NAME']) if (!process.env[k]) throw new Error(`Falta ${k}`);
  const p = mysql.createPool({
    host: process.env.DB_HOST, port: Number(process.env.DB_PORT || 3306), user: process.env.DB_USER,
    password: process.env.DB_PASSWORD, database: process.env.DB_NAME, charset: 'utf8mb4', connectionLimit: 3,
  });
  for (const t of TABLAS) await p.query(t);
  pool = p;
  return pool;
}

// Personajes públicos: el filtro de la web (web/portada/plugin/otmmo/lib.php, otmmo_filtro_publico). Lo usa /jugador,
// igual que la ficha de personaje de la web.
const filtroPublico = (a = 'p') => `\`${a}\`.group_id = 1 AND \`${a}\`.account_id <> 1 AND \`${a}\`.deletion = 0 AND \`${a}\`.hide = 0`;

// Además, fuera los personajes de prueba (otmmo_filtro_clasificacion), con la lista de ajustes.js, que copia la de
// web/portada/config.portada.php. Lo usan las crónicas.
function filtroClasificacion(a = 'p') {
  let sql = filtroPublico(a);
  for (const patron of ajustes.EXCLUIR_PATRONES) {
    const like = patron.replace(/[\\%_]/g, (c) => '\\' + c).replace(/\*/g, '%');
    sql += ` AND \`${a}\`.name NOT LIKE ${mysql.escape(like)}`;
  }
  if (ajustes.EXCLUIR_NOMBRES.length) sql += ` AND \`${a}\`.name NOT IN (${ajustes.EXCLUIR_NOMBRES.map((n) => mysql.escape(n)).join(', ')})`;
  return sql;
}

async function kv(bd, clave, valor) {
  if (valor === undefined) {
    const [f] = await bd.query('SELECT valor FROM otmmo_discord_kv WHERE clave = ?', [clave]);
    return f[0]?.valor ?? null;
  }
  await bd.query('REPLACE INTO otmmo_discord_kv (clave, valor) VALUES (?, ?)', [clave, String(valor)]);
  return valor;
}

module.exports = { abrir, filtroPublico, filtroClasificacion, kv, TABLAS };
