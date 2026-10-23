// Etapa B · cierre de las regiones 1 y 2 (23-oct; vault OT-MMO/lore/etapa-b-cierre.md). Se aplica UNA vez sobre el
// mapa fuente con [BOSQUE] y [TIERRASALTAS] (marca «[ETAPA-B-CIERRE]»), con respaldo y BFS de accesibilidad.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/cerrar_etapa_b.mts --mapa RUTA/vigilia.otbm [--seco]
//
// Trabaja sobre la carpeta de --mapa (sus vigilia-*.xml y construccion.json). Nunca sobre server/. Lo normal es correrlo
// sobre una COPIA de maps/vigilia (tools/map-editor/data/etapa-b-cierre/) y copiar el resultado a maps/vigilia solo
// para el ensayo en seco del panel.
//
//   1. B9 · Segundo piso (z9) de la Cueva de los Contrabandistas (regla K1: 1 000-3 000 casillas en 2-4 pisos; hoy 699
//      en 1). Dos escaleras desde el primer piso (K4), una sala grande de campamento (K3: «el depósito», con hoguera,
//      camastros y las cajas marcadas), dos callejones con algo al fondo (K5), luz de cueva habitada (K7) y spawns con
//      más densidad que arriba (K6/Z5). Zona 33.
//   2. B9 · Escondite de Ugra en el primer piso de la Mina de Hondahierro (z8): túnel de 2 desde el almacén y una sala
//      pequeña, zona protegida (los orcos no entran). Allí vive Ugra (npcs/vigilia.lua), misión «La galería de tiza».
//   3. B6 · Carteles en las puertas y cruces entre Vigilia, la Aldea del Molino, el Bosque, el Paso del Norte y Fuerte
//      Brasa (C15, R5), y el tablón de encargos de Vigilia (misiones.lua lo usa como «tablon:vigilia»).
// Textos de carteles SIN tildes: Canary envía el texto del mapa tal cual y el cliente pinta cp1252.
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

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'tools/map-editor/data/etapa-b-cierre/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 1618033
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (igual que construir_bosque.mts) ───────────────────────────────────────────────────────────────────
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

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
for (const marca of ['[BOSQUE]', '[TIERRASALTAS]']) if (!map.rawDescriptions.some(d => d.includes(marca))) { console.error(`${MAPA} no tiene ${marca}`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[ETAPA-B-CIERRE]'))) { console.error(`${MAPA} ya tiene [ETAPA-B-CIERRE]. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Etapa B cierre')

type P = [number, number, number]
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const k2 = (x: number, y: number) => `${x},${y}`
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const soloSuelo = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.length > 0 && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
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
type Sala = { nombre: string; c: [number, number]; r: number }
// Salas redondeadas y túneles (de ancho «ancho»), como la cueva del bosque y la mina
function excavar(salas: Sala[], tuneles: [number, number][][], ancho: number) {
  const s = new Set<string>()
  for (const sala of salas) {
    const r = Math.ceil(sala.r) + 1
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const t = Math.atan2(dy, dx), rr = sala.r * (1 + 0.12 * Math.sin(3 * t + sala.c[0]) + 0.08 * Math.sin(5 * t + sala.c[1]))
      if (Math.hypot(dx, dy) <= rr) s.add(k2(sala.c[0] + dx, sala.c[1] + dy))
    }
  }
  // ancho 3: disco de radio 1,2 en cada punto; ancho 2: bloque de 2 × 2 con puntos muy juntos (sin huecos en diagonal)
  for (const tun of tuneles) for (const [px, py] of catmull(tun, ancho >= 3 ? 0.25 : 0.05)) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++)
    if (ancho >= 3 ? Math.hypot(dx, dy) <= 1.2 : dx >= 0 && dy >= 0) s.add(k2(Math.round(px) + dx, Math.round(py) + dy))
  return s
}
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const saltos = new Map<string, P>()   // casilla con cambio de piso → adónde lleva
for (const e of construccion.escaleras ?? []) { saltos.set(e.sube.join(','), e.llega); saltos.set(e.baja.join(','), e.vuelve) }
for (const [a, b] of construccion.vigilia2?.saltos ?? []) saltos.set(a.join(','), b)
{
  const b = construccion.bosque, ta = construccion.tierras_altas
  saltos.set(b.boca.join(','), [b.rampa[0], b.rampa[1] - 1, 8]); saltos.set(b.rampa.join(','), [b.boca[0], b.boca[1] + 1, 7])
  saltos.set(ta.boca_mina.join(','), [ta.rampa_mina[0], ta.rampa_mina[1] - 1, 8]); saltos.set(ta.rampa_mina.join(','), [ta.boca_mina[0], ta.boca_mina[1] + 1, 7])
  for (const [x, y, z] of ta.enlaces_mina) { saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z]) }
}

// ══ 1. Segundo piso de la Cueva de los Contrabandistas (z9) ════════════════════════════════════════════════════
// Escaleras: 485 «stairway» (floorchange down) en el piso 8 y 1954 «ramp» (floorchange south) debajo, como la boca y
// la mina: bajar deja en (x, y - 1, 9); subir, en (x, y + 1, 8).
const ESCALERAS_CUEVA: P[] = [[1221, 1350, 8], [1254, 1321, 8]]   // galería oeste y guarida del primer piso
const SALAS9: Sala[] = [
  { nombre: 'bajada oeste', c: [1221, 1346], r: 4 },
  { nombre: 'el depósito', c: [1239, 1336], r: 8 },           // sala grande (K3): campamento con hoguera y cajas
  { nombre: 'bajada norte', c: [1255, 1317], r: 4 },
  { nombre: 'galería de las cajas', c: [1264, 1330], r: 5 },
  { nombre: 'cuarto del capataz', c: [1276, 1345], r: 4 },     // callejón (K5): el capataz y su cofre
  { nombre: 'aljibe', c: [1231, 1356], r: 4 },                 // callejón (K5): agua y ratas
]
const TUNELES9: [number, number][][] = [
  [[1221, 1346], [1229, 1340], [1239, 1336]],
  [[1239, 1336], [1248, 1326], [1255, 1317]],
  [[1255, 1317], [1262, 1322], [1264, 1330]],
  [[1264, 1330], [1252, 1334], [1239, 1336]],
  [[1264, 1330], [1272, 1337], [1276, 1345]],
  [[1239, 1336], [1235, 1347], [1231, 1356]],
]
for (const [x, y, z] of ESCALERAS_CUEVA) {
  if (!transitable(x, y, z) || !transitable(x, y + 1, z)) throw new Error(`escalera de la cueva en (${x},${y},${z}): la casilla o la de su sur no se pisan`)
  if (T(x, y, z + 1)) throw new Error(`(${x},${y},${z + 1}) ya existía`)
}
const cueva9 = excavar(SALAS9, TUNELES9, 3)
for (const [x, y] of ESCALERAS_CUEVA) { cueva9.add(k2(x, y)); cueva9.add(k2(x, y - 1)) }
for (const k of cueva9) { const [x, y] = k.split(',').map(Number); if (T(x, y, 9)) throw new Error(`(${x},${y},9) ya existía`); suelo(x, y, 9, 'cave') }
suma('cueva_z9', cueva9.size)
let cueva8 = 0
for (const t of map.tiles.values()) if (t.z === 8 && t.zones?.includes(33)) cueva8++
suma('cueva_z8', cueva8)

// ══ 2. Escondite de Ugra (mina, z8) ════════════════════════════════════════════════════════════════════════════
const ALMACEN = construccion.tierras_altas.salas_mina['8'].salas.find((s: Sala) => s.nombre === 'almacén') as Sala
// casilla de la mina más al oeste en la fila del centro del almacén: de ahí sale el túnel
let bordeX = ALMACEN.c[0]
while (T(bordeX - 1, ALMACEN.c[1], 8)) bordeX--
const ESCONDITE: Sala = { nombre: 'escondite de Ugra', c: [bordeX - 11, ALMACEN.c[1] + 4], r: 2.6 }
const tunelUgra: [number, number][] = [[bordeX, ALMACEN.c[1]], [bordeX - 5, ALMACEN.c[1] + 1], [ESCONDITE.c[0] + 2, ESCONDITE.c[1]]]
const escondite = excavar([ESCONDITE], [tunelUgra], 2)
for (const k of escondite) {
  const [x, y] = k.split(',').map(Number)
  if (T(x, y, 8)) { escondite.delete(k); continue }   // la mina que ya existe no se toca
  suelo(x, y, 8, 'cave')
}
suma('escondite_z8', escondite.size)
const UGRA: P = [ESCONDITE.c[0], ESCONDITE.c[1], 8]

mut.borderizeSelection(tocadas)

// ══ 3. Objetos ════════════════════════════════════════════════════════════════════════════════════════════════
const reservado = new Set<string>()
const reservar = (x: number, y: number, z: number, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(x + dx, y + dy, z)) }
// escaleras
for (const [x, y, z] of ESCALERAS_CUEVA) {
  poner(x, y, z, 485); poner(x, y, z + 1, 1954)
  saltos.set(k3(x, y, z), [x, y - 1, z + 1]); saltos.set(k3(x, y, z + 1), [x, y + 1, z])
  reservar(x, y, z, 1); reservar(x, y, z + 1, 2)
}
if (cambioPiso.get(485) !== 'down' || cambioPiso.get(1954) !== 'south') throw new Error('floorchange inesperado en 485/1954')
for (const s of SALAS9) reservar(s.c[0], s.c[1], 9, 1)
const interior9 = (x: number, y: number) => N4.every(([dx, dy]) => cueva9.has(k2(x + dx, y + dy)))
const libre9 = (x: number, y: number) => cueva9.has(k2(x, y)) && interior9(x, y) && !reservado.has(k3(x, y, 9)) && soloSuelo(x, y, 9)
// el depósito: hoguera, camastros, cajas con la marca (decoración: las cajas de la misión caen de los contrabandistas)
{
  const [cx, cy] = SALAS9[1].c
  const sitio = (dx: number, dy: number, id: number) => { const x = cx + dx, y = cy + dy; if (libre9(x, y)) { poner(x, y, 9, id); reservar(x, y, 9, 0); suma('deco_deposito') } }
  sitio(0, 2, 1998)                                                       // hoguera
  for (const [dx, dy] of [[-3, 3], [3, 3], [-2, 5]]) sitio(dx, dy, elegir([2515, 2516, 2517, 2518]))   // camastros
  for (const [dx, dy, id] of [[-6, -2, 2471], [-6, -1, 2471], [-5, -3, 2473], [5, -4, 2471], [6, -3, 2471], [6, -2, 2523], [4, -5, 2473], [-4, -5, 2523]] as [number, number, number][]) sitio(dx, dy, id)
}
// callejones: cofre del capataz y agua en el aljibe
{
  const [cx, cy] = SALAS9[4].c
  if (libre9(cx + 2, cy + 1)) { poner(cx + 2, cy + 1, 9, 2472); reservar(cx + 2, cy + 1, 9, 0) }   // cofre (cerrado, decoración)
  const [ax, ay] = SALAS9[5].c
  for (const [dx, dy] of [[0, 2], [1, 2], [-1, 2]]) if (libre9(ax + dx, ay + dy)) { poner(ax + dx, ay + dy, 9, 2524); reservar(ax + dx, ay + dy, 9, 0) }  // barriles de agua
}
// luz de cueva habitada (K7: 2-4 cada 100 casillas): braseros junto a la pared de cada sala
for (const s of SALAS9) for (const [dx, dy] of [[2, -2], [-2, 2]]) { const x = s.c[0] + dx, y = s.c[1] + dy; if (libre9(x, y)) { poner(x, y, 9, 2110); reservar(x, y, 9, 0); suma('braseros_z9') } }
// piedras, escombros y huesos (K8)
for (const k of cueva9) {
  const [x, y] = k.split(',').map(Number)
  if (!libre9(x, y)) continue
  const r = Math.random()
  if (r < 0.04) { poner(x, y, 9, elegir([1855, 1857, 1858])); suma('piedras_z9') }
  else if (r < 0.065) { poner(x, y, 9, azar(6475, 6487)); suma('escombros_z9') }
  else if (r < 0.075) { poner(x, y, 9, elegir([3115, 3116])); suma('huesos_z9') }
}
// escondite: zona protegida, brasero, camastro y piedras marcadas con tiza
for (const k of escondite) { const [x, y] = k.split(',').map(Number); mut.setTileFlag(x, y, 8, 1); mut.addTileZone(x, y, 8, 55) }
{
  const [cx, cy] = ESCONDITE.c
  const sitios: [number, number, number][] = [[1, -1, 2110], [-1, 1, elegir([2515, 2516])], [1, 1, 1855]]
  for (const [dx, dy, id] of sitios) if (escondite.has(k2(cx + dx, cy + dy)) && soloSuelo(cx + dx, cy + dy, 8)) poner(cx + dx, cy + dy, 8, id)
}
for (const k of cueva9) { const [x, y] = k.split(',').map(Number); mut.addTileZone(x, y, 9, 33) }

// ══ 4. Carteles y tablón (B6) ═════════════════════════════════════════════════════════════════════════════════
// Busca la casilla libre más cercana al objetivo: solo suelo, todo alrededor pisable (no estrecha un paso), fuera de
// casas, del camino y de lo reservado. Así el cartel queda al lado del camino o de la puerta, no encima.
function sitioLibre(x0: number, y0: number, z: number, radio = 5, conCamino = false, soloCamino = false): P {
  let mejor: P | null = null, dmin = 1e9
  for (let dy = -radio; dy <= radio; dy++) for (let dx = -radio; dx <= radio; dx++) {
    const x = x0 + dx, y = y0 + dy, t = T(x, y, z)
    if (!t || t.houseId || reservado.has(k3(x, y, z)) || !soloSuelo(x, y, z) || saltos.has(k3(x, y, z))) continue
    const enCamino = ['dirt', 'stone tile', 'cobblestone', 'road'].includes(brochaDe(x, y, z) ?? '')
    if (!conCamino && enCamino || soloCamino && !enCamino) continue
    // que no estreche un paso: al menos 7 de las 8 vecinas se pisan, y las 4 de los lados también
    if (N8.filter(([ax, ay]) => transitable(x + ax, y + ay, z)).length < 7 || !N4.every(([ax, ay]) => transitable(x + ax, y + ay, z))) continue
    const d = Math.hypot(dx, dy)
    if (d < dmin) { dmin = d; mejor = [x, y, z] }
  }
  if (!mejor) { if (!conCamino || soloCamino) return sitioLibre(x0, y0, z, radio, true); throw new Error(`sin sitio libre cerca de (${x0},${y0},${z})`) }
  return mejor
}
const ta = construccion.tierras_altas, b = construccion.bosque
const pf = ta.puertas_fuerte
const CARTELES: { nombre: string; cerca: P; texto: string }[] = [
  { nombre: 'Vigilia, Puerta Oeste', cerca: [1456, 1402, 7], texto: 'Vigilia, Puerta Oeste. Oeste: Camino del Molino, Aldea del Molino y Bosque del Tuerto (niveles 1 a 10). Norte, por los Talleres: Paso del Norte y Tierras Altas.' },
  { nombre: 'Aldea del Molino, este', cerca: [1412, 1394, 7], texto: 'Aldea del Molino: posada de Aldo, puesto de Mirta y tablon de encargos. Este: Vigilia. Oeste: Torre del Linde y Bosque del Tuerto.' },
  { nombre: 'Aldea del Molino, oeste', cerca: [1370, 1392, 7], texto: 'Oeste: Torre del Linde (Edda) y Bosque del Tuerto. Este: Aldea del Molino y Vigilia.' },
  { nombre: 'Cruce de la Senda del Campamento', cerca: [1233, 1402, 7], texto: 'Sur: Campamento furtivo (niveles 4 a 7). Oeste: Fortaleza de los Bandidos. Este: Torre del Linde.' },
  { nombre: 'Cruce de la Senda de la Cueva', cerca: [1249, 1402, 7], texto: 'Norte: Cueva de los Contrabandistas, dos pisos (niveles 7 a 10). Oeste: Fortaleza de los Bandidos. Este: Torre del Linde y Aldea del Molino.' },
  { nombre: 'Boca de la Cueva', cerca: [b.boca[0] + 2, b.boca[1] + 2, 7], texto: 'Cueva de los Contrabandistas. Cuidado: el segundo piso es suyo.' },
  { nombre: 'Subida al Paso del Norte', cerca: [1489, 1340, 7], texto: 'Paso del Norte. Tras el derrumbe: la Cornisa, la Lengua de Roca y Fuerte Brasa (Tierras Altas, niveles 10 a 20). Sur: Vigilia.' },
  { nombre: 'Lengua de Roca, norte', cerca: [1494, ta.paso.lengua_y0 - 2, 7], texto: 'Tierras Altas. Norte: Fuerte Brasa. Sur: Lengua de Roca, Paso del Norte y Vigilia.' },
  { nombre: 'Fuerte Brasa, puerta sur', cerca: [pf.sur[2][0] + 2, pf.sur[2][1] + 1, 7], texto: 'Fuerte Brasa: posada de Hilde, herreria de Torvald, provisiones de Greta y tablon. Sur: Paso del Norte y Vigilia.' },
  { nombre: 'Fuerte Brasa, puerta este', cerca: [pf.este[0][0] + 2, pf.este[0][1] - 1, 7], texto: 'Senda de la Mina. Este: Campamento minero de Dunmar y Mina de Hondahierro (niveles 14 a 20).' },
  { nombre: 'Fuerte Brasa, puerta norte', cerca: [pf.norte[2][0] + 2, pf.norte[2][1] - 1, 7], texto: 'Norte: Desfiladero de los Colmillos (orcos, niveles 12 a 17).' },
  { nombre: 'Fuerte Brasa, puerta oeste', cerca: [pf.oeste[0][0] - 2, pf.oeste[0][1] - 1, 7], texto: 'Senda del Trampero. Oeste: Pinar Blanco y la cabana de Osk. Noroeste: Cumbres de Escarcha.' },
  { nombre: 'Boca de la Mina', cerca: [ta.boca_mina[0] + 2, ta.boca_mina[1] + 2, 7], texto: 'Mina de Hondahierro. Tres pisos; Gorruk Rompehielos en el fondo.' },
]
const puestos: Record<string, P> = {}
for (const c of CARTELES) {
  const p = sitioLibre(c.cerca[0], c.cerca[1], c.cerca[2])
  poner(p[0], p[1], p[2], 2012, { text: c.texto }); reservar(p[0], p[1], p[2], 0); puestos[c.nombre] = p
  suma('carteles')
}
// Tablón de encargos de Vigilia (19236 «world board», como el de la Aldea): en la plaza del mercado
// 24-oct: ahora es un atril (28268) en 1510,1417 (decorar_interiores.mts §11; misiones.lua TABLONES.vigilia)
const TABLON_VIGILIA = sitioLibre(1510, 1417, 7, 6)
poner(TABLON_VIGILIA[0], TABLON_VIGILIA[1], 7, 28268); reservar(TABLON_VIGILIA[0], TABLON_VIGILIA[1], 7, 0)

// NPC nuevos (npcs/vigilia.lua) y nodos de «recoger» de las misiones memorables (misiones/datos_secundarias.lua): no
// llevan objeto en el mapa (los crea el servidor al arrancar), pero sus casillas se eligen y se comprueban aquí.
const PIA = sitioLibre(1398, 1393, 7, 6); reservar(PIA[0], PIA[1], 7, 1)
const NODOS: Record<string, P[]> = { huellas: [], jaula: [], tiza: [], grilletes: [] }
for (const [x, y] of [[1231, 1405], [1230, 1410], [1229, 1416], [1226, 1422]]) { const p = sitioLibre(x, y, 7, 3, true, true); NODOS.huellas.push(p); reservar(p[0], p[1], 7, 1) }
{ const p = sitioLibre(1218, 1441, 7, 4); NODOS.jaula.push(p); reservar(p[0], p[1], 7, 1) }
for (const [x, y] of [[1606, 1194], [1605, 1199], [1604, 1205], [1603, 1210], [1599, 1214]]) { const p = sitioLibre(x, y, 8, 3, true); NODOS.tiza.push(p); reservar(p[0], p[1], 8, 1) }
for (const [x, y] of [[1601, 1124], [1607, 1123], [1603, 1129]]) { const p = sitioLibre(x, y, 10, 3, true); NODOS.grilletes.push(p); reservar(p[0], p[1], 10, 1) }

mut.commitBatch()

// ══ 5. Spawns (se añaden a vigilia-monster.xml) ════════════════════════════════════════════════════════════════
type Spawn = { nombre: string; c: P; radio: number; n: number }
const SPAWNS: Spawn[] = []
const pisableLibre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !t.items.some(i => flags(i.id).bank) || t.items.some(i => flags(i.id).unpass || flags(i.id).avoid)) return false
  if (t.flags & 1) return false
  return !ESCALERAS_CUEVA.some(([ex, ey]) => Math.abs(ex - x) <= 2 && Math.abs(ey - y) <= 2)
}
function agregar(nombre: string, cx: number, cy: number, z: number, radio: number, n: number) {
  for (let r = 0; r <= 4; r++) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++)
    if (pisableLibre(cx + dx, cy + dy, z)) { SPAWNS.push({ nombre, c: [cx + dx, cy + dy, z], radio, n }); return }
  throw new Error(`spawn ${nombre} sin sitio cerca de (${cx},${cy},${z})`)
}
// Segundo piso: ~5 por cada 100 casillas (K6/Z5: arriba hay ~3), los saqueadores y el capataz al fondo (Z7)
{
  const S = Object.fromEntries(SALAS9.map(s => [s.nombre, s.c]))
  agregar('Saqueador', S['bajada oeste'][0], S['bajada oeste'][1] - 2, 9, 2, 2)
  agregar('Contrabandista', S['el depósito'][0] - 4, S['el depósito'][1], 9, 3, 3)
  agregar('Contrabandista', S['el depósito'][0] + 4, S['el depósito'][1] - 1, 9, 3, 3)
  agregar('Saqueador', S['el depósito'][0], S['el depósito'][1] - 4, 9, 3, 3)
  agregar('Contrabandista', S['el depósito'][0] + 1, S['el depósito'][1] + 4, 9, 3, 3)
  agregar('Rata Cavernaria', S['bajada norte'][0], S['bajada norte'][1] - 2, 9, 2, 2)
  agregar('Saqueador', S['galería de las cajas'][0], S['galería de las cajas'][1] - 2, 9, 3, 3)
  agregar('Saqueador', S['galería de las cajas'][0] + 1, S['galería de las cajas'][1] + 2, 9, 3, 3)
  agregar('Capataz del Muelle', S['cuarto del capataz'][0], S['cuarto del capataz'][1], 9, 2, 1)
  agregar('Contrabandista', S['cuarto del capataz'][0] - 1, S['cuarto del capataz'][1] - 2, 9, 2, 2)
  agregar('Rata Cavernaria', S['aljibe'][0], S['aljibe'][1], 9, 3, 3)
  agregar('Saqueador', S['aljibe'][0] + 1, S['aljibe'][1] - 2, 9, 2, 2)
}
const spawnXml: string[] = []
for (const s of SPAWNS) {
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="${s.c[2]}" radius="${s.radio}">`)
  const usados = new Set<string>()
  for (let i = 0; i < s.n; i++) {
    let puesto = false
    for (let intento = 0; intento < 60 && !puesto; intento++) {
      const dx = azar(-s.radio, s.radio), dy = azar(-s.radio, s.radio)
      if (usados.has(k2(dx, dy)) || !pisableLibre(s.c[0] + dx, s.c[1] + dy, s.c[2])) continue
      usados.add(k2(dx, dy)); puesto = true
      spawnXml.push(`\t\t<monster name="${s.nombre}" x="${dx}" y="${dy}" z="${s.c[2]}" spawntime="${s.nombre === 'Capataz del Muelle' ? 300 : 75}" />`)
    }
    if (!puesto) throw new Error(`no cupo ${s.nombre} en el spawn (${s.c})`)
  }
  spawnXml.push('\t</monster>')
}
suma('spawns_z9', SPAWNS.length); suma('monstruos_z9', SPAWNS.reduce((a, s) => a + s.n, 0))

// ══ 6. Comprobaciones ═════════════════════════════════════════════════════════════════════════════════════════
function bfs(semillas: P[]) {
  const dist = new Map<string, number>()
  const cola: P[] = []
  for (const s of semillas) { dist.set(s.join(','), 0); cola.push(s) }
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i]
    const d = dist.get(k3(x, y, z))!
    const s = saltos.get(k3(x, y, z))
    for (const v of (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]) as P[]) {
      const k = v.join(','); if (dist.has(k)) continue
      if (!transitable(...v) && !saltos.has(k)) continue
      dist.set(k, d + 1); cola.push(v)
    }
  }
  return dist
}
const fallos: string[] = []
const TEMPLO: P = [1512, 1396, 7]
const HOGUERA_FB: P = [ta.hoguera[0] + 1, ta.hoguera[1], 7]
const desdeTemplo = bfs([TEMPLO])
const desdeFuerte = bfs([HOGUERA_FB])
const alcanza = (d: Map<string, number>, p: P, ady = false) => ady ? Math.min(...N8.map(([dx, dy]) => d.get(k3(p[0] + dx, p[1] + dy, p[2])) ?? 1e9)) : (d.get(p.join(',')) ?? 1e9)
const debe = (nombre: string, d: Map<string, number>, p: P, ady = false) => { if (alcanza(d, p, ady) >= 1e9) fallos.push(`${nombre} inalcanzable (${p})`) }
if (alcanza(desdeTemplo, [1606, 1467, 7], true) >= 1e9) fallos.push('el BFS desde el templo no llega ni al faro: revisa la semilla')
for (const s of SALAS9) debe(`cueva z9: ${s.nombre}`, desdeTemplo, [s.c[0], s.c[1], 9])
for (const [x, y, z] of ESCALERAS_CUEVA) { debe('escalera de la cueva', desdeTemplo, [x, y, z]); debe('llegada de la escalera', desdeTemplo, [x, y - 1, z + 1]) }
for (const s of SPAWNS) debe(`spawn ${s.nombre}`, desdeTemplo, s.c)
debe('Ugra (escondite de la mina)', desdeFuerte, UGRA)
for (const [n, p] of Object.entries(puestos)) {
  const d = p[1] < 1300 ? desdeFuerte : desdeTemplo
  debe(`cartel «${n}» (al lado)`, d, p, true)
}
debe('tablón de Vigilia (al lado)', desdeTemplo, TABLON_VIGILIA, true)
debe('Pía', desdeTemplo, PIA)
for (const [clave, l] of Object.entries(NODOS)) for (const p of l) debe(`nodo ${clave}`, p[2] === 7 && p[1] > 1300 ? desdeTemplo : desdeFuerte, p, true)
// el escondite es zona protegida: ningún spawn de la mina debe tener casillas dentro
for (const k of escondite) { const [x, y] = k.split(',').map(Number); if (!(T(x, y, 8)!.flags & 1)) fallos.push(`escondite sin zona protegida en (${x},${y})`) }
if (cueva8 + cueva9.size < 1000) fallos.push(`la cueva tiene ${cueva8 + cueva9.size} casillas: la regla K1 pide al menos 1 000`)
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
const medidas = {
  templo_a_boca_cueva: alcanza(desdeTemplo, b.boca), templo_a_cueva_z9_deposito: alcanza(desdeTemplo, [SALAS9[1].c[0], SALAS9[1].c[1], 9]),
  templo_a_capataz: alcanza(desdeTemplo, [SALAS9[4].c[0], SALAS9[4].c[1], 9]), fuerte_a_ugra: alcanza(desdeFuerte, UGRA),
  templo_a_tablon_vigilia: alcanza(desdeTemplo, TABLON_VIGILIA, true),
}
console.log('cifras', JSON.stringify(cifras))
console.log('medidas', JSON.stringify(medidas))
console.log('carteles', JSON.stringify(puestos))
console.log('ugra', JSON.stringify(UGRA), 'pia', JSON.stringify(PIA), 'tablon_vigilia', JSON.stringify(TABLON_VIGILIA))
console.log('nodos', JSON.stringify(NODOS))
if (process.env.DEPURAR) { console.log('almacen', alcanza(desdeFuerte, [ALMACEN.c[0], ALMACEN.c[1], 8]), 'boca mina', alcanza(desdeFuerte, ta.boca_mina), 'borde', bordeX)
  for (let y = UGRA[1] - 6; y <= UGRA[1] + 4; y++) { let f = ''; for (let x = UGRA[0] - 4; x <= bordeX + 3; x++) f += !T(x, y, 8) ? ' ' : transitable(x, y, 8) ? (desdeFuerte.has(k3(x, y, 8)) ? '+' : '.') : '#'; console.log(y, f) } }
console.log(`${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 60).join('\n')); process.exit(1) }

// ══ Escribir ══════════════════════════════════════════════════════════════════════════════════════════════════
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [ETAPA-B-CIERRE]: cueva z9, escondite de Ugra, carteles y tablon de Vigilia (tools/map-editor/scripts/cerrar_etapa_b.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-ETAPA-B-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
if (!monXml.includes('</monsters>')) throw new Error('vigilia-monster.xml sin </monsters>')
fs.writeFileSync(path.join(DIR, 'vigilia-monster.xml'), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
construccion.escaleras = [...(construccion.escaleras ?? []), ...ESCALERAS_CUEVA.map(([x, y, z]) => ({ sube: [x, y, z + 1], llega: [x, y + 1, z], baja: [x, y, z], vuelve: [x, y - 1, z + 1] }))]
construccion.etapa_b_cierre = {
  escaleras_cueva: ESCALERAS_CUEVA, salas_cueva_z9: SALAS9, tuneles_cueva_z9: TUNELES9, escondite_ugra: ESCONDITE, npc: { Ugra: UGRA, 'Pía': PIA }, nodos: NODOS,
  carteles: CARTELES.map(c => ({ ...c, pos: puestos[c.nombre] })), tablon_vigilia: TABLON_VIGILIA, spawns: SPAWNS, medidas, cifras,
}
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-ETAPA-B-*`)
