// Interiores de negocios de Vigilia («[INTERIORES]»): depot (con sótano), banco, Taberna del Faro, tienda de Maren,
// almacén del puerto, Talleres (5 salas), templo, Posada del Molino, establo de Gaspar y Fuerte Brasa (posada, herrería
// y provisiones). Reglas I1-I18 de vault OT-MMO/mapas/reglas-interiores.md (medidas en el mapa real de Tibia, solo en
// local: Edron, Thais, Carlin, Venore). Validación: yatme/src/lib/interiores/reglasInteriores.ts.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/decorar_interiores.mts --salida CARPETA [--mapa RUTA.otbm] [--solo depot,banco]
//
// - Solo toca el INTERIOR de cada negocio (la sala que rellena cada semilla de maps/vigilia/vigilia-interiores.json),
//   los muros que la rodean (lo colgado en ellos) y el sótano nuevo del depot (z8, bajo el edificio): se puede aplicar
//   encima de cualquier otro candidato que no toque estos edificios.
// - Nunca toca casillas con houseId (se niega), ni NPC (posiciones fijas de server/scripts/npcs), ni las estaciones de
//   crafteo (crafteo.lua: item + actionId 46101-46105), ni escaleras, puertas, ventanas, carteles de fachada, ni las
//   casillas de hogar (hogar.lua) ni el punto del pueblo.
// - Lockers: 3497/3499 (items.xml type="depot") con depotId 1 (pueblo Vigilia), cada uno sobre su mostrador de depósito
//   (2326/2323/2327) y con un «glowing switch» 10145 delante: al pisarlo, special_tiles.lua (Canary) dice cuántos
//   objetos tiene tu depósito y habilita el stash. Buzón 3501 (type="mailbox").
// - Idempotente: vacía la decoración de cada sala y la vuelve a poner igual (determinista, sin azar).
// - Antes de escribir: validarCasas (sin errores nuevos), red pública (BFS con escaleras desde el templo: nada de fuera
//   de los interiores deja de alcanzarse; NPC, lockers, estaciones y hogares alcanzables) y validarInteriores.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser

const { parseOtbm, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')
const { parseHousesXml } = await import('../yatme/src/lib/sidecars.ts')
const { reglas } = await import('./casas_node.mts')
const { RI, objetosApp, alfombras } = await import('./interiores_node.mts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
if (!SALIDA) { console.error('falta --salida CARPETA'); process.exit(2) }
if (SALIDA.includes(`${path.sep}server${path.sep}`) || SALIDA === path.dirname(MAPA)) { console.error('--salida no puede ser server/ ni la carpeta del mapa'); process.exit(2) }
const SOLO = arg('--solo')?.split(',')
// los pinceles (mesas, estanterías) eligen pieza al azar: semilla fija para que cada ejecución dé lo mismo
let semilla = 20261023
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const DEFS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/vigilia/vigilia-interiores.json'), 'utf8'))

// ── Recursos ─────────────────────────────────────────────────────────────────────────────────────────────────
const leer = (p: string) => fs.readFileSync(p, 'utf8')
const objetos = objetosApp()
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const enItems = new Set<number>()
for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item\s+(?:id="(\d+)"|fromid="(\d+)"\s+toid="(\d+)")/g)) {
  if (m[1]) enItems.add(+m[1]); else for (let i = +m[2]; i <= +m[3]; i++) enItems.add(i)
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
const tb = (n: string) => reg.getTableBrushByName(n) ?? (() => { throw new Error(`mesa «${n}»`) })()
const cb = (n: string) => reg.getCarpetBrushByName(n) ?? (() => { throw new Error(`alfombra «${n}»`) })()
const oraculoCasas = (await import('./casas_node.mts')).oraculoNode(reg, objetos)
const oraculo = RI.crearOraculoInteriores(oraculoCasas, (id: number) => objetos.get(id)?.flags, alfombras())

// ── Mapa ─────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
const casasXml = path.join(path.dirname(MAPA), `${path.basename(MAPA, '.otbm')}-house.xml`)
const casas = fs.existsSync(casasXml) ? parseHousesXml(leer(casasXml)) : []
const ctxCasas = { tiles: map.tiles, casas, pueblos: map.towns, objetos: oraculoCasas, meta: null }
const casasAntes = reglas.validarCasas(ctxCasas)
const TEMPLO = map.towns.map(t => ({ x: t.templeX, y: t.templeY, z: t.templeZ }))
const redAntes = reglas.redPublica(new reglas.VistaMapa(map.tiles, oraculoCasas), TEMPLO)
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Interiores')

type P = [number, number, number]
const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const tocadas = new Set<string>()                     // casillas que este script puede cambiar (las demás no)
const vista = () => new reglas.VistaMapa(map.tiles, oraculoCasas)
const sinCasa = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t?.houseId != null) throw new Error(`(${x},${y},${z}) es de la casa ${t.houseId}: no se toca`) }
const marcar = (x: number, y: number, z: number) => { sinCasa(x, y, z); tocadas.add(k3(x, y, z)) }
const esPared = (id: number) => reg.isWallItem(id)
const esPuerta = (id: number) => oraculoCasas.tipo(id) === 'door'
const esSuelo = (id: number) => !!flags(id).bank

function poner(x: number, y: number, z: number, id: number, extra: object = {}) {
  if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
  if (!enItems.has(id)) throw new Error(`id ${id} no está en server/xml/items.xml`)
  const t = T(x, y, z); if (!t) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
  marcar(x, y, z)
  if (t.items.some(i => i.id === id)) return            // idempotente
  mut.addItem(x, y, z, { id, ...extra }); suma('objetos')
}
const mesasPintadas: [number, number, number, string][] = []
const mesa = (x: number, y: number, z: number, n = 'wooden counter') => { marcar(x, y, z); mut.paintTable(x, y, z, tb(n)); mesasPintadas.push([x, y, z, n]); suma('mostrador/mesa') }
const alfombra = (x: number, y: number, z: number, n: string) => { marcar(x, y, z); mut.paintCarpet(x, y, z, cb(n)); suma('alfombra') }
const pared = (x: number, y: number, z: number, n = 'stone wall') => { marcar(x, y, z); mut.paintWall(x, y, z, wb(n)) }
const sueloId = (x: number, y: number, z: number, id: number) => {
  marcar(x, y, z)
  const t = mut.getOrCreateTile(x, y, z)!
  const i = t.items.findIndex(it => esSuelo(it.id))
  if (i >= 0) t.items[i] = { id }; else t.items.unshift({ id })
}
/** Lo colgado en un muro: N = muro norte de la sala (pieza «horizontal»), O = muro oeste («vertical»).
 *  Orientaciones medidas en Tibia (3 600 casos: p. ej. 2910 en muro horizontal 356 veces, 2908 en vertical 363). */
const COLGAR: Record<string, { N?: number; O?: number }> = {
  lampara: { N: 2910, O: 2908 }, antorcha: { N: 2929, O: 2931 }, pizarra: { N: 2597, O: 2602 }, cuadro: { N: 2596, O: 2601 },
  tapiz: { N: 2599, O: 2600 }, espejo: { N: 2603, O: 2604 }, estante: { N: 9517, O: 9516 }, lobo: { N: 2671, O: 2672 },
  ciervo: { N: 2677, O: 2678 }, armas: { O: 5596 }, nota: { N: 6121 }, mapa: { N: 752 },
}
const DECO_PARED = new Set(Object.values(COLGAR).flatMap(v => [v.N, v.O]).filter(Boolean) as number[])
function colgar(x: number, y: number, z: number, lado: 'N' | 'O', que: keyof typeof COLGAR, texto?: string) {
  const id = COLGAR[que][lado]; if (!id) throw new Error(`${que} no tiene pieza para el muro ${lado}`)
  const t = T(x, y, z)
  if (!t || !t.items.some(i => esPared(i.id)) || t.items.some(i => esPuerta(i.id))) throw new Error(`(${x},${y},${z}) no es un muro liso para colgar ${que}`)
  poner(x, y, z, id, texto ? { text: texto } : {}); suma(`colgado ${que}`)
}

// ── Salas: vaciar la decoración (deja suelo, bordes, muros, puertas, escaleras, objetos con actionId/uniqueId) ──────
const V0 = vista()
function sala(id: string, i = 0) {
  const def = DEFS.interiores.find((d: any) => d.id === id)
  const s = RI.segmentar(V0, def.semillas[i], 500, def.caja)
  if (!s) throw new Error(`${id}: la semilla ${i} no da una sala cerrada`)
  return { def, s }
}
const protegido = (it: any) => esSuelo(it.id) || reg.borderItemIds.has(it.id) || esPared(it.id) || esPuerta(it.id) || !!oraculoCasas.cambioPiso(it.id) ||
  !!it.actionId || !!it.uniqueId || !!it.teleportDestination || it.id === 2012 /* carteles de script */
function vaciar(id: string, i = 0, opciones: { sueloSala?: number } = {}) {
  const { s } = sala(id, i)
  for (const p of s.casillas) {
    const t = T(p.x, p.y, p.z)!; marcar(p.x, p.y, p.z)
    const antes = t.items.length
    t.items = t.items.filter(protegido)
    if (opciones.sueloSala != null) t.items = t.items.map(it => RI.INTERRUPTORES.has(it.id) ? { id: opciones.sueloSala! } : it)
    suma('quitados', antes - t.items.length)
  }
  for (const m of s.muros) { const t = T(m.x, m.y, m.z)!; if (t.houseId != null) continue; t.items = t.items.filter(it => !DECO_PARED.has(it.id)) }
  return s
}

// Bajada al piso de abajo: 414 «stairs» (floorchange down) se ve con sus peldaños. 413 y 438 son huecos con el centro
// TRANSPARENTE: el cliente de Tibia lo pinta negro, pero nuestro cliente web deja ver el color de fondo (azul).
const BAJADA = 414
const hechos: string[] = []
const quiere = (id: string) => !SOLO || SOLO.includes(id)

// ══ 1. Depot: planta de calle (z7, 4 lockers) + sótano nuevo (z8, 12 lockers), módulo de Edron ════════════════════════
// Cabina de 3 × 3 contra un muro: fila 0 = locker + mostrador de depósito (2326 | 2323 | 2327) + locker; filas 1-2 =
// interruptor (10145) delante de cada locker y barandilla (2164) en medio; tabique de piedra de 3 entre cabinas.
function cabina(x0: number, yMuro: number, z: number, haciaSur: boolean, sueloSala: number) {
  const dy = haciaSur ? 1 : -1, y0 = yMuro + dy
  const locker = haciaSur ? 3499 : 3497
  for (const [dx, mesaId] of [[0, 2326], [1, 2323], [2, 2327]] as [number, number][]) poner(x0 + dx, y0, z, mesaId)
  for (const dx of [0, 2]) { poner(x0 + dx, y0, z, locker, { depotId: 1 }); sueloId(x0 + dx, y0 + dy, z, 10145); suma('lockers') }
  for (const f of [1, 2]) poner(x0 + 1, y0 + f * dy, z, 2164)
  void sueloSala
}
if (quiere('depot')) {
  const SUELO7 = 486                                   // dark wooden floor (el del edificio)
  vaciar('depot', 0, { sueloSala: SUELO7 })
  // z7: dos cabinas contra el tabique del banco (y 1409), tabique entre ellas en x 1531
  cabina(1528, 1409, 7, true, SUELO7); cabina(1532, 1409, 7, true, SUELO7)
  for (const y of [1410, 1411, 1412]) pared(1531, y, 7)
  // escalera al sótano: 3 bajadas (413) contra el muro sur; abajo, «stairs» 1947 (floorchange north)
  for (const x of [1532, 1533, 1534]) sueloId(x, 1416, 7, BAJADA)
  poner(1528, 1414, 7, 3501)                           // buzón junto a la entrada (puerta 1527,1413)
  poner(1528, 1416, 7, 2526)                           // papelera
  poner(1530, 1416, 7, 2110)                           // brasero
  colgar(1529, 1409, 7, 'N', 'lampara'); colgar(1533, 1409, 7, 'N', 'lampara')
  colgar(1527, 1415, 7, 'O', 'lampara')
  colgar(1527, 1414, 7, 'O', 'pizarra', 'Deposito de Vigilia. Abre tu taquilla desde la losa brillante. Hay mas taquillas en el sotano: baja por la escalera del fondo.')
  // z8: sótano 13 × 15 (interior 11 × 13) bajo el depot y el banco; no toca la cloaca (muro en x 1524)
  const R = { x0: 1527, y0: 1408, x1: 1539, y1: 1422 }, Z = 8, SUELO8 = 429   // gray stone tiles (Edron)
  for (let y = R.y0; y <= R.y1; y++) for (let x = R.x0; x <= R.x1; x++) { const t = T(x, y, Z); if (t && t.items.length && !tocadas.has(k3(x, y, Z)) && !t.items.every(i => esSuelo(i.id) || esPared(i.id) || i.id === 2164 || RI.LOCKERS.has(i.id) || [2326, 2323, 2327, 2110, 2526, 3501, 1947, 2908, 2910, 30965].includes(i.id))) throw new Error(`el sótano del depot pisa algo que ya existe en ${x},${y},${Z}`) }
  for (let y = R.y0; y <= R.y1; y++) for (let x = R.x0; x <= R.x1; x++) { marcar(x, y, Z); mut.setTileItems(x, y, Z, [{ id: SUELO8 }]); const t = T(x, y, Z)!; t.flags = (t.flags ?? 0) | 1 }
  for (let x = R.x0; x <= R.x1; x++) { pared(x, R.y0, Z); pared(x, R.y1, Z) }
  for (let y = R.y0 + 1; y < R.y1; y++) { pared(R.x0, y, Z); pared(R.x1, y, Z) }
  for (const x0 of [1528, 1532, 1536]) { cabina(x0, R.y0, Z, true, SUELO8); cabina(x0, R.y1, Z, false, SUELO8) }
  for (const x of [1531, 1535]) for (const y of [1409, 1410, 1411, 1419, 1420, 1421]) pared(x, y, Z)
  for (const x of [1532, 1533, 1534]) poner(x, 1416, Z, 1947)
  for (const [x, y] of [[1529, 1412], [1537, 1412], [1529, 1418], [1537, 1418]]) poner(x, y, Z, 2110)
  poner(1528, 1414, Z, 3501); poner(1528, 1417, Z, 2526); poner(1538, 1414, Z, 2526)
  poner(1530, 1416, Z, 30965); poner(1536, 1416, Z, 30965)   // cuencos de fuego del Último Faro junto a la escalera (luz)
  colgar(R.x0, 1413, Z, 'O', 'lampara'); colgar(R.x0, 1416, Z, 'O', 'lampara')
  for (let y = R.y0; y <= R.y1; y++) for (let x = R.x0; x <= R.x1; x++) mut.addTileZone(x, y, Z, 2)   // zona «Depot y Banco»
  hechos.push('depot: z7 con 2 cabinas (4 lockers), buzón, papelera, brasero y escalera; sótano z8 de 11 × 13 con 6 cabinas (12 lockers), 4 braseros, buzón y 2 papeleras')
}

// ══ 2. Banco de Oren: mostrador de pared a pared pegado al banquero; oro y cofres detrás ═══════════════════════════════
if (quiere('banco')) {
  vaciar('banco')
  for (let y = 1404; y <= 1408; y++) mesa(1533, y, 7)          // Oren en 1534,1406: mostrador a 1 (antes a 2)
  poner(1534, 1404, 7, 9162); poner(1534, 1405, 7, 13499); poner(1534, 1407, 7, 13500); poner(1534, 1408, 7, 7892)
  poner(1529, 1404, 7, 2370); poner(1530, 1404, 7, 2371)       // banco para esperar
  for (const [x, y] of [[1529, 1406], [1530, 1406], [1531, 1406], [1529, 1407], [1530, 1407], [1531, 1407]]) alfombra(x, y, 7, 'red carpet')
  poner(1528, 1408, 7, 9227); poner(1532, 1404, 7, 9227)       // macetas
  colgar(1529, 1403, 7, 'N', 'lampara'); colgar(1532, 1403, 7, 'N', 'lampara')
  colgar(1527, 1404, 7, 'O', 'lampara'); colgar(1527, 1408, 7, 'O', 'lampara')
  colgar(1530, 1403, 7, 'N', 'pizarra', 'Banco de Oren. Saluda (hola) y di depositar, retirar o saldo. Tu oro esta seguro en cualquier banco.')
  colgar(1534, 1403, 7, 'N', 'cuadro'); colgar(1527, 1407, 7, 'O', 'cuadro')
  hechos.push('banco: mostrador movido a x 1533 (Oren a 1), cofre, arcón y oro detrás, banco y alfombra roja delante, 4 lámparas, pizarra y 2 cuadros')
}

// ══ 3. Taberna del Faro (Brann): barra cerrada con toneles, horno, 4 mesas; planta alta con salón y cuartos ═══════════
if (quiere('taberna')) {
  vaciar('taberna')
  for (let y = 1414; y <= 1418; y++) mesa(1569, y, 7)          // barra (como antes)
  poner(1570, 1413, 7, 2535)                                  // horno (luz) en la esquina de la barra
  poner(1570, 1414, 7, 2520); poner(1570, 1418, 7, 2521)      // toneles: cierran la zona de Brann (1570,1415-1417)
  for (const [x0, y, sur] of [[1563, 1415, true], [1563, 1419, true], [1566, 1415, true], [1566, 1419, false]] as [number, number, boolean][]) {
    mesa(x0, y, 7); mesa(x0 + 1, y, 7)
    poner(x0, y - 1, 7, 2360); poner(x0 + 1, y - 1, 7, 2360)
    if (sur) { poner(x0, y + 1, 7, 2358); poner(x0 + 1, y + 1, 7, 2358) } else poner(x0, y + 1, 7, 2358)   // 1567,1420 = hogar: libre
  }
  poner(1570, 1421, 7, 2521); poner(1570, 1422, 7, 2525)      // barriles en el rincón
  poner(1562, 1413, 7, 8523)                                  // candelabro grande de pie
  colgar(1562, 1412, 7, 'N', 'lampara'); colgar(1566, 1412, 7, 'N', 'lampara'); colgar(1570, 1412, 7, 'N', 'lampara')
  colgar(1565, 1412, 7, 'N', 'ciervo'); colgar(1568, 1412, 7, 'N', 'lobo')
  colgar(1567, 1412, 7, 'N', 'pizarra', 'Taberna del Faro. Brann sirve bebida y comida. Pregunta por un rumor, o di hogar para despertar aqui con la Piedra de Hogar.')
  colgar(1561, 1414, 7, 'O', 'lampara'); colgar(1561, 1419, 7, 'O', 'lampara'); colgar(1561, 1421, 7, 'O', 'cuadro')
  // planta alta: salón (oeste) y cuartos (este)
  vaciar('taberna-salon')
  sueloId(1562, 1421, 6, BAJADA)                              // la bajada de siempre, con peldaños (antes 413)
  for (const x of [1563, 1564]) { mesa(x, 1416, 6); poner(x, 1415, 6, 2360); poner(x, 1417, 6, 2358) }
  mesa(1563, 1413, 6, 'bookcase'); mesa(1564, 1413, 6, 'bookcase')
  for (const [x, y] of [[1564, 1419], [1565, 1419], [1564, 1420], [1565, 1420]]) alfombra(x, y, 6, 'brown carpet')
  colgar(1565, 1412, 6, 'N', 'lampara'); colgar(1561, 1414, 6, 'O', 'lampara'); colgar(1561, 1420, 6, 'O', 'lampara'); colgar(1562, 1412, 6, 'N', 'cuadro')
  vaciar('taberna-cuartos')
  for (const y of [1414, 1419]) { poner(1569, y, 6, 2487); poner(1569, y + 1, 6, 2488) }   // las camas de siempre
  poner(1570, 1413, 6, 2427); poner(1570, 1422, 6, 2427); poner(1567, 1413, 6, 9162); poner(1567, 1422, 6, 9162); poner(1570, 1417, 6, 8521)
  for (const [x, y] of [[1567, 1416], [1568, 1416], [1567, 1417], [1568, 1417]]) alfombra(x, y, 6, 'brown carpet')
  colgar(1568, 1412, 6, 'N', 'lampara'); colgar(1566, 1415, 6, 'O', 'lampara'); colgar(1566, 1421, 6, 'O', 'lampara'); colgar(1567, 1412, 6, 'N', 'espejo')
  hechos.push('taberna: barra cerrada por toneles, horno, 4 mesas con 14 sillas (hogar libre), candelabro, 3+2 lámparas, trofeos, pizarra; arriba salón con estantería y mesa, cuartos con armarios y alfombras')
}

// ══ 4. Tienda de Maren: mostrador de pared a pared pegado a Maren; género detrás, estantes en la pared ═════════════════
if (quiere('maren')) {
  vaciar('maren')
  for (let x = 1575; x <= 1580; x++) mesa(x, 1417, 7)         // antes en y 1418 y abierto por x 1575
  for (const [x, id] of [[1575, 9164], [1576, 116], [1577, 8771], [1579, 9162], [1580, 2520]] as [number, number][]) poner(x, 1415, 7, id)
  poner(1580, 1416, 7, 31120)                                 // ánfora pequeña
  poner(1580, 1419, 7, 8550); poner(1580, 1420, 7, 116); poner(1575, 1419, 7, 4973)   // barril de agua, caja, ancla
  poner(1579, 1422, 7, 2370); poner(1580, 1422, 7, 2371)
  colgar(1576, 1414, 7, 'N', 'lampara'); colgar(1579, 1414, 7, 'N', 'lampara')
  colgar(1577, 1414, 7, 'N', 'estante'); colgar(1580, 1414, 7, 'N', 'estante')
  colgar(1574, 1416, 7, 'O', 'lampara'); colgar(1574, 1419, 7, 'O', 'lampara')
  colgar(1574, 1421, 7, 'O', 'pizarra', 'Maren, tienda del puerto: pociones, mochilas, flechas, carcaj, pala y cuerda. Compra mineral, madera, hierba, hueso, cuero, carne y tela.')
  hechos.push('Maren: mostrador a 1 de pared a pared, cajas, arcón y ánfora detrás, estantes y 4 lámparas, pizarra con lo que vende, barril, ancla y banco')
}

// ══ 5. Almacén del puerto: pilas contra las paredes y pasillo central de 3 ═════════════════════════════════════════════
if (quiere('almacen')) {
  vaciar('almacen')
  const norte = [116, 8771, 12763, 116, 14166, 8771, 12763]
  for (let x = 1586; x <= 1592; x++) if (x < 1588 || x > 1590) poner(x, 1417, 7, norte[x - 1586])
  for (const [y, id] of [[1418, 8550], [1419, 2521], [1420, 2520], [1421, 8550]] as [number, number][]) poner(1586, y, 7, id)
  for (const [y, id] of [[1418, 14166], [1419, 116], [1420, 12763], [1422, 116]] as [number, number][]) poner(1592, y, 7, id)
  poner(1587, 1418, 7, 116); poner(1591, 1418, 7, 8771)
  colgar(1588, 1416, 7, 'N', 'lampara'); colgar(1591, 1416, 7, 'N', 'lampara'); colgar(1585, 1420, 7, 'O', 'lampara')
  hechos.push('almacén: cajas y barriles agrupados contra las paredes, pasillo central de 3 hasta el fondo, 3 lámparas')
}

// ══ 6. Talleres: cada sala con las piezas de su oficio alrededor de la estación (que no se mueve) ═════════════════════
if (quiere('talleres')) {
  const sala_ = (id: string, piezas: [number, number, number][]) => { vaciar(id); for (const [x, y, i] of piezas) poner(x, y, 7, i) }
  sala_('herreria', [[1467, 1345, 2110], [1468, 1345, 7842], [1470, 1345, 7813], [1471, 1345, 7818], [1471, 1346, 7819], [1471, 1348, 7854], [1471, 1349, 7855], [1467, 1350, 30304], [1467, 1351, 5852], [1471, 1351, 8550]])
  colgar(1469, 1344, 7, 'N', 'lampara'); colgar(1466, 1348, 7, 'O', 'lampara'); colgar(1466, 1346, 7, 'O', 'armas')
  colgar(1466, 1350, 7, 'O', 'pizarra', 'Herreria. Usa el yunque para fundir lingotes y forjar armas, escudos y armaduras.')
  sala_('carpinteria', [[1476, 1345, 2742], [1477, 1345, 7916], [1477, 1346, 116], [1477, 1349, 5296], [1476, 1349, 2744], [1473, 1351, 2525], [1477, 1351, 8771]])
  mesa(1473, 1349, 7); mesa(1473, 1350, 7)
  colgar(1475, 1344, 7, 'N', 'lampara'); colgar(1472, 1347, 7, 'O', 'lampara')
  colgar(1472, 1345, 7, 'O', 'pizarra', 'Carpinteria. Usa el tajo para hacer mangos, lanzas, escudos, arcos y flechas.')
  sala_('sastreria', [[1483, 1345, 2427], [1482, 1345, 9162], [1483, 1349, 5787], [1483, 1351, 9164], [1479, 1351, 2525], [1479, 1345, 9164], [1483, 1347, 116]])
  mesa(1482, 1348, 7); mesa(1482, 1349, 7)
  colgar(1480, 1344, 7, 'N', 'lampara'); colgar(1478, 1349, 7, 'O', 'lampara'); colgar(1481, 1344, 7, 'N', 'tapiz'); colgar(1483, 1344, 7, 'N', 'tapiz')
  colgar(1478, 1346, 7, 'O', 'espejo'); colgar(1478, 1351, 7, 'O', 'pizarra', 'Sastreria. Usa la mesa de costura para el cuero y la tela.')
  sala_('alquimia', [[1467, 1361, 7189], [1468, 1361, 31121], [1474, 1361, 9105], [1473, 1361, 132], [1467, 1357, 11811], [1474, 1357, 2525], [1467, 1359, 9162], [1467, 1355, 8523]])
  mesa(1473, 1358, 7); mesa(1473, 1359, 7); poner(1473, 1358, 7, 31120)
  for (const x of [1472, 1473, 1474]) mesa(x, 1355, 7, 'bookcase')
  colgar(1468, 1354, 7, 'N', 'lampara'); colgar(1473, 1354, 7, 'N', 'lampara'); colgar(1466, 1358, 7, 'O', 'lampara')
  colgar(1466, 1360, 7, 'O', 'pizarra', 'Alquimia. Usa el aparato para destilar pociones de vida y de mana.')
  sala_('cocina', [[1476, 1355, 11811], [1483, 1361, 2520], [1483, 1360, 2521], [1482, 1361, 2525], [1476, 1361, 31119]])
  for (const x of [1482, 1483]) mesa(x, 1355, 7)
  mesa(1478, 1360, 7); mesa(1479, 1360, 7); poner(1478, 1359, 7, 2360); poner(1479, 1359, 7, 2360); poner(1478, 1361, 7, 2358); poner(1479, 1361, 7, 2358)
  colgar(1477, 1354, 7, 'N', 'lampara'); colgar(1482, 1354, 7, 'N', 'lampara'); colgar(1475, 1357, 7, 'O', 'lampara')
  colgar(1475, 1359, 7, 'O', 'pizarra', 'Cocina. Usa el horno para cocinar la carne y el pescado.')
  colgar(1471, 1352, 7, 'N', 'lampara'); colgar(1477, 1352, 7, 'N', 'lampara')   // pasillo
  hechos.push('talleres: herrería (fuelle, crisol, moldes, piezas de armadura, barril de martillos, armero, cubo), carpintería (leña, tablas, banco de trabajo), sastrería (armario, maniquí, mesa de corte, tapices), alquimia (estantería, caldero, bola de cristal, ánfora), cocina (marmita, toneles, encimera, mesa); 2-3 lámparas y pizarra por sala')
}

// ══ 7. Templo: suelo ajedrezado alrededor del punto del pueblo, braseros entre columnas, tapices y antorchas ════════════
if (quiere('templo')) {
  const [cx, cy] = [1512, 1397]
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) sueloId(cx + dx, cy + dy, 7, (dx + dy) % 2 ? 410 : 409)
  for (const [x, y] of [[1506, 1395], [1518, 1395], [1506, 1399], [1518, 1399]]) poner(x, y, 7, 2110)
  colgar(1510, 1388, 7, 'N', 'antorcha'); colgar(1514, 1388, 7, 'N', 'antorcha')
  colgar(1508, 1388, 7, 'N', 'tapiz'); colgar(1516, 1388, 7, 'N', 'tapiz')
  for (const y of [1392, 1396, 1400]) colgar(1503, y, 7, 'O', 'lampara')
  colgar(1503, 1394, 7, 'O', 'tapiz'); colgar(1503, 1398, 7, 'O', 'tapiz')
  hechos.push('templo: rombo ajedrezado de mármol blanco y negro alrededor del punto del pueblo, 4 braseros entre columnas, 2 antorchas, 3 lámparas y 4 tapices')
}

// ══ 8. Posada del Molino (Aldo): barra cerrada, chimenea, mesas; planta alta con salón y cuartos ════════════════════════
if (quiere('posada')) {
  vaciar('posada')
  for (let x = 1385; x <= 1389; x++) mesa(x, 1380, 7)        // barra (antes 1385-1388, abierta por x 1389)
  poner(1389, 1378, 7, 2520); poner(1389, 1379, 7, 2521)      // toneles: cierran la zona de Aldo
  poner(1385, 1378, 7, 2535); poner(1388, 1378, 7, 2525)      // horno y barrilito detrás de la barra
  poner(1394, 1378, 7, 1998)                                  // el hogar de leña de siempre (luz)
  for (const [x0, y] of [[1391, 1379], [1391, 1383]] as [number, number][]) {
    mesa(x0, y, 7); mesa(x0 + 1, y, 7)
    poner(x0, y - 1, 7, 2360); poner(x0 + 1, y - 1, 7, 2360); poner(x0, y + 1, 7, 2358); poner(x0 + 1, y + 1, 7, 2358)
  }
  poner(1385, 1382, 7, 2370); poner(1386, 1382, 7, 2371)
  poner(1394, 1385, 7, 8550)
  colgar(1387, 1377, 7, 'N', 'lampara'); colgar(1391, 1377, 7, 'N', 'lampara'); colgar(1390, 1377, 7, 'N', 'ciervo')
  colgar(1384, 1379, 7, 'O', 'lampara'); colgar(1384, 1383, 7, 'O', 'lampara'); colgar(1384, 1385, 7, 'O', 'cuadro')
  colgar(1392, 1377, 7, 'N', 'pizarra', 'Posada del Molino. Aldo vende pan, jamon y pociones pequenas. Di hogar para despertar aqui con la Piedra de Hogar.')
  vaciar('posada-salon')
  sueloId(1385, 1384, 6, BAJADA)
  mesa(1386, 1378, 6, 'bookcase'); mesa(1387, 1378, 6, 'bookcase')
  mesa(1387, 1381, 6); poner(1387, 1380, 6, 2360); poner(1387, 1382, 6, 2358); poner(1385, 1378, 6, 9162); poner(1388, 1382, 6, 8521)
  for (const [x, y] of [[1386, 1384], [1387, 1384], [1386, 1385], [1387, 1385]]) alfombra(x, y, 6, 'brown carpet')
  colgar(1388, 1377, 6, 'N', 'lampara'); colgar(1384, 1381, 6, 'O', 'lampara')
  vaciar('posada-cuartos')
  for (const x of [1391, 1394]) { poner(x, 1378, 6, 2487); poner(x, 1379, 6, 2488) }
  poner(1391, 1383, 6, 2487); poner(1391, 1384, 6, 2488)
  poner(1392, 1378, 6, 2427); poner(1393, 1378, 6, 9162); poner(1394, 1385, 6, 2427)
  for (const [x, y] of [[1392, 1381], [1393, 1381], [1392, 1382], [1393, 1382]]) alfombra(x, y, 6, 'brown carpet')
  colgar(1393, 1377, 6, 'N', 'lampara'); colgar(1389, 1380, 6, 'O', 'lampara'); colgar(1389, 1385, 6, 'O', 'cuadro')
  hechos.push('posada: barra cerrada con toneles, horno y barrilito detrás, hogar de leña, 2 mesas con 8 sillas, banco, 4 lámparas, trofeo, pizarra; arriba salón (estantería, mesa, alfombra) y 3 cuartos con armarios y arcón')
}

// ══ 9. Establo de Gaspar (al aire libre, junto al Arco de Poniente): paja, agua y heno; solo en casillas libres ════════
if (quiere('establo')) {
  // casillas de hierba de alrededor de Gaspar: se quitan las matas sueltas (no los árboles ni nada que bloquee)
  const despejar = (x: number, y: number) => {
    const t = T(x, y, 7)
    if (!t || t.houseId != null || t.items.some(i => !esSuelo(i.id) && !reg.borderItemIds.has(i.id) && (flags(i.id).unpass || esPared(i.id) || i.actionId || i.id === 2012 || i.id === 5484))) return t?.items.some(i => i.id === 5484) ?? false
    marcar(x, y, 7); t.items = t.items.filter(i => esSuelo(i.id) || reg.borderItemIds.has(i.id) || i.id === 5484 || RI.LOCKERS.has(i.id)); return true
  }
  // paja (pincel «straw mat») bajo Gaspar (1452,1406) y a su lado; agua, heno y leña alrededor
  for (let y = 1405; y <= 1407; y++) for (let x = 1450; x <= 1453; x++) if (despejar(x, y)) alfombra(x, y, 7, 'straw mat')
  for (const [x, y, id] of [[1449, 1405, 137], [1449, 1406, 8550], [1454, 1407, 2742], [1449, 1407, 2525]] as P[]) if (despejar(x, y)) poner(x, y, 7, id)
  hechos.push('establo: suelo de paja de 4 × 3 bajo y junto a Gaspar, cubo y barril de agua, barrilito y leña (sin mover a Gaspar ni tocar árboles)')
}

// ══ 10. Fuerte Brasa: posada de Hilde, herrería de Torvald y provisiones de Greta ══════════════════════════════════════
if (quiere('fuerte')) {
  vaciar('fb-posada')
  for (let x = 1483; x <= 1488; x++) mesa(x, 1217, 7)
  poner(1482, 1217, 7, 2525)                                  // barrilito: cierra la zona de Hilde
  poner(1482, 1215, 7, 2535); poner(1487, 1215, 7, 2520); poner(1488, 1215, 7, 2521)
  mesa(1483, 1219, 7); mesa(1484, 1219, 7)
  poner(1483, 1218, 7, 2360); poner(1484, 1218, 7, 2360); poner(1483, 1220, 7, 2358); poner(1484, 1220, 7, 2358)
  poner(1488, 1219, 7, 2518); poner(1488, 1220, 7, 2516); poner(1487, 1220, 7, 5484)       // jergones de paja
  colgar(1484, 1214, 7, 'N', 'lampara'); colgar(1487, 1214, 7, 'N', 'lampara'); colgar(1481, 1219, 7, 'O', 'lampara')
  colgar(1481, 1216, 7, 'O', 'lobo'); colgar(1486, 1214, 7, 'N', 'pizarra', 'Posada de Fuerte Brasa. Hilde da de comer y de beber. Di hogar para despertar aqui con la Piedra de Hogar.')
  vaciar('fb-herreria')
  for (const [x, y, id] of [[1482, 1236, 2110], [1483, 1236, 7843], [1482, 1235, 7842], [1486, 1236, 30304], [1486, 1235, 5852], [1486, 1233, 7818], [1486, 1232, 7819], [1482, 1232, 8550]] as P[]) poner(x, y, 7, id)
  colgar(1483, 1231, 7, 'N', 'lampara'); colgar(1481, 1234, 7, 'O', 'lampara'); colgar(1481, 1232, 7, 'O', 'armas')
  vaciar('fb-provisiones')
  for (const [x, y, id] of [[1504, 1236, 116], [1505, 1236, 8771], [1508, 1236, 8550], [1508, 1235, 2521], [1508, 1232, 9164], [1504, 1232, 2520], [1504, 1235, 2525], [1507, 1236, 9164]] as P[]) poner(x, y, 7, id)
  colgar(1505, 1231, 7, 'N', 'lampara'); colgar(1503, 1234, 7, 'O', 'lampara'); colgar(1507, 1231, 7, 'N', 'estante')
  hechos.push('Fuerte Brasa: posada con barra cerrada (tonel), horno y toneles, mesa con 4 sillas, jergones, 3 lámparas, trofeo y pizarra; herrería con fragua, yunque, fuelle, armero y moldes; provisiones con cajas y barriles; 2-3 lámparas por sala')
}

// ══ 11. Plaza del Faro: puestos de mercado con toldo apoyado (reglas M1-M5) y atril de encargos ═══════════════════════
// Tibia (Thais, Liberty Bay, Yalahar; solo estudio local): el toldo es suelo «marquee» en el piso de ARRIBA, desplazado
// una casilla al sureste respecto a lo que cubre (el piso de arriba se dibuja una casilla arriba-izquierda), y SIEMPRE
// con su borde (borders.xml): faldón en los lados y, en las esquinas de delante, los postes. Sin borde parece flotar.
// Debajo: mostrador de 3, género a los lados por detrás y el hueco del vendedor en medio.
const PUESTOS = [
  { x: 1505, toldo: 'striped marquee red white (horizontal)', borde: 215, poste: 5186, genero: [116, 2525] },
  { x: 1516, toldo: 'striped marquee blue yellow (horizontal)', borde: 217, poste: 5202, genero: [8550, 9164] },
  { x: 1521, toldo: 'marquee green (horizontal)', borde: 219, poste: 5227, genero: [2520, 8771] },
]
const Y_MOSTRADOR = 1417
const TOLDO_IDS = new Set<number>(), BORDES: Record<number, Record<string, number>> = {}
for (const m of leer(path.join(MAT, 'borders/borders.xml')).matchAll(/<border id="(\d+)"[^>]*>(.*?)<\/border>/gs)) {
  if (![215, 217, 219].includes(+m[1])) continue
  BORDES[+m[1]] = {}; for (const b of m[2].matchAll(/<borderitem edge="(\w+)"\s+item="(\d+)"/g)) { BORDES[+m[1]][b[1]] = +b[2]; TOLDO_IDS.add(+b[2]) }
}
for (const n of PUESTOS.map(p => p.toldo)) for (const it of (gb(n) as any).items ?? []) TOLDO_IDS.add(it.id ?? it)
for (const id of [5159, 5173, 5212, 5186, 5202, 5227]) TOLDO_IDS.add(id)
if (quiere('mercado')) {
  // quitar los puestos de Vigilia 2 (rehacer_vigilia.mts §6.3) y el tablón de encargos viejo (19236 en 1508,1416)
  for (let y = 1415; y <= 1420; y++) for (let x = 1503; x <= 1527; x++) {
    for (const z of [6, 7]) {
      const t = T(x, y, z); if (!t) continue
      sinCasa(x, y, z)
      const antes = t.items.length
      if (z === 6) t.items = t.items.filter(i => !TOLDO_IDS.has(i.id))
      else if (y >= 1416 && y <= 1418) t.items = t.items.filter(i => !(i.id === 19236 || i.id === 28268 || RI.MOSTRADORES.has(i.id) || [2523, 2471, 3605, 116, 2525, 8550, 9164, 2520, 8771].includes(i.id)))
      if (t.items.length !== antes) { marcar(x, y, z); suma('mercado quitados', antes - t.items.length) }
      if (z === 6 && !t.items.length) map.tiles.delete(k3(x, y, z))
    }
  }
  for (const p of PUESTOS) {
    for (let dx = 0; dx < 3; dx++) mesa(p.x + dx, Y_MOSTRADOR, 7)
    poner(p.x, Y_MOSTRADOR - 1, 7, p.genero[0]); poner(p.x + 2, Y_MOSTRADOR - 1, 7, p.genero[1])
    // toldo: cubre (x..x+2, y-1..y) → en z6 va en (x+1..x+3, y..y+1); anillo de borde alrededor (como rematar_tejados)
    const A = { x0: p.x + 1, y0: Y_MOSTRADOR, x1: p.x + 3, y1: Y_MOSTRADOR + 1 }
    for (let y = A.y0; y <= A.y1; y++) for (let x = A.x0; x <= A.x1; x++) { marcar(x, y, 6); mut.setTileItems(x, y, 6, [{ id: reg.pickRandomItem(gb(p.toldo)) }]) }
    const B = BORDES[p.borde]
    const pieza = (x: number, y: number, e: string) => { marcar(x, y, 6); const t = mut.getOrCreateTile(x, y, 6)!; if (!t.items.some(i => i.id === B[e])) t.items.push({ id: B[e] }) }
    for (let x = A.x0; x <= A.x1; x++) { pieza(x, A.y0 - 1, 's'); pieza(x, A.y1 + 1, 'n') }
    for (let y = A.y0; y <= A.y1; y++) { pieza(A.x0 - 1, y, 'e'); pieza(A.x1 + 1, y, 'w') }
    pieza(A.x0 - 1, A.y0 - 1, 'cse'); pieza(A.x1 + 1, A.y0 - 1, 'csw'); pieza(A.x0 - 1, A.y1 + 1, 'cne'); pieza(A.x1 + 1, A.y1 + 1, 'cnw')
    // postes (piezas «pole» del mismo toldo, como en Thais): en las dos esquinas de delante, bajando hasta el empedrado
    for (const x of [A.x0, A.x1]) { marcar(x, A.y1 + 1, 6); const t = T(x, A.y1 + 1, 6)!; if (!t.items.some(i => i.id === p.poste)) t.items.push({ id: p.poste }) }
  }
  // atril de encargos (escritorio con vela y pergaminos, 28268): distinto del tablón del mercado (23548, mercado.lua)
  poner(1510, 1417, 7, 28268)
  hechos.push('mercado: 3 puestos (mostrador de 3, género detrás, toldo de 3 × 2 con faldón y postes en el piso de arriba) y atril de encargos en 1510,1417 en lugar del segundo tablón')
}

// ══ 12. Letreros de negocio en la FACHADA (regla I20) ════════════════════════════════════════════════════════════════
// Tibia (≈ 150 letreros de tienda 5331-5386 medidos): nunca en la casilla del muro; van en la casilla de FUERA pegada
// al muro: la pieza «sur» (id par) al sur de un muro horizontal (20 de 23 con muro) y la «este» (impar) al este de un
// muro vertical (26 de 30). Se ven desde la calle y no bloquean. Fachadas que miran al norte o al oeste no admiten
// letrero colgado: ahí va un cartel de pie (2012) con texto junto a la puerta. Dentro solo quedan las pizarras de precios.
const LETREROS = new Set(Array.from({ length: 5386 - 5331 + 1 }, (_, i) => 5331 + i))
if (quiere('letreros')) {
  for (const t of map.tiles.values()) {
    if (t.z !== 7 || t.x < 1370 || t.x > 1610 || t.y < 1200 || t.y > 1430 || t.houseId != null) continue
    if (!t.items.some(i => LETREROS.has(i.id)) || !t.items.some(i => esPared(i.id))) continue
    marcar(t.x, t.y, 7); t.items = t.items.filter(i => !LETREROS.has(i.id)); suma('letreros quitados de muros')
  }
  const colgado: [number, number, number, string][] = [
    [1575, 1424, 5362, 'Maren (fachada sur, junto a la puerta)'], [1565, 1424, 5366, 'Taberna del Faro'], [1388, 1387, 5366, 'Posada del Molino'],
    [1528, 1418, 5372, 'Depósito (fachada sur)'], [1485, 1354, 5381, 'Talleres (fachada este)'], [1484, 1222, 5366, 'posada de Fuerte Brasa'],
    [1488, 1234, 5383, 'herrería de Fuerte Brasa (fachada este)'],
  ]
  for (const [x, y, id] of colgado) poner(x, y, 7, id)
  const dePie: [number, number, string][] = [
    [1526, 1405, 'Banco de Oren.'], [1526, 1412, 'Deposito de Vigilia. Taquillas aqui y en el sotano.'],
    [1452, 1404, 'Establo de Gaspar: monturas.'], [1507, 1230, 'Provisiones de Greta.'],
  ]
  for (const [x, y, texto] of dePie) poner(x, y, 7, 2012, { text: texto })
  hechos.push(`letreros: ${colgado.length} colgados por fuera (al sur o al este del muro) y ${dePie.length} carteles de pie (banco, depot, establo, provisiones); fuera los de los muros`)
}

// segunda pasada: el pincel alinea cada pieza con sus vecinas; repintar deja el mismo resultado en cada ejecución
for (const [x, y, z, n] of mesasPintadas) mut.paintTable(x, y, z, tb(n))
mut.commitBatch()
for (const [k, t] of map.tiles) if (!t.items.length && t.houseId == null && !t.zones?.length && !t.flags) map.tiles.delete(k)

// ── Comprobaciones antes de escribir ───────────────────────────────────────────────────────────────────────────────
let fallos = 0
const fallo = (m: string) => { console.error('FALLO: ' + m); fallos++ }
const casasDespues = reglas.validarCasas(ctxCasas)
if (casasDespues.resumen.errores > casasAntes.resumen.errores) fallo(`validarCasas: errores ${casasAntes.resumen.errores} → ${casasDespues.resumen.errores}`)
for (const k of tocadas) { const t = map.tiles.get(k); if (t?.houseId != null) fallo(`casilla de casa tocada: ${k}`) }
const V1 = vista()
const redDespues = reglas.redPublica(V1, TEMPLO)
const perdidas = [...redAntes].filter(k => !redDespues.has(k) && !tocadas.has(k))
if (perdidas.length) fallo(`${perdidas.length} casillas públicas fuera de los interiores dejaron de alcanzarse: ${perdidas.slice(0, 8).join(' ')}`)
const ri = RI.validarInteriores({ tiles: map.tiles, objetos: oraculo, interiores: DEFS.interiores, origenes: TEMPLO })
for (const p of ri.problemas) if (p.severidad === 'error') fallo(`${p.codigo}: ${p.mensaje}`)
// NPC, lockers, estaciones y hogares: alcanzables (red pública con escaleras)
const N8 = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]
const alcanzable = (x: number, y: number, z: number, d = 1) => { for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) if (redDespues.has(k3(x + dx, y + dy, z))) return true; return false }
const lockers = [...map.tiles.values()].filter(t => t.items.some(i => RI.LOCKERS.has(i.id)) && t.x >= 1520 && t.x <= 1545 && t.y >= 1400 && t.y <= 1425)
for (const t of lockers) if (!N8.slice(0, 4).some(([dx, dy]) => redDespues.has(k3(t.x + dx, t.y + dy, t.z)))) fallo(`locker inalcanzable ${t.x},${t.y},${t.z}`)
const objetivos: [string, P, number][] = [
  ['templo', [1512, 1397, 7], 0], ['hogar taberna', [1567, 1420, 7], 0], ['hogar posada', [1387, 1383, 7], 0], ['hogar fuerte', [1485, 1219, 7], 0],
  ['tablón mercado', [1504, 1417, 7], 1], ['atril de encargos', [1510, 1417, 7], 1], ['Oren', [1534, 1406, 7], 2], ['Brann', [1570, 1416, 7], 2], ['Maren', [1578, 1416, 7], 2], ['Aldo', [1386, 1379, 7], 2],
  ['Lys', [1512, 1389, 7], 2], ['Corvo', [1506, 1390, 7], 2], ['Gaspar', [1452, 1406, 7], 1], ['Hilde', [1485, 1216, 7], 2], ['Torvald', [1484, 1234, 7], 1], ['Greta', [1506, 1234, 7], 1],
  ['yunque', [1468, 1347, 7], 1], ['tajo', [1474, 1347, 7], 1], ['costura', [1480, 1347, 7], 1], ['alquimia', [1470, 1358, 7], 1], ['horno', [1480, 1358, 7], 1],
  ['planta alta taberna', [1562, 1420, 6], 0], ['planta alta posada', [1385, 1383, 6], 0], ['sótano del depot', [1533, 1417, 8], 0],
]
for (const [n, [x, y, z], d] of objetivos) if (!alcanzable(x, y, z, d)) fallo(`${n} (${x},${y},${z}) no se alcanza a ${d}`)
for (const [n, [x, y, z]] of objetivos.filter(o => /^(Oren|Brann|Maren|Aldo|Lys|Corvo|Gaspar|Hilde|Torvald|Greta)$/.test(o[0]))) {
  const t = T(x, y, z); if (t && t.items.some(i => flags(i.id).unpass && !esPuerta(i.id))) fallo(`NPC ${n} sobre un objeto que bloquea`)
}

const r2 = (n: number) => n.toFixed(2)
console.log(hechos.map(h => '· ' + h).join('\n'))
console.log(JSON.stringify(cifras))
for (const [id, s] of ri.salas) {
  const area = s.salas.reduce((a, x) => a + x.casillas.length, 0)
  const sum = (k: string) => s.medidas.reduce((a: number, m: any) => a + m[k], 0)
  console.log(`  ${id.padEnd(16)} ${String(area).padStart(3)} cas  obj/cas ${r2(sum('objetos') / area)}  bloq ${Math.round(100 * sum('bloqueadas') / area)}%  luz/100 ${r2(100 * sum('luces') / area)}  pared/10 ${r2(10 * sum('colgados') / Math.max(1, sum('murosVisibles')))}`)
}
for (const p of ri.problemas) if (p.severidad !== 'info') console.log(`  ${p.severidad} ${p.regla} ${p.codigo}: ${p.mensaje}`)
console.log(`casas: errores ${casasAntes.resumen.errores} → ${casasDespues.resumen.errores}, avisos ${casasAntes.resumen.avisos} → ${casasDespues.resumen.avisos}`)
console.log(`red pública: ${redAntes.size} → ${redDespues.size} casillas; lockers ${lockers.length}; interiores: ${ri.resumen.errores} errores, ${ri.resumen.avisos} avisos, ${ri.resumen.info} info`)
if (fallos) { console.error(`${fallos} fallos: NO se escribe nada`); process.exit(1) }

if (!map.rawDescriptions.some(d => d.includes('[INTERIORES]'))) map.rawDescriptions.push('[INTERIORES] interiores de negocios (decorar_interiores.mts)')
fs.mkdirSync(SALIDA, { recursive: true })
const base = path.basename(MAPA, '.otbm')
fs.writeFileSync(path.join(SALIDA, path.basename(MAPA)), await serializeOtbm(map))
for (const suf of ['house', 'zones', 'monster', 'npc']) {
  const f = path.join(path.dirname(MAPA), `${base}-${suf}.xml`)
  if (fs.existsSync(f)) fs.copyFileSync(f, path.join(SALIDA, path.basename(f)))
}
fs.copyFileSync(path.join(RAIZ, 'maps/vigilia/vigilia-interiores.json'), path.join(SALIDA, `${base}-interiores.json`))
console.log(`candidato: ${path.join(SALIDA, path.basename(MAPA))}`)
