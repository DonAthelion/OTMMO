// TIERRAS ALTAS · parte (d): el Río del Deshielo. Nace al pie sur del Macizo del Rompehielo (el agua del deshielo) y baja
// serpenteando al suroeste por el Pinar Blanco hasta el mar de la costa sur. El camino de Fuerte Brasa a la cabaña del
// trampero lo cruza por un puente de piedra; más abajo hay un vado de piedras y, en la orilla este, un molino en ruinas
// con su rueda. Los monstruos que quedaban en el cauce pasan a la orilla. Plano: vault
// OT-MMO/mapas/tierras-altas-diversidad.md. Requiere [ALTAS-MACIZO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/altas_rio.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[ALTAS-RIO]'
type P2 = [number, number]
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }
const k2 = (x: number, y: number) => `${x},${y}`

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[ALTAS-MACIZO]'))) throw new Error('falta [ALTAS-MACIZO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Tierras Altas: el Río del Deshielo')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const cifras: Record<string, number> = {}, suma = (k: string) => { cifras[k] = (cifras[k] ?? 0) + 1 }

// ── 1. El cauce ───────────────────────────────────────────────────────────────────────────────────────────────────────
const RIO: P2[] = [[1452, 1142], [1449, 1152], [1452, 1163], [1447, 1175], [1443, 1187], [1442, 1198], [1436, 1210],
  [1428, 1220], [1418, 1229], [1408, 1237], [1401, 1244]]
const ancho = (x: number, y: number) => { const t = Math.min(1, Math.max(0, (y - 1142) / 60)); return 0.7 + t * 0.9 + ruido(x, y, 5, 7) * 0.7 }   // estrecho al nacer, ancho abajo
const enRio = (x: number, y: number) => dLinea(RIO, x, y) <= ancho(x, y)
const VADO_Y = 1220
const camino = (x: number, y: number) => brocha(x, y) === 'dirt' && y >= 1190 && y <= 1212
const cauce = new Set<string>()
for (let y = 1138; y <= 1250; y++) for (let x = 1390; x <= 1462; x++) {
  if (!enRio(x, y)) continue
  const t = T(x, y); if (!t) continue
  if (t.houseId) throw new Error(`casa en (${x},${y})`)
  const b = brocha(x, y) ?? ''
  if (/water|sea/.test(b) || /mountain/.test(b)) continue
  if (camino(x, y) || [[0, 1], [0, -1], [0, 2], [0, -2]].some(([dx, dy]) => camino(x + dx, y + dy))) { suelo(x, y, 'stone floor'); suma('puente') }
  else if (y >= VADO_Y && y <= VADO_Y + 1) { suelo(x, y, 'rock soil'); suma('vado') }
  else { suelo(x, y, 'sea'); suma('rio'); cauce.add(k2(x, y)) }
}

// ── 2. El molino en ruinas: en la orilla este, a la altura del vado; la rueda en el agua de al lado ───────────────────
const orillaEste = (y: number) => { let x = 1462; while (x > 1390 && !cauce.has(k2(x, y))) x--; return x + 1 }
const MY = VADO_Y + 6, MX = orillaEste(MY) + 2
const MOLINO = { x0: MX, y0: MY - 2, x1: MX + 5, y1: MY + 2 }
for (let y = MOLINO.y0; y <= MOLINO.y1; y++) for (let x = MOLINO.x0; x <= MOLINO.x1; x++) {
  const t = T(x, y); if (!t || t.houseId || cauce.has(k2(x, y))) throw new Error(`el molino no cabe en (${x},${y})`)
  suelo(x, y, 'cobblestone'); suma('molino')
}
mut.borderizeSelection(tocadas)
// muros en ruinas (ruin wall): el contorno con huecos (la puerta mira al río y faltan trozos)
const HUECOS = new Set([k2(MOLINO.x0, MY), k2(MOLINO.x0 + 2, MOLINO.y0), k2(MOLINO.x1, MY + 1), k2(MOLINO.x1 - 1, MOLINO.y1), k2(MOLINO.x0 + 3, MOLINO.y1)])
for (let x = MOLINO.x0; x <= MOLINO.x1; x++) for (const y of [MOLINO.y0, MOLINO.y1]) if (!HUECOS.has(k2(x, y))) mut.paintWall(x, y, 7, wb('ruin wall'))
for (let y = MOLINO.y0 + 1; y < MOLINO.y1; y++) for (const x of [MOLINO.x0, MOLINO.x1]) if (!HUECOS.has(k2(x, y))) mut.paintWall(x, y, 7, wb('ruin wall'))
const RUEDA: P2 = [MOLINO.x0 - 1, MY - 1]
if (objetos.has(1941)) mut.addItem(RUEDA[0], RUEDA[1], 7, { id: 1941 })
for (const [x, y, id] of [[MOLINO.x0 + 2, MY, 1855], [MOLINO.x0 + 4, MY - 1, 1857]] as [number, number, number][]) if (objetos.has(id)) mut.addItem(x, y, 7, { id })

// ── 3. Comprobaciones: BFS desde Fuerte Brasa ─────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const INI: P2 = [1495, 1226]
const vis = new Set<string>([k2(...INI)]), cola: P2[] = [INI]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (Math.abs(x + dx - 1440) > 120 || Math.abs(y + dy - 1200) > 100) continue; if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } }
const fallos: string[] = []
const xv = [...Array(60).keys()].map(i => 1400 + i).filter(x => enRio(x, VADO_Y))
const ox = Math.min(...xv) - 1, ex = Math.max(...xv) + 1
const cerca = (x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis.has(k2(x + dx, y + dy)))
for (const [n, x, y] of [['orilla oeste del vado', ox, VADO_Y], ['orilla este del vado', ex, VADO_Y], ['dentro del molino', MOLINO.x0 + 2, MY + 1],
  ['cabaña del trampero', 1425, 1197], ['el Pinar al oeste del río', 1400, 1190]] as [string, number, number][])
  if (!cerca(x, y)) fallos.push(`${n} (${x},${y}) inalcanzable`)
if (!cifras.puente) fallos.push('el camino no cruza el río: no hay puente')
if (!cifras.vado) fallos.push('no hay vado')
console.log(JSON.stringify(cifras), `vado x ${ox}-${ex} y ${VADO_Y} · molino ${MOLINO.x0},${MOLINO.y0}-${MOLINO.x1},${MOLINO.y1} · rueda ${RUEDA}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: el Río del Deshielo (tools/map-editor/scripts/altas_rio.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }

// ── 4. Spawns que caen en el agua: a la casilla pisable más cercana ────────────────────────────────────────────────────
let monXml = fs.readFileSync(MONS, 'utf8'); let movidos = 0, quitados = 0
monXml = monXml.replace(/<monster centerx="(\d+)" centery="(\d+)" centerz="7"([^>]*)>([\s\S]*?)<\/monster>/g, (todo, sx, sy, resto, cuerpo) => {
  const cx = Number(sx), cy = Number(sy)
  if (cx < 1380 || cx > 1475 || cy < 1130 || cy > 1260) return todo
  const nuevo = cuerpo.replace(/<monster name="([^"]+)" x="(-?\d+)" y="(-?\d+)" z="7"([^>]*)\/>/g, (m: string, n: string, dx: string, dy: string, r: string) => {
    const x = cx + Number(dx), y = cy + Number(dy)
    if (pisable(x, y)) return m
    for (let d = 1; d <= 4; d++) for (let oy = -d; oy <= d; oy++) for (let ox2 = -d; ox2 <= d; ox2++) if (pisable(x + ox2, y + oy) && vis.has(k2(x + ox2, y + oy))) { movidos++; return `<monster name="${n}" x="${Number(dx) + ox2}" y="${Number(dy) + oy}" z="7"${r}/>` }
    quitados++; return ''
  })
  return `<monster centerx="${sx}" centery="${sy}" centerz="7"${resto}>${nuevo}</monster>`
})
console.log(`spawns: ${movidos} movidos a la orilla, ${quitados} quitados`)
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-RIO-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-RIO-vigilia-monster.xml`)) }
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml)
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
