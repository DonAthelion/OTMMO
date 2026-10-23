// REPINTA CON LA PALETA DE BIOMAS (paleta_biomas.mts) el terreno que pintó rellenar_terreno.mts en sus tres tramos, para
// que cada bioma tenga su suelo y su vegetación (antes casi todos eran hierba/tierra y solo cambiaba la densidad de
// árboles). Además rellena con agua los huecos vacíos dentro de la silueta de la isla (bahía).
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/repintar_biomas.mts \
//        [--base RESPALDO.otbm] [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// «Lo mío» = casillas del piso 7 que no existían en el mapa BASE (el de antes del tramo 1, por defecto el respaldo
// 2026-10-23T19-35-39-627Z-TERRENO-vigilia.otbm, igual a e43c39d86) o cuyo suelo cambió. Solo se tocan esas; lo
// construido (Vigilia, Bosque, Tierras Altas, Calzada, Marismas) se respeta y se comprueba casilla a casilla.
// Se respetan también: la montaña (con su relieve), el mar y el lago, y el Camino del Faro Caído.
// Comprobaciones: las de rellenar_terreno (BFS templo → Juncobruma, istmo, Tierras Altas, Tierras Grises, salinas,
// Camino → Cicatriz, Marismas → sur sin pasar por la Costa) y que todos los objetos existan.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'
import { suelo, deco, ruido, fbm, AGUA_PALETA, OBJETOS_PALETA } from './paleta_biomas.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const BASE = path.resolve(arg('--base') ?? path.join(RAIZ, 'tools/map-editor/data/respaldos/2026-10-23T19-35-39-627Z-TERRENO-vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[TERRENO-paleta-biomas]'
const ATLAS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/atlas/isla.json'), 'utf8'))
type P2 = [number, number]; type R4 = [number, number, number, number]
let semilla = 20261027
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
for (const id of OBJETOS_PALETA) if (!objetos.has(id)) throw new Error(`objeto ${id} no existe en appearances`)

// ── geometría del atlas (la misma función de bioma que rellenar_terreno.mts) ──────────────────────────────────
const enPoligono = (pts: P2[], x: number, y: number) => { let d = false; for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) { const [xi, yi] = pts[i], [xj, yj] = pts[j]; if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) d = !d } return d }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }
const dentroR = (r: R4, x: number, y: number) => x >= r[0] && x <= r[2] && y >= r[1] && y <= r[3]
const S0 = ATLAS.ruido.semilla, AMP = ATLAS.ruido.amplitud_tiles, BIOMAS: { id: string; poligono: P2[] }[] = ATLAS.biomas.filter((b: any) => b.poligono)
function bioma(x: number, y: number): string {
  let [wx, wy] = [x + (ruido(x, y, 60, S0) - 0.5) * 2 * AMP + (ruido(x, y, 22, S0 + 10) - 0.5) * 2 * AMP * 0.35,
                  y + (ruido(x, y, 60, S0 + 20) - 0.5) * 2 * AMP + (ruido(x, y, 22, S0 + 30) - 0.5) * 2 * AMP * 0.35]
  wx += (ruido(x, y, 7, S0 + 40) - 0.5) * 2 * (ATLAS.feather_tiles / 3); wy += (ruido(x, y, 7, S0 + 41) - 0.5) * 2 * (ATLAS.feather_tiles / 3)
  let b = 'monte'
  for (const p of BIOMAS) if (enPoligono(p.poligono, wx, wy)) b = p.id
  return b === 'cienaga' ? 'marisma' : b   // la Ciénaga Honda de verdad es la banda de agua (abajo); fuera de ella, marisma
}
const CAMINO: P2[] = [[930, 2201], [890, 2330], [930, 2450], [990, 2560], [1030, 2649]]
const CAJAS_VACIAS: R4[] = [[830, 1936, 1024, 2200], [1000, 2650, 1400, 2930]]
const NO_RELLENAR: R4[] = [...CAJAS_VACIAS, [1010, 920, 1230, 1085], ...ATLAS.regiones.filter((r: any) => r.n <= 3).map((r: any) => r.caja)]

// ── mapas ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}: restaura el respaldo`)
const base = parseOtbm(new Uint8Array(fs.readFileSync(BASE)))
const T = (x: number, y: number) => map.tiles.get(tileKey(x, y, 7))
const esBorde = (id: number) => reg.borderItemIds.has(id)
const sueloId = (t: any) => t?.items.find((i: any) => flags(i.id).bank && !esBorde(i.id))?.id
const brochaDe = (t: any) => { const g = sueloId(t); return g ? reg.getBrushForItem(g)?.name : undefined }
const mio = new Set<string>()
for (const t of map.tiles.values()) {
  if (t.z !== 7 || t.houseId) continue
  const b = base.tiles.get(tileKey(t.x, t.y, 7))
  if (!b || sueloId(b) !== sueloId(t)) mio.add(`${t.x},${t.y}`)
}
const huella = (t: any) => t ? t.items.filter((i: any) => !esBorde(i.id)).map((i: any) => i.id).join(',') + `|${t.houseId ?? 0}|${(t.zones ?? []).join(',')}` : ''
const construido = new Map<string, string>()
for (const t of map.tiles.values()) if (t.z === 7 && !mio.has(`${t.x},${t.y}`)) construido.set(`${t.x},${t.y}`, huella(t))
console.log(`casillas mías: ${mio.size}; construidas (no se tocan): ${construido.size}`)

// BFS (como rellenar_terreno.mts)
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) {
  if (!/key="type" value="door"/.test(m[2])) continue
  const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/)
  for (let i = Number(id?.[1] ?? de?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i)
}
const transitable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
function bfs(o: P2, xMin = -1e9) {
  const p = new Map<string, number>([[`${o[0]},${o[1]}`, 0]]), cola: P2[] = [o]
  for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i], d = p.get(`${x},${y}`)!; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = x + dx, b = y + dy, k = `${a},${b}`; if (a >= xMin && !p.has(k) && transitable(a, b)) { p.set(k, d + 1); cola.push([a, b]) } } }
  return p
}
const TEMPLO: P2 = [1512, 1397], JUNCO: P2 = [1400, 1971]
const PUNTOS: Record<string, P2> = { juncobruma: JUNCO, istmo: [1305, 1532], tierras_grises: [1080, 1000], salinas: [1120, 2000], camino_cicatriz: [1030, 2648] }
// cada punto: la casilla o su entorno de 5×5 (le puede caer un árbol encima)
const medir = () => { const p = bfs(TEMPLO); const r: Record<string, number | undefined> = {}; for (const [n, q] of Object.entries(PUNTOS)) { let m: number | undefined; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const v = p.get(`${q[0] + dx},${q[1] + dy}`); if (v !== undefined && (m === undefined || v + Math.abs(dx) + Math.abs(dy) < m)) m = v + Math.abs(dx) + Math.abs(dy) } r[n] = m } r.tierras_altas = [...p.keys()].filter(k => { const [x, y] = k.split(',').map(Number); return y < 1262 && x >= 1300 }).length; return r }
const antes = medir()

// ── 1. qué es cada casilla mía ────────────────────────────────────────────────────────────────────────────────
const AGUA = new Set(['sea', 'swamp', 'dark swamp'])
const cienaga = (x: number, y: number) => y >= 2225 && x >= 1150 && y <= 2520
// charcas de agua salada de las salinas (componentes pequeñas de «sea» mío)
const charca = new Set<string>()
{
  const visto = new Set<string>()
  for (const k of mio) {
    if (visto.has(k) || brochaDe(T(...(k.split(',').map(Number) as P2))) !== 'sea') continue
    const comp: string[] = [k], cola = [k]; visto.add(k)
    while (cola.length && comp.length <= 80) { const [x, y] = cola.pop()!.split(',').map(Number); for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const q = `${x + dx},${y + dy}`; if (!visto.has(q) && mio.has(q) && brochaDe(T(x + dx, y + dy)) === 'sea') { visto.add(q); comp.push(q); cola.push(q) } } }
    if (comp.length <= 80 && comp.every(q => { const [x, y] = q.split(',').map(Number); return [[1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => { const t = T(x + dx, y + dy); return !!t }) })) for (const q of comp) charca.add(q)
  }
}
type Plan = { b: string; agua?: boolean }
const plan = new Map<string, Plan>()
for (const k of mio) {
  const [x, y] = k.split(',').map(Number), t = T(x, y)!, s = brochaDe(t)
  if (s === 'mountain') continue                                                    // la roca y su relieve se quedan
  if (s === 'sea' && !charca.has(k)) continue                                       // mar y lago
  if (s === 'dirt' && dLinea(CAMINO, x, y) <= 3.5) continue                         // Camino del Faro Caído
  if ((s === 'swamp' || s === 'dark swamp') && cienaga(x, y)) { plan.set(k, { b: 'cienaga' }); continue }
  plan.set(k, { b: bioma(x, y), agua: charca.has(k) || AGUA.has(s ?? '') })      // charcas: siguen siendo agua (somera)
}
const esAguaEn = (x: number, y: number) => { const s = brochaDe(T(x, y)); return s === 'sea' || (s === 'swamp' || s === 'dark swamp') && cienaga(x, y) }
const distA = (pred: (x: number, y: number) => boolean, x: number, y: number, r: number) => { for (let d = 1; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === d && pred(x + dx, y + dy)) return d; return 99 }
const calzada = (x: number, y: number) => { if (!construido.has(`${x},${y}`)) return false; const b = brochaDe(T(x, y)); return b === 'cobblestone' || b === 'wooden floor' }

// ── 2. suelos ─────────────────────────────────────────────────────────────────────────────────────────────────
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Paleta de biomas')
const cifras: Record<string, number> = {}, suma = (k: string) => { cifras[k] = (cifras[k] ?? 0) + 1 }
const claves = [...plan.keys()].sort((a, b) => { const [ax, ay] = a.split(',').map(Number), [bx, by] = b.split(',').map(Number); return ay - by || ax - bx })
const ctx = new Map<string, { agua: number; pozos: boolean; libre: boolean }>(), sueloNuevo = new Map<string, string>()
const tocadas: { x: number; y: number; z: number }[] = []
for (const k of claves) {
  const [x, y] = k.split(',').map(Number), p = plan.get(k)!
  const junto = distA((a, b) => construido.has(`${a},${b}`), x, y, 2) <= 2
  const c = { agua: distA(esAguaEn, x, y, 3), pozos: false, libre: false }
  c.pozos = !junto && c.agua > 1 && distA(calzada, x, y, 4) > 4 && dLinea(CAMINO, x, y) > 5
  c.libre = !junto && distA(calzada, x, y, 4) > 3 && dLinea(CAMINO, x, y) > 4
  let s = suelo(p.b, x, y, c)
  if (p.agua && p.b !== 'cienaga') s = 'shallow water'                              // las charcas de antes, ahora someras
  ctx.set(k, c); sueloNuevo.set(k, s)
  mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(s)) }]); tocadas.push({ x, y, z: 7 })
  suma(`bioma_${p.b}`); suma(`suelo_${s}`)
}
// huecos vacíos dentro de la silueta de la isla (bahía): agua
const hull = (() => {   // envolvente convexa de la costa del atlas
  const pts = [...(ATLAS.costa.isla_principal as P2[])].sort((a, b) => a[0] - b[0] || a[1] - b[1])
  const cr = (o: P2, a: P2, b: P2) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
  const lo: P2[] = [], up: P2[] = []
  for (const p of pts) { while (lo.length >= 2 && cr(lo[lo.length - 2], lo[lo.length - 1], p) <= 0) lo.pop(); lo.push(p) }
  for (const p of [...pts].reverse()) { while (up.length >= 2 && cr(up[up.length - 2], up[up.length - 1], p) <= 0) up.pop(); up.push(p) }
  return [...lo.slice(0, -1), ...up.slice(0, -1)]
})()
let huecos = 0
const huecosTocados: { x: number; y: number; z: number }[] = []
for (let y = 960; y <= 3040; y++) for (let x = 580; x <= 1800; x++) {
  if (T(x, y) || NO_RELLENAR.some(r => dentroR(r, x, y))) continue
  if (!enPoligono(hull, x, y) && dLinea([...hull, hull[0]], x, y) > 14) continue
  mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb('sea')) }]); huecosTocados.push({ x, y, z: 7 }); huecos++
}
mut.borderizeSelection([...tocadas, ...huecosTocados])

// ── 3. vegetación ─────────────────────────────────────────────────────────────────────────────────────────────
const soloSuelo = (x: number, y: number) => { const t = T(x, y); return !!t && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) }
for (const k of claves) {
  const [x, y] = k.split(',').map(Number), p = plan.get(k)!, s = sueloNuevo.get(k)!
  if (!soloSuelo(x, y)) continue
  if (s === 'sea') continue
  const id = deco(p.b, x, y, ctx.get(k)!, Math.random(), s)
  if (id) { mut.addItem(x, y, 7, { id }); suma('deco') }
}

// ── 4. comprobaciones ─────────────────────────────────────────────────────────────────────────────────────────
const fallos: string[] = []
for (const [k, h] of construido) { const [x, y] = k.split(',').map(Number); if (huella(T(x, y)) !== h) fallos.push(`construido cambiado en (${x},${y})`) }
const despues = medir()
console.log(`BFS antes: ${JSON.stringify(antes)}\nBFS después: ${JSON.stringify(despues)}`)
if (antes.juncobruma !== despues.juncobruma) fallos.push(`atajo o corte: Juncobruma ${antes.juncobruma} → ${despues.juncobruma}`)
// la esquina NO del istmo es una península de cuello estrecho que un árbol puede cerrar: solo es fallo si se ACORTA
if (despues.istmo !== undefined && despues.istmo < antes.istmo!) fallos.push(`atajo: istmo ${antes.istmo} → ${despues.istmo}`)
if (despues.tierras_grises !== undefined) fallos.push('Tierras Grises alcanzables a pie')
if (despues.tierras_altas! > antes.tierras_altas!) fallos.push('atajo a Tierras Altas')
for (const n of ['salinas', 'camino_cicatriz']) if (despues[n] === undefined || despues[n]! <= despues.juncobruma!) fallos.push(`${n}: ${despues[n]} pasos (debe ser > Juncobruma)`)
{ const p = bfs(JUNCO, 1236); const sur = [...p.keys()].find(k => +k.split(',')[1] >= 2480); if (sur) fallos.push(`atajo Marismas → sur sin pasar por la Costa: llega a ${sur}`); else console.log(`Marismas → sur (x ≥ 1236): cerrado (${p.size} casillas)`) }
// barrido: vacíos dentro de la silueta de la isla (fuera de las cajas vacías y lo que no se rellena a propósito)
let vacios = 0
for (let y = 980; y <= 3020; y++) for (let x = 590; x <= 1770; x++) if (!T(x, y) && enPoligono(ATLAS.costa.isla_principal, x, y) && !NO_RELLENAR.some(r => dentroR(r, x, y))) vacios++
console.log(`huecos rellenados con agua: ${huecos}; vacíos que quedan dentro de la silueta: ${vacios}`)
console.log(`cifras: ${JSON.stringify(cifras)}`)
if (fallos.length) { console.error(`FALLOS (${fallos.length}):\n` + fallos.slice(0, 30).join('\n')); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: paleta de biomas (tools/map-editor/scripts/repintar_biomas.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-PALETA-vigilia.otbm`)); console.log(`respaldo: ${resp}/${marca}-PALETA-vigilia.otbm`) }
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), await serializeOtbm(map))
console.log(`escrito ${path.join(OUT, 'vigilia.otbm')}`)
