// Fotos de las casas para la web (página «Casas»): una vista del edificio por fuera (con tejado) y la planta de cada
// piso de la casa (sin lo de arriba, con las casillas de la casa marcadas). Lee el mapa UNA vez y deja los JSON para
// fotos_casas.py, que pinta con render_region.py y escribe los .webp.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/fotos_casas.mts [--mapa RUTA.otbm] DIR_JSON id[,id…]
//   python3 -I ../scripts/fotos_casas.py DIR_JSON ../../../web/portada/tema/otmmo/casas
//
// Solo lectura del mapa. Por defecto maps/vigilia/vigilia.otbm (la fuente; lleva ya las casas de los pueblos).
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const protobuf = createRequire(new URL('../yatme/package.json', import.meta.url))('protobufjs')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')
const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const args = process.argv.slice(2)
const iMapa = args.indexOf('--mapa')
const MAPA = iMapa >= 0 ? path.resolve(args.splice(iMapa, 2)[1]) : path.join(RAIZ, 'maps/vigilia/vigilia.otbm')
const [dir, lista] = args
const ids = lista.split(',').map(Number)
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipo = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipo.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const ap = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
fs.mkdirSync(dir, { recursive: true })

const cajas = new Map<number, { x0: number; y0: number; x1: number; y1: number; zs: Set<number> }>()
for (const t of map.tiles.values()) {
  const h = (t as any).houseId
  if (!h || !ids.includes(h)) continue
  const c = cajas.get(h) ?? { x0: 1e9, y0: 1e9, x1: -1, y1: -1, zs: new Set<number>() }
  c.x0 = Math.min(c.x0, t.x); c.y0 = Math.min(c.y0, t.y); c.x1 = Math.max(c.x1, t.x); c.y1 = Math.max(c.y1, t.y); c.zs.add(t.z)
  cajas.set(h, c)
}
function volcar(nombre: string, x0: number, y0: number, x1: number, y1: number, pisos: number[], casa: number) {
  const tiles: any[] = [], usados = new Set<number>()
  for (let z of pisos) for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const t = map.tiles.get(`${x},${y},${z}`); if (!t) continue
    const ids = t.items.map((i: any) => i.id); ids.forEach((i: number) => usados.add(i))
    tiles.push([x, y, ids, z, (t as any).houseId === casa ? 1 : 0])
  }
  const aps: Record<number, any> = {}
  for (const id of usados) {
    const o = ap.get(id); if (!o) continue
    const si = o.frameGroup?.[0]?.spriteInfo ?? {}, f = o.flags ?? {}
    aps[id] = { spr: si.spriteId ?? [], pw: si.patternWidth ?? 1, ph: si.patternHeight ?? 1, pd: si.patternDepth ?? 1, layers: si.layers ?? 1,
      sx: f.shift?.x ?? 0, sy: f.shift?.y ?? 0, elev: f.height?.elevation ?? 0, top: !!f.top, bottom: !!f.bottom, clip: !!f.clip, bank: !!f.bank }
  }
  fs.writeFileSync(path.join(dir, `${nombre}.json`), JSON.stringify({ rect: [x0, y0, x1, y1], z: pisos[0], tiles, aps }))
}
for (const id of ids) {
  const c = cajas.get(id)
  if (!c) { console.log(`casa ${id}: sin casillas en el mapa`); continue }
  const zs = [...c.zs].sort((a, b) => b - a), zBase = zs[0], zTop = zs[zs.length - 1]
  // por fuera: del piso de la casa hasta dos por encima de su piso más alto (tejado); los de arriba se dibujan
  // 32 px más arriba y a la izquierda, así que la caja se alarga hacia arriba y a la izquierda lo que suben
  const subir = zBase - (zTop - 2)
  const pisos = Array.from({ length: subir + 1 }, (_, i) => zBase - i).filter(z => z >= 0)
  volcar(`${id}-fachada`, c.x0 - 3 - subir, c.y0 - 3 - subir, c.x1 + 3, c.y1 + 3, pisos, id)
  for (const z of zs) volcar(`${id}-planta-${z}`, c.x0 - 2, c.y0 - 2, c.x1 + 2, c.y1 + 2, [z], id)
  console.log(`casa ${id}: ${c.x0},${c.y0}-${c.x1},${c.y1} pisos ${zs.join('/')}`)
}
