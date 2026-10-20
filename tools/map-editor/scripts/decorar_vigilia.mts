// Vigilia DECO: redecoración según la guía de mapping (vault OT-MMO/mapas/guia-mapping-tibia.md, «Aplicar a Vigilia»).
// Se aplica UNA vez sobre el mapa E5 (marca «[DECO]»), con respaldo y BFS de accesibilidad antes de escribir.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/decorar_vigilia.mts [--mapa RUTA.otbm] [--seco]
//
// Pasos (en el orden de la guía, de lo grande a lo pequeño): bancos en pares → casas (techos a dos aguas, tercer
// muro, objeto junto a la puerta, lámpara) → plaza → puerto y costa → muralla → árboles/arbustos en racimos →
// farolas → matas y flores → piedrecitas → quitar el borde de hierba del pavimento (al final, tras todo borderize).
// Reglas: solo objetos inamovibles; nada movible en casas; no bloquear calles, puertas ni las casillas reservadas
// (construccion.json: NPC, portales, estaciones, lockers, escalera) ni las zonas de portal 201-205.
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

let semilla = 1618033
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
if (!map.rawDescriptions.some(d => d.includes('[E5]'))) { console.error(`${MAPA} no tiene E5: corre antes completar_vigilia.mts`); process.exit(1) }
if (map.rawDescriptions.some(d => d.includes('[DECO]'))) { console.error(`${MAPA} ya está decorado. Restaura un respaldo.`); process.exit(1) }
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

// ── Casillas protegidas: nada bloqueante encima ni al lado; nada de nada encima de las exactas ────────────────
const exactas = new Set<string>(), alrededor = new Set<string>()
const proteger = (x: number, y: number, radio = 1) => { exactas.add(k2(x, y)); for (let dy = -radio; dy <= radio; dy++) for (let dx = -radio; dx <= radio; dx++) alrededor.add(k2(x + dx, y + dy)) }
for (const n of Object.values(construccion.npc) as any[]) proteger(n.pos[0], n.pos[1])
for (const [x, y] of [[1411, 1470], [1420, 1470], [1413, 1470], [1418, 1470]]) proteger(x, y)   // portales (zonas 201-204)
for (const e of construccion.estaciones) proteger(e.pos[0], e.pos[1])
for (const l of construccion.lockers) proteger(l[0], l[1])
for (const p of construccion.puertas_publicas) proteger(p[0], p[1])
for (const c of construccion.casas) { proteger(c.puerta[0], c.puerta[1]); proteger(c.entrada[0], c.entrada[1]) }
for (const e of construccion.escaleras) for (const p of [e.sube, e.llega, e.baja, e.vuelve]) proteger(p[0], p[1])
const tm = construccion.e5.tienda_maren; proteger(tm.puerta[0], tm.puerta[1]); for (const c of tm.camino ?? []) proteger(c[0], c[1])
const libreDeco = (x: number, y: number) => !exactas.has(k2(x, y)) && soloSuelo(x, y) && !T(x, y, 7)?.houseId
const libreBloqueo = (x: number, y: number) => libreDeco(x, y) && !alrededor.has(k2(x, y)) && !T(x, y, 6)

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
const antes = alcanzables()

// ── 1. Bancos: fuera todos los 2370 sueltos; pares 2370+2371 (respaldo N) y 2372+2373 (respaldo W) ────────────
{
  for (const t of map.tiles.values()) { const n = t.items.length; t.items = t.items.filter(i => i.id !== 2370); suma('bancos_quitados', n - t.items.length) }
  const banco = (x: number, y: number, v = false) => {
    const [x2, y2] = v ? [x, y + 1] : [x + 1, y]
    if (!libreDeco(x, y) || !libreDeco(x2, y2)) return false
    poner(x, y, 7, v ? 2372 : 2370); poner(x2, y2, 7, v ? 2373 : 2371); suma('bancos_pares'); return true
  }
  const intentar = (x: number, y: number, v = false) => { for (const d of [0, 1, -1, 2, -2]) if (v ? banco(x, y + d, true) : banco(x + d, y)) return true; return false }
  // Templo: las dos filas de bancos ya estaban de dos en dos
  for (const y of [1379, 1381]) { banco(1397, y); banco(1402, y) }
  // Parque: 3 bancos al norte del paseo este-oeste, mirando al paseo
  const pq = construccion.e5.parque, cy = pq.fuente[1]
  for (const x of [pq.rect.x0 + 4, pq.rect.x1 - 6, pq.fuente[0] + 5]) intentar(x, cy - 2)
  // Plazas secundarias: uno al norte del centro
  for (const p of construccion.e5.plazas) intentar(p.centro[0] - 1, p.centro[1] - 2)
  // Malecón: 3 mirando al mar
  for (const x of [1384, 1392, 1415]) intentar(x, 1468)
  // Paseo marítimo: 2 mirando al mar
  let enPaseo = 0
  for (const t of [...map.tiles.values()].filter(t => t.z === 7 && t.zones?.includes(14)).sort((a, b) => a.x - b.x)) {
    if (enPaseo >= 2 || t.x % 37 !== 0) continue
    if (banco(t.x, t.y)) enPaseo++
  }
  // Coliseo: gradas norte (miran al S, a la arena) y oeste (miran al E)
  const col = construccion.e5.coliseo, [ccx, ccy] = col.centro
  for (const x of [ccx - 6, ccx - 2, ccx + 3]) intentar(x, ccy - 11)
  for (const y of [ccy - 4, ccy + 2]) intentar(ccx - 10, y, true)
  registro.bancos = cifras.bancos_pares
}

// ── 2. Casas: techo a dos aguas, tercer muro, objeto junto a la puerta, lámpara de muro ─────────────────────────
{
  const madera = new Set<number>()
  for (const c of construccion.casas) {
    const r = c.rect
    // (b) Tercer material: barrio suroeste (junto a los talleres) en «wooden wall» (tiene puerta cerrada de Canary)
    if (!c.gremio && r.x0 < 1395 && r.y0 > 1400) {
      for (const [x, y] of perimetro(r)) quitarIds(x, y, 7, new Set(T(x, y, 7)!.items.filter(i => reg.isWallItem(i.id) || tipoItem.get(i.id) === 'door').map(i => i.id)))
      muros(r, 7, 'wooden wall')
      puerta(c.puerta[0], c.puerta[1], 7, 2, 1)
      c.muro = 'wooden wall'; madera.add(c.id); suma('casas_muro_madera')
    }
    // (a) Techo a dos aguas en 2 de cada 3 casas (las sedes de gremio conservan el plano)
    if (!c.gremio && c.id % 3 !== 0) {
      const ancho = r.x1 - r.x0 + 1, alto = r.y1 - r.y0 + 1
      for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) {
        let n: string
        if (ancho >= alto) { const my = (r.y0 + r.y1) / 2; n = Math.abs(y - my) < 0.6 ? 'wooden roof, horizontal' : y < my ? 'wooden roof, up' : 'wooden roof, down' }
        else { const mx = (r.x0 + r.x1) / 2; n = Math.abs(x - mx) < 0.6 ? 'wooden roof, vertical' : x < mx ? 'wooden roof, left' : 'wooden roof, right' }
        suelo(x, y, 6, n)
      }
      c.techo = ancho >= alto ? 'dos aguas (cumbrera E-O)' : 'dos aguas (cumbrera N-S)'; suma('techos_dos_aguas')
    } else c.techo = 'plano'
    // (d) Un objeto junto a la puerta, por fuera y al lado de la entrada (nunca delante)
    const [ex, ey] = c.entrada, [px, py] = c.puerta
    const lat = px === ex ? [[ex - 1, ey], [ex + 1, ey]] : [[ex, ey - 1], [ex, ey + 1]]
    const obj = elegir([8550, 8550, 2742, 8771])
    for (const [x, y] of lat) if (esHierba(x, y) && soloSuelo(x, y) && !exactas.has(k2(x, y)) && !T(x, y, 6)) { poner(x, y, 7, obj); suma('objetos_puerta'); c.objeto_puerta = [x, y, obj]; break }
    // Lámpara de muro encendida en el muro norte (por dentro), si ahí hay muro y no puerta ni ventana
    const lx = Math.floor((r.x0 + r.x1) / 2) + (r.x1 - r.x0 > 4 ? 1 : 0)
    const t = T(lx, r.y0, 7)
    if (t && t.items.some(i => reg.isWallItem(i.id)) && !t.items.some(i => tipoItem.get(i.id) === 'door') && !(lx === px && r.y0 === py)) { poner(lx, r.y0, 7, 2908); suma('lamparas_casa') }
  }
}

// ── 3. Plaza Central: estatua desplazada, dos parches de hierba con árbol y arbusto, bancos, cartel, papelera ──
{
  const [cx, cy] = [1400, 1398]
  poner(cx + 2, cy - 1, 7, 2027)                                        // hero statue, 2 casillas al E y 1 al N del centro
  for (const [px, py] of [[cx - 6, cy + 3], [cx + 4, cy + 3]]) {         // parches 3×3 dentro del disco de la plaza
    for (let y = py; y < py + 3; y++) for (let x = px; x < px + 3; x++) suelo(x, y, 7, 'grass')
    poner(px + 1, py + 1, 7, elegir([3621, 3617, 3622])); poner(px + 2, py + 2, 7, 3681); poner(px, py + 2, 7, 6218)
  }
  const banco = (x: number, y: number, v: boolean) => { poner(x, y, 7, v ? 2372 : 2370); poner(v ? x : x + 1, v ? y + 1 : y, 7, v ? 2373 : 2371); suma('bancos_pares') }
  banco(cx + 1, cy - 4, false)                                         // al N de la estatua, mirando al S
  banco(cx - 2, cy - 2, true)                                          // al W, mirando al E
  poner(cx + 3, cy - 4, 7, 2526)                                       // papelera junto al banco
  poner(cx - 5, cy - 5, 7, 2012, { text: 'Plaza Central de Vigilia' })
  for (const [x, y] of [[cx - 8, cy], [cx + 8, cy], [cx, cy + 8]]) if (soloSuelo(x, y)) poner(x, y, 7, 2109)
  registro.plaza = { estatua: [cx + 2, cy - 1, 7], parches: [[cx - 6, cy + 3], [cx + 4, cy + 3]] }
}

// ── 4. Puerto y costa: bolardos, amarras, barcas, rocas en la arena, parches de tierra en el borde ─────────────
{
  const muelles = new Set([1389, 1390, 1391, 1392, 1407, 1408, 1409, 1410])
  for (let x = 1381; x <= 1420; x += 5) if (!muelles.has(x) && soloSuelo(x, 1473) && !exactas.has(k2(x, 1473))) { poner(x, 1473, 7, 4972); suma('bolardos') }
  for (let y = 1476; y <= 1486; y += 4) for (const x of [1390, 1409]) { poner(x, y, 7, 4985); suma('amarras') }
  for (const [x, y] of [[1389, 1482], [1410, 1479]]) if (T(x, y, 7) && brochaDe(x, y) === 'sea') { poner(x, y, 7, 1755); suma('barcas') }
  const borde: [number, number][] = []
  for (const t of map.tiles.values()) {
    if (t.z !== 7 || brochaDe(t.x, t.y) !== 'sand' || !soloSuelo(t.x, t.y) || t.zones?.length) continue
    // (las «rocks» 1100-1111 que cita la guía son piezas de borde con «clip»: sueltas se ven como trozos de muro)
    if (Math.random() < 0.04) { poner(t.x, t.y, 7, elegir([1857, 1858, 1855, 1857])); suma('piedras_arena') }
    else if (Math.random() < 0.025) { poner(t.x, t.y, 7, elegir([6218, 6217])); suma('matas_arena') }
    if (N4.some(([dx, dy]) => esHierba(t.x + dx, t.y + dy))) borde.push([t.x, t.y])
  }
  // tierra en 1-2 casillas de hierba junto a la arena cada ~9 casillas de borde
  borde.sort((a, b) => Math.atan2(a[1] - 1398, a[0] - 1400) - Math.atan2(b[1] - 1398, b[0] - 1400))
  for (let i = 0; i < borde.length; i += azar(8, 10)) {
    const [x, y] = borde[i]
    const h = N4.map(([dx, dy]) => [x + dx, y + dy]).find(([a, b]) => esHierba(a, b) && soloSuelo(a, b) && !T(a, b, 7)!.zones?.length)
    if (h) { suelo(h[0], h[1], 7, 'dirt'); suma('parches_tierra') }
  }
}

// ── 5. Muralla con vida: hiedra cada ~12 tramos, piedra y arbusto al pie por dentro ───────────────────────────
{
  const muro: [number, number][] = []
  for (const t of map.tiles.values()) if (t.z === 7 && t.items.some(i => reg.getWallBrushForItem(i.id)?.name === 'stone wall') && Math.abs(dMuro(t.x, t.y) - 1) < 0.04) muro.push([t.x, t.y])
  muro.sort((a, b) => Math.atan2(a[1] - 1398, a[0] - 1400) - Math.atan2(b[1] - 1398, b[0] - 1400))
  for (let i = 0; i < muro.length; i += azar(10, 14)) {
    const [x, y] = muro[i]
    poner(x, y, 7, azar(6219, 6224)); suma('hiedras')
    // al pie por dentro: hacia el centro
    const ix = x + Math.sign(1400 - x) * (Math.abs(x - 1400) > Math.abs(y - 1398) ? 1 : 0), iy = y + Math.sign(1398 - y) * (Math.abs(x - 1400) > Math.abs(y - 1398) ? 0 : 1)
    if (esHierba(ix, iy) && libreBloqueo(ix, iy)) { poner(ix, iy, 7, 1856); suma('piedras_muralla') }
    const [bx, by] = [ix + (iy === y ? 0 : 1), iy + (ix === x ? 0 : 1)]
    if (esHierba(bx, by) && libreBloqueo(bx, by) && N8.every(([dx, dy]) => !esCalle(bx + dx, by + dy))) { poner(bx, by, 7, 3681); suma('arbustos') }
  }
}

// ── 6. Vegetación: abedules → árboles estándar en grupos; racimos de arbustos y abetos pequeños ────────────────
const ARBOLES = [3614, 3621, 3617, 3619, 3622, 3615, 3614, 3621, 7024]
const VEGETAL = new Set([957, 958, 3614, 3615, 3616, 3617, 3618, 3619, 3620, 3621, 3622, 3625, 7024, 3681, 3682])
{
  const espacioso = (x: number, y: number, r: number) => {
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const a = x + dx, b = y + dy, t = T(a, b, 7)
      if (!t || t.houseId || t.zones?.length || !esHierba(a, b) || exactas.has(k2(a, b))) return false
      if ((dx || dy) && t.items.some(i => !flags(i.id).bank && !reg.borderItemIds.has(i.id) && flags(i.id).unpass) && Math.max(Math.abs(dx), Math.abs(dy)) > 1) continue
    }
    return true
  }
  const plantable = (x: number, y: number) => libreBloqueo(x, y) && esHierba(x, y) && espacioso(x, y, dMuro(x, y) < 1 ? 2 : 1)
  // abedules: 2 de cada 3 pasan a especie estándar; a cada árbol aislado fuera de la muralla, 1-2 árboles + 1 arbusto
  const arboles = [...map.tiles.values()].filter(t => t.z === 7 && t.items.some(i => i.id === 957 || ARBOLES.includes(i.id) || i.id === 3616))
  for (const t of arboles) {
    const i = t.items.findIndex(it => it.id === 957)
    if (i >= 0 && Math.random() < 0.67) { t.items[i] = { id: elegir(ARBOLES) }; suma('abedules_cambiados') }
    if (dMuro(t.x, t.y) < 1.05) continue
    const vecinos = N8.filter(([dx, dy]) => T(t.x + dx, t.y + dy, 7)?.items.some(it => VEGETAL.has(it.id))).length
    if (vecinos) continue
    let puestos = 0
    for (const [dx, dy] of [[2, 1], [-1, 2], [1, -2], [-2, -1], [2, -1]].sort(() => 0)) {
      if (puestos >= azar(1, 2)) break
      if (plantable(t.x + dx, t.y + dy)) { poner(t.x + dx, t.y + dy, 7, elegir(ARBOLES)); puestos++; suma('arboles_grupo') }
    }
    const [bx, by] = [t.x, t.y - 1]   // arbusto «detrás» (al N)
    if (plantable(bx, by)) { poner(bx, by, 7, 3681); suma('arbustos') }
  }
  // racimos: fuera de la muralla 4-6 arbustos + 3-5 abetos pequeños por 100 casillas de hierba; dentro 2-4 en total
  const hierba = [...map.tiles.values()].filter(t => t.z === 7 && esHierba(t.x, t.y) && !t.houseId && !t.zones?.length)
  const fuera = hierba.filter(t => dMuro(t.x, t.y) > 1.05), dentro = hierba.filter(t => dMuro(t.x, t.y) < 0.97)
  const racimos = (lista: typeof hierba, objetivo: number) => {
    let n = 0, intentos = 0
    while (n < objetivo && intentos < objetivo * 20) {
      intentos++
      const t = elegir(lista)
      if (!plantable(t.x, t.y)) continue
      const tam = azar(2, 3)
      const piezas: [number, number][] = [[t.x, t.y]]
      for (const [dx, dy] of [[1, 0], [0, 1], [-1, 0], [1, 1]]) if (piezas.length < tam && plantable(t.x + dx, t.y + dy)) piezas.push([t.x + dx, t.y + dy])
      for (const [x, y] of piezas) { const id = Math.random() < 0.55 ? 3681 : 3682; poner(x, y, 7, id); n++; suma(id === 3681 ? 'arbustos' : 'abetos_pequenos') }
      // 1 de cada 3 racimos, un árbol pegado al N
      if (Math.random() < 0.33 && plantable(t.x, t.y - 2)) { poner(t.x, t.y - 2, 7, elegir(ARBOLES)); suma('arboles_racimo') }
    }
  }
  racimos(fuera, Math.round(fuera.length * 0.085))
  racimos(dentro, Math.round(dentro.length * 0.035))
}

// ── 7. Farolas: hasta ~60, a 6-10 casillas, en la hierba pegada al bordillo de calles y malecón ────────────────
{
  const farolas = [...map.tiles.values()].filter(t => t.z === 7 && t.items.some(i => i.id === 2109)).map(t => [t.x, t.y])
  const lejos = (x: number, y: number, d: number) => farolas.every(([a, b]) => Math.abs(a - x) + Math.abs(b - y) >= d)
  const cand: [number, number][] = []
  for (const t of map.tiles.values()) {
    if (t.z !== 7 || dMuro(t.x, t.y) > 1.02 && !(t.y >= 1466 && t.y <= 1468 && t.x >= 1376 && t.x <= 1424)) continue
    const junto = N4.some(([dx, dy]) => esCalle(t.x + dx, t.y + dy) || (brochaDe(t.x + dx, t.y + dy) === 'gray stone tiles'))
    if (junto && (esHierba(t.x, t.y) || brochaDe(t.x, t.y) === 'gray stone tiles' && t.y >= 1466) && libreBloqueo(t.x, t.y) && !N4.some(([dx, dy]) => T(t.x + dx, t.y + dy, 7)?.houseId)) cand.push([t.x, t.y])
  }
  cand.sort(() => Math.random() - 0.5)
  const objetivo = 60
  for (const [x, y] of cand) {
    if (farolas.length >= objetivo) break
    if (!lejos(x, y, 7)) continue
    poner(x, y, 7, 2109); farolas.push([x, y]); suma('farolas_nuevas')
  }
  registro.farolas = farolas.length
}

// ── 8. Matas de hierba, flores y piedrecitas (lo pequeño, al final) ─────────────────────────────────────────────
{
  const TUFTS: [number, number][] = [[6218, 7], [6217, 6], [21935, 5], [6215, 1.5]]
  const total = TUFTS.reduce((a, [, w]) => a + w, 0)
  const mata = () => { let r = Math.random() * total; for (const [id, w] of TUFTS) { r -= w; if (r < 0) return id } return 6218 }
  // Piedras (antes que las matas, como dice la guía): 1856 con 1857 al W, o 1855/1858 sueltas; 1,5-2 por 100
  for (const t of [...map.tiles.values()]) {
    if (t.z !== 7 || !esHierba(t.x, t.y) || t.houseId || t.zones?.length || !libreDeco(t.x, t.y) || T(t.x, t.y, 6)) continue
    if (Math.random() >= 0.017) continue
    if (Math.random() < 0.5) { poner(t.x, t.y, 7, 1856); if (esHierba(t.x - 1, t.y) && libreDeco(t.x - 1, t.y) && !T(t.x - 1, t.y, 7)!.houseId) poner(t.x - 1, t.y, 7, 1857) }
    else poner(t.x, t.y, 7, elegir([1855, 1858]))
    suma('piedras')
  }
  for (const t of [...map.tiles.values()]) {
    if (t.z !== 7 || !esHierba(t.x, t.y) || t.houseId || !libreDeco(t.x, t.y) || T(t.x, t.y, 6)) continue
    const borde = N8.some(([dx, dy]) => { const u = T(t.x + dx, t.y + dy, 7); return !u || !esHierba(t.x + dx, t.y + dy) || u.items.some(i => reg.isWallItem(i.id)) })
    const p = borde ? 0.27 : (dMuro(t.x, t.y) < 1 ? 0.15 : 0.18)
    if (Math.random() < p) { poner(t.x, t.y, 7, mata()); suma('matas') }
    else if (Math.random() < (t.zones?.includes(8) ? 0.02 : dMuro(t.x, t.y) < 1 ? 0.012 : 0.008)) { poner(t.x, t.y, 7, elegir([3654, 3656, 3654])); suma('flores') }
  }
  // piedrecitas 1857/1858: 2 por cada 100 casillas de calle, en los bordes
  for (const t of map.tiles.values()) {
    if (t.z !== 7 || !esCalle(t.x, t.y) || exactas.has(k2(t.x, t.y))) continue
    if (N4.some(([dx, dy]) => esHierba(t.x + dx, t.y + dy)) && Math.random() < 0.03) { poner(t.x, t.y, 7, elegir([1857, 1858])); suma('piedrecitas_calle') }
  }
  // parque: sauces junto a la fuente
  const pq = construccion.e5.parque, [fx, fy] = pq.fuente
  for (const [x, y] of [[fx - 4, fy - 3], [fx + 5, fy + 3]]) if (libreBloqueo(x, y) && esHierba(x, y)) { poner(x, y, 7, 3616); suma('sauces') }
}

mut.borderizeSelection(tocadas)

// ── 9. Quitar el borde de hierba encima del pavimento (después de todo borderize) ──────────────────────────────
{
  const PAV = new Set(['cobblestone', 'gray stone tiles'])
  const nombreItem = new Map<number, string>()
  for (const el of itemsXml.querySelectorAll('item')) { const ids = el.hasAttribute('id') ? [+el.getAttribute('id')] : []; for (const i of ids) nombreItem.set(i, el.getAttribute('name')) }
  for (const el of itemsXml.querySelectorAll('item[fromid]')) for (let i = +el.getAttribute('fromid'); i <= +el.getAttribute('toid'); i++) nombreItem.set(i, el.getAttribute('name'))
  for (const t of map.tiles.values()) {
    if (t.z !== 7 || !PAV.has(brochaDe(t.x, t.y) ?? '')) continue
    const n = t.items.length
    t.items = t.items.filter(i => !(reg.borderItemIds.has(i.id) && !flags(i.id).bank && nombreItem.get(i.id) === 'grass'))
    suma('bordes_hierba_quitados', n - t.items.length)
  }
}
mut.commitBatch()

// ── Comprobaciones ───────────────────────────────────────────────────────────────────────────────────────────
// Reparación: si algún objeto nuevo deja una casilla (antes alcanzable) encerrada, se quita el objeto nuevo
// bloqueante más cercano a ella y se repite.
let despues = alcanzables()
for (let vuelta = 0; vuelta < 200; vuelta++) {
  const encerrada = [...antes].find(k => { const [x, y, z] = k.split(',').map(Number); return transitable(x, y, z) && !despues.has(k) })
  if (!encerrada) break
  const [ex, ey] = encerrada.split(',').map(Number)
  let mejor: [number, number] | null = null
  for (const k of puestosDeco) { const [x, y] = k.split(',').map(Number); if (!transitable(x, y, 7) && (!mejor || Math.abs(x - ex) + Math.abs(y - ey) < Math.abs(mejor[0] - ex) + Math.abs(mejor[1] - ey))) mejor = [x, y] }
  if (!mejor) break
  const t = T(mejor[0], mejor[1], 7)!
  t.items = t.items.filter(i => flags(i.id).bank || reg.borderItemIds.has(i.id) || !flags(i.id).unpass || reg.isWallItem(i.id) || tipoItem.get(i.id) === 'door')
  puestosDeco.delete(k2(mejor[0], mejor[1])); suma('quitados_por_encerrar')
  despues = alcanzables()
}
const fallos: string[] = []
// 1) Nada queda encerrado: toda casilla alcanzable antes que siga siendo transitable sigue alcanzable
let encerradas = 0
for (const k of antes) { const [x, y, z] = k.split(',').map(Number); if (transitable(x, y, z) && !despues.has(k)) { encerradas++; if (encerradas <= 20) fallos.push(`casilla encerrada (${k})`) } }
// 2) Puertas, interiores de casa, estaciones, lockers, portales, NPC con acceso, tablones
for (const c of construccion.casas) {
  if (!despues.has(c.puerta.join(','))) fallos.push(`casa ${c.id}: puerta inaccesible`)
  if (!despues.has(c.entrada.join(','))) fallos.push(`casa ${c.id}: entrada inaccesible`)
}
const adyacente = (p: number[]) => N4.some(([dx, dy]) => despues.has(`${p[0] + dx},${p[1] + dy},${p[2] ?? 7}`))
for (const e of construccion.estaciones) if (!adyacente(e.pos)) fallos.push(`estación ${e.nombre} sin acceso`)
for (const l of construccion.lockers) if (!adyacente(l)) fallos.push(`locker ${l} sin acceso`)
for (const [x, y] of [[1411, 1470], [1420, 1470], [1413, 1470], [1418, 1470]]) if (!despues.has(`${x},${y},7`)) fallos.push(`portal (${x},${y}) inaccesible`)
for (const n of ['tablon_mercado', 'tablon_contratos']) if (!adyacente(construccion.npc[n].pos)) fallos.push(`${n} sin acceso`)
if (!despues.has(construccion.npc.tendera_maren.pos.join(','))) fallos.push('Maren inaccesible')
for (const n of ['sacerdote', 'banquero', 'tabernero']) { const [x, y, z] = construccion.npc[n].pos; if (!transitable(x, y, z)) fallos.push(`NPC ${n}: su casilla ya no es transitable`) }
// 3) Casas: nada movible; 4) bancos: ninguna pieza suelta
for (const t of map.tiles.values()) if (t.houseId) for (const it of t.items) if (!flags(it.id).unmove && !flags(it.id).bank) fallos.push(`casa ${t.houseId}: objeto movible ${it.id}`)
const tiene = (x: number, y: number, id: number) => !!T(x, y, 7)?.items.some(i => i.id === id)
for (const t of map.tiles.values()) for (const i of t.items) {
  if ((i.id === 2370 && !tiene(t.x + 1, t.y, 2371)) || (i.id === 2371 && !tiene(t.x - 1, t.y, 2370)) || (i.id === 2372 && !tiene(t.x, t.y + 1, 2373)) || (i.id === 2373 && !tiene(t.x, t.y - 1, 2372))) fallos.push(`banco suelto en (${t.x},${t.y})`)
}
for (const t of map.tiles.values()) for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente`)
console.log('cifras', JSON.stringify(cifras))
console.log(`accesibilidad: ${antes.size} casillas alcanzables antes, ${despues.size} después; ${encerradas} encerradas; ${fallos.length} fallos`)
if (fallos.length) { console.error(fallos.slice(0, 40).join('\n')); process.exit(1) }

// ── Escribir ─────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [DECO]: redecoración según la guía de mapping (tools/map-editor/scripts/decorar_vigilia.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia') || f === 'construccion.json')) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-DECO-${f}`))
const bytes = await serializeOtbm(map)
fs.writeFileSync(MAPA, bytes)
construccion.deco = { ...registro, cifras }
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
console.log(`${MAPA}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${marca}-DECO-*`)
