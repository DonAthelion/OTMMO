// BOSQUE DEL TUERTO · partes (e) y (f): puntos de interés (carro volcado en el camino, altar del Tuerto, pozo viejo) y los
// primeros nodos de recolección del mundo (server/scripts/recoleccion/recoleccion.lua): veta al pie de la roca, hierba en
// los bordes de los claros, tronco en el bosque cerrado y fibra en los prados. Plano: vault
// OT-MMO/mapas/bosque-tuerto-diversidad.md. Requiere [BOSQUE-LENADORES].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/bosque_recursos.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// Escribe server/scripts/recoleccion/nodos_bosque.lua (Recoleccion.NODOS, para el botón «Buscar recursos»).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[BOSQUE-RECURSOS]'
type P2 = [number, number]
let semilla = 20261107
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[BOSQUE-LENADORES]'))) throw new Error('falta [BOSQUE-LENADORES] (parte d)')
const T = (x: number, y: number) => map.tiles.get(tileKey(x, y, 7))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Bosque: puntos de interés y recolección')
const k2 = (x: number, y: number) => `${x},${y}`

const R = { x0: 1146, y0: 1330, x1: 1306, y1: 1470 }
// zonas que no se tocan: Fortaleza, campamento furtivo, la loma, leñadores, Torre del Linde, y 2 casillas de los caminos
const FUERA = [[1140, 1370, 1188, 1430], [1205, 1420, 1240, 1452], [1238, 1356, 1250, 1366], [1226, 1356, 1234, 1366], [1258, 1346, 1268, 1354], [1280, 1360, 1300, 1386], [1305, 1380, 1320, 1400]]
const vedado = (x: number, y: number) => FUERA.some(([a, b, c, d]) => x >= a && x <= c && y >= b && y <= d)
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const limpio = (x: number, y: number) => { const t = T(x, y); return !!t && !/water|sea|mountain/.test(brocha(x, y) ?? 'sea') && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const obstaculos = (x: number, y: number, r: number) => { let n = 0; for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const t = T(x + dx, y + dy); if (t?.items.some((i: any) => !flags(i.id).bank && flags(i.id).unpass)) n++ } return n }
const cerca = (x: number, y: number, r: number, f: (b: string) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(brocha(x + dx, y + dy) ?? '')) return true; return false }
const caminoCerca = (x: number, y: number) => cerca(x, y, 2, b => b === 'dirt' || b === 'wooden floor' || b === 'rock soil' || b === 'cobblestone' || b === 'dirt mountain ground')
function bfs() { const vis = new Set<string>(['1512,1397']), cola: P2[] = [[1512, 1397]]; for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } } return vis }
const vis = bfs()
const vecinos = (x: number, y: number) => [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dy]) => vis.has(k2(x + dx, y + dy))).length

// ── 1. Puntos de interés ─────────────────────────────────────────────────────────────────────────────────────────
function hueco(cx: number, cy: number, r: number): P2 {
  let m: P2 | null = null
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const x = cx + dx, y = cy + dy
    if (!vedado(x, y) && [[0, 0], [1, 0], [0, 1], [1, 1]].every(([a, b]) => limpio(x + a, y + b) && vis.has(k2(x + a, y + b))) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - cx, m[1] - cy))) m = [x, y] }
  if (!m) throw new Error(`sin hueco cerca de (${cx},${cy})`)
  return m
}
const POI: Record<string, P2> = { carro: hueco(1208, 1404, 6), altar: hueco(1176, 1452, 8), pozo: hueco(1266, 1446, 8) }
mut.paintDoodad(POI.carro[0], POI.carro[1], 7, db('cart')); mut.addItem(POI.carro[0] + 2, POI.carro[1], 7, { id: 2523 }); mut.addItem(POI.carro[0] + 1, POI.carro[1] + 2, 7, { id: 1941 })
mut.addItem(POI.altar[0], POI.altar[1], 7, { id: 7960 }); for (const [dx, dy] of [[-1, -1], [2, -1], [-1, 2], [2, 2]] as P2[]) if (limpio(POI.altar[0] + dx, POI.altar[1] + dy)) mut.addItem(POI.altar[0] + dx, POI.altar[1] + dy, 7, { id: 1855 })
mut.paintDoodad(POI.pozo[0], POI.pozo[1], 7, db('draw well'))

// ── 2. Nodos de recolección ──────────────────────────────────────────────────────────────────────────────────────
const TIPOS = [
  { clave: 'veta', aid: 46541, item: 1822, n: 8, ok: (x: number, y: number) => cerca(x, y, 2, b => b === 'mountain') },
  { clave: 'hierba', aid: 46542, item: 3681, n: 10, ok: (x: number, y: number) => obstaculos(x, y, 1) === 0 && obstaculos(x, y, 3) >= 3 },
  { clave: 'tronco', aid: 46543, item: 958, n: 10, ok: (x: number, y: number) => obstaculos(x, y, 2) >= 5 },
  { clave: 'fibra', aid: 46544, item: 1049, n: 8, ok: (x: number, y: number) => obstaculos(x, y, 2) === 0 && cerca(x, y, 6, b => /water/.test(b)) },
]
const puestos: { clave: string; aid: number; x: number; y: number }[] = []
const cifras: Record<string, number> = {}
for (const t of TIPOS) {
  const cand: P2[] = []
  for (let y = R.y0; y <= R.y1; y++) for (let x = R.x0; x <= R.x1; x++) if (!vedado(x, y) && limpio(x, y) && vis.has(k2(x, y)) && !caminoCerca(x, y) && vecinos(x, y) >= 3 && t.ok(x, y)) cand.push([x, y])
  for (let i = cand.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [cand[i], cand[j]] = [cand[j], cand[i]] }
  for (const [x, y] of cand) {
    if ((cifras[t.clave] ?? 0) >= t.n) break
    if (puestos.some(p => Math.hypot(p.x - x, p.y - y) < (p.clave === t.clave ? 12 : 4))) continue
    if (t.item !== 1049 && [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vecinos(x + dx, y + dy) <= 1 && vis.has(k2(x + dx, y + dy)))) continue   // no tapar un pasillo
    mut.addItem(x, y, 7, { id: t.item, actionId: t.aid })
    puestos.push({ clave: t.clave, aid: t.aid, x, y }); cifras[t.clave] = (cifras[t.clave] ?? 0) + 1
  }
}
// ── 3. Comprobaciones ────────────────────────────────────────────────────────────────────────────────────────────
// si algún nodo encierra casillas, se quita el nodo (o los nodos) que están junto a ellas
let vis2 = bfs()
const encerradas = () => [...vis].filter(k => { const [x, y] = k.split(',').map(Number); return x >= R.x0 && x <= R.x1 && y >= R.y0 && y <= R.y1 && !vis2.has(k) && pisable(x, y) && !puestos.some(p => p.x === x && p.y === y) }).map(k => k.split(',').map(Number) as P2)
for (let vuelta = 0; vuelta < 3; vuelta++) {
  const malas = encerradas(); if (!malas.length) break
  for (let i = puestos.length - 1; i >= 0; i--) { const p = puestos[i]
    if (malas.some(([x, y]) => Math.abs(x - p.x) <= 2 && Math.abs(y - p.y) <= 2)) { const t = T(p.x, p.y)!; t.items = t.items.filter((it: any) => it.actionId !== p.aid); cifras[p.clave]--; puestos.splice(i, 1) } }
  vis2 = bfs()
}
const fallos: string[] = []
for (const [n, x, y] of [['Torre del Linde', 1317, 1392], ['Fortaleza', 1185, 1399], ['leñadores', 1290, 1372], ['boca de la cueva', 1244, 1363], ['campamento furtivo', 1222, 1437]] as [string, number, number][])
  if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis2.has(k2(x + dx, y + dy)))) fallos.push(`${n} inalcanzable`)
for (const p of puestos) if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis2.has(k2(p.x + dx, p.y + dy)))) fallos.push(`nodo ${p.clave} (${p.x},${p.y}) sin acceso`)
const perdidas = encerradas().length
if (perdidas > 0) fallos.push(`${perdidas} casillas del bosque quedaron encerradas: ${JSON.stringify(encerradas())}`)
for (const t of TIPOS) if ((cifras[t.clave] ?? 0) < t.n * 0.6) fallos.push(`solo ${cifras[t.clave] ?? 0} nodos de ${t.clave}`)
console.log(`POI ${JSON.stringify(POI)} · nodos ${JSON.stringify(cifras)}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: puntos de interés y recolección del Bosque (tools/map-editor/scripts/bosque_recursos.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-RECURSOS-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const plano = `-- GENERADO por tools/map-editor/scripts/bosque_recursos.mts: no editar a mano (se sobrescribe).
-- Nodos de recolección del Bosque del Tuerto (el mapa los lleva con su actionId; esto es para «Buscar recursos»).
Recoleccion = Recoleccion or {}
Recoleccion.NODOS = Recoleccion.NODOS or {}
for _, n in ipairs({
${puestos.map(p => `\t{ "${p.clave}", ${p.x}, ${p.y}, 7 },`).join('\n')}
}) do
\tRecoleccion.NODOS[#Recoleccion.NODOS + 1] = { clave = n[1], pos = Position(n[2], n[3], n[4]), zona = "Bosque del Tuerto" }
end
`
fs.writeFileSync(path.join(RAIZ, 'server/scripts/recoleccion/nodos_bosque.lua'), plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)} y server/scripts/recoleccion/nodos_bosque.lua`)
