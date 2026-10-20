// Genera el PUNTO DE PARTIDA del mapa de Vigilia (E2) usando los pinceles de YATME (bordes, paredes, árboles).
// El resultado es un OTBM normal: a partir de aquí se trabaja en el editor; este script NO es la fuente de verdad.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/generar_vigilia.mts [--forzar] [--plano RUTA.txt]
//
// Escribe maps/vigilia/vigilia.otbm + vigilia-{house,zones,monster,npc}.xml. Se niega a sobrescribir un mapa que
// ya existe (podría tener trabajo hecho a mano en el editor) salvo con --forzar.
// Todas las medidas y reservas están en docs/vigilia/VIGILIA_CITY_DESIGN.md: si cambias algo aquí, actualízalo.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

// jsdom vive en node_modules de yatme (dependencia de sus pruebas): los cargadores de pinceles usan DOMParser.
const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser

const { createEmptyMap, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')
const { serializeHousesXml, serializeZonesXml } = await import('../yatme/src/lib/sidecars.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const SALIDA = path.join(RAIZ, 'maps/vigilia')
const FORZAR = process.argv.includes('--forzar')
const PLANO = process.argv.includes('--plano') ? process.argv[process.argv.indexOf('--plano') + 1] : null
const Z = 7

// ── Azar determinista (las variantes de suelo/árbol de los pinceles usan Math.random) ─────────────────────────
let semilla = 20261020
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const appearancesDat = fs.readdirSync(path.join(RAIZ, 'client/otclient/data/things/1525')).find(f => f.startsWith('appearances-'))!
// protobufjs completo con el .proto de YATME (el módulo generado src/proto usa un import que solo resuelve Vite).
const protobuf = requireYatme('protobufjs')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(RAIZ, 'client/otclient/data/things/1525', appearancesDat))))
const objetos = new Map(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
const doodads: any[] = [], carpets: any[] = [], tables: any[] = []
for (const f of ['doodads.xml', 'tiny_borders.xml', 'trees.xml']) {
  const xml = leer(path.join(MAT, 'brushs', f))
  const c = parseCarpetBrushesXml(xml, nextId)
  carpets.push(...c.carpets); tables.push(...c.tables)
  doodads.push(...parseDoodadBrushesXml(xml, nextId))
}
const reg = new BrushRegistry(grounds, borders, walls, carpets, tables, doodads)
const suelo = (n: string) => { const b = reg.getBrushByName(n); if (!b) throw new Error(`pincel de suelo «${n}» no existe`); return b }
const pared = (n: string) => { const b = reg.getWallBrushByName(n); if (!b) throw new Error(`pincel de pared «${n}» no existe`); return b }
const arbol = (n: string) => { const b = reg.getDoodadBrushByName(n); if (!b) throw new Error(`doodad «${n}» no existe`); return b }

// ── Geometría ────────────────────────────────────────────────────────────────────────────────────────────────
type Rect = { x0: number; y0: number; x1: number; y1: number }
const R = (x0: number, y0: number, x1: number, y1: number): Rect => ({ x0, y0, x1, y1 })
const dentro = (r: Rect, x: number, y: number, m = 0) => x >= r.x0 - m && x <= r.x1 + m && y >= r.y0 - m && y <= r.y1 + m
const CX = 1400, CY = 1398

// Isla ~204×180: elipse con ondulación (costa orgánica). d < 1 = tierra.
function dIsla(x: number, y: number) {
  const dx = x - CX, dy = y - (CY + 0), t = Math.atan2(dy, dx)
  const f = 1 + 0.045 * Math.sin(3 * t + 1) + 0.03 * Math.sin(5 * t + 2) + 0.02 * Math.sin(9 * t + 0.5)
  return Math.hypot(dx / 102, dy / 90) / f
}
// Muralla: elipse 64×56 algo ondulada.
function dMuro(x: number, y: number) {
  const dx = x - CX, dy = y - CY, t = Math.atan2(dy, dx)
  return Math.hypot(dx / 64, dy / 56) / (1 + 0.025 * Math.sin(4 * t + 0.7))
}
// Calle de ronda: elipse 40×35 ondulada.
function dRonda(x: number, y: number) {
  const dx = x - CX, dy = y - CY, t = Math.atan2(dy, dx)
  return Math.hypot(dx / 40, dy / 35) / (1 + 0.04 * Math.sin(3 * t + 2.1))
}

// Reservas (rectángulos absolutos). Coordenadas = docs/vigilia/VIGILIA_CITY_DESIGN.md
const PLAZA = { cx: 1400, cy: 1398, r: 8 }
const RES = {
  templo:   { id: 1, nombre: 'Templo del Ultimo Faro', r: R(1393, 1370, 1407, 1384), suelo: 'white marble floor', pz: true },
  depot:    { id: 2, nombre: 'Depot y Banco',          r: R(1413, 1378, 1425, 1388), suelo: 'black marble floor', pz: true },
  mercado:  { id: 3, nombre: 'Gran Mercado',           r: R(1372, 1405, 1390, 1420), suelo: 'dark cobblestone', pz: true },
  talleres: { id: 4, nombre: 'Talleres',               r: R(1342, 1402, 1358, 1418), suelo: 'small tiled gray stone', pz: false },
  taberna:  { id: 5, nombre: 'Taberna',                r: R(1413, 1410, 1424, 1419), suelo: 'light wooden floor', pz: true },
  coliseo:  { id: 6, nombre: 'Coliseo',                r: R(1469, 1385, 1493, 1411), suelo: 'stone floor', pz: false },
  puerto:   { id: 7, nombre: 'Puerto',                 r: R(1376, 1465, 1424, 1494), suelo: 'stone floor', pz: false },
  parque:   { id: 8, nombre: 'Parque del Faro',        r: R(1382, 1318, 1418, 1336), suelo: 'grass (lush)', pz: false },
}
const ZONA_PLAZA = { id: 9, nombre: 'Plaza Central' }
const FORECOURT = R(1397, 1385, 1403, 1390)   // atrio entre la plaza y el templo

// Gran Mercado: 30 puestos 2×2 en 6 columnas × 5 filas, con pasillos de 1.
const PUESTOS: Rect[] = []
for (let fila = 0; fila < 5; fila++) for (let col = 0; col < 6; col++) {
  const x0 = RES.mercado.r.x0 + 1 + col * 3, y0 = RES.mercado.r.y0 + 1 + fila * 3
  PUESTOS.push(R(x0, y0, x0 + 1, y0 + 1))
}

// Calles: polilíneas suavizadas (Catmull-Rom) estampadas con un grosor. [puntos, radio, suelo]
type Calle = { nombre: string; pts: [number, number][]; radio: number; suelo: string; puerta?: boolean }
const CALLES: Calle[] = [
  { nombre: 'Calle del Faro (norte)', puerta: true, radio: 1.3, suelo: 'cobblestone', pts: [[1394, 1392], [1388, 1384], [1385, 1372], [1389, 1360], [1397, 1349], [1399, 1340], [1400, 1330]] },
  { nombre: 'Calle de la Arena (este)', puerta: true, radio: 1.3, suelo: 'cobblestone', pts: [[1407, 1398], [1416, 1399], [1428, 1397], [1440, 1401], [1452, 1398], [1462, 1398], [1467, 1398]] },
  { nombre: 'Calle del Muelle (sur)', puerta: true, radio: 1.3, suelo: 'cobblestone', pts: [[1400, 1405], [1403, 1418], [1402, 1430], [1397, 1442], [1400, 1456], [1400, 1466]] },
  { nombre: 'Calle de Poniente (oeste)', puerta: true, radio: 1.3, suelo: 'cobblestone', pts: [[1393, 1396], [1381, 1394], [1368, 1388], [1352, 1391], [1338, 1394], [1333, 1395]] },
  // Callejones del anillo exterior (entre la ronda y la muralla), sin salida a puertas
  { nombre: 'Callejón del Noreste', radio: 0.8, suelo: 'cobblestone', pts: [[1426, 1374], [1432, 1368], [1436, 1364]] },
  { nombre: 'Callejón del Sureste', radio: 0.8, suelo: 'cobblestone', pts: [[1428, 1422], [1433, 1429], [1437, 1435]] },
  { nombre: 'Callejón del Suroeste', radio: 0.8, suelo: 'cobblestone', pts: [[1372, 1424], [1367, 1431], [1363, 1437]] },
  { nombre: 'Callejón del Noroeste', radio: 0.8, suelo: 'cobblestone', pts: [[1373, 1372], [1366, 1365], [1362, 1360]] },
  // Caminos de tierra fuera de la muralla
  { nombre: 'Camino del Coliseo', puerta: true, radio: 1.3, suelo: 'dirt', pts: [[1467, 1398], [1469, 1398], [1471, 1398]] },
  { nombre: 'Camino de Poniente', puerta: true, radio: 1.3, suelo: 'dirt', pts: [[1333, 1395], [1326, 1398], [1314, 1396], [1306, 1400]] },
]
function catmull(pts: [number, number][], paso = 0.1): [number, number][] {
  const out: [number, number][] = []
  const P = [pts[0], ...pts, pts[pts.length - 1]]
  for (let i = 1; i < P.length - 2; i++) {
    for (let t = 0; t < 1; t += paso) {
      const [p0, p1, p2, p3] = [P[i - 1], P[i], P[i + 1], P[i + 2]]
      const f = (a: number, b: number, c: number, d: number) =>
        0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t)
      out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])])
    }
  }
  out.push(pts[pts.length - 1])
  return out
}

// ── Celdas: primero un plano lógico (qué suelo va en cada casilla), luego se pinta ─────────────────────────────
const X0 = 1288, X1 = 1512, Y0 = 1298, Y1 = 1500
const plano = new Map<string, string>()   // clave → nombre de pincel de suelo
const tipo = new Map<string, string>()    // clave → categoría para el plano ASCII y las comprobaciones
const k = (x: number, y: number) => `${x},${y}`
const poner = (x: number, y: number, s: string, t: string) => { plano.set(k(x, y), s); tipo.set(k(x, y), t) }

// Bahía del puerto: media elipse abierta al sur
const enBahia = (x: number, y: number) => y >= 1474 && Math.hypot((x - 1400) / 20, (y - 1494) / 24) < 1
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) {
  const d = dIsla(x, y)
  if (d >= 1 || enBahia(x, y)) poner(x, y, 'sea', '~')
  else if (d > 0.94) poner(x, y, 'sand', ':')
  else poner(x, y, 'grass', '.')
}
// Calle de ronda
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) {
  const d = dRonda(x, y)
  if (Math.abs(d - 1) < 0.028) poner(x, y, 'cobblestone', '=')
}
// Calles
const callesCasillas = new Set<string>()
const callesPuerta = new Set<string>()   // solo las calles que cruzan la muralla (abren una puerta)
for (const c of CALLES) {
  for (const [px, py] of catmull(c.pts)) {
    const r = Math.ceil(c.radio)
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const x = Math.round(px + dx), y = Math.round(py + dy)
      if (Math.hypot(x - px, y - py) <= c.radio) {
        poner(x, y, c.suelo, c.suelo === 'dirt' ? '_' : '='); callesCasillas.add(k(x, y))
        if (c.puerta) callesPuerta.add(k(x, y))
      }
    }
  }
}
for (const key of plano.keys()) if (tipo.get(key) === '=') callesCasillas.add(key)
// Plaza y atrio
for (let y = PLAZA.cy - PLAZA.r; y <= PLAZA.cy + PLAZA.r; y++) for (let x = PLAZA.cx - PLAZA.r; x <= PLAZA.cx + PLAZA.r; x++)
  if (Math.hypot(x - PLAZA.cx, y - PLAZA.cy) <= PLAZA.r + 0.3) poner(x, y, 'gray stone tiles', 'P')
for (let y = FORECOURT.y0; y <= FORECOURT.y1; y++) for (let x = FORECOURT.x0; x <= FORECOURT.x1; x++) poner(x, y, 'gray stone tiles', 'P')
// Reservas
const LETRA: Record<string, string> = { templo: 'T', depot: 'D', mercado: 'M', talleres: 'W', taberna: 'B', coliseo: 'C', puerto: 'H', parque: 'p' }
for (const [n, res] of Object.entries(RES)) {
  const r = res.r
  for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) {
    if (n === 'puerto' || n === 'coliseo') continue   // se dibujan aparte
    poner(x, y, res.suelo, LETRA[n])
  }
}
for (const p of PUESTOS) for (let y = p.y0; y <= p.y1; y++) for (let x = p.x0; x <= p.x1; x++) poner(x, y, 'light tiled stone floor', 'm')
// Coliseo: graderío de piedra (elipse 12×13) con arena de tierra en el centro
{
  const r = RES.coliseo.r, cx = (r.x0 + r.x1) / 2, cy = (r.y0 + r.y1) / 2
  for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) {
    const e = Math.hypot((x - cx) / 12.5, (y - cy) / 13.5)
    if (e <= 0.62) poner(x, y, 'sand', 'a')
    else if (e <= 1) poner(x, y, 'dark stone floor', 'C')
  }
}
// Puerto: malecón de piedra, dos muelles de madera y un espigón transversal
{
  for (let y = 1467; y <= 1473; y++) for (let x = 1378; x <= 1422; x++) if (dIsla(x, y) < 1) poner(x, y, 'gray stone tiles', 'H')
  for (let y = 1474; y <= 1488; y++) for (const x of [1390, 1391, 1408, 1409]) poner(x, y, 'wooden floor', 'h')
  for (let x = 1390; x <= 1409; x++) for (const y of [1487, 1488]) poner(x, y, 'wooden floor', 'h')
}

// Muralla: borde interior de la elipse de la muralla, sin cortar calles (las puertas son los cruces)
const muro = new Set<string>()
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) {
  if (dMuro(x, y) > 1) continue
  const fuera = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([dx, dy]) => dMuro(x + dx, y + dy) > 1)
  if (!fuera || callesPuerta.has(k(x, y))) continue
  // Todo el anillo es muralla salvo las puertas: si un callejón llegaba hasta aquí, la muralla lo corta.
  if (tipo.get(k(x, y)) !== '.') { poner(x, y, 'grass', '.'); callesCasillas.delete(k(x, y)) }
  muro.add(k(x, y))
}
const puertas = new Set<string>()
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) {
  if (dMuro(x, y) > 1) continue
  const fuera = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([dx, dy]) => dMuro(x + dx, y + dy) > 1)
  if (fuera && callesPuerta.has(k(x, y))) puertas.add(k(x, y))
}

// ── Lotes: 8 sedes de gremio (10×9) y 44 casas (5×5 … 7×6), mezcladas por toda la ciudad ───────────────────────
type Lote = { id: number; nombre: string; r: Rect; gremio: boolean; entrada: [number, number] }
const lotes: Lote[] = []
const ocupado = (x: number, y: number) => {
  const t = tipo.get(k(x, y))
  return t !== '.' || muro.has(k(x, y))
}
function cabe(r: Rect, dentroMuralla: boolean): [number, number] | null {
  for (let y = r.y0 - 1; y <= r.y1 + 1; y++) for (let x = r.x0 - 1; x <= r.x1 + 1; x++) {
    if (ocupado(x, y)) return null
    if (dentroMuralla ? dMuro(x, y) > 0.95 : dMuro(x, y) < 1.06 || dIsla(x, y) > 0.9) return null
  }
  // Necesita calle a 1-2 casillas de un lado: la entrada es la casilla del borde más cercana a la calle
  for (let dist = 2; dist <= 3; dist++) {
    const lados: [number, number, number, number][] = []
    for (let x = r.x0; x <= r.x1; x++) { lados.push([x, r.y1 + dist, x, r.y1 + 1]); lados.push([x, r.y0 - dist, x, r.y0 - 1]) }
    for (let y = r.y0; y <= r.y1; y++) { lados.push([r.x1 + dist, y, r.x1 + 1, y]); lados.push([r.x0 - dist, y, r.x0 - 1, y]) }
    const centro = lados.sort((a, b) => Math.hypot(a[2] - (r.x0 + r.x1) / 2, a[3] - (r.y0 + r.y1) / 2) - Math.hypot(b[2] - (r.x0 + r.x1) / 2, b[3] - (r.y0 + r.y1) / 2))
    for (const [sx, sy, ex, ey] of centro) if (callesCasillas.has(k(sx, sy))) return [ex, ey]
  }
  return null
}
const candidatos: [number, number][] = []
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) candidatos.push([x, y])
for (let i = candidatos.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [candidatos[i], candidatos[j]] = [candidatos[j], candidatos[i]] }
const TAMANOS: [number, number][] = [[5, 5], [6, 5], [5, 6], [6, 6], [7, 5], [7, 6]]
function colocar(n: number, gremio: boolean, base: number, prefijo: string) {
  let hechos = 0
  for (const dentroMuralla of [true, false]) {
    for (const [x, y] of candidatos) {
      if (hechos >= n) return
      const [w, h] = gremio ? [10, 9] : TAMANOS[(x * 7 + y * 13) % TAMANOS.length]
      const r = R(x, y, x + w - 1, y + h - 1)
      const entrada = cabe(r, dentroMuralla)
      if (!entrada) continue
      hechos++
      const id = base + hechos
      lotes.push({ id, nombre: `${prefijo} ${String(hechos).padStart(2, '0')} (reserva)`, r, gremio, entrada })
      for (let yy = r.y0; yy <= r.y1; yy++) for (let xx = r.x0; xx <= r.x1; xx++) poner(xx, yy, gremio ? 'dark wooden floor' : 'wooden floor', gremio ? 'G' : 'c')
      // La entrada (frente a la calle) se pavimenta para que quede unida a la calle
      poner(entrada[0], entrada[1], 'cobblestone', '=')
    }
  }
  if (hechos < n) throw new Error(`solo cupieron ${hechos}/${n} ${prefijo}`)
}
// Mezcla: gremios y casas compiten por los mismos candidatos barajados (gremios primero porque son más grandes)
colocar(8, true, 100, 'Sede de gremio')
colocar(44, false, 0, 'Casa')

// Árboles: parque denso, campo disperso (solo en hierba libre y lejos de calles)
const arboles: [number, number, string][] = []
for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) {
  const t = tipo.get(k(x, y))
  const libre = (t === '.' || t === 'p') && !muro.has(k(x, y)) && !callesCasillas.has(k(x, y))
  if (!libre) continue
  let cerca = false
  for (let dy = -2; dy <= 2 && !cerca; dy++) for (let dx = -2; dx <= 2; dx++) {
    const u = tipo.get(k(x + dx, y + dy))
    if (u && u !== '.' && u !== 'p' && u !== ':') { cerca = true; break }
  }
  if (cerca) continue
  const azar = Math.random()
  if (t === 'p' && azar < 0.10) arboles.push([x, y, 'green trees'])
  else if (t === '.' && dMuro(x, y) > 1.08 && azar < 0.035) arboles.push([x, y, azar < 0.012 ? 'birch trees' : 'green trees'])
}

// ── Comprobaciones del plano ─────────────────────────────────────────────────────────────────────────────────
const errores: string[] = []
for (const [n, res] of Object.entries(RES)) {
  const r = res.r
  for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) {
    if (n === 'puerto') continue
    if (dIsla(x, y) > 0.94) { errores.push(`${n}: (${x},${y}) cae en playa/mar`); break }
  }
}
// La muralla debe cerrar: desde la plaza solo se sale por las puertas (BFS en 4 direcciones).
{
  const visto = new Set<string>([k(PLAZA.cx, PLAZA.cy)]), cola: [number, number][] = [[PLAZA.cx, PLAZA.cy]]
  while (cola.length) {
    const [x, y] = cola.pop()!
    if (dMuro(x, y) > 1.15) { errores.push(`la muralla tiene un hueco: se sale por (${x},${y})`); break }
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nk = k(x + dx, y + dy)
      if (!visto.has(nk) && !muro.has(nk) && !puertas.has(nk)) { visto.add(nk); cola.push([x + dx, y + dy]) }
    }
  }
}
if (errores.length) { console.error(errores.slice(0, 20).join('\n')); process.exit(1) }

// ── Pintar con los pinceles de YATME ─────────────────────────────────────────────────────────────────────────
const map = createEmptyMap()
Object.assign(map, {
  version: 2, width: 2048, height: 2048,
  description: 'Vigilia (OT-MMO): base generada por tools/map-editor/scripts/generar_vigilia.mts',
  rawDescriptions: ['Vigilia (OT-MMO): base generada por tools/map-editor/scripts/generar_vigilia.mts'],
  spawnFile: 'vigilia-monster.xml', npcFile: 'vigilia-npc.xml', houseFile: 'vigilia-house.xml', zoneFile: 'vigilia-zones.xml',
  towns: [{ id: 1, name: 'Vigilia', templeX: 1400, templeY: 1377, templeZ: Z }],
})
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia')
const posiciones: { x: number; y: number; z: number }[] = []
for (const [key, s] of plano) {
  const [x, y] = key.split(',').map(Number)
  mut.setTileItems(x, y, Z, [{ id: reg.pickRandomItem(suelo(s)) }])
  posiciones.push({ x, y, z: Z })
}
mut.borderizeSelection(posiciones)
const muro_ = pared('stone wall')
for (const key of muro) { const [x, y] = key.split(',').map(Number); mut.paintWall(x, y, Z, muro_) }
for (const [x, y, n] of arboles) mut.paintDoodad(x, y, Z, arbol(n))
// Banderas de zona protegida, zonas de reserva y casas
const PZ = 1
for (const res of Object.values(RES)) {
  const r = res.r
  for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) {
    if (!map.tiles.has(tileKey(x, y, Z))) continue
    mut.addTileZone(x, y, Z, res.id)
    if (res.pz) mut.setTileFlag(x, y, Z, PZ)
  }
}
for (const [key, t] of tipo) if (t === 'P') { const [x, y] = key.split(',').map(Number); mut.addTileZone(x, y, Z, ZONA_PLAZA.id); mut.setTileFlag(x, y, Z, PZ) }
PUESTOS.forEach((p, i) => { for (let y = p.y0; y <= p.y1; y++) for (let x = p.x0; x <= p.x1; x++) mut.addTileZone(x, y, Z, 101 + i) })
for (const l of lotes) for (let y = l.r.y0; y <= l.r.y1; y++) for (let x = l.r.x0; x <= l.r.x1; x++) mut.setTileHouseId(x, y, Z, l.id)
mut.commitBatch()

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
fs.mkdirSync(SALIDA, { recursive: true })
const destino = path.join(SALIDA, 'vigilia.otbm')
if (fs.existsSync(destino) && !FORZAR) { console.error(`${destino} ya existe (¿trabajo del editor?). Usa --forzar para pisarlo.`); process.exit(1) }
const bytes = await serializeOtbm(map)
fs.writeFileSync(destino, bytes)
const casas = lotes.map(l => ({
  id: l.id, name: l.nombre, entryX: l.entrada[0], entryY: l.entrada[1], entryZ: Z,
  rent: (l.r.x1 - l.r.x0 + 1) * (l.r.y1 - l.r.y0 + 1) * (l.gremio ? 20 : 10), townId: 1,
  size: (l.r.x1 - l.r.x0 + 1) * (l.r.y1 - l.r.y0 + 1), clientId: 0, guildhall: l.gremio, beds: 0,
}))
fs.writeFileSync(path.join(SALIDA, 'vigilia-house.xml'), serializeHousesXml(casas as any))
const zonas = [...Object.values(RES).map(r => ({ id: r.id, name: r.nombre })), { id: ZONA_PLAZA.id, name: ZONA_PLAZA.nombre },
  ...PUESTOS.map((_, i) => ({ id: 101 + i, name: `Mercado puesto ${String(i + 1).padStart(2, '0')}` }))]
fs.writeFileSync(path.join(SALIDA, 'vigilia-zones.xml'), serializeZonesXml(zonas))
fs.writeFileSync(path.join(SALIDA, 'vigilia-monster.xml'), '<?xml version="1.0"?>\n<monsters />\n')
fs.writeFileSync(path.join(SALIDA, 'vigilia-npc.xml'), '<?xml version="1.0"?>\n<npcs />\n')
fs.writeFileSync(path.join(SALIDA, 'reservas.json'), JSON.stringify({
  plaza: PLAZA, atrio: FORECOURT, templo_pos: [1400, 1377, Z],
  reservas: Object.fromEntries(Object.entries(RES).map(([n, r]) => [n, { zona: r.id, nombre: r.nombre, ...r.r, pz: r.pz }])),
  puestos: PUESTOS.map((p, i) => ({ zona: 101 + i, ...p })),
  lotes: lotes.map(l => ({ casa: l.id, nombre: l.nombre, gremio: l.gremio, ...l.r, entrada: l.entrada })),
  puertas: [...puertas], calles: CALLES.map(c => ({ nombre: c.nombre, puntos: c.pts })),
}, null, 1))

let n = 0; for (const t of map.tiles.values()) n += t.items.length
console.log(`${destino}: ${bytes.length} bytes, ${map.tiles.size} casillas, ${n} objetos, ${muro.size} tramos de muralla, ` +
  `${puertas.size} casillas de puerta, ${arboles.length} árboles, ${lotes.filter(l => l.gremio).length} sedes de gremio, ` +
  `${lotes.filter(l => !l.gremio).length} casas (${lotes.filter(l => dMuro(l.r.x0, l.r.y0) > 1).length} fuera de la muralla)`)

if (PLANO) {   // plano ASCII 1:2 para la documentación
  const filas: string[] = []
  for (let y = Y0; y <= Y1; y += 2) {
    let f = ''
    for (let x = X0; x <= X1; x += 2) {
      const key = k(x, y)
      const lote = lotes.find(l => dentro(l.r, x, y))
      f += muro.has(key) ? '#' : lote ? (lote.gremio ? 'G' : 'c') : (tipo.get(key) ?? ' ')
    }
    filas.push(f.replace(/\s+$/, ''))
  }
  fs.writeFileSync(PLANO, filas.join('\n') + '\n')
  console.log(`plano: ${PLANO}`)
}
