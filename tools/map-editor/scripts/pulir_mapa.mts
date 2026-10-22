// Pulido visual de Vigilia y alrededores (auditoría del 22-oct contra el mapa real de Tibia; vault
// OT-MMO/mapas/pulido-visual.md). Se puede repetir: cada arreglo comprueba antes si hace falta.
//   1. Bordes viejos: rebordes de hierba/arena/nieve en casillas que ya no tienen al lado ese suelo (quedaron al
//      construir casas, el templo o calles encima de la hierba): una franja verde pegada a fachadas.
//   2. Farolas como en Tibia: en la calle (no en la hierba) y pegadas a una fachada que queda al norte o al oeste, para
//      que el poste se apoye en el muro y el tejado tape casi todo; las que no encuentran sitio a ≤5 casillas se
//      quitan. Antes estaban sueltas en la hierba y se veían como un bastón azul tirado en el suelo.
//   3. Nieve y hierba de las Tierras Altas sin «píxeles»: un filtro de mayoría y fuera las manchas de 1-3 casillas, y
//      el patio de Fuerte Brasa sin agujeros de hierba sueltos. Después se recalculan los bordes de lo que cambió.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/pulir_mapa.mts [--mapa RUTA.otbm] [--salida RUTA.otbm] [--seco]
//
// Por defecto lee y reescribe maps/vigilia/vigilia.otbm (con respaldo en tools/map-editor/data/respaldos). Después:
// ejecutor del panel (en-seco y publicar), generar_minimapa.mts y build-web.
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

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = path.resolve(arg('--salida') ?? MAPA)
const SECO = process.argv.includes('--seco')
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

let semilla = 20261022
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

// ── Recursos (como rehacer_vigilia.mts) ─────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const tipoItem = new Map<number, string>()
for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item (?:id="(\d+)"|fromid="(\d+)" toid="(\d+)")[^>]*>((?:(?!<\/item>|<item ).)*)/gs)) {
  const t = m[4].match(/key="type" value="(\w+)"/)?.[1]
  if (!t) continue
  const ids = m[1] ? [+m[1]] : Array.from({ length: +m[3] - +m[2] + 1 }, (_, i) => +m[2] + i)
  for (const i of ids) tipoItem.set(i, t)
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

// Objeto de borde → pinceles que lo usan como borde exterior (los XML de RME se leen con expresiones regulares)
const xmlB = leer(path.join(MAT, 'borders/borders.xml')), xmlG = leer(path.join(MAT, 'brushs/grounds.xml'))
const bordeIds = new Map<number, Set<string>>()
for (const m of xmlB.matchAll(/<border id="(\d+)"[^>]*>(.*?)<\/border>/gs))
  for (const i of m[2].matchAll(/item="(\d+)"/g)) { if (!bordeIds.has(+i[1])) bordeIds.set(+i[1], new Set()); bordeIds.get(+i[1])!.add(m[1]) }
const duenos = new Map<string, Set<string>>()
for (const m of xmlG.matchAll(/<brush name="([^"]+)" type="ground"(.*?)<\/brush>/gs))
  for (const b of m[2].matchAll(/<border align="outer"(?: to="[^"]*")? id="(\d+)"/g)) { if (!duenos.has(b[1])) duenos.set(b[1], new Set()); duenos.get(b[1])!.add(m[1]) }
const duenosDe = (item: number) => { const s = new Set<string>(); for (const b of bordeIds.get(item) ?? []) for (const n of duenos.get(b) ?? []) s.add(n); return s }

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Pulido visual')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const esBorde = (id: number) => reg.borderItemIds.has(id)
const suelo = (x: number, y: number, z: number) => T(x, y, z)?.items.find(i => flags(i.id).bank && !esBorde(i.id))
const brocha = (x: number, y: number, z: number) => { const g = suelo(x, y, z); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const esMuro = (id: number) => !!flags(id).unpass && !flags(id).bank && !esBorde(id)
const conMuro = (x: number, y: number, z: number) => !!T(x, y, z)?.items.some(i => esMuro(i.id))
const conPuerta = (x: number, y: number, z: number) => !!T(x, y, z)?.items.some(i => tipoItem.get(i.id) === 'door')
const soloSuelo = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || esBorde(i.id)) }
const pisable = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some(i => flags(i.id).bank) && !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door') }
// Islas a pulir: Vigilia, la Aldea, el Bosque y las Tierras Altas (no la Cripta, la Fortaleza ni las Tierras Grises)
const CAJAS = [{ x0: 1100, y0: 1260, x1: 1640, y1: 1520 }, { x0: 1330, y0: 1040, x1: 1700, y1: 1262 }]
const enCaja = (x: number, y: number) => CAJAS.some(c => x >= c.x0 && x <= c.x1 && y >= c.y0 && y <= c.y1)
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
// muros (de walls.xml), puertas y casas: lo construido
const MURO_IDS = new Set([...leer(path.join(MAT, 'brushs/walls.xml')).matchAll(/id="(\d+)"/g)].map(m => +m[1]))
const estructura = (x: number, y: number, z: number) => { const v = T(x, y, z); return !!v && (!!v.houseId || v.items.some(i => MURO_IDS.has(i.id) || tipoItem.get(i.id) === 'door')) }

// ══ 1. Bordes viejos ═════════════════════════════════════════════════════════════════════════════════════════
// Solo bordes de suelos naturales: los de montaña también dibujan las paredes de las cuevas a propósito.
const NATURALES = new Set(['grass', 'sand', 'snow', 'dirt'])
for (const t of [...map.tiles.values()]) {
  if (t.z < 5 || t.z > 7 || !enCaja(t.x, t.y)) continue
  const quitar: number[] = []
  t.items.forEach((it, idx) => {
    if (!esBorde(it.id)) return
    const d = duenosDe(it.id)
    if (![...d].some(n => NATURALES.has(n))) return
    const hay = N8.some(([dx, dy]) => { const b = brocha(t.x + dx, t.y + dy, t.z); return b !== undefined && d.has(b) })
    if (!hay) quitar.push(idx)
  })
  for (const idx of quitar.reverse()) { t.items.splice(idx, 1); suma('bordes_viejos_quitados') }
}

// ══ 2. Nieve y hierba de las Tierras Altas; patio de Fuerte Brasa ═════════════════════════════════════════════
const ALTAS = { x0: 1335, y0: 1045, x1: 1695, y1: 1258 }
const tocadas: { x: number; y: number; z: number }[] = []
const original = new Map<string, { items: any[]; brocha?: string }>() // para contar solo cambios netos
const cambiarSuelo = (x: number, y: number, z: number, nombre: string) => {
  const t = T(x, y, z)!
  const k = `${x},${y},${z}`
  if (!original.has(k)) original.set(k, { items: t.items.map(i => ({ ...i })), brocha: brocha(x, y, z) })
  const i = t.items.findIndex(it => flags(it.id).bank && !esBorde(it.id))
  t.items = t.items.filter((it, k) => k === i || !esBorde(it.id))
  t.items[t.items.findIndex(it => flags(it.id).bank && !esBorde(it.id))] = { id: reg.pickRandomItem(gb(nombre)) }
  tocadas.push({ x, y, z })
}
// casilla «libre» para cambiarle el suelo: sin casa y a 2 o más de cualquier muro (de walls.xml) o casa; los árboles
// y las piedras no cuentan (en la nieve hay muchos)
const libreNatural = (x: number, y: number, z: number) => {
  if (!T(x, y, z)) return false
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (estructura(x + dx, y + dy, z)) return false
  return true
}
{
  const PAR: Record<string, string> = { snow: 'grass', grass: 'snow' }
  for (let ronda = 0, hubo = 1; ronda < 8 && hubo; ronda++) { // mayoría + manchas hasta que ninguno cambie nada
  const antes = (cifras._f ?? 0) + (cifras._m ?? 0)
  for (let pasada = 0; pasada < 12; pasada++) { // hasta que no cambie nada (así repetir el script no hace nada)
    const cambios: [number, number, string][] = []
    for (let y = ALTAS.y0; y <= ALTAS.y1; y++) for (let x = ALTAS.x0; x <= ALTAS.x1; x++) {
      const b = brocha(x, y, 7)
      if (b !== 'snow' && b !== 'grass') continue
      let otro = 0, igual = 0
      for (const [dx, dy] of N8) { const v = brocha(x + dx, y + dy, 7); if (v === PAR[b]) otro++; else if (v === b) igual++ }
      if (otro >= 6 && libreNatural(x, y, 7)) cambios.push([x, y, PAR[b]])
    }
    for (const [x, y, n] of cambios) { cambiarSuelo(x, y, 7, n); suma('_f') }
    if (!cambios.length) break
  }
  // manchas de 1-3 casillas de nieve rodeadas de hierba (o al revés): solo si todo su contorno es del otro pincel
  for (let pasada = 0; pasada < 6; pasada++) {
    const visto = new Set<string>(); let n = 0
    for (let y = ALTAS.y0; y <= ALTAS.y1; y++) for (let x = ALTAS.x0; x <= ALTAS.x1; x++) {
      const b = brocha(x, y, 7)
      if ((b !== 'snow' && b !== 'grass') || visto.has(`${x},${y}`)) continue
      const otro = b === 'snow' ? 'grass' : 'snow'
      const comp: [number, number][] = [[x, y]]; visto.add(`${x},${y}`); let rodeada = true
      for (let i = 0; i < comp.length && comp.length <= 4; i++) for (const [dx, dy] of N4) {
        const [a, c] = [comp[i][0] + dx, comp[i][1] + dy], k = `${a},${c}`
        const v = brocha(a, c, 7)
        if (v === b) { if (!visto.has(k)) { visto.add(k); comp.push([a, c]) } } else if (v !== otro) rodeada = false
      }
      if (rodeada && comp.length <= 3 && comp.every(([a, c]) => libreNatural(a, c, 7))) for (const [a, c] of comp) { cambiarSuelo(a, c, 7, otro); suma('_m'); n++ }
    }
    if (!n) break
  }
  hubo = (cifras._f ?? 0) + (cifras._m ?? 0) - antes
  }
  // patio de Fuerte Brasa: agujeros de hierba de ≤ 6 casillas rodeados de tierra → tierra
  const PATIO = { x0: 1479, y0: 1213, x1: 1511, y1: 1239 }
  const vistoP = new Set<string>()
  for (let y = PATIO.y0; y <= PATIO.y1; y++) for (let x = PATIO.x0; x <= PATIO.x1; x++) {
    if (brocha(x, y, 7) !== 'grass' || vistoP.has(`${x},${y}`)) continue
    const comp: [number, number][] = [[x, y]]; vistoP.add(`${x},${y}`); let toca = false
    for (let i = 0; i < comp.length; i++) for (const [dx, dy] of N4) {
      const [a, c] = [comp[i][0] + dx, comp[i][1] + dy]
      if (a < PATIO.x0 || a > PATIO.x1 || c < PATIO.y0 || c > PATIO.y1) { toca = true; continue }
      const k = `${a},${c}`
      if (!vistoP.has(k) && brocha(a, c, 7) === 'grass') { vistoP.add(k); comp.push([a, c]) }
    }
    if (!toca && comp.length <= 6 && comp.every(([a, c]) => !estructura(a, c, 7))) for (const [a, c] of comp) { cambiarSuelo(a, c, 7, 'dirt') }
  }
  // las que volvieron a su pincel (idas y vueltas del filtro) recuperan sus objetos de antes; el resto se cuenta
  const netas: { x: number; y: number; z: number }[] = []
  for (const [k, o] of original) {
    const [x, y, z] = k.split(',').map(Number)
    const ahora = brocha(x, y, z)
    if (ahora === o.brocha) { T(x, y, z)!.items = o.items; continue }
    netas.push({ x, y, z }); suma(`suelo_${o.brocha}_a_${ahora}`)
  }
  if (netas.length) mut.borderizeSelection(netas)
}
// ══ 3. Farolas (después de alisar el suelo, para que no cambie bajo ellas) ═══════════════════════════════════════════════════════════════════════════════════════════════
const FAROLA = new Set([2108, 2109])
// entradas de casa (vigilia-house.xml junto al mapa): la farola no va pegada a ellas
const archivoCasas = path.join(path.dirname(MAPA), 'vigilia-house.xml')
const entradas = fs.existsSync(archivoCasas) ? [...leer(archivoCasas).matchAll(/entryx="(\d+)" entryy="(\d+)" entryz="(\d+)"/g)].map(m => [+m[1], +m[2], +m[3]]) : []
const cercaDeEntrada = (x: number, y: number, z: number) => entradas.some(([a, b, c]) => c === z && Math.abs(a - x) <= 1 && Math.abs(b - y) <= 1)
const CALLE = new Set(['dark cobblestone', 'gray stone tiles', 'dirt', 'cobblestone', 'stone floor', 'wooden floor', 'white marble floor'])
const farolas: [number, number, number][] = []
for (const t of map.tiles.values()) if (t.z >= 5 && t.z <= 7 && enCaja(t.x, t.y) && t.items.some(i => FAROLA.has(i.id))) farolas.push([t.x, t.y, t.z])
const puestas: [number, number, number][] = []
const lejos = (x: number, y: number, z: number, yo?: [number, number, number]) =>
  !puestas.some(([a, b, c]) => c === z && Math.max(Math.abs(a - x), Math.abs(b - y)) < 7) &&
  !farolas.some(f => f !== yo && f[2] === z && Math.max(Math.abs(f[0] - x), Math.abs(f[1] - y)) < 7 && !movidas.has(f.join(',')))
const movidas = new Set<string>()
// Sitio bueno: calle pisable sin nada encima, con muro (no puerta) justo al norte o al oeste, la casilla de arriba a la
// izquierda (donde cae el farol) sin decoración, sin puertas alrededor y sin tapar el paso (este y sur pisables).
function buenSitio(x: number, y: number, z: number) {
  const b = brocha(x, y, z)
  if (!b || !CALLE.has(b) || !soloSuelo(x, y, z) || T(x, y, z)!.houseId) return false
  if (T(x, y, z - 1)) return false
  const muroN = conMuro(x, y - 1, z) && !conPuerta(x, y - 1, z), muroO = conMuro(x - 1, y, z) && !conPuerta(x - 1, y, z)
  if (!muroN && !muroO) return false
  if (N8.some(([dx, dy]) => conPuerta(x + dx, y + dy, z))) return false
  if (cercaDeEntrada(x, y, z)) return false
  for (const [dx, dy] of [[-1, -1], [0, -1], [-1, 0]]) {
    const v = T(x + dx, y + dy, z)
    if (v && v.items.some(i => !flags(i.id).bank && !esBorde(i.id) && !esMuro(i.id))) return false
  }
  return pisable(x + 1, y, z) && pisable(x, y + 1, z)
}
// Suelta en la calle también vale (en Tibia lo están un tercio): en calle, sin construcción en las 8 vecinas.
function sueltaEnCalle(x: number, y: number, z: number) {
  if (cercaDeEntrada(x, y, z)) return false
  const b = brocha(x, y, z)
  if (!b || !CALLE.has(b) || T(x, y, z)!.houseId || T(x, y, z - 1)) return false
  if (N8.some(([dx, dy]) => estructura(x + dx, y + dy, z))) return false
  for (const [dx, dy] of [[-1, -1], [0, -1], [-1, 0]]) {
    const v = T(x + dx, y + dy, z)
    if (v && v.items.some(i => !flags(i.id).bank && !esBorde(i.id))) return false
  }
  return true
}
for (const f of farolas) {
  const [x, y, z] = f
  if (buenSitio2(x, y, z)) { puestas.push(f); suma('farolas_bien'); continue }
  if (sueltaEnCalle(x, y, z) && lejos(x, y, z, f)) { puestas.push(f); suma('farolas_sueltas_en_calle'); continue }
  const t = T(x, y, z)!
  const idx = t.items.findIndex(i => FAROLA.has(i.id))
  const [farola] = t.items.splice(idx, 1)
  movidas.add(f.join(','))
  let mejor: [number, number] | undefined, dmejor = 99
  for (let dy = -5; dy <= 5; dy++) for (let dx = -5; dx <= 5; dx++) {
    const d = Math.abs(dx) + Math.abs(dy)
    if (d >= dmejor || !buenSitio(x + dx, y + dy, z) || !lejos(x + dx, y + dy, z, f)) continue
    mejor = [x + dx, y + dy]; dmejor = d
  }
  if (!mejor) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { // si no hay fachada: a la calle de al lado
    const d = Math.abs(dx) + Math.abs(dy)
    if (d >= dmejor || !soloSuelo(x + dx, y + dy, z) || !sueltaEnCalle(x + dx, y + dy, z) || !lejos(x + dx, y + dy, z, f)) continue
    if (!pisable(x + dx + 1, y + dy, z) || !pisable(x + dx, y + dy + 1, z)) continue
    mejor = [x + dx, y + dy]; dmejor = d
  }
  if (mejor) { T(mejor[0], mejor[1], z)!.items.push(farola); puestas.push([mejor[0], mejor[1], z]); suma(mejor[0] === x && mejor[1] === y ? 'farolas_bien' : 'farolas_movidas') }
  else suma('farolas_quitadas')
}
// La farola ya está bien si su casilla cumple las reglas (la propia farola no cuenta como «algo encima»)
function buenSitio2(x: number, y: number, z: number) {
  const t = T(x, y, z)!
  const i = t.items.findIndex(it => FAROLA.has(it.id))
  const [f] = t.items.splice(i, 1)
  const ok = buenSitio(x, y, z) && pisable(x, y, z)
  t.items.splice(i, 0, f)
  return ok
}

delete cifras._f; delete cifras._m
mut.commitBatch()

console.log(JSON.stringify(cifras))
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
if (SALIDA === MAPA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos', `${new Date().toISOString().replace(/[:.]/g, '-')}-PULIDO-vigilia.otbm`)
  fs.mkdirSync(path.dirname(resp), { recursive: true }); fs.copyFileSync(MAPA, resp); console.log('respaldo', resp)
}
fs.writeFileSync(SALIDA, await serializeOtbm(map))
console.log(`${SALIDA}: escrito`)
