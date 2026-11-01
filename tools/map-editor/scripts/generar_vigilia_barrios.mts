// Vigilia por barrios («[BARRIOS]», fase B; vault OT-MMO/mapas/vigilia-rediseno.md, plano maps/vigilia/rediseno-plano.json
// aprobado el 31-oct). Rehace el centro amurallado (Thais), el mercado, La Ribera y Poniente, el Barrio de los Oficios,
// las casas nobles de la Ciudad Alta (Edron), y añade el Arrabal del Molino y el Coliseo; el puerto (Venore) gana el
// Muelle de la Liga y almacenes sobre pilotes. Los edificios salen del kit (tools/map-editor/kit/kit.mts) y el
// mobiliario urbano de las reglas medidas en Tibia (kit/reglas-generador.json).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/generar_vigilia_barrios.mts [--mapa maps/vigilia/vigilia.otbm]
//        [--salida ../data/vigilia-b] [--seco] [--vista]
//
// NUNCA escribe en maps/vigilia ni en server/: la salida va a --salida (por defecto tools/map-editor/data/vigilia-b):
// vigilia.otbm, vigilia-house.xml, vigilia-zones.xml, vigilia-monster.xml (copia), construccion.json, anclas.json
// (todas las coordenadas que usan los scripts del servidor: de ahí sale el parche de Lua, aplicar_anclas_vigilia.py) y
// casas-nuevas.json. Se conservan INTACTAS: la casa 26 (con dueño), las sedes 1-3, La Orilla (30-40), las casas de los
// pueblos (56-64), el depósito y el banco, la taberna, Maren, el almacén, el malecón con los portales, el faro, la
// Aldea del Molino, la cloaca (piso 8) y todo lo que está fuera de las cajas de obra.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser
const protobuf = requireYatme('protobufjs')
const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')
const { parseZonesXml, serializeZonesXml, serializeHousesXml, parseHousesXml } = await import('../yatme/src/lib/sidecars.ts')
const KIT = await import('../kit/kit.mts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'tools/map-editor/data/vigilia-b'))
if (SALIDA.includes(`${path.sep}server${path.sep}`) || SALIDA === DIR) throw new Error('la salida nunca es server/ ni maps/vigilia')
const SECO = process.argv.includes('--seco')
let semilla = 31102026
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (como rehacer_vigilia.mts) ──────────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>(), cambioPiso = new Map<number, string>(), nombreItem = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const attr = (k: string) => [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === k)?.getAttribute('value')
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  const t = attr('type'), fc = attr('floorchange')
  for (const i of ids) { if (t) tipoItem.set(i, t); if (fc) cambioPiso.set(i, fc); nombreItem.set(i, el.getAttribute('name') ?? '') }
}
const cerrada = new Map<number, number>()
for (const m of leer(path.join(RAIZ, 'server/canary/data/libs/tables/doors.lua')).matchAll(/lockedDoor = (\d+), closedDoor = (\d+)/g)) cerrada.set(+m[1], +m[2])
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
const doodads: any[] = [], carpets: any[] = [], tables: any[] = []
for (const f of ['doodads.xml', 'tiny_borders.xml', 'trees.xml']) {
  const xml = leer(path.join(MAT, 'brushs', f)); const c = parseCarpetBrushesXml(xml, nextId)
  carpets.push(...c.carpets); tables.push(...c.tables); doodads.push(...parseDoodadBrushesXml(xml, nextId))
}
const reg = new BrushRegistry(grounds, borders, walls, carpets, tables, doodads)
const gb = (n: string) => reg.getBrushByName(n) ?? (() => { throw new Error(`suelo «${n}»`) })()
const wb = (n: string) => reg.getWallBrushByName(n) ?? (() => { throw new Error(`pared «${n}»`) })()
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()
const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()
const { oraculoNode, reglas } = await import('./casas_node.mts')
const oraculoCasas = oraculoNode(reg, objetos)

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some(d => d.includes('[VIGILIA2]'))) { console.error(`${MAPA} no es Vigilia 2`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[BARRIOS]'))) { console.error(`${MAPA} ya tiene [BARRIOS]`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia por barrios')

type P = [number, number, number]
type R = { x0: number; y0: number; x1: number; y1: number }
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const k2 = (x: number, y: number) => `${x},${y}`
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const de = (s: string) => s.split(',').map(Number)
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const rect = (x0: number, y0: number, x1: number, y1: number): R => ({ x0, y0, x1, y1 })
const dentro = (r: R, x: number, y: number, m = 0) => x >= r.x0 - m && x <= r.x1 + m && y >= r.y0 - m && y <= r.y1 + m
const celdas = (r: R) => { const o: [number, number][] = []; for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) o.push([x, y]); return o }
const perimetro = (r: R) => { const o: [number, number][] = []; for (let x = r.x0; x <= r.x1; x++) { o.push([x, r.y0]); o.push([x, r.y1]) } for (let y = r.y0 + 1; y < r.y1; y++) { o.push([r.x0, y]); o.push([r.x1, y]) } return o }
const interiorDe = (r: R) => rect(r.x0 + 1, r.y0 + 1, r.x1 - 1, r.y1 - 1)
const enPoli = (pts: number[][], x: number, y: number) => { let d = false; for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) { const [xi, yi] = pts[i], [xj, yj] = pts[j]; if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) d = !d } return d }
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const pared = (x: number, y: number, z: number, n: string) => mut.paintWall(x, y, z, wb(n))
const mesa = (x: number, y: number, z: number, n: string) => mut.paintTable(x, y, z, tb(n))
const doodad = (x: number, y: number, z: number, n: string) => mut.paintDoodad(x, y, z, db(n))
function puerta(x: number, y: number, z: number, tipo = 2, houseDoorId?: number) {
  mut.paintDoor(x, y, z, tipo)
  if (tipo !== 2) return
  const t = T(x, y, z)!
  const it = t.items.findIndex(i => tipoItem.get(i.id) === 'door')
  if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
  const id = t.items[it].id
  t.items[it] = { id: cerrada.get(id) ?? id, ...(houseDoorId ? { houseDoorId } : {}) }
}
const piso = (r: R, z: number, n: string) => { for (const [x, y] of celdas(r)) suelo(x, y, z, n) }
function tejado(r0: R, z: number, material: string) {
  // nunca encima de una planta de otro edificio (medianera con una casa más alta): esas casillas se saltan
  const r = r0
  const piso = (rr: R, zz: number, n: string) => { for (const [x, y] of celdas(rr)) if (!ocupadoEdif.has(k3(x, y, zz))) suelo(x, y, zz, n) }
  const suelo_ = suelo
  const suelo2 = (x: number, y: number, zz: number, n: string) => { if (!ocupadoEdif.has(k3(x, y, zz))) suelo_(x, y, zz, n) }
  if (material === 'plano') return piso(r, z, 'flat roof')
  if (material === 'pizarra') return piso(r, z, 'scale roof')
  const base = material === 'ladrillo' ? 'brick roof' : 'wooden roof'
  const w = r.x1 - r.x0 + 1, h = r.y1 - r.y0 + 1
  if (w >= h) { const c0 = r.y0 + Math.floor((h - 1) / 2), c1 = r.y0 + Math.floor(h / 2); for (const [x, y] of celdas(r)) suelo2(x, y, z, `${base}, ${y < c0 ? 'up' : y > c1 ? 'down' : 'horizontal'}`) }
  else { const c0 = r.x0 + Math.floor((w - 1) / 2), c1 = r.x0 + Math.floor(w / 2); for (const [x, y] of celdas(r)) suelo2(x, y, z, `${base}, ${x < c0 ? 'left' : x > c1 ? 'right' : 'vertical'}`) }
}
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const esAgua = (x: number, y: number, z = 7) => { const b = brochaDe(x, y, z) ?? ''; return !T(x, y, z) || /sea|water|swamp|lava/.test(b) }
const PZ = 1
const ponerPZ = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.flags |= PZ }
const COLGAR: Record<string, [number, number]> = { antorcha: [2929, 2931], lampara: [2910, 2908], pizarra: [2597, 2602], cuadro: [2596, 2601], tapiz: [2599, 2600] }
const esMuroT = (x: number, y: number, z: number) => !!T(x, y, z)?.items.some(i => reg.isWallItem(i.id))
const pisableT = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some(i => flags(i.id).bank) && !t.items.some(i => reg.isWallItem(i.id) || (flags(i.id).unpass && tipoItem.get(i.id) !== 'door')) }
/** Pieza para colgar en el muro (x,y,z) según su orientación real (validar_orientacion): muro horizontal → pieza N,
 *  mirando al S (la casilla de abajo tiene que ser pisable); vertical → pieza O, mirando al E. Esquinas y postes: nada. */
function colgarId(x: number, y: number, z: number, que: string): number | null {
  const t = T(x, y, z); if (!t || !esMuroT(x, y, z) || t.items.some(i => tipoItem.get(i.id) === 'door' || /window/.test(nombreItem.get(i.id) ?? '') || Object.values(COLGAR).flat().includes(i.id))) return null
  const h = esMuroT(x - 1, y, z) || esMuroT(x + 1, y, z), v = esMuroT(x, y - 1, z) || esMuroT(x, y + 1, z)
  // mirando a una SALA (casilla con techo encima), nunca a la calle (validar_orientacion: «cuelga hacia … que no es sala»)
  const sala = (a: number, b: number) => !!T(a, b, z - 1) || ocupadoEdif.has(k3(a, b, z))   // con techo o dentro de un edificio que se está construyendo
  if (h && !v && pisableT(x, y + 1, z) && sala(x, y + 1)) return COLGAR[que]?.[0] ?? null
  if (v && !h && pisableT(x + 1, y, z) && sala(x + 1, y)) return COLGAR[que]?.[1] ?? null
  return null
}

// ══ 0. Lo que se conserva y las cajas de obra ═════════════════════════════════════════════════════════════════════
const casasViejas = parseHousesXml(leer(path.join(DIR, 'vigilia-house.xml')))
const QUEDAN = new Set([1, 2, 3, 26, ...Array.from({ length: 11 }, (_, i) => 30 + i), ...Array.from({ length: 9 }, (_, i) => 56 + i)])
const SE_VAN = new Set(casasViejas.map(c => c.id).filter(id => !QUEDAN.has(id)))
const cajaCasa = new Map<number, R>()
for (const t of map.tiles.values()) if (t.houseId) { const r = cajaCasa.get(t.houseId) ?? rect(1e9, 1e9, -1, -1); cajaCasa.set(t.houseId, rect(Math.min(r.x0, t.x), Math.min(r.y0, t.y), Math.max(r.x1, t.x), Math.max(r.y1, t.y))) }
const PRESERVA: R[] = [
  ...[...QUEDAN].filter(id => cajaCasa.has(id)).map(id => { const r = cajaCasa.get(id)!; return rect(r.x0 - 2, r.y0 - 2, r.x1 + 2, r.y1 + 2) }),
  rect(1527, 1402, 1541, 1424),   // depósito y banco (con su sótano en z8, que no se toca)
  rect(1559, 1410, 1596, 1426),   // taberna, Maren, almacén
  rect(1544, 1427, 1600, 1438),   // malecón y portales
  rect(1596, 1455, 1700, 1490),   // Último Faro y Muelle del Faro
  rect(1515, 1470, 1530, 1492),   // postes de Juncobruma y Salmuera en la costa sur (NO se mueven)
  rect(1358, 1368, 1432, 1401),   // Aldea del Molino (pasa a barrio sin tocar lo construido)
  rect(1510, 1417, 1510, 1417),   // atril del tablón de misiones (1510,1417; misiones.lua)
]
const preservada = (x: number, y: number) => PRESERVA.some(r => dentro(r, x, y))
const REJILLAS: P[] = [[1490, 1386, 7], [1479, 1432, 7], [1513, 1430, 7]]
// Zonas de obra en el piso 7 (todo lo demás no se toca)
const MURALLA = [[1426, 1366], [1520, 1366], [1531, 1384], [1539, 1405], [1542, 1430], [1540, 1464], [1426, 1464]]
const OBRA = {
  centro: (x: number, y: number) => enPoli(MURALLA, x + 0.5, y + 0.5) && x >= 1427,
  oficios: (x: number, y: number) => x >= 1427 && x <= 1500 && y >= 1336 && y <= 1365,
  arrabal: (x: number, y: number) => x >= 1380 && x <= 1412 && y >= 1402 && y <= 1478,
  coliseo: (x: number, y: number) => x >= 1372 && x <= 1414 && y >= 1318 && y <= 1356,
}
const enObra = (x: number, y: number) => !preservada(x, y) && !REJILLAS.some(([a, b]) => a === x && b === y) && Object.values(OBRA).some(f => f(x, y))
const barrioDe = (x: number, y: number) => (Object.entries(OBRA).find(([, f]) => f(x, y))?.[0] ?? 'fuera') as keyof typeof OBRA | 'fuera'
// Ciudad Alta: solo las casas que se van (50-55)
const CA_OBRA = [...SE_VAN].filter(id => id >= 50 && id <= 55 && cajaCasa.has(id)).map(id => { const r = cajaCasa.get(id)!; return rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1) })

// ══ 1. Limpiar ════════════════════════════════════════════════════════════════════════════════════════════════════
const tierra = new Set<string>()
const limpiadasFuera: [number, number][] = []
{
  let n = 0
  for (const t of [...map.tiles.values()]) if (t.houseId && SE_VAN.has(t.houseId)) { mut.clearTileHouseId(t.x, t.y, t.z); t.flags &= ~PZ }
  for (let y = 1300; y <= 1495; y++) for (let x = 1360; x <= 1660; x++) {
    if (!enObra(x, y)) continue
    if (esAgua(x, y)) continue
    const b = brochaDe(x, y) ?? ''
    if (b === 'mountain' && barrioDe(x, y) === 'coliseo') { /* el monte se queda */ }
    tierra.add(k2(x, y))
    for (const z of [3, 4, 5, 6]) if (T(x, y, z)) { map.tiles.delete(tileKey(x, y, z)); n++ }
    const t = T(x, y, 7)!; t.houseId = undefined; t.flags = 0; t.zones = []
    suelo(x, y, 7, 'grass'); n++
  }
  // las casas que se van, enteras (muros incluidos) aunque asomen fuera de las cajas de obra: si no, quedan muros sueltos
  for (const id of SE_VAN) {
    const r0 = cajaCasa.get(id); if (!r0 || id >= 50 && id <= 55) continue
    for (const [x, y] of celdas(rect(r0.x0 - 1, r0.y0 - 1, r0.x1 + 1, r0.y1 + 1))) {
      if (preservada(x, y) || enObra(x, y) || esAgua(x, y) || !T(x, y, 7)) continue
      for (const z of [3, 4, 5, 6]) if (T(x, y, z)) map.tiles.delete(tileKey(x, y, z))
      const t = T(x, y, 7)!; t.houseId = undefined; t.flags = 0
      suelo(x, y, 7, 'grass'); limpiadasFuera.push([x, y]); n++
    }
  }
  for (const r of CA_OBRA) for (const [x, y] of celdas(r)) {
    if (!T(x, y, 6)) continue
    for (const z of [3, 4, 5]) if (T(x, y, z)) map.tiles.delete(tileKey(x, y, z))
    const t = T(x, y, 6)!; t.houseId = undefined; t.flags = 0; suelo(x, y, 6, 'grass'); n++
  }
  suma('casillas_limpiadas', n)
}
const libre = new Set<string>(tierra)            // z7 sin calle ni edificio
const libre6 = new Set<string>()                  // z6 Ciudad Alta, libre para casas nobles
for (const r of CA_OBRA) for (const [x, y] of celdas(r)) if (brochaDe(x, y, 6) === 'grass') libre6.add(k2(x, y))
// además, la hierba de la meseta que no toca calles, sedes, la plazuela ni otros edificios (a 2 casillas)
const ALTA_POLI = [[1556, 1336], [1598, 1342], [1609, 1372], [1600, 1401], [1563, 1403], [1551, 1378]]
for (let y = 1336; y <= 1404; y++) for (let x = 1550; x <= 1610; x++) {
  if (!enPoli(ALTA_POLI, x + 0.5, y + 0.5) || brochaDe(x, y, 6) !== 'grass' || !soloSuelo(x, y, 6) || T(x, y, 5)) continue
  let lejos = true
  for (let dy = -2; dy <= 2 && lejos; dy++) for (let dx = -2; dx <= 2 && lejos; dx++) { const b = brochaDe(x + dx, y + dy, 6); const t = T(x + dx, y + dy, 6); if (!t || (t.houseId && !SE_VAN.has(t.houseId)) || t.items.some(i => reg.isWallItem(i.id)) || T(x + dx, y + dy, 5) || (b && b !== 'grass' && !/cobble/.test(b))) lejos = false }
  if (lejos || CA_OBRA.some(r => dentro(r, x, y))) libre6.add(k2(x, y))
}

// ══ 2. Calles (rectángulos del plano aprobado; ancho medido en Tibia: principales 4, secundarias 2-3) ═════════════
type Calle = { nombre: string; r: R; suelo: string; barrio: string }
const CALLES: Calle[] = [
  { nombre: 'Calle Mayor', r: rect(1427, 1396, 1498, 1399), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Calle del Norte', r: rect(1491, 1336, 1494, 1395), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Bajada de la Plaza', r: rect(1495, 1396, 1499, 1421), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Calle Ancha', r: rect(1427, 1422, 1510, 1424), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Calle del Mercado', r: rect(1511, 1420, 1514, 1452), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Calle de la Ribera', r: rect(1427, 1446, 1510, 1448), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Callejón de la Muralla', r: rect(1440, 1367, 1441, 1445), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Callejón de Poniente', r: rect(1442, 1381, 1490, 1382), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Callejón del Arrabal', r: rect(1466, 1400, 1467, 1445), suelo: 'cobblestone', barrio: 'centro' },
  { nombre: 'Calle de los Oficios', r: rect(1427, 1352, 1490, 1354), suelo: 'gray stone tiles', barrio: 'oficios' },
  { nombre: 'Camino del Arrabal', r: rect(1395, 1402, 1397, 1476), suelo: 'dirt', barrio: 'arrabal' },
  { nombre: 'Camino del Coliseo', r: rect(1397, 1351, 1399, 1366), suelo: 'dirt', barrio: 'coliseo' },
]
const PLAZAS: { nombre: string; r: R; suelo: string }[] = [
  { nombre: 'Plaza del Faro', r: rect(1500, 1404, 1526, 1421), suelo: 'gray stone tiles' },   // hasta las puertas del banco y el depósito (x 1527)
  { nombre: 'Plaza del Mercado', r: rect(1515, 1426, 1537, 1452), suelo: 'gray stone tiles' },
  { nombre: 'Patio de los Oficios', r: rect(1479, 1338, 1490, 1351), suelo: 'gray stone tiles' },
  { nombre: 'Explanada del Coliseo', r: rect(1386, 1351, 1410, 1356), suelo: 'dirt' },
  { nombre: 'Plazuela de Poniente', r: rect(1444, 1384, 1454, 1393), suelo: 'cobblestone' },
  { nombre: 'Plazuela de la Ribera', r: rect(1470, 1449, 1482, 1457), suelo: 'cobblestone' },
]
const calle = new Set<string>(), calleDe = new Map<string, string>()
for (const c of [...CALLES, ...PLAZAS.map(p => ({ ...p, barrio: '' }))]) for (const [x, y] of celdas(c.r)) {
  const k = k2(x, y); if (!tierra.has(k) || calle.has(k)) continue
  suelo(x, y, 7, c.suelo); calle.add(k); calleDe.set(k, c.nombre); libre.delete(k)
}
// el camino del coliseo sigue hasta el Camino del Molino por terreno ya existente (fuera de obra: solo si es hierba)
for (let y = 1357; y <= 1390; y++) for (let x = 1397; x <= 1399; x++) if (T(x, y, 7) && ['grass', 'dirt'].includes(brochaDe(x, y) ?? '') && soloSuelo(x, y) && !preservada(x, y) || (T(x, y, 7) && brochaDe(x, y) === 'grass' && dentro(rect(1397, 1357, 1399, 1368), x, y))) { suelo(x, y, 7, 'dirt'); calle.add(k2(x, y)); calleDe.set(k2(x, y), 'Camino del Coliseo'); libre.delete(k2(x, y)) }
// puente de la Calle Mayor sobre el arroyo oeste ya existe (Camino del Molino, y 1394-1399). Unir la puerta oeste con él:
for (let x = 1420; x <= 1427; x++) for (let y = 1396; y <= 1399; y++) if (T(x, y, 7) && !esAgua(x, y) && !preservada(x, y) && soloSuelo(x, y)) { suelo(x, y, 7, 'cobblestone'); calle.add(k2(x, y)); calleDe.set(k2(x, y), 'Calle Mayor') }
suma('casillas_calle', calle.size)

// ══ 3. Muralla (Thais): oeste x = 1426 y norte y = 1366, torres hacia dentro cada ~14, 2 puertas de 4 ═════════════
const muro = new Set<string>()
{
  const lineas: [number, number][] = []
  for (let y = 1366; y <= 1462; y++) lineas.push([1426, y])
  for (let x = 1427; x <= 1518; x++) lineas.push([x, 1366])
  const puertaOeste = (x: number, y: number) => x === 1426 && y >= 1396 && y <= 1399
  const puertaNorte = (x: number, y: number) => y === 1366 && x >= 1491 && x <= 1494
  for (const [x, y] of lineas) {
    if (!T(x, y, 7) || esAgua(x, y) || preservada(x, y)) continue
    if (puertaOeste(x, y) || puertaNorte(x, y)) { if (!calle.has(k2(x, y))) { suelo(x, y, 7, 'cobblestone'); calle.add(k2(x, y)); calleDe.set(k2(x, y), puertaOeste(x, y) ? 'Puerta Oeste' : 'Puerta Norte') } continue }
    if (brochaDe(x, y) !== 'grass' && !calle.has(k2(x, y))) suelo(x, y, 7, 'grass')
    muro.add(k2(x, y)); libre.delete(k2(x, y)); calle.delete(k2(x, y))
  }
  // torres: caja de 3×3 hacia dentro, cada 14 casillas, lejos de las puertas
  const torres: [number, number, 'O' | 'N'][] = []
  for (let y = 1372; y <= 1456; y += 14) if (Math.abs(y - 1397) > 5) torres.push([1427, y, 'O'])
  for (let x = 1432; x <= 1512; x += 14) if (Math.abs(x - 1492) > 5) torres.push([x, 1367, 'N'])
  for (const [x, y, o] of torres) {
    const r = o === 'O' ? rect(1426, y - 1, 1428, y + 1) : rect(x - 1, 1366, x + 1, 1368)
    if (!celdas(r).every(([a, b]) => muro.has(k2(a, b)) || (libre.has(k2(a, b))))) continue
    for (const [a, b] of perimetro(r)) { muro.add(k2(a, b)); libre.delete(k2(a, b)) }
    for (const [a, b] of celdas(interiorDe(r))) libre.delete(k2(a, b))
    suma('torres')
  }
  for (const k of muro) { const [x, y] = de(k); pared(x, y, 7, 'stone wall') }
  for (const k of muro) { const [x, y] = de(k); for (const [dx, dy] of N8) libre.delete(k2(x + dx, y + dy)) }   // ronda de 1 junto a la muralla: nada se apoya en ella
  // antorchas a los lados de las dos puertas, por dentro (pieza según el muro)
  suma('muralla_casillas', muro.size)
}

// ══ 4. Pintar planes del kit ══════════════════════════════════════════════════════════════════════════════════════
const puertasCasa: P[] = []
const puertasPlan: P[] = []
const muroDeCalle: Record<string, string> = {}
const muroCasa = new Set<string>()
const columnasTemplo: [number, number][] = []
const anclas: Record<string, P[]> = {}
const ancla = (que: string, p: P) => { (anclas[que] ??= []).push(p) }
const ocupadoEdif = new Set<string>()           // k3 de casillas de edificio (muro o suelo), por piso
const muroEdif = new Set<string>()
const escaleras: { sube: P; llega: P; baja: P; vuelve: P }[] = []
const planes: { nombre: string; plan: any; origen: P }[] = []
const puertasPublicas: P[] = []
const objetivos: { nombre: string; pos: P; adyacente?: boolean }[] = []
const AID: Record<string, number> = { herreria: 46101, alquimia: 46102, carpinteria: 46103, sastreria: 46104, cocina: 46105 }
function escalera(x: number, y: number, z: number, arriba: string) {
  poner(x, y, z, 1958)
  if (!T(x, y, z - 1)) suelo(x, y, z - 1, arriba)
  mut.setTileItems(x, y, z - 1, [{ id: 413 }])
  escaleras.push({ sube: [x, y, z], llega: [x, y - 1, z - 1], baja: [x, y, z - 1], vuelve: [x, y + 1, z] })
}
const sueloVecino = (x: number, y: number, z: number, def: string) => N8.map(([dx, dy]) => brochaDe(x + dx, y + dy, z)).find(b => b && !/roof/.test(b)) ?? def
function pintarPlan(nombre: string, pl: any, ox: number, oy: number, z0: number, o: { pz?: boolean; tejado?: string; textos?: Record<string, string> } = {}) {
  planes.push({ nombre, plan: pl, origen: [ox, oy, z0] })
  const Z = (z: number) => z0 - z
  const muros: [number, number, number, string][] = [], puertas: [number, number, number, string][] = [], ventanas: P[] = []
  const tejados = new Map<number, [number, number][]>()
  for (const op of pl.ops) {
    const x = ox + op.x, y = oy + op.y, z = Z(op.z)
    if (op.t === 'suelo') { suelo(x, y, z, op.b); ocupadoEdif.add(k3(x, y, z)); if (o.pz) ponerPZ(x, y, z) }
    else if (op.t === 'tejado') { (tejados.get(z) ?? tejados.set(z, []).get(z)!).push([x, y]) }
    else if (op.t === 'muro') muros.push([x, y, z, op.b])
    else if (op.t === 'puerta') puertas.push([x, y, z, op.b])
    else if (op.t === 'ventana') ventanas.push([x, y, z])
  }
  for (const [x, y, z, b] of [...muros, ...puertas]) { if (!T(x, y, z) || esAgua(x, y, z)) suelo(x, y, z, sueloVecino(x, y, z, 'wooden floor')); ocupadoEdif.add(k3(x, y, z)); muroEdif.add(k3(x, y, z)) }
  for (const [x, y, z, b] of [...muros, ...puertas]) pared(x, y, z, b)
  for (const [x, y, z] of puertas) {
    try { puerta(x, y, z, 2); puertasPlan.push([x, y, z]) } catch {   // muro curvo o esquina: queda un vano abierto (arco), como las entradas de las arenas
      const t = T(x, y, z)!; t.items = t.items.filter(i => !reg.isWallItem(i.id)); suma('vanos_sin_puerta')
    }
    if (o.pz) ponerPZ(x, y, z)
  }
  for (const p of pl.puertas) puertasPublicas.push([ox + p[0], oy + p[1], Z(p[2])])
  for (const [x, y, z] of ventanas) { const t = T(x, y, z); if (t?.items.some(i => reg.isWallItem(i.id))) { try { puerta(x, y, z, 6) } catch { } } }
  for (const op of pl.ops) if (op.t === 'alfombra') { try { mut.paintCarpet(ox + op.x, oy + op.y, Z(op.z), reg.getCarpetBrushByName(op.b)) } catch { } }
  for (const op of pl.ops) {
    const x = ox + op.x, y = oy + op.y, z = Z(op.z)
    try {
      if (op.t === 'obj' && op.id) {
        const est = op.cat.startsWith('estacion:') ? op.cat.split(':')[1] : null
        if (!est && flags(op.id).take) { suma('cogibles_evitados'); continue }   // I7: nada que se lleve el público
        poner(x, y, z, op.id, est ? { actionId: AID[est] } : {})
      } else if (op.t === 'doodad') doodad(x, y, z, op.b)
      else if (op.t === 'mesa') mesa(x, y, z, op.b)
      else if (op.t === 'colgar') {
        const id = colgarId(x, y, z, op.que)
        if (id) poner(x, y, z, id, op.que === 'pizarra' && o.textos?.pizarra ? { text: o.textos.pizarra } : {})
      } else if (op.t === 'escalera') escalera(x, y, z, sueloVecino(x, y - 1, z - 1, 'wooden floor'))
      else if (op.t === 'ancla') ancla(`${nombre}:${op.que}`, [x, y, z])
    } catch (e: any) { suma('piezas_saltadas'); if (process.argv.includes('--debug')) console.warn(nombre, op, e.message) }
  }
  for (const [z, cs] of tejados) {
    const xs = cs.map(c => c[0]), ys = cs.map(c => c[1])
    const r = rect(Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys))
    const mat = o.tejado ?? 'plano'
    if (cs.length === (r.x1 - r.x0 + 1) * (r.y1 - r.y0 + 1)) tejado(r, z, mat)
    else for (const [x, y] of cs) suelo(x, y, z, mat === 'pizarra' ? 'scale roof' : 'flat roof')
  }
  for (let y = oy; y < oy + pl.h; y++) for (let x = ox; x < ox + pl.w; x++) { libre.delete(k2(x, y)); if (z0 === 6) libre6.delete(k2(x, y)) }
  // I19: esquinas NE y SO del edificio rectangular sin el suelo de dentro asomando (como las casas)
  if (pl.tipo !== 'coliseo') for (let zz = 0; zz < pl.pisos; zz++) for (const [x, y] of [[ox + pl.w - 1, oy], [ox, oy + pl.h - 1]]) {
    const z = Z(zz), t = T(x, y, z); if (!t || !t.items.some(i => reg.isWallItem(i.id))) continue
    const fuera = N4.map(([dx, dy]) => [x + dx, y + dy]).find(([a, b]) => !ocupadoEdif.has(k3(a, b, z)) && T(a, b, z)?.items.some(i => flags(i.id).bank))
    const sf = zz === 0 && fuera ? T(fuera[0], fuera[1], z)!.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)) : undefined
    mut.setTileItems(x, y, z, sf ? [{ id: sf.id }, ...t.items.filter(i => !flags(i.id).bank)] : t.items.filter(i => !flags(i.id).bank))
  }
}
const libreRect = (r: R, z = 7) => celdas(r).every(([x, y]) => z === 7 ? libre.has(k2(x, y)) : libre6.has(k2(x, y)))

// ── 4.1 Templo nuevo (Thais/Edron: nave con columnas, altar, escalinata) ─────────────────────────────────────────
const E = KIT.ESTILOS
const TEMPLO_R = rect(1500, 1380, 1524, 1400)
let TEMPLO_PUEBLO: P
{
  const pl = KIT.PLANTILLAS.templo({ w: 25, h: 21, puerta: 'S' }, E.edron, KIT.rng(11))
  if (!libreRect(TEMPLO_R)) throw new Error('el templo no cabe')
  pintarPlan('templo', pl, TEMPLO_R.x0, TEMPLO_R.y0, 7, { pz: true, tejado: 'pizarra' })
  TEMPLO_PUEBLO = anclas['templo:templo'][0]
  // escalinata centrada en el eje (el mismo de la alfombra, el rombo y el altar): 3 de ancho y 2 de fondo, de mármol,
  // con una columna a cada lado del vano (simétricas). Las columnas no se tocan en el repaso de muebles.
  const px = TEMPLO_R.x0 + Math.floor((TEMPLO_R.x1 - TEMPLO_R.x0 + 1) / 2)
  if (!pl.puertas.some((q: number[]) => TEMPLO_R.x0 + q[0] === px)) throw new Error('el vano del templo no está en el eje')
  for (const dy of [1, 2]) for (let x = px - 1; x <= px + 1; x++) { const y = TEMPLO_R.y1 + dy; suelo(x, y, 7, 'white marble floor'); calle.add(k2(x, y)); libre.delete(k2(x, y)); ponerPZ(x, y, 7) }
  for (const x of [px - 2, px + 2]) { const y = TEMPLO_R.y1 + 1; suelo(x, y, 7, 'white marble floor'); poner(x, y, 7, 2153); libre.delete(k2(x, y)); columnasTemplo.push([x, y]) }
  objetivos.push({ nombre: 'templo (punto del pueblo)', pos: TEMPLO_PUEBLO })
  // Corvo y el vendedor de heroicas: a los lados de la nave, lejos de Lys (los «hola» no se pisan)
  ancla('npc:Corvo', [TEMPLO_R.x0 + 2, TEMPLO_R.y0 + 2, 7]); ancla('npc:vendedor_heroicas', [TEMPLO_R.x1 - 2, TEMPLO_R.y0 + 2, 7])   // a los lados de la tarima, lejos de Lys y de los bancos
  ancla('npc:Hermana Lys', anclas['templo:npc:sacerdote'][0])
}

// ── 4.2 Talleres del Barrio de los Oficios (uno por oficio, puerta al sur, a la Calle de los Oficios) ─────────────
const TEXTO_TALLER: Record<string, string> = {
  herreria: 'Herrería. Usa el yunque para fundir lingotes y forjar armas, escudos y armaduras.',
  alquimia: 'Alquimia. Usa el aparato para destilar pociones de vida y de mana.',
  carpinteria: 'Carpintería. Usa el tajo para hacer mangos, lanzas, escudos, arcos y flechas.',
  sastreria: 'Sastrería. Usa la mesa de costura para el cuero y la tela.',
  cocina: 'Cocina. Usa el horno para cocinar la carne y el pescado.',
}
{
  const OFICIOS = ['herreria', 'carpinteria', 'sastreria', 'alquimia', 'cocina']
  OFICIOS.forEach((of, i) => {
    const x0 = 1429 + i * 10, y0 = 1342
    const pl = KIT.PLANTILLAS.taller({ w: 9, h: 10, oficio: of, puerta: 'S' }, E.thais, KIT.rng(100 + i))
    if (!libreRect(rect(x0, y0, x0 + 8, y0 + 9))) throw new Error(`taller ${of} no cabe`)
    pintarPlan(`taller_${of}`, pl, x0, y0, 7, { tejado: 'ladrillo', textos: { pizarra: TEXTO_TALLER[of] } })
    // letrero de fachada (regla I20): la pieza «sur» al sur del muro horizontal, junto a la puerta
    const pt = pl.puertas[0]; const lx = x0 + pt[0] + 2, ly = y0 + pt[1] + 1
    if (T(lx, ly, 7) && calle.has(k2(lx, ly))) poner(lx, ly, 7, 2012, { text: TEXTO_TALLER[of].split('.')[0] })
  })
  ancla('npc:Telmo', [1484, 1345, 7]); ancla('npc:Brunna', [1488, 1342, 7])
}

// ── 4.3 Coliseo PvP (fuera, al oeste del arroyo) ───────────────────────────────────────────────────────────────────
{
  const pl = KIT.EXTERIORES.coliseo({ w: 39, h: 31 }, E.edron, KIT.rng(7))
  const ox = 1374, oy = 1320
  for (let y = oy; y < oy + pl.h; y++) for (let x = ox; x < ox + pl.w; x++) if (!esAgua(x, y)) libre.add(k2(x, y))
  pintarPlan('coliseo', pl, ox, oy, 7, { tejado: 'pizarra' })
  ancla('npc:maestro_coliseo', anclas['coliseo:npc:maestro_coliseo'][0])
}

// ── 4.4 Puerto: Muelle de la Liga (decorado y puerto) y almacenes sobre pilotes ───────────────────────────────────
{
  for (let y = 1452; y <= 1478; y++) for (let x = 1578; x <= 1580; x++) if (!preservada(x, y) && (esAgua(x, y) || !T(x, y, 7))) { suelo(x, y, 7, 'wooden floor'); calle.add(k2(x, y)); calleDe.set(k2(x, y), 'Muelle de la Liga') }
  for (let y = 1474; y <= 1478; y++) for (let x = 1575; x <= 1583; x++) if (!preservada(x, y) && (esAgua(x, y) || !T(x, y, 7))) { suelo(x, y, 7, 'wooden floor'); calle.add(k2(x, y)); calleDe.set(k2(x, y), 'Muelle de la Liga') }
  for (const [x, y] of [[1575, 1474], [1583, 1474], [1575, 1478], [1583, 1478]]) if (T(x, y, 7)) poner(x, y, 7, 4972)
  // arreglo: el borde de orilla 4635 (unpass) del malecón tapaba la entrada a los dos muelles de Vigilia 2
  for (const [x, y] of [[1562, 1436], [1563, 1436], [1578, 1436], [1579, 1436]]) { const t = T(x, y, 7); if (t) { const n = t.items.length; t.items = t.items.filter(i => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass)); if (t.items.length < n) suma('muelles_abiertos') } }
  // almacenes portuarios (Venore): pasarela desde el malecón y almacén de 11 × 8 al sur, puerta al norte
  for (const [ax] of [[1583], [1548]]) {   // no en 1596: ahí pasa el camino del malecón al faro
    const ox = ax, oy = 1441
    for (let y = 1439; y <= 1440; y++) for (let x = ox + 4; x <= ox + 6; x++) if (!preservada(x, y)) { suelo(x, y, 7, 'wooden floor'); calle.add(k2(x, y)); calleDe.set(k2(x, y), 'Pasarela de los Almacenes') }
    for (let y = oy; y < oy + 8; y++) for (let x = ox; x < ox + 11; x++) libre.add(k2(x, y))
    if (celdas(rect(ox, oy, ox + 10, oy + 7)).some(([x, y]) => preservada(x, y))) { console.warn(`almacén ${ox} pisa algo que se conserva: se salta`); continue }
    const pl = KIT.PLANTILLAS.almacen({ w: 11, h: 8, puerta: 'N' }, E.venore, KIT.rng(ox))
    pintarPlan(`almacen_${ox}`, pl, ox, oy, 7, { tejado: 'madera' })
  }
}

// ── Establo de Gaspar: a la entrada del Arrabal, junto al Camino del Arrabal (monturas/monturas.lua) ───────────────
{
  let hecho = false
  for (let y = 1404; y <= 1420 && !hecho; y++) for (const x of [1397, 1395]) {
    if (hecho || !calle.has(k2(x, y)) || !soloSuelo(x, y) || T(x, y, 7)?.houseId) continue
    const lado = x === 1397 ? 1 : -1
    if (!soloSuelo(x + lado, y) || T(x + lado, y, 7)?.houseId || !T(x + lado, y, 7)) continue
    // corral de paja de 3 × 3 pegado al camino (sin bloquear el camino) con el caballerizo dentro
    const cx = x + lado * 2
    const ok = [-1, 0, 1].every(dx => [-1, 0, 1].every(dy => libre.has(k2(cx + dx, y + dy))))
    if (!ok) continue
    for (const dx of [-2, -1, 0, 1, 2]) for (const dy of [-1, 0, 1]) libre.delete(k2(cx + dx, y + dy))
    for (const dx of [-1, 0, 1]) for (const dy of [-1, 0, 1]) { mut.paintCarpet(cx + dx, y + dy, 7, reg.getCarpetBrushByName('straw mat')!); libre.delete(k2(cx + dx, y + dy)) }
    try { poner(cx + lado, y - 1, 7, 8550) } catch { }   // barril de agua
    ancla('npc:Gaspar', [cx, y, 7])
    poner(x, y - 1 >= 1403 ? y - 1 : y + 1, 7, 2012, { text: 'Establo de Gaspar: monturas.' })
    hecho = true
  }
  if (!hecho) throw new Error('sin sitio para el establo de Gaspar')
}

// ══ 5. Casas: manzanas con medianera (T2, T3), puertas a la calle, tejado por barrio ═════════════════════════════
type Casa = { id: number; name: string; entryX: number; entryY: number; entryZ: number; rent: number; townId: number; size: number; clientId: number; guildhall: boolean; beds: number }
const casas: Casa[] = casasViejas.filter(c => QUEDAN.has(c.id)) as any
const casasNuevas: any[] = []
const libresIds = [...SE_VAN].sort((a, b) => a - b)
let siguiente = 65
const nuevoId = () => libresIds.shift() ?? siguiente++
const ESTILO_BARRIO: Record<string, { muros: string[]; suelos: string[]; tejado: (m: string) => string; nombre: string }> = {
  centro: { muros: ['framework wall', 'framework wall', 'stone wall', 'brick wall'], suelos: ['wooden floor', 'wooden floor', 'dark wooden floor'], tejado: m => m === 'stone wall' ? 'pizarra' : 'ladrillo', nombre: 'Thais' },
  oficios: { muros: ['stone wall', 'brick wall'], suelos: ['wooden floor', 'gray stone tiles'], tejado: () => 'ladrillo', nombre: 'Thais/Kazordoon' },
  arrabal: { muros: ['dark framework wall', 'framework wall'], suelos: ['wooden floor', 'dark wooden floor'], tejado: () => 'madera', nombre: 'Carlin rural' },
  alta: { muros: ['marble wall', 'stone wall'], suelos: ['dark wooden floor', 'white marble floor'], tejado: () => 'pizarra', nombre: 'Edron' },
}
const LOTES_INVALIDOS: string[] = []
const ventanasPend: { r: R; z: number; evitar: P[] }[] = []

const pueblosPlan = () => [{ id: 1, name: 'Vigilia', templeX: TEMPLO_PUEBLO[0], templeY: TEMPLO_PUEBLO[1], templeZ: TEMPLO_PUEBLO[2] }]
let redCasas: Set<string> | null = null
function colocacionValida(r: R, z: number, frente: string, plantas: number, nombre: string, parcela: (x: number, y: number) => boolean) {
  const cx = Math.floor((r.x0 + r.x1) / 2), cy = Math.floor((r.y0 + r.y1) / 2)
  const pp = frente === 'S' ? { x: cx, y: r.y1, z } : frente === 'N' ? { x: cx, y: r.y0, z } : frente === 'E' ? { x: r.x1, y: cy, z } : { x: r.x0, y: cy, z }
  const d = frente === 'S' ? [0, 1] : frente === 'N' ? [0, -1] : frente === 'E' ? [1, 0] : [-1, 0]
  const plan = { id: siguiente, townId: 1, nombre, puerta: pp, salida: { x: pp.x + d[0], y: pp.y + d[1], z }, plantas: Array.from({ length: plantas }, (_, i) => ({ z: z - i, rect: r })), parcelaValida: parcela }
  const res = reglas.comprobarColocacion({ tiles: map.tiles, casas: casas as any, pueblos: pueblosPlan(), objetos: oraculoCasas }, plan, redCasas!)
  if (!res.valida) LOTES_INVALIDOS.push(`${nombre} (${r.x0},${r.y0})-(${r.x1},${r.y1}) z${z}: ${res.criticos.join('; ')}`)
  return res.valida
}
const salida = (r: R, lado: string, z: number): { puerta: P; entrada: P } => {
  const cx = Math.floor((r.x0 + r.x1) / 2), cy = Math.floor((r.y0 + r.y1) / 2)
  if (lado === 'S') return { puerta: [cx, r.y1, z], entrada: [cx, r.y1 + 1, z] }
  if (lado === 'N') return { puerta: [cx, r.y0, z], entrada: [cx, r.y0 - 1, z] }
  if (lado === 'E') return { puerta: [r.x1, cy, z], entrada: [r.x1 + 1, cy, z] }
  return { puerta: [r.x0, cy, z], entrada: [r.x0 - 1, cy, z] }
}
function ventanasCasa(r: R, z: number, evitar: P[]) {
  const lados: [number, number][] = [[Math.floor((r.x0 + r.x1) / 2), r.y0], [Math.floor((r.x0 + r.x1) / 2), r.y1], [r.x0, Math.floor((r.y0 + r.y1) / 2)], [r.x1, Math.floor((r.y0 + r.y1) / 2)]]
  for (const [x, y] of lados) {
    const largo = (y === r.y0 || y === r.y1) ? r.x1 - r.x0 + 1 : r.y1 - r.y0 + 1
    if (largo < 6 || evitar.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < 2)) continue
    const fuera = y === r.y0 ? [x, y - 1] : y === r.y1 ? [x, y + 1] : x === r.x0 ? [x - 1, y] : [x + 1, y]
    if (T(fuera[0], fuera[1], z)?.houseId || ocupadoEdif.has(k3(fuera[0], fuera[1], z))) continue
    try { puerta(x, y, z, 6) } catch { }
  }
}
// Mobiliario básico de casa (regla 9 de reglas-casas: lo justo para que sea funcional): cama, armario o arcón y luz
function amueblarCasa(r: R, z: number, pp: P, cama: string, evitarX?: number) {
  const i = interiorDe(r)
  const cerca = (x: number, y: number) => Math.abs(x - pp[0]) + Math.abs(y - pp[1]) <= 2
  // sin cama: Canary 3.6.1 ignora las camas del mapa en casillas de casa (viven en la BD; aviso cama_en_mapa)
  void cama
  // armario fijo (unmove: Canary descarta lo movible de una casa al cargar) en la esquina SO, lejos de la puerta
  const ax = evitarX === i.x0 ? i.x0 + 1 : i.x0
  // Armario completo mirando al este, con respaldo sobre el muro oeste.
  if (!cerca(ax, i.y1) && !cerca(ax, i.y1-1) && esMuroEn(ax-1, i.y1, z) && esMuroEn(ax-1, i.y1-1, z) && i.x1-i.x0>=2 && i.y1-i.y0>=3) {
    poner(ax, i.y1-1, z, 2429); poner(ax, i.y1, z, 2430)
  }
  // antorcha en el muro norte (pieza horizontal), visible
  const tx = Math.floor((i.x0 + i.x1) / 2)
  const idT = colgarId(tx, r.y0, z, 'antorcha'); if (idT) poner(tx, r.y0, z, idT)
}
function casaEn(r: R, z: number, lado: string, plantas: number, calleNombre: string, est: typeof ESTILO_BARRIO.centro, extra: { noble?: boolean } = {}) {
  // un muro por calle: las medianeras entre vecinas casan (con brochas distintas quedan postes sueltos)
  const muroB = (muroDeCalle[calleNombre] ??= elegir(est.muros)), sueloB = elegir(est.suelos)
  for (const [x, y] of celdas(r)) if (!muroEdif.has(k3(x, y, z))) suelo(x, y, z, sueloB)
  for (const [x, y] of perimetro(r)) { pared(x, y, z, muroB); muroEdif.add(k3(x, y, z)); muroCasa.add(k3(x, y, z)) }
  for (const [x, y] of celdas(r)) ocupadoEdif.add(k3(x, y, z))
  const { puerta: pp, entrada } = salida(r, lado, z)
  const i = interiorDe(r)
  const tam = (i.x1 - i.x0 + 1) * (i.y1 - i.y0 + 1) * plantas
  const numero = casasNuevas.filter(c => c.calle === calleNombre).length + 1
  const id = nuevoId()
  const nombre = `${calleNombre} ${numero}`
  casas.push({ id, name: nombre, entryX: entrada[0], entryY: entrada[1], entryZ: entrada[2], rent: tam * (extra.noble ? 15 : 10), townId: 1, size: tam, clientId: 0, guildhall: false, beds: 0 })
  puerta(pp[0], pp[1], z, 2, 1); puertasCasa.push(pp)
  for (const [x, y] of celdas(i)) { mut.setTileHouseId(x, y, z, id); ponerPZ(x, y, z) }
  mut.setTileHouseId(pp[0], pp[1], z, id); ponerPZ(pp[0], pp[1], z)
  ventanasPend.push({ r, z, evitar: [pp] })
  const sx = lado === 'O' ? i.x1 : i.x0, sy = lado === 'N' ? i.y1 - 1 : i.y0 + 1
  amueblarCasa(r, z, pp, extra.noble ? 'red bed' : 'normal bed', plantas === 2 ? sx : undefined)
  if (plantas === 2) {
    escalera(sx, sy, z, sueloB)
    for (const [x, y] of celdas(r)) if (!(x === sx && y === sy) && !muroEdif.has(k3(x, y, z - 1))) suelo(x, y, z - 1, sueloB)
    mut.setTileItems(sx, sy, z - 1, [{ id: 413 }])
    for (const [x, y] of perimetro(r)) { pared(x, y, z - 1, muroB); muroEdif.add(k3(x, y, z - 1)) }
    for (const [x, y] of celdas(r)) ocupadoEdif.add(k3(x, y, z - 1))
    for (const [x, y] of celdas(i)) { mut.setTileHouseId(x, y, z - 1, id); ponerPZ(x, y, z - 1) }
    ventanasPend.push({ r, z: z - 1, evitar: [] })
    const tx2 = Math.floor((i.x0 + i.x1) / 2); if (tx2 !== sx) { const id2 = colgarId(tx2, r.y0, z - 1, 'antorcha'); if (id2) poner(tx2, r.y0, z - 1, id2) }
    tejado(r, z - 2, est.tejado(muroB))
    objetivos.push({ nombre: `casa ${id} (planta alta)`, pos: [sx, sy - 1, z - 1] })
  } else tejado(r, z - 1, est.tejado(muroB))
  casasNuevas.push({ id, nombre, calle: calleNombre, barrio: est.nombre, rect: r, z, plantas, puerta: pp, entrada, tamano: tam, noble: !!extra.noble })
  objetivos.push({ nombre: `casa ${id} (puerta)`, pos: pp })
  return id
}
// Lotes a lo largo de cada calle: fachada pegada a la calle (sin jardín delante, como en Thais), medianera entre
// vecinas (el muro compartido cuenta como libre), fondo 6-9, frente 6-10.
function lotesCalle(c: Calle, est: typeof ESTILO_BARRIO.centro, z = 7) {
  const r = c.r, horizontal = r.x1 - r.x0 >= r.y1 - r.y0
  const lados = horizontal ? ['N', 'S'] : ['O', 'E']
  for (const lado of lados) {
    let p = horizontal ? r.x0 : r.y0
    const fin = horizontal ? r.x1 : r.y1
    while (p <= fin - 5) {
      const w = Math.random() < 0.15 ? azar(10, 11) : azar(6, 9), d = azar(6, 9)
      let lr: R, frente: string
      if (lado === 'N') { lr = rect(p, r.y0 - d, p + w - 1, r.y0 - 1); frente = 'S' }
      else if (lado === 'S') { lr = rect(p, r.y1 + 1, p + w - 1, r.y1 + d); frente = 'N' }
      else if (lado === 'O') { lr = rect(r.x0 - d, p, r.x0 - 1, p + w - 1); frente = 'E' }
      else { lr = rect(r.x1 + 1, p, r.x1 + d, p + w - 1); frente = 'O' }
      const ok = (x: number, y: number) => libre.has(k2(x, y)) || muroCasa.has(k3(x, y, z)) && (x === lr.x0 || x === lr.x1 || y === lr.y0 || y === lr.y1) && !T(x, y, z)?.items.some(i => tipoItem.get(i.id) === 'door')
      // la puerta (centro de la fachada) tiene que dar a la calle
      const { entrada } = salida(lr, frente, z)
      const okLote = celdas(lr).every(([x, y]) => ok(x, y)) && calle.has(k2(entrada[0], entrada[1]))
      const plantas = Math.random() < 0.35 && w >= 7 ? 2 : 1
      if (okLote && colocacionValida(lr, z, frente, plantas, `${c.nombre}`, (x, y) => ok(x, y))) {
        casaEn(lr, z, frente, plantas, c.nombre, est)
        for (const [x, y] of celdas(lr)) libre.delete(k2(x, y))
        p += w - 1       // medianera: la siguiente empieza en el muro de esta
      } else p += 1
    }
  }
}
redCasas = reglas.redPublica(new reglas.VistaMapa(map.tiles, oraculoCasas), pueblosPlan().map(t => ({ x: t.templeX, y: t.templeY, z: t.templeZ })))
for (const c of CALLES.filter(c => ['centro', 'oficios', 'arrabal'].includes(c.barrio) && c.nombre !== 'Camino del Coliseo')) lotesCalle(c, ESTILO_BARRIO[c.barrio])
// casas que dan a la Plaza del Mercado (sur y este) y a las plazuelas: la plaza no queda en medio del campo
for (const c of [{ nombre: 'Plaza del Mercado', r: rect(1516, 1452, 1536, 1452), suelo: '', barrio: 'centro' }, { nombre: 'Plaza del Mercado', r: rect(1537, 1427, 1537, 1451), suelo: '', barrio: 'centro' },
  { nombre: 'Plazuela de la Ribera', r: rect(1470, 1457, 1482, 1457), suelo: '', barrio: 'centro' }]) lotesCalle(c, ESTILO_BARRIO.centro)
// Ciudad Alta: casas nobles (Edron) donde estaban la 50-55, las mejores de la ciudad (solo Portador de Luz)
{
  const zonasCA = [...CA_OBRA, rect(1552, 1336, 1609, 1404)]
  let nobles = 0
  for (const r0 of zonasCA) for (let rep = 0; rep < 6 && nobles < 7; rep++) {
    for (const [w, d] of [[10, 9], [9, 8], [8, 7], [7, 6]]) {
      let hecho = false
      for (let y = r0.y0; y <= r0.y1 - d + 1 && !hecho; y++) for (let x = r0.x0; x <= r0.x1 - w + 1 && !hecho; x++) {
        const lr = rect(x, y, x + w - 1, y + d - 1)
        if (!celdas(lr).every(([a, b]) => libre6.has(k2(a, b)))) continue
        for (const frente of ['S', 'N', 'O', 'E']) {
          const { entrada } = salida(lr, frente, 6)
          if (!T(entrada[0], entrada[1], 6) || ocupadoEdif.has(k3(entrada[0], entrada[1], 6)) || !soloSuelo(entrada[0], entrada[1], 6) || dentro(lr, entrada[0], entrada[1])) continue
          if (!colocacionValida(lr, 6, frente, 2, 'Calle Noble', (a, bb) => libre6.has(k2(a, bb)))) continue
          casaEn(lr, 6, frente, 2, 'Paseo Noble', ESTILO_BARRIO.alta, { noble: true })
          for (const [a, bb] of celdas(rect(lr.x0 - 1, lr.y0 - 1, lr.x1 + 1, lr.y1 + 1))) libre6.delete(k2(a, bb))
          hecho = true; nobles++; break
        }
      }
      if (hecho) break
    }
  }
}
// ventanas al final (ya están todas las vecinas) y esquinas NE/SO sin tarima asomando (reglas-casas R6, R8/R14)
for (const v of ventanasPend) ventanasCasa(v.r, v.z, v.evitar)
{
  const enOtra = (x: number, y: number, z: number, propia: any) => casasNuevas.some(c => c !== propia && dentro(c.rect, x, y) && (c.z === z || (c.plantas === 2 && c.z - 1 === z)))
  for (const c of casasNuevas) for (const z of c.plantas === 2 ? [c.z, c.z - 1] : [c.z]) for (const [x, y] of [[c.rect.x1, c.rect.y0], [c.rect.x0, c.rect.y1]]) {
    if (enOtra(x, y, z, c)) continue
    const t = T(x, y, z); if (!t) continue
    const fuera = N4.map(([dx, dy]) => [x + dx, y + dy]).find(([a, b]) => !ocupadoEdif.has(k3(a, b, z)) && T(a, b, z)?.items.some(i => flags(i.id).bank))
    const sueloFuera = z === c.z && fuera ? T(fuera[0], fuera[1], z)!.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)) : undefined
    mut.setTileItems(x, y, z, sueloFuera ? [{ id: sueloFuera.id }, ...t.items.filter(i => !flags(i.id).bank)] : t.items.filter(i => !flags(i.id).bank))
    suma('esquinas_sin_tarima')
  }
}
// Medianeras y esquinas: las piezas de muro se recolocan al final, con todas las vecinas ya puestas (validar_orientacion)
for (const k of muroEdif) { const [x, y, z] = de(k); (mut as any).realignWallNeighbors(x, y, z) }
for (const k of muro) { const [x, y] = de(k); (mut as any).realignWallNeighbors(x, y, 7) }
// bordes de lo limpiado: las piezas de muro que se quedaron sin vecina se recolocan (sin tocar lo que se conserva)
{
  const zonas = new Set<string>()
  const add = (x: number, y: number, z: number) => { for (const [dx, dy] of [[0, 0], ...N8]) zonas.add(k3(x + dx, y + dy, z)) }
  for (const k of tierra) { const [x, y] = de(k); if (!N8.every(([dx, dy]) => tierra.has(k2(x + dx, y + dy)))) add(x, y, 7) }
  for (const [x, y] of limpiadasFuera) add(x, y, 7)
  for (const r of CA_OBRA) for (const [x, y] of perimetro(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) add(x, y, 6)
  for (const k of zonas) { const [x, y, z] = de(k); if (esMuroT(x, y, z) && !T(x, y, z)!.items.some(i => tipoItem.get(i.id) === 'door') && !PRESERVA.some(r => dentro(r, x, y, -1))) (mut as any).realignWallNeighbors(x, y, z) }
  // piezas de muro que se quedaron solas al quitar la casa de al lado (restos del pretil de la meseta, esquinas viejas): fuera
  for (const k of zonas) { const [x, y, z] = de(k); const t = T(x, y, z); if (!t || !esMuroT(x, y, z) || ocupadoEdif.has(k) || muro.has(k2(x, y)) && z === 7) continue
    if (t.items.some(i => tipoItem.get(i.id) === 'door') || PRESERVA.some(r => dentro(r, x, y, -1))) continue
    if (!N4.some(([dx, dy]) => esMuroT(x + dx, y + dy, z))) { t.items = t.items.filter(i => !reg.isWallItem(i.id)); suma('muros_sueltos_quitados') } }
}
// el reajuste cambia piezas de muro: las puertas se vuelven a pintar (alineadas con su muro) y las de casa con su doorId
for (const [x, y, z] of puertasPlan) { try { puerta(x, y, z, 2) } catch { suma('puertas_no_repintadas') } }
for (const [x, y, z] of puertasCasa) {
  try { puerta(x, y, z, 2, 1) } catch { }
  const t = T(x, y, z)!; const i = t.items.findIndex(it => tipoItem.get(it.id) === 'door')
  if (i >= 0) { const id = t.items[i].id; t.items[i] = { id: cerrada.get(id) ?? id, houseDoorId: 1 } } else { puerta(x, y, z, 2, 1); suma('puertas_repuestas') }
}
suma('casas_nuevas', casasNuevas.length); suma('casas_nobles', casasNuevas.filter(c => c.noble).length)
mut.borderizeSelection(tocadas)
// los bordes de orilla que no se pisan (4635…) no pueden quedar sobre una calle, un muelle o una puerta
for (const k of calle) { const [x, y] = de(k); const t = T(x, y, 7); if (t) t.items = t.items.filter(i => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass)) }
for (const [x, y, z] of [...puertasPlan, ...puertasCasa]) for (const [dx, dy] of [[0, 0], ...N4]) { const t = T(x + dx, y + dy, z); if (t) t.items = t.items.filter(i => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass)) }

// ══ 6. Mobiliario urbano (reglas U1-U12 y B1-B4 de kit/reglas-generador.json) ══════════════════════════════════════
const ocupadoCalle = new Set<string>()   // casillas de calle con algo que bloquea
const puertaCerca = (x: number, y: number, z = 7, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (T(x + dx, y + dy, z)?.items.some(i => tipoItem.get(i.id) === 'door' || cambioPiso.has(i.id) || i.id === 435)) return true; return false }
const esMuroEn = (x: number, y: number, z = 7) => !!T(x, y, z)?.items.some(i => reg.isWallItem(i.id))
const fachada = (x: number, y: number) => N4.some(([dx, dy]) => esMuroEn(x + dx, y + dy))
// ancho libre de la calle en la casilla (mínimo de los tramos horizontal y vertical)
const tramo = (x: number, y: number, dx: number, dy: number) => { let n = 0; for (let s = -12; s <= 12; s++) { if (!calle.has(k2(x + dx * s, y + dy * s))) { if (s < 0) n = 0; else break } else n++ } return n }
const ancho = (x: number, y: number) => Math.min(tramo(x, y, 1, 0), tramo(x, y, 0, 1))
const enMuelle = (x: number, y: number) => /^(Muelle|Pasarela)/.test(calleDe.get(k2(x, y)) ?? '')
const bloqueable = (x: number, y: number) => calle.has(k2(x, y)) && !enMuelle(x, y) && soloSuelo(x, y) && !ocupadoCalle.has(k2(x, y)) && !puertaCerca(x, y) && ancho(x, y) >= 3 && !(preservada(x, y) && ancho(x, y) < 4)
  && !N8.some(([dx, dy]) => ocupadoCalle.has(k2(x + dx, y + dy)) && N4.some(([a, b]) => a === dx && b === dy))
const bloquear = (x: number, y: number, id: number, etiqueta: string, extra: object = {}) => { poner(x, y, 7, id, extra); ocupadoCalle.add(k2(x, y)); suma(etiqueta) }
// calles de toda la ciudad (también las que se conservan: malecón, La Orilla, la Aldea): suelo de calle sin techo ni casa
const CAJA_CIUDAD = rect(1370, 1300, 1645, 1495)
const SUELOS_CALLE = /cobble|gray stone tiles|stone tile|dirt|pavement/
for (let y = CAJA_CIUDAD.y0; y <= CAJA_CIUDAD.y1; y++) for (let x = CAJA_CIUDAD.x0; x <= CAJA_CIUDAD.x1; x++) {
  const k = k2(x, y); if (calle.has(k)) continue
  const t = T(x, y, 7); if (!t || t.houseId || T(x, y, 6) || ocupadoEdif.has(k3(x, y, 7))) continue
  if (SUELOS_CALLE.test(brochaDe(x, y) ?? '') && N8.some(([dx, dy]) => esMuroEn(x + dx * 3, y + dy * 3) || esMuroEn(x + dx, y + dy))) { calle.add(k); calleDe.set(k, calleDe.get(k) ?? '') }
}
const callesCiudad = [...calle].map(de).filter(([x, y]) => dentro(CAJA_CIUDAD, x, y))
// U1-U3: farolas cada 7 ± 1 pegadas a fachada (primero junto a puertas de servicio y esquinas); en calles de 2,
// antorcha en el muro norte u oeste. Después se rellenan los huecos hasta que ninguna casilla quede a > 8 de una luz.
const luces: [number, number][] = []
const distLuz = (x: number, y: number) => Math.min(99, ...luces.map(([a, b]) => Math.max(Math.abs(a - x), Math.abs(b - y))))
const enPlaza = (x: number, y: number) => PLAZAS.some(p => dentro(p.r, x, y))
const enBordePlaza = (x: number, y: number) => PLAZAS.some(p => dentro(p.r, x, y) && (x === p.r.x0 || x === p.r.x1 || y === p.r.y0 || y === p.r.y1))
function ponerLuz(x: number, y: number, minimo: number, suelta = false, antorchaPrimero = false) {
  if (distLuz(x, y) < minimo) return false
  if (antorchaPrimero) for (const [dx, dy, id] of [[0, -1, 2929], [-1, 0, 2931]] as [number, number, number][]) {
    const t = T(x + dx, y + dy, 7)
    if (calle.has(k2(x, y)) && t && colgarId(x + dx, y + dy, 7, 'antorcha') === id) { poner(x + dx, y + dy, 7, id); luces.push([x, y]); suma('antorchas_calle'); return true }
  }
  if (bloqueable(x, y) && (fachada(x, y) || (suelta && enBordePlaza(x, y)))) { bloquear(x, y, 2109, 'farolas'); luces.push([x, y]); return true }
  // antorcha de muro: muro al N (pieza horizontal 2929) u O (vertical 2931) de una casilla de calle
  for (const [dx, dy, id] of [[0, -1, 2929], [-1, 0, 2931]] as [number, number, number][]) {
    const t = T(x + dx, y + dy, 7)
    if (calle.has(k2(x, y)) && t && colgarId(x + dx, y + dy, 7, 'antorcha') === id) { poner(x + dx, y + dy, 7, id); luces.push([x, y]); suma('antorchas_calle'); return true }
  }
  return false
}
for (const p of puertasPublicas) for (const [dx, dy] of [[2, 1], [-2, 1], [2, -1], [-2, -1], [1, 2], [-1, 2]]) if (ponerLuz(p[0] + dx, p[1] + dy, 6)) break
for (const [x, y] of callesCiudad.sort((a, b) => a[1] - b[1] || a[0] - b[0])) ponerLuz(x, y, 7)
for (let vuelta = 0; vuelta < 8; vuelta++) for (const [x, y] of callesCiudad) if (distLuz(x, y) > 6) {
  let hecho = false
  for (let r = 0; r <= 4 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r) hecho = ponerLuz(x + dx, y + dy, 5, false, true)
  // plazas abiertas: farola exenta, nunca a menos de 8 de otra luz (sin cuadrícula de farolas)
  if (!hecho && vuelta >= 5) for (let r = 0; r <= 2 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) hecho = ponerLuz(x + dx, y + dy, 8, true)
}
// B1-B4: buzones de la Liga del Puerto (3501), pegados a muro y a ≤ 2 de una puerta o farola
const BUZONES: [string, number, number][] = [
  ['Plaza del Faro', 1520, 1420], ['Plaza del Mercado', 1517, 1450], ['Patio de los Oficios', 1480, 1339], ['Malecón', 1554, 1429],
  ['Muelle de la Liga', 1576, 1476], ['Puerta Oeste', 1430, 1395], ['La Ribera', 1452, 1445], ['Arrabal', 1394, 1440],
  ['Coliseo', 1404, 1352], ['Calle del Norte', 1495, 1372], ['Callejón del Arrabal', 1468, 1428], ['Calle Ancha', 1440, 1421],
]
const buzones: P[] = [[1528, 1414, 7]]   // el del depósito ya está
for (const [n, cx, cy] of BUZONES) {
  let hecho = false
  for (let r = 0; r <= 9 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
    const x = cx + dx, y = cy + dy
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue
    const pis = (a: number, b: number) => soloSuelo(a, b) && !esAgua(a, b) && !ocupadoCalle.has(k2(a, b)) && !T(a, b, 7)?.houseId && !T(a, b, 6) && !ocupadoEdif.has(k3(a, b, 7))
    if (!pis(x, y) || puertaCerca(x, y, 7, 1) || enMuelle(x, y) || !N4.some(([a, b]) => esMuroEn(x + a, y + b)) || N4.filter(([a, b]) => pis(x + a, y + b)).length < 2) continue
    if (!(calle.has(k2(x, y)) || preservada(x, y))) continue
    bloquear(x, y, 3501, 'buzones'); buzones.push([x, y, 7]); hecho = true
  }
  // sin muro cerca (plazas abiertas): junto a la farola o el banco más cercano
  for (let r = 0; r <= 6 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
    const x = cx + dx, y = cy + dy
    if (!bloqueable(x, y) || !N8.some(([a, b]) => ocupadoCalle.has(k2(x + a, y + b)))) continue
    bloquear(x, y, 3501, 'buzones'); buzones.push([x, y, 7]); hecho = true
  }
  // último recurso (malecón, muelles, explanadas que se conservan): casilla de suelo libre con ≥ 3 vecinas pisables
  const pisable7 = (x: number, y: number) => soloSuelo(x, y) && !esAgua(x, y) && !ocupadoCalle.has(k2(x, y)) && !T(x, y, 6) && !T(x, y, 7)?.houseId
  for (let r = 0; r <= 6 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
    const x = cx + dx, y = cy + dy
    if (!pisable7(x, y) || puertaCerca(x, y, 7, 2) || N4.filter(([a, b]) => pisable7(x + a, y + b)).length < 3 || (enMuelle(x, y) && !dentro(rect(1575, 1474, 1583, 1478), x, y))) continue
    if (!N8.some(([a, b]) => esMuroEn(x + a, y + b) || ocupadoCalle.has(k2(x + a, y + b))) && r < 6) continue
    bloquear(x, y, 3501, 'buzones'); buzones.push([x, y, 7]); hecho = true
  }
  if (!hecho) console.warn(`buzón «${n}» sin sitio cerca de ${cx},${cy}`)
}
// B2: ninguna puerta de casa a más de ~22 pasos de un buzón: se añaden en la fachada más cercana a las que quedan lejos
{
  const pisa = (x: number, y: number) => { const t = T(x, y, 7); return !!t && t.items.some(i => flags(i.id).bank) && !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
  const distBuzon = () => {
    const d = new Map<string, number>(); const cola: [number, number][] = []
    for (const [x, y, z] of buzones) if (z === 7) for (const [dx, dy] of N8) { const k = k2(x + dx, y + dy); if (pisa(x + dx, y + dy) && !d.has(k)) { d.set(k, 1); cola.push([x + dx, y + dy]) } }
    for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; const v = d.get(k2(x, y))!; if (v > 60) continue; for (const [dx, dy] of N8) { const k = k2(x + dx, y + dy); if (!d.has(k) && pisa(x + dx, y + dy) && !T(x + dx, y + dy, 7)?.houseId) { d.set(k, v + 1); cola.push([x + dx, y + dy]) } } }
    return d
  }
  const intentados = new Set<number>()
  for (let vuelta = 0; vuelta < 30; vuelta++) {
    const d = distBuzon()
    const lejos = casas.filter(c => c.entryZ === 7 && dentro(CAJA_CIUDAD, c.entryX, c.entryY)).map(c => ({ c, v: d.get(k2(c.entryX, c.entryY)) ?? 99 })).filter(o => o.v > 20 && !intentados.has(o.c.id)).sort((a, b) => b.v - a.v)
    if (!lejos.length) break
    intentados.add(lejos[0].c.id)
    const [ex, ey] = [lejos[0].c.entryX, lejos[0].c.entryY]
    let hecho = false
    for (let r = 1; r <= 5 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
      const x = ex + dx, y = ey + dy
      if (!bloqueable(x, y) || !fachada(x, y)) continue
      bloquear(x, y, 3501, 'buzones'); buzones.push([x, y, 7]); hecho = true
    }
  }
}
// U7: papelera pegada a la fachada junto a cada puerta de servicio
for (const p of puertasPublicas) {
  let hecho = false
  for (const [dx, dy] of [[2, 1], [-2, 1], [2, -1], [-2, -1], [1, 2], [-1, 2], [3, 1], [-3, 1]]) { const x = p[0] + dx, y = p[1] + dy; if (!hecho && bloqueable(x, y) && fachada(x, y)) { bloquear(x, y, 2526, 'papeleras'); hecho = true } }
}
for (const [x0, y0] of [...buzones.filter(b => b[2] === 7), ...luces.filter((_, i) => i % 3 === 0).map(([a, b]) => [a, b, 7])]) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0]]) { const x = x0 + dx, y = y0 + dy; if (bloqueable(x, y) && fachada(x, y)) { bloquear(x, y, 2526, 'papeleras'); break } }
// U10: pozos en La Ribera y el Arrabal
for (const [x, y] of [[1452, 1449], [1399, 1455], [1459, 1400]]) for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1]]) { if (bloqueable(x + dx, y + dy)) { try { doodad(x + dx, y + dy, 7, 'water well'); ocupadoCalle.add(k2(x + dx, y + dy)); suma('pozos') } catch { } break } }
// U5: carteles de calle (2012 con texto) en cada cruce de calles con nombre distinto
{
  const hechos = new Set<string>()
  for (const [x, y] of callesCiudad) {
    const n = calleDe.get(k2(x, y)); if (!n) continue
    const otras = new Set(N8.map(([dx, dy]) => calleDe.get(k2(x + dx, y + dy))).filter(v => v && v !== n))
    if (!otras.size) continue
    const clave = [n, ...otras].sort().join('|'); if (hechos.has(clave)) continue
    for (const [dx, dy] of N8) {
      const a = x + dx * 2, b = y + dy * 2
      if (bloqueable(a, b) && fachada(a, b)) { bloquear(a, b, 2012, 'carteles', { text: `${n} · ${[...otras].join(' · ')}` }); hechos.add(clave); break }
    }
  }
}
// U5: letrero junto a la puerta de cada edificio de servicio (templo, talleres, almacenes, coliseo)
for (const pl of planes) for (const pp of pl.plan.puertas) {
  const [x0, y0] = [pl.origen[0] + pp[0], pl.origen[1] + pp[1]]
  const nombre = pl.nombre.replace(/^taller_/, 'Taller de ').replace(/^almacen_\d+/, 'Almacén de la Liga').replace('templo', 'Templo del Último Faro').replace('coliseo', 'Coliseo de Vigilia')
  for (const [dx, dy] of [[2, 1], [-2, 1], [2, -1], [-2, -1], [1, 2], [-1, 2], [1, -2], [-1, -2]]) { const x = x0 + dx, y = y0 + dy; if (bloqueable(x, y) && fachada(x, y)) { bloquear(x, y, 2012, 'carteles', { text: nombre }); break } }
}
// Plaza del Faro (pedido 1-nov): rosa de los vientos de mármol alrededor de la fuente, farolas en el perímetro junto a
// las fachadas y en el borde, bancos de 2 piezas mirando a la fuente, macetas en las esquinas y papeleras
function plazaFaro() {
  const r = PLAZAS[0].r
  const cx = Math.floor((r.x0 + r.x1) / 2), cy = Math.floor((r.y0 + r.y1) / 2)
  for (let y = r.y0 + 1; y < r.y1; y++) for (let x = r.x0 + 1; x < r.x1; x++) {
    if (!calle.has(k2(x, y)) || !soloSuelo(x, y) || ocupadoCalle.has(k2(x, y))) continue
    const d = Math.min(Math.abs(x - cx), Math.abs(x - cx - 1)) + Math.min(Math.abs(y - cy), Math.abs(y - cy - 1)), eje = (x === cx || x === cx + 1) || (y === cy || y === cy + 1)
    if (d <= 2) suelo(x, y, 7, 'black marble floor')
    else if (d === 3 || d === 6 || (eje && d <= 8)) suelo(x, y, 7, 'white marble floor')
  }
  if ([[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => soloSuelo(cx + dx, cy + dy))) { doodad(cx, cy, 7, 'normal fountain - on'); for (const [dx, dy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) ocupadoCalle.add(k2(cx + dx, cy + dy)); suma('fuentes') }
  // farolas en el perímetro (borde de la plaza), una cada ~6
  for (let x = r.x0 + 1; x < r.x1; x += 6) for (const y of [r.y0, r.y1]) if (bloqueable(x, y)) { bloquear(x, y, 2109, 'farolas'); luces.push([x, y]) }
  for (let y = r.y0 + 4; y < r.y1 - 2; y += 6) for (const x of [r.x0, r.x1]) if (bloqueable(x, y)) { bloquear(x, y, 2109, 'farolas'); luces.push([x, y]) }
  // bancos mirando a la fuente: horizontales al N y al S de la rosa, con papelera al lado
  for (const [x, y] of [[cx - 4, cy - 5], [cx + 3, cy - 5], [cx - 4, cy + 5], [cx + 3, cy + 5]]) {
    if (!bloqueable(x, y) || !bloqueable(x + 1, y)) continue
    poner(x, y, 7, 2370); poner(x + 1, y, 7, 2371); ocupadoCalle.add(k2(x, y)); ocupadoCalle.add(k2(x + 1, y)); suma('bancos')
    if (bloqueable(x + 2, y)) bloquear(x + 2, y, 2526, 'papeleras')
  }
  // macetas (palmera y planta) en las cuatro esquinas, por dentro
  for (const [x, y, id] of [[r.x0 + 1, r.y0 + 1, 30620], [r.x1 - 1, r.y0 + 1, 30620], [r.x0 + 1, r.y1 - 1, 30621], [r.x1 - 1, r.y1 - 1, 30621]]) if (bloqueable(x, y)) bloquear(x, y, id, 'macetas')
}
// U6, U7, U10: plazas — fuente 2×2, bancos de 2 piezas en fila farola-banco-papelera, flores en las esquinas
function plaza(r: R, fuente: boolean) {
  const cx = Math.floor((r.x0 + r.x1) / 2) - 1, cy = Math.floor((r.y0 + r.y1) / 2) - 1
  if (fuente && [[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => soloSuelo(cx + dx, cy + dy))) { doodad(cx, cy, 7, 'normal fountain - on'); for (const [dx, dy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) ocupadoCalle.add(k2(cx + dx, cy + dy)); suma('fuentes') }
  const grande = (r.x1 - r.x0 + 1) * (r.y1 - r.y0 + 1) >= 200
  for (const [x, y] of (grande ? [[r.x0 + 2, r.y0 + 1], [r.x1 - 3, r.y0 + 1], [r.x0 + 2, r.y1 - 1], [r.x1 - 3, r.y1 - 1]] : [[r.x0 + 2, r.y1 - 1]])) {
    if (!bloqueable(x, y) || !bloqueable(x + 1, y)) continue
    poner(x, y, 7, 2370); poner(x + 1, y, 7, 2371); ocupadoCalle.add(k2(x, y)); ocupadoCalle.add(k2(x + 1, y)); suma('bancos')
    if (bloqueable(x + 2, y)) bloquear(x + 2, y, 2526, 'papeleras')
  }

}
plazaFaro(); plaza(PLAZAS[2].r, true); plaza(PLAZAS[3].r, true); plaza(PLAZAS[4].r, true); plaza(PLAZAS[5].r, true)
{ const w = [1484, 1346]; if (soloSuelo(w[0], w[1])) { try { doodad(w[0], w[1], 7, 'water well'); ocupadoCalle.add(k2(w[0], w[1])); suma('pozos') } catch { } } }
// Plaza del Mercado (U12): 6 puestos con toldo de colores (3 × 2, en z6 con faldón y postes) y el tablón del mercado
const TABLON_MERCADO: P = [1526, 1428, 7]
{
  const TOLDOS = [['striped marquee red white (horizontal)', 215, 5186], ['striped marquee blue yellow (horizontal)', 217, 5202], ['marquee green (horizontal)', 219, 5227]] as const
  const BORDES: Record<number, Record<string, number>> = {}
  for (const m of leer(path.join(MAT, 'borders/borders.xml')).matchAll(/<border id="(\d+)"[^>]*>(.*?)<\/border>/gs)) {
    if (![215, 217, 219].includes(+m[1])) continue
    BORDES[+m[1]] = {}; for (const b of m[2].matchAll(/<borderitem edge="(\w+)"\s+item="(\d+)"/g)) BORDES[+m[1]][b[1]] = +b[2]
  }
  const GENERO = [[116, 2525], [8550, 9164], [2520, 8771], [2471, 2523], [3605, 2525], [8550, 2520]]
  let n = 0
  for (const [px, py] of [[1517, 1432], [1524, 1432], [1531, 1432], [1517, 1442], [1524, 1442], [1531, 1442]]) {
    const [toldo, borde, poste] = TOLDOS[n % 3]
    if (![0, 1, 2].every(dx => soloSuelo(px + dx, py) && soloSuelo(px + dx, py - 1))) continue
    for (let dx = 0; dx < 3; dx++) { mesa(px + dx, py, 7, 'wooden counter'); ocupadoCalle.add(k2(px + dx, py)) }
    poner(px, py - 1, 7, GENERO[n][0]); poner(px + 2, py - 1, 7, GENERO[n][1]); ocupadoCalle.add(k2(px, py - 1)); ocupadoCalle.add(k2(px + 2, py - 1))
    const A = { x0: px + 1, y0: py, x1: px + 3, y1: py + 1 }
    for (let y = A.y0; y <= A.y1; y++) for (let x = A.x0; x <= A.x1; x++) mut.setTileItems(x, y, 6, [{ id: reg.pickRandomItem(gb(toldo)) }])
    const B = BORDES[borde]
    const pieza = (x: number, y: number, e: string) => { const t = mut.getOrCreateTile(x, y, 6)!; if (B?.[e] && !t.items.some(i => i.id === B[e])) t.items.push({ id: B[e] }) }
    for (let x = A.x0; x <= A.x1; x++) { pieza(x, A.y0 - 1, 's'); pieza(x, A.y1 + 1, 'n') }
    for (let y = A.y0; y <= A.y1; y++) { pieza(A.x0 - 1, y, 'e'); pieza(A.x1 + 1, y, 'w') }
    pieza(A.x0 - 1, A.y0 - 1, 'cse'); pieza(A.x1 + 1, A.y0 - 1, 'csw'); pieza(A.x0 - 1, A.y1 + 1, 'cne'); pieza(A.x1 + 1, A.y1 + 1, 'cnw')
    for (const x of [A.x0, A.x1]) { const t = mut.getOrCreateTile(x, A.y1 + 1, 6)!; if (!t.items.some(i => i.id === poste)) t.items.push({ id: poste }) }
    n++; suma('puestos')
  }
  ocupadoCalle.add(k2(TABLON_MERCADO[0], TABLON_MERCADO[1]))   // lo pone mercado.lua al arrancar
  plaza(rect(1515, 1446, 1537, 1452), true)
}
// U8: barriles y cajas contra la fachada de almacenes, taberna, talleres y el malecón (grupos de 2-4)
{
  const focos: [number, number][] = [[1588, 1438], [1600, 1438], [1560, 1428], [1590, 1428], [1572, 1428], ...[0, 1, 2, 3, 4].map(i => [1431 + i * 10, 1352] as [number, number])]
  for (const [fx, fy] of focos) {
    let n = 0
    for (let r = 0; r <= 3 && n < 3; r++) for (const [dx, dy] of N8.map(([a, b]) => [a * r, b * r])) {
      const x = fx + dx, y = fy + dy
      if (n >= 3 || !bloqueable(x, y) || !fachada(x, y)) continue
      bloquear(x, y, Math.random() < 0.55 ? elegir([2523, 2519, 2520]) : elegir([2471, 2471, 2473]), Math.random() < 0.55 ? 'barriles' : 'cajas'); n++
    }
  }
}
// U9, U11: flores al pie de las fachadas (no delante de puertas) y arbustos en esquinas de manzana
for (const [x, y] of callesCiudad) {
  if (brochaDe(x, y) !== 'grass' || !soloSuelo(x, y) || puertaCerca(x, y, 7, 1) || ocupadoCalle.has(k2(x, y)) || !fachada(x, y)) continue
  const r = Math.random(), bar = barrioDe(x, y)
  const p = bar === 'centro' ? 0.11 : 0.08
  if (r < p) { poner(x, y, 7, elegir([3657, 3654, 3656, 2981, 3655])); suma('flores') }
}
for (const k of libre) {
  const [x, y] = de(k)
  if (!soloSuelo(x, y) || brochaDe(x, y) !== 'grass' || puertaCerca(x, y, 7, 2)) continue
  const junto = N4.filter(([dx, dy]) => esMuroEn(x + dx, y + dy)).length
  const r = Math.random()
  if (junto >= 1 && r < 0.45) { poner(x, y, 7, elegir([3681, 3681, 3682])); suma('arbustos') }
  else if (junto === 0 && r < 0.07) { poner(x, y, 7, elegir([3617, 3619, 3621, 3614])); suma('arboles') }
  else if (r < 0.2) poner(x, y, 7, elegir([6218, 6217, 21935]))
}

// ══ 6 bis. Muebles y muros: el validador de muebles corrige (scripts/validar_muebles.mts) y los muros se enderezan ══
const { revisar } = await import('./validar_muebles.mts')
const { crearRevisor, claseDeMuro, piezaEsperada, sirveComo } = await import('../yatme/src/lib/orientacion.ts')
const { WALL_HORIZONTAL, WALL_VERTICAL, WALL_POLE, WALL_NORTHWEST_DIAGONAL } = await import('../yatme/src/lib/brushes/WallTypes.ts')
const caja26 = cajaCasa.get(26)!
const intocable = (x: number, y: number) => dentro(caja26, x, y, 1) || columnasTemplo.some(([a, b]) => a === x && b === y)
const ctxMuebles = { tiles: map.tiles, reg, flags, tipo: (id: number) => tipoItem.get(id), nombre: (id: number) => nombreItem.get(id) ?? '', esCambioPiso: (id: number) => cambioPiso.has(id), caja: [1366, 1300, 1660, 1495] as [number, number, number, number], zs: [4, 5, 6, 7], noTocar: intocable }
const { afinarCentro } = await import('./afinar_centro_vigilia.mts')
afinarCentro(map)
const { repararDetalles } = await import('./detalles_vigilia.mts')
repararDetalles(map, ctxMuebles)
const arreglosMuebles = revisar(ctxMuebles, true).arreglos
const { pulirMobiliario } = await import('./mobiliario_vigilia.mts')
const mobiliarioOrdenado = pulirMobiliario(map, { ...ctxMuebles, calles: CALLES.map(c => [c.r.x0, c.r.y0, c.r.x1, c.r.y1]), plazas: PLAZAS.map(c => [c.r.x0, c.r.y0, c.r.x1, c.r.y1]) })
for (const [k, n] of Object.entries(mobiliarioOrdenado.cuenta)) suma(k, n as number)
const { orientarCiudad } = await import('./orientacion_vigilia.mts')
orientarCiudad(map, { ...ctxMuebles, calles: CALLES.map(c => [c.r.x0,c.r.y0,c.r.x1,c.r.y1]), plazas: PLAZAS.map(c => [c.r.x0,c.r.y0,c.r.x1,c.r.y1]) })
const pendientesMuebles = revisar(ctxMuebles, false).hallazgos
{
  const { vecinos } = crearRevisor(map, reg, { flags })
  const ALIN: Record<string, number> = { H: WALL_HORIZONTAL, V: WALL_VERTICAL, P: WALL_POLE, C: WALL_NORTHWEST_DIAGONAL }
  let n = 0
  for (const t of map.tiles.values()) {
    if (t.z < 4 || t.z > 7 || t.x < 1366 || t.x > 1660 || t.y < 1300 || t.y > 1495 || intocable(t.x, t.y)) continue
    for (let i = 0; i < t.items.length; i++) {
      const id = t.items[i].id, b = reg.getWallBrushForItem(id)
      if (!b || flags(id).bank || reg.isDoorItem(id)) continue
      const c = claseDeMuro(b, id), e = piezaEsperada(vecinos(b, t.x, t.y, t.z))
      if (!c || !e || c === e || sirveComo(b, id, e)) continue
      const nodo = b.wallItems[ALIN[e]]; const nuevo = nodo?.items.find((w: any) => w.chance > 0)?.id ?? nodo?.items[0]?.id
      if (nuevo) { t.items[i] = { ...t.items[i], id: nuevo }; n++ }
    }
  }
  suma('muros_enderezados', n)
}
for (const [k, v] of Object.entries(arreglosMuebles)) suma(`mueble_${k}`, v)
if (pendientesMuebles.length) console.log(`muebles que quedan mal (casa 26, que no se toca): ${pendientesMuebles.length}`)

// ══ 7. Zonas, pueblo, PZ ══════════════════════════════════════════════════════════════════════════════════════════
const zonasUsadas: { id: number; name: string }[] = []
const zona = (id: number, name: string, pts: P[]) => { if (!zonasUsadas.some(z => z.id === id)) zonasUsadas.push({ id, name }); for (const [x, y, z] of pts) if (T(x, y, z)) mut.addTileZone(x, y, z, id) }
const z7 = (f: (x: number, y: number) => boolean) => [...map.tiles.values()].filter(t => t.z === 7 && f(t.x, t.y)).map(t => [t.x, t.y, 7] as P)
zona(40, 'Ciudad de Vigilia', z7((x, y) => enObra(x, y)))
zona(1, 'Templo del Ultimo Faro', celdas(TEMPLO_R).map(([x, y]) => [x, y, 7] as P))
zona(9, 'Plaza del Faro', celdas(PLAZAS[0].r).map(([x, y]) => [x, y, 7] as P))
zona(50, 'Mercado de Vigilia', celdas(PLAZAS[1].r).map(([x, y]) => [x, y, 7] as P))
zona(51, 'Barrio de los Oficios', z7(OBRA.oficios))
zona(52, 'Coliseo de Vigilia', z7(OBRA.coliseo))
zona(53, 'Arrabal del Molino', z7(OBRA.arrabal))
for (const [x, y] of celdas(TEMPLO_R)) ponerPZ(x, y, 7)
for (const [x, y] of celdas(PLAZAS[0].r)) ponerPZ(x, y, 7)
const pueblo = map.towns.find((t: any) => t.id === 1)
if (!pueblo) throw new Error('sin pueblo 1')
Object.assign(pueblo, { templeX: TEMPLO_PUEBLO[0], templeY: TEMPLO_PUEBLO[1], templeZ: TEMPLO_PUEBLO[2] })
mut.commitBatch()

// ══ 8. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const saltos = new Map<string, P>()
for (const e of [...(construccion.escaleras ?? []), ...escaleras]) { saltos.set(e.sube.join(','), e.llega); saltos.set(e.baja.join(','), e.vuelve) }
for (const [a, b] of construccion.vigilia2?.saltos ?? []) saltos.set(a.join(','), b)
const usables = new Set(REJILLAS.flatMap(([x, y]) => [`${x},${y},7`, `${x},${y},8`]))
const padre = new Map<string, string>()
function alcanzables(desde: P) {
  const visto = new Set<string>([desde.join(',')]); const cola: P[] = [desde]
  const pasos = new Map<string, number>([[desde.join(','), 0]])
  padre.clear()
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = `${x},${y},${z}`
    const s = saltos.get(k)
    const vecinos = (s ? [s] : N8.map(([dx, dy]) => [x + dx, y + dy, z])) as P[]
    for (const v of vecinos) {
      const kv = v.join(','); if (visto.has(kv)) continue
      if (!transitable(...v) && !saltos.has(kv) && !usables.has(kv)) continue
      visto.add(kv); pasos.set(kv, pasos.get(k)! + 1); padre.set(kv, k); cola.push(v)
    }
  }
  return { visto, pasos }
}
const { visto: alcanza, pasos } = alcanzables(TEMPLO_PUEBLO)
const fallos: string[] = []
const llega = (p: P, ady = false) => ady ? N8.some(([dx, dy]) => alcanza.has(`${p[0] + dx},${p[1] + dy},${p[2]}`)) : alcanza.has(p.join(','))
const pasosA = (p: P, ady = true) => { let m = pasos.get(p.join(',')) ?? 1e9; if (ady) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) m = Math.min(m, (pasos.get(`${p[0] + dx},${p[1] + dy},${p[2]}`) ?? 1e9) + Math.max(Math.abs(dx), Math.abs(dy))); return m }
for (const o of objetivos) if (!llega(o.pos, true)) fallos.push(`${o.nombre} inalcanzable (${o.pos})`)
for (const c of casas) if (c.entryX >= 1360 && c.entryX <= 1660 && c.entryY >= 1300 && c.entryY <= 1495 && !llega([c.entryX, c.entryY, c.entryZ])) fallos.push(`casa ${c.id} «${c.name}»: entrada inalcanzable (${c.entryX},${c.entryY},${c.entryZ})`)
for (const [que, ps] of Object.entries(anclas)) for (const p of ps) if (!/locker|centro_arena|palco|antesala/.test(que) && !llega(p, true)) fallos.push(`ancla ${que} inalcanzable (${p})`)
for (const b of buzones) if (!llega(b, true)) fallos.push(`buzón ${b} inalcanzable`)
const FIJOS: Record<string, P> = {
  depot: [1530, 1413, 7], banco_oren: [1534, 1406, 7], brann: [1570, 1416, 7], maren: [1578, 1416, 7], portal_expedicion: [1552, 1432, 7],
  portal_cripta: [1556, 1432, 7], sala_prueba: [1560, 1432, 7], portal_mesetas: [1564, 1432, 7], anselmo: [1606, 1467, 7], muelle_faro: [1612, 1468, 7],
  poste_juncobruma: [1522, 1478, 7], poste_salmuera: [1524, 1479, 7], tablon_misiones: [1510, 1417, 7], tablon_mercado: TABLON_MERCADO,
  registrador: [1575, 1372, 6], cloaca: [1490, 1387, 8], rejilla_1: [1490, 1386, 7], rejilla_2: [1479, 1432, 7], rejilla_3: [1513, 1430, 7], aldea_aldo: [1390, 1387, 7], paso_norte: [1492, 1330, 7], casa_26: [1510, 1435, 7],
}
const llega2 = (p: P) => { for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (alcanza.has(`${p[0] + dx},${p[1] + dy},${p[2]}`)) return true; return false }
for (const [n, p] of Object.entries(FIJOS)) if (!llega2(p)) fallos.push(`${n} inalcanzable (${p})`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente en ${t.x},${t.y},${t.z}`)
// el kit valida cada plan antes de nada
for (const p of planes) { const v = KIT.validarPlan(p.plan); for (const e of v.errores) fallos.push(`[kit ${p.nombre}] ${e}`) }
let resumenCasas = ''
{
  const v = reglas.validarCasas({ tiles: map.tiles, casas: casas as any, pueblos: map.towns, objetos: oraculoCasas, meta: null, objetosDeTodoElMapa: false })
  const cuenta: Record<string, number> = {}
  for (const p of v.problemas) cuenta[`${p.severidad} ${p.codigo}`] = (cuenta[`${p.severidad} ${p.codigo}`] ?? 0) + 1
  resumenCasas = `reglas de casas: ${v.resumen.errores} errores, ${v.resumen.avisos} avisos ${JSON.stringify(cuenta)}`
  for (const p of v.problemas) if (p.severidad === 'error') fallos.push(`[casas] ${p.codigo}: ${p.mensaje} ${p.posiciones.slice(0, 3).map((q: any) => `${q.x},${q.y},${q.z}`).join(' ')}`)
}
// casa 26 intacta: mismas casillas que antes, mismo id, misma entrada
{
  const viejo = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
  const r = cajaCasa.get(26)!
  for (let z = 4; z <= 8; z++) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) {
    const a = viejo.tiles.get(tileKey(x, y, z)), b = T(x, y, z)
    if (JSON.stringify(a?.items ?? null) !== JSON.stringify(b?.items ?? null) || (a?.houseId ?? 0) !== (b?.houseId ?? 0)) fallos.push(`casa 26 cambió en ${x},${y},${z}`)
  }
}
const medidas: Record<string, number> = {}
for (const [n, p] of Object.entries({ ...FIJOS, ...Object.fromEntries(Object.entries(anclas).filter(([k]) => /npc:|estacion|maestro/.test(k)).map(([k, v]) => [k, v[0]])) })) medidas[n] = pasosA(p as P)
console.log('cifras', JSON.stringify(cifras))
console.log('pasos desde el templo', JSON.stringify(medidas))
console.log(resumenCasas)
if (LOTES_INVALIDOS.length) console.log(`lotes descartados (Regla 14): ${LOTES_INVALIDOS.length}`)
console.log(`alcanzables: ${alcanza.size}; casas: ${casas.length} (${casasNuevas.length} nuevas); buzones: ${buzones.length}; fallos: ${fallos.length}`)
if (fallos.length) { console.error(fallos.slice(0, 80).join('\n')); if (!process.argv.includes('--vista')) process.exit(1) }

// ══ 9. Escribir (solo en --salida) ════════════════════════════════════════════════════════════════════════════════
// Rutas para la prueba en el juego (sonda vigilia_barrios_qa.lua): del templo a cada objetivo, un punto cada 15 pasos
// del mismo piso (y en cada cambio de piso), para que el buscador de caminos de Canary lo recorra tramo a tramo.
const rutas: Record<string, P[]> = {}
const ruta = (nombre: string, p: P) => {
  let fin: string | undefined
  for (let r = 0; r <= 2 && !fin; r++) for (let dy = -r; dy <= r && !fin; dy++) for (let dx = -r; dx <= r && !fin; dx++) { const k = `${p[0] + dx},${p[1] + dy},${p[2]}`; if (alcanza.has(k)) fin = k }
  if (!fin) return
  const camino: string[] = []; for (let k: string | undefined = fin; k; k = padre.get(k)) camino.push(k)
  camino.reverse()
  const pts: P[] = []; let ultimo = -99
  const esPuerta = (k: string | undefined) => !!k && !!T(...(k.split(',').map(Number) as P))?.items.some(it => tipoItem.get(it.id) === 'door')
  camino.forEach((k, i) => { const q = k.split(',').map(Number) as P; const prev = i > 0 ? camino[i - 1].split(',').map(Number) : q
    // las puertas (cerradas: el jugador las abre) cortan el tramo: el buscador de caminos de Canary no las cruza
    if (i === 0 || i === camino.length - 1 || i - ultimo >= 12 || prev[2] !== q[2] || (i + 1 < camino.length && camino[i + 1].split(',').map(Number)[2] !== q[2]) || esPuerta(k) || esPuerta(camino[i + 1]) || esPuerta(camino[i - 1])) { pts.push(q); ultimo = i } })
  rutas[nombre] = pts
}
for (const [n, p] of Object.entries(FIJOS)) ruta(n, p)
for (const [n, ps] of Object.entries(anclas)) if (/npc:|estacion/.test(n)) ruta(n, ps[0])
buzones.forEach((b, i) => ruta(`buzon ${i + 1} (${b})`, b))
for (const c of casas) if (dentro(rect(1360, 1300, 1660, 1495), c.entryX, c.entryY)) ruta(`casa ${c.id}`, [c.entryX, c.entryY, c.entryZ])
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [BARRIOS]: centro amurallado, mercado, oficios, coliseo, arrabal, casas nobles (tools/map-editor/scripts/generar_vigilia_barrios.mts)']
map.description = map.rawDescriptions.join('')
fs.mkdirSync(SALIDA, { recursive: true })
fs.writeFileSync(path.join(SALIDA, 'vigilia.otbm'), await serializeOtbm(map))
casas.sort((a, b) => a.id - b.id)
fs.writeFileSync(path.join(SALIDA, 'vigilia-house.xml'), serializeHousesXml(casas as any))
const zonasViejas = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
const enUso = new Set<number>(); for (const t of map.tiles.values()) for (const z of t.zones ?? []) enUso.add(z)
fs.writeFileSync(path.join(SALIDA, 'vigilia-zones.xml'), serializeZonesXml([...zonasViejas.filter((z: any) => enUso.has(z.id) && !zonasUsadas.some(u => u.id === z.id)), ...zonasUsadas].sort((a: any, c: any) => a.id - c.id)))
for (const f of ['vigilia-monster.xml', 'vigilia-npc.xml', 'vigilia-interiores.json', 'espinazo-sitios.json', 'reservas.json']) if (fs.existsSync(path.join(DIR, f))) fs.copyFileSync(path.join(DIR, f), path.join(SALIDA, f))
fs.writeFileSync(path.join(SALIDA, 'construccion.json'), JSON.stringify({ ...construccion, escaleras: [...(construccion.escaleras ?? []), ...escaleras], barrios: { cifras, medidas, casas: casasNuevas } }, null, 1))
fs.writeFileSync(path.join(SALIDA, 'rutas_qa.json'), JSON.stringify(rutas))
fs.writeFileSync(path.join(SALIDA, 'anclas.json'), JSON.stringify({ arreglos_muebles: arreglosMuebles, templo: TEMPLO_PUEBLO, anclas, buzones, tablon_mercado: TABLON_MERCADO, casas_nuevas: casasNuevas, casas_quitadas: [...SE_VAN], medidas, cifras }, null, 1))
console.log(`escrito en ${SALIDA}`)
