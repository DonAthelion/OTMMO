// Remate de los tejados de las casas como en Tibia (Reglas 8 y 14 de vault OT-MMO/mapas/reglas-casas.md).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/rematar_tejados_casas.mts --salida CARPETA [--mapa RUTA.otbm]
//
// Nuestros constructores ponían el tejado (piso z-1) sobre TODO el rectángulo del edificio y sin bordes. Como el piso
// de arriba se dibuja desplazado una casilla hacia arriba-izquierda, desde fuera asomaban sin tejado la pared este y
// la sur. En el mapa real de Tibia (estudio local: casas de Thais) el tejado es así:
//   - suelo de tejado en [x0+1 .. x1] × [y0+1 .. y1] (sin la fila norte ni la columna oeste del edificio);
//   - en el anillo de alrededor (fila y0, columna x0, fila y1+1, columna x1+1) solo las piezas de borde del pincel
//     (borders.xml «outer to=none»): fila norte borde «s», columna oeste «e», fila sur «n», columna este «w» y las
//     esquinas «cse/csw/cne/cnw».
// Este script hace eso con los tejados de las casas (houseId de vigilia-house.xml), solo con tejados de pincel
// «… roof» y solo en casillas del anillo vacías o que ya eran de ese tejado. Escribe la COPIA en --salida.
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
import { cargarContexto, reglas, RAIZ } from './casas_node.mts'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const protobuf = requireYatme('protobufjs')
const { serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
if (!SALIDA) { console.error('falta --salida CARPETA'); process.exit(2) }
if (SALIDA.includes(`${path.sep}server${path.sep}`) || SALIDA === path.dirname(MAPA)) { console.error('--salida no puede ser server/ ni la carpeta del mapa'); process.exit(2) }
const soloCasas = arg('--casa')?.split(',').map(Number)

const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}

// pincel de tejado de cada id y su borde exterior (borders.xml / grounds.xml, leídos con expresiones regulares)
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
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
const mut = new MapMutator(map, appearances)
mut.beginBatch('Remate de tejados')
const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
const tejadoDe = (x: number, y: number, z: number) => { for (const i of T(x, y, z)?.items ?? []) { const b = brochaDeId.get(i.id); if (b) return { id: i.id, ...b } } return undefined }
const cifras = { tejados: 0, suelos_quitados: 0, bordes_puestos: 0, casillas_nuevas: 0, saltados: 0 }
const notas: string[] = []

// un tejado por edificio: la mancha 8-conexa de suelo de tejado justo encima de la planta más alta de la casa
const hechos = new Set<string>()
for (const c of antes.casas.values()) {
  if (soloCasas && !soloCasas.includes(c.id)) continue
  const zTop = c.plantas[c.plantas.length - 1], zr = zTop - 1
  const semilla = c.casillas.find(t => t.z === zTop && tejadoDe(t.x, t.y, zr))
  if (!semilla) { notas.push(`casa ${c.id}: sin tejado encima, se deja`); cifras.saltados++; continue }
  const k0 = `${semilla.x},${semilla.y},${zr}`
  if (hechos.has(k0)) continue
  const mancha: [number, number][] = []; const vis = new Set([k0]); const cola: [number, number][] = [[semilla.x, semilla.y]]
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
  if (mancha.length !== (x1 - x0 + 1) * (y1 - y0 + 1)) { notas.push(`casa ${c.id}: el tejado no es un rectángulo, se deja`); cifras.saltados++; continue }
  // anillo libre: casillas que no existen o no tienen suelo (o que son el propio tejado: fila norte y columna oeste)
  const anillo: [number, number][] = []
  for (let x = x0; x <= x1 + 1; x++) { anillo.push([x, y0]); anillo.push([x, y1 + 1]) }
  for (let y = y0 + 1; y <= y1; y++) { anillo.push([x0, y]); anillo.push([x1 + 1, y]) }
  const ocupada = anillo.find(([x, y]) => {
    const t = T(x, y, zr); if (!t) return false
    const propio = x === x0 || y === y0
    return t.items.some(i => !piezasBorde.has(i.id) && !(propio && brochaDeId.has(i.id)))
  })
  if (ocupada) { notas.push(`casa ${c.id}: el anillo del tejado choca con algo en ${ocupada[0]},${ocupada[1]},${zr}, se deja`); cifras.saltados++; continue }
  cifras.tejados++
  // 1) fila norte y columna oeste: fuera el suelo de tejado (pasan a ser borde)
  const quitar = anillo.filter(([x, y]) => (x === x0 || y === y0) && x <= x1 && y <= y1)
  // guardar de qué pincel era cada casilla del borde antes de tocar nada
  const piezaAl = (x: number, y: number) => tejadoDe(x, y, zr)
  const enRecinto = (x: number, y: number) => x >= x0 + 1 && x <= x1 && y >= y0 + 1 && y <= y1
  for (const [x, y] of quitar) { const t = T(x, y, zr)!; t.items = t.items.filter(i => !brochaDeId.has(i.id)); cifras.suelos_quitados++ }
  // 2) piezas de borde en todo el anillo según el tejado vecino (lados antes que esquinas)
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
    if (!t) { t = mut.getOrCreateTile(x, y, zr)!; cifras.casillas_nuevas++ }
    t.items = [...ya, ...[...new Set(piezas)].map(id => ({ id }))]
    cifras.bordes_puestos += new Set(piezas).size
  }
}
mut.commitBatch()
// casillas que se quedaron vacías
for (const [k, t] of map.tiles) if (!t.items.length && t.houseId == null && !t.zones?.length && !t.flags) map.tiles.delete(k)

const despues = reglas.validarCasas(ctx)
console.log(notas.join('\n'))
console.log(JSON.stringify(cifras))
console.log(`errores ${antes.resumen.errores} → ${despues.resumen.errores} · avisos ${antes.resumen.avisos} → ${despues.resumen.avisos}`)
const nuevos = despues.problemas.filter(p => !antes.problemas.some(a => a.codigo === p.codigo && a.casa === p.casa))
if (nuevos.length) console.log('problemas NUEVOS:\n  ' + nuevos.map(p => `${p.codigo} ${p.mensaje} ${p.posiciones.slice(0, 3).map(q => `${q.x},${q.y},${q.z}`).join(' ')}`).join('\n  '))
fs.mkdirSync(SALIDA, { recursive: true })
const base = path.basename(MAPA, '.otbm')
fs.writeFileSync(path.join(SALIDA, path.basename(MAPA)), await serializeOtbm(map))
for (const suf of ['house', 'zones', 'monster', 'npc']) {
  const f = path.join(path.dirname(MAPA), `${base}-${suf}.xml`)
  if (fs.existsSync(f)) fs.copyFileSync(f, path.join(SALIDA, path.basename(f)))
}
console.log(`candidato: ${path.join(SALIDA, path.basename(MAPA))}`)
