// Esquinas y tejados de los EDIFICIOS QUE NO SON CASAS (templo, depot y banco, Talleres, taberna, tiendas, almacén,
// posada y casas de la Aldea, molino, torres, Fuerte Brasa…): la misma corrección que arreglar_esquinas_casas.mts y
// rematar_tejados_casas.mts hicieron con las 55 casas (Reglas 8 y 14 de vault OT-MMO/mapas/reglas-casas.md; regla I19
// de reglas-interiores.md). Los constructores pintaban el suelo del interior en todo el rectángulo (muros incluidos) y
// el tejado sobre todo el rectángulo sin bordes:
//   - esquinas NE y SO (el muro es un poste y deja ver su casilla): a nivel de calle, el suelo de fuera; en plantas
//     altas, sin suelo (queda el poste), como en Tibia;
//   - tejado: suelo de tejado en [x0+1..x1] × [y0+1..y1] y en el anillo solo las piezas de borde del pincel
//     (borders.xml «outer to=none»), para que con el piso de arriba dibujado una casilla arriba-izquierda tape el edificio.
// Genérico (sin lista de edificios): cualquier poste de esquina con suelo distinto al de fuera, y cualquier mancha
// rectangular de tejado cuyo anillo aún no tenga bordes. No toca casillas con houseId ni nada bajo tierra (z > 7).
// Idempotente.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/rematar_edificios.mts --salida CARPETA [--mapa RUTA.otbm]
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
import { cargarContexto, reglas, RAIZ } from './casas_node.mts'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const protobuf = requireYatme('protobufjs')
const { serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
if (!SALIDA) { console.error('falta --salida CARPETA'); process.exit(2) }
if (SALIDA.includes(`${path.sep}server${path.sep}`) || SALIDA === path.dirname(MAPA)) { console.error('--salida no puede ser server/ ni la carpeta del mapa'); process.exit(2) }

const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const reg = new BrushRegistry(parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId), borders, parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId))

// pincel de tejado de cada id y su borde exterior (igual que rematar_tejados_casas.mts)
const bordes = new Map<string, Record<string, number>>()
for (const m of leer(path.join(MAT, 'borders/borders.xml')).matchAll(/<border id="(\d+)"[^>]*>(.*?)<\/border>/gs)) {
  const e: Record<string, number> = {}
  for (const b of m[2].matchAll(/<borderitem edge="(\w+)"\s+item="(\d+)"/g)) e[b[1]] = +b[2]
  bordes.set(m[1], e)
}
const brochaDeId = new Map<number, { nombre: string; borde?: Record<string, number> }>()
const piezasBorde = new Set<number>()
for (const m of leer(path.join(MAT, 'brushs/grounds.xml')).matchAll(/<brush name="([^"]*roof[^"]*)" type="ground"[^>]*>(.*?)<\/brush>/gs)) {
  const bid = /<border align="outer" to="none" id="(\d+)"/.exec(m[2])?.[1] ?? /<border align="outer" id="(\d+)"/.exec(m[2])?.[1]
  const borde = bid ? bordes.get(bid) : undefined
  for (const it of m[2].matchAll(/<item id="(\d+)"/g)) brochaDeId.set(+it[1], { nombre: m[1], borde })
  for (const v of Object.values(borde ?? {})) piezasBorde.add(v)
}

const { map, ctx } = cargarContexto(MAPA)
const antes = reglas.validarCasas(ctx)
const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
const esSuelo = (id: number) => !!flags(id).bank && !reg.borderItemIds.has(id)
const esMuro = (x: number, y: number, z: number) => !!T(x, y, z)?.items.some(i => reg.isWallItem(i.id))
const sueloDe = (x: number, y: number, z: number) => T(x, y, z)?.items.find(i => esSuelo(i.id))?.id
const cifras = { esquinas_suelo_fuera: 0, esquinas_sin_suelo: 0, tejados: 0, suelos_tejado_quitados: 0, bordes_puestos: 0, tejados_saltados: 0 }
const notas: string[] = []

// ── 1. Esquinas NE / SO ─────────────────────────────────────────────────────────────────────────────────────────────
export function esquinasConSueloFuera(): { x: number; y: number; z: number; fuera: number | null }[] {
  const out: { x: number; y: number; z: number; fuera: number | null }[] = []
  for (const t of map.tiles.values()) {
    if (t.z > 7 || t.houseId != null) continue
    if (!t.items.some(i => reg.isWallItem(i.id) && !reg.isDoorItem(i.id))) continue
    const s = t.items.find(i => esSuelo(i.id))?.id
    if (!s) continue
    const { x, y, z } = t
    const ne = esMuro(x - 1, y, z) && esMuro(x, y + 1, z) && !esMuro(x + 1, y, z) && !esMuro(x, y - 1, z)
    const so = esMuro(x, y - 1, z) && esMuro(x + 1, y, z) && !esMuro(x - 1, y, z) && !esMuro(x, y + 1, z)
    if (!ne && !so) continue
    const lados = ne ? [[1, 0], [0, -1]] : [[-1, 0], [0, 1]]
    const fuera = lados.map(([dx, dy]) => sueloDe(x + dx, y + dy, z)).filter((id): id is number => !!id && !brochaDeId.has(id))
    if (fuera.includes(s)) continue
    const id = fuera.length ? fuera.sort((a, b) => fuera.filter(v => v === b).length - fuera.filter(v => v === a).length)[0] : null
    // a nivel de calle sin vecina con suelo (p. ej. borde de un acantilado) no se toca: solo las plantas altas pierden el suelo
    if (id == null && !T(x, y, z + 1)) continue
    out.push({ x, y, z, fuera: id })
  }
  return out
}
for (const e of esquinasConSueloFuera()) {
  const t = T(e.x, e.y, e.z)!
  const resto = t.items.filter(i => !esSuelo(i.id))
  if (e.fuera != null) { t.items = [{ id: e.fuera }, ...resto]; cifras.esquinas_suelo_fuera++ }
  else { t.items = resto; cifras.esquinas_sin_suelo++ }
}

// ── 2. Tejados ──────────────────────────────────────────────────────────────────────────────────────────────────────
const tejadoDe = (x: number, y: number, z: number) => { for (const i of T(x, y, z)?.items ?? []) { const b = brochaDeId.get(i.id); if (b) return { id: i.id, ...b } } return undefined }
const casaDebajo = (x: number, y: number, z: number) => { for (let k = 1; k <= 3; k++) for (const [dx, dy] of [[0, 0], [-1, -1]]) if (T(x + dx, y + dy, z + k)?.houseId != null) return true; return false }
const hechos = new Set<string>()
for (const t0 of [...map.tiles.values()]) {
  if (t0.z > 6 || !tejadoDe(t0.x, t0.y, t0.z)) continue
  const zr = t0.z, k0 = `${t0.x},${t0.y},${zr}`
  if (hechos.has(k0)) continue
  const mancha: [number, number][] = []; const vis = new Set([k0]); const cola: [number, number][] = [[t0.x, t0.y]]
  while (cola.length) {
    const [x, y] = cola.pop()!; mancha.push([x, y])
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const k = `${x + dx},${y + dy},${zr}`
      if (!vis.has(k) && tejadoDe(x + dx, y + dy, zr)) { vis.add(k); cola.push([x + dx, y + dy]) }
    }
  }
  for (const k of vis) hechos.add(k)
  const x0 = Math.min(...mancha.map(p => p[0])), x1 = Math.max(...mancha.map(p => p[0]))
  const y0 = Math.min(...mancha.map(p => p[1])), y1 = Math.max(...mancha.map(p => p[1]))
  if (mancha.length !== (x1 - x0 + 1) * (y1 - y0 + 1) || x1 - x0 < 2 || y1 - y0 < 2) { cifras.tejados_saltados++; continue }
  if (mancha.some(([x, y]) => casaDebajo(x, y, zr))) continue             // tejados de casas: ya los hizo rematar_tejados_casas
  // ya rematado: el anillo de fuera tiene piezas de borde de tejado
  const anilloFuera: [number, number][] = []
  for (let x = x0 - 1; x <= x1 + 1; x++) { anilloFuera.push([x, y0 - 1]); anilloFuera.push([x, y1 + 1]) }
  for (let y = y0; y <= y1; y++) { anilloFuera.push([x0 - 1, y]); anilloFuera.push([x1 + 1, y]) }
  if (anilloFuera.some(([x, y]) => T(x, y, zr)?.items.some(i => piezasBorde.has(i.id)))) continue
  const anillo: [number, number][] = []
  for (let x = x0; x <= x1 + 1; x++) { anillo.push([x, y0]); anillo.push([x, y1 + 1]) }
  for (let y = y0 + 1; y <= y1; y++) { anillo.push([x0, y]); anillo.push([x1 + 1, y]) }
  const ocupada = anillo.find(([x, y]) => { const t = T(x, y, zr); if (!t) return false; const propio = x === x0 || y === y0; return t.items.some(i => !piezasBorde.has(i.id) && !(propio && brochaDeId.has(i.id))) })
  if (ocupada) { notas.push(`tejado ${x0}-${x1} × ${y0}-${y1} z${zr}: el anillo choca con algo en ${ocupada[0]},${ocupada[1]}, se deja`); cifras.tejados_saltados++; continue }
  cifras.tejados++
  const piezaAl = (x: number, y: number) => tejadoDe(x, y, zr)
  const enRecinto = (x: number, y: number) => x >= x0 + 1 && x <= x1 && y >= y0 + 1 && y <= y1
  for (const [x, y] of anillo.filter(([x, y]) => (x === x0 || y === y0) && x <= x1 && y <= y1)) { const t = T(x, y, zr)!; t.items = t.items.filter(i => !brochaDeId.has(i.id)); cifras.suelos_tejado_quitados++ }
  const LADOS: [number, number, string][] = [[0, 1, 's'], [1, 0, 'e'], [0, -1, 'n'], [-1, 0, 'w']]
  const ESQ: [number, number, string][] = [[1, 1, 'cse'], [-1, 1, 'csw'], [1, -1, 'cne'], [-1, -1, 'cnw']]
  for (const [x, y] of anillo) {
    const piezas: number[] = []
    const lados = LADOS.filter(([dx, dy]) => enRecinto(x + dx, y + dy))
    for (const [dx, dy, e] of lados) { const b = piezaAl(x + dx, y + dy)?.borde?.[e]; if (b) piezas.push(b) }
    if (!lados.length) for (const [dx, dy, e] of ESQ) if (enRecinto(x + dx, y + dy)) { const b = piezaAl(x + dx, y + dy)?.borde?.[e]; if (b) piezas.push(b) }
    let t = T(x, y, zr)
    const ya = t?.items.filter(i => !piezasBorde.has(i.id)) ?? []
    if (!piezas.length) { if (t && !t.items.length) map.tiles.delete(`${x},${y},${zr}`); continue }
    if (!t) { t = { x, y, z: zr, items: [], flags: 0 } as any; map.tiles.set(`${x},${y},${zr}`, t!) }
    t!.items = [...ya, ...[...new Set(piezas)].map(id => ({ id }))]
    cifras.bordes_puestos += new Set(piezas).size
  }
}
for (const [k, t] of map.tiles) if (!t.items.length && t.houseId == null && !t.zones?.length && !t.flags) map.tiles.delete(k)

const despues = reglas.validarCasas(ctx)
if (notas.length) console.log(notas.join('\n'))
console.log(JSON.stringify(cifras))
console.log(`casas: errores ${antes.resumen.errores} → ${despues.resumen.errores} · avisos ${antes.resumen.avisos} → ${despues.resumen.avisos}`)
if (despues.resumen.errores > antes.resumen.errores) { console.error('validarCasas empeora: NO se escribe'); process.exit(1) }
fs.mkdirSync(SALIDA, { recursive: true })
const base = path.basename(MAPA, '.otbm')
fs.writeFileSync(path.join(SALIDA, path.basename(MAPA)), await serializeOtbm(map))
for (const suf of ['house', 'zones', 'monster', 'npc', 'interiores']) {
  const f = path.join(path.dirname(MAPA), `${base}-${suf}.${suf === 'interiores' ? 'json' : 'xml'}`)
  if (fs.existsSync(f)) fs.copyFileSync(f, path.join(SALIDA, path.basename(f)))
}
console.log(`candidato: ${path.join(SALIDA, path.basename(MAPA))}`)
