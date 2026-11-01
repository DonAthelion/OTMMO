// Prueba el kit SIN mapa: genera cada plantilla en cada estilo con varias semillas y la valida (validarPlan) contra
// las appearances del cliente VALDREN y las brochas de YATME. Con --muestrario SALIDA.otbm además pinta una muestra
// (estilos edron, thais, venore + coliseo) en un mapa vacío con lib_plantilla, para una sola captura de revisión.
//
//   cd tools/map-editor/yatme && npx tsx ../kit/probar_kit.mts [--semillas 5] [--muestrario ../data/kit/muestrario.otbm]
import { ESTILOS, PLANTILLAS, EXTERIORES, rng, validarPlan, type Plan } from './kit.mts'
import * as L from '../scripts/lib_plantilla.mts'
import fs from 'node:fs'

const arg = (n: string) => { const i = process.argv.indexOf(n); return i > 0 ? process.argv[i + 1] : undefined }
const NS = Number(arg('--semillas') ?? 5)
const nombres = new Map<number, string>()
for (const m of fs.readFileSync(`${L.RAIZ}/server/xml/items.xml`, 'utf8').matchAll(/<item id="(\d+)"[^>]*name="([^"]*)"/g)) nombres.set(+m[1], m[2])
const existeId = (id: number) => L.objetos.has(id)
const existeBrocha = (n: string, tipo: string) => {
  try { if (tipo === 'alfombra') { if (!L.reg.getCarpetBrushByName(n)) throw 0 } else if (tipo === 'muro' || tipo === 'puerta' || tipo === 'ventana') L.wb(n); else if (tipo === 'doodad') L.db(n); else if (tipo === 'mesa') L.reg.getTableBrushByName?.(n) ?? (() => { throw 0 })(); else { try { L.gb(n) } catch { L.db(n) } } return true } catch { return false }
}
const todas = { ...PLANTILLAS, ...EXTERIORES }
let errores = 0
// Brochas de muro que de verdad pintan: una caja 4×4 en un mapa vacío y se cuentan las piezas (hay brochas de RME
// incompletas que no ponen nada, p. ej. sin piezas de esquina)
const pruebaMuros = await L.plantilla({ nombre: 'prueba-muros', lado: 400, semilla: 1, descripcion: 'prueba' })
const muertas: string[] = []
{
  const brochas = [...new Set(Object.values(ESTILOS).flatMap(e => [e.muro, e.muro_noble, e.muro_interior]))]
  brochas.forEach((b, i) => {
    const ox = 2 + (i % 20) * 8, oy = 2 + Math.floor(i / 20) * 8
    for (let y = oy; y < oy + 5; y++) for (let x = ox; x < ox + 5; x++) pruebaMuros.suelo(x, y, 7, 'gray stone tiles')
    let n = 0
    for (let k = 0; k < 5; k++) for (const [x, y] of [[ox + k, oy], [ox + k, oy + 4], [ox, oy + k], [ox + 4, oy + k]]) pruebaMuros.mut.paintWall(x, y, 7, L.wb(b))
    for (let y = oy; y < oy + 5; y++) for (let x = ox; x < ox + 5; x++) n += (pruebaMuros.T(x, y, 7)?.items ?? []).filter((it: any) => L.reg.isWallItem(it.id)).length
    if (n < 16) muertas.push(`${b} (${n} piezas de 16)`)
  })
}
if (muertas.length) { errores += muertas.length; console.log('  ERROR brochas de muro que no pintan bien:', muertas.join('; ')) }
const avisos: Record<string, number> = {}; const fallos = new Map<string, string>()
for (const [nt, f] of Object.entries(todas)) for (const e of Object.values(ESTILOS)) for (let s = 1; s <= NS; s++) {
  const opciones = nt === 'taller' ? { oficio: ['herreria', 'alquimia', 'carpinteria', 'sastreria', 'cocina'][s % 5] } : {}
  let pl: Plan
  try { pl = f(opciones, e, rng(s * 7919 + nt.length)) } catch (x: any) { errores++; fallos.set(`${nt}/${e.id}`, `excepción: ${x.message}`); continue }
  const r = validarPlan(pl, existeId, existeBrocha)
  if (r.errores.length) { errores += r.errores.length; if (!fallos.has(`${nt}/${e.id}`)) fallos.set(`${nt}/${e.id}`, r.errores.slice(0, 3).join(' | ')) }
  for (const a of r.avisos) { const k = `${nt}: ${a.replace(/[\d.]+ obj\/casilla/, 'N obj/casilla').replace(/\d+ casillas por luz/, 'N casillas por luz').replace(/ z\d/, '')}`; avisos[k] = (avisos[k] ?? 0) + 1 }
}
console.log(`plantillas ${Object.keys(todas).length} × estilos ${Object.keys(ESTILOS).length} × semillas ${NS}: ${errores} errores`)
for (const [k, v] of fallos) console.log('  ERROR', k, v)
for (const [k, v] of Object.entries(avisos).sort((a, b) => b[1] - a[1]).slice(0, 25)) console.log(`  aviso ×${v}`, k)
// ids usados, con su nombre (para revisar que cada uno es lo que dice)
const usados = new Map<number, string>()
for (const [nt, f] of Object.entries(todas)) for (const e of [ESTILOS.edron, ESTILOS.venore]) for (const o of f({}, e, rng(1)).ops) if (o.t === 'obj' && o.id) usados.set(o.id, `${o.cat}`)
console.log('ids:', [...usados].map(([i, c]) => `${i} ${nombres.get(i) ?? '?'} [${c}]`).join('; '))

// ── Muestrario ────────────────────────────────────────────────────────────────────────────────────────────────
const salida = arg('--muestrario')
if (salida) {
  const C = await L.plantilla({ nombre: 'muestrario-kit', lado: 200, semilla: 7, descripcion: 'Muestrario del kit de ciudades (tools/map-editor/kit): NO es un mapa del juego' })
  const Z0 = 7
  const pintar = (pl: Plan, ox: number, oy: number) => {
    const zabs = (z: number) => Z0 - z
    const muros: [number, number, number, string][] = [], puertas: [number, number, number, string][] = []
    for (const o of pl.ops) {
      const x = ox + o.x, y = oy + o.y, z = zabs(o.z)
      if (o.t === 'suelo' && o.z === 0) C.suelo(x, y, z, o.b)   // solo la planta baja y sin tejado: se ven los interiores
      else if (o.z !== 0) continue
      else if (o.t === 'muro') muros.push([x, y, z, o.b])
      else if (o.t === 'puerta') { C.suelo(x, y, z, pl.ops.find(q => q.t === 'suelo' && q.z === o.z && Math.abs(q.x - o.x) + Math.abs(q.y - o.y) === 1)?.['b' as never] ?? 'cobblestone'); muros.push([x, y, z, o.b]); puertas.push([x, y, z, o.b]) }
    }
    for (const [x, y, z, b] of muros) { if (!C.T(x, y, z)) C.suelo(x, y, z, 'gray stone tiles', false); C.mut.paintWall(x, y, z, L.wb(b)) }
    for (const [x, y, z] of puertas) C.mut.paintDoor(x, y, z, 2)
    for (const o of pl.ops) {
      const x = ox + o.x, y = oy + o.y, z = zabs(o.z)
      if (o.z !== 0) continue
      try {
        if (o.t === 'obj' && o.id) C.poner(x, y, z, o.id)
        else if (o.t === 'doodad') C.mut.paintDoodad(x, y, z, L.db(o.b))
        else if (o.t === 'mesa') C.mut.paintTable(x, y, z, L.reg.getTableBrushByName(o.b))
        else if (o.t === 'colgar') { const P: Record<string, [number, number]> = { antorcha: [2929, 2931], lampara: [2910, 2908], pizarra: [2597, 2602], cuadro: [2596, 2601], tapiz: [2599, 2600] }; const id = P[o.que]?.[o.lado === 'N' ? 0 : 1]; if (id && C.T(x, y, z)) C.poner(x, y, z, id) }
        else if (o.t === 'escalera') { C.mut.setTileItems(x, y, z, [...(C.T(x, y, z)?.items ?? []), { id: 1958 }]); C.mut.setTileItems(x, y, z - 1, [{ id: 413 }]) }
      } catch { /* el muestrario no se detiene por una pieza */ }
    }
  }
  let oy = 2
  for (const e of [ESTILOS.edron, ESTILOS.thais, ESTILOS.venore]) {
    let ox = 2
    for (const nt of ['casa_pequena', 'casa_mediana', 'casa_grande', 'templo', 'deposito', 'banco', 'tienda', 'taberna', 'taller', 'almacen', 'plaza']) {
      const pl = todas[nt]({ pisos: 1 }, e, rng(3)); pintar(pl, ox, oy); ox += pl.w + 3
    }
    oy += 18
  }
  pintar(EXTERIORES.coliseo({}, ESTILOS.edron, rng(5)), 2, oy)
  C.fin()
  fs.mkdirSync(salida.replace(/\/[^/]+$/, ''), { recursive: true })
  const { serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
  fs.writeFileSync(salida, await serializeOtbm(C.map)); console.log('muestrario', salida)
}
