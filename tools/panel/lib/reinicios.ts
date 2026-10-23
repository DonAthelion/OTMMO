import { leer, escribir } from "./db";

export type ConfigReinicio = { activado: boolean; horas: string[]; zona: string; avisoMin: number };
export const HORA_RE = /^([01][0-9]|2[0-3]):[0-5][0-9]$/;
export const MARCAS = [60, 30, 15, 10, 5, 3, 2, 1];

let lista = false;
async function asegurar() {
  if (lista) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_reinicio_config (
    id TINYINT NOT NULL PRIMARY KEY, activado TINYINT NOT NULL DEFAULT 0, horas VARCHAR(100) NOT NULL DEFAULT '',
    zona VARCHAR(40) NOT NULL DEFAULT 'America/Mazatlan', aviso_min INT NOT NULL DEFAULT 10, actualizado DATETIME NULL)`);
  await escribir("INSERT IGNORE INTO otmmo_reinicio_config (id) VALUES (1)");
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_avisos (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, texto VARCHAR(200) NOT NULL, creado INT NOT NULL)`);
  lista = true;
}

export function zonaValida(z: string) {
  if (!/^[A-Za-z0-9_+/-]{1,40}$/.test(z)) return false;
  try {
    new Intl.DateTimeFormat("es", { timeZone: z });
    return true;
  } catch {
    return false;
  }
}

export async function configReinicio(): Promise<ConfigReinicio> {
  await asegurar();
  const [f] = await leer<{ activado: number; horas: string; zona: string; aviso_min: number }>(
    "SELECT activado, horas, zona, aviso_min FROM otmmo_reinicio_config WHERE id = 1",
  );
  return { activado: f.activado === 1, horas: f.horas.split(",").filter((h) => HORA_RE.test(h)), zona: f.zona, avisoMin: f.aviso_min };
}

export function validarConfig(c: unknown): { ok: true; c: ConfigReinicio } | { ok: false; error: string } {
  const o = (c || {}) as Record<string, unknown>;
  const horas = Array.isArray(o.horas) ? [...new Set(o.horas.map(String))].sort() : null;
  if (!horas || horas.length > 6 || horas.some((h) => !HORA_RE.test(h))) return { ok: false, error: "Horas no válidas (HH:MM, máximo 6)" };
  const zona = String(o.zona || "");
  if (!zonaValida(zona)) return { ok: false, error: "Zona horaria no válida (p. ej. America/Mazatlan)" };
  const avisoMin = Number(o.avisoMin);
  if (!Number.isInteger(avisoMin) || avisoMin < 0 || avisoMin > 60) return { ok: false, error: "El aviso previo va de 0 a 60 minutos" };
  const activado = o.activado === true;
  if (activado && horas.length === 0) return { ok: false, error: "Para activar hace falta al menos una hora" };
  return { ok: true, c: { activado, horas, zona, avisoMin } };
}

export async function guardarConfig(c: ConfigReinicio) {
  await asegurar();
  await escribir("UPDATE otmmo_reinicio_config SET activado = ?, horas = ?, zona = ?, aviso_min = ?, actualizado = UTC_TIMESTAMP() WHERE id = 1", [
    c.activado ? 1 : 0, c.horas.join(","), c.zona, c.avisoMin,
  ]);
}

/** Mensajes que se emitirán (cuenta atrás): los de MARCAS menores que el aviso, el propio aviso y el final. */
export function mensajes(avisoMin: number): string[] {
  const m = [...new Set([...MARCAS.filter((x) => x < avisoMin), ...(avisoMin > 0 ? [avisoMin] : [])])].sort((a, b) => b - a);
  return [
    ...m.map((x) => `El servidor se reiniciará en ${x} minuto${x === 1 ? "" : "s"}. Termina lo que estés haciendo y ponte a salvo.`),
    "El servidor se reinicia AHORA. Volverá en unos minutos.",
  ];
}

/** Próximo reinicio programado como instante UTC (ms), o null. */
export function proximo(c: ConfigReinicio, ahora = new Date()): number | null {
  if (!c.activado || !c.horas.length) return null;
  const fmt = new Intl.DateTimeFormat("en-CA", { timeZone: c.zona, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const parte = (d: Date) => Object.fromEntries(fmt.formatToParts(d).map((p) => [p.type, p.value]));
  let mejor: number | null = null;
  for (let dia = 0; dia < 2; dia++) {
    const p = parte(new Date(ahora.getTime() + dia * 86400000));
    for (const h of c.horas) {
      // instante UTC de «fecha h en zona»: se parte de h como si fuera UTC y se corrige con el desfase de la zona
      const nominal = Date.parse(`${p.year}-${p.month}-${p.day}T${h}:00Z`);
      const q = parte(new Date(nominal));
      const visto = Date.parse(`${q.year}-${q.month}-${q.day}T${q.hour}:${q.minute}:00Z`);
      const t = nominal - (visto - nominal);
      if (t > ahora.getTime() && (mejor === null || t < mejor)) mejor = t;
    }
  }
  return mejor;
}
