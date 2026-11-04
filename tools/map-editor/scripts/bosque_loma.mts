// BOSQUE DEL TUERTO · parte (a): la Loma del Tuerto, monte suave de 2 pisos (7→6→5) alrededor del peñasco de la Cueva
// de los Contrabandistas, con la torre de vigía en ruinas en la cima. Plano: vault OT-MMO/mapas/bosque-tuerto-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/bosque_loma.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// · Piso 7: roca (L1, incluye el peñasco que ya había); piso 6: terraza sobre L1; roca del piso 6 (L2) con la cima (piso 5).
// · Accesos: rampa al suroeste (la fácil), cuerda en la cara este (la primera del juego, con cartel: actionId 46520,
//   server/scripts/bosque/cartel.lua) y rampa al norte de la cima. La boca de la cueva (1244,1362) queda libre.
// · En la cima, un anillo roto de muro de piedra: las ruinas de la torre de vigía.
// Comprobación: BFS 3D desde el templo a las tres llegadas y a la boca de la cueva.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[BOSQUE-LOMA]'
type P2 = [number, number]
let semilla = 20261104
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
mut.beginBatch('Bosque: la Loma del Tuerto')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const agua = (x: number, y: number) => /water|sea/.test(brocha(x, y) ?? 'sea')
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const CAJA = [1215, 1330, 1272, 1368]   // x0 y0 x1 y1: nada se toca fuera
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const t = T(x, y); if (t?.houseId) throw new Error(`casa en (${x},${y})`)
  for (const z of [5, 6]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existe`)
}

// ── 1. Huellas ─────────────────────────────────────────────────────────────────────────────────────────────
const BOCA: P2 = [1244, 1362]
const hueco = (x: number, y: number) => x >= BOCA[0] - 4 && x <= BOCA[0] + 4 && y >= BOCA[1] - 2   // delante de la boca de la cueva
const roca = (x: number, y: number) => brocha(x, y) === 'mountain'
const L1 = new Set<string>(), L2 = new Set<string>()
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const d1 = Math.hypot((x - 1243) / 21, (y - 1349) / 13), d2 = Math.hypot((x - 1238) / 9, (y - 1344) / 5.5)
  if ((d1 <= 1 + (ruido(x, y, 8, 1) - 0.5) * 0.22 || roca(x, y)) && !hueco(x, y) && !agua(x, y)) L1.add(k2(x, y))
  if (d2 <= 1 + (ruido(x, y, 7, 2) - 0.5) * 0.16) L2.add(k2(x, y))
}
for (const k of L2) if (!L1.has(k)) L2.delete(k)
for (const s of [L1, L2]) for (let n = 0; n < 3; n++) for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const k = k2(x, y), v = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dy]) => s.has(k2(x + dx, y + dy))).length
  if (!s.has(k) && v >= 3 && (s === L2 ? L1.has(k) : !hueco(x, y) && !agua(x, y))) s.add(k); else if (s.has(k) && v <= 1 && !roca(x, y)) s.delete(k)
}
const dentro = (s: Set<string>, x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => s.has(k2(x + dx, y + dy)))
const Z6 = new Set([...L1].filter(k => dentro(L1, ...de(k)) && !L2.has(k)))
const Z5 = new Set([...L2].filter(k => dentro(L2, ...de(k))))

// ── 2. Suelos ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of L1) { const [x, y] = de(k); if (!roca(x, y)) { suelo(x, y, 7, 'mountain'); suma('roca_z7') } }
for (const k of Z6) { const [x, y] = de(k); suelo(x, y, 6, ruido(x, y, 5, 4) < 0.84 ? 'grass' : 'dirt'); suma('terraza_z6') }
for (const k of L2) { const [x, y] = de(k); if (!Z6.has(k) && dentro(L1, x, y)) suelo(x, y, 6, 'mountain') }
for (const k of Z5) { const [x, y] = de(k); suelo(x, y, 5, ruido(x, y, 4, 5) < 0.8 ? 'grass' : 'dirt'); suma('cima_z5') }

// ── 3. Accesos ─────────────────────────────────────────────────────────────────────────────────────────────
const ext = (s: Set<string>, f: (x: number, y: number) => number, filtro: (x: number, y: number) => boolean) => [...s].map(de).filter(([x, y]) => filtro(x, y)).sort((a, b) => f(...b) - f(...a))[0]
const XR = 1230   // rampa del suroeste
const [rsx, rsy] = ext(Z6, (_x, y) => y, x => x === XR)
const RS: P2 = [rsx, rsy + 1]
for (let y = RS[1]; y <= CAJA[3] && L1.has(k2(rsx, y)); y++) { suelo(rsx, y, 7, 'dirt mountain ground'); for (const dx of [-1, 1]) if (!L1.has(k2(rsx + dx, y))) suelo(rsx + dx, y, 7, 'mountain') }
let pieS = RS[1]; while (L1.has(k2(rsx, pieS + 1))) pieS++
const yC = 1350, xe = Math.max(...[...L1].map(de).filter(([, y]) => y === yC).map(([x]) => x))
let xC = xe; while (!Z6.has(k2(xC, yC + 1)) && xC > xe - 6) xC--
if (!Z6.has(k2(xC, yC + 1))) throw new Error('la cuerda no tiene terraza al sur')
for (let x = xC; x <= xe; x++) suelo(x, yC, 7, 'dirt mountain ground')
const XC = 1238   // la cima se sube por su cara SUR (la terraza es ancha ahí): rampa 1956/1957 en el piso 6, 469 encima
const [cnx, csy] = ext(Z5, (_x, y) => y, x => x === XC)
const CR: P2 = [cnx, csy + 1]
let yt = CR[1] + 2; while (!Z6.has(k2(cnx, yt)) && yt < CR[1] + 8) yt++
if (!Z6.has(k2(cnx, yt))) throw new Error('sin terraza al sur de la cima')
for (let y = CR[1]; y < yt; y++) { suelo(cnx, y, 6, 'dirt mountain ground'); for (const dx of [-1, 1]) if (!Z6.has(k2(cnx + dx, y))) suelo(cnx + dx, y, 6, 'mountain') }
suelo(cnx, CR[1], 5, 'dirt mountain ground')
const cny = csy   // para el informe
mut.borderizeSelection(tocadas)
sueloId(xC, yC, 7, 386)
poner(rsx, RS[1], 7, 1956); poner(rsx, RS[1] + 1, 7, 1957); sueloId(rsx, rsy + 1, 6, 469)
poner(cnx, CR[1], 6, 1956); poner(cnx, CR[1] + 1, 6, 1957); sueloId(cnx, CR[1], 5, 469)

// ── 4. Torre de vigía en ruinas (cima) y vegetación ────────────────────────────────────────────────────────────
const TORRE: P2 = [cnx, csy - 4]
const muro = wb('heavy stones wall')
let tramos = 0
for (let a = 0; a < 16; a++) {
  if ([2, 3, 7, 11, 12].includes(a)) continue   // huecos: la torre está rota
  const x = Math.round(TORRE[0] + 2.6 * Math.cos(a * Math.PI / 8)), y = Math.round(TORRE[1] + 2.2 * Math.sin(a * Math.PI / 8))
  if (Z5.has(k2(x, y)) && !(x === cnx && y >= csy - 1)) { mut.paintWall(x, y, 5, muro); tramos++ }
}
suma('torre_tramos', tramos)
const ARBOLES = [3615, 3621, 3617, 3622], MATAS = [21935, 6217, 6218, 6215, 4579], PIEDRAS = [1855, 1857, 1858]
const libre = (x: number, y: number) => Math.abs(x - rsx) > 1 && !(Math.abs(x - cnx) <= 1 && y >= csy - 1) && !(y >= yC - 1 && y <= yC + 2 && x >= xC - 2) && Math.hypot(x - TORRE[0], y - TORRE[1]) > 3.5
const elegir = (l: number[]) => l[Math.floor(Math.random() * l.length)]
const vegetar = (set: Set<string>, z: number, pArbol: number) => { for (const k of set) { const [x, y] = de(k); if (!libre(x, y)) continue; const r = Math.random(), bosque = ruido(x, y, 8, 6 + z) > 0.55
  if (r < (bosque ? pArbol * 3 : pArbol)) { poner(x, y, z, elegir(ARBOLES)); suma(`arboles_z${z}`) } else if (r < 0.16) poner(x, y, z, elegir(MATAS)); else if (r < 0.18) poner(x, y, z, elegir(PIEDRAS)) } }
vegetar(Z6, 6, 0.04); vegetar(Z5, 5, 0.01)
const despejar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const ANTES: P2[] = [1, 2, 3].flatMap(d => [[rsx, pieS + d], [xe + d, yC]] as P2[])
for (const [x, y] of ANTES) despejar(x, y)
const CARTEL: P2 = [xe + 2, yC + 1]
despejar(...CARTEL); poner(CARTEL[0], CARTEL[1], 7, 2012); (T(...CARTEL)!.items.at(-1) as any).actionId = 46520

// ── 5. Comprobaciones: BFS 3D ────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const SALTOS = new Map<string, [number, number, number]>([
  [`${rsx},${RS[1]},7`, [rsx, RS[1] - 1, 6]], [`${rsx},${RS[1]},6`, [rsx, RS[1] + 1, 7]],
  [`${xC},${yC},7`, [xC, yC + 1, 6]],
  [`${cnx},${CR[1]},6`, [cnx, CR[1] - 1, 5]], [`${cnx},${CR[1]},5`, [cnx, CR[1] + 1, 6]],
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
const llega = (n: string, p: [number, number, number]) => { if (!pasos.has(p.join(','))) fallos.push(`${n} ${p} inalcanzable`) }
llega('rampa (arriba)', [rsx, RS[1] - 1, 6]); llega('cuerda (arriba)', [xC, yC + 1, 6]); llega('cima', [cnx, CR[1] - 1, 5])
if (![[0, 1], [1, 0], [-1, 0]].some(([dx, dy]) => pasos.has(`${BOCA[0] + dx},${BOCA[1] + dy},7`))) fallos.push('la boca de la cueva quedó sin acceso')
const z6ok = [...Z6].filter(k => pasos.has(`${k},6`)).length, z5ok = [...Z5].filter(k => pasos.has(`${k},5`)).length
if (z6ok < Z6.size * 0.9) fallos.push(`terraza: solo ${z6ok}/${Z6.size} alcanzables`)
if (z5ok < Z5.size * 0.85) fallos.push(`cima: solo ${z5ok}/${Z5.size} alcanzables`)
console.log(`rampa ${RS} · cuerda ${xC},${yC} · cima ${CR} · torre ${TORRE} · cartel ${CARTEL} · terraza ${z6ok}/${Z6.size} · cima ${z5ok}/${Z5.size}`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: la Loma del Tuerto (tools/map-editor/scripts/bosque_loma.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-LOMA-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'loma-sitios.json'), JSON.stringify({ rampa: [...RS, 7], cuerda: [xC, yC, 7], cima: [...CR, 6], torre: [...TORRE, 5], cartel: [...CARTEL, 7], boca: [...BOCA, 7] }, null, 1) + '\n')
console.log(`escrito ${OUT}/${path.basename(MAPA)}`)
