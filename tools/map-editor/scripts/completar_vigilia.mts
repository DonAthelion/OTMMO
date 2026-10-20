// Vigilia E5: Coliseo con zona PvP real, Parque del Faro, plazas secundarias, paseo marítimo, tienda de Maren,
// tablones, reservas de portales, estaciones inamovibles y posiciones de NPC. Se aplica UNA vez SOBRE el mapa E3.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/completar_vigilia.mts [--mapa RUTA.otbm] [--seco]
//
// Igual que construir_vigilia.mts: pinceles de YATME, respaldo previo, BFS de accesibilidad antes de escribir, marca
// «[E5]» en la descripción. Escribe la sección «e5» de construccion.json y añade zonas a vigilia-zones.xml.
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

let semilla = 2718281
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
if (!map.rawDescriptions.some(d => d.includes('[E3]'))) { console.error(`${MAPA} no tiene E3: corre antes construir_vigilia.mts`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[E5]'))) { console.error(`${MAPA} ya tiene E5. Restaura un respaldo.`); process.exit(1) }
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

// ── 1. Coliseo: arena PvP, barrera, gradas, 2 salas de preparación, acceso de espectadores ──────────────────────
{
  const res = reservas.reservas.coliseo, cx = (res.x0 + res.x1) / 2, cy = (res.y0 + res.y1) / 2
  const e = (x: number, y: number) => Math.hypot((x - cx) / 12.5, (y - cy) / 13.5)
  const enArena = (x: number, y: number) => e(x, y) <= 0.62
  const enColiseo = (x: number, y: number) => e(x, y) <= 1
  const N8 = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]
  const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]]
  const arena: [number, number][] = [], prepN: [number, number][] = [], prepS: [number, number][] = []
  const PREP_N = 1393, MURO_N = 1394, MURO_S = 1402, PREP_S = 1403   // filas: sala norte ≤ 1393 | arena 1395-1401 | sala sur ≥ 1403
  for (let y = res.y0; y <= res.y1; y++) for (let x = res.x0; x <= res.x1; x++) {
    if (!enArena(x, y)) continue
    if (y <= PREP_N) prepN.push([x, y]); else if (y >= PREP_S) prepS.push([x, y]); else if (y !== MURO_N && y !== MURO_S) arena.push([x, y])
  }
  // Muro exterior con entrada de espectadores al oeste (frente al camino del Coliseo)
  const entrada = new Set(['1469,1397', '1469,1398', '1469,1399', '1470,1397', '1470,1398', '1470,1399'])
  for (let y = res.y0; y <= res.y1; y++) for (let x = res.x0; x <= res.x1; x++)
    if (enColiseo(x, y) && N8.some(([dx, dy]) => !enColiseo(x + dx, y + dy)) && !entrada.has(`${x},${y}`)) pared(x, y, 7, 'stone wall')
  // Barrera baja alrededor de la arena (los espectadores miran por encima), con un paso a cada sala de preparación
  const pasos = new Set([`${Math.round(cx)},${1389}`, `${Math.round(cx)},${1407}`])
  for (let y = res.y0; y <= res.y1; y++) for (let x = res.x0; x <= res.x1; x++)
    if (!enArena(x, y) && enColiseo(x, y) && N4.some(([dx, dy]) => enArena(x + dx, y + dy)) && !pasos.has(`${x},${y}`)) pared(x, y, 7, 'low stone-wooden wall')
  // Salas de preparación: suelo de losas, tabique con puerta hacia la arena, zona protegida
  for (const [x, y] of [...prepN, ...prepS]) { suelo(x, y, 7, 'small tiled gray stone'); ponerFlag(x, y, 7, PZ) }
  for (const fila of [MURO_N, MURO_S]) for (let x = res.x0; x <= res.x1; x++) if (enArena(x, fila)) pared(x, fila, 7, 'stone wall')
  puerta(Math.round(cx), MURO_N, 7); puerta(Math.round(cx), MURO_S, 7)
  for (const [x, y] of pasos.values().map((s: string) => s.split(',').map(Number))) { suelo(x, y, 7, 'small tiled gray stone'); ponerFlag(x, y, 7, PZ) }
  // Arena: zona PvP REAL de Canary (flag de casilla PVPZONE; nunca junto a PZ: Canary da prioridad a PZ)
  for (const [x, y] of arena) ponerFlag(x, y, 7, PVP)
  // Gradas: bancos en anillo, braseros en los 4 puntos cardinales
  let bancos = 0
  for (let y = res.y0; y <= res.y1; y++) for (let x = res.x0; x <= res.x1; x++) {
    const v = e(x, y)
    if (v > 0.78 && v < 0.88 && (x + y) % 2 === 0 && x > res.x0 + 3 && soloSuelo(x, y)) { poner(x, y, 7, 2370); bancos++ }
  }
  for (const [x, y] of [[cx, res.y0 + 1], [cx, res.y1 - 1], [res.x1 - 1, cy]]) if (soloSuelo(x, y) && !N8.some(([dx, dy]) => !enColiseo(x + dx, y + dy))) poner(x, y, 7, 2110)
  zona(11, 'Coliseo - arena PvP', arena); zona(12, 'Coliseo - preparacion norte', prepN); zona(13, 'Coliseo - preparacion sur', prepS)
  objetivos.push({ nombre: 'arena', pos: [cx, 1398, 7] }, { nombre: 'prep norte', pos: [cx, 1392, 7] }, { nombre: 'prep sur', pos: [cx, 1404, 7] },
    { nombre: 'gradas este', pos: [1490, cy, 7] }, { nombre: 'gradas norte', pos: [cx, 1387, 7] }, { nombre: 'gradas sur', pos: [cx, 1409, 7] })
  registro.coliseo = { centro: [cx, cy, 7], arena_pvp: arena.length, sala_norte: prepN.length, sala_sur: prepS.length, entrada_espectadores: [...entrada], bancos,
    puertas_arena: [[cx, MURO_N, 7], [cx, MURO_S, 7]], pasos_a_salas: [...pasos], flags: 'arena = PVPZONE (16); salas = PROTECTIONZONE (1); gradas sin flag' }
}

// ── 2. Parque del Faro: caminos, plaza con fuente, bancos y farolas ─────────────────────────────────────────────
{
  const p = reservas.reservas.parque, cx = 1400, cy = 1327
  // Paseos de 3 de ancho: el borde de «grass (lush)» se come una casilla a cada lado de un camino de 1
  for (let x = p.x0; x <= p.x1; x++) for (const y of [cy - 1, cy, cy + 1]) suelo(x, y, 7, 'cobblestone')         // este-oeste
  for (let y = p.y0; y <= p.y1 + 1; y++) for (const x of [cx - 1, cx, cx + 1]) suelo(x, y, 7, 'cobblestone')     // norte-sur (une con la calle del Faro)
  for (let y = cy - 3; y <= cy + 3; y++) for (let x = cx - 3; x <= cx + 4; x++) if (Math.hypot(x - cx - 0.5, y - cy - 0.5) <= 3.6) suelo(x, y, 7, 'gray stone tiles')
  poner(cx, cy, 7, 1922); poner(cx + 1, cy, 7, 1923); poner(cx, cy + 1, 7, 1924); poner(cx + 1, cy + 1, 7, 1925)   // fuente 2×2
  for (const x of [p.x0 + 3, p.x0 + 8, p.x1 - 8, p.x1 - 3]) { poner(x, cy - 2, 7, 2370); poner(x, cy + 2, 7, 2370) }
  for (const y of [p.y0 + 2, p.y1 - 2]) { poner(cx - 2, y, 7, 2370); poner(cx + 2, y, 7, 2370) }
  for (const [x, y] of [[p.x0 + 1, cy - 2], [p.x1 - 1, cy - 2], [cx - 2, p.y0 + 1], [cx + 2, p.y1 - 1]]) poner(x, y, 7, 2109)
  for (const [x, y] of celdas(rect(p.x0, p.y0, p.x1, p.y1))) { const t = T(x, y, 7); if (t) t.zones = [...new Set([...(t.zones ?? []), 8])] }
  objetivos.push({ nombre: 'parque fuente', pos: [cx - 1, cy, 7] }, { nombre: 'parque sur (calle)', pos: [cx, p.y1 + 1, 7] }, { nombre: 'parque oeste', pos: [p.x0, cy, 7] }, { nombre: 'parque este', pos: [p.x1, cy, 7] }, { nombre: 'parque norte', pos: [cx, p.y0, 7] })
  registro.parque = { rect: p, fuente: [cx, cy, 7], paseos: { este_oeste: cy, norte_sur: cx } }
}

// ── 3. Plazas secundarias y jardines (3 dentro de la muralla, en hierba libre junto a una calle) ────────────────
{
  const dMuro = (x: number, y: number) => { const dx = x - 1400, dy = y - 1398, t = Math.atan2(dy, dx); return Math.hypot(dx / 64, dy / 56) / (1 + 0.025 * Math.sin(4 * t + 0.7)) }
  const elegidas: [number, number][] = [], R = 3
  const cands: [number, number][] = []
  for (let y = 1350; y <= 1450; y++) for (let x = 1345; x <= 1455; x++) cands.push([x, y])
  cands.sort((a, b) => Math.hypot(b[0] - 1400, b[1] - 1398) - Math.hypot(a[0] - 1400, a[1] - 1398))   // de fuera hacia dentro
  for (const [x, y] of cands) {
    if (elegidas.length >= 3) break
    if (dMuro(x, y) > 0.85) continue
    if (elegidas.some(([ex, ey]) => Math.hypot(ex - x, ey - y) < 26)) continue
    let ok = true
    for (let dy = -R - 1; dy <= R + 1 && ok; dy++) for (let dx = -R - 1; dx <= R + 1; dx++) if (Math.hypot(dx, dy) <= R + 0.8 && !libre(x + dx, y + dy)) { ok = false; break }
    if (!ok) continue
    let calle = false
    for (let dy = -R - 2; dy <= R + 2 && !calle; dy++) for (let dx = -R - 2; dx <= R + 2; dx++) if (Math.hypot(dx, dy) <= R + 2.3 && esCalle(x + dx, y + dy)) { calle = true; break }
    if (calle) elegidas.push([x, y])
  }
  registro.plazas = []
  elegidas.forEach(([x, y], i) => {
    const disco: [number, number][] = []
    for (let dy = -R - 2; dy <= R + 2; dy++) for (let dx = -R - 2; dx <= R + 2; dx++) if (Math.hypot(dx, dy) <= R + 0.4 || (Math.hypot(dx, dy) <= R + 2.3 && esCalle(x + dx, y + dy) === false && false)) disco.push([x + dx, y + dy])
    for (const [a, b] of disco) suelo(a, b, 7, 'gray stone tiles')
    // une la plaza con la calle más cercana con una vereda
    let mejor: [number, number] | null = null
    for (let dy = -R - 3; dy <= R + 3; dy++) for (let dx = -R - 3; dx <= R + 3; dx++) if (esCalle(x + dx, y + dy) && (!mejor || Math.hypot(dx, dy) < Math.hypot(mejor[0] - x, mejor[1] - y))) mejor = [x + dx, y + dy]
    if (mejor) { let [a, b] = [x, y]; while (a !== mejor[0] || b !== mejor[1]) { a += Math.sign(mejor[0] - a); if (a === mejor[0]) b += Math.sign(mejor[1] - b); if (!esCalle(a, b) && Math.hypot(a - x, b - y) > R + 0.4) { suelo(a, b, 7, 'gray stone tiles'); for (const [c, d] of [[a + 1, b], [a, b + 1]]) if (libre(c, d)) suelo(c, d, 7, 'gray stone tiles') } } }
    const deco = i === 1 ? [1922, 1923, 1924, 1925] : null
    if (deco) { poner(x, y, 7, 1922); poner(x + 1, y, 7, 1923); poner(x, y + 1, 7, 1924); poner(x + 1, y + 1, 7, 1925) } else poner(x, y, 7, 2026)   // fuente o estatua
    for (const [dx, dy] of [[-2, -2], [2, -2], [-2, 2], [2, 2]]) poner(x + dx, y + dy, 7, 2370)
    poner(x - 3, y, 7, 2109)
    zona(20 + i, `Plaza ${['del Norte', 'de la Fuente', 'del Sur'][i] ?? i}`, disco)
    objetivos.push({ nombre: `plaza secundaria ${i + 1}`, pos: [x, y - 1, 7] })
    registro.plazas.push({ centro: [x, y, 7], radio: R, decoracion: deco ? 'fuente 2x2' : 'estatua 2026', zona: 20 + i })
  })
  if (elegidas.length < 3) throw new Error(`solo cupieron ${elegidas.length} plazas secundarias`)
}

// ── 4. Paseo marítimo: losas a lo largo de la costa sur, del oeste al este del puerto, con farolas y bancos ──────
{
  const paseo: [number, number][] = []
  for (let y = 1430; y <= 1490; y++) for (let x = 1330; x <= 1470; x++) {
    const d = dIsla(x, y)
    const t = T(x, y, 7)   // los árboles del borde se quitan: el paseo no se corta
    if (d > 0.895 && d <= 0.94 && t && !t.houseId && !(t.zones?.length) && brochaDe(x, y) === 'grass' && !T(x, y, 6)) paseo.push([x, y])
  }
  for (const [x, y] of paseo) suelo(x, y, 7, 'gray stone tiles')
  let n = 0
  for (const [x, y] of paseo) {
    if (x % 9 !== 0) continue
    const vecinoMar = [[0, 1], [1, 0], [-1, 0]].some(([dx, dy]) => (brochaDe(x + dx, y + dy) ?? '') === 'sand')
    if (vecinoMar && n % 2 === 0) poner(x, y, 7, 2109); else if (vecinoMar) poner(x, y, 7, 2370)
    n++
  }
  zona(14, 'Paseo maritimo', paseo)
  const oeste = paseo.reduce((a, b) => (b[0] < a[0] ? b : a)), este = paseo.reduce((a, b) => (b[0] > a[0] ? b : a))
  objetivos.push({ nombre: 'paseo (extremo oeste)', pos: [...oeste, 7] as P, adyacente: true }, { nombre: 'paseo (extremo este)', pos: [...este, 7] as P, adyacente: true })
  registro.paseo_maritimo = { casillas: paseo.length, extremo_oeste: oeste, extremo_este: este }
}

// ── 5. Tienda general de Maren (edificio nuevo cerca de la plaza) ───────────────────────────────────────────────
{
  const W = 8, H = 6
  let mejor: { r: R; puerta: [number, number]; fuera: [number, number]; d: number } | null = null
  for (let y0 = 1350; y0 <= 1445; y0++) for (let x0 = 1345; x0 <= 1450; x0++) {
    const r = rect(x0, y0, x0 + W - 1, y0 + H - 1)
    const d = Math.hypot((x0 + W / 2) - 1400, (y0 + H / 2) - 1398)
    if (mejor && d >= mejor.d) continue
    let ok = true
    for (let y = r.y0 - 1; y <= r.y1 + 1 && ok; y++) for (let x = r.x0 - 1; x <= r.x1 + 1; x++) if (!libre(x, y)) { ok = false; break }
    if (!ok) continue
    // puerta en un lado (no en esquina) con una calle a 2-4 casillas en línea recta; lo de en medio se pavimenta
    const lados: [number, number, number, number][] = []   // [px, py, dx, dy]
    for (let x = r.x0 + 1; x < r.x1; x++) { lados.push([x, r.y1, 0, 1]); lados.push([x, r.y0, 0, -1]) }
    for (let y = r.y0 + 1; y < r.y1; y++) { lados.push([r.x0, y, -1, 0]); lados.push([r.x1, y, 1, 0]) }
    for (const [px, py, dx, dy] of lados) {
      let k = 2; while (k <= 8 && !esCalle(px + dx * k, py + dy * k)) { if (!libre(px + dx * k, py + dy * k)) { k = 99; break } k++ }
      if (k <= 8) { mejor = { r, puerta: [px, py], fuera: [px + dx, py + dy], d, camino: Array.from({ length: k - 1 }, (_, i) => [px + dx * (i + 1), py + dy * (i + 1)]) } as any; break }
    }
  }
  if (!mejor) {
    let libres = 0, ventanas = 0; for (let y = 1350; y <= 1445; y++) for (let x = 1345; x <= 1450; x++) { if (libre(x, y)) libres++; let ok = true; for (let b = y - 1; b <= y + H && ok; b++) for (let a = x - 1; a <= x + W; a++) if (!libre(a, b)) { ok = false; break } if (ok) ventanas++ }
    console.error('ventanas libres', ventanas)
    throw new Error(`no hay sitio para la tienda de Maren (casillas libres en la zona: ${libres})`)
  }
  const { r, puerta: pd } = mejor
  // camino de 2 de ancho (el borde de la hierba tapa un camino de 1)
  for (const [x, y] of (mejor as any).camino) { suelo(x, y, 7, 'cobblestone'); const [ax, ay] = pd[0] === r.x0 || pd[0] === r.x1 ? [x, y + 1] : [x + 1, y]; if (libre(ax, ay) || esCalle(ax, ay)) suelo(ax, ay, 7, 'cobblestone') }
  for (const [x, y] of celdas(r)) suelo(x, y, 7, 'wooden floor')   // (light wooden floor pone bordes «clip+unpass» fuera de la puerta)
  muros(r, 7, 'framework wall'); puerta(pd[0], pd[1], 7)
  // mostrador a 2 casillas del muro opuesto a la puerta; Maren detrás
  const vertical = pd[1] === r.y0 || pd[1] === r.y1
  let maren: P
  if (vertical) {
    const fila = pd[1] === r.y1 ? r.y0 + 2 : r.y1 - 2
    for (let x = r.x0 + 1; x <= r.x1 - 2; x++) mesa(x, fila, 7, 'wooden counter')
    maren = [r.x0 + 3, pd[1] === r.y1 ? r.y0 + 1 : r.y1 - 1, 7]
    for (const x of [r.x0 + 1, r.x0 + 2]) poner(x, maren[1], 7, 2435)   // estantes contra el muro, del lado cerrado del mostrador
  } else {
    const col = pd[0] === r.x1 ? r.x0 + 2 : r.x1 - 2
    for (let y = r.y0 + 1; y <= r.y1 - 2; y++) mesa(col, y, 7, 'wooden counter')
    maren = [pd[0] === r.x1 ? r.x0 + 1 : r.x1 - 1, r.y0 + 2, 7]
  }
  piso(r, 6, 'flat roof')
  zona(10, 'Tienda de Maren', celdas(r))
  npc.tendera_maren = { pos: maren, edificio: r, puerta: [pd[0], pd[1], 7], nota: 'detrás del mostrador; se llega por el extremo libre del mostrador' }
  objetivos.push({ nombre: 'tienda (puerta)', pos: [pd[0], pd[1], 7] }, { nombre: 'Maren (detrás del mostrador)', pos: maren })
  registro.tienda_maren = { rect: r, puerta: [pd[0], pd[1], 7], entrada: [...mejor.fuera, 7], camino: (mejor as any).camino }
}

// ── 6. Estaciones inamovibles (2319 y 27665 son movibles en appearances.dat) ─────────────────────────────────────
{
  const cambios = [{ prof: 'carpinteria', de: 2319, a: 2743, nombre: 'block of wood (bloque de carpintero)' }, { prof: 'alquimia', de: 27665, a: 8995, nombre: 'alchemical apparatus' }]
  registro.estaciones = []
  for (const est of construccion.estaciones) {
    const c = cambios.find(c => c.prof === est.prof)
    if (c) {
      const t = T(est.pos[0], est.pos[1], 7)!
      const i = t.items.findIndex(it => it.id === c.de)
      if (i < 0) throw new Error(`estación ${est.prof}: no encuentro ${c.de}`)
      if (!flags(c.a).unmove) throw new Error(`${c.a} no es inamovible`)
      t.items[i] = { id: c.a, actionId: est.aid }
      registro.estaciones.push({ ...est, item: c.a, antes: c.de, item_nombre: c.nombre })
    } else registro.estaciones.push(est)
  }
  poner(1350, 1404, 7, 2742)   // leña junto al bloque de carpintero
}

// ── 7. Tablones, reservas de portales y posiciones de NPC ────────────────────────────────────────────────────────
{
  const libreParaObjeto = (x: number, y: number) => soloSuelo(x, y)
  const tablon = (x: number, y: number, texto: string) => { if (!libreParaObjeto(x, y)) throw new Error(`tablón en (${x},${y}) ocupado`); poner(x, y, 7, 2012, { text: texto }); return [x, y, 7] }
  const m = reservas.reservas.mercado
  npc.tablon_mercado = { pos: tablon(m.x0 + Math.floor((m.x1 - m.x0) / 2), m.y0 - 1, 'Tablon del mercado de jugadores'), item: 2012 }
  npc.tablon_contratos = { pos: tablon(1406, 1468, 'Tablon de contratos y expediciones'), item: 2012 }
  npc.portal_cripta = { pos: [1418, 1470, 7], nota: 'casilla libre del malecón reservada; el script crea el teletransporte' }
  npc.portal_expediciones = { pos: [1413, 1470, 7], nota: 'casilla libre del malecón reservada; el script crea el teletransporte' }
  zona(201, 'Portal Cripta (reserva)', [[1418, 1470]]); zona(202, 'Portal expediciones (reserva)', [[1413, 1470]])
  npc.sacerdote = { pos: [1400, 1371, 7], nota: 'detrás del altar del templo' }
  npc.banquero = { pos: construccion.depot.cajero, nota: 'detrás del mostrador del banco' }
  npc.tabernero = { pos: [1422, 1414, 7], nota: 'detrás de la barra' }
  for (const [n, v] of Object.entries(npc)) {
    if (n.startsWith('tablon')) { objetivos.push({ nombre: n, pos: v.pos, adyacente: true }); continue }
    const [x, y, z] = v.pos
    if (!soloSuelo(x, y, z) || !T(x, y, z)) throw new Error(`NPC ${n}: (${x},${y},${z}) no está libre`)
  }
  for (const n of ['portal_cripta', 'portal_expediciones']) objetivos.push({ nombre: n, pos: npc[n].pos })
  registro.npc = npc
}

mut.borderizeSelection(tocadas)
mut.commitBatch()

// ── Comprobación de accesibilidad (igual que construir_vigilia.mts) ──────────────────────────────────────────────
const transitable = (x: number, y: number, z: number) => {
  const t = T(x, y, z); if (!t || t.items.length === 0) return false
  if (!t.items.some(i => flags(i.id).bank)) return false
  return !t.items.some(i => flags(i.id).unpass && tipoItem.get(i.id) !== 'door')
}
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
const fallos: string[] = []
for (const o of objetivos) {
  const [x, y, z] = o.pos
  const ok = o.adyacente ? [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => visto.has(`${x + dx},${y + dy},${z}`)) : visto.has(`${x},${y},${z}`)
  if (!ok) fallos.push(`${o.nombre} (${x},${y},${z})`)
}
// Lo de E3 debe seguir accesible
for (const c of construccion.casas) if (!visto.has(c.puerta.join(','))) fallos.push(`casa ${c.id}: puerta inaccesible tras E5`)
for (const est of registro.estaciones) if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => visto.has(`${est.pos[0] + dx},${est.pos[1] + dy},7`))) fallos.push(`estación ${est.nombre} inaccesible`)
for (const t of map.tiles.values()) if (t.houseId) for (const it of t.items) if (!flags(it.id).unmove && !flags(it.id).bank) fallos.push(`casa ${t.houseId}: objeto movible ${it.id}`)
// PvP: ninguna casilla PvP pegada a una PZ sin pared/puerta en medio no es error, pero sí lo es tener ambas banderas
for (const t of map.tiles.values()) if ((t.flags & PZ) && (t.flags & PVP)) fallos.push(`(${t.x},${t.y},${t.z}) con PZ y PvP a la vez`)
console.log(`accesibilidad: ${objetivos.length} objetivos nuevos + casas/estaciones de E3, ${fallos.length} fallos`)
if (fallos.length) {
  console.error(fallos.slice(0, 40).join('\n'))
  if (registro.tienda_maren) { const tm = registro.tienda_maren; console.error('tienda', JSON.stringify(tm)); for (const c of tm.camino) console.error(' camino', c, visto.has(`${c[0]},${c[1]},7`), transitable(c[0], c[1], 7), T(c[0], c[1], 7)?.items.map(i => i.id)) }
  process.exit(1)
}

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [E5]: coliseo PvP, parque, plazas, paseo, tienda, NPC (tools/map-editor/scripts/completar_vigilia.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada', JSON.stringify({ coliseo: registro.coliseo, plazas: registro.plazas, tienda: registro.tienda_maren, npc }, null, 0)); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-E5-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
const zonasXml = path.join(DIR, 'vigilia-zones.xml')
const zonas = parseZonesXml(leer(zonasXml)).filter(z => !zonasNuevas.some(n => n.id === z.id))
fs.writeFileSync(zonasXml, serializeZonesXml([...zonas, ...zonasNuevas].sort((a, b) => a.id - b.id)))
construccion.estaciones = registro.estaciones
construccion.e5 = registro
construccion.npc = npc
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
let nObj = 0; for (const t of map.tiles.values()) nObj += t.items.length
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas, ${nObj} objetos; arena PvP ${registro.coliseo.arena_pvp} casillas, ` +
  `${registro.plazas.length} plazas, paseo ${registro.paseo_maritimo.casillas} casillas, tienda en ${JSON.stringify(registro.tienda_maren.rect)}; respaldo ${resp}/${marca}-E5-*`)
