// ISLA DE LA RAÍZ ANTIGUA: región 6 (nivel 50-60), una isla exterior al oeste-suroeste de la isla principal, en mar
// abierto (x 100-545, y 2580-3030; el mar se pinta hasta x 556 por el Embarcadero). Plano v1 (vault
// OT-MMO/mapas/region-6/plano.md) con las decisiones del 25-oct (§15 aceptado entero): isla al oeste-suroeste (corrige el
// atlas), una sola isla, regla del Lazo, Tallador sin nombre, Woodland Prince, barco 60/40, el elfo jura una vez más al
// día (solo comodidad), sin nombrar el Pozo, el Cónclave ni a Edric. Ciudad ELFA (temática de raza). Modelo:
// construir_cicatriz.mts (mismas piezas, mismo orden, mismas comprobaciones). Se aplica UNA vez sobre el mapa que ya trae
// [CICATRIZ] (marca «[RAIZ]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_raiz.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/raiz/plano.lua (puntos, piedras, nodos y áreas que usan los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. El mar y la isla: costa irregular con ruido; zonas Ribera de las Lianas (sur y este, playa de raíces), Raízpuerto
//      (risco del este), Bosque de los Mil Troncos (norte, árboles gigantes con copa en los pisos 6 y 5), Claros de los
//      Juramentos (centro), Cañada de las Cascadas (suroeste: meseta en el piso 6, tres ríos turquesa con vados) y Las
//      Calvas (oeste: manchas de ceniza gris entre el verde). Paleta propia «raiz_*» (paleta_biomas.mts).
//   2. Raízpuerto, ciudad elfa: posada El Tronco Verde (zona protegida, hogar n.º 8), Casa del Hilo, herbolario, Guardia
//      de la Raíz, arquería, atalaya del mojón, casitas; plaza del Hilo con atril, hoguera y el Portal de la Raíz
//      (cerrado: Lua); calles de tablón claro y farolas; el Embarcadero de la Raíz con el poste de La Perseverante.
//   3. Poste de La Perseverante en el muelle de Hollín Alto (Cicatriz) y llegada.
//   4. Senda de la Raíz Hueca (pisos 8-12): galerías de raíz, dos bajadas entre cada par de pisos, el Campamento (10), la
//      Cisterna Verde (11, agua que no se pisa), El Nudo (12), boca en los Mil Troncos y cuerda de solo subida (11 → Calvas).
//   5. 11 Piedras de Juramento (el Lazo, Lua), la Raíz Antigua con el portal del Santuario, campamentos, nodos de
//      misiones, zonas 90-98, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo con el barco).
// El Santuario de los Juramentos NO va aquí: es una plantilla instanciada (construir_santuario.mts).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ, cambioPiso } from './lib_plantilla.mts'
import { suelo as sueloBioma, deco as decoBioma, calvaGris } from './paleta_biomas.mts'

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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/raiz/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261027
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
if (!map.rawDescriptions.some((d: string) => d.includes('[CICATRIZ]'))) { console.error(`${MAPA} no tiene [CICATRIZ]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[RAIZ]'))) { console.error(`${MAPA} ya tiene la Isla de la Raíz Antigua. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Isla de la Raíz Antigua')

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


// ══ 0. Puntos y geometría (vault: region-6/plano.md §1-§4 con las decisiones del 25-oct) ════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(100, 2580, 545, 3030)                  // decisión 1: isla al oeste-suroeste (corrige el atlas)
const CAJA_MAR = rect(100, 2580, 556, 3030)              // el mar llega a x 556 para que el Embarcadero no mire al vacío
const PUEBLO = rect(440, 2830, 532, 2900)
// contorno de la isla (se deforma con ruido); el pueblo y la calle del Embarcadero son tierra siempre
const ISLA_POLI: [number, number][] = [[130, 2610], [180, 2596], [230, 2604], [270, 2592], [330, 2600], [360, 2624], [392, 2604], [450, 2598], [500, 2610], [526, 2650],
  [518, 2690], [534, 2730], [536, 2800], [536, 2905], [522, 2948], [530, 2975], [500, 3008], [440, 2998], [400, 3016], [330, 3010], [300, 2996], [260, 3013], [200, 3012],
  [150, 3000], [128, 2970], [120, 2920], [136, 2880], [118, 2840], [116, 2760], [130, 2720], [118, 2680], [124, 2640]]
const enIsla = (x: number, y: number) => dentroR(PUEBLO, x, y, 3) || (y >= 2866 && y <= 2870 && x >= 440 && x <= 535)
  || enPoli(ISLA_POLI, x + (ruido(x, y, 15, 5) - 0.5) * 20 + (ruido(x, y, 4, 6) - 0.5) * 5, y + (ruido(x, y, 15, 9) - 0.5) * 20 + (ruido(x, y, 4, 10) - 0.5) * 5)
// la meseta de la Cañada de las Cascadas (piso 6, montaña en el 7): de su borde bajan los tres ríos
const CANADA6: [number, number][] = [[150, 2915], [240, 2912], [265, 2935], [255, 2962], [205, 2970], [160, 2966], [146, 2940]]
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 7) - 0.5) * 10 + (ruido(x, y, 3, 17) - 0.5) * 3, y + (ruido(x, y, 9, 8) - 0.5) * 10 + (ruido(x, y, 3, 18) - 0.5) * 3)
const RIOS: [number, number][][] = [[[160, 2968], [156, 2990], [150, 3016]], [[210, 2972], [212, 2992], [216, 3016]], [[257, 2952], [275, 2972], [292, 2992], [304, 3016]]]
const VADOS: [number, number][] = [[156, 2990], [212, 2992], [276, 2973]]   // «se cruzan por piedras»: 5-8 casillas de vado
// rampas (piso 7 → 6): norte = 1956 en (x,y) y 1957 en (x,y+1), llega a (x,y-1,6); este = 1950 en (x,y) y 1951 en (x-1,y), llega a (x+1,y,6)
const RAMPAS: { nombre: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida sur a la meseta de las Cascadas', tipo: 'norte', p: [205, 2969] }, { nombre: 'subida oeste a la meseta', tipo: 'este', p: [148, 2940] },
]
// Raízpuerto (ciudad elfa)
const H = {
  calleNorte: rect(440, 2855, 532, 2857), calleSur: rect(440, 2867, 535, 2869), calleNS: rect(490, 2830, 492, 2900),
  plaza: rect(486, 2858, 497, 2869),
  posada: rect(444, 2838, 462, 2854), puertaPosada: [453, 2854] as [number, number],
  hilo: rect(470, 2840, 484, 2854), puertaHilo: [477, 2854] as [number, number],
  herbolario: rect(506, 2842, 518, 2854), puertaHerbolario: [512, 2854] as [number, number],
  guardia: rect(495, 2832, 503, 2840), puertaGuardia: [495, 2836] as [number, number],
  arqueria: rect(476, 2872, 486, 2882), puertaArqueria: [481, 2872] as [number, number],
  atalaya: rect(518, 2878, 526, 2886), puertaAtalaya: [522, 2878] as [number, number],
  casitas: [[rect(444, 2872, 452, 2880), [448, 2872]], [rect(460, 2872, 468, 2880), [464, 2872]], [rect(498, 2873, 506, 2881), [502, 2873]]] as [R, [number, number]][],
}
const HOGUERA_PLAZA: [number, number] = [494, 2863]
const TABLON: P = [488, 2859, 7]
const PORTAL_RAIZ: P = [496, 2860, 7]                    // Portal de la Raíz (cerrado: Lua)
const HOGAR: P = [458, 2850, 7]
const NPC: Record<string, P> = {
  Aralia: [450, 2843, 7], 'Madre Hiedra': [477, 2846, 7], Enebro: [499, 2836, 7], Sauco: [512, 2846, 7], Brezo: [481, 2877, 7],
  Tilo: [522, 2882, 7], Zarza: [489, 2864, 7], Nogal: [215, 2852, 7],
}
// caminos (tierra de selva, 3 de ancho); los últimos 60-100 pasos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; z: number }[] = [
  { nombre: 'Camino de la Ribera', pts: [[491, 2901], [484, 2930], [455, 2958], [410, 2982]], radio: 1.1, z: 7 },
  { nombre: 'Camino de los Mil Troncos', pts: [[491, 2829], [474, 2792], [438, 2752], [390, 2722], [348, 2700]], radio: 1.1, z: 7 },
  { nombre: 'Camino de los Claros', pts: [[439, 2856], [412, 2860], [382, 2866], [352, 2860]], radio: 1.1, z: 7 },
  { nombre: 'Senda de las Calvas', pts: [[352, 2860], [322, 2850], [292, 2836], [262, 2822]], radio: 1.0, z: 7 },
  { nombre: 'Senda de la Cañada', pts: [[382, 2866], [356, 2898], [318, 2928], [284, 2952]], radio: 1.0, z: 7 },
]
const EMB_Y = [2867, 2868, 2869]                          // el Embarcadero sigue la calle sur hasta x 541
const EMB_X1 = 541
const POSTE_EMB: P = [EMB_X1, 2868, 7], LLEGADA_EMB: P = [EMB_X1 - 2, 2868, 7]
const BOCA: [number, number] = [310, 2650]               // raíz caída en los Mil Troncos (agujero 385 y escala abajo)
const SALIDA_CUERDA: P = [150, 2780, 7]
const PORTAL_SANTUARIO: P = [178, 2792, 7]               // la puerta tallada al pie de la Raíz Antigua
const FRESNO: P = [205, 2740, 7]                         // campamento del Olvidado Fresno (H8)
const TRONCO: P = [340, 2880, 7]                         // el Tronco Gimiente (S13)
const CAMPO_GUARDAS = { cx: 384, cy: 2888, r: 5 }         // campamento de guardabosques de los Claros
// las 11 Piedras de Juramento (§2.1): 2 en la Ribera, el círculo de 4 en los Claros, 2 en el Bosque, 1 en la Cañada, 2 en las Calvas
const CIRCULO: [number, number] = [330, 2840]
const PIEDRAS_DEF: { zona: string; p: [number, number] }[] = [
  { zona: 'ribera', p: [512, 2924] }, { zona: 'ribera', p: [468, 2972] },
  { zona: 'claros', p: [CIRCULO[0] - 4, CIRCULO[1] - 4] }, { zona: 'claros', p: [CIRCULO[0] + 4, CIRCULO[1] - 4] }, { zona: 'claros', p: [CIRCULO[0] - 4, CIRCULO[1] + 4] }, { zona: 'claros', p: [CIRCULO[0] + 4, CIRCULO[1] + 4] },
  { zona: 'bosque', p: [420, 2700] }, { zona: 'bosque', p: [300, 2760] }, { zona: 'canada', p: [226, 2990] },
  { zona: 'calvas', p: [190, 2700] }, { zona: 'calvas', p: [232, 2872] },
]
// las marcas de S8 (Mojones de la Raíz) y el rastro de la Cierva Blanca (S15)
const MARCAS = { embarcadero: [LLEGADA_EMB[0], LLEGADA_EMB[1]] as [number, number], primera_piedra: CIRCULO, cascadas: [205, 2985] as [number, number], borde_calvas: [258, 2830] as [number, number] }
const RASTRO: [number, number][] = [[300, 2815], [352, 2830], [410, 2910], [270, 2890]]
// Senda de la Raíz Hueca (pisos 8-12)
type Sala = { nombre: string; c: [number, number]; r: number }
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada de la boca', c: [310, 2654], r: 4 }, { nombre: 'sala de las raíces', c: [285, 2672], r: 6.5 }, { nombre: 'sala de la luz verde', c: [322, 2690], r: 6.5 },
      { nombre: 'hueco de los retoños', c: [258, 2700], r: 6.5 }, { nombre: 'galería de las mantis', c: [300, 2716], r: 6 }, { nombre: 'callejón de las luciérnagas', c: [234, 2680], r: 5 },
      { nombre: 'la raíz caída', c: [276, 2736], r: 5 }],
    tuneles: [[[310, 2654], [298, 2662], [285, 2672]], [[310, 2654], [318, 2672], [322, 2690]], [[285, 2672], [270, 2688], [258, 2700]], [[322, 2690], [310, 2704], [300, 2716]],
      [[258, 2700], [244, 2690], [234, 2680]], [[258, 2700], [266, 2720], [276, 2736]], [[300, 2716], [288, 2728], [276, 2736]]],
  },
  9: {
    salas: [{ nombre: 'Galería mayor', c: [270, 2702], r: 7.6 }, { nombre: 'vena del norte', c: [246, 2676], r: 6.5 }, { nombre: 'vena del este', c: [304, 2680], r: 6 },
      { nombre: 'vena del sur', c: [254, 2736], r: 6.5 }, { nombre: 'vena honda', c: [304, 2726], r: 6 }, { nombre: 'callejón ámbar', c: [222, 2706], r: 4.5 }],
    tuneles: [[[270, 2702], [258, 2689], [246, 2676]], [[270, 2702], [287, 2691], [304, 2680]], [[270, 2702], [262, 2719], [254, 2736]], [[270, 2702], [287, 2714], [304, 2726]],
      [[246, 2676], [232, 2690], [222, 2706]], [[254, 2736], [280, 2738], [304, 2726]]],
  },
  10: {
    salas: [{ nombre: 'El Campamento', c: [250, 2720], r: 7.2 }, { nombre: 'tallas del oeste', c: [214, 2696], r: 5 }, { nombre: 'tallas del este', c: [286, 2696], r: 5 },
      { nombre: 'tallas del norte', c: [250, 2682], r: 5 }, { nombre: 'tallas del sur', c: [228, 2754], r: 5 }, { nombre: 'callejón de los rotos', c: [282, 2752], r: 4 }],
    tuneles: [[[250, 2720], [232, 2708], [214, 2696]], [[250, 2720], [268, 2708], [286, 2696]], [[250, 2720], [250, 2700], [250, 2682]], [[214, 2696], [232, 2686], [250, 2682]],
      [[250, 2720], [238, 2738], [228, 2754]], [[286, 2696], [286, 2726], [282, 2752]], [[228, 2754], [256, 2758], [282, 2752]]],
  },
  11: {
    salas: [{ nombre: 'La Cisterna Verde', c: [220, 2742], r: 11 }, { nombre: 'repisa del oeste', c: [190, 2722], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [182, 2764], r: 4.5 },
      { nombre: 'repisa del sur', c: [242, 2770], r: 4 }],
    tuneles: [[[220, 2742], [204, 2732], [190, 2722]], [[220, 2742], [200, 2754], [182, 2764]], [[220, 2742], [232, 2758], [242, 2770]]],
  },
  12: {
    salas: [{ nombre: 'El Nudo', c: [205, 2745], r: 10.5 }],
    tuneles: [],
  },
}
const ENLACES: P[] = [[262, 2704, 8], [298, 2720, 8], [250, 2736, 9], [300, 2724, 9], [216, 2700, 10], [230, 2752, 10], [194, 2724, 11], [240, 2768, 11]]   // 485 en (x,y,z) → (x,y-1,z+1); 1954 en z+1 vuelve a (x,y+1,z)
const CUERDA: P = [182, 2768, 11]
const CISTERNA = CUEVA[11].salas[0].c, NUDO_C = CUEVA[12].salas[0].c
const NUDO_VIEJO: P = [NUDO_C[0], NUDO_C[1] + 6, 12]      // jefe raro del piso 12 (cada 30 min)
const CAMPAMENTO_C = CUEVA[10].salas[0].c

// ══ 1. El mar y la isla ═══════════════════════════════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA_MAR)) for (const z of [5, 6, 7, 8]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA_MAR)) { if (dentroR(CAJA, x, y, 0) && enIsla(x, y)) tierra.add(k2(x, y)); else mar.add(k2(x, y)) }
// islotes sueltos (el ruido deja trozos de tierra en el mar): solo cuenta el trozo grande
{
  const inicio = k2(491, 2860); const vis = new Set([inicio]); const cola = [inicio]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (tierra.has(v) && !vis.has(v)) { vis.add(v); cola.push(v) } } }
  for (const k of [...tierra]) if (!vis.has(k)) { tierra.delete(k); mar.add(k); suma('islotes_quitados') }
}
// distancia al mar (Chebyshev, hasta 3) para la paleta de la orilla
const aguaD = new Map<string, number>()
for (const k of tierra) { const [x, y] = de(k); let d = 99; for (let r = 1; r <= 3 && d === 99; r++) for (let dy = -r; dy <= r && d === 99; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === r && mar.has(k2(x + dx, y + dy))) { d = r; break } aguaD.set(k, d) }
const canada6 = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (enMeseta(CANADA6, x, y) && (aguaD.get(k) ?? 99) > 6) canada6.add(k) }
const meseta = (k: string) => canada6.has(k)
// ríos de la Cañada (agua turquesa que no se pisa) con sus vados; no entran en la meseta
const rio = new Set<string>()
for (const r of RIOS) for (const k of franja(r, 1.2)) if (tierra.has(k) && !meseta(k)) rio.add(k)
const vado = new Set<string>()
for (const [vx, vy] of VADOS) for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const k = k2(vx + dx, vy + dy); if (rio.has(k) && Math.hypot(dx, dy) <= 3.6) vado.add(k) }
for (const k of vado) rio.delete(k)
const zonaDe = (x0: number, y0: number) => {
  const k = k2(x0, y0)
  if (dentroR(PUEBLO, x0, y0)) return 'pueblo'
  if (canada6.has(k)) return 'meseta'
  // las fronteras entre zonas se deforman con ruido (que no se vea una línea recta al cruzar)
  const x = x0 + (ruido(x0, y0, 34, 61) - 0.5) * 56 + (ruido(x0, y0, 9, 63) - 0.5) * 10, y = y0 + (ruido(x0, y0, 34, 62) - 0.5) * 56 + (ruido(x0, y0, 9, 64) - 0.5) * 10
  if ((y >= 2905 && x >= 300) || (x >= 430 && y >= 2800)) return 'ribera'
  if (x < 300 && y >= 2900) return 'canada'
  if (x < 255) return 'calvas'
  if (y < 2805) return 'bosque'
  return 'claros'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'raiz_pueblo', meseta: 'raiz_meseta', ribera: 'raiz_ribera', bosque: 'raiz_bosque', claros: 'raiz_claros', canada: 'raiz_canada', calvas: 'raiz_calvas' }
const biomaDe = (k: string) => { const z = zona.get(k)!; return z !== 'pueblo' && z !== 'meseta' && (aguaD.get(k) ?? 99) <= 2 ? 'raiz_ribera' : BIOMA[z] }
const ctx = (k: string, libre = true) => ({ agua: aguaD.get(k) ?? 99, pozos: false, libre })
// lo que no se cubre de deco: caminos, edificios, campamentos, bocas
const caminos7 = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) if (tierra.has(k)) caminos7.add(k)
const calles = new Set<string>()
for (const r of [H.calleNorte, H.calleSur, H.calleNS, H.plaza]) for (const [x, y] of celdas(r)) if (tierra.has(k2(x, y))) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.hilo, H.herbolario, H.guardia, H.arqueria, H.atalaya, ...H.casitas.map(c => c[0])]
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
secoR(BOCA[0], BOCA[1], 2); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2); secoR(FRESNO[0], FRESNO[1], 4); secoR(TRONCO[0], TRONCO[1], 3)
secoR(CAMPO_GUARDAS.cx, CAMPO_GUARDAS.cy, CAMPO_GUARDAS.r + 1); secoR(PORTAL_SANTUARIO[0], PORTAL_SANTUARIO[1], 3)
for (const pd of PIEDRAS_DEF) secoR(pd.p[0], pd.p[1], 2)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 2)
for (const k of seco) { rio.delete(k) }
const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
for (const k of mar) plano7.set(k, 'sea')
for (const k of tierra) {
  const [x, y] = de(k)
  if (meseta(k)) { plano7.set(k, 'mountain'); continue }
  if (rio.has(k)) { plano7.set(k, 'clear water'); continue }
  if (vado.has(k)) { plano7.set(k, 'muddy sand'); continue }
  plano7.set(k, sueloBioma(biomaDe(k), x, y, ctx(k)))
}
// la cima de la meseta (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado)
for (const k of canada6) {
  const [x, y] = de(k)
  if (!N8.every(([dx, dy]) => meseta(k2(x + dx, y + dy)))) continue
  plano6.set(k, sueloBioma('raiz_meseta', x, y, ctx(k)))
}
for (const k of caminos7) if (plano7.has(k) && !meseta(k) && !rio.has(k) && !vado.has(k)) plano7.set(k, 'jungle dirt')
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'light wooden floor')
// conectividad del piso 7 fuera de la meseta: los trozos sueltos se unen con un paso o se vuelven montaña
const NOPISA = ['mountain', 'sea', 'clear water']
const pisaP = (k: string) => plano7.has(k) && !NOPISA.includes(plano7.get(k)!)
const ORIGEN7 = k2(491, 2860)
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
    while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); const k = k2(x, y); if (plano7.has(k) && !pisaP(k) && tierra.has(k)) { plano7.set(k, rio.has(k) ? 'muddy sand' : 'dirt mountain ground'); canada6.delete(k); rio.delete(k); suma('pasos_abiertos') } }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
suma('casillas_z7_tierra', tierra.size); suma('mar_z7', mar.size); suma('cima_z6', plano6.size); suma('rio', rio.size); suma('vados', vado.size)
// el Embarcadero: tablones sobre el mar desde la costa hasta x 541
const embarcadero = new Set<string>()
for (const y of EMB_Y) for (let x = 500; x <= EMB_X1; x++) { const k = k2(x, y); if (!tierra.has(k) || plano7.get(k) === 'sea') { embarcadero.add(k); suelo(x, y, 7, 'wooden floor'); plano7.set(k, 'embarcadero') } }
for (let x = EMB_X1 - 1; x <= EMB_X1 + 1; x++) for (const y of [EMB_Y[0] - 1, EMB_Y[2] + 1]) if (plano7.get(k2(x, y)) === 'sea') { suelo(x, y, 7, 'wooden floor'); plano7.set(k2(x, y), 'embarcadero'); embarcadero.add(k2(x, y)) }
if (!embarcadero.has(k2(EMB_X1, 2868))) throw new Error('el Embarcadero no llega al mar')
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
// casas elfas: muro de madera, suelo de tablón claro, tejado (rematar_edificios.mts le pone los bordes)
function casa(r: R, puertaEn: [number, number], muro = 'wooden wall', pz = false, piso = 'light wooden floor') {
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
// 2.1 Raízpuerto
casa(H.posada, H.puertaPosada, 'wooden wall', true)
for (const r of [[H.hilo, H.puertaHilo], [H.herbolario, H.puertaHerbolario], [H.guardia, H.puertaGuardia], [H.arqueria, H.puertaArqueria], [H.atalaya, H.puertaAtalaya], ...H.casitas] as [R, [number, number]][]) casa(r[0], r[1])
mut.borderizeSelection(tocadas)
{ // posada El Tronco Verde (Aralia): barra, toneles, mesas; el brote nuevo del tronco junto a la puerta
  const P0 = H.posada
  for (let x = P0.x0 + 1; x <= P0.x1 - 1; x++) mesa(x, 2844)   // la barra cierra la trastienda de Aralia
  poner(445, 2839, 7, 2520); poner(446, 2839, 7, 2521); poner(447, 2839, 7, 2742); poner(455, 2839, 7, 2535); poner(460, 2839, 7, 2520); poner(461, 2840, 7, 2523)
  for (const [x, y] of [[447, 2849], [451, 2849]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(461, 2847, 7, 2518); poner(461, 2848, 7, 2516); poner(461, 2852, 7, 2518); poner(461, 2853, 7, 2516)
  for (const x of [445, 447, 449, 451, 453, 455, 457, 459, 461]) lamparaN(x, P0.y0); for (const y of [2840, 2842, 2845, 2847, 2849, 2851, 2853]) lamparaO(P0.x0, y)
  poner(453, P0.y0, 7, 2597, { text: 'El Tronco Verde. Aralia da cama, sopa de raices y pan de bellota. El tronco que da nombre a la posada esta vivo. Di hogar para despertar aqui con la Piedra de Hogar.' })
  const brote = [H.puertaPosada[0] + 2, H.puertaPosada[1] + 1] as [number, number]
  quitarDeco(...brote); poner(brote[0], brote[1], 7, 3901); reservar(brote[0], brote[1], 7, 0)   // el brote nuevo (S1)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // herbolario de Sauco: mostrador, estantes de frascos, el caldero
  const r = H.herbolario
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, 2847)
  poner(507, 2843, 7, 2006); poner(517, 2843, 7, 2525); poner(517, 2853, 7, 3686)
  for (const x of [507, 509, 511, 513, 515, 517]) lamparaN(x, r.y0); for (const y of [2844, 2846, 2849, 2851, 2853]) lamparaO(r.x0, y)
  poner(512, r.y0, 7, 2597, { text: 'Herbolario de Sauco. Pociones, antidotos y balsamo de calma. Se compra savia ambar y hojas de plata.' })
}
{ // Casa del Hilo (Madre Hiedra): la custodia de los juramentos
  const r = H.hilo
  for (const x of [471, 473, 475, 477, 479, 481, 483]) lamparaN(x, r.y0); for (const y of [2842, 2845, 2848, 2851]) lamparaO(r.x0, y)
  for (let x = r.x0 + 1; x <= r.x1 - 1; x++) mesa(x, 2847)   // el atril de los juramentos cierra la sala de Madre Hiedra
  poner(477, r.y0, 7, 2597, { text: 'Casa del Hilo. Madre Hiedra guarda aqui los juramentos de la isla. Se habla bajo.' })
  poner(472, 2842, 7, 3901); poner(482, 2842, 7, 3901)
}
{ // Guardia de la Raíz (Enebro), arquería (Brezo), atalaya del mojón (Tilo)
  lamparaN(498, H.guardia.y0); lamparaN(501, H.guardia.y0); poner(502, 2839, 7, 2523)
  lamparaN(478, H.arqueria.y0); lamparaN(484, H.arqueria.y0); poner(477, 2881, 7, 2742); poner(485, 2881, 7, 2525)
  lamparaN(520, H.atalaya.y0); lamparaN(524, H.atalaya.y0); poner(519, 2885, 7, 2523); poner(525, 2885, 7, 3687)
  poner(481, H.arqueria.y0, 7, 2597, { text: 'Arqueria y cesteria de Brezo. Arcos, flechas y reparaciones. Se compra madera viva.' })
}
for (const [r] of H.casitas) { poner(r.x0 + 1, r.y0 + 1, 7, 2518); poner(r.x0 + 1, r.y0 + 2, 7, 2516); poner(r.x1 - 1, r.y1 - 1, 7, 2523); lamparaN(r.x0 + 3, r.y0) }
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 8550, 9164], 0.36)
{ // la trastienda de Aralia: lo que el mobiliario dejó suelto detrás de la barra se ocupa con leña (I3)
  const pasa = (x: number, y: number) => y >= 2839 && y <= 2843 && x >= 445 && x <= 461 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Aralia[0], NPC.Aralia[1])]); const c: [number, number][] = [[NPC.Aralia[0], NPC.Aralia[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  let i = 0
  for (let y = 2839; y <= 2843; y++) for (let x = 445; x <= 461; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, [2742, 2520, 2525][i++ % 3])
}
{ // la sala de Madre Hiedra, detrás del atril: lo suelto se ocupa con estantes de juramentos
  const pasa = (x: number, y: number) => y >= 2841 && y <= 2846 && x >= 471 && x <= 483 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC['Madre Hiedra'][0], NPC['Madre Hiedra'][1])]); const c: [number, number][] = [[NPC['Madre Hiedra'][0], NPC['Madre Hiedra'][1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  let i = 0
  for (let y = 2841; y <= 2846; y++) for (let x = 471; x <= 483; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, [2525, 3687, 3686][i++ % 3])
}
{ // la trastienda de Sauco, igual
  const pasa = (x: number, y: number) => y >= 2843 && y <= 2846 && x >= 507 && x <= 517 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Sauco[0], NPC.Sauco[1])]); const c: [number, number][] = [[NPC.Sauco[0], NPC.Sauco[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  for (let y = 2843; y <= 2846; y++) for (let x = 507; x <= 517; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, 3686)
}
amueblar(H.herbolario, H.puertaHerbolario, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(H.hilo, H.puertaHilo, [2523, 2525, 3687, 3686, 9164, 2521], 0.3)
// plaza del Hilo: hoguera de cocina, atril de encargos (Lua: tablón «raiz»), el Portal de la Raíz (Lua), farolas de savia
{
  poner(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1998); LUCES.push([HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7]); reservar(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  reservar(PORTAL_RAIZ[0], PORTAL_RAIZ[1], 7, 1)
  cartel(PORTAL_RAIZ[0] + 1, PORTAL_RAIZ[1] - 1, 'El Portal de la Raiz. Las raices lo tienen cerrado: la Raiz no abre caminos que no se le han pedido.')
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || calles.has(k2(x, y))) return; poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (const x of [442, 450, 458, 466, 474, 484, 500, 508, 516, 524]) { farola(x, 2854); farola(x, 2870) }
  for (const y of [2834, 2842, 2850, 2878, 2886, 2894]) { farola(489, y); farola(493, y) }
  farola(485, 2858); farola(498, 2866)
  cartel(439, 2854, 'Bienvenido a Raizpuerto, ciudad de los elfos de la Raiz. Posada El Tronco Verde al norte. Niveles 50 a 60.')
  cartel(493, 2829, 'Raizpuerto, puerta norte. Al norte, el Bosque de los Mil Troncos y la boca de la Senda de la Raiz Hueca.')
  cartel(493, 2901, 'Raizpuerto, puerta sur. Al sur, la Ribera de las Lianas. Al suroeste, la Canada de las Cascadas.')
  cartel(534, 2866, 'Embarcadero de la Raiz. La Perseverante, de la capitana Hesper, amarra aqui. Usa el poste para volver a Hollin Alto.')
  for (const p of [[439, 2854], [493, 2829], [493, 2901], [534, 2866], [PORTAL_RAIZ[0] + 1, PORTAL_RAIZ[1] - 1]]) reservar(p[0], p[1], 7, 0)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// árboles del pueblo: Raízpuerto se levanta entre troncos (árboles gigantes fuera de calles y casas)
const ARBOLES_PUEBLO: P[] = []
for (const [x, y] of [[466, 2832], [442, 2862], [470, 2862], [504, 2860], [522, 2862], [512, 2892], [470, 2890], [446, 2890], [528, 2840], [484, 2834]] as [number, number][]) {
  const pie = celdas(rect(x - 1, y - 1, x + 2, y + 2))
  if (!pie.every(([a, b]) => tierra.has(k2(a, b)) && !calles.has(k2(a, b)) && !edificios.some(r => dentroR(r, a, b, 1)) && !reservado.has(k3(a, b, 7)) && soloSuelo(a, b) && pisaP(k2(a, b)))) continue
  mut.paintDoodad(x, y, 7, db('giant tree')); ARBOLES_PUEBLO.push([x, y, 7])
  for (const [a, b] of celdas(rect(x, y, x + 1, y + 1))) { reservar(a, b, 7, 1); plano7.set(k2(a, b), 'arbol') }
}
suma('arboles_pueblo', ARBOLES_PUEBLO.length)
// 2.2 Embarcadero: poste de La Perseverante (Lua: actionid 45361) y amarres
{
  poner(POSTE_EMB[0], POSTE_EMB[1], 7, 2012, { text: 'Embarcadero de la Raiz. La Perseverante vuelve a Hollin Alto (40 monedas). Usa el poste.', actionId: 45361 })
  for (const [x, y, id] of [[EMB_X1 - 1, EMB_Y[0] - 1, 2745], [EMB_X1 + 1, EMB_Y[2] + 1, 2523]] as P[]) if (T(x, y, 7)) poner(x, y, 7, id)
  reservar(LLEGADA_EMB[0], LLEGADA_EMB[1], 7, 1); reservar(POSTE_EMB[0], POSTE_EMB[1], 7, 1)
}
// 2.3 Muelle de Hollín Alto (Cicatriz): segundo poste, el de La Perseverante (Lua: actionid 45360)
const cic = JSON.parse(leer(path.join(DIR, 'construccion.json'))).cicatriz
if (!cic?.muelle) throw new Error('construccion.json sin cicatriz.muelle')
const LLEGADA_HOLLIN: P = cic.muelle.llegada
let POSTE_HOLLIN: P | null = null
for (const [x, y] of [[cic.muelle.x[0], cic.muelle.y + 4], [cic.muelle.x[0], cic.muelle.y + 2], [cic.muelle.x[2], cic.muelle.y + 3]] as [number, number][]) {
  const t = T(x, y, 7); if (!POSTE_HOLLIN && t && soloSuelo(x, y) && !(x === LLEGADA_HOLLIN[0] && y === LLEGADA_HOLLIN[1])) POSTE_HOLLIN = [x, y, 7]
}
if (!POSTE_HOLLIN) throw new Error('sin sitio en el muelle de Hollín Alto para el poste de La Perseverante')
poner(POSTE_HOLLIN[0], POSTE_HOLLIN[1], 7, 2012, { text: 'La Perseverante, de la capitana Hesper. Al oeste, a la Isla de la Raiz Antigua (60 monedas). Solo con la lente de cadencia en el farol.', actionId: 45360 })
// 2.4 Rampa de la meseta de la Cañada: se ajusta al borde real (la meseta tiene el borde deformado con ruido)
const m6 = (x: number, y: number) => plano6.has(k2(x, y)), mz = (x: number, y: number) => meseta(k2(x, y))
for (const rp of RAMPAS) {
  const [x0, y0] = rp.p; let ok = false
  for (const d of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8, 9, -9, 10, -10]) {
    if (ok) break
    for (let e = -8; e <= 8 && !ok; e++) {
      if (rp.tipo === 'norte') {
        const x = x0 + d, y = y0 + e
        if (mz(x, y) && !mz(x, y + 1) && !mz(x, y + 2) && pisaP(k2(x, y + 1)) && pisaP(k2(x, y + 2)) && mz(x - 1, y - 1) && mz(x + 1, y - 1) && m6(x, y - 2)) { rp.p = [x, y]; ok = true }
      } else {
        const x = x0 + e, y = y0 + d
        if (mz(x, y) && !mz(x - 1, y) && !mz(x - 2, y) && pisaP(k2(x - 1, y)) && pisaP(k2(x - 2, y)) && mz(x + 1, y - 1) && mz(x + 1, y + 1) && m6(x + 2, y)) { rp.p = [x, y]; ok = true }
      }
    }
  }
  if (!ok) throw new Error(`${rp.nombre}: no encuentro el borde de la meseta cerca de ${rp.p}`)
}
for (const rp of RAMPAS) {
  const [x, y] = rp.p
  const arriba: [number, number] = rp.tipo === 'norte' ? [x, y - 1] : [x + 1, y]
  const abajo: [number, number] = rp.tipo === 'norte' ? [x, y + 1] : [x - 1, y]
  if (!plano6.has(k2(...arriba))) {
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
// 2.5 Piedras de Juramento (Lua: actionid 45362; raiz/lazo.lua las nombra y guarda sus Ligados)
const PIEDRAS: { zona: string; pos: P }[] = []
for (const pd of PIEDRAS_DEF) {
  const [x, y] = pd.p
  if (!pisaP(k2(x, y)) || !N4.every(([dx, dy]) => pisaP(k2(x + dx, y + dy)))) throw new Error(`Piedra de Juramento ${pd.zona} (${x},${y}): no se pisa alrededor`)
  quitarDeco(x, y); poner(x, y, 7, 2255, { actionId: 45362 }); PIEDRAS.push({ zona: pd.zona, pos: [x, y, 7] }); reservar(x, y, 7, 2)
}
cartel(CIRCULO[0], CIRCULO[1] - 6, 'Claro de la Primera Piedra. Lo que se jura, se comparte. Un juramento pide a otro.'); reservar(CIRCULO[0], CIRCULO[1] - 6, 7, 0)
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const x = CIRCULO[0] + dx, y = CIRCULO[1] + dy; if (pisaP(k2(x, y))) { suelo(x, y, 7, 'grass (jungle)'); reservar(x, y, 7, 0) } }
// 2.6 La Raíz Antigua: la Corona (árboles enormes), la puerta tallada y el portal del Santuario
{
  const [px, py] = PORTAL_SANTUARIO
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const x = px + dx, y = py + dy; if (pisaP(k2(x, y))) { quitarDeco(x, y); suelo(x, y, 7, Math.hypot(dx, dy) <= 1.5 ? 'stone floor' : 'mossy floor'); reservar(x, y) } }
  mut.borderizeSelection(tocadas)
  for (const [dx, dy] of [[-2, -1], [2, -1]]) poner(px + dx, py + dy, 7, 2152)   // la puerta tallada: dos pilares de raíz
  cartel(px + 3, py + 2, 'La Raiz Antigua. El Santuario de los Juramentos, mazmorra de grupo, niveles 56 a 60. Lo que se jura entre todos, entre todos se carga.')
  reservar(px + 3, py + 2, 7, 0)
}
const CORONA: P[] = []
for (const [x, y] of [[170, 2780], [184, 2779], [162, 2792], [190, 2800], [168, 2806]] as [number, number][]) {
  let puesto = false
  for (let d = 0; d <= 4 && !puesto; d++) for (let e = -d; e <= d && !puesto; e++) {
    const cx = x + e, cy = y + (d - Math.abs(e))
    const pie = celdas(rect(cx, cy, cx + 2, cy + 2))
    if (!pie.every(([a, b]) => pisaP(k2(a, b)) && !reservado.has(k3(a, b, 7)) && soloSuelo(a, b) && zona.get(k2(a, b)) === 'calvas')) continue
    mut.paintDoodad(cx, cy, 7, db('enormous tree')); CORONA.push([cx, cy, 7]); puesto = true
    for (const [a, b] of pie) { reservar(a, b, 7, 1); plano7.set(k2(a, b), 'arbol') }
  }
}
suma('corona_arboles_enormes', CORONA.length)
// 2.7 Campamentos: Fresno el Olvidado (Calvas), guardabosques (Claros); el Tronco Gimiente; la boca de la Senda
{
  mut.paintDoodad(FRESNO[0] - 3, FRESNO[1] - 3, 7, db('gray striped tent')); poner(FRESNO[0] + 2, FRESNO[1] + 2, 7, 1998); LUCES.push([FRESNO[0] + 2, FRESNO[1] + 2, 7])
  reservar(FRESNO[0], FRESNO[1], 7, 1)
  cartel(FRESNO[0] + 4, FRESNO[1] - 3, 'Campamento de los Olvidados. Alguien grabo en la corteza: no preguntes mi nombre.'); reservar(FRESNO[0] + 4, FRESNO[1] - 3, 7, 0)
  const c = CAMPO_GUARDAS
  mut.paintDoodad(c.cx - 3, c.cy - 3, 7, db('gray striped tent')); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
  for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 2742]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  cartel(c.cx + 5, c.cy - 3, 'Campamento de los guardabosques de la Raiz. Al oeste, las Calvas: donde la ceniza avanza.'); reservar(c.cx + 5, c.cy - 3, 7, 0)
  reservar(TRONCO[0], TRONCO[1], 7, 3)
}
// 2.8 Árboles gigantes de los Mil Troncos (copa en los pisos 6 y 5): rejilla con salto, nunca sobre un camino
const GIGANTES: P[] = []
for (let y = 2608; y <= 2796; y += 17) for (let x = 268; x <= 524; x += 19) {
  const cx = x + Math.floor(Math.random() * 9) - 4, cy = y + Math.floor(Math.random() * 9) - 4
  const pie = celdas(rect(cx - 1, cy - 1, cx + 2, cy + 2))
  if (!pie.every(([a, b]) => zona.get(k2(a, b)) === 'bosque' && pisaP(k2(a, b)) && !caminos7.has(k2(a, b)) && !seco.has(k2(a, b)) && !reservado.has(k3(a, b, 7)) && soloSuelo(a, b) && (aguaD.get(k2(a, b)) ?? 99) > 4)) continue
  if (Math.hypot(cx - BOCA[0], cy - BOCA[1]) < 8) continue
  mut.paintDoodad(cx, cy, 7, db('giant tree')); GIGANTES.push([cx, cy, 7])
  for (const [a, b] of celdas(rect(cx, cy, cx + 1, cy + 1))) { reservar(a, b, 7, 1); plano7.set(k2(a, b), 'arbol') }
}
suma('arboles_gigantes', GIGANTES.length)

// 2.9 Senda de la Raíz Hueca (pisos 8-12)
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
// la Cisterna Verde (piso 11, agua turquesa que no se pisa) y el Nudo (piso 12, raíces que se juntan): decorado central
const cisterna = new Set<string>(), nudo = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) cisterna.add(k2(CISTERNA[0] + dx, CISTERNA[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) nudo.add(k2(NUDO_C[0] + dx, NUDO_C[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if (z === 11 && cisterna.has(k)) { sueloId(x, y, z, 622); continue }
  if (z === 12 && nudo.has(k)) { sueloId(x, y, z, elegir([4691, 4692, 4693])); continue }
  suelo(x, y, z, ruido(x, y, 4, 80 + z) > 0.72 ? 'mossy floor' : z >= 10 && ruido(x, y, 3, 90 + z) > 0.8 ? 'jungle dirt' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? cisterna.size : z === 12 ? nudo.size : 0))
{ // boca: raíz caída que se hunde en el suelo (agujero) con escala debajo; cartel
  const [x, y] = BOCA
  quitarDeco(x, y); sueloId(x, y, 7, 385); poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
  for (const [dx, dy] of [[-2, -1], [2, -1], [-1, -2]]) if (pisaP(k2(x + dx, y + dy)) && soloSuelo(x + dx, y + dy)) poner(x + dx, y + dy, 7, elegir([38331, 38333, 38335]))
  cartel(x - 2, y + 2, 'Senda de la Raiz Hueca. Por dentro de las raices del arbol grande, cinco pisos. Se sale por la escala o por la cuerda de la cisterna.')
  reservar(x - 2, y + 2, 7, 0)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 11, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 11, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of CZ) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
reservar(CISTERNA[0], CISTERNA[1], 11, 7); reservar(NUDO_C[0], NUDO_C[1], 12, 4); reservar(NUDO_VIEJO[0], NUDO_VIEJO[1], 12, 2)
// El Campamento (piso 10): camastros, hoguera, cofre (K3): el refugio de la crecida; las únicas luces vivas de la Senda
{
  const [cx, cy] = CAMPAMENTO_C
  for (const [dx, dy, id] of [[-5, -2, 2516], [-5, -3, 2518], [-5, 2, 2516], [-5, 1, 2518], [5, -2, 2516], [5, -3, 2518], [4, 4, 2742], [3, 5, 2472]] as [number, number, number][]) if (cueva[10].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 10, id)
  poner(cx, cy - 1, 10, 1998); LUCES.push([cx, cy - 1, 10])
  for (const [dx, dy] of [[3, -3], [-3, 4]]) { poner(cx + dx, cy + dy, 10, 2110); LUCES.push([cx + dx, cy + dy, 10]) }
  reservar(cx, cy - 1, 10, 1)
}
// venas de savia (luz dorada, K7 2-4 por 100): faroles de savia en los pisos 9 y 11
for (const z of [9, 11]) for (const s of CUEVA[z].salas) { const x = s.c[0] + 2, y = s.c[1] - 2; if (cueva[z].has(k2(x, y)) && !(z === 11 && cisterna.has(k2(x, y))) && soloSuelo(x, y, z)) { poner(x, y, z, 2109); LUCES.push([x, y, z]); reservar(x, y, z, 1) } }
// decoración de la Senda (0,15-0,3 por casilla): raíces, tallas, hojas; ceniza solo desde el piso 10; sin hongos (región 7)
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && cisterna.has(k)) || (z === 12 && nudo.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.06) { poner(x, y, z, elegir([38331, 38332, 38333, 38334, 38335, 38336, 38337])); suma('raices_cueva') }
  else if (r < 0.1) { poner(x, y, z, elegir([19375, 19376, 19377, 19378])); suma('raicitas_cueva') }
  else if (r < 0.13) { poner(x, y, z, elegir([18866, 18867, 18868, 4579])); suma('helechos_cueva') }
  else if (r < 0.145) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.15) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_cueva') }
  else if (z >= 10 && r < 0.2) { poner(x, y, z, elegir([2140, 3134])); suma('ceniza_cueva') }
}

// ══ 3. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const sueloLibre7 = (k: string) => tierra.has(k) && !meseta(k) && !rio.has(k) && !vado.has(k) && !embarcadero.has(k) && !['rampa', 'edificio', 'arbol'].includes(plano7.get(k) ?? '') && pisaP(k)
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  if (z === 7) return sueloLibre7(k) && !caminos7.has(k) && !calles.has(k) && (!dentroR(PUEBLO, x, y, 0) || !edificios.some(r => dentroR(r, x, y, 1)))
  return plano6.has(k)
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !dentroR(PUEBLO, x, y, 1) && !junto(x, y, 1, (a, b) => (z === 7 ? caminos7.has(k2(a, b)) || calles.has(k2(a, b)) || vado.has(k2(a, b)) : false) || reservado.has(k3(a, b, z)))
const noPlantar = new Set<string>()
for (const c of [CAMPO_GUARDAS, { cx: FRESNO[0], cy: FRESNO[1], r: 5 }]) for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) noPlantar.add(k2(c.cx + dx, c.cy + dy))
for (const z of [7, 6]) {
  const lista = z === 7 ? [...tierra] : [...plano6.keys()]
  for (const k of lista) {
    const [x, y] = de(k)
    if (noPlantar.has(k) || !libreZ(x, y, z)) continue
    const b = z === 6 ? 'raiz_meseta' : biomaDe(k)
    const s = (z === 6 ? plano6 : plano7).get(k)!
    const id = decoBioma(b, x, y, ctx(k, bloqueable(x, y, z)), Math.random(), s)
    if (id && objetos.has(id)) { poner(x, y, z, id); suma(`deco_z${z}`) }
  }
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
// Nodos de «recoger» (misiones/datos_raiz.lua los lee de raiz/plano.lua)
const NODOS: Record<string, { item: number; verbo: string; nombre?: string; pos: P[] }> = {}
function nodos(clave: string, item: number, verbo: string, n: number, zonaOk: (x: number, y: number) => boolean, z = 7, sep = 6, conjunto?: Iterable<string>, nombre?: string) {
  if (!flags(item).unmove) throw new Error(`nodo ${clave}: ${item} se puede mover`)
  const lista: P[] = []
  const cand = [...(conjunto ?? (z === 7 ? tierra : plano6.keys()))].map(de).filter(([x, y]) => zonaOk(x, y))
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
const lejosPueblo = (x: number, y: number) => !dentroR(PUEBLO, x, y, 10)
const gris = (x: number, y: number) => zn('calvas')(x, y) && calvaGris(x, y)
const cercaRio = (x: number, y: number) => junto(x, y, 4, (a, b) => rio.has(k2(a, b)))
nodos('savia', 3886, 'Recogiendo savia ámbar', 10, (x, y) => (zn('ribera')(x, y) || zn('bosque')(x, y)) && lejosPueblo(x, y), 7, 8, undefined, 'savia ámbar')
nodos('savia', 3886, 'Recogiendo savia ámbar', 4, () => true, 9, 8, cueva[9], 'savia ámbar')
nodos('hoja_plata', 6270, 'Cortando hojas de plata', 10, (x, y) => (zn('bosque')(x, y) || zn('canada')(x, y)) && lejosPueblo(x, y), 7, 8, undefined, 'hojas de plata')
nodos('madera_viva', 5296, 'Pidiendo madera a la Raíz', 10, zn('claros'), 7, 8, undefined, 'madera viva')
nodos('talla', 21425, 'Copiando la talla', 4, () => true, 11, 6, [...cueva[11]].filter(k => !cisterna.has(k)), 'talla de juramento')
nodos('talla_copia', 21425, 'Copiando la talla', 6, () => true, 10, 6, cueva[10], 'talla de juramento')
nodos('retono', 2140, 'Replantando un retoño sano', 6, gris, 7, 10, undefined, 'mancha de ceniza')
nodos('fragmento_nombre', 1012, 'Desenterrando un fragmento del nombre', 1, (x, y) => zn('canada')(x, y) && cercaRio(x, y), 7, 6, undefined, 'fragmento del nombre')
nodos('fragmento_nombre', 1012, 'Desenterrando un fragmento del nombre', 1, gris, 7, 6, undefined, 'fragmento del nombre')
nodos('ceniza_gris', 6323, 'Tomando una muestra de ceniza', 8, gris, 7, 8, undefined, 'ceniza gris')
nodos('hoja_cadencia', 3657, 'Recogiendo la hoja de cadencia', 3, zn('claros'), 7, 14, undefined, 'hoja de cadencia')
nodos('hoja_cadencia', 3657, 'Recogiendo la hoja de cadencia', 3, zn('canada'), 7, 14, undefined, 'hoja de cadencia')
nodos('placa_nombre', 5963, 'Tomando la placa', 4, zn('calvas'), 7, 10, undefined, 'placa de nombre')
nodos('placa_nombre', 5963, 'Tomando la placa', 3, () => true, 10, 8, cueva[10], 'placa de nombre')
nodos('caja_liga', 9169, 'Recuperando la caja de la Liga', 8, (x, y) => zn('ribera')(x, y) && (aguaD.get(k2(x, y)) ?? 99) <= 8 && lejosPueblo(x, y), 7, 8, undefined, 'caja de la Liga')
nodos('rocio', 1940, 'Recogiendo gotas de rocío', 6, (x, y) => zn('canada')(x, y) && cercaRio(x, y), 7, 6, undefined, 'cuenco de rocío')
nodos('asta_muda', 5295, 'Recogiendo un asta de muda', 4, (x, y) => RASTRO.some(([rx, ry]) => Math.hypot(x - rx, y - ry) <= 6), 7, 5, undefined, 'asta de muda')
nodos('sello_lampara', 3263, 'Arrancando el sello', 1, gris, 7, 8, undefined, 'lámpara apagada')
nodos('sello_lampara', 3263, 'Arrancando el sello', 1, () => true, 12, 4, [...cueva[12]].filter(k => !nudo.has(k)), 'lámpara apagada')
// señuelos del S6: polvo seco que NO cuenta y llama a un Eco (Lua: actionid 45366)
const POLVO: P[] = []
for (const k of [...tierra]) {
  if (POLVO.length >= 10) break
  const [x, y] = de(k)
  if (!gris(x, y) || Math.random() > 0.01 || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k) || !sueloLibre7(k) || POLVO.some(p => Math.hypot(p[0] - x, p[1] - y) < 6)) continue
  if (!N8.every(([dx, dy]) => pisaP(k2(x + dx, y + dy)))) continue
  poner(x, y, 7, 20897, { actionId: 45366 }); POLVO.push([x, y, 7]); reservar(x, y, 7, 1)
}

// los bordes de un suelo de tablón sobre otro (calle clara ↔ Embarcadero) salen como pieza que no se pisa: fuera, como
// las «orillas quitadas» de construir_fundicion.mts
{
  let n = 0
  for (const k of [...calles, ...embarcadero, ...caminos7, ...vado]) {
    const [x, y] = de(k); const t = T(x, y, 7); if (!t) continue
    const antes = t.items.length
    t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass))
    n += antes - t.items.length
  }
  suma('orillas_duras_quitadas', n)
}

// ══ 4. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 90, name: 'Isla de la Raiz Antigua' }, { id: 91, name: 'Raizpuerto' }, { id: 92, name: 'Ribera de las Lianas' }, { id: 93, name: 'Bosque de los Mil Troncos' },
  { id: 94, name: 'Claros de los Juramentos' }, { id: 95, name: 'Canada de las Cascadas' }, { id: 96, name: 'Las Calvas' }, { id: 97, name: 'Senda de la Raiz Hueca' },
  { id: 98, name: 'Embarcadero de la Raiz' },
]
const ZID: Record<string, number> = { pueblo: 91, ribera: 92, bosque: 93, claros: 94, canada: 95, calvas: 96, meseta: 95 }
for (const k of tierra) { const [x, y] = de(k); if (!rio.has(k) && pisaP(k) || plano7.get(k) === 'edificio' || plano7.get(k) === 'arbol') mut.addTileZone(x, y, 7, ZID[zona.get(k)!] ?? 90) }
for (const k of plano6.keys()) { const [x, y] = de(k); mut.addTileZone(x, y, 6, 95) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 97) }
for (const k of embarcadero) { const [x, y] = de(k); mut.addTileZone(x, y, 7, 98) }
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) { if (zx.some((e: any) => e.id === z.id && e.name !== z.name)) throw new Error(`zona ${z.id} ya existe con otro nombre`); if (!zx.some((e: any) => e.id === z.id)) zx.push(z) }

// ══ 5. BFS 3D desde el templo (el barco cuenta como un paso: Hollín Alto ↔ Embarcadero) ══════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
extras.set(k3(...LLEGADA_HOLLIN), [...(extras.get(k3(...LLEGADA_HOLLIN)) ?? []), LLEGADA_EMB])
extras.set(k3(...LLEGADA_EMB), [...(extras.get(k3(...LLEGADA_EMB)) ?? []), LLEGADA_HOLLIN])
const PUENTE_ROTO = (() => { try { const c = JSON.parse(leer(path.join(DIR, 'construccion.json'))).costa?.puente; return c ? new Set<string>(c.x.map((x: number) => k3(x, c.roto, 7))) : new Set<string>() } catch { return new Set<string>() } })()
// las rampas, la boca y los enlaces de la Cicatriz siguen en construccion.json: sus saltos hacen falta para llegar al muelle
{
  const c = cic
  for (const rp of c.rampas ?? []) { const [x, y] = rp.p; const arriba = rp.tipo === 'norte' ? [x, y - 1] : [x + 1, y], abajo = rp.tipo === 'norte' ? [x, y + 1] : [x - 1, y]; saltos.set(k3(x, y, 7), [arriba[0], arriba[1], 6]); saltos.set(k3(x, y, 6), [abajo[0], abajo[1], 7]) }
}
function bfs(origen: P, cerrar = new Set<string>(), filtro: (x: number, y: number, z: number) => boolean = () => true) {
  const pasos = new Map<string, number>([[origen.join(','), 0]])
  const cola: P[] = [origen]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = k3(x, y, z)
    const s = saltos.get(k)
    const sig = (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z], ...(extras.get(k) ?? [])]) as P[]
    for (const v of sig) {
      const kv = v.join(','); if (pasos.has(kv) || PUENTE_ROTO.has(kv) || cerrar.has(kv) || !filtro(...v)) continue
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
const luzCerca = (x: number, y: number, z: number, r: number) => LUCES.some(l => l[2] === z && Math.hypot(l[0] - x, l[1] - y) < r)
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(PUEBLO, x, y, 8) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || !sueloLibre7(k2(x, y)) || !dentroR(CAJA, x, y))) return false
  if (z === 6 && reservado.has(k3(x, y, 6))) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 6], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_SANTUARIO[0], PORTAL_SANTUARIO[1], 9], [FRESNO[0], FRESNO[1], 7],
  [TRONCO[0], TRONCO[1], 8], [LLEGADA_EMB[0], LLEGADA_EMB[1], 12], [CIRCULO[0], CIRCULO[1], 8], [CAMPO_GUARDAS.cx, CAMPO_GUARDAS.cy, 6], [NPC.Nogal[0], NPC.Nogal[1], 6]]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || PIEDRAS.some(p => Math.hypot(jx - p.pos[0], jy - p.pos[1]) < 3)) continue
    if (RAMPAS.some(rp => Math.hypot(jx - rp.p[0], jy - rp.p[1]) < 5) || caminos7.has(k2(jx, jy))) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    if (nombre === 'Eco de Juramento' && luzCerca(jx, jy, z, 10)) continue   // los Ecos, lejos de la luz
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Ribera de las Lianas (50-52)
rejilla(27, 7, zn('ribera'), () => pick([['Retono Arraigado', 0.4], ['Mantis de Hoja', 0.3], ['Luciernaga Gigante', 0.3]]), () => 2)
// Bosque de los Mil Troncos (51-54)
rejilla(27, 7, zn('bosque'), () => pick([['Retono Arraigado', 0.3], ['Zarcillo Errante', 0.35], ['Oso de Musgo', 0.35]]), () => 2)
// Claros de los Juramentos (53-56)
rejilla(26, 7, zn('claros'), () => pick([['Oso de Musgo', 0.25], ['Lobo de Corteza', 0.45], ['Olvidado', 0.3]]), (x, y) => 2)
// Cañada de las Cascadas (54-57): abajo y en la meseta
rejilla(26, 7, zn('canada'), (x, y) => cercaRio(x, y) ? 'Salamandra de Cascada' : pick([['Mantis de Hoja', 0.35], ['Salamandra de Cascada', 0.3], ['Driada Marchita', 0.35]]), () => 2)
rejilla(20, 6, (x, y) => plano6.has(k2(x, y)), () => pick([['Driada Marchita', 0.5], ['Salamandra de Cascada', 0.5]]), () => 2)
// Las Calvas (57-60): lo más duro, en las manchas de ceniza
rejilla(26, 7, zn('calvas'), (x, y) => calvaGris(x, y) ? pick([['Eco de Juramento', 0.35], ['Ent de Raiz', 0.35], ['Olvidado', 0.3]]) : pick([['Olvidado', 0.4], ['Driada Marchita', 0.35], ['Ent de Raiz', 0.25]]), () => 2)
agregar('Olvidado', FRESNO[0] + 5, FRESNO[1] + 4, 7, 2, 2, zn('calvas')); agregar('Olvidado', FRESNO[0] - 6, FRESNO[1] + 3, 7, 2, 2, zn('calvas'))
// la Cierva Blanca (S15): pacífica, vaga por los Claros
agregar('Cierva Blanca', RASTRO[1][0], RASTRO[1][1] + 3, 7, 6, 1, zn('claros'))
agregar('Cierva Blanca', RASTRO[3][0] + 4, RASTRO[3][1], 7, 6, 1, zn('claros'))
// Senda de la Raíz Hueca: densidad por piso 4 · 5 · 5,5 · 5,5 · ≤ 12 en El Nudo (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Retono Arraigado', 'Mantis de Hoja', 'Luciernaga Gigante'], 9: ['Oso de Musgo', 'Zarcillo Errante', 'Lobo de Corteza'], 10: ['Olvidado', 'Eco de Juramento', 'Olvidado'], 11: ['Salamandra de Cascada', 'Driada Marchita', 'Salamandra de Cascada'], 12: ['Ent de Raiz', 'Eco de Juramento', 'Driada Marchita'] }
const DENS: Record<number, number> = { 8: 4, 9: 5, 10: 5.5, 11: 5.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'El Campamento') return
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
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('portal del Santuario', PORTAL_SANTUARIO); debe('Portal de la Raíz (cerca)', PORTAL_RAIZ, true)
debe('poste del Embarcadero', POSTE_EMB, true); debe('llegada al Embarcadero', LLEGADA_EMB); debe('poste de La Perseverante en Hollín Alto', POSTE_HOLLIN, true)
debe('Fresno', FRESNO); debe('Tronco Gimiente', TRONCO); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de la Senda', [BOCA[0], BOCA[1] + 1, 7]); debe('Nudo Viejo', NUDO_VIEJO)
for (const p of PIEDRAS) debe(`Piedra de Juramento ${p.pos}`, p.pos, true)
for (const p of POLVO) debe('polvo seco', p, true)
for (const rp of RAMPAS) debe(`${rp.nombre} (arriba)`, rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6])
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`senda z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === CISTERNA ? 8 : s.c === NUDO_C ? 5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
for (const [n, m] of Object.entries(MARCAS)) debe(`marca ${n}`, [m[0], m[1], 7], true)
for (const r of RASTRO) debe(`rastro ${r}`, [r[0], r[1], 7], true)
// sin barco no se llega: la isla solo se alcanza por La Perseverante (decisión 1, «solo en barco»)
{
  const sinBarco = (() => { const e1 = extras.get(k3(...LLEGADA_HOLLIN)), e2 = extras.get(k3(...LLEGADA_EMB)); extras.delete(k3(...LLEGADA_HOLLIN)); extras.delete(k3(...LLEGADA_EMB)); const p = bfs(TEMPLO); if (e1) extras.set(k3(...LLEGADA_HOLLIN), e1); if (e2) extras.set(k3(...LLEGADA_EMB), e2); return p })()
  if ([...tierra].some(k => { const [x, y] = de(k); return sinBarco.has(k3(x, y, 7)) })) fallos.push('se llega a la isla sin el barco')
}
if (pasosA([491, 2860, 7], true) <= pasosA([1100, 2730, 7], true)) fallos.push('Raízpuerto queda más cerca del templo que Hollín Alto (Z7)')
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Retono Arraigado': 14, 'Zarcillo Errante': 10, 'Mantis de Hoja': 12, 'Oso de Musgo': 12, 'Olvidado': 12, 'Eco de Juramento': 10,
  'Driada Marchita': 10, 'Ent de Raiz': 10, 'Lobo de Corteza': 12, 'Luciernaga Gigante': 6, 'Salamandra de Cascada': 6 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
let sueltas6 = 0
for (const k of plano6.keys()) { const [x, y] = de(k); if (transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const medidas = {
  muelle_hollin: pasosA(LLEGADA_HOLLIN), embarcadero: pasosA(LLEGADA_EMB), plaza: pasosA([491, 2862, 7], true), posada: cerca2(NPC.Aralia), tablon: pasosA(TABLON, true),
  ribera: pasosA([470, 2950, 7], true), mil_troncos: pasosA([380, 2700, 7], true), claros: pasosA([CIRCULO[0], CIRCULO[1] + 6, 7], true), canada: pasosA([230, 2995, 7], true),
  calvas: pasosA([200, 2760, 7], true), boca_senda: pasosA([BOCA[0], BOCA[1] + 1, 7]),
  senda_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), senda_z10: pasosA([CAMPAMENTO_C[0], CAMPAMENTO_C[1] + 3, 10], true),
  senda_z11: pasosA([CISTERNA[0], CISTERNA[1] + 8, 11], true), senda_z12: pasosA([NUDO_C[0], NUDO_C[1] + 5, 12], true),
  santuario: pasosA(PORTAL_SANTUARIO), fresno: pasosA(FRESNO), tronco: pasosA(TRONCO), meseta: pasosA([RAMPAS[0].p[0], RAMPAS[0].p[1] - 1, 6]),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`poste de Hollín ${POSTE_HOLLIN}; rampas ${RAMPAS.map(r => r.p.join(',')).join(' · ')}; piedras ${PIEDRAS.length}; corona ${CORONA.length}; gigantes ${GIGANTES.length}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [RAIZ]: Isla de la Raiz Antigua, region 50-60 al oeste-suroeste (tools/map-editor/scripts/construir_raiz.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-RAIZ-${f}`))
  console.log(`respaldo: ${resp}/${marca}-RAIZ-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('rp-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'rp-posada', nombre: 'Raízpuerto: posada El Tronco Verde (Aralia)', tipo: 'posada', semillas: [pt([453, 2852])], npc: [{ nombre: 'Aralia', pos: pt(NPC.Aralia) }], libres: [{ nombre: 'hogar de Raízpuerto', pos: pt(HOGAR) }] },
  { id: 'rp-herbolario', nombre: 'Raízpuerto: herbolario (Sauco)', tipo: 'tienda', semillas: [pt([512, 2852])], npc: [{ nombre: 'Sauco', pos: pt(NPC.Sauco) }] },
  { id: 'rp-hilo', nombre: 'Raízpuerto: Casa del Hilo (Madre Hiedra)', tipo: 'tienda', semillas: [pt([477, 2852])], npc: [{ nombre: 'Madre Hiedra', pos: pt(NPC['Madre Hiedra']) }] },
)
inter.origenes_extra = [...(inter.origenes_extra ?? []).filter((o: any) => o.nombre !== 'Embarcadero de la Raíz'), { nombre: 'Embarcadero de la Raíz', ...pt(LLEGADA_EMB) }]
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  raizpuerto: [PUEBLO.x0, PUEBLO.y0, PUEBLO.x1, PUEBLO.y1, 7], senda_z11: [CISTERNA[0] - 12, CISTERNA[1] - 12, CISTERNA[0] + 12, CISTERNA[1] + 12, 11],
  marca_embarcadero: [LLEGADA_EMB[0] - 6, LLEGADA_EMB[1] - 3, LLEGADA_EMB[0] + 2, LLEGADA_EMB[1] + 3, 7], marca_primera_piedra: [CIRCULO[0] - 7, CIRCULO[1] - 7, CIRCULO[0] + 7, CIRCULO[1] + 7, 7],
  marca_cascadas: [MARCAS.cascadas[0] - 8, MARCAS.cascadas[1] - 8, MARCAS.cascadas[0] + 8, MARCAS.cascadas[1] + 8, 7], marca_calvas: [MARCAS.borde_calvas[0] - 8, MARCAS.borde_calvas[1] - 8, MARCAS.borde_calvas[0] + 8, MARCAS.borde_calvas[1] + 8, 7],
  marca_plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7],
  ...Object.fromEntries(RASTRO.map(([x, y], i) => [`rastro${i + 1}`, [x - 5, y - 5, x + 5, y + 5, 7]])),
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.raiz = {
  caja: CAJA, caja_mar: CAJA_MAR, pueblo: H, npc: NPC, hogar: HOGAR, tablon: TABLON, hoguera: HOGUERA_PLAZA, portal_raiz: PORTAL_RAIZ, rampas: RAMPAS,
  portal_santuario: PORTAL_SANTUARIO, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, piedras: PIEDRAS, corona: CORONA, gigantes: GIGANTES.length,
  fresno: FRESNO, tronco: TRONCO, nudo_viejo: NUDO_VIEJO, embarcadero: { y: EMB_Y, x1: EMB_X1, poste: POSTE_EMB, llegada: LLEGADA_EMB }, poste_hollin: POSTE_HOLLIN, llegada_hollin: LLEGADA_HOLLIN,
  polvo: POLVO, nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_raiz.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de la Isla de la Raíz Antigua (maps/vigilia/construccion.json, sección «raiz») para los scripts del servidor.\n` +
  `RaizPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_raiz = ${lua(PORTAL_RAIZ)}, portal_santuario = ${lua(PORTAL_SANTUARIO)}, salida_santuario = ${lua([PORTAL_SANTUARIO[0] + 2, PORTAL_SANTUARIO[1] + 1, 7])},\n` +
  `\tfresno = ${lua(FRESNO)}, tronco = ${lua(TRONCO)}, nudo_viejo = ${lua(NUDO_VIEJO)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tposte_emb = ${lua(POSTE_EMB)}, llegada_emb = ${lua(LLEGADA_EMB)}, poste_hollin = ${lua(POSTE_HOLLIN)}, llegada_hollin = ${lua(LLEGADA_HOLLIN)},\n` +
  `\tpiedras = ${lua(PIEDRAS.map(p => [p.pos[0], p.pos[1], p.pos[2], p.zona]))}, polvo = ${lua(POLVO)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(RaizPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
