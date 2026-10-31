import { readFile } from "node:fs/promises";
import path from "node:path";
import { leer, escribir } from "./db";
import { ErrorJuego } from "./juego";

// Fotos del juego (plan Portador de Luz, parte 4). La tabla otmmo_fotos la escribe el servicio de fotos (server/fotos) al
// subirlas; aquí solo se modera: aprobar, rechazar con motivo o borrar. El juego (server/scripts/fotos/fotos.lua) avisa al
// autor (avisado = 0) y el bot publica las aprobadas en #capturas (cola otmmo_discord_cronicas, tipo «foto»).
// Las imágenes se leen del volumen del servicio montado en solo lectura (FOTOS_DIR, /fotos en el contenedor).

export const ESTADOS = { 0: "Pendiente", 1: "Aprobada", 2: "Rechazada", 3: "Borrada" } as const;
export type Estado = keyof typeof ESTADOS;

export type Foto = {
  id: number;
  clave: string;
  titulo: string;
  creado: number;
  ancho: number;
  alto: number;
  bytes: number;
  estado: Estado;
  motivo: string;
  moderador: string;
  moderado: number;
  votos: number;
  player_id: number;
  autor: string;
  account_id: number;
  cuenta: string;
  vivas_autor: number;
  rechazadas_autor: number;
};

export const MOTIVOS = [
  "Sale el nombre o la cara de otra persona fuera del juego",
  "Texto o gesto ofensivo en la foto o el título",
  "No es una foto del juego",
  "Repetida o casi igual a otra",
  "Muestra un fallo o algo que no se debe enseñar",
];

/** ¿Existe la tabla? (la crea el servicio de fotos al arrancar o el juego con Fotos.ACTIVAS) */
export async function hayFotos(): Promise<boolean> {
  try {
    await leer("SELECT 1 FROM otmmo_fotos LIMIT 1");
    return true;
  } catch {
    return false;
  }
}

export async function cuentas(): Promise<Record<Estado, number>> {
  const filas = await leer<{ estado: Estado; n: number }>("SELECT estado, COUNT(*) AS n FROM otmmo_fotos GROUP BY estado");
  const r = { 0: 0, 1: 0, 2: 0, 3: 0 } as Record<Estado, number>;
  for (const f of filas) r[f.estado] = Number(f.n);
  return r;
}

/** Pendientes: las más viejas primero (cola). El resto: lo último moderado primero. */
export async function listar(estado: Estado, limite = 60): Promise<Foto[]> {
  const orden = estado === 0 ? "f.creado ASC, f.id ASC" : "f.moderado DESC, f.id DESC";
  return leer<Foto>(
    `SELECT f.id, f.clave, f.titulo, f.creado, f.ancho, f.alto, f.bytes, f.estado, f.motivo, f.moderador, f.moderado, f.votos,
       f.player_id, p.name AS autor, f.account_id, a.name AS cuenta,
       (SELECT COUNT(*) FROM otmmo_fotos x WHERE x.player_id = f.player_id AND x.estado IN (0, 1)) AS vivas_autor,
       (SELECT COUNT(*) FROM otmmo_fotos x WHERE x.account_id = f.account_id AND x.estado = 2) AS rechazadas_autor
     FROM otmmo_fotos f LEFT JOIN players p ON p.id = f.player_id LEFT JOIN accounts a ON a.id = f.account_id
     WHERE f.estado = ? ORDER BY ${orden} LIMIT ${Math.max(1, Math.min(200, limite))}`,
    [estado],
  );
}

export type Accion = "aprobar" | "rechazar" | "borrar";

/** Cambia el estado. Devuelve el texto para el registro del panel. */
export async function moderar(id: number, accion: Accion, motivo: string, quien: string): Promise<string> {
  const [f] = await leer<{ id: number; estado: Estado; titulo: string; autor: string | null }>(
    "SELECT f.id, f.estado, f.titulo, p.name AS autor FROM otmmo_fotos f LEFT JOIN players p ON p.id = f.player_id WHERE f.id = ?",
    [id],
  );
  if (!f) throw new ErrorJuego("Esa foto no existe", 404);
  if (f.estado === 3) throw new ErrorJuego("Esa foto ya está borrada", 409);
  const ahora = Math.floor(Date.now() / 1000);
  const m = motivo.trim().replace(/\s+/g, " ").slice(0, 255);
  if (accion === "aprobar") {
    if (f.estado === 1) throw new ErrorJuego("Ya está aprobada", 409);
    // avisado = 0: el juego le dice al autor que ya está en la galería; discord = 1 al encolarla para el bot
    const r = await escribir(
      "UPDATE otmmo_fotos SET estado = 1, motivo = '', moderador = ?, moderado = ?, avisado = 0, discord = 1 WHERE id = ? AND estado IN (0, 2)",
      [quien.slice(0, 100), ahora, id],
    );
    if (r.affectedRows !== 1) throw new ErrorJuego("La foto cambió mientras tanto: recarga", 409);
    await encolarDiscord(id, f.titulo, f.autor || "", ahora);
    return `aprobada «${f.titulo}» de ${f.autor}`;
  }
  if (accion === "rechazar") {
    if (!m) throw new ErrorJuego("Escribe el motivo: lo lee el jugador", 400);
    const r = await escribir(
      "UPDATE otmmo_fotos SET estado = 2, motivo = ?, moderador = ?, moderado = ?, avisado = 0 WHERE id = ? AND estado IN (0, 1)",
      [m, quien.slice(0, 100), ahora, id],
    );
    if (r.affectedRows !== 1) throw new ErrorJuego("La foto cambió mientras tanto: recarga", 409);
    return `rechazada «${f.titulo}» de ${f.autor}: ${m}`;
  }
  // borrar: el servicio de fotos quita los archivos en su próxima ronda (10 min); sale de la web, de los marcos y del juego
  const r = await escribir("UPDATE otmmo_fotos SET estado = 3, motivo = ?, moderador = ?, moderado = ? WHERE id = ? AND estado <> 3", [
    m || "borrada por el staff",
    quien.slice(0, 100),
    ahora,
    id,
  ]);
  if (r.affectedRows !== 1) throw new ErrorJuego("La foto cambió mientras tanto: recarga", 409);
  return `borrada «${f.titulo}» de ${f.autor}${m ? `: ${m}` : ""}`;
}

/** Cola del bot (tools/bot/juego.js lee otmmo_discord_cronicas): tipo «foto», clave = id. */
async function encolarDiscord(id: number, titulo: string, autor: string, fecha: number) {
  try {
    await escribir(
      "INSERT INTO otmmo_discord_cronicas (tipo, clave, nombre, jugadores, fecha) VALUES ('foto', ?, ?, ?, ?)",
      [String(id), titulo.slice(0, 100), autor.slice(0, 255), fecha],
    );
  } catch (e) {
    // sin la tabla (Discord apagado en el juego) no pasa nada: la foto ya está aprobada
    console.error("[fotos] cola de Discord:", (e as Error).message);
  }
}

const CLAVE = /^[0-9a-f]{32}$/;

/** Bytes de la foto (variante «t» miniatura o la grande). null si no está (purgada o mal escrita). */
export async function imagen(clave: string, miniatura: boolean): Promise<Buffer | null> {
  if (!CLAVE.test(clave)) return null;
  const dir = process.env.FOTOS_DIR || "/fotos";
  try {
    return await readFile(path.join(dir, miniatura ? `${clave}-t.webp` : `${clave}.webp`));
  } catch {
    return null;
  }
}
