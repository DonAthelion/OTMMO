// MARISMAS DE CENAGAL · parte (e): puntos de interés y recolección. POI: la barca hundida en la orilla del Canal Hondo, las
// lápidas hundidas del Bosque Ahogado, la horca de los Juncales, el molino de turba en ruinas de las Turberas y el altar de
// ceniza del Lodazal. Nodos (server/scripts/recoleccion/recoleccion.lua, que en las Marismas da además pan de turba, flor
// de ciénaga o junco): veta al pie del Otero, hierba en los claros, tronco entre los mangles y fibra en las orillas.
// Plano: vault OT-MMO/mapas/marismas-diversidad.md. Requiere [CENAGAL-OTERO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/cenagal_recursos.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// Escribe server/scripts/recoleccion/nodos_cenagal.lua (Recoleccion.NODOS, para el botón «Buscar recursos»).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, db, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[CENAGAL-RECURSOS]'
type P2 = [number, number]
let semilla = 20261106
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-OTERO]'))) throw new Error('falta [CENAGAL-OTERO] (parte b)')
const T = (x: number, y: number) => map.tiles.get(tileKey(x, y, 7))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cenagal: puntos de interés y recolección')
const k2 = (x: number, y: number) => `${x},${y}`

const R = { x0: 1240, y0: 1976, x1: 1560, y1: 2198 }
// zonas que no se tocan: Juncobruma, el Otero, los palafitos, Cosme, el campamento de Ivo, el campanario, la boca de los
// Ojos del Fango, el islote de Tragajuncos y los puntos de cenagal/plano.lua (nodos de misión, NPC)
const FUERA = [[1360, 1965, 1445, 2022], [1289, 2171, 1297, 2180], [1307, 2154, 1315, 2162], [1273, 2149, 1281, 2157], [1524, 2044, 1552, 2065], [1516, 2071, 1537, 2088], [1296, 2036, 1326, 2060],
  [1390, 2160, 1414, 2186], [1394, 2080, 1414, 2100], [1503, 2140, 1527, 2164]]
const luaPlano = fs.readFileSync(path.join(RAIZ, 'server/scripts/cenagal/plano.lua'), 'utf8')
for (const m of luaPlano.matchAll(/\{ (\d+), (\d+), 7 \}/g)) FUERA.push([Number(m[1]) - 3, Number(m[2]) - 3, Number(m[1]) + 3, Number(m[2]) + 3])
const vedado = (x: number, y: number) => FUERA.some(([a, b, c, d]) => x >= a && x <= c && y >= b && y <= d)
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const limpio = (x: number, y: number) => { const t = T(x, y); return !!t && !/water|sea|swamp|mountain|wooden/.test(brocha(x, y) ?? 'sea') && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const obstaculos = (x: number, y: number, r: number) => { let n = 0; for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const t = T(x + dx, y + dy); if (t?.items.some((i: any) => !flags(i.id).bank && flags(i.id).unpass)) n++ } return n }
const cerca = (x: number, y: number, r: number, f: (b: string) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(brocha(x + dx, y + dy) ?? '')) return true; return false }
const caminoCerca = (x: number, y: number) => cerca(x, y, 2, b => b === 'wooden floor' || b === 'rock soil' || b === 'dirt mountain ground')
function bfs() { const vis = new Set<string>(['1400,1995']), cola: P2[] = [[1400, 1995]]; for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (x + dx < 1230 || x + dx > 1570 || y + dy < 1965 || y + dy > 2210) continue; if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } } return vis }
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
const POI: Record<string, P2> = { barca: hueco(1440, 2136, 8), lapidas: hueco(1462, 2178, 10), horca: hueco(1290, 2000, 10), molino: hueco(1258, 2092, 10), altar: hueco(1448, 2096, 8) }
const poner = (x: number, y: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, 7, { id }) }
const alrededor = (p: P2, l: [number, number, number][]) => { for (const [dx, dy, id] of l) if (limpio(p[0] + dx, p[1] + dy)) poner(p[0] + dx, p[1] + dy, id) }
// barca hundida: el casco volcado en la orilla, remos y una red rota
poner(POI.barca[0], POI.barca[1], 1755); alrededor(POI.barca, [[1, 1, 1751], [2, 0, 2744], [-1, 1, 3003]])
// lápidas hundidas del Bosque Ahogado: tres lápidas viejas medio comidas por el barro
for (const [dx, dy, n] of [[0, 0, 'ancient tombstone 1'], [2, 1, 'ancient tombstone 2'], [-1, 2, 'ancient tombstone 3']] as [number, number, string][]) if (limpio(POI.lapidas[0] + dx, POI.lapidas[1] + dy)) mut.paintDoodad(POI.lapidas[0] + dx, POI.lapidas[1] + dy, 7, db(n))
// horca de los Juncales: árbol muerto con la soga y unos huesos
poner(POI.horca[0], POI.horca[1], 3627); alrededor(POI.horca, [[0, 1, 3003], [1, 1, 212]])
// molino de turba en ruinas: muros rotos, la rueda caída y la muela
alrededor(POI.molino, [[0, 0, 1941], [1, 1, 1855], [2, 0, 1857]]); for (const [dx, dy] of [[-1, -1], [0, -1], [1, -1], [3, -1], [3, 0], [3, 2], [-1, 2], [0, 2]] as P2[]) if (limpio(POI.molino[0] + dx, POI.molino[1] + dy)) mut.paintWall(POI.molino[0] + dx, POI.molino[1] + dy, 7, wb('ruin wall'))
// altar de ceniza: un altar viejo con ceniza gris alrededor (sin nombre ni inscripción)
mut.paintDoodad(POI.altar[0], POI.altar[1], 7, db('strange altar')); alrededor(POI.altar, [[-1, 1, 2140], [2, 1, 2140], [0, 2, 3134], [1, -1, 2140]])

// ── 2. Nodos de recolección ──────────────────────────────────────────────────────────────────────────────────────
const TIPOS = [
  { clave: 'veta', aid: 46541, item: 1822, n: 6, ok: (x: number, y: number) => cerca(x, y, 1, b => b === 'mountain') },
  { clave: 'hierba', aid: 46542, item: 3681, n: 12, ok: (x: number, y: number) => obstaculos(x, y, 1) === 0 && obstaculos(x, y, 3) >= 3 },
  { clave: 'tronco', aid: 46543, item: 958, n: 10, ok: (x: number, y: number) => obstaculos(x, y, 2) >= 5 },
  { clave: 'fibra', aid: 46544, item: 1049, n: 12, ok: (x: number, y: number) => obstaculos(x, y, 2) === 0 && cerca(x, y, 3, b => /water|sea|swamp/.test(b)) },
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
for (const [n, x, y] of [['Ivo', 1313, 2046], ['Cosme', 1527, 2085], ['campanario', 1402, 2176], ['boca de los Ojos', 1404, 2090], ['escalera de los palafitos', 1544, 2063], ['rampa del Otero', 1293, 2175], ...[...luaPlano.matchAll(/\{ (\d+), (\d+), 7 \}/g)].filter(m => Number(m[2]) >= 2020).map(m => ['punto', Number(m[1]), Number(m[2])])] as [string, number, number][])
  if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis2.has(k2(x + dx, y + dy)))) fallos.push(`${n} (${x},${y}) inalcanzable`)
for (const p of puestos) if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis2.has(k2(p.x + dx, p.y + dy)))) fallos.push(`nodo ${p.clave} (${p.x},${p.y}) sin acceso`)
const perdidas = encerradas().length
if (perdidas > 0) fallos.push(`${perdidas} casillas de la ciénaga quedaron encerradas: ${JSON.stringify(encerradas())}`)
for (const t of TIPOS) if ((cifras[t.clave] ?? 0) < t.n * 0.6) fallos.push(`solo ${cifras[t.clave] ?? 0} nodos de ${t.clave}`)
console.log(`POI ${JSON.stringify(POI)} · nodos ${JSON.stringify(cifras)}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: puntos de interés y recolección de las Marismas (tools/map-editor/scripts/cenagal_recursos.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-CENAGAL-RECURSOS-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const plano = `-- GENERADO por tools/map-editor/scripts/cenagal_recursos.mts: no editar a mano (se sobrescribe).
-- Nodos de recolección de las Marismas de Cenagal (el mapa los lleva con su actionId; esto es para «Buscar recursos»).
Recoleccion = Recoleccion or {}
Recoleccion.NODOS = Recoleccion.NODOS or {}
for _, n in ipairs({
${puestos.map(p => `\t{ "${p.clave}", ${p.x}, ${p.y}, 7 },`).join('\n')}
}) do
\tRecoleccion.NODOS[#Recoleccion.NODOS + 1] = { clave = n[1], pos = Position(n[2], n[3], n[4]), zona = "Marismas de Cenagal" }
end
`
fs.writeFileSync(path.join(RAIZ, 'server/scripts/recoleccion/nodos_cenagal.lua'), plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)} y server/scripts/recoleccion/nodos_cenagal.lua`)
