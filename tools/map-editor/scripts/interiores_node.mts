// Carga para Node de las reglas de interiores (yatme/src/lib/interiores/reglasInteriores.ts): oráculo con los mismos
// datos que el servidor (appearances del cliente 15.25, server/xml/items.xml, walls.xml) + definiciones de
// <mapa>-interiores.json. Lo usan validar_interiores.mts y decorar_interiores.mts.
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
import { oraculoNode, RAIZ } from './casas_node.mts'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const protobuf = requireYatme('protobufjs')
export const RI = await import('../yatme/src/lib/interiores/reglasInteriores.ts')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')

let objetosCache: Map<number, any> | null = null
export function objetosApp(): Map<number, any> {
  if (objetosCache) return objetosCache
  const things = path.join(RAIZ, 'client/otclient/data/things/1525')
  const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
  const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
  objetosCache = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
  return objetosCache
}
/** Ids de alfombra: los de items.xml cuyo nombre es alfombra, estera, piel o alfombrilla. */
export function alfombras(): Set<number> {
  const s = new Set<number>()
  const xml = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8')
  for (const m of xml.matchAll(/<item\s+(?:id="(\d+)"|fromid="(\d+)"\s+toid="(\d+)")[^>]*?name="([^"]*)"/g)) {
    if (!/\b(carpet|rug|straw mat|bear fur|polar bear fur|badger fur)\b/i.test(m[4])) continue
    if (m[1]) s.add(+m[1]); else for (let i = +m[2]; i <= +m[3]; i++) s.add(i)
  }
  return s
}
export function oraculoInterioresNode(registro?: any) {
  const ob = objetosApp()
  return RI.crearOraculoInteriores(oraculoNode(registro, ob), (id: number) => ob.get(id)?.flags, alfombras())
}
export function rutaInteriores(mapa: string) {
  return path.join(path.dirname(mapa), path.basename(mapa, '.otbm') + '-interiores.json')
}
export function cargarInteriores(mapa: string, defs?: string) {
  const map = parseOtbm(new Uint8Array(fs.readFileSync(mapa)))
  const ruta = defs ?? rutaInteriores(mapa)
  const fallback = path.join(RAIZ, 'maps/vigilia/vigilia-interiores.json')
  const archivo = JSON.parse(fs.readFileSync(fs.existsSync(ruta) ? ruta : fallback, 'utf8'))
  const origenes = map.towns.map((t: any) => ({ x: t.templeX ?? t.temple?.x, y: t.templeY ?? t.temple?.y, z: t.templeZ ?? t.temple?.z }))
  // llegadas de barco (islas que no se alcanzan a pie desde ningún templo, p. ej. la Isla de la Raíz Antigua): también son red pública
  for (const o of archivo.origenes_extra ?? []) origenes.push({ x: o.x, y: o.y, z: o.z })
  return { map, ctx: { tiles: map.tiles, objetos: oraculoInterioresNode(), interiores: archivo.interiores, origenes } }
}
export { RAIZ }
