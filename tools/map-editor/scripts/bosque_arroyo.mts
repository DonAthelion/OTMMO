// BOSQUE DEL TUERTO · parte (b): el Arroyo del Tuerto. Nace al este de la Loma del Tuerto y baja serpenteando al
// sureste hasta el entrante de mar del sur; el Camino de Poniente lo cruza por un puente de madera y más abajo hay un
// vado de piedras. Plano: vault OT-MMO/mapas/bosque-tuerto-diversidad.md. Requiere [BOSQUE-LOMA].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/bosque_arroyo.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// Comprobación: BFS desde el templo hasta la Torre del Linde, la boca de la cueva y las dos orillas del vado.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[BOSQUE-ARROYO]'
type P2 = [number, number]
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[BOSQUE-LOMA]'))) throw new Error('falta [BOSQUE-LOMA] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Bosque: el Arroyo del Tuerto')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const cifras: Record<string, number> = {}, suma = (k: string) => { cifras[k] = (cifras[k] ?? 0) + 1 }

const ARROYO: P2[] = [[1268, 1338], [1272, 1352], [1279, 1366], [1281, 1381], [1286, 1396], [1289, 1411], [1294, 1424], [1300, 1438], [1304, 1447]]
const VADO_Y = 1424   // el vado cruza el arroyo de oeste a este a esta altura
const enArroyo = (x: number, y: number) => dLinea(ARROYO, x, y) <= 0.8 + ruido(x, y, 4, 3) * 0.7
const camino = (x: number, y: number) => brocha(x, y) === 'dirt' && y >= 1392 && y <= 1404
for (let y = 1334; y <= 1452; y++) for (let x = 1258; x <= 1312; x++) {
  if (!enArroyo(x, y)) continue
  const t = T(x, y); if (!t) continue
  if (t.houseId) throw new Error(`casa en (${x},${y})`)
  const b = brocha(x, y) ?? ''
  if (/water|sea/.test(b) || b === 'mountain') continue
  if (camino(x, y) || [[0, 1], [0, -1]].some(([dx, dy]) => camino(x + dx, y + dy) && enArroyo(x, y))) { suelo(x, y, 'wooden floor'); suma('puente') }
  else if (y >= VADO_Y && y <= VADO_Y + 1) { suelo(x, y, 'rock soil'); suma('vado') }
  else { suelo(x, y, 'shallow water'); suma('arroyo') }
}
mut.borderizeSelection(tocadas)

// ── Comprobaciones ──────────────────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const vis = new Set<string>(['1512,1397']), cola: P2[] = [[1512, 1397]]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } }
const fallos: string[] = []
const xv = [...Array(30).keys()].map(i => 1278 + i).filter(x => enArroyo(x, VADO_Y))
const ox = Math.min(...xv) - 1, ex = Math.max(...xv) + 1
for (const [n, x, y] of [['Torre del Linde', 1317, 1392], ['boca de la cueva', 1244, 1363], ['orilla oeste del vado', ox, VADO_Y], ['orilla este del vado', ex, VADO_Y], ['Fortaleza', 1185, 1399]] as [string, number, number][])
  if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis.has(`${x + dx},${y + dy}`))) fallos.push(`${n} (${x},${y}) inalcanzable`)
if (!cifras.puente) fallos.push('el camino no cruza el arroyo: no hay puente')
console.log(JSON.stringify(cifras), `vado x ${ox}-${ex}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: el Arroyo del Tuerto (tools/map-editor/scripts/bosque_arroyo.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-ARROYO-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)}`)
