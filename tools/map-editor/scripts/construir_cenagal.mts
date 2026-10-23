// MARISMAS DE CENAGAL: región 3 (nivel 20-30), ampliación al sur de la isla. Plano v1 APROBADO el 23-oct (vault
// OT-MMO/mapas/marismas-cenagal/plano.md, con las decisiones del usuario al final). Modelo: construir_tierras_altas.mts.
// ⚠ 24-oct: la región se SEPARÓ 450 casillas al sur de las regiones 1-2 con mover_cenagal.mts (dy = 450, tramo de tránsito
// nuevo). Este script sigue escribiendo las coordenadas ORIGINALES (y 1487-1756): para reconstruir desde cero, correrlo y
// DESPUÉS mover_cenagal.mts. Las coordenadas de abajo y las del plano.lua que genera son las de antes del desplazamiento.
// Se aplica UNA vez sobre el mapa con [TIERRASALTAS] (marca «[CENAGAL]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_cenagal.mts [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/cenagal/plano.lua (puntos, nodos y áreas que usan los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. Calzada Vieja: 3 de ancho sobre la ría (x 1399-1401, y 1487-1520), piedra y tablones con barandilla; Torre del
//      Peaje en un islote (mirador en el piso 6); camino de ribera desde el puente del Molino; carteles y farolas.
//   2. La isla sur: suelo de ciénaga (barro 9700, hierba, barro hondo 10605) y charcas de swamp (4680/4691: NO se pisan)
//      por zonas: Juncales (dos lóbulos), Turberas (con dos cortes hondos que bajan a fosos del piso 8), Lodazal de los
//      Ojos, Canales de los Anguileros (canales y palafitos), Bosque Ahogado (campanario e islote de Tragajuncos).
//   3. Juncobruma: palafitos sobre agua, pasarelas de tablas, plaza 9 × 9 con hoguera y tablón, posada La Garza Tersa
//      (zona protegida, hogar n.º 5), herbolaria, curtiduría, casa de la hermana, tienda de Fenna, muelle de la barca.
//   4. Cueva Ojos del Fango (pisos 8-10): salas y túneles de 3, dos bajadas entre cada par de pisos, El Ojo al fondo,
//      boca con dos ojos de barro (agujeros) y salida de cuerda (solo subir, Lua) al Bosque Ahogado.
//   5. Vegetación, nodos de misiones, zonas 60-68, spawns (vigilia-monster.xml) y comprobaciones (BFS desde el templo).
// La Abadía Sumergida NO va aquí: es una plantilla instanciada (construir_abadia.mts).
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
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`) || (SALIDA && SALIDA.includes(`${path.sep}server${path.sep}`))) throw new Error('nunca sobre server/')
const PLANO_LUA = path.join(RAIZ, 'server/scripts/cenagal/plano.lua')

let semilla = 20261023
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (como construir_tierras_altas.mts) ──────────────────────────────────────────────────────────────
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
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some(d => d.includes('[TIERRASALTAS]'))) { console.error(`${MAPA} no tiene [TIERRASALTAS]`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[CENAGAL]'))) { console.error(`${MAPA} ya tiene las Marismas de Cenagal. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Marismas de Cenagal')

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
function tejadoMadera(r: R, z: number) {   // a dos aguas por el lado largo (rematar_edificios.mts le pone los bordes)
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
// ruido de valor determinista (no depende de Math.random: así cambiar el orden no mueve las charcas)
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, esc: number, s: number) => {
  const fx = x / esc, fy = y / esc, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
  const a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s)
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
}
const fbm = (x: number, y: number, s: number) => 0.6 * ruido(x, y, 9, s) + 0.3 * ruido(x, y, 4, s + 7) + 0.1 * ruido(x, y, 2, s + 13)
const enPoli = (poly: [number, number][], x: number, y: number) => {
  let c = false
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j]
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) c = !c
  }
  return c
}
for (const [id, fc] of [[1956, 'north'], [1954, 'south'], [485, 'down'], [385, 'down']] as [number, string][])
  if (cambioPiso.get(id) !== fc) throw new Error(`floorchange inesperado en ${id}: ${cambioPiso.get(id)}`)

const saltos = new Map<string, P>()       // casilla que cambia de piso al pisarla → dónde deja (forzado)
const extras = new Map<string, P[]>()     // movimientos ADEMÁS de andar (subir por una escala)
const reservado = new Set<string>()       // «x,y,z» sin vegetación ni spawn
const reservar = (x: number, y: number, z = 7, r = 0) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(x + dx, y + dy, z)) }
const LUCES: P[] = []                     // fuentes de luz (los Ecos de Ceniza solo salen lejos de ellas)

// ══ 0. Puntos y geometría del plano (vault: plano.md §1-§4) ═══════════════════════════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const EMBARCADERO: P = [1400, 1486, 7]
const CALZADA_X = [1399, 1400, 1401], CALZADA_Y0 = 1487, CALZADA_Y1 = 1520
const TORRE = rect(1392, 1499, 1397, 1505), PUERTA_TORRE: [number, number] = [1397, 1502]
const RAMPA_TORRE: [number, number] = [1394, 1501]
const COSTA: [number, number][] = [[1250, 1532], [1290, 1517], [1340, 1519], [1384, 1521], [1420, 1518], [1470, 1522], [1520, 1531], [1556, 1556],
  [1566, 1600], [1562, 1650], [1546, 1700], [1512, 1736], [1450, 1749], [1380, 1751], [1310, 1744], [1266, 1722], [1241, 1682], [1235, 1622], [1238, 1572]]
const ZONAS_POLI: Record<string, [number, number][]> = {
  juncalesO: [[1290, 1524], [1368, 1522], [1368, 1585], [1300, 1590], [1285, 1560]],
  juncalesE: [[1432, 1522], [1500, 1526], [1520, 1560], [1505, 1592], [1432, 1590]],
  turberas: [[1242, 1590], [1345, 1588], [1350, 1690], [1262, 1694], [1240, 1640]],
  lodazal: [[1355, 1596], [1450, 1596], [1452, 1672], [1355, 1672]],
  canales: [[1456, 1596], [1556, 1600], [1560, 1660], [1540, 1690], [1458, 1676]],
  bosque: [[1268, 1698], [1352, 1678], [1460, 1680], [1530, 1690], [1515, 1732], [1440, 1746], [1330, 1744], [1270, 1722]],
}
const PUEBLO = rect(1369, 1518, 1431, 1567)
const zonaDe = (x: number, y: number) => {
  if (dentroR(PUEBLO, x, y)) return 'pueblo'
  const wx = x + (ruido(x, y, 7, 31) - 0.5) * 6, wy = y + (ruido(x, y, 7, 37) - 0.5) * 6
  for (const [n, p] of Object.entries(ZONAS_POLI)) if (enPoli(p, wx, wy)) return n
  return 'cieno'
}
// Juncobruma
const J = {
  ns: rect(1399, 1521, 1401, 1566),            // pasarela principal norte-sur (sigue a la calzada)
  eo: rect(1371, 1544, 1429, 1546),            // pasarela principal este-oeste
  sur: rect(1386, 1562, 1424, 1563),           // pasarela del sur
  plaza: rect(1396, 1541, 1404, 1549),
  muelle: rect(1418, 1519, 1427, 1523), aMuelle: rect(1402, 1524, 1421, 1525),
  posada: rect(1374, 1528, 1386, 1541), porchePosada: rect(1379, 1542, 1382, 1543), puertaPosada: [1380, 1541] as [number, number],
  mirela: rect(1405, 1533, 1414, 1541), porcheMirela: rect(1408, 1542, 1411, 1543), puertaMirela: [1409, 1541] as [number, number],
  almacen: rect(1417, 1531, 1424, 1538), porcheAlmacen: rect(1419, 1539, 1421, 1543), puertaAlmacen: [1420, 1538] as [number, number],
  aldonza: rect(1388, 1552, 1396, 1560), porcheAldonza: rect(1397, 1555, 1398, 1557), puertaAldonza: [1396, 1556] as [number, number],
  bastian: rect(1407, 1550, 1416, 1559), porcheBastian: rect(1410, 1560, 1413, 1561), puertaBastian: [1411, 1559] as [number, number],
  fenna: rect(1372, 1547, 1381, 1556),
  casita: rect(1388, 1528, 1395, 1535), porcheCasita: rect(1396, 1531, 1398, 1532), puertaCasita: [1395, 1531] as [number, number],
}
const HOGUERA_PLAZA: [number, number] = [1398, 1548]
const TABLON: P = [1403, 1542, 7]
const HOGAR: P = [1381, 1538, 7]
const NPC: Record<string, P> = {
  Ruy: [1395, 1503, 7], Sabela: [1377, 1531, 7], Mirela: [1409, 1536, 7], Bastian: [1411, 1554, 7], Ulme: [1425, 1521, 7],
  Aldonza: [1391, 1555, 7], Fenna: [1377, 1553, 7], Ivo: [1313, 1596, 7],
}
// Caminos de tablas (2-3 de ancho) y tramos finales sin camino (R4)
const TABLAS: { nombre: string; pts: [number, number][]; radio: number }[] = [
  { nombre: 'Pasarela del Lodazal', radio: 1.0, pts: [[1400, 1566], [1401, 1584], [1402, 1600], [1403, 1618], [1404, 1634]] },
  { nombre: 'Pasarela de las Turberas', radio: 1.0, pts: [[1401, 1590], [1380, 1591], [1360, 1592], [1340, 1593], [1322, 1594]] },
  { nombre: 'Pasarela de los Canales', radio: 1.0, pts: [[1403, 1600], [1428, 1603], [1450, 1607], [1470, 1614], [1488, 1621]] },
  { nombre: 'Pasarela del Bosque', radio: 1.0, pts: [[1404, 1645], [1403, 1660], [1401, 1676]] },
  { nombre: 'Pasarela del islote', radio: 0.8, pts: [[1472, 1682], [1490, 1690], [1503, 1696]] },
  { nombre: 'Pasarela de los Juncales (oeste)', radio: 1.0, pts: [[1371, 1545], [1356, 1548], [1340, 1552]] },
  { nombre: 'Pasarela de los Juncales (este)', radio: 1.0, pts: [[1429, 1545], [1445, 1548], [1460, 1553]] },
  { nombre: 'Camino de ribera', radio: 1.2, pts: [[1421, 1397], [1414, 1420], [1409, 1445], [1404, 1468], [1400, 1485]] },
]
const SENDAS: [number, number][][] = [
  [[1401, 1676], [1402, 1700], [1402, 1720]], [[1401, 1676], [1435, 1679], [1472, 1682]], [[1322, 1594], [1305, 1615], [1290, 1640]],
  [[1488, 1621], [1508, 1626], [1525, 1630]], [[1340, 1552], [1320, 1562], [1305, 1572]], [[1460, 1553], [1480, 1562], [1495, 1575]],
  [[1290, 1640], [1300, 1660], [1318, 1670]], [[1503, 1696], [1510, 1699]], [[1404, 1634], [1404, 1639]],
  [[1340, 1593], [1335, 1575], [1325, 1565]], [[1450, 1607], [1452, 1580], [1462, 1570]], [[1401, 1676], [1378, 1688]],
]
const CAMPO_IVO = { cx: 1312, cy: 1599, r: 6 }
const CAMPO_ANGUILERO = { cx: 1512, cy: 1648, r: 6 }
const COSME = rect(1523, 1627, 1531, 1634), PUERTA_COSME: [number, number] = [1523, 1630]
const CAMPANARIO = rect(1399, 1721, 1405, 1727), PUERTA_CAMPANARIO: [number, number] = [1402, 1721]
const PORTAL_ABADIA: P = [1402, 1724, 7]
const ISLOTE = { cx: 1515, cy: 1702, r: 4 }
const TRAGAJUNCOS: P = [1515, 1702, 7]
const BOCA: [number, number][] = [[1404, 1641], [1405, 1641]]          // los dos ojos de barro (agujeros 385)
const FOSOS = [{ c: [1272, 1652] as [number, number], baja: [1272, 1662] as [number, number] }, { c: [1318, 1668] as [number, number], baja: [1318, 1678] as [number, number] }]   // 485 deja al NORTE (y-1): el foso queda al norte de la bajada
const SALIDA_CUERDA: P = [1378, 1690, 7]

// Cueva (pisos 8-10): salas y túneles
type Sala = { nombre: string; c: [number, number]; r: number }
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [
      { nombre: 'bajada de los ojos', c: [1404, 1637], r: 4.5 }, { nombre: 'garganta oeste', c: [1384, 1626], r: 6 },
      { nombre: 'garganta este', c: [1424, 1622], r: 6 }, { nombre: 'sala de las sanguijuelas', c: [1370, 1650], r: 6.5 },
      { nombre: 'sala de las escolopendras', c: [1432, 1652], r: 6 }, { nombre: 'charca del sur', c: [1400, 1664], r: 6.5 },
      { nombre: 'callejón del turbero', c: [1360, 1612], r: 4 },
    ],
    tuneles: [[[1404, 1637], [1394, 1632], [1384, 1626]], [[1404, 1637], [1414, 1630], [1424, 1622]], [[1384, 1626], [1376, 1638], [1370, 1650]],
      [[1424, 1622], [1430, 1637], [1432, 1652]], [[1370, 1650], [1386, 1660], [1400, 1664]], [[1432, 1652], [1416, 1660], [1400, 1664]],
      [[1384, 1626], [1370, 1618], [1360, 1612]]],
  },
  9: {
    salas: [
      { nombre: 'raíz del este', c: [1432, 1656], r: 6 }, { nombre: 'raíz del oeste', c: [1370, 1648], r: 6 },
      { nombre: 'bóveda de raíces', c: [1400, 1630], r: 7 }, { nombre: 'nido de escarabajos', c: [1446, 1626], r: 5.5 },
      { nombre: 'galería ahogada', c: [1380, 1672], r: 6.5 }, { nombre: 'raíces del sur', c: [1418, 1676], r: 6 },
      { nombre: 'callejón de las mediciones', c: [1354, 1628], r: 4.5 },
    ],
    tuneles: [[[1432, 1656], [1418, 1642], [1400, 1630]], [[1370, 1648], [1384, 1638], [1400, 1630]], [[1400, 1630], [1424, 1626], [1446, 1626]],
      [[1370, 1648], [1374, 1660], [1380, 1672]], [[1380, 1672], [1400, 1676], [1418, 1676]], [[1418, 1676], [1426, 1666], [1432, 1656]],
      [[1370, 1648], [1360, 1638], [1354, 1628]]],
  },
  10: {
    salas: [
      { nombre: 'bajada del oeste', c: [1380, 1672], r: 5.5 }, { nombre: 'bajada del este', c: [1418, 1676], r: 5 },
      { nombre: 'El Ojo', c: [1400, 1652], r: 6.3 }, { nombre: 'cámara de ceniza', c: [1372, 1636], r: 5 },
      { nombre: 'cámara de los turberos', c: [1430, 1640], r: 5 }, { nombre: 'pozo de la cuerda', c: [1378, 1690], r: 3.5 },
    ],
    tuneles: [[[1380, 1672], [1390, 1662], [1400, 1652]], [[1418, 1676], [1410, 1664], [1400, 1652]], [[1400, 1652], [1386, 1644], [1372, 1636]],
      [[1400, 1652], [1416, 1646], [1430, 1640]], [[1380, 1672], [1379, 1681], [1378, 1690]], [[1430, 1640], [1426, 1660], [1418, 1676]]],
  },
}
const ENLACES: P[] = [[1432, 1658, 8], [1370, 1653, 8], [1380, 1675, 9], [1418, 1679, 9]]   // 485 en (x,y,z) → (x,y-1,z+1); 1954 en z+1 sube a (x,y+1,z)
const OJO_C = CUEVA[10].salas[2].c
const CUERDA: P = [1376, 1691, 10]                                                       // salida de cuerda (Lua: AID_CUERDA)

// ══ 1. La isla sur: tierra, zonas, agua ═══════════════════════════════════════════════════════════════════════════
const tierra = new Set<string>()
for (let y = 1512; y <= 1756; y++) for (let x = 1228; x <= 1572; x++) {
  const wx = x + (ruido(x, y, 11, 3) - 0.5) * 8, wy = y + (ruido(x, y, 11, 5) - 0.5) * 8
  if (enPoli(COSTA, wx, wy)) tierra.add(k2(x, y))
}
for (const k of tierra) { const [x, y] = de(k); const t = T(x, y, 7); if (t && brochaDe(x, y) !== 'sea') throw new Error(`(${x},${y},7) ya tenía tierra`) }
const zona = new Map<string, string>()
for (const k of tierra) { const [x, y] = de(k); zona.set(k, zonaDe(x, y)) }
// lo que no se inunda nunca: pasarelas (con margen), sendas, campamentos, edificios, bocas
const tablas = new Set<string>()
for (const c of TABLAS) for (const k of franja(c.pts, c.radio)) tablas.add(k)
for (const r of [J.ns, J.eo, J.sur, J.plaza, J.muelle, J.aMuelle, J.porchePosada, J.porcheMirela, J.porcheAlmacen, J.porcheAldonza, J.porcheBastian, J.porcheCasita, J.fenna,
  J.posada, J.mirela, J.almacen, J.aldonza, J.bastian, J.casita]) for (const [x, y] of celdas(r)) tablas.add(k2(x, y))
const sendas = new Set<string>()
for (const s of SENDAS) for (const k of franja(s, 1.4)) sendas.add(k)
const seco = new Set<string>()       // casillas de tierra que deben quedar secas
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const k of tablas) seco.add(k)
for (const k of sendas) seco.add(k)
for (const k of [...tablas].filter(k => !dentroR(PUEBLO, ...de(k)))) { const [x, y] = de(k); for (const [dx, dy] of N8) seco.add(k2(x + dx, y + dy)) }
secoR(CAMPO_IVO.cx, CAMPO_IVO.cy, CAMPO_IVO.r + 1); secoR(CAMPO_ANGUILERO.cx, CAMPO_ANGUILERO.cy, CAMPO_ANGUILERO.r + 1)
for (const [x, y] of celdas(rect(COSME.x0 - 2, COSME.y0 - 1, COSME.x1 + 1, COSME.y1 + 1))) seco.add(k2(x, y))
for (const [x, y] of celdas(rect(CAMPANARIO.x0 - 1, CAMPANARIO.y0 - 3, CAMPANARIO.x1 + 1, CAMPANARIO.y1 + 1))) seco.add(k2(x, y))
secoR(ISLOTE.cx, ISLOTE.cy, ISLOTE.r); secoR(1404, 1640, 3); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2)
for (const f of FOSOS) secoR(f.baja[0], f.baja[1], 3)

const plano = new Map<string, string>()   // brocha de suelo por casilla (piso 7)
const AGUA = new Set(['swamp', 'dark swamp', 'sea'])
// Canales: una retícula de canales con islotes
const enCanal = (x: number, y: number) => {   // canales que serpentean y se cortan (vados), no una cuadrícula
  const a = Math.abs(((y - 1600 + (ruido(x, y, 17, 41) - 0.5) * 16) % 14 + 14) % 14 - 7) < 1.5 && ruido(x, y, 8, 45) < 0.72
  const b = Math.abs(((x - 1460 + (ruido(x, y, 17, 43) - 0.5) * 18) % 21 + 21) % 21 - 10.5) < 1.3 && ruido(x, y, 8, 47) < 0.62
  return a || b || fbm(x, y, 49) > 0.76
}
for (const k of tierra) {
  const [x, y] = de(k), z = zona.get(k)!, n = fbm(x, y, 11), m = ruido(x, y, 5, 17)
  let s: string
  switch (z) {
    case 'juncalesO': case 'juncalesE': s = n > 0.66 ? 'swamp' : m < 0.55 ? 'grass' : 'dirt mud'; break
    case 'turberas': s = n > 0.74 ? 'swamp' : m < 0.6 ? 'light swampdirt' : 'dirt mud'; break
    case 'lodazal': s = n > 0.72 ? 'swamp' : m < 0.62 ? 'muddy floor' : 'dirt mud'; break
    case 'canales': s = enCanal(x, y) ? 'swamp' : m < 0.7 ? 'dirt mud' : 'grass'; break
    case 'bosque': s = n > 0.6 ? 'dark swamp' : m < 0.75 ? 'dirt mud' : 'muddy floor'; break
    case 'pueblo': s = 'dark swamp'; break
    default: s = n > 0.7 ? 'swamp' : m < 0.45 ? 'grass' : 'dirt mud'
  }
  if (AGUA.has(s) && seco.has(k)) s = z === 'lodazal' || z === 'bosque' ? 'dirt mud' : z === 'turberas' ? 'light swampdirt' : 'dirt mud'
  // la costa: barro arenoso en la orilla de la ría (no en el pueblo)
  if (!AGUA.has(s) && z !== 'pueblo' && N8.some(([dx, dy]) => !tierra.has(k2(x + dx, y + dy)))) s = 'muddy sand'
  plano.set(k, s)
}
// el pueblo: todo agua salvo las tablas
for (const k of tablas) if (plano.has(k) || dentroR(PUEBLO, ...de(k))) plano.set(k, 'wooden floor')
// los fosos de las turberas: el corte hondo se ve como tierra removida alrededor de la bajada
for (const f of FOSOS) for (let dy = -4; dy <= 4; dy++) for (let dx = -5; dx <= 5; dx++) { const k = k2(f.baja[0] + dx, f.baja[1] + dy); if (plano.has(k) && !tablas.has(k)) plano.set(k, 'dirt mud') }
// islote de Tragajuncos: tierra firme en medio del agua negra
for (let dy = -ISLOTE.r - 3; dy <= ISLOTE.r + 3; dy++) for (let dx = -ISLOTE.r - 3; dx <= ISLOTE.r + 3; dx++) {
  const k = k2(ISLOTE.cx + dx, ISLOTE.cy + dy); if (!plano.has(k) || seco.has(k) && Math.hypot(dx, dy) > ISLOTE.r) continue
  plano.set(k, Math.hypot(dx, dy) <= ISLOTE.r ? 'dirt mud' : 'dark swamp')
}
for (const k of sendas) if (plano.has(k) && AGUA.has(plano.get(k)!)) plano.set(k, 'dirt mud')

// Conectividad: todo lo pisable de la isla se alcanza desde la llegada de la calzada; los trozos sueltos se unen con
// un puente de tablas (≥ 12 casillas) o se inundan (los más pequeños).
const pisaP = (k: string) => plano.has(k) && !AGUA.has(plano.get(k)!)
for (let vuelta = 0; vuelta < 60; vuelta++) {
  const alcance = new Set<string>([k2(1400, 1521)]); const cola = [k2(1400, 1521)]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!alcance.has(v) && pisaP(v)) { alcance.add(v); cola.push(v) } } }
  // componentes sueltas
  const visto = new Set<string>(); let cambio = false
  const lista = [...plano.keys()].filter(k => pisaP(k) && !alcance.has(k)).sort()
  for (const k0 of lista) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!visto.has(v) && pisaP(v) && !alcance.has(v)) { visto.add(v); comp.push(v) } } }
    if (comp.length < 12) { for (const c of comp) if (!seco.has(c)) plano.set(c, zona.get(c) === 'bosque' ? 'dark swamp' : 'swamp'); cambio = true; continue }
    // puente: de la casilla de la componente más cercana a lo alcanzado, en línea (primero x, luego y)
    let mejor: [string, string, number] | null = null
    const muestra = comp.filter((_, i) => i % 3 === 0)
    for (const c of muestra) {
      const [cx, cy] = de(c)
      for (let r = 1; r <= 14 && !(mejor && mejor[2] <= r); r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue
        const v = k2(cx + dx, cy + dy)
        if (alcance.has(v) && (!mejor || Math.abs(dx) + Math.abs(dy) < mejor[2])) mejor = [c, v, Math.abs(dx) + Math.abs(dy)]
      }
    }
    if (!mejor) { for (const c of comp) if (!seco.has(c)) plano.set(c, 'swamp'); cambio = true; continue }
    let [x, y] = de(mejor[0]); const [tx, ty] = de(mejor[1])
    while (x !== tx || y !== ty) {
      if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y)
      const k = k2(x, y); if (plano.has(k) && AGUA.has(plano.get(k)!)) { plano.set(k, 'wooden floor'); suma('puentes_de_tablas') }
    }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano) { const [x, y] = de(k); suelo(x, y, 7, s) }
suma('casillas_isla_z7', tierra.size)

// ══ 2. Calzada Vieja, torre, ría y ribera ═════════════════════════════════════════════════════════════════════════
const calzadaSuelo = (y: number) => (y - CALZADA_Y0) % 10 < 6 ? 'cobblestone' : 'wooden floor'
for (let y = CALZADA_Y0; y <= CALZADA_Y1; y++) for (let x = 1398; x <= 1402; x++) { suelo(x, y, 7, calzadaSuelo(y)); if (CALZADA_X.includes(x)) reservar(x, y) }
// islote de la torre y la torre (piedra), con el mirador en el piso 6
for (let y = TORRE.y0 - 2; y <= TORRE.y1 + 2; y++) for (let x = TORRE.x0 - 2; x <= TORRE.x1; x++) {
  if (T(x, y, 7) && brochaDe(x, y) !== 'sea') continue
  suelo(x, y, 7, dentroR(TORRE, x, y) ? 'stone floor' : 'rocky ground')   // «mountain» (roca alta de 2×2) dejaba un hueco negro pegado al muro
}
suelo(1398, PUERTA_TORRE[1], 7, 'stone floor')
for (const [x, y] of celdas(TORRE)) suelo(x, y, 6, 'stone floor')
// la ría: mar entre las dos orillas y alrededor de la isla nueva (combinar_mundo.py rellena el resto)
const nuevaTierra = (x: number, y: number) => tierra.has(k2(x, y)) || (y >= CALZADA_Y0 && y <= CALZADA_Y1 && x >= 1398 && x <= 1402) || (x >= TORRE.x0 - 2 && x <= TORRE.x1 && y >= TORRE.y0 - 2 && y <= TORRE.y1 + 2)
for (let y = 1484; y <= 1762; y++) for (let x = 1222; x <= 1578; x++) {
  if (T(x, y, 7) || nuevaTierra(x, y)) continue
  let cerca = y <= 1528   // la ría entera, de orilla a orilla
  for (let dy = -4; dy <= 4 && !cerca; dy++) for (let dx = -4; dx <= 4 && !cerca; dx++) if (nuevaTierra(x + dx, y + dy)) cerca = true
  if (cerca) suelo(x, y, 7, 'sea')
}
// camino de ribera: tierra pisada sobre la hierba de la orilla oeste del río, desde el puente del Molino
const ribera = franja(TABLAS.find(t => t.nombre === 'Camino de ribera')!.pts, 1.2)
for (const k of ribera) {
  const [x, y] = de(k); const b = brochaDe(x, y)
  if (y > 1485 || !b || !(b.startsWith('grass') || b === 'sand') || !soloSuelo(x, y) || T(x, y, 7)!.houseId) continue
  suelo(x, y, 7, 'dirt'); reservar(x, y); suma('ribera')
}
mut.borderizeSelection(tocadas)

// ══ 3. Estructuras ════════════════════════════════════════════════════════════════════════════════════════════════
const quitarDeco = (x: number, y: number, z = 7) => { const t = T(x, y, z); if (t) t.items = t.items.filter(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
// 3.1 Calzada: barandilla de valla de madera, farolas en las dos puntas, hueco de la torre
for (let y = CALZADA_Y0; y <= CALZADA_Y1; y++) for (const x of [1398, 1402]) {
  if (x === 1398 && y === PUERTA_TORRE[1]) continue
  if (y === CALZADA_Y0 || y === CALZADA_Y1) { poner(x, y, 7, 2109); LUCES.push([x, y, 7]); continue }
  poner(x, y, 7, 2172)   // valla de madera (pieza vertical del pincel «fence», doodads.xml)
}
reservar(1398, PUERTA_TORRE[1], 7, 0)
// torre: muro de piedra con puerta a la calzada, rampa al mirador (piso 6) y almenas rotas arriba
for (const [x, y] of perimetro(TORRE)) pared(x, y, 7, 'stone wall')
puerta(PUERTA_TORRE[0], PUERTA_TORRE[1], 7)
poner(RAMPA_TORRE[0], RAMPA_TORRE[1], 7, 1956); poner(RAMPA_TORRE[0], RAMPA_TORRE[1] + 1, 7, 1957)
sueloId(RAMPA_TORRE[0], RAMPA_TORRE[1], 6, 469)
saltos.set(k3(RAMPA_TORRE[0], RAMPA_TORRE[1], 7), [RAMPA_TORRE[0], RAMPA_TORRE[1] - 1, 6]); saltos.set(k3(RAMPA_TORRE[0], RAMPA_TORRE[1], 6), [RAMPA_TORRE[0], RAMPA_TORRE[1] + 1, 7])
for (const [x, y] of perimetro(TORRE)) if (!(x === RAMPA_TORRE[0] && y === RAMPA_TORRE[1])) pared(x, y, 6, 'short stone wall')   // pretil del mirador («broken wall» no tiene piezas de muro: no ponía nada)
poner(1396, 1500, 7, 2930 + 1 - 1 === 2930 ? 2110 : 2110); LUCES.push([1396, 1500, 7])   // brasero del peajero
poner(1396, 1504, 6, 2742); poner(1393, 1504, 6, 2115); LUCES.push([1393, 1504, 6])
for (const [x, y] of celdas(interiorDe(TORRE))) reservar(x, y, 7, 0)
// carteles del embarcadero, de llegada y del cruce
cartel(1397, 1485, 'Calzada Vieja: a Juncobruma y las Marismas de Cenagal. Niveles 20 a 30. Hay caimanes en la ria.')
cartel(1398, 1522, 'Bienvenido a Juncobruma. Posada La Garza Tersa al oeste de la plaza. Barca a Vigilia en el muelle del este.')
cartel(1402, 1567, 'Al sur: Lodazal de los Ojos y la cueva. Al oeste: Turberas. Al este: Canales de los Anguileros.')
for (const p of [[1397, 1485], [1398, 1522], [1402, 1567]]) reservar(p[0], p[1], 7, 0)
// poste de la barca en la orilla sur de Vigilia, junto al puerto (npcs/cenagal.lua: actionid 45311 → barca a Juncobruma)
const libreVigilia = (x: number, y: number) => { const b = brochaDe(x, y); return !!b && (b.startsWith('grass') || b === 'sand' || b === 'dirt') && soloSuelo(x, y) && !T(x, y, 7)!.houseId }
let POSTE_VIGILIA: P | null = null, LLEGADA_VIGILIA: P | null = null   // el poste y, pegada a él, donde deja la barca
for (let r = 0; r <= 6 && !POSTE_VIGILIA; r++) for (let dy = -r; dy <= r && !POSTE_VIGILIA; dy++) for (let dx = -r; dx <= r && !POSTE_VIGILIA; dx++) {
  const x = 1521 + dx, y = 1478 + dy
  if (!libreVigilia(x, y)) continue
  for (const [ex, ey] of [[0, -1], [-1, 0], [1, 0], [0, 1]]) if (libreVigilia(x + ex, y + ey)) { POSTE_VIGILIA = [x, y, 7]; LLEGADA_VIGILIA = [x + ex, y + ey, 7]; break }
}
if (!POSTE_VIGILIA || !LLEGADA_VIGILIA) throw new Error('sin sitio para el poste de la barca en Vigilia')
reservar(LLEGADA_VIGILIA[0], LLEGADA_VIGILIA[1], 7, 0)
poner(POSTE_VIGILIA[0], POSTE_VIGILIA[1], 7, 2012, { text: 'Barca de Ulme a Juncobruma (20 monedas). Usa el poste para llamarle.', actionId: 45311 })

// 3.2 Juncobruma: palafitos (entramado de madera, tejado de madera), porches, plaza, muelle, luces
function palafito(r: R, puertaEn: [number, number], muro = 'framework wall', pz = false) {
  for (const [x, y] of celdas(r)) { suelo(x, y, 7, 'wooden floor'); quitarDeco(x, y) }
  muros(r, 7, muro); puerta(puertaEn[0], puertaEn[1], 7); tejadoMadera(r, 6)
  for (const [x, y] of celdas(r)) { reservar(x, y, 7, 0); if (pz && dentroR(interiorDe(r), x, y)) T(x, y, 7)!.flags |= 1 }
  reservar(puertaEn[0], puertaEn[1], 7, 1)
}
const tocadas2: { x: number; y: number; z: number }[] = []
palafito(J.posada, J.puertaPosada, 'framework wall', true)
palafito(J.mirela, J.puertaMirela); palafito(J.almacen, J.puertaAlmacen); palafito(J.aldonza, J.puertaAldonza)
palafito(J.bastian, J.puertaBastian); palafito(J.casita, J.puertaCasita)
mut.borderizeSelection(tocadas)
for (const r of [J.posada, J.mirela, J.almacen, J.aldonza, J.bastian, J.casita]) for (const [x, y] of celdas(r)) tocadas2.push({ x, y, z: 6 })
const mesa = (x: number, y: number) => mut.paintTable(x, y, 7, tb('wooden counter'))
const lamparaN = (x: number, y: number) => { poner(x, y, 7, 2910); LUCES.push([x, y, 7]) }   // lámpara colgada en muro norte
const lamparaO = (x: number, y: number) => { poner(x, y, 7, 2908); LUCES.push([x, y, 7]) }   // en muro oeste
// Rellena los bordes de una sala (casillas pegadas al muro, lejos de la puerta) hasta la densidad de Tibia (I1)
function amueblar(r: R, puertaEn: [number, number], lista: number[], densidad = 0.6) {
  const int = interiorDe(r), area = (int.x1 - int.x0 + 1) * (int.y1 - int.y0 + 1)
  const cuenta = () => celdas(int).reduce((a, [x, y]) => a + T(x, y, 7)!.items.filter(i => !flags(i.id).bank && !reg.borderItemIds.has(i.id)).length, 0)
  const libreI = (x: number, y: number) => dentroR(int, x, y) && !T(x, y, 7)!.items.some(i => flags(i.id).unpass)
  const dentro0: [number, number] = [puertaEn[0] + (puertaEn[0] === r.x0 ? 1 : puertaEn[0] === r.x1 ? -1 : 0), puertaEn[1] + (puertaEn[1] === r.y0 ? 1 : puertaEn[1] === r.y1 ? -1 : 0)]
  const alcanzables = () => { const v = new Set([k2(...dentro0)]); const c = [dentro0]; while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) { const k = k2(x + dx, y + dy); if (!v.has(k) && libreI(x + dx, y + dy)) { v.add(k); c.push([x + dx, y + dy]) } } } return v.size }
  const anillo = (x: number, y: number) => Math.min(x - int.x0, int.x1 - x, y - int.y0, int.y1 - y)
  const cand = celdas(int).filter(([x, y]) => anillo(x, y) <= 1 && Math.hypot(x - puertaEn[0], y - puertaEn[1]) > 2.5 && soloSuelo(x, y) && ![...Object.values(NPC), HOGAR].some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) <= 1 && p[2] === 7))
  cand.sort((a, b) => anillo(...a) - anillo(...b))
  for (const [x, y] of cand) {
    if (cuenta() >= densidad * area) break
    const antes = alcanzables(), id = elegir(lista)
    poner(x, y, 7, id)
    if (flags(id).unpass && alcanzables() < antes - 1) T(x, y, 7)!.items.pop()   // no encierra nada
  }
}
// posada La Garza Tersa (13 × 14): barra con toneles, mesas, jergones, hogar libre, la jaula de la garza vacía
{
  const P0 = J.posada
  for (let x = 1375; x <= 1385; x++) mesa(x, 1532)
  poner(1375, 1529, 7, 2520); poner(1379, 1529, 7, 2521); poner(1376, 1529, 7, 2535)
  mesa(1377, 1537); mesa(1378, 1537); poner(1377, 1536, 7, 2360); poner(1378, 1536, 7, 2360); poner(1377, 1538, 7, 2358); poner(1378, 1538, 7, 2358)
  poner(1385, 1538, 7, 2518); poner(1385, 1539, 7, 2516); poner(1385, 1536, 7, 2518); poner(1385, 1537, 7, 2516)
  poner(1375, 1540, 7, 5484); poner(1376, 1540, 7, 5484)
  poner(1383, 1536, 7, 2975)                                       // la jaula de la garza (vacía hasta «La garza tersa»)
  lamparaN(1377, P0.y0); lamparaN(1383, P0.y0); lamparaO(P0.x0, 1532); lamparaO(P0.x0, 1538)
  poner(1380, P0.y0, 7, 2597, { text: 'La Garza Tersa. Sabela da cama, sopa y anguila ahumada. Di hogar para despertar aqui con la Piedra de Hogar.' })
  poner(J.puertaPosada[0] + 2, J.puertaPosada[1] + 1, 7, 5366)    // letrero colgado por fuera, al sur del muro
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
// herbolaria de Mirela: estantes, caldero, plantas secas, mostrador
{
  const r = J.mirela
  for (let x = 1406; x <= 1413; x++) mesa(x, 1537)
  poner(1413, 1534, 7, 2084 in {} ? 2084 : 9516); poner(1406, 1534, 7, 2006); poner(1411, 1534, 7, 2525)
  poner(1407, 1534, 7, 3687); poner(1412, 1538, 7, 3686); poner(1406, 1539, 7, 2520)
  lamparaN(1408, r.y0); lamparaN(1412, r.y0); lamparaO(r.x0, 1538)
  poner(1410, r.y0, 7, 2597, { text: 'Hierbas de Mirela: antidoto, pociones y lo que la cienaga da. Compro sanguijuelas y flores.' })
  poner(J.puertaMirela[0] + 2, J.puertaMirela[1] + 1, 7, 5362)
}
// curtiduría de Bastián: pieles colgadas, tina, mesa de trabajo
{
  const r = J.bastian
  for (let x = 1408; x <= 1415; x++) mesa(x, 1555)
  poner(1408, 1551, 7, 2523); poner(1415, 1551, 7, 2523); poner(1415, 1558, 7, 2520); poner(1408, 1558, 7, 2742)
  lamparaN(1409, r.y0); lamparaN(1414, r.y0); lamparaO(r.x0, 1556); poner(1412, r.y0, 7, 2671)
  poner(1410, r.y0, 7, 2597 + 0, { text: 'Curtiduria de Bastian. Reparo lo roto y compro pieles de caiman.' })
  poner(J.puertaBastian[0] + 2, J.puertaBastian[1] + 1, 7, 5383)
}
// casa de la hermana Aldonza: austera, un reclinatorio y velas
{
  const r = J.aldonza
  poner(1389, 1553, 7, 2518); poner(1389, 1554, 7, 2516); mesa(1393, 1553); poner(1394, 1553, 7, 2360)
  poner(1389, 1559, 7, 17415); poner(1393, 1559, 7, 17415); LUCES.push([1389, 1559, 7]); lamparaN(1392, r.y0)
}
// almacén de turba y casita del anguilero (decorado, se puede entrar)
{
  for (const [x, y, id] of [[1418, 1532, 2523], [1419, 1532, 2523], [1423, 1532, 2521], [1423, 1537, 16667], [1418, 1537, 16667], [1422, 1535, 2742]] as P[]) poner(x, y, 7, id)
  lamparaN(1420, J.almacen.y0)
  for (const [x, y, id] of [[1389, 1529, 2518], [1389, 1530, 2516], [1393, 1529, 2745], [1394, 1534, 2523]] as P[]) poner(x, y, 7, id)
  lamparaN(1391, J.casita.y0)
}
reservar(NPC.Sabela[0], NPC.Sabela[1], 7, 0); reservar(NPC.Mirela[0], NPC.Mirela[1], 7, 0); reservar(NPC.Bastian[0], NPC.Bastian[1], 7, 0); reservar(NPC.Aldonza[0], NPC.Aldonza[1], 7, 0)
amueblar(J.posada, J.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 8550, 9164], 0.36)
amueblar(J.mirela, J.puertaMirela, [3686, 3687, 3691, 2523, 2520, 9164, 8771, 2525], 0.33)
amueblar(J.bastian, J.puertaBastian, [2523, 2742, 5484, 8550, 2521, 2535, 9164, 2520], 0.4)
amueblar(J.aldonza, J.puertaAldonza, [2523, 17416, 2521], 0.2)
// plaza: hoguera de cocina, tablón, bancos; tienda de Fenna; muelle con redes y barriles; farolas en salientes
{
  poner(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1998); LUCES.push([HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7]); reservar(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1)
  reservar(TABLON[0], TABLON[1], 7, 1)
  for (const [x, y] of [[1396, 1541], [1404, 1549], [1396, 1549]]) poner(x, y, 7, 2742 === 0 ? 0 : 2525)
  doodad(1374, 1549, 7, 'garish striped tent'); poner(1380, 1548, 7, 2523); poner(1380, 1549, 7, 8771); poner(1373, 1555, 7, 2523)
  poner(1380, 1555, 7, 2110); LUCES.push([1380, 1555, 7])
  for (const [x, y, id] of [[1418, 1519, 2745], [1419, 1519, 2746], [1427, 1523, 2523], [1426, 1523, 2521], [1418, 1523, 2521]] as P[]) poner(x, y, 7, id)
  poner(1427, 1519, 7, 2109); LUCES.push([1427, 1519, 7])
  cartel(1423, 1523, 'Muelle de Juncobruma. Ulme lleva la barca a Vigilia por poco oro.'); reservar(1423, 1523, 7, 0)
  // farolas en salientes de una casilla junto a las pasarelas (no estrechan el paso)
  const farola = (x: number, y: number) => { suelo(x, y, 7, 'wooden floor'); tocadas.push({ x, y, z: 7 }); poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (const y of [1528, 1536, 1553, 1561]) farola(1398, y)
  for (const x of [1375, 1387, 1415, 1426]) farola(x, 1547)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)

// 3.3 Campamento de los turberos (Ivo), campamento anguilero, palafito de Cosme, campanario, islote
{
  const c = CAMPO_IVO
  doodad(c.cx - 4, c.cy - 3, 7, 'gray striped tent'); doodad(c.cx + 2, c.cy - 4, 7, 'gray striped tent')
  poner(c.cx, c.cy + 2, 7, 1998); LUCES.push([c.cx, c.cy + 2, 7])
  for (const [x, y, id] of [[c.cx + 5, c.cy + 1, 16667], [c.cx + 5, c.cy + 2, 16667], [c.cx - 5, c.cy + 3, 2523], [c.cx + 4, c.cy + 4, 2742], [c.cx - 3, c.cy + 4, 2521]] as P[]) poner(x, y, 7, id)
  const a = CAMPO_ANGUILERO
  doodad(a.cx - 3, a.cy - 3, 7, 'garish striped tent'); poner(a.cx + 1, a.cy, 7, 1998); LUCES.push([a.cx + 1, a.cy, 7])
  for (const [x, y, id] of [[a.cx + 3, a.cy + 2, 2745], [a.cx - 3, a.cy + 3, 2523], [a.cx + 4, a.cy - 2, 2746], [a.cx - 4, a.cy + 1, 6984]] as P[]) poner(x, y, 7, id)
  // palafito de Cosme: entramado oscuro sobre tablas, puerta al oeste
  for (const [x, y] of celdas(COSME)) { suelo(x, y, 7, 'wooden floor'); quitarDeco(x, y) }
  for (let y = COSME.y0 - 1; y <= COSME.y1 + 1; y++) for (const x of [COSME.x0 - 1, COSME.x0 - 2]) if (T(x, y, 7)) { suelo(x, y, 7, 'wooden floor'); quitarDeco(x, y) }
  mut.borderizeSelection(tocadas)
  muros(COSME, 7, 'dark framework wall'); puerta(PUERTA_COSME[0], PUERTA_COSME[1], 7); tejadoMadera(COSME, 6)
  for (const [x, y, id] of [[1529, 1628, 2523], [1530, 1628, 2521], [1525, 1633, 2518], [1525, 1632, 2516], [1529, 1633, 2745]] as P[]) poner(x, y, 7, id)
  poner(1526, COSME.y0, 7, 2910); LUCES.push([1526, COSME.y0, 7])
  for (const [x, y] of celdas(COSME)) reservar(x, y, 7, 0)
  // campanario de la abadía: torre de piedra hundida, puerta al norte, campana en el piso 6
  for (const [x, y] of celdas(CAMPANARIO)) { suelo(x, y, 7, 'stone floor'); quitarDeco(x, y); suelo(x, y, 6, 'stone floor') }
  mut.borderizeSelection(tocadas)
  for (const [x, y] of perimetro(CAMPANARIO)) pared(x, y, 7, 'stone wall')
  puerta(PUERTA_CAMPANARIO[0], PUERTA_CAMPANARIO[1], 7)   // puerta en el muro (un hueco dejaba los postes mal orientados)
  for (const [x, y] of perimetro(CAMPANARIO)) pared(x, y, 6, 'stone wall')
  poner(1402, 1724, 6, 15832)
  for (const [x, y] of [[1400, 1722], [1404, 1722], [1400, 1726], [1404, 1726]] as [number, number][]) poner(x, y, 7, elegir([3115, 3116]))
  for (const [x, y] of celdas(interiorDe(CAMPANARIO))) reservar(x, y, 7, 0)
  reservar(PUERTA_CAMPANARIO[0], PUERTA_CAMPANARIO[1] - 1, 7, 1)
  cartel(PUERTA_CAMPANARIO[0] + 2, PUERTA_CAMPANARIO[1] - 2, 'Campanario de la Abadia Sumergida. Mazmorra de grupo, niveles 26 a 30. Bajo el agua todavia cantan.')
  reservar(PUERTA_CAMPANARIO[0] + 2, PUERTA_CAMPANARIO[1] - 2, 7, 0)
  // islote: huesos y juncos tragados
  for (const [x, y, id] of [[ISLOTE.cx - 2, ISLOTE.cy - 1, 3115], [ISLOTE.cx + 2, ISLOTE.cy + 2, 3116], [ISLOTE.cx + 3, ISLOTE.cy - 2, 3688]] as P[]) poner(x, y, 7, id)
  reservar(TRAGAJUNCOS[0], TRAGAJUNCOS[1], 7, 1)
}

// 3.4 Fosos de las Turberas (piso 8) y cueva Ojos del Fango (pisos 8-10)
const fosos: Set<string>[] = []
for (const f of FOSOS) {
  const s = new Set<string>()
  for (let dy = -7; dy <= 7; dy++) for (let dx = -8; dx <= 8; dx++) {
    const t = Math.atan2(dy, dx), r = 6.5 * (1 + 0.12 * Math.sin(3 * t + f.c[0]) + 0.08 * Math.sin(5 * t + f.c[1]))
    if (Math.hypot(dx * 0.85, dy) <= r) s.add(k2(f.c[0] + dx, f.c[1] + dy))
  }
  for (const [dx, dy] of [[0, -1], [0, 0], [0, 1]]) s.add(k2(f.baja[0] + dx, f.baja[1] + dy))
  for (let y = Math.min(f.baja[1], f.c[1]); y <= Math.max(f.baja[1], f.c[1]); y++) for (const dx of [-1, 0, 1]) s.add(k2(f.baja[0] + dx, y))
  fosos.push(s)
}
const cueva: Record<number, Set<string>> = { 8: new Set(), 9: new Set(), 10: new Set() }
for (const z of [8, 9, 10]) {
  for (const s of CUEVA[z].salas) {
    const r = Math.ceil(s.r) + 1
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const t = Math.atan2(dy, dx), rr = s.r * (1 + 0.12 * Math.sin(3 * t + s.c[0]) + 0.08 * Math.sin(5 * t + s.c[1]))
      if (Math.hypot(dx, dy) <= rr) cueva[z].add(k2(s.c[0] + dx, s.c[1] + dy))
    }
  }
  for (const tun of CUEVA[z].tuneles) for (const k of franja(tun, 1.5)) cueva[z].add(k)
}
for (const [x, y] of BOCA) { cueva[8].add(k2(x, y)); cueva[8].add(k2(x, y + 1)); cueva[8].add(k2(x, y - 1)) }
for (const [x, y, z] of ENLACES) for (const [dx, dy] of [[0, -1], [0, 0], [0, 1]]) { cueva[z].add(k2(x + dx, y + dy)); cueva[z + 1].add(k2(x + dx, y + dy)) }
cueva[10].add(k2(CUERDA[0], CUERDA[1]))
for (const s of fosos) for (const k of s) { const [x, y] = de(k); if (T(x, y, 8)) throw new Error(`(${x},${y},8) ya existía`); suelo(x, y, 8, ruido(x, y, 3, 61) < 0.6 ? 'dirt mud' : 'cave') }
for (const z of [8, 9, 10]) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  suelo(x, y, z, ruido(x, y, 4, 70 + z) > 0.72 ? 'dirt mud' : 'cave')
}
mut.borderizeSelection(tocadas)
suma('cueva_z8', cueva[8].size); suma('cueva_z9', cueva[9].size); suma('cueva_z10', cueva[10].size); suma('fosos_z8', fosos[0].size + fosos[1].size)
// bajadas de los fosos (485 sobre la rampa 1954, como la mina de Hondahierro)
for (const f of FOSOS) {
  const [x, y] = f.baja
  quitarDeco(x, y); sueloId(x, y, 7, 485); poner(x, y, 8, 1954)
  saltos.set(k3(x, y, 7), [x, y - 1, 8]); saltos.set(k3(x, y, 8), [x, y + 1, 7])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
}
// boca de la cueva: dos ojos de barro (agujeros) con escala debajo
for (const [x, y] of BOCA) {
  quitarDeco(x, y); sueloId(x, y, 7, 385); poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
}
cartel(1407, 1639, 'Ojos del Fango. Las galerias bajan tres pisos y no hay luz: lleva antorcha. Se sale por la escala o por la cuerda del fondo.')
reservar(1407, 1639, 7, 0)
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
// salida de cuerda (solo subir): la pone Lua con su actionid; en el mapa, el suelo de cuerda 386
sueloId(CUERDA[0], CUERDA[1], 10, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 10, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
// decoración de la cueva (K8: 0,3-0,4 por casilla, casi todo sin bloquear), ceniza solo en el piso 10, El Ojo
const centrosCueva = new Set<string>()
for (const z of [8, 9, 10]) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
for (const z of [8, 9, 10]) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4) continue
  const r = Math.random()
  if (r < 0.025) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.06) { poner(x, y, z, elegir([4579, 6475, 6480])); suma('escombros_cueva') }
  else if (r < 0.08) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_cueva') }
  else if (z === 9 && r < 0.11) { poner(x, y, z, elegir([21935, 6218])); suma('raices_cueva') }
  else if (z === 10 && r < 0.18) { poner(x, y, z, elegir([2140, 3134, 7349])); suma('ceniza_cueva') }
}
{ // El Ojo: charca gris en el centro (no se pisa), cadáveres de turberos, el cofre del turbero
  const [ox, oy] = OJO_C
  for (let dy = -1; dy <= 1; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 2 && !(dx === 0 && dy === 0 && false)) { sueloId(ox + dx, oy + dy - 3, 10, elegir([4691, 4692, 4693])) }
  for (const [dx, dy, id] of [[-4, 2, 4254], [3, 3, 4271], [-2, 4, 212], [4, -1, 3115]] as [number, number, number][]) if (cueva[10].has(k2(ox + dx, oy + dy))) poner(ox + dx, oy + dy, 10, id)
  poner(ox + 5, oy + 2, 10, 2472)
  for (const s of [CUEVA[8].salas[0], CUEVA[9].salas[2]]) { poner(s.c[0] + 2, s.c[1] - 2, s === CUEVA[8].salas[0] ? 8 : 9, 2110); LUCES.push([s.c[0] + 2, s.c[1] - 2, s === CUEVA[8].salas[0] ? 8 : 9]) }
}

// ══ 4. Vegetación (de lo grande a lo pequeño) y nodos ═════════════════════════════════════════════════════════════
const esAgua = (x: number, y: number) => AGUA.has(plano.get(k2(x, y)) ?? '') || brochaDe(x, y) === 'sea'
const libre7 = (x: number, y: number) => tierra.has(k2(x, y)) && !reservado.has(k3(x, y, 7)) && soloSuelo(x, y) && !tablas.has(k2(x, y)) && !sendas.has(k2(x, y)) && !esAgua(x, y)
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const bloqueable = (x: number, y: number) => libre7(x, y) && !junto(x, y, 1, (a, b) => tablas.has(k2(a, b)) || sendas.has(k2(a, b)) || reservado.has(k3(a, b, 7)))
const noPlantar = new Set<string>()
for (const c of [CAMPO_IVO, CAMPO_ANGUILERO]) secoR(c.cx, c.cy, 0), (() => { for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) noPlantar.add(k2(c.cx + dx, c.cy + dy)) })()
for (let dy = -ISLOTE.r; dy <= ISLOTE.r; dy++) for (let dx = -ISLOTE.r; dx <= ISLOTE.r; dx++) noPlantar.add(k2(ISLOTE.cx + dx, ISLOTE.cy + dy))
const tierraLibre = [...tierra].map(de).filter(([x, y]) => libre7(x, y))
for (const [x, y] of tierraLibre) {
  if (noPlantar.has(k2(x, y)) || !libre7(x, y)) continue
  const z = zona.get(k2(x, y))!, b = brochaDe(x, y), r = Math.random(), agua = junto(x, y, 2, esAgua)
  const puede = bloqueable(x, y)
  if (z === 'bosque') {
    if (puede && r < 0.045) { poner(x, y, 7, elegir([5393, 5395, 5397, 3627, 3628, 3634])); suma('mangles_muertos') }
    else if (r < 0.07 && puede) { poner(x, y, 7, elegir([16381, 16382, 16384])); suma('raigones') }
    else if (r < 0.085 && puede) { doodad(x, y, 7, elegir(['ancient tombstone 1', 'ancient tombstone 2', 'ancient tombstone 3'])); suma('lapidas_hundidas') }
    else if (r < 0.32) { poner(x, y, 7, elegir([4579, 4579, 6475, 21935, 1855, 1857])); suma('deco_suelta') }
  } else if (z === 'turberas') {
    if (puede && agua && r < 0.05) { poner(x, y, 7, elegir([3685, 3688, 3694])); suma('plantas_cienaga') }
    else if (puede && r < 0.07) { poner(x, y, 7, elegir([16667, 16665 + 0, 3635])); suma('montones_turba') }
    else if (r < 0.34) { poner(x, y, 7, elegir([4579, 1855, 1857, 6475, 21935])); suma('deco_suelta') }
  } else if (z === 'canales' || z === 'lodazal') {
    if (puede && agua && r < 0.06) { poner(x, y, 7, elegir([3688, 3689, 3693, 3687])); suma('plantas_cienaga') }
    else if (puede && r < 0.08) { poner(x, y, 7, elegir([5391, 5392, 5394, 3616])); suma('mangles_sauces') }
    else if (r < 0.36) { poner(x, y, 7, elegir(z === 'lodazal' ? [4579, 1855, 6475, 1066 === 0 ? 4579 : 4579] : [6215, 21935, 6217, 6218, 4579])); suma('deco_suelta') }
  } else {   // juncales y cieno
    if (puede && agua && r < 0.07) { poner(x, y, 7, elegir([3688, 3688, 3689, 3690, 3693])); suma('juncos_plantas') }
    else if (puede && r < 0.095) { poner(x, y, 7, elegir([3616, 3616, 5391, 5396, 5398])); suma('sauces_mangles') }
    else if (r < 0.44) { poner(x, y, 7, elegir(b === 'grass' ? [6217, 6218, 6215, 21935, 6217, 4579] : [21935, 6215, 4579, 1855, 6218])); suma('deco_suelta') }
  }
}
// sobre el agua: nenúfares y mangles en el agua del bosque (no cambian nada: el agua ya no se pisa)
for (const k of plano.keys()) {
  const [x, y] = de(k), s = plano.get(k)!
  if (!AGUA.has(s) || dentroR(PUEBLO, x, y, 1) || !soloSuelo(x, y)) continue
  const r = Math.random()
  if (s === 'dark swamp' && r < 0.05) { poner(x, y, 7, elegir([5393, 5395, 5397])); suma('mangles_en_el_agua') }
  else if (s === 'swamp' && r < 0.035 && junto(x, y, 1, (a, b) => !esAgua(a, b))) { poner(x, y, 7, 3689); suma('nenufares') }
}
// Despejar: si la vegetación dejó trozos de tierra encerrados, se quita la deco que bloquea junto a ellos
{
  const pisa7 = (x: number, y: number) => { const t = T(x, y, 7); return !!t && t.items.some(i => flags(i.id).bank) && !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
  for (let vuelta = 0; vuelta < 6; vuelta++) {
    const vis = new Set<string>([k2(1400, 1521)]); const cola: [number, number][] = [[1400, 1521]]
    while (cola.length) { const [x, y] = cola.pop()!; for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!vis.has(v) && (tierra.has(v) || dentroR(PUEBLO, x + dx, y + dy)) && pisa7(x + dx, y + dy)) { vis.add(v); cola.push([x + dx, y + dy]) } } }
    let quitadas = 0
    for (const k of tierra) {
      const [x, y] = de(k); if (vis.has(k) || !pisa7(x, y)) continue
      for (const [dx, dy] of N4) {
        const v = k2(x + dx, y + dy), t = T(x + dx, y + dy, 7)
        if (!t || !tierra.has(v) || reservado.has(k3(x + dx, y + dy, 7)) || dentroR(PUEBLO, x + dx, y + dy, 1)) continue
        if (!t.items.some(i => flags(i.id).bank && !flags(i.id).unpass)) continue
        const antes = t.items.length
        t.items = t.items.filter(i => flags(i.id).bank || reg.borderItemIds.has(i.id) || !flags(i.id).unpass || reg.isWallItem(i.id) || tipoItem.get(i.id) === 'door')
        quitadas += antes - t.items.length
      }
    }
    suma('deco_quitada_para_despejar', quitadas)
    if (!quitadas) break
  }
}
// Nodos de «recoger» (misiones/datos_cenagal.lua los lee de cenagal/plano.lua)
const NODOS: Record<string, { item: number; verbo: string; pos: P[] }> = {}
function nodos(clave: string, item: number, verbo: string, n: number, zonaOk: (x: number, y: number) => boolean, z = 7, sep = 6, conjunto?: Set<string>) {
  if (!flags(item).unmove) throw new Error(`nodo ${clave}: ${item} se puede mover`)
  const lista: P[] = []
  const cand = (conjunto ? [...conjunto].map(de) : tierraLibre).filter(([x, y]) => zonaOk(x, y))
  for (let i = cand.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [cand[i], cand[j]] = [cand[j], cand[i]] }
  for (const [x, y] of cand) {
    if (lista.length >= n) break
    const t = T(x, y, z)
    if (!t || !t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) || reservado.has(k3(x, y, z))) continue
    if (z === 7 && (tablas.has(k2(x, y)) || esAgua(x, y))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some(i => flags(i.id).bank && !flags(i.id).unpass) && !v.items.some(i => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = { item, verbo, pos: lista }
}
const zn = (n: string) => (x: number, y: number) => zona.get(k2(x, y)) === n
const cercaFoso = (x: number, y: number) => FOSOS.some(f => Math.hypot(x - f.baja[0], y - f.baja[1]) <= 9 && Math.hypot(x - f.baja[0], y - f.baja[1]) >= 3)
nodos('turba_gris', 16665, 'Cortando turba gris', 8, cercaFoso, 7, 3)
nodos('pan_turba', 16667, 'Cargando panes de turba', 8, (x, y) => zn('turberas')(x, y) && !cercaFoso(x, y))
nodos('nasa', 2745, 'Revisando la nasa', 8, (x, y) => (zn('juncalesO')(x, y) || zn('juncalesE')(x, y)) && junto(x, y, 2, esAgua))
nodos('junco', 3688, 'Cortando juncos', 10, (x, y) => (zn('juncalesO')(x, y) || zn('juncalesE')(x, y) || zn('cieno')(x, y)) && junto(x, y, 2, esAgua), 7, 5)
nodos('cirio', 17416, 'Recogiendo el cirio', 6, (x, y) => zn('bosque')(x, y) && Math.hypot(x - 1402, y - 1712) < 45)
nodos('mangle', 5397, 'Cortando madera de mangle', 8, (x, y) => zn('bosque')(x, y))
nodos('flor', 3692, 'Recogiendo la flor', 8, (x, y) => (zn('canales')(x, y) || zn('lodazal')(x, y)) && junto(x, y, 2, esAgua))
nodos('jaula_garza', 27948, 'Abriendo la jaula', 1, (x, y) => Math.hypot(x - CAMPO_ANGUILERO.cx, y - CAMPO_ANGUILERO.cy) <= 4.5 && Math.hypot(x - CAMPO_ANGUILERO.cx, y - CAMPO_ANGUILERO.cy) >= 2, 7, 3)
nodos('medicion', 8739, 'Tomando la medida', 5, () => true, 9, 8, cueva[9])
nodos('agua_ojo', 5418,   // burbujas (2185 son rejas, mal orientadas; 1066 «mud stain» tiene floorchange down)
  'Llenando el frasco', 4, () => true, 8, 8, cueva[8])

// ══ 5. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 60, name: 'Calzada Vieja' }, { id: 61, name: 'Juncobruma' }, { id: 62, name: 'Juncales del Norte' }, { id: 63, name: 'Turberas de Cenagal' },
  { id: 64, name: 'Lodazal de los Ojos' }, { id: 65, name: 'Canales de los Anguileros' }, { id: 66, name: 'Bosque Ahogado' },
  { id: 67, name: 'Ojos del Fango' }, { id: 68, name: 'Marismas de Cenagal' },
]
const ZID: Record<string, number> = { pueblo: 61, juncalesO: 62, juncalesE: 62, turberas: 63, lodazal: 64, canales: 65, bosque: 66, cieno: 68 }
for (let y = CALZADA_Y0; y <= CALZADA_Y1; y++) for (let x = TORRE.x0 - 2; x <= 1402; x++) { if (T(x, y, 7) && brochaDe(x, y) !== 'sea') mut.addTileZone(x, y, 7, 60); if (T(x, y, 6)) mut.addTileZone(x, y, 6, 60) }
for (const k of tierra) { const [x, y] = de(k); if (!esAgua(x, y)) mut.addTileZone(x, y, 7, ZID[zona.get(k)!]) }
for (const z of [8, 9, 10]) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 67) }
for (const s of fosos) for (const k of s) { const [x, y] = de(k); mut.addTileZone(x, y, 8, 63) }
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) if (!zx.some((e: any) => e.id === z.id)) zx.push(z)

// ══ 6. BFS desde el templo ════════════════════════════════════════════════════════════════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const pasos = new Map<string, number>([[TEMPLO.join(','), 0]])
{
  const cola: P[] = [TEMPLO]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = k3(x, y, z)
    const s = saltos.get(k)
    const sig = (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z], ...(extras.get(k) ?? [])]) as P[]
    for (const v of sig) {
      const kv = v.join(','); if (pasos.has(kv)) continue
      if (!transitable(...v) && !saltos.has(kv)) continue
      pasos.set(kv, pasos.get(k)! + 1); cola.push(v)
    }
  }
}
const pasosA = (p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9)) : (pasos.get(p.join(',')) ?? 1e9)

if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, 'pasos', pasos.get(k3(x, y, z)), JSON.stringify(T(x, y, z)?.items.map(i => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'unmove'].includes(k))]))) }
// ══ 7. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const lejosDeLuz = (x: number, y: number, z: number, d = 10) => !LUCES.some(l => l[2] === z && Math.max(Math.abs(l[0] - x), Math.abs(l[1] - y)) < d)
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some(i => flags(i.id).bank) || t.items.some(i => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(PUEBLO, x, y, 6) || tablas.has(k2(x, y)) || reservado.has(k3(x, y, 7)))) return false
  if (z === 7 && (x >= 1388 && x <= 1412 && y <= 1530)) return false   // la llegada de la calzada, despejada
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const CAJA = rect(1228, 1512, 1572, 1756)
function rejilla(paso: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, 7) || !pasos.has(k3(jx, jy, 7))) continue
    if (Math.hypot(jx - CAMPO_IVO.cx, jy - CAMPO_IVO.cy) < 11 || Math.hypot(jx - 1404, jy - 1641) < 6 || Math.hypot(jx - ISLOTE.cx, jy - ISLOTE.cy) < 8) continue
    if (Math.hypot(jx - PORTAL_ABADIA[0], jy - PORTAL_ABADIA[1]) < 8 || Math.hypot(jx - SALIDA_CUERDA[0], jy - SALIDA_CUERDA[1]) < 4) continue
    if (SPAWNS.some(s => s.c[2] === 7 && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, 7], radio: 3, n: n(jx, jy) })
  }
}
const orilla = (x: number, y: number) => junto(x, y, 3, (a, b) => brochaDe(a, b) === 'sea')
const ZJ = (x: number, y: number) => zn('juncalesO')(x, y) || zn('juncalesE')(x, y) || (zn('cieno')(x, y) && y < 1600)
// caimanes por toda la orilla de la ría y del norte de la isla (P2 y D1 piden 8: aquí ≥ 20 vivos)
rejilla(9, (x, y) => ZJ(x, y) && orilla(x, y), () => 'Caiman de Ria', () => 2)
rejilla(16, (x, y) => ZJ(x, y) && !orilla(x, y), (x, y) => { const r = Math.random(); return r < 0.4 ? 'Sapo de Cieno' : r < 0.7 ? 'Garza Zancuda' : 'Sanguijuela Gigante' }, () => 2)
rejilla(17, (x, y) => zn('turberas')(x, y) && !FOSOS.some(f => Math.hypot(x - f.baja[0], y - f.baja[1]) < 6), (x, y) => { const r = Math.random(); return r < 0.5 ? 'Troll del Fango' : r < 0.75 ? 'Ortiga Escupidora' : 'Boca de Cieno' }, (x, y) => 2)
rejilla(16, zn('lodazal'), () => Math.random() < 0.55 ? 'Escolopendra del Fango' : 'Limo de Turba', () => 2)
rejilla(15, (x, y) => zn('canales')(x, y) && Math.hypot(x - CAMPO_ANGUILERO.cx, y - CAMPO_ANGUILERO.cy) > 9 && !dentroR(COSME, x, y, 5), () => { const r = Math.random(); return r < 0.5 ? 'Anguilero' : r < 0.8 ? 'Arponero Anguilero' : 'Curandera de los Canales' }, () => 2)
rejilla(14, (x, y) => zn('bosque')(x, y), (x, y) => {
  const r = Math.random()
  if (lejosDeLuz(x, y, 7, 12) && r < 0.28) return 'Eco de Ceniza'
  return r < 0.5 ? 'Ahogado' : r < 0.72 ? 'Penitente Silente' : r < 0.86 ? 'Hermana Salmodiante' : 'Fuego Fatuo'
}, () => 2)
rejilla(24, (x, y) => zn('cieno')(x, y) && y >= 1600, () => elegir(['Troll del Fango', 'Escolopendra del Fango', 'Ahogado']), () => 2)
// campamento anguilero (S1: la jaula está dentro) y su gente
agregar('Anguilero', CAMPO_ANGUILERO.cx - 2, CAMPO_ANGUILERO.cy + 3, 7, 3, 2); agregar('Arponero Anguilero', CAMPO_ANGUILERO.cx + 3, CAMPO_ANGUILERO.cy - 3, 7, 3, 2)
agregar('Curandera de los Canales', CAMPO_ANGUILERO.cx, CAMPO_ANGUILERO.cy + 5, 7, 2, 2)
agregar('Curandera de los Canales', 1478, 1660, 7, 3, 1, zn('canales')); agregar('Curandera de los Canales', 1540, 1612, 7, 3, 1, zn('canales'))
// penitentes y hermanas (P9 y D3): grupos fijos alrededor del campanario, además de la rejilla
for (const [x, y] of [[1380, 1712], [1428, 1708], [1360, 1730], [1450, 1726], [1395, 1740]] as [number, number][]) { agregar('Penitente Silente', x, y, 7, 3, 2, zn('bosque')); agregar('Hermana Salmodiante', x + 3, y + 2, 7, 2, 1, zn('bosque')) }
// fosos de las turberas: Durmientes de la Turba (P5 pide 6: aquí 10 + los del piso 10)
fosos.forEach((s, i) => { agregar('Durmiente de la Turba', FOSOS[i].c[0] - 3, FOSOS[i].c[1] + 1, 8, 3, 3); agregar('Durmiente de la Turba', FOSOS[i].c[0] + 3, FOSOS[i].c[1] + 2, 8, 3, 2) })
// cueva: densidad por piso 4 · 5,5 · 6,5 por cada 100 casillas (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Sanguijuela Gigante', 'Escolopendra del Fango', 'Limo de Turba'], 9: ['Escarabajo del Fango', 'Limo de Turba', 'Escolopendra del Fango'], 10: ['Durmiente de la Turba', 'Eco de Ceniza', 'Eco de Ceniza'] }
const DENS: Record<number, number> = { 8: 4, 9: 5.5, 10: 6.5 }
for (const z of [8, 9, 10]) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada de los ojos') || s.nombre.startsWith('pozo de la cuerda')) return
    const n = Math.max(1, Math.round(total * s.r * s.r / area))
    for (let j = 0; j < n; j += 3) {
      const ang = j / Math.max(1, n) * 2 * Math.PI
      agregar(MEZCLA[z][(i + j) % 3], Math.round(s.c[0] + Math.cos(ang) * s.r / 2), Math.round(s.c[1] + Math.sin(ang) * s.r / 2), z, Math.max(2, Math.floor(s.r) - 2), Math.min(3, n - j))
      puestos += Math.min(3, n - j)
    }
  })
  suma(`monstruos_cueva_z${z}`, puestos)
}
const spawnXml: string[] = []
for (const s of SPAWNS) {
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="${s.c[2]}" radius="${s.radio}">`)
  const usados = new Set<string>()
  for (let i = 0; i < s.n; i++) {
    let puesto = false
    for (let intento = 0; intento < 80 && !puesto; intento++) {
      const dx = Math.floor(Math.random() * (2 * s.radio + 1)) - s.radio, dy = Math.floor(Math.random() * (2 * s.radio + 1)) - s.radio
      if (usados.has(k2(dx, dy)) || !pisableLibre(s.c[0] + dx, s.c[1] + dy, s.c[2]) || !pasos.has(k3(s.c[0] + dx, s.c[1] + dy, s.c[2]))) continue
      if (s.nombre === 'Eco de Ceniza' && s.c[2] === 7 && !lejosDeLuz(s.c[0] + dx, s.c[1] + dy, 7, 10)) continue
      usados.add(k2(dx, dy)); puesto = true
      spawnXml.push(`\t\t<monster name="${s.nombre}" x="${dx}" y="${dy}" z="${s.c[2]}" spawntime="${s.c[2] === 7 ? 75 : 90}" />`)
    }
    if (!puesto) throw new Error(`no cupo ${s.nombre} en el spawn (${s.c})`)
  }
  spawnXml.push('\t</monster>')
}
const porMonstruo: Record<string, number> = {}
for (const s of SPAWNS) porMonstruo[s.nombre] = (porMonstruo[s.nombre] ?? 0) + s.n
const aireLibre = SPAWNS.filter(s => s.c[2] === 7)
suma('spawns_aire_libre', aireLibre.length); suma('monstruos_aire_libre', aireLibre.reduce((a, s) => a + s.n, 0))
suma('spawns', SPAWNS.length); suma('monstruos', SPAWNS.reduce((a, s) => a + s.n, 0))

// ══ 8. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════════
const fallos: string[] = []
const debe = (nombre: string, p: P, ady = false) => { if (pasosA(p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
debe('embarcadero', EMBARCADERO); debe('poste de la barca (Vigilia)', POSTE_VIGILIA, true); debe('llegada de la barca a Vigilia', LLEGADA_VIGILIA); debe('torre (puerta)', [1398, PUERTA_TORRE[1], 7]); debe('mirador de la torre', [1395, 1502, 6])
const cerca2 = (p: P) => { let m = 1e9; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) m = Math.min(m, pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9); return m }
for (const [n, p] of Object.entries(NPC)) if (cerca2(p) >= 1e9) fallos.push(`NPC ${n}: no se llega a 2 casillas (${p})`)
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('portal de la abadía', PORTAL_ABADIA); debe('Tragajuncos', TRAGAJUNCOS)
debe('El Ojo', [OJO_C[0], OJO_C[1] + 2, 10]); debe('salida de cuerda (arriba)', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA)
for (const f of FOSOS) debe('foso', [f.c[0], f.c[1], 8])
for (const z of [8, 9, 10]) for (const s of CUEVA[z].salas) debe(`cueva z${z}: ${s.nombre}`, [s.c[0], s.c[1], z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (let y = CALZADA_Y0; y <= CALZADA_Y1; y++) for (const x of CALZADA_X) if (!transitable(x, y, 7)) fallos.push(`calzada: (${x},${y},7) no se pisa`)
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Caiman de Ria': 8, 'Sapo de Cieno': 6, 'Troll del Fango': 6, 'Durmiente de la Turba': 6, 'Eco de Ceniza': 8,
  'Penitente Silente': 8, 'Hermana Salmodiante': 4, 'Anguilero': 10, 'Curandera de los Canales': 4, 'Arponero Anguilero': 3, 'Sanguijuela Gigante': 6 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
// tierra suelta: casillas pisables de la isla a las que no se llega
let sueltas = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
const medidas = {
  embarcadero: pasosA(EMBARCADERO), torre: pasosA([1398, PUERTA_TORRE[1], 7]), mirador: pasosA([1395, 1502, 6]), llegada_juncobruma: pasosA([1400, 1521, 7]),
  posada_sabela: cerca2(NPC.Sabela), tablon: pasosA(TABLON, true), juncales_oeste: pasosA([1330, 1555, 7], true), juncales_este: pasosA([1470, 1560, 7], true),
  campamento_turberos: pasosA(NPC.Ivo), turberas_centro: pasosA([1290, 1640, 7], true), boca_cueva: pasosA([1404, 1642, 7], true),
  cueva_z9: pasosA([1400, 1630, 9], true), cueva_z10_el_ojo: pasosA([OJO_C[0], OJO_C[1] + 3, 10], true), cosme: pasosA([PUERTA_COSME[0] - 1, PUERTA_COSME[1], 7]),
  canales_centro: pasosA([1500, 1640, 7], true), bosque_borde: pasosA([1401, 1680, 7], true), campanario: pasosA(PORTAL_ABADIA), tragajuncos: pasosA(TRAGAJUNCOS),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`casillas pisables de la isla sin acceso: ${sueltas}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [CENAGAL]: Marismas de Cenagal, region 20-30 al sur (tools/map-editor/scripts/construir_cenagal.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-CENAGAL-${f}`))
  console.log(`respaldo: ${resp}/${marca}-CENAGAL-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia-') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
// interiores para validar_interiores.mts (reglas I1-I18)
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('jb-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'jb-posada', nombre: 'Juncobruma: posada La Garza Tersa (Sabela)', tipo: 'posada', semillas: [pt([1380, 1536])], npc: [{ nombre: 'Sabela', pos: pt(NPC.Sabela) }], libres: [{ nombre: 'hogar de Juncobruma', pos: pt(HOGAR) }] },
  { id: 'jb-herbolaria', nombre: 'Juncobruma: hierbas de Mirela', tipo: 'tienda', semillas: [pt([1409, 1539])], npc: [{ nombre: 'Mirela', pos: pt(NPC.Mirela) }] },
  { id: 'jb-curtiduria', nombre: 'Juncobruma: curtiduría de Bastián', tipo: 'tienda', semillas: [pt([1411, 1557])], npc: [{ nombre: 'Bastian', pos: pt(NPC.Bastian) }] },
)
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const AREAS = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  torre: [TORRE.x0, TORRE.y0, TORRE.x1 + 1, TORRE.y1, 7], campamento: [CAMPO_IVO.cx - 7, CAMPO_IVO.cy - 7, CAMPO_IVO.cx + 7, CAMPO_IVO.cy + 6, 7],
  campanario: [CAMPANARIO.x0 - 2, CAMPANARIO.y0 - 4, CAMPANARIO.x1 + 2, CAMPANARIO.y1, 7], el_ojo: [OJO_C[0] - 6, OJO_C[1] - 6, OJO_C[0] + 6, OJO_C[1] + 6, 10],
  marca_torre: [1392, 1497, 1402, 1507, 7], marca_turberas: [1265, 1630, 1300, 1665, 7], marca_ojos: [1398, 1634, 1410, 1646, 7], marca_canales: [1490, 1615, 1515, 1640, 7],
  plumas1: [1440, 1556, 1452, 1566, 7], plumas2: [1470, 1592, 1482, 1604, 7], plumas3: [1495, 1630, 1506, 1640, 7],
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 6, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.cenagal = {
  calzada: { x: CALZADA_X, y0: CALZADA_Y0, y1: CALZADA_Y1 }, torre: TORRE, juncobruma: J, npc: NPC, hogar: HOGAR, tablon: TABLON, hoguera: HOGUERA_PLAZA,
  campo_ivo: CAMPO_IVO, campo_anguilero: CAMPO_ANGUILERO, cosme: COSME, campanario: CAMPANARIO, portal_abadia: PORTAL_ABADIA, islote: ISLOTE,
  poste_vigilia: POSTE_VIGILIA, llegada_vigilia: LLEGADA_VIGILIA, boca: BOCA, fosos: FOSOS, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, nodos: NODOS, areas: AREAS, tablas: TABLAS,
  zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
// server/scripts/cenagal/plano.lua: lo que usan los scripts (generado)
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_cenagal.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de las Marismas de Cenagal (maps/vigilia/construccion.json, sección «cenagal») para los scripts del servidor.\n` +
  `CenagalPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_abadia = ${lua(PORTAL_ABADIA)},\n` +
  `\tsalida_abadia = ${lua([PORTAL_ABADIA[0], PORTAL_ABADIA[1] - 2, 7])}, tragajuncos = ${lua(TRAGAJUNCOS)}, cosme = ${lua([COSME.x0 + 4, COSME.y0 + 3, 7])},\n` +
  `\tcuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)}, muelle = ${lua([1424, 1521, 7])}, poste_vigilia = ${lua(POSTE_VIGILIA)}, llegada_vigilia = ${lua(LLEGADA_VIGILIA)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(CenagalPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
