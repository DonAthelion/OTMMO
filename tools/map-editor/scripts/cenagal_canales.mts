// MARISMAS DE CENAGAL · parte (a): canales, lagunas y pasarelas (M1, M8). Tres canales serpentean desde la ría del este
// (agua de mar) y desde el Lodazal hacia las Turberas (agua de ciénaga); donde cortan una pasarela queda un puente de tablas,
// y el Canal Hondo tiene un vado de piedras. Dos lagunas cortan las pasarelas rectas (norte-sur por x 1403 y este-oeste por
// y 2042) y las obligan a rodear. Los monstruos que caen en el agua pasan a la orilla. Plano: vault
// OT-MMO/mapas/marismas-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/cenagal_canales.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CENAGAL-CANALES]'
type P2 = [number, number]
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }
const k2 = (x: number, y: number) => `${x},${y}`

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-SEPARADA]'))) throw new Error('falta [CENAGAL-SEPARADA]')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cenagal: canales, lagunas y pasarelas')
const tocadas: { x: number; y: number; z: number }[] = []
const hechas = new Map<string, string>()
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }); hechas.set(k2(x, y), n) }
const cifras: Record<string, number> = {}, suma = (k: string) => { cifras[k] = (cifras[k] ?? 0) + 1 }

// ── Lo que no se toca: puntos y áreas de cenagal/plano.lua (con margen), casas ────────────────────────────────────────────
const lua = fs.readFileSync(path.join(RAIZ, 'server/scripts/cenagal/plano.lua'), 'utf8')
const puntos: P2[] = [...lua.matchAll(/\{ (\d+), (\d+), 7 \}/g)].map(m => [Number(m[1]), Number(m[2])])
const areas = [...lua.matchAll(/\{ (\d+), (\d+), (\d+), (\d+), 7 \}/g)].map(m => m.slice(1, 5).map(Number))
const protegida = (x: number, y: number) => !!T(x, y)?.houseId || puntos.some(([px, py]) => Math.max(Math.abs(px - x), Math.abs(py - y)) <= 2)
  || areas.some(([a, b, c, d]) => x >= a - 1 && x <= c + 1 && y >= b - 1 && y <= d + 1)
const choques: string[] = []
const libre = (x: number, y: number) => { if (protegida(x, y)) { choques.push(k2(x, y)); return false } return !!T(x, y) }
const esAgua = (b?: string) => !!b && /swamp|sea|water/.test(b)

// ── 1. Lagunas que cortan las pasarelas rectas, y el rodeo de tablas ──────────────────────────────────────────────────────
const LAGUNAS = [
  { n: 'Laguna del Medio', c: [1402, 2064] as P2, rx: 5.5, ry: 6.5 },     // corta la pasarela norte-sur
  { n: 'Laguna de los Juncos', c: [1363, 2042] as P2, rx: 7, ry: 4.5 },   // corta la pasarela este-oeste
]
const enLaguna = (x: number, y: number) => LAGUNAS.some(l => ((x - l.c[0]) / l.rx) ** 2 + ((y - l.c[1]) / l.ry) ** 2 <= 1 + (ruido(x, y, 3, 11) - 0.5) * 0.5)
const RODEOS: P2[][] = [
  [[1403, 2054], [1398, 2055], [1392, 2058], [1390, 2064], [1392, 2070], [1398, 2073], [1403, 2074]],
  [[1352, 2042], [1353, 2036], [1358, 2033], [1366, 2032], [1372, 2035], [1374, 2042]],
]
const enRodeo = (x: number, y: number) => RODEOS.some(r => dLinea(r, x, y) <= 1.1)
for (let y = 2020; y <= 2085; y++) for (let x = 1340; x <= 1420; x++) {
  if (enRodeo(x, y)) { if (libre(x, y) && brocha(x, y) !== 'wooden floor') { suelo(x, y, 'wooden floor'); suma('rodeo') } continue }
  if (enLaguna(x, y) && libre(x, y) && !esAgua(brocha(x, y))) { suelo(x, y, 'sea'); suma('laguna') }
}

// ── 2. Canales ────────────────────────────────────────────────────────────────────────────────────────────────────────
const CANALES = [
  { n: 'Canal de los Anguileros', agua: 'sea', a: 1.2, pts: [[1558, 2050], [1540, 2053], [1522, 2059], [1506, 2052], [1490, 2057], [1475, 2065], [1462, 2060], [1449, 2066]] as P2[] },
  { n: 'Canal Hondo', agua: 'sea', a: 1.3, pts: [[1558, 2118], [1540, 2122], [1522, 2118], [1508, 2124], [1495, 2120], [1480, 2126], [1465, 2122], [1452, 2128], [1438, 2124], [1424, 2130], [1410, 2126], [1394, 2129]] as P2[] },
  { n: 'Desagüe de las Turberas', agua: 'sea', a: 0.9, pts: [[1366, 2074], [1356, 2062], [1346, 2052], [1340, 2041], [1336, 2030], [1328, 2020], [1322, 2013]] as P2[] },
]
const VADO_X = [1466, 1467]   // en el Canal Hondo, donde no llega ninguna pasarela: atajo de la orilla norte a la sur
const cauce = new Set<string>()
for (const c of CANALES) {
  const xs = c.pts.map(p => p[0]), ys = c.pts.map(p => p[1])
  for (let y = Math.min(...ys) - 4; y <= Math.max(...ys) + 4; y++) for (let x = Math.min(...xs) - 4; x <= Math.max(...xs) + 4; x++) {
    if (dLinea(c.pts, x, y) > c.a + ruido(x, y, 4, 5) * 0.8) continue
    if (hechas.has(k2(x, y))) continue
    const b = brocha(x, y)
    if (esAgua(b)) { cauce.add(k2(x, y)); continue }
    if (!libre(x, y)) continue
    if (b === 'wooden floor') { suma(`puente ${c.n}`); continue }   // la pasarela existente cruza el canal: ya es puente
    if (c.n === 'Canal Hondo' && VADO_X.includes(x)) { suelo(x, y, 'rock soil'); suma('vado'); continue }
    suelo(x, y, c.agua); suma(c.n); cauce.add(k2(x, y))
  }
}
// puente de tablas donde la pasarela norte-sur (x 1402-1403) llega al Canal Hondo: sigue hacia el campanario
for (let y = 2120; y <= 2140; y++) for (const x of [1402, 1403]) if (cauce.has(k2(x, y))) { suelo(x, y, 'wooden floor'); suma('puente de la pasarela') }
mut.borderizeSelection(tocadas)

// ── 3. Comprobaciones: BFS desde la plaza de Juncobruma ───────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const INI: P2 = [1400, 1995]
const dist = new Map<string, number>([[k2(...INI), 0]]), cola: P2[] = [INI]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i], d = dist.get(k2(x, y))!; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const nx = x + dx, ny = y + dy, k = k2(nx, ny); if (nx < 1230 || nx > 1570 || ny < 1965 || ny > 2210) continue; if (!dist.has(k) && pisable(nx, ny)) { dist.set(k, d + 1); cola.push([nx, ny]) } } }
const pasos = (x: number, y: number) => { let m = Infinity; for (let oy = -1; oy <= 1; oy++) for (let ox = -1; ox <= 1; ox++) m = Math.min(m, dist.get(k2(x + ox, y + oy)) ?? Infinity); return m }
const fallos: string[] = []
if (choques.length) fallos.push(`el agua toca puntos protegidos: ${[...new Set(choques)].slice(0, 12).join(' ')}`)
const OBJ: [string, number, number][] = [['Ivo', 1313, 2046], ['Cosme', 1527, 2080], ['Tragajuncos', 1515, 2152], ['campanario', 1402, 2176],
  ['boca de los Ojos', 1404, 2090], ['salida de la cuerda', 1378, 2140], ['orilla sur del vado', 1466, 2132], ['orilla norte del vado', 1466, 2116]]
for (const [x, y] of puntos) if (y >= 2020) OBJ.push([`punto ${x},${y}`, x, y])
const medidas: string[] = []
for (const [n, x, y] of OBJ) { const p = pasos(x, y); if (p === Infinity) fallos.push(`${n} (${x},${y}) inalcanzable`); else if (!n.startsWith('punto')) medidas.push(`${n} ${p}`) }
for (const c of CANALES) if (!cifras[c.n]) fallos.push(`${c.n} vacío`)
if (!cifras.vado) fallos.push('no hay vado')
if (!cifras['puente de la pasarela']) fallos.push('la pasarela norte-sur no cruza el Canal Hondo')
console.log(JSON.stringify(cifras))
console.log(`pasos desde la plaza: ${medidas.join(' · ')}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: canales, lagunas y pasarelas de Cenagal (tools/map-editor/scripts/cenagal_canales.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }

// ── 4. Spawns que caen en el agua: a la casilla pisable y alcanzable más cercana ──────────────────────────────────────────
let monXml = fs.readFileSync(MONS, 'utf8'); let movidos = 0, quitados = 0
monXml = monXml.replace(/<monster centerx="(\d+)" centery="(\d+)" centerz="7"([^>]*)>([\s\S]*?)<\/monster>/g, (todo, sx, sy, resto, cuerpo) => {
  const cx = Number(sx), cy = Number(sy)
  if (cx < 1235 || cx > 1567 || cy < 1971 || cy > 2206) return todo
  const nuevo = cuerpo.replace(/<monster name="([^"]+)" x="(-?\d+)" y="(-?\d+)" z="7"([^>]*)\/>/g, (m: string, n: string, dx: string, dy: string, r: string) => {
    const x = cx + Number(dx), y = cy + Number(dy)
    if (pisable(x, y)) return m
    for (let d = 1; d <= 5; d++) for (let oy = -d; oy <= d; oy++) for (let ox = -d; ox <= d; ox++) if (pisable(x + ox, y + oy) && dist.has(k2(x + ox, y + oy))) { movidos++; return `<monster name="${n}" x="${Number(dx) + ox}" y="${Number(dy) + oy}" z="7"${r}/>` }
    quitados++; return ''
  })
  return `<monster centerx="${sx}" centery="${sy}" centerz="7"${resto}>${nuevo}</monster>`
})
console.log(`spawns: ${movidos} movidos a la orilla, ${quitados} quitados`)
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-CANALES-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-CANALES-vigilia-monster.xml`)) }
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml)
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
