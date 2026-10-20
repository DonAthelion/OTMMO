// Vigilia FARO: el Último Faro, torre de 4 alturas (z7 a z4) en la costa suroeste junto al puerto.
// Se aplica UNA vez sobre el mapa decorado (marca «[FARO]»), con respaldo y BFS hasta la linterna antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_faro.mts [--mapa RUTA.otbm] [--seco]
//
// No es casa (sin house tiles); zona protegida; zona 15 «Ultimo Faro». Coordenadas: docs/vigilia/VIGILIA_CITY_DESIGN.md.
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
const { parseHousesXml, parseZonesXml, serializeZonesXml } = await import('../yatme/src/lib/sidecars.ts')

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

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
// items.xml del servidor (el que monta el contenedor): tipo «door» y floorchange
const itemsXml = new JSDOM(leer(path.join(RAIZ, 'server/xml/items.xml')), { contentType: 'text/xml' }).window.document
const tipoItem = new Map<number, string>()
for (const el of itemsXml.querySelectorAll('item')) {
  const t = [...el.querySelectorAll('attribute')].find((a: any) => a.getAttribute('key') === 'type')?.getAttribute('value')
  if (!t) continue
  const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : Array.from({ length: +el.getAttribute('toid') - +el.getAttribute('fromid') + 1 }, (_, i) => +el.getAttribute('fromid') + i)
  for (const i of ids) tipoItem.set(i, t)
}
// Canary: tabla de puertas (data/libs/tables/doors.lua): lockedDoor → closedDoor. YATME marca algunas «locked» como normales.
const cerrada = new Map<number, number>()
for (const m of leer(path.join(RAIZ, 'server/canary/data/libs/tables/doors.lua')).matchAll(/lockedDoor = (\d+), closedDoor = (\d+)/g)) cerrada.set(+m[1], +m[2])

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
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some(d => d.includes('[DECO]'))) { console.error(`${MAPA} no está decorado: corre antes decorar_vigilia.mts`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[FARO]'))) { console.error(`${MAPA} ya tiene el faro. Restaura un respaldo.`); process.exit(1) }
const casas = parseHousesXml(leer(path.join(DIR, 'vigilia-house.xml')))
const reservas = JSON.parse(leer(path.join(DIR, 'reservas.json')))
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Vigilia E3')

type P = [number, number, number]
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  mut.addItem(x, y, z, { id, ...extra })
  ;(globalThis as any).__alPoner?.(x, y, z, id)
}
const pared = (x: number, y: number, z: number, n: string) => mut.paintWall(x, y, z, wb(n))
const mesa = (x: number, y: number, z: number, n: string) => mut.paintTable(x, y, z, tb(n))
// Puerta real de Canary: el pincel elige la pieza por alineación; si es una «locked» de doors.lua se cambia por la «closed».
function puerta(x: number, y: number, z: number, tipo = 2 /* DOOR_NORMAL */, houseDoorId?: number) {
  mut.paintDoor(x, y, z, tipo)
  const t = T(x, y, z)!
  const i = t.items.findIndex(it => tipoItem.get(it.id) === 'door' || reg.isWallItem(it.id) && tipo === 6)
  const it = t.items.findIndex(it => tipo === 2 ? tipoItem.get(it.id) === 'door' : !!flags(it.id).unpass && reg.isWallItem(it.id))
  if (tipo === 2) {
    if (it < 0) throw new Error(`(${x},${y},${z}): el pincel no puso puerta`)
    const id = t.items[it].id
    t.items[it] = { id: cerrada.get(id) ?? id, ...(houseDoorId ? { houseDoorId } : {}) }
  }
  void i
}
const rect = (x0: number, y0: number, x1: number, y1: number) => ({ x0, y0, x1, y1 })
type R = ReturnType<typeof rect>
const perimetro = (r: R) => { const o: [number, number][] = []; for (let x = r.x0; x <= r.x1; x++) { o.push([x, r.y0]); o.push([x, r.y1]) } for (let y = r.y0 + 1; y < r.y1; y++) { o.push([r.x0, y]); o.push([r.x1, y]) } return o }
function muros(r: R, z: number, n: string, huecos: [number, number][] = []) {
  const h = new Set(huecos.map(([x, y]) => `${x},${y}`))
  for (const [x, y] of perimetro(r)) if (!h.has(`${x},${y}`)) pared(x, y, z, n)
}
function piso(r: R, z: number, n: string) { for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) suelo(x, y, z, n) }
const construccion = JSON.parse(leer(path.join(DIR, 'construccion.json')))
const registro: Record<string, any> = { escaleras: construccion.escaleras }
const objetivos: { nombre: string; pos: P; adyacente?: boolean }[] = []   // para la comprobación de accesibilidad

// ── Utilidades del terreno ───────────────────────────────────────────────────────────────────────────────────
const brochaDe = (x: number, y: number, z = 7) => { const t = T(x, y, z); const g = t?.items.find(i => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const soloSuelo = (x: number, y: number, z = 7) => { const t = T(x, y, z); return !!t && t.items.every(i => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const libre = (x: number, y: number) => { const t = T(x, y, 7); return !!t && !t.houseId && !(t.zones?.length) && brochaDe(x, y) === 'grass' && soloSuelo(x, y) && !T(x, y, 6) }
const esCalle = (x: number, y: number) => ['cobblestone', 'dirt'].includes(brochaDe(x, y) ?? '') && soloSuelo(x, y)
// Mismo contorno de isla que generar_vigilia.mts
function dIsla(x: number, y: number) { const dx = x - 1400, dy = y - 1398, t = Math.atan2(dy, dx); return Math.hypot(dx / 102, dy / 90) / (1 + 0.045 * Math.sin(3 * t + 1) + 0.03 * Math.sin(5 * t + 2) + 0.02 * Math.sin(9 * t + 0.5)) }
const PZ = 1, PVP = 16   // OTBM_TILEFLAG_PROTECTIONZONE / OTBM_TILEFLAG_PVPZONE (server/canary/src/io/io_definitions.hpp)
const ponerFlag = (x: number, y: number, z: number, f: number) => { const t = T(x, y, z)!; t.flags = (t.flags & ~(PZ | PVP | 4)) | f }
const zonasNuevas: { id: number; name: string }[] = []
const zona = (id: number, name: string, celdas: [number, number][], z = 7) => { zonasNuevas.push({ id, name }); for (const [x, y] of celdas) if (T(x, y, z)) mut.addTileZone(x, y, z, id) }
const celdas = (r: R) => { const o: [number, number][] = []; for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) o.push([x, y]); return o }
const npc: Record<string, any> = {}
const dMuro = (x: number, y: number) => { const dx = x - 1400, dy = y - 1398, t = Math.atan2(dy, dx); return Math.hypot(dx / 64, dy / 56) / (1 + 0.025 * Math.sin(4 * t + 0.7)) }
const k2 = (x: number, y: number) => `${x},${y}`
const azar = (a: number, b: number) => a + Math.floor(Math.random() * (b - a + 1))
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]], N8 = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const esHierba = (x: number, y: number) => ['grass', 'grass (lush)'].includes(brochaDe(x, y) ?? '')
const quitarIds = (x: number, y: number, z: number, ids: Set<number>) => { const t = T(x, y, z); if (t) t.items = t.items.filter(i => !ids.has(i.id)) }
const cifras: Record<string, number> = {}
const puestosDeco = new Set<string>()   // casillas donde esta pasada puso algo (para deshacer si encierra)
;(globalThis as any).__alPoner = (x: number, y: number, z: number, id: number) => { if (z === 7 && flags(id).unpass) puestosDeco.add(`${x},${y}`) }
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }


// BFS de casillas transitables (se usa antes y después para comprobar que nada queda encerrado)
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
function alcanzables() {
  const visto = new Set<string>(['1400,1398,7']); const cola: P[] = [[1400, 1398, 7]]
  const saltos = new Map<string, P>()
  for (const e of registro.escaleras) { saltos.set(e.sube.join(','), e.llega); saltos.set(e.baja.join(','), e.vuelve) }
  while (cola.length) {
    const [x, y, z] = cola.pop()!
    const s = saltos.get(`${x},${y},${z}`)
    for (const v of (s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]) as P[]) {
      const k = v.join(','); if (visto.has(k) || !transitable(...v)) continue; visto.add(k); cola.push(v)
    }
  }
  return visto
}

// ── Geometría ────────────────────────────────────────────────────────────────────────────────────────────────
const FX = 1376, FY = 1486                        // centro de la torre
const fp = new Set<string>()                      // planta octogonal: 7×7 sin las 4 esquinas
for (let y = FY - 3; y <= FY + 3; y++) for (let x = FX - 3; x <= FX + 3; x++) if (!(Math.abs(x - FX) === 3 && Math.abs(y - FY) === 3)) fp.add(k2(x, y))
const enFp = (x: number, y: number) => fp.has(k2(x, y))
const borde = (x: number, y: number) => enFp(x, y) && N8.some(([dx, dy]) => !enFp(x + dx, y + dy))   // 8 vecinos: sin huecos en diagonal
const celdasFp = [...fp].map(s => s.split(',').map(Number) as [number, number])
const interior = celdasFp.filter(([x, y]) => !borde(x, y))
const PUERTA: P = [FX, FY - 3, 7]
// Escaleras (como la taberna): «wooden stairs» 1958 (floorchange north) sube a (x, y-1, z-1);
// en (x, y, z-1) el suelo «stairs» 413 (floorchange down) baja a (x, y+1, z).
const ESCALERAS: { sube: P; llega: P; baja: P; vuelve: P }[] = [
  { sube: [FX + 1, FY + 1, 7], llega: [FX + 1, FY, 6], baja: [FX + 1, FY + 1, 6], vuelve: [FX + 1, FY + 2, 7] },
  { sube: [FX - 1, FY + 1, 6], llega: [FX - 1, FY, 5], baja: [FX - 1, FY + 1, 5], vuelve: [FX - 1, FY + 2, 6] },
  { sube: [FX - 2, FY, 5], llega: [FX - 2, FY - 1, 4], baja: [FX - 2, FY, 4], vuelve: [FX - 2, FY + 1, 5] },
]
for (const e of ESCALERAS) for (const p of [e.sube, e.llega, e.vuelve]) if (borde(p[0], p[1])) throw new Error(`escalera en el muro ${p}`)
const ZONA_FARO = 15
const registroFaro: Record<string, any> = { centro: [FX, FY], puerta: PUERTA, escaleras: ESCALERAS }

// ── 1. Base de rocas y espigón ───────────────────────────────────────────────────────────────────────────────
const base: [number, number][] = []
for (let y = FY - 6; y <= FY + 5; y++) for (let x = FX - 5; x <= FX + 5; x++) {
  if (enFp(x, y)) continue
  const d = Math.hypot((x - FX) / 5.2, (y - FY) / 5.2)
  if (d <= 1 || (y <= FY - 4 && Math.abs(x - FX) <= 3)) base.push([x, y])
}
for (const [x, y] of base) suelo(x, y, 7, 'rocky ground')
// espigón de losas desde el paseo marítimo (y 1476) hasta la base, 2 de ancho
const espigon: [number, number][] = []
for (let y = 1477; y <= FY - 6; y++) for (const x of [FX - 1, FX]) { suelo(x, y, 7, 'gray stone tiles'); espigon.push([x, y]) }
for (const [x, y] of celdasFp) suelo(x, y, 7, 'stone floor')
// rocas grandes 2×2 y piedras en el borde exterior de la base (dejando libre el lado norte, que es el acceso)
const enBase = new Set(base.map(([a, b]) => k2(a, b)))
const sitiosRoca = base.filter(([x, y]) => y >= FY && [[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => enBase.has(k2(x + dx, y + dy)))).sort((a, b) => a[0] - b[0])
for (const [x, y] of [sitiosRoca[0], sitiosRoca[sitiosRoca.length - 1]].filter(Boolean)) {
  if ([[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => base.some(([a, b]) => a === x + dx && b === y + dy))) {
    poner(x, y, 7, 1783); poner(x + 1, y, 7, 1784); poner(x, y + 1, 7, 1785); poner(x + 1, y + 1, 7, 1786); suma('rocas_2x2')
  }
}
for (const [x, y] of base) if (y > FY - 4 && Math.random() < 0.12 && soloSuelo(x, y)) { poner(x, y, 7, elegir([1856, 1857, 1858])); suma('piedras_base') }

// ── 2. Torre: z7 (entrada y almacén), z6 (cuarto del farero), z5 (almacén de aceite), z4 (linterna y balcón) ──
for (const z of [6, 5]) for (const [x, y] of celdasFp) suelo(x, y, z, 'wooden floor')
for (const [x, y] of celdasFp) suelo(x, y, 4, 'gray stone tiles')
for (const z of [7, 6, 5]) for (const [x, y] of celdasFp) if (borde(x, y) && !(z === 7 && x === PUERTA[0] && y === PUERTA[1])) pared(x, y, z, 'stone wall')
pared(PUERTA[0], PUERTA[1], 7, 'stone wall'); puerta(PUERTA[0], PUERTA[1], 7)
for (const z of [6, 5]) for (const [x, y] of [[FX - 3, FY], [FX + 3, FY], [FX, FY + 3]]) puerta(x, y, z, 6)   // ventanas
// balcón: barandilla baja en el borde del piso 4
for (const [x, y] of celdasFp) if (borde(x, y)) pared(x, y, 4, 'low stone-wooden wall')
// escaleras
for (const e of ESCALERAS) {
  poner(e.sube[0], e.sube[1], e.sube[2], 1958)
  mut.setTileItems(e.baja[0], e.baja[1], e.baja[2], [{ id: 413 }])
}
// z7: entrada y almacén (cajas y barriles contra los muros, dejando libre el paso a la escalera)
for (const [x, y, id] of [[FX - 2, FY, 8550], [FX - 2, FY + 1, 8550], [FX + 2, FY - 1, 8771], [FX + 2, FY, 116]] as P[]) poner(x, y, 7, id)
poner(FX - 1, FY - 3, 7, 2908)                                     // lámpara junto a la puerta (por dentro)
// z6: cuarto del farero: cama (no es casa: carga), mesa con silla, lámpara
poner(FX + 2, FY - 1, 6, 2487); poner(FX + 2, FY, 6, 2488)
mesa(FX - 2, FY - 1, 6, 'wooden counter'); poner(FX - 1, FY - 1, 6, 2361)   // silla con la mesa al W
poner(FX, FY - 3, 6, 2908)
// z5: almacén de aceite
for (const [x, y] of [[FX + 2, FY - 1], [FX + 2, FY], [FX + 2, FY + 1], [FX + 1, FY - 2]]) poner(x, y, 5, 8550)
poner(FX - 1, FY - 2, 5, 8771); poner(FX, FY - 3, 5, 2908)
// z4: linterna: hoguera en el centro, 4 braseros alrededor, 4 cuencos de fuego en las diagonales (luz 12)
poner(FX, FY, 4, 31150)
for (const [dx, dy] of N4) poner(FX + dx, FY + dy, 4, 2110)
for (const [dx, dy] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) poner(FX + dx, FY + dy, 4, 31283)
registroFaro.luz = {
  hoguera: { id: 31150, nombre: 'blazing bonfire', luz: 9, color: 206, pos: [FX, FY, 4] },
  braseros: { id: 2110, nombre: 'coal basin', luz: 8, color: 207, pos: N4.map(([dx, dy]) => [FX + dx, FY + dy, 4]) },
  cuencos: { id: 31283, nombre: 'fire bowl', luz: 12, color: 199, pos: [[1, 1], [1, -1], [-1, 1], [-1, -1]].map(([dx, dy]) => [FX + dx, FY + dy, 4]), nota: 'se puede pisar; no es campo de fuego (sin type ni daño en items.xml)' },
}

// ── 3. Zona protegida y zona 15 ──────────────────────────────────────────────────────────────────────────────
const todas: P[] = [...base.map(([x, y]) => [x, y, 7] as P), ...espigon.map(([x, y]) => [x, y, 7] as P)]
for (const z of [7, 6, 5, 4]) for (const [x, y] of celdasFp) todas.push([x, y, z])
for (const [x, y, z] of todas) { const t = T(x, y, z); if (!t) continue; ponerFlag(x, y, z, PZ); mut.addTileZone(x, y, z, ZONA_FARO) }
zona(ZONA_FARO, 'Ultimo Faro', [])
mut.borderizeSelection(tocadas)
// el borde de hierba no va sobre las losas del espigón (guía)
for (const [x, y] of espigon) { const t = T(x, y, 7)!; t.items = t.items.filter(i => !(reg.borderItemIds.has(i.id) && !flags(i.id).bank && reg.getBrushForItem(i.id)?.name !== 'gray stone tiles')) }
mut.commitBatch()

// ── Comprobaciones: recorrido desde la plaza hasta la linterna, por las escaleras ───────────────────────────────
registro.escaleras = [...construccion.escaleras, ...ESCALERAS]
const visto = alcanzables()
const fallos: string[] = []
const pedir = (nombre: string, p: P) => { if (!visto.has(p.join(','))) fallos.push(`${nombre} (${p}) inaccesible`) }
pedir('puerta del faro', PUERTA)
for (const [i, e] of ESCALERAS.entries()) { pedir(`escalera ${i + 1} (sube)`, e.sube); pedir(`escalera ${i + 1} (llegada)`, e.llega); pedir(`escalera ${i + 1} (vuelta)`, e.vuelve) }
const balcon = celdasFp.filter(([x, y]) => !borde(x, y) && Math.max(Math.abs(x - FX), Math.abs(y - FY)) === 2)
let balconOk = 0; for (const [x, y] of balcon) if (visto.has(`${x},${y},4`)) balconOk++
if (balconOk < balcon.length - 1) fallos.push(`balcón: solo ${balconOk}/${balcon.length} casillas accesibles`)
const junto = [[1, 1], [1, -1], [-1, 1], [-1, -1]].some(([dx, dy]) => visto.has(`${FX + dx},${FY + dy},4`))
if (!junto) fallos.push('no se llega junto a la linterna')
for (const c of construccion.casas) if (!visto.has(c.puerta.join(','))) fallos.push(`casa ${c.id}: puerta inaccesible`)
for (const t of map.tiles.values()) if ((t.zones ?? []).includes(ZONA_FARO) && t.houseId) fallos.push('casilla de casa en el faro')
console.log('cifras', JSON.stringify(cifras), `balcón ${balconOk}/${balcon.length}`)
console.log(`accesibilidad: ${visto.size} casillas alcanzables; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.join('\n')); process.exit(1) }

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [FARO]: el Ultimo Faro (tools/map-editor/scripts/construir_faro.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-FARO-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
const zonasXml = path.join(DIR, 'vigilia-zones.xml')
const zs = parseZonesXml(leer(zonasXml)).filter(z => z.id !== ZONA_FARO)
fs.writeFileSync(zonasXml, serializeZonesXml([...zs, { id: ZONA_FARO, name: 'Ultimo Faro' }].sort((a, b) => a.id - b.id)))
construccion.escaleras = registro.escaleras
construccion.faro = { ...registroFaro, base: base.length, espigon: [espigon[0], espigon[espigon.length - 1]], pisos: [7, 6, 5, 4], zona: ZONA_FARO, pz: true }
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-FARO-*`)
