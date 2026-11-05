import { leer, escribir } from "./db";
import { ErrorJuego } from "./juego";

// Clima por región (server/scripts/clima.lua; diseño: vault OT-MMO/mundo/clima.md). El juego escribe el clima vigente de
// cada región en otmmo_clima; el panel deja una ORDEN en la fila (orden, orden_min, orden_por) y el juego la recoge en
// ≤ 10 s: un tipo = forzarlo esos minutos; «soltar» = volver al ciclo normal. Mismo DDL que clima.lua.

export const TIPOS: Record<string, string> = {
  despejado: "Despejado", lluvia: "Lluvia", tormenta: "Tormenta", temporal: "Temporal", niebla: "Niebla",
  niebla_espesa: "Niebla espesa", nieve: "Nieve", ventisca: "Ventisca", ceniza: "Lluvia de ceniza",
};
export const MIN_MIN = 5;
export const MIN_MAX = 240;

export type FilaClima = {
  region: string; nombre: string; tipo: string; desde: number; hasta: number; forzado_por: string;
  orden: string; orden_min: number; orden_por: string;
};

let lista = false;
async function asegurar() {
  if (lista) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_clima (
    region VARCHAR(48) NOT NULL PRIMARY KEY, nombre VARCHAR(80) NOT NULL DEFAULT '', tipo VARCHAR(16) NOT NULL DEFAULT 'despejado',
    desde INT NOT NULL DEFAULT 0, hasta INT NOT NULL DEFAULT 0, forzado_por VARCHAR(100) NOT NULL DEFAULT '',
    orden VARCHAR(16) NOT NULL DEFAULT '', orden_min INT NOT NULL DEFAULT 0, orden_por VARCHAR(100) NOT NULL DEFAULT '',
    orden_fecha INT NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  lista = true;
}

export async function regiones(): Promise<FilaClima[]> {
  await asegurar();
  return leer<FilaClima>(
    "SELECT region, nombre, tipo, desde, hasta, forzado_por, orden, orden_min, orden_por FROM otmmo_clima ORDER BY nombre",
  );
}

/** Deja la orden para el juego. tipo = una clave de TIPOS o «soltar». */
export async function ordenar(region: string, tipo: string, minutos: number, por: string) {
  await asegurar();
  if (tipo !== "soltar" && !TIPOS[tipo]) throw new ErrorJuego("Clima no válido", 400);
  const min = Math.round(minutos);
  if (tipo !== "soltar" && (!Number.isFinite(min) || min < MIN_MIN || min > MIN_MAX))
    throw new ErrorJuego(`Minutos entre ${MIN_MIN} y ${MIN_MAX}`, 400);
  const r = await escribir(
    "UPDATE otmmo_clima SET orden = ?, orden_min = ?, orden_por = ?, orden_fecha = UNIX_TIMESTAMP() WHERE region = ?",
    [tipo, tipo === "soltar" ? 0 : min, por.slice(0, 100), region],
  );
  if (r.affectedRows === 0) throw new ErrorJuego("Región desconocida (¿el juego aún no arrancó con clima.lua?)", 404);
}
