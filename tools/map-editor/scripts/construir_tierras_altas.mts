// Vigilia TIERRAS ALTAS: el área de nivel 10-20 al norte («Paso del Norte y Tierras Altas»). Plano v1 aprobado el
// 22-oct (vault OT-MMO/mapas/capturas/tierras-altas-plano-v1.png): tierras altas frías, el paso se abre con una
// misión y un campamento fortificado (Fuerte Brasa). Reglas: vault OT-MMO/mapas/reglas-ciudades-cuevas.md.
// Se aplica UNA vez sobre el mapa con [VIGILIA2] (marca «[TIERRASALTAS]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_tierras_altas.mts [--mapa RUTA.otbm] [--seco]
//
// Qué hace:
//   1. Paso del Norte (isla): el derrumbe de 1491,1327 se abre por el centro y queda una franja de escombros con
//      acción 45201 (server/scripts/paso_norte.lua deja pasar solo a quien hizo la misión). Detrás, una cresta de
//      montaña cierra el paso: rampa a la Cornisa (piso 6) sobre el monte y rampa de bajada a la Lengua de Roca, que
//      cruza el estrecho hasta las Tierras Altas. La cresta y la lengua solo se tocan por la cornisa, así que sin la
//      franja del derrumbe no se llega (el BFS lo comprueba con la franja cerrada).
//   2. Tierras Altas (piso 7): Fuerte Brasa (empalizada, posada, capitana, herrería, provisiones, tablón, hoguera y
//      4 cabañas), Pinar Blanco con la Cabaña del trampero, Desfiladero de los Colmillos (4 campamentos orcos),
//      Cumbres de Escarcha (nieve, trolls y la guarida de Garra Blanca) y el Campamento minero.
//   3. Mina de Hondahierro: pisos 8-10, salas unidas por túneles de 3, dos escaleras entre cada par de pisos; en el
//      fondo, el Salón del Rompehielos con la reserva del portal al dungeon de Gorruk.
//   4. Dungeon de Gorruk: 4 copias en el piso 10, lejos de todo (server/scripts/gorruk/gorruk.lua las administra).
// Escribe vigilia-monster.xml (AÑADE los spawns), las zonas 50-56 y la sección «tierras_altas» de construccion.json.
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
const { parseZonesXml, serializeZonesXml } = await import('../yatme/src/lib/sidecars.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 1732050
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (como construir_bosque.mts) ─────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>()
const cambioPiso = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const attr = (k: string) => [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === k)?.getAttribute('value')
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  const t = attr('type'), fc = attr('floorchange')
  for (const i of ids) { if (t) tipoItem.set(i, t); if (fc) cambioPiso.set(i, fc) }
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
const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some(d => d.includes('[VIGILIA2]'))) { console.error(`${MAPA} no tiene [VIGILIA2]`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[TIERRASALTAS]'))) { console.error(`${MAPA} ya tiene las Tierras Altas. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia TIERRAS ALTAS')

type P = [number, number, number]
type R = { x0: number; y0: number; x1: number; y1: number }
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const k2 = (x: number, y: number) => `${x},${y}`
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const de = (s: string) => s.split(',').map(Number) as [number, number]
const rect = (x0: number, y0: number, x1: number, y1: number): R => ({ x0, y0, x1, y1 })
const celdas = (r: R) => { const o: [number, number][] = []; for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) o.push([x, y]); return o }
const perimetro = (r: R) => { const o: [number, number][] = []; for (let x = r.x0; x <= r.x1; x++) { o.push([x, r.y0]); o.push([x, r.y1]) } for (let y = r.y0 + 1; y < r.y1; y++) { o.push([r.x0, y]); o.push([r.x1, y]) } return o }
const interiorDe = (r: R) => rect(r.x0 + 1, r.y0 + 1, r.x1 - 1, r.y1 - 1)
const dentroR = (r: R, x: number, y: number, m = 0) => x >= r.x0 - m && x <= r.x1 + m && y >= r.y0 - m && y <= r.y1 + m
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const pared = (x: number, y: number, z: number, n: string) => mut.paintWall(x, y, z, wb(n))
const doodad = (x: number, y: number, z: number, n: string) => mut.paintDoodad(x, y, z, db(n))
function puerta(x: number, y: number, z: number) {
  mut.paintDoor(x, y, z, 2)
  const t = T(x, y, z)!
  const it = t.items.findIndex(i => tipoItem.get(i.id) === 'door')
  if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
  t.items[it] = { id: cerrada.get(t.items[it].id) ?? t.items[it].id }
}
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => k2(x, y)))
  for (const [x, y] of perimetro(r)) if (!h.has(k2(x, y))) pared(x, y, z, n)
}
const piso = (r: R, z: number, n: string) => { for (const [x, y] of celdas(r)) suelo(x, y, z, n) }
function tejadoMadera(r: R, z: number) {   // a dos aguas, cumbrera a lo largo del lado largo (como rehacer_vigilia.mts)
  const w = r.x1 - r.x0 + 1, h = r.y1 - r.y0 + 1
  if (w >= h) {
    const c0 = r.y0 + Math.floor((h - 1) / 2), c1 = r.y0 + Math.floor(h / 2)
    for (const [x, y] of celdas(r)) suelo(x, y, z, `wooden roof, ${y < c0 ? 'up' : y > c1 ? 'down' : 'horizontal'}`)
  } else {
    const c0 = r.x0 + Math.floor((w - 1) / 2), c1 = r.x0 + Math.floor(w / 2)
    for (const [x, y] of celdas(r)) suelo(x, y, z, `wooden roof, ${x < c0 ? 'left' : x > c1 ? 'right' : 'vertical'}`)
  }
}
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const cartel = (x: number, y: number, texto: string) => poner(x, y, 7, 2012, { text: texto })
function catmull(pts: [number, number][], paso = 0.25): [number, number][] {
  const o: [number, number][] = []
  for (let i = 0; i < pts.length - 1; i++) {
    const p0 = pts[Math.max(0, i - 1)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[Math.min(pts.length - 1, i + 2)]
    for (let t = 0; t < 1; t += paso / Math.max(1, Math.hypot(p2[0] - p1[0], p2[1] - p1[1]) / 4)) {
      const t2 = t * t, t3 = t2 * t
      o.push([0, 1].map(j => 0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3)) as [number, number])
    }
  }
  o.push(pts[pts.length - 1])
  return o
}
const franja = (pts: [number, number][], radio: number) => {
  const s = new Set<string>(); const r = Math.ceil(radio)
  for (const [px, py] of catmull(pts)) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
    const x = Math.round(px + dx), y = Math.round(py + dy)
    if (Math.hypot(x - px, y - py) <= radio) s.add(k2(x, y))
  }
  return s
}
const blob = (cx: number, cy: number, rx: number, ry: number, k: number) => (x: number, y: number) => {
  const t = Math.atan2(y - cy, x - cx)
  return Math.hypot((x - cx) / rx, (y - cy) / ry) < 1 + 0.06 * Math.sin(3 * t + k) + 0.04 * Math.sin(7 * t + 2 * k) + 0.02 * Math.sin(13 * t)
}
if (cambioPiso.get(1956) !== 'north' || cambioPiso.get(1954) !== 'south' || cambioPiso.get(469) !== 'down' || cambioPiso.get(485) !== 'down')
  throw new Error('floorchange inesperado en 1956/1954/469/485')

const saltos = new Map<string, P>()   // para el BFS: casilla que cambia de piso → dónde deja
const reservado = new Set<string>()   // «x,y,z» donde no va vegetación ni spawn (caminos, puertas, NPC, nodos)
const reservar = (x: number, y: number, z = 7, r = 0) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(x + dx, y + dy, z)) }
const noPlantar = new Set<string>()   // «x,y» del piso 7 sin vegetación (campamentos, guarida), pero con spawns y nodos

// ══ 1. Paso del Norte (isla) ══════════════════════════════════════════════════════════════════════════════════
const AID_PASO = 45201
const PASO_X = [1491, 1492, 1493]                 // ancho de la cornisa y de la lengua
const FRANJA_PASO: P[] = [1491, 1492, 1493, 1494].map(x => [x, 1327, 7] as P)
const RAMPA_SUR = 1324, RAMPA_NORTE = 1296, LENGUA_Y0 = 1263
const tierraIsla = (x: number, y: number) => { const b = brochaDe(x, y); return !!b && (b.startsWith('grass') || b === 'dirt' || b === 'sand') }
const enPasillo = (x: number, y: number) => PASO_X.includes(x) && y >= RAMPA_SUR && y <= 1326
const enCresta = (x: number, y: number) => x >= 1477 && x <= 1498 && y >= 1284 && y <= 1326 &&
  (((x - 1488) / 11) ** 2 + ((y - 1308) / 19) ** 2 <= 1 || y <= 1297 || y >= 1321)
{
  for (let y = 1284; y <= 1326; y++) for (let x = 1477; x <= 1498; x++) {
    if (!enCresta(x, y) || enPasillo(x, y)) continue
    const t = T(x, y, 7)
    if (t && (t.houseId)) continue
    if (tierraIsla(x, y)) { suelo(x, y, 7, 'mountain'); suma('cresta_z7') }
  }
  // el derrumbe: fuera la roca del centro (1492-1493 × 1327-1328); la franja de escombros es la «puerta»
  for (const [x, y] of [[1492, 1327], [1493, 1327], [1492, 1328], [1493, 1328]]) { const t = T(x, y, 7); if (t) t.items = t.items.filter(i => i.id < 1783 || i.id > 1790) }
  for (const [x, y] of FRANJA_PASO) {
    const t = T(x, y, 7); if (!t || !t.items.some(i => flags(i.id).bank)) throw new Error(`franja del paso sin suelo en ${x},${y}`)
    t.items = t.items.filter(i => flags(i.id).bank || reg.borderItemIds.has(i.id))
    poner(x, y, 7, elegir([6475, 6480, 6487]), { actionId: AID_PASO }); reservar(x, y)
  }
  for (const [x, y] of [[1491, 1328], [1492, 1328], [1493, 1328], [1494, 1328]]) reservar(x, y)
  // pasillo de la cresta hasta la rampa (con montaña a los lados) y la rampa que sube a la cornisa
  for (let y = 1325; y <= 1326; y++) { for (const x of PASO_X) { suelo(x, y, 7, 'dirt mountain ground'); reservar(x, y) } for (const x of [1490, 1494]) suelo(x, y, 7, 'mountain') }
  for (const x of PASO_X) {
    suelo(x, RAMPA_SUR, 7, 'dirt mountain ground'); suelo(x, RAMPA_NORTE, 7, 'dirt mountain ground'); suelo(x, RAMPA_NORTE - 1, 7, 'dirt mountain ground')
    sueloId(x, RAMPA_SUR, 6, 469); sueloId(x, RAMPA_NORTE, 6, 469)
    saltos.set(k3(x, RAMPA_SUR, 7), [x, RAMPA_SUR - 1, 6]); saltos.set(k3(x, RAMPA_SUR, 6), [x, RAMPA_SUR + 1, 7])
    saltos.set(k3(x, RAMPA_NORTE, 7), [x, RAMPA_NORTE + 1, 6]); saltos.set(k3(x, RAMPA_NORTE, 6), [x, RAMPA_NORTE - 1, 7])
  }
  // Cornisa (piso 6): 3 casillas de roca con montaña a los lados, sobre la cresta
  for (let y = RAMPA_NORTE + 1; y <= RAMPA_SUR - 1; y++) for (const x of PASO_X) { suelo(x, y, 6, 'dirt mountain ground'); reservar(x, y, 6) }
  for (let y = RAMPA_NORTE; y <= RAMPA_SUR; y++) for (const x of [1490, 1494]) suelo(x, y, 6, 'mountain')
  // Lengua de Roca sobre el estrecho
  for (let y = LENGUA_Y0; y <= RAMPA_NORTE - 2; y++) { for (const x of PASO_X) { suelo(x, y, 7, 'dirt mountain ground'); reservar(x, y) } for (const x of [1490, 1494]) suelo(x, y, 7, 'mountain') }
  for (const x of [1490, 1494]) for (let y = RAMPA_NORTE - 1; y <= RAMPA_NORTE + 2; y++) suelo(x, y, 7, 'mountain')   // sin mar en diagonal: su borde no se pisa
  suma('cornisa_z6', (RAMPA_SUR - RAMPA_NORTE - 1) * 3); suma('lengua', (RAMPA_NORTE - 1 - LENGUA_Y0) * 3)
}

// ══ 2. Tierras Altas (piso 7): forma, suelos, montañas, caminos ════════════════════════════════════════════════
const CAJA = rect(1330, 1040, 1680, 1262)
const enAlto = (x: number, y: number) => (y <= 1262 && (blob(1500, 1165, 150, 92, 0.4)(x, y) || blob(1405, 1120, 62, 62, 1.7)(x, y) || blob(1610, 1185, 52, 62, 2.9)(x, y)))
  || (x >= 1484 && x <= 1500 && y >= 1246 && y <= 1262)
const lineaNieve = (x: number) => 1146 + 6 * Math.sin(x / 17) + 4 * Math.sin(x / 7)
const nieva = (x: number, y: number) => y < lineaNieve(x) || (y < lineaNieve(x) + 14 && Math.random() < (lineaNieve(x) + 14 - y) / 14 * 0.7)
const MONTE_NORTE = [blob(1548, 1090, 52, 14, 0.2), blob(1470, 1083, 32, 11, 1.1)]
const MONTE_ESTE = blob(1648, 1150, 14, 46, 0.7)
const COLINA_MINA = blob(1614, 1186, 11, 9, 2.1)
const PICOS = [blob(1384, 1082, 12, 8, 0.5), blob(1428, 1070, 10, 6, 1.9), blob(1362, 1110, 8, 10, 2.4)]
const CANON: [number, number][] = [[1510, 1200], [1516, 1178], [1524, 1152], [1530, 1128], [1536, 1108]]
const sueloCanon = franja(CANON, 6.5), paredCanon = franja(CANON, 10)
const FUERTE = rect(1478, 1212, 1512, 1240)
const PUERTAS_FUERTE = { sur: [1494, 1495, 1496].map(x => [x, 1240]), norte: [1494, 1495, 1496].map(x => [x, 1212]), oeste: [1225, 1226, 1227].map(y => [1478, y]), este: [1225, 1226, 1227].map(y => [1512, y]) } as Record<string, [number, number][]>
const CAMINOS_ALTO: { nombre: string; pts: [number, number][]; radio: number }[] = [
  { nombre: 'Senda del Paso', radio: 1.3, pts: [[1492, 1262], [1493, 1252], [1495, 1241]] },
  { nombre: 'Senda del Desfiladero', radio: 1.3, pts: [[1495, 1212], [1499, 1205], [1508, 1199], [1513, 1188]] },
  { nombre: 'Senda del Trampero', radio: 1.1, pts: [[1478, 1226], [1464, 1221], [1448, 1213], [1436, 1203], [1430, 1196]] },
  { nombre: 'Senda de la Mina', radio: 1.3, pts: [[1512, 1226], [1530, 1224], [1548, 1217], [1562, 1200], [1580, 1197], [1598, 1198], [1606, 1198]] },
]
const caminosAlto = new Set<string>()
for (const c of CAMINOS_ALTO) for (const k of franja(c.pts, c.radio)) caminosAlto.add(k)
const BOCA_MINA: P = [1606, 1195, 7]
const CABANA_TRAMPERO = rect(1420, 1191, 1427, 1196)
const CAMPO_MINA = { cx: 1562, cy: 1189, r: 7 }
const GUARIDA = { cx: 1400, cy: 1100, r: 6 }
const CAMPOS_ORCOS: [number, number][] = [[1514, 1180], [1522, 1156], [1529, 1132], [1535, 1112]]

const alto = new Set<string>()   // casillas de tierra nueva del piso 7
for (let y = CAJA.y0; y <= CAJA.y1; y++) for (let x = CAJA.x0; x <= CAJA.x1; x++) {
  if (!enAlto(x, y)) continue
  const t = T(x, y, 7)
  if (t && brochaDe(x, y) !== 'sea') throw new Error(`(${x},${y},7) ya tenía tierra`)
  alto.add(k2(x, y))
}
const plano = new Map<string, string>()
const esBorde = (x: number, y: number) => N8.some(([dx, dy]) => !alto.has(k2(x + dx, y + dy)))
for (const k of alto) {
  const [x, y] = de(k)
  let s = nieva(x, y) ? 'snow' : 'grass'
  if (MONTE_NORTE.some(f => f(x, y)) || PICOS.some(f => f(x, y))) s = 'snowy mountain'
  else if (MONTE_ESTE(x, y) || COLINA_MINA(x, y)) s = 'mountain'
  else if (sueloCanon.has(k) && y < 1196) s = nieva(x, y) ? 'snow' : 'dirt mountain ground'
  else if (paredCanon.has(k) && y < 1190) s = 'mountain'
  else if (esBorde(x, y) && y > 1150) s = 'sand'
  plano.set(k, s)
}
for (const k of caminosAlto) if (alto.has(k) && !['mountain', 'snowy mountain'].includes(plano.get(k)!)) { plano.set(k, 'dirt'); const [x, y] = de(k); reservar(x, y) }
// fuerte: tierra pisada; campamento minero y guarida: despejados; boca de la mina tallada en la colina
for (const [x, y] of celdas(FUERTE)) if (alto.has(k2(x, y))) plano.set(k2(x, y), Math.random() < 0.85 ? 'dirt' : 'grass')
for (let y = CAMPO_MINA.cy - CAMPO_MINA.r; y <= CAMPO_MINA.cy + CAMPO_MINA.r; y++) for (let x = CAMPO_MINA.cx - CAMPO_MINA.r; x <= CAMPO_MINA.cx + CAMPO_MINA.r; x++)
  if (Math.hypot(x - CAMPO_MINA.cx, y - CAMPO_MINA.cy) <= CAMPO_MINA.r && alto.has(k2(x, y))) plano.set(k2(x, y), Math.random() < 0.7 ? 'dirt' : 'grass')
for (let y = GUARIDA.cy - GUARIDA.r; y <= GUARIDA.cy + GUARIDA.r; y++) for (let x = GUARIDA.cx - GUARIDA.r; x <= GUARIDA.cx + GUARIDA.r; x++)
  if (Math.hypot(x - GUARIDA.cx, y - GUARIDA.cy) <= GUARIDA.r && alto.has(k2(x, y))) plano.set(k2(x, y), 'snow')
for (let y = BOCA_MINA[1] - 1; y <= BOCA_MINA[1] + 3; y++) for (let x = BOCA_MINA[0] - 1; x <= BOCA_MINA[0] + 1; x++) plano.set(k2(x, y), 'dirt')
for (let y = BOCA_MINA[1] - 4; y <= BOCA_MINA[1] - 2; y++) plano.set(k2(BOCA_MINA[0], y), 'mountain')
for (const [x, y] of celdas(CABANA_TRAMPERO)) plano.set(k2(x, y), 'grass')
for (const [cx, cy] of CAMPOS_ORCOS) for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) if (Math.hypot(dx, dy) <= 4.5 && alto.has(k2(cx + dx, cy + dy))) plano.set(k2(cx + dx, cy + dy), 'dirt mountain ground')
for (const [k, s] of plano) { const [x, y] = de(k); suelo(x, y, 7, s) }
// mar alrededor (3 casillas) para que la costa tenga borde; combinar_mundo.py rellena el resto
for (let y = CAJA.y0 - 4; y <= CAJA.y1 + 4; y++) for (let x = CAJA.x0 - 4; x <= CAJA.x1 + 4; x++) {
  if (alto.has(k2(x, y)) || T(x, y, 7)) continue
  let cerca = false
  for (let dy = -3; dy <= 3 && !cerca; dy++) for (let dx = -3; dx <= 3 && !cerca; dx++) if (alto.has(k2(x + dx, y + dy))) cerca = true
  if (cerca) suelo(x, y, 7, 'sea')
}
for (let y = LENGUA_Y0; y <= RAMPA_NORTE; y++) for (let x = 1486; x <= 1498; x++) if (!T(x, y, 7)) suelo(x, y, 7, 'sea')
suma('casillas_tierras_altas_z7', alto.size)

// ══ 3. Mina de Hondahierro (pisos 8-10) ════════════════════════════════════════════════════════════════════════
type Sala = { nombre: string; c: [number, number]; r: number }
const MINA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [
      { nombre: 'boca', c: [1606, 1190], r: 4.5 }, { nombre: 'galería de las vagonetas', c: [1592, 1170], r: 6 },
      { nombre: 'cruce', c: [1622, 1172], r: 6 }, { nombre: 'sala de los picos', c: [1640, 1200], r: 7.5 },
      { nombre: 'almacén', c: [1602, 1214], r: 5.5 }, { nombre: 'filón', c: [1626, 1226], r: 6 }, { nombre: 'pozo viejo', c: [1656, 1178], r: 5 },
    ],
    tuneles: [
      [[1606, 1190], [1598, 1180], [1592, 1170]], [[1606, 1190], [1614, 1180], [1622, 1172]], [[1622, 1172], [1632, 1186], [1640, 1200]],
      [[1606, 1190], [1604, 1202], [1602, 1214]], [[1602, 1214], [1614, 1222], [1626, 1226]], [[1626, 1226], [1634, 1214], [1640, 1200]],
      [[1622, 1172], [1640, 1174], [1656, 1178]],
    ],
  },
  9: {
    salas: [
      { nombre: 'bajada del filón', c: [1646, 1200], r: 6 }, { nombre: 'galería inundada', c: [1594, 1168], r: 6 },
      { nombre: 'gran caverna', c: [1620, 1150], r: 7.5 }, { nombre: 'veta de hierro', c: [1662, 1160], r: 5.5 },
      { nombre: 'nido de escarabajos', c: [1624, 1186], r: 6 }, { nombre: 'derrumbe', c: [1600, 1136], r: 5 },
    ],
    tuneles: [
      [[1646, 1200], [1636, 1192], [1624, 1186]], [[1624, 1186], [1610, 1176], [1594, 1168]], [[1624, 1186], [1622, 1168], [1620, 1150]],
      [[1594, 1168], [1596, 1150], [1600, 1136]], [[1600, 1136], [1610, 1142], [1620, 1150]], [[1620, 1150], [1642, 1154], [1662, 1160]],
      [[1662, 1160], [1656, 1180], [1646, 1200]],
    ],
  },
  10: {
    salas: [
      { nombre: 'pozo', c: [1620, 1150], r: 6 }, { nombre: 'fragua orca', c: [1662, 1160], r: 5.5 },
      { nombre: 'salón del Rompehielos', c: [1640, 1128], r: 8.5 }, { nombre: 'celdas', c: [1604, 1126], r: 5 },
      { nombre: 'cuarteles', c: [1650, 1182], r: 6 }, { nombre: 'osario', c: [1680, 1140], r: 5 },
    ],
    tuneles: [
      [[1620, 1150], [1630, 1138], [1640, 1128]], [[1662, 1160], [1652, 1144], [1640, 1128]], [[1620, 1150], [1636, 1168], [1650, 1182]],
      [[1650, 1182], [1658, 1172], [1662, 1160]], [[1640, 1128], [1622, 1124], [1604, 1126]], [[1662, 1160], [1672, 1150], [1680, 1140]],
    ],
  },
}
// Escaleras entre pisos: 485 en (x,y,z) baja a (x,y-1,z+1); la rampa 1954 en (x,y,z+1) sube a (x,y+1,z)
const ENLACES: [number, number, number][] = [[1645, 1203, 8], [1593, 1172, 8], [1620, 1153, 9], [1662, 1163, 9]]
const RAMPA_MINA: P = [BOCA_MINA[0], BOCA_MINA[1], 8]
const PORTAL_GORRUK: P = [1640, 1121, 10]
const mina: Record<number, Set<string>> = { 8: new Set(), 9: new Set(), 10: new Set() }
for (const z of [8, 9, 10]) {
  const m = mina[z]
  for (const s of MINA[z].salas) {
    const r = Math.ceil(s.r) + 1
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const t = Math.atan2(dy, dx), rr = s.r * (1 + 0.12 * Math.sin(3 * t + s.c[0]) + 0.08 * Math.sin(5 * t + s.c[1]))
      if (Math.hypot(dx, dy) <= rr) m.add(k2(s.c[0] + dx, s.c[1] + dy))
    }
  }
  for (const tun of MINA[z].tuneles) for (const k of franja(tun, 1.5)) m.add(k)
}
mina[8].add(k2(RAMPA_MINA[0], RAMPA_MINA[1])); mina[8].add(k2(RAMPA_MINA[0], RAMPA_MINA[1] - 1))
for (const [x, y, z] of ENLACES) for (const [dx, dy] of [[0, -1], [0, 0], [0, 1]]) { mina[z].add(k2(x + dx, y + dy)); mina[z + 1].add(k2(x + dx, y + dy)) }
for (const z of [8, 9, 10]) for (const k of mina[z]) { const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`); suelo(x, y, z, 'cave') }
suma('mina_z8', mina[8].size); suma('mina_z9', mina[9].size); suma('mina_z10', mina[10].size)

// ══ 4. Dungeon de Gorruk: 4 copias en el piso 10 ═════════════════════════════════════════════════════════════
const G = { COPIAS: 4, ORIGEN: { x: 1800, y: 960 }, PASO_Y: 48, Z: 10, ANCHO: 52, ALTO: 30 }
const GP = {
  entrada: [3, 15], salida: [48, 6], gorruk: [46, 15], trono: [49, 15],
  galeria: { berserkers: [[8, 8], [8, 22], [12, 12], [12, 18]], chamanes: [[14, 15]] },
  pozo: { rompehielo: [27, 15], trolls: [[22, 8], [22, 22]], grietas: [[20, 3], [31, 3], [20, 26], [31, 26]] },
  guardia: [[38, 5], [38, 25]],
  pasos: { galeria: 17, trono: 34, y0: 13, y1: 16 },
  pozoR: { x0: 18, y0: 1, x1: 33, y1: 28 }, salon: { x0: 35, y0: 1, x1: 50, y1: 28 },
  luces: [[2, 3], [2, 27], [16, 3], [16, 27], [24, 15], [33, 3], [33, 27], [44, 3], [44, 27], [50, 10], [50, 20]],
}
const copiaA = (n: number) => (dx: number, dy: number): [number, number] => [G.ORIGEN.x + dx, G.ORIGEN.y + n * G.PASO_Y + dy]
const copias = Array.from({ length: G.COPIAS }, (_, n) => copiaA(n))
for (const A of copias) for (let dy = 0; dy < G.ALTO; dy++) for (let dx = 0; dx < G.ANCHO; dx++) {
  const [x, y] = A(dx, dy)
  if (T(x, y, G.Z)) throw new Error(`gorruk: (${x},${y},${G.Z}) ya existía`)
  suelo(x, y, G.Z, 'cave')
}

mut.borderizeSelection(tocadas)

// ══ 5. Estructuras ════════════════════════════════════════════════════════════════════════════════════════════
const ocupada = (x: number, y: number, z = 7) => T(x, y, z)?.items.some(i => !flags(i.id).bank && !reg.borderItemIds.has(i.id) && flags(i.id).unpass)
// 5.1 Paso: cartel nuevo junto al derrumbe y rampas
{
  const viejo = T(1491, 1331, 7)?.items.find(i => i.id === 2012)
  if (!viejo) throw new Error('no está el cartel del Paso del Norte en 1491,1331')
  ;(viejo as any).text = 'Paso del Norte. Tras el derrumbe, la Cornisa y la Lengua de Roca llevan a las Tierras Altas (niveles 10 a 20). Brunna, en los Talleres, sabe abrirlo.'
  for (const x of PASO_X) { poner(x, RAMPA_SUR, 7, 1956); poner(x, RAMPA_SUR + 1, 7, 1957); poner(x, RAMPA_NORTE, 7, 1954); poner(x, RAMPA_NORTE - 1, 7, 1955) }
  for (const y of [1300, 1310, 1320]) { poner(1490, y, 6, elegir([1855, 1857])) }
}
// 5.2 Fuerte Brasa
const POSADA = rect(1481, 1214, 1489, 1221), CAPITANA = rect(1501, 1214, 1509, 1220)
const HERRERIA = rect(1481, 1231, 1487, 1237), PROVISIONES = rect(1503, 1231, 1509, 1237)
const CABANAS = [rect(1515, 1213, 1520, 1217), rect(1515, 1233, 1520, 1237), rect(1465, 1213, 1470, 1217), rect(1465, 1233, 1470, 1237)]
const HOGUERA: [number, number] = [1495, 1226]
const TABLON_FUERTE: P = [1499, 1229, 7]
const NPC: Record<string, P> = {
  Brunna: [1486, 1352, 7], Hilde: [1485, 1216, 7], Ilse: [1505, 1223, 7], Torvald: [1484, 1234, 7], Greta: [1506, 1234, 7],
  Osk: [1429, 1199, 7], Dunmar: [1562, 1186, 7],
}
const HOGAR_FUERTE: P = [1485, 1219, 7]
function edificio(r: R, puertaEn: [number, number], suelos = 'wooden floor') {
  piso(interiorDe(r), 7, suelos)
  for (const [x, y] of celdas(r)) { const t = T(x, y, 7)!; t.items = t.items.filter(i => flags(i.id).bank) }
  muros(r, 7, 'wooden wall')
  puerta(puertaEn[0], puertaEn[1], 7)
  tejadoMadera(r, 6)
  for (const [x, y] of celdas(r)) reservar(x, y, 7, 0)
  reservar(puertaEn[0], puertaEn[1], 7, 1)
}
{
  const f = FUERTE
  const huecos = new Set(Object.values(PUERTAS_FUERTE).flat().map(([x, y]) => k2(x, y)))
  for (const [x, y] of perimetro(f)) if (!huecos.has(k2(x, y))) mut.paintWall(x, y, 7, wb('palisade'))
  for (const [tx, ty] of [[f.x0, f.y0], [f.x1 - 2, f.y0], [f.x0, f.y1 - 2], [f.x1 - 2, f.y1 - 2]]) {   // torres 3×3 de piedra
    for (let y = ty; y <= ty + 2; y++) for (let x = tx; x <= tx + 2; x++) { const t = T(x, y, 7)!; t.items = t.items.filter(i => !reg.isWallItem(i.id)) }
    for (let y = ty; y <= ty + 2; y++) for (let x = tx; x <= tx + 2; x++) if (x === tx || x === tx + 2 || y === ty || y === ty + 2) mut.paintWall(x, y, 7, wb('stone wall'))
  }
  for (const [x, y] of perimetro(f)) reservar(x, y, 7, 1)
  for (const lista of Object.values(PUERTAS_FUERTE)) for (const [x, y] of lista) reservar(x, y, 7, 2)
  edificio(POSADA, [1485, POSADA.y1]); edificio(CAPITANA, [1505, CAPITANA.y1])
  edificio(HERRERIA, [1484, HERRERIA.y0]); edificio(PROVISIONES, [1506, PROVISIONES.y0])
  for (const c of CABANAS) edificio(c, [Math.floor((c.x0 + c.x1) / 2), c.y0 < 1225 ? c.y1 : c.y0])
  // posada: barra, camas de paja y luz; zona protegida dentro (para salir del juego tranquilo)
  for (const [x, y] of celdas(interiorDe(POSADA))) T(x, y, 7)!.flags |= 1
  for (const [x, y, id] of [[1482, 1215, 2518], [1482, 1217, 2516], [1488, 1215, 2471], [1488, 1216, 2523], [1482, 1220, 2930]] as [number, number, number][]) poner(x, y, 7, id)
  // herrería: yunque y carbón; provisiones: cajas y barriles; casa de la capitana: trofeo y estandarte
  for (const [x, y, id] of [[1482, 1236, 3458], [1486, 1236, 12600], [1482, 1232, 2930], [1508, 1236, 2471], [1508, 1235, 2473], [1504, 1236, 2519], [1508, 1232, 2930], [1508, 1215, 2930], [1502, 1215, 2471]] as [number, number, number][]) poner(x, y, 7, id)
  // hoguera central, leña y bancos de troncos
  poner(HOGUERA[0], HOGUERA[1], 7, 1998); reservar(HOGUERA[0], HOGUERA[1], 7, 1)
  for (const [x, y, id] of [[1493, 1229, 2742], [1497, 1223, 7960], [1492, 1224, 7960], [1498, 1228, 7960]] as [number, number, number][]) poner(x, y, 7, id)
  reservar(TABLON_FUERTE[0], TABLON_FUERTE[1], 7, 1)
  for (const [x, y] of [[1493, 1239], [1497, 1239], [1493, 1213], [1497, 1213], [1479, 1224], [1511, 1228]]) poner(x, y, 7, 2109)
  for (const [x, y] of [[1492, 1241], [1498, 1241]]) doodad(x, y, 7, 'barbarian banner')
  cartel(1499, 1243, 'Fuerte Brasa. Posada, herrería y provisiones. Al norte, el Desfiladero de los Colmillos; al oeste, el Pinar Blanco; al este, la Mina de Hondahierro.')
  for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
  reservar(HOGAR_FUERTE[0], HOGAR_FUERTE[1], 7, 0)
}
// 5.3 Cabaña del trampero, campamento minero, boca de la mina, guarida, campamentos orcos
{
  edificio(CABANA_TRAMPERO, [CABANA_TRAMPERO.x1, 1194])
  for (const [x, y, id] of [[1421, 1192, 2595], [1426, 1192, 2671], [1421, 1195, 2518]] as [number, number, number][]) poner(x, y, 7, id)
  poner(1430, 1201, 7, 2742); poner(1431, 1192, 7, 1998); reservar(1431, 1192, 7, 1)
  const c = CAMPO_MINA
  doodad(c.cx - 4, c.cy - 4, 7, 'gray striped tent'); doodad(c.cx + 2, c.cy - 5, 7, 'red striped tent')
  poner(c.cx, c.cy + 2, 7, 1998)
  for (const [x, y, id] of [[c.cx + 5, c.cy + 1, 2471], [c.cx + 5, c.cy + 2, 2473], [c.cx - 5, c.cy + 3, 2519], [c.cx + 4, c.cy + 4, 7132]] as [number, number, number][]) poner(x, y, 7, id)
  for (let y = c.cy - c.r; y <= c.cy + c.r; y++) for (let x = c.cx - c.r; x <= c.cx + c.r; x++) if (Math.hypot(x - c.cx, y - c.cy) <= c.r) noPlantar.add(k2(x, y))
  poner(BOCA_MINA[0], BOCA_MINA[1], 7, 485); poner(BOCA_MINA[0], BOCA_MINA[1] - 1, 7, 7181); reservar(BOCA_MINA[0], BOCA_MINA[1], 7, 2)
  poner(RAMPA_MINA[0], RAMPA_MINA[1], 8, 1954)
  saltos.set(k3(...BOCA_MINA), [RAMPA_MINA[0], RAMPA_MINA[1] - 1, 8]); saltos.set(k3(...RAMPA_MINA), [BOCA_MINA[0], BOCA_MINA[1] + 1, 7])
  cartel(BOCA_MINA[0] + 2, BOCA_MINA[1] + 1, 'Mina de Hondahierro. Cerrada por orden de la capitana: los orcos la tomaron.')
  const g = GUARIDA
  for (let a = 0; a < 12; a++) {
    const x = Math.round(g.cx + Math.cos(a / 12 * 2 * Math.PI) * (g.r + 0.5)), y = Math.round(g.cy + Math.sin(a / 12 * 2 * Math.PI) * (g.r + 0.5))
    if (a % 3 !== 1 && alto.has(k2(x, y)) && soloSuelo(x, y)) poner(x, y, 7, elegir([6999, 7000, 7001]))
  }
  for (let y = g.cy - g.r; y <= g.cy + g.r; y++) for (let x = g.cx - g.r; x <= g.cx + g.r; x++) if (Math.hypot(x - g.cx, y - g.cy) <= g.r) noPlantar.add(k2(x, y))
  for (const [x, y] of [[g.cx - 2, g.cy - 1], [g.cx + 1, g.cy + 2], [g.cx + 3, g.cy - 2]]) poner(x, y, 7, elegir([6610, 6611, 6480]))
  for (const [cx, cy] of CAMPOS_ORCOS) {
    for (let a = 0; a < 20; a++) {
      const x = Math.round(cx + Math.cos(a / 20 * 2 * Math.PI) * 4.5), y = Math.round(cy + Math.sin(a / 20 * 2 * Math.PI) * 4.5)
      if (Math.abs(x - cx) <= 1) continue   // entradas norte y sur (el eje del desfiladero)
      if (alto.has(k2(x, y)) && soloSuelo(x, y)) mut.paintWall(x, y, 7, wb('palisade'))
    }
    doodad(cx - 3, cy - 2, 7, 'gray striped tent'); poner(cx + 1, cy, 7, 1998)
    for (const [x, y, id] of [[cx + 2, cy + 2, 2742], [cx - 2, cy + 2, 2523]] as [number, number, number][]) if (soloSuelo(x, y)) poner(x, y, 7, id)
    for (let dy = -5; dy <= 5; dy++) for (let dx = -5; dx <= 5; dx++) noPlantar.add(k2(cx + dx, cy + dy))
  }
}

// 5.4 Mina: decoración, luz escasa, cajas en el almacén
for (const z of [8, 9, 10]) {
  for (const k of mina[z]) {
    const [x, y] = de(k)
    if (N4.filter(([dx, dy]) => mina[z].has(k2(x + dx, y + dy))).length < 4) continue
    if (ENLACES.some(([ex, ey]) => Math.abs(ex - x) <= 1 && Math.abs(ey - y) <= 2) || (z === 8 && Math.abs(x - RAMPA_MINA[0]) <= 1 && Math.abs(y - RAMPA_MINA[1]) <= 2)) continue
    if (z === 10 && Math.abs(x - PORTAL_GORRUK[0]) <= 1 && Math.abs(y - PORTAL_GORRUK[1]) <= 1) continue
    const r = Math.random()
    if (r < 0.03) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_mina') }
    else if (r < 0.05) { poner(x, y, z, azar(6475, 6487)); suma('escombros_mina') }
    else if (z >= 9 && r < 0.06) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_mina') }
  }
  for (let i = 0; i < MINA[z].salas.length; i += 2) { const s = MINA[z].salas[i]; if (mina[z].has(k2(s.c[0] + 2, s.c[1] - 2))) poner(s.c[0] + 2, s.c[1] - 2, z, 2110) }
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
}
{
  const [ax, ay] = MINA[8].salas[4].c
  for (const [dx, dy, id] of [[-3, -2, 2471], [-2, -3, 2473], [3, 2, 2519]] as [number, number, number][]) if (mina[8].has(k2(ax + dx, ay + dy))) poner(ax + dx, ay + dy, 8, id)
  const [vx, vy] = MINA[8].salas[1].c
  if (mina[8].has(k2(vx + 3, vy + 2))) poner(vx + 3, vy + 2, 8, 7132)
  const [sx, sy] = MINA[10].salas[2].c   // salón: braseros a los lados del portal y estandartes orcos
  for (const [dx, dy] of [[-3, -7], [3, -7]]) if (mina[10].has(k2(sx + dx, sy + dy))) poner(sx + dx, sy + dy, 10, 2110)
  for (const [dx, dy] of [[-6, 0], [6, 0]]) if (mina[10].has(k2(sx + dx, sy + dy))) poner(sx + dx, sy + dy, 10, 6793)
}

// 5.5 Gorruk: muros entre salas, trono, braseros
for (const A of copias) {
  for (let dy = 0; dy < G.ALTO; dy++) for (const dx of [GP.pasos.galeria, GP.pasos.trono]) if (dy < GP.pasos.y0 || dy > GP.pasos.y1) mut.paintWall(...A(dx, dy), G.Z, wb('stone wall'))
  mut.paintDoodad(...A(GP.trono[0], GP.trono[1]), G.Z, db('stone throne'))
  for (const [dx, dy] of GP.luces) poner(...A(dx, dy), G.Z, 2110)
  for (const [dx, dy] of [[45, 3], [45, 27], [40, 3], [40, 27]]) poner(...A(dx, dy), G.Z, 6793)
  for (const [dx, dy] of [[5, 5], [10, 25], [26, 4], [29, 25], [21, 15]]) poner(...A(dx, dy), G.Z, elegir([3115, 3116]))
}

// ══ 6. Vegetación y nodos de misiones (de lo grande a lo pequeño) ══════════════════════════════════════════════
const enPinar = (x: number, y: number) => x >= 1365 && x <= 1465 && y >= 1140 && y <= 1258
const libre7 = (x: number, y: number) => alto.has(k2(x, y)) && !reservado.has(k3(x, y, 7)) && soloSuelo(x, y) && !caminosAlto.has(k2(x, y)) &&
  ['grass', 'snow', 'sand', 'dirt mountain ground'].includes(brochaDe(x, y) ?? '')
const plantable = (x: number, y: number) => libre7(x, y) && !noPlantar.has(k2(x, y)) && N8.every(([dx, dy]) => !caminosAlto.has(k2(x + dx, y + dy)))
const tierraAlta = [...alto].map(de).filter(([x, y]) => libre7(x, y))
for (const [x, y] of tierraAlta) {
  if (!plantable(x, y)) continue
  const b = brochaDe(x, y), pinar = enPinar(x, y), r = Math.random()
  if (b === 'snow') {
    if (r < (pinar ? 0.09 : 0.025)) { poner(x, y, 7, elegir([3609, 3609, 3608])); suma('arboles_nevados') }
    else if (r < (pinar ? 0.11 : 0.04)) { poner(x, y, 7, elegir([1855, 1856, 1857])); suma('piedras') }
    else if (r < (pinar ? 0.12 : 0.05)) { poner(x, y, 7, 611); suma('montones_nieve') }
  } else if (b === 'grass') {
    if (r < (pinar ? 0.11 : 0.02)) { poner(x, y, 7, elegir([3614, 7024, 3614, 3609])); suma('abetos') }
    else if (r < (pinar ? 0.15 : 0.045)) { poner(x, y, 7, elegir([3681, 3682])); suma('arbustos') }
    else if (r < (pinar ? 0.3 : 0.2)) { poner(x, y, 7, elegir([6218, 6217, 21935, 6215])); suma('matas') }
  } else if (b === 'dirt mountain ground' && r < 0.04) { poner(x, y, 7, elegir([1855, 1857, 1858, 6480])); suma('piedras_canon') }
}
// Nodos de «recoger» (misiones/datos_tierras_altas.lua): objetos fijos en casillas libres, lejos de caminos
for (const z of [8, 9, 10]) for (const s of MINA[z].salas) reservar(s.c[0], s.c[1], z, 1)   // el centro de cada sala, libre
for (const [x, y, z] of ENLACES) { reservar(x, y, z, 2); reservar(x, y, z + 1, 2) }
reservar(PORTAL_GORRUK[0], PORTAL_GORRUK[1], 10, 2); reservar(RAMPA_MINA[0], RAMPA_MINA[1], 8, 2)
const NODOS: Record<string, { item: number; pos: P[] }> = {}
function nodos(clave: string, item: number, n: number, zona: (x: number, y: number) => boolean, z = 7, sep = 5, conjunto?: Set<string>) {
  const lista: P[] = []
  const cand = conjunto ? [...conjunto].map(de) : tierraAlta
  const mezcla = cand.filter(([x, y]) => zona(x, y))
  for (let i = mezcla.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [mezcla[i], mezcla[j]] = [mezcla[j], mezcla[i]] }   // Fisher-Yates con la semilla
  for (const [x, y] of mezcla) {
    if (lista.length >= n) break
    const t = T(x, y, z)
    if (!t || !t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) || reservado.has(k3(x, y, z))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some(i => flags(i.id).bank) && !v.items.some(i => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = { item, pos: lista }
}
nodos('lena', 2742, 8, (x, y) => enPinar(x, y) && x > 1440 && y > 1200)
nodos('cepo_helado', 3682, 8, (x, y) => enPinar(x, y) && y > 1160 && y < 1215)
nodos('raiz', 3608, 8, (x, y) => x > 1550 && x < 1640 && y > 1110 && y < 1160 && brochaDe(x, y) === 'snow')
nodos('estandarte', 6793, 6, (x, y) => CAMPOS_ORCOS.some(([cx, cy]) => Math.hypot(x - cx, y - cy) <= 3.2 && Math.hypot(x - cx, y - cy) >= 1.5), 7, 3)
nodos('herramienta', 116, 8, (x, y) => true, 8, 6, mina[8])
nodos('veta', 1847, 8, (x, y) => true, 9, 6, mina[9])
// azufre: en la isla, en la falda de los montes al norte de la Aldea (antes del paso: lo pide Brunna)
{
  const lista: P[] = []
  for (let y = 1318; y <= 1345 && lista.length < 6; y++) for (let x = 1330; x <= 1412 && lista.length < 6; x++) {
    if (Math.random() > 0.5) continue
    const b = brochaDe(x, y)
    if (!b || !b.startsWith('grass') || !soloSuelo(x, y) || T(x, y, 7)!.houseId) continue
    if (!N8.some(([dx, dy]) => brochaDe(x + dx, y + dy) === 'mountain')) continue   // al pie del monte
    if (N4.filter(([dx, dy]) => { const v = T(x + dx, y + dy, 7); return !!v && soloSuelo(x + dx, y + dy) && !!brochaDe(x + dx, y + dy)?.startsWith('grass') }).length < 2) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < 6)) continue
    poner(x, y, 7, 1856); lista.push([x, y, 7])
  }
  if (lista.length < 6) throw new Error(`nodos «azufre»: solo ${lista.length}`)
  NODOS.azufre = { item: 1856, pos: lista }
}

// ══ 7. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 50, name: 'Paso del Norte' }, { id: 51, name: 'Fuerte Brasa' }, { id: 52, name: 'Pinar Blanco' },
  { id: 53, name: 'Desfiladero de los Colmillos' }, { id: 54, name: 'Cumbres de Escarcha' }, { id: 55, name: 'Mina de Hondahierro' },
  { id: 56, name: 'Dungeon de Gorruk (instancias)' }, { id: 57, name: 'Tierras Altas' },
]
for (let y = LENGUA_Y0; y <= 1326; y++) for (const x of PASO_X) { if (T(x, y, 7)) mut.addTileZone(x, y, 7, 50); if (T(x, y, 6)) mut.addTileZone(x, y, 6, 50) }
for (const k of alto) {
  const [x, y] = de(k)
  const z = dentroR(FUERTE, x, y, 4) ? 51 : sueloCanon.has(k) && y < 1196 ? 53 : enPinar(x, y) ? 52 : (x < 1470 && y < 1145) ? 54 : 57
  mut.addTileZone(x, y, 7, z)
}
for (const z of [8, 9, 10]) for (const k of mina[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 55) }
for (const A of copias) for (let dy = 0; dy < G.ALTO; dy++) for (let dx = 0; dx < G.ANCHO; dx++) mut.addTileZone(...A(dx, dy), G.Z, 56)
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) if (!zx.some((e: any) => e.id === z.id)) zx.push(z)

// BFS antes de los spawns (los spawns no cambian el mapa): solo se aceptan centros a los que se llega a pie
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const TEMPLO: P = [1512, 1397, 7]
const franjaCerrada = new Set(FRANJA_PASO.map(p => p.join(',')))
function bfs(conFranja: boolean) {
  const pasos = new Map<string, number>([[TEMPLO.join(','), 0]]); const cola: P[] = [TEMPLO]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = k3(x, y, z)
    const s = saltos.get(k)
    for (const v of (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]) as P[]) {
      const kv = v.join(','); if (pasos.has(kv)) continue
      if (!conFranja && franjaCerrada.has(kv)) continue
      if (!transitable(...v) && !saltos.has(kv)) continue
      pasos.set(kv, pasos.get(k)! + 1); cola.push(v)
    }
  }
  return pasos
}
const abierto = bfs(true), cerrado = bfs(false)

// ══ 8. Spawns (se añaden a vigilia-monster.xml) ════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some(i => flags(i.id).bank) || t.items.some(i => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  return !(z === 7 && (dentroR(FUERTE, x, y, 3) || !alto.has(k2(x, y)) || caminosAlto.has(k2(x, y))))
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && abierto.has(k3(cx + dx, cy + dy, z))) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
// Pinar Blanco (10-13): lobos invernales en pareja, osos sueltos
for (const [x, y] of [[1446, 1244], [1414, 1236], [1386, 1216], [1456, 1182], [1400, 1172], [1432, 1158]]) agregar('Lobo Invernal', x, y, 7, 4, 2)
for (const [x, y] of [[1394, 1246], [1452, 1212], [1376, 1192], [1418, 1150]]) agregar('Oso Pardo', x, y, 7, 3, 1)
// Desfiladero (12-17): más duro hacia el norte (regla Z7)
agregar('Orco', 1514, 1184, 7, 3, 2); agregar('Orco Lancero', 1516, 1176, 7, 3, 1)
agregar('Orco Lancero', 1522, 1160, 7, 3, 2); agregar('Orco Guerrero', 1522, 1152, 7, 3, 1)
agregar('Orco Guerrero', 1529, 1136, 7, 3, 2); agregar('Chaman Orco', 1529, 1128, 7, 3, 1)
agregar('Orco Guerrero', 1535, 1116, 7, 3, 2); agregar('Chaman Orco', 1535, 1108, 7, 2, 1); agregar('Orco Berserker', 1537, 1112, 7, 3, 2)
for (const [x, y] of [[1519, 1168], [1526, 1144], [1532, 1122]]) agregar('Orco Lancero', x, y, 7, 3, 2)
// Cumbres de Escarcha (14-17): trolls de escarcha
for (const [x, y] of [[1380, 1125], [1410, 1118], [1440, 1110], [1372, 1100], [1425, 1092]]) agregar('Troll de Escarcha', x, y, 7, 4, 2)
// Rejilla para el resto: ~1 spawn cada 14-20 casillas según la zona (al aire libre Tibia ronda 0,5-1 monstruo por cada
// 100 casillas). Nada encima del fuerte, de la llegada de la lengua, de la cabaña ni del campamento minero.
function rejilla(paso: number, zona: (x: number, y: number) => boolean, quien: (x: number, y: number) => string, n: number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + azar(-3, 3), jy = y + azar(-3, 3)
    if (!zona(jx, jy) || !pisableLibre(jx, jy, 7) || !abierto.has(k3(jx, jy, 7))) continue
    if (Math.hypot(jx - 1495, jy - 1226) < 30 || Math.hypot(jx - 1492, jy - 1262) < 14 || Math.hypot(jx - 1424, jy - 1194) < 10 || Math.hypot(jx - CAMPO_MINA.cx, jy - CAMPO_MINA.cy) < 13) continue
    if (Math.hypot(jx - GUARIDA.cx, jy - GUARIDA.cy) < GUARIDA.r + 3 || Math.hypot(jx - BOCA_MINA[0], jy - BOCA_MINA[1]) < 6) continue
    if (SPAWNS.some(s => s.c[2] === 7 && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    SPAWNS.push({ nombre: quien(jx, jy), c: [jx, jy, 7], radio: 3, n })
  }
}
const deCanon = (x: number, y: number) => sueloCanon.has(k2(x, y)) && y < 1192
const enCumbres = (x: number, y: number) => x < 1470 && y < 1145
rejilla(14, (x, y) => enPinar(x, y) && !deCanon(x, y), () => Math.random() < 0.7 ? 'Lobo Invernal' : 'Oso Pardo', 2)
rejilla(14, (x, y) => enCumbres(x, y) && !enPinar(x, y), () => 'Troll de Escarcha', 2)
rejilla(12, deCanon, (x, y) => y > 1165 ? elegir(['Orco', 'Orco Lancero']) : y > 1135 ? elegir(['Orco Lancero', 'Orco Guerrero']) : elegir(['Orco Guerrero', 'Orco Guerrero', 'Chaman Orco']), 2)
rejilla(20, (x, y) => !enPinar(x, y) && !enCumbres(x, y) && !deCanon(x, y) && !paredCanon.has(k2(x, y)),
  (x, y) => y < 1160 ? (Math.random() < 0.6 ? 'Troll de Escarcha' : 'Lobo Invernal') : (Math.random() < 0.6 ? 'Lobo Invernal' : 'Oso Pardo'), 2)
// Mina: densidad por piso 3,5 · 5 · 6 por cada 100 casillas (regla K6), repartida por salas
const MEZCLA: Record<number, string[]> = { 8: ['Orco Minero', 'Orco Minero', 'Escarabajo de Roca'], 9: ['Escarabajo de Roca', 'Orco Berserker', 'Golem de Piedra'], 10: ['Orco Berserker', 'Chaman Orco', 'Golem de Piedra'] }
const DENSIDAD: Record<number, number> = { 8: 3.5, 9: 5, 10: 6 }
for (const z of [8, 9, 10]) {
  const total = Math.round(mina[z].size * DENSIDAD[z] / 100)
  const area = MINA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  MINA[z].salas.forEach((s, i) => {
    let n = Math.max(1, Math.round(total * s.r * s.r / area))
    if (z === 10 && s.nombre.startsWith('salón')) n = Math.max(2, Math.round(n / 2))   // la antesala del portal, menos llena
    const porSpawn = 3
    for (let j = 0; j < n; j += porSpawn) {
      const ang = j / Math.max(1, n) * 2 * Math.PI
      agregar(MEZCLA[z][(i + j) % MEZCLA[z].length], Math.round(s.c[0] + Math.cos(ang) * s.r / 2), Math.round(s.c[1] + Math.sin(ang) * s.r / 2), z, Math.max(2, Math.floor(s.r) - 2), Math.min(porSpawn, n - j))
      puestos += Math.min(porSpawn, n - j)
    }
  })
  suma(`monstruos_mina_z${z}`, puestos)
}
const spawnXml: string[] = []
for (const s of SPAWNS) {
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="${s.c[2]}" radius="${s.radio}">`)
  const usados = new Set<string>()
  for (let i = 0; i < s.n; i++) {
    let puesto = false
    for (let intento = 0; intento < 60 && !puesto; intento++) {
      const dx = azar(-s.radio, s.radio), dy = azar(-s.radio, s.radio)
      if (usados.has(k2(dx, dy)) || !pisableLibre(s.c[0] + dx, s.c[1] + dy, s.c[2])) continue
      usados.add(k2(dx, dy)); puesto = true
      spawnXml.push(`\t\t<monster name="${s.nombre}" x="${dx}" y="${dy}" z="${s.c[2]}" spawntime="${s.c[2] === 7 ? 60 : 75}" />`)
    }
    if (!puesto) throw new Error(`no cupo ${s.nombre} en el spawn (${s.c})`)
  }
  spawnXml.push('\t</monster>')
}
suma('spawns', SPAWNS.length); suma('monstruos', SPAWNS.reduce((a, s) => a + s.n, 0))

// ══ 9. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════
const fallos: string[] = []
const pasosA = (p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => abierto.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9)) : (abierto.get(p.join(',')) ?? 1e9)
const debe = (nombre: string, p: P, ady = false) => { if (pasosA(p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
debe('franja del paso', FRANJA_PASO[1]); debe('cornisa', [1492, 1310, 6]); debe('lengua', [1492, 1280, 7])
for (const [n, l] of Object.entries(PUERTAS_FUERTE)) debe(`puerta ${n} del fuerte`, [l[1][0], l[1][1], 7])
for (const [n, p] of Object.entries(NPC)) debe(`NPC ${n}`, p)
debe('hogar del fuerte', HOGAR_FUERTE); debe('tablón del fuerte', TABLON_FUERTE, true); debe('boca de la mina', BOCA_MINA); debe('portal de Gorruk', PORTAL_GORRUK)
debe('guarida de Garra Blanca', [GUARIDA.cx, GUARIDA.cy, 7])
for (const z of [8, 9, 10]) for (const s of MINA[z].salas) debe(`mina z${z}: ${s.nombre}`, [s.c[0], s.c[1], z])
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
// el paso tiene sus 3 casillas de ancho pisables de punta a punta (ni bordes de agua ni nada que bloquee)
for (let y = LENGUA_Y0; y <= 1326; y++) for (const x of PASO_X) {
  const z = y > RAMPA_NORTE && y < RAMPA_SUR ? 6 : 7
  if (!transitable(x, y, z) && !saltos.has(k3(x, y, z))) fallos.push(`paso: (${x},${y},${z}) no se pisa`)
}
// sin la franja del derrumbe no se llega a nada del otro lado
for (const p of [[1492, 1310, 6], [1492, 1280, 7], [1495, 1226, 7], [1640, 1128, 10]] as P[]) if (cerrado.has(p.join(','))) fallos.push(`con el derrumbe cerrado se llega a ${p}: el paso tiene una fuga`)
let fugas = 0
for (const k of alto) { const [x, y] = de(k); if (cerrado.has(k3(x, y, 7))) fugas++ }
if (fugas) fallos.push(`${fugas} casillas de las Tierras Altas alcanzables sin pasar por el derrumbe`)
// en cada copia de Gorruk, todo se alcanza desde la entrada (sin barreras todavía)
copias.forEach((A, n) => {
  const [ex, ey] = A(GP.entrada[0], GP.entrada[1])
  const visto = new Set([k2(ex, ey)]); const cola = [[ex, ey]]
  while (cola.length) { const [x, y] = cola.pop()!; for (const [dx, dy] of N4) { const k = k2(x + dx, y + dy); if (!visto.has(k) && transitable(x + dx, y + dy, G.Z)) { visto.add(k); cola.push([x + dx, y + dy]) } } }
  for (const [nombre, p] of [['Gorruk', GP.gorruk], ['salida', GP.salida], ['Rompehielo', GP.pozo.rompehielo], ...GP.galeria.berserkers.map(p => ['galería', p]), ...GP.pozo.grietas.map(p => ['grieta', p]), ...GP.guardia.map(p => ['guardia', p])] as [string, number[]][]) {
    const [x, y] = A(p[0], p[1]); if (!visto.has(k2(x, y))) fallos.push(`gorruk copia ${n + 1}: ${nombre} inalcanzable (${x},${y})`)
  }
})
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
const medidas = {
  templo_a_derrumbe: pasosA(FRANJA_PASO[1]), templo_a_cornisa: pasosA([1492, RAMPA_SUR - 1, 6]), templo_a_lengua_norte: pasosA([1492, LENGUA_Y0, 7]),
  templo_a_puerta_sur_fuerte: pasosA([1495, 1240, 7]), templo_a_hoguera: pasosA([HOGUERA[0], HOGUERA[1], 7], true), templo_a_hilde: pasosA(NPC.Hilde), templo_a_ilse: pasosA(NPC.Ilse),
  templo_a_trampero: pasosA(NPC.Osk), templo_a_pinar_centro: pasosA([1414, 1236, 7], true), templo_a_campamento_orco_1: pasosA([CAMPOS_ORCOS[0][0], CAMPOS_ORCOS[0][1], 7], true),
  templo_a_campamento_orco_4: pasosA([CAMPOS_ORCOS[3][0], CAMPOS_ORCOS[3][1], 7], true), templo_a_guarida: pasosA([GUARIDA.cx, GUARIDA.cy, 7]), templo_a_dunmar: pasosA(NPC.Dunmar),
  templo_a_boca_mina: pasosA(BOCA_MINA), templo_a_mina_z9: pasosA([1620, 1150, 9]), templo_a_portal_gorruk: pasosA(PORTAL_GORRUK),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log(`alcanzables con el paso abierto: ${abierto.size}; con el derrumbe cerrado: ${cerrado.size}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [TIERRASALTAS]: area 10-20 al norte, mina y dungeon de Gorruk (tools/map-editor/scripts/construir_tierras_altas.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-TIERRASALTAS-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
fs.writeFileSync(path.join(DIR, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(DIR, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
construccion.tierras_altas = {
  paso: { aid: AID_PASO, franja: FRANJA_PASO, rampa_sur: RAMPA_SUR, rampa_norte: RAMPA_NORTE, lengua_y0: LENGUA_Y0, x: PASO_X },
  caja: CAJA, fuerte: FUERTE, puertas_fuerte: PUERTAS_FUERTE, posada: POSADA, hogar: HOGAR_FUERTE, tablon: TABLON_FUERTE, hoguera: HOGUERA,
  npc: NPC, cabana_trampero: CABANA_TRAMPERO, campamento_minero: CAMPO_MINA, campamentos_orcos: CAMPOS_ORCOS, guarida_garra_blanca: GUARIDA,
  boca_mina: BOCA_MINA, rampa_mina: RAMPA_MINA, enlaces_mina: ENLACES, salas_mina: MINA, portal_gorruk: PORTAL_GORRUK,
  gorruk: { ...G, puntos: GP }, nodos: NODOS, caminos: CAMINOS_ALTO, zonas: ZONAS, spawns: SPAWNS, medidas, cifras,
}
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-TIERRASALTAS-*`)
