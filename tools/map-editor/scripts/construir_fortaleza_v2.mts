// FORTALEZA DE LOS BANDIDOS v2: plantilla de instancia (vault OT-MMO/dungeons/piloto-fortaleza.md, reglas-dungeons.md,
// instancias.md). Reproducible: siempre parte de un mapa vacío y escribe la plantilla entera.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_fortaleza_v2.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   server/world/instancias/fortaleza.otbm   plantilla dibujada desde (0,0), 56 × 56, pisos z6-z9, sin pueblos ni XML
//   server/scripts/fortaleza/plano.lua        puntos relativos que usa fortaleza.lua (generado: no editar a mano)
//   tools/map-editor/data/instancias/fortaleza.json   plano (suelo por casilla y piso) para el render y el minimapa
// La plantilla solo trae suelo, muros y deco fija (D40). Monstruos, barreras, puertas que se abren, trampilla
// tapada, escala del foso, portal de salida, actionid y textos los pone Lua al abrir (fortaleza.lua + dungeon.lua).
// Luces de las secciones 2 y 3 y hogueras 2 y 3: APAGADAS en la plantilla; Lua las enciende al limpiar (D19).
//
// Pisos (todo relativo a la esquina del hueco):
//   z7  senda del barranco → recodo del carro (P1) → puente → explanada (P2) → portón → Patio de Armas (J1 Garra)
//       → trampilla tapada; torre (planta baja: cuerpo de guardia, P5) con puerta al patio (atajo desde dentro)
//   z8  bajada → Galería de las Jaulas (P3, P4) → [palanca] Almacén del Contable (opcional) → pasillo → borde del
//       foso con el agujero (sin vuelta); túnel con la Bodega (respiro, hoguera 3) → subida a la torre
//   z9  El Foso del Domador (redondo, diámetro 11)
//   z6  adarve con el patio a la vista (P6) → pasarela → Salón de Varg 15 × 11 (J3) con dos perreras laterales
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
const { revisarOrientacion, enderezarExtremos } = await import('../yatme/src/lib/orientacion.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/fortaleza.otbm'))
// --salida-lua / --salida-json: para probar una plantilla nueva sin pisar el plano.lua y el json en uso
const SALIDA_LUA = path.resolve(arg('--salida-lua') ?? path.join(RAIZ, 'server/scripts/fortaleza/plano.lua'))
const SALIDA_JSON = path.resolve(arg('--salida-json') ?? path.join(RAIZ, 'tools/map-editor/data/instancias/fortaleza.json'))

let semilla = 20261023
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]

// ── Datos del juego (los mismos que usa el servidor) ─────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const cambioPiso = new Map<number, string>()   // items.xml: floorchange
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
const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()
const cbr = (n: string) => reg.getCarpetBrushByName(n) ?? (() => { throw new Error(`alfombra «${n}»`) })()

// ── Plano (coordenadas relativas a la esquina del hueco; máx. 56 × 56) ──────────────────────────────────────
const LADO = 56
type R = [number, number, number, number]                      // x0, y0, x1, y1 (incluidos)
type Pt = [number, number, number]                              // x, y, z
const dentroR = (r: R, x: number, y: number) => x >= r[0] && x <= r[2] && y >= r[1] && y <= r[3]

// Zonas transitables con su suelo (brocha). Lo que no está aquí no se pisa.
const Z: Record<number, [string, R, string][]> = {
  7: [
    ['senda baja', [2, 36, 5, 46], 'dirt'], ['recodo del carro', [1, 28, 9, 35], 'dirt'], ['senda alta', [2, 19, 5, 27], 'dirt'],
    ['bajada al puente', [6, 19, 10, 22], 'dirt'], ['explanada', [15, 15, 25, 27], 'dirt'], ['portón', [26, 20, 26, 22], 'dirt'],
    ['patio de armas', [27, 15, 39, 25], 'stony floor'], ['paso a la trampilla', [32, 26, 34, 26], 'stony floor'], ['trampilla', [32, 27, 34, 28], 'stony floor'],
    ['puerta de la torre', [40, 20, 40, 20], 'wooden floor'], ['cuerpo de guardia', [41, 12, 53, 27], 'wooden floor'],
  ],
  8: [
    ['bajada del patio', [32, 28, 34, 33], 'stone floor'], ['galería de las jaulas', [7, 34, 34, 37], 'muddy floor'],
    ['almacén del contable', [13, 39, 23, 45], 'stone floor'], ['puerta del almacén', [17, 38, 17, 38], 'stone floor'],
    ['pasillo al foso', [7, 22, 10, 33], 'muddy floor'], ['borde del foso', [5, 18, 13, 21], 'stone floor'],
    ['túnel', [16, 11, 49, 13], 'cave'], ['bodega', [31, 6, 39, 9], 'wooden floor'], ['paso a la bodega', [33, 10, 37, 10], 'wooden floor'],
    ['túnel sur', [50, 11, 53, 26], 'cave'],
  ],
  9: [],
  6: [
    ['adarve', [26, 9, 43, 11], 'wooden floor'], ['adarve oeste', [26, 12, 28, 21], 'wooden floor'], ['pasarela', [29, 19, 38, 21], 'wooden floor'],
    ['rellano', [41, 12, 43, 13], 'wooden floor'], ['puerta del salón', [39, 19, 39, 21], 'wooden floor'],
    ['salón de Varg', [40, 15, 54, 25], 'wooden floor'], ['perrera norte', [46, 12, 48, 13], 'wooden floor'], ['perrera sur', [46, 27, 48, 28], 'wooden floor'],
    ['puerta perrera norte', [47, 14, 47, 14], 'wooden floor'], ['puerta perrera sur', [47, 26, 47, 26], 'wooden floor'],
  ],
}
const FOSO = { c: [10, 13] as [number, number], r: 5 }        // z9: círculo (dx² + dy² ≤ r² + r)
const enFoso = (x: number, y: number) => (x - FOSO.c[0]) ** 2 + (y - FOSO.c[1]) ** 2 <= FOSO.r ** 2 + FOSO.r
// Celdas de las jaulas de la galería (z8): la celda (x, y) tiene barrotes en (x, y ± 1) hacia la galería
const CELDAS: [number, number, number][] = [[13, 32, 1], [16, 32, 1], [19, 32, 1], [22, 32, 1], [25, 32, 1], [28, 32, 1], [27, 39, -1], [30, 39, -1]]

// Muros: [brocha, casillas]. Se pintan sobre el suelo de la casilla (si no tiene, se le pone el del vecino).
const MUROS: [number, string, Pt[]][] = []
const linea = (z: number, brocha: string, x0: number, y0: number, x1: number, y1: number, salvo: (x: number, y: number) => boolean = () => false) => {
  const c: Pt[] = []
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (!salvo(x, y)) c.push([x, y, z])
  MUROS.push([z, brocha, c])
}
// z7: empalizada del patio (portón x26 y20-22; paso a la trampilla x32-34 y26), alcoba de la trampilla, torre de piedra
linea(7, 'palisade', 26, 14, 39, 14)
linea(7, 'palisade', 26, 15, 26, 26, (x, y) => y >= 20 && y <= 22)
linea(7, 'palisade', 27, 26, 39, 26, (x) => x >= 32 && x <= 34)
linea(7, 'palisade', 31, 27, 31, 29); linea(7, 'palisade', 35, 27, 35, 29); linea(7, 'palisade', 32, 29, 34, 29)
linea(7, 'stone wall', 40, 11, 54, 11); linea(7, 'stone wall', 40, 28, 54, 28)
linea(7, 'stone wall', 40, 12, 40, 27, (x, y) => y === 20); linea(7, 'stone wall', 54, 12, 54, 27)
// z8: sótano de piedra (galería, bajada, almacén, pasillo y borde del foso), bodega de madera
linea(8, 'stone wall', 31, 27, 35, 27); linea(8, 'stone wall', 31, 28, 31, 33); linea(8, 'stone wall', 35, 28, 35, 38)
linea(8, 'stone wall', 6, 33, 31, 33, (x) => (x >= 7 && x <= 10) || CELDAS.some(([cx, cy]) => cy === 32 && cx === x))
linea(8, 'stone wall', 6, 38, 34, 38, (x) => x === 17 || CELDAS.some(([cx, cy]) => cy === 39 && cx === x))
linea(8, 'stone wall', 6, 34, 6, 37)
linea(8, 'stone wall', 12, 39, 12, 46); linea(8, 'stone wall', 24, 39, 24, 46); linea(8, 'stone wall', 13, 46, 23, 46)
linea(8, 'stone wall', 6, 22, 6, 32); linea(8, 'stone wall', 11, 22, 11, 32)
linea(8, 'stone wall', 4, 17, 14, 17); linea(8, 'stone wall', 4, 18, 4, 22); linea(8, 'stone wall', 14, 18, 14, 22)
linea(8, 'stone wall', 5, 22, 6, 22); linea(8, 'stone wall', 11, 22, 13, 22)
for (const [cx, cy, d] of CELDAS) {               // cada celda: muro alrededor salvo el frente (barrotes)
  const fondo = cy - d                            // la celda es (cx, cy); el frente (barrotes) está en (cx, cy + d)
  linea(8, 'stone wall', cx - 1, Math.min(cy, fondo), cx - 1, Math.max(cy, fondo)); linea(8, 'stone wall', cx + 1, Math.min(cy, fondo), cx + 1, Math.max(cy, fondo))
  linea(8, 'stone wall', cx, fondo, cx, fondo)
}
linea(8, 'wooden wall', 30, 5, 40, 5); linea(8, 'wooden wall', 30, 6, 30, 10); linea(8, 'wooden wall', 40, 6, 40, 10)
linea(8, 'wooden wall', 31, 10, 32, 10); linea(8, 'wooden wall', 38, 10, 39, 10)
// z6: adarve con parapeto de empalizada por fuera; salón de piedra con tres huecos (puerta y dos perreras)
linea(6, 'palisade', 25, 8, 44, 8); linea(6, 'palisade', 25, 9, 25, 22); linea(6, 'palisade', 26, 22, 28, 22); linea(6, 'palisade', 44, 9, 44, 11)
linea(6, 'stone wall', 39, 14, 55, 14, (x) => x === 47); linea(6, 'stone wall', 39, 26, 55, 26, (x) => x === 47)
linea(6, 'stone wall', 39, 15, 39, 25, (x, y) => y >= 19 && y <= 21); linea(6, 'stone wall', 55, 15, 55, 25)
linea(6, 'stone wall', 45, 11, 49, 11); linea(6, 'stone wall', 45, 12, 45, 13); linea(6, 'stone wall', 49, 12, 49, 13)
linea(6, 'stone wall', 45, 29, 49, 29); linea(6, 'stone wall', 45, 27, 45, 28); linea(6, 'stone wall', 49, 27, 49, 28)

// Puntos con nombre (los usa fortaleza.lua). Todo en coordenadas de la plantilla.
const P = {
  // llegadas (D9) y cambios de piso
  entrada: [3, 46, 7] as Pt,
  trampilla: [33, 28, 7] as Pt, escalaSotano: [33, 28, 8] as Pt,            // 432 trampilla (z7) sobre 1948 escala (z8)
  agujero: [10, 18, 8] as Pt, llegadaFoso: [10, 18, 9] as Pt,               // 385 agujero, sin vuelta (D23)
  escalaFoso: [15, 13, 9] as Pt, llegadaTunel: [16, 12, 8] as Pt,           // la escala de mano la crea Lua al morir el Domador
  rampaTorre: [52, 26, 8] as Pt, bajadaTorre: [52, 26, 7] as Pt, llegadaTorre: [52, 27, 7] as Pt,   // 1954 (z8) bajo 485 (z7)
  escaleraTorre: [42, 13, 7] as Pt, bajadaAdarve: [42, 13, 6] as Pt, llegadaAdarve: [42, 12, 6] as Pt, // 1958 (z7) bajo 413 (z6)
  // packs (centro) y jefes
  P1: [5, 31, 7] as Pt, P2: [20, 21, 7] as Pt, P3: [25, 35, 8] as Pt, P4: [12, 35, 8] as Pt, Op: [18, 42, 8] as Pt,
  P5: [47, 19, 7] as Pt, P6: [33, 10, 6] as Pt,
  garra: [35, 20, 7] as Pt, domador: [10, 11, 9] as Pt, varg: [49, 20, 6] as Pt,
  // hogueras de control (C1 encendida; C2 y C3 apagadas hasta matar a J1 / J2)
  hoguera1: [5, 44, 7] as Pt, hoguera2: [29, 23, 7] as Pt, hoguera3: [33, 8, 8] as Pt,
  // barreras y puertas (Lua)
  puertaTorre: [40, 20, 7] as Pt, puertaAlmacen: [17, 38, 8] as Pt, palanca: [20, 34, 8] as Pt,
  cofreOpcional: [22, 44, 8] as Pt, prisionero: [14, 40, 8] as Pt, barrilBodega: [37, 6, 8] as Pt,
  salida: [52, 23, 6] as Pt, trono: [54, 20, 6] as Pt, cofreVarg: [54, 23, 6] as Pt,
}
const BARRERAS: Record<string, Pt[]> = {
  porton: [[26, 20, 7], [26, 21, 7], [26, 22, 7]],
  trampilla: [[32, 27, 7], [33, 27, 7], [34, 27, 7]],
  foso: [[7, 33, 8], [8, 33, 8], [9, 33, 8], [10, 33, 8]],
  salon: [[39, 19, 6], [39, 20, 6], [39, 21, 6]],
  perreraN: [[47, 14, 6]], perreraS: [[47, 26, 6]],
}
const ARENAS: Record<string, [R, number]> = { garra: [[27, 15, 39, 25], 7], varg: [[40, 15, 54, 25], 6], domador: [[FOSO.c[0] - FOSO.r, FOSO.c[1] - FOSO.r, FOSO.c[0] + FOSO.r, FOSO.c[1] + FOSO.r], 9] }
// Sitios de los monstruos de cada pack (el primero se quita con 2 jugadores, D7) y de los adds de los jefes
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Bandido', [4, 30, 7]], ['Bandido', [6, 30, 7]], ['Arquero Bandido', [5, 33, 7]]],
  P2: [['Perro de Guerra', [21, 22, 7]], ['Bandido Veterano', [19, 20, 7]], ['Bandido Veterano', [21, 20, 7]]],
  P3: [['Perro de Guerra', [24, 36, 8]], ['Perro de Guerra', [26, 36, 8]], ['Carcelero', [25, 34, 8]]],
  P4: [['Perro de Guerra', [11, 36, 8]], ['Perro de Guerra', [13, 36, 8]], ['Carcelero', [12, 34, 8]]],
  Op: [['Maton', [17, 41, 8]], ['Maton', [19, 41, 8]], ['Contable', [18, 44, 8]]],
  P5: [['Arquero Bandido', [48, 21, 7]], ['Bandido Veterano', [46, 18, 7]], ['Bandido Veterano', [48, 18, 7]]],
  P6: [['Bandido Veterano', [34, 10, 6]], ['Arquero Bandido', [31, 9, 6]], ['Arquero Bandido', [32, 11, 6]]],
}
const ADDS = {
  garraPorton: [[27, 21, 7], [27, 22, 7]] as Pt[],                          // «¡A la puerta!» al 50 %
  jaulasFoso: [[7, 10, 9], [13, 10, 9], [7, 16, 9], [13, 16, 9]] as Pt[],      // los perros salen al lado de cada jaula
  jauriaN: [[47, 13, 6], [46, 12, 6]] as Pt[], jauriaS: [[47, 27, 6], [48, 28, 6]] as Pt[],
}
// Luces que enciende Lua (D19): sección 2 al morir Garra, sección 3 al morir el Domador, el salón al abrir su puerta
const LUCES: Record<string, Pt[]> = { s2: [], s3: [], salon: [] }
// Hitos a ≤ 7 de cada llegada (D31): [llegada, hito]
const HITOS: [string, Pt, string][] = []

// ── Construcción ─────────────────────────────────────────────────────────────────────────────────────────────
const map = createEmptyMap()
map.version = 2; map.width = 2048; map.height = 2048; map.majorItems = 4; map.minorItems = 4
map.rawDescriptions = ['[INSTANCIA] Fortaleza de los Bandidos v2 (tools/map-editor/scripts/construir_fortaleza_v2.mts)']
map.description = map.rawDescriptions[0]
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Fortaleza v2')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const brocha = new Map<string, string>()   // "x,y,z" -> brocha de suelo (para el plano)
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const suelo = (x: number, y: number, z: number, n: string) => {
  if (x < 0 || y < 0 || x >= LADO || y >= LADO) throw new Error(`(${x},${y},${z}) fuera de la plantilla`)
  mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }); brocha.set(k3(x, y, z), n)
}
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
}
const sueloUnico = (x: number, y: number, z: number, id: number) => {   // casilla cuyo suelo es un objeto especial (agujero, escalera)
  if (!flags(id).bank) throw new Error(`${id} no es un suelo`)
  mut.setTileItems(x, y, z, [{ id }]); brocha.set(k3(x, y, z), 'paso')
}
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// 1. Suelos
const pisable = new Set<string>()
// en la senda y la explanada, manchas de hierba sobre la tierra (D34: varias familias de suelo por bioma)
const mancha = (x: number, y: number) => Math.sin(x * 0.9 + y * 0.4) + Math.cos(y * 0.7 - x * 0.3) > 1.25
for (const z of [6, 7, 8]) for (const [n, r, b] of Z[z]) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
  suelo(x, y, z, z === 7 && b === 'dirt' && n !== 'portón' && mancha(x, y) ? 'grass' : b); pisable.add(k3(x, y, z))
}
for (let y = 0; y < LADO; y++) for (let x = 0; x < LADO; x++) if (enFoso(x, y)) { suelo(x, y, 9, 'cave'); pisable.add(k3(x, y, 9)) }
// Celdas de las jaulas (z8): barro y paja detrás de los barrotes
for (const [cx, cy, d] of CELDAS) { suelo(cx, cy, 8, 'muddy floor'); suelo(cx, cy + d, 8, 'muddy floor') }
// Muros: la casilla del muro necesita suelo; se usa el de su vecino transitable
for (const [z, , cas] of MUROS) for (const [x, y] of cas) if (!T(x, y, z)) {
  const v = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]].map(([dx, dy]) => brocha.get(k3(x + dx, y + dy, z))).find(b => b && b !== 'paso' && b !== 'cave')
  suelo(x, y, z, v ?? (z === 8 ? 'stone floor' : 'wooden floor'))
}
// z7: el resto de la plantilla es roca (la garganta) y el barranco con el río; z8: la roca alrededor de la cueva la
// dibuja el borde de la brocha «cave» (lo que no tiene casilla no se pisa ni se ve, D39)
// El río serpentea fuera del recorrido (x 11-14 en el puente, y 18-24); nunca a menos de 2 casillas de lo pisable.
const cercaDePisable = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (pisable.has(k3(x + dx, y + dy, 7))) return true; return false }
const RIO = new Map<number, [number, number]>()   // y -> [x0, x1]
const rioCabe = (x0: number, x1: number, y: number) => { for (let x = x0; x <= x1; x++) if (x < 0 || x >= LADO || cercaDePisable(x, y, 1) || T(x, y, 7)) return false; return true }
// del puente hacia fuera, una fila cada vez: el desvío cambia como mucho 1 casilla por fila (orilla en escalera suave)
for (const paso of [1, -1]) {
  let prev = 0
  for (let y = 21; y >= 0 && y < LADO; y += paso) {
    const lejos = Math.min(1, Math.max(0, (Math.abs(y - 21) - 4) / 6))         // 0 en el puente, 1 lejos de él
    const quiere = Math.round(lejos * (2.4 * Math.sin(y * 0.19 + 0.8) + 0.9 * Math.sin(y * 0.47)))
    let d = Math.max(prev - 1, Math.min(prev + 1, quiere))
    while (d !== 0 && !rioCabe(11 + d, 14 + d, y)) d -= Math.sign(d)
    const ancho = lejos > 0.9 && Math.sin(y * 0.37) > 0.4 && rioCabe(11 + d, 15 + d, y) ? 5 : 4   // remansos de 5
    RIO.set(y, [11 + d, 10 + d + ancho]); prev = d
  }
}
const enRio = (x: number, y: number) => { const r = RIO.get(y); return !!r && x >= r[0] && x <= r[1] }
// Matorrales de hierba seca en la roca, lejos del camino y del agua: cada casilla lleva una mata, un árbol seco o
// hierba alta que bloquea (se ven pero no se pisan: D39 no cambia; lo comprueba el paso 1 del exterior)
const cercaDeRio = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (enRio(x + dx, y + dy)) return true; return false }
const matorral = (x: number, y: number) => x > 0 && y > 0 && x < LADO - 1 && y < LADO - 1 && !cercaDePisable(x, y, 2) && !cercaDeRio(x, y, 1) &&
  Math.sin(x * 0.27 + y * 0.13) + Math.cos(y * 0.31 - x * 0.19 + 1.7) + 0.7 * Math.sin((x - y) * 0.21) + 0.35 * Math.sin(x * 0.9) * Math.cos(y * 0.8) > 1.15
const MATORRAL: Pt[] = []
for (let y = 0; y < LADO; y++) for (let x = 0; x < LADO; x++) {
  if (T(x, y, 7)) continue
  suelo(x, y, 7, enRio(x, y) ? 'sea' : matorral(x, y) ? 'grass (dried)' : 'mountain')
  if (matorral(x, y) && !enRio(x, y)) MATORRAL.push([x, y, 7])
}
// Puente de cuerda (2253, tramo horizontal) sobre el río
for (let y = 20; y <= 22; y++) for (let x = 11; x <= 14; x++) { mut.setTileItems(x, y, 7, [{ id: 2253 }]); brocha.set(k3(x, y, 7), 'puente'); pisable.add(k3(x, y, 7)) }
mut.borderizeSelection(tocadas)
// el borde del agua no va encima del puente (tapaba las cuerdas: se veía de casilla y media)
for (let y = 20; y <= 22; y++) for (let x = 11; x <= 14; x++) mut.setTileItems(x, y, 7, [{ id: 2253 }])
for (const [z, b, cas] of MUROS) for (const [x, y] of cas) { mut.paintWall(x, y, z, wb(b)); pisable.delete(k3(x, y, z)) }

// La arena forceuse oculta la escala dinámica al usar la casilla (OTClient recorre suelo primero).
const tileEscalaFoso = T(...P.escalaFoso)!
mut.setTileItems(...P.escalaFoso, tileEscalaFoso.items.map((i, n) => n === 0 ? { ...i, id: 7756 } : i))

// 2. Cambios de piso (los objetos de verdad; la comprobación de abajo exige que el motor los entienda así)
sueloUnico(...P.trampilla, 432)
poner(...P.escalaSotano, 1948)
sueloUnico(...P.agujero, 385)
poner(...P.rampaTorre, 1954)
sueloUnico(...P.bajadaTorre, 485)
poner(...P.escaleraTorre, 1958)
sueloUnico(...P.bajadaAdarve, 413)
for (const [id, dir] of [[432, 'down'], [385, 'down'], [485, 'down'], [413, 'down'], [1954, 'south'], [1958, 'north']] as [number, string][])
  if (cambioPiso.get(id) !== dir) throw new Error(`floorchange de ${id}: ${cambioPiso.get(id)} (se esperaba ${dir})`)

// Puertas fijas de la plantilla (cerradas; Lua les pone actionid y las abre): torre→patio y almacén. La puerta va en
// el sentido del muro que la sostiene: 6254 en un muro vertical (se pasa E↔O), 6256 en uno horizontal (N↔S). Lua
// cuenta con esas dos (fortaleza.lua: conAid 6254, PUERTA_TORRE_ABIERTA 6255, PUERTA_ALMACEN_ABIERTA 6257).
const esMuroEn = (x: number, y: number, z: number) => MUROS.some(([mz, , c]) => mz === z && c.some(p => p[0] === x && p[1] === y))
const muroVertical = (x: number, y: number, z: number) => {
  const v = esMuroEn(x, y - 1, z) && esMuroEn(x, y + 1, z), h = esMuroEn(x - 1, y, z) && esMuroEn(x + 1, y, z)
  if (v === h) throw new Error(`(${x},${y},${z}): el hueco no está entre dos muros en línea`)
  return v
}
for (const [p, quiere] of [[P.puertaTorre, 6254], [P.puertaAlmacen, 6256]] as [Pt, number][]) {
  const id = muroVertical(...p) ? 6254 : 6256
  if (id !== quiere) throw new Error(`puerta ${p}: el muro pide ${id} y fortaleza.lua usa ${quiere}`)
  poner(...p, id); pisable.delete(k3(...p))
}
// Extremos de muro que dan a una puerta o a un hueco: pieza recta, como Tibia (YATME deja ahí un «pole»)
enderezarExtremos(map, reg, flags)
const PUERTAS = new Set([6254, 6256])

// 3. Decoración
const libre = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || !pisable.has(k3(x, y, z))) return false
  return t.items.length === 1 || t.items.slice(1).every(i => flags(i.id).clip)
}
const reservado = new Set<string>()
const reservar = (p: Pt, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(p[0] + dx, p[1] + dy, p[2])) }
for (const k of Object.keys(PACKS)) { reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) reservar(p, 0) }
for (const p of [P.entrada, P.escalaSotano, P.llegadaFoso, P.escalaFoso, P.llegadaTunel, P.llegadaTorre, P.bajadaTorre, P.llegadaAdarve, P.escaleraTorre,
  P.garra, P.domador, P.varg, P.salida, P.puertaTorre, P.puertaAlmacen, P.palanca, P.cofreOpcional, P.barrilBodega]) reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) reservar(p, 0)
reservar(P.garra, 3); reservar(P.varg, 3); reservar(P.domador, 2)    // D13: nada en las 3 casillas del jefe
const deco = (x: number, y: number, z: number, id: number, etiqueta = 'deco') => {
  if (reservado.has(k3(x, y, z))) throw new Error(`deco ${id} en casilla reservada (${x},${y},${z})`)
  poner(x, y, z, id); if (flags(id).unpass) pisable.delete(k3(x, y, z)); suma(etiqueta)
}
const doodad = (x: number, y: number, z: number, n: string, etiqueta = 'deco') => {
  const antes = new Set(map.tiles.keys())
  mut.paintDoodad(x, y, z, db(n)); suma(etiqueta)
  // un doodad compuesto puede ocupar varias casillas: las que quedan bloqueadas dejan de ser pisables
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
    const t = T(x + dx, y + dy, z); if (!t) continue
    if (t.items.some(i => flags(i.id).unpass)) pisable.delete(k3(x + dx, y + dy, z))
  }
  if (map.tiles.size !== antes.size) throw new Error(`doodad «${n}» creó casillas fuera del plano en (${x},${y},${z})`)
}
const luz = (p: Pt, id: number, grupo?: string) => { deco(p[0], p[1], p[2], id, 'luces'); if (grupo) LUCES[grupo].push(p) }
// Luces: antorchas de muro (2928/2930 apagadas → 2929/2931), braseros siempre encendidos (2111, 2115), fuegos de
// ramas en el suelo (30252 apagado → 30253; la hoguera de control encendida es 30254, el fuego grande)
const ANTORCHA_S = 2928, ANTORCHA_E = 2930, ANTORCHA_S_ON = 2929, ANTORCHA_E_ON = 2931, BRASERO_OFF = 30252, BRASERO_ON = 2111
const HOGUERA_OFF = 30252, HOGUERA_ON = 30254
// Antorcha en un muro (2928 en muros horizontales, cuelga hacia el sur; 2930 en verticales, hacia el este)
const esMuro = (x: number, y: number, z: number) => MUROS.some(([mz, , c]) => mz === z && c.some(p => p[0] === x && p[1] === y))
const antorcha = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  // en Tibia solo se cuelga en la cara que se ve: muro con la sala al sur (cuelga al sur) o al este (cuelga al este)
  if (!esMuro(x, y, z)) throw new Error(`antorcha: (${x},${y},${z}) no es un muro`)
  const horizontal = pisable.has(k3(x, y + 1, z)) && !pisable.has(k3(x + 1, y, z))
  if (!horizontal && !pisable.has(k3(x + 1, y, z))) throw new Error(`antorcha: (${x},${y},${z}) no da a una sala por el sur ni por el este`)
  const id = horizontal ? (encendida ? ANTORCHA_S_ON : ANTORCHA_S) : (encendida ? ANTORCHA_E_ON : ANTORCHA_E)
  poner(x, y, z, id); suma('luces'); if (grupo) LUCES[grupo].push([x, y, z])
}
// Objetos de muro con dos variantes [muro horizontal (sala al S), muro vertical (sala al E)]
const CADENA: [number, number] = [5483, 5482], ARMERO_V = 6112, TRONO_O = 2356
const colgar = (x: number, y: number, z: number, [h, v]: [number, number]) => {
  if (!esMuro(x, y, z)) throw new Error(`colgar: (${x},${y},${z}) no es un muro`)
  const id = pisable.has(k3(x, y + 1, z)) ? h : pisable.has(k3(x + 1, y, z)) ? v : 0
  if (!id) throw new Error(`colgar: (${x},${y},${z}) no da a una sala por el S ni por el E`)
  poner(x, y, z, id); suma('deco')
}

// z7 · Sección 1: la senda, el recodo del carro y la explanada (bosque y roca, luces encendidas: es su campamento)
// Hogueras: la de la entrada arde desde el principio
for (const [p, id] of [[P.hoguera1, HOGUERA_ON], [P.hoguera2, HOGUERA_OFF], [P.hoguera3, HOGUERA_OFF]] as [Pt, number][]) { poner(...p, id); pisable.delete(k3(...p)); suma('luces') }
// La garganta: rocas grandes, piedras y árboles secos sobre la roca junto a los caminos (D34)
const cercaDeCamino = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (pisable.has(k3(x + dx, y + dy, 7))) return true; return false }
for (let y = 1; y < LADO - 2; y++) for (let x = 1; x < LADO - 2; x++) {
  if (brocha.get(k3(x, y, 7)) !== 'mountain' || T(x, y, 7)!.items.length > 1) continue
  const cerca = cercaDeCamino(x, y, 3), r = Math.random()
  if (cerca && r < 0.035 && [[1, 0], [0, 1], [1, 1]].every(([dx, dy]) => brocha.get(k3(x + dx, y + dy, 7)) === 'mountain' && T(x + dx, y + dy, 7)!.items.length === 1)) {
    const [a, b, c, d] = elegir([[1783, 1784, 1785, 1786], [1787, 1788, 1789, 1790]])
    poner(x, y, 7, a); poner(x + 1, y, 7, b); poner(x, y + 1, 7, c); poner(x + 1, y + 1, 7, d); suma('rocas')
  } else if (r < (cerca ? 0.12 : 0.04)) { poner(x, y, 7, elegir([1855, 1856, 1857, 1858, 4579, 4579])); suma('piedras') }
  else if (r < (cerca ? 0.16 : 0.06)) { poner(x, y, 7, elegir([3623, 3624, 3633, 3614, 7024])); suma('árboles') }
}
// Hito de la entrada (≤ 7): la pica con calaveras de Varg sobre la roca, junto a la senda
deco(6, 41, 7, 7058, 'hitos'); HITOS.push(['entrada', [6, 41, 7], 'pica con calaveras'])
deco(1, 44, 7, 3614); deco(6, 37, 7, 3621); deco(1, 38, 7, 7024)                   // árboles sobre la roca de la garganta
// Recodo del Carro (set-piece D32: asaltaron una caravana): carro volcado, cajas rotas, sangre y restos de fuego
doodad(8, 33, 7, 'caravan wagon chassis', 'set-piece'); deco(8, 29, 7, 2471); deco(9, 29, 7, 2471)
for (const [x, y] of [[7, 31], [8, 31], [3, 34], [9, 32]] as [number, number][]) doodad(x, y, 7, 'wooden trash', 'set-piece')
doodad(7, 34, 7, 'blood', 'set-piece'); deco(2, 29, 7, HOGUERA_OFF, 'set-piece'); deco(1, 28, 7, 2742)
luz([5, 24, 7], BRASERO_ON); luz([10, 19, 7], BRASERO_ON)
// Explanada del Portón: tiendas de la guardia, leña, braseros; el patio asoma detrás de la empalizada
doodad(16, 16, 7, 'gray striped tent', 'set-piece'); luz([17, 26, 7], BRASERO_ON); luz([24, 16, 7], BRASERO_ON)
deco(15, 26, 7, 2742); deco(15, 25, 7, 2744); doodad(24, 26, 7, 'wood pile')
// Patio de Armas (arena J1): 4 braseros en las esquinas (D15), mesa de guerra con el mapa al norte (set-piece)
for (const p of [[27, 15, 7], [39, 15, 7], [27, 25, 7], [39, 25, 7]] as Pt[]) luz(p, BRASERO_ON)
doodad(30, 15, 7, 'map board', 'set-piece'); deco(32, 15, 7, 2471); doodad(36, 15, 7, 'weapon rack', 'set-piece')
deco(28, 24, 7, 2523)
// Torre, planta baja (cuerpo de guardia, sección 3): madera, armeros, camastros; antorchas apagadas
deco(53, 24, 7, ARMERO_V, 'set-piece');   // contra el muro E: la variante vertical
 HITOS.push(['llegada a la torre', [53, 24, 7], 'armero'])
deco(50, 12, 7, 6109); doodad(52, 13, 7, 'straw mat 2sqm'); doodad(44, 26, 7, 'straw mat 2sqm'); deco(41, 26, 7, 2523)   // armero pegado al muro N (6109), no suelto
for (const [x, y] of [[44, 11], [48, 11], [40, 15], [40, 25]] as [number, number][]) antorcha(x, y, 7, false, 's3')

// z8 · Sección 2: el sótano (losa, barro y paja, jaulas) — antorchas apagadas hasta matar a Garra
for (const [cx, cy, d] of CELDAS) {
  poner(cx, cy + d, 8, muroVertical(cx, cy + d, 8) ? 2184 : 2185); pisable.delete(k3(cx, cy + d, 8))   // barrotes en el sentido del muro (2185 horizontal)
  if (Math.random() < 0.5) doodad(cx, cy, 8, 'bones'); else poner(cx, cy, 8, elegir([5484, 5486, 5488]))
}
// paja y barro sueltos en la galería (D34)
for (let y = 34; y <= 37; y++) for (let x = 7; x <= 34; x++) if (libre(x, y, 8) && !reservado.has(k3(x, y, 8)) && Math.random() < 0.18) { poner(x, y, 8, elegir([5484, 5485, 5486, 5487, 5488, 5489, 5490])); suma('paja') }
HITOS.push(['bajada al sótano', [28, 32, 8], 'jaula con huesos'])
for (const [x, y] of [[34, 34], [7, 37]] as [number, number][]) luz([x, y, 8], BRASERO_OFF, 's2')
// (14,33) y (23,33) eran esquinas de las jaulas (pieza vertical): una antorcha de muro horizontal no se sostiene ahí
antorcha(31, 30, 8, false, 's2'); antorcha(6, 35, 8, false, 's2'); antorcha(30, 33, 8, false, 's2'); antorcha(6, 26, 8, false, 's2')
antorcha(6, 30, 8, false, 's2')
// Borde del foso: braseros y el agujero (brilla, D20: lo hace Lua con un efecto)
luz([5, 18, 8], BRASERO_OFF, 's2'); luz([13, 18, 8], BRASERO_OFF, 's2')
// Almacén del Contable (opcional, D29c): cajas y barriles, el prisionero encadenado con la nota (Lua), el cofre
for (const [x, y] of [[13, 45], [14, 45], [13, 44], [23, 39], [22, 39], [23, 40]] as [number, number][]) deco(x, y, 8, elegir([2471, 2473, 2523]))
doodad(14, 40, 8, 'cage with a victim', 'set-piece'); colgar(15, 38, 8, CADENA)   // la cadena va en el muro, no en el suelo
doodad(20, 45, 8, 'stack of scrolls', 'set-piece'); luz([13, 42, 8], BRASERO_OFF)
// Túnel y Bodega (respiro, D3c): barriles, leña, la hoguera 3; antorchas apagadas hasta matar al Domador
for (const [x, y] of [[31, 6], [32, 6], [31, 7], [39, 6], [39, 7], [38, 9]] as [number, number][]) deco(x, y, 8, elegir([2523, 2519, 2523]))
doodad(35, 6, 8, 'wood pile'); deco(36, 9, 8, 2471)
luz([20, 13, 8], BRASERO_ON); HITOS.push(['llegada al túnel', [18, 11, 8], 'brasero y barriles'])
deco(18, 11, 8, 2523); deco(19, 11, 8, 2519)
for (const p of [[25, 11, 8], [44, 13, 8], [50, 11, 8]] as Pt[]) luz(p, BRASERO_OFF, 's3')
luz([53, 19, 8], BRASERO_OFF, 's3')
// el túnel: piedras sueltas (cueva natural, D34)
for (let y = 11; y <= 26; y++) for (let x = 16; x <= 53; x++) if (brocha.get(k3(x, y, 8)) === 'cave' && libre(x, y, 8) && !reservado.has(k3(x, y, 8)) && Math.random() < 0.06) { poner(x, y, 8, elegir([1855, 1857, 1858, 3116])); suma('piedras') }

// z9 · El Foso: cuatro jaulas en las diagonales (de ahí salen los perros), huesos, 4 braseros en el borde
for (const p of ADDS.jaulasFoso) { const j: Pt = [p[0] + (p[0] < FOSO.c[0] ? -1 : 1), p[1], 9]; if (!enFoso(j[0], j[1])) throw new Error(`jaula fuera del foso ${j}`); deco(j[0], j[1], 9, 23697, 'set-piece') }
for (const p of [[5, 13, 9], [10, 8, 9], [15, 11, 9], [15, 15, 9]] as Pt[]) luz(p, BRASERO_ON)
HITOS.push(['llegada al foso', [6, 16, 9], 'jaula de los perros'])
for (const [x, y] of [[8, 14], [12, 9], [13, 13]] as [number, number][]) if (!reservado.has(k3(x, y, 9))) doodad(x, y, 9, 'bones')

// z6 · Sección 3: adarve (empalizada por fuera, el patio a la vista), pasarela con estandartes rotos, Salón de Varg
HITOS.push(['llegada al adarve', [40, 11, 6], 'estandarte del adarve'])
doodad(40, 11, 6, 'barbarian banner', 'set-piece'); doodad(36, 21, 6, 'barbarian banner', 'set-piece'); doodad(30, 21, 6, 'barbarian banner', 'set-piece')
for (const p of [[26, 9, 6], [43, 9, 6]] as Pt[]) luz(p, BRASERO_OFF, 's3')
// Salón: trono al este, 2 columnas, 4 braseros en las esquinas (se encienden al abrirse la puerta), alfombra
deco(P.trono[0], P.trono[1], 6, TRONO_O, 'set-piece');   // mira al O (a la puerta); el de piedra 7277 es media pieza y mira al S
 HITOS.push(['puerta del salón', [40, 15, 6], 'braseros de las esquinas del salón'])
deco(44, 17, 6, 2263); deco(44, 23, 6, 2263)
for (const p of [[40, 15, 6], [54, 15, 6], [40, 25, 6], [54, 25, 6]] as Pt[]) luz(p, 2115)
for (const [x, y] of [[43, 14], [51, 14], [39, 16], [39, 24]] as [number, number][]) antorcha(x, y, 6, false, 'salon')   // no encima del estandarte (42,15)
for (let y = 19; y <= 21; y++) for (let x = 40; x <= 52; x++) mut.paintCarpet(x, y, 6, cbr('red carpet'))
doodad(53, 16, 6, 'stack of scrolls'); deco(P.cofreVarg[0], P.cofreVarg[1], 6, 2472, 'set-piece')
doodad(42, 15, 6, 'barbarian banner'); doodad(51, 25, 6, 'barbarian banner')
for (const [x, y] of [[47, 12], [47, 28]] as [number, number][]) doodad(x, y, 6, 'bones')

// ── 3b. Exterior (fuera del recorrido): la garganta deja de ser roca gris lisa ──────────────────────────────────
// Solo casillas que no se pisan (roca 'mountain' y agua) o, en la cueva, objetos que no bloquean: el recorrido, las
// casillas pisables, los puntos, packs, barreras y arenas no cambian (las comprobaciones de abajo lo exigen).
const esRoca = (x: number, y: number) => ['mountain', 'earth mountain'].includes(brocha.get(k3(x, y, 7)) ?? '')
const rocaPura = (x: number, y: number) => esRoca(x, y) && T(x, y, 7)?.items.length === 1
const ruido = (x: number, y: number, a: number, b: number, c: number) => Math.sin(x * a + y * b) + Math.cos(y * a * 0.9 - x * b * 1.3 + c) + 0.6 * Math.sin((x + y) * c)
// 1. Matorrales: hierba seca (ya pintada con su borde) cubierta casilla a casilla por algo que bloquea
for (const [x, y] of MATORRAL) {
  const r = Math.random()
  const id = r < 0.28 ? elegir([9997, 9998, 9999]) : r < 0.55 ? elegir([3684, 12653, 3681]) : r < 0.88 ? elegir([3623, 3624]) : elegir([3682, 7024])
  if (!flags(id).unpass) throw new Error(`matorral: ${id} no bloquea`)
  poner(x, y, 7, id); suma('ext:matorral')
}
const sinAlfombra = (x: number, y: number) => rocaPura(x, y)
// 2. Orillas del río: piedras mojadas, cantos y raíces en la roca que toca el agua
const tocaRio = (x: number, y: number) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => enRio(x + dx, y + dy))
for (let y = 0; y < LADO; y++) for (let x = 0; x < LADO; x++) {
  if (!tocaRio(x, y) || !esRoca(x, y) || cercaDePisable(x, y, 1)) continue
  const r = Math.random()
  if (r < 0.16) { poner(x, y, 7, elegir([13157, 13158, 13159, 13160, 13165])); suma('ext:orilla') }
  else if (r < 0.34) { poner(x, y, 7, elegir([13161, 13162, 13163, 13164, 1855, 1857])); suma('ext:orilla') }
  else if (r < 0.40) { poner(x, y, 7, elegir([3623, 7024, 12653])); suma('ext:orilla') }
}
// 3. Bordes del barranco: la roca que toca el camino lleva cantos y matas secas (marca el borde del paso)
for (let y = 0; y < LADO; y++) for (let x = 0; x < LADO; x++) {
  if (!sinAlfombra(x, y) || !cercaDePisable(x, y, 1) || tocaRio(x, y)) continue
  const r = Math.random()
  if (r < 0.10) { poner(x, y, 7, elegir([1855, 1856, 1857, 1858, 4579, 13161, 13163])); suma('ext:borde') }
  else if (r < 0.15) { poner(x, y, 7, elegir([3614, 3633, 7024, 12653])); suma('ext:borde') }
}
// 4. Lejos del camino: grupos de rocas grandes, cantos, árboles secos y troncos (la garganta, en racimos)
for (let y = 1; y < LADO - 2; y++) for (let x = 1; x < LADO - 2; x++) {
  if (!sinAlfombra(x, y) || cercaDePisable(x, y, 2) || tocaRio(x, y)) continue
  const racimo = ruido(x + 7, y + 31, 0.41, 0.33, 0.9) > 0.7                    // densidad a manchas, no uniforme
  const r = Math.random()
  if (racimo && r < 0.09 && [[1, 0], [0, 1], [1, 1]].every(([dx, dy]) => sinAlfombra(x + dx, y + dy) && !tocaRio(x + dx, y + dy))) {
    const [a, b, c, d] = elegir([[1783, 1784, 1785, 1786], [1787, 1788, 1789, 1790]])
    poner(x, y, 7, a); poner(x + 1, y, 7, b); poner(x, y + 1, 7, c); poner(x + 1, y + 1, 7, d); suma('ext:rocas')
  } else if (r < (racimo ? 0.30 : 0.12)) { poner(x, y, 7, elegir([1855, 1856, 1857, 1858, 4579, 13161, 13162, 13163, 13164, 13166, 13167])); suma('ext:cantos') }
  else if (r < (racimo ? 0.38 : 0.16)) { poner(x, y, 7, elegir([3623, 3624, 3633, 3614, 7024, 12653])); suma('ext:árboles') }
  else if (r < (racimo ? 0.42 : 0.18)) { poner(x, y, 7, elegir([13157, 13159, 13165, 13647])); suma('ext:peñas') }
}
// 5. Cueva (z8 túnel, z9 foso): setas, raíces y piedras húmedas que NO bloquean, pegadas a la pared; nada en las
//    casillas reservadas ni a menos de 3 de un jefe (D13)
const pared = (x: number, y: number, z: number) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => !pisable.has(k3(x + dx, y + dy, z)))
const CUEVA_DECO = [3906, 3907, 3914, 3915, 3916, 3917, 3918, 3919, 19375, 19376, 19377, 19378, 13161, 13162, 13163, 13164, 13166, 13167]
for (const z of [8, 9]) for (let y = 0; y < LADO; y++) for (let x = 0; x < LADO; x++) {
  if (brocha.get(k3(x, y, z)) !== 'cave' || !libre(x, y, z) || reservado.has(k3(x, y, z))) continue
  const borde = pared(x, y, z)
  if (z === 9 && (x - FOSO.c[0]) ** 2 + (y - FOSO.c[1]) ** 2 < (FOSO.r - 1) ** 2) continue   // el foso: solo el anillo exterior
  if (Math.random() < (borde ? 0.22 : 0.03)) { poner(x, y, z, elegir(CUEVA_DECO)); suma('ext:cueva') }
}
mut.commitBatch()

// ── Comprobaciones ───────────────────────────────────────────────────────────────────────────────────────────
const fallos: string[] = []
const transitable = (x: number, y: number, z: number, abiertas: boolean) => {
  const t = T(x, y, z); if (!t || !t.items.length || !flags(t.items[0].id).bank) return false
  if (t.items.some(i => flags(i.id).unpass && !(abiertas && PUERTAS.has(i.id)))) return false
  if (!abiertas) for (const k of Object.keys(BARRERAS)) if (BARRERAS[k].some(p => p[0] === x && p[1] === y && p[2] === z)) return false
  if (!abiertas && x === P.puertaTorre[0] && y === P.puertaTorre[1] && z === 7) return false
  return true
}
for (const t of map.tiles.values()) {
  if (!t.items.length || !flags(t.items[0].id).bank) fallos.push(`(${t.x},${t.y},${t.z}) sin suelo`)
  for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente en (${t.x},${t.y},${t.z})`)
  if (t.x >= LADO || t.y >= LADO) fallos.push(`(${t.x},${t.y}) fuera de 56 × 56`)
}
if (flags(T(...P.escalaFoso)!.items[0].id).forceuse) fallos.push('suelo usable oculta la escala del foso')
// Piezas con orientación (muros, puertas, rejas, colgados, tronos, armeros) y barreras de Lua que cierran su hueco
const malOrientadas = revisarOrientacion(map, reg, { flags, barreras: BARRERAS })
for (const e of malOrientadas) fallos.push(`orientación: ${e}`)
// Enlaces entre pisos como los resuelve Canary (Tile::queryDestination): bajar por un objeto «down» lleva a (x,y,z+1)
// desplazado según la subida de abajo; subir por «north» lleva a (x,y-1,z-1), por «south» a (x,y+1,z-1). La escala
// (1948) la resuelve ladder_up.lua (al sur o la primera libre). La escala del foso es de Lua (actionid).
const enlaces = (x: number, y: number, z: number): Pt[] => {
  const t = T(x, y, z); if (!t) return []
  const r: Pt[] = []
  for (const i of t.items) {
    const fc = cambioPiso.get(i.id)
    if (fc === 'down') {
      const abajo = T(x, y, z + 1); let dy = 0
      for (const j of abajo?.items ?? []) { const f = cambioPiso.get(j.id); if (f === 'north') dy = 1; if (f === 'south') dy = -1 }
      r.push([x, y + dy, z + 1])
    } else if (fc === 'north') r.push([x, y - 1, z - 1])
    else if (fc === 'south') r.push([x, y + 1, z - 1])
    if (i.id === 1948) r.push(transitable(x, y + 1, z - 1, true) ? [x, y + 1, z - 1] : [x, y - 1, z - 1])
  }
  if (x === P.escalaFoso[0] && y === P.escalaFoso[1] && z === 9) r.push(P.llegadaTunel)
  return r
}
function bfs(desde: Pt, abiertas: boolean) {
  const prev = new Map<string, string | null>([[k3(...desde), null]]); const cola: Pt[] = [desde]
  while (cola.length) {
    const [x, y, z] = cola.shift()!
    const sig: Pt[] = enlaces(x, y, z)
    if (!T(x, y, z)?.items.some(i => cambioPiso.has(i.id))) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) sig.push([x + dx, y + dy, z])
    for (const n of sig) {
      const k = k3(...n)
      if (prev.has(k)) continue
      // la casilla con un cambio de piso se pisa (y te lleva); la escala 1948 se usa desde la propia casilla
      if (!transitable(...n, abiertas) && !(T(...n)?.items.some(i => cambioPiso.has(i.id)))) continue
      prev.set(k, k3(x, y, z)); cola.push(n)
    }
  }
  return prev
}
const camino = (prev: Map<string, string | null>, a: Pt) => { let k: string | null | undefined = k3(...a), n = 0; if (!prev.has(k)) return -1; while ((k = prev.get(k!)) != null) n++; return n }
// 1. con todo abierto (y la escala del foso puesta) se llega a todo
const todo = bfs(P.entrada, true)
for (const [n, p] of Object.entries(P)) if (!['trono', 'cofreVarg', 'prisionero', 'palanca', 'barrilBodega', 'cofreOpcional', 'puertaAlmacen', 'trampilla', 'agujero', 'rampaTorre', 'escaleraTorre', 'bajadaTorre', 'bajadaAdarve', 'escalaSotano', 'escalaFoso', 'hoguera1', 'hoguera2', 'hoguera3'].includes(n) && !todo.has(k3(...(p as Pt)))) fallos.push(`${n} ${p} inalcanzable con todo abierto`)
for (const k of Object.keys(PACKS)) for (const [m, p] of PACKS[k]) if (!todo.has(k3(...p))) fallos.push(`${k} ${m} ${p} inalcanzable`)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) if (!todo.has(k3(...(p as Pt)))) fallos.push(`add ${k} ${p} inalcanzable`)
// 2. con las barreras cerradas no se pasa del primer tramo (nada del patio ni de abajo)
const cerrado = bfs(P.entrada, false)
for (const p of [P.garra, P.escalaSotano, P.varg, P.P5]) if (cerrado.has(k3(...p))) fallos.push(`con las barreras cerradas se llega a ${p}`)
// 3. reglas medibles
const cheb = (a: Pt, b: Pt) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1]))
const informe: string[] = []
const packs = Object.entries(P).filter(([k]) => /^P\d$/.test(k)) as [string, Pt][]
for (let i = 0; i < packs.length; i++) for (let j = i + 1; j < packs.length; j++) {
  const [a, pa] = packs[i], [b, pb] = packs[j]; if (pa[2] !== pb[2]) continue
  const d = cheb(pa, pb); informe.push(`D5 ${a}-${b} z${pa[2]}: ${d}`); if (d < 12) fallos.push(`D5 ${a}-${b} a ${d} (< 12)`)
}
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['bajada al sótano', P.escalaSotano], ['llegada al foso', P.llegadaFoso], ['llegada al túnel', P.llegadaTunel],
  ['llegada a la torre', P.llegadaTorre], ['llegada al adarve', P.llegadaAdarve], ['puerta del salón', [39, 20, 6]]]
for (const [n, l] of LLEGADAS) {
  const ps = packs.filter(([, p]) => p[2] === l[2]); if (ps.length) {
    const [k, d] = ps.map(([k, p]) => [k, cheb(l, p)] as [string, number]).sort((a, b) => a[1] - b[1])[0]
    informe.push(`D9 ${n} -> ${k}: ${d}`); if (d < 8) fallos.push(`D9 ${n} a ${d} de ${k} (< 8)`)
  }
  for (const [j, p] of [['Garra', P.garra], ['Domador', P.domador], ['Varg', P.varg]] as [string, Pt][]) if (p[2] === l[2] && cheb(l, p) < 5) fallos.push(`D9 ${n} a ${cheb(l, p)} de ${j}`)
  const h = HITOS.find(([hn]) => hn === n); if (!h) fallos.push(`D31 ${n}: sin hito`); else { const d = cheb(l, h[1]); informe.push(`D31 ${n}: ${h[2]} a ${d}`); if (d > 7) fallos.push(`D31 hito de ${n} a ${d} (> 7)`) }
}
for (const [n, [r, z]] of Object.entries(ARENAS)) {
  let util = 0; for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) if (transitable(x, y, z, true)) util++
  const w = r[2] - r[0] + 1, h = r[3] - r[1] + 1
  informe.push(`D10 arena ${n}: ${w} × ${h}, ${util} casillas útiles`); if (w > 15 || h > 11) fallos.push(`D10 arena ${n} no cabe (${w} × ${h})`)
}
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.garra, P.trampilla, P.escalaSotano, P.P3, P.P4, P.agujero, P.llegadaFoso, P.domador, P.escalaFoso, P.llegadaTunel,
  [34, 8, 8], P.rampaTorre, P.llegadaTorre, P.P5, P.escaleraTorre, P.llegadaAdarve, P.P6, [39, 20, 6], P.varg, P.salida]
let pasos = 0
for (let i = 1; i < RUTA.length; i++) {
  const prev = bfs(RUTA[i - 1], true); const n = camino(prev, RUTA[i])
  if (n < 0) { fallos.push(`ruta: de ${RUTA[i - 1]} a ${RUTA[i]} no hay camino`); continue }
  pasos += n
}
let trans = 0; const porPiso: Record<number, number> = {}
for (const t of map.tiles.values()) if (transitable(t.x, t.y, t.z, true)) { trans++; porPiso[t.z] = (porPiso[t.z] ?? 0) + 1 }
informe.push(`D39 casillas transitables: ${trans} (${Object.entries(porPiso).map(([z, n]) => `z${z} ${n}`).join(', ')}); casillas en total: ${map.tiles.size}`)
informe.push(`D21 recorrido principal: ${pasos} pasos (≈ ${(pasos * 0.4 / 60).toFixed(1)} min andando)`)
const luces = cifras.luces ?? 0
informe.push(`D19 luces: ${luces} (${(100 * luces / trans).toFixed(1)} por 100 casillas transitables); se encienden: s2 ${LUCES.s2.length}, s3 ${LUCES.s3.length}, salón ${LUCES.salon.length}`)
if (trans < 1000 || trans > 3000) fallos.push(`D39: ${trans} casillas transitables (1 000-3 000)`)
if (pasos < 250 || pasos > 450) fallos.push(`D21: ${pasos} pasos (250-450)`)
console.log(informe.join('\n'))
console.log('cifras', JSON.stringify(cifras))
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, JSON.stringify(T(x, y, z)?.items.map(i => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'clip', 'bottom', 'top'].includes(k))]))) }
if (fallos.length) { console.error('FALLOS:\n' + fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

// ── Salida ───────────────────────────────────────────────────────────────────────────────────────────────────
fs.mkdirSync(path.dirname(SALIDA), { recursive: true })
const bytes = await serializeOtbm(map)
fs.writeFileSync(SALIDA, bytes)
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
const pt = (p: Pt) => ({ x: p[0], y: p[1], z: p[2] })
const mapa = (o: Record<string, any>, f: (v: any) => any) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, f(v)]))
const plano = {
  lado: LADO, pisos: [6, 9], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([r, z]: [R, number]) => ({ x0: r[0], y0: r[1], x1: r[2], y1: r[3], z })),
  foso: { x: FOSO.c[0], y: FOSO.c[1], r: FOSO.r },
}
fs.writeFileSync(SALIDA_LUA, `-- GENERADO por tools/map-editor/scripts/construir_fortaleza_v2.mts: no editar a mano (se sobrescribe).\n` +
  `-- Puntos de la plantilla server/world/instancias/fortaleza.otbm, relativos a la esquina del hueco.\n` +
  `FortalezaPlano = ${lua(plano).replace(/, (\w+ = \{)/g, ',\n\t$1')}\n`)
fs.mkdirSync(path.dirname(SALIDA_JSON), { recursive: true })
const casillas: Record<string, string> = {}
for (const t of map.tiles.values()) casillas[k3(t.x, t.y, t.z)] = (transitable(t.x, t.y, t.z, true) ? 'p:' : 'b:') + (brocha.get(k3(t.x, t.y, t.z)) ?? '?')
fs.writeFileSync(SALIDA_JSON, JSON.stringify({ lado: LADO, plano, casillas, informe }, null, 0))
console.log(`${SALIDA}: ${bytes.length} bytes, ${map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
