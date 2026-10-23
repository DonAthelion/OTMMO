// SEPARA LA REGIÓN 3 (Marismas de Cenagal) de las regiones 1-2: desplaza hacia el sur todo lo que está al sur de la Calzada
// Vieja y construye en el hueco el TRAMO DE TRÁNSITO (la Calzada Vieja sigue por tierra, bosque → marisma).
// Decisión del 23-oct: 300-600 casillas de camino entre la región 2/Vigilia y Juncobruma (≈ 2-3 min a pie).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/mover_cenagal.mts [--dy 450] [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// Por qué un script de DESPLAZAMIENTO y no «regenerar con construir_cenagal.mts + offset»: el mapa publicado ya lleva el
// pulido posterior a construir_cenagal (extremos de muro, tronos, orientaciones, plantas altas…) y construir_cenagal.mts
// se niega a correr sobre un mapa que ya tiene [CENAGAL]. Mover las casillas conserva ese trabajo. Si algún día se
// reconstruye desde cero: correr construir_cenagal.mts (coordenadas ORIGINALES) y después este script (mismo --dy).
//
// Qué mueve (dy casillas al sur, dx = 0):
//   · TODA casilla con y >= CORTE (1517), de cualquier piso, salvo la plataforma de la Calzada (x 1398-1402, y <= 1520),
//     que se queda: es el puente sobre la ría y la Torre del Peaje (región 2) también se quedan.
//   · vigilia-monster.xml (centros de spawn con y >= CORTE), vigilia-interiores.json (jb-*), construccion.json
//     («cenagal») y server/scripts/cenagal/plano.lua (generado).
// Qué construye: el tramo de la Calzada en y 1521 .. 1520+dy (suelo, orilla, vegetación; sin NPC, spawns ni misiones),
// zona 60 «Calzada Vieja». Termina en la pasarela de Juncobruma (que ahora empieza en y = 1521+dy).
// Evita la franja de instancias (x/y 4096-6143): con dy = 450 lo más al sur queda en y ≈ 2206.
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

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const DY = Number(arg('--dy') ?? 450)
const CORTE = 1517
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`) || (SALIDA && SALIDA.includes(`${path.sep}server${path.sep}`))) throw new Error('nunca sobre server/')
if (!Number.isInteger(DY) || DY < 300 || DY > 600) throw new Error('--dy debe estar entre 300 y 600')
const PLANO_LUA = path.join(RAIZ, 'server/scripts/cenagal/plano.lua')

let semilla = 20261024
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const leer = (p: string) => fs.readFileSync(p, 'utf8')

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const t = [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === 'type')?.getAttribute('value')
  if (!t) continue
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  for (const i of ids) tipoItem.set(i, t)
}
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
const reg = new BrushRegistry(grounds, borders, walls, [], [], [])
const gb = (n: string) => reg.getBrushByName(n) ?? (() => { throw new Error(`suelo «${n}»`) })()

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL]'))) throw new Error('el mapa no tiene [CENAGAL]')
if (map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-SEPARADA'))) throw new Error('la región 3 ya está separada. Restaura un respaldo.')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const enPlataforma = (x: number, y: number) => x >= 1398 && x <= 1402 && y <= 1520

// 1. Desplazar las casillas
const mover: any[] = []
for (const t of map.tiles.values()) if (t.y >= CORTE && !enPlataforma(t.x, t.y)) mover.push(t)
for (const t of mover) map.tiles.delete(tileKey(t.x, t.y, t.z))
let maxY = 0, minX = 1e9, maxX = 0
for (const t of mover) {
  t.y += DY; maxY = Math.max(maxY, t.y); minX = Math.min(minX, t.x); maxX = Math.max(maxX, t.x)
  const k = tileKey(t.x, t.y, t.z)
  if (map.tiles.has(k)) throw new Error(`choque al mover a ${k}`)
  map.tiles.set(k, t)
}
console.log(`casillas movidas: ${mover.length} (x ${minX}-${maxX}, y hasta ${maxY})`)
if (maxY >= 4096) throw new Error('invade la franja de instancias (4096+)')
for (const t of map.towns) if (t.templeY >= CORTE) throw new Error('un pueblo cae en la zona movida')
if (map.waypoints.length) throw new Error('hay waypoints: revisar')
const nMovidas = mover.length
const y0Gap = 1521, y1Gap = 1520 + DY      // filas del tramo nuevo (la pasarela de Juncobruma empieza en y1Gap + 1)

// 2. El tramo de tránsito
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Tramo de la Calzada Vieja')
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, esc: number, s: number) => {
  const fx = x / esc, fy = y / esc, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
  const a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s)
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
}
const fbm = (x: number, y: number, s: number) => 0.6 * ruido(x, y, 9, s) + 0.3 * ruido(x, y, 4, s + 7) + 0.1 * ruido(x, y, 2, s + 13)
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]

// eje de la calzada: serpentea (amplitud ≈14) con pendiente máxima de 1 columna por fila; empieza y acaba en x = 1400
const eje = new Map<number, number>()
{
  let c = 1400
  for (let y = y0Gap; y <= y1Gap; y++) {
    const t = (y - y0Gap) / (y1Gap - y0Gap)
    const env = Math.min(1, t * 8, (1 - t) * 8)                       // sale recta del puente y llega recta a la pasarela
    const objetivo = 1400 + Math.round(env * 14 * Math.sin(t * Math.PI * 3) + env * 4 * Math.sin(t * Math.PI * 7 + 1))
    c += Math.max(-1, Math.min(1, objetivo - c))
    eje.set(y, c)
  }
  if (eje.get(y1Gap) !== 1400) throw new Error(`el eje acaba en x = ${eje.get(y1Gap)}, no en 1400`)
}
const trTipo = (y: number) => (y - y0Gap) / (y1Gap - y0Gap)
// tierra: a cada lado del eje, ancho variable (orilla irregular); al final se estrecha hasta ser una calzada elevada sobre la marisma
const tierra = new Set<string>()
const ancho = (lado: number, y: number) => { const t = trTipo(y), f = fbm(lado, y, 100 + lado); return 17 + 22 * f - (t > 0.85 ? (t - 0.85) / 0.15 * 12 : 0) }
for (let y = y0Gap; y <= y1Gap; y++) {
  const c = eje.get(y)!, t = trTipo(y)
  const ini = t < 0.04 ? 0.6 + t / 0.04 * 0.4 : 1          // la orilla norte (junto al puente) arranca estrecha
  const wi = ancho(1, y) * ini, wd = ancho(2, y) * ini
  for (let x = Math.floor(c - wi) - 3; x <= Math.ceil(c + wd) + 3; x++) {
    const wob = (ruido(x, y, 5, 107) - 0.5) * 5            // orilla quebrada
    const lado = Math.abs(x - c)
    if (lado + wob <= (x < c ? wi : wd)) tierra.add(`${x},${y}`)
  }
  for (let x = c - 4; x <= c + 4; x++) tierra.add(`${x},${y}`)   // el eje y su margen son siempre tierra
}
const dEje = (x: number, y: number) => Math.abs(x - eje.get(y)!)
const enTierra = (x: number, y: number) => tierra.has(`${x},${y}`)
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const AGUA = new Set(['swamp', 'dark swamp', 'sea'])
const plano = new Map<string, string>()
for (const k of tierra) {
  const [x, y] = k.split(',').map(Number)
  const existente = T(x, y, 7)
  if (existente) {   // solapa con casillas ya movidas: solo se pisa el mar; el resto (orilla, pasarela) se respeta
    const g = existente.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id))
    if (g && reg.getBrushForItem(g.id)?.name !== 'sea') continue
  }
  const t = trTipo(y), n = fbm(x, y, 11), m = ruido(x, y, 5, 17), d = dEje(x, y)
  let s: string
  if (d <= 1) {   // la calzada: adoquín viejo con huecos, luego adoquín y tablones alternos, al final todo tablones
    const bloque = Math.floor((y - y0Gap) / 10)
    if (t < 0.4) s = hash(x, y, 5) < 0.12 ? 'dirt mud' : 'cobblestone'
    else if (t < 0.7) s = bloque % 2 === 0 ? 'cobblestone' : 'wooden floor'
    else s = 'wooden floor'
  } else {
    const umbralAgua = d <= 3 ? 9 : 0.9 - Math.max(0, t - 0.3) * 0.5   // nunca agua pegada a la calzada
    if (t < 0.3) s = n > 0.86 && d > 3 ? 'swamp' : m < 0.85 ? 'grass' : 'dirt mud'
    else if (t < 0.65) s = n > umbralAgua ? 'swamp' : m < 0.6 ? 'grass' : m < 0.85 ? 'dirt mud' : 'muddy floor'
    else s = n > umbralAgua ? (n > 0.82 ? 'dark swamp' : 'swamp') : m < 0.35 ? 'grass' : m < 0.8 ? 'dirt mud' : 'muddy floor'
    // la orilla del tramo: barro arenoso donde el vecino no es tierra
    if (!AGUA.has(s) && N8.some(([dx, dy]) => !enTierra(x + dx, y + dy))) s = 'muddy sand'
  }
  plano.set(k, s)
}
let nSuelo = 0
for (const [k, s] of plano) { const [x, y] = k.split(',').map(Number); suelo(x, y, s); nSuelo++ }
// el mar alrededor (3 casillas): para que la orilla lleve sus bordes; combinar_mundo.py pone el resto hasta 14
let nMar = 0
for (const k of plano.keys()) {
  const [x, y] = k.split(',').map(Number)
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) {
    const a = x + dx, b = y + dy
    if (b < y0Gap || b > y1Gap || enTierra(a, b) || T(a, b, 7)) continue
    suelo(a, b, 'sea'); nMar++
  }
}
// vegetación: árboles (norte) → mangles y cañas (sur); nada que bloquee a menos de 4 del eje
const ARBOLES = [3614, 3615, 3617, 3621, 3622, 3619], MANGLES = [5391, 5392, 5394, 3616, 5396, 5398], CANAS = [3688, 3689, 3693]
const DECO_N = [6217, 6218, 6215, 21935, 6217, 4579], DECO_S = [21935, 6215, 4579, 1855, 6218]
const cuenta: Record<string, number> = {}
const suma = (k: string) => { cuenta[k] = (cuenta[k] ?? 0) + 1 }
const poner = (x: number, y: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, 7, { id }) }
const cercaAgua = (x: number, y: number) => N8.some(([dx, dy]) => AGUA.has(plano.get(`${x + dx},${y + dy}`) ?? ''))
for (const [k, s] of plano) {
  const [x, y] = k.split(',').map(Number), t = trTipo(y), d = dEje(x, y), r = Math.random()
  if (AGUA.has(s) || d <= 3) continue
  const libre = d >= 4
  if (t < 0.5) {
    const pArbol = Math.max(0.02, 0.11 * (1 - t / 0.5))
    if (libre && r < pArbol) { poner(x, y, elegir(ARBOLES)); suma('arboles') }
    else if (t > 0.3 && libre && r < pArbol + 0.03) { poner(x, y, elegir(MANGLES)); suma('mangles') }
    else if (r < 0.34) { poner(x, y, elegir(DECO_N)); suma('deco') }
  } else {
    if (libre && cercaAgua(x, y) && r < 0.07) { poner(x, y, elegir(CANAS)); suma('canas') }
    else if (libre && r < 0.02 + 0.06 * t) { poner(x, y, elegir(MANGLES)); suma('mangles') }
    else if (r < 0.38) { poner(x, y, elegir(DECO_S)); suma('deco') }
  }
}
mut.borderizeSelection(tocadas)
for (const k of plano.keys()) { const [x, y] = k.split(',').map(Number); mut.addTileZone(x, y, 7, 60) }   // zona 60 «Calzada Vieja»
console.log(`tramo: ${nSuelo} casillas de tierra/agua, ${nMar} de mar de orilla; ${JSON.stringify(cuenta)}`)

// 3. Comprobaciones: BFS desde el templo (4 vecinos, como las de construir_cenagal.mts)
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
const TEMPLO = [1512, 1397, 7]
const pasos = new Map<string, number>([[TEMPLO.join(','), 0]])
{
  const cola = [TEMPLO]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i], p = pasos.get(`${x},${y},${z}`)!
    for (const [dx, dy] of N4) { const v = [x + dx, y + dy, z], kv = v.join(','); if (!pasos.has(kv) && transitable(v[0], v[1], v[2])) { pasos.set(kv, p + 1); cola.push(v) } }
  }
}
const fallos: string[] = []
const lleg = (n: string, p: number[], ady = false) => {
  const m = ady ? Math.min(...N8.map(([dx, dy]) => pasos.get(`${p[0] + dx},${p[1] + dy},${p[2]}`) ?? 1e9)) : (pasos.get(p.join(',')) ?? 1e9)
  if (m >= 1e9) fallos.push(`${n} (${p}) inalcanzable`)
  return m
}
const medidas: Record<string, number> = {}
medidas.embarcadero = lleg('embarcadero', [1400, 1486, 7])
medidas.torre = lleg('puerta de la torre', [1398, 1502, 7])
medidas.fin_puente = lleg('fin del puente', [1400, 1520, 7])
medidas.entrada_tramo = lleg('inicio del tramo', [1400, 1521, 7])
medidas.salida_tramo = lleg('fin del tramo', [eje.get(y1Gap)!, y1Gap, 7])
medidas.llegada_juncobruma = lleg('llegada a Juncobruma', [1400, 1521 + DY, 7])
for (let y = 1487; y <= y1Gap; y++) { const c = y <= 1520 ? 1400 : eje.get(y)!; for (const x of [c - 1, c, c + 1]) if (!transitable(x, y, 7)) fallos.push(`calzada: (${x},${y}) no se pisa`) }

// 4. Desplazar los archivos laterales y los puntos de las Lua
const sy = (v: number) => v >= CORTE ? v + DY : v
const mueveJson = (v: any, clave = ''): any => {
  if (Array.isArray(v)) {
    if (clave !== 'x' && v.length > 0 && v.every(n => typeof n === 'number')) {
      if (v.length === 2 || v.length === 3) return [v[0], sy(v[1]), ...v.slice(2)]
      if (v.length === 5) return [v[0], sy(v[1]), v[2], sy(v[3]), v[4]]
    }
    return v.map(e => mueveJson(e, clave))
  }
  if (v && typeof v === 'object') {
    const o: any = {}
    for (const [k, x] of Object.entries(v)) o[k] = (typeof x === 'number' && ['y', 'y0', 'y1', 'cy'].includes(k)) ? sy(x) : mueveJson(x, k)
    return o
  }
  return v
}
const luaMover = (s: string) => s
  .replace(/\{ (\d+), (\d+), (\d+), (\d+), (\d+) \}/g, (m, a, b, c, d, e) => +a > 1100 && +a < 1700 && +e <= 10 ? `{ ${a}, ${sy(+b)}, ${c}, ${sy(+d)}, ${e} }` : m)
  .replace(/\{ (\d+), (\d+), (\d+) \}/g, (m, a, b, c) => +a > 1100 && +a < 1700 && +c <= 10 ? `{ ${a}, ${sy(+b)}, ${c} }` : m)

const monXml = leer(path.join(DIR, 'vigilia-monster.xml'))
let spawnsMovidos = 0
const monNuevo = monXml.replace(/(<monster centerx="\d+" centery=")(\d+)(" centerz="\d+" radius="\d+">)/g, (m, a, y, c) => { if (+y >= CORTE) { spawnsMovidos++; return `${a}${+y + DY}${c}` } return m })
const casas = leer(path.join(DIR, 'vigilia-house.xml'))
if ([...casas.matchAll(/entryy="(\d+)"/g)].some(m => +m[1] >= CORTE)) throw new Error('hay casas en la zona movida')
const inter = mueveJson(JSON.parse(leer(path.join(DIR, 'vigilia-interiores.json'))))
const cons = JSON.parse(leer(path.join(DIR, 'construccion.json')))
if (!cons.cenagal) throw new Error('construccion.json sin «cenagal»')
const medidasAntes = cons.cenagal.medidas
cons.cenagal = mueveJson(cons.cenagal)
cons.cenagal.medidas_originales = medidasAntes     // pasos del plano original (sin hueco); ya no valen
cons.cenagal.medidas = medidas
cons.cenagal.separacion = {
  dy: DY, dx: 0, corte: CORTE, rect_viejo: [1222, CORTE, 1580, 1760], rect_nuevo: [1222, CORTE + DY, 1580, 1760 + DY],
  tramo: { y0: y0Gap, y1: y1Gap, eje: [...eje.entries()].filter(([y]) => (y - y0Gap) % 10 === 0 || y === y1Gap).map(([y, x]) => [x, y]) },
}
cons.cenagal.calzada = { x: [1399, 1400, 1401], y0: 1487, y1: 1520 }     // el puente; el tramo de tierra va en separacion.tramo
const planoLuaNuevo = luaMover(leer(PLANO_LUA))

console.log('medidas (pasos 4-vecinos desde el templo):', JSON.stringify(medidas))
console.log(`spawns movidos: ${spawnsMovidos}; fallos: ${fallos.length}`)
if (fallos.length) { console.error(fallos.slice(0, 40).join('\n')); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia [CENAGAL-SEPARADA]: region 3 desplazada ${DY} al sur con tramo de transito (tools/map-editor/scripts/mover_cenagal.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of fs.readdirSync(DIR).filter(f => (f.startsWith('vigilia') && !f.includes('.bak')) || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-SEPARAR-${f}`))
  fs.copyFileSync(PLANO_LUA, path.join(resp, `${marca}-SEPARAR-plano.lua`))
  console.log(`respaldo: ${resp}/${marca}-SEPARAR-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia-') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(OUT, 'vigilia-monster.xml'), monNuevo)
fs.writeFileSync(path.join(OUT, 'vigilia-interiores.json'), JSON.stringify(inter, null, 1) + '\n')
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(cons, null, 1))
fs.writeFileSync(SALIDA ? path.join(OUT, 'plano.lua') : PLANO_LUA, planoLuaNuevo)
console.log(`${path.join(OUT, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas (${nMovidas} movidas)`)
