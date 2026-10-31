import { leer, escribir } from "./db";
import { ErrorJuego } from "./juego";

// Tocadiscos de las casas (plan Portador de Luz, parte 5). Tablas de server/scripts/tocadiscos/tocadiscos.lua
// (server/sql/20261031_tocadiscos.sql): el juego escribe el registro y lo que suena; aquí se lee, y se escriben la lista
// negra y las órdenes (el juego las lee cada 5 s: apagar un tocadiscos, volver a leer la lista negra).

export type Sonando = { clave: string; x: number; y: number; z: number; house_id: number; casa: string | null; video_id: string; player_id: number; nombre: string; inicio: number; cola: number };
export type Registro = { id: number; fecha: number; player_id: number; nombre: string; accion: string; video_id: string; x: number; y: number; z: number; house_id: number; casa: string | null };
export type Bloqueo = { video_id: string; motivo: string; moderador: string; fecha: number };

const VID = /^[A-Za-z0-9_-]{11}$/;
const HOSTS = new Set(["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be", "www.youtu.be"]);

/** El id de 11 caracteres de un enlace de YouTube (o el id suelto). Mismas reglas que T.idDeEnlace del juego. */
export function idDeVideo(s: string): string | null {
  const t = s.trim();
  if (VID.test(t)) return t;
  try {
    const u = new URL(/^https?:\/\//i.test(t) ? t : `https://${t}`);
    if (!HOSTS.has(u.hostname.toLowerCase())) return null;
    const id = u.hostname.toLowerCase().endsWith("youtu.be")
      ? u.pathname.split("/")[1]
      : u.pathname === "/watch"
        ? u.searchParams.get("v")
        : u.pathname.match(/^\/(?:shorts|embed|live)\/([^/]+)/)?.[1];
    return id && VID.test(id) ? id : null;
  } catch {
    return null;
  }
}

export async function hayTocadiscos(): Promise<boolean> {
  try {
    await leer("SELECT 1 FROM otmmo_tocadiscos_registro LIMIT 1");
    return true;
  } catch {
    return false;
  }
}

export async function sonando(): Promise<Sonando[]> {
  return leer<Sonando>(
    "SELECT s.*, h.name AS casa FROM otmmo_tocadiscos_sonando s LEFT JOIN houses h ON h.id = s.house_id ORDER BY s.inicio DESC",
  );
}

export async function registro(video?: string, limite = 100): Promise<Registro[]> {
  const filtro = video ? "WHERE r.video_id = ?" : "";
  return leer<Registro>(
    `SELECT r.*, h.name AS casa FROM otmmo_tocadiscos_registro r LEFT JOIN houses h ON h.id = r.house_id ${filtro}
     ORDER BY r.id DESC LIMIT ${Math.max(1, Math.min(500, limite))}`,
    video ? [video] : [],
  );
}

export async function bloqueados(): Promise<Bloqueo[]> {
  return leer<Bloqueo>("SELECT * FROM otmmo_tocadiscos_bloqueados ORDER BY fecha DESC");
}

/** Título de YouTube (oEmbed, sin clave). null si no hay red o el vídeo no existe. Caché de 1 h en memoria. */
const titulos = new Map<string, { t: string | null; hasta: number }>();
export async function titulo(id: string): Promise<string | null> {
  const c = titulos.get(id);
  if (c && c.hasta > Date.now()) return c.t;
  let t: string | null = null;
  try {
    const r = await fetch(`https://www.youtube.com/oembed?format=json&url=${encodeURIComponent(`https://www.youtube.com/watch?v=${id}`)}`, {
      signal: AbortSignal.timeout(3000),
    });
    if (r.ok) t = String(((await r.json()) as { title?: string }).title || "") || null;
  } catch {
    t = null;
  }
  titulos.set(id, { t, hasta: Date.now() + 3600_000 });
  return t;
}

export type Accion = "apagar" | "bloquear" | "desbloquear";

export async function actuar(accion: Accion, dato: string, motivo: string, quien: string): Promise<string> {
  const ahora = Math.floor(Date.now() / 1000);
  if (accion === "apagar") {
    if (!/^\d{1,5}\^\d{1,5}\^\d{1,2}$/.test(dato)) throw new ErrorJuego("Tocadiscos no válido", 400);
    await escribir("INSERT INTO otmmo_tocadiscos_ordenes (accion, clave, moderador, fecha) VALUES ('apagar', ?, ?, ?)", [dato, quien.slice(0, 100), ahora]);
    return `apagar ${dato.replace(/\^/g, ",")}`;
  }
  const id = idDeVideo(dato);
  if (!id) throw new ErrorJuego("Pega un enlace de youtube.com o youtu.be, o el id de 11 caracteres", 400);
  if (accion === "bloquear") {
    await escribir("REPLACE INTO otmmo_tocadiscos_bloqueados (video_id, motivo, moderador, fecha) VALUES (?, ?, ?, ?)", [
      id,
      motivo.trim().replace(/\s+/g, " ").slice(0, 255),
      quien.slice(0, 100),
      ahora,
    ]);
  } else {
    await escribir("DELETE FROM otmmo_tocadiscos_bloqueados WHERE video_id = ?", [id]);
  }
  // el juego vuelve a leer la lista negra en ≤ 5 s (y para lo que suene con ese vídeo)
  await escribir("INSERT INTO otmmo_tocadiscos_ordenes (accion, moderador, fecha) VALUES ('bloqueos', ?, ?)", [quien.slice(0, 100), ahora]);
  return `${accion} ${id}`;
}
