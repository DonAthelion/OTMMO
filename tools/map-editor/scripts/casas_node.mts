// Carga para Node de las reglas de viviendas (yatme/src/lib/casas/reglasCasas.ts): oráculo de objetos con los
// mismos datos que usa el servidor (appearances del cliente 15.25, server/xml/items.xml, walls.xml y grounds.xml)
// y contexto (mapa + houses.xml + metadatos ampliados). Lo usan validar_casas.mts y los constructores de mapa.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
if (!(globalThis as any).DOMParser) (globalThis as any).DOMParser = new JSDOM('').window.DOMParser
const protobuf = requireYatme('protobufjs')

const R = await import('../yatme/src/lib/casas/reglasCasas.ts')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')
const { parseHousesXml } = await import('../yatme/src/lib/sidecars.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')

export const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
export const reglas = R
const leer = (p: string) => fs.readFileSync(p, 'utf8')

let cache: any = null
/** Oráculo de objetos (se calcula una vez por proceso). `registro` permite reutilizar el BrushRegistry del script. */
export function oraculoNode(registro?: any, objetosApp?: Map<number, any>) {
  if (cache && !registro && !objetosApp) return cache
  let objetos = objetosApp
  if (!objetos) {
    const things = path.join(RAIZ, 'client/otclient/data/things/1525')
    const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
    const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
    objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
  }
  let reg = registro
  if (!reg) {
    const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
    const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
    const nextId = { value: 1 }
    const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
    const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
    reg = new BrushRegistry(grounds, borders, walls, [], [], [])
  }
  const items = R.parsearItemsXml(leer(path.join(RAIZ, 'server/xml/items.xml')))
  const o = R.crearOraculo({ flags: id => objetos!.get(id)?.flags, items, paredes: reg, suelos: reg })
  if (!registro && !objetosApp) cache = o
  return o
}

/** Rutas de los acompañantes de un mapa: vigilia.otbm → vigilia-house.xml y vigilia-casas.json. */
export function rutasDe(mapa: string, houseFile?: string) {
  const dir = path.dirname(mapa), base = path.basename(mapa, '.otbm')
  return {
    casas: path.join(dir, houseFile || `${base}-house.xml`),
    meta: path.join(dir, `${base}-casas.json`),
  }
}

export function cargarContexto(mapa: string, opciones: { casas?: string; meta?: string } = {}) {
  const map = parseOtbm(new Uint8Array(fs.readFileSync(mapa)))
  const rutas = rutasDe(mapa, map.houseFile)
  const rutaCasas = opciones.casas ?? rutas.casas
  const rutaMeta = opciones.meta ?? rutas.meta
  const casas = fs.existsSync(rutaCasas) ? parseHousesXml(leer(rutaCasas)) : []
  const meta = fs.existsSync(rutaMeta) ? JSON.parse(leer(rutaMeta)) : null
  const ctx = { tiles: map.tiles, casas, pueblos: map.towns, objetos: oraculoNode(), meta }
  return { map, ctx, rutaCasas, rutaMeta: fs.existsSync(rutaMeta) ? rutaMeta : null }
}
