// RUINAS DE ARDAMAR: región 9 (nivel 80-90), la segunda de la COSTA CONTINENTAL, al OESTE de las Mesetas del Viento Roto
// (x 560-1179, y 260-840; el mar se pinta hasta y 880). Plano v1 (vault OT-MMO/mapas/region-9/plano.md) con sus
// «Decisiones tomadas (revisables)»: se llega A PIE desde Rocavento por el Camino de Ardamar y el Paso del Derrumbe (una
// garganta nueva en las Escarpas del oeste de la región 8, con una compuerta que pone Lua: solo tras T12 de la región 8,
// storage 47343); después, barco Salmuera ↔ Puerta Vieja. Ardamar es la capital de la Regencia: la ciudad baja viva
// (Puerta Vieja, muralla de mármol, puerto y espigón con el Faro de la Corona) y la Ciudad Alta en ruinas sobre la Colina de
// la Corona (piso 6) con el Palacio de las Voces (plantilla instanciada, construir_palacio.mts). Regla «la Voz del Regente»
// (Decretos y Pendones, ardamar/decretos.lua). Modelo: construir_mesetas.mts (mismas piezas, mismo orden, mismas
// comprobaciones; el núcleo de Puerta Vieja es la rejilla de Rocavento desplazada (-586, +38), con otros muros, calles y
// edificios). Se aplica UNA vez sobre el mapa que ya trae [MESETAS] (marca «[ARDAMAR]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_ardamar.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/ardamar/plano.lua (puntos, pendones, nodos y áreas de los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. El mar y la costa, las Escarpas (montaña gris en los pisos 7 y 6) al norte, al oeste y al este, la Colina de la
//      Corona (montaña en el 7, planicie en el 6) y las zonas Costa de la Corona, Viñedos Muertos, Campiña del Ocaso,
//      Arrabales, Coto Real y el espigón. Paleta «ardamar_*» (el otoño que no termina).
//   2. El Paso del Derrumbe (también en las Escarpas de la región 8). Puerta Vieja: muralla de mármol con cuatro puertas,
//      posada La Corona Caída (zona protegida, hogar n.º 11), Cancillería, archivo, cuartel, armería, botica, mojón,
//      capilla, lonja, almacén, Plaza de la Fuente con atril y 25 casas; el puerto con el muelle de la Liga y el espigón con
//      el Faro de la Corona (placa de cadencia).
//   3. Rampas de la Colina, la Ciudad Alta (Avenida de las Estatuas, Plaza de las Proclamas, ruinas, el Palacio de las
//      Voces con su puerta), los Arrabales en ruinas, los lagares de los Viñedos, el campamento de los Penitentes, 9 Pendones.
//   4. Catacumbas de los Jurados (pisos 8-12): el trazado de la Sima del Eco girado 180°, con la boca en un mausoleo de la
//      Campiña, la Sala del Escrutinio (10, campamento), el Osario Inundado (11), la Cripta del Primer Jurado (12) y la
//      cuerda de solo subida (11 → Coto Real).
//   5. Nodos de misiones, zonas 120-129, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo con el
//      Portal 2 de la región 8 y la compuerta: sin compuerta no se llega a Ardamar).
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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/ardamar/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261101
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
if (!map.rawDescriptions.some((d: string) => d.includes('[MESETAS]'))) { console.error(`${MAPA} no tiene [MESETAS]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[ARDAMAR]'))) { console.error(`${MAPA} ya tiene las Ruinas de Ardamar. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Ruinas de Ardamar')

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

// ══ 0. Puntos y geometría (vault: region-9/plano.md §1-§5 y «Decisiones tomadas») ═════════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(560, 260, 1179, 840)                    // decisión 1: al oeste de las Mesetas (x 1180-1780)
const CAJA_MAR = rect(560, 260, 1179, 880)                // el mar llega a y 880 (como en la región 8)
const CIUDAD = rect(790, 600, 1020, 760)                  // Puerta Vieja, la ciudad baja de Ardamar (decisión 4)
const PUERTO = rect(786, 761, 1024, 796)                  // el puerto, al sur de la muralla (losa)
const MUELLE = rect(850, 797, 854, 808)                   // el muelle de la Liga (tablones sobre el mar)
const FARO: [number, number] = [930, 860]                 // Faro de la Corona, en la punta del espigón (decisión 11)
const ESPIGON: [number, number][] = [[930, 797], [930, 854]]
const BOCA: [number, number] = [680, 640]                 // Catacumbas: el mausoleo de la Campiña (§5.1)
const MAUSOLEO = rect(675, 635, 685, 645)
// el Paso del Derrumbe (decisión 2): garganta de 5 de ancho por las Escarpas de las dos regiones; la compuerta (Lua,
// actionid 45420 en el suelo) en x 1183, dentro de lo que era la Escarpa de las Mesetas
const PASO = rect(1140, 558, 1212, 562)
const COMPUERTA: P[] = [558, 559, 560, 561, 562].map(y => [1183, y, 7] as P)
// la orilla: y de la costa para cada x (se deforma con ruido)
const COSTA: [number, number][] = [[560, 806], [620, 818], [680, 802], [740, 812], [786, 800], [1024, 800], [1060, 812], [1110, 804], [1150, 816], [1179, 808]]
const costaY = (x: number) => { for (let i = 0; i < COSTA.length - 1; i++) { const [a, ya] = COSTA[i], [b, yb] = COSTA[i + 1]; if (x >= a && x <= b) return ya + (yb - ya) * (x - a) / (b - a) } return COSTA[COSTA.length - 1][1] }
const enEspigon = (x: number, y: number) => Math.abs(x - ESPIGON[0][0]) <= 1 && y >= ESPIGON[0][1] && y <= ESPIGON[1][1]
const enTierra = (x: number, y: number) => {
  if (dentroR(CIUDAD, x, y, 4)) return true
  if (enEspigon(x, y) || Math.hypot(x - FARO[0], y - FARO[1]) <= 5.2 || dentroR(MUELLE, x, y)) return true
  if (x >= PUERTO.x0 && x <= PUERTO.x1 && y >= PUERTO.y0) return y <= PUERTO.y1
  return y < costaY(x) + (ruido(x, y, 15, 5) - 0.5) * 24 + (ruido(x, y, 4, 6) - 0.5) * 6
}
// las Escarpas: montaña gris al norte, al oeste y al este (el este pega con las Escarpas de las Mesetas)
const escarpaDe = (x: number, y: number) => { const a = 13 + (ruido(x, y, 9, 31) - 0.5) * 10 + (ruido(x, y, 3, 32) - 0.5) * 3; return y - CAJA.y0 < a || x - CAJA.x0 < a || CAJA.x1 - x < a }
// la Colina de la Corona (piso 6; montaña en el 7): la Ciudad Alta
const MESETAS: Record<string, [number, number][]> = {
  colina: [[792, 334], [870, 322], [960, 326], [1028, 342], [1040, 420], [1032, 500], [1012, 566], [930, 584], [860, 584], [804, 562], [784, 484], [778, 404]],
}
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 37) - 0.5) * 10 + (ruido(x, y, 3, 47) - 0.5) * 3, y + (ruido(x, y, 9, 38) - 0.5) * 10 + (ruido(x, y, 3, 48) - 0.5) * 3)
const RAMPAS: { nombre: string; meseta: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida de la Puerta de la Corona', meseta: 'colina', tipo: 'norte', p: [879, 584] },
  { nombre: 'subida del Coto', meseta: 'colina', tipo: 'este', p: [782, 452] },
  { nombre: 'subida de los Viñedos', meseta: 'colina', tipo: 'norte', p: [1004, 566] },
]
// Puerta Vieja: el núcleo es la rejilla de Rocavento (región 8) desplazada (-586, +38); X9/Y9 llevan las piezas de la
// posada y de las tiendas (que en Rocavento venían de Candela Baja con X/Y) a su sitio aquí
const X9 = (x: number) => x - 1276, Y9 = (y: number) => y - 807
const H = {
  calleReal: rect(791, 683, 1019, 685), calleSur: rect(791, 695, 1019, 697), calleCorona: rect(904, 653, 906, 759), calleNorte: rect(878, 601, 880, 682),
  plaza: rect(900, 686, 911, 697),
  posada: rect(858, 666, 876, 682), puertaPosada: [867, 682] as [number, number],
  archivo: rect(884, 668, 898, 682), puertaArchivo: [891, 682] as [number, number],
  botica: rect(920, 670, 932, 682), puertaBotica: [926, 682] as [number, number],
  cuartel: rect(909, 660, 917, 668), puertaCuartel: [909, 664] as [number, number],
  armeria: rect(890, 700, 900, 710), puertaArmeria: [895, 700] as [number, number],
  mojon: rect(932, 706, 940, 714), puertaMojon: [936, 706] as [number, number],
  cancilleria: rect(892, 634, 916, 652), puertaCancilleria: [905, 652] as [number, number],
  capilla: rect(794, 640, 808, 656), puertaCapilla: [808, 648] as [number, number],
  lonja: rect(952, 700, 972, 720), puertaLonja: [952, 710] as [number, number],
  almacen: rect(794, 702, 808, 716), puertaAlmacen: [808, 709] as [number, number],
  casitas: [
    [rect(858, 700, 866, 708), [862, 700]], [rect(874, 700, 882, 708), [878, 700]], [rect(912, 701, 920, 709), [916, 701]],
    [rect(818, 632, 828, 641), [823, 641]], [rect(834, 632, 844, 641), [839, 641]], [rect(854, 634, 864, 644), [859, 644]], [rect(926, 634, 936, 644), [931, 644]],
    [rect(944, 632, 954, 641), [949, 641]], [rect(964, 632, 974, 641), [969, 641]], [rect(980, 632, 990, 641), [985, 641]],
    [rect(816, 650, 826, 660), [826, 655]], [rect(816, 666, 826, 676), [826, 671]], [rect(816, 702, 826, 712), [826, 707]], [rect(816, 720, 826, 730), [826, 725]],
    [rect(834, 732, 844, 742), [839, 732]], [rect(854, 732, 864, 742), [859, 732]], [rect(874, 732, 884, 742), [879, 732]], [rect(914, 732, 924, 742), [919, 732]],
    [rect(934, 732, 944, 742), [939, 732]],
    [rect(980, 650, 990, 660), [980, 655]], [rect(980, 702, 990, 712), [980, 707]], [rect(980, 722, 990, 732), [980, 727]],
    // de Ardamar (fuera de la rejilla de Rocavento): norte, sur y oeste
    [rect(996, 610, 1012, 622), [1004, 622]], [rect(996, 740, 1012, 752), [1004, 740]], [rect(794, 724, 808, 738), [808, 731]],
  ] as [R, [number, number]][],
}
const PUERTAS_MURO = { oeste: rect(790, 683, 790, 685), este: rect(1020, 683, 1020, 685), norte: rect(878, 600, 880, 600), sur: rect(904, 760, 906, 760) }
const FUENTE: [number, number] = [907, 691]                // la fuente de la plaza (en Rocavento, el brasero)
const TABLON: P = [902, 687, 7]
const TABLON_DECRETOS: P = [910, 688, 7]                  // tablón de los decretos de la Cancillería (cartel)
const HOGAR: P = [872, 678, 7]
const NPC: Record<string, P> = {
  Leonor: [864, 671, 7], Matilde: [891, 674, 7], Ramiro: [913, 664, 7], Ines: [926, 674, 7], Bernardo: [895, 705, 7], Vera: [936, 710, 7],
  Fabian: [903, 692, 7], Clemente: [904, 639, 7], Rodrigo: [852, 800, 7],
}
// caminos (terracota, 3 de ancho); los últimos 60-100 pasos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; suelo?: string }[] = [
  { nombre: 'Camino de Ardamar', pts: [[1021, 684], [1060, 672], [1100, 640], [1130, 600], [1150, 562], [1176, 560]], radio: 1.1, suelo: 'ancient paving' },
  { nombre: 'Camino de los Lagares', pts: [[1060, 672], [1100, 720], [1130, 770]], radio: 1.0 },
  { nombre: 'Camino de la Campiña', pts: [[789, 684], [750, 690], [700, 668], [680, 648]], radio: 1.1, suelo: 'ancient paving' },
  { nombre: 'Senda del Coto', pts: [[750, 690], [730, 620], [700, 540], [690, 470]], radio: 1.0 },
  { nombre: 'Senda de la Colina', pts: [[730, 620], [760, 520], [778, 454]], radio: 1.0 },
  { nombre: 'Calzada de la Corona', pts: [[879, 599], [879, 590]], radio: 1.1, suelo: 'ancient paving' },
  { nombre: 'Senda de los Viñedos', pts: [[1060, 672], [1030, 610], [1006, 572]], radio: 1.0 },
  { nombre: 'Camino del Puerto', pts: [[905, 761], [905, 790]], radio: 1.1, suelo: 'gray stone tiles' },
]
// la Ciudad Alta (piso 6): el Palacio de las Voces, la Avenida de las Estatuas y la Plaza de las Proclamas
const PALACIO = rect(882, 344, 930, 380)                  // muralla de mármol, puerta al sur (905-907)
const PORTAL_PALACIO: P = [906, 360, 6]                   // la Puerta del Palacio (portal de la dungeon, lo pone Lua)
const AVENIDA = rect(905, 381, 907, 580)
const PLAZA_PROC = { cx: 906, cy: 470, r: 10 }
const ATRILES: P[] = [[898, 463, 6], [914, 463, 6], [898, 477, 6], [914, 477, 6]]
const CHAMBELAN: P = [906, 470, 6]                         // jefe de mundo de la Plaza de las Proclamas (S13)
const ESTATUAS_AV: P[] = [395, 411, 427, 495, 511, 527].flatMap(y => [[902, y, 6], [910, y, 6]] as P[])
const CAMPO_PENITENTES = { cx: 760, cy: 736, r: 5 }        // campamento de los Penitentes del Cónclave (Arrabales)
const PENDONES_DEF: { zona: string; p: P }[] = [
  { zona: 'vinedos', p: [1100, 520, 7] }, { zona: 'vinedos', p: [1090, 740, 7] },
  { zona: 'campina', p: [700, 720, 7] }, { zona: 'campina', p: [640, 600, 7] },
  { zona: 'arrabales', p: [770, 620, 7] }, { zona: 'arrabales', p: [1040, 744, 7] },
  { zona: 'coto', p: [672, 420, 7] }, { zona: 'colina', p: [850, 420, 6] }, { zona: 'colina', p: [980, 480, 6] },
]
const BARCAS: [number, number][] = [[600, 812], [700, 806], [760, 810], [1050, 808], [1120, 806], [1160, 812]]
const RUINAS_N = 12, RUINAS_COLINA = 10, LAGARES = 3
const MOJONES: Record<string, P> = { vinedos: [1120, 600, 7], campina: [650, 760, 7], coto: [640, 380, 7], arrabales: [1046, 616, 7], colina: [960, 400, 6] }
// Catacumbas de los Jurados (pisos 8-12): la Sima del Eco (región 7) girada 180°: x' = 3010 - x, y' = 2335 - y
const MX = (x: number) => 3010 - x, MY = (y: number) => 2335 - y
const M2 = ([x, y]: [number, number]) => [MX(x), MY(y)] as [number, number]
type Sala = { nombre: string; c: [number, number]; r: number }
const SIMA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada del mausoleo', c: [2330, 1691], r: 4 }, { nombre: 'Atrio de los Nombres', c: [2305, 1673], r: 6.5 }, { nombre: 'sala de las lápidas', c: [2342, 1655], r: 6.5 },
      { nombre: 'hueco de las urnas', c: [2278, 1645], r: 6.5 }, { nombre: 'galería de los bustos', c: [2320, 1629], r: 6 }, { nombre: 'callejón del silencio', c: [2254, 1665], r: 5 },
      { nombre: 'la losa rota', c: [2296, 1609], r: 5 }],
    tuneles: [[[2330, 1691], [2318, 1683], [2305, 1673]], [[2330, 1691], [2338, 1673], [2342, 1655]], [[2305, 1673], [2290, 1657], [2278, 1645]], [[2342, 1655], [2330, 1641], [2320, 1629]],
      [[2278, 1645], [2264, 1655], [2254, 1665]], [[2278, 1645], [2286, 1625], [2296, 1609]], [[2320, 1629], [2308, 1617], [2296, 1609]]],
  },
  9: {
    salas: [{ nombre: 'Galerías de las Actas', c: [2290, 1643], r: 7.6 }, { nombre: 'actas del sur', c: [2266, 1669], r: 6.5 }, { nombre: 'actas del oeste', c: [2324, 1665], r: 6 },
      { nombre: 'actas del norte', c: [2274, 1609], r: 6.5 }, { nombre: 'actas hondas', c: [2324, 1619], r: 6 }, { nombre: 'callejón de los sellos', c: [2242, 1639], r: 4.5 }],
    tuneles: [[[2290, 1643], [2278, 1656], [2266, 1669]], [[2290, 1643], [2307, 1654], [2324, 1665]], [[2290, 1643], [2282, 1626], [2274, 1609]], [[2290, 1643], [2307, 1631], [2324, 1619]],
      [[2266, 1669], [2252, 1655], [2242, 1639]], [[2274, 1609], [2300, 1607], [2324, 1619]]],
  },
  10: {
    salas: [{ nombre: 'Sala del Escrutinio', c: [2270, 1625], r: 7.2 }, { nombre: 'escaño del este', c: [2234, 1649], r: 5 }, { nombre: 'escaño del oeste', c: [2306, 1649], r: 5 },
      { nombre: 'escaño del sur', c: [2270, 1663], r: 5 }, { nombre: 'escaño del norte', c: [2248, 1591], r: 5 }, { nombre: 'callejón de los votos', c: [2302, 1593], r: 4 }],
    tuneles: [[[2270, 1625], [2252, 1637], [2234, 1649]], [[2270, 1625], [2288, 1637], [2306, 1649]], [[2270, 1625], [2270, 1645], [2270, 1663]], [[2234, 1649], [2252, 1659], [2270, 1663]],
      [[2270, 1625], [2258, 1607], [2248, 1591]], [[2306, 1649], [2306, 1619], [2302, 1593]], [[2248, 1591], [2276, 1587], [2302, 1593]]],
  },
  11: {
    salas: [{ nombre: 'El Osario Inundado', c: [2240, 1603], r: 11 }, { nombre: 'paso del este', c: [2210, 1623], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [2202, 1581], r: 4.5 },
      { nombre: 'paso del norte', c: [2262, 1575], r: 4 }],
    tuneles: [[[2240, 1603], [2224, 1613], [2210, 1623]], [[2240, 1603], [2220, 1591], [2202, 1581]], [[2240, 1603], [2252, 1587], [2262, 1575]]],
  },
  12: {
    salas: [{ nombre: 'La Cripta del Primer Jurado', c: [2225, 1600], r: 10.5 }],
    tuneles: [],
  },
}
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {}
for (const z of [8, 9, 10, 11, 12]) CUEVA[z] = { salas: SIMA[z].salas.map(s => ({ ...s, c: M2(s.c) })), tuneles: SIMA[z].tuneles.map(t => t.map(M2)) }
const ENLACES: P[] = ([[2282, 1641, 8], [2318, 1625, 8], [2270, 1609, 9], [2320, 1621, 9], [2236, 1645, 10], [2250, 1593, 10], [2214, 1621, 11], [2260, 1577, 11]] as P[]).map(([x, y, z]) => [MX(x), MY(y), z] as P)
const CUERDA: P = [MX(2202), MY(1577), 11]
const SALIDA_CUERDA: P = [690, 470, 7]                    // la cuerda del Osario sale al Coto Real
const LAGO = CUEVA[11].salas[0].c, POZO_C = CUEVA[12].salas[0].c
const JURADO: P = [POZO_C[0], POZO_C[1] + 6, 12]          // jefe raro del piso 12 (cada 30 min)
const ESC_C = CUEVA[10].salas[0].c
if (BOCA[0] !== MX(2330) || BOCA[1] !== MY(1695)) throw new Error('la boca no coincide con la Sima girada')

// ══ 1. El mar, la costa, las Escarpas y la Colina ═════════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA_MAR)) for (const z of [5, 6, 7, 8, 9, 10, 11, 12]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA_MAR)) { if ((dentroR(CAJA, x, y, 0) || enEspigon(x, y) || Math.hypot(x - FARO[0], y - FARO[1]) <= 5.2 || dentroR(MUELLE, x, y)) && enTierra(x, y)) tierra.add(k2(x, y)); else mar.add(k2(x, y)) }
const ORIGEN7 = k2(905, 690)
{ // islotes sueltos: solo cuenta el trozo grande
  const vis = new Set([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !vis.has(v)) { vis.add(v); cola.push(v) } } }
  for (const k of [...tierra]) if (!vis.has(k)) { tierra.delete(k); mar.add(k); suma('islotes_quitados') }
}
const aguaD = new Map<string, number>()
for (const k of tierra) { const [x, y] = de(k); let d = 99; for (let r = 1; r <= 3 && d === 99; r++) for (let dy = -r; dy <= r && d === 99; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && mar.has(k2(x + dx, y + dy))) { d = r; break } aguaD.set(k, d) }
const escarpa = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (escarpaDe(x, y) && !dentroR(CIUDAD, x, y, 2) && !dentroR(PASO, x, y, 0)) escarpa.add(k) }
const mesetaDe = new Map<string, string>()
for (const k of tierra) { if (escarpa.has(k)) continue; const [x, y] = de(k); for (const [n, poly] of Object.entries(MESETAS)) if (enMeseta(poly, x, y) && (aguaD.get(k) ?? 99) > 6 && !dentroR(CIUDAD, x, y, 8)) mesetaDe.set(k, n) }
const meseta = (k: string) => mesetaDe.has(k)
const zonaDe = (x0: number, y0: number) => {
  const k = k2(x0, y0)
  if (dentroR(CIUDAD, x0, y0) || dentroR(PUERTO, x0, y0) || dentroR(MUELLE, x0, y0)) return 'pueblo'
  const m = mesetaDe.get(k); if (m) return m
  if (enEspigon(x0, y0) || Math.hypot(x0 - FARO[0], y0 - FARO[1]) <= 8) return 'faro'
  const x = x0 + (ruido(x0, y0, 34, 71) - 0.5) * 40 + (ruido(x0, y0, 9, 73) - 0.5) * 10, y = y0 + (ruido(x0, y0, 34, 72) - 0.5) * 40 + (ruido(x0, y0, 9, 74) - 0.5) * 10
  if (y > costaY(x0) - 34) return 'costa'
  if (dentroR(CIUDAD, x0, y0, 34) && y0 > 590) return 'arrabales'
  if (x > 1036) return 'vinedos'
  if (x < 790 && y < 590) return 'coto'
  return 'campina'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'ardamar_pueblo', costa: 'ardamar_costa', faro: 'ardamar_costa', vinedos: 'ardamar_vinedos', campina: 'ardamar_campina', coto: 'ardamar_coto', arrabales: 'ardamar_arrabales', colina: 'ardamar_colina' }
const biomaDe = (k: string) => { const z = zona.get(k)!; return z !== 'pueblo' && (aguaD.get(k) ?? 99) <= 2 ? 'ardamar_costa' : BIOMA[z] }
const ctx = (k: string, libre = true) => ({ agua: aguaD.get(k) ?? 99, pozos: false, libre })
const caminos7 = new Set<string>(), sueloCamino = new Map<string, string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) if (tierra.has(k) && !meseta(k) && !dentroR(CIUDAD, ...de(k), -1)) { caminos7.add(k); if (!sueloCamino.has(k)) sueloCamino.set(k, c.suelo ?? 'krailos dirt') }
for (const [x, y] of celdas(PASO)) if (x <= CAJA.x1 && tierra.has(k2(x, y))) { caminos7.add(k2(x, y)); sueloCamino.set(k2(x, y), 'krailos dirt') }
const calles = new Set<string>()
for (const r of [H.calleReal, H.calleSur, H.calleCorona, H.calleNorte, H.plaza]) for (const [x, y] of celdas(r)) if (tierra.has(k2(x, y))) calles.add(k2(x, y))
for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.archivo, H.botica, H.cuartel, H.armeria, H.mojon, H.cancilleria, H.capilla, H.lonja, H.almacen, ...H.casitas.map(c => c[0])]
for (const a of edificios) for (const b of edificios) if (a !== b && a.x0 <= b.x1 + 1 && b.x0 <= a.x1 + 1 && a.y0 <= b.y1 + 1 && b.y0 <= a.y1 + 1) throw new Error(`edificios pegados: ${JSON.stringify(a)} ${JSON.stringify(b)}`)
for (const r of edificios) if (!dentroR(interiorDe(CIUDAD), r.x0, r.y0) || !dentroR(interiorDe(CIUDAD), r.x1, r.y1)) throw new Error(`edificio fuera de la muralla: ${JSON.stringify(r)}`)
for (const r of edificios) for (const [x, y] of celdas(r)) if (calles.has(k2(x, y))) throw new Error(`edificio sobre una calle: ${JSON.stringify(r)}`)
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
for (const [x, y] of celdas(rect(MAUSOLEO.x0 - 2, MAUSOLEO.y0 - 2, MAUSOLEO.x1 + 2, MAUSOLEO.y1 + 2))) seco.add(k2(x, y))
for (const [x, y] of celdas(PUERTO)) seco.add(k2(x, y))
secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2); secoR(FARO[0], FARO[1], 6)
secoR(CAMPO_PENITENTES.cx, CAMPO_PENITENTES.cy, CAMPO_PENITENTES.r + 1)
for (const pd of PENDONES_DEF) if (pd.p[2] === 7) secoR(pd.p[0], pd.p[1], 2)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 3)
for (const k of seco) escarpa.delete(k)
const PIEDRA = 'mountain'
const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
for (const k of mar) plano7.set(k, 'sea')
for (const k of tierra) {
  const [x, y] = de(k)
  if (escarpa.has(k) || meseta(k)) { plano7.set(k, PIEDRA); continue }
  plano7.set(k, sueloBioma(biomaDe(k), x, y, ctx(k)))
}
for (const k of caminos7) if (plano7.has(k) && plano7.get(k) !== PIEDRA) plano7.set(k, sueloCamino.get(k)!)
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'gray stone tiles')
for (const [x, y] of celdas(H.plaza)) plano7.set(k2(x, y), 'white marble floor')
for (const [x, y] of celdas(PUERTO)) if (tierra.has(k2(x, y))) plano7.set(k2(x, y), 'gray stone tiles')
for (const k of tierra) { const [x, y] = de(k); if (enEspigon(x, y) && !dentroR(PUERTO, x, y)) plano7.set(k, 'stone floor') }
for (const [x, y] of celdas(MUELLE)) if (tierra.has(k2(x, y))) plano7.set(k2(x, y), 'wooden floor')
// la cima de la Colina (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado); solo el trozo grande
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
// la Avenida de las Estatuas y la Plaza de las Proclamas: terracota en la cima
for (const k of plano6.keys()) { const [x, y] = de(k); if (dentroR(AVENIDA, x, y) || Math.hypot(x - PLAZA_PROC.cx, y - PLAZA_PROC.cy) <= PLAZA_PROC.r) plano6.set(k, 'ancient paving') }
for (const k of escarpa) plano6.set(k, PIEDRA)
// conectividad del piso 7: los trozos sueltos se unen con un paso o se vuelven montaña (nunca se cava la Colina)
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
    for (const k of paso) if (plano7.has(k) && !pisaP(k) && tierra.has(k)) { plano7.set(k, 'krailos dirt'); escarpa.delete(k); plano6.delete(k); suma('pasos_abiertos') }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
suma('casillas_z7_tierra', tierra.size); suma('mar_z7', mar.size); suma('escarpa', escarpa.size); suma('cima_z6', [...plano6.values()].filter(s => s !== PIEDRA).length)
// 1.2 El Paso del Derrumbe en las Escarpas de las Mesetas (región 8): fuera la montaña del 7 y del 6 en la garganta
{
  let n = 0
  for (const [x, y] of celdas(PASO)) {
    if (x <= CAJA.x1) continue
    if (!T(x, y, 7)) throw new Error(`(${x},${y},7): el Paso del Derrumbe no encuentra la Escarpa de las Mesetas`)
    suelo(x, y, 7, 'dirt'); n++
    if (T(x, y, 6)) { map.tiles.delete(tileKey(x, y, 6)); suma('paso_z6_quitadas') }
  }
  suma('paso_mesetas', n)
}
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
// casas de Puerta Vieja: mármol o ladrillo, suelo de tablón (la Cancillería y la capilla, de mármol), tejado
// (rematar_edificios.mts le pone los bordes)
function casa(r: R, puertaEn: [number, number], muro = 'marble wall', pz = false, piso = 'light wooden floor') {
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
// 2.1 Puerta Vieja: la muralla (mármol claro, cuatro puertas) y las casas
{
  const huecos: [number, number][] = []
  for (const r of Object.values(PUERTAS_MURO)) for (const [x, y] of celdas(r)) huecos.push([x, y])
  for (const [x, y] of perimetro(CIUDAD)) { quitarDeco(x, y); plano7.set(k2(x, y), huecos.some(h => h[0] === x && h[1] === y) ? 'gray stone tiles' : 'muralla') }
  muros(CIUDAD, 7, 'limestone wall', huecos)
  for (const [x, y] of perimetro(CIUDAD)) reservar(x, y, 7, 0)
}
casa(H.posada, H.puertaPosada, 'brick wall', true)
for (const r of [[H.archivo, H.puertaArchivo], [H.botica, H.puertaBotica], [H.cuartel, H.puertaCuartel], [H.armeria, H.puertaArmeria], [H.mojon, H.puertaMojon], [H.lonja, H.puertaLonja], [H.almacen, H.puertaAlmacen]] as [R, [number, number]][]) casa(r[0], r[1])
casa(H.cancilleria, H.puertaCancilleria, 'marble wall', false, 'white marble floor')
casa(H.capilla, H.puertaCapilla, 'marble wall', false, 'white marble floor')
H.casitas.forEach(([r, p], i) => casa(r, p, i % 3 === 1 ? 'brick wall' : 'marble wall'))
mut.borderizeSelection(tocadas)
{ // posada La Corona Caída (Leonor): barra, toneles, mesas (la posada de Rocavento, desplazada)
  const P0 = H.posada
  for (let x = P0.x0 + 1; x <= P0.x1 - 1; x++) mesa(x, Y9(1479))
  poner(X9(2135), Y9(1474), 7, 2520); poner(X9(2136), Y9(1474), 7, 2521); poner(X9(2137), Y9(1474), 7, 2742); poner(X9(2145), Y9(1474), 7, 2535); poner(X9(2150), Y9(1474), 7, 2520); poner(X9(2151), Y9(1475), 7, 2523)
  for (const [x, y] of [[X9(2137), Y9(1484)], [X9(2141), Y9(1484)]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(X9(2151), Y9(1482), 7, 2518); poner(X9(2151), Y9(1483), 7, 2516); poner(X9(2151), Y9(1487), 7, 2518); poner(X9(2151), Y9(1488), 7, 2516)
  for (const x of [2135, 2137, 2139, 2141, 2143, 2145, 2147, 2149, 2151]) lamparaN(X9(x), P0.y0); for (const y of [1475, 1477, 1480, 1482, 1484, 1486, 1488]) lamparaO(P0.x0, Y9(y))
  poner(X9(2143), P0.y0, 7, 2597, { text: 'La Corona Caida. Leonor da cama, guiso y vino de otono. La corona del letrero se cayo la Noche de las Cenizas y nadie la ha vuelto a colgar. Di hogar para despertar aqui con la Piedra de Hogar.' })
  const letrero = [H.puertaPosada[0] + 2, H.puertaPosada[1] + 1] as [number, number]
  quitarDeco(...letrero); poner(letrero[0], letrero[1], 7, 2109); LUCES.push([letrero[0], letrero[1], 7]); reservar(letrero[0], letrero[1], 7, 0)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // botica (Ines)
  const r = H.botica
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, Y9(1482))
  poner(X9(2197), Y9(1478), 7, 2006); poner(X9(2207), Y9(1478), 7, 2525); poner(X9(2207), Y9(1488), 7, 3686)
  for (const x of [2197, 2199, 2201, 2203, 2205, 2207]) lamparaN(X9(x), r.y0); for (const y of [1479, 1481, 1484, 1486, 1488]) lamparaO(r.x0, Y9(y))
  poner(X9(2202), r.y0, 7, 2597, { text: 'Botica de Ines. Pociones y antidotos. Se compra polvo de hueso de las Catacumbas.' })
}
{ // archivo de la Cancillería (Matilde)
  const r = H.archivo
  for (const x of [2161, 2163, 2165, 2167, 2169, 2171, 2173]) lamparaN(X9(x), r.y0); for (const y of [1477, 1480, 1483, 1486]) lamparaO(r.x0, Y9(y))
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, Y9(1482))
  poner(X9(2167), r.y0, 7, 2597, { text: 'Archivo de la Cancilleria. Decretos, actas y padrones de la Regencia, copiados a mano cada dia. Matilde, archivera.' })
  poner(X9(2162), Y9(1477), 7, 2110); poner(X9(2172), Y9(1477), 7, 2110); LUCES.push([X9(2162), Y9(1477), 7], [X9(2172), Y9(1477), 7])
}
{ // cuartel (Ramiro), armería (Bernardo), mojón de los Cartógrafos (Vera)
  lamparaN(X9(2188), H.cuartel.y0); lamparaN(X9(2191), H.cuartel.y0); poner(X9(2192), Y9(1474), 7, 2523)
  lamparaN(X9(2168), H.armeria.y0); lamparaN(X9(2174), H.armeria.y0); poner(X9(2167), Y9(1516), 7, 2742); poner(X9(2175), Y9(1516), 7, 2525)
  lamparaN(X9(2210), H.mojon.y0); lamparaN(X9(2214), H.mojon.y0); poner(X9(2209), Y9(1520), 7, 2523); poner(X9(2215), Y9(1520), 7, 3687)
  poner(X9(2171), H.armeria.y0, 7, 2597, { text: 'Armeria de Bernardo. Flechas, virotes y reparaciones. Se compran collares de colmillos de lobo y colmillos de jabali.' })
}
{ // la Cancillería de la Regencia (Clemente): la sala de los decretos, con mesa larga y escaños
  const r = H.cancilleria
  for (let x = r.x0 + 1; x <= r.x1 - 1; x += 2) lamparaN(x, r.y0); for (let y = r.y0 + 2; y <= r.y1 - 2; y += 3) lamparaO(r.x0, y)
  for (let x = 898; x <= 910; x++) mesa(x, 644)
  for (const x of [898, 901, 904, 907, 910]) { poner(x, 645, 7, 2358) }
  poner(905, r.y0, 7, 2597, { text: 'Cancilleria de la Regencia. Aqui se copian los decretos que dicta la Voz. Clemente, canciller.' })
}
{ // capilla de la Regencia, lonja del puerto y almacén: bancos, cajas y toneles
  const c = H.capilla
  for (let y = c.y0 + 3; y <= c.y1 - 3; y += 2) for (const x of [c.x0 + 3, c.x0 + 4, c.x0 + 7, c.x0 + 8]) poner(x, y, 7, 2358)
  lamparaN(c.x0 + 3, c.y0); lamparaN(c.x0 + 9, c.y0); poner(c.x0 + 6, c.y0, 7, 2597, { text: 'Capilla de la Regencia. Una vela por cada nombre que se perdio. Hay muchas velas.' })
  for (const r of [H.lonja, H.almacen]) { lamparaN(r.x0 + 3, r.y0); lamparaN(r.x1 - 3, r.y0) }
  poner(H.lonja.x0 + 6, H.lonja.y0, 7, 2597, { text: 'Lonja del puerto. Pescado, sal y lo que traen los barcos de la Liga, cuando vienen.' })
}
for (const [r, p] of H.casitas) {
  const lejos = (x: number, y: number) => Math.abs(x - p[0]) + Math.abs(y - p[1]) > 2
  for (const [x, y, id] of [[r.x0 + 1, r.y0 + 1, 2518], [r.x0 + 1, r.y0 + 2, 2516], [r.x1 - 1, r.y1 - 1, 2523]] as P[]) if (lejos(x, y) && soloSuelo(x, y)) poner(x, y, 7, id)
  if (soloSuelo(r.x0 + 3, r.y0)) lamparaN(r.x0 + 3, r.y0)
}
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 3687], 0.36)
trastienda(X9(2135), Y9(1474), X9(2151), Y9(1478), NPC.Leonor, [2742, 2520, 2525])
trastienda(X9(2161), Y9(1476), X9(2173), Y9(1481), NPC.Matilde, [2525, 3687, 3686])
trastienda(X9(2197), Y9(1478), X9(2207), Y9(1481), NPC.Ines, [3686])
amueblar(H.botica, H.puertaBotica, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(H.archivo, H.puertaArchivo, [2523, 2525, 3687, 3686, 9164, 2521, 2742], 0.3)
amueblar(H.cancilleria, H.puertaCancilleria, [2523, 2525, 3687, 3686, 2742], 0.22)
amueblar(H.lonja, H.puertaLonja, [2523, 2525, 2520, 2521, 2742], 0.3)
amueblar(H.almacen, H.puertaAlmacen, [2523, 2525, 2520, 2521], 0.4)
// segunda pasada: lo que el mobiliario dejó aislado detrás de los mostradores
trastienda(X9(2135), Y9(1474), X9(2151), Y9(1478), NPC.Leonor, [2742, 2520, 2525])
trastienda(X9(2161), Y9(1476), X9(2173), Y9(1481), NPC.Matilde, [2525, 3687, 3686])
trastienda(X9(2197), Y9(1478), X9(2207), Y9(1481), NPC.Ines, [3686])
// la Plaza de la Fuente: la fuente, el atril de encargos (Lua: tablón «ardamar»), el tablón de los decretos y las farolas
{
  poner(FUENTE[0], FUENTE[1], 7, 2115); LUCES.push([FUENTE[0], FUENTE[1], 7]); reservar(FUENTE[0], FUENTE[1], 7, 1)
  for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) if (soloSuelo(FUENTE[0] + dx, FUENTE[1] + dy) && (FUENTE[0] + dx < 904 || FUENTE[0] + dx > 906)) { poner(FUENTE[0] + dx, FUENTE[1] + dy, 7, 2062); suma('estatuas_plaza') }
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  cartel(TABLON_DECRETOS[0], TABLON_DECRETOS[1], 'Tablon de los decretos. Hoy, como cada dia: Quietud, Sequito, Luto. Firmado: la Voz. Copiado: la Cancilleria.'); reservar(TABLON_DECRETOS[0], TABLON_DECRETOS[1], 7, 1)
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || calles.has(k2(x, y)) || plano7.get(k2(x, y)) === 'edificio') return; poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (let x = 794; x <= 1016; x += 9) { farola(x, 682); farola(x, 686); farola(x, 694); farola(x, 698) }
  for (let y = 656; y <= 756; y += 9) { farola(903, y); farola(907, y) }
  for (let y = 604; y <= 680; y += 9) { farola(877, y); farola(881, y) }
  for (let x = 790; x <= 1022; x += 10) farola(x, 775)
  cartel(788, 682, 'Ardamar, puerta oeste. Al oeste, la Campina del Ocaso, el mausoleo de las Catacumbas y el Coto Real.')
  cartel(1022, 682, 'Ardamar, puerta este. Al este, los Vinedos Muertos y el Camino de Ardamar, al Paso del Derrumbe y a Rocavento.')
  cartel(882, 598, 'Puerta de la Corona. Al norte, la Colina y la Ciudad Alta: el Palacio de las Voces. Nadie sube a ver quien habla.')
  cartel(908, 762, 'Puerta Vieja. Al sur, el puerto, el muelle de la Liga y el espigon del Faro de la Corona.')
  for (const p of [[788, 682], [1022, 682], [882, 598], [908, 762]]) reservar(p[0], p[1], 7, 0)
}
// el puerto y el muelle de la Liga (Rodrigo: barco a Salmuera); farolas en el muelle
{
  for (const [x, y] of celdas(MUELLE)) { quitarDeco(x, y); reservar(x, y, 7, 0) }
  for (const [x, y] of [[MUELLE.x0, MUELLE.y1], [MUELLE.x1, MUELLE.y1]]) { poner(x, y, 7, 2109); LUCES.push([x, y, 7]) }
  cartel(MUELLE.x1 + 2, MUELLE.y0 - 2, 'Muelle de la Liga del Puerto. Rodrigo lleva a Salmuera a quien ya conoce el camino a pie.')
  reservar(MUELLE.x1 + 2, MUELLE.y0 - 2, 7, 0)
  for (const [x, y] of celdas(PUERTO)) reservar(x, y, 7, 0)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// 2.2 Rampas de la Colina: se ajustan al borde real (como la Cañada de la Raíz, construir_raiz.mts)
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
// 2.3 El Paso del Derrumbe: la compuerta la pone Lua (actionid 45420 en el suelo de COMPUERTA); aquí, cascotes a los lados
// y los dos carteles
{
  for (const [x, y] of [[PASO.x0 + 4, PASO.y0 - 1], [PASO.x1 - 4, PASO.y0 - 1]]) if (!T(x, y, 7)) throw new Error(`(${x},${y}): el borde del Paso no existe`)
  for (const x of [1180, 1181, 1185, 1186, 1190]) for (const y of [PASO.y0 - 1, PASO.y1 + 1]) { const t = T(x, y, 7); if (t && soloSuelo(x, y) && t.items.some((i: any) => flags(i.id).bank)) { poner(x, y, 7, elegir([1852, 5618])); suma('cascotes_paso') } }
  cartel(1188, PASO.y0, 'Paso del Derrumbe. Lo abrieron los zapadores de la Guarnicion de Rocavento. Al oeste, Ardamar: solo con la palabra de Lope.')
  cartel(1176, PASO.y0, 'Ardamar. Aqui manda la Voz. Al pasar, obedece los decretos o escondete.')
  for (const [x, y] of [[1188, PASO.y0], [1176, PASO.y0]]) reservar(x, y, 7, 0)
  for (const p of COMPUERTA) reservar(p[0], p[1], 7, 2)
}
// 2.4 Pendones de la Regencia (Séquito: quien está a ≤ 3 de uno cumple aunque vaya solo; ardamar/decretos.lua los lee)
const PENDONES: { zona: string; pos: P }[] = []
const libreJunto = (x0: number, y0: number, z: number, r = 7) => {
  const pisaZ = (k: string) => z === 7 ? pisaP(k) && tierra.has(k) : cima(k)
  for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const x = x0 + dx, y = y0 + dy, k = k2(x, y)
    if (!pisaZ(k) || !soloSuelo(x, y, z) || reservado.has(k3(x, y, z)) || caminos7.has(k) || calles.has(k) || ['edificio', 'rampa'].includes(plano7.get(k) ?? '')) continue
    if (z === 6 && (dentroR(AVENIDA, x, y, 1) || dentroR(PALACIO, x, y, 2))) continue
    if (!N8.every(([a, b]) => pisaZ(k2(x + a, y + b)) && !reservado.has(k3(x + a, y + b, z)))) continue
    return [x, y] as [number, number]
  }
  throw new Error(`sin sitio libre junto a (${x0},${y0},${z})`)
}
if (!flags(2019).unmove || !flags(2019).unpass) throw new Error('el pendón (2019) debería ser fijo y no pisarse')
for (const pd of PENDONES_DEF) {
  const z = pd.p[2], [x, y] = libreJunto(pd.p[0], pd.p[1], z)
  for (const [a, b] of N8) quitarDeco(x + a, y + b, z)
  poner(x, y, z, 2019); PENDONES.push({ zona: pd.zona, pos: [x, y, z] }); reservar(x, y, z, 3)
}
{ // el primer pendón de los Viñedos lleva cartel de la regla
  const [x, y] = [PENDONES[0].pos[0], PENDONES[0].pos[1]]
  if (soloSuelo(x - 2, y - 2)) { cartel(x - 2, y - 2, 'Pendon de la Regencia. Cuando la Voz dicte Sequito, quedate a tres pasos de un pendon o de otro viajero. Quien cumple un decreto entero recibe un sello de cera.'); reservar(x - 2, y - 2, 7, 0) }
}
// 2.5 El Faro de la Corona (punta del espigón): torre redonda de mármol entera, con la entrada al norte; la lente rajada
// por dentro (T5) y la placa de cadencia (faros/faros.lua, actionid 45390)
const FAROP: Record<string, P> = {}
{
  const [fx, fy] = FARO
  for (let dy = -6; dy <= 6; dy++) for (let dx = -6; dx <= 6; dx++) { const x = fx + dx, y = fy + dy, k = k2(x, y); if (!tierra.has(k)) continue; const d = Math.hypot(dx, dy); if (d <= 3.6) { suelo(x, y, 7, 'white marble floor'); plano7.set(k, 'faro') } else if (d <= 5.2) { suelo(x, y, 7, 'stone floor'); plano7.set(k, 'stone floor') } quitarDeco(x, y); reservar(x, y) }
  mut.borderizeSelection(tocadas)
  const muroFaro: [number, number][] = []
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const d = Math.hypot(dx, dy); if (d > 3.6 && d <= 4.4 && !(dy <= -3 && Math.abs(dx) <= 1) && T(fx + dx, fy + dy, 7)) muroFaro.push([fx + dx, fy + dy]) }
  for (let pasada = 0; pasada < 2; pasada++) for (const [x, y] of muroFaro) { if (pasada) { const t = T(x, y, 7)!; t.items = t.items.filter((i: any) => !reg.isWallItem(i.id)) } pared(x, y, 7, 'marble wall') }
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
  FAROP.lente = [fx, fy, 7]; FAROP.placa = [fx, fy - 2, 7]
  poner(fx, fy, 7, 20245)                                           // la lente rajada (T5)
  poner(FAROP.placa[0], FAROP.placa[1], 7, 31518, { actionId: 45390 })   // la placa de cadencia
  for (const [dx, dy] of [[-2, 1], [2, 1]]) { poner(fx + dx, fy + dy, 7, 2110); LUCES.push([fx + dx, fy + dy, 7]) }
  cartel(fx + 2, fy - 6, 'Faro de la Corona. No lo derribaron: se rompio por dentro. Cadencia: uno y cuatro. Desde aqui la corte tiraba de los nueve.')
  reservar(fx + 2, fy - 6, 7, 0)
}
// 2.6 La Ciudad Alta (la Colina, piso 6): el Palacio de las Voces (muralla de mármol, puerta al sur y la Puerta del Palacio
// dentro: el portal lo pone Lua), la Avenida de las Estatuas (los doce jurados), la Plaza de las Proclamas y las ruinas
{
  for (const [x, y] of celdas(PALACIO)) if (!cima(k2(x, y))) throw new Error(`el Palacio sale de la Colina en (${x},${y})`)
  for (const [x, y] of celdas(interiorDe(PALACIO))) { suelo(x, y, 6, 'white marble floor'); plano6.set(k2(x, y), 'white marble floor'); reservar(x, y, 6, 0) }
  mut.borderizeSelection(tocadas)
  const g = [905, 906, 907].map(x => [x, PALACIO.y1] as [number, number])
  for (const [x, y] of perimetro(PALACIO)) { limpiar(x, y, 6); reservar(x, y, 6, 1) }
  for (const [x, y] of perimetro(PALACIO)) if (!g.some(h => h[0] === x && h[1] === y)) mut.paintWall(x, y, 6, wb('marble wall'))
  for (const [x, y] of g) { suelo(x, y, 6, 'white marble floor'); plano6.set(k2(x, y), 'white marble floor') }
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
  const [px, py] = PORTAL_PALACIO
  for (const [dx, dy] of [[-4, -3], [4, -3], [-4, 4], [4, 4]]) { poner(px + dx, py + dy, 6, 2110); LUCES.push([px + dx, py + dy, 6]) }
  for (const [x, y] of [[886, 348], [926, 348], [886, 376], [926, 376]]) poner(x, y, 6, 28008)       // columnas del salón
  for (const x of [888, 892, 896, 916, 920, 924]) poner(x, 354, 6, 2358)                               // escaños vacíos
  poner(px, py - 6, 6, 2354)                                                                           // el trono, vacío
  cartel(px + 3, PALACIO.y1 + 2, 'El Palacio de las Voces. La Puerta, dentro del salon: mazmorra de grupo, niveles 86 a 90. Aqui se voto la Noche de las Cenizas.', 6)
  reservar(px + 3, PALACIO.y1 + 2, 6, 0)
  // la Avenida: doce estatuas (los jurados, con los nombres picados), farolas de piedra
  for (const p of ESTATUAS_AV) { if (!cima(k2(p[0], p[1]))) throw new Error(`estatua fuera de la Colina ${p}`); limpiar(p[0], p[1], 6); poner(p[0], p[1], 6, p[0] < 906 ? 7951 : 7952); reservar(p[0], p[1], 6, 1) }
  for (let y = AVENIDA.y0 + 8; y <= AVENIDA.y1; y += 16) for (const x of [903, 909]) if (cima(k2(x, y)) && soloSuelo(x, y, 6) && !reservado.has(k3(x, y, 6))) { poner(x, y, 6, 2109); LUCES.push([x, y, 6]); reservar(x, y, 6, 0) }
  for (let y = AVENIDA.y0; y <= AVENIDA.y1; y++) for (let x = AVENIDA.x0; x <= AVENIDA.x1; x++) reservar(x, y, 6, 0)
  // la Plaza de las Proclamas: cuatro atriles que hablan solos (T9) y el sitio del Gran Chambelán
  for (const a of ATRILES) { if (!cima(k2(a[0], a[1]))) throw new Error(`atril fuera de la Colina ${a}`); limpiar(a[0], a[1], 6); reservar(a[0], a[1], 6, 1) }
  for (let dy = -PLAZA_PROC.r; dy <= PLAZA_PROC.r; dy++) for (let dx = -PLAZA_PROC.r; dx <= PLAZA_PROC.r; dx++) if (Math.hypot(dx, dy) <= PLAZA_PROC.r) reservar(PLAZA_PROC.cx + dx, PLAZA_PROC.cy + dy, 6, 0)
  cartel(PLAZA_PROC.cx + 2, PLAZA_PROC.cy + PLAZA_PROC.r + 2, 'Plaza de las Proclamas. Los atriles hablan solos. Lo que dicen, la Cancilleria lo copia.', 6)
  reservar(PLAZA_PROC.cx + 2, PLAZA_PROC.cy + PLAZA_PROC.r + 2, 6, 0)
}
// ruinas sin tejado (muros de ruina con huecos, sin puerta): en la Colina (piso 6) y en los Arrabales (piso 7); lagares
const RUINAS: { r: R; z: number }[] = []
function ruina(r: R, z: number) {
  const ok = (x: number, y: number) => z === 6 ? cima(k2(x, y)) && !reservado.has(k3(x, y, 6)) : tierra.has(k2(x, y)) && pisaP(k2(x, y)) && !escarpa.has(k2(x, y)) && !meseta(k2(x, y)) && !caminos7.has(k2(x, y)) && !reservado.has(k3(x, y, 7)) && !NO_PISAR.includes(plano7.get(k2(x, y)) ?? '')
  for (const [x, y] of celdas(rect(r.x0 - 2, r.y0 - 2, r.x1 + 2, r.y1 + 2))) if (!ok(x, y)) return false
  for (const q of RUINAS) if (q.z === z && dentroR(rect(q.r.x0 - 4, q.r.y0 - 4, q.r.x1 + 4, q.r.y1 + 4), r.x0, r.y0) || q.z === z && dentroR(rect(q.r.x0 - 4, q.r.y0 - 4, q.r.x1 + 4, q.r.y1 + 4), r.x1, r.y1)) return false
  for (const [x, y] of celdas(r)) { quitarDeco(x, y, z); suelo(x, y, z, 'stone floor'); if (z === 7) plano7.set(k2(x, y), 'ruina'); else plano6.set(k2(x, y), 'stone floor') }
  mut.borderizeSelection(tocadas)
  const per = perimetro(r)
  const enPie = new Set(per.filter(([x, y]) => ruido(x, y, 3, 91) > 0.38).map(([x, y]) => k2(x, y)))
  // un trozo de muro suelto (sin vecino de muro) queda como cascote: así no salen postes mal orientados
  for (const k of [...enPie]) { const [x, y] = de(k); if (!N4.some(([dx, dy]) => enPie.has(k2(x + dx, y + dy)))) enPie.delete(k) }
  for (const [x, y] of per) if (enPie.has(k2(x, y))) pared(x, y, z, 'ruin wall'); else if (Math.random() < 0.5) poner(x, y, z, elegir([1852, 5618]))
  for (const [x, y] of celdas(interiorDe(r))) if (Math.random() < 0.08 && soloSuelo(x, y, z)) poner(x, y, z, elegir([1855, 1857, 2062, 28010]))
  for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) reservar(x, y, z, 0)
  RUINAS.push({ r, z }); return true
}
const NO_PISAR = ['edificio', 'faro', 'muralla', 'rampa', 'ruina']
{
  let n6 = 0, n7 = 0, nl = 0, intentos = 0
  while (n6 < RUINAS_COLINA && intentos++ < 3000) {
    const x = 796 + Math.floor(Math.random() * 230), y = 340 + Math.floor(Math.random() * 230), w = 6 + Math.floor(Math.random() * 6), h = 5 + Math.floor(Math.random() * 5)
    if (dentroR(PALACIO, x, y, 6) || dentroR(PALACIO, x + w, y + h, 6) || Math.hypot(x + w / 2 - PLAZA_PROC.cx, y + h / 2 - PLAZA_PROC.cy) < PLAZA_PROC.r + 8 || (x - 3 <= AVENIDA.x1 && x + w + 3 >= AVENIDA.x0)) continue
    if (ruina(rect(x, y, x + w, y + h), 6)) n6++
  }
  intentos = 0
  while (n7 < RUINAS_N && intentos++ < 4000) {
    const ang = Math.random() * 2 * Math.PI, d = 10 + Math.random() * 22
    const cx = Math.round((CIUDAD.x0 + CIUDAD.x1) / 2 + Math.cos(ang) * ((CIUDAD.x1 - CIUDAD.x0) / 2 + d)), cy = Math.round((CIUDAD.y0 + CIUDAD.y1) / 2 + Math.sin(ang) * ((CIUDAD.y1 - CIUDAD.y0) / 2 + d))
    const w = 6 + Math.floor(Math.random() * 5), h = 5 + Math.floor(Math.random() * 4)
    if (dentroR(CIUDAD, cx, cy, 6) || dentroR(PUERTO, cx, cy, 4) || zona.get(k2(cx, cy)) !== 'arrabales') continue
    if (ruina(rect(cx, cy, cx + w, cy + h), 7)) n7++
  }
  intentos = 0
  while (nl < LAGARES && intentos++ < 2000) {
    const x = 1040 + Math.floor(Math.random() * 110), y = 460 + Math.floor(Math.random() * 300)
    if (zona.get(k2(x, y)) !== 'vinedos') continue
    if (ruina(rect(x, y, x + 6, y + 5), 7)) { nl++; const t = [x + 3, y + 2]; if (soloSuelo(t[0], t[1])) poner(t[0], t[1], 7, 2520) }
  }
  suma('ruinas_colina', n6); suma('ruinas_arrabales', n7); suma('lagares', nl)
  const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')
  suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length)
}
// 2.7 El campamento de los Penitentes del Cónclave (Arrabales), el mausoleo de las Catacumbas y las barcas varadas
{
  const c = CAMPO_PENITENTES
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) { const k = k2(c.cx + dx, c.cy + dy); if (plano7.get(k) === PIEDRA && tierra.has(k) && !meseta(k)) { suelo(c.cx + dx, c.cy + dy, 7, 'krailos dirt'); plano7.set(k, 'krailos dirt'); escarpa.delete(k) } quitarDeco(c.cx + dx, c.cy + dy) }
  mut.borderizeSelection(tocadas)
  mut.paintDoodad(c.cx - 3, c.cy - 3, 7, db('gray striped tent')); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
  for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 2742]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  cartel(c.cx + 5, c.cy - 3, 'Campamento de los Penitentes. Una lampara apagada pintada en la lona. Cobran el diezmo de la luz: nombres, no monedas.'); reservar(c.cx + 5, c.cy - 3, 7, 0)
  for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) reservar(c.cx + dx, c.cy + dy, 7, 0)
  // el mausoleo: mármol, puerta al sur, la boca de las Catacumbas en el centro
  const m = MAUSOLEO
  for (const [x, y] of celdas(m)) { quitarDeco(x, y); suelo(x, y, 7, 'white marble floor'); plano7.set(k2(x, y), 'edificio') }
  mut.borderizeSelection(tocadas)
  muros(m, 7, 'marble wall', [[BOCA[0], m.y1]])
  { const { enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts'); suma('extremos_enderezados', enderezarExtremos(map, reg, flags).length) }
  for (const [x, y] of celdas(rect(m.x0 - 1, m.y0 - 1, m.x1 + 1, m.y1 + 1))) reservar(x, y, 7, 0)
  for (const [dx, dy] of [[-3, -3], [3, -3]]) { poner(BOCA[0] + dx, BOCA[1] + dy, 7, 2110); LUCES.push([BOCA[0] + dx, BOCA[1] + dy, 7]) }
  cartel(BOCA[0] + 2, m.y1 + 2, 'Mausoleo del Jurado. Catacumbas de los Jurados, cinco pisos. Se sale por la escala o por la cuerda del Osario, al Coto Real.')
  reservar(BOCA[0] + 2, m.y1 + 2, 7, 0)
  for (const [px, py] of BARCAS) {
    let hecho = false
    for (let r = 0; r <= 8 && !hecho; r++) for (let dy = -r; dy <= r && !hecho; dy++) for (let dx = -r; dx <= r && !hecho; dx++) {
      const x = px + dx, y = py + dy, k = k2(x, y)
      if (!tierra.has(k) || (aguaD.get(k) ?? 99) !== 1 || !pisaP(k) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k) || dentroR(PUERTO, x, y, 3)) continue
      poner(x, y, 7, elegir([5444, 5445, 5446])); reservar(x, y, 7, 2); hecho = true; suma('barcas')
    }
  }
}
// 2.8 Catacumbas de los Jurados (pisos 8-12)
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
// el Osario Inundado (piso 11, agua negra que no se pisa) y la Cripta del Primer Jurado (piso 12, el centro no se pisa)
const lago = new Set<string>(), pozo = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) lago.add(k2(LAGO[0] + dx, LAGO[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) pozo.add(k2(POZO_C[0] + dx, POZO_C[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if (z === 11 && lago.has(k)) { suelo(x, y, z, 'dark swamp'); continue }
  if (z === 12 && pozo.has(k)) { sueloId(x, y, z, elegir([4691, 4692, 4693])); continue }
  suelo(x, y, z, ruido(x, y, 4, 110 + z) > 0.62 ? 'stone floor' : z >= 10 && ruido(x, y, 3, 120 + z) > 0.78 ? 'dark stone floor' : 'cave')
}
mut.borderizeSelection(tocadas)
// los bordes entre la losa y la roca de las Catacumbas salen como pieza que no se pisa: fuera (no son paredes)
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); const t = T(x, y, z); if (!t) continue; const antes = t.items.length; t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)); suma('orillas_cueva_quitadas', antes - t.items.length) }
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? lago.size : z === 12 ? pozo.size : 0))
{ // boca: el agujero (385 baja) en el centro del mausoleo y la escala debajo
  const [x, y] = BOCA
  sueloId(x, y, 7, 385)
  poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 11, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 11, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of CZ) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
reservar(LAGO[0], LAGO[1], 11, 7); reservar(POZO_C[0], POZO_C[1], 12, 4); reservar(JURADO[0], JURADO[1], 12, 2)
{ // la Sala del Escrutinio (piso 10): camastros, hoguera, cofre (K3): el campamento de la cueva
  const [cx, cy] = ESC_C
  for (const [dx, dy, id] of [[5, 2, 2516], [5, 3, 2518], [5, -2, 2516], [5, -1, 2518], [-5, 2, 2516], [-5, 3, 2518], [-4, -4, 2742], [-3, -5, 2472]] as [number, number, number][]) if (cueva[10].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 10, id)
  poner(cx, cy + 1, 10, 1998); LUCES.push([cx, cy + 1, 10])
  for (const [dx, dy] of [[-3, 3], [3, -4]]) { poner(cx + dx, cy + dy, 10, 2110); LUCES.push([cx + dx, cy + dy, 10]) }
  reservar(cx, cy + 1, 10, 1)
}
// luz (K7 2-4 por 100): braseros de piedra, uno o dos por sala
for (const z of CZ) for (const s of CUEVA[z].salas) for (const [ox, oy] of [[-2, -2], [2, 2]]) { const x = s.c[0] + ox, y = s.c[1] + oy; if (cueva[z].has(k2(x, y)) && !(z === 11 && lago.has(k2(x, y))) && !(z === 12 && pozo.has(k2(x, y))) && soloSuelo(x, y, z) && !reservado.has(k3(x, y, z))) { poner(x, y, z, 2110); LUCES.push([x, y, z]); reservar(x, y, z, 1) } }
// decoración de las Catacumbas (0,15-0,3 por casilla): piedras, huesos, urnas, lápidas
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && lago.has(k)) || (z === 12 && pozo.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.06) { poner(x, y, z, elegir([1855, 1856, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.1) { poner(x, y, z, elegir(L_HUESOS)); suma('huesos_cueva') }
  else if (r < 0.115) { poner(x, y, z, elegir([1980, 1981, 1992, 1993])); suma('lapidas_cueva') }
  else if (z >= 10 && r < 0.14) { poner(x, y, z, elegir([17679])); suma('rocas_cueva') }
}

// la deco de las Catacumbas no debe cortar un túnel: se quita la que separa dos trozos libres del mismo piso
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
  if (z === 6) return cima(k) && !dentroR(PALACIO, x, y, 1)
  return sueloLibre7(k) && !caminos7.has(k) && !calles.has(k) && !dentroR(PUERTO, x, y, 1) && !enEspigon(x, y) && (!dentroR(CIUDAD, x, y, 0) || !edificios.some(r => dentroR(r, x, y, 1)))
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !dentroR(CIUDAD, x, y, 1) && !junto(x, y, 1, (a, b) => caminos7.has(k2(a, b)) || calles.has(k2(a, b)) || reservado.has(k3(a, b, z)) || plano7.get(k2(a, b)) === 'rampa')
const biomaZ = (k: string, z: number) => z === 6 ? BIOMA[mesetaDe.get(k) ?? 'colina'] : biomaDe(k)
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
// Nodos de «recoger» (misiones/datos_ardamar.lua los lee de ardamar/plano.lua)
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
    if (z === 6 && (!cima(k2(x, y)) || dentroR(PALACIO, x, y, 1))) continue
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
nodos('lista_diezmo', 1012, 'Recogiendo una lista del diezmo', 5, cerca(CAMPO_PENITENTES, 24), 7, 5, undefined, 'lista del diezmo')
nodos('lista_diezmo', 1012, 'Recogiendo una lista del diezmo', 5, (x, y) => (zn('arrabales')(x, y) || zn('campina')(x, y)) && lejosCiudad(x, y), 7, 14, undefined, 'lista del diezmo')
nodos('acta_jurado', 9169, 'Leyendo el acta del Jurado', 4, () => true, 9, 6, cueva[9], 'arcón de actas')
nodos('acta_jurado', 9169, 'Leyendo el acta del Jurado', 2, () => true, 10, 6, cueva[10], 'arcón de actas')
nodos('acta_padron', 31519, 'Buscando el acta del padrón', 1, () => true, 9, 4, cueva[9], 'acta del padrón')
nodos('urna_hueso', 1983, 'Recogiendo polvo de hueso', 8, () => true, 10, 5, cueva[10], 'sarcófago del Jurado')
nodos('cuaderno_barca', 9169, 'Leyendo el cuaderno de la barca', 6, (x, y) => zn('costa')(x, y) && (aguaD.get(k2(x, y)) ?? 99) <= 8 && lejosCiudad(x, y), 7, 20, undefined, 'arcón de una barca')
nodos('racimo_seco', 9813, 'Cortando un racimo seco', 10, zn('vinedos'), 7, 10, undefined, 'cepa con racimos secos')
{ // el voto en contra (T7): en una urna junto al Primer Jurado, en la Cripta
  const cand = [...cueva[12]].map(de).filter(([x, y]) => !pozo.has(k2(x, y)) && Math.hypot(x - JURADO[0], y - JURADO[1]) >= 3 && Math.hypot(x - JURADO[0], y - JURADO[1]) <= 6 && soloSuelo(x, y, 12) && !reservado.has(k3(x, y, 12)))
  if (!cand.length) throw new Error('sin sitio para el voto en contra')
  const [x, y] = cand[0]; poner(x, y, 12, 1984); reservar(x, y, 12, 1)
  NODOS.voto_contra = { item: 1984, verbo: 'Abriendo el sarcófago del Primer Jurado', nombre: 'sarcófago del Primer Jurado', pos: [[x, y, 12]] }
}
// los de la Ciudad Alta y del faro están puestos a mano: las estatuas de la Avenida (T8), los atriles (T9), la lente (T5)
NODOS.peana = { item: 7951, verbo: 'Leyendo la peana de la estatua', nombre: 'estatua de un jurado', pos: ESTATUAS_AV.filter(p => p[0] < 906) }
NODOS.peana2 = { item: 7952, verbo: 'Leyendo la peana de la estatua', nombre: 'estatua de un jurado', pos: ESTATUAS_AV.filter(p => p[0] > 906) }
for (const a of ATRILES) poner(a[0], a[1], 6, 2049)
NODOS.atril_proclama = { item: 2049, verbo: 'Escuchando el atril', nombre: 'atril de las proclamas', pos: ATRILES }
NODOS.lente_rajada = { item: 20245, verbo: 'Examinando la lente rajada', nombre: 'lente de la Corona', pos: [FAROP.lente] }
for (const k of ['peana', 'peana2', 'atril_proclama', 'lente_rajada']) if (!flags(NODOS[k].item).unmove) throw new Error(`nodo ${k}: ${NODOS[k].item} se puede mover`)

// los bordes de un suelo de losa sobre otro salen como pieza que no se pisa: fuera (calles, caminos, puerto, espigón y todo
// el suelo de dentro de la muralla que no es casa ni muro)
{
  let n = 0
  const dentro = [...celdas(interiorDe(CIUDAD)), ...celdas(PUERTO), ...celdas(PASO)].map(([x, y]) => k2(x, y)).filter(k => !['edificio', 'muralla'].includes(plano7.get(k) ?? ''))
  for (const k of [...calles, ...caminos7, ...dentro, ...[...tierra].filter(k => enEspigon(...de(k)))]) {
    const [x, y] = de(k); const t = T(x, y, 7); if (!t) continue
    const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass))
    n += antes - t.items.length
  }
  suma('orillas_duras_quitadas', n)
}
for (const rp of RAMPAS) { const [x, y] = rp.p; for (const [dx, dy] of rp.tipo === 'norte' ? [[0, 0], [0, 1], [0, 2], [-1, 2], [1, 2], [0, 3]] : [[0, 0], [-1, 0], [-2, 0], [-2, -1], [-2, 1], [-3, 0]]) suma('orillas_rampa', sinOrillaDura(x + dx, y + dy, 7)) }

// ══ 4. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 120, name: 'Ruinas de Ardamar' }, { id: 121, name: 'Puerta Vieja' }, { id: 122, name: 'Costa de la Corona' }, { id: 123, name: 'Campina del Ocaso' },
  { id: 124, name: 'Vinedos Muertos' }, { id: 125, name: 'Coto Real' }, { id: 126, name: 'Arrabales de Ardamar' }, { id: 127, name: 'Ciudad Alta' },
  { id: 128, name: 'Catacumbas de los Jurados' }, { id: 129, name: 'Espigon de la Corona' },
]
const ZID: Record<string, number> = { pueblo: 121, costa: 122, campina: 123, vinedos: 124, coto: 125, arrabales: 126, colina: 127, faro: 129 }
for (const k of tierra) { const [x, y] = de(k); if (pisaP(k) || NO_SUELTO.includes(plano7.get(k) ?? '')) mut.addTileZone(x, y, 7, ZID[zona.get(k)!] ?? 120) }
for (const k of plano6.keys()) { if (!cima(k) && !dentroR(PALACIO, ...de(k))) continue; const [x, y] = de(k); mut.addTileZone(x, y, 6, 127) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 128) }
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

// las llegadas en barco: junto a Rodrigo (muelle de Puerta Vieja) y junto a Nuño (muelle norte de Salmuera, región 4)
const libreAndando = (p: P, r = 2) => { for (let d = 1; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) { const q: P = [p[0] + dx, p[1] + dy, p[2]]; if (Math.max(Math.abs(dx), Math.abs(dy)) === d && transitable(...q) && pasos.has(q.join(',')) && !Object.values(NPC).some(n => n.join(',') === q.join(','))) return q } throw new Error(`sin casilla libre junto a ${p}`) }
const LLEGADA_PUERTO = libreAndando(NPC.Rodrigo)
const LLEGADA_SALMUERA = libreAndando([989, 1953, 7])

// ══ 6. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const fallosSpawn: string[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(CIUDAD, x, y, 10) || dentroR(PUERTO, x, y, 6) || enEspigon(x, y) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || !sueloLibre7(k2(x, y)) || !dentroR(CAJA, x, y) || dentroR(PASO, x, y, 6))) return false
  if (z === 6 && (!cima(k2(x, y)) || reservado.has(k3(x, y, 6)) || dentroR(PALACIO, x, y, 3))) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  fallosSpawn.push(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`); return false
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 9], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_PALACIO[0], PORTAL_PALACIO[1], 12], [FARO[0], FARO[1], 9],
  [CHAMBELAN[0], CHAMBELAN[1], 8], [CAMPO_PENITENTES.cx, CAMPO_PENITENTES.cy, 4], ...RAMPAS.map(rp => [rp.p[0], rp.p[1], 5] as [number, number, number])]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || PENDONES.some(p => p.pos[2] === z && Math.hypot(jx - p.pos[0], jy - p.pos[1]) < 4)) continue
    if (caminos7.has(k2(jx, jy)) && z === 7) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Viñedos Muertos (80-82) y Costa de la Corona (80-82)
rejilla(22, 7, zn('vinedos'), () => pick([['Jabali de los Vinedos', 0.4], ['Salteador del Camino Real', 0.35], ['Lobo del Coto', 0.25]]), () => 2)
rejilla(22, 7, (x, y) => zn('costa')(x, y), () => pick([['Salteador del Camino Real', 0.4], ['Jabali de los Vinedos', 0.35], ['Penitente del Conclave', 0.25]]), () => 2)
// Campiña del Ocaso (81-84), Arrabales (82-85) y Coto Real (84-87)
rejilla(24, 7, zn('campina'), () => pick([['Lobo del Coto', 0.35], ['Astado del Ocaso', 0.35], ['Penitente del Conclave', 0.3]]), () => 2)
rejilla(20, 7, zn('arrabales'), () => pick([['Eco de Cortesano', 0.4], ['Penitente del Conclave', 0.35], ['Salteador del Camino Real', 0.25]]), () => 2)
rejilla(22, 7, zn('coto'), () => pick([['Astado del Ocaso', 0.4], ['Lobo del Coto', 0.35], ['Eco de Cortesano', 0.25]]), () => 2)
// la Ciudad Alta (piso 6, 86-90)
rejilla(18, 6, mz6('colina'), () => pick([['Caballero de la Regencia', 0.45], ['Estatua de la Avenida', 0.3], ['Eco de Cortesano', 0.25]]), () => 2)
// Catacumbas de los Jurados: densidad por piso 4 · 5 · 5,5 · 5,5 · ≤ 12 en la Cripta (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Eco de Cortesano', 'Anima de Jurado', 'Eco de Cortesano'], 9: ['Anima de Jurado', 'Eco de Cortesano', 'Anima de Jurado'], 10: ['Guardian de las Catacumbas', 'Anima de Jurado', 'Estatua de la Avenida'], 11: ['Guardian de las Catacumbas', 'Anima de Jurado', 'Guardian de las Catacumbas'], 12: ['Guardian de las Catacumbas', 'Anima de Jurado', 'Guardian de las Catacumbas'] }
const DENS: Record<number, number> = { 8: 4, 9: 5, 10: 5.5, 11: 5.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'Sala del Escrutinio') return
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
debe('hogar (posada)', HOGAR); debe('atril', TABLON, true); debe('Puerta del Palacio', PORTAL_PALACIO); debe('tablón de los decretos', TABLON_DECRETOS, true)
for (const p of COMPUERTA) debe(`compuerta ${p}`, p)
debe('Gran Chambelán', CHAMBELAN); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de las Catacumbas', [BOCA[0], BOCA[1] + 1, 7]); debe('Primer Jurado', JURADO)
debe('llegada del barco (Puerta Vieja)', LLEGADA_PUERTO); debe('llegada del barco (Salmuera)', LLEGADA_SALMUERA)
for (const p of PENDONES) debe(`pendón ${p.pos}`, p.pos, true)
for (const [n, p] of Object.entries(FAROP)) debe(`Faro de la Corona: ${n}`, p, true)
for (const rp of RAMPAS) debe(`rampa ${rp.nombre}`, [rp.p[0], rp.p[1], 7])
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`catacumbas z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === LAGO ? 8 : s.c === POZO_C ? -5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (const [n, m] of Object.entries(MOJONES)) if (!junto(m[0], m[1], 6, (x, y) => pasos.has(k3(x, y, m[2])))) fallos.push(`mojón ${n} sin casillas alcanzables cerca (${m})`)
// sin la compuerta del Paso del Derrumbe no se llega a Ardamar
{
  const sinPaso = bfs(TEMPLO, new Set(COMPUERTA.map(p => p.join(','))))
  if ([...tierra].some(k => { const [x, y] = de(k); return x <= CAJA.x1 && sinPaso.has(k3(x, y, 7)) })) fallos.push('se llega a Ardamar sin cruzar la compuerta del Paso del Derrumbe')
}
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Lobo del Coto': 14, 'Jabali de los Vinedos': 10, 'Penitente del Conclave': 12, 'Anima de Jurado': 10, 'Estatua de la Avenida': 12,
  'Caballero de la Regencia': 10, 'Salteador del Camino Real': 12, 'Eco de Cortesano': 10 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0, sueltas6 = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
for (const k of plano6.keys()) { const [x, y] = de(k); if (cima(k) && transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const ramp = (n: number) => { const rp = RAMPAS[n]; return pasosA(rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6]) }
const medidas = {
  portal2: pasosA(R8.portal2), paso: pasosA(COMPUERTA[2]), puerta_este: pasosA([1022, 684, 7]), plaza: pasosA([905, 690, 7], true), posada: cerca2(NPC.Leonor), cancilleria: cerca2(NPC.Clemente), atril: pasosA(TABLON, true),
  vinedos: pasosA([1100, 620, 7], true), costa: pasosA([700, 790, 7], true), campina: pasosA([700, 700, 7], true), arrabales: pasosA([760, 640, 7], true), coto: pasosA([680, 420, 7], true),
  espigon_faro: pasosA([FARO[0], FARO[1] - 2, 7], true), colina_sur: ramp(0), colina_oeste: ramp(1), colina_este: ramp(2), plaza_proclamas: pasosA(CHAMBELAN), puerta_palacio: pasosA(PORTAL_PALACIO),
  boca_catacumbas: pasosA([BOCA[0], BOCA[1] + 1, 7]), catacumbas_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), catacumbas_z10: pasosA([ESC_C[0], ESC_C[1] - 3, 10], true),
  catacumbas_z11: pasosA([LAGO[0], LAGO[1] + 8, 11], true), catacumbas_z12: pasosA([POZO_C[0], POZO_C[1] - 5, 12], true),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`Paso ${COMPUERTA[2]}; rampas ${RAMPAS.map(r => r.p.join(',')).join(' · ')}; pendones ${PENDONES.map(s => s.pos.join(',')).join(' · ')}; barco ${LLEGADA_PUERTO} ↔ ${LLEGADA_SALMUERA}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [ARDAMAR]: Ruinas de Ardamar, region 80-90 en la costa continental (tools/map-editor/scripts/construir_ardamar.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-ARDAMAR-${f}`))
  console.log(`respaldo: ${resp}/${marca}-ARDAMAR-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('ad-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'ad-posada', nombre: 'Puerta Vieja: posada La Corona Caída (Leonor)', tipo: 'posada', semillas: [pt([867, 680])], npc: [{ nombre: 'Leonor', pos: pt(NPC.Leonor) }], libres: [{ nombre: 'hogar de Puerta Vieja', pos: pt(HOGAR) }] },
  { id: 'ad-botica', nombre: 'Puerta Vieja: botica (Ines)', tipo: 'tienda', semillas: [pt([926, 680])], npc: [{ nombre: 'Ines', pos: pt(NPC.Ines) }] },
  { id: 'ad-archivo', nombre: 'Puerta Vieja: archivo de la Cancillería (Matilde)', tipo: 'tienda', semillas: [pt([891, 680])], npc: [{ nombre: 'Matilde', pos: pt(NPC.Matilde) }] },
)
inter.origenes_extra = [...(inter.origenes_extra ?? []).filter((o: any) => o.nombre !== 'Plaza de la Fuente'), { nombre: 'Plaza de la Fuente', ...pt([905, 690, 7]) }]
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const caja6 = (n: string) => { let x0 = 1e9, y0 = 1e9, x1 = 0, y1 = 0; for (const [k, m] of mesetaDe) if (m === n && cima(k)) { const [x, y] = de(k); x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y) } return [x0, y0, x1, y1, 6] }
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  ardamar: [CIUDAD.x0, CIUDAD.y0, CIUDAD.x1, CIUDAD.y1, 7], puerta_este: [1012, 676, 1034, 692, 7], cancilleria: [H.cancilleria.x0, H.cancilleria.y0, H.cancilleria.x1, H.cancilleria.y1, 7],
  plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7], espigon: [FARO[0] - 8, FARO[1] - 8, FARO[0] + 8, FARO[1] + 8, 7], colina: caja6('colina'),
  plaza_proclamas: [PLAZA_PROC.cx - PLAZA_PROC.r, PLAZA_PROC.cy - PLAZA_PROC.r, PLAZA_PROC.cx + PLAZA_PROC.r, PLAZA_PROC.cy + PLAZA_PROC.r, 6],
  catacumbas: [CUEVA[9].salas[0].c[0] - 30, CUEVA[9].salas[0].c[1] - 30, CUEVA[9].salas[0].c[0] + 30, CUEVA[9].salas[0].c[1] + 30, 9],
  campo_penitentes: [CAMPO_PENITENTES.cx - 8, CAMPO_PENITENTES.cy - 8, CAMPO_PENITENTES.cx + 8, CAMPO_PENITENTES.cy + 8, 7],
  ...Object.fromEntries(Object.entries(MOJONES).map(([n, [x, y, z]]) => [`mojon_${n}`, [x - 6, y - 6, x + 6, y + 6, z]])),
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.ardamar = {
  caja: CAJA, caja_mar: CAJA_MAR, ciudad: CIUDAD, puerto: PUERTO, muelle: MUELLE, pueblo: H, npc: NPC, hogar: HOGAR, tablon: TABLON, tablon_decretos: TABLON_DECRETOS, fuente: FUENTE,
  portal_palacio: PORTAL_PALACIO, palacio: PALACIO, avenida: AVENIDA, estatuas: ESTATUAS_AV, atriles: ATRILES, boca: BOCA, mausoleo: MAUSOLEO, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA,
  pendones: PENDONES, faro: FAROP, rampas: RAMPAS, chambelan: CHAMBELAN, jurado: JURADO, paso: PASO, compuerta: COMPUERTA, llegada_puerto: LLEGADA_PUERTO, llegada_salmuera: LLEGADA_SALMUERA,
  ruinas: RUINAS, nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_ardamar.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de las Ruinas de Ardamar (maps/vigilia/construccion.json, sección «ardamar») para los scripts del servidor.\n` +
  `ArdamarPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_palacio = ${lua(PORTAL_PALACIO)}, salida_palacio = ${lua([PORTAL_PALACIO[0], PORTAL_PALACIO[1] + 6, 6])},\n` +
  `\tchambelan = ${lua(CHAMBELAN)}, jurado = ${lua(JURADO)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tcompuerta = ${lua(COMPUERTA)}, este_paso = ${lua([COMPUERTA[2][0] + 2, COMPUERTA[2][1], 7])}, oeste_paso = ${lua([COMPUERTA[2][0] - 2, COMPUERTA[2][1], 7])},\n` +
  `\tllegada_puerto = ${lua(LLEGADA_PUERTO)}, llegada_salmuera = ${lua(LLEGADA_SALMUERA)},\n` +
  `\tcaja = ${lua([CAJA.x0, CAJA.y0, CAJA.x1, CAJA.y1])}, ciudad = ${lua([CIUDAD.x0 - 4, CIUDAD.y0 - 4, CIUDAD.x1 + 4, PUERTO.y1 + 12])},\n` +
  `\tpendones = ${lua(PENDONES.map(p => [p.pos[0], p.pos[1], p.pos[2], p.zona]))}, faro_placa = ${lua(FAROP.placa)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(ArdamarPlano.nodos) do\n\tlocal c = clave == "peana2" and "peana" or clave\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = c, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
