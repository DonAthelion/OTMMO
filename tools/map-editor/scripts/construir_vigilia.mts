// Vigilia E3-E4: construye edificios, casas y la bahía SOBRE el vigilia.otbm existente (no lo regenera).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_vigilia.mts [--mapa RUTA.otbm] [--seco]
//
// - Lee maps/vigilia/vigilia.otbm (+ vigilia-house.xml y reservas.json), aplica los pasos y lo vuelve a escribir.
//   Antes guarda un respaldo en tools/map-editor/data/respaldos/. Se niega a correr dos veces sobre el mismo mapa
//   (marca «[E3]» en la descripción): para repetir, regenerar la base o restaurar el respaldo.
// - Usa los pinceles de YATME (paredes alineadas, puertas por alineación, mesas/mostradores, bordes), es decir, lo
//   mismo que haría una persona en el editor; el resultado se sigue editando en el editor.
// - Antes de escribir comprueba accesibilidad (BFS por casillas transitables según appearances.dat) y aborta si algo
//   queda encerrado: casas, templo, depot, estaciones, puestos, piso de arriba de la taberna.
// Coordenadas y decisiones: docs/vigilia/VIGILIA_CITY_DESIGN.md, VIGILIA_HOUSING.md, VIGILIA_MARKET.md.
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
const { parseHousesXml, serializeHousesXml } = await import('../yatme/src/lib/sidecars.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 3141592
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
// items.xml del servidor (el que monta el contenedor): tipo «door» y floorchange
const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const t = [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === 'type')?.getAttribute('value')
  if (!t) continue
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  for (const i of ids) tipoItem.set(i, t)
}
// Canary: tabla de puertas (data/libs/tables/doors.lua): lockedDoor → closedDoor. YATME marca algunas «locked» como normales.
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

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some(d => d.includes('[E3]'))) { console.error(`${MAPA} ya tiene la construcción E3. Restaura la base o un respaldo.`); process.exit(1) }
const casas = parseHousesXml(leer(path.join(DIR, 'vigilia-house.xml')))
const reservas = JSON.parse(leer(path.join(DIR, 'reservas.json')))
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia E3')

type P = [number, number, number]
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const pared = (x: number, y: number, z: number, n: string) => mut.paintWall(x, y, z, wb(n))
const mesa = (x: number, y: number, z: number, n: string) => mut.paintTable(x, y, z, tb(n))
// Puerta real de Canary: el pincel elige la pieza por alineación; si es una «locked» de doors.lua se cambia por la «closed».
function puerta(x: number, y: number, z: number, tipo = 2 /* DOOR_NORMAL */, houseDoorId?: number) {
  mut.paintDoor(x, y, z, tipo)
  const t = T(x, y, z)!
  const i = t.items.findIndex(it => tipoItem.get(it.id) === 'door' || reg.isWallItem(it.id) && tipo === 6)
  const it = t.items.findIndex(it => tipo === 2 ? tipoItem.get(it.id) === 'door' : !!flags(it.id).unpass && reg.isWallItem(it.id))
  if (tipo === 2) {
    if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
    const id = t.items[it].id
    t.items[it] = { id: cerrada.get(id) ?? id, ...(houseDoorId ? { houseDoorId } : {}) }
  }
  void i
}
const rect = (x0: number, y0: number, x1: number, y1: number) => ({ x0, y0, x1, y1 })
type R = ReturnType<typeof rect>
const perimetro = (r: R) => { const o: [number, number][] = []; for (let x = r.x0; x <= r.x1; x++) { o.push([x, r.y0]); o.push([x, r.y1]) } for (let y = r.y0 + 1; y < r.y1; y++) { o.push([r.x0, y]); o.push([r.x1, y]) } return o }
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => `${x},${y}`))
  for (const [x, y] of perimetro(r)) if (!h.has(`${x},${y}`)) pared(x, y, z, n)
}
function piso(r: R, z: number, n: string) { for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) suelo(x, y, z, n) }
const registro: Record<string, any> = { estaciones: [], lockers: [], escaleras: [], puertas_publicas: [], casas: [] }
const objetivos: { nombre: string; pos: P; adyacente?: boolean }[] = []   // para la comprobación de accesibilidad

// ── 1. Bahía: arena entre la hierba y el agua ────────────────────────────────────────────────────────────────
{
  const esMar = (x: number, y: number) => { const t = T(x, y, 7); return !!t && t.items.some(i => reg.getBrushForItem(i.id)?.name === 'sea') }
  const esHierba = (x: number, y: number) => { const t = T(x, y, 7); const b = t && reg.getBrushForItem(t.items[0]?.id); return b?.name === 'grass' && t!.items.length <= 3 && !t!.houseId }
  let n = 0
  for (let y = 1462; y <= 1500; y++) for (let x = 1368; x <= 1432; x++) {
    if (!esHierba(x, y)) continue
    let cerca = false
    for (let dy = -2; dy <= 2 && !cerca; dy++) for (let dx = -2; dx <= 2; dx++) if (y + dy >= 1472 && esMar(x + dx, y + dy)) { cerca = true; break }
    if (cerca) { suelo(x, y, 7, 'sand'); n++ }
  }
  registro.bahia_arena = n
}

// ── 2. Templo del Último Faro ────────────────────────────────────────────────────────────────────────────────
{
  const r = rect(1393, 1370, 1407, 1384)
  muros(r, 7, 'marble wall', [[1399, 1384], [1400, 1384], [1401, 1384]])        // entrada abierta de 3 frente al atrio
  for (const x of [1399, 1400, 1401]) mesa(x, 1372, 7, 'stone altar')           // altar
  poner(1397, 1372, 7, 2110); poner(1403, 1372, 7, 2110)                         // braseros encendidos
  poner(1400, 1374, 7, 30965)                                                    // «el último faro»: cuenco de fuego
  for (const x of [1396, 1404]) poner(x, 1370, 7, 2941)                          // velas en el muro norte
  for (const y of [1375, 1378, 1381]) { poner(1395, y, 7, 23993); poner(1405, y, 7, 23993) }   // columnas
  for (const y of [1379, 1381]) for (const x of [1397, 1398, 1402, 1403]) poner(x, y, 7, 2370) // bancos
  // fuente 2×2 en la esquina noreste
  poner(1405, 1371, 7, 1922); poner(1406, 1371, 7, 1923); poner(1405, 1372, 7, 1924); poner(1406, 1372, 7, 1925)
  objetivos.push({ nombre: 'templo (casilla del pueblo)', pos: [1400, 1377, 7] })
  registro.templo = { rect: r, templo_pueblo: [1400, 1377, 7] }
}

// ── 3. Depot + Banco ─────────────────────────────────────────────────────────────────────────────────────────
{
  const r = rect(1413, 1378, 1425, 1388)
  muros(r, 7, 'stone wall')
  for (let y = 1379; y <= 1387; y++) pared(1419, y, 7, 'stone wall')            // tabique depot | banco
  puerta(1416, 1388, 7); puerta(1422, 1388, 7)
  registro.puertas_publicas.push([1416, 1388, 7], [1422, 1388, 7])
  for (let x = 1414; x <= 1418; x++) { poner(x, 1379, 7, 3497, { depotId: 1 }); registro.lockers.push([x, 1379, 7]); objetivos.push({ nombre: `locker ${x}`, pos: [x, 1379, 7], adyacente: true }) }
  for (let x = 1420; x <= 1424; x++) mesa(x, 1382, 7, 'wooden counter')          // mostrador del banco
  poner(1414, 1387, 7, 2109); poner(1424, 1387, 7, 2109)
  objetivos.push({ nombre: 'banco (mostrador)', pos: [1422, 1382, 7], adyacente: true })
  registro.depot = { rect: r, depotId: 1, banco_mostrador: [[1420, 1382], [1424, 1382]], cajero: [1422, 1380, 7] }
}

// ── 4. Gran Mercado: 30 puestos con mostrador y toldo (piso 6) ───────────────────────────────────────────────
{
  const toldos = ['striped marquee red white (horizontal)', 'striped marquee blue yellow (horizontal)', 'marquee green (horizontal)', 'marquee blue (horizontal)']
  registro.puestos = []
  reservas.puestos.forEach((p: any, i: number) => {
    mesa(p.x0, p.y0, 7, 'wooden counter'); mesa(p.x0 + 1, p.y0, 7, 'wooden counter')   // mostrador al norte
    const toldo = toldos[(i % 6 + Math.floor(i / 6)) % toldos.length]
    for (let y = p.y0; y <= p.y1; y++) for (let x = p.x0; x <= p.x1; x++) suelo(x, y, 6, toldo)
    objetivos.push({ nombre: `puesto ${i + 1} (vendedor)`, pos: [p.x0, p.y1, 7] })
    objetivos.push({ nombre: `puesto ${i + 1} (cliente)`, pos: [p.x0, p.y0 - 1, 7] })
    registro.puestos.push({ n: i + 1, zona: p.zona, mostrador: [[p.x0, p.y0], [p.x0 + 1, p.y0]], vendedor: [[p.x0, p.y1], [p.x0 + 1, p.y1]], cliente: [[p.x0, p.y0 - 1], [p.x0 + 1, p.y0 - 1]], toldo })
  })
  const m = reservas.reservas.mercado
  for (const [x, y] of [[m.x0, m.y0], [m.x1, m.y0], [m.x0, m.y1], [m.x1, m.y1]]) poner(x, y, 7, 2109)
}

// ── 5. Taberna del Faro: 2 plantas + escalera real ───────────────────────────────────────────────────────────
{
  const r = rect(1413, 1410, 1424, 1419)
  muros(r, 7, 'wooden wall'); puerta(1417, 1410, 7); registro.puertas_publicas.push([1417, 1410, 7])
  for (let y = 1412; y <= 1416; y++) mesa(1421, y, 7, 'wooden counter')          // barra
  poner(1423, 1412, 7, 116); poner(1423, 1418, 7, 116)                            // cajas detrás de la barra
  for (const ty of [1413, 1416]) {                                                // dos mesas con sillas
    mesa(1416, ty, 7, 'wooden counter'); mesa(1417, ty, 7, 'wooden counter')
    for (const x of [1416, 1417]) { poner(x, ty - 1, 7, 2360); poner(x, ty + 1, 7, 2358) }
  }
  // Escalera: «wooden stairs» (1958, floorchange north) en (1414,1417,7) sube a (1414,1416,6);
  // en (1414,1417,6) el suelo «stairs» (413, floorchange down) baja a (1414,1418,7).
  poner(1414, 1417, 7, 1958)
  piso(r, 6, 'wooden floor')
  suelo(1414, 1417, 6, 'wooden floor'); mut.setTileItems(1414, 1417, 6, [{ id: 413 }])
  muros(r, 6, 'wooden wall')
  for (let y = 1411; y <= 1418; y++) pared(1419, y, 6, 'wooden wall')
  puerta(1419, 1414, 6)
  poner(1422, 1411, 6, 2487); poner(1422, 1412, 6, 2488)                          // dos camas de posada
  poner(1422, 1416, 6, 2487); poner(1422, 1417, 6, 2488)
  piso(r, 5, 'flat roof')
  registro.escaleras.push({ sube: [1414, 1417, 7], llega: [1414, 1416, 6], baja: [1414, 1417, 6], vuelve: [1414, 1418, 7] })
  objetivos.push({ nombre: 'taberna planta alta', pos: [1421, 1414, 6] })
  registro.taberna = { rect: r, plantas: [7, 6], techo: 5 }
}

// ── 6. Talleres: 5 salas con las estaciones de crafteo (server/scripts/crafteo/crafteo.lua) ───────────────────
{
  const r = rect(1342, 1402, 1358, 1418)
  muros(r, 7, 'stone wall')
  for (let x = 1343; x <= 1357; x++) { pared(x, 1409, 7, 'stone wall'); pared(x, 1411, 7, 'stone wall') }   // pasillo y = 1410
  for (let y = 1403; y <= 1408; y++) { pared(1347, y, 7, 'stone wall'); pared(1352, y, 7, 'stone wall') }
  for (let y = 1412; y <= 1417; y++) pared(1350, y, 7, 'stone wall')
  for (const [x, y] of [[1345, 1409], [1349, 1409], [1355, 1409], [1346, 1411], [1354, 1411], [1358, 1410]]) { puerta(x, y, 7); registro.puertas_publicas.push([x, y, 7]) }
  const ESTACIONES = [
    { prof: 'herreria', nombre: 'Herrería', item: 3458, aid: 46101, pos: [1344, 1405, 7] },
    { prof: 'carpinteria', nombre: 'Carpintería', item: 2319, aid: 46103, pos: [1349, 1405, 7] },
    { prof: 'sastreria', nombre: 'Sastrería', item: 24414, aid: 46104, pos: [1355, 1405, 7] },
    { prof: 'alquimia', nombre: 'Alquimia', item: 27665, aid: 46102, pos: [1346, 1415, 7] },
    { prof: 'cocina', nombre: 'Cocina', item: 2535, aid: 46105, pos: [1354, 1415, 7] },
  ]
  for (const e of ESTACIONES) {
    poner(e.pos[0], e.pos[1], 7, e.item, { actionId: e.aid })
    registro.estaciones.push(e); objetivos.push({ nombre: `estación ${e.nombre}`, pos: e.pos as P, adyacente: true })
  }
  poner(1343, 1403, 7, 2110)                                                       // fragua (brasero)
  registro.talleres = { rect: r, pasillo_y: 1410, puerta_exterior: [1358, 1410, 7] }
}

// ── 7. Puerto: almacén, grúa y farolas ───────────────────────────────────────────────────────────────────────
{
  const r = rect(1379, 1464, 1386, 1470)
  for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) suelo(x, y, 7, 'wooden floor')
  muros(r, 7, 'framework wall'); puerta(1383, 1470, 7); registro.puertas_publicas.push([1383, 1470, 7])
  for (const [x, y] of [[1380, 1465], [1381, 1465], [1385, 1465], [1380, 1466]]) poner(x, y, 7, 116)
  piso(r, 6, 'flat roof')
  poner(1395, 1473, 7, 3493)                                                       // grúa en el borde del malecón
  for (const x of [1378, 1400, 1422]) if (T(x, 1467, 7)) poner(x, 1467, 7, 2109)
  objetivos.push({ nombre: 'almacén del puerto', pos: [1383, 1467, 7] })
  registro.puerto = { almacen: r, grua: [1395, 1473, 7] }
}

// ── 8. Casas y sedes de gremio: paredes, puerta de casa, ventanas, camas y techo ─────────────────────────────
const lotes = new Map<number, any>(reservas.lotes.map((l: any) => [l.casa, l]))
const muroCasa = (id: number, gremio: boolean) => gremio ? 'stone wall' : ['brick wall', 'framework wall', 'brick wall'][id % 3]
for (const casa of casas) {
  const l = lotes.get(casa.id)!
  const r = rect(l.x0, l.y0, l.x1, l.y1)
  let [ex, ey] = l.entrada
  const d: [number, number] = ey === r.y1 + 1 ? [ex, r.y1] : ey === r.y0 - 1 ? [ex, r.y0] : ex === r.x1 + 1 ? [r.x1, ey] : [r.x0, ey]
  // Si la entrada quedaba frente a una esquina, la puerta se corre una casilla hacia el centro del lado
  // (y la entrada con ella, pavimentada: queda pegada a la entrada vieja, que ya tocaba la calle).
  if ((d[0] === r.x0 || d[0] === r.x1) && (d[1] === r.y0 || d[1] === r.y1)) {
    const lateral = ex === r.x1 + 1 || ex === r.x0 - 1
    if (lateral) { const s = d[1] === r.y0 ? 1 : -1; d[1] += s; ey += s } else { const s = d[0] === r.x0 ? 1 : -1; d[0] += s; ex += s }
    suelo(ex, ey, 7, 'cobblestone')
    Object.assign(casa, { entryX: ex, entryY: ey })
  }
  const n = muroCasa(casa.id, l.gremio)
  muros(r, 7, n)
  puerta(d[0], d[1], 7, 2, 1)
  // Las paredes no son casa; la casilla de la puerta sí (Canary une la puerta a la casa por su casilla).
  for (const [x, y] of perimetro(r)) if (x !== d[0] || y !== d[1]) mut.clearTileHouseId(x, y, 7)
  // Ventanas: una en el centro de cada pared larga que no tiene la puerta
  const lados: [number, number][] = [[Math.floor((r.x0 + r.x1) / 2), r.y0], [Math.floor((r.x0 + r.x1) / 2), r.y1], [r.x0, Math.floor((r.y0 + r.y1) / 2)], [r.x1, Math.floor((r.y0 + r.y1) / 2)]]
  for (const [x, y] of lados) {
    const largo = (y === r.y0 || y === r.y1) ? r.x1 - r.x0 + 1 : r.y1 - r.y0 + 1
    if (largo < 6 || Math.abs(x - d[0]) + Math.abs(y - d[1]) < 2 || (y === d[1] && (y === r.y0 || y === r.y1)) || (x === d[0] && (x === r.x0 || x === r.x1))) continue
    puerta(x, y, 7, 6)   // DOOR_WINDOW
  }
  // SIN camas: Canary 3.6.1 (iomap.cpp) IGNORA las camas de las casillas de casa al cargar el OTBM; las camas de
  // las casas viven en la base de datos (tile_store). Ponerlas aquí solo engañaría en el editor.
  const interior = rect(r.x0 + 1, r.y0 + 1, r.x1 - 1, r.y1 - 1)
  const camas: [number, number][] = []
  piso(r, 6, 'flat roof')
  const size = (interior.x1 - interior.x0 + 1) * (interior.y1 - interior.y0 + 1) + 1
  Object.assign(casa, { beds: camas.length, size, rent: size * (l.gremio ? 20 : 10), clientId: casa.clientId ?? 0 })
  registro.casas.push({ id: casa.id, nombre: casa.name, gremio: l.gremio, rect: r, interior, puerta: [d[0], d[1], 7], entrada: [ex, ey, 7], muro: n, camas: camas.map(([x, y]) => [x, y, 7]) })
  objetivos.push({ nombre: `casa ${casa.id} (puerta)`, pos: [d[0], d[1], 7] })
  for (let y = interior.y0; y <= interior.y1; y++) for (let x = interior.x0; x <= interior.x1; x++) objetivos.push({ nombre: `casa ${casa.id} interior`, pos: [x, y, 7], opcional: true } as any)
}

// Bordes de todo lo pintado (suelos nuevos en 7, 6 y 5)
mut.borderizeSelection(tocadas)
mut.commitBatch()

// ── Comprobación de accesibilidad ────────────────────────────────────────────────────────────────────────────
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const visto = new Set<string>(); const cola: P[] = [[1400, 1398, 7]]; visto.add('1400,1398,7')
const escaleras = new Map<string, P>()
for (const e of registro.escaleras) { escaleras.set(e.sube.join(','), e.llega); escaleras.set(e.baja.join(','), e.vuelve) }
while (cola.length) {
  const [x, y, z] = cola.pop()!
  const salto = escaleras.get(`${x},${y},${z}`)
  const vecinos: P[] = salto ? [salto] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  for (const v of vecinos) {
    const k = v.join(',')
    if (visto.has(k) || !transitable(...v)) continue
    visto.add(k); cola.push(v)
  }
}
const fallos: string[] = []
for (const o of objetivos as any[]) {
  const [x, y, z] = o.pos
  const ok = o.adyacente ? [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => visto.has(`${x + dx},${y + dy},${z}`)) : visto.has(`${x},${y},${z}`)
  if (!ok && !(o.opcional && !transitable(x, y, z))) fallos.push(`${o.nombre} (${x},${y},${z})`)
}
// En casas: ningún objeto movible (Canary los descarta al cargar)
for (const t of map.tiles.values()) if (t.houseId) for (const it of t.items) if (!flags(it.id).unmove && !flags(it.id).bank) fallos.push(`casa ${t.houseId}: objeto movible ${it.id} en (${t.x},${t.y},${t.z})`)
console.log(`accesibilidad: ${objetivos.length} objetivos, ${fallos.length} fallos, ${visto.size} casillas alcanzables desde la plaza`)
if (fallos.length) { console.error(fallos.slice(0, 40).join('\n')); process.exit(1) }

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [map.rawDescriptions[0] ?? 'Vigilia', 'Vigilia [E3]: edificios, casas y bahía (tools/map-editor/scripts/construir_vigilia.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia'))) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
fs.writeFileSync(path.join(DIR, 'vigilia-house.xml'), serializeHousesXml(casas))
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(registro, null, 1))
let nObj = 0; for (const t of map.tiles.values()) nObj += t.items.length
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas, ${nObj} objetos; ${casas.length} casas con puerta; ` +
  `${registro.estaciones.length} estaciones, ${registro.lockers.length} lockers, ${registro.puestos.length} puestos, arena en bahía ${registro.bahia_arena}; respaldo en ${resp}/${marca}-*`)
