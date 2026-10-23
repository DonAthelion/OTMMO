// Comprobación de piezas con orientación (muros, puertas, rejas, objetos colgados, objetos que miran a un lado,
// barreras que cierran un hueco). Reglas medidas en el mapa real de Tibia (otservbr, estudio local):
//   · muro: la pieza la deciden sus vecinos del mismo muro (o amigo). Vecinos E/O, solo E, solo O o S+O → horizontal;
//     N/S, solo N, solo S o N+E → vertical; S+E (esquina NO de la sala) → «pole»; N+O (esquina SE) → «corner».
//     Tibia usa la pieza RECTA en el extremo que da a una puerta o a un hueco (1294 con solo S: 1 352 casos; el
//     «pole» con solo S: 70). El relleno de YATME (WALL_HALF_TYPES) pone «pole» en los extremos solo-E y solo-S.
//   · puerta: va en el sentido del muro (6254 vertical entre muros N/S; 6256 horizontal entre muros E/O).
//   · rejas 2185 (horizontal, se pasa N↔S) y 2184 (vertical, se pasa E↔O): siguen el muro que cortan.
//   · colgados: 2928/2929 y la cadena 5483 en un muro horizontal con la sala al S; 2930/2931 y 5482 en uno vertical
//     con la sala al E (en Tibia solo se cuelga en la cara que se ve).
//   · objetos de dos casillas (trono de piedra 7278+7277 en horizontal, 7279+7280 en vertical) van en pareja.
//   · objetos que miran a un lado (tronos, sillas): la casilla de delante se pisa.
//   · armeros y estandartes junto a un muro: la variante horizontal contra un muro N/S, la vertical contra uno E/O.
import type { OtbmMap } from './otbm'
import type { BrushRegistry } from './brushes/BrushRegistry'
import type { WallBrush } from './brushes/WallTypes'
import { getWallAlignment } from './brushes/WallSystem'
import { WALL_HORIZONTAL, WALL_VERTICAL, WALL_POLE, WALL_NORTHWEST_DIAGONAL, DOOR_WINDOW, DOOR_HATCH_WINDOW } from './brushes/WallTypes'

type Clase = 'H' | 'V' | 'P' | 'C'
type Dir = 'N' | 'S' | 'E' | 'O'
const D: Record<Dir, [number, number]> = { N: [0, -1], S: [0, 1], E: [1, 0], O: [-1, 0] }
const DIRS: Dir[] = ['N', 'S', 'E', 'O']

export const REJAS: Record<number, 'H' | 'V'> = { 2185: 'H', 2184: 'V' }
export const COLGADOS: Record<number, 'H' | 'V'> = { 2928: 'H', 2929: 'H', 5483: 'H', 2930: 'V', 2931: 'V', 5482: 'V' }
// [pieza, compañera, desplazamiento de la compañera]
export const PAREJAS: [number, number, number, number][] = [[7278, 7277, 1, 0], [7277, 7278, -1, 0], [7279, 7280, 0, 1], [7280, 7279, 0, -1]]
// hacia dónde mira (su casilla de delante tiene que pisarse)
export const MIRA: Record<number, Dir> = {
  2354: 'E', 2355: 'S', 2356: 'O', 2357: 'N', 2362: 'E', 2363: 'S', 2364: 'O', 2365: 'N',
  7277: 'S', 7278: 'S', 7279: 'E', 7280: 'E',
}
// variante según el muro en el que se apoya (H: muro al N o al S; V: muro al E o al O)
export const APOYADOS: Record<number, 'H' | 'V'> = { 6109: 'H', 6110: 'V', 6111: 'H', 6112: 'V', 6793: 'H', 6794: 'V' }

export function claseDeMuro(brush: WallBrush, id: number): Clase | null {
  const a = getWallAlignment(brush, id)
  return a === WALL_HORIZONTAL ? 'H' : a === WALL_VERTICAL ? 'V' : a === WALL_POLE ? 'P' : a === WALL_NORTHWEST_DIAGONAL ? 'C' : null
}

// Mamparas con el remate inclinado (2164): en una fila de cubículos (banco de Vigilia) el «pole» de la pared de al lado es
// el mismo dibujo; ahí el extremo «pole» es a propósito y no se endereza.
export const MAMPARAS = new Set([2164])
const enFilaDeMamparas = (map: OtbmMap, x: number, y: number, z: number) =>
  [-2, 2].some(dx => map.tiles.get(`${x + dx},${y},${z}`)?.items.some(i => MAMPARAS.has(i.id)))

const ALINEACION: Record<Clase, number> = { H: WALL_HORIZONTAL, V: WALL_VERTICAL, P: WALL_POLE, C: WALL_NORTHWEST_DIAGONAL }
/** La misma pieza sirve para varias alineaciones (p. ej. el mostrador 2323 es «pole» y «horizontal»): vale si está en la esperada. */
export function sirveComo(brush: WallBrush, id: number, e: Clase): boolean {
  return brush.wallItems[ALINEACION[e]]?.items.some(w => w.id === id) ?? false
}

/** Pieza que pide Tibia para una máscara de vecinos; null = cruce o T (no se juzga). */
export function piezaEsperada(v: Set<Dir>): Clase | null {
  const k = DIRS.filter(d => v.has(d)).join('')
  return ({ '': null, N: 'V', S: 'V', NS: 'V', NE: 'V', E: 'H', O: 'H', EO: 'H', SO: 'H', SE: 'P', NO: 'C' } as Record<string, Clase | null>)[k] ?? null
}

export interface OpcionesOrientacion {
  flags: (id: number) => any
  /** barreras que pone Lua sobre casillas vacías de la plantilla: cada una tiene que cerrar su hueco */
  barreras?: Record<string, [number, number, number][]>
}

export function crearRevisor(map: OtbmMap, reg: BrushRegistry, o: OpcionesOrientacion) {
  const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
  const muroDe = (x: number, y: number, z: number) => {
    for (const it of T(x, y, z)?.items ?? []) { const b = reg.getWallBrushForItem(it.id); if (b) return { b, id: it.id } }
    return null
  }
  const mismoMuro = (b: WallBrush, x: number, y: number, z: number) => {
    const m = muroDe(x, y, z); if (!m) return false
    return m.b.id === b.id || b.friendIds.has(m.b.id) || m.b.friendIds.has(b.id)
  }
  const vecinos = (b: WallBrush, x: number, y: number, z: number) =>
    new Set(DIRS.filter(d => mismoMuro(b, x + D[d][0], y + D[d][1], z)))
  const esMuroORejas = (x: number, y: number, z: number) => !!muroDe(x, y, z) || (T(x, y, z)?.items ?? []).some(i => REJAS[i.id])
  const pisable = (x: number, y: number, z: number, salvo?: number) => {
    const t = T(x, y, z); if (!t || !t.items.length || !o.flags(t.items[0].id).bank) return false
    return !t.items.some(i => i.id !== salvo && o.flags(i.id).unpass)
  }
  return { T, muroDe, vecinos, esMuroORejas, pisable }
}

/** Revisa toda la plantilla; devuelve un error por pieza mal puesta, con su casilla. */
export function revisarOrientacion(map: OtbmMap, reg: BrushRegistry, o: OpcionesOrientacion): string[] {
  const { T, muroDe, vecinos, esMuroORejas, pisable } = crearRevisor(map, reg, o)
  const err: string[] = []
  for (const t of map.tiles.values()) {
    const { x, y, z } = t
    const at = `(${x},${y},${z})`
    for (const it of t.items) {
      const r = REJAS[it.id]
      if (r) {
        const lado: Dir[] = r === 'H' ? ['E', 'O'] : ['N', 'S'], paso: Dir[] = r === 'H' ? ['N', 'S'] : ['E', 'O']
        const apoyo = lado.filter(d => esMuroORejas(x + D[d][0], y + D[d][1], z))
        const muroCruzado = paso.filter(d => { const m = muroDe(x + D[d][0], y + D[d][1], z); return m && !REJAS[m.id] })
        if (!apoyo.length || muroCruzado.length) err.push(`rejas: ${it.id} ${at} ${r === 'H' ? 'horizontales' : 'verticales'} en un muro ${r === 'H' ? 'vertical' : 'horizontal'} (muro al ${muroCruzado.join('') || '-'}) (otra orientación: ${r === 'H' ? 2184 : 2185})`)
        else if (lado.some(d => !esMuroORejas(x + D[d][0], y + D[d][1], z) && pisable(x + D[d][0], y + D[d][1], z))) err.push(`rejas: ${it.id} ${at} dejan un hueco pisable al lado`)
        continue
      }
      const b = reg.getWallBrushForItem(it.id)
      if (b && !o.flags(it.id).bank) {
        const c = claseDeMuro(b, it.id); const v = vecinos(b, x, y, z); const e = piezaEsperada(v)
        const puerta = reg.isDoorItem(it.id)
        if (puerta) {
          const ejeH = v.has('E') || v.has('O'), ejeV = v.has('N') || v.has('S')
          if ((c === 'H' && ejeV && !ejeH) || (c === 'V' && ejeH && !ejeV)) err.push(`muro: puerta ${it.id} ${at} ${c === 'H' ? 'horizontal' : 'vertical'} en un muro ${c === 'H' ? 'vertical' : 'horizontal'}`)
          const [a1, a2] = c === 'H' ? ['N', 'S'] : ['E', 'O']
          const ventana = [DOOR_WINDOW, DOOR_HATCH_WINDOW].includes(reg.getDoorInfo(it.id)?.type ?? -1)   // una ventana no tiene que dar paso
          if (!ventana && !pisable(x + D[a1 as Dir][0], y + D[a1 as Dir][1], z) && !pisable(x + D[a2 as Dir][0], y + D[a2 as Dir][1], z)) err.push(`muro: puerta ${it.id} ${at} no da paso (${a1}/${a2} no se pisan)`)
        } else if (c && e && c !== e && !sirveComo(b, it.id, e) && !(c === 'P' && enFilaDeMamparas(map, x, y, z))) err.push(`muro: «${b.name}» ${at} pieza ${c} con vecinos ${[...v].join('') || 'ninguno'} (Tibia: ${e})`)
        continue
      }
      const cg = COLGADOS[it.id]
      if (cg) {
        const m = muroDe(x, y, z)
        const delante: Dir = cg === 'H' ? 'S' : 'E'
        if (!m) err.push(`colgado: ${it.id} ${at} no está en un muro`)
        else {
          const c = claseDeMuro(m.b, m.id)
          if (c && c !== cg && c !== 'P' && c !== 'C') err.push(`colgado: ${it.id} ${at} ${cg === 'H' ? 'de muro horizontal' : 'de muro vertical'} en un muro ${c} (otra variante)`)
          if (!pisable(x + D[delante][0], y + D[delante][1], z)) err.push(`colgado: ${it.id} ${at} cuelga hacia ${delante}, que no es sala`)
        }
        continue
      }
      for (const [a, comp, dx, dy] of PAREJAS) if (a === it.id && !(T(x + dx, y + dy, z)?.items ?? []).some(i => i.id === comp)) err.push(`pareja: ${it.id} ${at} sin su mitad ${comp} en (${x + dx},${y + dy})`)
      const mira = MIRA[it.id]
      if (mira && !pisable(x + D[mira][0], y + D[mira][1], z)) err.push(`mira: ${it.id} ${at} mira al ${mira}, contra la pared`)
      const ap = APOYADOS[it.id]
      if (ap) {
        const muros = DIRS.filter(d => muroDe(x + D[d][0], y + D[d][1], z))
        if (muros.length === 1) {
          const quiere = muros[0] === 'N' || muros[0] === 'S' ? 'H' : 'V'
          if (quiere !== ap) err.push(`apoyado: ${it.id} ${at} variante ${ap} contra un muro al ${muros[0]} (necesita la ${quiere})`)
        }
      }
    }
  }
  for (const [n, cas] of Object.entries(o.barreras ?? {})) err.push(...revisarBarrera(map, reg, o, n, cas))
  return err
}

/** Una barrera (lista de casillas) tiene que ir en línea, sin muro debajo y tocando muro (o lo que no se pisa) en sus dos puntas. */
export function revisarBarrera(map: OtbmMap, reg: BrushRegistry, o: OpcionesOrientacion, nombre: string, cas: [number, number, number][]): string[] {
  const { muroDe, pisable } = crearRevisor(map, reg, o)
  const err: string[] = []
  if (!cas.length) return err
  const z = cas[0][2]
  const xs = cas.map(c => c[0]), ys = cas.map(c => c[1])
  const hor = new Set(ys).size === 1, ver = new Set(xs).size === 1
  if (!hor && !ver) return [`barrera ${nombre}: no va en línea`]
  const a = hor ? Math.min(...xs) : Math.min(...ys), b = hor ? Math.max(...xs) : Math.max(...ys)
  if (b - a + 1 !== cas.length) err.push(`barrera ${nombre}: tiene huecos (${cas.length} casillas para ${b - a + 1})`)
  for (const [x, y] of cas) if (muroDe(x, y, z)) err.push(`barrera ${nombre}: (${x},${y},${z}) encima de un muro`)
  const puntas: [number, number][] = hor ? [[a - 1, ys[0]], [b + 1, ys[0]]] : [[xs[0], a - 1], [xs[0], b + 1]]
  for (const [x, y] of puntas) if (pisable(x, y, z)) err.push(`barrera ${nombre}: deja paso por (${x},${y},${z})`)
  if (cas.length === 1) {   // una sola casilla: tiene que cerrar un paso (pisable a dos lados opuestos, muro en los otros dos)
    const [x, y] = cas[0]
    const ns = pisable(x, y - 1, z) && pisable(x, y + 1, z), eo = pisable(x - 1, y, z) && pisable(x + 1, y, z)
    if (ns === eo) err.push(`barrera ${nombre}: (${x},${y},${z}) no cierra un paso claro`)
  }
  return err
}

/** Extremos de muro solo-E o solo-S que YATME deja como «pole»: Tibia pone la pieza recta. Devuelve las casillas tocadas. */
export function enderezarExtremos(map: OtbmMap, reg: BrushRegistry, flags: (id: number) => any): string[] {
  const { vecinos } = crearRevisor(map, reg, { flags })
  const hechos: string[] = []
  for (const t of map.tiles.values()) for (let i = 0; i < t.items.length; i++) {
    const b = reg.getWallBrushForItem(t.items[i].id)
    if (!b || flags(t.items[i].id).bank || reg.isDoorItem(t.items[i].id) || claseDeMuro(b, t.items[i].id) !== 'P') continue
    const e = piezaEsperada(vecinos(b, t.x, t.y, t.z))
    if ((e !== 'H' && e !== 'V') || sirveComo(b, t.items[i].id, e) || enFilaDeMamparas(map, t.x, t.y, t.z)) continue
    const nodo = b.wallItems[e === 'H' ? WALL_HORIZONTAL : WALL_VERTICAL]
    const id = nodo.items.find(w => w.chance > 0)?.id ?? nodo.items[0]?.id
    if (!id) continue
    t.items[i] = { ...t.items[i], id }; hechos.push(`${t.x},${t.y},${t.z}`)
  }
  return hechos
}
