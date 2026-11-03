// Reglas del equipo que usan a la vez el servidor del panel y el navegador (sin imports de servidor).
// Espejo de server/scripts/equipo/equipo.lua: si allí cambian las columnas, el redondeo de la calidad o el valor
// principal de una pieza, hay que cambiarlo aquí también o la vista previa mentirá.

export const CLASES = [
  { id: 1, nombre: "Hechicero" },
  { id: 2, nombre: "Druida" },
  { id: 3, nombre: "Cazador" },
  { id: 4, nombre: "Guardián" },
  { id: 11, nombre: "Brujo" },
  { id: 12, nombre: "Bardo" },
  { id: 13, nombre: "Gunslinger" },
] as const;
const NOMBRE_CLASE: Record<number, string> = Object.fromEntries(CLASES.map((c) => [c.id, c.nombre]));

/** clases = las que se proponen al elegir el tipo (decisión del 21-oct, como en WoW); null = no se propone nada. */
export const TIPOS = [
  { id: "tela", nombre: "Tela", clases: [1, 2, 11] },
  { id: "cuero", nombre: "Cuero", clases: [3, 12, 13] },
  { id: "placas", nombre: "Placas", clases: [4] },
  { id: "arma", nombre: "Arma", clases: null },
  { id: "escudo", nombre: "Escudo", clases: [4] },
  { id: "libro", nombre: "Libro", clases: [1, 2, 11] },
  { id: "accesorio", nombre: "Accesorio", clases: [] },
] as const satisfies readonly { id: string; nombre: string; clases: readonly number[] | null }[];
export type Tipo = "" | (typeof TIPOS)[number]["id"];
export const NOMBRE_TIPO: Record<string, string> = Object.fromEntries(TIPOS.map((t) => [t.id, t.nombre]));

export function clasesPropuestas(tipo: string): number[] | null {
  const t = TIPOS.find((x) => x.id === tipo);
  return t && t.clases ? [...t.clases] : null;
}

export const RANURAS = [
  { id: "cabeza", nombre: "Cabeza" },
  { id: "cuerpo", nombre: "Cuerpo" },
  { id: "piernas", nombre: "Piernas" },
  { id: "pies", nombre: "Pies" },
  { id: "collar", nombre: "Collar" },
  { id: "anillo", nombre: "Anillo" },
  { id: "mano", nombre: "Mano" },
  { id: "municion", nombre: "Munición" },
] as const;
export const NOMBRE_RANURA: Record<string, string> = Object.fromEntries(RANURAS.map((r) => [r.id, r.nombre]));

/** Bonus que da el objeto al llevarlo puesto (una condición por bonus). La calidad multiplica los positivos. */
export const STATS = [
  { col: "nivel_magico", nombre: "Nivel mágico" },
  { col: "distancia", nombre: "Distancia" },
  { col: "cuerpo", nombre: "Cuerpo a cuerpo" },
  { col: "escudo", nombre: "Escudo" },
  { col: "vida", nombre: "Vida" },
  { col: "mana", nombre: "Maná" },
  { col: "velocidad", nombre: "Velocidad" },
] as const;
/** Se suman al valor de Tibia de la propia pieza. La calidad no los multiplica; su extra va al valor principal. */
export const PIEZA = [
  { col: "armadura", nombre: "Armadura", base: "base_armadura" },
  { col: "defensa", nombre: "Defensa", base: "base_defensa" },
  { col: "ataque", nombre: "Ataque", base: "base_ataque" },
] as const;
export type ColStat = (typeof STATS)[number]["col"];
export type ColPieza = (typeof PIEZA)[number]["col"];
export type ColBonus = ColStat | ColPieza;
export const BONUS: { col: ColBonus; nombre: string }[] = [...STATS, ...PIEZA];

export const LIMITE_BONUS = 1000;
export const NIVEL_MAX = 2000;
export const NOTAS_MAX = 255;

export type ValoresPieza = { tipo: Tipo; clases: number[]; nivel: number; notas: string } & Record<ColBonus, number>;

export type FilaEquipo = ValoresPieza & {
  item_id: number;
  nombre: string;
  ranura: string;
  base_armadura: number;
  base_ataque: number;
  base_defensa: number;
  fuente: string | null;
  actualizado_por: string | null;
  /** actualizado en ms (UNIX): sirve de versión para no pisar el cambio de otra persona. */
  version: number;
};

export type Calidad = { id: number; nombre: string; probabilidad: number; multiplicador: number; extra: number };
export type FilaCalidad = Calidad & { actualizado_por: string | null; version: number };

// ---------- Textos ----------

export function listaClases(ids: readonly number[]): string {
  const t = [...ids].sort((a, b) => a - b).map((id) => NOMBRE_CLASE[id] ?? `clase ${id}`);
  if (t.length === 0) return "Todas las clases";
  if (t.length === 1) return t[0];
  return t.slice(0, -1).join(", ") + " y " + t[t.length - 1];
}

export function clasesDeTexto(csv: string): number[] {
  return (csv.match(/\d+/g) || []).map(Number).sort((a, b) => a - b);
}

export function mayuscula(s: string): string {
  return s.charAt(0).toUpperCase() + s.slice(1);
}

export function conSigno(n: number): string {
  return n > 0 ? `+${n}` : String(n);
}

/** 125 -> «×1.25» (punto decimal, como el resto del panel en es-MX). */
export function factor(multiplicador: number): string {
  return "×" + (multiplicador / 100).toLocaleString("es-MX", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

export function porcentaje(n: number, decimales = 0): string {
  return n.toLocaleString("es-MX", { maximumFractionDigits: decimales }) + " %";
}

// ---------- Validación (la misma en el formulario y en la API) ----------

/** Entero estricto: número entero o texto «-12». Nada de 1e3, 1.5, «12abc» ni vacío. */
export function entero(v: unknown): number | null {
  if (typeof v === "number") return Number.isSafeInteger(v) ? v : null;
  if (typeof v === "string" && /^\s*-?\d{1,7}\s*$/.test(v)) return Number(v.trim());
  return null;
}

function rango(v: unknown, min: number, max: number, errores: Record<string, string>, campo: string): number {
  const n = entero(v);
  if (n === null) errores[campo] = v === "" || v == null ? "Falta el valor (0 si no da nada)." : "Tiene que ser un número entero.";
  else if (n < min || n > max) errores[campo] = `Entre ${min} y ${max}.`;
  return n ?? 0;
}

export function largo(s: string): number {
  return [...s].length; // caracteres (VARCHAR cuenta caracteres, no unidades UTF-16)
}

// ---------- Congruencia (3-nov; espejo de congruencia() en scripts/generar-items.py) ----------
// Una pieza solo da habilidades que usa quien la lleva. Por tipo de armadura manda el tipo (el cuero da distancia aunque
// el Bardo lo comparta); armas, accesorios y piezas sin tipo: lo que usan TODAS sus clases (sin clases = todas: ninguna).

export const HABILIDADES = ["nivel_magico", "distancia", "cuerpo", "escudo"] as const;
type Habilidad = (typeof HABILIDADES)[number];
const NOMBRE_HABILIDAD: Record<Habilidad, string> = {
  nivel_magico: "El nivel mágico", distancia: "La distancia", cuerpo: "El cuerpo a cuerpo", escudo: "El escudo",
};
const HAB_CLASE: Record<number, Habilidad[]> = {
  1: ["nivel_magico"], 2: ["nivel_magico"], 11: ["nivel_magico"], 3: ["distancia"], 13: ["distancia"],
  12: ["nivel_magico", "cuerpo"], 4: ["cuerpo", "escudo"],
};
const TIPO_HAB: Record<string, Habilidad[]> = {
  tela: ["nivel_magico"], libro: ["nivel_magico"], cuero: ["distancia"], placas: ["cuerpo", "escudo"], escudo: ["escudo", "cuerpo"],
};

export function habilidadesPermitidas(tipo: string, clases: readonly number[]): Set<Habilidad> {
  if (TIPO_HAB[tipo]) return new Set(TIPO_HAB[tipo]);
  if (!clases.length) return new Set();
  return new Set(HABILIDADES.filter((h) => clases.every((c) => (HAB_CLASE[c] || []).includes(h))));
}

function textoPermitidas(p: Set<Habilidad>): string {
  if (!p.size) return "aquí solo valen vida, maná, velocidad, armadura, defensa y ataque (o elige las clases)";
  return "aquí vale " + [...p].map((h) => NOMBRE_HABILIDAD[h].replace(/^El |^La /, "").toLowerCase()).join(" y ");
}

export function validarPieza(e: unknown): { valores: ValoresPieza | null; errores: Record<string, string> } {
  const errores: Record<string, string> = {};
  if (!e || typeof e !== "object" || Array.isArray(e)) return { valores: null, errores: { general: "Datos no válidos." } };
  const o = e as Record<string, unknown>;

  const tipo = o.tipo;
  if (typeof tipo !== "string" || (tipo !== "" && !TIPOS.some((t) => t.id === tipo))) errores.tipo = "Tipo desconocido.";

  let clases: number[] = [];
  if (!Array.isArray(o.clases)) errores.clases = "Lista de clases no válida.";
  else {
    const ids = o.clases.map(entero);
    if (ids.some((id) => id === null || !NOMBRE_CLASE[id])) errores.clases = "Solo valen Hechicero (1), Druida (2), Cazador (3), Guardián (4), Brujo (11), Bardo (12) y Gunslinger (13).";
    else clases = [...new Set(ids as number[])].sort((a, b) => a - b);
  }

  const nivel = rango(o.nivel, 0, NIVEL_MAX, errores, "nivel");
  const bonus = {} as Record<ColBonus, number>;
  for (const b of BONUS) bonus[b.col] = rango(o[b.col], -LIMITE_BONUS, LIMITE_BONUS, errores, b.col);

  let notas = "";
  if (typeof o.notas !== "string") errores.notas = "Las notas tienen que ser texto.";
  else {
    notas = o.notas.trim();
    if (largo(notas) > NOTAS_MAX) errores.notas = `Máximo ${NOTAS_MAX} caracteres (llevas ${largo(notas)}).`;
  }

  if (!errores.tipo && !errores.clases) {
    const permitidas = habilidadesPermitidas(tipo as string, clases);
    for (const h of HABILIDADES) {
      if (bonus[h] > 0 && !permitidas.has(h))
        errores[h] = `${NOMBRE_HABILIDAD[h]} no sirve a quien lleva esta pieza: ${textoPermitidas(permitidas)}.`;
    }
  }

  if (Object.keys(errores).length) return { valores: null, errores };
  return { valores: { tipo: tipo as Tipo, clases, nivel, notas, ...bonus }, errores };
}

export const PROB_MAX = 100;
export const MULT_MAX = 1000;
export const NOMBRE_CALIDAD_MAX = 20;

/** Las tres calidades a la vez; las claves de error son «<id>.<campo>». */
export function validarCalidades(e: unknown, ids: readonly number[]): { valores: Calidad[] | null; errores: Record<string, string> } {
  const errores: Record<string, string> = {};
  if (!Array.isArray(e) || e.length !== ids.length) return { valores: null, errores: { general: `Hacen falta las ${ids.length} calidades.` } };
  const valores: Calidad[] = [];
  const vistos = new Set<number>();
  for (const x of e) {
    const o = (x && typeof x === "object" ? x : {}) as Record<string, unknown>;
    const id = entero(o.id);
    if (id === null || !ids.includes(id) || vistos.has(id)) {
      errores.general = "Calidad desconocida o repetida.";
      continue;
    }
    vistos.add(id);
    let nombre = "";
    if (typeof o.nombre !== "string" || !o.nombre.trim()) errores[`${id}.nombre`] = "Falta el nombre.";
    else {
      nombre = o.nombre.trim();
      if (largo(nombre) > NOMBRE_CALIDAD_MAX) errores[`${id}.nombre`] = `Máximo ${NOMBRE_CALIDAD_MAX} caracteres.`;
    }
    valores.push({
      id,
      nombre,
      probabilidad: rango(o.probabilidad, 0, PROB_MAX, errores, `${id}.probabilidad`),
      multiplicador: rango(o.multiplicador, 0, MULT_MAX, errores, `${id}.multiplicador`),
      extra: rango(o.extra, -LIMITE_BONUS, LIMITE_BONUS, errores, `${id}.extra`),
    });
  }
  if (!Object.keys(errores).length && valores.reduce((s, c) => s + c.probabilidad, 0) < 1)
    errores.general = "Alguna calidad tiene que poder salir: la suma de probabilidades no puede ser 0.";
  if (Object.keys(errores).length) return { valores: null, errores };
  return { valores: valores.sort((a, b) => a.id - b.id), errores };
}

// ---------- Efecto real en el juego (equipo.lua: bonusDe, ajustarPieza, principal) ----------

/**
 * Valor de la pieza que recibe el extra de la calidad. El juego lo decide con el tipo de arma de Tibia (ItemType), que no
 * está en la tabla; aquí se deduce: escudos y libros (WEAPON_SHIELD) -> defensa; con ataque o arco/ballesta
 * (WEAPON_DISTANCE, ataque 0 en Tibia) -> ataque; con armadura -> armadura; varitas, carcaj, anillos... -> ninguno.
 */
export function principal(p: { tipo: string; ranura: string; nombre: string; base_ataque: number; base_armadura: number }): ColPieza | null {
  if (p.tipo === "escudo" || p.tipo === "libro") return "defensa";
  if (p.base_ataque > 0 || (p.ranura === "mano" && /\b(bow|crossbow|snowball)\b/i.test(p.nombre))) return "ataque";
  if (p.base_armadura > 0) return "armadura";
  return null;
}

export type Efecto = { stats: Record<ColStat, number>; pieza: Record<ColPieza, number> };

/** Lo que da la pieza con una calidad (null = sin calidad: kit, tienda, crafteo común). Mismo cálculo entero que el Lua. */
export function efecto(
  v: Record<ColBonus, number>,
  base: { base_armadura: number; base_ataque: number; base_defensa: number },
  princ: ColPieza | null,
  c: Calidad | null,
): Efecto {
  const m = c ? c.multiplicador : 100;
  const stats = {} as Record<ColStat, number>;
  for (const s of STATS) {
    const x = v[s.col];
    // igual que bonusDe en server/scripts/equipo/equipo.lua: en enteros, redondeo al más cercano (10 × 115 % → 12)
    stats[s.col] = x > 0 ? Math.floor((x * m + 50) / 100) : x; // la calidad no agranda un castigo
  }
  const pieza = {} as Record<ColPieza, number>;
  for (const s of PIEZA) {
    const suma = v[s.col] + (c && s.col === princ ? c.extra : 0);
    pieza[s.col] = suma !== 0 ? Math.max(0, base[s.base] + suma) : base[s.base];
  }
  return { stats, pieza };
}

// ---------- Cambios (formulario y registro) ----------

export type Cambio = { campo: string; antes: string; despues: string };

function textoValor(campo: string, v: unknown): string {
  if (campo === "tipo") return v ? NOMBRE_TIPO[String(v)] ?? String(v) : "Sin tipo";
  if (campo === "clases") return listaClases(Array.isArray(v) ? (v as number[]) : clasesDeTexto(String(v ?? "")));
  if (campo === "notas") return v ? `«${String(v)}»` : "sin notas";
  return String(v);
}

const ETIQUETA: Record<string, string> = {
  tipo: "Tipo",
  clases: "Clases",
  nivel: "Nivel mínimo",
  notas: "Notas",
  ...Object.fromEntries(BONUS.map((b) => [b.col, b.nombre])),
};

export const CAMPOS_PIEZA = ["tipo", "clases", "nivel", ...BONUS.map((b) => b.col), "notas"] as const;

/** Diferencias entre dos juegos de valores de una pieza (solo los campos que cambian). */
export function cambiosPieza(antes: Partial<Record<string, unknown>>, despues: Partial<Record<string, unknown>>): Cambio[] {
  const igual = (a: unknown, b: unknown) => (Array.isArray(a) || Array.isArray(b) ? String(a) === String(b) : a === b);
  return Object.keys(despues)
    .filter((k) => k in ETIQUETA && !igual(antes[k], despues[k]))
    .map((k) => ({ campo: ETIQUETA[k], antes: textoValor(k, antes[k]), despues: textoValor(k, despues[k]) }));
}

// ---------- Filtros de la lista (GET) ----------

export const POR_PAGINA = 100;
export const ORDENES = [
  { id: "nombre", nombre: "Por nombre" },
  { id: "nivel", nombre: "Por nivel" },
  { id: "recientes", nombre: "Editados primero" },
  { id: "id", nombre: "Por id" },
] as const;
export type Orden = (typeof ORDENES)[number]["id"];

export type Filtro = {
  q: string;
  ranura: string;
  tipo: string; // "" = cualquiera, "sin" = sin tipo
  clase: number; // 0 = cualquiera
  existe: boolean; // solo lo que se consigue hoy en el juego (fuente no nula)
  bonus: boolean; // solo con algún bonus
  orden: Orden;
  p: number;
};

type Sp = Record<string, string | string[] | undefined>;
const uno = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v) || "";

/** Todo lo que llega por GET pasa por listas cerradas; lo desconocido se descarta. */
export function leerFiltro(sp: Sp): Filtro {
  const ranura = uno(sp.ranura);
  const tipo = uno(sp.tipo);
  const clase = Number(uno(sp.clase));
  const orden = uno(sp.orden);
  const p = Number(uno(sp.p));
  // «existe» va marcado por defecto: el formulario manda todos=1 al desmarcarlo (o, sin JavaScript, f=1 sin existe=1).
  const existe = uno(sp.todos) === "1" ? false : uno(sp.f) === "1" ? uno(sp.existe) === "1" : true;
  return {
    q: uno(sp.q).trim().slice(0, 60),
    ranura: RANURAS.some((r) => r.id === ranura) ? ranura : "",
    tipo: tipo === "sin" || TIPOS.some((t) => t.id === tipo) ? tipo : "",
    clase: Number.isInteger(clase) && NOMBRE_CLASE[clase] ? clase : 0,
    existe,
    bonus: uno(sp.bonus) === "1",
    orden: ORDENES.some((o) => o.id === orden) ? (orden as Orden) : "nombre",
    p: Number.isInteger(p) && p > 1 && p < 10000 ? p : 1,
  };
}

/** Consulta limpia (sin valores por defecto) para la URL de la lista. */
export function consultaDe(f: Filtro, p = f.p): string {
  const u = new URLSearchParams();
  if (f.q) u.set("q", f.q);
  if (f.ranura) u.set("ranura", f.ranura);
  if (f.tipo) u.set("tipo", f.tipo);
  if (f.clase) u.set("clase", String(f.clase));
  if (!f.existe) u.set("todos", "1");
  if (f.bonus) u.set("bonus", "1");
  if (f.orden !== "nombre") u.set("orden", f.orden);
  if (p > 1) u.set("p", String(p));
  return u.toString();
}
