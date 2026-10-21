// Vigilia FORTALEZA: las copias del dungeon «Fortaleza de los Bandidos» (área 1-10). Diseño: vault OT-MMO/area-1-10.
// Se aplica UNA vez sobre el mapa con [BOSQUE] (marca «[FORTALEZA]»), con respaldo y BFS antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_fortaleza.mts [--mapa RUTA.otbm] [--seco]
//
// Como la Cripta: N copias idénticas, una por grupo (server/scripts/fortaleza/fortaleza.lua las administra). Van en el
// piso 7, en el mar al este de la isla, cada una cercada por empalizada y rodeada por 14 casillas de bosque para que
// desde dentro no se vea el mar. Coordenadas RELATIVAS a la esquina de cada copia (las mismas que P en fortaleza.lua):
//   patio de guardia x 1-24 · perrera x 26-40 · salón de Varg x 41-58 (muro de piedra), y 1-28
//   pasos entre salas en y 14-16 (x 25 y x 41): ahí el script pone barreras hasta despejar cada sala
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
const { parseZonesXml, serializeZonesXml } = await import('../yatme/src/lib/sidecars.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 1414213
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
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
const wb = (n: string) => reg.getWallBrushByName(n) ?? (() => { throw new Error(`pared «${n}»`) })()
const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()
const cb = (n: string) => reg.getCarpetBrushByName(n) ?? (() => { throw new Error(`alfombra «${n}»`) })()

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some(d => d.includes('[BOSQUE]'))) { console.error(`${MAPA} no tiene [BOSQUE]: corre antes construir_bosque.mts`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[FORTALEZA]'))) { console.error(`${MAPA} ya tiene la fortaleza. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia FORTALEZA')

const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── Plano de una copia (relativo) ────────────────────────────────────────────────────────────────────────────
const COPIAS = 4, ORIGEN = { x: 1590, y: 1180 }, PASO_Y = 64, Z = 7, BORDE = 14
const ANCHO = 60, ALTO = 30
const PASOS = { patio: 25, salon: 41, y0: 14, y1: 16 }                   // casillas de barrera
const SALON = { x0: 41, y0: 2, x1: 58, y1: 27 }
const P = {
  entrada: [3, 15], salida: [56, 10], trono: [57, 15], varg: [54, 15],
  patio: { veteranos: [[10, 9], [10, 21], [17, 12]], arqueros: [[19, 20]], sargento: [21, 15] },
  perrera: { perros: [[30, 12], [30, 18], [30, 2], [34, 27], [38, 2], [30, 27]], domador: [36, 15] },   // 2 sueltos + 4 en jaulas
  jauria: [[45, 5], [45, 25]],
  luces: [[12, 15], [30, 15], [44, 4], [44, 25], [56, 4], [56, 25], [56, 12], [56, 18]],
}
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, Z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: Z }) }
const poner = (x: number, y: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, Z)) throw new Error(`(${x},${y}) sin casilla para ${id}`)
  mut.addItem(x, y, Z, { id, ...extra })
}

function copia(n: number) {
  const ox = ORIGEN.x, oy = ORIGEN.y + n * PASO_Y
  const A = (dx: number, dy: number): [number, number] => [ox + dx, oy + dy]
  for (let dy = -BORDE; dy < ALTO + BORDE; dy++) for (let dx = -BORDE; dx < ANCHO + BORDE; dx++) {
    const [x, y] = A(dx, dy)
    if (T(x, y, Z)) throw new Error(`copia ${n + 1}: (${x},${y}) ya existía`)
    const dentro = dx >= 0 && dx < ANCHO && dy >= 0 && dy < ALTO
    const enSalon = dx >= SALON.x0 && dx <= SALON.x1 && dy >= SALON.y0 && dy <= SALON.y1
    suelo(x, y, !dentro ? 'grass' : enSalon ? 'wooden floor' : Math.random() < 0.9 ? 'dirt' : 'grass')
  }
  return A
}
const As = Array.from({ length: COPIAS }, (_, n) => copia(n))
mut.borderizeSelection(tocadas)

for (const A of As) {
  const rel = (dx: number, dy: number) => A(dx, dy)
  // Empalizada exterior y la que separa patio y perrera (con el paso en y 14-16)
  for (let dx = 0; dx < ANCHO; dx++) for (const dy of [0, ALTO - 1]) mut.paintWall(...rel(dx, dy), Z, wb('palisade'))
  for (let dy = 1; dy < ALTO - 1; dy++) for (const dx of [0, ANCHO - 1]) mut.paintWall(...rel(dx, dy), Z, wb('palisade'))
  for (let dy = 1; dy < ALTO - 1; dy++) if (dy < PASOS.y0 || dy > PASOS.y1) mut.paintWall(...rel(PASOS.patio, dy), Z, wb('palisade'))
  // Salón de Varg: muro de piedra con la entrada al oeste (y 14-16)
  for (let dx = SALON.x0; dx <= SALON.x1; dx++) for (const dy of [SALON.y0, SALON.y1]) mut.paintWall(...rel(dx, dy), Z, wb('stone wall'))
  for (let dy = SALON.y0 + 1; dy < SALON.y1; dy++) for (const dx of [SALON.x0, SALON.x1]) if (dx !== SALON.x0 || dy < PASOS.y0 || dy > PASOS.y1) mut.paintWall(...rel(dx, dy), Z, wb('stone wall'))
  // Patio: dos tiendas, hoguera, cajas, leña y estandarte
  mut.paintDoodad(...rel(6, 3), Z, db('gray striped tent')); mut.paintDoodad(...rel(14, 25), Z, db('red striped tent'))
  for (const [dx, dy, id] of [[3, 3, 2471], [4, 3, 2471], [3, 4, 2473], [3, 26, 2519], [4, 26, 2523], [23, 3, 2742], [23, 26, 2742]] as [number, number, number][]) poner(...rel(dx, dy), id)
  // Perrera: cubículos de empalizada contra los muros norte y sur, huesos en el suelo
  for (const cx of [28, 32, 36]) for (const [y0, y1] of [[1, 4], [25, 28]]) {
    for (let dy = y0; dy <= y1; dy++) mut.paintWall(...rel(cx, dy), Z, wb('palisade'))
  }
  for (const [dx, dy] of [[30, 3], [34, 26], [38, 3], [27, 26], [31, 12], [35, 18]]) mut.paintDoodad(...rel(dx, dy), Z, db('bones'))
  // Salón: trono, braseros, estandartes, alfombra hacia el trono
  mut.paintDoodad(...rel(P.trono[0], P.trono[1]), Z, db('stone throne'))
  for (let dx = SALON.x0 + 2; dx < P.trono[0] - 1; dx++) for (let dy = 14; dy <= 16; dy++) mut.paintCarpet(...rel(dx, dy), Z, cb('red carpet'))   // alfombra al trono
  for (const [dx, dy] of [[46, 3], [50, 3], [46, 26], [50, 26]]) mut.paintDoodad(...rel(dx, dy), Z, db('tattered banner1'))
  for (const [dx, dy] of P.luces) poner(...rel(dx, dy), dx === 12 || dx === 30 ? 1998 : 2110)
  // Bosque alrededor: árboles y arbustos sobre la hierba (no hace falta que bloqueen: la empalizada cierra)
  for (let dy = -BORDE; dy < ALTO + BORDE; dy++) for (let dx = -BORDE; dx < ANCHO + BORDE; dx++) {
    if (dx >= -1 && dx <= ANCHO && dy >= -1 && dy <= ALTO) continue
    const r = Math.random()
    if (r < 0.42) { poner(...rel(dx, dy), elegir([3614, 7024, 3621, 3616, 3615, 3614])); suma('arboles_borde') }
    else if (r < 0.6) { poner(...rel(dx, dy), elegir([3681, 3682])); suma('arbustos_borde') }
    else if (r < 0.75) poner(...rel(dx, dy), elegir([6218, 6217, 21935]))
  }
}
// Zona 35 en el interior de cada copia (el servidor la usa para saber si alguien está dentro)
for (const A of As) for (let dy = 0; dy < ALTO; dy++) for (let dx = 0; dx < ANCHO; dx++) mut.addTileZone(...A(dx, dy), Z, 35)
mut.commitBatch()
const zx = parseZonesXml(leer(path.join(DIR, 'vigilia-zones.xml')))
if (!zx.some((e: any) => e.id === 35)) zx.push({ id: 35, name: 'Fortaleza de los Bandidos (instancias)' })

// ── Comprobaciones: en cada copia todo se alcanza desde la entrada (las barreras aún no están puestas) ──────────
const transitable = (x: number, y: number) => {
  const t = T(x, y, Z); if (!t || !t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass)
}
const fallos: string[] = []
As.forEach((A, n) => {
  const [ex, ey] = A(P.entrada[0], P.entrada[1])
  const visto = new Set([`${ex},${ey}`]); const cola = [[ex, ey]]
  while (cola.length) { const [x, y] = cola.pop()!; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!visto.has(k) && transitable(x + dx, y + dy)) { visto.add(k); cola.push([x + dx, y + dy]) } } }
  const debe = (nombre: string, p: number[]) => { const [x, y] = A(p[0], p[1]); if (!visto.has(`${x},${y}`)) fallos.push(`copia ${n + 1}: ${nombre} inalcanzable (${x},${y})`) }
  for (const p of [...P.patio.veteranos, ...P.patio.arqueros, P.patio.sargento]) debe('patio', p)
  for (const p of [...P.perrera.perros, P.perrera.domador]) debe('perrera', p)
  for (const p of P.jauria) debe('jauría', p)
  debe('Varg', P.varg); debe('salida', P.salida)
  for (let dy = PASOS.y0; dy <= PASOS.y1; dy++) { debe('paso del patio', [PASOS.patio, dy]); debe('paso del salón', [PASOS.salon, dy]) }
  const [bx, by] = A(-2, 15); if (visto.has(`${bx},${by}`)) fallos.push(`copia ${n + 1}: se sale de la empalizada`)
  suma('casillas_alcanzables', visto.size)
})
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
console.log('cifras', JSON.stringify(cifras))
if (fallos.length) { console.error(fallos.slice(0, 40).join('\n')); process.exit(1) }

map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [FORTALEZA]: copias del dungeon Fortaleza de los Bandidos (tools/map-editor/scripts/construir_fortaleza.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-FORTALEZA-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
fs.writeFileSync(path.join(DIR, 'vigilia-zones.xml'), serializeZonesXml(zx))
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
construccion.fortaleza = { copias: COPIAS, origen: ORIGEN, paso_y: PASO_Y, z: Z, ancho: ANCHO, alto: ALTO, pasos: PASOS, salon: SALON, puntos: P, cifras }
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-FORTALEZA-*`)
