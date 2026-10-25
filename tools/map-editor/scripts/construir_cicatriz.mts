// CICATRIZ DE VIDRIO: región 5 (nivel 40-50), la caja vacía que dejó el atlas en el extremo sur de la isla (x 1000-1400,
// y 2650-2930; maps/atlas/isla.json), ampliada al sur hasta el muelle del atlas (≈ 1120,2990) con el Camino del Muelle.
// Plano v1 (vault OT-MMO/mapas/cicatriz/plano.md) con las decisiones del 25-oct: sin puerta de nivel en el camino; Urd,
// enano vivo; solo la lámpara apagada; el Hollín nace en Hollín Alto; muelle lejos (caja ampliada); cueva de 5 pisos;
// Ojos de Sol con estado por zona; montura rara del jefe final. Y el cambio del 25-oct: Hollín Alto es una ciudad ENANA
// (forja, fundición, minas). Modelo: construir_costa.mts (mismas piezas, mismo orden, mismas comprobaciones).
// Se aplica UNA vez sobre el mapa que ya trae [COSTA] (marca «[CICATRIZ]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_cicatriz.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/cicatriz/plano.lua (puntos, nodos y áreas que usan los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. La caja: toda tierra (la rodea el páramo del atlas). Zonas: Llanura de la Ceniza Gris (noroeste), Hollín Alto,
//      Escoriales (suroeste y sur), La Cicatriz (centro, vidrio verde botella con el Lago de Vidrio, que no se pisa),
//      Hornos Muertos (noreste, con meseta en el piso 6) y Cantera del Sol Roto (sureste, riscos en el piso 6 con el
//      mirador). Rampas solo norte/este (las probadas en Canary). Paleta propia «cicatriz_*» (paleta_biomas.mts).
//   2. Hollín Alto, ciudad enana: posada El Martillo Tibio (zona protegida, hogar n.º 7), herrería con yunque exterior,
//      Taller del Vidrio, botica, despacho de la Liga, torre del mojón, casas de piedra con chimenea, plaza del Crisol con
//      atril y hoguera, braseros, el Portal 1 (cerrado) y el Cobertizo de los Libres fuera de la puerta sur.
//   3. Camino del Faro Caído (ya pintado por rellenar_terreno.mts): carteles e hitos (Posta, Cruce de las Fraguas, Tres
//      Mojones, Puerta de la Cicatriz); Camino del Muelle hasta el mar del sur con el muelle (barco de la Liga, Lua) y
//      poste de vuelta en el muelle de Salmuera.
//   4. Venas de Vidrio (pisos 8-12): salas y túneles de 3, dos bajadas entre cada par de pisos, El Barracón (piso 9), el
//      Lago Frío (11), la Gota de Sol (12), boca en la Cicatriz y cuerda de solo subida (11 → Cicatriz).
//   5. Ojos de Sol (9) y cuencos (3), la fachada del Sol Roto y el portal de la Fundición, nodos de misiones, zonas
//      80-89, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo).
// La Fundición del Sol Roto NO va aquí: es una plantilla instanciada (construir_fundicion.mts).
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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/cicatriz/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261025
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
if (!map.rawDescriptions.some((d: string) => d.includes('[COSTA]'))) { console.error(`${MAPA} no tiene [COSTA]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[CICATRIZ]'))) { console.error(`${MAPA} ya tiene la Cicatriz de Vidrio. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cicatriz de Vidrio')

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

// ══ 0. Puntos y geometría (vault: plano.md §1-§4 con las decisiones del 25-oct) ═══════════════════════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(1000, 2650, 1400, 2930)
const CAJA_AMPLIADA = rect(1000, 2650, 1400, 3010)     // decisión 5: el muelle se queda donde dice el atlas
const LAGO = { c: [1214, 2722] as [number, number], rx: 15, ry: 8 }   // Lago de Vidrio (decorado, no se pisa)
const enLago = (x: number, y: number) => ((x - LAGO.c[0]) / LAGO.rx) ** 2 + ((y - LAGO.c[1]) / LAGO.ry) ** 2 + (ruido(x, y, 5, 31) - 0.5) * 0.5 <= 1
// mesetas (piso 6, montaña en el 7): los Hornos Muertos (cúpulas) y los riscos de la Cantera (mirador del Sol Roto)
const HORNOS6: [number, number][] = [[1304, 2664], [1388, 2662], [1394, 2700], [1386, 2738], [1340, 2744], [1310, 2732], [1302, 2700]]
const RISCOS6: [number, number][] = [[1282, 2888], [1396, 2884], [1398, 2926], [1284, 2927]]
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 7) - 0.5) * 10 + (ruido(x, y, 3, 17) - 0.5) * 3, y + (ruido(x, y, 9, 8) - 0.5) * 10 + (ruido(x, y, 3, 18) - 0.5) * 3)
const PUEBLO = rect(1060, 2700, 1140, 2760)
// rampas (piso 7 → 6): norte = 1956 en (x,y) y 1957 en (x,y+1), llega a (x,y-1,6); este = 1950 en (x,y) y 1951 en (x-1,y), llega a (x+1,y,6)
const RAMPAS: { nombre: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida sur a los Hornos Muertos', tipo: 'norte', p: [1345, 2742] }, { nombre: 'subida oeste a los Hornos Muertos', tipo: 'este', p: [1304, 2700] },
  { nombre: 'subida a los riscos de la Cantera', tipo: 'este', p: [1284, 2906] }, { nombre: 'subida sur a los riscos', tipo: 'norte', p: [1360, 2925] },
]
// Hollín Alto (ciudad enana)
const H = {
  calleMayor: rect(1060, 2728, 1140, 2730), calleNorte: rect(1070, 2717, 1072, 2727), calleSur: rect(1106, 2740, 1108, 2760),
  plaza: rect(1104, 2731, 1112, 2739),
  posada: rect(1062, 2702, 1080, 2716), puertaPosada: [1071, 2716] as [number, number],
  vidrio: rect(1100, 2715, 1112, 2726), puertaVidrio: [1106, 2726] as [number, number],
  herreria: rect(1084, 2733, 1096, 2742), puertaHerreria: [1096, 2737] as [number, number],
  botica: rect(1122, 2715, 1136, 2726), puertaBotica: [1129, 2726] as [number, number],
  liga: rect(1117, 2733, 1127, 2741), puertaLiga: [1117, 2737] as [number, number],
  mojon: rect(1062, 2733, 1068, 2739), puertaMojon: [1065, 2733] as [number, number],
  cobertizo: rect(1084, 2763, 1094, 2769), puertaCobertizo: [1089, 2763] as [number, number],
  casitas: [[rect(1084, 2703, 1093, 2711), [1088, 2711]], [rect(1118, 2703, 1127, 2711), [1122, 2711]], [rect(1072, 2745, 1081, 2753), [1076, 2745]],
    [rect(1116, 2746, 1125, 2754), [1120, 2746]], [rect(1129, 2735, 1138, 2743), [1133, 2735]]] as [R, [number, number]][],
}
const HOGUERA_PLAZA: [number, number] = [1108, 2737]
const TABLON: P = [1106, 2733, 7]
const PORTAL1: P = [1110, 2735, 7]                       // atlas: transporte.portales.portal1 (Raízpuerto, cerrado hasta H12)
const HOGAR: P = [1076, 2712, 7]
const YUNQUE: [number, number] = [1099, 2736]
const NPC: Record<string, P> = {
  Orsa: [1066, 2706, 7], Zafra: [1078, 2710, 7], Brandal: [1098, 2738, 7], Quiteria: [1104, 2719, 7], Pelayo: [1126, 2720, 7],
  Hesper: [1122, 2735, 7], Gael: [1065, 2736, 7], Dagra: [1091, 2766, 7],
}
// caminos (tierra, 3 de ancho); los últimos tramos a las cazas van sin camino (R4)
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; z: number }[] = [
  { nombre: 'Camino de Hollín Alto', pts: [[1030, 2650], [1036, 2668], [1046, 2690], [1054, 2712], [1059, 2729]], radio: 1.1, z: 7 },
  { nombre: 'Camino de los Hornos', pts: [[1141, 2729], [1165, 2736], [1195, 2744], [1235, 2752], [1270, 2752], [1300, 2756]], radio: 1.1, z: 7 },
  { nombre: 'Camino de la Cantera', pts: [[1235, 2752], [1255, 2790], [1270, 2815], [1290, 2840], [1312, 2860]], radio: 1.0, z: 7 },
  { nombre: 'Camino del Muelle', pts: [[1107, 2761], [1110, 2800], [1116, 2850], [1119, 2900], [1120, 2930]], radio: 1.1, z: 7 },
  { nombre: 'Senda de los Hornos', pts: [[1346, 2738], [1350, 2715], [1340, 2690], [1320, 2680]], radio: 1.0, z: 6 },
]
const MUELLE_X = [1119, 1120, 1121]
// Escoriales: campamentos del Hollín y caravanas
const CAMPOS = [{ cx: 1030, cy: 2800, r: 5 }, { cx: 1060, cy: 2870, r: 5 }, { cx: 1180, cy: 2850, r: 5 }]
const ZAFRA: P = [1335, 2768, 7]                          // campamento de los Hornos (H8)
const CAUTIVOS: [number, number][] = [[1318, 2768], [1352, 2780], [1372, 2760]]
const BOCA: [number, number] = [1250, 2788]               // grieta en la placa (agujero 385 y escala abajo)
const SALIDA_CUERDA: P = [1280, 2760, 7]
const PORTAL_FUNDICION: P = [1330, 2868, 7]
const SOL_ROTO = { c: [1330, 2866] as [number, number], r: 6.4 }   // anillo de espejos rotos (≈ 40 casillas)
const CASCAJO: P = [1207, 2739, 7]                        // jefe raro, a la orilla sur del Lago de Vidrio
const MIRADOR: P = [1330, 2900, 6]                        // en los riscos: se ve el Sol Roto (H9)
// Ojos de Sol (decisión 7: estado por zona): tres grupos de tres alrededor de su cuenco
const CUENCOS: { zona: string; c: [number, number] }[] = [{ zona: 'orilla', c: [1206, 2748] }, { zona: 'grietas', c: [1262, 2706] }, { zona: 'cantera', c: [1318, 2830] }]
const OJOS_REL: [number, number][] = [[-5, -3], [5, -2], [0, 5]]
// Camino del Faro Caído (tramo 3 del atlas, ya pintado): hitos
const HITOS = { salida: [930, 2198] as [number, number], posta: [890, 2330] as [number, number], cruce: [930, 2450] as [number, number], mojones: [990, 2560] as [number, number], puerta: [1030, 2650] as [number, number] }
const CAMINO_FARO: [number, number][] = [[930, 2201], [890, 2330], [930, 2450], [990, 2560], [1030, 2649]]
// Venas de Vidrio (pisos 8-12)
type Sala = { nombre: string; c: [number, number]; r: number }
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada de la boca', c: [1250, 2792], r: 4 }, { nombre: 'sala de las cortinas', c: [1226, 2770], r: 6.5 }, { nombre: 'sala de los élitros', c: [1268, 2760], r: 6.5 },
      { nombre: 'boca de escoria', c: [1205, 2805], r: 6.5 }, { nombre: 'sala de las arañas', c: [1290, 2804], r: 6.5 }, { nombre: 'callejón del cuarzo', c: [1242, 2832], r: 4.5 },
      { nombre: 'galería oeste', c: [1192, 2760], r: 5 }],
    tuneles: [[[1250, 2792], [1238, 2781], [1226, 2770]], [[1250, 2792], [1260, 2776], [1268, 2760]], [[1226, 2770], [1214, 2788], [1205, 2805]], [[1250, 2792], [1272, 2800], [1290, 2804]],
      [[1205, 2805], [1222, 2822], [1242, 2832]], [[1226, 2770], [1208, 2764], [1192, 2760]], [[1268, 2760], [1284, 2780], [1290, 2804]]],
  },
  9: {
    salas: [{ nombre: 'El Barracón', c: [1250, 2770], r: 7.6 }, { nombre: 'geoda del norte', c: [1222, 2745], r: 6.5 }, { nombre: 'geoda del este', c: [1282, 2746], r: 6 },
      { nombre: 'geoda del sur', c: [1230, 2802], r: 6.5 }, { nombre: 'geoda honda', c: [1286, 2796], r: 6 }, { nombre: 'callejón de las placas', c: [1203, 2772], r: 4.5 }],
    tuneles: [[[1250, 2770], [1236, 2757], [1222, 2745]], [[1250, 2770], [1266, 2758], [1282, 2746]], [[1250, 2770], [1240, 2786], [1230, 2802]], [[1250, 2770], [1268, 2784], [1286, 2796]],
      [[1222, 2745], [1210, 2760], [1203, 2772]], [[1230, 2802], [1258, 2806], [1286, 2796]]],
  },
  10: {
    salas: [{ nombre: 'Las Venas', c: [1244, 2762], r: 6 }, { nombre: 'vena del oeste', c: [1210, 2732], r: 5 }, { nombre: 'vena del este', c: [1278, 2732], r: 5 },
      { nombre: 'nudo de las venas', c: [1290, 2772], r: 5 }, { nombre: 'vena del sur', c: [1218, 2792], r: 5 }, { nombre: 'callejón del manual', c: [1256, 2806], r: 4 }],
    tuneles: [[[1244, 2762], [1226, 2746], [1210, 2732]], [[1244, 2762], [1262, 2746], [1278, 2732]], [[1210, 2732], [1244, 2726], [1278, 2732]], [[1278, 2732], [1290, 2752], [1290, 2772]],
      [[1244, 2762], [1230, 2778], [1218, 2792]], [[1290, 2772], [1274, 2792], [1256, 2806]], [[1218, 2792], [1238, 2804], [1256, 2806]]],
  },
  11: {
    salas: [{ nombre: 'El Lago Frío', c: [1250, 2752], r: 11 }, { nombre: 'repisa del oeste', c: [1214, 2736], r: 4.5 }, { nombre: 'repisa de la cuerda', c: [1288, 2776], r: 4.5 },
      { nombre: 'repisa del sur', c: [1238, 2782], r: 4 }],
    tuneles: [[[1250, 2752], [1230, 2744], [1214, 2736]], [[1250, 2752], [1272, 2766], [1288, 2776]], [[1250, 2752], [1244, 2770], [1238, 2782]]],
  },
  12: {
    salas: [{ nombre: 'La Gota de Sol', c: [1232, 2752], r: 10.5 }],
    tuneles: [],
  },
}
const ENLACES: P[] = [[1222, 2768, 8], [1290, 2807, 8], [1221, 2748, 9], [1284, 2799, 9], [1211, 2735, 10], [1291, 2775, 10], [1216, 2739, 11], [1238, 2784, 11]]   // 485 en (x,y,z) → (x,y-1,z+1); 1954 en z+1 vuelve a (x,y+1,z)
const CUERDA: P = [1290, 2779, 11]
const LAGO_FRIO = CUEVA[11].salas[0].c, GOTA = CUEVA[12].salas[0].c

// ══ 1. La caja: tierra, lago, mesetas ═════════════════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA)) if (T(x, y, 7) || T(x, y, 6) || T(x, y, 8)) throw new Error(`(${x},${y}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), lago = new Set<string>()
for (const [x, y] of celdas(CAJA)) { if (enLago(x, y)) lago.add(k2(x, y)); tierra.add(k2(x, y)) }
const hornos = new Set<string>(), riscos = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (lago.has(k)) continue; if (enMeseta(HORNOS6, x, y)) hornos.add(k); else if (enMeseta(RISCOS6, x, y)) riscos.add(k) }
for (const k of [...riscos]) { const [x, y] = de(k); if (Math.hypot(x - SOL_ROTO.c[0], y - SOL_ROTO.c[1]) <= SOL_ROTO.r + 4 || y > CAJA.y1 - 1) riscos.delete(k) }
for (const k of [...hornos]) { const [x, y] = de(k); if (x > CAJA.x1 - 1 || y < CAJA.y0 + 1) hornos.delete(k) }
const meseta = (k: string) => hornos.has(k) || riscos.has(k)
const zonaDe = (x: number, y: number) => {
  const k = k2(x, y)
  if (dentroR(PUEBLO, x, y)) return 'pueblo'
  if (hornos.has(k) || riscos.has(k)) return 'meseta'
  if (x >= 1270 && y >= 2800) return 'cantera'
  if (x >= 1290 && y < 2800) return 'hornos'
  if (x >= 1150 && x < 1290 && y >= 2676 && y < 2792) return 'cicatriz'
  if (y >= 2765 && x < 1150) return 'escoriales'
  if (y >= 2792 && x < 1270) return 'escoriales'
  return 'llanura'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'cicatriz_pueblo', meseta: 'cicatriz_meseta', cantera: 'cicatriz_cantera', hornos: 'cicatriz_hornos', cicatriz: 'cicatriz_vidrio', escoriales: 'cicatriz_escoria', llanura: 'cicatriz_llanura' }
// costura con el páramo del atlas: en el borde de la caja la paleta «paramo» entra en lenguas (degradado, R2)
const costura = (x: number, y: number) => !dentroR(PUEBLO, x, y, 3) && Math.min(x - CAJA.x0, CAJA.x1 - x, y - CAJA.y0, CAJA.y1 - y) < 4 + ruido(x, y, 7, 21) * 9
// lo que no se cubre de deco ni se vuelve lago: caminos, edificios, campamentos, bocas
const caminos7 = new Set<string>(), caminos6 = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) (c.z === 6 ? caminos6 : caminos7).add(k)
const calles = new Set<string>()
for (const r of [H.calleMayor, H.calleNorte, H.calleSur, H.plaza]) for (const [x, y] of celdas(r)) calles.add(k2(x, y))
const edificios: R[] = [H.posada, H.vidrio, H.herreria, H.botica, H.liga, H.mojon, H.cobertizo, ...H.casitas.map(c => c[0])]
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
for (const c of CAMPOS) secoR(c.cx, c.cy, c.r + 1)
secoR(BOCA[0], BOCA[1], 2); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2); secoR(CASCAJO[0], CASCAJO[1], 2); secoR(ZAFRA[0], ZAFRA[1], 3)
for (const cu of CUENCOS) secoR(cu.c[0], cu.c[1], 6)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 2)
for (const k of seco) lago.delete(k)
const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
for (const k of tierra) {
  const [x, y] = de(k), z = zona.get(k)!
  if (meseta(k)) { plano7.set(k, 'mountain'); continue }
  if (lago.has(k)) { plano7.set(k, 'crystal wall'); continue }
  plano7.set(k, sueloBioma(costura(x, y) ? 'paramo' : BIOMA[z], x, y, { agua: 99, pozos: false, libre: true }))
}
// la cima de las mesetas (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado)
for (const k of [...hornos, ...riscos]) {
  const [x, y] = de(k)
  if (!N8.every(([dx, dy]) => meseta(k2(x + dx, y + dy)))) continue
  plano6.set(k, sueloBioma('cicatriz_meseta', x, y, { agua: 99, pozos: false, libre: true }))
}
for (const k of caminos7) if (plano7.has(k) && !meseta(k) && !lago.has(k)) plano7.set(k, 'dirt')
for (const k of caminos6) if (plano6.has(k)) plano6.set(k, 'dirt mountain ground')
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'dark cobblestone')
// conectividad del piso 7 fuera de las mesetas: los trozos sueltos se unen con un paso o se vuelven montaña
const pisaP = (k: string) => plano7.has(k) && !['mountain', 'crystal wall'].includes(plano7.get(k)!)
const ORIGEN7 = k2(1031, 2651)
for (let vuelta = 0; vuelta < 40; vuelta++) {
  const alcance = new Set<string>([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!alcance.has(v) && pisaP(v)) { alcance.add(v); cola.push(v) } } }
  const visto = new Set<string>(); let cambio = false
  for (const k0 of [...plano7.keys()].filter(k => pisaP(k) && !alcance.has(k)).sort()) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!visto.has(v) && pisaP(v) && !alcance.has(v)) { visto.add(v); comp.push(v) } } }
    if (comp.length < 30) { for (const c of comp) plano7.set(c, 'mountain'); cambio = true; continue }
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
    while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); const k = k2(x, y); if (plano7.has(k) && !pisaP(k)) { plano7.set(k, 'dirt mountain ground'); hornos.delete(k); riscos.delete(k); lago.delete(k); suma('pasos_abiertos') } }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
suma('casillas_z7', plano7.size); suma('cima_z6', plano6.size); suma('lago_de_vidrio', lago.size)
// la orilla de fuera de la caja se recalcula contra lo nuevo
for (let y = CAJA.y0 - 1; y <= CAJA.y1 + 1; y++) for (const x of [CAJA.x0 - 1, CAJA.x0 - 2, CAJA.x1 + 1, CAJA.x1 + 2]) if (T(x, y, 7)) tocadas.push({ x, y, z: 7 })
for (let x = CAJA.x0 - 2; x <= CAJA.x1 + 2; x++) for (const y of [CAJA.y0 - 1, CAJA.y0 - 2, CAJA.y1 + 1, CAJA.y1 + 2]) if (T(x, y, 7)) tocadas.push({ x, y, z: 7 })

// ══ 2. Camino del Muelle (fuera de la caja, solo sobre relleno) y el muelle ═══════════════════════════════════════════
const esBorde = (id: number) => reg.borderItemIds.has(id)
const relleno = (x: number, y: number, mar_ = false) => {
  const t = T(x, y, 7); if (!t) return mar_
  if (t.houseId || (t.zones?.length)) return false
  const b = brochaDe(x, y)
  if (mar_) return b === 'sea' && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id))
  return !!b && ['crystal floor', 'glistening stone floor', 'white gravel', 'grass', 'grass (dried)', 'dirt', 'dark dirt', 'basalt floor', 'rocky ground', 'sand'].includes(b)
}
const limpiar = (x: number, y: number, z = 7) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id)) }
let yMar = CAJA.y1 + 1
while (yMar < 3040 && !MUELLE_X.every(x => brochaDe(x, yMar) === 'sea')) yMar++
if (yMar >= 3040) throw new Error('el Camino del Muelle no encuentra el mar del sur')
const caminoMuelle = new Set<string>()
for (let y = CAJA.y1 + 1; y < yMar; y++) for (const x of MUELLE_X) {
  if (!relleno(x, y)) { const t = T(x, y, 7); if (!t || t.houseId) continue; limpiar(x, y); if (t.items.some((i: any) => flags(i.id).unpass) || ['shallow water', 'sea'].includes(brochaDe(x, y) ?? '')) { caminoMuelle.add(k2(x, y)); suma('muelle_tableado') } continue }
  caminoMuelle.add(k2(x, y))
}
for (const k of caminoMuelle) { const [x, y] = de(k); const b = brochaDe(x, y); suelo(x, y, 7, b === 'sea' || b === 'shallow water' ? 'wooden floor' : 'dirt'); limpiar(x, y) }
const MUELLE = rect(MUELLE_X[0], yMar, MUELLE_X[2], yMar + 6)
for (const [x, y] of celdas(MUELLE)) { if (!T(x, y, 7) || !relleno(x, y, true)) throw new Error(`muelle: (${x},${y}) no es mar de relleno`); suelo(x, y, 7, 'wooden floor') }
suma('camino_muelle', caminoMuelle.size)
const POSTE_MUELLE: P = [MUELLE_X[2], yMar + 5, 7], LLEGADA_MUELLE: P = [MUELLE_X[1], yMar + 4, 7]
mut.borderizeSelection(tocadas)

// ══ 3. Estructuras ════════════════════════════════════════════════════════════════════════════════════════════════
const quitarDeco = (x: number, y: number, z = 7) => limpiar(x, y, z)
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => k2(x, y)))
  for (const [x, y] of perimetro(r)) if (!h.has(k2(x, y))) pared(x, y, z, n)
}
const mesa = (x: number, y: number) => mut.paintTable(x, y, 7, tb('wooden counter'))
const lamparaN = (x: number, y: number) => { poner(x, y, 7, 2910); LUCES.push([x, y, 7]) }
const lamparaO = (x: number, y: number) => { poner(x, y, 7, 2908); LUCES.push([x, y, 7]) }
// casas enanas: muro de piedra, suelo de losa, tejado; una chimenea alta pegada a la pared de atrás (por fuera)
const CHIMENEAS: P[] = []
function casa(r: R, puertaEn: [number, number], muro = 'stone wall', pz = false, piso = 'stone floor') {
  for (const [x, y] of celdas(r)) { suelo(x, y, 7, piso); quitarDeco(x, y) }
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
// 3.1 Hollín Alto
casa(H.posada, H.puertaPosada, 'stone wall', true, 'dark wooden floor')
for (const r of [[H.vidrio, H.puertaVidrio], [H.herreria, H.puertaHerreria], [H.botica, H.puertaBotica], [H.liga, H.puertaLiga], [H.mojon, H.puertaMojon], ...H.casitas] as [R, [number, number]][]) casa(r[0], r[1])
casa(H.cobertizo, H.puertaCobertizo, 'dark framework wall', false, 'wooden floor')
mut.borderizeSelection(tocadas)
// chimeneas altas (una por edificio, pegada por fuera a la pared de atrás): la silueta del pueblo y su humo (Lua)
for (const r of edificios) {
  if (r === H.cobertizo) continue
  const cx = Math.floor((r.x0 + r.x1) / 2)
  for (const [x, y] of [[cx, r.y0 - 1], [cx + 2, r.y0 - 1], [r.x1 + 1, r.y0 + 2], [r.x0 - 1, r.y0 + 2]] as [number, number][]) {
    if (!T(x, y, 7) || !soloSuelo(x, y) || calles.has(k2(x, y)) || caminos7.has(k2(x, y)) || edificios.some(e => dentroR(e, x, y)) || reservado.has(k3(x, y, 7))) continue
    poner(x, y, 7, 7857); CHIMENEAS.push([x, y, 7]); reservar(x, y, 7, 0); break
  }
}
suma('chimeneas', CHIMENEAS.length)
{ // posada El Martillo Tibio (Orsa): barra, toneles, mesas de piedra, el martillo tibio sobre el hogar del salón
  const P0 = H.posada
  for (let x = P0.x0 + 1; x <= P0.x1 - 1; x++) mesa(x, 2707)   // la barra cierra la trastienda de Orsa
  poner(1063, 2703, 7, 2520); poner(1064, 2703, 7, 2521); poner(1065, 2703, 7, 2742); poner(1070, 2703, 7, 2535); poner(1078, 2703, 7, 2520); poner(1079, 2704, 7, 2523)
  for (const [x, y] of [[1065, 2711], [1069, 2711]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(1079, 2710, 7, 2518); poner(1079, 2711, 7, 2516); poner(1079, 2713, 7, 2518); poner(1079, 2714, 7, 2516)
  for (const x of [1063, 1066, 1068, 1070, 1073, 1075, 1078]) lamparaN(x, P0.y0); for (const y of [2706, 2708, 2710, 2712, 2714]) lamparaO(P0.x0, y)
  poner(1074, P0.y0, 7, 2597, { text: 'El Martillo Tibio. Orsa da cama, cerveza negra y pan de piedra. Sobre el hogar, un martillo que nunca se enfria. Di hogar para despertar aqui con la Piedra de Hogar.' })
  poner(H.puertaPosada[0] + 2, H.puertaPosada[1] + 1, 7, 5366)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // Taller del Vidrio (Quiteria): mesas de soplo, el horno (brasero de carbón) y estantes de lentes
  const r = H.vidrio
  for (let x = 1101; x <= 1111; x++) mesa(x, 2720)
  poner(1101, 2716, 7, 2110); LUCES.push([1101, 2716, 7]); poner(1111, 2716, 7, 2110); LUCES.push([1111, 2716, 7]); poner(1111, 2725, 7, 2525)
  for (const x of [1102, 1104, 1108, 1110]) lamparaN(x, r.y0); lamparaO(r.x0, 2719); lamparaO(r.x0, 2723)
  poner(1107, r.y0, 7, 2597, { text: 'Taller del Vidrio. Quiteria sopla vidrio de la Cicatriz. Se compran cuarzo y vidrio crudo.' })
}
{ // herrería de Brandal: forja dentro y el yunque fuera, a la calle
  const r = H.herreria
  poner(1085, 2734, 7, 8524); LUCES.push([1085, 2734, 7]); poner(1088, 2734, 7, 7843); poner(1085, 2741, 7, 2742); poner(1095, 2741, 7, 2523)
  lamparaN(1090, r.y0); lamparaN(1093, r.y0); lamparaO(r.x0, 2737)
  poner(1091, r.y0, 7, 2597, { text: 'Herreria de Brandal. Forja enana. Se compran escoria buena, lingotes y fuelles.' })
  poner(YUNQUE[0], YUNQUE[1], 7, 7843); reservar(YUNQUE[0], YUNQUE[1], 7, 1)
}
{ // botica de Pelayo
  const r = H.botica
  for (let x = 1123; x <= 1135; x++) mesa(x, 2721)
  poner(1123, 2716, 7, 2006); poner(1135, 2716, 7, 2525); poner(1135, 2725, 7, 3686)
  for (const x of [1124, 1126, 1129, 1131, 1134]) lamparaN(x, r.y0); for (const y of [2717, 2719, 2721, 2723, 2725]) lamparaO(r.x0, y)
  poner(1128, r.y0, 7, 2597, { text: 'Botica de Pelayo. Unguento de quemaduras, antidoto y pociones. Compro glandulas de arana.' })
}
{ // despacho de la Liga del Puerto (Hesper)
  const r = H.liga
  for (let y = 2734; y <= 2740; y++) mesa(1124, y)
  poner(1126, 2734, 7, 2523); poner(1126, 2740, 7, 2521); lamparaN(1120, r.y0); lamparaN(1123, r.y0)
  poner(1121, r.y0, 7, 2597, { text: 'Despacho de la Liga del Puerto. Capitana Hesper. Barco de cabotaje a Salmuera desde el muelle del sur.' })
}
{ // torre del mojón (Gael, Cartógrafos de la Última Ruta)
  poner(1063, 2738, 7, 2523); lamparaN(1064, H.mojon.y0); poner(1067, 2738, 7, 3687)
}
{ // Cobertizo de los Libres (Dagra)
  poner(1085, 2768, 7, 2742); poner(1093, 2768, 7, 2516); poner(1093, 2767, 7, 2518); lamparaN(1087, H.cobertizo.y0)
}
for (const [r] of H.casitas) { poner(r.x0 + 1, r.y0 + 1, 7, 2518); poner(r.x0 + 1, r.y0 + 2, 7, 2516); poner(r.x1 - 1, r.y1 - 1, 7, 2523); lamparaN(r.x0 + 3, r.y0) }
for (const p of [NPC.Orsa, NPC.Zafra, NPC.Quiteria, NPC.Pelayo, NPC.Hesper, NPC.Gael, NPC.Dagra]) reservar(p[0], p[1], 7, 0)
amueblar(H.posada, H.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 8550, 9164], 0.38)
{ // la trastienda de Orsa: lo que el mobiliario dejó suelto detrás de la barra se ocupa con leña (I3)
  const pasa = (x: number, y: number) => y >= 2703 && y <= 2706 && x >= 1063 && x <= 1079 && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass)
  const v = new Set([k2(NPC.Orsa[0], NPC.Orsa[1])]); const c: [number, number][] = [[NPC.Orsa[0], NPC.Orsa[1]]]
  while (c.length) { const [x, y] = c.pop()!; for (const [dx, dy] of N4) if (!v.has(k2(x + dx, y + dy)) && pasa(x + dx, y + dy)) { v.add(k2(x + dx, y + dy)); c.push([x + dx, y + dy]) } }
  for (let y = 2703; y <= 2706; y++) for (let x = 1063; x <= 1079; x++) if (pasa(x, y) && !v.has(k2(x, y))) poner(x, y, 7, 2742)
}
amueblar(H.botica, H.puertaBotica, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(H.vidrio, H.puertaVidrio, [2523, 2525, 2742, 8550, 3687, 3686, 9164], 0.34)
amueblar(H.herreria, H.puertaHerreria, [2523, 2742, 2521, 8550, 9169], 0.3)
// plaza del Crisol: hoguera de cocina, atril de encargos (Lua: tablón «hollin»), el Portal 1 (cortina de lona: Lua)
{
  poner(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1998); LUCES.push([HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7]); reservar(HOGUERA_PLAZA[0], HOGUERA_PLAZA[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  reservar(PORTAL1[0], PORTAL1[1], 7, 1)
  cartel(PORTAL1[0] + 1, PORTAL1[1] - 1, 'El Portal del Crisol. Una cortina de lona lo tapa: la Liga dice que al otro lado solo hay niebla.')
  const brasero = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y) || reservado.has(k3(x, y, 7))) return; poner(x, y, 7, 2110); LUCES.push([x, y, 7]); reservar(x, y) }
  for (const x of [1064, 1072, 1080, 1090, 1100, 1116, 1126, 1136]) brasero(x, 2727)
  for (const y of [2744, 2752, 2759]) brasero(1105, y)
  for (const y of [2720, 2725]) brasero(1069, y)
  brasero(1103, 2731); brasero(1113, 2739)
  cartel(1059, 2726, 'Bienvenido a Hollin Alto, ciudad de los enanos fundidores. Posada El Martillo Tibio al norte. Niveles 40 a 50.')
  cartel(1105, 2761, 'Hollin Alto, puerta sur. Al sur, los Escoriales y el Camino del Muelle. El Cobertizo de los Libres, al oeste.')
  cartel(1141, 2726, 'Hollin Alto, puerta este. Al este, La Cicatriz y los Hornos Muertos. Al sureste, la Cantera del Sol Roto.')
  for (const p of [[1059, 2726], [1105, 2761], [1141, 2726], [PORTAL1[0] + 1, PORTAL1[1] - 1]]) reservar(p[0], p[1], 7, 0)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// 3.2 Camino del Faro Caído: hitos (solo objetos sobre el relleno ya pintado; decisión 1: sin puerta de nivel)
const sitioLibre = (x0: number, y0: number, r = 4) => { for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) { const x = x0 + dx, y = y0 + dy; if (Math.max(Math.abs(dx), Math.abs(dy)) === d && T(x, y, 7) && soloSuelo(x, y) && !T(x, y, 7)!.houseId && brochaDe(x, y) !== 'sea' && !caminoFaro.has(k2(x, y))) return [x, y] as [number, number] } throw new Error(`sin sitio libre junto a (${x0},${y0})`) }
const caminoFaro = franja(CAMINO_FARO, 1.6)
const ponerEn = (p: [number, number], id: number, extra: object = {}) => { poner(p[0], p[1], 7, id, extra); reservar(p[0], p[1], 7, 1); return p }
{
  ponerEn(sitioLibre(HITOS.salida[0] + 3, HITOS.salida[1]), 2012, { text: 'Camino del Faro Caido. Hollin Alto, ciudad enana, a 580 pasos. Nivel 40. Lo que vive en la ceniza no perdona a los curiosos.' })
  // Posta del Faro Caído: ruina de la posta con hoguera de cocina, mojón de los Cartógrafos y la torre de vigía caída
  const [px, py] = sitioLibre(HITOS.posta[0] - 6, HITOS.posta[1])
  ponerEn([px, py], 1998); LUCES.push([px, py, 7])
  for (const [dx, dy, id] of [[-2, -2, 1852], [2, -2, 5618], [-3, 1, 5618], [3, 2, 1852], [0, 3, 2742]] as P[]) { const q = sitioLibre(px + dx, py + dy, 2); ponerEn(q, id) }
  ponerEn(sitioLibre(px + 1, py - 3), 2012, { text: 'Posta del Faro Caido. Mojon de los Cartografos de la Ultima Ruta. Aqui se descansa: la ceniza no se acerca al fuego.' })
  ponerEn(sitioLibre(HITOS.cruce[0] + 3, HITOS.cruce[1]), 2012, { text: 'Cruce de las Fraguas. Al sur, Hollin Alto. Al este, la Llanura de la Ceniza Gris (sin camino).' })
  ponerEn(sitioLibre(HITOS.cruce[0] + 14, HITOS.cruce[1] + 6), 7857)
  for (const [dx, dy] of [[-3, -1], [3, -1], [0, 3]]) ponerEn(sitioLibre(HITOS.mojones[0] + dx, HITOS.mojones[1] + dy, 2), 1852)
  const br = ponerEn(sitioLibre(HITOS.mojones[0] + 4, HITOS.mojones[1] + 2), 2110); LUCES.push([br[0], br[1], 7])
  ponerEn(sitioLibre(HITOS.mojones[0] - 4, HITOS.mojones[1] + 2), 2012, { text: 'Los Tres Mojones. Alguien limo la marca de nueve rayos de las tres piedras.' })
}
// Puerta de la Cicatriz: arco de escoria negra en la entrada de la caja
{
  const [x, y] = HITOS.puerta
  for (const [dx, id] of [[-3, 1852], [-2, 7857], [2, 7857], [3, 1852]]) { quitarDeco(x + dx, y); poner(x + dx, y, 7, id) }   // dos pilares de escoria con su chimenea
  cartel(x - 4, y + 1, 'Puerta de la Cicatriz. Hollin Alto, la ciudad enana, al sur por el camino. Aqui el suelo empieza a sonar a vidrio.')
  reservar(x - 4, y + 1, 7, 0); reservar(x, y, 7, 2)
}
// 3.3 Muelle de Hollín Alto: poste del barco de la Liga (Lua: actionid 45341) y carteles
{
  poner(POSTE_MUELLE[0], POSTE_MUELLE[1], 7, 2012, { text: 'Muelle de Hollin Alto. Barco de cabotaje de la Liga del Puerto a Salmuera (40 monedas). Usa el poste.', actionId: 45341 })
  for (const [x, y, id] of [[MUELLE_X[0], yMar + 1, 2745], [MUELLE_X[0], yMar + 6, 2523], [MUELLE_X[2], yMar + 1, 2521]] as P[]) poner(x, y, 7, id)
  const [cx, cy] = sitioLibre(MUELLE_X[2] + 2, yMar - 2)
  cartel(cx, cy, 'Muelle de Hollin Alto. Al otro lado de la niebla, el mar abierto. Al norte, por el Camino del Muelle, Hollin Alto.')
  reservar(cx, cy, 7, 0)
}
// poste de vuelta en el muelle de Salmuera (Costa de las Campanas), junto a Nuño
const libreSalmuera = (x: number, y: number) => { const b = brochaDe(x, y); return !!b && ['wooden floor', 'cobblestone', 'sand', 'grass (dried)', 'grass'].includes(b) && soloSuelo(x, y) && !T(x, y, 7)!.houseId }
let POSTE_SALMUERA: P | null = null, LLEGADA_SALMUERA: P | null = null
// junto a la calle del muelle (x 988-990, desde y 1958): la llegada es la propia calle
for (let y = 1958; y <= 1972 && !POSTE_SALMUERA; y++) for (const x of [991, 987]) if (!POSTE_SALMUERA && libreSalmuera(x, y) && !T(x, y, 7)!.items.some((i: any) => flags(i.id).unpass) && libreSalmuera(989, y) && !T(989, y, 7)!.items.some((i: any) => flags(i.id).unpass) && !T(x + (x > 989 ? -1 : 1), y, 7)!.items.some((i: any) => flags(i.id).unpass)) { POSTE_SALMUERA = [x, y, 7]; LLEGADA_SALMUERA = [989, y, 7] }
if (!POSTE_SALMUERA || !LLEGADA_SALMUERA) throw new Error('sin sitio para el poste del barco de Hollín Alto en Salmuera')
poner(POSTE_SALMUERA[0], POSTE_SALMUERA[1], 7, 2012, { text: 'Barco de cabotaje de la Liga a Hollin Alto (40 monedas). Usa el poste para llamar a la capitana Hesper.', actionId: 45342 })
// 3.4 Rampas de las mesetas: se ajustan al borde real (la meseta tiene el borde deformado con ruido)
const m6 = (x: number, y: number) => plano6.has(k2(x, y)), mz = (x: number, y: number) => meseta(k2(x, y))
for (const rp of RAMPAS) {
  const [x0, y0] = rp.p; let ok = false
  for (const d of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7]) {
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
  if (!meseta(k2(x, y))) throw new Error(`${rp.nombre}: la rampa (${x},${y}) no está en el borde de la meseta`)
  for (const [dx, dy] of rp.tipo === 'norte' ? [[0, 0], [0, 1]] : [[0, 0], [-1, 0]]) { suelo(x + dx, y + dy, 7, 'dirt mountain ground'); plano7.set(k2(x + dx, y + dy), 'rampa') }
  if (meseta(k2(...abajo))) throw new Error(`${rp.nombre}: la casilla de abajo (${abajo}) es meseta`)
  sueloId(x, y, 6, 469)
  saltos.set(k3(x, y, 7), [arriba[0], arriba[1], 6]); saltos.set(k3(x, y, 6), [abajo[0], abajo[1], 7])
  reservar(x, y, 7, 2); reservar(arriba[0], arriba[1], 6, 2)
}
mut.borderizeSelection(tocadas)
for (const rp of RAMPAS) { const [x, y] = rp.p; if (rp.tipo === 'norte') { poner(x, y, 7, 1956); poner(x, y + 1, 7, 1957) } else { poner(x, y, 7, 1950); poner(x - 1, y, 7, 1951) } }
// 3.5 Escoriales: campamentos del Hollín (tienda, hoguera, cajas), escombreras y hornos de fuga
{
  for (const c of CAMPOS) {
    mut.paintDoodad(c.cx - 3, c.cy - 3, 7, db('gray striped tent')); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
    for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 9169], [2, 4, 5543]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  }
  // hornos de fuga: braseros de carbón vacíos entre las escombreras
  for (let i = 0; i < 14; i++) {
    const x = 1010 + Math.floor(Math.random() * 250), y = 2772 + Math.floor(Math.random() * 150)
    if (zona.get(k2(x, y)) !== 'escoriales' || !soloSuelo(x, y) || seco.has(k2(x, y)) || reservado.has(k3(x, y, 7))) continue
    poner(x, y, 7, elegir([2114, 7857])); reservar(x, y, 7, 1); suma('hornos_de_fuga')
  }
}
// 3.6 La Cicatriz: Ojos de Sol (lentes rotas, Lua: actionid 45344) y sus cuencos (45345); el Abuelo Cascajo
const OJOS: { zona: number; pos: P }[] = []
CUENCOS.forEach((cu, i) => {
  const [cx, cy] = cu.c
  if (!pisaP(k2(cx, cy))) throw new Error(`cuenco ${cu.zona}: (${cx},${cy}) no se pisa`)
  quitarDeco(cx, cy); poner(cx, cy, 7, 1940, { text: 'cuenco de piedra' }); reservar(cx, cy, 7, 1)
  for (const [dx, dy] of OJOS_REL) {
    const x = cx + dx, y = cy + dy
    if (!pisaP(k2(x, y))) throw new Error(`Ojo de Sol ${cu.zona}: (${x},${y}) no se pisa`)
    quitarDeco(x, y); poner(x, y, 7, 7805); OJOS.push({ zona: i + 1, pos: [x, y, 7] }); reservar(x, y, 7, 1); LUCES.push([x, y, 7])
  }
})
reservar(CASCAJO[0], CASCAJO[1], 7, 2)
// 3.7 Hornos Muertos: cúpulas rotas (anillos de muro en ruina) y chimeneas; el campamento de Zafra; los cautivos
{
  for (const [cx, cy, z] of [[1330, 2690, 6], [1366, 2700, 6], [1350, 2724, 6], [1312, 2780, 7], [1378, 2790, 7]] as P[]) {
    const ok = (x: number, y: number) => z === 6 ? plano6.has(k2(x, y)) && !caminos6.has(k2(x, y)) : pisaP(k2(x, y)) && !caminos7.has(k2(x, y))
    let n = 0
    for (const [x, y] of perimetro(rect(cx - 2, cy - 2, cx + 2, cy + 2))) if (ok(x, y) && (x + y) % 3 !== 0 && soloSuelo(x, y, z) && !reservado.has(k3(x, y, z))) { pared(x, y, z, 'broken wall'); n++ }
    if (ok(cx, cy)) { poner(cx, cy, z, 7857); suma('cupulas') }
    reservar(cx, cy, z, 3)
  }
  mut.paintDoodad(ZAFRA[0] - 3, ZAFRA[1] - 3, 7, db('gray striped tent')); poner(ZAFRA[0] + 2, ZAFRA[1] + 2, 7, 1998); LUCES.push([ZAFRA[0] + 2, ZAFRA[1] + 2, 7])
  reservar(ZAFRA[0], ZAFRA[1], 7, 1)
  cartel(ZAFRA[0] + 4, ZAFRA[1] - 3, 'Campamento del Hollin. Prohibido el paso a quien no traiga plata marcada.'); reservar(ZAFRA[0] + 4, ZAFRA[1] - 3, 7, 0)
}
// 3.8 Cantera del Sol Roto: el anillo de espejos rotos alrededor del portal de la Fundición, el mirador en los riscos
{
  const [cx, cy] = SOL_ROTO.c
  let n = 0
  for (let dy = -8; dy <= 8; dy++) for (let dx = -8; dx <= 8; dx++) {
    const d = Math.hypot(dx, dy), x = cx + dx, y = cy + dy
    if (d < SOL_ROTO.r - 0.5 || d > SOL_ROTO.r + 0.5 || !pisaP(k2(x, y))) continue
    if (dy < -2 && Math.abs(dx) <= 2) continue           // la entrada, por el norte
    if ((n++ % 3) === 2) continue                          // espejos rotos: huecos
    quitarDeco(x, y); poner(x, y, 7, elegir([7809, 7810, 7811, 7812])); suma('espejos_sol_roto')
  }
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const x = cx + dx, y = cy + dy; if (Math.hypot(dx, dy) <= 4 && pisaP(k2(x, y))) { suelo(x, y, 7, Math.hypot(dx, dy) <= 2 ? 'stone floor' : 'rocky red floor'); plano7.set(k2(x, y), 'sol_roto'); reservar(x, y) } }
  mut.borderizeSelection(tocadas)
  poner(cx, cy - 2, 7, 8524); LUCES.push([cx, cy - 2, 7])
  cartel(cx + 3, cy - 8, 'El Sol Roto. Lo que se funde aqui no se olvida. La Fundicion, mazmorra de grupo, niveles 46 a 50.')
  reservar(cx + 3, cy - 8, 7, 0)
  if (!plano6.has(k2(MIRADOR[0], MIRADOR[1]))) throw new Error('el mirador del Sol Roto no está en la cima de los riscos')
  poner(MIRADOR[0] + 1, MIRADOR[1], 6, 2012, { text: 'Mirador del Sol Roto. Abajo, el anillo de espejos: todavia arde algo dentro.' }); reservar(MIRADOR[0], MIRADOR[1], 6, 2)
}
// 3.9 Venas de Vidrio (pisos 8-12)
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
// el lago frío (piso 11) y la gota de sol (piso 12): decorado que no se pisa en el centro de su sala
const lagoFrio = new Set<string>(), gota = new Set<string>()
for (let dy = -4; dy <= 4; dy++) for (let dx = -6; dx <= 6; dx++) if ((dx / 6) ** 2 + (dy / 4) ** 2 <= 1) lagoFrio.add(k2(LAGO_FRIO[0] + dx, LAGO_FRIO[1] + dy))
for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) gota.add(k2(GOTA[0] + dx, GOTA[1] + dy))
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  if (z === 11 && lagoFrio.has(k)) { sueloId(x, y, z, elegir([4691, 4692, 4693])); continue }
  if (z === 12 && gota.has(k)) { sueloId(x, y, z, elegir([21482, 728])); continue }
  suelo(x, y, z, ruido(x, y, 4, 80 + z) > 0.72 ? 'dark stone floor' : z >= 10 && ruido(x, y, 3, 90 + z) > 0.78 ? 'crystal floor' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of CZ) suma(`cueva_z${z}`, cueva[z].size - (z === 11 ? lagoFrio.size : z === 12 ? gota.size : 0))
{ // boca: grieta (agujero) en la placa con escala debajo; cartel
  const [x, y] = BOCA
  quitarDeco(x, y); sueloId(x, y, 7, 385); poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
  cartel(x - 2, y - 2, 'Venas de Vidrio. No se oye nada ahi abajo. Cinco pisos sin luz; se sale por la escala o por la cuerda del lago.')
  reservar(x - 2, y - 2, 7, 0)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 11, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 11, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of CZ) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
reservar(LAGO_FRIO[0], LAGO_FRIO[1], 11, 7); reservar(GOTA[0], GOTA[1], 12, 4)
// El Barracón (piso 9): camastros de cautivos, hoguera apagada, picos; las únicas luces de las Venas (K3, K7)
{
  const [cx, cy] = CUEVA[9].salas[0].c
  for (const [dx, dy, id] of [[-5, -2, 2516], [-5, -3, 2518], [-5, 2, 2516], [-5, 1, 2518], [5, -2, 2516], [5, -3, 2518], [4, 4, 2742], [-2, 5, 18435], [0, -1, 30252], [3, 5, 5543]] as [number, number, number][]) if (cueva[9].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 9, id)
  for (const [dx, dy] of [[3, -3], [-3, 4]]) { poner(cx + dx, cy + dy, 9, 2110); LUCES.push([cx + dx, cy + dy, 9]) }
  reservar(cx, cy - 1, 9, 1)
}
// decoración de las Venas (K8: 0,3-0,4 por casilla): cristales, piedras, escombros; ceniza solo desde el piso 11
for (const z of CZ) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || (z === 11 && lagoFrio.has(k)) || (z === 12 && gota.has(k)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.03) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.07) { poner(x, y, z, elegir([39484, 39485, 39486, 39487, 39488, 15846, 15847, 15848, 15849])); suma('cristales_cueva') }
  else if (r < 0.09) { poner(x, y, z, elegir([14952, 14958])); suma('cristales_grandes_cueva') }
  else if (r < 0.11) { poner(x, y, z, elegir([4579, 6475, 6480])); suma('escombros_cueva') }
  else if (r < 0.12) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_cueva') }
  else if (z >= 11 && r < 0.2) { poner(x, y, z, elegir([2140, 3134, 7349])); suma('ceniza_cueva') }
}

// ══ 4. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  if (z === 7) return tierra.has(k) && !meseta(k) && !lago.has(k) && !caminos7.has(k) && !calles.has(k) && !['rampa', 'sol_roto'].includes(plano7.get(k) ?? '') && !dentroR(PUEBLO, x, y, 0) || (dentroR(PUEBLO, x, y) && !calles.has(k) && !edificios.some(r => dentroR(r, x, y, 1)) && tierra.has(k))
  return plano6.has(k) && !caminos6.has(k)
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !junto(x, y, 1, (a, b) => (z === 7 ? caminos7.has(k2(a, b)) || calles.has(k2(a, b)) : caminos6.has(k2(a, b))) || reservado.has(k3(a, b, z)))
const noPlantar = new Set<string>()
for (const c of CAMPOS) for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) noPlantar.add(k2(c.cx + dx, c.cy + dy))
for (const z of [7, 6]) {
  const lista = z === 7 ? [...tierra] : [...plano6.keys()]
  for (const k of lista) {
    const [x, y] = de(k)
    if (noPlantar.has(k) || !libreZ(x, y, z)) continue
    const b = z === 6 ? 'cicatriz_meseta' : costura(x, y) ? 'paramo' : BIOMA[zona.get(k)!]
    const s = (z === 6 ? plano6 : plano7).get(k)!
    const id = decoBioma(b, x, y, { agua: 99, pozos: false, libre: bloqueable(x, y, z) }, Math.random(), s)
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
        if (!t || !tierra.has(v) || meseta(v) || lago.has(v) || reservado.has(k3(x + dx, y + dy, 7)) || dentroR(PUEBLO, x + dx, y + dy, 1)) continue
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
// Nodos de «recoger» (misiones/datos_cicatriz.lua los lee de cicatriz/plano.lua)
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
    if (z === 7 && (calles.has(k2(x, y)) || lago.has(k2(x, y)) || ['rampa', 'sol_roto'].includes(plano7.get(k2(x, y)) ?? ''))) continue
    if (z === 6 && caminos6.has(k2(x, y))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass) && !v.items.some((i: any) => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = NODOS[clave] ? { ...NODOS[clave], pos: [...NODOS[clave].pos, ...lista] } : { item, verbo, nombre, pos: lista }
}
const zn = (n: string) => (x: number, y: number) => zona.get(k2(x, y)) === n
const lejosPueblo = (x: number, y: number) => !dentroR(PUEBLO, x, y, 8)
nodos('lingote', 11540, 'Abriendo la caja de lingotes', 10, (x, y) => zn('escoriales')(x, y) && lejosPueblo(x, y), 7, 6, undefined, 'caja de lingotes marcados')
nodos('pan_escoria', 25112, 'Rompiendo escoria buena', 10, (x, y) => zn('escoriales')(x, y) && lejosPueblo(x, y), 7, 6, undefined, 'escoria buena')
nodos('cuarzo', 8651, 'Arrancando cuarzo ahumado', 8, zn('cicatriz'), 7, 7, undefined, 'cuarzo ahumado')
nodos('cuarzo', 8651, 'Arrancando cuarzo ahumado', 8, () => true, 8, 7, cueva[8], 'cuarzo ahumado')
nodos('ceniza_gris', 6323, 'Tomando una muestra de ceniza', 8, (x, y) => zn('llanura')(x, y) && lejosPueblo(x, y), 7, 6, undefined, 'ceniza gris')
nodos('grilletes', 5480, 'Soltando los grilletes', 3, (x, y) => CAUTIVOS.some(([cx, cy]) => Math.hypot(x - cx, y - cy) <= 3), 7, 6, undefined, 'cautivos encadenados')
nodos('fragmento_lente', 1012, 'Desenterrando un fragmento de lente', 7, zn('hornos'), 7, 6, undefined, 'lente enterrada')
nodos('cuaderno_tobias', 11440, 'Leyendo el cuaderno', 1, (x, y) => zn('hornos')(x, y) && Math.hypot(x - 1360, y - 2775) < 14, 7, 3, undefined, 'cuaderno de Tobías')
nodos('martillo_tobias', 18435, 'Recogiendo el martillo', 1, (x, y) => zn('hornos')(x, y) && Math.hypot(x - 1360, y - 2775) < 14, 7, 3, undefined, 'martillo de Tobías')
nodos('molde', 7815, 'Recogiendo el molde quemado', 7, zn('cantera'), 7, 6, undefined, 'molde quemado')
nodos('lingote_cantera', 7131, 'Cargando lingotes', 9, zn('cantera'), 7, 6, undefined, 'vagoneta de lingotes')
nodos('sello_lampara', 3263, 'Arrancando el sello', 4, zn('cantera'), 7, 8, undefined, 'lámpara apagada')
nodos('caja_liga', 9169, 'Recuperando la caja de la Liga', 8, (x, y) => CAMPOS.some(c => Math.hypot(x - c.cx, y - c.cy) <= 12 && Math.hypot(x - c.cx, y - c.cy) >= 4), 7, 4, undefined, 'caja de la Liga')
nodos('arena_viva', 14967, 'Arrancando arena viva', 4, () => true, 11, 5, [...cueva[11]].filter(k => !lagoFrio.has(k)), 'arena viva')
nodos('hoja_manual', 21425, 'Recogiendo la hoja', 3, () => true, 10, 9, cueva[10], 'hoja del manual')
nodos('placa_cautivo', 5963, 'Tomando la placa', 6, () => true, 9, 6, cueva[9], 'placa de un cautivo')
// señuelos del S6: montones de hollín que NO cuentan y llaman a un Eco (Lua: actionid 45346)
const HOLLIN: P[] = []
for (const k of [...tierra].sort(() => 0)) {
  if (HOLLIN.length >= 10) break
  const [x, y] = de(k)
  if (!zn('llanura')(x, y) || !lejosPueblo(x, y) || Math.random() > 0.01 || !soloSuelo(x, y) || reservado.has(k3(x, y, 7)) || caminos7.has(k) || HOLLIN.some(p => Math.hypot(p[0] - x, p[1] - y) < 6)) continue
  if (!N8.every(([dx, dy]) => pisaP(k2(x + dx, y + dy)))) continue
  poner(x, y, 7, 20897); HOLLIN.push([x, y, 7]); reservar(x, y, 7, 1)
}

// ══ 5. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 80, name: 'Camino del Faro Caido' }, { id: 81, name: 'Hollin Alto' }, { id: 82, name: 'Llanura de la Ceniza Gris' }, { id: 83, name: 'Escoriales' },
  { id: 84, name: 'La Cicatriz' }, { id: 85, name: 'Hornos Muertos' }, { id: 86, name: 'Cantera del Sol Roto' }, { id: 87, name: 'Venas de Vidrio' },
  { id: 88, name: 'Cicatriz de Vidrio' }, { id: 89, name: 'Camino del Muelle' },
]
const ZID: Record<string, number> = { pueblo: 81, llanura: 82, escoriales: 83, cicatriz: 84, hornos: 85, cantera: 86 }
for (const k of tierra) { const [x, y] = de(k); if (!lago.has(k)) mut.addTileZone(x, y, 7, meseta(k) ? 88 : ZID[zona.get(k)!] ?? 88) }
for (const k of plano6.keys()) { const [x, y] = de(k); mut.addTileZone(x, y, 6, hornos.has(k) ? 85 : 86) }
for (const z of CZ) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 87) }
for (const k of caminoFaro) { const [x, y] = de(k); const t = T(x, y, 7); if (t && !dentroR(CAJA, x, y) && !t.houseId && !t.zones?.length && brochaDe(x, y) === 'dirt') mut.addTileZone(x, y, 7, 80) }
for (const k of caminoMuelle) { const [x, y] = de(k); mut.addTileZone(x, y, 7, 89) }
for (const [x, y] of celdas(MUELLE)) mut.addTileZone(x, y, 7, 89)
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) if (!zx.some((e: any) => e.id === z.id)) zx.push(z)

// ══ 6. BFS 3D desde el templo ═════════════════════════════════════════════════════════════════════════════════════
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
// el tramo roto del Puente de los Raqueros (Costa, S15) se trata como cerrado: la Cicatriz se alcanza por el camino
const PUENTE_ROTO = (() => { try { const c = JSON.parse(leer(path.join(DIR, 'construccion.json'))).costa?.puente; return c ? new Set<string>(c.x.map((x: number) => k3(x, c.roto, 7))) : new Set<string>() } catch { return new Set<string>() } })()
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

// ══ 7. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const luzCerca = (x: number, y: number, z: number, r: number) => LUCES.some(l => l[2] === z && Math.hypot(l[0] - x, l[1] - y) < r)
const pisableLibre = (x: number, y: number, z: number, fuera = false) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(PUEBLO, x, y, 7) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || ['sol_roto', 'rampa'].includes(plano7.get(k2(x, y)) ?? ''))) return false
  if (z === 6 && reservado.has(k3(x, y, 6))) return false
  if (z === 7 && !fuera && !dentroR(CAJA, x, y)) return false
  if (z === 7 && fuera && (dentroR(CAJA, x, y) || caminoFaro.has(k2(x, y)) || t.houseId)) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true, fuera = false) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z, fuera) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 6], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_FUNDICION[0], PORTAL_FUNDICION[1], 9], [ZAFRA[0], ZAFRA[1], 7], [CASCAJO[0], CASCAJO[1], 8], [HITOS.puerta[0], HITOS.puerta[1], 10]]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || CAMPOS.some(c => Math.hypot(jx - c.cx, jy - c.cy) < 4)) continue
    if (RAMPAS.some(rp => Math.hypot(jx - rp.p[0], jy - rp.p[1]) < 5) || caminos7.has(k2(jx, jy))) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    if (nombre === 'Eco de Ceniza Antiguo' && luzCerca(jx, jy, z, 10)) continue   // los Ecos, solo lejos de la luz
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
const cercaOjo = (x: number, y: number) => OJOS.some(o => Math.hypot(o.pos[0] - x, o.pos[1] - y) <= 9)
// Llanura de la Ceniza Gris dentro de la caja (40-41)
rejilla(25, 7, zn('llanura'), () => pick([['Escarabajo de Cristal', 0.45], ['Eco de Ceniza Antiguo', 0.3], ['Cuervo de los Riscos', 0.25]]), () => 2)
// Escoriales (40-43): escarabajos, cíclopes de carga y fundidores, corredores; contrabandistas en los campamentos
rejilla(25, 7, zn('escoriales'), () => pick([['Escarabajo de Cristal', 0.3], ['Ciclope de Carga', 0.3], ['Corredor del Hollin', 0.15], ['Contrabandista Fundidor', 0.1], ['Ciclope Fundidor', 0.15]]), () => 2)
for (const c of CAMPOS) { agregar('Contrabandista Fundidor', c.cx + 3, c.cy - 3, 7, 2, 2); agregar('Contrabandista Fundidor', c.cx - 4, c.cy + 3, 7, 2, 2); agregar('Contrabandista Fundidor', c.cx + 6, c.cy, 7, 2, 2); agregar('Corredor del Hollin', c.cx + 5, c.cy + 4, 7, 2, 2) }
// La Cicatriz (43-46): golems y elementales de brasa; elementales de destello junto a los Ojos
rejilla(25, 7, zn('cicatriz'), (x, y) => cercaOjo(x, y) ? 'Elemental de Destello' : pick([['Golem de Vidrio', 0.55], ['Elemental de Brasa', 0.45]]), () => 2)
for (const o of OJOS) agregar('Elemental de Destello', o.pos[0] + 3, o.pos[1] + 2, 7, 2, 2, (x, y) => zn('cicatriz')(x, y) || zn('cantera')(x, y))
// Hornos Muertos (44-47): guardias colmillo, ecos lejos de la luz, golems; en la meseta, guardias y golems
rejilla(25, 7, zn('hornos'), () => pick([['Guardia Colmillo', 0.45], ['Eco de Ceniza Antiguo', 0.3], ['Golem de Vidrio', 0.25]]), () => 2)
rejilla(26, 6, (x, y) => hornos.has(k2(x, y)), () => pick([['Guardia Colmillo', 0.5], ['Golem de Vidrio', 0.3], ['Eco de Ceniza Antiguo', 0.2]]), () => 2)
for (const [x, y] of CAUTIVOS) agregar('Guardia Colmillo', x + 3, y + 2, 7, 2, 2, zn('hornos'))
// Cantera del Sol Roto (47-50): guardias, cíclopes fundidores, golems, elementales de brasa; destello en su grupo de Ojos
rejilla(25, 7, zn('cantera'), (x, y) => cercaOjo(x, y) ? 'Elemental de Destello' : pick([['Guardia Colmillo', 0.3], ['Ciclope Fundidor', 0.3], ['Golem de Vidrio', 0.2], ['Elemental de Brasa', 0.2]]), () => 2)
rejilla(26, 6, (x, y) => riscos.has(k2(x, y)) && Math.hypot(x - MIRADOR[0], y - MIRADOR[1]) > 6, () => pick([['Ciclope Fundidor', 0.5], ['Elemental de Brasa', 0.5]]), () => 2)
// Camino del Faro Caído (tránsito, 38-41): ≈ 60 monstruos en ≈ 30 spawns a 6-20 casillas del camino, nunca junto a la Posta
{
  const ruta = catmull(CAMINO_FARO, 0.25)
  let puestos = 0
  for (let i = 0; i < ruta.length && puestos < 32; i += Math.floor(ruta.length / 40)) {
    const [px, py] = ruta[i]
    if (py < 2240 || Math.hypot(px - HITOS.posta[0], py - HITOS.posta[1]) < 18 || Math.hypot(px - HITOS.mojones[0], py - HITOS.mojones[1]) < 10) continue
    const lado = (i / Math.floor(ruta.length / 40)) % 2 === 0 ? 1 : -1
    const cx = Math.round(px + lado * (8 + Math.random() * 10)), cy = Math.round(py + (Math.random() - 0.5) * 6)
    const tramo = (py - 2200) / 450
    const nombre = tramo > 0.75 ? pick([['Escarabajo de Cristal', 0.5], ['Eco de Ceniza Antiguo', 0.25], ['Cuervo de los Riscos', 0.25]]) : pick([['Cuervo de los Riscos', 0.5], ['Eco de Ceniza Antiguo', 0.5]])
    try { agregar(nombre, cx, cy, 7, 3, 2, () => true, true); puestos++ } catch { /* sin sitio a ese lado */ }
  }
  suma('spawns_transito', puestos)
}
// Venas de Vidrio: densidad por piso 4 · 5,5 · 6,5 · 6,5 · ≤ 12 en la sala (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Escarabajo de Cristal', 'Arana de Cristal', 'Escarabajo de Cristal'], 9: ['Arana de Cristal', 'Golem de Vidrio', 'Arana de Cristal'], 10: ['Gusano de Fulgurita', 'Golem de Vidrio', 'Gusano de Fulgurita'], 11: ['Gusano de Fulgurita', 'Eco de Ceniza Antiguo', 'Golem de Vidrio'], 12: ['Eco de Ceniza Antiguo', 'Elemental de Brasa', 'Eco de Ceniza Antiguo'] }
const DENS: Record<number, number> = { 8: 4, 9: 5.5, 10: 6.5, 11: 6.5, 12: 3 }
for (const z of CZ) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre === 'El Barracón') return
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
  const fuera = s.c[2] === 7 && !dentroR(CAJA, s.c[0], s.c[1])
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="${s.c[2]}" radius="${s.radio}">`)
  const usados = new Set<string>()
  for (let i = 0; i < s.n; i++) {
    let puesto = false
    for (let intento = 0; intento < 80 && !puesto; intento++) {
      const dx = Math.floor(Math.random() * (2 * s.radio + 1)) - s.radio, dy = Math.floor(Math.random() * (2 * s.radio + 1)) - s.radio
      if (usados.has(k2(dx, dy)) || !pisableLibre(s.c[0] + dx, s.c[1] + dy, s.c[2], fuera) || !pasos.has(k3(s.c[0] + dx, s.c[1] + dy, s.c[2]))) continue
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

// ══ 8. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════════
const fallos: string[] = []
const debe = (nombre: string, p: P, ady = false) => { if (pasosA(p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
const cerca2 = (p: P) => { let m = 1e9; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) m = Math.min(m, pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9); return m }
for (const [n, p] of Object.entries(NPC)) if (cerca2(p) >= 1e9) fallos.push(`NPC ${n}: no se llega a 2 casillas (${p})`)
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('portal de la Fundición', PORTAL_FUNDICION); debe('Portal 1 (cerca)', PORTAL1, true)
debe('poste del muelle', POSTE_MUELLE, true); debe('llegada al muelle', LLEGADA_MUELLE); debe('poste de Salmuera', POSTE_SALMUERA, true); debe('llegada a Salmuera', LLEGADA_SALMUERA)
debe('Zafra', ZAFRA); debe('Abuelo Cascajo', CASCAJO); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de las Venas', [BOCA[0], BOCA[1] + 1, 7]); debe('mirador', MIRADOR)
for (const o of OJOS) debe(`Ojo de Sol ${o.pos}`, o.pos, true)
for (const c of CUENCOS) debe(`cuenco ${c.zona}`, [c.c[0], c.c[1], 7], true)
for (const p of HOLLIN) debe('hollín', p, true)
for (const rp of RAMPAS) debe(`${rp.nombre} (arriba)`, rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6])
for (const z of CZ) for (const s of CUEVA[z].salas) debe(`venas z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === LAGO_FRIO ? 8 : s.c === GOTA ? 5 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
// la regla «sinAtajo» de rellenar_terreno.mts: desde Juncobruma, sin pasar al oeste de x 1236 (la Ciénaga Honda y El Espinazo
// cierran las Marismas por el sur), no se llega a la Cicatriz; y Hollín Alto queda más lejos del templo que Salmuera (Z7)
const sinCosta = bfs([1400, 1971, 7], new Set(), (x) => x >= 1236)
if (sinCosta.has(k3(1100, 2730, 7)) || [...sinCosta.keys()].some(k => { const [x, y, z] = k.split(',').map(Number); return z === 7 && y >= 2480 })) fallos.push('desde las Marismas se llega al sur sin pasar por la Costa: hay un atajo')
if (pasosA([1060, 2729, 7], true) <= pasosA([1016, 1994, 7], true)) fallos.push('Hollín Alto queda más cerca del templo que Salmuera')
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Escarabajo de Cristal': 12, 'Ciclope de Carga': 12, 'Corredor del Hollin': 8, 'Elemental de Destello': 8, 'Arana de Cristal': 10,
  'Guardia Colmillo': 10, 'Eco de Ceniza Antiguo': 8, 'Contrabandista Fundidor': 10, 'Ciclope Fundidor': 6, 'Elemental de Brasa': 6, 'Golem de Vidrio': 6 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
let sueltas6 = 0
for (const k of plano6.keys()) { const [x, y] = de(k); if (transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const medidas = {
  salida_costa: pasosA([930, 2203, 7], true), posta: pasosA([HITOS.posta[0], HITOS.posta[1], 7], true), cruce: pasosA([HITOS.cruce[0], HITOS.cruce[1], 7], true),
  tres_mojones: pasosA([HITOS.mojones[0], HITOS.mojones[1], 7], true), puerta_cicatriz: pasosA([1030, 2652, 7], true),
  hollin_puerta: pasosA([1060, 2729, 7], true), posada: cerca2(NPC.Orsa), tablon: pasosA(TABLON, true),
  escoriales: pasosA([1060, 2840, 7], true), cicatriz: pasosA([1230, 2760, 7], true), boca_venas: pasosA([BOCA[0], BOCA[1] + 1, 7]),
  venas_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), venas_z10: pasosA([CUEVA[10].salas[0].c[0], CUEVA[10].salas[0].c[1], 10], true),
  venas_z11: pasosA([LAGO_FRIO[0], LAGO_FRIO[1] + 8, 11], true), venas_z12: pasosA([GOTA[0], GOTA[1] + 5, 12], true),
  hornos: pasosA([1330, 2770, 7], true), cantera: pasosA([1300, 2840, 7], true), fundicion: pasosA(PORTAL_FUNDICION), cascajo: pasosA(CASCAJO), muelle: pasosA(LLEGADA_MUELLE),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`muelle en y ${yMar}; poste de Salmuera ${POSTE_SALMUERA} → ${LLEGADA_SALMUERA}; rampas ${RAMPAS.map(r => r.p.join(',')).join(' · ')}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [CICATRIZ]: Cicatriz de Vidrio, region 40-50 al sur de la Costa (tools/map-editor/scripts/construir_cicatriz.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-CICATRIZ-${f}`))
  console.log(`respaldo: ${resp}/${marca}-CICATRIZ-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('ha-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'ha-posada', nombre: 'Hollín Alto: posada El Martillo Tibio (Orsa)', tipo: 'posada', semillas: [pt([1071, 2714])], npc: [{ nombre: 'Orsa', pos: pt(NPC.Orsa) }], libres: [{ nombre: 'hogar de Hollín Alto', pos: pt(HOGAR) }] },
  { id: 'ha-botica', nombre: 'Hollín Alto: botica (Pelayo)', tipo: 'tienda', semillas: [pt([1129, 2724])], npc: [{ nombre: 'Pelayo', pos: pt(NPC.Pelayo) }] },
  { id: 'ha-vidrio', nombre: 'Hollín Alto: Taller del Vidrio (Quiteria)', tipo: 'tienda', semillas: [pt([1106, 2724])], npc: [{ nombre: 'Quiteria', pos: pt(NPC.Quiteria) }] },
)
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  hollin: [PUEBLO.x0, PUEBLO.y0, PUEBLO.x1, PUEBLO.y1, 7], venas_z11: [LAGO_FRIO[0] - 12, LAGO_FRIO[1] - 12, LAGO_FRIO[0] + 12, LAGO_FRIO[1] + 12, 11],
  cantera: [1270, 2800, 1400, 2930, 7], mirador: [MIRADOR[0] - 4, MIRADOR[1] - 4, MIRADOR[0] + 4, MIRADOR[1] + 4, 6],
  marca_posta: [HITOS.posta[0] - 12, HITOS.posta[1] - 8, HITOS.posta[0] + 8, HITOS.posta[1] + 8, 7], marca_cruce: [HITOS.cruce[0] - 6, HITOS.cruce[1] - 6, HITOS.cruce[0] + 6, HITOS.cruce[1] + 6, 7],
  marca_mojones: [HITOS.mojones[0] - 6, HITOS.mojones[1] - 6, HITOS.mojones[0] + 6, HITOS.mojones[1] + 6, 7], marca_puerta: [HITOS.puerta[0] - 6, HITOS.puerta[1] - 2, HITOS.puerta[0] + 6, HITOS.puerta[1] + 8, 7],
  marca_plaza: [H.plaza.x0, H.plaza.y0, H.plaza.x1, H.plaza.y1, 7], hornos: [1290, 2745, 1400, 2800, 7],
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 9, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
construccion.cicatriz = {
  caja: CAJA, caja_ampliada: CAJA_AMPLIADA, hollin: H, npc: NPC, hogar: HOGAR, tablon: TABLON, hoguera: HOGUERA_PLAZA, portal1: PORTAL1, rampas: RAMPAS, campos: CAMPOS,
  portal_fundicion: PORTAL_FUNDICION, sol_roto: SOL_ROTO, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, ojos: OJOS, cuencos: CUENCOS,
  cascajo: CASCAJO, zafra: ZAFRA, mirador: MIRADOR, muelle: { x: MUELLE_X, y: yMar, poste: POSTE_MUELLE, llegada: LLEGADA_MUELLE }, poste_salmuera: POSTE_SALMUERA, llegada_salmuera: LLEGADA_SALMUERA,
  chimeneas: CHIMENEAS, hollin_senuelos: HOLLIN, nodos: NODOS, areas: AREAS, zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_cicatriz.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de la Cicatriz de Vidrio (maps/vigilia/construccion.json, sección «cicatriz») para los scripts del servidor.\n` +
  `CicatrizPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal1 = ${lua(PORTAL1)}, portal_fundicion = ${lua(PORTAL_FUNDICION)}, salida_fundicion = ${lua([PORTAL_FUNDICION[0], PORTAL_FUNDICION[1] - 3, 7])},\n` +
  `\tzafra = ${lua(ZAFRA)}, cascajo = ${lua(CASCAJO)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tposte_muelle = ${lua(POSTE_MUELLE)}, llegada_muelle = ${lua(LLEGADA_MUELLE)}, poste_salmuera = ${lua(POSTE_SALMUERA)}, llegada_salmuera = ${lua(LLEGADA_SALMUERA)},\n` +
  `\tojos = ${lua(OJOS.map(o => [o.pos[0], o.pos[1], o.pos[2], o.zona]))}, cuencos = ${lua(CUENCOS.map(c => [c.c[0], c.c[1], 7]))}, chimeneas = ${lua(CHIMENEAS)}, hollin = ${lua(HOLLIN)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(CicatrizPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
