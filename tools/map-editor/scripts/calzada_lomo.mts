// CALZADA VIEJA · parte (a): El Lomo (montaña en terrazas 7-6-5), desvío de la calzada por el este y el Arroyo del Lomo con su puente.
// Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3). Solo terreno: torre, campamentos y cueva van en otras tandas.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_lomo.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// · El Lomo: piso 7 roca (L1), piso 6 terraza transitable sobre L1, roca del piso 6 (L2) con la cima (piso 5) encima.
// · Accesos: rampa al sur (7→6), cuerda en la cara este (7→6, hoyo de cuerda 386), rampa al norte de la cima (6→5).
// · La calzada deja la recta entre y 1680 y 1788 y rodea la montaña por el este; el arroyo baja de la turbera al mar
//   del oeste por el pie norte de El Lomo y la calzada lo cruza por un puente de madera.
// Comprobación: BFS 3D templo → Juncobruma, y las tres llegadas (6 por la rampa, 6 por la cuerda, 5 por la cima).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[CALZADA-LOMO]'
type P2 = [number, number]
let semilla = 20261103
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: El Lomo')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const agua = (x: number, y: number) => /water|sea/.test(brocha(x, y) ?? 'sea')
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const CAJA = [1326, 1676, 1446, 1792]   // x0 y0 x1 y1: nada se toca fuera
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const t = T(x, y); if (t?.houseId) throw new Error(`casa en (${x},${y})`)
  for (const z of [5, 6, 8]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existe`)
}

// ── 1. Huellas ─────────────────────────────────────────────────────────────────────────────────────────────
const L1 = new Set<string>(), L2 = new Set<string>()   // L1: roca del piso 7 · L2: roca del piso 6 (cima encima)
for (let y = 1690; y <= 1784; y++) for (let x = 1330; x <= 1392; x++) {
  const d1 = Math.hypot((x - 1360) / 25, (y - 1737) / 44), d2 = Math.hypot((x - 1357) / 13, (y - 1740) / 27)
  if (d1 <= 1 + (ruido(x, y, 10, 1) - 0.5) * 0.24 && !(x < 1338 && agua(x, y))) L1.add(k2(x, y))
  if (d2 <= 1 + (ruido(x, y, 9, 2) - 0.5) * 0.16) L2.add(k2(x, y))
}
for (const k of L2) if (!L1.has(k)) L2.delete(k)
for (const s of [L1, L2]) for (let n = 0; n < 3; n++) for (let y = 1690; y <= 1784; y++) for (let x = 1330; x <= 1392; x++) {   // sin huecos ni dientes de 1
  const k = k2(x, y), v = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dy]) => s.has(k2(x + dx, y + dy))).length
  if (!s.has(k) && v >= 3 && (s === L2 ? L1.has(k) : !(x < 1338 && agua(x, y)))) s.add(k); else if (s.has(k) && v <= 1) s.delete(k)
}
const dentro = (s: Set<string>, x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => s.has(k2(x + dx, y + dy)))
const Z6 = new Set([...L1].filter(k => dentro(L1, ...de(k)) && !L2.has(k)))   // terraza del piso 6
const Z5 = new Set([...L2].filter(k => dentro(L2, ...de(k))))                  // cima (piso 5)

// ── 2. Calzada nueva y arroyo ──────────────────────────────────────────────────────────────────────────────
const CALZADA: P2[] = [[1398, 1680], [1405, 1696], [1410, 1720], [1409, 1748], [1401, 1772], [1395, 1788]]
const ARROYO: P2[] = [[1440, 1712], [1424, 1700], [1408, 1690], [1394, 1686], [1376, 1684], [1356, 1684], [1340, 1689], [1327, 1694]]
const enCalzada = (x: number, y: number) => dLinea(CALZADA, x, y) <= 1.1
const enArroyo = (x: number, y: number) => dLinea(ARROYO, x, y) <= 0.9 + ruido(x, y, 4, 3) * 0.6
for (let y = 1682; y <= 1786; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++)   // la calzada vieja de ese tramo vuelve a ser prado
  if (brocha(x, y) === 'cobblestone' && !enCalzada(x, y) && (y > 1683 || x < 1396)) { suelo(x, y, 7, 'grass'); suma('calzada_vieja_a_prado') }
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const k = k2(x, y)
  if (L1.has(k)) { suelo(x, y, 7, 'mountain'); suma('roca_z7'); continue }
  const c = y >= 1680 && y <= 1788 && enCalzada(x, y), a = enArroyo(x, y)
  if (c && a) { suelo(x, y, 7, 'wooden floor'); suma('puente') }
  else if (c) { suelo(x, y, 7, 'cobblestone'); suma('calzada') }
  else if (a && !agua(x, y)) { suelo(x, y, 7, 'shallow water'); suma('arroyo') }
}
for (const k of Z6) { const [x, y] = de(k); suelo(x, y, 6, ruido(x, y, 5, 4) < 0.84 ? 'grass' : 'dirt'); suma('terraza_z6') }
for (const k of L2) { const [x, y] = de(k); if (!Z6.has(k) && dentro(L1, x, y)) suelo(x, y, 6, 'mountain') }
for (const k of Z5) { const [x, y] = de(k); suelo(x, y, 5, ruido(x, y, 4, 5) < 0.84 ? 'grass' : 'dirt'); suma('cima_z5') }

// ── 3. Accesos ─────────────────────────────────────────────────────────────────────────────────────────────
const ext = (s: Set<string>, f: (x: number, y: number) => number, filtro: (x: number, y: number) => boolean) => [...s].map(de).filter(([x, y]) => filtro(x, y)).sort((a, b) => f(...b) - f(...a))[0]
// rampa sur (1956 sube al norte; 1957 debajo): en la punta sur, x 1360
const [rsx, rsy] = ext(Z6, (_x, y) => y, x => x === 1360)
const RS: P2 = [rsx, rsy + 1]                            // casilla de la rampa (piso 7)
for (let y = RS[1]; y <= 1786 && L1.has(k2(rsx, y)); y++) { suelo(rsx, y, 7, 'dirt mountain ground'); for (const dx of [-1, 1]) if (!L1.has(k2(rsx + dx, y))) suelo(rsx + dx, y, 7, 'mountain') }
let pieS = RS[1]; while (L1.has(k2(rsx, pieS + 1))) pieS++
// cuerda este (386): hueco de 3 en la cara este a y 1745; se sube al sur (1746) del piso 6
const yC = 1745, xe = Math.max(...[...L1].map(de).filter(([, y]) => y === yC).map(([x]) => x))
let xC = xe; while (!Z6.has(k2(xC, yC + 1)) && xC > xe - 6) xC--
if (!Z6.has(k2(xC, yC + 1))) throw new Error('la cuerda no tiene terraza al sur')
for (let x = xC; x <= xe; x++) suelo(x, yC, 7, 'dirt mountain ground')
// cima: rampa 1954 (piso 6, baja la cima al sur) bajo el 485 del piso 5, en la cara norte de la cima, x 1357
const [cnx, cny] = ext(Z5, (_x, y) => -y, x => x === 1357)
if (!Z6.has(k2(cnx, cny - 2)) && !L2.has(k2(cnx, cny - 2))) throw new Error('sin terraza al norte de la cima')
for (const y of [cny - 2, cny - 1]) suelo(cnx, y, 6, 'dirt mountain ground')   // del borde de la terraza a la escalera, entre roca
suelo(cnx, cny - 1, 5, 'dirt mountain ground')
mut.borderizeSelection(tocadas)
sueloId(xC, yC, 7, 386)
poner(rsx, RS[1], 7, 1956); poner(rsx, RS[1] + 1, 7, 1957); sueloId(rsx, rsy + 1, 6, 469)
poner(cnx, cny - 1, 6, 1954); poner(cnx, cny - 1, 5, 485)
// vegetación suelta (la del bosque de alrededor): árboles, matas y piedras; nunca en accesos ni sus pasillos
const ARBOLES = [3615, 3621, 3617, 3622], MATAS = [21935, 6217, 6218, 6215, 4579], PIEDRAS = [1855, 1857, 1858]
const libre = (x: number, y: number) => Math.abs(x - rsx) > 1 && Math.abs(x - cnx) > 1 && !(y >= yC - 1 && y <= yC + 2 && x >= xC - 2)
const elegir = (l: number[]) => l[Math.floor(Math.random() * l.length)]
const vegetar = (set: Set<string>, z: number, pArbol: number) => { for (const k of set) { const [x, y] = de(k); if (!libre(x, y)) continue; const r = Math.random(), bosque = ruido(x, y, 8, 6 + z) > 0.55
  if (r < (bosque ? pArbol * 3 : pArbol)) { poner(x, y, z, elegir(ARBOLES)); suma(`arboles_z${z}`) } else if (r < 0.16) poner(x, y, z, elegir(MATAS)); else if (r < 0.18) poner(x, y, z, elegir(PIEDRAS)) } }
vegetar(Z6, 6, 0.035); vegetar(Z5, 5, 0.012)

// delante de la rampa y del hueco de la cuerda, sin árboles ni matas
const despejar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const ANTES: P2[] = [1, 2, 3].flatMap(d => [[rsx, pieS + d], [xe + d, yC]] as P2[])
for (const [x, y] of ANTES) despejar(x, y)

// ── 4. Comprobaciones: BFS 3D ────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const SALTOS = new Map<string, [number, number, number]>([
  [`${rsx},${RS[1]},7`, [rsx, RS[1] - 1, 6]], [`${rsx},${RS[1]},6`, [rsx, RS[1] + 1, 7]],
  [`${xC},${yC},7`, [xC, yC + 1, 6]],
  [`${cnx},${cny - 1},6`, [cnx, cny, 5]], [`${cnx},${cny - 1},5`, [cnx, cny - 2, 6]],
])
const pasos = new Map<string, number>([['1512,1397,7', 0]]), cola: [number, number, number][] = [[1512, 1397, 7]]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], d = pasos.get(`${x},${y},${z}`)!, s = SALTOS.get(`${x},${y},${z}`)
  const vs: [number, number, number][] = [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  if (s) { if (z === 7 && x === xC && y === yC) vs.push(s); else vs.length = 0, vs.push(s) }
  for (const v of vs) { const k = v.join(','); if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.set(k, d + 1); cola.push(v) } }
}
const fallos: string[] = []
for (const [x, y] of ANTES) if (!transitable(x, y, 7)) fallos.push(`(${x},${y},7) delante de un acceso no se pisa`)
const jb = pasos.get('1400,1971,7'); if (jb === undefined) fallos.push('Juncobruma inalcanzable')
const llega = (n: string, p: [number, number, number]) => { if (!pasos.has(p.join(','))) fallos.push(`${n} ${p} inalcanzable`) }
llega('rampa sur (arriba)', [rsx, RS[1] - 1, 6]); llega('cuerda (arriba)', [xC, yC + 1, 6]); llega('cima', [cnx, cny, 5])
const z6ok = [...Z6].filter(k => pasos.has(`${k},6`)).length, z5ok = [...Z5].filter(k => pasos.has(`${k},5`)).length
if (z6ok < Z6.size * 0.9) fallos.push(`terraza: solo ${z6ok}/${Z6.size} alcanzables`)
if (z5ok < Z5.size * 0.9) fallos.push(`cima: solo ${z5ok}/${Z5.size} alcanzables`)
console.log(`rampa sur ${RS} · cuerda ${xC},${yC} · cima ${cnx},${cny - 1} · terraza ${z6ok}/${Z6.size} · cima ${z5ok}/${Z5.size} · Juncobruma ${jb} pasos (antes 738)`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: El Lomo, desvio de la calzada y Arroyo del Lomo (tools/map-editor/scripts/calzada_lomo.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-LOMO-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'lomo-sitios.json'), JSON.stringify({ rampa_sur: [...RS, 7], cuerda: [xC, yC, 7], cima: [cnx, cny - 1, 6], calzada: CALZADA, arroyo: ARROYO }, null, 1) + '\n')
console.log(`escrito ${OUT}/${path.basename(MAPA)}`)
