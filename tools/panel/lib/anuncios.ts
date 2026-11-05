import { leer, escribir } from "./db";
import { ErrorJuego } from "./juego";

// Anuncios del servidor: banner arriba al centro en el juego (server/scripts/anuncios.lua lo emite; cliente
// modules/game_anuncios). El panel solo escribe la fila en otmmo_anuncios; el juego la sondea cada 5 s. Mismo DDL que
// anuncios.lua (quien llegue primero crea la tabla). Tiempos en segundos UNIX (UTC). Diseño: vault OT-MMO/panel/anuncios.md.

export const TIPOS = ["aviso", "evento", "mantenimiento", "celebracion"] as const;
export type Tipo = (typeof TIPOS)[number];
export const SONIDOS = ["fanfarria", "campana", "acierto", "alerta", "cuerno"] as const;
export const ETIQUETA: Record<Tipo, string> = { aviso: "Aviso", evento: "Evento", mantenimiento: "Mantenimiento", celebracion: "Celebración" };
export const DURACION: Record<Tipo, number> = { aviso: 8, evento: 10, mantenimiento: 10, celebracion: 8 };
export const SONIDO: Record<Tipo, string> = { aviso: "campana", evento: "cuerno", mantenimiento: "alerta", celebracion: "fanfarria" };
export const ZONA = "America/Mazatlan"; // la del panel (components/ui.tsx: fecha) y la de las horas del Admin Panel del juego
export const TITULO_MAX = 40;
export const TEXTO_MAX = 160;

export type Nuevo = {
  tipo: Tipo; titulo: string; texto: string; duracion: number; sonido: string;
  destino: "todos" | "nivel" | "zona"; destinoValor: string; nivelMin: number; cuenta: number;
  proximo: number; repetir: "no" | "diario" | "intervalo"; cadaMin: number; hasta: number; espejo: boolean;
};

export type Fila = {
  id: number; tipo: Tipo; titulo: string; texto: string; duracion: number; sonido: string; destino: string;
  destino_valor: string; nivel_min: number; cuenta: number; repetir: string; cada_min: number; hasta: number;
  proximo: number; estado: string; emisiones: number; ultimo: number; alcance: number; espejo_discord: number;
  origen: string; creado_por: string; creado: number;
};

let lista = false;
async function asegurar() {
  if (lista) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_anuncios (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, tipo VARCHAR(16) NOT NULL, titulo VARCHAR(80) NOT NULL,
    texto VARCHAR(320) NOT NULL DEFAULT '', duracion INT NOT NULL DEFAULT 8, sonido VARCHAR(16) NOT NULL DEFAULT '',
    destino VARCHAR(8) NOT NULL DEFAULT 'todos', destino_valor VARCHAR(64) NOT NULL DEFAULT '',
    nivel_min INT NOT NULL DEFAULT 0, cuenta INT NOT NULL DEFAULT 0, repetir VARCHAR(10) NOT NULL DEFAULT 'no',
    cada_min INT NOT NULL DEFAULT 0, hasta INT NOT NULL DEFAULT 0, proximo INT NOT NULL,
    estado VARCHAR(12) NOT NULL DEFAULT 'pendiente', emisiones INT NOT NULL DEFAULT 0, ultimo INT NOT NULL DEFAULT 0,
    alcance INT NOT NULL DEFAULT 0, espejo_discord TINYINT NOT NULL DEFAULT 1, origen VARCHAR(12) NOT NULL DEFAULT 'panel',
    creado_por VARCHAR(100) NOT NULL DEFAULT '', creado_por_id VARCHAR(64) NOT NULL DEFAULT '', creado INT NOT NULL,
    KEY cola (estado, proximo), KEY autor (creado_por_id, creado)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_anuncios_estado (
    clave VARCHAR(32) NOT NULL PRIMARY KEY, valor MEDIUMTEXT NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  lista = true;
}

const ahora = () => Math.floor(Date.now() / 1000);
/** Una línea, sin «|» (separa campos del opcode) ni códigos de control. */
export const limpiar = (s: unknown) => String(s ?? "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\|/g, "/").replace(/\s+/g, " ").trim();

/** «2026-11-05T21:00» en la zona del panel -> segundos UNIX. null si no se entiende. */
export function instanteEnZona(local: string, zona = ZONA): number | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(local);
  if (!m) return null;
  const nominal = Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]);
  const fmt = new Intl.DateTimeFormat("en-CA", { timeZone: zona, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const p = Object.fromEntries(fmt.formatToParts(new Date(nominal)).map((x) => [x.type, x.value]));
  const visto = Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour, +p.minute);
  return Math.floor((nominal - (visto - nominal)) / 1000);
}

/** Valida lo que manda el formulario. zonas = las que conoce el juego (vacía: no se puede elegir zona). */
export function validar(o: unknown, zonas: string[]): { ok: true; a: Nuevo } | { ok: false; error: string } {
  const x = (o || {}) as Record<string, unknown>;
  const tipo = String(x.tipo) as Tipo;
  if (!TIPOS.includes(tipo)) return { ok: false, error: "Tipo no válido" };
  const titulo = limpiar(x.titulo);
  const texto = limpiar(x.texto);
  if (!titulo) return { ok: false, error: "Falta el título" };
  if ([...titulo].length > TITULO_MAX) return { ok: false, error: `El título va hasta ${TITULO_MAX} caracteres` };
  if ([...texto].length > TEXTO_MAX) return { ok: false, error: `El texto va hasta ${TEXTO_MAX} caracteres` };
  const duracion = Number(x.duracion ?? DURACION[tipo]);
  if (!Number.isInteger(duracion) || duracion < 5 || duracion > 30) return { ok: false, error: "La duración va de 5 a 30 s" };
  const sonido = String(x.sonido ?? "");
  if (sonido && !(SONIDOS as readonly string[]).includes(sonido)) return { ok: false, error: "Sonido no válido" };
  const destino = String(x.destino || "todos") as Nuevo["destino"];
  let destinoValor = "";
  let nivelMin = 0;
  if (destino === "nivel") {
    nivelMin = Number(x.nivelMin);
    if (!Number.isInteger(nivelMin) || nivelMin < 1 || nivelMin > 1000) return { ok: false, error: "Nivel mínimo no válido" };
  } else if (destino === "zona") {
    destinoValor = String(x.zona || "");
    if (!zonas.includes(destinoValor)) return { ok: false, error: "Zona no válida" };
  } else if (destino !== "todos") return { ok: false, error: "Destinatarios no válidos" };
  let cuenta = 0;
  if (tipo === "mantenimiento") {
    const min = Number(x.cuentaMin ?? 0);
    if (!Number.isFinite(min) || min < 0 || min > 60) return { ok: false, error: "La cuenta atrás va de 0 a 60 min" };
    cuenta = Math.round(min * 60);
  }
  const t = ahora();
  let proximo = t;
  if (x.cuando) {
    const p = instanteEnZona(String(x.cuando));
    if (p === null) return { ok: false, error: "Fecha y hora no válidas" };
    if (p < t - 60) return { ok: false, error: "Esa hora ya pasó" };
    if (p > t + 60 * 86400) return { ok: false, error: "Como mucho, 60 días por delante" };
    proximo = Math.max(p, t);
  }
  const repetir = String(x.repetir || "no") as Nuevo["repetir"];
  let cadaMin = 0;
  let hasta = 0;
  if (repetir === "intervalo" || repetir === "diario") {
    if (x.hasta) {
      const h = instanteEnZona(String(x.hasta));
      if (h === null || h <= proximo) return { ok: false, error: "«Hasta» tiene que ser después del primero" };
      hasta = h;
    }
    if (repetir === "intervalo") {
      cadaMin = Number(x.cadaMin);
      if (!Number.isInteger(cadaMin) || cadaMin < 5 || cadaMin > 1440) return { ok: false, error: "Cada N minutos: de 5 a 1440" };
      if (!hasta) return { ok: false, error: "Un anuncio cada N minutos necesita «hasta»" };
      if (hasta - proximo > 7 * 86400) return { ok: false, error: "Cada N minutos: como mucho una semana" };
    }
  } else if (repetir !== "no") return { ok: false, error: "Repetición no válida" };
  return { ok: true, a: { tipo, titulo, texto, duracion, sonido, destino, destinoValor, nivelMin, cuenta, proximo, repetir, cadaMin, hasta, espejo: x.espejo !== false } };
}

async function contar(sql: string, p: unknown[]) {
  const [f] = await leer<{ n: number }>(`SELECT COUNT(*) AS n FROM otmmo_anuncios WHERE ${sql}`, p);
  return Number(f?.n || 0);
}

/** Guarda el anuncio con los límites del diseño (§5): 1 cada 30 s y 20 al día por admin (mantenimiento exento) y 10
 *  programados en total. Devuelve el id. */
export async function crear(a: Nuevo, por: { id: string; nombre: string }): Promise<number> {
  await asegurar();
  const t = ahora();
  const porId = `panel:${por.id}`.slice(0, 64);
  if (a.tipo !== "mantenimiento") {
    if (await contar("creado_por_id = ? AND creado > ?", [porId, t - 30])) throw new ErrorJuego("Espera 30 s entre anuncios", 429);
    if ((await contar("creado_por_id = ? AND creado > ? AND tipo <> 'mantenimiento'", [porId, t - 86400])) >= 20)
      throw new ErrorJuego("Máximo 20 anuncios al día por admin", 429);
  }
  if ((a.proximo > t + 5 || a.repetir !== "no") && (await contar("estado = 'pendiente' AND (proximo > ? OR repetir <> 'no')", [t + 5])) >= 10)
    throw new ErrorJuego("Ya hay 10 anuncios programados: cancela alguno", 409);
  const r = await escribir(
    `INSERT INTO otmmo_anuncios (tipo, titulo, texto, duracion, sonido, destino, destino_valor, nivel_min, cuenta, repetir,
      cada_min, hasta, proximo, espejo_discord, origen, creado_por, creado_por_id, creado)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'panel', ?, ?, ?)`,
    [a.tipo, a.titulo, a.texto, a.duracion, a.sonido, a.destino, a.destinoValor, a.nivelMin, a.cuenta, a.repetir, a.cadaMin,
      a.hasta, a.proximo, a.espejo ? 1 : 0, (por.nombre || por.id).slice(0, 100), porId, t],
  );
  return r.insertId;
}

export async function cancelar(id: number) {
  await asegurar();
  const r = await escribir("UPDATE otmmo_anuncios SET estado = 'cancelado' WHERE id = ? AND estado = 'pendiente'", [id]);
  if (!r.affectedRows) throw new ErrorJuego("Ese anuncio ya no está pendiente", 409);
}

/** Copia de un anuncio para emitirlo otra vez ahora (una vez; la cuenta atrás de un mantenimiento se conserva). */
export async function reenviar(id: number, por: { id: string; nombre: string }): Promise<number> {
  await asegurar();
  const [f] = await leer<Fila>("SELECT * FROM otmmo_anuncios WHERE id = ?", [id]);
  if (!f) throw new ErrorJuego("No existe ese anuncio", 404);
  return crear({ tipo: f.tipo, titulo: f.titulo, texto: f.texto, duracion: f.duracion, sonido: f.sonido, destino: f.destino as Nuevo["destino"],
    destinoValor: f.destino_valor, nivelMin: f.nivel_min, cuenta: f.cuenta, proximo: ahora(), repetir: "no", cadaMin: 0, hasta: 0,
    espejo: f.espejo_discord === 1 }, por);
}

export async function historial(limite = 60): Promise<Fila[]> {
  await asegurar();
  return leer<Fila>("SELECT * FROM otmmo_anuncios ORDER BY (estado = 'pendiente') DESC, id DESC LIMIT ?", [limite]);
}

/** Lo que el juego publica en otmmo_anuncios_estado: latido (¿está el script cargado?) y la lista de zonas. */
export async function estadoJuego(): Promise<{ vivo: boolean; latido: number | null; zonas: string[] }> {
  await asegurar();
  const filas = await leer<{ clave: string; valor: string }>("SELECT clave, valor FROM otmmo_anuncios_estado WHERE clave IN ('latido', 'zonas')");
  const kv = Object.fromEntries(filas.map((f) => [f.clave, f.valor]));
  const latido = kv.latido ? Number(kv.latido) : null;
  let zonas: string[] = [];
  try {
    const z = JSON.parse(kv.zonas || "[]");
    if (Array.isArray(z)) zonas = z.map(String);
  } catch {}
  return { vivo: latido !== null && ahora() - latido <= 120, latido, zonas };
}

/** Jugadores en línea a los que llegaría (zona: no se sabe desde aquí; se cuentan todos). */
export async function enLinea(nivelMin = 0): Promise<number | null> {
  try {
    const [f] = await leer<{ n: number }>(
      "SELECT COUNT(*) AS n FROM players_online po JOIN players p ON p.id = po.player_id WHERE p.level >= ?", [nivelMin]);
    return Number(f?.n || 0);
  } catch {
    return null;
  }
}

/** «Cada día a las 21:00», «Cada 15 min hasta 05/11 23:00», «Una vez». */
export function textoRepetir(f: Pick<Fila, "repetir" | "cada_min" | "hasta" | "proximo">): string {
  const h = (s: number, conDia = false) => new Date(s * 1000).toLocaleString("es-MX", { timeZone: ZONA, ...(conDia ? { day: "2-digit", month: "2-digit" } : {}), hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  if (f.repetir === "diario") return `Cada día a las ${h(f.proximo)}${f.hasta ? ` hasta ${h(f.hasta, true)}` : ""}`;
  if (f.repetir === "intervalo") return `Cada ${f.cada_min} min hasta ${h(f.hasta, true)}`;
  return "Una vez";
}
