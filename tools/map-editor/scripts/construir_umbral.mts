// UMBRAL DE BRASA: región 10 (nivel 90-100), la tercera de la COSTA CONTINENTAL y la última de la campaña «El Último
// Faro», al ESTE de las Mesetas del Viento Roto (x 1781-2390, y 300-840; el mar se pinta hasta y 880). Plano v1 (vault
// OT-MMO/mapas/region-10/plano.md) con sus «Decisiones tomadas (revisables)»: se llega A PIE desde Rocavento por las Sendas
// del este y el Portillo de Basalto (una garganta nueva en las Escarpas del este de la región 8, con una compuerta que pone
// Lua: solo tras T12 de la región 9, storage 47364). La Guardia de la Grieta es el pueblo amurallado sobre el labio oeste de
// la Grieta (un río de lava que corta la región de norte a sur; dos puentes); al este, los Campos de Escoria y la Meseta del
// Umbral (piso 6) con el Faro del Umbral, la torre de basalto sobre la grieta (placa de cadencia, la lente, el brasero del
// reencendido y la Puerta del Sello, el portal de la dungeon instanciada: construir_camara.mts). Regla «la Brasa del
// Umbral» (umbral/brasa.lua): Linternas de contención. Modelo: construir_ardamar.mts (mismas piezas, mismo orden, mismas
// comprobaciones). Se aplica UNA vez sobre el mapa que ya trae [ARDAMAR] (marca «[UMBRAL]»), con respaldo y BFS antes de
// escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_umbral.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/umbral/plano.lua (puntos, linternas, nodos y áreas de los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. El mar y la costa, las Escarpas (montaña en los pisos 7 y 6) al norte, al oeste y al este, la Grieta (lava que no se
//      pisa, con dos puentes), la Meseta del Umbral (montaña en el 7, planicie en el 6) y las zonas Playa Negra, Llanos de
//      Ceniza, Bosque Calcinado, Sendas del Cónclave, Campos de Escoria y los labios de la Grieta. Paleta «umbral_*».
//   2. El Portillo de Basalto (también en las Escarpas de la región 8). La Guardia de la Grieta: muralla de piedra oscura con
//      cuatro puertas, posada La Vigía (zona protegida, hogar n.º 12), cuartel, armería, botica, mojón, Sala de la
//      Contención, almacén, plaza con la Llama de la Guardia y el atril, y 15 casas.
//   3. Rampas de la Meseta, el Faro del Umbral, ruinas de contención, el campamento del Cónclave, 9 Linternas de contención.
//   4. Túneles del Carbón Vivo (pisos 8-12): el trazado de la Sima del Eco reflejado en y (x' = x − 60, y' = 2400 − y), con
//      la boca en un pozo de los Campos de Escoria, la Forja Vieja (10, campamento), el Lago de Brasa (11), el Nido de la Madre
//      (12) y la cuerda de solo subida (11 → Campos de Escoria).
//   5. Nodos de misiones, zonas 130-139, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo con el Portal 2
//      de la región 8 y la compuerta: sin compuerta no se llega al Umbral; sin puentes no se cruza la Grieta).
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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/umbral/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261110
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
if (!map.rawDescriptions.some((d: string) => d.includes('[ARDAMAR]'))) { console.error(`${MAPA} no tiene [ARDAMAR]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[UMBRAL]'))) { console.error(`${MAPA} ya tiene el Umbral de Brasa. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Umbral de Brasa')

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
const LAVA_DURA = 728                     // lava que no se pisa (el pincel «lava» mezcla piezas que sí se pisan)

// ══ 0. Puntos y geometría (vault: region-10/plano.md §1-§5 y «Decisiones tomadas») ════════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(1781, 300, 2390, 840)                   // decisión 1: al este de las Mesetas (x 1180-1780)
const CAJA_MAR = rect(1781, 300, 2390, 880)               // el mar llega a y 880 (las copias de Gorruk empiezan en y 960, piso 10)
const CIUDAD = rect(1990, 600, 2100, 700)                 // la Guardia de la Grieta (decisión 4)
// el Portillo de Basalto (decisión 2): garganta de 5 de ancho al final de las Sendas del este de las Mesetas (1756,646); la
// compuerta (Lua, actionid 45430 en el suelo) en x 1786, ya en la Escarpa del oeste del Umbral
const PASO = rect(1752, 644, 1810, 648)
const COMPUERTA: P[] = [644, 645, 646, 647, 648].map(y => [1786, y, 7] as P)
// la Grieta: río de lava de norte a sur (no se pisa); los caminos que la cruzan son los puentes
const GRIETA: [number, number][] = [[2142, 870], [2141, 800], [2146, 720], [2152, 650], [2160, 590], [2170, 530], [2180, 470], [2186, 410], [2190, 350], [2194, 290]]
const grietaX = (y: number) => { for (let i = 0; i < GRIETA.length - 1; i++) { const [xa, ya] = GRIETA[i], [xb, yb] = GRIETA[i + 1]; if (y <= ya && y >= yb) return xa + (xb - xa) * (ya - y) / (ya - yb) } return GRIETA[GRIETA.length - 1][0] }
const COSTA: [number, number][] = [[1781, 812], [1840, 806], [1900, 818], [1960, 808], [2020, 816], [2080, 804], [2140, 812], [2200, 806], [2260, 818], [2320, 808], [2390, 812]]
const costaY = (x: number) => { for (let i = 0; i < COSTA.length - 1; i++) { const [a, ya] = COSTA[i], [b, yb] = COSTA[i + 1]; if (x >= a && x <= b) return ya + (yb - ya) * (x - a) / (b - a) } return COSTA[COSTA.length - 1][1] }
const enTierra = (x: number, y: number) => dentroR(CIUDAD, x, y, 4) || y < costaY(x) + (ruido(x, y, 15, 5) - 0.5) * 24 + (ruido(x, y, 4, 6) - 0.5) * 6
const escarpaDe = (x: number, y: number) => { const a = 13 + (ruido(x, y, 9, 131) - 0.5) * 10 + (ruido(x, y, 3, 132) - 0.5) * 3; return y - CAJA.y0 < a || x - CAJA.x0 < a || CAJA.x1 - x < a }
// la Meseta del Umbral (piso 6; montaña en el 7): el Faro del Umbral en su borde oeste, sobre la Grieta
const MESETAS: Record<string, [number, number][]> = {
  meseta: [[2212, 338], [2290, 322], [2366, 332], [2374, 420], [2368, 500], [2338, 548], [2280, 560], [2228, 552], [2210, 500], [2206, 420]],
}
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 137) - 0.5) * 10 + (ruido(x, y, 3, 147) - 0.5) * 3, y + (ruido(x, y, 9, 138) - 0.5) * 10 + (ruido(x, y, 3, 148) - 0.5) * 3)
const RAMPAS: { nombre: string; meseta: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida de la Escoria', meseta: 'meseta', tipo: 'norte', p: [2290, 560] },
  { nombre: 'subida del Este', meseta: 'meseta', tipo: 'norte', p: [2340, 546] },
]
const FARO: [number, number] = [2230, 470]                 // el Faro del Umbral (piso 6), en el borde oeste de la Meseta
const H = {
  calleReal: rect(1991, 649, 2099, 651), calleNorte: rect(2044, 601, 2046, 699), plaza: rect(2039, 644, 2051, 656),
  posada: rect(2002, 630, 2020, 646), puertaPosada: [2011, 646] as [number, number],
  cuartel: rect(2054, 630, 2066, 642), puertaCuartel: [2060, 642] as [number, number],
  armeria: rect(2070, 630, 2080, 640), puertaArmeria: [2075, 640] as [number, number],
  botica: rect(2024, 632, 2036, 642), puertaBotica: [2030, 642] as [number, number],
  mojon: rect(2084, 630, 2094, 640), puertaMojon: [2089, 640] as [number, number],
  sala: rect(2054, 656, 2070, 670), puertaSala: [2062, 656] as [number, number],
  almacen: rect(2002, 656, 2014, 666), puertaAlmacen: [2008, 656] as [number, number],
  refugio: rect(2026, 606, 2036, 615), puertaRefugio: [2031, 615] as [number, number],   // la casa de Casilda, la desertora
  casitas: [
    [rect(1994, 606, 2004, 615), [1999, 615]], [rect(2010, 606, 2020, 615), [2015, 615]], [rect(2052, 606, 2062, 615), [2057, 615]],
    [rect(2068, 606, 2078, 615), [2073, 615]], [rect(2084, 606, 2094, 615), [2089, 615]],
    [rect(2020, 656, 2030, 665), [2025, 656]], [rect(2074, 656, 2084, 665), [2079, 656]], [rect(2088, 656, 2098, 665), [2093, 656]],
    [rect(1994, 672, 2004, 682), [1999, 672]], [rect(2010, 672, 2020, 682), [2015, 672]], [rect(2026, 672, 2036, 682), [2031, 672]],
    [rect(2052, 676, 2062, 686), [2057, 676]], [rect(2068, 676, 2078, 686), [2073, 676]], [rect(2084, 676, 2094, 686), [2089, 676]],
    [rect(1994, 688, 2004, 697), [1999, 688]],
  ] as [R, [number, number]][],
}
const PUERTAS_MURO = { oeste: rect(1990, 649, 1990, 651), este: rect(2100, 649, 2100, 651), norte: rect(2044, 600, 2046, 600), sur: rect(2044, 700, 2046, 700) }
const LLAMA: [number, number] = [2045, 646]                // la Llama de la Guardia, en la plaza (brasero de piedra)
const TABLON: P = [2041, 653, 7]
const HOGAR: P = [2017, 643, 7]
const NPC: Record<string, P> = {
  Brigida: [2011, 633, 7], Odila: [2060, 633, 7], Fermin: [2075, 632, 7], Rosalia: [2030, 634, 7], Fausto: [2089, 632, 7],
  Albina: [2062, 667, 7], Ezequiel: [2008, 663, 7], Casilda: [2031, 608, 7],
}
// caminos (3 de ancho); los que cruzan la Grieta son los puentes; los últimos 60-100 pasos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; suelo?: string }[] = [
  { nombre: 'Sendas del este', pts: [[1752, 646], [1800, 646], [1850, 652], [1910, 654], [1960, 650], [1989, 650]], radio: 1.1, suelo: 'dark cobblestone' },
  { nombre: 'Puente de la Guardia', pts: [[2101, 650], [2140, 650], [2180, 650], [2222, 638], [2262, 612], [2286, 590], [2290, 566]], radio: 1.1, suelo: 'dark cobblestone' },
  { nombre: 'Camino de la Playa', pts: [[2045, 701], [2062, 740], [2096, 780], [2140, 794], [2190, 790], [2236, 774]], radio: 1.0 },
  { nombre: 'Senda del Bosque', pts: [[1960, 650], [1930, 600], [1902, 530], [1880, 460]], radio: 1.0 },
  { nombre: 'Senda del Cónclave', pts: [[2045, 599], [2046, 560], [2058, 506], [2068, 456]], radio: 1.0 },
  { nombre: 'Senda del Pozo', pts: [[2262, 612], [2270, 660], [2272, 700]], radio: 1.0 },
]
const PUENTES = ['Puente de la Guardia', 'Camino de la Playa']
const CAMPO_CONCLAVE = { cx: 2072, cy: 440, r: 7 }        // el campamento del Cónclave (Sendas del Cónclave)
const LINTERNAS_DEF: { zona: string; p: P }[] = [
  { zona: 'llanos', p: [1860, 640, 7] }, { zona: 'llanos', p: [1930, 720, 7] },
  { zona: 'bosque', p: [1880, 420, 7] }, { zona: 'bosque', p: [1940, 520, 7] },
  { zona: 'conclave', p: [2040, 500, 7] }, { zona: 'playa', p: [1990, 780, 7] },
  { zona: 'escoria', p: [2240, 680, 7] }, { zona: 'escoria', p: [2330, 640, 7] },
  { zona: 'meseta', p: [2300, 400, 6] },
]
const BARCAS: [number, number][] = [[1840, 808], [1920, 812], [2010, 810], [2220, 806], [2300, 812], [2360, 808]]
const RUINAS_N = 7, RUINAS_MESETA = 8
const MOJONES: Record<string, P> = { llanos: [1880, 700, 7], bosque: [1860, 360, 7], conclave: [2110, 380, 7], escoria: [2350, 700, 7], meseta: [2330, 360, 6] }
const FUNDIDOR: P = [2300, 450, 6]                         // jefe de mundo de la Meseta del Umbral (S13), la Plaza del Fundidor
const PLAZA_FUNDIDOR = { cx: 2300, cy: 450, r: 9 }
// Túneles del Carbón Vivo (pisos 8-12): la Sima del Eco (región 7) reflejada en y: x' = x - 60, y' = 2400 - y
const MX = (x: number) => x - 60, MY = (y: number) => 2400 - y
const M2 = ([x, y]: [number, number]) => [MX(x), MY(y)] as [number, number]
type Sala = { nombre: string; c: [number, number]; r: number }
const SIMA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada del pozo', c: [2330, 1691], r: 4 }, { nombre: 'Boca del Carbón', c: [2305, 1673], r: 6.5 }, { nombre: 'veta del este', c: [2342, 1655], r: 6.5 },
      { nombre: 'hueco de las cenizas', c: [2278, 1645], r: 6.5 }, { nombre: 'galería de los hornos', c: [2320, 1629], r: 6 }, { nombre: 'callejón del humo', c: [2254, 1665], r: 5 },
      { nombre: 'la colada rota', c: [2296, 1609], r: 5 }],
    tuneles: [[[2330, 1691], [2318, 1683], [2305, 1673]], [[2330, 1691], [2338, 1673], [2342, 1655]], [[2305, 1673], [2290, 1657], [2278, 1645]], [[2342, 1655], [2330, 1641], [2320, 1629]],
      [[2278, 1645], [2264, 1655], [2254, 1665]], [[2278, 1645], [2286, 1625], [2296, 1609]], [[2320, 1629], [2308, 1617], [2296, 1609]]],
  },
  9: {
    salas: [{ nombre: 'Galerías de Escoria', c: [2290, 1643], r: 7.6 }, { nombre: 'escoria del sur', c: [2266, 1669], r: 6.5 }, { nombre: 'escoria del oeste', c: [2324, 1665], r: 6 },
      { nombre: 'escoria del norte', c: [2274, 1609], r: 6.5 }, { nombre: 'escoria honda', c: [2324, 1619], r: 6 }, { nombre: 'callejón de las vetas', c: [2242, 1639], r: 4.5 }],
    tuneles: [[[2290, 1643], [2278, 1656], [2266, 1669]], [[2290, 1643], [2307, 1654], [2324, 1665]], [[2290, 1643], [2282, 1626], [2274, 1609]], [[2290, 1643], [2307, 1631], [2324, 1619]],
      [[2266, 1669], [2252, 1655], [2242, 1639]], [[2274, 1609], [2300, 1607], [2324, 1619]]],
  },
  10: {
    salas: [{ nombre: 'La Forja Vieja', c: [2270, 1625], r: 7.2 }, { nombre: 'yunque del este', c: [2234, 1649], r: 5 }, { nombre: 'yunque del oeste', c: [2306, 1649], r: 5 },
      { nombre: 'yunque del sur', c: [2270, 1663], r: 5 }, { nombre: 'yunque del norte', c: [2248, 1591], r: 5 }, { nombre: 'callejón de los fuelles', c: [2302, 1593], r: 4 }],
    tuneles: [[[2270, 1625], [2252, 1637], [2234, 1649]], [[2270, 1625], [2288, 1637], [2306, 1649]], [[2270, 1625], [2270, 1645], [2270, 1663]], [[2234, 1649], [2252, 1659], [2270, 1663]],
      [[2270, 1625], [2258, 1607], [2248, 1591]], [[2306, 1649], [2306, 1619], [2302, 1593]], [[2248, 1591], [2276, 1587], [2302, 1593]]],
  },
  11: {
    salas: [{ nombre: 'El Lago de Brasa', c: [2240, 1603], r: 11 }, { nombre: 'paso del este', c: [2210, 1623], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [2202, 1581], r: 4.5 },
      { nombre: 'paso del norte', c: [2262, 1575], r: 4 }],
    tuneles: [[[2240, 1603], [2224, 1613], [2210, 1623]], [[2240, 1603], [2220, 1591], [2202, 1581]], [[2240, 1603], [2252, 1587], [2262, 1575]]],
  },
  12: {
    salas: [{ nombre: 'El Nido de la Madre', c: [2225, 1600], r: 10.5 }],
    tuneles: [],
  },
}
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {}
for (const z of [8, 9, 10, 11, 12]) CUEVA[z] = { salas: SIMA[z].salas.map(s => ({ ...s, c: M2(s.c) })), tuneles: SIMA[z].tuneles.map(t => t.map(M2)) }
// las escalas bajan a (x, y-1) y suben a (x, y+1): con la Sima reflejada en y, el enlace de cada piso va en la casilla
// reflejada del de la Sima y una más al norte (así la casilla de llegada cae dentro de la sala, como allí)
const ENLACES: P[] = ([[2282, 1641, 8], [2318, 1625, 8], [2270, 1609, 9], [2320, 1621, 9], [2236, 1645, 10], [2250, 1593, 10], [2214, 1621, 11], [2260, 1577, 11]] as P[]).map(([x, y, z]) => [MX(x), MY(y), z] as P)
const CUERDA: P = [MX(2202), MY(1577), 11]
const SALIDA_CUERDA: P = [2250, 604, 7]                   // la cuerda del Lago de Brasa sale a los Campos de Escoria, al pie de la Meseta
const BOCA: [number, number] = [MX(2330), MY(1695)]       // el pozo de los Campos de Escoria
const LAGO = CUEVA[11].salas[0].c, POZO_C = CUEVA[12].salas[0].c
const MADRE: P = [POZO_C[0], POZO_C[1] + 6, 12]           // jefe raro del piso 12 (cada 30 min)
const FORJA_C = CUEVA[10].salas[0].c

// ══ 1. El mar, la costa, las Escarpas, la Grieta y la Meseta ══════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA_MAR)) for (const z of [5, 6, 7, 8, 9, 10, 11, 12]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA_MAR)) { if (dentroR(CAJA, x, y, 0) && enTierra(x, y)) tierra.add(k2(x, y)); else mar.add(k2(x, y)) }
const ORIGEN7 = k2(2045, 650)
{ // islotes sueltos: solo cuenta el trozo grande
  const vis = new Set([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !vis.has(v)) { vis.add(v); cola.push(v) } } }
  for (const k of [...tierra]) if (!vis.has(k)) { tierra.delete(k); mar.add(k); suma('islotes_quitados') }
}
const aguaD = new Map<string, number>()
for (const k of tierra) { const [x, y] = de(k); let d = 99; for (let r = 1; r <= 3 && d === 99; r++) for (let dy = -r; dy <= r && d === 99; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && mar.has(k2(x + dx, y + dy))) { d = r; break } aguaD.set(k, d) }
const caminos7 = new Set<string>(), sueloCamino = new Map<string, string>(), puente = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) if (tierra.has(k) && !dentroR(CIUDAD, ...de(k), -1)) { caminos7.add(k); if (!sueloCamino.has(k)) sueloCamino.set(k, c.suelo ?? 'rock soil'); if (PUENTES.includes(c.nombre)) puente.add(k) }
for (const [x, y] of celdas(PASO)) if (x >= CAJA.x0 && tierra.has(k2(x, y))) { caminos7.add(k2(x, y)); sueloCamino.set(k2(x, y), 'rock soil') }
// la Grieta: un núcleo fijo de 2,6 y un anillo hasta 4,6 que entra a manchas; los caminos (puentes) la cruzan
const grieta = new Set<string>()
{
  const nucleo = franja(GRIETA, 2.6), anillo = franja(GRIETA, 4.6)
  for (const k of anillo) { if (!tierra.has(k) || caminos7.has(k)) continue; const [x, y] = de(k); if (nucleo.has(k) || ruido(x, y, 4, 177) > 0.5) grieta.add(k) }
}
const cercaGrieta = franja(GRIETA, 11)
const escarpa = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (escarpaDe(x, y) && !dentroR(CIUDAD, x, y, 2) && !dentroR(PASO, x, y, 0)) escarpa.add(k) }
for (const k of escarpa) grieta.delete(k)
const mesetaDe = new Map<string, string>()
const lejosGrieta = franja(GRIETA, 9)
for (const k of tierra) { if (escarpa.has(k) || grieta.has(k) || lejosGrieta.has(k)) continue; const [x, y] = de(k); for (const [n, poly] of Object.entries(MESETAS)) if (enMeseta(poly, x, y) && (aguaD.get(k) ?? 99) > 6 && !dentroR(CIUDAD, x, y, 8)) mesetaDe.set(k, n) }
const meseta = (k: string) => mesetaDe.has(k)
const zonaDe = (x0: number, y0: number) => {
  const k = k2(x0, y0)
  if (dentroR(CIUDAD, x0, y0)) return 'pueblo'
  const m = mesetaDe.get(k); if (m) return m
  if (cercaGrieta.has(k) && y0 < costaY(x0) - 20) return 'grieta'
  const x = x0 + (ruido(x0, y0, 34, 171) - 0.5) * 40 + (ruido(x0, y0, 9, 173) - 0.5) * 10, y = y0 + (ruido(x0, y0, 34, 172) - 0.5) * 40 + (ruido(x0, y0, 9, 174) - 0.5) * 10
  if (y > costaY(x0) - 34) return 'playa'
  if (x0 > grietaX(y0)) return 'escoria'
  if (y < 560) return x < 1990 ? 'bosque' : 'conclave'
  return 'llanos'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'umbral_pueblo', playa: 'umbral_playa', llanos: 'umbral_llanos', bosque: 'umbral_bosque', conclave: 'umbral_conclave', escoria: 'umbral_escoria', grieta: 'umbral_grieta', meseta: 'umbral_meseta' }
const biomaDe = (k: string) => { const z = zona.get(k)!; return z !== 'pueblo' && (aguaD.get(k) ?? 99) <= 2 ? 'umbral_playa' : BIOMA[z] }
const ctx = (k: string, libre = true) => ({ agua: aguaD.get(k) ?? 99, pozos: false, libre })
const calles = new Set<string>()
for (const r of [H.calleReal, H.calleNorte, H.plaza]) for (const [x, y] of celdas(r)) if (tierra.has(k2(x, y))) calles.add(k2(x, y))
for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.cuartel, H.armeria, H.botica, H.mojon, H.sala, H.almacen, H.refugio, ...H.casitas.map(c => c[0])]
for (const a of edificios) for (const b of edificios) if (a !== b && a.x0 <= b.x1 + 1 && b.x0 <= a.x1 + 1 && a.y0 <= b.y1 + 1 && b.y0 <= a.y1 + 1) throw new Error(`edificios pegados: ${JSON.stringify(a)} ${JSON.stringify(b)}`)
for (const r of edificios) if (!dentroR(interiorDe(CIUDAD), r.x0, r.y0) || !dentroR(interiorDe(CIUDAD), r.x1, r.y1)) throw new Error(`edificio fuera de la muralla: ${JSON.stringify(r)}`)
for (const r of edificios) for (const [x, y] of celdas(r)) if (calles.has(k2(x, y))) throw new Error(`edificio sobre una calle: ${JSON.stringify(r)}`)
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
secoR(BOCA[0], BOCA[1], 4); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2)
secoR(CAMPO_CONCLAVE.cx, CAMPO_CONCLAVE.cy, CAMPO_CONCLAVE.r + 1)
for (const ld of LINTERNAS_DEF) if (ld.p[2] === 7) secoR(ld.p[0], ld.p[1], 2)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 3)
for (const k of seco) { escarpa.delete(k); grieta.delete(k) }
const PIEDRA = 'mountain'
const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
for (const k of mar) plano7.set(k, 'sea')
for (const k of tierra) {
  const [x, y] = de(k)
  if (escarpa.has(k) || meseta(k)) { plano7.set(k, PIEDRA); continue }
  if (grieta.has(k)) { plano7.set(k, 'lava'); continue }
  plano7.set(k, sueloBioma(biomaDe(k), x, y, ctx(k)))
}
for (const k of caminos7) if (plano7.has(k) && plano7.get(k) !== PIEDRA) plano7.set(k, puente.has(k) && franja(GRIETA, 5.2).has(k) ? 'stone floor' : sueloCamino.get(k)!)
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'dark cobblestone')
for (const [x, y] of celdas(H.plaza)) plano7.set(k2(x, y), 'dark stone floor')
// la cima de la Meseta (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado); solo el trozo grande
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
// la Plaza del Fundidor: losa oscura en la cima
for (const k of plano6.keys()) { const [x, y] = de(k); if (Math.hypot(x - PLAZA_FUNDIDOR.cx, y - PLAZA_FUNDIDOR.cy) <= PLAZA_FUNDIDOR.r) plano6.set(k, 'dark stone floor') }
for (const k of escarpa) plano6.set(k, PIEDRA)
// conectividad del piso 7: los trozos sueltos se unen con un paso o se vuelven montaña (nunca se cava la Meseta ni la Grieta)
const NOPISA = [PIEDRA, 'sea', 'lava']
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
    if (paso.some(k => meseta(k) || plano7.get(k) === 'lava')) { tapar(); continue }
    for (const k of paso) if (plano7.has(k) && !pisaP(k) && tierra.has(k)) { plano7.set(k, 'rock soil'); escarpa.delete(k); plano6.delete(k); suma('pasos_abiertos') }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
suma('casillas_z7_tierra', tierra.size); suma('mar_z7', mar.size); suma('escarpa', escarpa.size); suma('grieta', [...plano7.values()].filter(s => s === 'lava').length)
suma('cima_z6', [...plano6.values()].filter(s => s !== PIEDRA).length)
// 1.2 El Portillo de Basalto en las Escarpas de las Mesetas (región 8): fuera la montaña del 7 y del 6 en la garganta
{
  let n = 0
  for (const [x, y] of celdas(PASO)) {
    if (x >= CAJA.x0) continue
    if (!T(x, y, 7)) throw new Error(`(${x},${y},7): el Portillo de Basalto no encuentra la Escarpa de las Mesetas`)
    suelo(x, y, 7, 'rock soil'); n++
    if (T(x, y, 6)) { map.tiles.delete(tileKey(x, y, 6)); suma('paso_z6_quitadas') }
  }
  suma('paso_mesetas', n)
}
mut.borderizeSelection(tocadas)
// la lava: el borderize deja las piezas del pincel; las que se pisan pasan a la pieza dura (la Grieta no se cruza a pie)
for (const [k, s] of plano7) if (s === 'lava') { const [x, y] = de(k); const t = T(x, y, 7)!; if (!flags(t.items[0].id).unpass) { t.items[0] = { id: LAVA_DURA }; suma('lava_endurecida') } }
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
// casas de la Guardia: piedra, suelo de tablón oscuro (la Sala de la Contención, de piedra), tejado (rematar_edificios.mts
// le pone los bordes)
function casa(r: R, puertaEn: [number, number], muro = 'stone wall', pz = false, piso = 'dark wooden floor') {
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
// mostrador de lado a lado delante del NPC (fila «y»); detrás, la trastienda con lo que diga «lista» fuera del alcance del NPC
function mostrador(r: R, y: number, npc: P, lista: number[]) {
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, y)
  const dy = npc[1] < y ? -1 : 1, fila = y + dy
  let i = 0
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) if (Math.abs(x - npc[0]) >= 3 && soloSuelo(x, fila + dy) && dentroR(interiorDe(r), x, fila + dy)) poner(x, fila + dy, 7, lista[i++ % lista.length])
}
// 2.1 La Guardia de la Grieta: la muralla (piedra oscura, cuatro puertas) y las casas
{
  const huecos: [number, number][] = []
  for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) huecos.push([x, y])
  for (const [x, y] of perimetro(CIUDAD)) { quitarDeco(x, y); plano7.set(k2(x, y), huecos.some(h => h[0] === x && h[1] === y) ? 'dark cobblestone' : 'muralla') }
  muros(CIUDAD, 7, 'stone wall', huecos)
  for (const [x, y] of perimetro(CIUDAD)) reservar(x, y, 7, 0)
}
casa(H.posada, H.puertaPosada, 'brick wall', true)
for (const r of [[H.cuartel, H.puertaCuartel], [H.armeria, H.puertaArmeria], [H.botica, H.puertaBotica], [H.mojon, H.puertaMojon], [H.almacen, H.puertaAlmacen], [H.refugio, H.puertaRefugio]] as [R, [number, number]][]) casa(r[0], r[1])
casa(H.sala, H.puertaSala, 'stone wall', false, 'dark stone floor')
H.casitas.forEach(([r, p], i) => casa(r, p, i % 3 === 1 ? 'brick wall' : 'stone wall'))
mut.borderizeSelection(tocadas)
{ // posada La Vigía (Brígida): mostrador, toneles, mesas, una cama y el sitio del hogar
  const P0 = H.posada
  mostrador(P0, 634, NPC.Brigida, [2520, 2521, 2742])
  for (const [x, y] of [[2005, 640], [2012, 640]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(2019, 639, 7, 2518); poner(2019, 640, 7, 2516)
  for (let x = P0.x0 + 2; x <= P0.x1 - 2; x += 2) lamparaN(x, P0.y0); for (let y = P0.y0 + 3; y <= P0.y1 - 1; y += 2) lamparaO(P0.x0, y)
  poner(P0.x0 + 3, P0.y0, 7, 2597, { text: 'La Vigia. Brigida da cama, guiso y vino negro. Desde la ventana del norte se ve la Grieta: aqui nadie duerme del todo. Di hogar para despertar aqui con la Piedra de Hogar.' })
  const letrero = [H.puertaPosada[0] + 2, H.puertaPosada[1] + 1] as [number, number]
  quitarDeco(...letrero); poner(letrero[0], letrero[1], 7, 2109); LUCES.push([letrero[0], letrero[1], 7]); reservar(letrero[0], letrero[1], 7, 0)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // botica (Rosalía), armería (Fermín) y almacén (Ezequiel): mostrador delante del NPC
  mostrador(H.botica, 635, NPC.Rosalia, [3686, 3687, 2525])
  for (let x = H.botica.x0 + 2; x <= H.botica.x1 - 2; x += 3) lamparaN(x, H.botica.y0); for (let y = H.botica.y0 + 2; y <= H.botica.y1 - 1; y += 2) lamparaO(H.botica.x0, y)
  poner(H.botica.x0 + 2, H.botica.y0, 7, 2597, { text: 'Botica de Rosalia. Pociones y unguentos para quemaduras. Se compra hongo de ceniza.' })
  mostrador(H.armeria, 633, NPC.Fermin, [2525, 2742])
  lamparaN(H.armeria.x0 + 2, H.armeria.y0); lamparaN(H.armeria.x1 - 2, H.armeria.y0)
  poner(H.armeria.x0 + 4, H.armeria.y0, 7, 2597, { text: 'Armeria de Fermin. Flechas, virotes y reparaciones. Se compran colmillos de sabueso y escoria.' })
  mostrador(H.almacen, 662, NPC.Ezequiel, [2742, 2523, 3687])
  lamparaN(H.almacen.x0 + 3, H.almacen.y0); lamparaN(H.almacen.x1 - 3, H.almacen.y0); for (let y = H.almacen.y0 + 2; y <= H.almacen.y1 - 1; y += 2) lamparaO(H.almacen.x0, y)
  poner(H.almacen.x0 + 6, H.almacen.y0, 7, 2597, { text: 'Almacen de la Guardia. Ezequiel cambia las ascuas contenidas por oro o por materiales.' })
}
{ // cuartel (Odila), mojón de los Cartógrafos (Fausto), refugio (Casilda)
  lamparaN(H.cuartel.x0 + 3, H.cuartel.y0); lamparaN(H.cuartel.x1 - 3, H.cuartel.y0)
  for (let x = 2057; x <= 2063; x++) mesa(x, 636)
  poner(H.cuartel.x0 + 6, H.cuartel.y0, 7, 2597, { text: 'Cuartel de la Guardia de la Grieta. Capitana Odila. Aqui se vigila la luz que no hay.' })
  lamparaN(H.mojon.x0 + 2, H.mojon.y0); lamparaN(H.mojon.x1 - 2, H.mojon.y0)
  poner(H.mojon.x0 + 4, H.mojon.y0, 7, 2597, { text: 'Mojon de los Cartografos de la Ultima Ruta. Fausto traza el Umbral, lo que se deja.' })
  lamparaN(H.refugio.x0 + 3, H.refugio.y0)
}
{ // la Sala de la Contención (Albina): bancos y el brasero que no se apaga
  const c = H.sala
  for (let y = c.y0 + 3; y <= c.y1 - 4; y += 2) for (const x of [c.x0 + 3, c.x0 + 4, c.x1 - 4, c.x1 - 3]) poner(x, y, 7, 2358)
  poner(c.x0 + 8, c.y1 - 1, 7, 2115); LUCES.push([c.x0 + 8, c.y1 - 1, 7])
  lamparaN(c.x0 + 3, c.y0); lamparaN(c.x1 - 3, c.y0)
  poner(c.x0 + 5, c.y0, 7, 2597, { text: 'Sala de la Contencion. Aqui se aprende a llevar la brasa entre varios. Hermana Albina.' })
}
for (const [r, p] of H.casitas) {
  const lejos = (x: number, y: number) => Math.abs(x - p[0]) + Math.abs(y - p[1]) > 2
  for (const [x, y, id] of [[r.x0 + 1, r.y0 + 1, 2518], [r.x0 + 1, r.y0 + 2, 2516], [r.x1 - 1, r.y1 - 1, 2523]] as P[]) if (lejos(x, y) && soloSuelo(x, y)) poner(x, y, 7, id)
  if (soloSuelo(r.x0 + 3, r.y0)) lamparaN(r.x0 + 3, r.y0)
}
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 2742, 3687], 0.3)
amueblar(H.cuartel, H.puertaCuartel, [2523, 2525, 2742, 3687], 0.25)
amueblar(H.mojon, H.puertaMojon, [2523, 2525, 3687, 3686], 0.25)
amueblar(H.refugio, H.puertaRefugio, [2518, 2523, 2525], 0.2)
amueblar(H.sala, H.puertaSala, [2523, 2525], 0.12)
amueblar(H.botica, H.puertaBotica, [3686, 3687, 3691, 2523, 2520, 9164, 2525, 2521], 0.31)
amueblar(H.almacen, H.puertaAlmacen, [2523, 2525, 2521, 3687, 9164, 3686, 2520], 0.31)
// lo que el mobiliario y los mostradores dejaron aislado se ocupa con muebles (I3, la misma cuenta que validar_interiores:
// público = lo que se alcanza desde la puerta; personal = lo libre pegado (8 vecinos) al NPC o a otra casilla de personal)
function rellenarAisladas(r: R, puertaEn: [number, number], npc: P, lista: number[]) {
  const int = interiorDe(r)
  const libreI = (x: number, y: number) => dentroR(int, x, y) && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const dentro0: [number, number] = [puertaEn[0] + (puertaEn[0] === r.x0 ? 1 : puertaEn[0] === r.x1 ? -1 : 0), puertaEn[1] + (puertaEn[1] === r.y0 ? 1 : puertaEn[1] === r.y1 ? -1 : 0)]
  const pub = new Set<string>([k2(...dentro0)]); const c: [number, number][] = [dentro0]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) { const k = k2(x + dx, y + dy); if (!pub.has(k) && libreI(x + dx, y + dy)) { pub.add(k); c.push([x + dx, y + dy]) } } }
  const per = new Set<string>(); const c2: [number, number][] = []
  for (const [x, y] of celdas(int)) if (libreI(x, y) && !pub.has(k2(x, y)) && Math.max(Math.abs(x - npc[0]), Math.abs(y - npc[1])) <= 1) { per.add(k2(x, y)); c2.push([x, y]) }
  while (c2.length) { const [x, y] = c2.pop()!; for (const [dx, dy] of N8) { const k = k2(x + dx, y + dy); if (!per.has(k) && !pub.has(k) && libreI(x + dx, y + dy)) { per.add(k); c2.push([x + dx, y + dy]) } } }
  let i = 0
  for (const [x, y] of celdas(int)) if (libreI(x, y) && !pub.has(k2(x, y)) && !per.has(k2(x, y))) { poner(x, y, 7, lista[i++ % lista.length]); suma('aisladas_ocupadas') }
}
for (const [r, pu, n] of [[H.posada, H.puertaPosada, NPC.Brigida], [H.botica, H.puertaBotica, NPC.Rosalia], [H.armeria, H.puertaArmeria, NPC.Fermin], [H.almacen, H.puertaAlmacen, NPC.Ezequiel]] as [R, [number, number], P][]) rellenarAisladas(r, pu, n, [2525, 3687, 2742])
// la plaza: la Llama de la Guardia, el atril de encargos (Lua: tablón «umbral»), farolas y carteles de las puertas
{
  poner(LLAMA[0], LLAMA[1], 7, 2115); LUCES.push([LLAMA[0], LLAMA[1], 7]); reservar(LLAMA[0], LLAMA[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || calles.has(k2(x, y)) || plano7.get(k2(x, y)) === 'edificio') return; poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (let x = 1994; x <= 2096; x += 9) { farola(x, 648); farola(x, 652) }
  for (let y = 604; y <= 696; y += 9) { farola(2043, y); farola(2047, y) }
  cartel(1988, 648, 'Guardia de la Grieta, puerta oeste. Al oeste, los Llanos de Ceniza y el Portillo de Basalto, a Rocavento. Al norte, el Bosque Calcinado.')
  cartel(2102, 648, 'Puerta de la Grieta. El Puente de la Guardia cruza la lava hasta los Campos de Escoria y la Meseta del Umbral.')
  cartel(2048, 598, 'Puerta norte. Las Sendas del Conclave. Quien va solo, que no vuelva cargado.')
  cartel(2048, 702, 'Puerta sur. La Playa Negra y el Puente de la Playa.')
  for (const p of [[1988, 648], [2102, 648], [2048, 598], [2048, 702]]) reservar(p[0], p[1], 7, 0)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// 2.2 Rampas de la Meseta: se ajustan al borde real (como la Cañada de la Raíz, construir_raiz.mts)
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
const sinOrillaDura = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t) return 0; const antes = t.items.length; t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)); return antes - t.items.length }
// 2.3 El Portillo de Basalto: la compuerta la pone Lua (actionid 45430 en el suelo de COMPUERTA); aquí, cascotes y carteles
{
  for (const x of [1760, 1765, 1770, 1776, 1792, 1798]) for (const y of [PASO.y0 - 1, PASO.y1 + 1]) { const t = T(x, y, 7); if (t && soloSuelo(x, y) && t.items.some((i: any) => flags(i.id).bank) && !flags(t.items[0].id).unpass) { poner(x, y, 7, elegir([1852, 5618])); suma('cascotes_paso') } }
  cartel(1764, PASO.y0, 'Portillo de Basalto. Lo abrieron los zapadores de Ferro. Al este, el Umbral de Brasa: solo con la palabra de Anselmo.')
  cartel(1796, PASO.y0, 'Umbral de Brasa. Aqui la brasa pesa: no la cargues solo.')
  for (const [x, y] of [[1764, PASO.y0], [1796, PASO.y0]]) reservar(x, y, 7, 0)
  for (const p of COMPUERTA) reservar(p[0], p[1], 7, 2)
}
// 2.4 Linternas de contención (la Brasa: quien descarga en una, la vacía; umbral/brasa.lua las lee)
const LINTERNAS: { zona: string; pos: P }[] = []
const libreJunto = (x0: number, y0: number, z: number, r = 7) => {
  const pisaZ = (k: string) => z === 7 ? pisaP(k) && tierra.has(k) : cima(k)
  for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const x = x0 + dx, y = y0 + dy, k = k2(x, y)
    if (!pisaZ(k) || !soloSuelo(x, y, z) || reservado.has(k3(x, y, z)) || caminos7.has(k) || calles.has(k) || ['edificio', 'rampa'].includes(plano7.get(k) ?? '')) continue
    if (z === 6 && Math.hypot(x - FARO[0], y - FARO[1]) < 9) continue
    if (!N8.every(([a, b]) => pisaZ(k2(x + a, y + b)) && !reservado.has(k3(x + a, y + b, z)))) continue
    return [x, y] as [number, number]
  }
  throw new Error(`sin sitio libre junto a (${x0},${y0},${z})`)
}
const ITEM_LINTERNA = 2114
if (!flags(ITEM_LINTERNA).unmove || !flags(ITEM_LINTERNA).unpass) throw new Error('la linterna (2114) debería ser fija y no pisarse')
for (const ld of LINTERNAS_DEF) {
  const z = ld.p[2], [x, y] = libreJunto(ld.p[0], ld.p[1], z)
  for (const [a, b] of N8) quitarDeco(x + a, y + b, z)
  poner(x, y, z, ITEM_LINTERNA); LINTERNAS.push({ zona: ld.zona, pos: [x, y, z] }); reservar(x, y, z, 3)
}
{ // la primera linterna de los Llanos lleva cartel de la regla
  const [x, y] = [LINTERNAS[0].pos[0], LINTERNAS[0].pos[1]]
  if (soloSuelo(x - 2, y - 2)) { cartel(x - 2, y - 2, 'Linterna de contencion de la Guardia. Si la Brasa te pesa, descargala aqui. Si descargais dos a la vez, pesa menos para los dos.'); reservar(x - 2, y - 2, 7, 0) }
}
// 2.5 El Faro del Umbral (piso 6, borde oeste de la Meseta): torre redonda de piedra oscura con la entrada al este; dentro,
// la lente del Umbral (T9), el brasero del reencendido (el final), la placa de cadencia (faros/faros.lua, actionid 45390) y
// el sitio de la Puerta del Sello (el portal de la dungeon lo pone Lua)
const FAROP: Record<string, P> = {}
{
  const [fx, fy] = FARO
  for (let dy = -6; dy <= 6; dy++) for (let dx = -6; dx <= 6; dx++) { const x = fx + dx, y = fy + dy, k = k2(x, y); const d = Math.hypot(dx, dy); if (d > 6.2) continue; if (!cima(k)) throw new Error(`el Faro sale de la Meseta en (${x},${y})`); if (d <= 3.6) { suelo(x, y, 6, 'dark stone floor'); plano6.set(k, 'faro') } else if (d <= 5.2) { suelo(x, y, 6, 'stone floor'); plano6.set(k, 'stone floor') } limpiar(x, y, 6); reservar(x, y, 6) }
  mut.borderizeSelection(tocadas)
  const muroFaro: [number, number][] = []
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const d = Math.hypot(dx, dy); if (d > 3.6 && d <= 4.4 && !(dx >= 3 && Math.abs(dy) <= 1)) muroFaro.push([fx + dx, fy + dy]) }
  for (let pasada = 0; pasada < 2; pasada++) for (const [x, y] of muroFaro) { if (pasada) { const t = T(x, y, 6)!; t.items = t.items.filter((i: any) => !reg.isWallItem(i.id)) } pared(x, y, 6, 'stone wall') }
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
  FAROP.lente = [fx, fy, 6]; FAROP.placa = [fx - 2, fy, 6]; FAROP.brasero = [fx, fy - 2, 6]; FAROP.puerta = [fx, fy + 2, 6]; FAROP.salida = [fx + 6, fy, 6]
  poner(fx, fy, 6, 20245)                                                 // la lente del Umbral, rajada pero entera (T9)
  poner(FAROP.placa[0], FAROP.placa[1], 6, 31518, { actionId: 45390 })    // la placa de cadencia (tres y dos)
  poner(FAROP.brasero[0], FAROP.brasero[1], 6, ITEM_LINTERNA)             // el brasero del reencendido (umbral/reencendido.lua)
  for (const [dx, dy] of [[-2, 2], [2, -2]]) { poner(fx + dx, fy + dy, 6, 2110); LUCES.push([fx + dx, fy + dy, 6]) }
  cartel(fx + 6, fy - 2, 'Faro del Umbral. Tres y dos. La torre sigue en pie: le falta quien la encienda sin pagar con uno solo. Dentro, la Puerta del Sello: mazmorra de grupo, niveles 96 a 100.', 6)
  reservar(fx + 6, fy - 2, 6, 0); reservar(FAROP.salida[0], FAROP.salida[1], 6, 1)
}
// la Plaza del Fundidor (jefe de mundo, S13): un yunque roto y braseros
{
  const c = PLAZA_FUNDIDOR
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) if (Math.hypot(dx, dy) <= c.r) { limpiar(c.cx + dx, c.cy + dy, 6); reservar(c.cx + dx, c.cy + dy, 6, 0) }
  for (const [dx, dy] of [[-6, -3], [6, -3], [-6, 3], [6, 3]]) if (cima(k2(c.cx + dx, c.cy + dy))) { poner(c.cx + dx, c.cy + dy, 6, 2110); LUCES.push([c.cx + dx, c.cy + dy, 6]) }
  cartel(c.cx + 2, c.cy + c.r + 2, 'Plaza del Fundidor. Aqui el Conclave fundia las piezas de los faros apagados para hacer una sola luz.', 6)
  reservar(c.cx + 2, c.cy + c.r + 2, 6, 0)
}
// ruinas de contención (anillos de muro roto sin tejado): en la Meseta (piso 6) y en los Llanos y el Bosque (piso 7)
const RUINAS: { r: R; z: number }[] = []
const NO_PISAR = ['edificio', 'faro', 'muralla', 'rampa', 'ruina']
function ruina(r: R, z: number) {
  const ok = (x: number, y: number) => z === 6 ? cima(k2(x, y)) && !reservado.has(k3(x, y, 6)) && plano6.get(k2(x, y)) !== 'faro' : tierra.has(k2(x, y)) && pisaP(k2(x, y)) && !escarpa.has(k2(x, y)) && !meseta(k2(x, y)) && !caminos7.has(k2(x, y)) && !reservado.has(k3(x, y, 7)) && !NO_PISAR.includes(plano7.get(k2(x, y)) ?? '')
  for (const [x, y] of celdas(rect(r.x0 - 2, r.y0 - 2, r.x1 + 2, r.y1 + 2))) if (!ok(x, y)) return false
  for (const q of RUINAS) if (q.z === z && dentroR(rect(q.r.x0 - 4, q.r.y0 - 4, q.r.x1 + 4, q.r.y1 + 4), r.x0, r.y0) || q.z === z && dentroR(rect(q.r.x0 - 4, q.r.y0 - 4, q.r.x1 + 4, q.r.y1 + 4), r.x1, r.y1)) return false
  for (const [x, y] of celdas(r)) { quitarDeco(x, y, z); suelo(x, y, z, 'stone floor'); if (z === 7) plano7.set(k2(x, y), 'ruina'); else plano6.set(k2(x, y), 'stone floor') }
  mut.borderizeSelection(tocadas)
  const per = perimetro(r)
  const enPie = new Set(per.filter(([x, y]) => ruido(x, y, 3, 191) > 0.38).map(([x, y]) => k2(x, y)))
  for (const k of [...enPie]) { const [x, y] = de(k); if (!N4.some(([dx, dy]) => enPie.has(k2(x + dx, y + dy)))) enPie.delete(k) }
  for (const [x, y] of per) if (enPie.has(k2(x, y))) pared(x, y, z, 'ruin wall'); else if (Math.random() < 0.5) poner(x, y, z, elegir([1852, 5618]))
  for (const [x, y] of celdas(interiorDe(r))) if (Math.random() < 0.08 && soloSuelo(x, y, z)) poner(x, y, z, elegir([1855, 1857, 2140, 3134]))
  for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) reservar(x, y, z, 0)
  RUINAS.push({ r, z }); return true
}
{
  let n6 = 0, n7 = 0, intentos = 0
  while (n6 < RUINAS_MESETA && intentos++ < 3000) {
    const x = 2220 + Math.floor(Math.random() * 150), y = 340 + Math.floor(Math.random() * 200), w = 6 + Math.floor(Math.random() * 5), h = 5 + Math.floor(Math.random() * 5)
    if (Math.hypot(x + w / 2 - FARO[0], y + h / 2 - FARO[1]) < 16 || Math.hypot(x + w / 2 - PLAZA_FUNDIDOR.cx, y + h / 2 - PLAZA_FUNDIDOR.cy) < PLAZA_FUNDIDOR.r + 8) continue
    if (ruina(rect(x, y, x + w, y + h), 6)) n6++
  }
  intentos = 0
  while (n7 < RUINAS_N && intentos++ < 4000) {
    const x = 1800 + Math.floor(Math.random() * 180), y = 330 + Math.floor(Math.random() * 440), w = 6 + Math.floor(Math.random() * 5), h = 5 + Math.floor(Math.random() * 4)
    if (!['llanos', 'bosque'].includes(zona.get(k2(x, y)) ?? '')) continue
    if (ruina(rect(x, y, x + w, y + h), 7)) n7++
  }
  suma('ruinas_meseta', n6); suma('ruinas_llanos', n7)
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
}
// 2.6 El campamento del Cónclave (Sendas del Cónclave), el pozo de los Túneles y las barcas quemadas
{
  const c = CAMPO_CONCLAVE
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) { const k = k2(c.cx + dx, c.cy + dy); if (plano7.get(k) === PIEDRA && tierra.has(k) && !meseta(k)) { suelo(c.cx + dx, c.cy + dy, 7, 'dark dirt'); plano7.set(k, 'dark dirt'); escarpa.delete(k) } quitarDeco(c.cx + dx, c.cy + dy) }
  mut.borderizeSelection(tocadas)
  mut.paintDoodad(c.cx - 5, c.cy - 4, 7, db('gray striped tent')); mut.paintDoodad(c.cx + 2, c.cy - 4, 7, db('red striped tent'))
  poner(c.cx, c.cy + 2, 7, 1998); LUCES.push([c.cx, c.cy + 2, 7])
  for (const [dx, dy, id] of [[4, 3, 2523], [-4, 4, 2521], [5, 0, 2742], [-5, 1, 2523]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  cartel(c.cx + 6, c.cy - 4, 'Campamento del Conclave del Faro Muerto. Una lampara apagada pintada en la lona. Debajo: «La luz se paga. La paga uno.»'); reservar(c.cx + 6, c.cy - 4, 7, 0)
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) reservar(c.cx + dx, c.cy + dy, 7, 0)
  // el pozo de los Túneles: brocal de piedra y la boca en el centro
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const x = BOCA[0] + dx, y = BOCA[1] + dy; quitarDeco(x, y); if (Math.max(Math.abs(dx), Math.abs(dy)) <= 2) { suelo(x, y, 7, 'stone floor'); plano7.set(k2(x, y), 'stone floor') } }
  mut.borderizeSelection(tocadas)
  for (const [dx, dy] of [[-2, -2], [2, -2]]) { poner(BOCA[0] + dx, BOCA[1] + dy, 7, 2110); LUCES.push([BOCA[0] + dx, BOCA[1] + dy, 7]) }
  cartel(BOCA[0] + 2, BOCA[1] + 3, 'Pozo de los Tuneles del Carbon Vivo, cinco pisos. Se sale por la escala o por la cuerda del Lago de Brasa, al pie de la Meseta.')
  reservar(BOCA[0], BOCA[1], 7, 3); reservar(BOCA[0] + 2, BOCA[1] + 3, 7, 0)
  for (const [px, py] of BARCAS) {
    let hecho = false
    for (let r = 0; r <= 8 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
      const x = px + dx, y = py + dy, k = k2(x, y)
      if (!tierra.has(k) || (aguaD.get(k) ?? 99) !== 1 || !pisaP(k) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k)) continue
      poner(x, y, 7, elegir([5444, 5445, 5446])); reservar(x, y, 7, 2); hecho = true; suma('barcas')
    }
  }
}
// 2.7 Túneles del Carbón Vivo (pisos 8-12)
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
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); if (!dentroR(CAJA, x, y) || y > 860) throw new Error(`túneles fuera de la caja (${x},${y},${z})`) }
// el Lago de Brasa (piso 11, lava que no se pisa) y el Nido de la Madre (piso 12, el centro no se pisa)
const lago = new Set<string>(), pozo = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) lago.add(k2(LAGO[0] + dx, LAGO[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) pozo.add(k2(POZO_C[0] + dx, POZO_C[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if ((z === 11 && lago.has(k)) || (z === 12 && pozo.has(k))) { sueloId(x, y, z, LAVA_DURA); continue }
  suelo(x, y, z, ruido(x, y, 4, 210 + z) > 0.62 ? 'rock soil' : z >= 10 && ruido(x, y, 3, 220 + z) > 0.78 ? 'dark stone floor' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); const t = T(x, y, z); if (!t) continue; const antes = t.items.length; t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)); suma('orillas_cueva_quitadas', antes - t.items.length) }
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? lago.size : z === 12 ? pozo.size : 0))
{ // boca: el agujero (385 baja) en el centro del pozo y la escala debajo
  const [x, y] = BOCA
  sueloId(x, y, 7, 385)
  poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 8, 2)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 11, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 11, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of CZ) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
reservar(LAGO[0], LAGO[1], 11, 7); reservar(POZO_C[0], POZO_C[1], 12, 4); reservar(MADRE[0], MADRE[1], 12, 2)
{ // la Forja Vieja (piso 10): camastros, hoguera, yunque, cofre (K3): el campamento de la cueva
  const [cx, cy] = FORJA_C
  for (const [dx, dy, id] of [[5, 2, 2516], [5, 3, 2518], [5, -2, 2516], [5, -1, 2518], [-5, 2, 2516], [-5, 3, 2518], [-4, -4, 2742], [-3, -5, 2472]] as [number, number, number][]) if (cueva[10].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 10, id)
  poner(cx, cy + 1, 10, 1998); LUCES.push([cx, cy + 1, 10])
  for (const [dx, dy] of [[-3, 3], [3, -4]]) { poner(cx + dx, cy + dy, 10, 2110); LUCES.push([cx + dx, cy + dy, 10]) }
  reservar(cx, cy + 1, 10, 1)
}
// luz (K7 2-4 por 100): braseros, uno o dos por sala
for (const z of CZ) for (const s of CUEVA[z].salas) for (const [ox, oy] of [[-2, -2], [2, 2]]) { const x = s.c[0] + ox, y = s.c[1] + oy; if (cueva[z].has(k2(x, y)) && !(z === 11 && lago.has(k2(x, y))) && !(z === 12 && pozo.has(k2(x, y))) && soloSuelo(x, y, z) && !reservado.has(k3(x, y, z))) { poner(x, y, z, 2110); LUCES.push([x, y, z]); reservar(x, y, z, 1) } }
// decoración de los Túneles (0,15-0,3 por casilla): piedras, huesos, cenizas, grietas de lava
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && lago.has(k)) || (z === 12 && pozo.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.06) { poner(x, y, z, elegir([1855, 1856, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.09) { poner(x, y, z, elegir(L_HUESOS)); suma('huesos_cueva') }
  else if (r < 0.12) { poner(x, y, z, elegir([2140, 3134])); suma('cenizas_cueva') }
  else if (z >= 10 && r < 0.145) { poner(x, y, z, 17679); suma('rocas_cueva') }
}
// la deco de los Túneles no debe cortar un túnel: se quita la que separa dos trozos libres del mismo piso
for (const z of CZ) for (let vuelta = 0; vuelta < 12; vuelta++) {
  const libre = (k: string) => { const [x, y] = de(k); const t = T(x, y, z); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass) }
  const comp = new Map<string, number>(); let n = 0
  for (const k0 of cueva[z]) {
    if (comp.has(k0) || !libre(k0)) continue
    n++; comp.set(k0, n); const cola = [k0]
    while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (cueva[z].has(v) && !comp.has(v) && libre(v)) { comp.set(v, n); cola.push(v) } } }
  }
  let quitadas = 0
  for (const k of cueva[z]) {
    if (libre(k) || (z === 11 && lago.has(k)) || (z === 12 && pozo.has(k))) continue
    const [x, y] = de(k); const vec = new Set(N4.map(([dx, dy]) => comp.get(k2(x + dx, y + dy))).filter(c => c !== undefined))
    if (vec.size < 2) continue
    const t = T(x, y, z)!; const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !flags(i.id).unpass || flags(i.id).bank)
    quitadas += antes - t.items.length
  }
  suma('deco_cueva_quitada', quitadas)
  if (!quitadas) break
}

// ══ 3. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const NO_SUELTO = ['edificio', 'faro', 'muralla', 'rampa', 'ruina']
const sueloLibre7 = (k: string) => tierra.has(k) && !escarpa.has(k) && !meseta(k) && !NO_SUELTO.includes(plano7.get(k) ?? '') && pisaP(k)
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  if (z === 6) return cima(k) && plano6.get(k) !== 'faro'
  return sueloLibre7(k) && !caminos7.has(k) && !calles.has(k) && (!dentroR(CIUDAD, x, y, 0) || !edificios.some(r => dentroR(r, x, y, 1)))
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !dentroR(CIUDAD, x, y, 1) && !junto(x, y, 1, (a, b) => caminos7.has(k2(a, b)) || calles.has(k2(a, b)) || reservado.has(k3(a, b, z)) || plano7.get(k2(a, b)) === 'rampa')
const biomaZ = (k: string, z: number) => z === 6 ? BIOMA[mesetaDe.get(k) ?? 'meseta'] : biomaDe(k)
for (const z of [7, 6]) for (const k of z === 7 ? [...tierra] : [...plano6.keys()]) {
  const [x, y] = de(k)
  if (!libreZ(x, y, z)) continue
  const id = decoBioma(biomaZ(k, z), x, y, ctx(k, bloqueable(x, y, z)), Math.random(), (z === 7 ? plano7 : plano6).get(k)!)
  if (id && objetos.has(id)) { poner(x, y, z, id); suma(`deco_z${z}`); if (flags(id).light) LUCES.push([x, y, z]) }
}
// Despejar: si la vegetación dejó encerrado algo de los pisos 7 o 6, se quita la deco que bloquea junto a ello
for (const z of [7, 6]) {
  const pisaZ = (x: number, y: number) => { const t = T(x, y, z); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
  for (let vuelta = 0; vuelta < 6; vuelta++) {
    const raices = z === 7 ? [de(ORIGEN7)] : RAMPAS.map(rp => rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1] : [rp.p[0] + 1, rp.p[1]]) as [number, number][]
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
// Nodos de «recoger» (misiones/datos_umbral.lua los lee de umbral/plano.lua)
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
    if (z === 6 && (!cima(k2(x, y)) || plano6.get(k2(x, y)) === 'faro')) continue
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
nodos('pieza_lente', 14958, 'Recogiendo una pieza de lente', 3, cerca(CAMPO_CONCLAVE, 26), 7, 5, undefined, 'pieza de lente del Cónclave')
nodos('pieza_lente', 14958, 'Recogiendo una pieza de lente', 4, (x, y) => (zn('conclave')(x, y) || zn('llanos')(x, y)) && lejosCiudad(x, y), 7, 14, undefined, 'pieza de lente del Cónclave')
nodos('lista_final', 9169, 'Leyendo las listas del Cónclave', 4, cerca(CAMPO_CONCLAVE, 22), 7, 4, undefined, 'arcón del Cónclave')
nodos('cuaderno_buscador', 9169, 'Buscando el cuaderno de Damián', 1, (x, y) => zn('bosque')(x, y) && lejosCiudad(x, y), 7, 4, undefined, 'arcón de un Buscador')
nodos('carbon_vivo', 5840, 'Recogiendo carbón vivo', 4, () => true, 9, 6, cueva[9], 'veta de carbón vivo')
nodos('carbon_vivo', 5840, 'Recogiendo carbón vivo', 2, () => true, 10, 6, cueva[10], 'veta de carbón vivo')
nodos('hongo_ceniza', 3918, 'Cortando un hongo de ceniza', 10, zn('bosque'), 7, 10, undefined, 'hongo de ceniza')
nodos('cuaderno_barca', 9169, 'Leyendo el cuaderno de la barca', 6, (x, y) => zn('playa')(x, y) && (aguaD.get(k2(x, y)) ?? 99) <= 8 && lejosCiudad(x, y), 7, 20, undefined, 'arcón de una barca quemada')
nodos('ceniza_gris', 2140, 'Recogiendo ceniza gris', 10, (x, y) => zn('grieta')(x, y) && lejosCiudad(x, y), 7, 10, undefined, 'ceniza gris')
nodos('estela_turnos', 1992, 'Leyendo la estela de los turnos', 6, mz6('meseta'), 6, 12, undefined, 'estela de los turnos')
{ // el sello de la Guardia (T7): en un altar junto a la Madre del Carbón, en el Nido
  const cand = [...cueva[12]].map(de).filter(([x, y]) => !pozo.has(k2(x, y)) && Math.hypot(x - MADRE[0], y - MADRE[1]) >= 3 && Math.hypot(x - MADRE[0], y - MADRE[1]) <= 6 && soloSuelo(x, y, 12) && !reservado.has(k3(x, y, 12)))
  if (!cand.length) throw new Error('sin sitio para el sello de la Guardia')
  const [x, y] = cand[0]; poner(x, y, 12, 2049); reservar(x, y, 12, 1)
  NODOS.sello_guardia = { item: 2049, verbo: 'Despegando el sello de la Guardia', nombre: 'altar del sello', pos: [[x, y, 12]] }
}
NODOS.lente_umbral = { item: 20245, verbo: 'Examinando la lente del Umbral', nombre: 'lente del Umbral', pos: [FAROP.lente] }
for (const k of ['sello_guardia', 'lente_umbral']) if (!flags(NODOS[k].item).unmove) throw new Error(`nodo ${k}: ${NODOS[k].item} se puede mover`)

// los bordes de un suelo de losa sobre otro salen como pieza que no se pisa: fuera (calles, caminos, puentes y el suelo de
// dentro de la muralla que no es casa ni muro)
{
  let n = 0
  const dentro = [...celdas(interiorDe(CIUDAD)), ...celdas(PASO)].map(([x, y]) => k2(x, y)).filter(k => !['edificio', 'muralla'].includes(plano7.get(k) ?? ''))
  for (const k of [...calles, ...caminos7, ...dentro]) {
    const [x, y] = de(k); const t = T(x, y, 7); if (!t) continue
    const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass))
    n += antes - t.items.length
  }
  suma('orillas_duras_quitadas', n)
}
for (const rp of RAMPAS) { const [x, y] = rp.p; for (const [dx, dy] of rp.tipo === 'norte' ? [[0, 0], [0, 1], [0, 2], [-1, 2], [1, 2], [0, 3]] : [[0, 0], [-1, 0], [-2, 0], [-2, -1], [-2, 1], [-3, 0]]) suma('orillas_rampa', sinOrillaDura(x + dx, y + dy, 7)) }
// el brocal del pozo de los Túneles: sin orillas duras (se baja por el centro)
for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) suma('orillas_pozo', sinOrillaDura(BOCA[0] + dx, BOCA[1] + dy, 7))

// ══ 4. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 130, name: 'Umbral de Brasa' }, { id: 131, name: 'Guardia de la Grieta' }, { id: 132, name: 'Playa Negra' }, { id: 133, name: 'Llanos de Ceniza' },
  { id: 134, name: 'Bosque Calcinado' }, { id: 135, name: 'Sendas del Conclave' }, { id: 136, name: 'Campos de Escoria' }, { id: 137, name: 'Meseta del Umbral' },
  { id: 138, name: 'Tuneles del Carbon Vivo' }, { id: 139, name: 'La Grieta' },
]
const ZID: Record<string, number> = { pueblo: 131, playa: 132, llanos: 133, bosque: 134, conclave: 135, escoria: 136, meseta: 137, grieta: 139 }
for (const k of tierra) { const [x, y] = de(k); if (pisaP(k) || NO_SUELTO.includes(plano7.get(k) ?? '') || plano7.get(k) === 'lava') mut.addTileZone(x, y, 7, ZID[zona.get(k)!] ?? 130) }
for (const k of plano6.keys()) { if (!cima(k) && plano6.get(k) !== 'faro') continue; const [x, y] = de(k); mut.addTileZone(x, y, 6, 137) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 138) }
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) { if (zx.some((e: any) => e.id === z.id && e.name !== z.name)) throw new Error(`zona ${z.id} ya existe con otro nombre`); if (!zx.some((e: any) => e.id === z.id)) zx.push(z) }

// ══ 5. BFS 3D desde el templo (el Portal 2 de la región 8 lo pone Lua: cuenta como un paso; la compuerta, como suelo) ══
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const R8 = JSON.parse(leer(path.join(DIR, 'construccion.json'))).mesetas
if (!R8?.portal2) throw new Error('construccion.json sin la sección «mesetas» (región 8)')
saltos.set(k3(...(R8.portal2 as P)), R8.llegada_patio); saltos.set(k3(...(R8.portal_vuelta as P)), R8.llegada_vigilia)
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
if (process.env.REJILLA) { const [x0, y0, x1, y1, z] = process.env.REJILLA.split(',').map(Number); for (let y = y0; y <= y1; y++) { let l = ''; for (let x = x0; x <= x1; x++) { const t = T(x, y, z); l += !t ? ' ' : transitable(x, y, z) ? (pasos.has(k3(x, y, z)) ? '.' : 'o') : saltos.has(k3(x, y, z)) ? 'S' : '#' } console.log('R', String(y).padStart(4), l) } if (process.env.SOLO) process.exit(0) }
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, 'pasos', pasos.get(k3(x, y, z)), JSON.stringify(T(x, y, z)?.items.map((i: any) => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'unmove'].includes(k))]))) }

// ══ 6. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const fallosSpawn: string[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(CIUDAD, x, y, 10) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || !sueloLibre7(k2(x, y)) || !dentroR(CAJA, x, y) || dentroR(PASO, x, y, 6) || puente.has(k2(x, y)))) return false
  if (z === 6 && (!cima(k2(x, y)) || reservado.has(k3(x, y, 6)) || Math.hypot(x - FARO[0], y - FARO[1]) < 9)) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  fallosSpawn.push(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`); return false
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 9], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [FARO[0], FARO[1], 12],
  [FUNDIDOR[0], FUNDIDOR[1], 11], [CAMPO_CONCLAVE.cx, CAMPO_CONCLAVE.cy, 5], ...RAMPAS.map(rp => [rp.p[0], rp.p[1], 5] as [number, number, number])]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || LINTERNAS.some(p => p.pos[2] === z && Math.hypot(jx - p.pos[0], jy - p.pos[1]) < 4)) continue
    if (caminos7.has(k2(jx, jy)) && z === 7) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Llanos de Ceniza (90-92) y Playa Negra (90-92)
rejilla(22, 7, zn('llanos'), () => pick([['Sabueso de Ceniza', 0.4], ['Bestia de Brasa', 0.35], ['Elector del Conclave', 0.25]]), () => 2)
rejilla(22, 7, zn('playa'), () => pick([['Reptante de Magma', 0.4], ['Bestia de Brasa', 0.35], ['Sabueso de Ceniza', 0.25]]), () => 2)
// Bosque Calcinado (92-95), Sendas del Cónclave (93-96), Campos de Escoria (94-97) y los labios de la Grieta (95-98)
rejilla(22, 7, zn('bosque'), () => pick([['Hongo de Ceniza', 0.35], ['Sabueso de Ceniza', 0.35], ['Bestia de Brasa', 0.3]]), () => 2)
rejilla(20, 7, zn('conclave'), () => pick([['Elector del Conclave', 0.45], ['Portaantorchas del Conclave', 0.35], ['Hongo de Ceniza', 0.2]]), () => 2)
rejilla(22, 7, zn('escoria'), () => pick([['Golem de Escoria', 0.4], ['Reptante de Magma', 0.35], ['Portaantorchas del Conclave', 0.25]]), () => 2)
rejilla(16, 7, zn('grieta'), () => pick([['Acechador de la Grieta', 0.45], ['Igneo del Umbral', 0.35], ['Golem de Escoria', 0.2]]), () => 2)
// la Meseta del Umbral (piso 6, 96-100)
rejilla(18, 6, mz6('meseta'), () => pick([['Custodio de Basalto', 0.45], ['Igneo del Umbral', 0.35], ['Portaantorchas del Conclave', 0.2]]), () => 2)
// Túneles del Carbón Vivo: densidad por piso 4 · 5 · 5,5 · 5,5 · ≤ 12 en el Nido (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Gusano de Lava', 'Hongo de Ceniza', 'Gusano de Lava'], 9: ['Gusano de Lava', 'Golem de Escoria', 'Gusano de Lava'], 10: ['Golem de Escoria', 'Custodio de Basalto', 'Gusano de Lava'], 11: ['Acechador de la Grieta', 'Igneo del Umbral', 'Acechador de la Grieta'], 12: ['Acechador de la Grieta', 'Custodio de Basalto', 'Acechador de la Grieta'] }
const DENS: Record<number, number> = { 8: 4, 9: 5, 10: 5.5, 11: 5.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'La Forja Vieja') return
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
const fallos: string[] = [...fallosSpawn]
const debe = (nombre: string, p: P, ady = false) => { if (pasosA(p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
const cerca2 = (p: P) => { let m = 1e9; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) m = Math.min(m, pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9); return m }
for (const [n, p] of Object.entries(NPC)) if (cerca2(p) >= 1e9) fallos.push(`NPC ${n}: no se llega a 2 casillas (${p})`)
debe('hogar (posada)', HOGAR); debe('atril', TABLON, true); debe('Puerta del Sello', FAROP.puerta); debe('salida del Sello', FAROP.salida)
for (const p of COMPUERTA) debe(`compuerta ${p}`, p)
debe('Fundidor', FUNDIDOR); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de los Túneles', [BOCA[0], BOCA[1] + 1, 7]); debe('Madre del Carbón', MADRE)
for (const p of LINTERNAS) debe(`linterna ${p.pos}`, p.pos, true)
for (const [n, p] of Object.entries(FAROP)) debe(`Faro del Umbral: ${n}`, p, n !== 'puerta' && n !== 'salida')
for (const rp of RAMPAS) debe(`rampa ${rp.nombre}`, [rp.p[0], rp.p[1], 7])
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`túneles z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === LAGO ? 8 : s.c === POZO_C ? -5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (const [n, m] of Object.entries(MOJONES)) if (!junto(m[0], m[1], 6, (x, y) => pasos.has(k3(x, y, m[2])))) fallos.push(`mojón ${n} sin casillas alcanzables cerca (${m})`)
// sin la compuerta del Portillo de Basalto no se llega al Umbral
{
  const sinPaso = bfs(TEMPLO, new Set(COMPUERTA.map(p => p.join(','))))
  if ([...tierra].some(k => { const [x, y] = de(k); return x > COMPUERTA[0][0] && sinPaso.has(k3(x, y, 7)) })) fallos.push('se llega al Umbral sin cruzar la compuerta del Portillo de Basalto')
}
// sin los puentes no se cruza la Grieta (la lava no se pisa)
{
  const sinPuentes = bfs([NPC.Odila[0], NPC.Odila[1] + 3, 7], new Set([...puente].filter(k => franja(GRIETA, 5.2).has(k)).map(k => `${k},7`)), (x, y, z) => z === 7)
  if ([...tierra].some(k => { const [x, y] = de(k); return zona.get(k) === 'escoria' && sinPuentes.has(k3(x, y, 7)) })) fallos.push('se cruza la Grieta sin los puentes')
}
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Sabueso de Ceniza': 14, 'Bestia de Brasa': 10, 'Elector del Conclave': 12, 'Gusano de Lava': 10, 'Custodio de Basalto': 12,
  'Igneo del Umbral': 10, 'Golem de Escoria': 10, 'Reptante de Magma': 8, 'Portaantorchas del Conclave': 8, 'Hongo de Ceniza': 8, 'Acechador de la Grieta': 8 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0, sueltas6 = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
for (const k of plano6.keys()) { const [x, y] = de(k); if (cima(k) && transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const ramp = (n: number) => { const rp = RAMPAS[n]; return pasosA(rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6]) }
const medidas = {
  portal2: pasosA(R8.portal2), portillo: pasosA(COMPUERTA[2]), puerta_oeste: pasosA([1988, 650, 7]), plaza: pasosA([2045, 650, 7], true), posada: cerca2(NPC.Brigida), atril: pasosA(TABLON, true),
  llanos: pasosA([1900, 700, 7], true), playa: pasosA([1990, 790, 7], true), bosque: pasosA([1880, 420, 7], true), conclave: pasosA([CAMPO_CONCLAVE.cx, CAMPO_CONCLAVE.cy + 8, 7], true),
  puente_guardia: pasosA([2152, 650, 7], true), escoria: pasosA([2300, 680, 7], true), meseta_sur: ramp(0), meseta_este: ramp(1), faro: pasosA(FAROP.puerta), fundidor: pasosA(FUNDIDOR),
  boca_tuneles: pasosA([BOCA[0], BOCA[1] + 1, 7]), tuneles_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), tuneles_z10: pasosA([FORJA_C[0], FORJA_C[1] - 3, 10], true),
  tuneles_z11: pasosA([LAGO[0], LAGO[1] + 8, 11], true), tuneles_z12: pasosA([POZO_C[0], POZO_C[1] - 5, 12], true),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`Portillo ${COMPUERTA[2]}; rampas ${RAMPAS.map(r => r.p.join(',')).join(' · ')}; linternas ${LINTERNAS.map(s => s.pos.join(',')).join(' · ')}; faro ${JSON.stringify(FAROP)}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [UMBRAL]: Umbral de Brasa, region 90-100 en la costa continental (tools/map-editor/scripts/construir_umbral.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-UMBRAL-${f}`))
  console.log(`respaldo: ${resp}/${marca}-UMBRAL-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('um-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'um-posada', nombre: 'Guardia de la Grieta: posada La Vigía (Brígida)', tipo: 'posada', semillas: [pt([2011, 644])], npc: [{ nombre: 'Brigida', pos: pt(NPC.Brigida) }], libres: [{ nombre: 'hogar de la Guardia', pos: pt(HOGAR) }] },
  { id: 'um-botica', nombre: 'Guardia de la Grieta: botica (Rosalía)', tipo: 'tienda', semillas: [pt([2030, 640])], npc: [{ nombre: 'Rosalia', pos: pt(NPC.Rosalia) }] },
  { id: 'um-almacen', nombre: 'Guardia de la Grieta: almacén (Ezequiel)', tipo: 'tienda', semillas: [pt([2008, 658])], npc: [{ nombre: 'Ezequiel', pos: pt(NPC.Ezequiel) }] },
)
inter.origenes_extra = [...(inter.origenes_extra ?? []).filter((o: any) => o.nombre !== 'Plaza de la Guardia'), { nombre: 'Plaza de la Guardia', ...pt([2045, 650, 7]) }]
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const caja6 = (n: string) => { let x0 = 1e9, y0 = 1e9, x1 = 0, y1 = 0; for (const [k, m] of mesetaDe) if (m === n && cima(k)) { const [x, y] = de(k); x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y) } return [x0, y0, x1, y1, 6] }
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  guardia: [CIUDAD.x0, CIUDAD.y0, CIUDAD.x1, CIUDAD.y1, 7], puerta_oeste: [1976, 642, 1996, 658, 7], plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7],
  campamento: [CAMPO_CONCLAVE.cx - 10, CAMPO_CONCLAVE.cy - 10, CAMPO_CONCLAVE.cx + 10, CAMPO_CONCLAVE.cy + 10, 7], meseta: caja6('meseta'),
  faro: [FARO[0] - 7, FARO[1] - 7, FARO[0] + 7, FARO[1] + 7, 6],
  tuneles: [CUEVA[9].salas[0].c[0] - 30, CUEVA[9].salas[0].c[1] - 30, CUEVA[9].salas[0].c[0] + 30, CUEVA[9].salas[0].c[1] + 30, 9],
  ...Object.fromEntries(Object.entries(MOJONES).map(([n, [x, y, z]]) => [`mojon_${n}`, [x - 6, y - 6, x + 6, y + 6, z]])),
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.umbral = {
  caja: CAJA, caja_mar: CAJA_MAR, ciudad: CIUDAD, pueblo: H, npc: NPC, hogar: HOGAR, tablon: TABLON, llama: LLAMA, grieta: GRIETA,
  faro: FAROP, rampas: RAMPAS, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA,
  linternas: LINTERNAS, fundidor: FUNDIDOR, madre: MADRE, paso: PASO, compuerta: COMPUERTA, campamento: CAMPO_CONCLAVE,
  ruinas: RUINAS, nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_umbral.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos del Umbral de Brasa (maps/vigilia/construccion.json, sección «umbral») para los scripts del servidor.\n` +
  `UmbralPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, llama = ${lua([LLAMA[0], LLAMA[1], 7])},\n` +
  `\tportal_camara = ${lua(FAROP.puerta)}, salida_camara = ${lua(FAROP.salida)}, faro_placa = ${lua(FAROP.placa)}, faro_lente = ${lua(FAROP.lente)}, faro_brasero = ${lua(FAROP.brasero)},\n` +
  `\tfundidor = ${lua(FUNDIDOR)}, madre = ${lua(MADRE)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tcompuerta = ${lua(COMPUERTA)}, este_paso = ${lua([COMPUERTA[2][0] + 2, COMPUERTA[2][1], 7])}, oeste_paso = ${lua([COMPUERTA[2][0] - 2, COMPUERTA[2][1], 7])},\n` +
  `\tcaja = ${lua([CAJA.x0, CAJA.y0, CAJA.x1, CAJA.y1])}, ciudad = ${lua([CIUDAD.x0 - 4, CIUDAD.y0 - 4, CIUDAD.x1 + 4, CIUDAD.y1 + 4])},\n` +
  `\tlinternas = ${lua(LINTERNAS.map(p => [p.pos[0], p.pos[1], p.pos[2], p.zona]))},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(UmbralPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
