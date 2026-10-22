// Vigilia 2 («[VIGILIA2]»): la ciudad se rehace con las reglas medidas en el mapa real de Tibia (vault
// OT-MMO/mapas/reglas-ciudades-cuevas.md) y el plano v2 aprobado el 21-oct: ciudad de puerto alrededor de una bahía,
// con el Último Faro en el cabo, un río que baja de los montes, la Plaza del Faro con el templo, la Ciudad Alta un
// piso arriba y una cloaca para los primeros niveles. Donde estaba la ciudad vieja queda campo con la Aldea del
// Molino a medio camino del Bosque del Tuerto (~230 pasos del templo a la linde, unos 2 minutos).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/rehacer_vigilia.mts [--mapa RUTA.otbm] [--seco]
//
// Se aplica UNA vez sobre el mapa con [BOSQUE] y [FORTALEZA]: borra todo lo de la isla al este de x = 1312 (la
// ciudad vieja, el coliseo, el parque y el faro viejo), mueve las 4 copias de la Fortaleza 220 casillas al este
// (fortaleza.lua usa la misma ORIGEN) y construye lo nuevo. No toca el bosque, la cueva ni la fortaleza por fuera.
// Antes de escribir comprueba con un BFS (escaleras, rampas, rejillas y escaleras de mano incluidas) que todo se
// alcanza a pie desde el templo. Escribe vigilia.otbm, vigilia-house.xml, vigilia-zones.xml, vigilia-monster.xml
// y construccion.json («vigilia2»; las coordenadas que usan los scripts del servidor salen de ahí).
// Casas (vault OT-MMO/mapas/reglas-casas.md, módulo yatme/src/lib/casas/reglasCasas.ts): cada lote pasa antes la
// comprobación de colocación de la Regla 14 (si falla, el lote se salta y se dice por qué); las esquinas NE y SO
// conservan el suelo de fuera (antes asomaba un cuadro de tarima); y al final validarCasas (Regla 15) bloquea la
// escritura si hay errores. Si junto al mapa hay metadatos con casas «editadaAMano», no se rehace nada (Regla 16).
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
const { parseZonesXml, serializeZonesXml, serializeHousesXml } = await import('../yatme/src/lib/sidecars.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 1618033
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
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
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()
const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()
// Reglas de viviendas: mismo módulo que el modo diagnóstico del editor
const { oraculoNode, reglas } = await import('./casas_node.mts')
const oraculoCasas = oraculoNode(reg, objetos)

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
for (const m of ['[BOSQUE]', '[FORTALEZA]']) if (!map.rawDescriptions.some(d => d.includes(m))) { console.error(`${MAPA} no tiene ${m}`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[VIGILIA2]'))) { console.error(`${MAPA} ya tiene [VIGILIA2]. Restaura un respaldo.`); process.exit(1) }
{ // Regla 16: nunca destruir una casa que un mapper haya tocado a mano
  const metaCasas = path.join(DIR, path.basename(MAPA, '.otbm') + '-casas.json')
  const aMano = fs.existsSync(metaCasas) ? Object.entries(JSON.parse(fs.readFileSync(metaCasas, 'utf8')).casas ?? {}).filter(([, m]: any) => m?.editadaAMano).map(([id]) => id) : []
  if (aMano.length) { console.error(`${metaCasas}: casas editadas a mano (${aMano.join(', ')}); rehacer la ciudad las destruiría. Quita la marca o sácalas antes.`); process.exit(1) }
}
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia 2')

type P = [number, number, number]
type R = { x0: number; y0: number; x1: number; y1: number }
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const k2 = (x: number, y: number) => `${x},${y}`
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const rect = (x0: number, y0: number, x1: number, y1: number): R => ({ x0, y0, x1, y1 })
const dentro = (r: R, x: number, y: number, m = 0) => x >= r.x0 - m && x <= r.x1 + m && y >= r.y0 - m && y <= r.y1 + m
const celdas = (r: R) => { const o: [number, number][] = []; for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) o.push([x, y]); return o }
const perimetro = (r: R) => { const o: [number, number][] = []; for (let x = r.x0; x <= r.x1; x++) { o.push([x, r.y0]); o.push([x, r.y1]) } for (let y = r.y0 + 1; y < r.y1; y++) { o.push([r.x0, y]); o.push([r.x1, y]) } return o }
const interiorDe = (r: R) => rect(r.x0 + 1, r.y0 + 1, r.x1 - 1, r.y1 - 1)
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
const mesa = (x: number, y: number, z: number, n: string) => mut.paintTable(x, y, z, tb(n))
const doodad = (x: number, y: number, z: number, n: string) => mut.paintDoodad(x, y, z, db(n))
// Puerta real de Canary: el pincel elige la pieza por alineación; si es una «locked» de doors.lua se cambia por la «closed».
function puerta(x: number, y: number, z: number, tipo = 2 /* DOOR_NORMAL; 6 = ventana */, houseDoorId?: number) {
  mut.paintDoor(x, y, z, tipo)
  if (tipo !== 2) return
  const t = T(x, y, z)!
  const it = t.items.findIndex(i => tipoItem.get(i.id) === 'door')
  if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
  const id = t.items[it].id
  t.items[it] = { id: cerrada.get(id) ?? id, ...(houseDoorId ? { houseDoorId } : {}) }
}
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => k2(x, y)))
  for (const [x, y] of perimetro(r)) if (!h.has(k2(x, y))) pared(x, y, z, n)
}
const piso = (r: R, z: number, n: string) => { for (const [x, y] of celdas(r)) suelo(x, y, z, n) }
// Tejado sobre el edificio r en el piso z: a dos aguas (ladrillo o madera, cumbrera a lo largo del lado largo),
// pizarra (scale roof) o plano. Los pinceles ponen los bordes del alero (se bordea al final).
function tejado(r: R, z: number, material: 'ladrillo' | 'madera' | 'pizarra' | 'plano') {
  if (material === 'plano') return piso(r, z, 'flat roof')
  if (material === 'pizarra') return piso(r, z, 'scale roof')
  const base = material === 'ladrillo' ? 'brick roof' : 'wooden roof'
  const w = r.x1 - r.x0 + 1, h = r.y1 - r.y0 + 1
  if (w >= h) {   // cumbrera este-oeste
    const c0 = r.y0 + Math.floor((h - 1) / 2), c1 = r.y0 + Math.floor(h / 2)
    for (const [x, y] of celdas(r)) suelo(x, y, z, `${base}, ${y < c0 ? 'up' : y > c1 ? 'down' : 'horizontal'}`)
  } else {        // cumbrera norte-sur
    const c0 = r.x0 + Math.floor((w - 1) / 2), c1 = r.x0 + Math.floor(w / 2)
    for (const [x, y] of celdas(r)) suelo(x, y, z, `${base}, ${x < c0 ? 'left' : x > c1 ? 'right' : 'vertical'}`)
  }
}
const tejadoDeMuro = (muro: string, _z: number) => muro === 'stone wall' ? 'pizarra' : muro === 'wooden wall' ? 'madera' : 'ladrillo'
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const PZ = 1
const ponerPZ = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.flags |= PZ }
const zonasUsadas: { id: number; name: string }[] = []
const zona = (id: number, name: string, puntos: P[]) => { if (!zonasUsadas.some(z => z.id === id)) zonasUsadas.push({ id, name }); for (const [x, y, z] of puntos) if (T(x, y, z)) mut.addTileZone(x, y, z, id) }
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
const de = (s: string) => s.split(',').map(Number) as [number, number]

// ══ 0. Geometría del plano v2 ═════════════════════════════════════════════════════════════════════════════════
const X_CORTE = 1312                                       // al oeste de aquí, el bosque (intacto)
const CAJA = rect(X_CORTE, 1286, 1626, 1504)
function dIsla(x: number, y: number) { const dx = x - 1400, dy = y - 1398, t = Math.atan2(dy, dx); return Math.hypot(dx / 102, dy / 90) / (1 + 0.045 * Math.sin(3 * t + 1) + 0.03 * Math.sin(5 * t + 2) + 0.02 * Math.sin(9 * t + 0.5)) }
function dBosque(x: number, y: number) { const dx = x - 1228, dy = y - 1404, t = Math.atan2(dy, dx); return Math.hypot(dx / 92, dy / 76) / (1 + 0.05 * Math.sin(3 * t + 0.3) + 0.03 * Math.sin(7 * t + 1.1) + 0.015 * Math.sin(11 * t + 2)) }
function dEste(x: number, y: number) { const dx = x - 1532, dy = y - 1390, t = Math.atan2(dy, dx); return Math.hypot(dx / 80, dy / 94) / (1 + 0.04 * Math.sin(3 * t + 0.4) + 0.025 * Math.sin(7 * t + 1.3) + 0.012 * Math.sin(13 * t)) }
const enBahia = (x: number, y: number) => ((x - 1571) / 30) ** 2 + ((y - 1458) / 16) ** 2 < 1 || (x >= 1551 && x <= 1592 && y >= 1437 && y <= 1452) || ((x - 1589) / 11) ** 2 + ((y - 1476) / 12) ** 2 < 1
const enCabo = (x: number, y: number) => ((x - 1606) / 8) ** 2 + ((y - 1467) / 11) ** 2 < 1
const esTierra = (x: number, y: number) => !enBahia(x, y) && (dIsla(x, y) < 1 || dEste(x, y) < 1 || dBosque(x, y) < 1 || enCabo(x, y))
const MONTES = [{ cx: 1350, cy: 1317, rx: 32, ry: 11 }, { cx: 1394, cy: 1310, rx: 22, ry: 8 }, { cx: 1468, cy: 1311, rx: 34, ry: 11 }]
const enMonte = (x: number, y: number) => MONTES.some(m => { const t = Math.atan2(y - m.cy, x - m.cx); return Math.hypot((x - m.cx) / m.rx, (y - m.cy) / m.ry) < 1 + 0.08 * Math.sin(5 * t + m.cx) })
const RIO = franja([[1500, 1321], [1504, 1342], [1516, 1362], [1530, 1380], [1538, 1398], [1541, 1414], [1545, 1430], [1548, 1440]], 1.6)
const ARROYO = franja([[1420, 1316], [1418, 1336], [1422, 1356], [1417, 1378], [1419, 1398], [1414, 1420], [1418, 1444], [1413, 1470], [1416, 1500]], 1.05)
// Ciudad Alta: meseta (piso 6) sobre roca (piso 7)
const ALTA_POLI: [number, number][] = [[1556, 1336], [1598, 1342], [1609, 1372], [1600, 1401], [1563, 1403], [1551, 1378]]
const enPoli = (pts: [number, number][], x: number, y: number) => { let d = false; for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) { const [xi, yi] = pts[i], [xj, yj] = pts[j]; if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) d = !d } return d }
const enAlta = (x: number, y: number) => enPoli(ALTA_POLI, x + 0.5, y + 0.5)
const RAMPAS_SUR = [1572, 1573, 1574].map(x => [x, 1404] as [number, number])   // rampa 1956 (sube al norte) en z7
const RAMPA_OESTE = [1376, 1377, 1378].map(y => [1550, y] as [number, number])    // rampa 1950 (sube al este) en z7
// Lugares principales
const TEMPLO = rect(1503, 1388, 1521, 1404)
const TEMPLO_PUEBLO: P = [1512, 1397, 7]
const PLAZA = rect(1501, 1405, 1525, 1419)
const DEPOT = rect(1527, 1403, 1535, 1417)
const TALLERES = rect(1466, 1344, 1484, 1362)
const TABERNA = rect(1561, 1412, 1571, 1423)
const TIENDA = rect(1574, 1414, 1581, 1423)
const ALMACEN = rect(1585, 1416, 1593, 1424)
const MALECON = rect(1548, 1430, 1596, 1436)
const MUELLES = [rect(1562, 1437, 1563, 1448), rect(1578, 1437, 1579, 1451)]
const PORTALES = { expedicion: [1552, 1432, 7] as P, cripta: [1556, 1432, 7] as P, sala: [1560, 1432, 7] as P }
const FARO_C = [1606, 1467]
const PUERTA_O = { norte: rect(1456, 1392, 1459, 1395), sur: rect(1456, 1405, 1459, 1408) }
const PUERTA_N = rect(1486, 1326, 1500, 1330)
const ATALAYA = rect(1592, 1347, 1597, 1352)
// Campo y aldea
const POSADA = rect(1384, 1377, 1395, 1386)
const PUESTO = rect(1402, 1386, 1405, 1389)
const MOLINO = rect(1419, 1379, 1426, 1386)
const CASAS_ALDEA = [rect(1371, 1379, 1377, 1385), rect(1375, 1398, 1381, 1403), rect(1405, 1398, 1411, 1403), rect(1362, 1386, 1367, 1391)]
const CAMPOS = [rect(1340, 1405, 1356, 1416), rect(1360, 1407, 1371, 1418), rect(1340, 1375, 1355, 1386), rect(1427, 1405, 1440, 1415), rect(1430, 1367, 1443, 1376)]
const TORRE_LINDE = rect(1313, 1386, 1317, 1390)
const CRUCE: P = [1398, 1392, 7]
// Calles (pavimento oscuro, un solo pavimento en toda la ciudad) y caminos de tierra
const CALLES: { nombre: string; pts: [number, number][]; r: number }[] = [
  { nombre: 'Calle de Poniente', r: 2.4, pts: [[1458, 1400], [1474, 1401], [1488, 1403], [1500, 1409]] },
  { nombre: 'Calle de los Talleres', r: 1.9, pts: [[1488, 1403], [1489, 1386], [1490, 1368], [1492, 1350], [1493, 1331]] },
  { nombre: 'Calle del Arrabal', r: 1.6, pts: [[1480, 1402], [1479, 1420], [1481, 1436], [1486, 1450]] },
  { nombre: 'Calle de la Ribera', r: 1.6, pts: [[1512, 1419], [1513, 1434], [1517, 1448], [1524, 1458]] },
  { nombre: 'Paseo del Puerto', r: 1.9, pts: [[1525, 1418], [1534, 1421], [1546, 1421], [1556, 1422], [1558, 1426]] },
  { nombre: 'Calle de la Orilla', r: 1.4, pts: [[1546, 1421], [1546, 1408], [1548, 1394], [1546, 1378], [1540, 1360], [1534, 1344]] },
  { nombre: 'Subida a la Ciudad Alta', r: 0.9, pts: [[1572.5, 1426], [1572.5, 1416], [1573, 1406]] },
  { nombre: 'Callejón del Templo', r: 0.9, pts: [[1489, 1380], [1500, 1380], [1508, 1376], [1516, 1374]] },
  { nombre: 'Callejón del Arrabal', r: 0.9, pts: [[1479, 1428], [1468, 1428], [1464, 1440]] },
  { nombre: 'Callejón de la Fragua', r: 0.9, pts: [[1489, 1375], [1477, 1375], [1464, 1377]] },
  { nombre: 'Calle Ancha del Arrabal', r: 1.4, pts: [[1462, 1424], [1479, 1425], [1496, 1427], [1511, 1429]] },
]
const CALLES_ALTA: { nombre: string; pts: [number, number][]; r: number }[] = [
  { nombre: 'Calle Mayor de la Ciudad Alta', r: 1.4, pts: [[1573, 1404], [1574, 1390], [1578, 1374], [1586, 1360], [1594, 1350]] },
  { nombre: 'Calle de los Gremios', r: 1.2, pts: [[1551, 1377], [1562, 1376], [1578, 1374], [1598, 1372]] },
  { nombre: 'Calle del Mirador', r: 1.0, pts: [[1586, 1360], [1572, 1352], [1560, 1346]] },
  { nombre: 'Callejón de la Atalaya', r: 0.9, pts: [[1574, 1390], [1563, 1393], [1557, 1398]] },
]
const PLAZUELA = rect(1569, 1365, 1577, 1371)
const CAMINOS: { nombre: string; pts: [number, number][]; r: number }[] = [
  { nombre: 'Camino del Molino', r: 1.3, pts: [[1456, 1400], [1440, 1399], [1424, 1397], [1408, 1393], [1392, 1392], [1372, 1394], [1350, 1397], [1330, 1399], [1312, 1400], [1306, 1400]] },
  { nombre: 'Senda de la Torre', r: 0.9, pts: [[1315, 1399], [1315, 1391]] },
  // senderos de cada casa de la aldea al camino
  ...([[1389, 1387, 1392], [1374, 1386, 1393], [1378, 1397, 1394], [1408, 1397, 1394], [1364, 1392, 1396], [1422, 1387, 1396]] as [number, number, number][]).map(([x, y0, y1]) => ({ nombre: 'sendero', r: 0.5, pts: [[x, y0], [x, y1]] as [number, number][] })),
]
const PUENTES = [rect(1416, 1394, 1422, 1399), rect(1537, 1419, 1547, 1423)]

// ══ 1. Mover las copias de la Fortaleza (instancias en el mar al este) ═══════════════════════════════════════
const FORT = { caja: rect(1574, 1164, 1666, 1418), dx: 220 }
{
  const mover: any[] = []
  for (const t of map.tiles.values()) if (t.z >= 5 && t.z <= 8 && dentro(FORT.caja, t.x, t.y)) mover.push(t)
  // en esa caja solo están las copias con su bosque y su mar (la isla vieja termina en x ≈ 1512)
  for (const t of mover) map.tiles.delete(tileKey(t.x, t.y, t.z))
  for (const t of mover) {
    if (map.tiles.has(tileKey(t.x + FORT.dx, t.y, t.z))) throw new Error(`destino ocupado ${t.x + FORT.dx},${t.y},${t.z}`)
    t.x += FORT.dx; map.tiles.set(tileKey(t.x, t.y, t.z), t)
  }
  suma('casillas_fortaleza_movidas', mover.length)
}

// ══ 2. Borrar lo viejo al este del corte ══════════════════════════════════════════════════════════════════════
{
  let n = 0
  for (const t of [...map.tiles.values()]) if (t.z >= 3 && t.z <= 8 && dentro(CAJA, t.x, t.y)) { map.tiles.delete(tileKey(t.x, t.y, t.z)); n++ }
  suma('casillas_borradas', n)
}

// ══ 3. Terreno (piso 7) ═══════════════════════════════════════════════════════════════════════════════════════
const tierra = new Set<string>()
for (let y = CAJA.y0; y <= CAJA.y1; y++) for (let x = CAJA.x0; x <= CAJA.x1; x++) if (esTierra(x, y)) tierra.add(k2(x, y))
const cercaDelMar = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (!tierra.has(k2(x + dx, y + dy)) && !(x + dx < X_CORTE)) return true; return false }
const agua = new Set<string>([...RIO, ...ARROYO].filter(k => tierra.has(k)))
const calle = new Set<string>(), camino = new Set<string>()
for (const c of CALLES) for (const k of franja(c.pts, c.r)) if (tierra.has(k)) calle.add(k)
for (const c of CAMINOS) for (const k of franja(c.pts, c.r)) if (tierra.has(k)) camino.add(k)
for (const k of PLAZA ? celdas(PLAZA).map(([x, y]) => k2(x, y)) : []) calle.add(k)
const puente = new Set<string>()
for (const p of PUENTES) for (const [x, y] of celdas(p)) { const k = k2(x, y); if (agua.has(k) && (calle.has(k) || camino.has(k) || p === PUENTES[1])) puente.add(k) }
for (const k of puente) agua.delete(k)
const malecon = new Set<string>(celdas(MALECON).map(([x, y]) => k2(x, y)).filter(k => tierra.has(k)))
const alta = new Set<string>()
for (let y = 1330; y <= 1406; y++) for (let x = 1546; x <= 1612; x++) if (enAlta(x, y) && tierra.has(k2(x, y))) alta.add(k2(x, y))
for (const [x, y] of RAMPAS_SUR) { alta.delete(k2(x, y)); alta.delete(k2(x, y + 1)); alta.add(k2(x, y - 1)) }
for (const [x, y] of RAMPA_OESTE) { alta.delete(k2(x, y)); alta.add(k2(x + 1, y)) }
const roca = new Set<string>(alta)                         // bajo la meseta: roca maciza en z7
const monte = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (enMonte(x, y) && !calle.has(k) && !camino.has(k) && !agua.has(k)) monte.add(k) }
for (let y = CAJA.y0; y <= CAJA.y1; y++) for (let x = CAJA.x0; x <= CAJA.x1; x++) {
  const k = k2(x, y)
  if (!tierra.has(k)) { suelo(x, y, 7, 'sea'); continue }
  if (agua.has(k)) { suelo(x, y, 7, 'sea'); continue }
  if (puente.has(k)) { suelo(x, y, 7, x >= 1530 ? 'grimy wooden plank horizontal' : 'grimy wooden plank horizontal'); continue }
  if (roca.has(k) || monte.has(k)) { suelo(x, y, 7, 'mountain'); continue }
  if (malecon.has(k)) { suelo(x, y, 7, 'gray stone tiles'); continue }
  if (calle.has(k)) { suelo(x, y, 7, 'dark cobblestone'); continue }
  if (camino.has(k)) { suelo(x, y, 7, 'dirt'); continue }
  if (enCabo(x, y) && dEste(x, y) >= 1) { suelo(x, y, 7, 'rocky ground'); continue }
  if (cercaDelMar(x, y, 1)) { suelo(x, y, 7, 'sand'); continue }
  suelo(x, y, 7, 'grass')
}
// el mar solo hace falta junto a la costa (combinar_mundo.py rellena el resto con agua 622)
for (const t of [...map.tiles.values()]) if (t.z === 7 && dentro(CAJA, t.x, t.y) && !tierra.has(k2(t.x, t.y))) {
  let cerca = false
  for (let dy = -3; dy <= 3 && !cerca; dy++) for (let dx = -3; dx <= 3 && !cerca; dx++) if (tierra.has(k2(t.x + dx, t.y + dy))) cerca = true
  if (!cerca) map.tiles.delete(tileKey(t.x, t.y, 7))
}
// Campos: tierra arada
for (const c of CAMPOS) for (const [x, y] of celdas(interiorDe(c))) if (brochaDe(x, y) === 'grass') suelo(x, y, 7, 'dirt')
// Ciudad Alta (piso 6): hierba con calles; un piso más arriba que todo lo demás
const calleAlta = new Set<string>()
for (const c of CALLES_ALTA) for (const k of franja(c.pts, c.r)) if (alta.has(k)) calleAlta.add(k)
for (const [x, y] of celdas(PLAZUELA)) if (alta.has(k2(x, y))) calleAlta.add(k2(x, y))
for (const k of alta) { const [x, y] = de(k); suelo(x, y, 6, calleAlta.has(k) ? 'dark cobblestone' : 'grass') }
for (const [x, y] of RAMPAS_SUR) suelo(x, y, 6, 'dark cobblestone')          // el «agujero» de la rampa va en z6 sobre ella
for (const [x, y] of RAMPA_OESTE) suelo(x, y, 6, 'dark cobblestone')
suma('casillas_tierra_z7', tierra.size); suma('casillas_ciudad_alta_z6', alta.size)

// ══ 4. Cloaca (piso 8): túneles con canal de agua sucia en el centro ══════════════════════════════════════════
const CLOACA_EJES: [number, number][][] = [
  [[1468, 1410], [1490, 1410], [1504, 1414], [1520, 1414]],
  [[1490, 1410], [1490, 1392], [1490, 1374]],
  [[1480, 1410], [1480, 1426], [1480, 1444]],
  [[1504, 1414], [1512, 1424], [1514, 1440]],
]
const CISTERNAS = [rect(1486, 1370, 1494, 1376), rect(1476, 1440, 1484, 1446), rect(1510, 1438, 1518, 1444), rect(1516, 1410, 1523, 1416)]
const REJILLAS: P[] = [[1490, 1386, 7], [1479, 1432, 7], [1513, 1430, 7]]   // 435 en la calle; debajo, escalera de mano 1948
const cloaca = new Set<string>(), canal = new Set<string>()
for (const e of CLOACA_EJES) { for (const k of franja(e, 1.2)) cloaca.add(k); for (const k of franja(e, 0.4)) canal.add(k) }
for (const c of CISTERNAS) for (const [x, y] of celdas(c)) cloaca.add(k2(x, y))
for (const [x, y] of REJILLAS) { cloaca.add(k2(x, y)); cloaca.add(k2(x, y + 1)); canal.delete(k2(x, y)); canal.delete(k2(x, y + 1)); canal.delete(k2(x, y - 1)) }
for (const c of CISTERNAS) for (const [x, y] of celdas(interiorDe(c))) canal.delete(k2(x, y))
for (const k of cloaca) { const [x, y] = de(k); if (canal.has(k)) suelo(x, y, 8, 'dirty water'); else suelo(x, y, 8, 'drab tiled stone floor') }
const muroCloaca = new Set<string>()
for (const k of cloaca) { const [x, y] = de(k); for (const [dx, dy] of N8) { const v = k2(x + dx, y + dy); if (!cloaca.has(v)) muroCloaca.add(v) } }
for (const k of muroCloaca) { const [x, y] = de(k); suelo(x, y, 8, 'drab tiled stone floor') }
// puentecillos sobre el canal cada ~8 casillas para cruzar de una orilla a la otra
let nPuentecillo = 0
for (const k of [...canal].sort()) { const [x, y] = de(k); if ((x + y) % 9 === 0 && nPuentecillo < 12) { suelo(x, y, 8, 'grimy wooden plank horizontal'); canal.delete(k); nPuentecillo++ } }
suma('casillas_cloaca', cloaca.size)

// ══ 5. Bordes de todo lo pintado ══════════════════════════════════════════════════════════════════════════════
mut.borderizeSelection(tocadas)
const corteBordes = tocadas.length

for (const k of muroCloaca) { const [x, y] = de(k); pared(x, y, 8, 'stone wall') }

// ══ 6. Estructuras ═══════════════════════════════════════════════════════════════════════════════════════════
const ocupado = new Set<string>()                    // casillas z7 con edificio o reservadas (no vegetación ni casas encima)
const reservar = (r: R, m = 0) => { for (const [x, y] of celdas(rect(r.x0 - m, r.y0 - m, r.x1 + m, r.y1 + m))) ocupado.add(k2(x, y)) }
const reservarP = (x: number, y: number, r = 0) => reservar(rect(x, y, x, y), r)
for (const k of [...calle, ...camino, ...malecon, ...puente]) ocupado.add(k)
const objetivos: { nombre: string; pos: P; adyacente?: boolean }[] = []
const escaleras: { sube: P; llega: P; baja: P; vuelve: P }[] = []   // como en construccion.json
const saltosExtra: [P, P][] = []                                     // rejilla → cloaca, escalera de mano → calle, rampas
const registro: Record<string, any> = { lockers: [], estaciones: [], puertas_publicas: [], npc: {} }
const puntosZona: Record<number, P[]> = {}
const enZona = (id: number, r: R, z: number) => { puntosZona[id] ??= []; for (const [x, y] of celdas(r)) puntosZona[id].push([x, y, z]) }
// Escalera interior (1958, floorchange north) en (x, y, z): sube a (x, y-1, z-1); en (x, y, z-1) el «stairs» 413
// (floorchange down) baja a (x, y+1, z).
function escalera(x: number, y: number, z: number, arriba = 'wooden floor') {
  poner(x, y, z, 1958)
  suelo(x, y, z - 1, arriba); mut.setTileItems(x, y, z - 1, [{ id: 413 }])
  escaleras.push({ sube: [x, y, z], llega: [x, y - 1, z - 1], baja: [x, y, z - 1], vuelve: [x, y + 1, z] })
}
const farolas: P[] = []
const lampara = (x: number, y: number, z = 7, minimo = 0) => { if (T(x, y, z) && soloSuelo(x, y, z) && !farolas.some(([a, b, c]) => c === z && Math.abs(a - x) + Math.abs(b - y) < minimo)) { poner(x, y, z, 2109); farolas.push([x, y, z]); suma('farolas') } }
const cartel = (x: number, y: number, texto: string, z = 7) => { poner(x, y, z, 2012, { text: texto }); reservarP(x, y) }

// ── 6.1 Templo del Último Faro (19 × 17, PZ) ─────────────────────────────────────────────────────────────────
{
  const r = TEMPLO
  piso(interiorDe(r), 7, 'white marble floor'); for (const [x, y] of perimetro(r)) suelo(x, y, 7, 'white marble floor')
  const entrada: [number, number][] = [[1510, r.y1], [1511, r.y1], [1512, r.y1], [1513, r.y1], [1514, r.y1]]
  muros(r, 7, 'marble wall', entrada)
  for (const x of [1511, 1512, 1513]) mesa(x, r.y0 + 2, 7, 'stone altar')
  poner(1509, r.y0 + 2, 7, 2110); poner(1515, r.y0 + 2, 7, 2110)
  poner(1512, r.y0 + 4, 7, 30965)                                                    // «el último faro»: cuenco de fuego
  for (const x of [r.x0 + 3, r.x1 - 3]) poner(x, r.y0, 7, 2941)
  for (const y of [r.y0 + 5, r.y0 + 9, r.y0 + 13]) { poner(r.x0 + 3, y, 7, 23993); poner(r.x1 - 3, y, 7, 23993) }
  for (const y of [r.y0 + 10, r.y0 + 12]) for (const x of [1508, 1515]) { poner(x, y, 7, 2370); poner(x + 1, y, 7, 2371) }
  poner(r.x1 - 2, r.y0 + 1, 7, 1922); poner(r.x1 - 1, r.y0 + 1, 7, 1923); poner(r.x1 - 2, r.y0 + 2, 7, 1924); poner(r.x1 - 1, r.y0 + 2, 7, 1925)
  tejado(r, 6, 'pizarra')
  for (const [x, y] of celdas(r)) ponerPZ(x, y, 7)
  enZona(1, r, 7)
  reservar(r, 1)
  for (const x of [1508, 1516]) lampara(x, r.y1 + 1)
  registro.templo = { rect: r, templo_pueblo: TEMPLO_PUEBLO }
  registro.npc.sacerdote = { pos: [1512, r.y0 + 1, 7], nota: 'detrás del altar' }
  objetivos.push({ nombre: 'templo (casilla del pueblo)', pos: TEMPLO_PUEBLO })
}

// ── 6.2 Depot y banco (junto a la plaza, PZ) ─────────────────────────────────────────────────────────────────
{
  const r = DEPOT
  piso(r, 7, 'dark wooden floor')
  muros(r, 7, 'stone wall')
  for (let x = r.x0 + 1; x < r.x1; x++) pared(x, 1409, 7, 'stone wall')           // tabique banco (N) | depot (S)
  puerta(r.x0, 1406, 7); puerta(r.x0, 1413, 7)
  registro.puertas_publicas.push([r.x0, 1406, 7], [r.x0, 1413, 7])
  for (let y = 1404; y <= 1408; y++) mesa(1532, y, 7, 'wooden counter')            // mostrador del banco
  registro.npc.banquero = { pos: [1534, 1406, 7], nota: 'detrás del mostrador' }
  objetivos.push({ nombre: 'banco (mostrador)', pos: [1532, 1406, 7], adyacente: true })
  const lockers: [number, number][] = [[1534, 1410], [1534, 1411], [1534, 1412], [1534, 1413], [1534, 1414], [1534, 1415], [1534, 1416], [1529, 1416], [1530, 1416], [1531, 1416], [1532, 1416], [1533, 1416]]
  for (const [x, y] of lockers) { poner(x, y, 7, 3497, { depotId: 1 }); registro.lockers.push([x, y, 7]); objetivos.push({ nombre: `locker ${x},${y}`, pos: [x, y, 7], adyacente: true }) }
  tejado(r, 6, 'pizarra')
  for (const [x, y] of celdas(r)) ponerPZ(x, y, 7)
  enZona(2, r, 7); reservar(r, 1)
  doodad(r.x0, 1411, 7, 'depot sign')
  registro.depot = { rect: r, depotId: 1 }
}

// ── 6.3 Plaza del Faro: fuente, bancos, farolas, árboles y el tablón del mercado ──────────────────────────────
{
  const p = PLAZA
  doodad(1512, 1411, 7, 'normal fountain - on')
  for (const [x, y] of [[1507, 1409], [1516, 1409], [1507, 1414], [1516, 1414]] as [number, number][]) { poner(x, y, 7, 2370); poner(x + 1, y, 7, 2371) }
  for (const [x, y] of [[p.x0, p.y1], [p.x1, p.y1]] as [number, number][]) lampara(x, y)   // las de arriba, junto al templo
  const toldos = ['striped marquee red white (horizontal)', 'striped marquee blue yellow (horizontal)', 'marquee green (horizontal)']
  for (const [n, x] of [1506, 1516, 1520].entries()) {
    mesa(x, 1417, 7, 'wooden counter'); mesa(x + 1, 1417, 7, 'wooden counter')
    for (let dx = 0; dx <= 2; dx++) for (const y of [1417, 1418]) suelo(x + dx, y, 6, toldos[n])
    poner(x + 2, 1418, 7, elegir([2471, 2523, 3605]))
  }
  registro.npc.tablon_mercado = { pos: [1504, 1417, 7], item: 2012, nota: 'lo crea mercado.lua' }
  reservarP(1504, 1417, 1)
  enZona(9, p, 7)
}

// ── 6.4 Talleres: 5 salas con las estaciones de crafteo (server/scripts/crafteo/crafteo.lua) ─────────────────
{
  const r = TALLERES
  piso(r, 7, 'small tiled gray stone')
  muros(r, 7, 'stone wall')
  const py = 1353                                                                  // pasillo este-oeste (y 1353)
  for (let x = r.x0 + 1; x < r.x1; x++) { pared(x, py - 1, 7, 'stone wall'); pared(x, py + 1, 7, 'stone wall') }
  for (let y = r.y0 + 1; y < py - 1; y++) { pared(1472, y, 7, 'stone wall'); pared(1478, y, 7, 'stone wall') }
  for (let y = py + 2; y < r.y1; y++) pared(1475, y, 7, 'stone wall')
  const puertas: [number, number][] = [[1469, py - 1], [1475, py - 1], [1481, py - 1], [1470, py + 1], [1480, py + 1], [r.x1, py]]
  for (const [x, y] of puertas) { puerta(x, y, 7); registro.puertas_publicas.push([x, y, 7]) }
  const EST = [
    { prof: 'herreria', nombre: 'Herrería', item: 3458, aid: 46101, pos: [1468, 1347, 7] },
    { prof: 'carpinteria', nombre: 'Carpintería', item: 2743, aid: 46103, pos: [1474, 1347, 7] },
    { prof: 'sastreria', nombre: 'Sastrería', item: 24414, aid: 46104, pos: [1480, 1347, 7] },
    { prof: 'alquimia', nombre: 'Alquimia', item: 8995, aid: 46102, pos: [1470, 1358, 7] },
    { prof: 'cocina', nombre: 'Cocina', item: 2535, aid: 46105, pos: [1480, 1358, 7] },
  ]
  for (const e of EST) { poner(e.pos[0], e.pos[1], 7, e.item, { actionId: e.aid }); registro.estaciones.push(e); objetivos.push({ nombre: `estación ${e.nombre}`, pos: e.pos as P, adyacente: true }) }
  poner(r.x0 + 1, r.y0 + 1, 7, 2110)                                                // fragua
  for (const [x, y] of [[1467, 1351], [1483, 1345], [1483, 1361], [1467, 1361]]) poner(x, y, 7, elegir([2471, 2473, 2523]))
  tejado(r, 6, 'ladrillo')
  reservar(r, 1)
  doodad(r.x1, py + 2, 7, 'tool shop sign')
  registro.talleres = { rect: r, pasillo_y: py, puerta_exterior: [r.x1, py, 7] }
}

// ── 6.5 Puerto: malecón, muelles, taberna (2 plantas), tienda de Maren, almacén y portales ─────────────────────
{
  for (const m of MUELLES) for (const [x, y] of celdas(m)) { suelo(x, y, 7, 'wooden floor'); ocupado.add(k2(x, y)) }
  for (const m of MUELLES) { poner(m.x0, m.y1, 7, 2109); }
  poner(1590, 1436, 7, 3493)                                                         // grúa en el borde del malecón
  for (const x of [1549, 1566, 1582, 1595]) lampara(x, MALECON.y0)
  // mercancía del puerto: cajas, barriles y redes en grupos, sin tapar el paso a los muelles
  for (const [x, y, id] of [[1584, 1431, 2471], [1585, 1431, 2471], [1584, 1432, 2473], [1586, 1431, 8550], [1571, 1435, 2523], [1572, 1435, 2471], [1588, 1435, 8550], [1588, 1434, 2471], [1567, 1431, 2370], [1568, 1431, 2371]] as P[]) poner(x, y, 7, id)
  // portales (los crea el servidor; casillas libres y PZ para esperar al grupo)
  for (const p of Object.values(PORTALES)) { reservarP(p[0], p[1], 1); for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) ponerPZ(p[0] + dx, p[1] + dy, 7) }
  cartel(1554, 1430, 'Portales: expediciones al Campamento, la Cripta del Rey Hueco y la sala de pruebas.')
  registro.portales = PORTALES
  // Taberna del Faro: 2 plantas
  {
    const r = TABERNA
    piso(r, 7, 'light wooden floor'); muros(r, 7, 'framework wall'); puerta(1566, r.y1, 7); registro.puertas_publicas.push([1566, r.y1, 7])
    for (const [x, y] of [[r.x0, 1417], [r.x1, 1417], [1563, r.y0], [1569, r.y0]] as [number, number][]) puerta(x, y, 7, 6)
    for (let y = 1414; y <= 1418; y++) mesa(1569, y, 7, 'wooden counter')
    poner(1570, 1414, 7, 116); poner(1570, 1418, 7, 116)
    for (const ty of [1415, 1419]) { mesa(1563, ty, 7, 'wooden counter'); mesa(1564, ty, 7, 'wooden counter'); for (const x of [1563, 1564]) { poner(x, ty - 1, 7, 2360); poner(x, ty + 1, 7, 2358) } }
    escalera(1562, 1421, 7)
    piso(r, 6, 'light wooden floor'); mut.setTileItems(1562, 1421, 6, [{ id: 413 }])
    muros(r, 6, 'framework wall')
    for (let y = r.y0 + 1; y < r.y1; y++) pared(1566, y, 6, 'framework wall')
    puerta(1566, 1418, 6)
    for (const y of [1414, 1419]) { poner(1569, y, 6, 2487); poner(1569, y + 1, 6, 2488) }
    for (const [x, y] of [[r.x0, 1417], [r.x1, 1417]] as [number, number][]) puerta(x, y, 6, 6)
    tejado(r, 5, 'ladrillo')
    doodad(1565, r.y1, 7, 'tavern sign')
    reservar(r, 1)
    registro.npc.tabernero = { pos: [1570, 1416, 7], nota: 'detrás de la barra' }
    registro.taberna = { rect: r, plantas: [7, 6], techo: 5 }
    objetivos.push({ nombre: 'taberna planta alta', pos: [1569, 1416, 6], adyacente: true })
    enZona(5, r, 7)
  }
  // Tienda general de Maren
  {
    const r = TIENDA
    piso(r, 7, 'wooden floor'); muros(r, 7, 'framework wall'); puerta(1576, r.y1, 7); registro.puertas_publicas.push([1576, r.y1, 7])
    puerta(r.x1, 1418, 7, 6)
    for (let x = r.x0 + 2; x <= r.x1 - 1; x++) mesa(x, 1418, 7, 'wooden counter')
    for (const [x, y, id] of [[1576, 1415, 2471], [1578, 1415, 2473], [1580, 1415, 2471], [1575, 1416, 3605]] as P[]) poner(x, y, 7, id)
    tejado(r, 6, 'madera')
    doodad(1575, r.y1, 7, 'fluid shop sign')
    reservar(r, 1)
    registro.npc.tendera_maren = { pos: [1578, 1416, 7], edificio: r, puerta: [1576, r.y1, 7], nota: 'detrás del mostrador' }
    objetivos.push({ nombre: 'mostrador de Maren', pos: [1578, 1418, 7], adyacente: true })
  }
  // Almacén del puerto
  {
    const r = ALMACEN
    piso(r, 7, 'wooden floor'); muros(r, 7, 'framework wall'); puerta(1589, r.y1, 7); registro.puertas_publicas.push([1589, r.y1, 7])
    for (const [x, y] of [[1586, 1417], [1587, 1417], [1592, 1417], [1586, 1418], [1592, 1423], [1591, 1423]]) poner(x, y, 7, elegir([116, 2471, 2523]))
    tejado(r, 6, 'madera'); reservar(r, 1)
  }
  enZona(7, MALECON, 7)
}

// ── 6.6 Último Faro: torre octogonal de 4 alturas en el cabo (z7-z4), PZ (como el faro viejo) ─────────────────
{
  const [FX, FY] = FARO_C
  const fp = new Set<string>()
  for (let y = FY - 3; y <= FY + 3; y++) for (let x = FX - 3; x <= FX + 3; x++) if (!(Math.abs(x - FX) === 3 && Math.abs(y - FY) === 3)) fp.add(k2(x, y))
  const enFp = (x: number, y: number) => fp.has(k2(x, y))
  const borde = (x: number, y: number) => enFp(x, y) && N8.some(([dx, dy]) => !enFp(x + dx, y + dy))
  const c = [...fp].map(de)
  // espigón de losas desde el malecón por la costa este del cabo
  const espigon = franja([[1597, 1432], [1601, 1444], [1604, 1456], [FX, FY - 4]], 1.0)
  for (const k of espigon) { const [x, y] = de(k); if (!enFp(x, y)) { suelo(x, y, 7, 'gray stone tiles'); ocupado.add(k) } }
  for (const [x, y] of c) suelo(x, y, 7, 'stone floor')
  for (const z of [6, 5]) for (const [x, y] of c) suelo(x, y, z, 'wooden floor')
  for (const [x, y] of c) suelo(x, y, 4, 'gray stone tiles')
  const PUERTA: P = [FX, FY - 3, 7]
  for (const z of [7, 6, 5]) for (const [x, y] of c) if (borde(x, y) && !(z === 7 && x === PUERTA[0] && y === PUERTA[1])) pared(x, y, z, 'stone wall')
  pared(PUERTA[0], PUERTA[1], 7, 'stone wall'); puerta(PUERTA[0], PUERTA[1], 7)
  for (const z of [6, 5]) for (const [x, y] of [[FX - 3, FY], [FX + 3, FY], [FX, FY + 3]]) puerta(x, y, z, 6)
  for (const [x, y] of c) if (borde(x, y)) pared(x, y, 4, 'low stone-wooden wall')
  for (const [sx, sy, z] of [[FX + 1, FY + 1, 7], [FX - 1, FY + 1, 6], [FX - 2, FY, 5]] as P[]) { poner(sx, sy, z, 1958); mut.setTileItems(sx, sy, z - 1, [{ id: 413 }]); escaleras.push({ sube: [sx, sy, z], llega: [sx, sy - 1, z - 1], baja: [sx, sy, z - 1], vuelve: [sx, sy + 1, z] }) }
  for (const [x, y, id] of [[FX - 2, FY, 8550], [FX - 2, FY + 1, 8550], [FX + 2, FY - 1, 8771]] as P[]) poner(x, y, 7, id)
  poner(FX + 2, FY - 1, 6, 2487); poner(FX + 2, FY, 6, 2488); mesa(FX - 2, FY - 1, 6, 'wooden counter')
  for (const [x, y] of [[FX + 2, FY - 1], [FX + 2, FY], [FX + 1, FY - 2]]) poner(x, y, 5, 8550)
  poner(FX, FY, 4, 31150); for (const [dx, dy] of N4) poner(FX + dx, FY + dy, 4, 2110)
  for (const [dx, dy] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) poner(FX + dx, FY + dy, 4, 31283)
  for (const z of [7, 6, 5, 4]) for (const [x, y] of c) { ponerPZ(x, y, z); (puntosZona[15] ??= []).push([x, y, z]) }
  for (const k of espigon) { const [x, y] = de(k); ponerPZ(x, y, 7) }
  for (const [x, y] of c) ocupado.add(k2(x, y))
  registro.faro = { centro: FARO_C, puerta: PUERTA }
  objetivos.push({ nombre: 'linterna del faro', pos: [FX + 1, FY + 1, 4] })
}

// ── 6.7 Puertas de la ciudad: Arco de Poniente y Paso del Norte (cerrado por un derrumbe) ─────────────────────
{
  for (const r of [PUERTA_O.norte, PUERTA_O.sur]) {
    piso(r, 7, 'stone floor'); muros(r, 7, 'stone wall'); piso(r, 6, 'stone floor'); muros(r, 6, 'stone wall')
    for (const [x, y] of celdas(interiorDe(r))) poner(x, y, 6, 2110)
    piso(r, 5, 'flat roof'); reservar(r, 1)
  }
  for (let y = 1383; y < PUERTA_O.norte.y0; y++) if (T(1457, y, 7) && !calle.has(k2(1457, y))) { pared(1457, y, 7, 'stone wall'); reservarP(1457, y) }
  for (let y = PUERTA_O.sur.y1 + 1; y <= 1417; y++) if (T(1457, y, 7) && !calle.has(k2(1457, y))) { pared(1457, y, 7, 'stone wall'); reservarP(1457, y) }
  for (const y of [1397, 1403]) lampara(1460, y)
  cartel(1454, 1396, 'Vigilia. Al este, la Plaza del Faro y el puerto.')
  // Paso del Norte: rocas que tapan el camino y un cartel
  const pn = PUERTA_N
  for (const [x, y] of [[1489, 1327], [1492, 1327], [1495, 1327]] as [number, number][]) {
    if ([[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => T(x + dx, y + dy, 7))) { poner(x, y, 7, 1783); poner(x + 1, y, 7, 1784); poner(x, y + 1, 7, 1785); poner(x + 1, y + 1, 7, 1786) }
  }
  cartel(1491, 1331, 'Paso del Norte: cerrado por un derrumbe. Algun dia se abrira el camino a las tierras altas.')
  reservar(pn, 1)
}

// ── 6.8 Ciudad Alta: rampas, muro corto en el borde de la meseta y La Atalaya ─────────────────────────────────
{
  for (const [x, y] of RAMPAS_SUR) { poner(x, y, 7, 1956); poner(x, y + 1, 7, 1957); mut.setTileItems(x, y, 6, [{ id: 469 }]); saltosExtra.push([[x, y, 7], [x, y - 1, 6]], [[x, y, 6], [x, y + 1, 7]]); reservarP(x, y, 1) }
  if (cambioPiso.get(1956) !== 'north' || cambioPiso.get(469) !== 'down' || cambioPiso.get(1950) !== 'east') throw new Error('floorchange inesperado en 1956/469/1950')
  for (const [x, y] of RAMPA_OESTE) { poner(x, y, 7, 1950); mut.setTileItems(x, y, 6, [{ id: 469 }]); saltosExtra.push([[x, y, 7], [x + 1, y, 6]], [[x, y, 6], [x - 1, y, 7]]); reservarP(x, y, 1) }
  // muro bajo (almenas) en el borde de la meseta, salvo encima de las rampas
  const huecoRampa = (x: number, y: number) => RAMPAS_SUR.some(([a, b]) => Math.abs(a - x) <= 1 && Math.abs(b - 1 - y) <= 1) || RAMPA_OESTE.some(([a, b]) => Math.abs(a + 1 - x) <= 1 && Math.abs(b - y) <= 1)
  for (const k of alta) { const [x, y] = de(k); if (N4.some(([dx, dy]) => !alta.has(k2(x + dx, y + dy)) && !RAMPAS_SUR.some(([a, b]) => a === x + dx && b === y + dy) && !RAMPA_OESTE.some(([a, b]) => a === x + dx && b === y + dy)) && !huecoRampa(x, y) && !calleAlta.has(k)) { pared(x, y, 6, 'low stone-wooden wall'); ocupado.add(k) } }
  // La Atalaya: torre de vigía de 3 alturas sobre la meseta (z6-z4)
  const r = ATALAYA
  piso(r, 6, 'stone floor'); muros(r, 6, 'stone wall'); puerta(r.x0 + 2, r.y1, 6)
  piso(r, 5, 'stone floor'); muros(r, 5, 'stone wall')
  piso(r, 4, 'stone floor'); for (const [x, y] of perimetro(r)) pared(x, y, 4, 'low stone-wooden wall')
  poner(r.x0 + 1, r.y1 - 2, 6, 1958); mut.setTileItems(r.x0 + 1, r.y1 - 2, 5, [{ id: 413 }]); escaleras.push({ sube: [r.x0 + 1, r.y1 - 2, 6], llega: [r.x0 + 1, r.y1 - 3, 5], baja: [r.x0 + 1, r.y1 - 2, 5], vuelve: [r.x0 + 1, r.y1 - 1, 6] })
  poner(r.x1 - 1, r.y1 - 2, 5, 1958); mut.setTileItems(r.x1 - 1, r.y1 - 2, 4, [{ id: 413 }]); escaleras.push({ sube: [r.x1 - 1, r.y1 - 2, 5], llega: [r.x1 - 1, r.y1 - 3, 4], baja: [r.x1 - 1, r.y1 - 2, 4], vuelve: [r.x1 - 1, r.y1 - 1, 5] })
  poner(r.x0 + 2, r.y0 + 2, 4, 2110)
  for (const [x, y] of celdas(r)) ocupado.add(k2(x, y))
  objetivos.push({ nombre: 'cima de La Atalaya', pos: [r.x0 + 2, r.y0 + 1, 4] })
  enZona(43, rect(1546, 1330, 1612, 1406), 6)
  // Plazuela de la Atalaya: estatua del centinela, bancos y una farola
  doodad(1573, 1368, 6, 'knight statue'); reservarP(1573, 1368, 1)
  for (const [x, y] of [[1570, 1366], [1575, 1370]] as [number, number][]) { poner(x, y, 6, 2370); poner(x + 1, y, 6, 2371) }
  lampara(1569, 1371, 6)
}

// ── 6.9 Cloaca: rejillas, escaleras de mano, carteles ─────────────────────────────────────────────────────────
{
  for (const [x, y] of REJILLAS) {
    const t = T(x, y, 7); if (!t) throw new Error(`rejilla sin calle en ${x},${y}`)
    poner(x, y, 7, 435); poner(x, y, 8, 1948)
    saltosExtra.push([[x, y, 7], [x, y, 8]], [[x, y, 8], [x, y + 1, 7]])
    reservarP(x, y, 0)
  }
  cartel(REJILLAS[0][0] - 2, REJILLAS[0][1], 'Cloaca de Vigilia. Ratas: para quien empieza. Usa la rejilla para bajar.')
  for (const c of CISTERNAS) poner(c.x0 + 1, c.y0 + 1, 8, 2110)
  // lámparas de pared encendidas cada ~9 casillas (la cloaca es construida: 2-4 luces por 100 casillas, regla K7).
  // Van en los muros norte (2908) y oeste (2910), que son los que se ven; no tapan el paso.
  const luces: [number, number][] = CISTERNAS.map(c => [c.x0 + 1, c.y0 + 1])
  for (const k of [...muroCloaca].sort()) {
    const [x, y] = de(k)
    const id = cloaca.has(k2(x, y + 1)) && !canal.has(k2(x, y + 1)) ? 2908 : cloaca.has(k2(x + 1, y)) && !canal.has(k2(x + 1, y)) ? 2910 : 0
    if (!id || luces.some(([a, b]) => Math.abs(a - x) + Math.abs(b - y) < 9)) continue
    poner(x, y, 8, id); luces.push([x, y]); suma('lamparas_cloaca')
  }
  for (const k of cloaca) { const [x, y] = de(k); if (!canal.has(k) && Math.random() < 0.04 && soloSuelo(x, y, 8) && !REJILLAS.some(([a, b]) => Math.abs(a - x) + Math.abs(b - y) <= 1)) poner(x, y, 8, elegir([1855, 1857, 1858])) }
}

// ── 6.10 Aldea del Molino ────────────────────────────────────────────────────────────────────────────────────
{
  // Posada: 2 plantas, barra, mesas, chimenea; arriba, cuartos con camas (no es casa: las camas cargan)
  const r = POSADA
  piso(r, 7, 'wooden floor'); muros(r, 7, 'framework wall'); puerta(1389, r.y1, 7); registro.puertas_publicas.push([1389, r.y1, 7])
  for (const [x, y] of [[r.x0, 1381], [r.x1, 1381], [1386, r.y0], [1393, r.y0]] as [number, number][]) puerta(x, y, 7, 6)
  for (let x = 1385; x <= 1388; x++) mesa(x, 1380, 7, 'wooden counter')
  for (const tx of [1391, 1393]) { mesa(tx, 1383, 7, 'wooden counter'); poner(tx, 1382, 7, 2360); poner(tx, 1384, 7, 2358) }
  poner(r.x1 - 1, r.y0 + 1, 7, 1998 /* hoguera (chimenea) */)
  escalera(r.x0 + 1, r.y1 - 2, 7)
  piso(r, 6, 'wooden floor'); mut.setTileItems(r.x0 + 1, r.y1 - 2, 6, [{ id: 413 }]); muros(r, 6, 'framework wall')
  for (let y = r.y0 + 1; y < r.y1; y++) pared(1389, y, 6, 'framework wall')
  puerta(1389, 1383, 6)
  for (const [bx, by] of [[1391, 1378], [1394, 1378], [1391, 1383]] as [number, number][]) { poner(bx, by, 6, 2487); poner(bx, by + 1, 6, 2488) }
  tejado(r, 5, 'madera')
  doodad(r.x0 + 2, r.y1, 7, 'tavern sign')
  reservar(r, 1)
  registro.npc.posadero = { pos: [1386, 1379, 7], nota: 'detrás de la barra de la posada' }
  objetivos.push({ nombre: 'barra de la posada', pos: [1386, 1381, 7] })
  // Puesto del buhonero: mostrador al sur, junto al camino, con toldo
  const p = PUESTO
  for (let x = p.x0; x <= p.x1 - 1; x++) mesa(x, p.y1, 7, 'wooden counter')
  for (const [x, y] of celdas(p)) suelo(x, y, 6, 'striped marquee red white (horizontal)')
  poner(p.x1, p.y0, 7, 2471); poner(p.x0, p.y0, 7, 2473)
  reservar(p, 0)
  registro.npc.buhonero = { pos: [p.x0 + 1, p.y0 + 1, 7], nota: 'detrás del mostrador del puesto' }
  // Molino de agua en el arroyo: rueda en el agua, piedra de molino y sacos dentro
  const m = MOLINO
  piso(m, 7, 'wooden floor'); muros(m, 7, 'stone wall'); puerta(1422, m.y1, 7); registro.puertas_publicas.push([1422, m.y1, 7])
  poner(1421, 1381, 7, 1943); poner(1422, 1381, 7, 1944); poner(1421, 1382, 7, 1945); poner(1422, 1382, 7, 1946)
  for (const [x, y] of [[1424, 1381], [1425, 1381], [1425, 1382], [1424, 1384]]) poner(x, y, 7, elegir([3605, 2471, 3605]))
  tejado(m, 6, 'madera'); reservar(m, 1)
  for (const [y, id] of [[1382, 5423], [1383, 5424]] as [number, number][]) { const x = [...ARROYO].map(de).filter(([, b]) => b === y).map(([a]) => a).sort((a, b) => b - a)[0]; if (x !== undefined && brochaDe(x, y) === 'sea') poner(x, y, 7, id) }
  // Casas de la aldea (adorno; no se alquilan)
  for (const c of CASAS_ALDEA) {
    piso(c, 7, 'wooden floor'); muros(c, 7, elegir(['framework wall', 'wooden wall']))
    const px = Math.floor((c.x0 + c.x1) / 2), py = c.y0 > 1392 ? c.y0 : c.y1
    puerta(px, py, 7); registro.puertas_publicas.push([px, py, 7])
    const i = interiorDe(c); poner(i.x1, i.y0, 7, 2487); poner(i.x1, i.y0 + 1, 7, 2488); mesa(i.x0, i.y0, 7, 'wooden counter'); poner(i.x0 + 1, i.y0, 7, 2360)
    tejado(c, 6, 'madera'); reservar(c, 1)
  }
  // Pozo, cartel del cruce, campos con trigo y cercas
  doodad(1396, 1388, 7, 'water well'); reservarP(1396, 1388, 1)
  cartel(1399, 1389, 'Aldea del Molino. Al este: Vigilia. Al oeste: el Bosque del Tuerto (niveles 1 a 10).')
  for (const c of CAMPOS) {
    const huecos: [number, number][] = [[Math.floor((c.x0 + c.x1) / 2), c.y0], [Math.floor((c.x0 + c.x1) / 2) + 1, c.y0]]
    muros(c, 7, 'low stone-wooden wall', huecos)
    for (const [x, y] of celdas(interiorDe(c))) if (Math.random() < 0.82) poner(x, y, 7, elegir([3651, 3652, 3653]))
    reservar(c, 1)
  }
  for (const [x, y] of [[1352, 1402], [1404, 1396], [1424, 1393]]) lampara(x, y)
  enZona(41, rect(1355, 1370, 1445, 1420), 7)
  // Torre del Linde: atalaya de madera en la entrada del bosque
  const t = TORRE_LINDE
  piso(t, 7, 'stone floor'); muros(t, 7, 'stone wall'); puerta(t.x0 + 2, t.y1, 7)
  piso(t, 6, 'wooden floor'); for (const [x, y] of perimetro(t)) pared(x, y, 6, 'low stone-wooden wall')
  escalera(t.x0 + 1, t.y1 - 2, 7)
  mut.setTileItems(t.x0 + 1, t.y1 - 2, 6, [{ id: 413 }])
  poner(t.x0 + 3, t.y0 + 1, 6, 2110)
  reservar(t, 1)
  objetivos.push({ nombre: 'Torre del Linde (arriba)', pos: [t.x0 + 2, t.y0 + 1, 6] })
}

// ── 6.11 Casas: manzanas de casas de 1 y 2 plantas y bloques de pisos (reglas E1-E5) ──────────────────────────
type Casa = { id: number; name: string; entryX: number; entryY: number; entryZ: number; rent: number; townId: number; size: number; clientId: number; guildhall: boolean; beds: number }
const casas: Casa[] = []
const casasReg: any[] = []
let siguienteCasa = 1
const MUROS_CASA = ['framework wall', 'framework wall', 'brick wall', 'stone wall']
function marcarCasa(id: number, r: R, z: number, puertaP: P) {
  for (const [x, y] of celdas(interiorDe(r))) { mut.setTileHouseId(x, y, z, id); ponerPZ(x, y, z) }
  mut.setTileHouseId(puertaP[0], puertaP[1], z, id); ponerPZ(puertaP[0], puertaP[1], z)
}
function nuevaCasa(nombre: string, gremio: boolean, entrada: P, tamano: number, pisos: number[]) {
  const id = siguienteCasa++
  casas.push({ id, name: nombre, entryX: entrada[0], entryY: entrada[1], entryZ: entrada[2], rent: tamano * (gremio ? 20 : 10), townId: 1, size: tamano, clientId: 0, guildhall: gremio, beds: 0 })
  return id
}
// Lado de la calle → puerta en ese muro, entrada fuera
const salida = (r: R, lado: 'N' | 'S' | 'E' | 'O', z: number): { puerta: P; entrada: P } => {
  const cx = Math.floor((r.x0 + r.x1) / 2) + (r.x1 - r.x0 >= 6 ? azar(-1, 1) : 0), cy = Math.floor((r.y0 + r.y1) / 2)
  if (lado === 'S') return { puerta: [cx, r.y1, z], entrada: [cx, r.y1 + 1, z] }
  if (lado === 'N') return { puerta: [cx, r.y0, z], entrada: [cx, r.y0 - 1, z] }
  if (lado === 'E') return { puerta: [r.x1, cy, z], entrada: [r.x1 + 1, cy, z] }
  return { puerta: [r.x0, cy, z], entrada: [r.x0 - 1, cy, z] }
}
function ventanas(r: R, z: number, evitar: P[]) {
  const lados: [number, number][] = [[Math.floor((r.x0 + r.x1) / 2), r.y0], [Math.floor((r.x0 + r.x1) / 2), r.y1], [r.x0, Math.floor((r.y0 + r.y1) / 2)], [r.x1, Math.floor((r.y0 + r.y1) / 2)]]
  for (const [x, y] of lados) {
    const largo = (y === r.y0 || y === r.y1) ? r.x1 - r.x0 + 1 : r.y1 - r.y0 + 1
    if (largo < 6 || evitar.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < 2)) continue
    // solo hacia fuera: si al otro lado hay otra casa pegada, no hay ventana
    const fuera = y === r.y0 ? [x, y - 1] : y === r.y1 ? [x, y + 1] : x === r.x0 ? [x - 1, y] : [x + 1, y]
    if (T(fuera[0], fuera[1], z)?.houseId || ocupadoEdif.has(k3(fuera[0], fuera[1], z))) continue
    puerta(x, y, z, 6)
  }
}
const ocupadoEdif = new Set<string>()            // casillas de muro/suelo de edificios de casas, por piso
const ocupar = (r: R, z: number) => { for (const [x, y] of celdas(r)) ocupadoEdif.add(k3(x, y, z)) }
// muroX / muroY: columna o fila que comparte con el edificio anterior (ya es muro: no cuenta)
const libreParaCasa = (r: R, z: number, muroX?: number, muroY?: number) => celdas(r).every(([x, y]) => {
  if (x === muroX || y === muroY) return true
  if (z === 7) return !!T(x, y, 7) && !ocupado.has(k2(x, y)) && ['grass', 'sand'].includes(brochaDe(x, y) ?? '') && !agua.has(k2(x, y))
  return alta.has(k2(x, y)) && !calleAlta.has(k2(x, y)) && !ocupado.has(k2(x, y))
})
// Edificio de casas: tipo 'casa' (1 planta), 'alta' (2 plantas, una casa con escalera dentro) o 'bloque'
// (planta baja: escalera común + 1 casa; arriba: 2 pisos que dan al rellano).
// Esquinas NE y SO: la pared ahí es un poste y deja ver el suelo de la casilla. En la planta del terreno se
// devuelve el suelo que había (hierba, roca); en las plantas altas se quita y queda solo el poste, como en Tibia
// (vault mapas/casas-implementacion.md). El tejado se remata después con rematar_tejados_casas.mts.
function sueloEsquinas(r: R, z: number) {
  return [[r.x1, r.y0], [r.x0, r.y1]].map(([x, y]) => ({ x, y, suelo: T(x, y, z)?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)) }))
}
function limpiarEsquinas(r: R, zBase: number, previo: ReturnType<typeof sueloEsquinas>, pisos: number[]) {
  for (const z of pisos) for (const [x, y] of [[r.x1, r.y0], [r.x0, r.y1]]) {
    const t = T(x, y, z); if (!t) continue
    const antes = z === zBase ? previo.find(p => p.x === x && p.y === y)?.suelo : undefined
    mut.setTileItems(x, y, z, antes ? [{ id: antes.id }, ...t.items.filter(i => !flags(i.id).bank)] : t.items.filter(i => !flags(i.id).bank))
    suma('esquinas_sin_tarima')
  }
}
function edificio(r: R, z: number, lado: 'N' | 'S' | 'E' | 'O', tipo: 'casa' | 'alta' | 'bloque', calleNombre: string) {
  const esquinasAntes = sueloEsquinas(r, z)
  const muro = z === 6 ? elegir(['stone wall', 'stone wall', 'brick wall']) : elegir(MUROS_CASA)
  const suelos = ['wooden floor', 'wooden floor', 'dark wooden floor', 'light wooden floor']
  const piso1 = elegir(suelos)
  piso(r, z, piso1); muros(r, z, muro); ocupar(r, z)
  const numero = casasReg.filter(c => c.calle === calleNombre).length + 1
  if (tipo === 'casa' || tipo === 'alta') {
    const { puerta: pp, entrada } = salida(r, lado, z)
    const i = interiorDe(r)
    const tam = (i.x1 - i.x0 + 1) * (i.y1 - i.y0 + 1) * (tipo === 'alta' ? 2 : 1)
    const id = nuevaCasa(`${calleNombre} ${numero}`, false, entrada, tam, tipo === 'alta' ? [z, z - 1] : [z])
    puerta(pp[0], pp[1], z, 2, 1)
    marcarCasa(id, r, z, pp)
    for (const [x, y] of perimetro(r)) if (x !== pp[0] || y !== pp[1]) mut.clearTileHouseId(x, y, z)
    ventanas(r, z, [pp])
    if (tipo === 'alta') {
      // escalera junto al muro opuesto a la puerta
      const sx = lado === 'O' ? i.x1 : i.x0, sy = lado === 'N' ? i.y1 - 1 : i.y0 + 1
      escalera(sx, sy, z, piso1)
      piso(r, z - 1, piso1); mut.setTileItems(sx, sy, z - 1, [{ id: 413 }]); muros(r, z - 1, muro); ocupar(r, z - 1)
      for (const [x, y] of celdas(interiorDe(r))) { mut.setTileHouseId(x, y, z - 1, id); ponerPZ(x, y, z - 1) }
      ventanas(r, z - 1, [])
      tejado(r, z - 2, tejadoDeMuro(muro, z))
      objetivos.push({ nombre: `casa ${id} (planta alta)`, pos: [sx, sy - 1, z - 1] })
    } else tejado(r, z - 1, tejadoDeMuro(muro, z))
    casasReg.push({ id, calle: calleNombre, tipo, rect: r, z, pisos: tipo === 'alta' ? [z, z - 1] : [z], puerta: pp, entrada })
    objetivos.push({ nombre: `casa ${id} (puerta)`, pos: pp })
    limpiarEsquinas(r, z, esquinasAntes, tipo === 'alta' ? [z, z - 1] : [z])
    return
  }
  // bloque: escalera común en una franja de 3 a un extremo
  const izq = lado !== 'O'                                   // la franja de la escalera, lejos de la puerta lateral
  const fx0 = izq ? r.x0 : r.x1 - 3, fx1 = izq ? r.x0 + 3 : r.x1
  const franjaR = rect(fx0, r.y0, fx1, r.y1)
  const resto = izq ? rect(r.x0 + 3, r.y0, r.x1, r.y1) : rect(r.x0, r.y0, r.x1 - 3, r.y1)
  for (let y = r.y0 + 1; y < r.y1; y++) pared(izq ? r.x0 + 3 : r.x1 - 3, y, z, muro)
  // planta baja: la casa del resto, con su puerta a la calle
  const sal = salida(resto, lado === 'E' || lado === 'O' ? 'S' : lado, z)
  const i = interiorDe(resto)
  const tam0 = (i.x1 - i.x0 + 1) * (i.y1 - i.y0 + 1)
  const id0 = nuevaCasa(`${calleNombre} ${numero} (bajo)`, false, sal.entrada, tam0, [z])
  puerta(sal.puerta[0], sal.puerta[1], z, 2, 1); marcarCasa(id0, resto, z, sal.puerta)
  for (const [x, y] of perimetro(resto)) if (x !== sal.puerta[0] || y !== sal.puerta[1]) mut.clearTileHouseId(x, y, z)
  // portal común: puerta normal a la calle y escalera
  const ladoCalle = lado === 'N' ? r.y0 : r.y1
  const pc: P = [fx0 + 1 + (izq ? 1 : 0), ladoCalle, z]
  puerta(pc[0], pc[1], z, 2); registro.puertas_publicas.push(pc)
  const sx = izq ? fx0 + 1 : fx1 - 1, sy = lado === 'N' ? r.y1 - 2 : r.y0 + 2
  escalera(sx, sy, z, piso1)
  // arriba: rellano en la franja y dos pisos (delante y detrás) en el resto
  piso(r, z - 1, piso1); mut.setTileItems(sx, sy, z - 1, [{ id: 413 }]); muros(r, z - 1, muro); ocupar(r, z - 1)
  const xm = izq ? r.x0 + 3 : r.x1 - 3
  for (let y = r.y0 + 1; y < r.y1; y++) pared(xm, y, z - 1, muro)
  const ym = Math.floor((r.y0 + r.y1) / 2)
  const delante = izq ? rect(xm, r.y0, r.x1, ym) : rect(r.x0, r.y0, xm, ym)
  const detras = izq ? rect(xm, ym, r.x1, r.y1) : rect(r.x0, ym, xm, r.y1)
  for (let x = Math.min(delante.x0, delante.x1) + 1; x < Math.max(delante.x0, delante.x1); x++) pared(x, ym, z - 1, muro)
  for (const [k, sub] of [[1, delante], [2, detras]] as [number, R][]) {
    const dy = Math.floor((sub.y0 + sub.y1) / 2)
    const pp: P = [xm, dy, z - 1]
    const ent: P = [izq ? xm - 1 : xm + 1, dy, z - 1]
    const ii = interiorDe(sub)
    const tam = (ii.x1 - ii.x0 + 1) * (ii.y1 - ii.y0 + 1)
    const id = nuevaCasa(`${calleNombre} ${numero} (piso ${k})`, false, ent, tam, [z - 1])
    puerta(pp[0], pp[1], z - 1, 2, 1); marcarCasa(id, sub, z - 1, pp)
    for (const [x, y] of perimetro(sub)) if (x !== pp[0] || y !== pp[1]) mut.clearTileHouseId(x, y, z - 1)
    casasReg.push({ id, calle: calleNombre, tipo: 'piso', rect: sub, z: z - 1, puerta: pp, entrada: ent })
    objetivos.push({ nombre: `casa ${id} (puerta del piso)`, pos: pp })
  }
  ventanas(resto, z, [sal.puerta]); ventanas(r, z - 1, [])
  tejado(r, z - 2, tejadoDeMuro(muro, z))
  casasReg.push({ id: id0, calle: calleNombre, tipo: 'bajo', rect: resto, z, puerta: sal.puerta, entrada: sal.entrada })
  objetivos.push({ nombre: `casa ${id0} (puerta)`, pos: sal.puerta }, { nombre: `bloque ${calleNombre} ${numero} (rellano)`, pos: [sx, sy - 1, z - 1] })
  limpiarEsquinas(r, z, esquinasAntes, [z, z - 1])
}
// Regla 14 antes de construir un lote: puerta prevista en el centro de la fachada (sin azar, para no cambiar la
// semilla). Si algo crítico falla, el lote no se construye.
const pueblosPlan = [{ id: 1, name: 'Vigilia', templeX: TEMPLO_PUEBLO[0], templeY: TEMPLO_PUEBLO[1], templeZ: TEMPLO_PUEBLO[2] }]
let redCasas: Set<string> | null = null
const lotesInvalidos: string[] = []
function colocacionValida(r: R, z: number, frente: 'N' | 'S' | 'E' | 'O', tipo: 'casa' | 'alta' | 'bloque', nombre: string) {
  redCasas ??= reglas.redPublica(new reglas.VistaMapa(map.tiles, oraculoCasas), pueblosPlan.map(t => ({ x: t.templeX, y: t.templeY, z: t.templeZ })))
  const cx = Math.floor((r.x0 + r.x1) / 2), cy = Math.floor((r.y0 + r.y1) / 2)
  const puertaP = frente === 'S' ? { x: cx, y: r.y1, z } : frente === 'N' ? { x: cx, y: r.y0, z } : frente === 'E' ? { x: r.x1, y: cy, z } : { x: r.x0, y: cy, z }
  const d = frente === 'S' ? [0, 1] : frente === 'N' ? [0, -1] : frente === 'E' ? [1, 0] : [-1, 0]
  const plan = {
    id: siguienteCasa, townId: 1, nombre, puerta: puertaP, salida: { x: puertaP.x + d[0], y: puertaP.y + d[1], z },
    plantas: tipo === 'casa' ? [{ z, rect: r }] : [{ z, rect: r }, { z: z - 1, rect: r }],
    parcelaValida: (x: number, y: number) => libreParaCasa(rect(x, y, x, y), z),
  }
  const res = reglas.comprobarColocacion({ tiles: map.tiles, casas: casas as any, pueblos: pueblosPlan, objetos: oraculoCasas }, plan, redCasas)
  if (!res.valida) lotesInvalidos.push(`${nombre} (${r.x0},${r.y0})-(${r.x1},${r.y1}) z${z}: ${res.criticos.join('; ')}`)
  return res.valida
}
// Relleno: a lo largo de cada calle, edificios a ambos lados con la fachada a 1 casilla de jardín (regla C8),
// separados entre sí por 1 casilla como mínimo (callejones). El tamaño y el tipo salen al azar con semilla fija.
function rellenar(lista: { nombre: string; pts: [number, number][]; r: number }[], z: number) {
  for (const c of lista) {
    const pts = catmull(c.pts)
    const off = Math.round(c.r) + 2
    for (let i = 0; i < pts.length; i += 2) {
      const [px, py] = pts[i].map(Math.round)
      const [qx, qy] = pts[Math.min(i + 6, pts.length - 1)], [ox, oy] = pts[Math.max(i - 6, 0)]
      const horizontal = Math.abs(qx - ox) >= Math.abs(qy - oy)
      for (const lado of (horizontal ? ['N', 'S'] : ['E', 'O']) as ('N' | 'S' | 'E' | 'O')[]) {
        const w = Math.random() < 0.12 ? azar(10, 12) : azar(6, 9), d = azar(6, 9)
        let r: R, frente: 'N' | 'S' | 'E' | 'O'
        if (lado === 'N') { r = rect(px - Math.floor(w / 2), py - off - d + 1, px - Math.floor(w / 2) + w - 1, py - off); frente = 'S' }
        else if (lado === 'S') { r = rect(px - Math.floor(w / 2), py + off, px - Math.floor(w / 2) + w - 1, py + off + d - 1); frente = 'N' }
        else if (lado === 'E') { r = rect(px - off - d + 1, py - Math.floor(w / 2), px - off, py - Math.floor(w / 2) + w - 1); frente = 'E' }
        else { r = rect(px + off, py - Math.floor(w / 2), px + off + d - 1, py - Math.floor(w / 2) + w - 1); frente = 'O' }
        if (z === 7 && r.x0 < 1462) continue
        if (!libreParaCasa(r, z)) continue
        const ancho = frente === 'N' || frente === 'S' ? r.x1 - r.x0 + 1 : r.y1 - r.y0 + 1, fondo = frente === 'N' || frente === 'S' ? r.y1 - r.y0 + 1 : r.x1 - r.x0 + 1
        const tirada = Math.random()
        const tipo = (frente === 'N' || frente === 'S') && ancho >= 10 && fondo >= 8 && tirada < 0.6 ? 'bloque' : tirada < 0.5 ? 'alta' : 'casa'
        if (!colocacionValida(r, z, frente, tipo, `${c.nombre} ${casasReg.filter(q => q.calle === c.nombre).length + 1}`)) continue
        edificio(r, z, frente, tipo, c.nombre)
        reservar(r, 1)
      }
    }
  }
}
// Ciudad Alta (z6): casas, pisos y 3 sedes de gremio
const SEDES = [rect(1580, 1378, 1594, 1390), rect(1555, 1356, 1567, 1367), rect(1593, 1358, 1602, 1369)]
for (const [n, s] of SEDES.entries()) {
  if (!libreParaCasa(s, 6)) { console.warn(`sede ${n + 1} no cabe`); continue }
  const muro = 'stone wall'
  const esquinasAntes = sueloEsquinas(s, 6)
  piso(s, 6, 'dark wooden floor'); muros(s, 6, muro); ocupar(s, 6)
  const lado: 'N' | 'S' | 'O' = n === 0 ? 'N' : n === 1 ? 'S' : 'O'
  const { puerta: pp, entrada } = salida(s, lado, 6)
  const i = interiorDe(s)
  const id = nuevaCasa(`Sede de gremio ${['de la Atalaya', 'del Acantilado', 'del Viento'][n]}`, true, entrada, (i.x1 - i.x0 + 1) * (i.y1 - i.y0 + 1) * 2, [6, 5])
  puerta(pp[0], pp[1], 6, 2, 1); marcarCasa(id, s, 6, pp)
  for (const [x, y] of perimetro(s)) if (x !== pp[0] || y !== pp[1]) mut.clearTileHouseId(x, y, 6)
  ventanas(s, 6, [pp])
  const sx = lado === 'O' ? i.x1 : i.x0, sy = i.y0 + 1
  escalera(sx, sy, 6, 'dark wooden floor')
  piso(s, 5, 'dark wooden floor'); mut.setTileItems(sx, sy, 5, [{ id: 413 }]); muros(s, 5, muro); ocupar(s, 5)
  for (const [x, y] of celdas(interiorDe(s))) { mut.setTileHouseId(x, y, 5, id); ponerPZ(x, y, 5) }
  ventanas(s, 5, [])
  tejado(s, 4, 'pizarra')
  reservar(s, 1)
  limpiarEsquinas(s, 6, esquinasAntes, [6, 5])
  casasReg.push({ id, calle: 'Ciudad Alta', tipo: 'sede', rect: s, z: 6, pisos: [6, 5], puerta: pp, entrada })
  objetivos.push({ nombre: `sede ${id} (puerta)`, pos: pp })
}
rellenar(CALLES.filter(c => !['Paseo del Puerto', 'Subida a la Ciudad Alta'].includes(c.nombre)), 7)
rellenar(CALLES_ALTA, 6)
suma('casas', casas.length); suma('sedes', casas.filter(c => c.guildhall).length)

// bordes de los tejados (aleros) y suelos altos pintados después
mut.borderizeSelection(tocadas.slice(corteBordes).filter(t => t.z <= 6))

// ══ 7. Detalle: farolas, árboles, matas (guía de mapping) ═════════════════════════════════════════════════════
{
  // farolas a lo largo de las calles, cada 8-12 casillas, en el borde (sin tapar puertas)
  for (const [set, z] of [[calle, 7], [calleAlta, 6]] as [Set<string>, number][]) {
    const bordes: [number, number][] = []
    for (const k of set) { const [x, y] = de(k); if (N4.some(([dx, dy]) => brochaDe(x + dx, y + dy, z) === 'grass')) bordes.push([x, y]) }
    for (const [x, y] of bordes.sort((a, b) => a[0] - b[0] || a[1] - b[1])) {
      const fuera = N4.map(([dx, dy]) => [x + dx, y + dy]).find(([a, b]) => brochaDe(a, b, z) === 'grass' && soloSuelo(a, b, z) && !ocupado.has(k2(a, b)) && !ocupadoEdif.has(k3(a, b, z)) && (z === 6 || !T(a, b, 6)))
      if (!fuera) continue
      if (N8.some(([dx, dy]) => tipoItem.get(T(fuera[0] + dx, fuera[1] + dy, z)?.items.at(-1)?.id ?? 0) === 'door')) continue
      const antes = farolas.length
      lampara(fuera[0], fuera[1], z, 11)
      if (farolas.length > antes) ocupado.add(k2(fuera[0], fuera[1]))
    }
  }
  // vegetación: árboles en grupos fuera de la ciudad y algún árbol de jardín dentro; matas y flores
  const TUFTS: [number, number][] = [[6218, 7], [6217, 6], [21935, 5], [6215, 1.5]]
  const total = TUFTS.reduce((a, [, w]) => a + w, 0)
  const mata = () => { let r = Math.random() * total; for (const [id, w] of TUFTS) { r -= w; if (r < 0) return id } return 6218 }
  const enCiudad = (x: number, y: number) => x >= 1452
  const plantable = (x: number, y: number, z = 7) => { const k = k2(x, y); return T(x, y, z) && (z === 7 ? brochaDe(x, y) === 'grass' : brochaDe(x, y, 6) === 'grass') && soloSuelo(x, y, z) && !ocupado.has(k) && !(z === 7 && T(x, y, 6)) && !ocupadoEdif.has(k3(x, y, z)) && !N4.some(([dx, dy]) => calle.has(k2(x + dx, y + dy)) || camino.has(k2(x + dx, y + dy))) }
  // distancia (en casillas, 8 vecinos) a lo construido: calles, caminos, edificios, agua
  const dist = new Map<string, number>(); const cola: [number, number][] = []
  for (const k of tierra) { const [x, y] = de(k); if (calle.has(k) || camino.has(k) || agua.has(k) || ocupado.has(k) || ocupadoEdif.has(k3(x, y, 7)) || T(x, y, 6)) { dist.set(k, 0); cola.push([x, y]) } }
  for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; const dd = dist.get(k2(x, y))!; if (dd >= 6) continue; for (const [dx, dy] of N8) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !dist.has(v)) { dist.set(v, dd + 1); cola.push([x + dx, y + dy]) } } }
  const distDe = (x: number, y: number) => dist.get(k2(x, y)) ?? 7
  for (const k of tierra) {
    const [x, y] = de(k)
    if (!plantable(x, y)) continue
    const r = Math.random(), dd = distDe(x, y)
    const ciudad = enCiudad(x, y)
    const pArbol = ciudad ? (dd >= 4 ? 0.16 : dd === 3 ? 0.05 : 0.006) : (y < 1335 || y > 1440 || x < 1340) ? 0.05 : 0.018
    const pArbusto = ciudad ? (dd >= 3 ? 0.06 : 0.015) : 0.025
    if (r < pArbol) {
      const lista = ciudad ? [3617, 3619, 3621, 3622, 3614, 3615] : [3614, 3621, 3616, 3615, 3622, 3617, 3619]
      poner(x, y, 7, elegir(lista)); suma('arboles'); ocupado.add(k)
      for (const [dx, dy] of [[1, 1], [-1, 1], [2, 0]].slice(0, ciudad && dd < 4 ? 0 : azar(1, 3))) if (plantable(x + dx, y + dy)) { poner(x + dx, y + dy, 7, elegir(lista)); ocupado.add(k2(x + dx, y + dy)); suma('arboles') }
    } else if (r < pArbol + pArbusto) { poner(x, y, 7, Math.random() < 0.6 ? 3681 : 3682); suma('arbustos') }
    else if (r < pArbol + pArbusto + 0.18) { poner(x, y, 7, mata()); suma('matas') }
    else if (r < pArbol + pArbusto + 0.2) { poner(x, y, 7, elegir([3655, 3654, 3656, 6227])); suma('flores') }
    else if (r < pArbol + pArbusto + 0.207 && !ciudad) { poner(x, y, 7, elegir([1856, 1857, 1858])); suma('piedras') }
  }
  const distAlta = new Map<string, number>(); const colaA: [number, number][] = []
  for (const k of alta) { const [x, y] = de(k); if (calleAlta.has(k) || ocupado.has(k) || ocupadoEdif.has(k3(x, y, 6))) { distAlta.set(k, 0); colaA.push([x, y]) } }
  for (let i = 0; i < colaA.length; i++) { const [x, y] = colaA[i]; const dd = distAlta.get(k2(x, y))!; if (dd >= 5) continue; for (const [dx, dy] of N8) { const v = k2(x + dx, y + dy); if (alta.has(v) && !distAlta.has(v)) { distAlta.set(v, dd + 1); colaA.push([x + dx, y + dy]) } } }
  for (const k of alta) {
    const [x, y] = de(k); if (!plantable(x, y, 6)) continue
    const r = Math.random(), dd = distAlta.get(k) ?? 6
    if (r < (dd >= 3 ? 0.12 : 0.01)) { poner(x, y, 6, elegir([3617, 3619, 3621, 3622])); ocupado.add(k); suma('arboles') }
    else if (r < (dd >= 2 ? 0.17 : 0.03)) poner(x, y, 6, elegir([3681, 3682]))
    else if (r < 0.3) poner(x, y, 6, mata())
    else if (r < 0.32) poner(x, y, 6, elegir([3655, 3654, 3656, 6227]))
  }
  // musgo y piedras en la roca de la meseta y los montes
  for (const k of [...roca, ...monte]) { const [x, y] = de(k); if (soloSuelo(x, y) && Math.random() < 0.05) poner(x, y, 7, elegir([1855, 1856, 1858, 4579])) }
}

// ══ 8. Zonas, pueblo, spawns ══════════════════════════════════════════════════════════════════════════════════
for (const [id, pts] of Object.entries(puntosZona)) zona(+id, { 1: 'Templo del Ultimo Faro', 2: 'Depot y Banco', 5: 'Taberna del Faro', 7: 'Puerto', 9: 'Plaza del Faro', 15: 'Ultimo Faro', 41: 'Aldea del Molino', 43: 'Ciudad Alta' }[+id] ?? `zona ${id}`, pts)
zona(40, 'Ciudad de Vigilia', [...tierra].map(de).filter(([x]) => x >= 1452).map(([x, y]) => [x, y, 7] as P))
zona(42, 'Cloaca de Vigilia', [...cloaca].map(de).map(([x, y]) => [x, y, 8] as P))
zona(44, 'Campo de Vigilia', [...tierra].map(de).filter(([x]) => x < 1452).map(([x, y]) => [x, y, 7] as P))
const pueblo = map.towns.find((t: any) => t.id === 1)
if (!pueblo) throw new Error('sin pueblo 1')
Object.assign(pueblo, { name: 'Vigilia', templeX: TEMPLO_PUEBLO[0], templeY: TEMPLO_PUEBLO[1], templeZ: TEMPLO_PUEBLO[2] })
// Spawns: los del bosque (x < X_CORTE) + ratas de la cloaca (3-5 por cada 100 casillas, regla K6)
const spawnViejo = leer(path.join(DIR, 'vigilia-monster.xml'))
const bloquesViejos = [...spawnViejo.matchAll(/\t<monster centerx="(\d+)"[\s\S]*?\n\t<\/monster>/g)].filter(m => +m[1] < X_CORTE).map(m => m[0])
const pisable8 = (x: number, y: number) => cloaca.has(k2(x, y)) && !canal.has(k2(x, y)) && soloSuelo(x, y, 8) && !REJILLAS.some(([a, b]) => Math.abs(a - x) + Math.abs(b - y) <= 2)
const ratas: string[] = []
const centrosRata: [number, number][] = [[1470, 1410], [1484, 1410], [1497, 1412], [1518, 1413], [1490, 1398], [1490, 1373], [1480, 1420], [1480, 1443], [1508, 1420], [1514, 1441]]
for (const [cx, cy] of centrosRata) {
  let c: [number, number] | null = null
  for (let r = 0; r <= 3 && !c; r++) for (let dy = -r; dy <= r && !c; dy++) for (let dx = -r; dx <= r && !c; dx++) if (pisable8(cx + dx, cy + dy)) c = [cx + dx, cy + dy]
  if (!c) throw new Error(`sin sitio para ratas en ${cx},${cy}`)
  const lineas = [`\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="8" radius="3">`]
  const usados = new Set<string>(); let n = 0
  for (let i = 0; i < 40 && n < 2; i++) { const dx = azar(-3, 3), dy = azar(-3, 3); if (usados.has(k2(dx, dy)) || !pisable8(c[0] + dx, c[1] + dy)) continue; usados.add(k2(dx, dy)); lineas.push(`\t\t<monster name="Rata" x="${dx}" y="${dy}" z="8" spawntime="60" />`); n++ }
  lineas.push('\t</monster>'); ratas.push(lineas.join('\n')); suma('ratas_cloaca', n)
}
const spawnXml = ['<?xml version="1.0"?>', '<monsters>', ...bloquesViejos, ...ratas, '</monsters>'].join('\n') + '\n'

mut.commitBatch()

// ══ 9. Comprobaciones ════════════════════════════════════════════════════════════════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const saltos = new Map<string, P>()
for (const e of escaleras) { saltos.set(e.sube.join(','), e.llega); saltos.set(e.baja.join(','), e.vuelve) }
for (const [a, b] of saltosExtra) saltos.set(a.join(','), b)
const b = construccion.bosque
saltos.set(b.boca.join(','), [b.rampa[0], b.rampa[1] - 1, 8]); saltos.set(b.rampa.join(','), [b.boca[0], b.boca[1] + 1, 7])
// usar (rejilla, escalera de mano): se puede desde la casilla de al lado; para el BFS cuenta como pisarla
const usables = new Set(REJILLAS.flatMap(([x, y]) => [`${x},${y},7`, `${x},${y},8`]))
function alcanzables(desde: P) {
  const visto = new Set<string>([desde.join(',')]); const cola: P[] = [desde]
  const pasos = new Map<string, number>([[desde.join(','), 0]])
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = `${x},${y},${z}`
    const s = saltos.get(k)
    const vecinos = (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]) as P[]
    if (usables.has(k) && s === undefined) { /* nada */ }
    for (const v of vecinos) {
      const kv = v.join(','); if (visto.has(kv)) continue
      if (!transitable(...v) && !saltos.has(kv) && !usables.has(kv)) continue
      visto.add(kv); pasos.set(kv, pasos.get(k)! + 1); cola.push(v)
    }
  }
  return { visto, pasos }
}
const { visto: alcanza, pasos } = alcanzables(TEMPLO_PUEBLO)
const fallos: string[] = []
const llega = (p: P, adyacente = false) => adyacente ? N8.some(([dx, dy]) => alcanza.has(`${p[0] + dx},${p[1] + dy},${p[2]}`)) : alcanza.has(p.join(','))
for (const o of objetivos) if (!llega(o.pos, o.adyacente)) fallos.push(`${o.nombre} inalcanzable (${o.pos})`)
for (const c of casas) if (!alcanza.has(`${c.entryX},${c.entryY},${c.entryZ}`)) fallos.push(`casa ${c.id} «${c.name}»: entrada inalcanzable`)
for (const p of Object.values(PORTALES)) if (!llega(p)) fallos.push(`portal ${p} inalcanzable`)
for (const [x, y] of REJILLAS) if (!alcanza.has(`${x},${y + 1},8`) && !alcanza.has(`${x},${y},8`)) fallos.push(`cloaca bajo la rejilla ${x},${y} inalcanzable`)
const fort = b.portal_fortaleza as P
if (!llega(fort)) fallos.push('portal de la Fortaleza inalcanzable')
if (!llega(b.cartel as P, true)) fallos.push('cartel del bosque inalcanzable')
const pasosA = (p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => pasos.get(`${p[0] + dx},${p[1] + dy},${p[2]}`) ?? 1e9)) : (pasos.get(p.join(',')) ?? -1)
const medidas = {
  templo_a_puerta_oeste: pasosA([1459, 1400, 7]), templo_a_aldea: pasosA(CRUCE), templo_a_linde: pasosA([1306, 1400, 7]),
  templo_a_depot: pasosA(registro.lockers[0], true), templo_a_banco: pasosA([1532, 1406, 7], true), templo_a_malecon: pasosA([1558, 1430, 7]),
  templo_a_maren: pasosA([1578, 1418, 7], true), templo_a_cloaca: pasosA(REJILLAS[0]), templo_a_talleres: pasosA([TALLERES.x1, 1353, 7]), templo_a_faro: pasosA(registro.faro.puerta),
}
console.log('cifras', JSON.stringify(cifras))
console.log('pasos', JSON.stringify(medidas))
console.log(`alcanzables: ${alcanza.size} casillas; ${casas.length} casas; ${fallos.length} fallos`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente en ${t.x},${t.y},${t.z}`)
// Regla 14 (paso 10) y Regla 15: la propiedad completa, con el mismo validador que el editor
if (lotesInvalidos.length) console.log(`lotes descartados por la Regla 14: ${lotesInvalidos.length}\n  ${lotesInvalidos.join('\n  ')}`)
{
  const v = reglas.validarCasas({ tiles: map.tiles, casas: casas as any, pueblos: map.towns, objetos: oraculoCasas, meta: null, objetosDeTodoElMapa: false })
  const cuenta: Record<string, number> = {}
  for (const p of v.problemas) cuenta[`${p.severidad} ${p.codigo}`] = (cuenta[`${p.severidad} ${p.codigo}`] ?? 0) + 1
  console.log(`reglas de casas: ${v.resumen.errores} errores, ${v.resumen.avisos} avisos ${JSON.stringify(cuenta)}`)
  if (process.argv.includes('--avisos-casas')) for (const p of v.problemas) if (p.severidad === 'aviso') console.log(`  [aviso] ${p.codigo}: ${p.mensaje} ${p.posiciones.slice(0, 4).map(q => `${q.x},${q.y},${q.z}`).join(' ')}`)
  for (const p of v.problemas) if (p.severidad === 'error') fallos.push(`[casas] ${p.codigo}: ${p.mensaje} ${p.posiciones.slice(0, 3).map(q => `${q.x},${q.y},${q.z}`).join(' ')}`)
}
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); if (!process.argv.includes('--vista')) process.exit(1) }   // --vista: escribe igual, solo para mirar

// ══ 10. Escribir ═════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [VIGILIA2]: ciudad de puerto, campo y Aldea del Molino (tools/map-editor/scripts/rehacer_vigilia.mts)']
map.description = map.rawDescriptions.join('')
const salidaDir = arg('--salida') ? path.resolve(arg('--salida')!) : DIR
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
fs.mkdirSync(salidaDir, { recursive: true })
if (salidaDir === DIR) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-VIGILIA2-${f}`))
  console.log(`respaldo: ${resp}/${marca}-VIGILIA2-*`)
}
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(salidaDir, path.basename(MAPA)), bytes)
fs.writeFileSync(path.join(salidaDir, 'vigilia-house.xml'), serializeHousesXml(casas as any))
const zonasViejas = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
const enUso = new Set<number>(); for (const t of map.tiles.values()) for (const z of t.zones ?? []) enUso.add(z)
const zonasFinal = [...zonasViejas.filter((z: any) => enUso.has(z.id) && !zonasUsadas.some(u => u.id === z.id)), ...zonasUsadas].sort((a: any, c: any) => a.id - c.id)
fs.writeFileSync(path.join(salidaDir, 'vigilia-zones.xml'), serializeZonesXml(zonasFinal))
fs.writeFileSync(path.join(salidaDir, 'vigilia-monster.xml'), spawnXml)
const nuevo = { ...construccion }
for (const k of ['estaciones', 'lockers', 'puertas_publicas', 'casas', 'bahia_arena', 'templo', 'depot', 'puestos', 'taberna', 'talleres', 'puerto', 'e5', 'npc', 'deco', 'faro']) delete nuevo[k]
Object.assign(nuevo, {
  escaleras, estaciones: registro.estaciones, lockers: registro.lockers, puertas_publicas: registro.puertas_publicas, npc: registro.npc,
  templo: registro.templo, depot: registro.depot, taberna: registro.taberna, talleres: registro.talleres, faro: registro.faro,
  casas: casasReg,
  vigilia2: { portales: PORTALES, rejillas: REJILLAS, saltos: saltosExtra, calles: CALLES.map(c => c.nombre), medidas, cifras, fortaleza_dx: FORT.dx },
})
nuevo.fortaleza = { ...construccion.fortaleza, origen: { x: construccion.fortaleza.origen.x + FORT.dx, y: construccion.fortaleza.origen.y } }
fs.writeFileSync(path.join(salidaDir, 'construccion.json'), JSON.stringify(nuevo, null, 1))
console.log(`${path.join(salidaDir, path.basename(MAPA))}: ${bytes.length} bytes, ${map.tiles.size} casillas`)
