// MESETAS DEL VIENTO ROTO: región 8 (nivel 70-80), la primera de la COSTA CONTINENTAL, al NORTE de la isla principal,
// al otro lado de un estrecho (x 1180-1780, y 260-840; el mar se pinta hasta y 880). Plano v1 (vault
// OT-MMO/mapas/region-8/plano.md) con sus «Decisiones tomadas (revisables)»: se llega SOLO por el Portal 2 del malecón de
// Vigilia (lo abre T12 de la región 7, storage 47270) al Patio de las Luces de Rocavento; el continente no es una isla
// (Escarpas al norte, oeste y este con dos pasos derrumbados); ciudad HUMANA grande y amurallada; tres mesetas de verdad
// en el piso 6 con rampas; regla «el cielo dispara» (Tormentas y Pararrayos, mesetas/tormenta.lua); la Batería del Cielo
// es una plantilla instanciada (construir_bateria.mts). Modelo: construir_micelio.mts (mismas piezas, mismo orden, mismas
// comprobaciones) y construir_raiz.mts (la meseta en el piso 6 y sus rampas). Se aplica UNA vez sobre el mapa que ya
// trae [MICELIO] (marca «[MESETAS]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_mesetas.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/mesetas/plano.lua (puntos, pararrayos, nodos y áreas de los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. El mar y la costa continental (orilla irregular con ruido), las Escarpas (montaña de arenisca en los pisos 7 y 6),
//      las tres mesetas (montaña en el 7, planicie en el 6: Yunque al noroeste, Torres al este y la Batería al norte) y
//      las zonas Costa de los Pecios, Llanos del Viento, Cañón del Viento y el Cabo del Viento Roto. Paleta «mesetas_*».
//   2. Rocavento, ciudad humana amurallada (la rejilla de Candela Baja, más grande): posada El Escudo Torcido (zona
//      protegida, hogar n.º 10), Torre de la Castellana, cuartel, armería, botica, biblioteca, mojón de los Cartógrafos,
//      plaza mayor con atril y brasero, Patio de las Luces (portales, Lua) y 22 casas; muralla de piedra roja con tres
//      puertas y farolas de calle.
//   3. Rampas de las mesetas, el Faro del Viento Roto (muñón con la placa de cadencia), la fortaleza de la Batería con su
//      puerta, pecios, cráteres de rayo, el campamento del Cónclave, 9 Pararrayos (Lua: actionid 45402).
//   4. Fallas del Trueno (pisos 8-12): el trazado de la Sima del Eco en espejo, con boca en los Llanos, Sala del Eco del
//      Trueno (10, campamento), Lago de Vidrio (11), Corazón de la Falla (12) y cuerda de solo subida (11 → Cañón).
//   5. Nodos de misiones, zonas 110-119, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo con el
//      Portal 2, que lo pone Lua: sin portal no se llega).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ, cambioPiso } from './lib_plantilla.mts'
import { suelo as sueloBioma, deco as decoBioma } from './paleta_biomas.mts'

const { JSDOM } = (await import('node:module')).createRequire(new URL('../yatme/package.json', import.meta.url))('jsdom')
const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { parseZonesXml, serializeZonesXml } = await import('../yatme/src/lib/sidecars.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`) || (SALIDA && SALIDA.includes(`${path.sep}server${path.sep}`))) throw new Error('nunca sobre server/')
const PLANO_LUA = path.join(RAIZ, 'server/scripts/mesetas/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261031
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const t = [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === 'type')?.getAttribute('value')
  if (!t) continue
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  for (const i of ids) tipoItem.set(i, t)
}
const cerrada = new Map<number, number>()
for (const m of leer(path.join(RAIZ, 'server/canary/data/libs/tables/doors.lua')).matchAll(/lockedDoor = (\d+), closedDoor = (\d+)/g)) cerrada.set(+m[1], +m[2])
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()
for (const [id, fc] of [[1956, 'north'], [1950, 'east'], [1954, 'south'], [485, 'down'], [385, 'down'], [469, 'down']] as [number, string][])
  if (cambioPiso.get(id) !== fc) throw new Error(`floorchange inesperado en ${id}: ${cambioPiso.get(id)}`)

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some((d: string) => d.includes('[MICELIO]'))) { console.error(`${MAPA} no tiene [MICELIO]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[MESETAS]'))) { console.error(`${MAPA} ya tiene las Mesetas del Viento Roto. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Mesetas del Viento Roto')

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
function puerta(x: number, y: number, z: number) {
  mut.paintDoor(x, y, z, 2)
  const t = T(x, y, z)!
  const it = t.items.findIndex((i: any) => tipoItem.get(i.id) === 'door')
  if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
  t.items[it] = { id: cerrada.get(t.items[it].id) ?? t.items[it].id }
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
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const cartel = (x: number, y: number, texto: string, z = 7) => poner(x, y, z, 2012, { text: texto })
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
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, esc: number, s: number) => {
  const fx = x / esc, fy = y / esc, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
  const a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s)
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
}
const enPoli = (poly: [number, number][], x: number, y: number) => {
  let c = false
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j]
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) c = !c
  }
  return c
}
const saltos = new Map<string, P>()       // casilla que cambia de piso al pisarla → dónde deja
const extras = new Map<string, P[]>()     // movimientos ADEMÁS de andar (subir por una escala)
const reservado = new Set<string>()       // «x,y,z» sin vegetación ni spawn
const reservar = (x: number, y: number, z = 7, r = 0) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(x + dx, y + dy, z)) }
const LUCES: P[] = []


const L_HUESOS = [10336, 20179]

// ══ 0. Puntos y geometría (vault: region-8/plano.md §1-§5 y «Decisiones tomadas») ═════════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(1180, 260, 1780, 840)                   // §0: costa continental al norte de la isla
const CAJA_MAR = rect(1180, 260, 1780, 880)               // el mar llega a y 880 (las Criptas están en y ≥ 903)
const CIUDAD = rect(1398, 588, 1580, 712)                 // Rocavento con su muralla (decisión 4)
const FARO: [number, number] = [1736, 824]                // Faro del Viento Roto, en el Cabo (decisión 11)
const BOCA: [number, number] = [1300, 640]                // Fallas del Trueno: agujero con escala en los Llanos (§5.1)
// la orilla: y de la costa para cada x (se deforma con ruido); el Cabo del sudeste sale al mar
const COSTA: [number, number][] = [[1180, 798], [1240, 812], [1300, 800], [1360, 818], [1420, 806], [1480, 822], [1540, 810], [1600, 820], [1650, 808],
  [1690, 826], [1716, 846], [1742, 852], [1766, 838], [1780, 820]]
const costaY = (x: number) => { for (let i = 0; i < COSTA.length - 1; i++) { const [a, ya] = COSTA[i], [b, yb] = COSTA[i + 1]; if (x >= a && x <= b) return ya + (yb - ya) * (x - a) / (b - a) } return COSTA[COSTA.length - 1][1] }
const enTierra = (x: number, y: number) => dentroR(CIUDAD, x, y, 6) || Math.hypot(x - FARO[0], y - FARO[1]) <= 10
  || y < costaY(x) + (ruido(x, y, 15, 5) - 0.5) * 24 + (ruido(x, y, 4, 6) - 0.5) * 6
// las Escarpas: montaña de arenisca al norte, al oeste y al este (el continente sigue, cerrado por ahora)
const escarpaDe = (x: number, y: number) => { const a = 13 + (ruido(x, y, 9, 21) - 0.5) * 10 + (ruido(x, y, 3, 22) - 0.5) * 3; return y - CAJA.y0 < a || x - CAJA.x0 < a || CAJA.x1 - x < a }
// las tres mesetas (piso 6; montaña de arenisca en el 7)
const MESETAS: Record<string, [number, number][]> = {
  yunque: [[1226, 300], [1300, 292], [1384, 304], [1396, 360], [1382, 430], [1342, 468], [1270, 466], [1230, 432], [1216, 372]],
  torres: [[1598, 382], [1660, 368], [1738, 378], [1750, 450], [1744, 540], [1700, 598], [1632, 596], [1600, 540], [1590, 462]],
  bateria: [[1422, 290], [1500, 282], [1584, 292], [1592, 352], [1570, 424], [1500, 432], [1432, 420], [1414, 360]],
}
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 7) - 0.5) * 10 + (ruido(x, y, 3, 17) - 0.5) * 3, y + (ruido(x, y, 9, 8) - 0.5) * 10 + (ruido(x, y, 3, 18) - 0.5) * 3)
// rampas (piso 7 → 6): norte = 1956 en (x,y) y 1957 en (x,y+1), llega a (x,y-1,6); este = 1950 en (x,y) y 1951 en (x-1,y), llega a (x+1,y,6)
const RAMPAS: { nombre: string; meseta: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida sur al Yunque', meseta: 'yunque', tipo: 'norte', p: [1304, 466] }, { nombre: 'subida oeste al Yunque', meseta: 'yunque', tipo: 'este', p: [1218, 400] },
  { nombre: 'subida oeste a las Torres', meseta: 'torres', tipo: 'este', p: [1592, 470] }, { nombre: 'subida sur a las Torres', meseta: 'torres', tipo: 'norte', p: [1668, 596] },
  { nombre: 'subida sur a la Batería', meseta: 'bateria', tipo: 'norte', p: [1500, 430] }, { nombre: 'subida oeste a la Batería', meseta: 'bateria', tipo: 'este', p: [1416, 372] },
]
// Rocavento: la rejilla de Candela Baja (región 7) desplazada (-690, -845), dentro de una muralla más grande
const X = (x: number) => x - 690, Y = (y: number) => y - 845
const NUCLEO = rect(1440, 620, 1532, 690)
const H = {
  calleNorte: rect(1399, 645, 1579, 647), calleSur: rect(1399, 657, 1579, 659), calleNS: rect(1490, 615, 1492, 711),
  plaza: rect(1486, 648, 1497, 659),
  posada: rect(1444, 628, 1462, 644), puertaPosada: [1453, 644] as [number, number],
  biblioteca: rect(1470, 630, 1484, 644), puertaBiblioteca: [1477, 644] as [number, number],
  botica: rect(1506, 632, 1518, 644), puertaBotica: [1512, 644] as [number, number],
  cuartel: rect(1495, 622, 1503, 630), puertaCuartel: [1495, 626] as [number, number],
  armeria: rect(1476, 662, 1486, 672), puertaArmeria: [1481, 662] as [number, number],
  mojon: rect(1518, 668, 1526, 676), puertaMojon: [1522, 668] as [number, number],
  torre: rect(1478, 596, 1502, 614), puertaTorre: [1491, 614] as [number, number],
  patio: rect(1540, 664, 1556, 684),
  casitas: [
    [rect(1444, 662, 1452, 670), [1448, 662]], [rect(1460, 662, 1468, 670), [1464, 662]], [rect(1498, 663, 1506, 671), [1502, 663]],
    // fuera del núcleo: norte, oeste, sur y este
    [rect(1404, 594, 1414, 603), [1409, 603]], [rect(1420, 594, 1430, 603), [1425, 603]], [rect(1440, 596, 1450, 606), [1445, 606]], [rect(1512, 596, 1522, 606), [1517, 606]],
    [rect(1530, 594, 1540, 603), [1535, 603]], [rect(1550, 594, 1560, 603), [1555, 603]], [rect(1566, 594, 1576, 603), [1571, 603]],
    [rect(1402, 612, 1412, 622), [1412, 617]], [rect(1402, 628, 1412, 638), [1412, 633]], [rect(1402, 664, 1412, 674), [1412, 669]], [rect(1402, 682, 1412, 692), [1412, 687]],
    [rect(1420, 694, 1430, 704), [1425, 694]], [rect(1440, 694, 1450, 704), [1445, 694]], [rect(1460, 694, 1470, 704), [1465, 694]], [rect(1500, 694, 1510, 704), [1505, 694]],
    [rect(1520, 694, 1530, 704), [1525, 694]],
    [rect(1566, 612, 1576, 622), [1566, 617]], [rect(1566, 664, 1576, 674), [1566, 669]], [rect(1566, 684, 1576, 694), [1566, 689]],
  ] as [R, [number, number]][],
}
const PUERTAS_MURO = { oeste: rect(1398, 645, 1398, 647), este: rect(1580, 645, 1580, 647), sur: rect(1490, 712, 1492, 712) }
const BRASERO: [number, number] = [1494, 653]             // el brasero de la plaza mayor (la hoguera de Candela)
const TABLON: P = [1488, 649, 7]
const TABLON_GUARNICION: P = [1496, 650, 7]               // tablón de la Guarnición (cartel)
const HOGAR: P = [1458, 640, 7]
const NPC: Record<string, P> = {
  Berta: [1450, 633, 7], Adelia: [1477, 636, 7], Ferro: [1499, 626, 7], Bruno: [1512, 636, 7], Nerea: [1481, 667, 7], Lope: [1522, 672, 7],
  Casimiro: [1489, 654, 7], Iria: [1490, 601, 7],
}
const PORTAL_VUELTA: P = [1548, 669, 7], LLEGADA_PATIO: P = [1548, 674, 7]
// caminos (tierra, 3 de ancho); los últimos 60-100 pasos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number }[] = [
  { nombre: 'Camino de Ardamar', pts: [[1397, 646], [1350, 640], [1300, 620], [1250, 590], [1205, 560]], radio: 1.1 },
  { nombre: 'Camino del Yunque', pts: [[1300, 620], [1300, 540], [1304, 470]], radio: 1.0 },
  { nombre: 'Camino del Cobre', pts: [[1581, 646], [1620, 640], [1668, 620], [1668, 600]], radio: 1.1 },
  { nombre: 'Sendas del este', pts: [[1668, 620], [1720, 640], [1756, 646]], radio: 1.0 },
  { nombre: 'Camino del Cabo', pts: [[1491, 713], [1500, 740], [1560, 770], [1640, 790], [1710, 812], [1730, 818]], radio: 1.1 },
  { nombre: 'Camino de la Batería', pts: [[1584, 646], [1586, 610], [1562, 576], [1522, 546], [1502, 490], [1500, 433]], radio: 1.1 },
  { nombre: 'Senda de las Torres', pts: [[1562, 576], [1580, 522], [1588, 470]], radio: 1.0 },
  { nombre: 'Senda del Cañón', pts: [[1522, 546], [1462, 512], [1418, 476], [1412, 392]], radio: 1.0 },
]
const PORTAL_BATERIA: P = [1502, 316, 6]                  // la Puerta de la Batería, dentro de la fortaleza de la meseta norte
const FORTALEZA = rect(1486, 302, 1518, 328)              // muralla de la Batería en la meseta (piso 6), puerta al sur
const COLOSO: P = [1672, 470, 6]                          // jefe de mundo de la Meseta de las Torres (S13)
const CAMPO_CONCLAVE = { cx: 1262, cy: 724, r: 5 }        // campamento de los Buscadores del Cónclave (Llanos)
const PUESTO = { cx: 1302, cy: 352, r: 4 }                // puesto de guardia en ruinas (Yunque, piso 6: S1, T6)
const PARARRAYOS_DEF: { zona: string; p: P }[] = [
  { zona: 'llanos', p: [1252, 560, 7] }, { zona: 'llanos', p: [1340, 702, 7] }, { zona: 'llanos', p: [1610, 690, 7] },
  { zona: 'costa', p: [1300, 786, 7] }, { zona: 'costa', p: [1530, 782, 7] },
  { zona: 'yunque', p: [1300, 404, 6] }, { zona: 'torres', p: [1640, 440, 6] }, { zona: 'torres', p: [1700, 556, 6] }, { zona: 'bateria', p: [1462, 380, 6] },
]
const PECIOS: [number, number][] = [[1226, 800], [1352, 808], [1444, 810], [1586, 812], [1660, 806], [1258, 806]]
const CRATERES = 18                                        // cráteres de rayo (vidrio negro) en los Llanos y la Costa
// los mojones de S6 (El camino de los vientos)
const MOJONES: Record<string, P> = { costa: [1610, 790, 7], llanos: [1240, 640, 7], yunque: [1330, 330, 6], torres: [1700, 420, 6], bateria: [1540, 400, 6] }
// Fallas del Trueno (pisos 8-12): la Sima del Eco (región 7) en espejo: x' = 3630 - x, y' = y - 1055
const MX = (x: number) => 3630 - x, MY = (y: number) => y - 1055
const M2 = ([x, y]: [number, number]) => [MX(x), MY(y)] as [number, number]
type Sala = { nombre: string; c: [number, number]; r: number }
const SIMA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada de la boca', c: [2330, 1691], r: 4 }, { nombre: 'sala de la luz roja', c: [2305, 1673], r: 6.5 }, { nombre: 'sala caliente', c: [2342, 1655], r: 6.5 },
      { nombre: 'hueco de las chispas', c: [2278, 1645], r: 6.5 }, { nombre: 'galería de los cíclopes', c: [2320, 1629], r: 6 }, { nombre: 'callejón del trueno', c: [2254, 1665], r: 5 },
      { nombre: 'la veta rota', c: [2296, 1609], r: 5 }],
    tuneles: [[[2330, 1691], [2318, 1683], [2305, 1673]], [[2330, 1691], [2338, 1673], [2342, 1655]], [[2305, 1673], [2290, 1657], [2278, 1645]], [[2342, 1655], [2330, 1641], [2320, 1629]],
      [[2278, 1645], [2264, 1655], [2254, 1665]], [[2278, 1645], [2286, 1625], [2296, 1609]], [[2320, 1629], [2308, 1617], [2296, 1609]]],
  },
  9: {
    salas: [{ nombre: 'Galerías del Cobre', c: [2290, 1643], r: 7.6 }, { nombre: 'cobre del norte', c: [2266, 1669], r: 6.5 }, { nombre: 'cobre del este', c: [2324, 1665], r: 6 },
      { nombre: 'cobre del sur', c: [2274, 1609], r: 6.5 }, { nombre: 'cobre hondo', c: [2324, 1619], r: 6 }, { nombre: 'callejón verde', c: [2242, 1639], r: 4.5 }],
    tuneles: [[[2290, 1643], [2278, 1656], [2266, 1669]], [[2290, 1643], [2307, 1654], [2324, 1665]], [[2290, 1643], [2282, 1626], [2274, 1609]], [[2290, 1643], [2307, 1631], [2324, 1619]],
      [[2266, 1669], [2252, 1655], [2242, 1639]], [[2274, 1609], [2300, 1607], [2324, 1619]]],
  },
  10: {
    salas: [{ nombre: 'Sala del Eco del Trueno', c: [2270, 1625], r: 7.2 }, { nombre: 'eco del oeste', c: [2234, 1649], r: 5 }, { nombre: 'eco del este', c: [2306, 1649], r: 5 },
      { nombre: 'eco del norte', c: [2270, 1663], r: 5 }, { nombre: 'eco del sur', c: [2248, 1591], r: 5 }, { nombre: 'callejón de los relámpagos', c: [2302, 1593], r: 4 }],
    tuneles: [[[2270, 1625], [2252, 1637], [2234, 1649]], [[2270, 1625], [2288, 1637], [2306, 1649]], [[2270, 1625], [2270, 1645], [2270, 1663]], [[2234, 1649], [2252, 1659], [2270, 1663]],
      [[2270, 1625], [2258, 1607], [2248, 1591]], [[2306, 1649], [2306, 1619], [2302, 1593]], [[2248, 1591], [2276, 1587], [2302, 1593]]],
  },
  11: {
    salas: [{ nombre: 'El Lago de Vidrio', c: [2240, 1603], r: 11 }, { nombre: 'puente del oeste', c: [2210, 1623], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [2202, 1581], r: 4.5 },
      { nombre: 'puente del sur', c: [2262, 1575], r: 4 }],
    tuneles: [[[2240, 1603], [2224, 1613], [2210, 1623]], [[2240, 1603], [2220, 1591], [2202, 1581]], [[2240, 1603], [2252, 1587], [2262, 1575]]],
  },
  12: {
    salas: [{ nombre: 'El Corazón de la Falla', c: [2225, 1600], r: 10.5 }],
    tuneles: [],
  },
}
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {}
for (const z of [8, 9, 10, 11, 12]) CUEVA[z] = { salas: SIMA[z].salas.map(s => ({ ...s, c: M2(s.c) })), tuneles: SIMA[z].tuneles.map(t => t.map(M2)) }
const ENLACES: P[] = ([[2282, 1641, 8], [2318, 1625, 8], [2270, 1609, 9], [2320, 1621, 9], [2236, 1645, 10], [2250, 1593, 10], [2214, 1621, 11], [2260, 1577, 11]] as P[]).map(([x, y, z]) => [MX(x), MY(y), z] as P)
const CUERDA: P = [MX(2202), MY(1577), 11]
const SALIDA_CUERDA: P = [1404, 474, 7]                   // la cuerda del Lago de Vidrio sale al Cañón del Viento
const LAGO = CUEVA[11].salas[0].c, POZO_C = CUEVA[12].salas[0].c
const BESTIA: P = [POZO_C[0], POZO_C[1] - 6, 12]          // jefe raro del piso 12 (cada 30 min)
const ECO_C = CUEVA[10].salas[0].c
if (BOCA[0] !== MX(2330) || BOCA[1] !== MY(1695)) throw new Error('la boca no coincide con el espejo de la Sima')

// ══ 1. El mar, la costa, las Escarpas y las mesetas ══════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA_MAR)) for (const z of [5, 6, 7, 8, 9, 10, 11, 12]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA_MAR)) { if (dentroR(CAJA, x, y, 0) && enTierra(x, y)) tierra.add(k2(x, y)); else mar.add(k2(x, y)) }
const ORIGEN7 = k2(1491, 652)
{ // islotes sueltos: solo cuenta el trozo grande
  const vis = new Set([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !vis.has(v)) { vis.add(v); cola.push(v) } } }
  for (const k of [...tierra]) if (!vis.has(k)) { tierra.delete(k); mar.add(k); suma('islotes_quitados') }
}
const aguaD = new Map<string, number>()
for (const k of tierra) { const [x, y] = de(k); let d = 99; for (let r = 1; r <= 3 && d === 99; r++) for (let dy = -r; dy <= r && d === 99; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && mar.has(k2(x + dx, y + dy))) { d = r; break } aguaD.set(k, d) }
const escarpa = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (escarpaDe(x, y) && !dentroR(CIUDAD, x, y, 2)) escarpa.add(k) }
const mesetaDe = new Map<string, string>()
for (const k of tierra) { if (escarpa.has(k)) continue; const [x, y] = de(k); for (const [n, poly] of Object.entries(MESETAS)) if (enMeseta(poly, x, y) && (aguaD.get(k) ?? 99) > 6) mesetaDe.set(k, n) }
const meseta = (k: string) => mesetaDe.has(k)
const zonaDe = (x0: number, y0: number) => {
  const k = k2(x0, y0)
  if (dentroR(CIUDAD, x0, y0)) return 'pueblo'
  const m = mesetaDe.get(k); if (m) return m
  if (Math.hypot(x0 - FARO[0], y0 - FARO[1]) <= 26) return 'cabo'
  const x = x0 + (ruido(x0, y0, 34, 61) - 0.5) * 40 + (ruido(x0, y0, 9, 63) - 0.5) * 10, y = y0 + (ruido(x0, y0, 34, 62) - 0.5) * 40 + (ruido(x0, y0, 9, 64) - 0.5) * 10
  if (y > costaY(x0) - 36) return 'costa'
  if (y < 600 && x > 1380 && x < 1612) return 'canon'
  return 'llanos'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'mesetas_pueblo', costa: 'mesetas_costa', cabo: 'mesetas_costa', llanos: 'mesetas_llanos', canon: 'mesetas_canon', yunque: 'mesetas_meseta', torres: 'mesetas_meseta', bateria: 'mesetas_bateria' }
const biomaDe = (k: string) => { const z = zona.get(k)!; return z !== 'pueblo' && (aguaD.get(k) ?? 99) <= 2 ? 'mesetas_costa' : BIOMA[z] }
const ctx = (k: string, libre = true) => ({ agua: aguaD.get(k) ?? 99, pozos: false, libre })
const caminos7 = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) if (tierra.has(k) && !meseta(k) && !dentroR(CIUDAD, ...de(k), -1)) caminos7.add(k)
const calles = new Set<string>()
for (const r of [H.calleNorte, H.calleSur, H.calleNS, H.plaza]) for (const [x, y] of celdas(r)) if (tierra.has(k2(x, y))) calles.add(k2(x, y))
for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.biblioteca, H.botica, H.cuartel, H.armeria, H.mojon, H.torre, ...H.casitas.map(c => c[0])]
for (const a of edificios) for (const b of edificios) if (a !== b && a.x0 <= b.x1 + 1 && b.x0 <= a.x1 + 1 && a.y0 <= b.y1 + 1 && b.y0 <= a.y1 + 1) throw new Error(`edificios pegados: ${JSON.stringify(a)} ${JSON.stringify(b)}`)
for (const r of edificios) if (!dentroR(interiorDe(CIUDAD), r.x0, r.y0) || !dentroR(interiorDe(CIUDAD), r.x1, r.y1)) throw new Error(`edificio fuera de la muralla: ${JSON.stringify(r)}`)
for (const r of edificios) for (const [x, y] of celdas(r)) if (calles.has(k2(x, y))) throw new Error(`edificio sobre una calle: ${JSON.stringify(r)}`)
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
secoR(BOCA[0], BOCA[1], 3); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2); secoR(FARO[0], FARO[1], 6)
secoR(CAMPO_CONCLAVE.cx, CAMPO_CONCLAVE.cy, CAMPO_CONCLAVE.r + 1)
for (const pd of PARARRAYOS_DEF) if (pd.p[2] === 7) secoR(pd.p[0], pd.p[1], 2)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 3)
for (const k of seco) escarpa.delete(k)   // los caminos no cortan las mesetas (caminos7 ya las excluye): las suben las rampas
const PIEDRA = 'sandstone mountain'
const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
for (const k of mar) plano7.set(k, 'sea')
for (const k of tierra) {
  const [x, y] = de(k)
  if (escarpa.has(k) || meseta(k)) { plano7.set(k, PIEDRA); continue }
  plano7.set(k, sueloBioma(biomaDe(k), x, y, ctx(k)))
}
for (const k of caminos7) if (plano7.has(k) && plano7.get(k) !== PIEDRA) plano7.set(k, 'dirt')
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'stone floor')
for (const [x, y] of celdas(H.patio)) plano7.set(k2(x, y), 'stone floor')
// la cima de cada meseta (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado); solo el trozo grande
for (const n of Object.keys(MESETAS)) {
  const cima = new Set<string>()
  for (const [k, m] of mesetaDe) { if (m !== n) continue; const [x, y] = de(k); if (N8.every(([dx, dy]) => mesetaDe.get(k2(x + dx, y + dy)) === n)) cima.add(k) }
  let mejor: string[] = []; const visto = new Set<string>()
  for (const k0 of cima) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (cima.has(v) && !visto.has(v)) { visto.add(v); comp.push(v) } } }
    if (comp.length > mejor.length) mejor = comp
  }
  for (const k of mejor) { const [x, y] = de(k); plano6.set(k, sueloBioma(BIOMA[n], x, y, ctx(k))) }
  suma(`cima_${n}`, mejor.length)
}
// las Escarpas suben también al piso 6 (el borde del continente se ve como pared desde las mesetas)
for (const k of escarpa) plano6.set(k, PIEDRA)
// cráteres de rayo: vidrio negro en los Llanos y la Costa (decorado de la regla)
const crateres: [number, number][] = []
for (let i = 0; i < 400 && crateres.length < CRATERES; i++) {
  const x = CAJA.x0 + 30 + Math.floor(Math.random() * (CAJA.x1 - CAJA.x0 - 60)), y = 480 + Math.floor(Math.random() * 320), k = k2(x, y)
  if (!['llanos', 'costa'].includes(zona.get(k) ?? '') || seco.has(k) || (aguaD.get(k) ?? 99) < 6 || crateres.some(c => Math.hypot(c[0] - x, c[1] - y) < 30)) continue
  crateres.push([x, y])
  const r = 2 + Math.floor(Math.random() * 2)
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const kk = k2(x + dx, y + dy); if (Math.hypot(dx, dy) <= r + 0.2 && plano7.has(kk) && !seco.has(kk) && plano7.get(kk) !== PIEDRA && plano7.get(kk) !== 'sea') plano7.set(kk, 'basalt floor') }
}
suma('crateres', crateres.length)
// conectividad del piso 7: los trozos sueltos se unen con un paso o se vuelven montaña (nunca se cava una meseta)
const NOPISA = [PIEDRA, 'sea']
const pisaP = (k: string) => plano7.has(k) && !NOPISA.includes(plano7.get(k)!)
for (let vuelta = 0; vuelta < 40; vuelta++) {
  const alcance = new Set<string>([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!alcance.has(v) && pisaP(v)) { alcance.add(v); cola.push(v) } } }
  const visto = new Set<string>(); let cambio = false
  for (const k0 of [...plano7.keys()].filter(k => pisaP(k) && !alcance.has(k)).sort()) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!visto.has(v) && pisaP(v) && !alcance.has(v)) { visto.add(v); comp.push(v) } } }
    const tapar = () => { for (const c of comp) plano7.set(c, tierra.has(c) ? PIEDRA : 'sea'); cambio = true }
    if (comp.length < 30) { tapar(); continue }
    let mejor: [string, string, number] | null = null
    for (const c of comp.filter((_, i) => i % 3 === 0)) {
      const [cx, cy] = de(c)
      for (let r = 1; r <= 12 && !(mejor && mejor[2] <= r); r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue
        const v = k2(cx + dx, cy + dy)
        if (alcance.has(v) && (!mejor || Math.abs(dx) + Math.abs(dy) < mejor[2])) mejor = [c, v, Math.abs(dx) + Math.abs(dy)]
      }
    }
    if (!mejor) { tapar(); continue }
    let [x, y] = de(mejor[0]); const [tx, ty] = de(mejor[1]); const paso: string[] = []
    while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); paso.push(k2(x, y)) }
    if (paso.some(k => meseta(k))) { tapar(); continue }
    for (const k of paso) if (plano7.has(k) && !pisaP(k) && tierra.has(k)) { plano7.set(k, 'dirt'); escarpa.delete(k); plano6.delete(k); suma('pasos_abiertos') }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
suma('casillas_z7_tierra', tierra.size); suma('mar_z7', mar.size); suma('escarpa', escarpa.size); suma('cima_z6', [...plano6.values()].filter(s => s !== PIEDRA).length)
mut.borderizeSelection(tocadas)
const cima = (k: string) => plano6.has(k) && plano6.get(k) !== PIEDRA

// ══ 2. Estructuras ════════════════════════════════════════════════════════════════════════════════════════════════
const esBorde = (id: number) => reg.borderItemIds.has(id)
const limpiar = (x: number, y: number, z = 7) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id)) }
const quitarDeco = (x: number, y: number, z = 7) => limpiar(x, y, z)
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => k2(x, y)))
  for (const [x, y] of perimetro(r)) if (!h.has(k2(x, y))) pared(x, y, z, n)
}
const mesa = (x: number, y: number) => mut.paintTable(x, y, 7, tb('wooden counter'))
const lamparaN = (x: number, y: number) => { poner(x, y, 7, 2910); LUCES.push([x, y, 7]) }
const lamparaO = (x: number, y: number) => { poner(x, y, 7, 2908); LUCES.push([x, y, 7]) }
// casas de Rocavento: ladrillo, piedra o madera (la piedra roja no tiene puertas: solo para la muralla), suelo de tablón, tejado (rematar_edificios.mts le pone los bordes)
function casa(r: R, puertaEn: [number, number], muro = 'brick wall', pz = false, piso = 'light wooden floor') {
  for (const [x, y] of celdas(r)) { suelo(x, y, 7, piso); quitarDeco(x, y); plano7.set(k2(x, y), 'edificio') }
  muros(r, 7, muro); puerta(puertaEn[0], puertaEn[1], 7); tejadoMadera(r, 6)
  for (const [x, y] of celdas(r)) { reservar(x, y, 7, 0); if (pz && dentroR(interiorDe(r), x, y)) T(x, y, 7)!.flags |= 1 }
  reservar(puertaEn[0], puertaEn[1], 7, 1)
}
function amueblar(r: R, puertaEn: [number, number], lista: number[], densidad = 0.6) {
  const int = interiorDe(r), area = (int.x1 - int.x0 + 1) * (int.y1 - int.y0 + 1)
  const cuenta = () => celdas(int).reduce((a, [x, y]) => a + T(x, y, 7)!.items.filter((i: any) => !flags(i.id).bank && !esBorde(i.id)).length, 0)
  const libreI = (x: number, y: number) => dentroR(int, x, y) && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const dentro0: [number, number] = [puertaEn[0] + (puertaEn[0] === r.x0 ? 1 : puertaEn[0] === r.x1 ? -1 : 0), puertaEn[1] + (puertaEn[1] === r.y0 ? 1 : puertaEn[1] === r.y1 ? -1 : 0)]
  const alcanzables = () => { const v = new Set([k2(...dentro0)]); const c = [dentro0]; while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) { const k = k2(x + dx, y + dy); if (!v.has(k) && libreI(x + dx, y + dy)) { v.add(k); c.push([x + dx, y + dy]) } } } return v.size }
  const anillo = (x: number, y: number) => Math.min(x - int.x0, int.x1 - x, y - int.y0, int.y1 - y)
  const cand = celdas(int).filter(([x, y]) => anillo(x, y) <= 1 && Math.hypot(x - puertaEn[0], y - puertaEn[1]) > 2.5 && soloSuelo(x, y) && ![...Object.values(NPC), HOGAR].some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) <= 1 && p[2] === 7))
  cand.sort((a, b) => anillo(...a) - anillo(...b))
  for (const [x, y] of cand) {
    if (cuenta() >= densidad * area) break
    const antes = alcanzables(), id = elegir(lista)
    poner(x, y, 7, id)
    if (flags(id).unpass && alcanzables() < antes - 1) T(x, y, 7)!.items.pop()
  }
}
// lo suelto detrás de un mostrador (fuera del alcance del NPC) se ocupa con muebles (I3)
function trastienda(x0: number, y0: number, x1: number, y1: number, npc: P, lista: number[]) {
  const pasa = (x: number, y: number) => y >= y0 && y <= y1 && x >= x0 && x <= x1 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(npc[0], npc[1])]); const c: [number, number][] = [[npc[0], npc[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  let i = 0
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, lista[i++ % lista.length])
}
// 2.1 Rocavento: la muralla (piedra roja, tres puertas) y las casas
{
  const huecos: [number, number][] = []
  for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) huecos.push([x, y])
  for (const [x, y] of perimetro(CIUDAD)) { quitarDeco(x, y); plano7.set(k2(x, y), huecos.some(h => h[0] === x && h[1] === y) ? 'stone floor' : 'muralla') }
  muros(CIUDAD, 7, 'red stone wall', huecos)
  for (const [x, y] of perimetro(CIUDAD)) reservar(x, y, 7, 0)
}
casa(H.posada, H.puertaPosada, 'brick wall', true)
for (const r of [[H.biblioteca, H.puertaBiblioteca], [H.botica, H.puertaBotica], [H.cuartel, H.puertaCuartel], [H.armeria, H.puertaArmeria], [H.mojon, H.puertaMojon]] as [R, [number, number]][]) casa(r[0], r[1])
casa(H.torre, H.puertaTorre, 'stone wall')
H.casitas.forEach(([r, p], i) => casa(r, p, i % 3 === 1 ? 'wooden wall' : 'brick wall'))
mut.borderizeSelection(tocadas)
{ // posada El Escudo Torcido (Berta): barra, toneles, mesas (la posada de Candela Baja, desplazada)
  const P0 = H.posada
  for (let x = P0.x0 + 1; x <= P0.x1 - 1; x++) mesa(x, Y(1479))
  poner(X(2135), Y(1474), 7, 2520); poner(X(2136), Y(1474), 7, 2521); poner(X(2137), Y(1474), 7, 2742); poner(X(2145), Y(1474), 7, 2535); poner(X(2150), Y(1474), 7, 2520); poner(X(2151), Y(1475), 7, 2523)
  for (const [x, y] of [[X(2137), Y(1484)], [X(2141), Y(1484)]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(X(2151), Y(1482), 7, 2518); poner(X(2151), Y(1483), 7, 2516); poner(X(2151), Y(1487), 7, 2518); poner(X(2151), Y(1488), 7, 2516)
  for (const x of [2135, 2137, 2139, 2141, 2143, 2145, 2147, 2149, 2151]) lamparaN(X(x), P0.y0); for (const y of [1475, 1477, 1480, 1482, 1484, 1486, 1488]) lamparaO(P0.x0, Y(y))
  poner(X(2143), P0.y0, 7, 2597, { text: 'El Escudo Torcido. Berta da cama, sopa y vino de la meseta. El escudo de la puerta lo torcio un rayo y nadie lo endereza. Di hogar para despertar aqui con la Piedra de Hogar.' })
  const escudo = [H.puertaPosada[0] + 2, H.puertaPosada[1] + 1] as [number, number]
  quitarDeco(...escudo); poner(escudo[0], escudo[1], 7, 2109); LUCES.push([escudo[0], escudo[1], 7]); reservar(escudo[0], escudo[1], 7, 0)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // botica (Bruno)
  const r = H.botica
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, Y(1482))
  poner(X(2197), Y(1478), 7, 2006); poner(X(2207), Y(1478), 7, 2525); poner(X(2207), Y(1488), 7, 3686)
  for (const x of [2197, 2199, 2201, 2203, 2205, 2207]) lamparaN(X(x), r.y0); for (const y of [1479, 1481, 1484, 1486, 1488]) lamparaO(r.x0, Y(y))
  poner(X(2202), r.y0, 7, 2597, { text: 'Botica de Bruno. Pociones y antidotos. Se compran cristales de trueno.' })
}
{ // biblioteca de la Guarnición (Adelia)
  const r = H.biblioteca
  for (const x of [2161, 2163, 2165, 2167, 2169, 2171, 2173]) lamparaN(X(x), r.y0); for (const y of [1477, 1480, 1483, 1486]) lamparaO(r.x0, Y(y))
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, Y(1482))
  poner(X(2167), r.y0, 7, 2597, { text: 'Biblioteca de la Guarnicion. Partes de guardia, ordenes y cartas de tres generaciones. Adelia, cronista de Rocavento.' })
  poner(X(2162), Y(1477), 7, 2110); poner(X(2172), Y(1477), 7, 2110); LUCES.push([X(2162), Y(1477), 7], [X(2172), Y(1477), 7])
}
{ // cuartel (Ferro), armería (Nerea), mojón de los Cartógrafos (Lope)
  lamparaN(X(2188), H.cuartel.y0); lamparaN(X(2191), H.cuartel.y0); poner(X(2192), Y(1474), 7, 2523)
  lamparaN(X(2168), H.armeria.y0); lamparaN(X(2174), H.armeria.y0); poner(X(2167), Y(1516), 7, 2742); poner(X(2175), Y(1516), 7, 2525)
  lamparaN(X(2210), H.mojon.y0); lamparaN(X(2214), H.mojon.y0); poner(X(2209), Y(1520), 7, 2523); poner(X(2215), Y(1520), 7, 3687)
  poner(X(2171), H.armeria.y0, 7, 2597, { text: 'Armeria de Nerea. Flechas, virotes y reparaciones. Se compran plumas de grifo y cuernos de rinoceronte.' })
}
{ // Torre de la Castellana (Iria): la sala de mando, con mesa larga y estandartes
  const r = H.torre
  for (let x = r.x0 + 1; x <= r.x1 - 1; x += 2) lamparaN(x, r.y0); for (let y = r.y0 + 2; y <= r.y1 - 2; y += 3) lamparaO(r.x0, y)
  for (let x = 1484; x <= 1496; x++) mesa(x, 606)
  for (const x of [1484, 1487, 1490, 1493, 1496]) { poner(x, 607, 7, 2358) }
  poner(1491, r.y0, 7, 2597, { text: 'Torre de la Castellana. Iria Montes, castellana de Rocavento y de lo que queda de la Guarnicion de las Mesetas.' })
}
for (const [r, p] of H.casitas) {
  const lejos = (x: number, y: number) => Math.abs(x - p[0]) + Math.abs(y - p[1]) > 2
  for (const [x, y, id] of [[r.x0 + 1, r.y0 + 1, 2518], [r.x0 + 1, r.y0 + 2, 2516], [r.x1 - 1, r.y1 - 1, 2523]] as P[]) if (lejos(x, y) && soloSuelo(x, y)) poner(x, y, 7, id)
  if (soloSuelo(r.x0 + 3, r.y0)) lamparaN(r.x0 + 3, r.y0)
}
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 3687], 0.36)
trastienda(X(2135), Y(1474), X(2151), Y(1478), NPC.Berta, [2742, 2520, 2525])
trastienda(X(2161), Y(1476), X(2173), Y(1481), NPC.Adelia, [2525, 3687, 3686])
trastienda(X(2197), Y(1478), X(2207), Y(1481), NPC.Bruno, [3686])
amueblar(H.botica, H.puertaBotica, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(H.biblioteca, H.puertaBiblioteca, [2523, 2525, 3687, 3686, 9164, 2521, 2742], 0.3)
amueblar(H.torre, H.puertaTorre, [2523, 2525, 3687, 3686, 2742], 0.22)
// segunda pasada: lo que el mobiliario dejó aislado detrás de los mostradores
trastienda(X(2135), Y(1474), X(2151), Y(1478), NPC.Berta, [2742, 2520, 2525])
trastienda(X(2161), Y(1476), X(2173), Y(1481), NPC.Adelia, [2525, 3687, 3686])
trastienda(X(2197), Y(1478), X(2207), Y(1481), NPC.Bruno, [3686])
// plaza mayor: brasero, atril de encargos (Lua: tablón «rocavento»), el tablón de la Guarnición y las farolas
{
  poner(BRASERO[0], BRASERO[1], 7, 1998); LUCES.push([BRASERO[0], BRASERO[1], 7]); reservar(BRASERO[0], BRASERO[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  cartel(TABLON_GUARNICION[0], TABLON_GUARNICION[1], 'Tablon de la Guarnicion. Turnos de escolta, tormentas del dia y una lista de nombres que nadie quiere borrar.'); reservar(TABLON_GUARNICION[0], TABLON_GUARNICION[1], 7, 1)
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || calles.has(k2(x, y)) || plano7.get(k2(x, y)) === 'edificio') return; poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (let x = 1402; x <= 1576; x += 9) { farola(x, 644); farola(x, 648); farola(x, 656); farola(x, 660) }
  for (let y = 618; y <= 708; y += 9) { farola(1489, y); farola(1493, y) }
  cartel(1396, 644, 'Rocavento, puerta oeste. Al oeste, los Llanos del Viento, la boca de las Fallas del Trueno y el Camino de Ardamar, cerrado por el derrumbe.')
  cartel(1582, 644, 'Rocavento, puerta este. Al nordeste, la Meseta de las Torres. Al este, las sendas del continente.')
  cartel(1494, 714, 'Rocavento, puerta sur. Al sur, la Costa de los Pecios y el Cabo del Viento Roto, donde estaba el faro.')
  cartel(1583, 650, 'Al norte, por el Canon del Viento: la Meseta de la Bateria. Cada seis minutos, el cielo dispara.')
  for (const p of [[1396, 644], [1582, 644], [1494, 714], [1583, 650]]) reservar(p[0], p[1], 7, 0)
}
// el Patio de las Luces: portal de vuelta a Vigilia (Lua: actionid 45401), llegada del Portal 2
{
  for (const [x, y] of celdas(H.patio)) { quitarDeco(x, y); reservar(x, y, 7, 0) }
  for (const [x, y] of [[H.patio.x0, H.patio.y0], [H.patio.x1, H.patio.y0], [H.patio.x0, H.patio.y1], [H.patio.x1, H.patio.y1]]) { poner(x, y, 7, 2109); LUCES.push([x, y, 7]) }
  cartel(PORTAL_VUELTA[0] + 2, PORTAL_VUELTA[1] - 1, 'Patio de las Luces. El portal devuelve al malecon de Vigilia. Rocavento: aqui no llueve, truena.')
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)

// 2.2 Rampas de las mesetas: se ajustan al borde real (como la Cañada de la Raíz, construir_raiz.mts)
const m6 = (x: number, y: number) => cima(k2(x, y)), mz = (x: number, y: number, n: string) => mesetaDe.get(k2(x, y)) === n
for (const rp of RAMPAS) {
  const [x0, y0] = rp.p; let ok = false
  for (const d of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8, 9, -9, 10, -10, 12, -12, 14, -14]) {
    if (ok) break
    for (let e = -10; e <= 10 && !ok; e++) {
      if (rp.tipo === 'norte') {
        const x = x0 + d, y = y0 + e
        if (mz(x, y, rp.meseta) && !meseta(k2(x, y + 1)) && !meseta(k2(x, y + 2)) && pisaP(k2(x, y + 1)) && pisaP(k2(x, y + 2)) && mz(x - 1, y - 1, rp.meseta) && mz(x + 1, y - 1, rp.meseta) && m6(x, y - 2)) { rp.p = [x, y]; ok = true }
      } else {
        const x = x0 + e, y = y0 + d
        if (mz(x, y, rp.meseta) && !meseta(k2(x - 1, y)) && !meseta(k2(x - 2, y)) && pisaP(k2(x - 1, y)) && pisaP(k2(x - 2, y)) && mz(x + 1, y - 1, rp.meseta) && mz(x + 1, y + 1, rp.meseta) && m6(x + 2, y)) { rp.p = [x, y]; ok = true }
      }
    }
  }
  if (!ok) throw new Error(`${rp.nombre}: no encuentro el borde de la meseta cerca de ${rp.p}`)
}
for (const rp of RAMPAS) {
  const [x, y] = rp.p
  const arriba: [number, number] = rp.tipo === 'norte' ? [x, y - 1] : [x + 1, y]
  const abajo: [number, number] = rp.tipo === 'norte' ? [x, y + 1] : [x - 1, y]
  if (!cima(k2(...arriba))) {
    for (const [dx, dy] of rp.tipo === 'norte' ? [[0, -1], [-1, -1], [1, -1], [0, -2]] : [[1, 0], [1, -1], [1, 1], [2, 0]]) {
      const kk = k2(x + dx, y + dy); if (!meseta(kk)) throw new Error(`${rp.nombre}: (${x + dx},${y + dy}) no es meseta`)
      suelo(x + dx, y + dy, 6, 'dirt mountain ground'); plano6.set(kk, 'dirt mountain ground')
    }
  }
  for (const [dx, dy] of rp.tipo === 'norte' ? [[0, 0], [0, 1]] : [[0, 0], [-1, 0]]) { suelo(x + dx, y + dy, 7, 'dirt mountain ground'); plano7.set(k2(x + dx, y + dy), 'rampa') }
  sueloId(x, y, 6, 469)
  saltos.set(k3(x, y, 7), [arriba[0], arriba[1], 6]); saltos.set(k3(x, y, 6), [abajo[0], abajo[1], 7])
  reservar(x, y, 7, 2); reservar(arriba[0], arriba[1], 6, 2)
}
mut.borderizeSelection(tocadas)
for (const rp of RAMPAS) { const [x, y] = rp.p; if (rp.tipo === 'norte') { poner(x, y, 7, 1956); poner(x, y + 1, 7, 1957) } else { poner(x, y, 7, 1950); poner(x - 1, y, 7, 1951) } }
// la arenisca de las mesetas pone bordes que no se pisan sobre el pie de la rampa: fuera (la rampa y las dos casillas de abajo)
const sinOrillaDura = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t) return 0; const antes = t.items.length; t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)); return antes - t.items.length }
// 2.3 El Portal 2 del malecón de Vigilia (lo pone Lua: actionid 45400; aquí solo se elige la casilla y su cartel)
let PORTAL2: P | null = null, LLEGADA_VIGILIA: P | null = null
{
  const libreV = (x: number, y: number) => { const t = T(x, y, 7); return !!t && t.items.some((i: any) => flags(i.id).bank) && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) && !(t.flags & 1) }
  for (const [x, y] of [[1564, 1432], [1564, 1433], [1565, 1432], [1563, 1433], [1566, 1432], [1564, 1431]] as [number, number][]) {
    if (PORTAL2) break
    if (libreV(x, y) && libreV(x, y + 1)) { PORTAL2 = [x, y, 7]; LLEGADA_VIGILIA = [x, y + 1, 7] }
  }
  if (!PORTAL2) throw new Error('sin casilla libre para el Portal 2 en el malecón de Vigilia (1564,1432)')
}
// 2.4 Pararrayos (Lua: actionid 45402; mesetas/tormenta.lua los nombra y guarda sus anclados)
const PARARRAYOS: { zona: string; pos: P }[] = []
const libreJunto = (x0: number, y0: number, z: number, r = 7) => {
  const pisaZ = (k: string) => z === 7 ? pisaP(k) && tierra.has(k) : cima(k)
  for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const x = x0 + dx, y = y0 + dy, k = k2(x, y)
    if (!pisaZ(k) || !soloSuelo(x, y, z) || reservado.has(k3(x, y, z)) || caminos7.has(k) || calles.has(k) || ['edificio', 'rampa'].includes(plano7.get(k) ?? '')) continue
    if (!N8.every(([a, b]) => pisaZ(k2(x + a, y + b)) && !reservado.has(k3(x + a, y + b, z)))) continue
    return [x, y] as [number, number]
  }
  throw new Error(`sin sitio libre junto a (${x0},${y0},${z})`)
}
for (const pd of PARARRAYOS_DEF) {
  const z = pd.p[2], [x, y] = libreJunto(pd.p[0], pd.p[1], z)
  for (const [a, b] of N8) quitarDeco(x + a, y + b, z)
  poner(x, y, z, 2199, { actionId: 45402 }); PARARRAYOS.push({ zona: pd.zona, pos: [x, y, z] }); reservar(x, y, z, 3)
}
{ // el primer pararrayos de los Llanos lleva cartel de la regla
  const [x, y] = [PARARRAYOS[0].pos[0], PARARRAYOS[0].pos[1]]
  if (soloSuelo(x - 2, y - 2)) { cartel(x - 2, y - 2, 'Pararrayos de cobre de la Guarnicion. Cuando truene, usalo y quedate cerca: el rayo va al cobre y no a ti. Al pasar la tormenta, el cobre reparte Chispas.'); reservar(x - 2, y - 2, 7, 0) }
}
// 2.5 El Faro del Viento Roto (Cabo): muñón de torre redonda, con la cara norte vitrificada por los disparos; el marco de
// la lente (T5: el anillo de la lente) y la placa de cadencia (faros/faros.lua, actionid 45390)
const FAROP: Record<string, P> = {}
{
  const [fx, fy] = FARO
  for (let dy = -6; dy <= 6; dy++) for (let dx = -6; dx <= 6; dx++) { const x = fx + dx, y = fy + dy, k = k2(x, y); if (!tierra.has(k)) continue; const d = Math.hypot(dx, dy); if (d <= 3.6) { suelo(x, y, 7, 'stone floor'); plano7.set(k, 'faro') } else if (d <= 6 && plano7.get(k) === PIEDRA) { suelo(x, y, 7, 'rocky ground'); plano7.set(k, 'rocky ground') } quitarDeco(x, y); reservar(x, y) }
  for (let dy = -9; dy <= -5; dy++) for (let dx = -4; dx <= 4; dx++) { const x = fx + dx, y = fy + dy, k = k2(x, y); if (tierra.has(k) && pisaP(k) && Math.hypot(dx, dy + 2) > 4.6 && plano7.get(k) !== 'faro') { suelo(x, y, 7, 'basalt floor'); plano7.set(k, 'basalt floor') } }
  mut.borderizeSelection(tocadas)
  const muroFaro: [number, number][] = [], escombro: [number, number][] = []
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const d = Math.hypot(dx, dy); if (d > 3.6 && d <= 4.4 && !(dy >= 3 && Math.abs(dx) <= 1) && !(dy <= -3 && Math.abs(dx) <= 2) && T(fx + dx, fy + dy, 7)) (ruido(fx + dx, fy + dy, 2, 81) > 0.25 ? muroFaro : escombro).push([fx + dx, fy + dy]) }
  for (let pasada = 0; pasada < 2; pasada++) for (const [x, y] of muroFaro) { if (pasada) { const t = T(x, y, 7)!; t.items = t.items.filter((i: any) => !reg.isWallItem(i.id)) } pared(x, y, 7, 'stone wall') }
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
  for (const [x, y] of escombro) poner(x, y, 7, elegir([1852, 5618]))
  FAROP.marco = [fx, fy, 7]; FAROP.placa = [fx, fy - 2, 7]
  poner(fx, fy, 7, 20245)                                           // el marco de la lente: de él se desprende el anillo (T5)
  poner(FAROP.placa[0], FAROP.placa[1], 7, 31518, { actionId: 45390 })   // la placa de cadencia
  for (const [dx, dy] of [[1, -8], [-2, -11], [3, -13], [-4, -15], [2, -18]]) if (T(fx + dx, fy + dy, 7) && soloSuelo(fx + dx, fy + dy) && pisaP(k2(fx + dx, fy + dy))) poner(fx + dx, fy + dy, 7, elegir([1852, 5618, 3263]))   // la linterna, desperdigada hacia el norte
  cartel(fx + 1, fy + 5, 'Faro del Viento Roto. No se apago: lo derribaron. Cadencia: cinco golpes seguidos. La piedra del norte esta fundida en vidrio.')
  reservar(fx + 1, fy + 5, 7, 0)
}
// 2.6 La Batería del Cielo (Meseta de la Batería, piso 6): muralla de piedra roja con la puerta al sur y la Puerta de la
// Batería dentro (el portal lo pone Lua); cañones y proyectiles alrededor
{
  for (const [x, y] of celdas(FORTALEZA)) if (!cima(k2(x, y))) throw new Error(`la fortaleza de la Batería sale de la meseta en (${x},${y})`)
  for (const [x, y] of celdas(interiorDe(FORTALEZA))) { suelo(x, y, 6, 'stone floor'); plano6.set(k2(x, y), 'stone floor'); reservar(x, y, 6, 0) }
  mut.borderizeSelection(tocadas)
  const g = [1501, 1502, 1503].map(x => [x, FORTALEZA.y1] as [number, number])
  for (const [x, y] of perimetro(FORTALEZA)) { limpiar(x, y, 6); reservar(x, y, 6, 1) }
  for (const [x, y] of perimetro(FORTALEZA)) if (!g.some(h => h[0] === x && h[1] === y)) mut.paintWall(x, y, 6, wb('red stone wall'))
  for (const [x, y] of g) { suelo(x, y, 6, 'stone floor'); plano6.set(k2(x, y), 'stone floor') }
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)   // los muros junto a la puerta: pieza recta
  const [px, py] = PORTAL_BATERIA
  for (const [dx, dy] of [[-3, -2], [3, -2], [-3, 3], [3, 3]]) { poner(px + dx, py + dy, 6, 2109); LUCES.push([px + dx, py + dy, 6]) }
  for (const [x, y] of [[1490, 306], [1514, 306], [1490, 324], [1514, 324]]) poner(x, y, 6, 15709)   // cañones de cristal
  cartel(px + 2, FORTALEZA.y1 + 2, 'La Bateria del Cielo. La Puerta, dentro del patio: mazmorra de grupo, niveles 76 a 80. Aqui se apunto contra la luz.', 6)
  reservar(px + 2, FORTALEZA.y1 + 2, 6, 0)
}
// 2.7 Campamentos: los Buscadores del Cónclave (Llanos); el puesto de guardia del Yunque (piso 6); pecios de la costa
{
  const c = CAMPO_CONCLAVE
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) { const k = k2(c.cx + dx, c.cy + dy); if (plano7.get(k) === PIEDRA && tierra.has(k) && !meseta(k)) { suelo(c.cx + dx, c.cy + dy, 7, 'dirt'); plano7.set(k, 'dirt'); escarpa.delete(k) } }
  mut.borderizeSelection(tocadas)
  mut.paintDoodad(c.cx - 3, c.cy - 3, 7, db('gray striped tent')); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
  for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 2742]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  cartel(c.cx + 5, c.cy - 3, 'Campamento de los Buscadores. Una lampara apagada pintada en la lona. Buscan algo que se cayo del cielo.'); reservar(c.cx + 5, c.cy - 3, 7, 0)
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) reservar(c.cx + dx, c.cy + dy, 7, 0)
  const q = PUESTO
  if (!cima(k2(q.cx, q.cy))) throw new Error('el puesto de guardia no está en la cima del Yunque')
  mut.paintDoodad(q.cx - 3, q.cy - 3, 6, db('red striped tent')); poner(q.cx + 1, q.cy + 1, 6, 1998); LUCES.push([q.cx + 1, q.cy + 1, 6])
  cartel(q.cx + 4, q.cy - 3, 'Puesto de guardia de la Guarnicion. Abandonado hace tres generaciones. Los partes siguen en los arcones.', 6)
  for (let dy = -q.r; dy <= q.r; dy++) for (let dx = -q.r; dx <= q.r; dx++) reservar(q.cx + dx, q.cy + dy, 6, 0)
  for (const [px, py] of PECIOS) {
    let hecho = false
    for (let r = 0; r <= 8 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
      const x = px + dx, y = py + dy, k = k2(x, y)
      if (!tierra.has(k) || (aguaD.get(k) ?? 99) !== 1 || !pisaP(k) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k)) continue
      poner(x, y, 7, elegir([5444, 5445, 5446])); reservar(x, y, 7, 2); hecho = true; suma('pecios')
    }
  }
}

// 2.8 Fallas del Trueno (pisos 8-12)
const CZ = [8, 9, 10, 11, 12]
const cueva: Record<number, Set<string>> = { 8: new Set(), 9: new Set(), 10: new Set(), 11: new Set(), 12: new Set() }
for (const z of CZ) {
  for (const s of CUEVA[z].salas) {
    const r = Math.ceil(s.r) + 1
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const t = Math.atan2(dy, dx), rr = s.r * (1 + 0.12 * Math.sin(3 * t + s.c[0]) + 0.08 * Math.sin(5 * t + s.c[1]))
      if (Math.hypot(dx, dy) <= rr) cueva[z].add(k2(s.c[0] + dx, s.c[1] + dy))
    }
  }
  for (const tun of CUEVA[z].tuneles) for (const k of franja(tun, 1.5)) cueva[z].add(k)
}
for (const dy of [-1, 0, 1]) cueva[8].add(k2(BOCA[0], BOCA[1] + dy))
for (const [x, y, z] of ENLACES) for (const [dx, dy] of [[0, -1], [0, 0], [0, 1]]) { cueva[z].add(k2(x + dx, y + dy)); cueva[z + 1].add(k2(x + dx, y + dy)) }
const unir = (x: number, y: number, z: number) => { const s = [...CUEVA[z].salas].sort((a, b) => Math.hypot(a.c[0] - x, a.c[1] - y) - Math.hypot(b.c[0] - x, b.c[1] - y))[0]; for (const k of franja([[x, y], s.c], 1.5)) cueva[z].add(k) }
for (const [x, y, z] of ENLACES) { unir(x, y, z); unir(x, y - 1, z + 1) }
unir(BOCA[0], BOCA[1], 8); unir(CUERDA[0], CUERDA[1], 11)
cueva[11].add(k2(CUERDA[0], CUERDA[1]))
// el Lago de Vidrio (piso 11, no se pisa) y el Corazón de la Falla (piso 12, el centro no se pisa y alumbra)
const lago = new Set<string>(), pozo = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) lago.add(k2(LAGO[0] + dx, LAGO[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) pozo.add(k2(POZO_C[0] + dx, POZO_C[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if (z === 11 && lago.has(k)) { suelo(x, y, z, 'dark swamp'); continue }
  if (z === 12 && pozo.has(k)) { sueloId(x, y, z, elegir([4691, 4692, 4693])); continue }
  suelo(x, y, z, ruido(x, y, 4, 80 + z) > 0.7 ? 'rocky red floor' : z >= 10 && ruido(x, y, 3, 90 + z) > 0.78 ? 'rock soil' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? lago.size : z === 12 ? pozo.size : 0))
{ // boca: grieta con agujero (385 baja) y escala debajo; cartel
  const [x, y] = BOCA
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const k = k2(x + dx, y + dy); if (plano7.get(k) === PIEDRA && !meseta(k)) { suelo(x + dx, y + dy, 7, 'dirt'); plano7.set(k, 'dirt'); escarpa.delete(k) } quitarDeco(x + dx, y + dy) }
  for (const [dx, dy] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) { suelo(x + dx, y + dy, 7, 'basalt floor'); plano7.set(k2(x + dx, y + dy), 'basalt floor') }
  mut.borderizeSelection(tocadas)
  sueloId(x, y, 7, 385)
  poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
  cartel(x - 3, y + 2, 'Fallas del Trueno. Las abrieron los disparos de la Bateria. Cinco pisos. Se sale por la escala o por la cuerda del Lago de Vidrio, al Canon del Viento.')
  reservar(x - 3, y + 2, 7, 0)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 11, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 11, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of CZ) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
reservar(LAGO[0], LAGO[1], 11, 7); reservar(POZO_C[0], POZO_C[1], 12, 4); reservar(BESTIA[0], BESTIA[1], 12, 2)
{ // la Sala del Eco del Trueno (piso 10): camastros, hoguera, cofre (K3): el campamento de la cueva
  const [cx, cy] = ECO_C
  for (const [dx, dy, id] of [[5, 2, 2516], [5, 3, 2518], [5, -2, 2516], [5, -1, 2518], [-5, 2, 2516], [-5, 3, 2518], [-4, -4, 2742], [-3, -5, 2472]] as [number, number, number][]) if (cueva[10].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 10, id)
  poner(cx, cy + 1, 10, 1998); LUCES.push([cx, cy + 1, 10])
  for (const [dx, dy] of [[-3, 3], [3, -4]]) { poner(cx + dx, cy + dy, 10, 2110); LUCES.push([cx + dx, cy + dy, 10]) }
  reservar(cx, cy + 1, 10, 1)
}
// luz (K7 2-4 por 100): cristales que brillan, uno o dos por sala
for (const z of CZ) for (const s of CUEVA[z].salas) for (const [ox, oy] of [[-2, -2], [2, 2]]) { const x = s.c[0] + ox, y = s.c[1] + oy; if (cueva[z].has(k2(x, y)) && !(z === 11 && lago.has(k2(x, y))) && !(z === 12 && pozo.has(k2(x, y))) && soloSuelo(x, y, z) && !reservado.has(k3(x, y, z))) { poner(x, y, z, 14952); LUCES.push([x, y, z]); reservar(x, y, z, 1) } }
// decoración de las Fallas (0,15-0,3 por casilla): piedras, cristales, huesos, vetas de cobre
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && lago.has(k)) || (z === 12 && pozo.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.07) { poner(x, y, z, elegir([1855, 1856, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.1) { poner(x, y, z, elegir([14952, 14958])); suma('cristales_cueva') }
  else if (r < 0.115) { poner(x, y, z, elegir(L_HUESOS)); suma('huesos_cueva') }
  else if (z >= 10 && r < 0.14) { poner(x, y, z, elegir([17679])); suma('rocas_cueva') }
}

// ══ 3. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const NO_SUELTO = ['edificio', 'faro', 'muralla', 'rampa']
const sueloLibre7 = (k: string) => tierra.has(k) && !escarpa.has(k) && !meseta(k) && !NO_SUELTO.includes(plano7.get(k) ?? '') && pisaP(k)
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  if (z === 6) return cima(k) && !dentroR(FORTALEZA, x, y, 1)
  return sueloLibre7(k) && !caminos7.has(k) && !calles.has(k) && !dentroR(H.patio, x, y, 1) && (!dentroR(CIUDAD, x, y, 0) || !edificios.some(r => dentroR(r, x, y, 1)))
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !dentroR(CIUDAD, x, y, 1) && !junto(x, y, 1, (a, b) => caminos7.has(k2(a, b)) || calles.has(k2(a, b)) || reservado.has(k3(a, b, z)) || plano7.get(k2(a, b)) === 'rampa')
const biomaZ = (k: string, z: number) => z === 6 ? BIOMA[mesetaDe.get(k) ?? 'yunque'] : biomaDe(k)
for (const z of [7, 6]) for (const k of z === 7 ? [...tierra] : [...plano6.keys()]) {
  const [x, y] = de(k)
  if (!libreZ(x, y, z)) continue
  const id = decoBioma(biomaZ(k, z), x, y, ctx(k, bloqueable(x, y, z)), Math.random(), (z === 7 ? plano7 : plano6).get(k)!)
  if (id && objetos.has(id)) { poner(x, y, z, id); suma(`deco_z${z}`); if (flags(id).light) LUCES.push([x, y, z]) }
}
// Despejar: si la vegetación dejó encerrado algo de los pisos 7 o 6, se quita la deco que bloquea junto a ello
for (const z of [7, 6]) {
  const base = z === 7 ? ORIGEN7 : null
  const pisaZ = (x: number, y: number) => { const t = T(x, y, z); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
  for (let vuelta = 0; vuelta < 6; vuelta++) {
    const raices = z === 7 ? [de(base!)] : RAMPAS.map(rp => rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1] : [rp.p[0] + 1, rp.p[1]]) as [number, number][]
    const zonaOk = (k: string) => z === 7 ? tierra.has(k) : cima(k)
    const vis = new Set<string>(raices.map(r => k2(...r))); const cola: [number, number][] = [...raices]
    while (cola.length) { const [x, y] = cola.pop()!; for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!vis.has(v) && zonaOk(v) && pisaZ(x + dx, y + dy)) { vis.add(v); cola.push([x + dx, y + dy]) } } }
    let quitadas = 0
    for (const k of z === 7 ? tierra : plano6.keys()) {
      const [x, y] = de(k); if (vis.has(k) || !zonaOk(k) || !pisaZ(x, y)) continue
      for (const [dx, dy] of N4) {
        const v = k2(x + dx, y + dy), t = T(x + dx, y + dy, z)
        if (!t || !zonaOk(v) || (z === 7 && !sueloLibre7(v)) || reservado.has(k3(x + dx, y + dy, z)) || (z === 7 && dentroR(CIUDAD, x + dx, y + dy, 1))) continue
        if (!t.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass)) continue
        const antes = t.items.length
        t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id) || !flags(i.id).unpass || reg.isWallItem(i.id) || tipoItem.get(i.id) === 'door')
        quitadas += antes - t.items.length
      }
    }
    suma(`deco_quitada_para_despejar_z${z}`, quitadas)
    if (!quitadas) break
  }
}
// Nodos de «recoger» (misiones/datos_mesetas.lua los lee de mesetas/plano.lua)
const NODOS: Record<string, { item: number; verbo: string; nombre?: string; pos: P[] }> = {}
function nodos(clave: string, item: number, verbo: string, n: number, zonaOk: (x: number, y: number) => boolean, z = 7, sep = 6, conjunto?: Iterable<string>, nombre?: string) {
  if (!flags(item).unmove) throw new Error(`nodo ${clave}: ${item} se puede mover`)
  const lista: P[] = []
  const cand = [...(conjunto ?? (z === 6 ? [...plano6.keys()].filter(cima) : tierra))].map(de).filter(([x, y]) => zonaOk(x, y))
  for (let i = cand.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [cand[i], cand[j]] = [cand[j], cand[i]] }
  for (const [x, y] of cand) {
    if (lista.length >= n) break
    const t = T(x, y, z)
    if (!t || !t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) || reservado.has(k3(x, y, z))) continue
    if (z === 7 && (calles.has(k2(x, y)) || !sueloLibre7(k2(x, y)) || caminos7.has(k2(x, y)))) continue
    if (z === 6 && (!cima(k2(x, y)) || dentroR(FORTALEZA, x, y, 1))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass) && !v.items.some((i: any) => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = NODOS[clave] ? { ...NODOS[clave], pos: [...NODOS[clave].pos, ...lista] } : { item, verbo, nombre, pos: lista }
}
const zn = (n: string) => (x: number, y: number) => zona.get(k2(x, y)) === n
const mz6 = (n: string) => (x: number, y: number) => mesetaDe.get(k2(x, y)) === n
const lejosCiudad = (x: number, y: number) => !dentroR(CIUDAD, x, y, 14)
const cerca = (c: { cx: number; cy: number }, r: number) => (x: number, y: number) => Math.hypot(x - c.cx, y - c.cy) <= r
nodos('nota_busqueda', 1012, 'Recogiendo una nota de búsqueda', 5, cerca(CAMPO_CONCLAVE, 24), 7, 5, undefined, 'nota de búsqueda')
nodos('nota_busqueda', 1012, 'Recogiendo una nota de búsqueda', 5, (x, y) => (zn('llanos')(x, y) || zn('costa')(x, y)) && lejosCiudad(x, y), 7, 14, undefined, 'nota de búsqueda')
nodos('parte_guardia', 9169, 'Leyendo el parte de guardia', 5, (x, y) => mz6('yunque')(x, y) && Math.hypot(x - PUESTO.cx, y - PUESTO.cy) <= 40, 6, 6, undefined, 'arcón de partes')
nodos('carta_abuelo', 31519, 'Leyendo la carta', 1, (x, y) => mz6('yunque')(x, y) && Math.hypot(x - PUESTO.cx, y - PUESTO.cy) <= 9, 6, 4, undefined, 'carta sin enviar')
nodos('cofre_ordenes', 9169, 'Abriendo el cofre de órdenes', 5, mz6('torres'), 6, 12, undefined, 'cofre de órdenes')
nodos('proyectil', 15709, 'Examinando el proyectil de tormenta', 6, (x, y) => mz6('bateria')(x, y) && !dentroR(FORTALEZA, x, y, 2), 6, 9, undefined, 'proyectil de tormenta')
nodos('cristal_trueno', 14951, 'Arrancando un cristal de trueno', 7, () => true, 10, 5, cueva[10], 'cristal de trueno')
nodos('cristal_trueno', 14951, 'Arrancando un cristal de trueno', 2, () => true, 11, 5, [...cueva[11]].filter(k => !lago.has(k)), 'cristal de trueno')
nodos('bitacora', 9169, 'Leyendo la bitácora', 6, (x, y) => zn('costa')(x, y) && (aguaD.get(k2(x, y)) ?? 99) <= 8 && lejosCiudad(x, y), 7, 20, undefined, 'arcón de un pecio')
nodos('hierba_meseta', 9961, 'Cortando hierba de meseta', 6, mz6('yunque'), 6, 10, undefined, 'hierba de meseta')
nodos('hierba_meseta', 9961, 'Cortando hierba de meseta', 6, mz6('torres'), 6, 10, undefined, 'hierba de meseta')
// el del Cabo (T5) está puesto a mano en la ruina
NODOS.anillo_lente = { item: 20245, verbo: 'Desprendiendo el anillo de la lente', nombre: 'marco de la lente', pos: [FAROP.marco] }

// los bordes de un suelo de losa sobre otro (calle ↔ campo, tablón de casa ↔ suelo de la ciudad) salen como pieza que no
// se pisa: fuera (calles, caminos y todo el suelo de dentro de la muralla que no es casa ni muro)
{
  let n = 0
  const dentro = [...celdas(interiorDe(CIUDAD))].map(([x, y]) => k2(x, y)).filter(k => !['edificio', 'muralla'].includes(plano7.get(k) ?? ''))
  for (const k of [...calles, ...caminos7, ...dentro]) {
    const [x, y] = de(k); const t = T(x, y, 7); if (!t) continue
    const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass))
    n += antes - t.items.length
  }
  suma('orillas_duras_quitadas', n)
}
// (después del último borderize: si no, los vuelve a poner)
for (const rp of RAMPAS) { const [x, y] = rp.p; for (const [dx, dy] of rp.tipo === 'norte' ? [[0, 0], [0, 1], [0, 2], [-1, 2], [1, 2], [0, 3]] : [[0, 0], [-1, 0], [-2, 0], [-2, -1], [-2, 1], [-3, 0]]) suma('orillas_rampa', sinOrillaDura(x + dx, y + dy, 7)) }

// ══ 4. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 110, name: 'Mesetas del Viento Roto' }, { id: 111, name: 'Rocavento' }, { id: 112, name: 'Costa de los Pecios' }, { id: 113, name: 'Llanos del Viento' },
  { id: 114, name: 'Meseta del Yunque' }, { id: 115, name: 'Meseta de las Torres' }, { id: 116, name: 'Meseta de la Bateria' }, { id: 117, name: 'Fallas del Trueno' },
  { id: 118, name: 'Cabo del Viento Roto' }, { id: 119, name: 'Canon del Viento' },
]
const ZID: Record<string, number> = { pueblo: 111, costa: 112, llanos: 113, yunque: 114, torres: 115, bateria: 116, cabo: 118, canon: 119 }
for (const k of tierra) { const [x, y] = de(k); if (pisaP(k) || ['edificio', 'faro', 'muralla', 'rampa'].includes(plano7.get(k) ?? '')) mut.addTileZone(x, y, 7, ZID[zona.get(k)!] ?? 110) }
for (const k of plano6.keys()) { if (!cima(k) && !dentroR(FORTALEZA, ...de(k))) continue; const [x, y] = de(k); mut.addTileZone(x, y, 6, ZID[mesetaDe.get(k) ?? ''] ?? 110) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 117) }
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) { if (zx.some((e: any) => e.id === z.id && e.name !== z.name)) throw new Error(`zona ${z.id} ya existe con otro nombre`); if (!zx.some((e: any) => e.id === z.id)) zx.push(z) }

// ══ 5. BFS 3D desde el templo (el Portal 2 lo pone Lua: cuenta como un paso) ═══════════════════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
saltos.set(k3(...PORTAL2!), LLEGADA_PATIO); saltos.set(k3(...PORTAL_VUELTA), LLEGADA_VIGILIA!)
function bfs(origen: P, cerrar = new Set<string>(), filtro: (x: number, y: number, z: number) => boolean = () => true) {
  const pasos = new Map<string, number>([[origen.join(','), 0]])
  const cola: P[] = [origen]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = k3(x, y, z)
    const s = saltos.get(k)
    const sig = (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z], ...(extras.get(k) ?? [])]) as P[]
    for (const v of sig) {
      const kv = v.join(','); if (pasos.has(kv) || cerrar.has(kv) || !filtro(...v)) continue
      if (!transitable(...v) && !saltos.has(kv)) continue
      pasos.set(kv, pasos.get(k)! + 1); cola.push(v)
    }
  }
  return pasos
}
const pasos = bfs(TEMPLO)
const pasosA = (p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9)) : (pasos.get(p.join(',')) ?? 1e9)
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, 'pasos', pasos.get(k3(x, y, z)), JSON.stringify(T(x, y, z)?.items.map((i: any) => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'unmove'].includes(k))]))) }

// ══ 6. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(CIUDAD, x, y, 10) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || !sueloLibre7(k2(x, y)) || !dentroR(CAJA, x, y))) return false
  if (z === 6 && (!cima(k2(x, y)) || reservado.has(k3(x, y, 6)) || dentroR(FORTALEZA, x, y, 3))) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 6], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_BATERIA[0], PORTAL_BATERIA[1], 12], [FARO[0], FARO[1], 9],
  [COLOSO[0], COLOSO[1], 6], [CAMPO_CONCLAVE.cx, CAMPO_CONCLAVE.cy, 4], [PUESTO.cx, PUESTO.cy, 5], ...RAMPAS.map(rp => [rp.p[0], rp.p[1], 5] as [number, number, number])]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || PARARRAYOS.some(p => p.pos[2] === z && Math.hypot(jx - p.pos[0], jy - p.pos[1]) < 4)) continue
    if (caminos7.has(k2(jx, jy)) && z === 7) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Costa de los Pecios (70-72) y el Cabo
rejilla(24, 7, (x, y) => zn('costa')(x, y) || zn('cabo')(x, y), () => pick([['Ogro de los Pecios', 0.35], ['Chispa Errante', 0.3], ['Arpia del Viento', 0.2], ['Buscador del Conclave', 0.15]]), () => 2)
// Llanos del Viento (70-73)
rejilla(27, 7, zn('llanos'), () => pick([['Grifo de las Mesetas', 0.3], ['Rinoceronte de Piedra', 0.28], ['Chispa Errante', 0.2], ['Buscador del Conclave', 0.22]]), () => 2)
// Cañón del Viento (72-75)
rejilla(24, 7, zn('canon'), () => pick([['Rinoceronte de Piedra', 0.35], ['Grifo de las Mesetas', 0.3], ['Arpia del Viento', 0.35]]), () => 2)
// las mesetas (piso 6): Yunque (73-76), Torres (74-77), Batería (77-80)
rejilla(22, 6, mz6('yunque'), () => pick([['Centinela Perdido', 0.45], ['Grifo de las Mesetas', 0.3], ['Arpia del Viento', 0.25]]), () => 2)
rejilla(22, 6, mz6('torres'), () => pick([['Elemental de Tormenta', 0.45], ['Centinela Perdido', 0.3], ['Arpia del Viento', 0.25]]), () => 2)
rejilla(20, 6, mz6('bateria'), () => pick([['Behemot del Trueno', 0.4], ['Elemental de Tormenta', 0.35], ['Centinela Perdido', 0.25]]), () => 2)
// Fallas del Trueno: densidad por piso 4 · 5 · 5,5 · 5,5 · ≤ 12 en el Corazón (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Chispa Errante', 'Ciclope de las Fallas', 'Chispa Errante'], 9: ['Ciclope de las Fallas', 'Chispa Errante', 'Ciclope de las Fallas'], 10: ['Elemental de Tormenta', 'Ciclope de las Fallas', 'Elemental de Tormenta'], 11: ['Elemental de Tormenta', 'Behemot del Trueno', 'Elemental de Tormenta'], 12: ['Behemot del Trueno', 'Elemental de Tormenta', 'Behemot del Trueno'] }
const DENS: Record<number, number> = { 8: 4, 9: 5, 10: 5.5, 11: 5.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'Sala del Eco del Trueno') return
    const n = z === 12 ? Math.min(12, total) : Math.max(1, Math.round(total * s.r * s.r / area))
    for (let j = 0; j < n; j += 3) {
      const ang = j / Math.max(1, n) * 2 * Math.PI, rr = z === 11 ? s.r * 0.85 : z === 12 ? s.r * 0.7 : s.r / 2
      agregar(MEZCLA[z][(i + j) % 3], Math.round(s.c[0] + Math.cos(ang) * rr), Math.round(s.c[1] + Math.sin(ang) * rr), z, Math.max(2, Math.floor(s.r) - (z >= 11 ? 6 : 2)), Math.min(3, n - j))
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
      usados.add(k2(dx, dy)); puesto = true
      spawnXml.push(`\t\t<monster name="${s.nombre}" x="${dx}" y="${dy}" z="${s.c[2]}" spawntime="${s.c[2] >= 8 ? 90 : 75}" />`)
    }
    if (!puesto) throw new Error(`no cupo ${s.nombre} en el spawn (${s.c})`)
  }
  spawnXml.push('\t</monster>')
}
const porMonstruo: Record<string, number> = {}
for (const s of SPAWNS) porMonstruo[s.nombre] = (porMonstruo[s.nombre] ?? 0) + s.n
const aireLibre = SPAWNS.filter(s => s.c[2] <= 7)
suma('spawns_aire_libre', aireLibre.length); suma('monstruos_aire_libre', aireLibre.reduce((a, s) => a + s.n, 0))
suma('spawns', SPAWNS.length); suma('monstruos', SPAWNS.reduce((a, s) => a + s.n, 0))

// ══ 7. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════════
const fallos: string[] = []
const debe = (nombre: string, p: P, ady = false) => { if (pasosA(p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
const cerca2 = (p: P) => { let m = 1e9; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) m = Math.min(m, pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9); return m }
for (const [n, p] of Object.entries(NPC)) if (cerca2(p) >= 1e9) fallos.push(`NPC ${n}: no se llega a 2 casillas (${p})`)
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('Puerta de la Batería', PORTAL_BATERIA); debe('tablón de la Guarnición', TABLON_GUARNICION, true)
debe('Portal 2 (Vigilia)', PORTAL2!); debe('llegada al Patio', LLEGADA_PATIO); debe('portal de vuelta', PORTAL_VUELTA); debe('llegada a Vigilia', LLEGADA_VIGILIA!)
debe('Coloso del Trueno', COLOSO); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de las Fallas', [BOCA[0], BOCA[1] + 1, 7]); debe('Bestia de las Fallas', BESTIA)
for (const p of PARARRAYOS) debe(`pararrayos ${p.pos}`, p.pos, true)
for (const [n, p] of Object.entries(FAROP)) debe(`Faro del Viento Roto: ${n}`, p, true)
for (const rp of RAMPAS) debe(`rampa ${rp.nombre}`, [rp.p[0], rp.p[1], 7])
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`fallas z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === LAGO ? 8 : s.c === POZO_C ? 5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (const [n, m] of Object.entries(MOJONES)) if (!junto(m[0], m[1], 6, (x, y) => pasos.has(k3(x, y, m[2])))) fallos.push(`mojón ${n} sin casillas alcanzables cerca (${m})`)
// sin el Portal 2 no se llega: el continente está al otro lado del estrecho
{
  const s1 = saltos.get(k3(...PORTAL2!)); saltos.delete(k3(...PORTAL2!))
  const sinPortal = bfs(TEMPLO); if (s1) saltos.set(k3(...PORTAL2!), s1)
  if ([...tierra].some(k => { const [x, y] = de(k); return sinPortal.has(k3(x, y, 7)) })) fallos.push('se llega al continente sin el Portal 2')
}
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Grifo de las Mesetas': 14, 'Rinoceronte de Piedra': 10, 'Buscador del Conclave': 12, 'Centinela Perdido': 10, 'Elemental de Tormenta': 12,
  'Arpia del Viento': 12, 'Ciclope de las Fallas': 10 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0, sueltas6 = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
for (const k of plano6.keys()) { const [x, y] = de(k); if (cima(k) && transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const ramp = (n: string) => { const rp = RAMPAS.find(r => r.meseta === n)!; return pasosA(rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6]) }
const medidas = {
  portal2: pasosA(PORTAL2!), patio: pasosA(LLEGADA_PATIO), plaza: pasosA([1491, 652, 7], true), posada: cerca2(NPC.Berta), torre: cerca2(NPC.Iria), tablon: pasosA(TABLON, true),
  costa: pasosA([1440, 780, 7], true), llanos: pasosA([1260, 600, 7], true), canon: pasosA([1500, 520, 7], true), cabo: pasosA([FARO[0], FARO[1] + 2, 7], true),
  yunque: ramp('yunque'), torres: ramp('torres'), bateria: ramp('bateria'), puerta_bateria: pasosA(PORTAL_BATERIA), coloso: pasosA(COLOSO),
  boca_fallas: pasosA([BOCA[0], BOCA[1] + 1, 7]), fallas_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), fallas_z10: pasosA([ECO_C[0], ECO_C[1] - 3, 10], true),
  fallas_z11: pasosA([LAGO[0], LAGO[1] + 8, 11], true), fallas_z12: pasosA([POZO_C[0], POZO_C[1] + 5, 12], true),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`Portal 2 ${PORTAL2} → ${LLEGADA_PATIO}; rampas ${RAMPAS.map(r => r.p.join(',')).join(' · ')}; pararrayos ${PARARRAYOS.map(s => s.pos.join(',')).join(' · ')}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [MESETAS]: Mesetas del Viento Roto, region 70-80 en la costa continental (tools/map-editor/scripts/construir_mesetas.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-MESETAS-${f}`))
  console.log(`respaldo: ${resp}/${marca}-MESETAS-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('rv-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'rv-posada', nombre: 'Rocavento: posada El Escudo Torcido (Berta)', tipo: 'posada', semillas: [pt([1453, 642])], npc: [{ nombre: 'Berta', pos: pt(NPC.Berta) }], libres: [{ nombre: 'hogar de Rocavento', pos: pt(HOGAR) }] },
  { id: 'rv-botica', nombre: 'Rocavento: botica (Bruno)', tipo: 'tienda', semillas: [pt([1512, 642])], npc: [{ nombre: 'Bruno', pos: pt(NPC.Bruno) }] },
  { id: 'rv-biblioteca', nombre: 'Rocavento: biblioteca de la Guarnición (Adelia)', tipo: 'tienda', semillas: [pt([1477, 642])], npc: [{ nombre: 'Adelia', pos: pt(NPC.Adelia) }] },
)
inter.origenes_extra = [...(inter.origenes_extra ?? []).filter((o: any) => o.nombre !== 'Patio de las Luces'), { nombre: 'Patio de las Luces', ...pt(LLEGADA_PATIO) }]
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const caja6 = (n: string) => { let x0 = 1e9, y0 = 1e9, x1 = 0, y1 = 0; for (const [k, m] of mesetaDe) if (m === n && cima(k)) { const [x, y] = de(k); x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y) } return [x0, y0, x1, y1, 6] }
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  rocavento: [CIUDAD.x0, CIUDAD.y0, CIUDAD.x1, CIUDAD.y1, 7], torre: [H.torre.x0, H.torre.y0, H.torre.x1, H.torre.y1, 7], plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7],
  cabo: [FARO[0] - 8, FARO[1] - 8, FARO[0] + 8, FARO[1] + 8, 7], yunque: caja6('yunque'), torres: caja6('torres'), bateria: caja6('bateria'),
  campo_conclave: [CAMPO_CONCLAVE.cx - 8, CAMPO_CONCLAVE.cy - 8, CAMPO_CONCLAVE.cx + 8, CAMPO_CONCLAVE.cy + 8, 7],
  ...Object.fromEntries(Object.entries(MOJONES).map(([n, [x, y, z]]) => [`mojon_${n}`, [x - 6, y - 6, x + 6, y + 6, z]])),
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.mesetas = {
  caja: CAJA, caja_mar: CAJA_MAR, ciudad: CIUDAD, pueblo: H, npc: NPC, hogar: HOGAR, tablon: TABLON, tablon_guarnicion: TABLON_GUARNICION, brasero: BRASERO,
  portal_bateria: PORTAL_BATERIA, fortaleza: FORTALEZA, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, pararrayos: PARARRAYOS, faro: FAROP,
  rampas: RAMPAS, coloso: COLOSO, bestia: BESTIA, portal2: PORTAL2, llegada_patio: LLEGADA_PATIO, portal_vuelta: PORTAL_VUELTA, llegada_vigilia: LLEGADA_VIGILIA,
  crateres, nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_mesetas.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de las Mesetas del Viento Roto (maps/vigilia/construccion.json, sección «mesetas») para los scripts del servidor.\n` +
  `MesetasPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_bateria = ${lua(PORTAL_BATERIA)}, salida_bateria = ${lua([PORTAL_BATERIA[0], PORTAL_BATERIA[1] + 4, 6])},\n` +
  `\tcoloso = ${lua(COLOSO)}, bestia = ${lua(BESTIA)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tportal2 = ${lua(PORTAL2)}, llegada_patio = ${lua(LLEGADA_PATIO)}, portal_vuelta = ${lua(PORTAL_VUELTA)}, llegada_vigilia = ${lua(LLEGADA_VIGILIA)},\n` +
  `\tcaja = ${lua([CAJA.x0, CAJA.y0, CAJA.x1, CAJA.y1])}, ciudad = ${lua([CIUDAD.x0, CIUDAD.y0, CIUDAD.x1, CIUDAD.y1])},\n` +
  `\tpararrayos = ${lua(PARARRAYOS.map(p => [p.pos[0], p.pos[1], p.pos[2], p.zona]))}, faro_placa = ${lua(FAROP.placa)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(MesetasPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
