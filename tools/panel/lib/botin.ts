// Página «Botín» (/botin): qué objeto da quién y dónde, por tramo de nivel, con su rating y su probabilidad.
// Los datos los genera scripts/generar-botin.py a partir de server/scripts (no de la base): lo editado a mano en el panel
// de Equipo no está aquí. Volver a correr el script (y publicar el panel) tras cambiar botín, misiones o crafteo.
import datos from "./botin-datos.json";
import antes from "./botin-auditoria-antes.json";

export type Fuente = {
  item: number;
  tipo: TipoFuente;
  donde: string;
  detalle: string;
  tramo: string;
  region: string;
  nivelFuente: number;
  calidades: Record<string, number>;
  prob: number | null;
  indice: number;
  ratingMin: number;
  ratingMax: number;
  ratingMedio: number;
  tramoObjeto: string;
  profesion?: string;
  oficio?: number;
  precio?: number;
};
export type Objeto = {
  id: number;
  nombre: string;
  tibia: string;
  ranura: string;
  tipo: string;
  clases: number[];
  nivel: number;
  indice: number;
  bonus: Record<string, number>;
};
export type Tramo = { id: string; min: number; max: number; region: string; n: number; dungeons: string[] };
export type Desbalance = { tramo: string; gravedad: "alta" | "media" | "baja"; texto: string; items: number[]; regla: string };
export type Jefe = { nombre: string; oro: [number, number]; piezas: number; final: boolean };
export type Dungeon = { id: string; nombre: string; nivel: [number, number]; tramo: string; region: string; jefes: Jefe[] };
export type TipoFuente = "dungeon" | "mision" | "crafteo" | "monstruo" | "kit" | "tienda" | "heroica" | "aurelia" | "raid";

const D = datos as unknown as {
  clases: Record<string, string>;
  tramos: Tramo[];
  objetos: Record<string, Objeto>;
  fuentes: Fuente[];
  dungeons: Dungeon[];
  desbalances: Desbalance[];
};

export const CLASES: { id: number; nombre: string }[] = [4, 3, 12, 13, 1, 11, 2].map((id) => ({ id, nombre: D.clases[String(id)] }));
export const TRAMOS = D.tramos;
export const RANURAS = ["cabeza", "cuerpo", "piernas", "pies", "arma", "escudo", "collar", "anillo"] as const;
export const NOMBRE_RANURA: Record<string, string> = {
  cabeza: "Cabeza", cuerpo: "Cuerpo", piernas: "Piernas", pies: "Pies", arma: "Arma", escudo: "Escudo", collar: "Collar", anillo: "Anillo",
};
// Orden de la escalera objetivo de un tramo: relleno < complemento < fuente principal < tramos superiores.
export const FUENTES: { id: TipoFuente; nombre: string; papel: string }[] = [
  { id: "kit", nombre: "Kit inicial", papel: "Al crear el personaje" },
  { id: "tienda", nombre: "Tienda", papel: "Con oro" },
  { id: "monstruo", nombre: "Monstruos", papel: "Relleno" },
  { id: "mision", nombre: "Misiones", papel: "Complemento" },
  { id: "crafteo", nombre: "Crafteo", papel: "Complemento y comercio" },
  { id: "dungeon", nombre: "Dungeon", papel: "Fuente principal" },
  { id: "heroica", nombre: "Heroicas", papel: "Índice 110" },
  { id: "aurelia", nombre: "Aurelia", papel: "Emblemas del Faro" },
  { id: "raid", nombre: "Raid", papel: "Índice 120" },
];
export const NOMBRE_FUENTE = Object.fromEntries(FUENTES.map((f) => [f.id, f.nombre])) as Record<TipoFuente, string>;
export const CALIDAD: Record<string, string> = { "0": "común", "1": "poco común", "2": "rara", "3": "épica" };

export type FiltroBotin = { tramo: string; ranura: string; clase: number; fuente: string; q: string; desbalance: boolean };

export function leerFiltroBotin(sp: Record<string, string | string[] | undefined>): FiltroBotin {
  const s = (k: string) => (Array.isArray(sp[k]) ? sp[k]![0] : sp[k]) || "";
  const tramo = TRAMOS.some((t) => t.id === s("tramo")) ? s("tramo") : "30-40";
  const clase = Number(s("clase"));
  return {
    tramo,
    ranura: (RANURAS as readonly string[]).includes(s("ranura")) ? s("ranura") : "",
    clase: CLASES.some((c) => c.id === clase) ? clase : 0,
    fuente: FUENTES.some((f) => f.id === s("fuente")) ? s("fuente") : "",
    q: s("q").trim().slice(0, 60),
    desbalance: s("desbalance") === "1",
  };
}

export function consultaBotin(f: Partial<FiltroBotin>): string {
  const p = new URLSearchParams();
  if (f.tramo) p.set("tramo", f.tramo);
  if (f.ranura) p.set("ranura", f.ranura);
  if (f.clase) p.set("clase", String(f.clase));
  if (f.fuente) p.set("fuente", f.fuente);
  if (f.q) p.set("q", f.q);
  if (f.desbalance) p.set("desbalance", "1");
  return p.toString();
}

export type FilaBotin = { o: Objeto; fuentes: Fuente[]; mejor: Fuente; desbalances: Desbalance[] };

/** Escalera de un tramo: por tipo de fuente, rating medio máximo y rango, y cuántos objetos da. */
export function escalera(tramo: string) {
  const fs = D.fuentes.filter((x) => x.tramo === tramo);
  return FUENTES.map((f) => {
    const g = fs.filter((x) => x.tipo === f.id);
    if (!g.length) return null;
    return {
      ...f,
      objetos: new Set(g.map((x) => x.item)).size,
      medio: Math.max(...g.map((x) => x.ratingMedio)),
      min: Math.min(...g.map((x) => x.ratingMin)),
      max: Math.max(...g.map((x) => x.ratingMax)),
    };
  }).filter((x): x is NonNullable<typeof x> => x !== null);
}

export function desbalancesDe(tramo: string) {
  const orden = { alta: 0, media: 1, baja: 2 };
  return D.desbalances.filter((d) => d.tramo === tramo).sort((a, b) => orden[a.gravedad] - orden[b.gravedad]);
}

export function dungeonsDe(tramo: string) {
  return D.dungeons.filter((d) => d.tramo === tramo);
}

/** Cuántos desbalances hay en cada tramo (para la tira de tramos). */
export function cuentaDesbalances(): Record<string, { alta: number; media: number; baja: number }> {
  const r: Record<string, { alta: number; media: number; baja: number }> = {};
  for (const t of TRAMOS) r[t.id] = { alta: 0, media: 0, baja: 0 };
  for (const d of D.desbalances) if (r[d.tramo]) r[d.tramo][d.gravedad]++;
  return r;
}

export function filasBotin(f: FiltroBotin): { filas: FilaBotin[]; total: number } {
  const porItem = new Map<number, Fuente[]>();
  for (const x of D.fuentes) {
    if (x.tramo !== f.tramo) continue;
    if (f.fuente && x.tipo !== f.fuente) continue;
    const l = porItem.get(x.item) ?? [];
    l.push(x);
    porItem.set(x.item, l);
  }
  const des = desbalancesDe(f.tramo);
  const q = f.q.toLowerCase();
  const filas: FilaBotin[] = [];
  for (const [id, fuentes] of porItem) {
    const o = D.objetos[String(id)];
    if (!o) continue;
    if (f.ranura && o.ranura !== f.ranura) continue;
    if (f.clase && !o.clases.includes(f.clase)) continue;
    if (q && !o.nombre.toLowerCase().includes(q) && !o.tibia.toLowerCase().includes(q) && String(id) !== q) continue;
    const d = des.filter((x) => x.items.includes(id));
    if (f.desbalance && !d.length) continue;
    const orden = (t: TipoFuente) => FUENTES.findIndex((x) => x.id === t);
    fuentes.sort((a, b) => orden(b.tipo) - orden(a.tipo) || (b.prob ?? 0) - (a.prob ?? 0));
    const mejor = fuentes.reduce((m, x) => (x.ratingMedio > m.ratingMedio ? x : m), fuentes[0]);
    filas.push({ o, fuentes, mejor, desbalances: d });
  }
  const rk = (r: string) => (RANURAS as readonly string[]).indexOf(r);
  filas.sort((a, b) => b.mejor.ratingMedio - a.mejor.ratingMedio || rk(a.o.ranura) - rk(b.o.ranura) || a.o.nombre.localeCompare(b.o.nombre));
  return { filas, total: porItem.size };
}

export function nombreClases(ids: number[]): string {
  if (ids.length >= 7) return "Todas";
  return CLASES.filter((c) => ids.includes(c.id)).map((c) => c.nombre).join(", ");
}

/** Lo que encontró la auditoría ANTES del balance del 30-oct en este tramo (foto fija, botin-auditoria-antes.json). */
export function auditoriaAntes(tramo: string): Desbalance[] {
  const orden = { alta: 0, media: 1, baja: 2 };
  return (antes.desbalances as Omit<Desbalance, "items">[])
    .filter((d) => d.tramo === tramo)
    .map((d) => ({ ...d, items: [] }))
    .sort((a, b) => orden[a.gravedad] - orden[b.gravedad]);
}
