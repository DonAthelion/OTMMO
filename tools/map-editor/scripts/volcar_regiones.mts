// Como volcar_region.mts, pero lee el mapa UNA vez y vuelca varias regiones (cada una a su JSON para render_region.py).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/volcar_regiones.mts MAPA.otbm DIR nombre:x0,y0,x1,y1[,z[;z2]] …
//
// Escribe DIR/<nombre>.json. Solo lectura del mapa.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const protobuf = createRequire(new URL('../yatme/package.json', import.meta.url))('protobufjs')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')
const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const [ruta, dir, ...defs] = process.argv.slice(2)
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipo = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipo.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const ap = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const map = parseOtbm(new Uint8Array(fs.readFileSync(ruta)))
fs.mkdirSync(dir, { recursive: true })
for (const def of defs) {
  const [nombre, r] = def.split(':')
  const v = r.split(',')
  const [x0, y0, x1, y1] = v.slice(0, 4).map(Number), pisos = String(v[4] ?? 7).split(';').map(Number), z = pisos[0]
  const tiles: any[] = [], usados = new Set<number>()
  for (const t of map.tiles.values()) {
    if (!pisos.includes(t.z) || t.x < x0 || t.x > x1 || t.y < y0 || t.y > y1) continue
    const ids = t.items.map((i: any) => i.id); ids.forEach((i: number) => usados.add(i)); tiles.push([t.x, t.y, ids, t.z, t.houseId ?? 0])
  }
  const aps: Record<number, any> = {}
  for (const id of usados) {
    const o = ap.get(id); if (!o) continue
    const si = o.frameGroup?.[0]?.spriteInfo ?? {}, f = o.flags ?? {}
    aps[id] = { spr: si.spriteId ?? [], pw: si.patternWidth ?? 1, ph: si.patternHeight ?? 1, pd: si.patternDepth ?? 1, layers: si.layers ?? 1,
      sx: f.shift?.x ?? 0, sy: f.shift?.y ?? 0, elev: f.height?.elevation ?? 0, top: !!f.top, bottom: !!f.bottom, clip: !!f.clip, bank: !!f.bank }
  }
  fs.writeFileSync(path.join(dir, `${nombre}.json`), JSON.stringify({ rect: [x0, y0, x1, y1], z, tiles, aps }))
  console.log(nombre, tiles.length)
}
