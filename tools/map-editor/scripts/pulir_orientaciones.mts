// Pulido 2: corrige las piezas mal orientadas que marca validar_orientacion.mts (reglas en
// tools/map-editor/yatme/src/lib/orientacion.ts, medidas en el mapa de Tibia como estudio local).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/pulir_orientaciones.mts [--mapa M.otbm] [--salida S.otbm] [--seco]
//
// Qué hace (idempotente: una segunda pasada no cambia nada):
//   1. Extremos de muro solo-E / solo-S con la pieza «pole»: Tibia pone la recta (enderezarExtremos). En casas con
//      houseId solo cambia esta orientación, nada más.
//   2. Trono de piedra de dos casillas (7278+7277, mira al S) metido en un muro: se cambia por el trono de una casilla
//      que mira a la sala (dull throne 2354 E · 2355 S · 2356 O · 2357 N) y se quita la mitad del muro.
//   4. Huecos de camino vistos en los renders (lista fija, abajo): hierba entre dos tramos del mismo camino de tierra →
//      tierra, y se recalculan los bordes de esas casillas y sus vecinas. Solo casillas de suelo sin casa ni objetos.
//   3. Colgado de muro vertical (2930/2931) tirado en el suelo justo debajo de un muro horizontal: se cuelga en ese
//      muro con la variante horizontal (2928/2929), como en Tibia (solo en la cara que se ve, sala al S).
// Nunca toca NPC, spawns, estaciones, lockers, escaleras ni nada con action id / unique id.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, RAIZ, objetos, gb } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { enderezarExtremos, crearRevisor } = await import('../yatme/src/lib/orientacion.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = path.resolve(arg('--salida') ?? MAPA)
const SECO = process.argv.includes('--seco')
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
const { T, muroDe, pisable } = crearRevisor(map, reg, { flags })
const libre = (it: any) => it.actionId == null && it.uniqueId == null
const log: string[] = []

// 1. extremos de muro (los de una fila de mamparas 2164 se respetan: ver MAMPARAS en orientacion.ts)
for (const k of enderezarExtremos(map, reg, flags)) log.push(`extremo de muro recto: ${k}`)

// 2. tronos de piedra metidos en un muro
const DULL: Record<string, number> = { E: 2354, S: 2355, O: 2356, N: 2357 }
const D: Record<string, [number, number]> = { N: [0, -1], S: [0, 1], E: [1, 0], O: [-1, 0] }
for (const t of [...map.tiles.values()]) {
  const i = t.items.findIndex(it => it.id === 7278)
  if (i < 0 || t.houseId || !libre(t.items[i])) continue
  const comp = T(t.x + 1, t.y, t.z)
  const j = comp?.items.findIndex(it => it.id === 7277) ?? -1
  if (!comp || j < 0 || !muroDe(t.x + 1, t.y, t.z) || comp.houseId || !libre(comp.items[j])) continue
  // mira al lado que se pisa y tiene muro detrás
  const opuesto: Record<string, string> = { E: 'O', O: 'E', N: 'S', S: 'N' }
  const dir = ['O', 'S', 'N', 'E'].find(d => pisable(t.x + D[d][0], t.y + D[d][1], t.z) && muroDe(t.x + D[opuesto[d]][0], t.y + D[opuesto[d]][1], t.z))
  if (!dir) continue
  t.items[i] = { ...t.items[i], id: DULL[dir] }
  comp.items.splice(j, 1)
  log.push(`trono de piedra en el muro → trono ${DULL[dir]} mirando al ${dir}: ${t.x},${t.y},${t.z}`)
}

// 3. colgados de muro vertical tirados en el suelo bajo un muro horizontal
const A_HORIZ: Record<number, number> = { 2930: 2928, 2931: 2929 }
for (const t of [...map.tiles.values()]) {
  const i = t.items.findIndex(it => A_HORIZ[it.id])
  if (i < 0 || t.houseId || !libre(t.items[i]) || muroDe(t.x, t.y, t.z)) continue
  const arriba = T(t.x, t.y - 1, t.z)
  if (!arriba || arriba.houseId || !muroDe(t.x, t.y - 1, t.z) || !pisable(t.x, t.y, t.z, t.items[i].id)) continue
  const it = t.items.splice(i, 1)[0]
  arriba.items.push({ ...it, id: A_HORIZ[it.id] })
  log.push(`colgado ${it.id} del suelo → ${A_HORIZ[it.id]} en el muro de ${t.x},${t.y - 1},${t.z}`)
}

// 4. huecos de camino (x0, y0, x1, y1, z, pincel)
const HUECOS: [number, number, number, number, number, string][] = [
  [1307, 1399, 1311, 1401, 7, 'dirt'],   // camino del Bosque del Tuerto cortado frente a la Torre del Linde
]
const esBorde = (id: number) => reg.borderItemIds.has(id)
const brocha = (t: any) => { const g = t.items.find((i: any) => flags(i.id).bank && !esBorde(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const cambiadas: { x: number; y: number; z: number }[] = []
for (const [x0, y0, x1, y1, z, pincel] of HUECOS) for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
  const t = T(x, y, z)
  if (!t || t.houseId || brocha(t) === pincel || brocha(t) !== 'grass') continue
  if (t.items.some((i: any) => !flags(i.id).bank && !esBorde(i.id))) continue   // con árbol u objeto encima: se deja
  t.items = [{ id: reg.pickRandomItem(gb(pincel)) }]
  cambiadas.push({ x, y, z }); log.push(`hueco de camino → ${pincel}: ${x},${y},${z}`)
}
// 5. manchas de nieve encerradas en hierba (y de hierba en nieve) en las Tierras Altas: agujeros rectos de hasta 40
//    casillas que se ven como un recorte. Toman el suelo que las rodea; los objetos encima se quedan (salvo montones
//    y bolas de nieve si pasan a hierba).
const ALTAS: [number, number, number, number] = [1330, 1040, 1700, 1262]
const MAX_MANCHA = 40
const SOLO_EN_NIEVE = new Set([611, 2992])   // montón de nieve y bola de nieve: sobre hierba se ven flotando
const visto = new Set<string>()
const N4: [number, number][] = [[1, 0], [-1, 0], [0, 1], [0, -1]]
for (const t of map.tiles.values()) {
  if (t.z !== 7 || t.x < ALTAS[0] || t.x > ALTAS[2] || t.y < ALTAS[1] || t.y > ALTAS[3]) continue
  const b0 = brocha(t), k0 = `${t.x},${t.y}`
  if ((b0 !== 'snow' && b0 !== 'grass') || visto.has(k0)) continue
  const otro = b0 === 'snow' ? 'grass' : 'snow'
  const comp: any[] = [t]; visto.add(k0)
  let limpia = true
  for (let i = 0; i < comp.length; i++) {
    const c = comp[i]
    if (c.houseId) limpia = false
    for (const [dx, dy] of N4) {
      const v = T(c.x + dx, c.y + dy, 7), bv = v ? brocha(v) : undefined
      if (bv === b0) { const kv = `${v!.x},${v!.y}`; if (!visto.has(kv)) { visto.add(kv); comp.push(v) } }
      else if (bv !== otro) limpia = false
    }
  }
  if (!limpia || comp.length > MAX_MANCHA) continue   // la componente entera ya quedó vista
  for (const c of comp) {
    const gi = c.items.findIndex((i: any) => flags(i.id).bank && !esBorde(i.id))
    c.items = [{ id: reg.pickRandomItem(gb(otro)) }, ...c.items.filter((i: any, j: number) => j !== gi && !esBorde(i.id) && !flags(i.id).bank && !(otro === 'grass' && SOLO_EN_NIEVE.has(i.id)))]
    cambiadas.push({ x: c.x, y: c.y, z: 7 })
  }
  log.push(`mancha de ${b0} (${comp.length}) dentro de ${otro} → ${otro}: ${t.x},${t.y},7`)
}
if (cambiadas.length) {
  const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
  mut.brushRegistry = reg
  mut.beginBatch('Pulido 2: huecos de camino'); mut.borderizeSelection(cambiadas); mut.commitBatch()
  // montones/bolas de nieve que quedaron en hierba sin reborde de nieve (en lo cambiado y sus vecinas)
  const cerca = new Set<string>()
  for (const c of cambiadas) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) cerca.add(`${c.x + dx},${c.y + dy},${c.z}`)
  for (const k of cerca) {
    const t = map.tiles.get(k)
    if (!t || t.houseId || brocha(t) !== 'grass' || t.items.some((i: any) => esBorde(i.id))) continue
    const n = t.items.length
    t.items = t.items.filter((i: any) => !(SOLO_EN_NIEVE.has(i.id) && libre(i)))
    if (t.items.length < n) log.push(`montón de nieve flotando en hierba quitado: ${k}`)
  }
}

for (const l of log) console.log(l)
console.log(`${log.length} correcciones${SECO ? ' (en seco, sin escribir)' : ` → ${SALIDA}`}`)
if (!SECO && log.length) fs.writeFileSync(SALIDA, await serializeOtbm(map))
