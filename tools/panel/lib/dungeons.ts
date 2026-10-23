import { leer, escribir } from "./db";
import { VOCACIONES } from "./juego";

// Tablas que crea el servidor del juego (server/scripts/dungeon_admin.lua). El panel las crea igual si faltan (mismo DDL)
// para poder cerrar una dungeon ANTES del próximo reinicio del servidor: el estado queda guardado y rige desde que arranque.
let lista = false;
export async function asegurarTablasDungeons() {
  if (lista) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_dungeon_estado (
    id VARCHAR(32) NOT NULL PRIMARY KEY, nombre VARCHAR(64) NOT NULL, habilitada TINYINT NOT NULL DEFAULT 1,
    copias_activas INT NOT NULL DEFAULT 0, iniciadas INT NOT NULL DEFAULT 0, desde INT NOT NULL DEFAULT 0)`);
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_dungeon_partidas (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, partida BIGINT NOT NULL, dungeon VARCHAR(32) NOT NULL,
    fecha INT NOT NULL, duracion INT NOT NULL, tamano TINYINT NOT NULL, player_id INT NOT NULL,
    personaje VARCHAR(64) NOT NULL, vocacion VARCHAR(24) NOT NULL DEFAULT '',
    KEY dungeon_fecha (dungeon, fecha), KEY jugador (player_id))`);
  lista = true;
}

// Dungeons que el panel conoce aunque el servidor aún no las haya dado de alta (jefe final en otmmo_recompensas).
const CONOCIDAS: { id: string; nombre: string; jefe: string }[] = [
  { id: "fortaleza", nombre: "La Fortaleza de los Bandidos", jefe: "Varg el Tuerto" },
  { id: "gorruk", nombre: "El salón de Gorruk", jefe: "Gorruk Rompehielos" },
  { id: "cripta", nombre: "La Cripta del Rey Hueco", jefe: "Rey Hueco" },
  { id: "abadia", nombre: "La Abadía Sumergida", jefe: "Madre Sorda" },
];

export type Completada = { personaje: string; clase: string; fecha: number; duracion: number | null; grupo: number };
export type DungeonInfo = {
  id: string; nombre: string; habilitada: boolean; registrada: boolean; copias: number;
  total: number; ultimos7: number; ultima: number | null; iniciadas: number; desde: number;
  mediaDuracion: number | null; tasa: number | null; completadas: Completada[];
};

type Fila = { partida: number; fecha: number; duracion: number | null; tamano: number; player_id: number; personaje: string; vocacion: string };

async function filasDe(id: string, jefe: string | undefined): Promise<Fila[]> {
  const reales = await leer<Fila>(
    "SELECT partida, fecha, duracion, tamano, player_id, personaje, vocacion FROM otmmo_dungeon_partidas WHERE dungeon = ? ORDER BY fecha DESC LIMIT 5000",
    [id],
  );
  if (!jefe) return reales;
  // Historia anterior al registro: el botín del jefe final (otmmo_recompensas) ya demuestra la dungeon completada.
  const corte = reales.length ? Math.min(...reales.map((r) => r.fecha)) : 4102444800;
  const h = await leer<{ player_id: number; instancia: number; fecha: number; personaje: string | null; voc: number | null }>(
    `SELECT r.player_id, r.instancia, MIN(r.fecha) AS fecha, p.name AS personaje, p.vocation AS voc
       FROM otmmo_recompensas r LEFT JOIN players p ON p.id = r.player_id
      WHERE r.jefe = ? AND r.fecha < ? GROUP BY r.player_id, r.instancia, r.fecha DIV 600 ORDER BY fecha DESC LIMIT 5000`,
    [jefe, corte],
  ).catch(() => []);
  // tamaño del grupo = personajes que cobraron en la misma copia y ventana de 10 min
  const grupos = new Map<string, number>();
  for (const r of h) {
    const k = `${r.instancia}:${Math.floor(r.fecha / 600)}`;
    grupos.set(k, (grupos.get(k) || 0) + 1);
  }
  const viejas: Fila[] = h.map((r) => ({
    partida: Number(`${r.instancia}${Math.floor(r.fecha / 600)}`), fecha: r.fecha, duracion: null,
    tamano: grupos.get(`${r.instancia}:${Math.floor(r.fecha / 600)}`) || 1, player_id: r.player_id,
    personaje: r.personaje || `#${r.player_id}`, vocacion: r.voc != null ? VOCACIONES[r.voc] || "" : "",
  }));
  return [...reales, ...viejas];
}

export async function dungeons(): Promise<DungeonInfo[]> {
  await asegurarTablasDungeons();
  const est = await leer<{ id: string; nombre: string; habilitada: number; copias_activas: number; iniciadas: number; desde: number }>(
    "SELECT id, nombre, habilitada, copias_activas, iniciadas, desde FROM otmmo_dungeon_estado ORDER BY nombre",
  );
  const otras = await leer<{ dungeon: string }>("SELECT DISTINCT dungeon FROM otmmo_dungeon_partidas");
  const ids = new Map<string, { nombre: string; jefe?: string; fila?: (typeof est)[number] }>();
  for (const c of CONOCIDAS) ids.set(c.id, { nombre: c.nombre, jefe: c.jefe });
  for (const o of otras) if (!ids.has(o.dungeon)) ids.set(o.dungeon, { nombre: o.dungeon });
  for (const e of est) ids.set(e.id, { ...(ids.get(e.id) || { nombre: e.nombre }), nombre: e.nombre, fila: e });
  const ahora = Date.now() / 1000;
  const salida: DungeonInfo[] = [];
  for (const [id, d] of ids) {
    const filas = await filasDe(id, d.jefe);
    const partidas = new Map<number, Fila>();
    for (const f of filas) if (!partidas.has(f.partida)) partidas.set(f.partida, f);
    const ps = [...partidas.values()];
    const conDur = ps.filter((p) => p.duracion != null && p.duracion > 0);
    const iniciadas = d.fila?.iniciadas || 0;
    const completadasDesde = d.fila?.desde ? ps.filter((p) => p.fecha >= d.fila!.desde).length : ps.length;
    salida.push({
      id, nombre: d.nombre, habilitada: d.fila ? d.fila.habilitada !== 0 : true, registrada: !!d.fila,
      copias: d.fila?.copias_activas || 0, total: ps.length, ultimos7: ps.filter((p) => p.fecha > ahora - 7 * 86400).length,
      ultima: ps.length ? Math.max(...ps.map((p) => p.fecha)) : null, iniciadas, desde: d.fila?.desde || 0,
      mediaDuracion: conDur.length ? Math.round(conDur.reduce((a, p) => a + (p.duracion || 0), 0) / conDur.length) : null,
      tasa: iniciadas > 0 ? Math.min(100, Math.round((completadasDesde / iniciadas) * 100)) : null,
      completadas: filas.sort((a, b) => b.fecha - a.fecha).slice(0, 50).map((f) => ({
        personaje: f.personaje, clase: f.vocacion || "—", fecha: f.fecha, duracion: f.duracion && f.duracion > 0 ? f.duracion : null, grupo: f.tamano,
      })),
    });
  }
  return salida;
}

export async function fijarHabilitada(id: string, habilitada: boolean) {
  await asegurarTablasDungeons();
  const c = CONOCIDAS.find((x) => x.id === id);
  const e = await leer<{ id: string }>("SELECT id FROM otmmo_dungeon_estado WHERE id = ?", [id]);
  if (!c && !e.length) return false;
  await escribir(
    "INSERT INTO otmmo_dungeon_estado (id, nombre, habilitada, desde) VALUES (?, ?, ?, UNIX_TIMESTAMP()) ON DUPLICATE KEY UPDATE habilitada = VALUES(habilitada)",
    [id, c?.nombre || id, habilitada ? 1 : 0],
  );
  return true;
}
