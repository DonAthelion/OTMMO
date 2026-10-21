// Vigilia BOSQUE: el área de nivel 1-10 al oeste de la isla («Bosque del Tuerto»). Diseño: vault OT-MMO/area-1-10.
// Se aplica UNA vez sobre el mapa con [FARO] (marca «[BOSQUE]»), con respaldo y BFS de accesibilidad antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_bosque.mts [--mapa RUTA.otbm] [--seco]
//
// La isla crece hacia el oeste con una segunda elipse que se une a la costa de Poniente. No toca nada de la isla
// original salvo su playa oeste (ahora queda tierra adentro). Contenido, de este a oeste:
//   Linde del Bosque (1-4, lobos y serpientes) → Bosque Profundo (5-8, bandidos) con el Campamento Furtivo al sur
//   (4-7) y la colina de la Cueva de los Contrabandistas al norte (piso 8, 7-10) → Fortaleza de los Bandidos (por
//   fuera; el dungeon es otra instancia). Escribe vigilia-monster.xml (spawns), zonas 30-34 y la sección «bosque»
//   de construccion.json.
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

let semilla = 2718281
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (igual que decorar_vigilia.mts) ───────────────────────────────────────────────────────────────────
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
if (!map.rawDescriptions.some(d => d.includes('[FARO]'))) { console.error(`${MAPA} no tiene [FARO]: corre antes construir_faro.mts`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[BOSQUE]'))) { console.error(`${MAPA} ya tiene el bosque. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia BOSQUE')

type P = [number, number, number]
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const k2 = (x: number, y: number) => `${x},${y}`
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }

// ── Geometría ────────────────────────────────────────────────────────────────────────────────────────────────
// Isla original (mismo contorno que generar_vigilia.mts) y la tierra nueva del bosque
function dIsla(x: number, y: number) { const dx = x - 1400, dy = y - 1398, t = Math.atan2(dy, dx); return Math.hypot(dx / 102, dy / 90) / (1 + 0.045 * Math.sin(3 * t + 1) + 0.03 * Math.sin(5 * t + 2) + 0.02 * Math.sin(9 * t + 0.5)) }
const BCX = 1228, BCY = 1404
function dBosque(x: number, y: number) { const dx = x - BCX, dy = y - BCY, t = Math.atan2(dy, dx); return Math.hypot(dx / 92, dy / 76) / (1 + 0.05 * Math.sin(3 * t + 0.3) + 0.03 * Math.sin(7 * t + 1.1) + 0.015 * Math.sin(11 * t + 2)) }
const CAJA = { x0: 1128, y0: 1318, x1: 1330, y1: 1492 }
const FARO = [1376, 1486]
const cercaFaro = (x: number, y: number) => Math.hypot(x - FARO[0], y - FARO[1]) < 11 || (x >= 1373 && x <= 1378 && y >= 1474 && y <= 1482)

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

// Lugares (todo en el piso 7 salvo la cueva)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number }[] = [
  { nombre: 'Camino del Tuerto', radio: 1.3, pts: [[1306, 1400], [1294, 1397], [1280, 1402], [1264, 1399], [1248, 1404], [1232, 1400], [1216, 1404], [1200, 1400], [1186, 1400]] },
  { nombre: 'Senda de la Cueva', radio: 0.9, pts: [[1248, 1404], [1251, 1392], [1247, 1379], [1244, 1366]] },
  { nombre: 'Senda del Campamento', radio: 0.9, pts: [[1232, 1400], [1230, 1413], [1225, 1425]] },
]
const COLINA = { cx: 1244, cy: 1353, rx: 10, ry: 7 }            // monte de la cueva
const BOCA: P = [1244, 1362, 7]                                   // escalera que baja (485 «stairway», floorchange down)
const CAMPO = { cx: 1222, cy: 1437, r: 9 }                        // claro del Campamento Furtivo
const FORTALEZA = { x0: 1148, y0: 1384, x1: 1174, y1: 1416 }      // muro exterior; puerta al este (y 1399-1401)
const PORTAL: P = [1178, 1400, 7]                                 // lo crea el script del dungeon (reservado y libre)
const CARTEL: P = [1302, 1396, 7]
const enColina = (x: number, y: number) => Math.hypot((x - COLINA.cx) / COLINA.rx, (y - COLINA.cy) / COLINA.ry) < 1 + 0.08 * Math.sin(Math.atan2(y - COLINA.cy, x - COLINA.cx) * 5)
const enFortaleza = (x: number, y: number, m = 0) => x >= FORTALEZA.x0 - m && x <= FORTALEZA.x1 + m && y >= FORTALEZA.y0 - m && y <= FORTALEZA.y1 + m

// Cueva (piso 8): salas unidas por túneles. La rampa de subida queda en la boca, mirando al sur.
const SALAS: { nombre: string; c: [number, number]; r: number }[] = [
  { nombre: 'entrada', c: [1244, 1357], r: 4.5 },
  { nombre: 'almacén', c: [1236, 1340], r: 6.5 },
  { nombre: 'galería este', c: [1262, 1346], r: 6 },
  { nombre: 'galería oeste', c: [1220, 1351], r: 5.5 },
  { nombre: 'guarida', c: [1250, 1326], r: 7.5 },
]
const TUNELES: [number, number][][] = [
  [[1244, 1357], [1240, 1348], [1236, 1340]],
  [[1244, 1357], [1253, 1352], [1262, 1346]],
  [[1236, 1340], [1228, 1346], [1220, 1351]],
  [[1236, 1340], [1243, 1332], [1250, 1326]],
  [[1262, 1346], [1258, 1335], [1250, 1326]],
]
const RAMPA: P = [BOCA[0], BOCA[1], 8]      // 1954 «ramp» floorchange south: subir deja en (BOCA.x, BOCA.y + 1, 7)

// ── 1. Terreno del piso 7: tierra nueva, playa y caminos ─────────────────────────────────────────────────────
const plano = new Map<string, string>()
const tierraNueva = new Set<string>()
for (let y = CAJA.y0; y <= CAJA.y1; y++) for (let x = CAJA.x0; x <= CAJA.x1; x++) {
  const d = dBosque(x, y)
  if (d >= 1 || cercaFaro(x, y)) continue
  const t = T(x, y, 7)
  if (t && (t.houseId || t.zones?.length)) continue
  const b = brochaDe(x, y)
  if (dIsla(x, y) < 0.94 && b !== 'sea' && b !== 'sand' && b !== undefined) continue   // tierra de la isla original: intacta
  plano.set(k2(x, y), d > 0.94 ? 'sand' : 'grass')
  tierraNueva.add(k2(x, y))
}
const caminos = new Set<string>()
for (const c of CAMINOS) for (const [px, py] of catmull(c.pts)) {
  const r = Math.ceil(c.radio)
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
    const x = Math.round(px + dx), y = Math.round(py + dy)
    if (Math.hypot(x - px, y - py) <= c.radio && (tierraNueva.has(k2(x, y)) || brochaDe(x, y) === 'dirt' || brochaDe(x, y) === 'grass')) {
      plano.set(k2(x, y), 'dirt'); caminos.add(k2(x, y)); tierraNueva.add(k2(x, y))
    }
  }
}
// Claro del campamento: tierra pisada con parches de hierba
for (let y = CAMPO.cy - CAMPO.r; y <= CAMPO.cy + CAMPO.r; y++) for (let x = CAMPO.cx - CAMPO.r; x <= CAMPO.cx + CAMPO.r; x++)
  if (Math.hypot(x - CAMPO.cx, y - CAMPO.cy) <= CAMPO.r - 1 && tierraNueva.has(k2(x, y))) plano.set(k2(x, y), Math.random() < 0.8 ? 'dirt' : 'grass')
// Colina: monte (impasable) con la boca de la cueva al sur
for (let y = COLINA.cy - COLINA.ry - 2; y <= COLINA.cy + COLINA.ry + 2; y++) for (let x = COLINA.cx - COLINA.rx - 2; x <= COLINA.cx + COLINA.rx + 2; x++)
  if (enColina(x, y) && tierraNueva.has(k2(x, y))) plano.set(k2(x, y), 'mountain')
for (let y = BOCA[1] - 1; y <= BOCA[1] + 2; y++) for (let x = BOCA[0] - 1; x <= BOCA[0] + 1; x++) plano.set(k2(x, y), 'dirt')
for (let y = BOCA[1] - 4; y <= BOCA[1] - 2; y++) plano.set(k2(BOCA[0], y), 'mountain')
// Fortaleza: patio de tierra (cerrado) y explanada delante de la puerta
for (let y = FORTALEZA.y0; y <= FORTALEZA.y1; y++) for (let x = FORTALEZA.x0; x <= FORTALEZA.x1; x++) plano.set(k2(x, y), Math.random() < 0.94 ? 'dirt' : 'grass')
for (let y = 1396; y <= 1404; y++) for (let x = FORTALEZA.x1 + 1; x <= FORTALEZA.x1 + 8; x++) if (tierraNueva.has(k2(x, y))) plano.set(k2(x, y), 'dirt')

for (const [key, s] of plano) { const [x, y] = key.split(',').map(Number); suelo(x, y, 7, s) }
suma('casillas_nuevas_z7', plano.size)

// ── 2. Cueva (piso 8) ────────────────────────────────────────────────────────────────────────────────────────
const cueva = new Set<string>()
for (const s of SALAS) {
  const r = Math.ceil(s.r) + 1
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
    const t = Math.atan2(dy, dx), rr = s.r * (1 + 0.12 * Math.sin(3 * t + s.c[0]) + 0.08 * Math.sin(5 * t + s.c[1]))
    if (Math.hypot(dx, dy) <= rr) cueva.add(k2(s.c[0] + dx, s.c[1] + dy))
  }
}
for (const tun of TUNELES) for (const [px, py] of catmull(tun)) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++)
  if (Math.hypot(dx, dy) <= 1.2) cueva.add(k2(Math.round(px + dx), Math.round(py + dy)))
cueva.add(k2(RAMPA[0], RAMPA[1])); cueva.add(k2(RAMPA[0], RAMPA[1] - 1))
for (const key of cueva) { const [x, y] = key.split(',').map(Number); if (T(x, y, 8)) throw new Error(`(${x},${y},8) ya existía`); suelo(x, y, 8, 'cave') }
suma('casillas_cueva', cueva.size)

mut.borderizeSelection(tocadas)

// ── 3. Estructuras ───────────────────────────────────────────────────────────────────────────────────────────
const bloqueados = new Set<string>()          // casillas donde no puede ir vegetación (caminos, puertas, reservas)
for (const key of caminos) bloqueados.add(key)
const reservar = (x: number, y: number, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) bloqueados.add(k2(x + dx, y + dy)) }
// Boca de la cueva y rampa
poner(BOCA[0], BOCA[1], 7, 485); reservar(BOCA[0], BOCA[1] + 1, 1); reservar(BOCA[0], BOCA[1], 1)
poner(BOCA[0], BOCA[1] - 1, 7, 7181)                                   // abertura de cueva en la roca, encima de la escalera
for (const [x, y] of [[COLINA.cx - 5, COLINA.cy - 3], [COLINA.cx + 3, COLINA.cy - 4], [COLINA.cx + 6, COLINA.cy]] as [number, number][])
  if ([[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => brochaDe(x + dx, y + dy) === 'mountain')) {
    const [a, b, c, d] = elegir([[1783, 1784, 1785, 1786], [1787, 1788, 1789, 1790]])
    poner(x, y, 7, a); poner(x + 1, y, 7, b); poner(x, y + 1, 7, c); poner(x + 1, y + 1, 7, d); suma('rocas_colina')
  }
// cima de la colina: piedras, musgo y algún árbol seco para que no sea una losa lisa
for (let y = COLINA.cy - COLINA.ry; y <= COLINA.cy + COLINA.ry; y++) for (let x = COLINA.cx - COLINA.rx; x <= COLINA.cx + COLINA.rx; x++) {
  if (brochaDe(x, y) !== 'mountain' || !soloSuelo(x, y) || Math.abs(x - BOCA[0]) <= 1 && y >= BOCA[1] - 2) continue
  const r = Math.random()
  if (r < 0.06) { poner(x, y, 7, elegir([1855, 1856, 1857, 1858])); suma('piedras_colina') }
  else if (r < 0.09) { poner(x, y, 7, 4579); suma('musgo_colina') }
  else if (r < 0.105) { poner(x, y, 7, elegir([3623, 3624, 3633])); suma('arboles_secos_colina') }
}
poner(RAMPA[0], RAMPA[1], 8, 1954)
if (cambioPiso.get(485) !== 'down' || cambioPiso.get(1954) !== 'south') throw new Error('floorchange inesperado en 485/1954')
// Cartel a la entrada del bosque
poner(CARTEL[0], CARTEL[1], 7, 2012, { text: 'Bosque del Tuerto. Lobos en la linde; bandidos mas adentro. Niveles 1 a 10.' }); reservar(CARTEL[0], CARTEL[1], 0)
// Fortaleza: empalizada con torres de piedra en las esquinas y portón de madera al este. Por fuera se ve el patio
// (tiendas, hoguera), pero el portón está cerrado: se entra por el portal, al dungeon de la instancia.
{
  const f = FORTALEZA
  // (los «wooden gate» de 15.25 son tramos de un portón horizontal: en el muro este la entrada se marca con braseros y estandartes)
  for (let x = f.x0; x <= f.x1; x++) for (const y of [f.y0, f.y1]) mut.paintWall(x, y, 7, wb('palisade'))
  for (let y = f.y0 + 1; y < f.y1; y++) for (const x of [f.x0, f.x1]) mut.paintWall(x, y, 7, wb('palisade'))
  for (const [tx, ty] of [[f.x0, f.y0], [f.x1 - 2, f.y0], [f.x0, f.y1 - 2], [f.x1 - 2, f.y1 - 2]]) {   // torres 3×3
    for (let y = ty; y <= ty + 2; y++) for (let x = tx; x <= tx + 2; x++) { const t = T(x, y, 7)!; t.items = t.items.filter(i => !reg.isWallItem(i.id)) }
    for (let y = ty; y <= ty + 2; y++) for (let x = tx; x <= tx + 2; x++) if (x === tx || x === tx + 2 || y === ty || y === ty + 2) mut.paintWall(x, y, 7, wb('stone wall'))
  }
  for (const y of [1397, 1403]) poner(f.x1 + 1, y, 7, 2110)                               // braseros a los lados del portón
  for (const y of [1396, 1404]) mut.paintDoodad(f.x1 + 1, y, 7, db('tattered banner1'))
  const cx = Math.floor((f.x0 + f.x1) / 2), cy = Math.floor((f.y0 + f.y1) / 2)
  mut.paintDoodad(cx - 6, cy - 8, 7, db('gray striped tent')); mut.paintDoodad(cx + 3, cy - 9, 7, db('red striped tent'))
  mut.paintDoodad(cx - 7, cy + 5, 7, db('red striped tent')); mut.paintDoodad(cx + 4, cy + 6, 7, db('gray striped tent'))
  poner(cx, cy, 7, 1998)
  for (const [x, y, id] of [[cx + 7, cy - 2, 2471], [cx + 7, cy - 1, 2471], [cx + 8, cy - 2, 2473], [cx - 9, cy, 2519], [cx - 9, cy + 1, 2523], [cx + 1, cy + 2, 2742]] as [number, number, number][]) poner(x, y, 7, id)
  for (let y = f.y0 - 1; y <= f.y1 + 1; y++) for (let x = f.x0 - 1; x <= f.x1 + 1; x++) bloqueados.add(k2(x, y))
  reservar(PORTAL[0], PORTAL[1], 1)
  for (let y = 1396; y <= 1404; y++) for (let x = f.x1 + 1; x <= f.x1 + 8; x++) bloqueados.add(k2(x, y))
}
// Campamento Furtivo: empalizada con dos entradas (N y E), 2 tiendas, hoguera, leña, cajas y barriles
{
  const c = CAMPO, anillo: [number, number][] = []
  for (let y = c.cy - c.r; y <= c.cy + c.r; y++) for (let x = c.cx - c.r; x <= c.cx + c.r; x++) {
    const d = Math.hypot(x - c.cx, y - c.cy)
    if (d > c.r - 0.5 && d <= c.r + 0.5 && tierraNueva.has(k2(x, y))) anillo.push([x, y])
  }
  const hueco = (x: number, y: number) => (Math.abs(x - c.cx) <= 1 && y < c.cy) || (Math.abs(y - c.cy) <= 1 && x > c.cx)
  for (const [x, y] of anillo) if (!hueco(x, y)) mut.paintWall(x, y, 7, wb('palisade'))
  for (let y = c.cy - c.r - 1; y <= c.cy + c.r + 1; y++) for (let x = c.cx - c.r - 1; x <= c.cx + c.r + 1; x++) if (Math.hypot(x - c.cx, y - c.cy) <= c.r + 1) bloqueados.add(k2(x, y))
  mut.paintDoodad(c.cx - 5, c.cy - 4, 7, db('gray striped tent'))
  mut.paintDoodad(c.cx + 2, c.cy + 3, 7, db('red striped tent'))
  poner(c.cx, c.cy, 7, 1998)                                   // hoguera encendida
  for (const [x, y, id] of [[c.cx - 1, c.cy + 1, 2742], [c.cx - 6, c.cy + 2, 2471], [c.cx - 6, c.cy + 3, 2471], [c.cx - 5, c.cy + 3, 2473],
    [c.cx + 5, c.cy - 4, 2519], [c.cx + 6, c.cy - 3, 2523], [c.cx - 2, c.cy - 6, 2742]] as [number, number, number][]) poner(x, y, 7, id)
  mut.paintDoodad(c.cx + 3, c.cy - 6, 7, db('barbarian banner'))
}

// ── 4. Vegetación: de lo grande a lo pequeño (guía de mapping §1.1 y §5 «Bosque») ─────────────────────────────
const ARBOLES_BOSQUE = [3614, 7024, 3621, 3614, 7024, 3616, 3615, 3622]
const ARBOLES_LINDE = [3621, 3617, 3619, 3622, 3614, 3615]
const libreVeg = (x: number, y: number) => tierraNueva.has(k2(x, y)) && !bloqueados.has(k2(x, y)) && ['grass'].includes(brochaDe(x, y) ?? '') && soloSuelo(x, y)
// zona por distancia al oeste: linde (x > 1262), profundo (resto); el claro y la fortaleza ya están bloqueados
const enLinde = (x: number) => x > 1262
const cercaCamino = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (caminos.has(k2(x + dx, y + dy))) return true; return false }
const plantable = (x: number, y: number) => libreVeg(x, y) && !cercaCamino(x, y, 1) && N8.every(([dx, dy]) => !T(x + dx, y + dy, 7)?.items.some(i => !flags(i.id).bank && !reg.borderItemIds.has(i.id) && flags(i.id).unpass && !reg.isWallItem(i.id)) || Math.random() < 0.35)
const hierbaNueva = [...tierraNueva].map(k => k.split(',').map(Number)).filter(([x, y]) => libreVeg(x, y))
// Piedras grandes primero (rocas 2×2 sueltas en el bosque profundo)
for (let i = 0; i < 18; i++) {
  const [x, y] = elegir(hierbaNueva)
  if (enLinde(x) || ![[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => plantable(x + dx, y + dy))) continue
  const [a, b, c, d] = elegir([[1783, 1784, 1785, 1786], [1787, 1788, 1789, 1790], [1868, 1869, 1870, 1871]])
  poner(x, y, 7, a); poner(x + 1, y, 7, b); poner(x, y + 1, 7, c); poner(x + 1, y + 1, 7, d); suma('rocas')
  for (const [dx, dy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) bloqueados.add(k2(x + dx, y + dy))
}
// Árboles en grupos de 2-4 y racimos de arbusto/abeto pequeño
for (const [x, y] of hierbaNueva) {
  if (!plantable(x, y)) continue
  const linde = enLinde(x)
  const pArbol = linde ? 0.022 : 0.06, pRacimo = linde ? 0.02 : 0.03
  const r = Math.random()
  if (r < pArbol) {
    const n = azar(2, 4)
    const lista = linde ? ARBOLES_LINDE : ARBOLES_BOSQUE
    poner(x, y, 7, elegir(lista)); suma('arboles')
    for (const [dx, dy] of [[1, 1], [-1, 1], [2, 0], [0, 2], [-2, 1]].slice(0, n - 1)) if (plantable(x + dx, y + dy)) { poner(x + dx, y + dy, 7, elegir(lista)); suma('arboles') }
    if (plantable(x, y - 1) && Math.random() < 0.5) { poner(x, y - 1, 7, elegir([3681, 3682, 3699])); suma('arbustos') }
  } else if (r < pArbol + pRacimo) {
    const piezas = azar(2, 3)
    for (const [dx, dy] of [[0, 0], [1, 0], [0, 1]].slice(0, piezas)) if (plantable(x + dx, y + dy)) { poner(x + dx, y + dy, 7, Math.random() < 0.55 ? 3681 : 3682); suma('arbustos') }
  } else if (!linde && r < pArbol + pRacimo + 0.004 && plantable(x + 1, y)) {
    poner(x, y, 7, 3627); poner(x + 1, y, 7, 3628); suma('arboles_muertos')   // árbol muerto en par (W + E)
  }
}
// Lo pequeño: matas de hierba, setas a la sombra, piedras y flores en la linde
{
  const TUFTS: [number, number][] = [[6218, 7], [6217, 6], [21935, 5], [6215, 1.5]]
  const total = TUFTS.reduce((a, [, w]) => a + w, 0)
  const mata = () => { let r = Math.random() * total; for (const [id, w] of TUFTS) { r -= w; if (r < 0) return id } return 6218 }
  const SETAS = [3916, 3917, 3914, 3915, 3723, 3724, 3725, 3726]
  for (const key of tierraNueva) {
    const [x, y] = key.split(',').map(Number)
    if (!libreVeg(x, y)) continue
    const sombra = N8.filter(([dx, dy]) => T(x + dx, y + dy, 7)?.items.some(i => ARBOLES_BOSQUE.includes(i.id))).length
    const r = Math.random()
    if (r < 0.012) { poner(x, y, 7, elegir([1856, 1855, 1858])); suma('piedras') }
    else if (r < 0.20) { poner(x, y, 7, mata()); suma('matas') }
    else if (sombra && !enLinde(x) && r < 0.23) { poner(x, y, 7, elegir(SETAS)); suma('setas') }
    else if (enLinde(x) && r < 0.21) { poner(x, y, 7, elegir([3655, 3654, 3656])); suma('flores') }
  }
  for (const key of caminos) { const [x, y] = key.split(',').map(Number); if (soloSuelo(x, y) && !bloqueados.has(k2(x, y)) && Math.random() < 0.03) { poner(x, y, 7, elegir([1857, 1858])); suma('piedrecitas_camino') } }
}
// Cueva: piedras, escombros y huesos sueltos (sin tapar la rampa ni los túneles de 1 casilla)
for (const key of cueva) {
  const [x, y] = key.split(',').map(Number)
  if (Math.abs(x - RAMPA[0]) <= 1 && Math.abs(y - RAMPA[1]) <= 2) continue
  const vecinas = N4.filter(([dx, dy]) => cueva.has(k2(x + dx, y + dy))).length
  if (vecinas < 4) continue
  const r = Math.random()
  if (r < 0.03) { poner(x, y, 8, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.05) { poner(x, y, 8, azar(6475, 6487)); suma('escombros_cueva') }
}
// Guarida: botín de contrabandistas (cajas y barriles contra la pared)
{
  const [gx, gy] = SALAS[4].c
  for (const [dx, dy, id] of [[-4, -3, 2471], [-3, -3, 2471], [-4, -2, 2473], [4, 2, 2519], [5, 1, 2523], [3, 3, 2471]] as [number, number, number][])
    if (cueva.has(k2(gx + dx, gy + dy))) poner(gx + dx, gy + dy, 8, id)
  // braseros (la única luz bajo tierra), fuera del centro de cada sala
  for (const s of SALAS) if (cueva.has(k2(s.c[0] + 2, s.c[1] - 2))) poner(s.c[0] + 2, s.c[1] - 2, 8, 2110)
}

// ── 5. Zonas y spawns ────────────────────────────────────────────────────────────────────────────────────────
const ZONAS = [
  { id: 30, name: 'Linde del Bosque' }, { id: 31, name: 'Campamento Furtivo' }, { id: 32, name: 'Bosque Profundo' },
  { id: 33, name: 'Cueva de los Contrabandistas' }, { id: 34, name: 'Fortaleza de los Bandidos' },
]
for (const key of tierraNueva) {
  const [x, y] = key.split(',').map(Number)
  if (!T(x, y, 7) || brochaDe(x, y) === 'sand') continue
  const z = enFortaleza(x, y, 9) ? 34 : Math.hypot(x - CAMPO.cx, y - CAMPO.cy) <= CAMPO.r + 1 ? 31 : enLinde(x) ? 30 : 32
  mut.addTileZone(x, y, 7, z)
}
for (const key of cueva) { const [x, y] = key.split(',').map(Number); mut.addTileZone(x, y, 8, 33) }
// Explanada del portal de la fortaleza: zona protegida (los monstruos no entran), para esperar al grupo y la
// cuenta atrás sin que un bandido mate a nadie (prueba del 21-oct: dos muertes esperando).
for (let y = 1396; y <= 1404; y++) for (let x = FORTALEZA.x1 + 1; x <= FORTALEZA.x1 + 8; x++) if (T(x, y, 7)) mut.setTileFlag(x, y, 7, 1)
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) if (!zx.some((e: any) => e.id === z.id)) zx.push(z)

// Spawns: [nombre, centro, radio, cuántos]. Ritmo de Tibia (vault area-1-10): 1→4 lobos, 4→7 furtivos/bandidos, 7→10 cueva.
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const lejosDe = (x: number, y: number, z: number, p: P, r: number) => p[2] !== z || Math.max(Math.abs(x - p[0]), Math.abs(y - p[1])) > r
const pisableLibre = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some(i => flags(i.id).bank) && !t.items.some(i => flags(i.id).unpass) && lejosDe(x, y, z, PORTAL, 3) && lejosDe(x, y, z, BOCA, 2) && lejosDe(x, y, z, RAMPA, 2) && !(z === 7 && enFortaleza(x, y)) }
const agregar = (nombre: string, cx: number, cy: number, z: number, radio: number, n: number) => {
  // centro en la casilla libre más cercana
  for (let r = 0; r <= 4; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && !caminos.has(k2(cx + dx, cy + dy))) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
// Linde: a la entrada ratas y serpientes (niveles 1-3); los lobos van en pareja y más adentro (3-5). Con 3 lobos
// juntos un Guardián de nivel 1 moría (prueba del 21-oct): los spawns de lobos quedan lejos unos de otros.
for (const [x, y] of [[1300, 1388], [1306, 1414], [1292, 1420], [1296, 1380]]) agregar('Rata', x, y, 7, 3, 2)
for (const [x, y] of [[1288, 1410], [1302, 1428], [1284, 1386]]) agregar('Serpiente', x, y, 7, 3, 2)
for (const [x, y] of [[1272, 1384], [1268, 1420], [1276, 1432], [1264, 1396]]) agregar('Lobo', x, y, 7, 4, 2)
for (const [x, y] of [[1222, 1433], [1218, 1440], [1227, 1441]]) agregar('Cazador Furtivo', x, y, 7, 3, 2)
for (const [x, y] of [[1208, 1426], [1236, 1446]]) agregar('Perro Rastreador', x, y, 7, 3, 2)
for (const [x, y] of [[1240, 1384], [1222, 1390], [1206, 1386], [1212, 1414], [1196, 1418], [1258, 1416]]) agregar('Bandido', x, y, 7, 3, 2)
agregar('Rata Cavernaria', 1244, 1355, 8, 2, 2); agregar('Rata Cavernaria', 1220, 1351, 8, 3, 3)
agregar('Contrabandista', 1236, 1340, 8, 4, 4); agregar('Contrabandista', 1262, 1346, 8, 4, 3); agregar('Contrabandista', 1250, 1326, 8, 4, 3)
agregar('Saqueador', 1250, 1324, 8, 4, 3); agregar('Saqueador', 1262, 1349, 8, 3, 2); agregar('Saqueador', 1234, 1343, 8, 3, 2)
const spawnXml = ['<?xml version="1.0"?>', '<monsters>']
for (const s of SPAWNS) {
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="${s.c[2]}" radius="${s.radio}">`)
  const usados = new Set<string>()
  for (let i = 0; i < s.n; i++) {
    let puesto = false
    for (let intento = 0; intento < 40 && !puesto; intento++) {
      const dx = azar(-s.radio, s.radio), dy = azar(-s.radio, s.radio)
      if (usados.has(k2(dx, dy)) || !pisableLibre(s.c[0] + dx, s.c[1] + dy, s.c[2])) continue
      usados.add(k2(dx, dy)); puesto = true
      spawnXml.push(`\t\t<monster name="${s.nombre}" x="${dx}" y="${dy}" z="${s.c[2]}" spawntime="60" />`)
    }
    if (!puesto) throw new Error(`no cupo ${s.nombre} en el spawn (${s.c})`)
  }
  spawnXml.push('\t</monster>')
}
spawnXml.push('</monsters>')
suma('spawns', SPAWNS.length); suma('monstruos', SPAWNS.reduce((a, s) => a + s.n, 0))

// ── Comprobaciones: todo lo nuevo se alcanza a pie desde la plaza (con la escalera de la cueva) ─────────────────
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
function alcanzables() {
  const visto = new Set<string>(['1400,1398,7']); const cola: P[] = [[1400, 1398, 7]]
  const saltos = new Map<string, P>()
  for (const e of construccion.escaleras ?? []) { saltos.set(e.sube.join(','), e.llega); saltos.set(e.baja.join(','), e.vuelve) }
  saltos.set(BOCA.join(','), [RAMPA[0], RAMPA[1] - 1, 8]); saltos.set(RAMPA.join(','), [BOCA[0], BOCA[1] + 1, 7])
  while (cola.length) {
    const [x, y, z] = cola.pop()!
    const s = saltos.get(`${x},${y},${z}`)
    for (const v of (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]) as P[]) {
      const k = v.join(','); if (visto.has(k)) continue
      if (!transitable(...v) && !saltos.has(k)) continue
      visto.add(k); cola.push(v)
    }
  }
  return visto
}
const alcanza = alcanzables()
const fallos: string[] = []
const debe = (nombre: string, p: P) => { if (!alcanza.has(p.join(','))) fallos.push(`${nombre} inalcanzable (${p})`) }
debe('boca de la cueva', BOCA); debe('rampa de la cueva', RAMPA); debe('portal de la fortaleza', PORTAL); debe('cartel (al lado)', [CARTEL[0], CARTEL[1] + 1, 7])
debe('centro del campamento (al lado de la hoguera)', [CAMPO.cx + 1, CAMPO.cy, 7])
for (const s of SALAS) debe(`sala ${s.nombre}`, [s.c[0], s.c[1], 8])
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [x, y] of [[1411, 1470], [1420, 1470], [1413, 1470], [1418, 1470]]) debe('portal de Vigilia', [x, y, 7])
let nuevasAlcanzables = 0
for (const key of tierraNueva) { const [x, y] = key.split(',').map(Number); if (alcanza.has(`${x},${y},7`)) nuevasAlcanzables++ }
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
console.log('cifras', JSON.stringify(cifras))
console.log(`alcanzables: ${alcanza.size} casillas (${nuevasAlcanzables} de ${tierraNueva.size} nuevas en z7); ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 40).join('\n')); process.exit(1) }

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [BOSQUE]: area de nivel 1-10 al oeste (tools/map-editor/scripts/construir_bosque.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-BOSQUE-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
fs.writeFileSync(path.join(DIR, 'vigilia-zones.xml'), serializeZonesXml(zx))
fs.writeFileSync(path.join(DIR, 'vigilia-monster.xml'), spawnXml.join('\n') + '\n')
construccion.bosque = {
  caminos: CAMINOS, colina: COLINA, boca: BOCA, rampa: RAMPA, campamento: CAMPO, fortaleza: FORTALEZA, portal_fortaleza: PORTAL,
  cartel: CARTEL, salas_cueva: SALAS, zonas: ZONAS, spawns: SPAWNS, cifras,
}
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-BOSQUE-*`)
