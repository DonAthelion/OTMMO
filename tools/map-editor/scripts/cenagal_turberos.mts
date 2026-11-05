// MARISMAS DE CENAGAL · parte (d): territorio del Campamento de los Turberos (Ivo Juncal). Suelo de turba pisada que se
// ve de lejos, empalizada baja contra la ciénaga del noroeste (con paso a las nasas), dos tiendas, la hoguera, secaderos
// (bastidores de madera) y montones de troncos. La cadena nueva «Los secaderos de Ivo» está en
// server/scripts/misiones/datos_turberos.lua (comprueba la hoguera de aquí). Plano: vault OT-MMO/mapas/marismas-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/cenagal_turberos.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[CENAGAL-TURBEROS]'
type P2 = [number, number]; type P3 = [number, number, number]
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const k2 = (x: number, y: number) => `${x},${y}`

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-CANALES]'))) throw new Error('falta [CENAGAL-CANALES]')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cenagal: el Campamento de los Turberos')
const tocadas: { x: number; y: number; z: number }[] = []
const poner = (x: number, y: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, 7, { id }) }
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

const lua = fs.readFileSync(path.join(RAIZ, 'server/scripts/cenagal/plano.lua'), 'utf8')
const puntos: P2[] = [...lua.matchAll(/\{ (\d+), (\d+), 7 \}/g)].map(m => [Number(m[1]), Number(m[2])])
const cercaPunto = (x: number, y: number, r: number) => puntos.some(([px, py]) => Math.max(Math.abs(px - x), Math.abs(py - y)) <= r)
const agua = (x: number, y: number) => /swamp|sea|water/.test(brocha(x, y) ?? 'sea')

// ── 1. Suelo de turba pisada (dirt), mancha irregular; se respeta todo lo que hay encima ────────────────────────────────
const C: P2 = [1311, 2048]
const CAMPO = new Set<string>()
for (let y = 2038; y <= 2058; y++) for (let x = 1298; x <= 1324; x++) {
  const d = Math.hypot((x - C[0]) / 11, (y - C[1]) / 8)
  if (d > 1 + (hash(x >> 1, y >> 1, 41) - 0.5) * 0.3) continue
  const t = T(x, y); if (!t || t.houseId || agua(x, y) || brocha(x, y) === 'wooden floor') continue
  CAMPO.add(k2(x, y))
  const resto = t.items.filter((i: any) => !(flags(i.id).bank || reg.borderItemIds.has(i.id)))
  // fuera de los nodos y del NPC se quitan matas y árboles: es suelo pisado
  const quedan = cercaPunto(x, y, 0) ? resto : resto.filter((i: any) => !flags(i.id).unpass && hash(x, y, 42) < 0.3)
  mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb('dirt')) }, ...quedan.map((i: any) => ({ ...i }))])
  tocadas.push({ x, y, z: 7 }); suma('turba_pisada')
}
mut.borderizeSelection(tocadas)

// ── 2. Empalizada baja contra la ciénaga (oeste y noroeste), con paso a las nasas ──────────────────────────────────────
const EMPALIZADA: P2[] = []
for (let y = 2043; y <= 2054; y++) EMPALIZADA.push([1300, y])
for (let x = 1301; x <= 1307; x++) EMPALIZADA.push([x, 2041])
const PASO = new Set([k2(1300, 2048), k2(1300, 2049), k2(1304, 2041), k2(1305, 2041)])
for (const [x, y] of EMPALIZADA) { if (PASO.has(k2(x, y)) || !CAMPO.has(k2(x, y)) && agua(x, y) || cercaPunto(x, y, 1)) continue; mut.paintWall(x, y, 7, wb('palisade')); suma('empalizada') }

// ── 3. Hoguera, tiendas, secaderos y montones ─────────────────────────────────────────────────────────────────────────
const HOGUERA: P2 = [1309, 2049]
const libre = (x: number, y: number) => CAMPO.has(k2(x, y)) && !cercaPunto(x, y, 1) && Math.hypot(x - HOGUERA[0], y - HOGUERA[1]) > 1.5
poner(...HOGUERA, 1998)
mut.paintDoodad(1304, 2045, 7, db('gray striped tent'))
mut.paintDoodad(1317, 2053, 7, db('red striped tent'))
const secadero = db('weapon rack - empty'), troncos = reg.getTableBrushByName?.('log')
for (const [x, y] of [[1306, 2052], [1308, 2053], [1314, 2050], [1316, 2049]] as P2[]) if (libre(x, y)) { mut.paintDoodad(x, y, 7, secadero); suma('secaderos') }
for (const [x, y, id] of [[1303, 2050, 2744], [1304, 2051, 2744], [1319, 2046, 2519], [1320, 2046, 2523], [1302, 2053, 117]] as [number, number, number][]) if (libre(x, y)) { poner(x, y, id); suma('montones') }

// ── 4. Comprobaciones ─────────────────────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const INI: P2 = [1400, 1995]
const dist = new Map<string, number>([[k2(...INI), 0]]), cola: P2[] = [INI]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i], d = dist.get(k2(x, y))!; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const nx = x + dx, ny = y + dy, k = k2(nx, ny); if (nx < 1230 || nx > 1570 || ny < 1965 || ny > 2210) continue; if (!dist.has(k) && pisable(nx, ny)) { dist.set(k, d + 1); cola.push([nx, ny]) } } }
const cerca = (x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => dist.get(k2(x + dx, y + dy))).filter(v => v !== undefined)[0]
const fallos: string[] = []
for (const [x, y] of puntos) if (y >= 2020 && cerca(x, y) === undefined) fallos.push(`punto (${x},${y}) inalcanzable`)
if (cerca(1313, 2046) === undefined) fallos.push('Ivo inalcanzable')
const dentro = [...CAMPO].filter(k => dist.has(k)).length
if (dentro < CAMPO.size * 0.8) fallos.push(`campamento: solo ${dentro}/${CAMPO.size} alcanzables`)
console.log(`campamento ${CAMPO.size} casillas (${dentro} alcanzables) · Ivo a ${cerca(1313, 2046)} pasos · hoguera ${HOGUERA}`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: el Campamento de los Turberos (tools/map-editor/scripts/cenagal_turberos.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-TURBEROS-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)}`)
void troncos
