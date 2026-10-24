// COSTA DE LAS CAMPANAS: región 4 (nivel 30-40), la caja vacía que dejó el atlas al oeste de las Marismas (x 830-1024,
// y 1936-2200; maps/atlas/isla.json). Plano v1 APROBADO el 23-oct (vault OT-MMO/mapas/costa-campanas/plano.md, con la
// regla del 24-oct: todas sus coordenadas se leen con dx −200, dy +450). Modelo: construir_cenagal.mts.
// Se aplica UNA vez sobre el mapa que ya trae [CENAGAL] (marca «[COSTA]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_costa.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// --salida: escribe vigilia.otbm, vigilia-*.xml, vigilia-interiores.json y construccion.json en esa carpeta (para probar
// sin tocar maps/vigilia). Sin --salida escribe en la carpeta del mapa con respaldo en tools/map-editor/data/respaldos.
// Siempre (salvo --seco) regenera server/scripts/costa/plano.lua (puntos, nodos y áreas que usan los scripts).
//
// Qué hace (piso 7 salvo lo dicho):
//   1. La caja: mar de la Bahía al norte con la cala de Salmuera, un brazo de mar al oeste (la Playa de los Naufragios
//      mira al océano) que se abre al sur en la Ensenada de la Campana (farallones, la Escollera y el farallón del
//      Bastión). Dos mesetas en el piso 6 (montaña debajo): la Cornisa de las Gaviotas (noroeste, con la Atalaya Rota
//      que sube al piso 5) y los Altos del Raque (centro). Rampas solo hacia el norte y el este (las que ya se probaron en
//      Canary: 1956/1957 y 1950/1951). Suelo y vegetación con la paleta propia «campanas_*» (paleta_biomas.mts).
//   2. Salmuera: cala con muelle (Nuño, barco de la Liga), lonja con atril y hoguera, posada La Campana Rota (zona
//      protegida, hogar n.º 6), campanario de Jacinta (mirador en el piso 6), Casa de las Cartas, Remedios, varadero de
//      Tadeo, caseta del salinero, casitas; empedrado propio, farolas.
//   3. Senda del Salinero (3 de ancho) desde la pasarela oeste de Juncobruma hasta la puerta este, con carteles y la Cruz
//      de los Ahogados en la Lengua de Sal. Puente de los Raqueros: camino costero largo sobre el mar, de la punta sur
//      del Brezal a la Playa, con un tramo roto (actionid 45322) que solo deja pasar a quien hizo «El Puente de los
//      Raqueros» (S15, costa/costa.lua). Poste del barco de Nuño en Vigilia (actionid 45321).
//   4. Gruta de los Náufragos (pisos 8-11): salas y túneles de 3, dos bajadas entre cada par de pisos, el Campamento
//      (piso 9), la Bolsa de Aire (piso 11), boca en la Playa al pie de los Altos y cuerda de solo subida a las Rocas.
//   5. Nodos de misiones, zonas 70-79, spawns (vigilia-monster.xml) y comprobaciones (BFS 3D desde el templo).
// El Bastión del Campanario Hundido NO va aquí: es una plantilla instanciada (construir_bastion.mts).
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
const PLANO_LUA = path.join(RAIZ, 'server/scripts/costa/plano.lua')
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let semilla = 20261024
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
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL]'))) { console.error(`${MAPA} no tiene [CENAGAL]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[COSTA]'))) { console.error(`${MAPA} ya tiene la Costa de las Campanas. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Costa de las Campanas')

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
const brochaZ = new Map<string, string>()   // brocha de suelo que puso este script (k3)
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }); brochaZ.set(k3(x, y, z), n) }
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

// ══ 0. Puntos y geometría (vault: plano.md §1-§4, coordenadas ya desplazadas dx −200, dy +450) ═══════════════════════
const TEMPLO: P = [1512, 1397, 7]
const CAJA = rect(830, 1936, 1024, 2200)
// costa: la Bahía al norte (con la cala de Salmuera), el brazo de mar del oeste y la Ensenada de la Campana al sur
const costaN = (x: number) => {
  const base = 1947 + Math.round(ruido(x, 0, 9, 1) * 5)
  return x >= 970 && x <= 1012 ? Math.max(base, 1959 - Math.round(7 * ((x - 991) / 21) ** 2)) : base
}
const costaO = (y: number) => 845 + Math.round(ruido(0, y, 11, 2) * 6)
const BAHIA_SUR: [number, number][] = [[826, 2124], [858, 2128], [892, 2132], [912, 2140], [921, 2158], [919, 2180], [906, 2195], [862, 2196], [826, 2196]]
const enBahiaSur = (x: number, y: number) => enPoli(BAHIA_SUR, x + (ruido(x, y, 6, 3) - 0.5) * 6, y + (ruido(x, y, 6, 4) - 0.5) * 6)
const FARALLONES: { c: [number, number]; r: number }[] = [{ c: [846, 2150], r: 2.4 }, { c: [866, 2186], r: 2 }, { c: [898, 2186], r: 1.6 }, { c: [852, 2176], r: 1.4 }]
const BASTION = { c: [872, 2163] as [number, number], r: 4.3 }
const ESCOLLERA = { y0: 2162, y1: 2164, x0: 877, x1: 926 }
const PORTAL_BASTION: P = [870, 2163, 7]
// mesetas (piso 6, montaña en el 7)
const CORNISA: [number, number][] = [[838, 1938], [960, 1938], [960, 1962], [957, 1984], [960, 2003], [925, 2004], [886, 2003], [852, 2002], [838, 1990]]
const ALTOS: [number, number][] = [[905, 2014], [956, 2012], [960, 2066], [985, 2072], [1019, 2074], [1019, 2110], [960, 2116], [930, 2118], [906, 2098], [904, 2050]]
const enMeseta = (poly: [number, number][], x: number, y: number) => enPoli(poly, x + (ruido(x, y, 9, 7) - 0.5) * 12 + (ruido(x, y, 3, 17) - 0.5) * 3, y + (ruido(x, y, 9, 8) - 0.5) * 12 + (ruido(x, y, 3, 18) - 0.5) * 3)
const ATALAYA = rect(880, 1966, 886, 1972), PUERTA_ATALAYA: [number, number] = [883, 1972], RAMPA_ATALAYA: [number, number] = [882, 1969]
const PUEBLO = rect(964, 1957, 1017, 2004)
// rampas (piso 7 → 6): norte = 1956 en (x,y) y 1957 en (x,y+1), llega a (x,y-1,6); este = 1950 en (x,y) y 1951 en (x-1,y), llega a (x+1,y,6)
const RAMPAS: { nombre: string; tipo: 'norte' | 'este'; p: [number, number] }[] = [
  { nombre: 'subida oeste de la Cornisa', tipo: 'norte', p: [878, 2005] }, { nombre: 'subida este de la Cornisa', tipo: 'norte', p: [940, 2006] },
  { nombre: 'subida de la Playa a los Altos', tipo: 'este', p: [904, 2046] }, { nombre: 'subida de las Rocas a los Altos', tipo: 'norte', p: [985, 2112] },
  { nombre: 'subida sur de la Playa a los Altos', tipo: 'este', p: [906, 2086] },
]
// Salmuera
const S = {
  calleMuelle: rect(988, 1958, 990, 2004), calleMayor: rect(966, 1993, 1017, 1995), calleCala: rect(966, 1975, 987, 1977), calleCartas: rect(978, 1975, 979, 1995),
  lonja: rect(991, 1980, 999, 1988), calleja: rect(996, 1970, 998, 1979), muelle: rect(988, 1948, 990, 1957),
  posada: rect(968, 1963, 980, 1974), puertaPosada: [974, 1974] as [number, number],
  cartas: rect(968, 1979, 977, 1990), puertaCartas: [977, 1985] as [number, number],
  remedios: rect(980, 1979, 987, 1990), puertaRemedios: [987, 1985] as [number, number],
  campanario: rect(994, 1963, 1000, 1969), puertaCampanario: [997, 1969] as [number, number], rampaCampanario: [995, 1966] as [number, number],
  tadeo: rect(1000, 1979, 1009, 1990), puertaTadeo: [1000, 1985] as [number, number],
  caseta: rect(985, 2005, 993, 2011), puertaCaseta: [989, 2005] as [number, number],
  casitas: [[rect(968, 1996, 976, 2002), [972, 1996]], [rect(993, 1996, 1001, 2002), [997, 1996]], [rect(1004, 1996, 1012, 2002), [1008, 1996]]] as [R, [number, number]][],
}
const HOGUERA_LONJA: [number, number] = [993, 1987]
const TABLON: P = [995, 1981, 7]
const HOGAR: P = [977, 1971, 7]
const NPC: Record<string, P> = {
  Celia: [971, 1966, 7], Baltasar: [989, 2008, 7], Nuno: [989, 1950, 7], Jacinta: [998, 1966, 6], Amaro: [972, 1984, 7], Tadeo: [1005, 1984, 7], Remedios: [983, 1984, 7],
}
// caminos (tierra, 3 de ancho); los últimos tramos a las cazas van sin camino (R4)
const SENDA: [number, number][] = [[1337, 2002], [1300, 1992], [1250, 1996], [1200, 2000], [1150, 1997], [1100, 1994], [1060, 1995], [1041, 1995], [1018, 1994]]
const CAMINOS: { nombre: string; pts: [number, number][]; radio: number; z: number }[] = [
  { nombre: 'Camino de la Playa', pts: [[966, 1994], [958, 2002], [945, 2008], [920, 2008], [890, 2008], [862, 2009]], radio: 1.1, z: 7 },
  { nombre: 'Camino de las Salinas', pts: [[989, 2012], [990, 2030], [994, 2050], [990, 2066]], radio: 1.0, z: 7 },
  { nombre: 'Senda de los Altos', pts: [[905, 2046], [925, 2050], [950, 2060], [970, 2085], [985, 2104]], radio: 1.0, z: 6 },
  { nombre: 'Senda de la Cornisa', pts: [[878, 2003], [880, 1990], [883, 1975], [905, 1980], [940, 2003]], radio: 1.0, z: 6 },
  { nombre: 'Camino de las Rocas', pts: [[985, 2114], [960, 2128], [935, 2150], [927, 2163]], radio: 1.0, z: 7 },
]
// Puente de los Raqueros: camino costero sobre el mar desde la punta sur del Brezal (busca la tierra al norte) a la Playa
const PUENTE_X = [836, 837, 838], PUENTE_GIRO_Y = 2007, PUENTE_ROTO_Y = 1998
const DESCANSOS_PUENTE = [1760, 1850, 1930]
// Playa de los Naufragios
const CAMPO_RAQUEROS = [{ cx: 875, cy: 2036, r: 5 }, { cx: 886, cy: 2074, r: 5 }]
const ALMACEN = rect(874, 2112, 886, 2120), PUERTA_ALMACEN: [number, number] = [886, 2116]
const SILVESTRE: P = [880, 2116, 7]
const CEMENTERIO = { x0: 850, x1: 872, y0: 2044, y1: 2108 }
const GAVIOTA_PARDA: [number, number] = [858, 2078]
const VIEJA_PINZA: P = [862, 2092, 7]
const BOCA: [number, number] = [899, 2097]                   // grieta al pie de los Altos (agujero 385 y escala abajo)
const SALIDA_CUERDA: P = [950, 2141, 7]
const CAMPANAS_BOYA: [number, number][] = [[922, 2137], [926, 2186], [964, 2190]]
// Gruta de los Náufragos (pisos 8-11)
type Sala = { nombre: string; c: [number, number]; r: number }
const CUEVA: Record<number, { salas: Sala[]; tuneles: [number, number][][] }> = {
  8: {
    salas: [{ nombre: 'bajada de la boca', c: [901, 2094], r: 4 }, { nombre: 'canal de marea', c: [922, 2082], r: 6 }, { nombre: 'sala de los cangrejos', c: [945, 2064], r: 6.5 },
      { nombre: 'rompiente', c: [930, 2040], r: 6 }, { nombre: 'charca de los murciélagos', c: [968, 2046], r: 6 }, { nombre: 'sala de los percebes', c: [990, 2084], r: 6 },
      { nombre: 'callejón del náufrago', c: [910, 2058], r: 4 }],
    tuneles: [[[901, 2094], [911, 2088], [922, 2082]], [[922, 2082], [934, 2073], [945, 2064]], [[945, 2064], [938, 2052], [930, 2040]], [[945, 2064], [958, 2054], [968, 2046]],
      [[945, 2064], [968, 2074], [990, 2084]], [[930, 2040], [918, 2050], [910, 2058]], [[968, 2046], [982, 2066], [990, 2084]]],
  },
  9: {
    salas: [{ nombre: 'El Campamento', c: [950, 2064], r: 7.6 }, { nombre: 'galería de los cabos', c: [928, 2084], r: 5.5 }, { nombre: 'despensa', c: [972, 2044], r: 5.5 },
      { nombre: 'sala de los gusanos', c: [988, 2080], r: 6 }, { nombre: 'pozo de la boca', c: [930, 2042], r: 5.5 }, { nombre: 'callejón de las cartas', c: [912, 2066], r: 4 }],
    tuneles: [[[950, 2064], [939, 2074], [928, 2084]], [[950, 2064], [962, 2052], [972, 2044]], [[950, 2064], [970, 2072], [988, 2080]], [[950, 2064], [940, 2052], [930, 2042]],
      [[928, 2084], [918, 2074], [912, 2066]], [[972, 2044], [984, 2062], [988, 2080]]],
  },
  10: {
    salas: [{ nombre: 'Las Hamacas', c: [960, 2072], r: 7 }, { nombre: 'galería norte', c: [945, 2048], r: 5.5 }, { nombre: 'galería sur', c: [940, 2092], r: 5.5 },
      { nombre: 'cámara del contramaestre', c: [985, 2056], r: 5 }, { nombre: 'pozo de la cuerda', c: [952, 2112], r: 3.5 }, { nombre: 'callejón de las velas', c: [990, 2090], r: 4 }],
    tuneles: [[[960, 2072], [952, 2060], [945, 2048]], [[960, 2072], [950, 2082], [940, 2092]], [[960, 2072], [972, 2064], [985, 2056]], [[940, 2092], [946, 2102], [952, 2112]],
      [[960, 2072], [976, 2082], [990, 2090]], [[945, 2048], [964, 2050], [985, 2056]]],
  },
  11: {
    salas: [{ nombre: 'La Bolsa de Aire', c: [958, 2070], r: 10.5 }, { nombre: 'boca de la bolsa', c: [944, 2050], r: 3.5 }, { nombre: 'repisa sur', c: [948, 2090], r: 3.5 }],
    tuneles: [[[958, 2070], [950, 2060], [944, 2050]], [[958, 2070], [952, 2080], [948, 2090]]],
  },
}
const ENLACES: P[] = [[930, 2044, 8], [989, 2084, 8], [955, 2068, 9], [970, 2048, 9], [945, 2050, 10], [946, 2092, 10]]   // 485 en (x,y,z) → (x,y-1,z+1); 1954 en z+1 vuelve a (x,y+1,z)
const CUERDA: P = [952, 2114, 10]
const POZA_GRIS = CUEVA[11].salas[0].c

// ══ 1. La caja: tierra, agua, mesetas ═════════════════════════════════════════════════════════════════════════════
for (const [x, y] of celdas(CAJA)) if (T(x, y, 7) || T(x, y, 6) || T(x, y, 8)) throw new Error(`(${x},${y}) ya tiene casilla: la caja no está vacía`)
const tierra = new Set<string>(), mar = new Set<string>()
for (const [x, y] of celdas(CAJA)) {
  const agua = y < costaN(x) || x < costaO(y) && y < 2140 || enBahiaSur(x, y)
  const faro = FARALLONES.some(f => Math.hypot(x - f.c[0], y - f.c[1]) <= f.r) || Math.hypot(x - BASTION.c[0], y - BASTION.c[1]) <= BASTION.r
  const escollera = y >= ESCOLLERA.y0 && y <= ESCOLLERA.y1 && x >= ESCOLLERA.x0 && x <= ESCOLLERA.x1
  if (agua && !faro && !escollera) mar.add(k2(x, y)); else tierra.add(k2(x, y))
}
// el Puente de los Raqueros entra en la caja por el brazo de mar (x 836-838) y gira a la Playa en y 2006-2008
const cornisa = new Set<string>(), altos = new Set<string>()
for (const k of tierra) { const [x, y] = de(k); if (enMeseta(CORNISA, x, y)) cornisa.add(k); else if (enMeseta(ALTOS, x, y)) altos.add(k) }
for (const k of [...cornisa, ...altos]) { const [x, y] = de(k); if (dentroR(PUEBLO, x, y, 1)) { cornisa.delete(k); altos.delete(k) } }
// el valle del Camino de la Playa (y 2005-2011) separa las dos mesetas
for (const k of [...cornisa]) { const [, y] = de(k); if (y >= 2004) cornisa.delete(k) }
for (const k of [...altos]) { const [, y] = de(k); if (y <= 2011) altos.delete(k) }
const meseta = (k: string) => cornisa.has(k) || altos.has(k)
const zonaDe = (x: number, y: number) => {
  const k = k2(x, y)
  if (dentroR(PUEBLO, x, y)) return 'pueblo'
  if (cornisa.has(k)) return 'cornisa'
  if (altos.has(k)) return 'altos'
  if (x >= 958 && y >= 2004 && y <= 2072) return 'salinas'
  if ((x >= 906 && y >= 2112) || y >= 2124) return 'rocas'
  if (x < 906 && y >= 2004) return 'playa'
  if (y <= 2012) return 'playa'
  return 'rocas'
}
const zona = new Map<string, string>()
for (const k of tierra) zona.set(k, zonaDe(...de(k)))
const BIOMA: Record<string, string> = { pueblo: 'campanas_pueblo', cornisa: 'campanas_cornisa', altos: 'campanas_altos', salinas: 'campanas_salinas', rocas: 'campanas_rocas', playa: 'campanas_playa' }
// costura con el relleno del atlas (hierba de la costa al este y al sur de la caja): la paleta «costa» entra en lenguas
const costura = (x: number, y: number) => !dentroR(PUEBLO, x, y, 2) && ((y > 2004 && x >= 1004 + ruido(x, y, 8, 21) * 22) || y >= 2184 + ruido(x, y, 8, 22) * 18)
const distMar = (x: number, y: number) => { for (let r = 1; r <= 3; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (mar.has(k2(x + dx, y + dy)) || (!dentroR(CAJA, x + dx, y + dy) && brochaDe(x + dx, y + dy) === 'sea')) return r; return 99 }
// lo que no se inunda: caminos, edificios, campamentos, bocas
const caminos7 = new Set<string>(), caminos6 = new Set<string>()
for (const c of CAMINOS) for (const k of franja(c.pts, c.radio)) (c.z === 6 ? caminos6 : caminos7).add(k)
const calles = new Set<string>()
for (const r of [S.calleMuelle, S.calleMayor, S.calleCala, S.calleCartas, S.lonja, S.calleja]) for (const [x, y] of celdas(r)) calles.add(k2(x, y))
const edificios: R[] = [S.posada, S.cartas, S.remedios, S.campanario, S.tadeo, S.caseta, ...S.casitas.map(c => c[0])]
const seco = new Set<string>([...caminos7, ...calles])
const secoR = (cx: number, cy: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (Math.hypot(dx, dy) <= r + 0.3) seco.add(k2(cx + dx, cy + dy)) }
for (const r of edificios) for (const [x, y] of celdas(rect(r.x0 - 1, r.y0 - 1, r.x1 + 1, r.y1 + 1))) seco.add(k2(x, y))
for (const c of CAMPO_RAQUEROS) secoR(c.cx, c.cy, c.r + 1)
for (const [x, y] of celdas(rect(ALMACEN.x0 - 1, ALMACEN.y0 - 1, ALMACEN.x1 + 2, ALMACEN.y1 + 1))) seco.add(k2(x, y))
secoR(BOCA[0], BOCA[1], 2); secoR(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 2)
for (const [x, y] of CAMPANAS_BOYA) secoR(x, y, 1)
for (const rp of RAMPAS) secoR(rp.p[0], rp.p[1], 2)

const plano7 = new Map<string, string>(), plano6 = new Map<string, string>()
const AGUA = new Set(['sea', 'shallow water'])
for (const k of tierra) {
  const [x, y] = de(k), z = zona.get(k)!
  if (meseta(k)) { plano7.set(k, 'mountain'); continue }
  const pozos = !seco.has(k) && (z === 'salinas' || z === 'rocas') && distMar(x, y) > 1
  let s = sueloBioma(costura(x, y) ? 'costa' : BIOMA[z], x, y, { agua: distMar(x, y), pozos, libre: true })
  if (AGUA.has(s) && seco.has(k)) s = BIOMA[z] === 'campanas_salinas' ? 'salt floor' : 'rocky ground'
  plano7.set(k, s)
}
for (const k of mar) plano7.set(k, 'sea')
// la cima de las mesetas (piso 6): todo menos el anillo de borde (la montaña del 7 se ve como acantilado)
for (const k of [...cornisa, ...altos]) {
  const [x, y] = de(k)
  if (!N8.every(([dx, dy]) => meseta(k2(x + dx, y + dy)))) continue
  plano6.set(k, sueloBioma(cornisa.has(k) ? 'campanas_cornisa' : 'campanas_altos', x, y, { agua: 99, pozos: false, libre: true }))
}
// caminos
for (const k of caminos7) if (plano7.has(k) && !meseta(k) && !mar.has(k)) plano7.set(k, 'dirt')
for (const k of caminos6) if (plano6.has(k)) plano6.set(k, 'dirt mountain ground')
for (const k of calles) if (plano7.has(k)) plano7.set(k, 'cobblestone')
// conectividad del piso 7 fuera de las mesetas: los trozos sueltos se unen con tablas o se inundan (como Cenagal)
const pisaP = (k: string) => plano7.has(k) && !AGUA.has(plano7.get(k)!) && plano7.get(k) !== 'mountain'
const ORIGEN7 = k2(1016, 1994)
for (let vuelta = 0; vuelta < 40; vuelta++) {
  const alcance = new Set<string>([ORIGEN7]); const cola = [ORIGEN7]
  while (cola.length) { const [x, y] = de(cola.pop()!); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!alcance.has(v) && pisaP(v)) { alcance.add(v); cola.push(v) } } }
  const visto = new Set<string>(); let cambio = false
  for (const k0 of [...plano7.keys()].filter(k => pisaP(k) && !alcance.has(k)).sort()) {
    if (visto.has(k0)) continue
    const comp = [k0]; visto.add(k0)
    for (let i = 0; i < comp.length; i++) { const [x, y] = de(comp[i]); for (const [dx, dy] of N4) { const v = k2(x + dx, y + dy); if (!visto.has(v) && pisaP(v) && !alcance.has(v)) { visto.add(v); comp.push(v) } } }
    if (comp.length < 30) { for (const c of comp) plano7.set(c, distMar(...de(c)) <= 1 ? 'sea' : 'mountain'); cambio = true; continue }
    // si no: pasarela de tablas en línea recta a lo alcanzado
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
    while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); const k = k2(x, y); if (plano7.has(k) && !pisaP(k)) { plano7.set(k, AGUA.has(plano7.get(k)!) ? 'wooden floor' : 'dirt mountain ground'); suma('pasos_abiertos') } }
    cambio = true
  }
  if (!cambio) break
}
for (const [k, s] of plano7) { const [x, y] = de(k); suelo(x, y, 7, s) }
for (const [k, s] of plano6) { const [x, y] = de(k); suelo(x, y, 6, s) }
for (const [x, y] of celdas(S.muelle)) { suelo(x, y, 7, 'wooden floor'); mar.delete(k2(x, y)); plano7.set(k2(x, y), 'puente') }
suma('casillas_z7', plano7.size); suma('cima_z6', plano6.size)
// la orilla de fuera de la caja se recalcula contra el mar nuevo
for (let y = CAJA.y0 - 1; y <= CAJA.y1 + 1; y++) for (const x of [CAJA.x0 - 1, CAJA.x0 - 2, CAJA.x1 + 1, CAJA.x1 + 2]) if (T(x, y, 7)) tocadas.push({ x, y, z: 7 })
for (let x = CAJA.x0 - 2; x <= CAJA.x1 + 2; x++) for (const y of [CAJA.y0 - 1, CAJA.y0 - 2, CAJA.y1 + 1, CAJA.y1 + 2]) if (T(x, y, 7)) tocadas.push({ x, y, z: 7 })

// ══ 2. Senda del Salinero y Puente de los Raqueros (fuera de la caja, solo sobre relleno) ═══════════════════════════
const esBorde = (id: number) => reg.borderItemIds.has(id)
const relleno = (x: number, y: number, mar_ = false) => {
  const t = T(x, y, 7); if (!t) return mar_
  if (t.houseId || (t.zones?.length)) return false
  const b = brochaDe(x, y)
  if (mar_) return b === 'sea' && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id))
  return !!b && ['grass', 'grass (dried)', 'dirt', 'salt floor', 'white gravel', 'muddy sand', 'sand', 'grass (dark)', 'shallow water', 'rocky ground'].includes(b)
}
const limpiar = (x: number, y: number, z = 7) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id)) }
const senda = franja(SENDA, 1.2)
for (const k of senda) {
  const [x, y] = de(k)
  if (dentroR(CAJA, x, y)) { if (plano7.has(k) && pisaP(k)) suelo(x, y, 7, 'dirt'); continue }
  if (!relleno(x, y)) continue
  suelo(x, y, 7, 'dirt'); limpiar(x, y); suma('senda_salinero')
}
// Puente: busca hacia el norte la primera tierra pisable del Brezal
let yNorte = CAJA.y0 - 1
const firme = (x: number, y: number) => { const t = T(x, y, 7); const b = brochaDe(x, y); return !!t && !!b && b !== 'sea' && b !== 'shallow water' && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass) }
while (yNorte > 1600 && !PUENTE_X.every(x => firme(x, yNorte) && firme(x, yNorte - 1) && firme(x, yNorte - 2))) yNorte--
if (yNorte <= 1600) throw new Error('el Puente de los Raqueros no encuentra la tierra del Brezal')
const tierraBrezal = PUENTE_X.filter(x => { const t = T(x, yNorte, 7); return t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass) })
if (!tierraBrezal.length) throw new Error(`el Puente llega a (${PUENTE_X[1]},${yNorte}) y no es pisable: ${brochaDe(PUENTE_X[1], yNorte)}`)
const puente = new Set<string>()
for (let y = yNorte + 1; y <= PUENTE_GIRO_Y + 1; y++) for (const x of PUENTE_X) {
  if (dentroR(CAJA, x, y) ? !mar.has(k2(x, y)) : !relleno(x, y, true)) {
    // un islote suelto en el camino: se pisa tal cual si se puede; si no (roca, árbol), se despeja o se tablea
    const t = T(x, y, 7)
    if (dentroR(CAJA, x, y) || !t || t.houseId || t.zones?.length) continue
    limpiar(x, y)
    if (t.items.some((i: any) => flags(i.id).unpass) || brochaDe(x, y) === 'shallow water') { puente.add(k2(x, y)); suma('islotes_tableados') }
    continue
  }
  puente.add(k2(x, y))
}
for (let y = PUENTE_GIRO_Y - 1; y <= PUENTE_GIRO_Y + 1; y++) for (let x = PUENTE_X[0]; x < costaO(y) + 3; x++) if (mar.has(k2(x, y)) || x <= PUENTE_X[2]) puente.add(k2(x, y))
for (const yD of DESCANSOS_PUENTE) for (let dy = -2; dy <= 2; dy++) for (let dx = -3; dx <= 4; dx++) { const x = PUENTE_X[1] + dx, y = yD + dy; if (dentroR(CAJA, x, y) ? mar.has(k2(x, y)) : relleno(x, y, true)) puente.add(k2(x, y)) }
for (const k of puente) {
  const [x, y] = de(k)
  const descanso = DESCANSOS_PUENTE.some(yD => Math.abs(y - yD) <= 2) && !PUENTE_X.includes(x)
  if (y === PUENTE_ROTO_Y && PUENTE_X.includes(x)) sueloId(x, y, 7, 2262)   // el tramo roto: puente de cuerda (Lua le pone el actionid)
  else suelo(x, y, 7, descanso ? 'rocky ground' : 'wooden floor')
  mar.delete(k); plano7.set(k, 'puente')
}
suma('puente_raqueros', puente.size)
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
function casa(r: R, puertaEn: [number, number], muro = 'limestone wall', pz = false) {
  for (const [x, y] of celdas(r)) { suelo(x, y, 7, 'wooden floor'); quitarDeco(x, y) }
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
// 3.1 Salmuera
casa(S.posada, S.puertaPosada, 'limestone wall', true)
for (const r of [[S.cartas, S.puertaCartas], [S.remedios, S.puertaRemedios], [S.tadeo, S.puertaTadeo], [S.caseta, S.puertaCaseta], ...S.casitas] as [R, [number, number]][]) casa(r[0], r[1])
mut.borderizeSelection(tocadas)
// campanario de Jacinta: torre de piedra, rampa al mirador del piso 6 (como la Torre del Peaje de Cenagal)
{
  const c = S.campanario
  for (const [x, y] of celdas(c)) { suelo(x, y, 7, 'stone floor'); quitarDeco(x, y); suelo(x, y, 6, 'stone floor') }
  mut.borderizeSelection(tocadas)
  muros(c, 7, 'stone wall'); puerta(S.puertaCampanario[0], S.puertaCampanario[1], 7)
  const [rx, ry] = S.rampaCampanario
  poner(rx, ry, 7, 1956); poner(rx, ry + 1, 7, 1957); sueloId(rx, ry, 6, 469)
  saltos.set(k3(rx, ry, 7), [rx, ry - 1, 6]); saltos.set(k3(rx, ry, 6), [rx, ry + 1, 7])
  for (const [x, y] of perimetro(c)) if (!(x === rx && y === ry)) pared(x, y, 6, 'short stone wall')
  poner(997, 1964, 6, 15832); poner(999, 1968, 6, 2115); LUCES.push([999, 1968, 6])
  for (const [x, y] of celdas(c)) { reservar(x, y, 7, 0); reservar(x, y, 6, 0) }
}
// interiores
{ // posada La Campana Rota (Celia): barra, toneles, mesas, camastros, la campana rajada en la fachada, hogar libre
  const P0 = S.posada
  for (let x = 969; x <= 979; x++) mesa(x, 1967)   // la barra cierra la trastienda de Celia
  poner(969, 1964, 7, 2520); poner(970, 1964, 7, 2521); poner(974, 1964, 7, 2535); poner(978, 1964, 7, 2520); poner(979, 1965, 7, 2523)
  for (const [x, y] of [[970, 1970], [973, 1970]]) { mesa(x, y); mesa(x + 1, y); poner(x, y - 1, 7, 2360); poner(x + 1, y - 1, 7, 2360); poner(x, y + 1, 7, 2358); poner(x + 1, y + 1, 7, 2358) }
  poner(979, 1969, 7, 2518); poner(979, 1970, 7, 2516); poner(979, 1972, 7, 2518); poner(979, 1973, 7, 2516)
  lamparaN(970, P0.y0); lamparaN(973, P0.y0); lamparaN(977, P0.y0); lamparaO(P0.x0, 1966); lamparaO(P0.x0, 1969); lamparaO(P0.x0, 1972)
  poner(974, P0.y0, 7, 2597, { text: 'La Campana Rota. Celia da cama, caldo y pescado seco. Di hogar para despertar aqui con la Piedra de Hogar.' })
  poner(S.puertaPosada[0] + 2, S.puertaPosada[1] + 1, 7, 5366)
  reservar(HOGAR[0], HOGAR[1], 7, 0)
}
{ // Casa de las Cartas (Amaro, Cartógrafos de la Última Ruta)
  const r = S.cartas
  for (let y = 1980; y <= 1989; y++) mesa(973, y)
  poner(969, 1980, 7, 2523); poner(969, 1989, 7, 2525); poner(975, 1980, 7, 3687)
  lamparaN(970, r.y0); lamparaN(972, r.y0); lamparaN(975, r.y0); lamparaO(r.x0, 1982); lamparaO(r.x0, 1987)
  poner(972, r.y0, 7, 2597, { text: 'Casa de las Cartas. Cartografos de la Ultima Ruta. Se compran mapas y noticias de la costa.' })
  poner(S.puertaCartas[0] + 1, S.puertaCartas[1] + 2, 7, 5362)
}
{ // Remedios
  const r = S.remedios
  for (let y = 1980; y <= 1989; y++) mesa(984, y)
  poner(981, 1980, 7, 2006); poner(981, 1989, 7, 2525); poner(986, 1989, 7, 3686)
  lamparaN(982, r.y0); lamparaN(985, r.y0); lamparaO(r.x0, 1982); lamparaO(r.x0, 1987)
  poner(982, r.y0, 7, 2597, { text: 'Salazones y remedios. Antidoto, unguento de sal y pociones. Compro algas.' })
}
{ // varadero de Tadeo
  const r = S.tadeo
  for (let y = 1980; y <= 1989; y++) mesa(1004, y)
  poner(1008, 1980, 7, 2742); poner(1008, 1989, 7, 2523); poner(1007, 1989, 7, 2521); poner(1008, 1985, 7, 5441)
  lamparaN(1002, r.y0); lamparaN(1006, r.y0); lamparaN(1008, r.y0); lamparaO(r.x0 + 0, 1982); lamparaO(r.x0, 1988)
  poner(1004, r.y0, 7, 2597, { text: 'Varadero de Tadeo. Calafate y carpintero de ribera. Compro madera de pecio y escamas.' })
}
{ // caseta del salinero (Baltasar)
  poner(986, 2010, 7, 25356); poner(992, 2010, 7, 25357); poner(986, 2006, 7, 2523); lamparaN(990, S.caseta.y0)
}
for (const [r] of S.casitas) { poner(r.x0 + 1, r.y0 + 1, 7, 2518); poner(r.x0 + 1, r.y0 + 2, 7, 2516); poner(r.x1 - 1, r.y1 - 1, 7, 2523); lamparaN(r.x0 + 3, r.y0) }
for (const p of [NPC.Celia, NPC.Amaro, NPC.Remedios, NPC.Tadeo, NPC.Baltasar]) reservar(p[0], p[1], 7, 0)
amueblar(S.posada, S.puertaPosada, [2523, 2521, 2520, 2525, 5484, 2742, 8550, 9164], 0.34)
amueblar(S.remedios, S.puertaRemedios, [3686, 3687, 3691, 2523, 2520, 9164, 2525], 0.3)
amueblar(S.tadeo, S.puertaTadeo, [2523, 2742, 5484, 8550, 2521, 2745, 2520, 9164], 0.34)
amueblar(S.cartas, S.puertaCartas, [2523, 2525, 3687, 2521, 2520, 8550, 3686], 0.36)
// lonja: hoguera de cocina, atril de encargos (Lua: tablón «salmuera»), puestos con toldo y postes; muelle; farolas
{
  poner(HOGUERA_LONJA[0], HOGUERA_LONJA[1], 7, 1998); LUCES.push([HOGUERA_LONJA[0], HOGUERA_LONJA[1], 7]); reservar(HOGUERA_LONJA[0], HOGUERA_LONJA[1], 7, 1)
  poner(TABLON[0], TABLON[1], 7, 28268); reservar(TABLON[0], TABLON[1], 7, 1)
  for (const [x0, y0] of [[992, 1983], [996, 1986]]) { mesa(x0, y0); mesa(x0 + 1, y0); poner(x0, y0 + 1, 7, 2523); poner(x0 + 2, y0, 7, 2109); LUCES.push([x0 + 2, y0, 7]) }
  poner(999, 1988, 7, 25356)
  for (const [x, y, id] of [[988, 1948, 2745], [990, 1949, 2746], [988, 1956, 2523], [990, 1956, 2521]] as P[]) poner(x, y, 7, id)
  cartel(990, 1955, 'Muelle de Salmuera. Nuno, de la Liga del Puerto, lleva a Vigilia a quien la Liga conoce.')
  reservar(990, 1955, 7, 0)
  const farola = (x: number, y: number) => { if (!T(x, y, 7) || !soloSuelo(x, y)) return; poner(x, y, 7, 2109); LUCES.push([x, y, 7]); reservar(x, y) }
  for (const y of [1962, 1970, 1978, 1998]) farola(987, y)
  for (const x of [968, 976, 1003, 1011]) farola(x, 1992)
  farola(1016, 1992); farola(966, 1992)
  cartel(1016, 1996, 'Bienvenido a Salmuera. Posada La Campana Rota al noroeste. Muelle de la Liga al norte. Niveles 30 a 40.')
  cartel(966, 1996, 'Al oeste: Camino de la Playa, la Cornisa de las Gaviotas y los Altos del Raque.')
  for (const p of [[1016, 1996], [966, 1996]]) reservar(p[0], p[1], 7, 0)
  // la campana rajada de la posada (S1 le cuelga el badajo): sobre la puerta, por fuera
  poner(S.puertaPosada[0] - 2, S.puertaPosada[1] + 1, 7, 2115)
}
mut.borderizeSelection(tocadas)
for (const p of Object.values(NPC)) reservar(p[0], p[1], p[2], 1)
// 3.2 Senda: carteles e hitos; Lengua de Sal y la Cruz de los Ahogados
cartel(1336, 1999, 'Senda del Salinero: al oeste, Salmuera y la Costa de las Campanas. Niveles 30 a 40.')
cartel(1200, 1997, 'Senda del Salinero. Al oeste, Salmuera. Al este, Juncobruma.')
cartel(1029, 1992, 'Cruz de los Ahogados. Aqui empieza la Costa de las Campanas. Nivel 30.')
doodad(1027, 1991, 7, 'ancient tombstone 1'); poner(1026, 1992, 7, 17415)
poner(1031, 1992, 7, 25356)
for (const p of [[1336, 1999], [1200, 1997], [1029, 1992], [1027, 1991], [1026, 1992], [1031, 1992]]) reservar(p[0], p[1], 7, 0)
// 3.3 Puente de los Raqueros: vallas a los lados, faroles en los descansos, carteles en las dos puntas
{
  const VALLA_V = 2172
  for (let y = yNorte + 2; y < PUENTE_GIRO_Y - 1; y++) for (const x of [PUENTE_X[0] - 1, PUENTE_X[2] + 1]) {
    if (DESCANSOS_PUENTE.some(yD => Math.abs(y - yD) <= 2)) continue
    if (dentroR(CAJA, x, y) ? !mar.has(k2(x, y)) : !relleno(x, y, true)) continue
    suelo(x, y, 7, 'wooden floor'); plano7.set(k2(x, y), 'puente'); mar.delete(k2(x, y))
  }
  mut.borderizeSelection(tocadas)
  for (let y = yNorte + 2; y < PUENTE_GIRO_Y - 1; y++) for (const x of [PUENTE_X[0] - 1, PUENTE_X[2] + 1]) if (plano7.get(k2(x, y)) === 'puente' && brochaDe(x, y) === 'wooden floor' && !DESCANSOS_PUENTE.some(yD => Math.abs(y - yD) <= 2)) poner(x, y, 7, VALLA_V)
  for (const yD of DESCANSOS_PUENTE) { poner(PUENTE_X[1] + 3, yD - 1, 7, 2109); LUCES.push([PUENTE_X[1] + 3, yD - 1, 7]); poner(PUENTE_X[1] - 2, yD + 1, 7, elegir([2745, 2523])) }
  let cartelN: [number, number] | null = null
  for (let r = 1; r <= 4 && !cartelN; r++) for (let dx = -r; dx <= r && !cartelN; dx++) for (const dy of [-r, 0]) { const x = PUENTE_X[1] + dx, y = yNorte + dy; if (!PUENTE_X.includes(x) && T(x, y, 7) && soloSuelo(x, y) && brochaDe(x, y) !== 'sea' && !T(x, y, 7)!.houseId) { cartelN = [x, y]; break } }
  if (cartelN) { cartel(cartelN[0], cartelN[1], 'Puente de los Raqueros: camino costero a la Playa de los Naufragios. Hay un tramo roto: Tadeo, el calafate de Salmuera, sabe repararlo.'); reservar(cartelN[0], cartelN[1], 7, 0) }
  for (const x of PUENTE_X) reservar(x, PUENTE_ROTO_Y, 7, 1)
}
// 3.4 Poste del barco de Nuño en Vigilia, junto al de Ulme (npcs/costa.lua: actionid 45321 → barco a Salmuera)
const libreVigilia = (x: number, y: number) => { const b = brochaDe(x, y); return !!b && (b.startsWith('grass') || b === 'sand' || b === 'dirt' || b === 'cobblestone') && soloSuelo(x, y) && !T(x, y, 7)!.houseId }
let POSTE_VIGILIA: P | null = null, LLEGADA_VIGILIA: P | null = null
for (let r = 2; r <= 8 && !POSTE_VIGILIA; r++) for (let dy = -r; dy <= r && !POSTE_VIGILIA; dy++) for (let dx = -r; dx <= r && !POSTE_VIGILIA; dx++) {
  const x = 1522 + dx, y = 1478 + dy
  if (Math.max(Math.abs(dx), Math.abs(dy)) < 2 || !libreVigilia(x, y)) continue
  for (const [ex, ey] of [[0, -1], [-1, 0], [1, 0], [0, 1]]) if (libreVigilia(x + ex, y + ey)) { POSTE_VIGILIA = [x, y, 7]; LLEGADA_VIGILIA = [x + ex, y + ey, 7]; break }
}
if (!POSTE_VIGILIA || !LLEGADA_VIGILIA) throw new Error('sin sitio para el poste del barco de Nuño en Vigilia')
poner(POSTE_VIGILIA[0], POSTE_VIGILIA[1], 7, 2012, { text: 'Barco de la Liga del Puerto a Salmuera (30 monedas). Usa el poste para llamar a Nuno.', actionId: 45321 })
// 3.5 Cornisa: la Atalaya Rota (piso 6 → 5)
{
  const a = ATALAYA
  for (const [x, y] of celdas(a)) { if (!T(x, y, 6)) throw new Error(`atalaya sin cima en (${x},${y})`); suelo(x, y, 6, 'stone floor'); suelo(x, y, 5, 'stone floor') }
  mut.borderizeSelection(tocadas)
  for (const [x, y] of perimetro(a)) pared(x, y, 6, 'stone wall')
  puerta(PUERTA_ATALAYA[0], PUERTA_ATALAYA[1], 6)
  const [rx, ry] = RAMPA_ATALAYA
  poner(rx, ry, 6, 1956); poner(rx, ry + 1, 6, 1957); sueloId(rx, ry, 5, 469)
  saltos.set(k3(rx, ry, 6), [rx, ry - 1, 5]); saltos.set(k3(rx, ry, 5), [rx, ry + 1, 6])
  for (const [x, y] of perimetro(a)) if (!(x === rx && y === ry)) pared(x, y, 5, 'short stone wall')
  poner(884, 1968, 5, 2115); LUCES.push([884, 1968, 5]); poner(881, 1971, 6, elegir([3115, 3116]))
  for (const [x, y] of celdas(a)) { reservar(x, y, 6, 0) }
  reservar(rx, ry, 5, 1); reservar(PUERTA_ATALAYA[0], PUERTA_ATALAYA[1] + 1, 6, 1)
}
// 3.6 Rampas de las mesetas: se ajustan al borde real (la meseta tiene el borde deformado con ruido)
const m6 = (x: number, y: number) => plano6.has(k2(x, y)), mz = (x: number, y: number) => meseta(k2(x, y))
for (const rp of RAMPAS) {
  const [x0, y0] = rp.p; let ok = false
  for (const d of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]) {
    if (ok) break
    for (let e = -7; e <= 7 && !ok; e++) {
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
  if (!plano6.has(k2(...arriba))) { // abre la cima hasta la llegada (3 casillas) por si el anillo de borde la tapaba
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
// 3.7 Playa de los Naufragios: campamentos, Cementerio de Barcos, pecio de La Gaviota Parda, Almacén de la Cala Negra
{
  for (const c of CAMPO_RAQUEROS) {
    doodad(c.cx - 3, c.cy - 3, 7, 'gray striped tent'); poner(c.cx, c.cy + 1, 7, 1998); LUCES.push([c.cx, c.cy + 1, 7])
    for (const [dx, dy, id] of [[3, 2, 2523], [-3, 3, 2521], [4, -2, 2745], [2, 4, 5441]]) if (T(c.cx + dx, c.cy + dy, 7) && soloSuelo(c.cx + dx, c.cy + dy)) poner(c.cx + dx, c.cy + dy, 7, id)
  }
  // pecios: cascos (5455-5458), palos (5441-5448), mascarón (5450), paredes de camarote (5449/5451/5452); todos en la arena
  const PECIO = [[0, 0, 5455], [1, 0, 5456], [0, 1, 5457], [1, 1, 5458], [3, -1, 5441], [-2, 2, 5446], [2, 3, 5449]]
  const centros: [number, number][] = [[854, 2050], [866, 2060], [856, 2094], [868, 2104], [864, 2068], GAVIOTA_PARDA]
  for (const [cx, cy] of centros) for (const [dx, dy, id] of PECIO) { const x = cx + dx, y = cy + dy; if (tierra.has(k2(x, y)) && !mar.has(k2(x, y)) && soloSuelo(x, y) && zona.get(k2(x, y)) === 'playa' && !(x === VIEJA_PINZA[0] && y === VIEJA_PINZA[1])) { poner(x, y, 7, id); suma('piezas_de_pecio') } }
  poner(GAVIOTA_PARDA[0] - 1, GAVIOTA_PARDA[1] - 1, 7, 5450)
  cartel(GAVIOTA_PARDA[0] + 2, GAVIOTA_PARDA[1] - 2, 'La Gaviota Parda, de Salmuera. Encallo una noche de niebla. No se salvo nadie.')
  reservar(GAVIOTA_PARDA[0] + 2, GAVIOTA_PARDA[1] - 2, 7, 0); reservar(VIEJA_PINZA[0], VIEJA_PINZA[1], 7, 1)
  // almacén del Hollín: madera oscura, puerta al este
  casa(ALMACEN, PUERTA_ALMACEN, 'dark framework wall')
  for (const [x, y, id] of [[875, 2113, 2523], [876, 2113, 2523], [875, 2119, 2521], [885, 2113, 2521], [878, 2119, 2742], [884, 2119, 2523]] as P[]) poner(x, y, 7, id)
  lamparaN(879, ALMACEN.y0); reservar(SILVESTRE[0], SILVESTRE[1], 7, 1)
  cartel(PUERTA_ALMACEN[0] + 2, PUERTA_ALMACEN[1] - 2, 'Almacen de la Cala Negra. Propiedad privada.')
  reservar(PUERTA_ALMACEN[0] + 2, PUERTA_ALMACEN[1] - 2, 7, 0)
}
// 3.8 Rocas de la Campana: campanas de boya (Lua: actionid 45323), Escollera y el farallón del Bastión
{
  for (const [x, y] of CAMPANAS_BOYA) { if (!T(x, y, 7)) throw new Error(`campana de boya sin casilla (${x},${y})`); quitarDeco(x, y); poner(x, y, 7, 220); reservar(x, y, 7, 2) }
  for (let x = ESCOLLERA.x0; x <= ESCOLLERA.x1; x++) for (let y = ESCOLLERA.y0; y <= ESCOLLERA.y1; y++) if (!dentroR(rect(BASTION.c[0] - 4, BASTION.c[1] - 4, BASTION.c[0] + 4, BASTION.c[1] + 4), x, y)) { suelo(x, y, 7, 'rocky ground'); plano7.set(k2(x, y), 'escollera'); reservar(x, y) }
  for (let dy = -5; dy <= 5; dy++) for (let dx = -5; dx <= 5; dx++) { const x = BASTION.c[0] + dx, y = BASTION.c[1] + dy; if (Math.hypot(dx, dy) <= BASTION.r) { suelo(x, y, 7, Math.hypot(dx, dy) <= 2.2 ? 'stone floor' : 'rocky ground'); plano7.set(k2(x, y), 'bastion'); reservar(x, y) } }
  for (const f of FARALLONES) for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const x = f.c[0] + dx, y = f.c[1] + dy; if (Math.hypot(dx, dy) <= f.r) { suelo(x, y, 7, 'mountain'); plano7.set(k2(x, y), 'mountain') } }
  mut.borderizeSelection(tocadas)
  for (const [x, y] of [[868, 2160], [868, 2166], [876, 2160], [876, 2166], [869, 2159]] as [number, number][]) if (T(x, y, 7) && soloSuelo(x, y)) pared(x, y, 7, 'stone wall')
  poner(PORTAL_BASTION[0] + 2, PORTAL_BASTION[1] - 2, 7, 15832)
  cartel(927, 2160, 'La Escollera. Al final, lo que queda del Bastion del Campanario Hundido. Mazmorra de grupo, niveles 36 a 40.')
  reservar(927, 2160, 7, 0)
  cartel(930, 2196, 'Camino del Faro Caido: al sur, la tierra de ceniza. Al norte, las Rocas de la Campana y Salmuera.')
  reservar(930, 2196, 7, 0)
}
// 3.9 Gruta de los Náufragos (pisos 8-11)
const cueva: Record<number, Set<string>> = { 8: new Set(), 9: new Set(), 10: new Set(), 11: new Set() }
for (const z of [8, 9, 10, 11]) {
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
// cada enlace (y la boca) se une con un túnel a la sala más cercana de su piso, para que nunca quede suelto
const unir = (x: number, y: number, z: number) => { const s = [...CUEVA[z].salas].sort((a, b) => Math.hypot(a.c[0] - x, a.c[1] - y) - Math.hypot(b.c[0] - x, b.c[1] - y))[0]; for (const k of franja([[x, y], s.c], 1.5)) cueva[z].add(k) }
for (const [x, y, z] of ENLACES) { unir(x, y, z); unir(x, y - 1, z + 1) }
unir(BOCA[0], BOCA[1], 8); unir(CUERDA[0], CUERDA[1], 10)
cueva[10].add(k2(CUERDA[0], CUERDA[1]))
for (const z of [8, 9, 10, 11]) for (const k of cueva[z]) {
  const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existía`)
  suelo(x, y, z, ruido(x, y, 4, 80 + z) > 0.7 ? 'dirt mud' : z === 8 && ruido(x, y, 3, 90) > 0.75 ? 'sand' : 'cave')
}
mut.borderizeSelection(tocadas)
for (const z of [8, 9, 10, 11]) suma(`cueva_z${z}`, cueva[z].size)
{ // boca: grieta (agujero) en la arena con escala debajo; cartel
  const [x, y] = BOCA
  quitarDeco(x, y); sueloId(x, y, 7, 385); poner(x, y, 8, 1948)
  saltos.set(k3(x, y, 7), [x, y, 8]); extras.set(k3(x, y, 8), [[x, y + 1, 7]])
  reservar(x, y, 7, 2); reservar(x, y, 8, 2)
  cartel(x - 2, y - 2, 'Gruta de los Naufragos. El mar devuelve lo que se lleva. Cuatro pisos sin luz; se sale por la escala o por la cuerda del fondo.')
  reservar(x - 2, y - 2, 7, 0)
}
for (const [x, y, z] of ENLACES) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 2); reservar(x, y, z + 1, 2)
}
sueloId(CUERDA[0], CUERDA[1], 10, 386); saltos.set(k3(...CUERDA), SALIDA_CUERDA); reservar(CUERDA[0], CUERDA[1], 10, 1)
reservar(SALIDA_CUERDA[0], SALIDA_CUERDA[1], 7, 1)
for (const z of [8, 9, 10, 11]) for (const s of CUEVA[z].salas) reservar(s.c[0], s.c[1], z, 1)
// El Campamento (piso 9): camastros, hoguera apagada, cofre, las únicas luces de la gruta (K3, K7)
{
  const [cx, cy] = CUEVA[9].salas[0].c
  for (const [dx, dy, id] of [[-5, -2, 2516], [-5, -3, 2518], [-5, 2, 2516], [-5, 1, 2518], [4, -4, 2523], [5, 3, 2742], [-2, 5, 2521], [0, -1, 30252]] as [number, number, number][]) if (cueva[9].has(k2(cx + dx, cy + dy))) poner(cx + dx, cy + dy, 9, id)
  for (const [dx, dy] of [[3, -3], [-3, 4]]) { poner(cx + dx, cy + dy, 9, 2110); LUCES.push([cx + dx, cy + dy, 9]) }
  reservar(cx, cy - 1, 9, 1)
}
// la poza gris (piso 11): agua que no se pisa en el centro de la Bolsa de Aire, ceniza alrededor
{
  const [ox, oy] = POZA_GRIS
  for (let dy = -1; dy <= 1; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 2) sueloId(ox + dx, oy + dy, 11, elegir([4691, 4692, 4693]))
  reservar(ox, oy, 11, 3)
}
// decoración de la gruta (K8: 0,3-0,4 por casilla): piedras, tablas, cabos, conchas; ceniza solo en el piso 11; hamacas en el 10
for (const z of [8, 9, 10, 11]) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (reservado.has(k3(x, y, z)) || N4.filter(([dx, dy]) => cueva[z].has(k2(x + dx, y + dy))).length < 4 || !soloSuelo(x, y, z)) continue
  const r = Math.random()
  if (r < 0.025) { poner(x, y, z, elegir([1855, 1857, 1858])); suma('piedras_cueva') }
  else if (r < 0.06) { poner(x, y, z, elegir([4579, 6475, 6480])); suma('escombros_cueva') }
  else if (r < 0.09) { poner(x, y, z, elegir([5679, 5680, 5681, 5682, 17881])); suma('conchas_cueva') }
  else if (r < 0.105) { poner(x, y, z, elegir([3115, 3116])); suma('huesos_cueva') }
  else if (z === 10 && r < 0.13) { poner(x, y, z, elegir([2516, 2518])); suma('hamacas_cueva') }
  else if (z === 11 && r < 0.2) { poner(x, y, z, elegir([2140, 3134, 7349])); suma('ceniza_cueva') }
}

// ══ 4. Vegetación (paleta propia) y nodos ═════════════════════════════════════════════════════════════════════════
const esAgua7 = (x: number, y: number) => mar.has(k2(x, y)) || AGUA.has(plano7.get(k2(x, y)) ?? '') || brochaDe(x, y) === 'sea'
const junto = (x: number, y: number, r: number, f: (x: number, y: number) => boolean) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (f(x + dx, y + dy)) return true; return false }
const libreZ = (x: number, y: number, z: number) => {
  const k = k2(x, y)
  if (reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z)) return false
  if (z === 7) return tierra.has(k) && !meseta(k) && !caminos7.has(k) && !calles.has(k) && !esAgua7(x, y) && !['puente', 'rampa', 'escollera', 'bastion'].includes(plano7.get(k) ?? '') && !dentroR(PUEBLO, x, y, 0) || (dentroR(PUEBLO, x, y) && !calles.has(k) && !edificios.some(r => dentroR(r, x, y, 1)) && tierra.has(k))
  return plano6.has(k) && !caminos6.has(k) && !dentroR(ATALAYA, x, y, 1)
}
const bloqueable = (x: number, y: number, z: number) => libreZ(x, y, z) && !junto(x, y, 1, (a, b) => (z === 7 ? caminos7.has(k2(a, b)) || calles.has(k2(a, b)) : caminos6.has(k2(a, b))) || reservado.has(k3(a, b, z)))
const noPlantar = new Set<string>()
for (const c of CAMPO_RAQUEROS) for (let dy = -c.r; dy <= c.r; dy++) for (let dx = -c.r; dx <= c.r; dx++) noPlantar.add(k2(c.cx + dx, c.cy + dy))
for (const z of [7, 6]) {
  const lista = z === 7 ? [...tierra] : [...plano6.keys()]
  for (const k of lista) {
    const [x, y] = de(k)
    if (noPlantar.has(k) || !libreZ(x, y, z)) continue
    const b = z === 6 ? (cornisa.has(k) ? 'campanas_cornisa' : 'campanas_altos') : costura(x, y) ? 'costa' : BIOMA[zona.get(k)!]
    const s = (z === 6 ? plano6 : plano7).get(k)!
    const id = decoBioma(b, x, y, { agua: z === 7 ? distMar(x, y) : 99, pozos: false, libre: bloqueable(x, y, z) }, Math.random(), s)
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
        if (!t || !tierra.has(v) || meseta(v) || reservado.has(k3(x + dx, y + dy, 7)) || dentroR(PUEBLO, x + dx, y + dy, 1)) continue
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
// Nodos de «recoger» (misiones/datos_costa.lua los lee de costa/plano.lua)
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
    if (z === 7 && (calles.has(k2(x, y)) || esAgua7(x, y) || ['puente', 'rampa', 'escollera'].includes(plano7.get(k2(x, y)) ?? ''))) continue
    if (z === 6 && caminos6.has(k2(x, y))) continue
    if (!N8.every(([dx, dy]) => { const v = T(x + dx, y + dy, z); return !!v && v.items.some((i: any) => flags(i.id).bank && !flags(i.id).unpass) && !v.items.some((i: any) => flags(i.id).unpass) })) continue
    if (lista.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) < sep)) continue
    poner(x, y, z, item); lista.push([x, y, z]); reservar(x, y, z, 1)
  }
  if (lista.length < n) throw new Error(`nodos «${clave}»: solo ${lista.length} de ${n}`)
  NODOS[clave] = { item, verbo, nombre, pos: lista }
}
const zn = (n: string) => (x: number, y: number) => zona.get(k2(x, y)) === n
const cercaAgua = (x: number, y: number) => junto(x, y, 2, esAgua7)
nodos('pan_sal', 25356, 'Rascando sal de la era', 10, zn('salinas'), 7, 5, undefined, 'pan de sal')
nodos('percebe', 17881, 'Arrancando percebes', 10, (x, y) => (zn('rocas')(x, y) || zn('playa')(x, y)) && cercaAgua(x, y), 7, 6, undefined, 'roca con percebes')
nodos('alga', 5420, 'Cortando algas', 10, (x, y) => (zn('rocas')(x, y) || zn('playa')(x, y) || zn('salinas')(x, y)) && cercaAgua(x, y), 7, 6, undefined, 'algas de roca')
nodos('farol', 2109, 'Apagando el farol', 6, () => true, 6, 9, altos, 'farol de los raqueros')
nodos('madera_pecio', 5441, 'Sacando tablones del pecio', 10, (x, y) => zn('playa')(x, y) && x >= CEMENTERIO.x0 && x <= CEMENTERIO.x1 + 8 && y >= CEMENTERIO.y0 && y <= CEMENTERIO.y1, 7, 4, undefined, 'tablones de pecio')
nodos('cabo', 2745, 'Recogiendo cabos de cáñamo', 6, (x, y) => zn('playa')(x, y) && Math.abs(y - 2040) < 70, 7, 6, undefined, 'cabos de cáñamo')
nodos('cuaderno', 5449, 'Buscando el cuaderno de bitácora', 1, (x, y) => Math.hypot(x - GAVIOTA_PARDA[0], y - GAVIOTA_PARDA[1]) <= 5 && Math.hypot(x - GAVIOTA_PARDA[0], y - GAVIOTA_PARDA[1]) >= 2, 7, 3, undefined, 'camarote de La Gaviota Parda')
nodos('badajo', 5448, 'Soltando el badajo', 1, (x, y) => Math.hypot(x - GAVIOTA_PARDA[0], y - GAVIOTA_PARDA[1]) <= 6 && Math.hypot(x - GAVIOTA_PARDA[0], y - GAVIOTA_PARDA[1]) >= 2, 7, 3, undefined, 'palo de La Gaviota Parda')
nodos('tubo_cartas', 8739, 'Abriendo el tubo de cartas', 3, () => true, 9, 6, cueva[9], 'tubo de cartas')
nodos('rosa_bronce', 8739, 'Desclavando la rosa de bronce', 1, (x, y) => dentroR(interiorDe(ATALAYA), x, y), 5, 1, celdas(ATALAYA).map(([x, y]) => k2(x, y)), 'rosa de bronce')
nodos('puente_roto', 5441, 'Reparando el tramo roto', 1, zn('playa'), 7, 1, celdas(rect(846, PUENTE_GIRO_Y + 2, 862, PUENTE_GIRO_Y + 6)).map(([x, y]) => k2(x, y)).filter(k => tierra.has(k)), 'tablones del puente')

// ══ 5. Zonas ══════════════════════════════════════════════════════════════════════════════════════════════════════
const ZONAS = [
  { id: 70, name: 'Senda del Salinero' }, { id: 71, name: 'Salmuera' }, { id: 72, name: 'Salinas de la Cala' }, { id: 73, name: 'Cornisa de las Gaviotas' },
  { id: 74, name: 'Altos del Raque' }, { id: 75, name: 'Playa de los Naufragios' }, { id: 76, name: 'Rocas de la Campana' }, { id: 77, name: 'Gruta de los Naufragos' },
  { id: 78, name: 'Costa de las Campanas' }, { id: 79, name: 'Puente de los Raqueros' },
]
const ZID: Record<string, number> = { pueblo: 71, salinas: 72, cornisa: 73, altos: 74, playa: 75, rocas: 76 }
for (const k of tierra) { const [x, y] = de(k); if (!esAgua7(x, y)) mut.addTileZone(x, y, 7, meseta(k) ? 78 : ZID[zona.get(k)!] ?? 78) }
for (const k of plano6.keys()) { const [x, y] = de(k); mut.addTileZone(x, y, 6, cornisa.has(k) ? 73 : 74) }
for (const [x, y] of celdas(ATALAYA)) mut.addTileZone(x, y, 5, 73)
for (const [x, y] of celdas(S.campanario)) mut.addTileZone(x, y, 6, 71)
for (const z of [8, 9, 10, 11]) for (const k of cueva[z]) { const [x, y] = de(k); mut.addTileZone(x, y, z, 77) }
for (const k of senda) { const [x, y] = de(k); if (!dentroR(CAJA, x, y) && brochaDe(x, y) === 'dirt') mut.addTileZone(x, y, 7, 70) }
for (const k of puente) { const [x, y] = de(k); if (T(x, y, 7)) mut.addTileZone(x, y, 7, 79) }
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
for (const z of ZONAS) if (!zx.some((e: any) => e.id === z.id)) zx.push(z)

// ══ 6. BFS 3D desde el templo (el tramo roto del Puente, CERRADO: la Costa se alcanza por la Senda) ════════════════
const transitable = (x: number, y: number, z: number, roto = false) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  if (!roto && z === 7 && y === PUENTE_ROTO_Y && PUENTE_X.includes(x)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
function bfs(origen: P, roto: boolean) {
  const pasos = new Map<string, number>([[origen.join(','), 0]])
  const cola: P[] = [origen]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]; const k = k3(x, y, z)
    const s = saltos.get(k)
    const sig = (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z], ...(extras.get(k) ?? [])]) as P[]
    for (const v of sig) {
      const kv = v.join(','); if (pasos.has(kv)) continue
      if (!transitable(...v, roto) && !saltos.has(kv)) continue
      pasos.set(kv, pasos.get(k)! + 1); cola.push(v)
    }
  }
  return pasos
}
const pasos = bfs(TEMPLO, false)
const pasosA = (p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => pasos.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9)) : (pasos.get(p.join(',')) ?? 1e9)
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, 'pasos', pasos.get(k3(x, y, z)), JSON.stringify(T(x, y, z)?.items.map((i: any) => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'unmove'].includes(k))]))) }

// ══ 7. Spawns (se añaden a vigilia-monster.xml) ═══════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank) || t.items.some((i: any) => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  if (z === 7 && (dentroR(PUEBLO, x, y, 7) || calles.has(k2(x, y)) || reservado.has(k3(x, y, 7)) || ['puente', 'escollera', 'bastion'].includes(plano7.get(k2(x, y)) ?? ''))) return false
  if (z === 6 && (reservado.has(k3(x, y, 6)) || dentroR(PUEBLO, x, y, 3))) return false
  if (z === 7 && !dentroR(CAJA, x, y)) return false
  return true
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number, ok: (x: number, y: number) => boolean = () => true) {
  for (let r = 0; r <= 10; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z) && pasos.has(k3(cx + dx, cy + dy, z)) && ok(cx + dx, cy + dy)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return true }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
const LEJOS: [number, number, number][] = [[BOCA[0], BOCA[1], 6], [SALIDA_CUERDA[0], SALIDA_CUERDA[1], 4], [PORTAL_BASTION[0], PORTAL_BASTION[1], 9], [ESCOLLERA.x1, ESCOLLERA.y0, 5], [SILVESTRE[0], SILVESTRE[1], 8], [VIEJA_PINZA[0], VIEJA_PINZA[1], 7]]
function rejilla(paso: number, z: number, zonaOk: (x: number, y: number) => boolean, quien: (x: number, y: number) => string | null, n: (x: number, y: number) => number) {
  for (let y = CAJA.y0 + 2; y <= CAJA.y1; y += paso) for (let x = CAJA.x0 + 2; x <= CAJA.x1; x += paso) {
    const jx = x + Math.floor(Math.random() * 7) - 3, jy = y + Math.floor(Math.random() * 7) - 3
    if (!zonaOk(jx, jy) || !pisableLibre(jx, jy, z) || !pasos.has(k3(jx, jy, z))) continue
    if (LEJOS.some(([lx, ly, r]) => Math.hypot(jx - lx, jy - ly) < r) || CAMPO_RAQUEROS.some(c => Math.hypot(jx - c.cx, jy - c.cy) < 4)) continue
    if (RAMPAS.some(rp => Math.hypot(jx - rp.p[0], jy - rp.p[1]) < 5)) continue
    if (SPAWNS.some(s => s.c[2] === z && Math.abs(s.c[0] - jx) + Math.abs(s.c[1] - jy) < paso * 0.7)) continue
    const nombre = quien(jx, jy); if (!nombre) continue
    SPAWNS.push({ nombre, c: [jx, jy, z], radio: 3, n: n(jx, jy) })
  }
}
const pick = (l: [string, number][]) => { let r = Math.random(), a = 0; for (const [m, p] of l) { a += p; if (r < a) return m } return l[l.length - 1][0] }
// Salinas (30-32): cangrejos y tortugas (P2 pide 10 y 6; S4 12; D1 10)
rejilla(12, 7, zn('salinas'), () => pick([['Cangrejo Rojo', 0.65], ['Tortuga Espinosa', 0.35]]), () => 2)
// Cornisa (31-34, piso 6): cuervos y guivernos en la cresta (S5 botín 6; S10 8)
rejilla(14, 6, (x, y) => cornisa.has(k2(x, y)) && !dentroR(ATALAYA, x, y, 4), (x, y) => y < 1962 || x < 860 ? 'Guiverno de los Riscos' : pick([['Cuervo de los Riscos', 0.65], ['Guiverno de los Riscos', 0.35]]), () => 2)
// Atalaya Rota: gárgolas dentro (piso 6 y 5) y alrededor (S8 pide 6)
agregar('Gargola de la Atalaya', 884, 1967, 6, 1, 2); agregar('Gargola de la Atalaya', 881, 1968, 5, 1, 2); agregar('Gargola de la Atalaya', 885, 1971, 5, 1, 1)
for (const [x, y] of [[874, 1964], [893, 1969], [878, 1980], [892, 1980], [870, 1974]] as [number, number][]) agregar('Gargola de la Atalaya', x, y, 6, 2, 2, (a, b) => cornisa.has(k2(a, b)))
// Altos del Raque (32-35, piso 6): raqueros, de garfio y faroleros (junto a los faroles), guivernos en el borde
const cercaFarol = (x: number, y: number) => (NODOS.farol?.pos ?? []).some(p => Math.hypot(p[0] - x, p[1] - y) <= 6)
rejilla(14, 6, (x, y) => altos.has(k2(x, y)), (x, y) => cercaFarol(x, y) ? pick([['Farolero Raquero', 0.6], ['Raquero', 0.4]]) : pick([['Raquero', 0.45], ['Raquero de Garfio', 0.35], ['Guiverno de los Riscos', 0.2]]), () => 2)
for (const p of NODOS.farol.pos) agregar('Farolero Raquero', p[0] + 2, p[1] + 1, 6, 2, 2, (a, b) => altos.has(k2(a, b)))
// Playa de los Naufragios (34-37): raqueros, contramaestres en los campamentos, tortugas y náufragos; Corredores en el almacén
rejilla(13, 7, (x, y) => zn('playa')(x, y) && y >= 2015, (x, y) => pick([['Raquero', 0.35], ['Raquero de Garfio', 0.3], ['Tortuga Espinosa', 0.15], ['Naufrago Descarnado', 0.2]]), () => 2)
for (const c of CAMPO_RAQUEROS) { agregar('Contramaestre Raquero', c.cx + 3, c.cy - 3, 7, 2, 1); agregar('Raquero', c.cx - 3, c.cy + 3, 7, 2, 2); agregar('Raquero de Garfio', c.cx + 4, c.cy + 3, 7, 2, 2) }
agregar('Contramaestre Raquero', 880, 2056, 7, 3, 1, zn('playa'))
for (const [x, y, r, n] of [[878, 2114, 2, 3], [882, 2118, 1, 2], [892, 2112, 3, 3], [890, 2124, 3, 3], [870, 2126, 3, 3], [896, 2120, 2, 2]] as [number, number, number, number][]) agregar('Corredor del Hollin', x, y, 7, r, n)
// Rocas de la Campana (37-40): serpientes en la orilla, náufragos, amortajados en la orilla (los Ecos de la niebla los pone costa/niebla.lua)
rejilla(13, 7, (x, y) => zn('rocas')(x, y), (x, y) => cercaAgua(x, y) ? pick([['Serpiente Marina Joven', 0.65], ['Amortajado', 0.35]]) : pick([['Naufrago Descarnado', 0.4], ['Amortajado', 0.35], ['Serpiente Marina Joven', 0.25]]), () => 2)
// gaviotas (decorado vivo, no se cazan)
for (const [x, y, z] of [[1000, 2020, 7], [960, 2030, 7], [870, 2020, 7], [940, 1955, 6], [900, 1950, 6], [1005, 2060, 7]] as P[]) agregar('Gaviota', x, y, z, 3, 2)
// gruta: densidad por piso 4 · 5,5 · 6,5 · 10 en la Bolsa (K6)
const MEZCLA: Record<number, string[]> = { 8: ['Murcielago de Gruta', 'Cangrejo Rojo', 'Naufrago Descarnado'], 9: ['Gusano de Pecio', 'Naufrago Descarnado', 'Murcielago de Gruta'], 10: ['Amortajado', 'Gusano de Pecio', 'Amortajado'], 11: ['Eco de Ceniza', 'Amortajado', 'Eco de Ceniza'] }
const DENS: Record<number, number> = { 8: 4, 9: 5.5, 10: 6.5, 11: 7 }
for (const z of [8, 9, 10, 11]) {
  const total = Math.round(cueva[z].size * DENS[z] / 100), area = CUEVA[z].salas.reduce((a, s) => a + s.r * s.r, 0)
  let puestos = 0
  CUEVA[z].salas.forEach((s, i) => {
    if (s.nombre.startsWith('bajada') || s.nombre.startsWith('pozo de la cuerda')) return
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
debe('hogar (posada)', HOGAR); debe('tablón', TABLON, true); debe('portal del Bastión', PORTAL_BASTION); debe('poste del barco (Vigilia)', POSTE_VIGILIA, true); debe('llegada del barco a Vigilia', LLEGADA_VIGILIA)
debe('Silvestre', SILVESTRE); debe('Vieja Pinza', VIEJA_PINZA); debe('salida de cuerda', SALIDA_CUERDA); debe('cuerda (abajo)', CUERDA); debe('boca de la gruta', [BOCA[0], BOCA[1] + 1, 7])
debe('poza gris (cerca)', [POZA_GRIS[0], POZA_GRIS[1] + 4, 11], true); debe('Atalaya (arriba)', [RAMPA_ATALAYA[0], RAMPA_ATALAYA[1] - 1, 5])
for (const [x, y] of CAMPANAS_BOYA) debe('campana de boya', [x, y, 7], true)
for (const rp of RAMPAS) debe(`${rp.nombre} (arriba)`, rp.tipo === 'norte' ? [rp.p[0], rp.p[1] - 1, 6] : [rp.p[0] + 1, rp.p[1], 6])
for (const z of [8, 9, 10, 11]) for (const s of CUEVA[z].salas) debe(`gruta z${z}: ${s.nombre}`, [s.c[0], s.c[1] + (s.c === POZA_GRIS ? 4 : 0), z], true)
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, s.c)
for (const [clave, n] of Object.entries(NODOS)) for (const p of n.pos) debe(`nodo ${clave}`, p, true)
// el Puente: con el tramo roto CERRADO la Playa no se alcanza por él (se llega por la Senda), y abierto une con el Brezal
const conPuente = bfs(TEMPLO, true)
const brezal: P = [PUENTE_X[1], yNorte + 1, 7]
if (!conPuente.has(brezal.join(','))) fallos.push('el Puente no se alcanza desde el Brezal')
const dPuenteNorte = pasos.get(brezal.join(',')) ?? 1e9
const pasoSur = pasos.get(k3(PUENTE_X[1], PUENTE_ROTO_Y + 1, 7)) ?? 1e9, pasoSurAbierto = conPuente.get(k3(PUENTE_X[1], PUENTE_ROTO_Y + 1, 7)) ?? 1e9
// la regla del doble: cada objetivo de matar tiene vivos al menos el doble de lo que pide la misión que más pide
const PIDE: Record<string, number> = { 'Cangrejo Rojo': 12, 'Tortuga Espinosa': 6, 'Farolero Raquero': 6, 'Raquero': 10, 'Raquero de Garfio': 6, 'Serpiente Marina Joven': 6,
  'Guiverno de los Riscos': 8, 'Gargola de la Atalaya': 6, 'Amortajado': 8, 'Corredor del Hollin': 8, 'Eco de Ceniza': 8 }
for (const [m, n] of Object.entries(PIDE)) if ((porMonstruo[m] ?? 0) < 2 * n) fallos.push(`regla del doble: ${m} ${porMonstruo[m] ?? 0} < ${2 * n}`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
let sueltas = 0
for (const k of tierra) { const [x, y] = de(k); if (transitable(x, y, 7) && !pasos.has(k3(x, y, 7))) sueltas++ }
let sueltas6 = 0
for (const k of plano6.keys()) { const [x, y] = de(k); if (transitable(x, y, 6) && !pasos.has(k3(x, y, 6))) sueltas6++ }
const medidas = {
  juncobruma: pasosA([1400, 1995, 7]), lengua_de_sal: pasosA([1030, 1994, 7]), puerta_este: pasosA([1016, 1994, 7]), posada: cerca2(NPC.Celia), tablon: pasosA(TABLON, true),
  salinas: pasosA([990, 2040, 7], true), cornisa: pasosA([920, 1990, 6], true), atalaya: pasosA([RAMPA_ATALAYA[0], RAMPA_ATALAYA[1] - 1, 5]), altos: pasosA([950, 2060, 6], true),
  playa: pasosA([870, 2060, 7], true), gaviota_parda: pasosA([GAVIOTA_PARDA[0], GAVIOTA_PARDA[1] + 2, 7], true), almacen: pasosA(SILVESTRE), boca_gruta: pasosA([BOCA[0], BOCA[1] + 1, 7]),
  gruta_z9: pasosA([CUEVA[9].salas[0].c[0], CUEVA[9].salas[0].c[1], 9], true), gruta_z10: pasosA([CUEVA[10].salas[0].c[0], CUEVA[10].salas[0].c[1], 10], true),
  gruta_z11: pasosA([POZA_GRIS[0], POZA_GRIS[1] + 4, 11], true), rocas: pasosA([960, 2150, 7], true), escollera_bastion: pasosA(PORTAL_BASTION), vieja_pinza: pasosA(VIEJA_PINZA),
  puente_norte_por_tierra: dPuenteNorte, puente_sur_cerrado: pasoSur, puente_sur_abierto: pasoSurAbierto,
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('por monstruo', JSON.stringify(porMonstruo))
console.log(`puente: del Brezal (y ${yNorte}) a la Playa (y ${PUENTE_GIRO_Y}); poste Vigilia ${POSTE_VIGILIA} → ${LLEGADA_VIGILIA}`)
console.log(`casillas pisables sin acceso: piso 7 ${sueltas}, piso 6 ${sueltas6}; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [COSTA]: Costa de las Campanas, region 30-40 al oeste de las Marismas (tools/map-editor/scripts/construir_costa.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-COSTA-${f}`))
  console.log(`respaldo: ${resp}/${marca}-COSTA-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia-') || f === 'espinazo-sitios.json' || f === 'reservas.json') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-zones.xml'), serializeZonesXml(zx))
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
const inter = JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json')))
inter.interiores = inter.interiores.filter((i: any) => !String(i.id).startsWith('sm-'))
const pt = (p: P | [number, number]) => ({ x: p[0], y: p[1], z: (p as P)[2] ?? 7 })
inter.interiores.push(
  { id: 'sm-posada', nombre: 'Salmuera: posada La Campana Rota (Celia)', tipo: 'posada', semillas: [pt([974, 1972])], npc: [{ nombre: 'Celia', pos: pt(NPC.Celia) }], libres: [{ nombre: 'hogar de Salmuera', pos: pt(HOGAR) }] },
  { id: 'sm-remedios', nombre: 'Salmuera: salazones y remedios (Remedios)', tipo: 'tienda', semillas: [pt([984, 1986])], npc: [{ nombre: 'Remedios', pos: pt(NPC.Remedios) }] },
  { id: 'sm-calafate', nombre: 'Salmuera: varadero de Tadeo', tipo: 'tienda', semillas: [pt([1002, 1985])], npc: [{ nombre: 'Tadeo', pos: pt(NPC.Tadeo) }] },
  { id: 'sm-cartas', nombre: 'Salmuera: Casa de las Cartas (Amaro)', tipo: 'tienda', semillas: [pt([975, 1985])], npc: [{ nombre: 'Amaro', pos: pt(NPC.Amaro) }] },
)
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const AREAS: Record<string, number[]> = {   // áreas de «llegar» (x0, y0, x1, y1, z) que usan las misiones
  salmuera: [S.calleMayor.x0, 1975, 1017, 2004, 7], campanario: [S.campanario.x0, S.campanario.y0, S.campanario.x1, S.campanario.y1, 6],
  campamento: [CUEVA[9].salas[0].c[0] - 8, CUEVA[9].salas[0].c[1] - 8, CUEVA[9].salas[0].c[0] + 8, CUEVA[9].salas[0].c[1] + 8, 9],
  bolsa: [POZA_GRIS[0] - 11, POZA_GRIS[1] - 11, POZA_GRIS[0] + 11, POZA_GRIS[1] + 11, 11], rocas: [900, 2120, 1022, 2198, 7],
  gaviota_parda: [GAVIOTA_PARDA[0] - 6, GAVIOTA_PARDA[1] - 6, GAVIOTA_PARDA[0] + 6, GAVIOTA_PARDA[1] + 6, 7], atalaya: [ATALAYA.x0, ATALAYA.y0, ATALAYA.x1, ATALAYA.y1, 5],
  marca_lengua: [1018, 1990, 1040, 1999, 7], marca_atalaya: [ATALAYA.x0 - 4, ATALAYA.y0 - 4, ATALAYA.x1 + 4, ATALAYA.y1 + 4, 6], marca_cementerio: [850, 2050, 875, 2100, 7],
  marca_gruta: [BOCA[0] - 5, BOCA[1] - 5, BOCA[0] + 5, BOCA[1] + 5, 7], marca_escollera: [ESCOLLERA.x0 + 10, ESCOLLERA.y0 - 3, ESCOLLERA.x1, ESCOLLERA.y1 + 3, 7],
}
for (const [n, a] of Object.entries(AREAS)) { const c: P = [Math.floor((a[0] + a[2]) / 2), Math.floor((a[1] + a[3]) / 2), a[4]]; if (!junto(c[0], c[1], 8, (x, y) => pasos.has(k3(x, y, c[2])))) throw new Error(`área ${n} sin casillas alcanzables`) }
// la niebla de las Rocas: puntos de los Ecos de la Guarnición (Lua los crea solo dentro de la niebla) y las campanas
const NIEBLA: P[] = []
for (let i = 0; i < 400 && NIEBLA.length < 16; i++) {
  const x = 900 + Math.floor(Math.random() * 122), y = 2120 + Math.floor(Math.random() * 78)
  if (zn('rocas')(x, y) && pisableLibre(x, y, 7) && pasos.has(k3(x, y, 7)) && !NIEBLA.some(p => Math.hypot(p[0] - x, p[1] - y) < 9) && Math.hypot(x - PORTAL_BASTION[0], y - PORTAL_BASTION[1]) > 10) NIEBLA.push([x, y, 7])
}
if (NIEBLA.length < 10) throw new Error(`niebla: solo ${NIEBLA.length} puntos para los Ecos`)
construccion.costa = {
  caja: CAJA, salmuera: S, npc: NPC, hogar: HOGAR, tablon: TABLON, hoguera: HOGUERA_LONJA, rampas: RAMPAS, atalaya: ATALAYA, campo_raqueros: CAMPO_RAQUEROS, almacen: ALMACEN,
  portal_bastion: PORTAL_BASTION, escollera: ESCOLLERA, boca: BOCA, cueva: CUEVA, enlaces: ENLACES, cuerda: CUERDA, salida_cuerda: SALIDA_CUERDA, campanas: CAMPANAS_BOYA, niebla: NIEBLA,
  puente: { x: PUENTE_X, y_norte: yNorte, giro: PUENTE_GIRO_Y, roto: PUENTE_ROTO_Y }, poste_vigilia: POSTE_VIGILIA, llegada_vigilia: LLEGADA_VIGILIA, nodos: NODOS, areas: AREAS,
  zonas: ZONAS, spawns: SPAWNS.length, por_monstruo: porMonstruo, medidas, cifras,
}
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_costa.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de la Costa de las Campanas (maps/vigilia/construccion.json, sección «costa») para los scripts del servidor.\n` +
  `CostaPlano = {\n\tnpc = ${lua(NPC)},\n\thogar = ${lua(HOGAR)}, tablon = ${lua(TABLON)}, portal_bastion = ${lua(PORTAL_BASTION)}, salida_bastion = ${lua([ESCOLLERA.x0 + 2, ESCOLLERA.y0 + 1, 7])},\n` +
  `\tsilvestre = ${lua(SILVESTRE)}, vieja_pinza = ${lua(VIEJA_PINZA)}, cuerda = ${lua(CUERDA)}, salida_cuerda = ${lua(SALIDA_CUERDA)},\n` +
  `\tmuelle = ${lua([989, 1953, 7])}, poste_vigilia = ${lua(POSTE_VIGILIA)}, llegada_vigilia = ${lua(LLEGADA_VIGILIA)},\n` +
  `\tpuente = { x = ${lua(PUENTE_X)}, roto = ${PUENTE_ROTO_Y} }, campanas = ${lua(CAMPANAS_BOYA.map(([x, y]) => [x, y, 7]))}, niebla = ${lua(NIEBLA)}, rocas = ${lua(AREAS.rocas)},\n` +
  `\tareas = ${lua(AREAS)},\n\tnodos = ${lua(Object.fromEntries(Object.entries(NODOS).map(([k, v]) => [k, { item: v.item, verbo: v.verbo, nombre: v.nombre ?? '', pos: v.pos }])))},\n}\n` +
  `-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)\n` +
  `Misiones = Misiones or {}\nMisiones.NODOS = Misiones.NODOS or {}\n` +
  `for clave, n in pairs(CostaPlano.nodos) do\n\tfor _, p in ipairs(n.pos) do\n\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, nombre = n.nombre ~= "" and n.nombre or nil, pos = Position(p[1], p[2], p[3]) }\n\tend\nend\n`)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${PLANO_LUA}`)
