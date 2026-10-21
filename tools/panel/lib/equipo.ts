import type { RowDataPacket } from "mysql2/promise";
import { leer, transaccion } from "./db";
import { ErrorJuego } from "./juego";
import type { FilaRegistro } from "./registro";
import {
  BONUS,
  CAMPOS_PIEZA,
  POR_PAGINA,
  clasesDeTexto,
  validarCalidades,
  validarPieza,
  type Calidad,
  type FilaCalidad,
  type FilaEquipo,
  type Filtro,
  type ValoresPieza,
} from "./equipo-reglas";

// Equipo por clase y calidades de los drops: tablas otmmo_equipo y otmmo_calidades (las crea y siembra
// server/scripts/equipo/equipo.lua). El servidor del juego compara cada 5 s COUNT y MAX(actualizado) de las dos tablas
// y las relee si cambian: lo que se guarda aquí llega al juego sin reiniciar. «actualizado» no se toca a mano (ON UPDATE).

const COLS = `item_id, nombre, ranura, tipo, clases, nivel, ${BONUS.map((b) => b.col).join(", ")},
  base_armadura, base_ataque, base_defensa, fuente, notas, actualizado_por,
  CAST(ROUND(UNIX_TIMESTAMP(actualizado) * 1000) AS UNSIGNED) AS version`;

type FilaDb = Omit<FilaEquipo, "clases"> & { clases: string };

function deDb(f: FilaDb): FilaEquipo {
  return { ...f, clases: clasesDeTexto(f.clases), version: Number(f.version) };
}

export class ErrorValidacion extends ErrorJuego {
  constructor(public errores: Record<string, string>) {
    super(Object.values(errores)[0] || "Datos no válidos", 400);
  }
}

export function objetivoPieza(f: { item_id: number; nombre: string }) {
  return `${f.nombre} (#${f.item_id})`;
}

// Fragmentos fijos: ninguno sale de la entrada del usuario.
const ORDEN_SQL: Record<Filtro["orden"], string> = {
  nombre: "nombre, item_id",
  nivel: "nivel DESC, nombre, item_id",
  recientes: "actualizado_por IS NULL, actualizado DESC, nombre",
  id: "item_id",
};
const CON_BONUS = "(" + BONUS.map((b) => `${b.col} <> 0`).join(" OR ") + ")";

export async function buscarEquipo(f: Filtro) {
  const where: string[] = [];
  const params: unknown[] = [];
  if (f.q) {
    const like = `%${f.q.replace(/[\\%_]/g, (c) => "\\" + c)}%`;
    if (/^\d{1,10}$/.test(f.q)) {
      where.push("(item_id = ? OR nombre LIKE ?)");
      params.push(Number(f.q), like);
    } else {
      where.push("nombre LIKE ?");
      params.push(like);
    }
  }
  if (f.ranura) {
    where.push("ranura = ?");
    params.push(f.ranura);
  }
  if (f.tipo) {
    where.push("tipo = ?");
    params.push(f.tipo === "sin" ? "" : f.tipo);
  }
  if (f.clase) {
    where.push("(clases = '' OR FIND_IN_SET(?, clases))"); // «puede usarlo»: también lo que es para todas
    params.push(String(f.clase));
  }
  if (f.existe) where.push("fuente IS NOT NULL");
  if (f.bonus) where.push(CON_BONUS);
  const w = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const [[cuenta], [totales]] = await Promise.all([
    leer<{ n: number }>(`SELECT COUNT(*) AS n FROM otmmo_equipo ${w}`, params),
    leer<{ tabla: number; enJuego: number }>(
      "SELECT COUNT(*) AS tabla, CAST(IFNULL(SUM(fuente IS NOT NULL), 0) AS UNSIGNED) AS enJuego FROM otmmo_equipo",
    ),
  ]);
  const total = Number(cuenta?.n ?? 0);
  const paginas = Math.max(1, Math.ceil(total / POR_PAGINA));
  const pagina = Math.min(f.p, paginas);
  const filas = await leer<FilaDb>(
    `SELECT ${COLS} FROM otmmo_equipo ${w} ORDER BY ${ORDEN_SQL[f.orden]} LIMIT ? OFFSET ?`,
    [...params, POR_PAGINA, (pagina - 1) * POR_PAGINA],
  );
  return {
    filas: filas.map(deDb),
    total,
    pagina,
    paginas,
    tabla: Number(totales?.tabla ?? 0),
    enJuego: Number(totales?.enJuego ?? 0),
  };
}

export async function pieza(id: number): Promise<FilaEquipo | null> {
  const [f] = await leer<FilaDb>(`SELECT ${COLS} FROM otmmo_equipo WHERE item_id = ?`, [id]);
  return f ? deDb(f) : null;
}

/**
 * Cambios aplicados a esta pieza desde el panel (otmmo_panel_log), los más recientes primero. Los intentos rechazados
 * (validación, conflicto de versión) también quedan en el registro, pero solo se ven en /registro.
 */
export async function historialPieza(id: number, limite = 50): Promise<FilaRegistro[]> {
  try {
    return await leer<FilaRegistro>(
      "SELECT * FROM otmmo_panel_log WHERE accion = 'equipo.editar' AND resultado = 'ok' AND objetivo LIKE ? ORDER BY id DESC LIMIT ?",
      [`%(#${id})`, limite],
    );
  } catch {
    return []; // la tabla del registro aún no existe
  }
}

export async function ultimoCambioCalidades(): Promise<FilaRegistro | null> {
  try {
    const [f] = await leer<FilaRegistro>("SELECT * FROM otmmo_panel_log WHERE accion = 'equipo.calidades' AND resultado = 'ok' ORDER BY id DESC LIMIT 1");
    return f || null;
  } catch {
    return null;
  }
}

export async function calidades(): Promise<FilaCalidad[]> {
  const filas = await leer<FilaCalidad>(
    `SELECT id, nombre, probabilidad, multiplicador, extra, actualizado_por,
            CAST(ROUND(UNIX_TIMESTAMP(actualizado) * 1000) AS UNSIGNED) AS version
     FROM otmmo_calidades ORDER BY id`,
  );
  return filas.map((c) => ({ ...c, version: Number(c.version) }));
}

const MSG_CONFLICTO = "Otra persona cambió esto mientras lo editabas. Recarga la página para ver su versión antes de guardar.";

function versionDe(e: unknown): number | null {
  const v = (e as { version?: unknown } | null)?.version;
  return typeof v === "number" && Number.isSafeInteger(v) ? v : null;
}

/**
 * Guarda una pieza. `entrada` es el cuerpo de la petición tal cual: se valida aquí (validarPieza, la misma regla que el
 * formulario). Con `version` se rechaza si alguien la cambió después de abrirla. Devuelve solo los campos que cambian.
 */
export async function guardarPieza(id: number, entrada: unknown, por: string) {
  const { valores, errores } = validarPieza(entrada);
  if (!valores) throw new ErrorValidacion(errores);
  const version = versionDe(entrada);
  return transaccion(async (c) => {
    const [[f]] = (await c.query<RowDataPacket[]>(`SELECT ${COLS} FROM otmmo_equipo WHERE item_id = ? FOR UPDATE`, [id])) as unknown as [FilaDb[]];
    if (!f) throw new ErrorJuego("Ese objeto no está en la tabla de equipo", 404);
    const actual = deDb(f);
    if (version !== null && version !== actual.version) throw new ErrorJuego(MSG_CONFLICTO, 409);
    const antes: Partial<Record<keyof ValoresPieza, unknown>> = {};
    const despues: Partial<Record<keyof ValoresPieza, unknown>> = {};
    for (const k of CAMPOS_PIEZA) {
      const a = actual[k];
      const d = valores[k];
      if (Array.isArray(a) ? a.join(",") !== (d as number[]).join(",") : a !== d) {
        antes[k] = a;
        despues[k] = d;
      }
    }
    if (!Object.keys(despues).length) return { fila: actual, antes, despues, cambios: false };
    // Nombres de columna de una lista cerrada (CAMPOS_PIEZA); los valores van como parámetros.
    const cols = Object.keys(despues) as (keyof ValoresPieza)[];
    await c.query(
      `UPDATE otmmo_equipo SET ${cols.map((k) => `\`${k}\` = ?`).join(", ")}, actualizado_por = ? WHERE item_id = ?`,
      [...cols.map((k) => (k === "clases" ? valores.clases.join(",") : valores[k])), por.slice(0, 80), id],
    );
    const [[n]] = (await c.query<RowDataPacket[]>(`SELECT ${COLS} FROM otmmo_equipo WHERE item_id = ?`, [id])) as unknown as [FilaDb[]];
    return { fila: deDb(n), antes, despues, cambios: true };
  });
}

/** Guarda las tres calidades a la vez. `version` = la mayor de las que vio el formulario. */
export async function guardarCalidades(entrada: unknown, por: string) {
  const lista = (entrada as { calidades?: unknown } | null)?.calidades;
  const version = versionDe(entrada);
  return transaccion(async (c) => {
    const [filas] = (await c.query<RowDataPacket[]>(
      `SELECT id, nombre, probabilidad, multiplicador, extra,
              CAST(ROUND(UNIX_TIMESTAMP(actualizado) * 1000) AS UNSIGNED) AS version
       FROM otmmo_calidades ORDER BY id FOR UPDATE`,
    )) as unknown as [(Calidad & { version: number })[]];
    const { valores, errores } = validarCalidades(lista, filas.map((f) => f.id));
    if (!valores) throw new ErrorValidacion(errores);
    if (version !== null && version !== Math.max(0, ...filas.map((f) => Number(f.version)))) throw new ErrorJuego(MSG_CONFLICTO, 409);
    const antes: Record<number, Partial<Calidad>> = {};
    const despues: Record<number, Partial<Calidad>> = {};
    for (const v of valores) {
      const a = filas.find((f) => f.id === v.id)!;
      const campos = (["nombre", "probabilidad", "multiplicador", "extra"] as const).filter((k) => a[k] !== v[k]);
      if (!campos.length) continue;
      antes[v.id] = Object.fromEntries(campos.map((k) => [k, a[k]]));
      despues[v.id] = Object.fromEntries(campos.map((k) => [k, v[k]]));
      await c.query(
        `UPDATE otmmo_calidades SET ${campos.map((k) => `\`${k}\` = ?`).join(", ")}, actualizado_por = ? WHERE id = ?`,
        [...campos.map((k) => v[k]), por.slice(0, 80), v.id],
      );
    }
    const [nuevas] = (await c.query<RowDataPacket[]>(
      `SELECT id, nombre, probabilidad, multiplicador, extra, actualizado_por,
              CAST(ROUND(UNIX_TIMESTAMP(actualizado) * 1000) AS UNSIGNED) AS version
       FROM otmmo_calidades ORDER BY id`,
    )) as unknown as [FilaCalidad[]];
    return { antes, despues, cambios: Object.keys(despues).length > 0, calidades: nuevas.map((x) => ({ ...x, version: Number(x.version) })) };
  });
}
