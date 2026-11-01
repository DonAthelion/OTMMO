// Kit de plantillas paramétricas para ciudades (fase A del rediseño de Vigilia; vault OT-MMO/mapas/vigilia-rediseno.md).
//
// No toca ningún mapa: cada plantilla devuelve un PLAN (lista de operaciones en coordenadas locales) que el generador
// de la fase B traduce a llamadas de YATME (lib_plantilla.mts / MapMutator) y que validarPlan() comprueba antes.
//
//   import { ESTILOS, PLANTILLAS, rng, validarPlan } from '../kit/kit.mts'
//   const plan = PLANTILLAS.taberna({ w: 13, h: 9, pisos: 2 }, ESTILOS.venore, rng(42))
//
// Las cifras NO están escritas a mano: salen de reglas-tibia.json (medir_ciudades.py sobre el mapa global de Tibia) y
// los muebles de cada tipo de sala, de paletas.json (generar_paletas.py: ids medidos que existen en el cliente VALDREN).
// Coordenadas: x hacia el este, y hacia el sur, z = planta (0 = calle, 1 = primer piso: z absoluto − 1; −1 = sótano).
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const AQUI = path.dirname(fileURLToPath(import.meta.url))
export const REGLAS = JSON.parse(fs.readFileSync(path.join(AQUI, 'reglas-tibia.json'), 'utf8'))
export const PALETAS = JSON.parse(fs.readFileSync(path.join(AQUI, 'paletas.json'), 'utf8'))
const MULTIPIEZA = new Set<number>(JSON.parse(fs.readFileSync(path.join(AQUI, 'reglas-compuestos.json'), 'utf8')).flatMap((r:any) => r.tiles.flatMap((t:any) => t.ids)))
const SALAS = REGLAS.salas_global as Record<string, any>
// lado del muro de cada mueble de pared, medido en Tibia (scripts/referencia/medir_muebles.py)
const MUEBLES_PARED = JSON.parse(fs.readFileSync(path.join(AQUI, 'reglas-muebles.json'), 'utf8')).pared as Record<string, any>
/** Lados de muro que Tibia usa para el id (≥ 20 % de las veces); null = no es mueble de pared (vale en cualquier sitio). */
export function ladosDePared(id: number): string[] | null {
  const r = MUEBLES_PARED[id]; if (!r || r.n < 15) return null
  return Object.entries(r.reparto as Record<string, number>).filter(([, n]) => n / r.n >= 0.2).map(([d]) => d)
}
const MUEBLES = PALETAS.muebles as Record<string, Record<string, number[]>>

// ── Tipos ────────────────────────────────────────────────────────────────────────────────────────────────────────
export type Lado = 'N' | 'S' | 'E' | 'O'
export type Op =
  | { t: 'suelo'; x: number; y: number; z: number; b: string }                       // brocha de suelo
  | { t: 'muro'; x: number; y: number; z: number; b: string }                        // brocha de muro (esquinas: YATME)
  | { t: 'puerta'; x: number; y: number; z: number; b: string; casa?: boolean }      // puerta normal de la brocha
  | { t: 'ventana'; x: number; y: number; z: number; b: string }
  | { t: 'obj'; x: number; y: number; z: number; id: number; bloquea: boolean; uso?: boolean; cat: string }
  | { t: 'colgar'; x: number; y: number; z: number; que: string; lado: 'N' | 'O' }   // en la casilla del muro
  | { t: 'doodad'; x: number; y: number; z: number; b: string; huella: [number, number][]; cat: string }
  | { t: 'mesa'; x: number; y: number; z: number; b: string }                        // brocha «table» (mostrador)
  | { t: 'alfombra'; x: number; y: number; z: number; b: string }                   // brocha de alfombra (bordes solos)
  | { t: 'tejado'; x: number; y: number; z: number; b: string }
  | { t: 'escalera'; x: number; y: number; z: number }                               // 1958 sube a (x, y-1, z+1)
  | { t: 'ancla'; x: number; y: number; z: number; que: string }                     // NPC, buzón, estación, templo…
export interface Sala { tipo: string; r: [number, number, number, number]; z: number }
export interface Plan { tipo: string; estilo: string; w: number; h: number; pisos: number; ops: Op[]; salas: Sala[]; puertas: [number, number, number][] }
export type Azar = () => number

/** Generador con semilla (mulberry32): misma semilla, mismo edificio. */
export function rng(semilla: number): Azar {
  let s = semilla >>> 0 || 1
  return () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
}
const elegir = <X,>(a: Azar, l: X[]) => l[Math.floor(a() * l.length)]
const entre = (a: Azar, lo: number, hi: number) => lo + Math.floor(a() * (hi - lo + 1))

// ── Estilos (paletas) ────────────────────────────────────────────────────────────────────────────────────────────
// Base medida (paletas.json) + lo que el código no puede deducir (qué brocha de tejado, cama o fuente le va).
export interface Estilo {
  id: string; ciudad: string; muro: string; muro_noble: string; muro_interior: string
  suelo_calle: string; suelo_plaza: string; suelo_casa: string; suelo_servicio: string; suelo_noble: string
  tejado: string; mostrador: string; cama: string; fuente: string; pozo: string; banco_calle: string; estatua: string
  farola: number; buzon: number; papelera: number; arboles: number[]; flores: number[]; barriles: number[]; cajas: number[]
  cartel_calle: number[]; reconocible: string
}
const base = (ciudad: string) => PALETAS.ciudades[ciudad] ?? {}
const veg = (c: string, def: number[]) => (base(c).vegetacion ?? []).filter((i: number) => i < 30000).slice(0, 5).concat(def).slice(0, 5)
const urb = (c: string, k: string, def: number[]) => base(c).urbano?.[k]?.length ? base(c).urbano[k] : def
function estilo(id: string, ciudad: string, o: Partial<Estilo>): Estilo {
  const b = base(ciudad)
  return {
    id, ciudad, muro: b.muro?.[0] ?? 'stone wall', muro_noble: b.muro?.[1] ?? b.muro?.[0] ?? 'stone wall', muro_interior: b.muro?.[0] ?? 'stone wall',
    suelo_calle: b.suelo_calle?.[0] ?? 'cobblestone', suelo_plaza: b.suelo_calle?.[1] ?? b.suelo_calle?.[0] ?? 'cobblestone',
    suelo_casa: b.suelo_interior?.[0] ?? 'wooden floor', suelo_servicio: b.suelo_interior?.[1] ?? 'gray stone tiles', suelo_noble: 'white marble floor',
    tejado: 'plano', mostrador: 'wooden counter', cama: 'normal bed', fuente: 'normal fountain - on', pozo: 'water well',
    banco_calle: 'bench', estatua: 'knight statue', farola: urb(ciudad, 'farola', [2109])[0], buzon: 3501, papelera: 2526,
    arboles: veg(ciudad, [3682, 3614]), flores: urb(ciudad, 'flores', [3657, 3654, 3656]), barriles: urb(ciudad, 'barril', [2523, 2519]),
    cajas: urb(ciudad, 'caja', [2471, 2473]), cartel_calle: urb(ciudad, 'cartel', [2021, 2022]), reconocible: '', ...o, muro_interior: o.muro_interior ?? o.muro ?? b.muro?.[0] ?? 'stone wall',
  }
}
export const ESTILOS: Record<string, Estilo> = {
  edron: estilo('edron', 'Edron', { muro: 'stone wall', muro_noble: 'marble wall', suelo_calle: 'dark cobblestone', suelo_plaza: 'gray stone tiles', tejado: 'pizarra', estatua: 'king statue', reconocible: 'piedra clara y mármol, techos de pizarra, arcos y columnas; casas apretadas en manzanas de ~80 casillas; agua de bahía' }),
  thais: estilo('thais', 'Thais', { muro: 'framework wall', muro_noble: 'stone wall', suelo_calle: 'cobblestone', suelo_plaza: 'cobblestone', tejado: 'ladrillo', reconocible: 'capital medieval gris: muralla con torres, calles empedradas de 4, entramado (framework) en las casas, pozos y fuentes en cruces' }),
  venore: estilo('venore', 'Venore', { muro: 'venore wall', muro_noble: 'brick wall', suelo_calle: 'wooden floor', suelo_plaza: 'mossy floor', suelo_servicio: 'drab tiled stone floor', mostrador: 'venorean wooden counter', cama: 'venorean bed', banco_calle: 'venorean bench', tejado: 'venore', reconocible: 'ciudad mercante sobre pantano: canales, pasarelas de madera, ladrillo, almacenes enormes (casas p50 99), barriles y cajas en la calle' }),
  carlin: estilo('carlin', 'Carlin', { muro: 'dark framework wall', muro_noble: 'limestone wall', suelo_calle: 'yellow pavement', suelo_casa: 'carlin wooden floor', tejado: 'madera', estatua: 'amazon statue', reconocible: 'entramado oscuro y piedra caliza, pavimento amarillo, jardines y estatuas, buzones abundantes (1 cada 10 casas)' }),
  abdendriel: estilo('abdendriel', "Ab'Dendriel", { muro: 'wood wall', muro_noble: 'wood wall', suelo_calle: 'forest floor', suelo_plaza: 'dirt', suelo_casa: 'dirt', tejado: 'elfo', banco_calle: 'leaf bench', cama: 'green bed', reconocible: 'casas dentro de árboles (muro de árbol, techo de hojas), calles de 2 entre árboles (17 árboles por 100 de calle) y flores (5 por 100)' }),
  kazordoon: estilo('kazordoon', 'Kazordoon', { muro: 'alabaster wall', muro_noble: 'alabaster wall', suelo_calle: 'black marble floor', suelo_plaza: 'white marble floor', suelo_casa: 'gray stone tiles', tejado: 'roca', estatua: 'dwarven king statue', reconocible: 'ciudad DENTRO de la montaña: pisos 7-13, puentes sobre lava, salas excavadas, mármol negro/blanco, sin vegetación' }),
  ankrahmun: estilo('ankrahmun', 'Ankrahmun', { muro: 'egypt wall', muro_noble: 'egypt stone wall', suelo_calle: 'sand', suelo_plaza: 'dark sandstone', suelo_casa: 'dark tiled sandstone', tejado: 'arenisca', estatua: 'cobra statue', fuente: 'golden fountain', reconocible: 'desierto: pirámides y tumbas, arena (81 %), techos planos de arenisca, palmeras junto al río; 18 buzones (1 cada 7 casas)' }),
  darashia: estilo('darashia', 'Darashia', { muro: 'marble wall', muro_noble: 'marble wall', suelo_calle: 'dry earth', suelo_plaza: 'sand', suelo_casa: 'white marble floor', tejado: 'plano', reconocible: 'oasis blanco: muros de piedra blanca, mármol, palmeras y pozos; casas sueltas en arena' }),
  porthope: estilo('porthope', 'Port Hope', { muro: 'bamboo wall', muro_noble: 'bamboo wall', suelo_calle: 'dark wooden floor', suelo_plaza: 'dark wooden floor', suelo_casa: 'dark wooden floor', tejado: 'bambu', cama: 'hay bed', reconocible: 'selva: bambú y techo de paja, pasarelas de madera elevadas (piso 6), empalizada, antorchas en la calle' }),
  libertybay: estilo('libertybay', 'Liberty Bay', { muro: 'marble wall', muro_noble: 'marble wall', suelo_calle: 'cobblestone', tejado: 'plano', reconocible: 'puerto colonial: piedra blanca, palmeras, muelles y anclas, buzón cada 6 casas' }),
  svargrond: estilo('svargrond', 'Svargrond', { muro: 'wooden wall', muro_noble: 'ornamented wooden wall', suelo_calle: 'snow', suelo_plaza: 'dirt', tejado: 'piel', cama: 'hay bed', fuente: 'snow fountain', reconocible: 'nórdica: madera tallada y pieles, nieve (36 %), muelles y redes; 16 buzones (1 cada 4 casas); arena (Svargrond Arena)' }),
  yalahar: estilo('yalahar', 'Yalahar', { muro: 'marble wall', muro_noble: 'stone wall4', suelo_calle: 'sandstone', suelo_plaza: 'sandstone', suelo_casa: 'shiny white marble floor3', tejado: 'plano', reconocible: 'metrópoli por barrios temáticos amurallados (arena y zoo, cementerio, alquimistas, fábrica, magos…) alrededor de un centro de mármol; más farolas (1,6 por 100 de calle)' }),
  rathleton: estilo('rathleton', 'Rathleton', { muro: 'oramond wall', muro_noble: 'oramond wall', suelo_calle: 'oramond pavement', suelo_plaza: 'gray stone tiles', suelo_casa: 'dark parquet floor', tejado: 'oramond', reconocible: 'ciudad alta en terrazas (pisos 5-7), barriles por todas partes (1,8 por 100 de calle), mesas en la calle' }),
  issavi: estilo('issavi', 'Issavi', { muro: 'stone wall (bege)', muro_noble: 'egypt wall', suelo_calle: 'tiled sandstone floor', suelo_plaza: 'sandstone', suelo_casa: 'tiled sandstone floor', tejado: 'arenisca', reconocible: 'ciudad de río y juncos en arenisca, muchas estatuas (0,8 por 100), bancos y sillas en la calle' }),
}

// ── Reglas de muebles por tipo de sala (medidas) ─────────────────────────────────────────────────────────────────
// Dónde va cada categoría: pared (en la casilla del muro N/O), contra (pegado a un muro, dentro), centro, esquina.
const DONDE: Record<string, 'colgar' | 'contra' | 'centro'> = {
  antorcha_pared: 'colgar', cuadro: 'colgar', cartel: 'colgar', estandarte: 'colgar', lampara: 'colgar',
  cama: 'contra', armario: 'contra', estanteria: 'contra', caja: 'contra', barril: 'contra', horno: 'contra', yunque: 'contra',
  deposito: 'contra', altar: 'contra', estatua: 'contra', flores: 'contra', cubo_basura: 'contra', mostrador: 'contra', buzon: 'contra',
  mesa: 'centro', silla: 'centro', alfombra: 'centro', libro: 'centro',
}
const COLGAR: Record<string, string> = { antorcha_pared: 'antorcha', cuadro: 'cuadro', cartel: 'pizarra', estandarte: 'tapiz', lampara: 'lampara' }
/** Para cada categoría medida en el tipo de sala: probabilidad de que aparezca y cuántas (media en Tibia). */
export function receta(tipo: string) {
  const s = SALAS[tipo]; if (!s) return []
  return Object.entries(s.categorias as Record<string, any>).map(([cat, v]) => ({ cat, p: v.en_pct_salas as number, n: v.media as number, ids: MUEBLES[tipo]?.[cat] ?? [] }))
}

// ── Motor común ──────────────────────────────────────────────────────────────────────────────────────────────────
class Obra {
  ops: Op[] = []; salas: Sala[] = []; puertas: [number, number, number][] = []
  ocupado = new Set<string>(); suelo = new Set<string>(); muros = new Set<string>(); libre = new Set<string>()
  constructor(public tipo: string, public e: Estilo, public a: Azar, public w: number, public h: number, public pisos: number) {}
  k = (x: number, y: number, z: number) => `${x},${y},${z}`
  piso(r: [number, number, number, number], z: number, b: string) { for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) { this.ops.push({ t: 'suelo', x, y, z, b }); this.suelo.add(this.k(x, y, z)) } }
  muro(x: number, y: number, z: number, b: string) { if (this.muros.has(this.k(x, y, z))) return; this.muros.add(this.k(x, y, z)); this.suelo.delete(this.k(x, y, z)); this.ops.push({ t: 'muro', x, y, z, b }) }
  caja(r: [number, number, number, number], z: number, b: string) {   // muro sobre el borde del rectángulo
    for (let x = r[0]; x <= r[2]; x++) { this.muro(x, r[1], z, b); this.muro(x, r[3], z, b) }
    for (let y = r[1]; y <= r[3]; y++) { this.muro(r[0], y, z, b); this.muro(r[2], y, z, b) }
  }
  hueco(x: number, y: number, z: number, b: string, casa = false, exterior = true) {
    this.ops = this.ops.filter(o => !(o.t === 'muro' && o.x === x && o.y === y && o.z === z))
    this.muros.delete(this.k(x, y, z)); this.suelo.add(this.k(x, y, z)); this.ops.push({ t: 'puerta', x, y, z, b, casa })
    if (exterior) this.puertas.push([x, y, z]); this.reservarAlrededor(x, y, z)
  }
  /** Entrada sin puerta (templos de Tibia: vano en el muro, a menudo con columnas y escalinata). */
  vano(x: number, y: number, z: number, suelo: string) {
    this.ops = this.ops.filter(o => !(o.t === 'muro' && o.x === x && o.y === y && o.z === z))
    this.muros.delete(this.k(x, y, z)); this.piso([x, y, x, y], z, suelo); this.puertas.push([x, y, z]); this.reservarAlrededor(x, y, z)
  }
  reservarAlrededor(x: number, y: number, z: number) { for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) this.libre.add(this.k(x + dx, y + dy, z)) }
  ventanas(z: number, b: string, cada = 4) {   // en muros exteriores N y O (los que se ven), sin tocar esquinas ni puertas
    for (let x = 2; x < this.w - 2; x += cada) if (this.muros.has(this.k(x, 0, z))) { this.ops.push({ t: 'ventana', x, y: 0, z, b }) }
    for (let y = 2; y < this.h - 2; y += cada) if (this.muros.has(this.k(0, y, z))) { this.ops.push({ t: 'ventana', x: 0, y, z, b }) }
  }
  tejado(z: number) { for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) this.ops.push({ t: 'tejado', x, y, z, b: this.e.tejado }) }
  puede(x: number, y: number, z: number) { const k = this.k(x, y, z); return this.suelo.has(k) && !this.ocupado.has(k) && !this.libre.has(k) }
  obj(x: number, y: number, z: number, id: number, cat: string, bloquea = true, uso = false) { this.ops.push({ t: 'obj', x, y, z, id, bloquea, uso, cat }); if (bloquea) this.ocupado.add(this.k(x, y, z)) }
  ancla(x: number, y: number, z: number, que: string) { this.ops.push({ t: 'ancla', x, y, z, que }); this.reservarAlrededor(x, y, z) }
  escalera(x: number, y: number, z: number) {   // necesita (x, y+1) libre abajo y (x, y-1) pisable arriba
    this.ops.push({ t: 'escalera', x, y, z }); this.ocupado.add(this.k(x, y, z)); this.libre.add(this.k(x, y + 1, z)); this.libre.add(this.k(x, y - 1, z + 1)); this.libre.add(this.k(x, y, z + 1))
  }
  /** Amuebla una sala con la receta medida de su tipo (probabilidad y cantidad de cada categoría). */
  amueblar(s: Sala, extra: Record<string, number> = {}) {
    this.salas.push(s)
    const [x0, y0, x1, y1] = s.r, z = s.z, a = this.a
    const pared = (): [number, number][] => { const c: [number, number][] = []; for (let x = x0; x <= x1; x++) { c.push([x, y0]); c.push([x, y1]) } for (let y = y0 + 1; y < y1; y++) { c.push([x0, y]); c.push([x1, y]) } return c.filter(([x, y]) => this.puede(x, y, z)) }
    const muroN = (): [number, number][] => { const c: [number, number][] = []; for (let x = x0; x <= x1; x++) if (this.muros.has(this.k(x, y0 - 1, z))) c.push([x, y0 - 1]); return c }
    const muroO = (): [number, number][] => { const c: [number, number][] = []; for (let y = y0; y <= y1; y++) if (this.muros.has(this.k(x0 - 1, y, z))) c.push([x0 - 1, y]); return c }
    const colgados = new Set<string>()
    const colgar = (que: string) => {
      const lado = this.a() < 0.5 ? 'N' : 'O'; let op = (lado === 'N' ? muroN() : muroO()).filter(([x, y]) => !colgados.has(`${x},${y}`)); let ld: 'N' | 'O' = lado
      if (!op.length) { ld = lado === 'N' ? 'O' : 'N'; op = (ld === 'N' ? muroN() : muroO()).filter(([x, y]) => !colgados.has(`${x},${y}`)) }
      if (!op.length) return false
      const [x, y] = elegir(a, op); colgados.add(`${x},${y}`); this.ops.push({ t: 'colgar', x, y, z, que, lado: ld }); return true
    }
    // Luz (I4): Tibia tiene luz en el 61-88 % de las salas y ~1 cada p50 casillas; aquí siempre ≥ 1 si la sala pasa de 9
    const area = (x1 - x0 + 1) * (y1 - y0 + 1), rs = SALAS[s.tipo]
    const nl = area > 9 ? Math.max(1, Math.round(area / (rs?.casillas_por_luz?.p50 ?? 16))) : 0
    for (let i = 0; i < nl; i++) colgar(i % 3 === 2 ? 'lampara' : 'antorcha')
    for (const r of receta(s.tipo)) {
      if (r.cat === 'antorcha_pared' || r.cat === 'lampara') continue
      const n = extra[r.cat] ?? (a() < r.p ? Math.max(1, Math.round(r.n * (0.7 + 0.6 * a()))) : 0)
      for (let i = 0; i < n; i++) {
        const d = DONDE[r.cat]
        if (d === 'colgar' && COLGAR[r.cat]) { colgar(COLGAR[r.cat]); continue }
        if (!r.ids.length || r.cat === 'mostrador' || r.cat === 'silla' || r.cat === 'mesa') continue   // mesas y mostradores: composiciones aparte
        const c = d === 'centro' ? this.centro(s) : pared()
        if (!c.length) break
        // mueble de pared: un id cuyo lado de muro (medido en Tibia) coincida con el de la casilla
        const lados = (x: number, y: number) => [x === x0 ? 'O' : '', x === x1 ? 'E' : '', y === y0 ? 'N' : '', y === y1 ? 'S' : ''].filter(Boolean)
        const opciones = c.flatMap(([x, y]) => r.ids.filter(id => r.cat === 'cama' || !MULTIPIEZA.has(id)).filter(id => { const l = ladosDePared(id); return !l || l.some(q => lados(x, y).includes(q)) }).map(id => [x, y, id] as [number, number, number]))
        if (!opciones.length) continue
        const [x, y, idElegido] = elegir(a, opciones)
        if (r.cat === 'cama') { if (this.puede(x, y + 1, z) && y + 1 <= y1) { this.ops.push({ t: 'doodad', x, y, z, b: this.e.cama, huella: [[0, 0], [0, 1]], cat: 'cama' }); this.ocupado.add(this.k(x, y, z)); this.ocupado.add(this.k(x, y + 1, z)) } continue }
        this.obj(x, y, z, idElegido, r.cat, !['flores', 'alfombra', 'libro'].includes(r.cat), r.cat === 'deposito' || r.cat === 'buzon')
      }
    }
    // Relleno hasta la mediana de Tibia (I1): objetos/casilla p50 del tipo; elige categorías «contra» por su media
    const meta = Math.round(area * (rs?.objetos_por_casilla?.p50 ?? 0.3))
    const cuenta = () => this.ops.filter(o => (o.t === 'obj' || o.t === 'colgar' || o.t === 'doodad' || o.t === 'mesa') && o.z === z && o.x >= x0 - 1 && o.x <= x1 + 1 && o.y >= y0 - 1 && o.y <= y1 + 1).length
    const relleno = receta(s.tipo).filter(r => r.ids.length && DONDE[r.cat] === 'contra' && !['deposito', 'buzon', 'mostrador', 'cama', 'yunque', 'horno', 'altar', 'cubo_basura'].includes(r.cat) && (extra[r.cat] ?? 1) > 0)
    for (let i = 0; i < 40 && relleno.length && cuenta() < meta; i++) {
      const tot = relleno.reduce((t, r) => t + r.n, 0); let u = a() * tot; const r = relleno.find(q => (u -= q.n) <= 0) ?? relleno[0]
      const lados = (x: number, y: number) => [x === x0 ? 'O' : '', x === x1 ? 'E' : '', y === y0 ? 'N' : '', y === y1 ? 'S' : ''].filter(Boolean)
      const c = pared().flatMap(([x, y]) => r.ids.filter(id => r.cat === 'cama' || !MULTIPIEZA.has(id)).filter(id => { const l = ladosDePared(id); return !l || l.some(q => lados(x, y).includes(q)) }).map(id => [x, y, id] as [number, number, number]))
      if (!c.length) { if (!colgar(elegir(a, ['cuadro', 'tapiz', 'pizarra']))) break; continue }
      const [x, y, idR] = elegir(a, c); this.obj(x, y, z, idR, r.cat, r.cat !== 'flores')
    }
  }
  centro(s: Sala): [number, number][] { const c: [number, number][] = []; for (let y = s.r[1] + 1; y < s.r[3]; y++) for (let x = s.r[0] + 1; x < s.r[2]; x++) if (this.puede(x, y, s.z)) c.push([x, y]); return c }
  /** Mesa con sillas mirando a ella (2358 mesa al N, 2359 al E, 2360 al S, 2361 al O; guía §4.2). */
  mesaSillas(x: number, y: number, z: number, larga = false) {
    const xs = larga ? [x, x + 1, x + 2] : [x]
    if (!xs.every(xx => this.puede(xx, y, z) && this.puede(xx, y - 1, z) && this.puede(xx, y + 1, z))) return false
    const ids = larga ? [2326, 2323, 2331] : [elegir(this.a, [2315, 2316, 2319])]
    xs.forEach((xx, i) => this.obj(xx, y, z, ids[i], 'mesa'))
    for (const xx of xs) { this.obj(xx, y - 1, z, 2360, 'silla', false); this.obj(xx, y + 1, z, 2358, 'silla', false) }
    return true
  }
  /** Mostrador de pared a pared con el NPC detrás (I6, I12): horizontal en la fila y, de x0 a x1, hueco en xh. */
  mostrador(x0: number, x1: number, y: number, z: number, npc: string, xh?: number) {
    for (let x = x0; x <= x1; x++) if (x !== xh) { this.ops.push({ t: 'mesa', x, y, z, b: this.e.mostrador }); this.ocupado.add(this.k(x, y, z)) }
    const xn = Math.round((x0 + x1) / 2); this.ancla(xn, y - 1, z, `npc:${npc}`)
    for (let x = x0; x <= x1; x++) this.libre.add(this.k(x, y + 1, z))   // delante, sitio para hablarle
  }
  /** Quita muebles sueltos (no funcionales) que dejan casillas encerradas: el generador corrige antes de validar. */
  reparar() {
    for (let vuelta = 0; vuelta < 12; vuelta++) {
      const r = validarPlan(this.plan(true)); const m = r.errores.find(e => e.includes('inalcanzables')); if (!m) return
      const celdas = (m.match(/-?\d+,-?\d+,-?\d+/g) ?? []).map(c => c.split(',').map(Number))
      let quitado = false
      for (const [x, y, z] of celdas) {
        const i = this.ops.findIndex(o => (o.t === 'obj' && !o.uso && o.bloquea && !/^(estacion|deposito|columna|mesa|interruptor)/.test(o.cat) || o.t === 'doodad' && o.cat !== 'fuente') && o.z === z && Math.max(Math.abs(o.x - x), Math.abs(o.y - y)) <= 1)
        if (i >= 0) { const o = this.ops[i]; this.ops.splice(i, 1); this.ocupado.delete(this.k(o.x, o.y, o.z)); quitado = true }
      }
      if (!quitado) return
    }
  }
  plan(crudo = false): Plan { if (!crudo) this.reparar(); return { tipo: this.tipo, estilo: this.e.id, w: this.w, h: this.h, pisos: this.pisos, ops: this.ops, salas: this.salas, puertas: this.puertas } }
}

// Cascarón: muros perimetrales, suelo, puerta en el lado pedido, ventanas, plantas superiores y tejado.
function cascaron(o: Obra, suelo: string, puerta: Lado = 'S', noble = false) {
  const b = noble ? o.e.muro_noble : o.e.muro
  for (let z = 0; z < o.pisos; z++) { o.piso([1, 1, o.w - 2, o.h - 2], z, z === 0 ? suelo : o.e.suelo_casa); o.caja([0, 0, o.w - 1, o.h - 1], z, b); if (z === 0 || o.a() < 0.7) o.ventanas(z, b) }
  const mx = Math.floor(o.w / 2) + (o.a() < 0.5 ? 0 : -1), my = Math.floor(o.h / 2)
  const p: [number, number] = puerta === 'S' ? [mx, o.h - 1] : puerta === 'N' ? [mx, 0] : puerta === 'O' ? [0, my] : [o.w - 1, my]
  o.hueco(p[0], p[1], 0, b, o.tipo.startsWith('casa'))
  o.tejado(o.pisos)
  return p
}
// Tabique interior vertical en x (de y0 a y1) con una puerta.
function tabiqueV(o: Obra, x: number, y0: number, y1: number, z: number) { for (let y = y0; y <= y1; y++) o.muro(x, y, z, o.e.muro_interior); o.hueco(x, entre(o.a, y0 + 1, y1 - 1), z, o.e.muro_interior, false, false) }
function tabiqueH(o: Obra, y: number, x0: number, x1: number, z: number) { for (let x = x0; x <= x1; x++) o.muro(x, y, z, o.e.muro_interior); o.hueco(entre(o.a, x0 + 1, x1 - 1), y, z, o.e.muro_interior, false, false) }

// ── Plantillas ───────────────────────────────────────────────────────────────────────────────────────────────────
type P = { w?: number; h?: number; pisos?: number; puerta?: Lado; oficio?: string; npc?: string }
export const PLANTILLAS: Record<string, (p: P, e: Estilo, a: Azar) => Plan> = {
  /** Casa pequeña (Tibia: casa p25-p50 = 17-28 casillas): 1 sala con cama; 1 planta. */
  casa_pequena(p, e, a) {
    const o = new Obra('casa_pequena', e, a, p.w ?? entre(a, 6, 7), p.h ?? entre(a, 5, 6), p.pisos ?? 1); cascaron(o, e.suelo_casa, p.puerta)
    o.amueblar({ tipo: 'dormitorio', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { cama: 1 }); return o.plan()
  },
  /** Casa mediana (p50-p75 = 28-40): sala + dormitorio; 1-2 plantas (en Tibia el 75 % es de 1 planta). */
  casa_mediana(p, e, a) {
    const o = new Obra('casa_mediana', e, a, p.w ?? entre(a, 8, 10), p.h ?? entre(a, 6, 8), p.pisos ?? (a() < 0.3 ? 2 : 1)); const pd = cascaron(o, e.suelo_casa, p.puerta)
    let xt = Math.floor(o.w / 2); if (Math.abs(pd[0] - xt) <= 0) xt += pd[0] >= xt ? -1 : 1   // el tabique nunca delante de la puerta
    if (pd[0] === xt) xt++
    tabiqueV(o, xt, 1, o.h - 2, 0)
    if (o.pisos > 1) { o.escalera(xt - 1, 2, 0); o.amueblar({ tipo: 'dormitorio', r: [1, 1, o.w - 2, o.h - 2], z: 1 }, { cama: 2 }); o.amueblar({ tipo: 'sala_estar', r: [1, 1, xt - 1, o.h - 2], z: 0 }); o.amueblar({ tipo: 'cocina', r: [xt + 1, 1, o.w - 2, o.h - 2], z: 0 }) }
    else { o.amueblar({ tipo: 'sala_estar', r: [1, 1, xt - 1, o.h - 2], z: 0 }); o.amueblar({ tipo: 'dormitorio', r: [xt + 1, 1, o.w - 2, o.h - 2], z: 0 }, { cama: 1 }) }
    o.mesaSillas(Math.max(2, Math.floor(xt / 2)), Math.floor(o.h / 2), 0); return o.plan()
  },
  /** Casa grande (p90 ≥ 70): planta baja sala+cocina, arriba 2 dormitorios. */
  casa_grande(p, e, a) {
    const o = new Obra('casa_grande', e, a, p.w ?? entre(a, 11, 13), p.h ?? entre(a, 8, 9), p.pisos ?? 2); const pd = cascaron(o, e.suelo_casa, p.puerta)
    let xt = Math.floor(o.w * 0.6); if (pd[0] === xt) xt++; tabiqueV(o, xt, 1, o.h - 2, 0); tabiqueV(o, xt, 1, o.h - 2, 1)
    o.escalera(2, 2, 0)
    o.amueblar({ tipo: 'sala_estar', r: [1, 1, xt - 1, o.h - 2], z: 0 }); o.mesaSillas(4, Math.floor(o.h / 2) + 1, 0, true)
    o.amueblar({ tipo: 'cocina', r: [xt + 1, 1, o.w - 2, o.h - 2], z: 0 })
    o.amueblar({ tipo: 'dormitorio', r: [1, 1, xt - 1, o.h - 2], z: 1 }, { cama: 2 }); o.amueblar({ tipo: 'dormitorio', r: [xt + 1, 1, o.w - 2, o.h - 2], z: 1 }, { cama: 1 })
    return o.plan()
  },
  /** Templo (Tibia p50 62 casillas, 0,2 obj/casilla, espacio abierto): naves con columnas, altar al fondo, punto del pueblo. */
  templo(p, e, a) {
    // Medido en Thais, Carlin y Edron (medir: templos de 69-202 casillas): SIN puertas (entrada abierta), braseros 2110
    // (6-11), columnas, estatuas, altar 3515-3518 o de piedra al fondo. Aquí además: tarima, alfombra roja en el eje,
    // bancos en filas, candelabros, ventanas, macetas (pedido del usuario, 1-nov).
    const o = new Obra('templo', e, a, p.w ?? 25, p.h ?? 21, 1)
    const b = e.muro_noble
    o.piso([1, 1, o.w - 2, o.h - 2], 0, e.suelo_noble); o.caja([0, 0, o.w - 1, o.h - 1], 0, b); o.ventanas(0, b, 3); o.tejado(1)
    const cx = Math.floor(o.w / 2), cy = Math.floor(o.h / 2) + 1
    for (const x of [cx - 1, cx, cx + 1]) o.vano(x, o.h - 1, 0, e.suelo_noble)   // entrada de 3, abierta
    // tarima del altar al fondo (3 filas) con el altar, braseros y estatuas
    o.piso([cx - 5, 1, cx + 5, 3], 0, 'black marble floor')
    for (const x of [cx - 1, cx, cx + 1]) { o.ops.push({ t: 'mesa', x, y: 2, z: 0, b: 'decorative altar' }); o.ocupado.add(o.k(x, 2, 0)) }
    o.ancla(cx, 1, 0, 'npc:sacerdote')
    for (const x of [cx - 3, cx + 3]) o.obj(x, 2, 0, 2110, 'brasero')
    for (const x of [cx - 5, cx + 5]) { o.ops.push({ t: 'doodad', x, y: 1, z: 0, b: e.estatua, huella: [[0, 0]], cat: 'estatua' }); o.ocupado.add(o.k(x, 1, 0)) }
    for (const x of [cx - 2, cx + 2]) o.obj(x, 4, 0, 8523, 'candelabro')
    // columnas en dos filas, braseros entre ellas
    for (let y = 3; y < o.h - 3; y += 3) for (const x of [3, o.w - 4]) o.obj(x, y, 0, 2153, 'columna')
    for (const y of [5, 11, 17].filter(v => v < o.h - 2)) for (const x of [3, o.w - 4]) if (o.puede(x, y, 0)) o.obj(x, y, 0, 2110, 'brasero')
    // punto de aparición: rombo ajedrezado libre
    o.ancla(cx, cy, 0, 'templo')
    for (const [dx, dy] of [[0, -1], [-1, 0], [1, 0], [0, 1]]) o.piso([cx + dx, cy + dy, cx + dx, cy + dy], 0, 'black marble floor')
    for (let y = cy - 1; y <= cy + 1; y++) for (let x = cx - 1; x <= cx + 1; x++) o.libre.add(o.k(x, y, 0))
    // alfombra roja de 3 por el eje, de la entrada a la tarima (sin pisar el rombo)
    for (let y = 4; y <= o.h - 2; y++) if (y < cy - 1 || y > cy + 1) for (const x of [cx - 1, cx, cx + 1]) o.ops.push({ t: 'alfombra', x, y, z: 0, b: 'red carpet' })
    // bancos de 2 piezas en filas a los dos lados del pasillo
    for (const y of [6, 8, cy + 3, cy + 5].filter(v => v < o.h - 2 && Math.abs(v - cy) > 1)) for (const x0 of [cx - 7, cx - 4, cx + 3, cx + 6]) {
      if (o.puede(x0, y, 0) && o.puede(x0 + 1, y, 0)) { o.obj(x0, y, 0, 2370, 'banco', false); o.obj(x0 + 1, y, 0, 2371, 'banco', false) }
    }
    // macetas en las esquinas y junto a la entrada
    for (const [x, y] of [[1, o.h - 2], [o.w - 2, o.h - 2], [cx - 3, o.h - 2], [cx + 3, o.h - 2], [1, 4], [o.w - 2, 4]]) if (o.puede(x, y, 0)) o.obj(x, y, 0, x === 1 || x === o.w - 2 ? 30620 : 30621, 'maceta')
    o.amueblar({ tipo: 'templo', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { estatua: 0, mesa: 0, silla: 0, flores: 0, caja: 0, armario: 0, mostrador: 0, cubo_basura: 0 })
    return o.plan()
  },
  /** Depósito (I11; Tibia p50 94 casillas, 9 lockers, buzón dentro en el 72 %): cabinas en filas, interruptor delante. */
  deposito(p, e, a) {
    const o = new Obra('deposito', e, a, p.w ?? 15, p.h ?? 11, p.pisos ?? 2); cascaron(o, e.suelo_servicio, p.puerta ?? 'S')
    for (let z = 0; z < o.pisos; z++) {
      for (let x = 2; x < o.w - 2; x += 2) { o.obj(x, 1, z, 3499, 'deposito', true, true); o.obj(x, 2, z, 10145, 'interruptor', false); o.ancla(x, 2, z, 'locker') }
      for (let x = 2; x < o.w - 2; x += 2) { o.obj(x, o.h - 4, z, 3497, 'deposito', true, true); o.obj(x, o.h - 5, z, 10145, 'interruptor', false); o.ancla(x, o.h - 5, z, 'locker') }
    }
    o.obj(o.w - 2, o.h - 2, 0, e.buzon, 'buzon', true, true); o.ancla(o.w - 2, o.h - 2, 0, 'buzon')   // buzón junto a la entrada
    o.obj(1, o.h - 2, 0, e.papelera, 'cubo_basura')
    if (o.pisos > 1) o.escalera(1, Math.floor(o.h / 2), 0)
    o.amueblar({ tipo: 'deposito', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { deposito: 0, mostrador: 0, buzon: 0, cubo_basura: 0 }); return o.plan()
  },
  /** Banco (I12; p50 81 casillas): mostrador de pared a pared con el banquero detrás, cofres y oro al fondo. */
  banco(p, e, a) {
    const o = new Obra('banco', e, a, p.w ?? 11, p.h ?? 9, 1); cascaron(o, e.suelo_noble, p.puerta ?? 'S', true)
    o.mostrador(1, o.w - 2, 3, 0, p.npc ?? 'banquero', o.w - 2)
    for (let x = 1; x < o.w - 2; x += 2) o.obj(x, 1, 0, elegir(a, [2472, 2469]), 'cofre_valor')
    o.obj(o.w - 3, 1, 0, 13499, 'oro', false)
    o.ops.push({ t: 'doodad', x: 2, y: o.h - 3, z: 0, b: e.banco_calle, huella: [[0, 0], [1, 0]], cat: 'banco_asiento' }); o.ocupado.add(o.k(2, o.h - 3, 0)); o.ocupado.add(o.k(3, o.h - 3, 0))
    o.amueblar({ tipo: 'banco', r: [1, 4, o.w - 2, o.h - 2], z: 0 }, { mesa: 0, silla: 0, caja: 0 }); return o.plan()
  },
  /** Tienda (p50 28 casillas, 0,3 obj/casilla): mostrador + NPC + estantes al fondo + pizarra + cartel de fachada. */
  tienda(p, e, a) {
    const o = new Obra('tienda', e, a, p.w ?? entre(a, 7, 9), p.h ?? entre(a, 6, 7), 1); cascaron(o, e.suelo_servicio, p.puerta ?? 'S')
    o.mostrador(1, o.w - 3, 2, 0, p.npc ?? `tendero:${p.oficio ?? 'general'}`, o.w - 2)
    for (let x = 1; x < o.w - 1; x += 3) o.obj(x, 1, 0, elegir(a, [2439, 2436, 2433]), 'estanteria')
    o.ops.push({ t: 'colgar', x: Math.floor(o.w / 2), y: o.h - 1, z: 0, que: 'pizarra', lado: 'N' })   // cartel de fachada (lo coloca el generador fuera)
    o.amueblar({ tipo: 'tienda', r: [1, 3, o.w - 2, o.h - 2], z: 0 }, { mostrador: 0, armario: 0 }); return o.plan()
  },
  /** Taberna (I13; p50 45 casillas): barra cerrada por toneles, mesas largas con sillas, cuartos arriba. */
  taberna(p, e, a) {
    const o = new Obra('taberna', e, a, p.w ?? 13, p.h ?? 10, p.pisos ?? 2); cascaron(o, e.suelo_casa, p.puerta ?? 'S')
    o.mostrador(1, 5, 2, 0, p.npc ?? 'tabernero'); o.obj(6, 2, 0, elegir(a, [2523, 2520, 2525]), 'barril'); o.obj(6, 1, 0, 2535, 'horno')
    for (let x = 1; x <= 5; x += 2) o.obj(x, 1, 0, elegir(a, [2523, 2519, 2525]), 'barril')
    let n = 0; for (let y = 5; y < o.h - 2 && n < 3; y += 3) for (let x = 2; x + 2 < o.w - 1 && n < 3; x += 5) if (o.mesaSillas(x, y, 0, true)) n++
    o.amueblar({ tipo: 'taberna', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { mesa: 0, silla: 0, barril: 0, mostrador: 0 })
    if (o.pisos > 1) { o.escalera(o.w - 2, 2, 0); const xt = Math.floor(o.w / 2); tabiqueV(o, xt, 1, o.h - 2, 1); o.amueblar({ tipo: 'dormitorio', r: [1, 1, xt - 1, o.h - 2], z: 1 }, { cama: 2 }); o.amueblar({ tipo: 'dormitorio', r: [xt + 1, 1, o.w - 2, o.h - 2], z: 1 }, { cama: 2 }) }
    return o.plan()
  },
  /** Taller de oficio (I15): estación (id del servidor, crafteo.lua) con 3 casillas libres + 3-6 piezas del oficio. */
  taller(p, e, a) {
    const oficio = p.oficio ?? 'herreria'
    const EST: Record<string, { id: number; piezas: number[] }> = {
      herreria: { id: 3458, piezas: [35181, 2110, 2523, 2472, 2526] }, alquimia: { id: 8995, piezas: [5468, 2004, 27663, 2439, 2526] },
      carpinteria: { id: 2743, piezas: [35163, 2471, 2473, 2523, 2526] }, sastreria: { id: 24414, piezas: [2433, 2434, 2472, 2471, 2526] },
      cocina: { id: 2535, piezas: [34284, 2523, 2471, 2526, 2536] },
    }
    const s = EST[oficio] ?? EST.herreria
    const o = new Obra(`taller_${oficio}`, e, a, p.w ?? 9, p.h ?? 7, 1); cascaron(o, oficio === 'herreria' ? e.suelo_servicio : e.suelo_casa, p.puerta ?? 'S')
    const ex = Math.floor(o.w / 2), ey = 2; o.obj(ex, ey, 0, s.id, `estacion:${oficio}`, true, true); o.ancla(ex, ey, 0, `estacion:${oficio}`)
    for (const [dx, dy] of [[0, 1], [-1, 1], [1, 1]]) o.libre.add(o.k(ex + dx, ey + dy, 0))   // I10: ≥ 3 libres alrededor
    let n = 0; for (const id of s.piezas) { const c = [[1, 1], [o.w - 2, 1], [1, o.h - 3], [o.w - 2, o.h - 3], [2, 1]].filter(([x, y]) => o.puede(x, y, 0)); if (!c.length) break; const [x, y] = c[0]; o.obj(x, y, 0, id, 'oficio'); if (++n >= entre(a, 3, 5)) break }
    o.ops.push({ t: 'colgar', x: 2, y: 0, z: 0, que: 'pizarra', lado: 'N' })
    o.amueblar({ tipo: 'herreria', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { yunque: 0, mostrador: 0, mesa: 0, caja: 0, cartel: 0 }); return o.plan()
  },
  /** Almacén portuario (I17; Tibia p50 23,5 casillas, 10,8 cajas y 3,9 barriles por sala): pilas contra muros, pasillo ≥ 2. */
  almacen(p, e, a) {
    const o = new Obra('almacen', e, a, p.w ?? entre(a, 9, 12), p.h ?? entre(a, 7, 9), 1); const [px] = cascaron(o, e.suelo_servicio, p.puerta ?? 'S')
    for (let y = 1; y < o.h - 1; y++) for (let x = 1; x < o.w - 1; x++) {
      if (Math.abs(x - px) <= 1) continue   // pasillo central de 3 desde la puerta
      const pila = (x <= 2 || x >= o.w - 3) ? y % 3 !== 0 : y <= 2 ? x % 3 !== 0 : false   // cada 3, un hueco: nada queda encerrado
      if (pila && a() < 0.8) o.obj(x, y, 0, a() < 0.72 ? elegir(a, e.cajas) : elegir(a, e.barriles), 'carga')
    }
    o.amueblar({ tipo: 'almacen', r: [1, 1, o.w - 2, o.h - 2], z: 0 }, { caja: 0, barril: 0 }); return o.plan()
  },
}

// ── Exterior: muelle, plaza, fuente, muralla y coliseo ───────────────────────────────────────────────────────────
export const EXTERIORES: Record<string, (p: P, e: Estilo, a: Azar) => Plan> = {
  /** Muelle de madera de 3 de ancho con bolardos, cajas y un poste de agente de viaje en la punta. */
  muelle(p, e, a) {
    const o = new Obra('muelle', e, a, p.w ?? 3, p.h ?? 12, 1)
    o.piso([0, 0, o.w - 1, o.h - 1], 0, 'wooden floor')
    for (let y = 2; y < o.h - 3; y += 4) { o.obj(0, y, 0, 4972, 'bolardo'); o.obj(o.w - 1, y + 1, 0, elegir(a, e.cajas), 'carga') }
    o.ancla(1, o.h - 1, 0, 'agente_viaje'); o.obj(o.w - 1, o.h - 3, 0, e.buzon, 'buzon', true, true); o.ancla(o.w - 1, o.h - 3, 0, 'buzon')
    return o.plan()
  },
  /** Plaza: núcleo ≥ 7×7 (Tibia: plazas mayores 40-90 casillas), fuente 2×2 al centro, bancos de 2 piezas con
   *  farola y papelera en fila (guía §4.1), flores en las esquinas, buzón y tablón en el borde. */
  plaza(p, e, a) {
    const o = new Obra('plaza', e, a, p.w ?? 11, p.h ?? 9, 1)
    o.piso([0, 0, o.w - 1, o.h - 1], 0, e.suelo_plaza)
    const cx = Math.floor(o.w / 2) - 1, cy = Math.floor(o.h / 2) - 1
    o.ops.push({ t: 'doodad', x: cx, y: cy, z: 0, b: e.fuente, huella: [[0, 0], [1, 0], [0, 1], [1, 1]], cat: 'fuente' }); for (const [dx, dy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) o.ocupado.add(o.k(cx + dx, cy + dy, 0))
    for (const [x, y] of [[1, 0], [o.w - 4, 0], [1, o.h - 1], [o.w - 4, o.h - 1]]) {
      o.obj(x, y, 0, e.farola, 'farola'); o.ops.push({ t: 'doodad', x: x + 1, y, z: 0, b: e.banco_calle, huella: [[0, 0], [1, 0]], cat: 'banco_asiento' }); o.ocupado.add(o.k(x + 1, y, 0)); o.ocupado.add(o.k(x + 2, y, 0))
    }
    o.obj(o.w - 1, 0, 0, e.papelera, 'cubo_basura'); for (const [x, y] of [[0, 0], [0, o.h - 1], [o.w - 1, o.h - 1]]) o.obj(x, y, 0, elegir(a, e.flores), 'flores', false)
    o.obj(0, cy, 0, e.buzon, 'buzon', true, true); o.ancla(0, cy, 0, 'buzon')
    return o.plan()
  },
  /** Tramo de muralla con torre cada 12-16 casillas y puerta de 3 (Thais/Carlin): devuelve un tramo horizontal. */
  muralla(p, e, a) {
    const L = p.w ?? 30, o = new Obra('muralla', e, a, L, 6, 2)
    o.piso([0, 0, L - 1, 5], 0, e.suelo_calle)
    for (let x = 0; x < L; x++) { o.muro(x, 1, 0, e.muro); o.muro(x, 1, 1, e.muro) }
    const pm = Math.floor(L / 2); for (const x of [pm - 1, pm, pm + 1]) o.hueco(x, 1, 0, e.muro)
    for (let x = 6; x < L - 3; x += entre(a, 12, 16)) if (Math.abs(x - pm) > 3) { o.caja([x - 1, 1, x + 1, 3], 0, e.muro); o.hueco(x, 3, 0, e.muro, false, false); o.obj(x + 2, 4, 0, e.farola, 'farola') }   // torre hacia dentro: el camino de fuera sigue entero
    o.ops.push({ t: 'colgar', x: pm - 2, y: 1, z: 0, que: 'antorcha', lado: 'N' }); o.ops.push({ t: 'colgar', x: pm + 2, y: 1, z: 0, que: 'antorcha', lado: 'N' })
    return o.plan()
  },
  /** Coliseo PvP: arena ovalada de arena (Kazordoon: 834 casillas de suelo con 40 antorchas; aquí 25×17), anillo de
   *  barandilla, 2 puertas enfrentadas a 2 antesalas (equipos), gradas de 3 filas un piso arriba (z+1) con bancos,
   *  palco del juez al norte, NPC del coliseo y tablón de duelos fuera. */
  coliseo(p, e, a) {
    const W = p.w ?? 39, H = p.h ?? 31, o = new Obra('coliseo', e, a, W, H, 2)
    const cx = (W - 1) / 2, cy = (H - 1) / 2, rx = 12, ry = 8
    const dentroE = (x: number, y: number, ax: number, ay: number) => Math.abs(x - cx) <= ax && Math.abs(y - cy) <= ay   // rectángulo (un óvalo deja postes sueltos: validar_orientacion)
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (dentroE(x, y, rx, ry)) o.piso([x, y, x, y], 0, 'sand')
      else if (dentroE(x, y, rx + 1.2, ry + 1.2)) { o.piso([x, y, x, y], 0, e.suelo_servicio); o.muro(x, y, 0, 'stone wall') }   // barandilla/muro bajo de la arena
      else if (dentroE(x, y, rx + 5, ry + 5)) { o.piso([x, y, x, y], 0, e.suelo_servicio); o.piso([x, y, x, y], 1, e.suelo_plaza) }   // pasillo abajo, gradas arriba
      else if (dentroE(x, y, rx + 6, ry + 6)) { o.muro(x, y, 0, e.muro_noble); o.muro(x, y, 1, e.muro_noble) }
    }
    const yy = Math.round(cy)
    o.hueco(Math.round(cx - rx - 1), yy, 0, 'stone wall', false, false); o.hueco(Math.round(cx + rx + 1), yy, 0, 'stone wall', false, false)   // puertas a la arena
    o.ancla(Math.round(cx - rx - 3), yy, 0, 'antesala:equipo_a'); o.ancla(Math.round(cx + rx + 3), yy, 0, 'antesala:equipo_b')
    const xc = Math.round(cx)
    const yN = [...Array(H).keys()].find(y => o.muros.has(o.k(xc, y, 0)))!, yS = [...Array(H).keys()].reverse().find(y => o.muros.has(o.k(xc, y, 0)))!
    o.hueco(xc, yS, 0, e.muro_noble); o.hueco(xc, yN, 0, e.muro_noble)   // entradas del público N y S (primer muro del óvalo)
    for (let y = yS + 1; y < H; y++) o.piso([xc - 1, y, xc + 1, y], 0, e.suelo_plaza)   // explanada hasta el borde
    for (let y = 0; y < yN; y++) o.piso([xc - 1, y, xc + 1, y], 0, e.suelo_plaza)
    o.escalera(xc - 4, yS - 2, 0); o.escalera(xc + 4, yN + 3, 0)   // a las gradas, dentro del pasillo
    o.ancla(Math.round(cx) + 2, H - 3, 0, 'npc:maestro_coliseo'); o.ancla(Math.round(cx), Math.round(cy), 0, 'centro_arena')
    // (las escaleras a las gradas se ponen tras las entradas, cuando se conoce dónde está el óvalo)
    for (let i = 0; i < 360; i += 30) {   // antorchas en el anillo (Kazordoon: 40 en 834 casillas ≈ 1 cada 21)
      const x = Math.round(cx + (rx + 1) * Math.cos(i * Math.PI / 180)), y = Math.round(cy + (ry + 1) * Math.sin(i * Math.PI / 180))
      if (o.muros.has(o.k(x, y, 0)) && y < cy) o.ops.push({ t: 'colgar', x, y, z: 0, que: 'antorcha', lado: 'N' })
    }
    for (let x = Math.round(cx) - 2; x <= Math.round(cx) + 2; x++) o.ops.push({ t: 'suelo', x, y: Math.round(cy - ry - 3), z: 1, b: e.suelo_noble })   // palco
    o.ancla(Math.round(cx), Math.round(cy - ry - 3), 1, 'palco_juez')
    o.tejado(2)
    o.ops = o.ops.filter(op => !(op.t === 'tejado' && dentroE(op.x, op.y, rx + 5, ry + 5)))   // a cielo abierto
    return o.plan()
  },
}

/** Material de tejado → brocha que lo representa (las de dos aguas las orienta el generador, como tejado() de
 *  rehacer_vigilia.mts: «brick roof, up/down/left/right…»). */
export const TEJADO: Record<string, string> = {
  plano: 'flat roof', pizarra: 'scale roof', ladrillo: 'brick roof, horizontal', madera: 'wooden roof, horizontal', venore: 'venorean roof',
  bambu: 'brown bamboo roof', piel: 'fur roof', elfo: 'green elf roof 1', oramond: 'oramond roof', roshamuul: 'roshamuul roof',
  arenisca: 'dark sandstone', roca: 'mountain',
}

// ── Validación de un plan (antes de pintar nada) ─────────────────────────────────────────────────────────────────
export interface Informe { errores: string[]; avisos: string[]; cifras: Record<string, number> }
/** existeId / existeBrocha: los da quien carga YATME (appearances del cliente y brochas); sin ellos no se comprueban. */
export function validarPlan(pl: Plan, existeId?: (id: number) => boolean, existeBrocha?: (n: string, tipo: string) => boolean): Informe {
  const E: string[] = [], A: string[] = [], k = (x: number, y: number, z: number) => `${x},${y},${z}`
  const suelo = new Set<string>(), muro = new Set<string>(), bloq = new Map<string, number>(), puerta = new Set<string>(), uso: [number, number, number, string][] = []
  const sube = new Map<string, string>()
  for (const o of pl.ops) {
    const key = k(o.x, o.y, o.z)
    if (o.t === 'suelo') suelo.add(key)
    if (o.t === 'muro') muro.add(key)
    if (o.t === 'puerta') { puerta.add(key); muro.delete(key); suelo.add(key) }
    if (o.t === 'obj') { if (o.id && existeId && !existeId(o.id)) E.push(`id ${o.id} (${o.cat}) no existe en el cliente`); if (o.bloquea) bloq.set(key, (bloq.get(key) ?? 0) + 1); if (o.uso) uso.push([o.x, o.y, o.z, o.cat]) }
    if (o.t === 'doodad') for (const [dx, dy] of o.huella) bloq.set(k(o.x + dx, o.y + dy, o.z), (bloq.get(k(o.x + dx, o.y + dy, o.z)) ?? 0) + 1)
    if (o.t === 'mesa') bloq.set(key, (bloq.get(key) ?? 0) + 1)
    if (o.t === 'escalera') { bloq.set(key, 1); sube.set(key, k(o.x, o.y - 1, o.z + 1)) }
    if (existeBrocha) { const n = o.t === 'tejado' ? TEJADO[o.b] : (o as any).b; if ((o as any).b && !(n && existeBrocha(n, o.t === 'tejado' ? 'suelo' : o.t))) E.push(`brocha «${(o as any).b}» (${o.t}) no existe`) }
  }
  for (const m of muro) suelo.delete(m)
  for (const [c, n] of bloq) { if (n > 1) E.push(`(${c}) ${n} objetos que bloquean en la misma casilla`); if (puerta.has(c)) E.push(`(${c}) puerta tapada`); if (muro.has(c)) E.push(`(${c}) objeto encima de un muro`) }
  // BFS desde las puertas exteriores (8 vecinos, escaleras incluidas)
  const pisable = (c: string) => suelo.has(c) && !bloq.has(c)
  const vistos = new Set<string>(); const cola = pl.puertas.map(p => k(...p))
  if (!cola.length && pl.tipo !== 'muelle' && pl.tipo !== 'plaza') A.push('sin puerta exterior')
  if (!cola.length) for (const c of suelo) { cola.push(c); break }
  for (const c of cola) vistos.add(c)
  while (cola.length) {
    const c = cola.shift()!; const [x, y, z] = c.split(',').map(Number)
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const n = k(x + dx, y + dy, z); if (!vistos.has(n) && pisable(n)) { vistos.add(n); cola.push(n) } }
    for (const [d, s] of sube) if (Math.abs(+d.split(',')[0] - x) + Math.abs(+d.split(',')[1] - y) === 1 && +d.split(',')[2] === z && !vistos.has(s)) { vistos.add(s); cola.push(s) }
  }
  const aisladas = [...suelo].filter(c => pisable(c) && !vistos.has(c))
  const npcZona = pl.ops.filter(o => o.t === 'ancla' && o.que.startsWith('npc:')).map(o => [o.x, o.y, o.z])
  const enZonaNpc = (c: string) => { const [x, y, z] = c.split(',').map(Number); return npcZona.some(([a, b, cz]) => cz === z && Math.abs(a - x) <= 6 && Math.abs(b - y) <= 1) }
  const malas = aisladas.filter(c => !enZonaNpc(c))
  if (malas.length) E.push(`${malas.length} casillas pisables inalcanzables desde la puerta (p. ej. ${malas.slice(0, 12).join(' ')})`)
  for (const [x, y, z, cat] of uso) if (![[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]].some(([dx, dy]) => vistos.has(k(x + dx, y + dy, z)))) E.push(`${cat} en (${x},${y},${z}) sin casilla alcanzable al lado`)
  for (const o of pl.ops) if (o.t === 'ancla' && (o.que.startsWith('estacion') || o.que === 'templo' || o.que === 'buzon') && !vistos.has(k(o.x, o.y, o.z)) && ![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vistos.has(k(o.x + dx, o.y + dy, o.z)))) E.push(`ancla ${o.que} inalcanzable`)
  // densidad y luz por sala contra lo medido en Tibia (p25 × 0,6 … p75 × 1,8)
  for (const s of pl.salas) {
    const r = SALAS[s.tipo]; if (!r) continue
    const area = (s.r[2] - s.r[0] + 1) * (s.r[3] - s.r[1] + 1)
    const dentro = (o: Op) => o.z === s.z && o.x >= s.r[0] - 1 && o.x <= s.r[2] + 1 && o.y >= s.r[1] - 1 && o.y <= s.r[3] + 1
    const objs = pl.ops.filter(o => (o.t === 'obj' || o.t === 'colgar' || o.t === 'doodad' || o.t === 'mesa') && dentro(o)).length
    const luces = pl.ops.filter(o => o.t === 'colgar' && (o.que === 'antorcha' || o.que === 'lampara') && dentro(o)).length + pl.ops.filter(o => o.t === 'obj' && o.cat === 'horno' && dentro(o)).length
    const d = objs / area, lo = r.objetos_por_casilla.p25 * 0.6, hi = r.objetos_por_casilla.p75 * 1.8
    if (d < lo) A.push(`${s.tipo} z${s.z}: ${d.toFixed(2)} obj/casilla, poco (Tibia p25 ${r.objetos_por_casilla.p25})`)
    if (d > hi) A.push(`${s.tipo} z${s.z}: ${d.toFixed(2)} obj/casilla, recargado (Tibia p75 ${r.objetos_por_casilla.p75})`)
    if (!luces && area > 9) A.push(`${s.tipo} z${s.z}: sin luz (Tibia: ${Math.round(100 * (1 - r.sin_luz))} % de las salas tiene)`)
    else if (luces && area / luces > (r.casillas_por_luz?.p75 ?? 30) * 1.5) A.push(`${s.tipo} z${s.z}: ${Math.round(area / luces)} casillas por luz (Tibia p75 ${r.casillas_por_luz?.p75})`)
  }
  return { errores: [...new Set(E)], avisos: A, cifras: { ops: pl.ops.length, suelo: suelo.size, alcanzables: vistos.size } }
}
