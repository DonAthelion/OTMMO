import { leer, escribir, transaccion } from "./db";
import { estadoJuego } from "./estado";

export const VOCACIONES: Record<number, string> = { 0: "Sin clase", 1: "Hechicero", 2: "Druida", 3: "Cazador", 4: "Guardián", 11: "Brujo", 12: "Bardo", 13: "Gunslinger" }; // server/xml/vocations.xml
export const GRUPOS: Record<number, string> = { 1: "Jugador", 2: "Tutor", 3: "Tutor sénior", 4: "Gamemaster", 5: "Community manager", 6: "Dios" };
export const TEMPLO_VIGILIA = { x: 1512, y: 1397, z: 7 }; // towns.id = 1 (Vigilia; templo nuevo de rehacer_vigilia.mts)

export type Personaje = {
  id: number;
  name: string;
  account_id: number;
  cuenta: string;
  group_id: number;
  level: number;
  vocation: number;
  health: number;
  healthmax: number;
  mana: number;
  manamax: number;
  town_id: number;
  posx: number;
  posy: number;
  posz: number;
  lastlogin: number;
  lastlogout: number;
  onlinetime: number;
  deletion: number;
  balance: number;
  en_tabla_online: number;
};

const COLS_PJ = `p.id, p.name, p.account_id, a.name AS cuenta, p.group_id, p.level, p.vocation, p.health, p.healthmax,
  p.mana, p.manamax, p.town_id, p.posx, p.posy, p.posz, p.lastlogin, p.lastlogout, p.onlinetime, p.deletion, p.balance,
  (p.id IN (SELECT player_id FROM players_online)) AS en_tabla_online`;

/** Conectados según el protocolo de estado (fiable). null si el estado no responde. */
export async function nombresConectados(fresco = false): Promise<Set<string> | null> {
  const e = await estadoJuego({ fresco });
  return e.ok ? new Set(e.jugadores.map((j) => j.nombre.toLowerCase())) : null;
}

export async function buscarPersonajes(q: string): Promise<Personaje[]> {
  const like = `%${q.replace(/[\\%_]/g, (c) => "\\" + c)}%`;
  return leer<Personaje>(
    `SELECT ${COLS_PJ} FROM players p LEFT JOIN accounts a ON a.id = p.account_id
     WHERE p.name LIKE ? OR a.name LIKE ? ORDER BY p.lastlogin DESC, p.name LIMIT 100`,
    [like, like],
  );
}

export async function personaje(id: number): Promise<Personaje | null> {
  const r = await leer<Personaje>(
    `SELECT ${COLS_PJ} FROM players p LEFT JOIN accounts a ON a.id = p.account_id WHERE p.id = ?`,
    [id],
  );
  return r[0] || null;
}

export async function resumenDb() {
  const [c] = await leer<{ personajes: number; cuentas: number; tabla_online: number; baneos: number; historial: number }>(
    `SELECT (SELECT COUNT(*) FROM players) AS personajes, (SELECT COUNT(*) FROM accounts) AS cuentas,
            (SELECT COUNT(*) FROM players_online) AS tabla_online, (SELECT COUNT(*) FROM account_bans) AS baneos,
            (SELECT COUNT(*) FROM account_ban_history) AS historial`,
  );
  const tabla = await leer<{ name: string; level: number }>(
    "SELECT p.name, p.level FROM players_online o JOIN players p ON p.id = o.player_id ORDER BY p.name",
  );
  const recientes = await leer<{ id: number; name: string; level: number; lastlogin: number; lastlogout: number }>(
    "SELECT id, name, level, lastlogin, lastlogout FROM players ORDER BY GREATEST(lastlogin, lastlogout) DESC LIMIT 8",
  );
  return { ...c, tabla, recientes };
}

export class ErrorJuego extends Error {
  constructor(msg: string, public status = 409) {
    super(msg);
  }
}

/**
 * Mueve un personaje DESCONECTADO al templo de Vigilia. Si está conectado se niega: Canary guarda la posición en
 * memoria al cerrar sesión y pisaría el cambio. Se pregunta al protocolo de estado justo antes (consulta fresca).
 */
export async function moverAlTemplo(id: number) {
  const pj = await personaje(id);
  if (!pj) throw new ErrorJuego("No existe ese personaje", 404);
  const conectados = await nombresConectados(true);
  if (!conectados) throw new ErrorJuego("El servidor no responde al protocolo de estado: no se puede comprobar si está conectado", 503);
  if (conectados.has(pj.name.toLowerCase()))
    throw new ErrorJuego(`${pj.name} está conectado. Canary sobrescribe la posición al cerrar sesión: pídele que salga y vuelve a intentarlo.`);
  const antes = { x: pj.posx, y: pj.posy, z: pj.posz };
  await transaccion(async (c) => {
    await c.query("UPDATE players SET posx = ?, posy = ?, posz = ? WHERE id = ?", [
      TEMPLO_VIGILIA.x,
      TEMPLO_VIGILIA.y,
      TEMPLO_VIGILIA.z,
      id,
    ]);
  });
  return { pj, antes, despues: TEMPLO_VIGILIA };
}

// ---------- Admin del juego (Admin Panel del cliente) ----------
// Marca propia, aparte del grupo: el personaje sigue jugando normal (un grupo Gamemaster no pelea ni gana experiencia).
// La lee server/scripts/admin.lua al pedirla el cliente (al entrar), así que rige desde su próxima entrada. Mismo DDL
// que crea el script del servidor.
let tablaAdmins = false;
async function asegurarTablaAdmins() {
  if (tablaAdmins) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_admins (
    player_id INT NOT NULL PRIMARY KEY, desde INT NOT NULL, por VARCHAR(64) NOT NULL DEFAULT '')`);
  tablaAdmins = true;
}

export async function esAdminJuego(id: number) {
  await asegurarTablaAdmins();
  return (await leer<{ player_id: number }>("SELECT player_id FROM otmmo_admins WHERE player_id = ?", [id])).length > 0;
}

export async function fijarAdminJuego(id: number, si: boolean, por: string) {
  const pj = await personaje(id);
  if (!pj) throw new ErrorJuego("No existe ese personaje", 404);
  await asegurarTablaAdmins();
  if (si)
    await escribir("INSERT INTO otmmo_admins (player_id, desde, por) VALUES (?, UNIX_TIMESTAMP(), ?) ON DUPLICATE KEY UPDATE por = por", [id, por.slice(0, 64)]);
  else await escribir("DELETE FROM otmmo_admins WHERE player_id = ?", [id]);
  return pj;
}

// ---------- Cuentas y baneos (tablas reales de Canary: account_bans / account_ban_history) ----------

export type Cuenta = { id: number; name: string; email: string; type: number; creation: number; premdays: number; personajes: string | null };

export async function buscarCuentas(q: string): Promise<Cuenta[]> {
  const like = `%${q.replace(/[\\%_]/g, (c) => "\\" + c)}%`;
  return leer<Cuenta>(
    `SELECT a.id, a.name, a.email, a.type, a.creation, a.premdays,
            (SELECT GROUP_CONCAT(name ORDER BY name SEPARATOR ', ') FROM players WHERE account_id = a.id) AS personajes
     FROM accounts a
     WHERE a.name LIKE ? OR a.email LIKE ? OR a.id IN (SELECT account_id FROM players WHERE name LIKE ?)
     ORDER BY a.id LIMIT 100`,
    [like, like, like],
  );
}

export async function cuenta(id: number) {
  const [a] = await leer<Cuenta>(
    "SELECT id, name, email, type, creation, premdays, NULL AS personajes FROM accounts WHERE id = ?",
    [id],
  );
  if (!a) return null;
  const pjs = await leer<{ id: number; name: string; level: number; vocation: number; lastlogin: number }>(
    "SELECT id, name, level, vocation, lastlogin FROM players WHERE account_id = ? ORDER BY name",
    [id],
  );
  const [ban] = await baneosActivos(id);
  const historial = await historialBaneos(id);
  return { ...a, pjs, ban: ban || null, historial };
}

export type Baneo = {
  account_id: number;
  cuenta: string;
  personajes: string | null;
  reason: string;
  banned_at: number;
  expires_at: number;
  banned_by: number;
  baneado_por: string | null;
};

export async function baneosActivos(cuentaId?: number): Promise<Baneo[]> {
  return leer<Baneo>(
    `SELECT b.account_id, a.name AS cuenta,
            (SELECT GROUP_CONCAT(name ORDER BY name SEPARATOR ', ') FROM players WHERE account_id = b.account_id) AS personajes,
            b.reason, b.banned_at, b.expires_at, b.banned_by, p.name AS baneado_por
     FROM account_bans b JOIN accounts a ON a.id = b.account_id LEFT JOIN players p ON p.id = b.banned_by
     ${cuentaId ? "WHERE b.account_id = ?" : ""} ORDER BY b.banned_at DESC`,
    cuentaId ? [cuentaId] : [],
  );
}

export type BaneoHistorial = Omit<Baneo, "expires_at"> & { id: number; expired_at: number };

export async function historialBaneos(cuentaId?: number, limite = 100): Promise<BaneoHistorial[]> {
  return leer<BaneoHistorial>(
    `SELECT h.id, h.account_id, a.name AS cuenta, NULL AS personajes, h.reason, h.banned_at, h.expired_at, h.banned_by,
            p.name AS baneado_por
     FROM account_ban_history h JOIN accounts a ON a.id = h.account_id LEFT JOIN players p ON p.id = h.banned_by
     ${cuentaId ? "WHERE h.account_id = ?" : ""} ORDER BY h.id DESC LIMIT ?`,
    cuentaId ? [cuentaId, limite] : [limite],
  );
}

/** account_bans.banned_by es FK a players.id: Canary exige un personaje como autor. */
async function autorDelBaneo(): Promise<number> {
  const fijo = Number(process.env.PANEL_BAN_PLAYER_ID || 0);
  if (fijo) return fijo;
  const [p] = await leer<{ id: number }>("SELECT id FROM players ORDER BY group_id DESC, id ASC LIMIT 1");
  if (!p) throw new ErrorJuego("No hay ningún personaje que figure como autor del baneo (PANEL_BAN_PLAYER_ID)");
  return p.id;
}

export async function banear(cuentaId: number, motivo: string, horas: number) {
  motivo = motivo.trim();
  if (!motivo) throw new ErrorJuego("Falta el motivo", 400);
  if (motivo.length > 255) throw new ErrorJuego("El motivo no puede pasar de 255 caracteres", 400);
  if (!Number.isFinite(horas) || horas < 0 || horas > 24 * 3650) throw new ErrorJuego("Duración no válida", 400);
  const por = await autorDelBaneo();
  const ahora = Math.floor(Date.now() / 1000);
  const expira = horas === 0 ? 0 : ahora + Math.round(horas * 3600);
  return transaccion(async (c) => {
    const [a] = (await c.query("SELECT id, name FROM accounts WHERE id = ? FOR UPDATE", [cuentaId]))[0] as { id: number; name: string }[];
    if (!a) throw new ErrorJuego("No existe esa cuenta", 404);
    const [ya] = (await c.query("SELECT account_id FROM account_bans WHERE account_id = ?", [cuentaId]))[0] as unknown[];
    if (ya) throw new ErrorJuego("La cuenta ya tiene un baneo activo: levántalo antes de poner otro");
    await c.query(
      "INSERT INTO account_bans (account_id, reason, banned_at, expires_at, banned_by) VALUES (?, ?, ?, ?, ?)",
      [cuentaId, motivo, ahora, expira, por],
    );
    return { cuenta: a.name, banned_at: ahora, expires_at: expira, banned_by: por };
  });
}

/** Igual que hace Canary al caducar (IOBan::isAccountBanned): pasa el baneo a account_ban_history y lo borra. */
export async function levantar(cuentaId: number) {
  return transaccion(async (c) => {
    const [b] = (await c.query("SELECT * FROM account_bans WHERE account_id = ? FOR UPDATE", [cuentaId]))[0] as {
      reason: string;
      banned_at: number;
      expires_at: number;
      banned_by: number;
    }[];
    if (!b) throw new ErrorJuego("Esa cuenta no tiene baneo activo", 404);
    const ahora = Math.floor(Date.now() / 1000);
    await c.query(
      "INSERT INTO account_ban_history (account_id, reason, banned_at, expired_at, banned_by) VALUES (?, ?, ?, ?, ?)",
      [cuentaId, b.reason, b.banned_at, ahora, b.banned_by],
    );
    await c.query("DELETE FROM account_bans WHERE account_id = ?", [cuentaId]);
    return { ...b, expired_at: ahora };
  });
}
