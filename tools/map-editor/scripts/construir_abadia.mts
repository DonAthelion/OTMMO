// LA ABADÍA SUMERGIDA: plantilla de instancia de la región 3 (vault OT-MMO/mapas/marismas-cenagal/plano.md §6,
// dungeons/reglas-dungeons.md, instancias.md, fortaleza-v2.md). Reproducible: parte de un mapa vacío.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_abadia.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   server/world/instancias/abadia.otbm   plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9, sin pueblos ni XML
//   server/scripts/abadia/plano.lua        puntos relativos (AbadiaPlano) para abadia.lua (generado)
//   tools/map-editor/data/instancias/abadia.json   plano por casilla (render y minimapa)
// Solo suelo, muros y deco fija (D40): monstruos, barreras, candelabros, lámparas, palanca, cofre y portal los pone Lua.
//
// Recorrido (3 secciones, D2; 3 pisos, D22):
//   z7  la base del campanario (entrada, hoguera 1, la campana caída) → escalera abajo
//   z8  el Claustro inundado 23 × 23: galería de 3 alrededor del jardín de agua; P1 (oeste) y P2 (este); J1 El Sacristán
//       y los 4 candelabros de las esquinas; [palanca → Relicario, opcional, al norte] → Sacristía (P3, hoguera 2) → escalera
//   z9  la Nave 28 × 13 con bancos (P4, P5) → J2 El Campanero en el Crucero 16 × 12 (4 franjas) → pasillo (hoguera 3)
//       → J3 Madre Sorda en la Sala capitular 15 × 11 (2 filas de agua al norte, 4 lámparas de 2 × 2, 2 columnas)
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser
const protobuf = requireYatme('protobufjs')
const { createEmptyMap, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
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
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/abadia.otbm'))
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/abadia/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/abadia.json')

let semilla = 20261024
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]

const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const cambioPiso = new Map<number, string>()
for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) {
  const fc = m[2].match(/key="floorchange" value="([a-z]+)"/)
  if (!fc) continue
  const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/)
  const a = Number(id?.[1] ?? de?.[1]), b = Number(id?.[1] ?? a_?.[1])
  for (let i = a; i <= b; i++) cambioPiso.set(i, fc[1])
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
const wb = (n: string) => reg.getWallBrushByName(n) ?? (() => { throw new Error(`pared «${n}»`) })()
const cbr = (n: string) => reg.getCarpetBrushByName(n) ?? (() => { throw new Error(`alfombra «${n}»`) })()

const LADO = 56
type R = [number, number, number, number]
type Pt = [number, number, number]
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`

// ── Plano ────────────────────────────────────────────────────────────────────────────────────────────────────
const CLAUSTRO: R = [16, 14, 38, 36], JARDIN: R = [19, 17, 35, 33]
const NAVE: R = [4, 21, 31, 33], CRUCERO: R = [33, 21, 48, 32], SALA: R = [34, 4, 48, 14]
const Z: Record<number, [string, R, string][]> = {
  7: [['base del campanario', [22, 42, 32, 54], 'stone floor']],
  8: [['claustro', CLAUSTRO, 'gray stone tiles'], ['paso sur', [26, 37, 28, 53], 'stone floor'], ['salida oeste', [14, 27, 15, 29], 'stone floor'],
    ['sacristía', [5, 22, 13, 34], 'dark tiled stone floor'], ['puerta del relicario', [27, 13, 27, 13], 'gray stone tiles'], ['relicario', [23, 5, 31, 12], 'dark tiled stone floor']],
  9: [['nave', NAVE, 'drab tiled stone floor'], ['puerta del crucero', [32, 26, 32, 28], 'drab tiled stone floor'], ['crucero', CRUCERO, 'gray stone tiles'],
    ['pasillo de la sala', [40, 15, 42, 20], 'gray stone tiles'], ['sala capitular', SALA, 'white marble floor']],
}
const MUROS: [number, string, Pt[]][] = []
const linea = (z: number, brocha: string, x0: number, y0: number, x1: number, y1: number, salvo: (x: number, y: number) => boolean = () => false) => {
  const c: Pt[] = []; for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (!salvo(x, y)) c.push([x, y, z]); MUROS.push([z, brocha, c])
}
const caja = (z: number, brocha: string, r: R, salvo: (x: number, y: number) => boolean = () => false) => {
  linea(z, brocha, r[0] - 1, r[1] - 1, r[2] + 1, r[1] - 1, salvo); linea(z, brocha, r[0] - 1, r[3] + 1, r[2] + 1, r[3] + 1, salvo)
  linea(z, brocha, r[0] - 1, r[1], r[0] - 1, r[3], salvo); linea(z, brocha, r[2] + 1, r[1], r[2] + 1, r[3], salvo)
}
caja(7, 'stone wall', [22, 42, 32, 54])
caja(8, 'stone wall', CLAUSTRO, (x, y) => (x === 27 && y === 13) || (y >= 27 && y <= 29 && x === 15) || (x >= 26 && x <= 28 && y === 37))
linea(8, 'stone wall', 25, 37, 25, 54); linea(8, 'stone wall', 29, 37, 29, 54); linea(8, 'stone wall', 26, 54, 28, 54)
linea(8, 'stone wall', 14, 26, 15, 26); linea(8, 'stone wall', 14, 30, 15, 30)
caja(8, 'stone wall', [5, 22, 13, 34], (x, y) => x === 14 && y >= 27 && y <= 29)
caja(8, 'stone wall', [23, 5, 31, 12], (x, y) => x === 27 && y === 13)
caja(9, 'stone wall', NAVE, (x, y) => x === 32 && y >= 26 && y <= 28)
caja(9, 'stone wall', CRUCERO, (x, y) => (x === 32 && y >= 26 && y <= 28) || (y === 20 && x >= 40 && x <= 42))
linea(9, 'stone wall', 39, 15, 39, 19); linea(9, 'stone wall', 43, 15, 43, 19)
caja(9, 'stone wall', SALA, (x, y) => y === 15 && x >= 40 && x <= 42)

const P = {
  entrada: [27, 44, 7] as Pt, bajada7: [27, 53, 7] as Pt, llegada8: [27, 52, 8] as Pt,
  bajada8: [8, 33, 8] as Pt, llegada9: [8, 32, 9] as Pt,
  P1: [17, 25, 8] as Pt, P2: [37, 25, 8] as Pt, P3: [9, 25, 8] as Pt, Op: [27, 8, 8] as Pt, P4: [13, 24, 9] as Pt, P5: [25, 30, 9] as Pt,
  sacristan: [27, 15, 8] as Pt, campanero: [40, 27, 9] as Pt, madre: [41, 8, 9] as Pt,
  hoguera1: [24, 45, 7] as Pt, hoguera2: [12, 23, 8] as Pt, hoguera3: [42, 18, 9] as Pt,
  palanca: [38, 35, 8] as Pt, puertaRelicario: [27, 13, 8] as Pt, cofre: [30, 6, 8] as Pt, lapida: [24, 6, 8] as Pt,
  salida: [44, 12, 9] as Pt, campana: [30, 51, 7] as Pt,
}
const CANDELABROS: Pt[] = [[17, 15, 8], [37, 15, 8], [17, 35, 8], [37, 35, 8]]   // las 4 esquinas de la galería (Lua: 2114 ↔ 2113)
// Lámparas de la sala (2 × 2): esquina NO de cada una; al lado, el brasero fijo que se enciende (Lua)
const LAMPARAS: Pt[] = [[35, 7, 9], [46, 7, 9], [35, 12, 9], [46, 12, 9]]
const BRASEROS_LAMPARA: Pt[] = [[34, 7, 9], [48, 7, 9], [34, 12, 9], [48, 12, 9]]
const COLUMNAS: Pt[] = [[38, 10, 9], [44, 10, 9]]
const AGUA_SALA = [4, 5]                                                         // las 2 filas del norte (no se pisan)
const SUBE_AGUA = 6                                                              // la fila que sube en la transición
const FRANJAS = [[33, 36], [37, 40], [41, 44], [45, 48]]                        // 4 franjas de 4 columnas en el crucero
const BARRERAS: Record<string, Pt[]> = {
  sacristia: [[14, 27, 8], [14, 28, 8], [14, 29, 8]],
  crucero: [[32, 26, 9], [32, 27, 9], [32, 28, 9]],
  sala: [[40, 15, 9], [41, 15, 9], [42, 15, 9]],
}
const ARENAS: Record<string, [R, number]> = { sacristan: [CLAUSTRO, 8], campanero: [CRUCERO, 9], madre: [SALA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Penitente de la Abadia', [17, 24, 8]], ['Penitente de la Abadia', [18, 26, 8]], ['Hermana de la Abadia', [17, 27, 8]]],
  P2: [['Penitente de la Abadia', [37, 24, 8]], ['Penitente de la Abadia', [36, 26, 8]], ['Hermana de la Abadia', [37, 27, 8]]],
  P3: [['Penitente de la Abadia', [8, 24, 8]], ['Penitente de la Abadia', [10, 24, 8]], ['Hermana de la Abadia', [9, 26, 8]]],
  Op: [['Penitente de la Abadia', [26, 8, 8]], ['Penitente de la Abadia', [28, 8, 8]]],
  P4: [['Ahogado de la Nave', [12, 23, 9]], ['Ahogado de la Nave', [14, 23, 9]], ['Ahogado de la Nave', [13, 25, 9]]],
  P5: [['Ahogado de la Nave', [24, 29, 9]], ['Ahogado de la Nave', [26, 29, 9]], ['Ahogado de la Nave', [25, 31, 9]]],
}
const ADDS = { ahogadosSala: [[35, 13, 9], [47, 13, 9]] as Pt[], ecos: CANDELABROS.map(([x, y, z]) => [x + (x < 27 ? 1 : -1), y + (y < 25 ? 1 : -1), z]) as Pt[] }
const LUCES: Record<string, Pt[]> = { s2: [], s3: [] }
const HITOS: [string, Pt, string][] = []

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
const map = createEmptyMap()
map.version = 2; map.width = 2048; map.height = 2048; map.majorItems = 4; map.minorItems = 4
map.rawDescriptions = ['[INSTANCIA] La Abadia Sumergida (tools/map-editor/scripts/construir_abadia.mts)']
map.description = map.rawDescriptions[0]
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Abadía Sumergida')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const brocha = new Map<string, string>()
const suelo = (x: number, y: number, z: number, n: string) => {
  if (x < 0 || y < 0 || x >= LADO || y >= LADO) throw new Error(`(${x},${y},${z}) fuera de la plantilla`)
  mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }); brocha.set(k3(x, y, z), n)
}
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe`); if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const sueloUnico = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); brocha.set(k3(x, y, z), 'paso') }
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const pisable = new Set<string>()
for (const z of [7, 8, 9]) for (const [, r, b] of Z[z]) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) { suelo(x, y, z, b); pisable.add(k3(x, y, z)) }
// el jardín del claustro: agua (no se pisa) con su borde; las 2 filas del norte de la sala, agua
for (let y = JARDIN[1]; y <= JARDIN[3]; y++) for (let x = JARDIN[0]; x <= JARDIN[2]; x++) { suelo(x, y, 8, 'sea'); pisable.delete(k3(x, y, 8)) }
for (const y of AGUA_SALA) for (let x = SALA[0]; x <= SALA[2]; x++) { suelo(x, y, 9, 'sea'); pisable.delete(k3(x, y, 9)) }
// suelo para las casillas de muro (el del vecino)
for (const [z, , cas] of MUROS) for (const [x, y] of cas) if (!T(x, y, z)) {
  const v = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]].map(([dx, dy]) => brocha.get(k3(x + dx, y + dy, z))).find(b => b && b !== 'paso' && b !== 'sea')
  suelo(x, y, z, v ?? 'stone floor')
}
mut.borderizeSelection(tocadas)
// el estanque del claustro y el agua de la sala: agua sin orilla (la orilla del pincel no se pisa y estrecharía la galería)
for (let y = JARDIN[1]; y <= JARDIN[3]; y++) for (let x = JARDIN[0]; x <= JARDIN[2]; x++) mut.setTileItems(x, y, 8, [{ id: reg.pickRandomItem(gb('sea')) }])
for (const y of AGUA_SALA) for (let x = SALA[0]; x <= SALA[2]; x++) mut.setTileItems(x, y, 9, [{ id: reg.pickRandomItem(gb('sea')) }])
for (const k of pisable) { const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z)!; if (t.items.slice(1).some(i => flags(i.id).unpass)) t.items = [t.items[0]] }   // fuera la orilla que no se pisa
for (const [z, b, cas] of MUROS) for (const [x, y] of cas) { mut.paintWall(x, y, z, wb(b)); pisable.delete(k3(x, y, z)) }
// cambios de piso
sueloUnico(...P.bajada7, 485); poner(...P.bajada7.slice(0, 2) as [number, number], 8, 1954)
sueloUnico(...P.bajada8, 485); poner(P.bajada8[0], P.bajada8[1], 9, 1954)
for (const [id, d] of [[485, 'down'], [1954, 'south']] as [number, string][]) if (cambioPiso.get(id) !== d) throw new Error(`floorchange ${id}`)
// puerta del relicario (cerrada; la abre la palanca)
poner(...P.puertaRelicario, 6256 + 0 === 6256 ? 1631 : 1631); pisable.delete(k3(...P.puertaRelicario))
const PUERTAS = new Set([1631])
// el pincel deja de poste el muro pegado a un hueco (puerta puesta a mano, boca del crucero): pieza recta como en Tibia
for (const [x, y, z, id] of [[28, 13, 8, 1295], [32, 29, 9, 1294]] as [number, number, number, number][]) {
  const t = T(x, y, z)!, i = t.items.findIndex(it => [1294, 1295, 1296, 1298].includes(it.id))
  if (i < 0) throw new Error(`(${x},${y},${z}) sin muro de piedra`); t.items[i] = { id }
}

// Decoración
const reservado = new Set<string>()
const reservar = (p: Pt, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(p[0] + dx, p[1] + dy, p[2])) }
for (const k of Object.keys(PACKS)) { reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.bajada8, P.palanca, P.puertaRelicario, P.cofre, P.salida, ...CANDELABROS, ...BRASEROS_LAMPARA]) reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) reservar(p, 1)
for (const p of ADDS.ahogadosSala.concat(ADDS.ecos)) reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) reservar(p, 0)
reservar(P.sacristan, 2); reservar(P.campanero, 3); reservar(P.madre, 3)
for (const r of [CRUCERO, SALA]) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) reservado.add(k3(x, y, r === SALA ? 9 : 9))
const deco = (x: number, y: number, z: number, id: number, etiqueta = 'deco') => {
  if (reservado.has(k3(x, y, z))) throw new Error(`deco ${id} en casilla reservada (${x},${y},${z})`)
  poner(x, y, z, id); if (flags(id).unpass) pisable.delete(k3(x, y, z)); suma(etiqueta)
}
const libre = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && pisable.has(k3(x, y, z)) && t.items.length === 1 && !reservado.has(k3(x, y, z)) }
const esMuro = (x: number, y: number, z: number) => MUROS.some(([mz, , c]) => mz === z && c.some(p => p[0] === x && p[1] === y))
const antorcha = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  if (!esMuro(x, y, z)) throw new Error(`antorcha: (${x},${y},${z}) no es muro`)
  const sur = pisable.has(k3(x, y + 1, z)), este = pisable.has(k3(x + 1, y, z))
  if (!sur && !este) throw new Error(`antorcha (${x},${y},${z}) no da a una sala`)
  poner(x, y, z, sur ? (encendida ? 2929 : 2928) : (encendida ? 2931 : 2930)); suma('luces'); if (grupo) LUCES[grupo].push([x, y, z])
}
// hogueras: la de la entrada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { poner(...p, id); pisable.delete(k3(...p)); suma('luces') }
// z7: la base del campanario, con la campana caída (hito) y agua en los rincones
deco(P.campana[0], P.campana[1], 7, 15832, 'set-piece'); HITOS.push(['entrada', P.campana, 'la campana caída'])
for (const [x, y] of [[22, 42], [32, 42], [22, 54], [32, 54]]) deco(x, y, 7, elegir([2140, 3134, 7349]))
antorcha(24, 41, 7, true); antorcha(30, 41, 7, true); deco(23, 50, 7, 2742); deco(31, 46, 7, elegir([3115, 3116]))
// z8: claustro (columnas en el borde del jardín cada 4, nenúfares, cirios), paso sur, sacristía, relicario
for (let x = JARDIN[0]; x <= JARDIN[2]; x += 4) for (const y of [JARDIN[1], JARDIN[3]]) poner(x, y, 8, 3689)
HITOS.push(['bajada al claustro', [27, 47, 8], 'cirios del paso sur'])
for (const y of [41, 47]) antorcha(25, y, 8, true)
deco(26, 47, 8, 17415); deco(28, 49, 8, 17415); deco(26, 42, 8, elegir([3115, 3116]))
for (const [x, y] of [[20, 15], [34, 15], [16, 20], [16, 30], [38, 20], [38, 30], [22, 36], [32, 36]]) if (libre(x, y, 8)) deco(x, y, 8, elegir([2140, 3134, 1855, 5484]))
deco(6, 23, 8, 2523); deco(6, 34, 8, 2521); deco(13, 34, 8, 2520); deco(6, 30, 8, 17415); HITOS.push(['sacristía', [6, 30, 8], 'cirio de la sacristía'])
antorcha(9, 21, 8, false, 's2'); antorcha(4, 28, 8, false, 's2')
deco(23, 5, 8, 2521); deco(31, 12, 8, 2523); deco(23, 12, 8, 17415); antorcha(27, 4, 8, true)
// z9: nave con bancos (franjas libres en el centro), alfombra al altar, braseros apagados; crucero firme; sala de mármol
for (let x = 7; x <= 29; x += 3) for (const y of [22, 32]) if (libre(x, y, 9)) deco(x, y, 9, elegir([6475, 6480, 17415, 4579]), 'restos de bancos')
for (let x = 4; x <= 31; x++) mut.paintCarpet(x, 27, 9, cbr('red carpet'))
HITOS.push(['llegada a la nave', [6, 26, 9], 'alfombra de la nave'])
for (const x of [10, 20, 30]) { antorcha(x, 20, 9, false, 's3') }
for (const p of [[33, 21, 9], [48, 21, 9], [33, 32, 9], [48, 32, 9]] as Pt[]) { reservado.delete(k3(...p)); deco(...p, 2115, 'luces') }
HITOS.push(['puerta del crucero', [33, 21, 9], 'braseros del crucero'])
for (const p of BRASEROS_LAMPARA) poner(...p, 2114)                                   // braseros de las lámparas (Lua: 2114 ↔ 2113)
for (const p of COLUMNAS) { poner(...p, 2263); pisable.delete(k3(...p)) }
HITOS.push(['pasillo de la sala', [41, 14, 9], 'columnas de la sala'])
antorcha(33, 9, 9, false); antorcha(33, 11, 9, false)
mut.commitBatch()

// ── Comprobaciones ──────────────────────────────────────────────────────────────────────────────────────────
const fallos: string[] = [], informe: string[] = []
const transitable = (x: number, y: number, z: number, abiertas: boolean) => {
  const t = T(x, y, z); if (!t || !t.items.length || !flags(t.items[0].id).bank) return false
  if (t.items.some(i => flags(i.id).unpass && !(abiertas && PUERTAS.has(i.id)))) return false
  if (!abiertas) for (const k of Object.keys(BARRERAS)) if (BARRERAS[k].some(p => p[0] === x && p[1] === y && p[2] === z)) return false
  return true
}
for (const t of map.tiles.values()) {
  if (!t.items.length || !flags(t.items[0].id).bank) fallos.push(`(${t.x},${t.y},${t.z}) sin suelo`)
  for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente en (${t.x},${t.y},${t.z})`)
}
const enlaces = (x: number, y: number, z: number): Pt[] => {
  const t = T(x, y, z); if (!t) return []
  const r: Pt[] = []
  for (const i of t.items) {
    const fc = cambioPiso.get(i.id)
    if (fc === 'down') { let dy = 0; for (const j of T(x, y, z + 1)?.items ?? []) { const f = cambioPiso.get(j.id); if (f === 'north') dy = 1; if (f === 'south') dy = -1 } r.push([x, y + dy, z + 1]) }
    else if (fc === 'south') r.push([x, y + 1, z - 1])
  }
  return r
}
function bfs(desde: Pt, abiertas: boolean) {
  const prev = new Map<string, string | null>([[k3(...desde), null]]); const cola: Pt[] = [desde]
  while (cola.length) {
    const [x, y, z] = cola.shift()!
    const sig = enlaces(x, y, z)
    if (!T(x, y, z)?.items.some(i => cambioPiso.has(i.id))) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) sig.push([x + dx, y + dy, z])
    for (const n of sig) { const k = k3(...n); if (prev.has(k)) continue; if (!transitable(...n, abiertas) && !T(...n)?.items.some(i => cambioPiso.has(i.id))) continue; prev.set(k, k3(x, y, z)); cola.push(n) }
  }
  return prev
}
const camino = (prev: Map<string, string | null>, a: Pt) => { let k: string | null | undefined = k3(...a), n = 0; if (!prev.has(k)) return -1; while ((k = prev.get(k!)) != null) n++; return n }
const todo = bfs(P.entrada, true)
for (const [n, p] of Object.entries(P)) if (!['bajada7', 'bajada8', 'hoguera1', 'hoguera2', 'hoguera3', 'campana', 'puertaRelicario', 'cofre', 'lapida', 'palanca'].includes(n) && !todo.has(k3(...(p as Pt)))) fallos.push(`${n} ${p} inalcanzable con todo abierto`)
for (const k of Object.keys(PACKS)) for (const [m, p] of PACKS[k]) if (!todo.has(k3(...p))) fallos.push(`${k} ${m} ${p} inalcanzable`)
for (const p of [...LAMPARAS, ...LAMPARAS.map(([x, y, z]) => [x + 1, y + 1, z] as Pt), ...ADDS.ahogadosSala, ...ADDS.ecos]) if (!todo.has(k3(...p))) fallos.push(`${p} inalcanzable`)
const cerrado = bfs(P.entrada, false)
for (const p of [P.llegada9, P.campanero, P.madre]) if (cerrado.has(k3(...p))) fallos.push(`con las barreras cerradas se llega a ${p}`)
const cheb = (a: Pt, b: Pt) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1]))
const packs = Object.entries(P).filter(([k]) => /^P\d$/.test(k)) as [string, Pt][]
for (let i = 0; i < packs.length; i++) for (let j = i + 1; j < packs.length; j++) {
  const [a, pa] = packs[i], [b, pb] = packs[j]; if (pa[2] !== pb[2]) continue
  const d = cheb(pa, pb), tras = [a, b].includes('P3')   // P3 está tras la barrera de la sacristía (excepción de D5)
  informe.push(`D5 ${a}-${b} z${pa[2]}: ${d}${tras ? ' (tras barrera)' : ''}`); if (d < 12 && !tras) fallos.push(`D5 ${a}-${b} a ${d}`)
}
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['bajada al claustro', P.llegada8], ['sacristía', [12, 28, 8]], ['llegada a la nave', P.llegada9], ['puerta del crucero', [33, 27, 9]], ['pasillo de la sala', [41, 16, 9]]]
for (const [n, l] of LLEGADAS) {
  const ps = packs.filter(([, p]) => p[2] === l[2]); if (ps.length) { const [k, d] = ps.map(([k, p]) => [k, cheb(l, p)] as [string, number]).sort((a, b) => a[1] - b[1])[0]; informe.push(`D9 ${n} -> ${k}: ${d}`); if (d < 8 && n !== 'sacristía') fallos.push(`D9 ${n} a ${d} de ${k}`) }
  const h = HITOS.find(([hn]) => hn === n); if (!h) fallos.push(`D31 ${n}: sin hito`); else { const d = cheb(l, h[1]); informe.push(`D31 ${n}: ${h[2]} a ${d}`); if (d > 7) fallos.push(`D31 hito de ${n} a ${d}`) }
}
for (const [n, [r, z]] of Object.entries(ARENAS)) { let util = 0; for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) if (transitable(x, y, z, true)) util++; informe.push(`D10 arena ${n}: ${r[2] - r[0] + 1} × ${r[3] - r[1] + 1}, ${util} útiles${n === 'madre' ? '' : ' (tamaño del plano aprobado)'}`) }
// D11 lámparas: la más lejana a ≤ 6 de cualquier casilla útil de la sala (1 s + 6 × 0,4 = 3,4 s < 5 s)
let peor = 0
for (let y = SALA[1]; y <= SALA[3]; y++) for (let x = SALA[0]; x <= SALA[2]; x++) if (transitable(x, y, 9, true)) peor = Math.max(peor, Math.min(...LAMPARAS.map(([lx, ly]) => Math.max(0, Math.max(lx - x, x - lx - 1, ly - y, y - ly - 1)))))
informe.push(`D11 lámpara más cercana, peor caso: ${peor} casillas`); if (peor > 6) fallos.push(`D11 lámparas a ${peor}`)
const RUTA: Pt[] = [P.entrada, P.bajada7, P.llegada8, P.P1, P.sacristan, P.P2, [15, 28, 8], P.P3, P.bajada8, P.llegada9, P.P4, P.P5, P.campanero, [41, 18, 9], P.madre, P.salida]
let pasos = 0
for (let i = 1; i < RUTA.length; i++) { const n = camino(bfs(RUTA[i - 1], true), RUTA[i]); if (n < 0) { fallos.push(`ruta ${RUTA[i - 1]} → ${RUTA[i]} sin camino`); continue } pasos += n }
let trans = 0; const porPiso: Record<number, number> = {}
for (const t of map.tiles.values()) if (transitable(t.x, t.y, t.z, true)) { trans++; porPiso[t.z] = (porPiso[t.z] ?? 0) + 1 }
informe.push(`D39 transitables: ${trans} (${Object.entries(porPiso).map(([z, n]) => `z${z} ${n}`).join(', ')}); casillas: ${map.tiles.size}`)
informe.push(`D21 recorrido principal: ${pasos} pasos`)
if (trans < 1000 || trans > 5000) fallos.push(`D39 ${trans}`)
console.log(informe.join('\n')); console.log('cifras', JSON.stringify(cifras))
if (fallos.length) { console.error('FALLOS:\n' + fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco'); process.exit(0) }

fs.mkdirSync(path.dirname(SALIDA), { recursive: true })
const bytes = await serializeOtbm(map)
fs.writeFileSync(SALIDA, bytes)
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
const pt = (p: Pt) => ({ x: p[0], y: p[1], z: p[2] })
const mapa = (o: Record<string, any>, f: (v: any) => any) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, f(v)]))
const plano = {
  lado: LADO, pisos: [7, 9], llegada: pt(P.entrada), P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)),
  luces: mapa(LUCES, (l: Pt[]) => l.map(pt)), packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([r, z]: [R, number]) => ({ x0: r[0], y0: r[1], x1: r[2], y1: r[3], z })),
  candelabros: CANDELABROS.map(pt), lamparas: LAMPARAS.map(pt), braserosLampara: BRASEROS_LAMPARA.map(pt), columnas: COLUMNAS.map(pt),
  aguaSala: AGUA_SALA, subeAgua: SUBE_AGUA, sala: { x0: SALA[0], y0: SALA[1], x1: SALA[2], y1: SALA[3], z: 9 }, franjas: FRANJAS, crucero: { x0: CRUCERO[0], y0: CRUCERO[1], x1: CRUCERO[2], y1: CRUCERO[3], z: 9 },
}
fs.mkdirSync(path.dirname(SALIDA_LUA), { recursive: true })
fs.writeFileSync(SALIDA_LUA, `-- GENERADO por tools/map-editor/scripts/construir_abadia.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de la plantilla server/world/instancias/abadia.otbm, relativos a la esquina del hueco.\nAbadiaPlano = ${lua(plano).replace(/, (\w+ = \{)/g, ',\n\t$1')}\n`)
fs.mkdirSync(path.dirname(SALIDA_JSON), { recursive: true })
const casillas: Record<string, string> = {}
for (const t of map.tiles.values()) casillas[k3(t.x, t.y, t.z)] = (transitable(t.x, t.y, t.z, true) ? 'p:' : 'b:') + (brocha.get(k3(t.x, t.y, t.z)) ?? '?')
fs.writeFileSync(SALIDA_JSON, JSON.stringify({ lado: LADO, plano, casillas, informe }))
console.log(`${SALIDA}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
