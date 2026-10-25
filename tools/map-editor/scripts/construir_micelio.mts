// BÓVEDAS DE MICELIO: región 7 (nivel 60-70), una isla exterior al ESTE de la isla principal, en mar abierto (x 2040-2560,
// y 1250-1740; el mar se pinta desde x 2030 por el Fondeadero). Plano v1 (vault OT-MMO/mapas/region-7/plano.md) con las
// decisiones del 25-oct: el Cónclave se nombra y el Pozo una sola vez; La Perseverante sale del Muelle del Faro de Vigilia y
// solo zarpa tras H12 de la región 6; barco 80 de ida y 50 de vuelta; el resto, la recomendación del plano (§15): Ilario
// Mensor es el Tallador, Candela Baja con «La Última Seta», regla del Recargo opcional, Mould Shell, sin orcos hostiles,
// Archivo en filas libres, Portal de la Raíz cerrado, una sola isla grande. Ciudad ORCA de NPC (no hay razas jugables).
// Modelo: construir_raiz.mts (mismas piezas, mismo orden, mismas comprobaciones). Se aplica UNA vez sobre el mapa que ya
// trae [RAIZ] (marca «[MICELIO]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_micelio.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/micelio/plano.lua (puntos, setas, nodos y áreas que usan los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. El mar y la isla: costa irregular con ruido; zonas Fondeadero de Esporas (oeste, playa de esporas), Candela Baja
//      (en un hundimiento rodeado de farallones), Llanura del Moho (sur), Bosque de Setas Altas (norte: setas titánicas con
//      copa en los pisos 6 y 5), Cantera de las Tallas (este, piedra pálida) y el Cráter del Archivo (nordeste: anillo de
//      roca con dos bocas, la Gran Cúpula y la Puerta del Archivo). Paleta propia «micelio_*» (paleta_biomas.mts).
//   2. Candela Baja, ciudad orca de los Libres de Hondahierro (solo NPC): posada La Última Seta (zona protegida, hogar
//      n.º 9), Casa de los Nombres, botica de candelas, Guardia Libre, herrería de hueso, mojón de los Cartógrafos, casitas;
//      plaza de las Candelas con atril, hoguera y el Tablón de los Nombres; calles de losa y candelas (setas faroles).
//   3. El Fondeadero de Esporas con el poste de La Perseverante; el Muelle del Faro de Vigilia (espigón corto junto al
//      Último Faro) con el suyo.
//   4. Sima del Eco (pisos 8-12): boca con escalera de caracol en la Llanura, dos bajadas entre cada par de pisos, la Sala
//      de los Susurros (10, campamento), el Lago Negro (11, agua negra que no se pisa), el Pozo de Nombres (12) y cuerda de
//      solo subida (11 → Cantera).
//   5. 7 Setas Tasadoras (el Recargo, Lua), el Faro de Levante (ruina con la placa de cadencia), campamentos, nodos de
//      misiones, zonas 100-108, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo con el barco).
// El Archivo de los Nombres NO va aquí: es una plantilla instanciada (construir_archivo.mts).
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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/micelio/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261029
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
for (const [id, fc] of [[1956, 'north'], [1950, 'east'], [1954, 'south'], [485, 'down'], [385, 'down'], [15146, 'down']] as [number, string][])
  if (cambioPiso.get(id) !== fc) throw new Error(`floorchange inesperado en ${id}: ${cambioPiso.get(id)}`)

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some((d: string) => d.includes('[RAIZ]'))) { console.error(`${MAPA} no tiene [RAIZ]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[MICELIO]'))) { console.error(`${MAPA} ya tiene las Bóvedas de Micelio. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Bóvedas de Micelio')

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



// ══ 0. Puntos y geometría (vault: region-7/plano.md §1-§5 con las decisiones del 25-oct) ════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(2040, 1250, 2560, 1740)                 // §0: isla exterior al este, frente al Muelle del Faro
const CAJA_MAR = rect(2030, 1250, 2560, 1740)             // el mar llega a x 2030 para que el Fondeadero no mire al vacío
const PUEBLO = rect(2130, 1465, 2222, 1535)               // Candela Baja (§4: ≈ 90 × 70)
const FARO: [number, number] = [2094, 1294]               // Faro de Levante, cabo noroeste (§3.2)
const CRATER = { cx: 2405, cy: 1322, rx: 60, ry: 47 }     // Cráter del Archivo (§2: hundimiento de 120 × 100)
const BOCAS_CRATER: [number, number][][] = [[[2372, 1350], [2350, 1366], [2334, 1380]], [[2405, 1352], [2407, 1372], [2409, 1384]]]
const BOCA: [number, number] = [2330, 1695]               // Sima del Eco: agujero con escalera de caracol en la Llanura (§5.1)
// contorno de la isla (se deforma con ruido); el pueblo, la calle del Fondeadero, el cabo del faro y la boca son tierra siempre
const ISLA_POLI: [number, number][] = [[2084, 1272], [2120, 1264], [2180, 1272], [2240, 1262], [2300, 1270], [2360, 1260], [2420, 1268], [2480, 1262], [2528, 1276],
  [2546, 1312], [2538, 1360], [2548, 1420], [2542, 1480], [2550, 1540], [2538, 1600], [2544, 1660], [2526, 1708], [2480, 1726], [2420, 1718], [2360, 1730], [2300, 1720],
  [2240, 1728], [2180, 1718], [2130, 1710], [2092, 1688], [2074, 1640], [2080, 1590], [2066, 1540], [2064, 1500], [2068, 1460], [2060, 1410], [2072, 1360], [2064, 1318], [2070, 1288]]
const enIsla = (x: number, y: number) => dentroR(PUEBLO, x, y, 8) || (y >= 1500 && y <= 1506 && x >= 2062 && x <= 2135)
  || Math.hypot(x - FARO[0], y - FARO[1]) <= 9 || Math.hypot(x - BOCA[0], y - BOCA[1]) <= 5
  || enPoli(ISLA_POLI, x + (ruido(x, y, 15, 5) - 0.5) * 20 + (ruido(x, y, 4, 6) - 0.5) * 5, y + (ruido(x, y, 15, 9) - 0.5) * 20 + (ruido(x, y, 4, 10) - 0.5) * 5)
// el Cráter: d ≤ 0,86 fondo; 0,86 < d ≤ 1 anillo de roca (montaña del 7) salvo las dos bocas
const dCrater = (x: number, y: number) => Math.hypot((x - CRATER.cx + (ruido(x, y, 9, 71) - 0.5) * 8) / CRATER.rx, (y - CRATER.cy + (ruido(x, y, 9, 72) - 0.5) * 8) / CRATER.ry)
// el hundimiento de Candela Baja: farallones a 3-7 casillas del pueblo, con cuatro puertas (oeste, este, norte, sur)
const PUERTAS_PUEBLO = { oeste: rect(2100, 1499, 2129, 1507), este: rect(2223, 1499, 2252, 1507), norte: rect(2177, 1436, 2185, 1464), sur: rect(2177, 1536, 2185, 1566) }
const farallon = (x: number, y: number) => {
  if (dentroR(PUEBLO, x, y, 2) || !dentroR(PUEBLO, x, y, 3 + Math.floor(ruido(x, y, 6, 73) * 5))) return false
  return !Object.values(PUERTAS_PUEBLO).some(r => dentroR(r, x, y))
}
// Candela Baja (ciudad orca de los Libres): la rejilla de Raízpuerto (+1690, -1365), con otros oficios
const H = {
  calleNorte: rect(2130, 1490, 2222, 1492), calleSur: rect(2130, 1502, 2222, 1504), calleNS: rect(2180, 1465, 2182, 1535),
  plaza: rect(2176, 1493, 2187, 1504),
  posada: rect(2134, 1473, 2152, 1489), puertaPosada: [2143, 1489] as [number, number],
  nombres: rect(2160, 1475, 2174, 1489), puertaNombres: [2167, 1489] as [number, number],
  botica: rect(2196, 1477, 2208, 1489), puertaBotica: [2202, 1489] as [number, number],
  guardia: rect(2185, 1467, 2193, 1475), puertaGuardia: [2185, 1471] as [number, number],
  herreria: rect(2166, 1507, 2176, 1517), puertaHerreria: [2171, 1507] as [number, number],
  mojon: rect(2208, 1513, 2216, 1521), puertaMojon: [2212, 1513] as [number, number],
  casitas: [[rect(2134, 1507, 2142, 1515), [2138, 1507]], [rect(2150, 1507, 2158, 1515), [2154, 1507]], [rect(2188, 1508, 2196, 1516), [2192, 1508]]] as [R, [number, number]][],
}
const HOGUERA_PLAZA: [number, number] = [2184, 1498]
const TABLON: P = [2178, 1494, 7]
const TABLON_NOMBRES: P = [2186, 1495, 7]                 // el tablón de los nombres recuperados (cartel)
const HOGAR: P = [2148, 1485, 7]
const NPC: Record<string, P> = {
  Zula: [2140, 1478, 7], Narga: [2167, 1481, 7], Olgar: [2189, 1471, 7], Mogra: [2202, 1481, 7], Hurk: [2171, 1512, 7],
  Tarka: [2212, 1517, 7], Gresh: [2179, 1499, 7],
}
// caminos (tierra, 3 de ancho); los últimos 60-100 pasos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; z: number }[] = [
  { nombre: 'Camino del Fondeadero', pts: [[2129, 1503], [2100, 1503], [2066, 1503]], radio: 1.1, z: 7 },
  { nombre: 'Camino de la Llanura', pts: [[2181, 1536], [2186, 1566], [2214, 1596], [2256, 1624]], radio: 1.1, z: 7 },
  { nombre: 'Pasarela del Bosque', pts: [[2181, 1464], [2184, 1436], [2198, 1400], [2236, 1366]], radio: 1.1, z: 7 },
  { nombre: 'Senda del Faro', pts: [[2198, 1400], [2160, 1352], [2124, 1318], [2100, 1300]], radio: 1.0, z: 7 },
  { nombre: 'Camino de la Cantera', pts: [[2223, 1503], [2280, 1500], [2340, 1490], [2392, 1482]], radio: 1.1, z: 7 },
  { nombre: 'Senda del Cráter', pts: [[2340, 1490], [2350, 1446], [2342, 1404], [2336, 1382]], radio: 1.0, z: 7 },
]
const EMB_Y = [1502, 1503, 1504]                          // el Fondeadero sigue la calle sur hacia el oeste hasta x 2046
const EMB_X0 = 2046
const POSTE_FOND: P = [EMB_X0, 1503, 7], LLEGADA_FOND: P = [EMB_X0 + 2, 1503, 7]
const SALIDA_CUERDA: P = [2470, 1552, 7]                  // la cuerda del Lago Negro sale a la Cantera (§5.1)
const PORTAL_ARCHIVO: P = [2410, 1338, 7]                 // la Puerta del Archivo, en el fondo del Cráter
const CUPULA: [number, number] = [2400, 1306]             // la Gran Cúpula (setas titánicas)
const COBRADOR_MAYOR: P = [2378, 1336, 7]                 // jefe de mundo del Cráter (S13)
const CAMPO_CAZADORES = { cx: 2262, cy: 1664, r: 5 }      // campamento de cazadores libres (Llanura)
const CAMPO_CAUTIVOS = { cx: 2474, cy: 1500, r: 5 }       // campamento de cautivos (Cantera, S4 y S14)
// las 7 Setas Tasadoras (§2.1): 2 en el Fondeadero (una «de enseñanza» junto al cartel), 3 en la Llanura, 2 en la Cantera
const SETAS_DEF: { zona: string; p: [number, number] }[] = [
  { zona: 'fondeadero', p: [2072, 1510] }, { zona: 'fondeadero', p: [2098, 1590] },
  { zona: 'llanura', p: [2222, 1612] }, { zona: 'llanura', p: [2306, 1652] }, { zona: 'llanura', p: [2404, 1668] },
  { zona: 'cantera', p: [2470, 1436] }, { zona: 'cantera', p: [2500, 1574] },
]
// los mojones de S6 (El camino de las candelas)
const MOJONES: Record<string, [number, number]> = { fondeadero: [2090, 1460], llanura: [2300, 1690], bosque: [2280, 1330], cantera: [2480, 1470], crater: [2380, 1360] }
// Sima del Eco (pisos 8-12): la Senda de la Raíz Hueca girada (x + 2020, 4345 - y), con su propio decorado
type Sala = { nombre: string; c: [number, number]; r: number }
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada de la boca', c: [2330, 1691], r: 4 }, { nombre: 'sala de la luz azul', c: [2305, 1673], r: 6.5 }, { nombre: 'sala tibia', c: [2342, 1655], r: 6.5 },
      { nombre: 'hueco de las setas', c: [2278, 1645], r: 6.5 }, { nombre: 'galería de los escarabajos', c: [2320, 1629], r: 6 }, { nombre: 'callejón del eco', c: [2254, 1665], r: 5 },
      { nombre: 'la veta caída', c: [2296, 1609], r: 5 }],
    tuneles: [[[2330, 1691], [2318, 1683], [2305, 1673]], [[2330, 1691], [2338, 1673], [2342, 1655]], [[2305, 1673], [2290, 1657], [2278, 1645]], [[2342, 1655], [2330, 1641], [2320, 1629]],
      [[2278, 1645], [2264, 1655], [2254, 1665]], [[2278, 1645], [2286, 1625], [2296, 1609]], [[2320, 1629], [2308, 1617], [2296, 1609]]],
  },
  9: {
    salas: [{ nombre: 'Galería del Hilo', c: [2290, 1643], r: 7.6 }, { nombre: 'hilo del norte', c: [2266, 1669], r: 6.5 }, { nombre: 'hilo del este', c: [2324, 1665], r: 6 },
      { nombre: 'hilo del sur', c: [2274, 1609], r: 6.5 }, { nombre: 'hilo hondo', c: [2324, 1619], r: 6 }, { nombre: 'callejón blanco', c: [2242, 1639], r: 4.5 }],
    tuneles: [[[2290, 1643], [2278, 1656], [2266, 1669]], [[2290, 1643], [2307, 1654], [2324, 1665]], [[2290, 1643], [2282, 1626], [2274, 1609]], [[2290, 1643], [2307, 1631], [2324, 1619]],
      [[2266, 1669], [2252, 1655], [2242, 1639]], [[2274, 1609], [2300, 1607], [2324, 1619]]],
  },
  10: {
    salas: [{ nombre: 'Sala de los Susurros', c: [2270, 1625], r: 7.2 }, { nombre: 'susurros del oeste', c: [2234, 1649], r: 5 }, { nombre: 'susurros del este', c: [2306, 1649], r: 5 },
      { nombre: 'susurros del norte', c: [2270, 1663], r: 5 }, { nombre: 'susurros del sur', c: [2248, 1591], r: 5 }, { nombre: 'callejón de las voces', c: [2302, 1593], r: 4 }],
    tuneles: [[[2270, 1625], [2252, 1637], [2234, 1649]], [[2270, 1625], [2288, 1637], [2306, 1649]], [[2270, 1625], [2270, 1645], [2270, 1663]], [[2234, 1649], [2252, 1659], [2270, 1663]],
      [[2270, 1625], [2258, 1607], [2248, 1591]], [[2306, 1649], [2306, 1619], [2302, 1593]], [[2248, 1591], [2276, 1587], [2302, 1593]]],
  },
  11: {
    salas: [{ nombre: 'El Lago Negro', c: [2240, 1603], r: 11 }, { nombre: 'puente del oeste', c: [2210, 1623], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [2202, 1581], r: 4.5 },
      { nombre: 'puente del sur', c: [2262, 1575], r: 4 }],
    tuneles: [[[2240, 1603], [2224, 1613], [2210, 1623]], [[2240, 1603], [2220, 1591], [2202, 1581]], [[2240, 1603], [2252, 1587], [2262, 1575]]],
  },
  12: {
    salas: [{ nombre: 'El Pozo de Nombres', c: [2225, 1600], r: 10.5 }],
    tuneles: [],
  },
}
const ENLACES: P[] = [[2282, 1641, 8], [2318, 1625, 8], [2270, 1609, 9], [2320, 1621, 9], [2236, 1645, 10], [2250, 1593, 10], [2214, 1621, 11], [2260, 1577, 11]]   // 485 en (x,y,z) → (x,y-1,z+1); 1954 en z+1 vuelve a (x,y+1,z)
const CUERDA: P = [2202, 1577, 11]
const LAGO = CUEVA[11].salas[0].c, POZO_C = CUEVA[12].salas[0].c
const CUERPO: P = [POZO_C[0], POZO_C[1] - 6, 12]          // jefe raro del piso 12 (cada 30 min)
const SUSURROS_C = CUEVA[10].salas[0].c

// ══ 1. El mar y la isla ═══════════════════════════════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA_MAR)) for (const z of [5, 6, 7, 8, 9, 10, 11, 12]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA_MAR)) { if (dentroR(CAJA, x, y, 0) && enIsla(x, y)) tierra.add(k2(x, y)); else mar.add(k2(x, y)) }
const ORIGEN7 = k2(2181, 1497)
// islotes sueltos (el ruido deja trozos de tierra en el mar): solo cuenta el trozo grande
{
  const vis = new Set([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !vis.has(v)) { vis.add(v); cola.push(v) } } }
  for (const k of [...tierra]) if (!vis.has(k)) { tierra.delete(k); mar.add(k); suma('islotes_quitados') }
}
// distancia al mar (Chebyshev, hasta 3) para la paleta de la orilla
const aguaD = new Map<string, number>()
for (const k of tierra) { const [x, y] = de(k); let d = 99; for (let r = 1; r <= 3 && d === 99; r++) for (let dy = -r; dy <= r && d === 99; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && mar.has(k2(x + dx, y + dy))) { d = r; break } aguaD.set(k, d) }
// roca que no se pisa: el anillo del Cráter (con sus dos bocas) y los farallones de Candela Baja
const bocaCrater = new Set<string>()
for (const b of BOCAS_CRATER) for (const k of franja(b, 2.2)) bocaCrater.add(k)
const roca = new Set<string>()
for (const k of tierra) {
  const [x, y] = de(k), d = dCrater(x, y)
  if (d > 0.86 && d <= 1.0 && !bocaCrater.has(k)) roca.add(k)
  else if (farallon(x, y)) roca.add(k)
}
const zonaDe = (x0: number, y0: number) => {
  const k = k2(x0, y0)
  if (dentroR(PUEBLO, x0, y0)) return 'pueblo'
  if (dCrater(x0, y0) <= 0.86) return 'crater'
  // las fronteras entre zonas se deforman con ruido (que no se vea una línea recta al cruzar)
  const x = x0 + (ruido(x0, y0, 34, 61) - 0.5) * 56 + (ruido(x0, y0, 9, 63) - 0.5) * 10, y = y0 + (ruido(x0, y0, 34, 62) - 0.5) * 56 + (ruido(x0, y0, 9, 64) - 0.5) * 10
  if (x < 2150 && y >= 1400 && y <= 1625) return 'fondeadero'
  if (x > 2400 && y >= 1380 && y <= 1600) return 'cantera'
  if (y < 1440 || (y < 1500 && x > 2222)) return 'bosque'
  return 'llanura'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'micelio_pueblo', fondeadero: 'micelio_fondeadero', llanura: 'micelio_llanura', bosque: 'micelio_bosque', cantera: 'micelio_cantera', crater: 'micelio_crater' }
const biomaDe = (k: string) => { const z = zona.get(k)!; return z !== 'pueblo' && z !== 'crater' && (aguaD.get(k) ?? 99) <= 2 ? 'micelio_fondeadero' : BIOMA[z] }
const ctx = (k: string, libre = true) => ({ agua: aguaD.get(k) ?? 99, pozos: false, libre })
// lo que no se cubre de deco: caminos, edificios, campamentos, bocas
const caminos7 = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) if (tierra.has(k)) caminos7.add(k)
for (const k of bocaCrater) if (tierra.has(k)) caminos7.add(k)
const calles = new Set<string>()
for (const r of [H.calleNorte, H.calleSur, H.calleNS, H.plaza]) for (const [x, y] of celdas(r)) if (tierra.has(k2(x, y))) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.nombres, H.botica, H.guardia, H.herreria, H.mojon, ...H.casitas.map(c => c[0])]
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
secoR(BOCA[0], BOCA[1], 3); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2); secoR(FARO[0], FARO[1], 6); secoR(PORTAL_ARCHIVO[0], PORTAL_ARCHIVO[1], 4)
secoR(CAMPO_CAZADORES.cx, CAMPO_CAZADORES.cy, CAMPO_CAZADORES.r + 1); secoR(CAMPO_CAUTIVOS.cx, CAMPO_CAUTIVOS.cy, CAMPO_CAUTIVOS.r + 1); secoR(COBRADOR_MAYOR[0], COBRADOR_MAYOR[1], 3)
for (const sd of SETAS_DEF) secoR(sd.p[0], sd.p[1], 2)
for (const k of seco) roca.delete(k)
const plano7 = new Map<string, string>()
for (const k of mar) plano7.set(k, 'sea')
for (const k of tierra) {
  const [x, y] = de(k)
  if (roca.has(k)) { plano7.set(k, 'mountain'); continue }
  plano7.set(k, sueloBioma(biomaDe(k), x, y, ctx(k)))
}
for (const k of caminos7) if (plano7.has(k) && !roca.has(k)) plano7.set(k, 'dirt')
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'stone floor')
// conectividad del piso 7: los trozos sueltos se unen con un paso o se vuelven montaña
const NOPISA = ['mountain', 'sea']
const pisaP = (k: string) => plano7.has(k) && !NOPISA.includes(plano7.get(k)!)
for (let vuelta = 0; vuelta < 40; vuelta++) {
  const alcance = new Set<string>([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!alcance.has(v) && pisaP(v)) { alcance.add(v); cola.push(v) } } }
  const visto = new Set<string>(); let cambio = false
  for (const k0 of [...plano7.keys()].filter(k => pisaP(k) && !alcance.has(k)).sort()) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!visto.has(v) && pisaP(v) && !alcance.has(v)) { visto.add(v); comp.push(v) } } }
    if (comp.length < 30) { for (const c of comp) plano7.set(c, tierra.has(c) ? 'mountain' : 'sea'); cambio = true; continue }
    let mejor: [string, string, number] | null = null
    for (const c of comp.filter((_, i) => i % 3 === 0)) {
      const [cx, cy] = de(c)
      for (let r = 1; r <= 12 && !(mejor && mejor[2] <= r); r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue
        const v = k2(cx + dx, cy + dy)
        if (alcance.has(v) && (!mejor || Math.abs(dx) + Math.abs(dy) < mejor[2])) mejor = [c, v, Math.abs(dx) + Math.abs(dy)]
      }
    }
    if (!mejor) { for (const c of comp) plano7.set(c, 'mountain'); cambio = true; continue }
    let [x, y] = de(mejor[0]); const [tx, ty] = de(mejor[1])
    while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); const k = k2(x, y); if (plano7.has(k) && !pisaP(k) && tierra.has(k)) { plano7.set(k, 'dirt'); roca.delete(k); suma('pasos_abiertos') } }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
suma('casillas_z7_tierra', tierra.size); suma('mar_z7', mar.size); suma('roca', roca.size)
// el Fondeadero: tablones sobre el mar desde la costa hasta x 2046
const embarcadero = new Set<string>()
for (const y of EMB_Y) for (let x = EMB_X0; x <= 2110; x++) { const k = k2(x, y); if (!tierra.has(k) || plano7.get(k) === 'sea') { embarcadero.add(k); suelo(x, y, 7, 'wooden floor'); plano7.set(k, 'embarcadero') } }
for (let x = EMB_X0 - 1; x <= EMB_X0 + 1; x++) for (const y of [EMB_Y[0] - 1, EMB_Y[2] + 1]) if (plano7.get(k2(x, y)) === 'sea') { suelo(x, y, 7, 'wooden floor'); plano7.set(k2(x, y), 'embarcadero'); embarcadero.add(k2(x, y)) }
if (!embarcadero.has(k2(EMB_X0, 1503))) throw new Error('el Fondeadero no llega al mar')
suma('embarcadero', embarcadero.size)
mut.borderizeSelection(tocadas)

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
// casas de los Libres: piedra pálida (limestone) o madera, suelo de tablón claro, tejado (rematar_edificios.mts le pone los bordes)
function casa(r: R, puertaEn: [number, number], muro = 'limestone wall', pz = false, piso = 'light wooden floor') {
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
// 2.1 Candela Baja
casa(H.posada, H.puertaPosada, 'limestone wall', true)
for (const r of [[H.nombres, H.puertaNombres], [H.botica, H.puertaBotica], [H.guardia, H.puertaGuardia], [H.herreria, H.puertaHerreria], [H.mojon, H.puertaMojon]] as [R, [number, number]][]) casa(r[0], r[1])
for (const r of H.casitas) casa(r[0], r[1], 'wooden wall')
mut.borderizeSelection(tocadas)
{ // posada La Última Seta (Zula): barra, toneles, mesas; la seta farol vieja junto a la puerta
  const P0 = H.posada
  for (let x = P0.x0 + 1; x <= P0.x1 - 1; x++) mesa(x, 1479)   // la barra cierra la trastienda de Zula
  poner(2135, 1474, 7, 2520); poner(2136, 1474, 7, 2521); poner(2137, 1474, 7, 2742); poner(2145, 1474, 7, 2535); poner(2150, 1474, 7, 2520); poner(2151, 1475, 7, 2523)
  for (const [x, y] of [[2137, 1484], [2141, 1484]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(2151, 1482, 7, 2518); poner(2151, 1483, 7, 2516); poner(2151, 1487, 7, 2518); poner(2151, 1488, 7, 2516)
  for (const x of [2135, 2137, 2139, 2141, 2143, 2145, 2147, 2149, 2151]) lamparaN(x, P0.y0); for (const y of [1475, 1477, 1480, 1482, 1484, 1486, 1488]) lamparaO(P0.x0, y)
  poner(2143, P0.y0, 7, 2597, { text: 'La Ultima Seta. Zula da cama, caldo de hongos y pan de esporas. La seta que da nombre a la posada fue la ultima que quedo encendida. Di hogar para despertar aqui con la Piedra de Hogar.' })
  const seta = [H.puertaPosada[0] + 2, H.puertaPosada[1] + 1] as [number, number]
  quitarDeco(...seta); poner(seta[0], seta[1], 7, 15128); LUCES.push([seta[0], seta[1], 7]); reservar(seta[0], seta[1], 7, 0)   // la Última Seta (S15)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // botica de las candelas (Mogra): mostrador, estantes de frascos, el caldero
  const r = H.botica
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, 1482)
  poner(2197, 1478, 7, 2006); poner(2207, 1478, 7, 2525); poner(2207, 1488, 7, 3686)
  for (const x of [2197, 2199, 2201, 2203, 2205, 2207]) lamparaN(x, r.y0); for (const y of [1479, 1481, 1484, 1486, 1488]) lamparaO(r.x0, y)
  poner(2202, r.y0, 7, 2597, { text: 'Botica de las candelas de Mogra. Pociones y antidotos. Se compran hongos faroles y micelio vivo.' })
}
{ // Casa de los Nombres (Narga): el tablón de los nombres recuperados
  const r = H.nombres
  for (const x of [2161, 2163, 2165, 2167, 2169, 2171, 2173]) lamparaN(x, r.y0); for (const y of [1477, 1480, 1483, 1486]) lamparaO(r.x0, y)
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, 1482)   // el mostrador de los nombres cierra la sala de Narga
  poner(2167, r.y0, 7, 2597, { text: 'Casa de los Nombres. Aqui los Libres de Hondahierro anotan los nombres que recuperan de las Bovedas. Narga, caudilla de los Libres.' })
  poner(2162, 1477, 7, 15127); poner(2172, 1477, 7, 15127); LUCES.push([2162, 1477, 7], [2172, 1477, 7])
}
{ // Guardia Libre (Olgar), herrería de hueso (Hurk), mojón de los Cartógrafos (Tarka)
  lamparaN(2188, H.guardia.y0); lamparaN(2191, H.guardia.y0); poner(2192, 1474, 7, 2523)
  lamparaN(2168, H.herreria.y0); lamparaN(2174, H.herreria.y0); poner(2167, 1516, 7, 2742); poner(2175, 1516, 7, 2525)
  lamparaN(2210, H.mojon.y0); lamparaN(2214, H.mojon.y0); poner(2209, 1520, 7, 2523); poner(2215, 1520, 7, 3687)
  poner(2171, H.herreria.y0, 7, 2597, { text: 'Herreria de hueso de Hurk. Armas de chitina y hueso, reparaciones. Se compra piedra palida y chitina.' })
}
for (const [r] of H.casitas) { poner(r.x0 + 1, r.y0 + 1, 7, 2518); poner(r.x0 + 1, r.y0 + 2, 7, 2516); poner(r.x1 - 1, r.y1 - 1, 7, 2523); lamparaN(r.x0 + 3, r.y0) }
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 5484], 0.36)
{ // la trastienda de Zula: lo que el mobiliario dejó suelto detrás de la barra se ocupa con leña (I3)
  const pasa = (x: number, y: number) => y >= 1474 && y <= 1478 && x >= 2135 && x <= 2151 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Zula[0], NPC.Zula[1])]); const c: [number, number][] = [[NPC.Zula[0], NPC.Zula[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  let i = 0
  for (let y = 1474; y <= 1478; y++) for (let x = 2135; x <= 2151; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, [2742, 2520, 2525][i++ % 3])
}
{ // la sala de Narga, detrás del mostrador: lo suelto se ocupa con estantes de nombres
  const pasa = (x: number, y: number) => y >= 1476 && y <= 1481 && x >= 2161 && x <= 2173 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Narga[0], NPC.Narga[1])]); const c: [number, number][] = [[NPC.Narga[0], NPC.Narga[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  let i = 0
  for (let y = 1476; y <= 1481; y++) for (let x = 2161; x <= 2173; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, [2525, 3687, 3686][i++ % 3])
}
{ // la trastienda de Mogra, igual
  const pasa = (x: number, y: number) => y >= 1478 && y <= 1481 && x >= 2197 && x <= 2207 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Mogra[0], NPC.Mogra[1])]); const c: [number, number][] = [[NPC.Mogra[0], NPC.Mogra[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  for (let y = 1478; y <= 1481; y++) for (let x = 2197; x <= 2207; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, 3686)
}
amueblar(H.botica, H.puertaBotica, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(H.nombres, H.puertaNombres, [2523, 2525, 3687, 3686, 9164, 2521, 2742], 0.3)
// plaza de las Candelas: hoguera, atril de encargos (Lua: tablón «candela»), el Tablón de los Nombres y las candelas (setas faroles)
{
  poner(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1998); LUCES.push([HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7]); reservar(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  cartel(TABLON_NOMBRES[0], TABLON_NOMBRES[1], 'Tablon de los Nombres. Los Libres clavan aqui cada nombre que recuperan de las Bovedas, para que su dueno lo encuentre.'); reservar(TABLON_NOMBRES[0], TABLON_NOMBRES[1], 7, 1)
  let nc = 0   // candelas: setas faroles azules y ámbar alternas (C11, cada 6-10 casillas)
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || calles.has(k2(x, y))) return; poner(x, y, 7, nc++ % 2 ? 15127 : 15128); LUCES.push([x, y, 7]); reservar(x, y) }
  for (const x of [2132, 2140, 2148, 2156, 2164, 2174, 2190, 2198, 2206, 2214]) { farola(x, 1489); farola(x, 1505) }
  for (const y of [1469, 1477, 1485, 1513, 1521, 1529]) { farola(2179, y); farola(2183, y) }
  farola(2175, 1493); farola(2188, 1501)
  cartel(2129, 1488, 'Bienvenido a Candela Baja, pueblo de los Libres de Hondahierro. Posada La Ultima Seta al norte. Niveles 60 a 70.')
  cartel(2183, 1464, 'Candela Baja, pasarela norte. Al norte, el Bosque de Setas Altas y el Faro de Levante. Al nordeste, el Crater del Archivo.')
  cartel(2183, 1536, 'Candela Baja, escalera sur. Al sur, la Llanura del Moho y la boca de la Sima del Eco.')
  cartel(2224, 1501, 'Candela Baja, puerta este. Al este, la Cantera de las Tallas. Lo que se mide, se debe.')
  for (const p of [[2129, 1488], [2183, 1464], [2183, 1536], [2224, 1501]]) reservar(p[0], p[1], 7, 0)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// setas titánicas (copa en los pisos 6 y 5): el doodad «titanic mushroom (standing)» ocupa 3 × 3 desde (x, y)
const setaTitanica = (x: number, y: number, ok: (a: number, b: number) => boolean, lista: P[], marca = 'seta') => {
  const pie = celdas(rect(x - 1, y - 1, x + 3, y + 3))
  if (!pie.every(([a, b]) => tierra.has(k2(a, b)) && pisaP(k2(a, b)) && !reservado.has(k3(a, b, 7)) && soloSuelo(a, b) && ok(a, b))) return false
  for (const [a, b] of celdas(rect(x, y, x + 2, y + 2))) for (const z of [6, 5]) if (T(a, b, z)) return false
  mut.paintDoodad(x, y, 7, db('titanic mushroom (standing)')); lista.push([x, y, 7])
  for (const [a, b] of celdas(rect(x, y, x + 2, y + 2))) { reservar(a, b, 7, 1); plano7.set(k2(a, b), marca) }
  return true
}
// setas del pueblo: Candela Baja vive bajo setas viejas (fuera de calles y casas)
const SETAS_PUEBLO: P[] = []
for (const [x, y] of [[2155, 1466], [2131, 1495], [2159, 1495], [2193, 1494], [2211, 1495], [2201, 1526], [2159, 1524], [2135, 1524], [2217, 1474]] as [number, number][])
  setaTitanica(x, y, (a, b) => !calles.has(k2(a, b)) && !edificios.some(r => dentroR(r, a, b, 1)), SETAS_PUEBLO)
suma('setas_pueblo', SETAS_PUEBLO.length)
// 2.2 Fondeadero de Esporas: poste de La Perseverante (Lua: actionid 45381) y amarres
{
  poner(POSTE_FOND[0], POSTE_FOND[1], 7, 2012, { text: 'Fondeadero de Esporas. La Perseverante vuelve al Muelle del Faro de Vigilia (50 monedas). Usa el poste.', actionId: 45381 })
  for (const [x, y, id] of [[EMB_X0 + 1, EMB_Y[0] - 1, 2745], [EMB_X0 - 1, EMB_Y[2] + 1, 2523]] as P[]) if (T(x, y, 7)) poner(x, y, 7, id)
  reservar(LLEGADA_FOND[0], LLEGADA_FOND[1], 7, 1); reservar(POSTE_FOND[0], POSTE_FOND[1], 7, 1)
}
// el primer tramo de tierra del Fondeadero: cartel de bienvenida (§3.1)
let CARTEL_FOND: [number, number] | null = null
for (let x = EMB_X0 + 3; x <= 2110 && !CARTEL_FOND; x++) if (tierra.has(k2(x, EMB_Y[0] - 1)) && soloSuelo(x, EMB_Y[0] - 1) && pisaP(k2(x, EMB_Y[0] - 1))) CARTEL_FOND = [x, EMB_Y[0] - 1]
if (!CARTEL_FOND) throw new Error('sin sitio para el cartel del Fondeadero')
cartel(CARTEL_FOND[0], CARTEL_FOND[1], 'Bovedas de Micelio. Pasen con luz. Candela Baja, pueblo de los Libres de Hondahierro, al este por el camino. Niveles 60 a 70.')
reservar(CARTEL_FOND[0], CARTEL_FOND[1], 7, 0)
// 2.3 Muelle del Faro de Vigilia: espigón corto de tablones al este del islote del Último Faro (Lua: actionid 45380)
let MUELLE_FARO: { y: number[]; x0: number; x1: number; poste: P; llegada: P } | null = null
{
  const t7 = (x: number, y: number) => T(x, y, 7)
  const tierraV = (x: number, y: number) => { const t = t7(x, y); return !!t && t.items.some((i: any) => flags(i.id).bank) && brochaDe(x, y) !== 'sea' && !t.items.some((i: any) => flags(i.id).unpass && !esBorde(i.id)) }
  const marV = (x: number, y: number) => { const t = t7(x, y); if (!t) return true; const g = t.items[0]; return !!g && (brochaDe(x, y) === 'sea' || (!!flags(g.id).unpass && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)))) }
  for (const y of [1473, 1472, 1474, 1471, 1475, 1470]) {
    if (MUELLE_FARO) break
    let x0 = -1
    for (let x = 1625; x >= 1600; x--) if (tierraV(x, y) && tierraV(x, y - 1) && tierraV(x, y + 1)) { x0 = x; break }
    if (x0 < 0) continue
    const x1 = x0 + 9
    let ok = true
    for (let x = x0 + 1; x <= x1 + 1 && ok; x++) for (const yy of [y - 1, y, y + 1]) if (!marV(x, yy)) ok = false
    if (ok) MUELLE_FARO = { y: [y - 1, y, y + 1], x0: x0 + 1, x1, poste: [x1, y, 7], llegada: [x1 - 2, y, 7] }
  }
  if (!MUELLE_FARO) throw new Error('sin sitio para el Muelle del Faro junto al islote del Último Faro')
  for (const y of MUELLE_FARO.y) for (let x = MUELLE_FARO.x0; x <= MUELLE_FARO.x1; x++) suelo(x, y, 7, 'wooden floor')
  mut.borderizeSelection(tocadas)
  // la orilla de roca del islote que queda entre el espigón y la tierra no se pisa: fuera
  for (const y of MUELLE_FARO.y) for (let x = MUELLE_FARO.x0 - 1; x <= MUELLE_FARO.x1; x++) { const t = t7(x, y); if (t) t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)) }
  poner(MUELLE_FARO.poste[0], MUELLE_FARO.poste[1], 7, 2012, { text: 'Muelle del Faro. La Perseverante, de la capitana Hesper, al este: Bovedas de Micelio (80 monedas). Zarpa cuando Hesper abre el siguiente rumbo.', actionId: 45380 })
  poner(MUELLE_FARO.x0, MUELLE_FARO.y[0], 7, 2745)
  suma('muelle_faro', MUELLE_FARO.y.length * (MUELLE_FARO.x1 - MUELLE_FARO.x0 + 1))
}
// 2.4 Setas Tasadoras (Lua: actionid 45382; micelio/recargo.lua las nombra y guarda sus Tasados)
const SETAS: { zona: string; pos: P }[] = []
const libreJunto = (x0: number, y0: number, r = 6) => {
  for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const x = x0 + dx, y = y0 + dy, k = k2(x, y)
    if (!tierra.has(k) || !pisaP(k) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k) || calles.has(k)) continue
    if (!N8.every(([a, b]) => pisaP(k2(x + a, y + b)) && !reservado.has(k3(x + a, y + b, 7)))) continue
    return [x, y] as [number, number]
  }
  throw new Error(`sin sitio libre junto a (${x0},${y0})`)
}
for (const sd of SETAS_DEF) {
  const [x, y] = libreJunto(sd.p[0], sd.p[1])
  for (const [a, b] of N8) quitarDeco(x + a, y + b)
  poner(x, y, 7, 3908, { actionId: 45382 }); LUCES.push([x, y, 7]); SETAS.push({ zona: sd.zona, pos: [x, y, 7] }); reservar(x, y, 7, 2)
}
cartel(SETAS[0].pos[0] - 2, SETAS[0].pos[1] - 2, 'Seta Tasadora de ensenanza. Usala y quedas Tasado 10 minutos: recibes mas dano y sacas mas botin, y vienen los Cobradores. Otro puede absolverte con un Pagare. Lo que se mide, se debe.')
reservar(SETAS[0].pos[0] - 2, SETAS[0].pos[1] - 2, 7, 0)
// 2.5 El Faro de Levante (§3.2): ruina de torre redonda en el cabo noroeste; la linterna caída, el marco de la lente, la
// lámpara apagada del farero (T8), su cuaderno (T8) y la placa de cadencia (faros/faros.lua, actionid 45390)
const FAROP: Record<string, P> = {}
{
  const [fx, fy] = FARO
  for (let dy = -6; dy <= 6; dy++) for (let dx = -6; dx <= 6; dx++) { const x = fx + dx, y = fy + dy, k = k2(x, y); if (!tierra.has(k)) continue; const d = Math.hypot(dx, dy); if (d <= 3.6) { suelo(x, y, 7, 'stone floor'); plano7.set(k, 'faro') } else if (d <= 6 && plano7.get(k) === 'mountain') { suelo(x, y, 7, 'white gravel'); plano7.set(k, 'white gravel'); roca.delete(k) } quitarDeco(x, y); reservar(x, y) }
  mut.borderizeSelection(tocadas)
  // el muro redondo de la torre, roto: hueco al sur (la puerta caída) y otro al este
  // (dos pasadas: la segunda vuelve a elegir cada pieza con todos sus vecinos ya puestos, como validar_orientacion espera)
  const muroFaro: [number, number][] = [], escombro: [number, number][] = []
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const d = Math.hypot(dx, dy); if (d > 3.6 && d <= 4.4 && !(dy >= 3 && Math.abs(dx) <= 1) && !(dx >= 3 && dy === 0) && T(fx + dx, fy + dy, 7)) (ruido(fx + dx, fy + dy, 2, 81) > 0.25 ? muroFaro : escombro).push([fx + dx, fy + dy]) }
  for (let pasada = 0; pasada < 2; pasada++) for (const [x, y] of muroFaro) { if (pasada) { const t = T(x, y, 7)!; t.items = t.items.filter((i: any) => !reg.isWallItem(i.id)) } pared(x, y, 7, 'stone wall') }
  // los extremos de cada tramo (un solo vecino) toman la pieza recta, no el poste (como pulir_orientaciones.mts)
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
  for (const [x, y] of escombro) poner(x, y, 7, elegir([1852, 5618]))
  FAROP.marco = [fx, fy, 7]; FAROP.lampara = [fx - 2, fy - 1, 7]; FAROP.cuaderno = [fx + 2, fy - 1, 7]; FAROP.placa = [fx, fy - 2, 7]
  poner(fx, fy, 7, 20245)                                           // el marco de la lente, en el suelo
  poner(FAROP.lampara[0], FAROP.lampara[1], 7, 3263)                // la lámpara apagada (el sello de la balanza en la base)
  poner(FAROP.cuaderno[0], FAROP.cuaderno[1], 7, 31520)             // el cuaderno del farero, en su atril de piedra
  poner(FAROP.placa[0], FAROP.placa[1], 7, 31518, { actionId: 45390 })   // la placa de cadencia
  for (const [dx, dy] of [[6, 2], [5, 4], [-5, 3], [7, -1]]) if (T(fx + dx, fy + dy, 7) && soloSuelo(fx + dx, fy + dy)) poner(fx + dx, fy + dy, 7, elegir([1852, 5618, 3263]))   // la linterna caída, en trozos
  cartel(fx + 1, fy + 5, 'Faro de Levante. Se apago la Noche de las Cenizas. Cadencia: dos, uno y uno. En la base de la lampara, una balanza grabada.')
  reservar(fx + 1, fy + 5, 7, 0)
}
// 2.6 El Cráter del Archivo: la Gran Cúpula (setas titánicas) y la Puerta del Archivo
const CUPULA_P: P[] = []
for (const [dx, dy] of [[0, 0], [-5, 2], [5, 2], [-2, -5], [3, -5], [0, 6]]) setaTitanica(CUPULA[0] + dx, CUPULA[1] + dy, (a, b) => zona.get(k2(a, b)) === 'crater', CUPULA_P, 'cupula')
suma('cupula', CUPULA_P.length)
if (CUPULA_P.length < 3) throw new Error(`la Gran Cúpula solo tiene ${CUPULA_P.length} setas`)
{
  const [px, py] = PORTAL_ARCHIVO
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const x = px + dx, y = py + dy; if (pisaP(k2(x, y))) { quitarDeco(x, y); suelo(x, y, 7, Math.hypot(dx, dy) <= 1.5 ? 'stone floor' : 'mushroom sponge'); reservar(x, y) } }
  mut.borderizeSelection(tocadas)
  for (const [dx, dy] of [[-2, -1], [2, -1]]) poner(px + dx, py + dy, 7, 15127)   // dos setas faroles azules a los lados
  LUCES.push([px - 2, py - 1, 7], [px + 2, py - 1, 7])
  cartel(px + 3, py + 2, 'La Puerta del Archivo. El Archivo de los Nombres, mazmorra de grupo, niveles 66 a 70. Aqui se guarda lo que se vendio.')
  reservar(px + 3, py + 2, 7, 0)
}
// 2.7 Campamentos: cazadores libres (Llanura), cautivos (Cantera); el Cobrador Mayor; la boca de la Sima
{
  for (const c of [CAMPO_CAZADORES, CAMPO_CAUTIVOS]) {
    for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) { const k = k2(c.cx + dx, c.cy + dy); if (plano7.get(k) === 'mountain' && tierra.has(k)) { suelo(c.cx + dx, c.cy + dy, 7, 'dirt'); plano7.set(k, 'dirt'); roca.delete(k) } }
  }
  mut.borderizeSelection(tocadas)
  const c = CAMPO_CAZADORES
  mut.paintDoodad(c.cx - 3, c.cy - 3, 7, db('gray striped tent')); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
  for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 2742]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  cartel(c.cx + 5, c.cy - 3, 'Campamento de cazadores libres. Al este, la boca de la Sima del Eco. Quien caza aqui no paga a nadie.'); reservar(c.cx + 5, c.cy - 3, 7, 0)
  const q = CAMPO_CAUTIVOS
  mut.paintDoodad(q.cx - 3, q.cy - 3, 7, db('gray striped tent')); poner(q.cx + 1, q.cy + 1, 7, 1998); LUCES.push([q.cx + 1, q.cy + 1, 7])
  cartel(q.cx + 5, q.cy - 3, 'Campamento de los cautivos. Aqui se tallaban las piedras de la Cantera. Algunos grilletes siguen cerrados.'); reservar(q.cx + 5, q.cy - 3, 7, 0)
  reservar(COBRADOR_MAYOR[0], COBRADOR_MAYOR[1], 7, 3)
}
// 2.8 Setas titánicas del Bosque de Setas Altas (copa en los pisos 6 y 5): rejilla con salto, nunca sobre un camino
const TITANICAS: P[] = []
for (let y = 1272; y <= 1500; y += 15) for (let x = 2090; x <= 2540; x += 17) {
  const cx = x + Math.floor(Math.random() * 9) - 4, cy = y + Math.floor(Math.random() * 9) - 4
  if (Math.hypot(cx - FARO[0], cy - FARO[1]) < 12) continue
  setaTitanica(cx, cy, (a, b) => zona.get(k2(a, b)) === 'bosque' && !caminos7.has(k2(a, b)) && !seco.has(k2(a, b)) && (aguaD.get(k2(a, b)) ?? 99) > 4, TITANICAS, 'titanica')
}
suma('setas_titanicas', TITANICAS.length)

// 2.9 Sima del Eco (pisos 8-12)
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
// el Lago Negro (piso 11, agua negra que no se pisa; puentes de hongo alrededor) y el Pozo de Nombres (piso 12, donde bajan
// todas las vetas: no se pisa y alumbra)
const lago = new Set<string>(), pozo = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) lago.add(k2(LAGO[0] + dx, LAGO[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) pozo.add(k2(POZO_C[0] + dx, POZO_C[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if (z === 11 && lago.has(k)) { suelo(x, y, z, 'dark swamp'); continue }
  if (z === 12 && pozo.has(k)) { sueloId(x, y, z, elegir([4691, 4692, 4693])); continue }
  suelo(x, y, z, ruido(x, y, 4, 80 + z) > 0.7 ? 'mold floor' : z >= 10 && ruido(x, y, 3, 90 + z) > 0.78 ? 'mushroom sponge' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? lago.size : z === 12 ? pozo.size : 0))
{ // boca: agujero con escalera de caracol de hongo (15146 baja; 15147-15150 alrededor) y escala debajo; cartel
  const [x, y] = BOCA
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const k = k2(x + dx, y + dy); if (plano7.get(k) === 'mountain') { suelo(x + dx, y + dy, 7, 'dirt'); plano7.set(k, 'dirt'); roca.delete(k) } quitarDeco(x + dx, y + dy) }
  mut.borderizeSelection(tocadas)
  sueloId(x, y, 7, 15146)
  for (const [dx, dy, id] of [[0, -1, 15148], [-1, 0, 15150], [1, 0, 15149], [0, 1, 15147]]) poner(x + dx, y + dy, 7, id)
  poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
  cartel(x - 3, y + 2, 'Sima del Eco. Cinco pisos de micelio que repiten voces. Se sale por la escala o por la cuerda del Lago Negro, a la Cantera.')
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
reservar(LAGO[0], LAGO[1], 11, 7); reservar(POZO_C[0], POZO_C[1], 12, 4); reservar(CUERPO[0], CUERPO[1], 12, 2)
// la Sala de los Susurros (piso 10): camastros, hoguera, cofre (K3): el campamento de la cueva
{
  const [cx, cy] = SUSURROS_C
  for (const [dx, dy, id] of [[-5, 2, 2516], [-5, 3, 2518], [-5, -2, 2516], [-5, -1, 2518], [5, 2, 2516], [5, 3, 2518], [4, -4, 2742], [3, -5, 2472]] as [number, number, number][]) if (cueva[10].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 10, id)
  poner(cx, cy + 1, 10, 1998); LUCES.push([cx, cy + 1, 10])
  for (const [dx, dy] of [[3, 3], [-3, -4]]) { poner(cx + dx, cy + dy, 10, 2110); LUCES.push([cx + dx, cy + dy, 10]) }
  reservar(cx, cy + 1, 10, 1)
}
// setas faroles (luz azul y ámbar, K7 2-4 por 100): una por sala en todos los pisos
for (const z of CZ) for (const s of CUEVA[z].salas) for (const [ox, oy] of [[2, -2], [-2, 2]]) { const x = s.c[0] + ox, y = s.c[1] + oy; if (cueva[z].has(k2(x, y)) && !(z === 11 && lago.has(k2(x, y))) && !(z === 12 && pozo.has(k2(x, y))) && soloSuelo(x, y, z) && !reservado.has(k3(x, y, z))) { poner(x, y, z, z % 2 ? 15127 : 15128); LUCES.push([x, y, z]); reservar(x, y, z, 1) } }
// decoración de la Sima (0,15-0,3 por casilla): setas, esporas, piedras, huesos; sin raíces (eso es de la región 6)
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && lago.has(k)) || (z === 12 && pozo.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.05) { poner(x, y, z, elegir([3903, 3904, 3905, 15130, 15131, 15133, 15134, 15136])); suma('setas_cueva') }
  else if (r < 0.11) { poner(x, y, z, elegir([15121, 15122, 15123, 3918, 3919])); suma('setas_pequenas_cueva') }
  else if (r < 0.15) { poner(x, y, z, elegir([15705, 15706, 15707, 15708])); suma('esporas_cueva') }
  else if (r < 0.165) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.175) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_cueva') }
  else if (z >= 10 && r < 0.2) { poner(x, y, z, elegir([3910, 3911, 9870])); suma('mohos_cueva') }
}

// ══ 3. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const NO_SUELTO = ['edificio', 'seta', 'titanica', 'cupula', 'faro', 'embarcadero']
const sueloLibre7 = (k: string) => tierra.has(k) && !roca.has(k) && !embarcadero.has(k) && !NO_SUELTO.includes(plano7.get(k) ?? '') && pisaP(k)
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  return sueloLibre7(k) && !caminos7.has(k) && !calles.has(k) && (!dentroR(PUEBLO, x, y, 0) || !edificios.some(r => dentroR(r, x, y, 1)))
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !dentroR(PUEBLO, x, y, 1) && !junto(x, y, 1, (a, b) => caminos7.has(k2(a, b)) || calles.has(k2(a, b)) || reservado.has(k3(a, b, z)) || bocaCrater.has(k2(a, b)))
const noPlantar = new Set<string>()
for (const c of [CAMPO_CAZADORES, CAMPO_CAUTIVOS, { cx: COBRADOR_MAYOR[0], cy: COBRADOR_MAYOR[1], r: 4 }]) for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) noPlantar.add(k2(c.cx + dx, c.cy + dy))
for (const k of [...tierra]) {
  const [x, y] = de(k)
  if (noPlantar.has(k) || !libreZ(x, y, 7)) continue
  const id = decoBioma(biomaDe(k), x, y, ctx(k, bloqueable(x, y, 7)), Math.random(), plano7.get(k)!)
  if (id && objetos.has(id)) { poner(x, y, 7, id); suma('deco_z7'); if (flags(id).light) LUCES.push([x, y, 7]) }
}
// Despejar: si la vegetación dejó encerrado algo del piso 7, se quita la deco que bloquea junto a ello
{
  const pisa7 = (x: number, y: number) => { const t = T(x, y, 7); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
  for (let vuelta = 0; vuelta < 6; vuelta++) {
    const vis = new Set<string>([ORIGEN7]); const cola: [number, number][] = [de(ORIGEN7)]
    while (cola.length) { const [x, y] = cola.pop()!; for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!vis.has(v) && tierra.has(v) && pisa7(x + dx, y + dy)) { vis.add(v); cola.push([x + dx, y + dy]) } } }
    let quitadas = 0
    for (const k of tierra) {
      const [x, y] = de(k); if (vis.has(k) || !pisa7(x, y)) continue
      for (const [dx, dy] of N4) {
        const v = k2(x + dx, y + dy), t = T(x + dx, y + dy, 7)
        if (!t || !tierra.has(v) || !sueloLibre7(v) || reservado.has(k3(x + dx, y + dy, 7)) || dentroR(PUEBLO, x + dx, y + dy, 1)) continue
        if (!t.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass)) continue
        const antes = t.items.length
        t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id) || !flags(i.id).unpass || reg.isWallItem(i.id) || tipoItem.get(i.id) === 'door')
        quitadas += antes - t.items.length
      }
    }
    suma('deco_quitada_para_despejar', quitadas)
    if (!quitadas) break
  }
}
// Nodos de «recoger» (misiones/datos_micelio.lua los lee de micelio/plano.lua)
const NODOS: Record<string, { item: number; verbo: string; nombre?: string; pos: P[] }> = {}
function nodos(clave: string, item: number, verbo: string, n: number, zonaOk: (x: number, y: number) => boolean, z = 7, sep = 6, conjunto?: Iterable<string>, nombre?: string) {
  if (!flags(item).unmove) throw new Error(`nodo ${clave}: ${item} se puede mover`)
  const lista: P[] = []
  const cand = [...(conjunto ?? tierra)].map(de).filter(([x, y]) => zonaOk(x, y))
  for (let i = cand.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [cand[i], cand[j]] = [cand[j], cand[i]] }
  for (const [x, y] of cand) {
    if (lista.length >= n) break
    const t = T(x, y, z)
    if (!t || !t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) || reservado.has(k3(x, y, z))) continue
    if (z === 7 && (calles.has(k2(x, y)) || !sueloLibre7(k2(x, y)) || caminos7.has(k2(x, y)))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass) && !v.items.some((i: any) => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = NODOS[clave] ? { ...NODOS[clave], pos: [...NODOS[clave].pos, ...lista] } : { item, verbo, nombre, pos: lista }
}
const zn = (n: string) => (x: number, y: number) => zona.get(k2(x, y)) === n
const lejosPueblo = (x: number, y: number) => !dentroR(PUEBLO, x, y, 12)
const cerca = (c: { cx: number; cy: number }, r: number) => (x: number, y: number) => Math.hypot(x - c.cx, y - c.cy) <= r
nodos('hongo_farol', 15128, 'Cortando un hongo farol', 7, (x, y) => zn('bosque')(x, y) && lejosPueblo(x, y), 7, 8, undefined, 'hongo farol')
nodos('hongo_farol', 15128, 'Cortando un hongo farol', 5, (x, y) => zn('llanura')(x, y) && lejosPueblo(x, y), 7, 8, undefined, 'hongo farol')
nodos('muestra_micelio', 15705, 'Tomando una muestra de micelio', 5, (x, y) => zn('llanura')(x, y) && lejosPueblo(x, y), 7, 8, undefined, 'micelio vivo')
nodos('muestra_micelio', 15705, 'Tomando una muestra de micelio', 4, () => true, 8, 6, cueva[8], 'micelio vivo')
nodos('grillete', 5480, 'Abriendo el grillete', 8, (x, y) => (zn('fondeadero')(x, y) || zn('llanura')(x, y)) && lejosPueblo(x, y), 7, 10, undefined, 'grillete')
nodos('cautivo', 5481, 'Soltando a los cautivos', 4, cerca(CAMPO_CAUTIVOS, 14), 7, 4, undefined, 'grilletes de los cautivos')
nodos('seta_tinte', 15125, 'Cortando una seta de tinte', 10, (x, y) => zn('llanura')(x, y) && lejosPueblo(x, y), 7, 8, undefined, 'seta de tinte')
nodos('molde_talla', 21425, 'Copiando el molde de talla', 10, zn('cantera'), 7, 8, undefined, 'molde de talla')
nodos('libro_cuentas', 9169, 'Leyendo el libro de cuentas', 5, zn('cantera'), 7, 10, undefined, 'arcón de cuentas')
nodos('pagina_madre', 1012, 'Recogiendo una página de nombres', 2, () => true, 8, 8, cueva[8], 'página de nombres')
nodos('pagina_nombres', 1012, 'Recogiendo una página de nombres', 2, () => true, 10, 8, cueva[10], 'página de nombres')
nodos('pagina_nombres', 1012, 'Recogiendo una página de nombres', 2, () => true, 11, 6, [...cueva[11]].filter(k => !lago.has(k)), 'página de nombres')
nodos('pagina_nombres', 1012, 'Recogiendo una página de nombres', 1, () => true, 12, 4, [...cueva[12]].filter(k => !pozo.has(k)), 'página de nombres')
nodos('hongo_sima', 15128, 'Cortando un hongo de la Sima', 7, () => true, 10, 5, cueva[10], 'hongo de la Sima')
nodos('tablilla_raiz', 31519, 'Leyendo la tablilla', 1, cerca(CAMPO_CAUTIVOS, 12), 7, 4, undefined, 'tablilla de Fresno')
// los del Faro de Levante (T8) están puestos a mano en la ruina
NODOS.lampara_levante = { item: 3263, verbo: 'Mirando la base de la lámpara', nombre: 'lámpara apagada del farero', pos: [FAROP.lampara] }
NODOS.cuaderno_levante = { item: 31520, verbo: 'Tomando el cuaderno del farero', nombre: 'cuaderno del farero', pos: [FAROP.cuaderno] }

// los bordes de un suelo de tablón o losa sobre otro (calle ↔ Fondeadero) salen como pieza que no se pisa: fuera
{
  let n = 0
  for (const k of [...calles, ...embarcadero, ...caminos7]) {
    const [x, y] = de(k); const t = T(x, y, 7); if (!t) continue
    const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass))
    n += antes - t.items.length
  }
  suma('orillas_duras_quitadas', n)
}

// ══ 4. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 100, name: 'Bovedas de Micelio' }, { id: 101, name: 'Candela Baja' }, { id: 102, name: 'Fondeadero de Esporas' }, { id: 103, name: 'Llanura del Moho' },
  { id: 104, name: 'Bosque de Setas Altas' }, { id: 105, name: 'Cantera de las Tallas' }, { id: 106, name: 'Crater del Archivo' }, { id: 107, name: 'Sima del Eco' },
  { id: 108, name: 'Muelle del Faro' },
]
const ZID: Record<string, number> = { pueblo: 101, fondeadero: 102, llanura: 103, bosque: 104, cantera: 105, crater: 106 }
for (const k of tierra) { const [x, y] = de(k); if (pisaP(k) || ['edificio', 'seta', 'titanica', 'cupula', 'faro'].includes(plano7.get(k) ?? '')) mut.addTileZone(x, y, 7, ZID[zona.get(k)!] ?? 100) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 107) }
for (const k of embarcadero) { const [x, y] = de(k); mut.addTileZone(x, y, 7, 102) }
for (const y of MUELLE_FARO!.y) for (let x = MUELLE_FARO!.x0; x <= MUELLE_FARO!.x1; x++) mut.addTileZone(x, y, 7, 108)
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) { if (zx.some((e: any) => e.id === z.id && e.name !== z.name)) throw new Error(`zona ${z.id} ya existe con otro nombre`); if (!zx.some((e: any) => e.id === z.id)) zx.push(z) }

// ══ 5. BFS 3D desde el templo (el barco cuenta como un paso: Muelle del Faro ↔ Fondeadero) ══════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const LLEGADA_FARO = MUELLE_FARO!.llegada, POSTE_FARO = MUELLE_FARO!.poste
extras.set(k3(...LLEGADA_FARO), [...(extras.get(k3(...LLEGADA_FARO)) ?? []), LLEGADA_FOND])
extras.set(k3(...LLEGADA_FOND), [...(extras.get(k3(...LLEGADA_FOND)) ?? []), LLEGADA_FARO])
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
  if (z === 7 && (dentroR(PUEBLO, x, y, 8) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || !sueloLibre7(k2(x, y)) || !dentroR(CAJA, x, y))) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 6], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_ARCHIVO[0], PORTAL_ARCHIVO[1], 9], [FARO[0], FARO[1], 9],
  [COBRADOR_MAYOR[0], COBRADOR_MAYOR[1], 6], [LLEGADA_FOND[0], LLEGADA_FOND[1], 16], [CAMPO_CAZADORES.cx, CAMPO_CAZADORES.cy, 7], [CAMPO_CAUTIVOS.cx, CAMPO_CAUTIVOS.cy, 6]]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || SETAS.some(p => Math.hypot(jx - p.pos[0], jy - p.pos[1]) < 4)) continue
    if (caminos7.has(k2(jx, jy))) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Fondeadero de Esporas (60-62)
rejilla(26, 7, zn('fondeadero'), () => pick([['Seta Ambulante', 0.35], ['Escarabajo Micobionte', 0.3], ['Olisqueador', 0.2], ['Cobrador Menor', 0.15]]), () => 2)
// Llanura del Moho (61-64)
rejilla(31, 7, zn('llanura'), () => pick([['Seta Ambulante', 0.25], ['Hongo Hediondo', 0.3], ['Fantasma de Moho', 0.3], ['Cobrador Menor', 0.15]]), () => 2)
// Bosque de Setas Altas (63-66)
rejilla(31, 7, zn('bosque'), () => pick([['Hongo Hediondo', 0.3], ['Fungosaurio', 0.35], ['Ojo de Eco', 0.35]]), () => 2)
// Cantera de las Tallas (65-68)
rejilla(26, 7, zn('cantera'), () => pick([['Escultor Sordo', 0.4], ['Cobrador Menor', 0.25], ['Fantasma de Moho', 0.35]]), () => 2)
// Cráter del Archivo (68-70)
rejilla(20, 7, zn('crater'), () => pick([['Ojo de Eco', 0.5], ['Escultor Sordo', 0.5]]), () => 2)
// Sima del Eco: densidad por piso 4 · 5 · 5,5 · 5,5 · ≤ 12 en el Pozo (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Seta Ambulante', 'Escarabajo Micobionte', 'Seta Ambulante'], 9: ['Hongo Hediondo', 'Olisqueador', 'Hongo Hediondo'], 10: ['Fantasma de Moho', 'Ojo de Eco', 'Fantasma de Moho'], 11: ['Fungosaurio', 'Ojo de Eco', 'Fungosaurio'], 12: ['Escultor Sordo', 'Ojo de Eco', 'Escultor Sordo'] }
const DENS: Record<number, number> = { 8: 4, 9: 5, 10: 5.5, 11: 5.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'Sala de los Susurros') return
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
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('portal del Archivo', PORTAL_ARCHIVO); debe('Tablón de los Nombres', TABLON_NOMBRES, true)
debe('poste del Fondeadero', POSTE_FOND, true); debe('llegada al Fondeadero', LLEGADA_FOND); debe('poste del Muelle del Faro', POSTE_FARO, true); debe('llegada al Muelle del Faro', LLEGADA_FARO)
debe('Cobrador Mayor', COBRADOR_MAYOR); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de la Sima', [BOCA[0], BOCA[1] + 1, 7]); debe('Cuerpo Fructífero', CUERPO)
for (const p of SETAS) debe(`Seta Tasadora ${p.pos}`, p.pos, true)
for (const [n, p] of Object.entries(FAROP)) debe(`Faro de Levante: ${n}`, p, true)
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`sima z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === LAGO ? 8 : s.c === POZO_C ? 5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (const [n, m] of Object.entries(MOJONES)) debe(`mojón ${n}`, [m[0], m[1], 7], true)
// sin barco no se llega: la isla solo se alcanza por La Perseverante («solo en barco»)
{
  const e1 = extras.get(k3(...LLEGADA_FARO)), e2 = extras.get(k3(...LLEGADA_FOND)); extras.delete(k3(...LLEGADA_FARO)); extras.delete(k3(...LLEGADA_FOND))
  const sinBarco = bfs(TEMPLO); if (e1) extras.set(k3(...LLEGADA_FARO), e1); if (e2) extras.set(k3(...LLEGADA_FOND), e2)
  if ([...tierra].some(k => { const [x, y] = de(k); return sinBarco.has(k3(x, y, 7)) })) fallos.push('se llega a la isla sin el barco')
}
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Seta Ambulante': 14, 'Escarabajo Micobionte': 10, 'Cobrador Menor': 12, 'Fantasma de Moho': 12, 'Escultor Sordo': 10, 'Ojo de Eco': 14,
  'Fungosaurio': 8, 'Hongo Hediondo': 10, 'Olisqueador': 8 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
const medidas = {
  muelle_faro: pasosA(LLEGADA_FARO), fondeadero: pasosA(LLEGADA_FOND), plaza: pasosA([2181, 1497, 7], true), posada: cerca2(NPC.Zula), tablon: pasosA(TABLON, true),
  caza_fondeadero: pasosA([2100, 1560, 7], true), bosque: pasosA([2300, 1360, 7], true), llanura: pasosA([2300, 1620, 7], true), cantera: pasosA([2480, 1480, 7], true),
  crater: pasosA([2405, 1345, 7], true), faro_levante: pasosA([FARO[0], FARO[1] + 2, 7], true), boca_sima: pasosA([BOCA[0], BOCA[1] + 1, 7]),
  sima_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), sima_z10: pasosA([SUSURROS_C[0], SUSURROS_C[1] - 3, 10], true),
  sima_z11: pasosA([LAGO[0], LAGO[1] + 8, 11], true), sima_z12: pasosA([POZO_C[0], POZO_C[1] + 5, 12], true),
  archivo: pasosA(PORTAL_ARCHIVO), cobrador_mayor: pasosA(COBRADOR_MAYOR),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`Muelle del Faro ${JSON.stringify(MUELLE_FARO)}; setas ${SETAS.map(s => s.pos.join(',')).join(' · ')}; cúpula ${CUPULA_P.length}; titánicas ${TITANICAS.length}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [MICELIO]: Bovedas de Micelio, region 60-70 al este (tools/map-editor/scripts/construir_micelio.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-MICELIO-${f}`))
  console.log(`respaldo: ${resp}/${marca}-MICELIO-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('cb-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'cb-posada', nombre: 'Candela Baja: posada La Última Seta (Zula)', tipo: 'posada', semillas: [pt([2143, 1487])], npc: [{ nombre: 'Zula', pos: pt(NPC.Zula) }], libres: [{ nombre: 'hogar de Candela Baja', pos: pt(HOGAR) }] },
  { id: 'cb-botica', nombre: 'Candela Baja: botica de las candelas (Mogra)', tipo: 'tienda', semillas: [pt([2202, 1487])], npc: [{ nombre: 'Mogra', pos: pt(NPC.Mogra) }] },
  { id: 'cb-nombres', nombre: 'Candela Baja: Casa de los Nombres (Narga)', tipo: 'tienda', semillas: [pt([2167, 1487])], npc: [{ nombre: 'Narga', pos: pt(NPC.Narga) }] },
)
inter.origenes_extra = [...(inter.origenes_extra ?? []).filter((o: any) => o.nombre !== 'Fondeadero de Esporas'), { nombre: 'Fondeadero de Esporas', ...pt(LLEGADA_FOND) }]
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  candela: [PUEBLO.x0, PUEBLO.y0, PUEBLO.x1, PUEBLO.y1, 7], cantera: [2420, 1400, 2540, 1590, 7], faro_levante: [FARO[0] - 7, FARO[1] - 7, FARO[0] + 7, FARO[1] + 7, 7],
  campo_cautivos: [CAMPO_CAUTIVOS.cx - 8, CAMPO_CAUTIVOS.cy - 8, CAMPO_CAUTIVOS.cx + 8, CAMPO_CAUTIVOS.cy + 8, 7], plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7],
  ...Object.fromEntries(Object.entries(MOJONES).map(([n, [x, y]]) => [`mojon_${n}`, [x - 6, y - 6, x + 6, y + 6, 7]])),
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.micelio = {
  caja: CAJA, caja_mar: CAJA_MAR, pueblo: H, npc: NPC, hogar: HOGAR, tablon: TABLON, tablon_nombres: TABLON_NOMBRES, hoguera: HOGUERA_PLAZA,
  portal_archivo: PORTAL_ARCHIVO, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, setas: SETAS, faro: FAROP, cupula: CUPULA_P,
  titanicas: TITANICAS.length, cobrador_mayor: COBRADOR_MAYOR, cuerpo: CUERPO, fondeadero: { y: EMB_Y, x0: EMB_X0, poste: POSTE_FOND, llegada: LLEGADA_FOND }, muelle_faro: MUELLE_FARO,
  nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_micelio.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de las Bóvedas de Micelio (maps/vigilia/construccion.json, sección «micelio») para los scripts del servidor.\n` +
  `MicelioPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_archivo = ${lua(PORTAL_ARCHIVO)}, salida_archivo = ${lua([PORTAL_ARCHIVO[0] + 2, PORTAL_ARCHIVO[1] + 1, 7])},\n` +
  `\tcobrador_mayor = ${lua(COBRADOR_MAYOR)}, cuerpo = ${lua(CUERPO)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tposte_fond = ${lua(POSTE_FOND)}, llegada_fond = ${lua(LLEGADA_FOND)}, poste_faro = ${lua(POSTE_FARO)}, llegada_faro = ${lua(LLEGADA_FARO)},\n` +
  `\tsetas = ${lua(SETAS.map(p => [p.pos[0], p.pos[1], p.pos[2], p.zona]))}, faro_placa = ${lua(FAROP.placa)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(MicelioPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
