// OT-MMO — Reglas de interiores de negocios (vault: OT-MMO/mapas/reglas-interiores.md, reglas I1-I18).
// Módulo PURO (sin DOM, sin fs): lo usan el editor (modo diagnóstico, hooks/useHouseDiagnostics.ts), el CLI
// tools/map-editor/scripts/validar_interiores.mts y el decorador tools/map-editor/scripts/decorar_interiores.mts.
// Las cifras salen del estudio del mapa real de Tibia (Edron, Thais, Carlin y Venore, solo en local): ver la nota.
// Un interior se define con una o más SEMILLAS (una por planta) en <mapa>-interiores.json; la sala es la mancha
// 4-conexa de casillas con suelo que no son pared, puerta ni ventana (los mostradores cuentan como sala).
import type { OtbmTile } from '../otbm'
import { VistaMapa, redPublica, type OraculoObjetos, type Pos, type Severidad } from '../casas/reglasCasas'

export type TipoInterior = 'depot' | 'banco' | 'taberna' | 'posada' | 'cuartos' | 'tienda' | 'almacen' | 'taller' | 'templo'

export interface DefInterior {
  id: string
  nombre: string
  tipo: TipoInterior
  /** Una casilla de cada planta del interior (la sala se rellena desde aquí). */
  semillas: Pos[]
  /** NPC del negocio (posición fija: walkRadius 0 en server/scripts/npcs). */
  npc?: { nombre: string; pos: Pos }[]
  /** Estaciones de oficio u objetos de script que no se pueden tapar (crafteo.lua: item + actionId). */
  estaciones?: { nombre: string; pos: Pos; item?: number }[]
  /** Casillas que deben quedar libres y alcanzables (hogar de la Piedra de Hogar, punto del pueblo…). */
  libres?: { nombre: string; pos: Pos }[]
  /** depotId que deben llevar los lockers (id del pueblo). */
  depotId?: number
  /** Límite de la sala cuando la entrada es un vano sin puerta (templo): el relleno no sale de aquí. */
  caja?: { x0: number; y0: number; x1: number; y1: number }
  /** Puesto pequeño (≤ 25 casillas) con el NPC en medio: no se le exige mostrador (I6). */
  sinMostrador?: boolean
}
export interface ArchivoInteriores { version: number; interiores: DefInterior[] }

export type CodigoInterior =
  | 'interior_sin_sala' | 'interior_vacio' | 'interior_recargado' | 'bloqueo_excesivo'
  | 'luz_insuficiente' | 'luz_excesiva' | 'pared_desnuda' | 'pared_recargada' | 'colgado_invisible'
  | 'npc_sin_mostrador' | 'npc_mostrador_lejos' | 'npc_inalcanzable' | 'npc_tapado' | 'mostrador_abierto'
  | 'cogible_al_alcance' | 'movible_al_alcance' | 'decoracion_repetida' | 'fila_repetida' | 'alfombra_fuera_de_lugar' | 'alfombra_excesiva'
  | 'puerta_tapada' | 'paso_estrecho' | 'casillas_aisladas'
  | 'estacion_tapada' | 'estacion_inalcanzable' | 'libre_ocupada' | 'libre_inalcanzable'
  | 'depot_lockers_insuficientes' | 'locker_sin_interruptor' | 'locker_inalcanzable' | 'locker_depotid' | 'depot_sin_buzon' | 'depot_sin_pz'
  | 'taberna_pocas_mesas' | 'letrero_en_muro' | 'suelo_fuera_de_muros'

export interface ProblemaInterior {
  codigo: CodigoInterior
  regla: string
  severidad: Severidad
  interior: string
  mensaje: string
  posiciones: Pos[]
  casa?: undefined
}

// ── Cifras (vault, §1-§3 de la nota) ──────────────────────────────────────────────────────────────────────────
export interface Umbrales {
  densidad: [number, number]     // objetos por casilla de sala (I1)
  bloqueo: number                // fracción máxima de casillas que no se pisan (I2)
  luz: [number, number]          // fuentes de luz por cada 100 casillas (I4)
  pared: [number, number]        // piezas colgadas por cada 10 casillas de muro visible (I5)
  alfombra: number               // fracción máxima de suelo con alfombra (I9)
}
export const UMBRALES: Record<TipoInterior, Umbrales> = {
  tienda:  { densidad: [0.30, 0.75], bloqueo: 0.35, luz: [6, 16], pared: [2, 8], alfombra: 0 },
  banco:   { densidad: [0.30, 0.70], bloqueo: 0.35, luz: [6, 16], pared: [2, 8], alfombra: 0.25 },
  taberna: { densidad: [0.35, 0.80], bloqueo: 0.30, luz: [5, 14], pared: [2, 8], alfombra: 0.15 },
  posada:  { densidad: [0.30, 0.80], bloqueo: 0.30, luz: [5, 14], pared: [2, 8], alfombra: 0.20 },
  cuartos: { densidad: [0.20, 0.70], bloqueo: 0.35, luz: [3, 14], pared: [1, 8], alfombra: 0.30 },
  taller:  { densidad: [0.25, 0.70], bloqueo: 0.35, luz: [5, 16], pared: [1, 8], alfombra: 0 },
  almacen: { densidad: [0.25, 0.85], bloqueo: 0.45, luz: [2, 10], pared: [0, 6], alfombra: 0 },
  depot:   { densidad: [0.25, 0.60], bloqueo: 0.35, luz: [2, 7], pared: [0, 5], alfombra: 0 },
  templo:  { densidad: [0.08, 0.35], bloqueo: 0.20, luz: [3, 9], pared: [0.5, 6], alfombra: 0.25 },
}
/** Casillas de sala por locker como máximo (Edron 11, Thais 3,4-11). */
export const CASILLAS_POR_LOCKER = 14
export const LOCKERS = new Set([3497, 3498, 3499, 3500])
export const INTERRUPTORES = new Set([10145, 10146])          // «glowing switch»: special_tiles.lua (mensaje del depot y stash)
export const BUZONES = new Set([3501, 3508, 23399, 23400, 23401, 23402])
export const MOSTRADORES = new Set([2317, 2318, 2320, 2321, 2342, 2343, 2344, 2345, 17377, 17378, 17379, 17383, 17384, 17385, 17388, 17389, 17390, 17391, 17392, 17393])
/** Muebles «funcionales» que no cuentan para la repetición (I8): mesas, sillas, lockers, raíles, camas. */
const FUNCIONALES = new Set([...LOCKERS, ...MOSTRADORES, 2164, 2165, 2166, 2167, 2322, 2323, 2324, 2325, 2326, 2327, 2328, 2329, 2330, 2331, 2332, 2333,
  2358, 2359, 2360, 2361, 8519, 8520, 8521, 8522, 2370, 2371, 2372, 2373, 2487, 2488, 2489, 2490, 2491, 2492, 2493, 2494, 2319, 2315, 2316, 23993, 2152, 2153, 2263, 2289])

/** Lo que el validador necesita además del oráculo de casas. */
export interface OraculoInteriores extends OraculoObjetos {
  luz(id: number): number          // intensidad (0 = no da luz)
  cogible(id: number): boolean     // flag take
  esBorde(id: number): boolean     // pieza de borde de suelo (clip)
  esAlfombra(id: number): boolean
}
export function crearOraculoInteriores(base: OraculoObjetos, flags: (id: number) => any, alfombras: Set<number>): OraculoInteriores {
  return Object.assign(Object.create(base), base, {
    luz: (id: number) => { const l = flags(id)?.light; return l ? (l.brightness ?? 0) : 0 },
    cogible: (id: number) => !!flags(id)?.take,
    esBorde: (id: number) => !!flags(id)?.clip,
    esAlfombra: (id: number) => alfombras.has(id),
  })
}

// ── Sala ──────────────────────────────────────────────────────────────────────────────────────────────────────
const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
const N4: [number, number][] = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const N8: [number, number][] = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]

export interface Sala {
  z: number
  casillas: Pos[]
  clave: Set<string>
  /** Casillas de muro (pared, puerta o ventana) que tocan la sala en 8 direcciones. */
  muros: Pos[]
  /** Muros que se VEN desde dentro: el de arriba (norte) y el de la izquierda (oeste) de una casilla de sala. */
  murosVisibles: Pos[]
  puertas: Pos[]
}
const esMuro = (v: VistaMapa, t: OtbmTile | undefined) => !t || !v.tieneSuelo(t) || v.tienePared(t) || v.esPuerta(t)

export function segmentar(v: VistaMapa, s: Pos, max = 500, caja?: DefInterior['caja']): Sala | null {
  if (esMuro(v, v.t(s.x, s.y, s.z))) return null
  const fuera = (x: number, y: number) => !!caja && (x < caja.x0 || x > caja.x1 || y < caja.y0 || y > caja.y1)
  const clave = new Set([k3(s.x, s.y, s.z)]); const casillas: Pos[] = [{ ...s }]
  for (let i = 0; i < casillas.length; i++) {
    const { x, y, z } = casillas[i]
    for (const [dx, dy] of N4) {
      const k = k3(x + dx, y + dy, z)
      if (clave.has(k) || fuera(x + dx, y + dy) || esMuro(v, v.t(x + dx, y + dy, z))) continue
      clave.add(k); casillas.push({ x: x + dx, y: y + dy, z })
      if (casillas.length > max) return null           // no está cerrada: es la calle
    }
  }
  const muros = new Map<string, Pos>(), vis = new Map<string, Pos>(), puertas = new Map<string, Pos>()
  for (const { x, y, z } of casillas) {
    for (const [dx, dy] of N8) {
      const k = k3(x + dx, y + dy, z)
      if (clave.has(k)) continue
      const t = v.t(x + dx, y + dy, z)
      if (!t || !(v.tienePared(t) || v.esPuerta(t))) continue
      muros.set(k, { x: x + dx, y: y + dy, z })
      if ((dx === 0 && dy === -1) || (dx === -1 && dy === 0)) vis.set(k, { x: x + dx, y: y + dy, z })
      if (v.esPuerta(t) && !v.tieneVentana(t) && dx * dy === 0) puertas.set(k, { x: x + dx, y: y + dy, z })
    }
  }
  return { z: s.z, casillas, clave, muros: [...muros.values()], murosVisibles: [...vis.values()], puertas: [...puertas.values()] }
}

export interface Medidas {
  area: number; objetos: number; densidad: number; bloqueadas: number; fBloqueo: number
  luces: number; lucesPor100: number; colgados: number; colgadosPor10: number; murosVisibles: number
  alfombra: number; fAlfombra: number; deco: Map<number, number>; anchoMediano: number
}
/** Objetos que cuentan como mobiliario o decoración (no suelo, borde, pared, puerta ni cambio de piso). */
export const esObjeto = (o: OraculoInteriores, id: number) => !o.esSuelo(id) && !o.esBorde(id) && !o.esPared(id) && o.tipo(id) !== 'door' && !o.cambioPiso(id)

export function medir(v: VistaMapa, o: OraculoInteriores, s: Sala): Medidas {
  let objetos = 0, bloqueadas = 0, luces = 0, alfombra = 0
  const deco = new Map<number, number>(), libres = new Set<string>()
  for (const p of s.casillas) {
    const t = v.t(p.x, p.y, p.z)!
    let bloq = false
    for (const i of t.items) {
      if (o.luz(i.id) > 0) luces++
      if (o.bloquea(i.id) && o.tipo(i.id) !== 'door') bloq = true
      if (o.esAlfombra(i.id)) { alfombra++; continue }
      if (!esObjeto(o, i.id)) continue
      objetos++
      if (!FUNCIONALES.has(i.id) && !(o.luz(i.id) > 0)) deco.set(i.id, (deco.get(i.id) ?? 0) + 1)   // las luces siguen un ritmo (I4), no cuentan
    }
    if (bloq) bloqueadas++; else libres.add(k3(p.x, p.y, p.z))
  }
  let colgados = 0
  for (const p of s.muros) for (const i of v.t(p.x, p.y, p.z)!.items) {
    if (o.luz(i.id) > 0) luces++
    if (esObjeto(o, i.id) && !o.esPared(i.id) && s.murosVisibles.some(q => q.x === p.x && q.y === p.y)) colgados++
  }
  // ancho de paso: para cada casilla libre, el menor de los dos tramos rectos libres que la cruzan (mediana)
  const anchos: number[] = []
  for (const k of libres) {
    const [x, y, z] = k.split(',').map(Number)
    const tramo = (dx: number, dy: number) => { let n = 1; for (const sg of [1, -1]) { let a = x + dx * sg, b = y + dy * sg; while (libres.has(k3(a, b, z))) { n++; a += dx * sg; b += dy * sg } } return n }
    anchos.push(Math.min(tramo(1, 0), tramo(0, 1)))
  }
  anchos.sort((a, b) => a - b)
  const area = s.casillas.length
  return {
    area, objetos, densidad: objetos / area, bloqueadas, fBloqueo: bloqueadas / area, luces, lucesPor100: (100 * luces) / area,
    colgados, colgadosPor10: (10 * colgados) / Math.max(1, s.murosVisibles.length), murosVisibles: s.murosVisibles.length,
    alfombra, fAlfombra: alfombra / area, deco, anchoMediano: anchos.length ? anchos[anchos.length >> 1] : 0,
  }
}

// ── Validación ────────────────────────────────────────────────────────────────────────────────────────────────
export interface ContextoInteriores {
  tiles: Map<string, OtbmTile>
  objetos: OraculoInteriores
  interiores: DefInterior[]
  /** Desde dónde se mide lo público (templos de los pueblos). */
  origenes: Pos[]
}
export interface ResultadoInteriores {
  problemas: ProblemaInterior[]
  salas: Map<string, { def: DefInterior; salas: Sala[]; medidas: Medidas[] }>
  resumen: { errores: number; avisos: number; info: number }
}
const r2 = (n: number) => Math.round(n * 100) / 100

export function validarInteriores(ctx: ContextoInteriores): ResultadoInteriores {
  const v = new VistaMapa(ctx.tiles, ctx.objetos)
  const o = ctx.objetos
  const problemas: ProblemaInterior[] = []
  const salas: ResultadoInteriores['salas'] = new Map()
  const publica = redPublica(v, ctx.origenes)
  const esPublica = (p: Pos) => publica.has(k3(p.x, p.y, p.z))
  const add = (def: DefInterior, codigo: CodigoInterior, regla: string, severidad: Severidad, mensaje: string, posiciones: Pos[]) =>
    problemas.push({ codigo, regla, severidad, interior: def.id, mensaje: `${def.nombre}: ${mensaje}`, posiciones })
  const items = (p: Pos) => v.t(p.x, p.y, p.z)?.items ?? []
  const bloqueaEn = (p: Pos) => items(p).some(i => o.bloquea(i.id) && o.tipo(i.id) !== 'door')

  for (const def of ctx.interiores) {
    const u = UMBRALES[def.tipo]
    const lista: Sala[] = [], meds: Medidas[] = []
    for (const s of def.semillas) {
      const sala = segmentar(v, s, 500, def.caja)
      if (!sala) { add(def, 'interior_sin_sala', 'I1', 'error', `la semilla ${s.x},${s.y},${s.z} no está en una sala cerrada`, [s]); continue }
      lista.push(sala); meds.push(medir(v, o, sala))
    }
    salas.set(def.id, { def, salas: lista, medidas: meds })
    if (!lista.length) continue
    const todas = lista.flatMap(s => s.casillas)
    const enSala = (p: Pos) => lista.some(s => s.clave.has(k3(p.x, p.y, p.z)))
    const area = todas.length
    const suma = (f: (m: Medidas) => number) => meds.reduce((a, m) => a + f(m), 0)
    const densidad = suma(m => m.objetos) / area, fBloq = suma(m => m.bloqueadas) / area
    const luz = (100 * suma(m => m.luces)) / area
    const visibles = suma(m => m.murosVisibles), colg = (10 * suma(m => m.colgados)) / Math.max(1, visibles)
    const fAlf = suma(m => m.alfombra) / area
    const p0 = lista[0].casillas[0]
    // I1 densidad
    if (densidad < u.densidad[0]) add(def, 'interior_vacio', 'I1', 'aviso', `${r2(densidad)} objetos por casilla (mínimo ${u.densidad[0]} para ${def.tipo}; Tibia: tiendas 0,38-0,57)`, [p0])
    if (densidad > u.densidad[1]) add(def, 'interior_recargado', 'I1', 'aviso', `${r2(densidad)} objetos por casilla (máximo ${u.densidad[1]})`, [p0])
    // I2 bloqueo
    if (fBloq > u.bloqueo) add(def, 'bloqueo_excesivo', 'I2', 'aviso', `${Math.round(fBloq * 100)} % de las casillas no se pisan (máximo ${Math.round(u.bloqueo * 100)} %)`, [p0])
    // I4 luz
    if (luz < u.luz[0]) add(def, 'luz_insuficiente', 'I4', 'aviso', `${r2(luz)} fuentes de luz por 100 casillas (mínimo ${u.luz[0]})`, [p0])
    if (luz > u.luz[1]) add(def, 'luz_excesiva', 'I4', 'info', `${r2(luz)} fuentes de luz por 100 casillas (máximo ${u.luz[1]})`, [p0])
    // I5 pared
    if (colg < u.pared[0]) add(def, 'pared_desnuda', 'I5', 'aviso', `${r2(colg)} piezas colgadas por 10 casillas de muro visible (mínimo ${u.pared[0]})`, lista[0].murosVisibles.slice(0, 1).concat(p0))
    if (colg > u.pared[1]) add(def, 'pared_recargada', 'I5', 'aviso', `${r2(colg)} piezas colgadas por 10 casillas de muro visible (máximo ${u.pared[1]})`, [p0])
    for (const s of lista) for (const m of s.muros) {
      if (s.murosVisibles.some(q => q.x === m.x && q.y === m.y)) continue
      // muro sur o este de la sala (y no visible desde otra casilla): lo colgado ahí no se ve
      const colgado = items(m).filter(i => esObjeto(o, i.id) && !o.esPared(i.id) && o.luz(i.id) > 0)
      // se ve si al este o al sur del muro hay suelo pisable (es el muro oeste/norte de otra sala o de la calle)
      const seVe = [[1, 0], [0, 1]].some(([dx, dy]) => { const t = v.t(m.x + dx, m.y + dy, m.z); return !!t && v.tieneSuelo(t) && !v.tienePared(t) })
      if (colgado.length && !seVe)
        add(def, 'colgado_invisible', 'I5', 'info', `lámpara en un muro sur/este en ${m.x},${m.y},${m.z}: desde dentro no se ve`, [m])
    }
    // I9 alfombras
    if (fAlf > u.alfombra) add(def, u.alfombra === 0 ? 'alfombra_fuera_de_lugar' : 'alfombra_excesiva', 'I9', 'aviso', `${Math.round(fAlf * 100)} % del suelo con alfombra (máximo ${Math.round(u.alfombra * 100)} % en ${def.tipo})`, [p0])
    // I8 repetición
    const deco = new Map<number, number>(); for (const m of meds) for (const [i, n] of m.deco) deco.set(i, (deco.get(i) ?? 0) + n)
    const totalDeco = [...deco.values()].reduce((a, b) => a + b, 0)
    if (totalDeco >= 6 && def.tipo !== 'almacen' && def.tipo !== 'depot') for (const [i, n] of deco) if (n / totalDeco > 0.3) add(def, 'decoracion_repetida', 'I8', 'aviso', `el objeto ${i} es el ${Math.round((100 * n) / totalDeco)} % de la decoración (máximo 30 %)`, [p0])
    if (def.tipo !== 'almacen' && def.tipo !== 'depot') for (const s of lista) {
      for (const p of s.casillas) for (const [dx, dy] of [[1, 0], [0, 1]]) {
        const ids = items(p).filter(i => esObjeto(o, i.id) && !FUNCIONALES.has(i.id)).map(i => i.id)
        for (const id of ids) {
          let n = 1; while (s.clave.has(k3(p.x + dx * n, p.y + dy * n, p.z)) && items({ x: p.x + dx * n, y: p.y + dy * n, z: p.z }).some(i => i.id === id)) n++
          const antes = items({ x: p.x - dx, y: p.y - dy, z: p.z }).some(i => i.id === id)
          if (n > 3 && !antes) add(def, 'fila_repetida', 'I8', 'aviso', `${n} casillas seguidas con el objeto ${id}`, [p])
        }
      }
    }
    // I7 objetos al alcance del público
    for (const p of todas) {
      if (!esPublica(p) && !N8.some(([dx, dy]) => esPublica({ x: p.x + dx, y: p.y + dy, z: p.z }))) continue
      for (const i of items(p)) {
        if (!esObjeto(o, i.id) || i.actionId || i.uniqueId) continue
        if (o.cogible(i.id)) add(def, 'cogible_al_alcance', 'I7', 'aviso', `objeto cogible ${i.id} al alcance del público en ${p.x},${p.y},${p.z} (se lo pueden llevar)`, [p])
        else if (o.movible(i.id) && !FUNCIONALES.has(i.id)) add(def, 'movible_al_alcance', 'I7', 'info', `objeto movible ${i.id} al alcance del público en ${p.x},${p.y},${p.z}`, [p])
      }
    }
    // I3 circulación: puerta libre, casillas públicas aisladas, ancho de paso
    for (const s of lista) for (const d of s.puertas) for (const [dx, dy] of N4) {
      const q = { x: d.x + dx, y: d.y + dy, z: d.z }
      if (s.clave.has(k3(q.x, q.y, q.z)) && bloqueaEn(q)) add(def, 'puerta_tapada', 'I3', 'error', `un objeto tapa la entrada de la puerta ${d.x},${d.y},${d.z}`, [q, d])
    }
    const medAncho = meds.reduce((a, m) => Math.max(a, m.anchoMediano), 0)
    if (medAncho < 2) add(def, 'paso_estrecho', 'I3', 'aviso', `ancho de paso mediano ${medAncho} (mínimo 2; Tibia 3-4)`, [p0])
    const aisladas = todas.filter(p => !bloqueaEn(p) && !esPublica(p) && !v.cambio(v.t(p.x, p.y, p.z)))
    const npcs = def.npc ?? []
    // zona de personal = casillas libres no públicas pegadas (8) a un NPC o a otra casilla de personal
    const personal = new Set<string>()
    const cola = aisladas.filter(p => npcs.some(n => n.pos.z === p.z && Math.max(Math.abs(n.pos.x - p.x), Math.abs(n.pos.y - p.y)) <= 1))
    for (const p of cola) personal.add(k3(p.x, p.y, p.z))
    for (let i = 0; i < cola.length; i++) for (const [dx, dy] of N8) {
      const q = aisladas.find(a => a.x === cola[i].x + dx && a.y === cola[i].y + dy && a.z === cola[i].z)
      if (q && !personal.has(k3(q.x, q.y, q.z))) { personal.add(k3(q.x, q.y, q.z)); cola.push(q) }
    }
    const sueltas = aisladas.filter(p => !personal.has(k3(p.x, p.y, p.z)))
    if (sueltas.length) add(def, 'casillas_aisladas', 'I3', 'aviso', `${sueltas.length} casillas libres a las que no se llega (ni son zona del NPC)`, sueltas.slice(0, 20))
    // I6 NPC
    for (const n of npcs) {
      if (!enSala(n.pos)) continue
      if (bloqueaEn(n.pos)) add(def, 'npc_tapado', 'I6', 'error', `${n.nombre} está sobre un objeto que bloquea`, [n.pos])
      const cerca = (d: number) => todas.filter(p => Math.max(Math.abs(p.x - n.pos.x), Math.abs(p.y - n.pos.y)) <= d && p.z === n.pos.z)
      if (!cerca(2).some(esPublica)) add(def, 'npc_inalcanzable', 'I6', 'error', `ninguna casilla pública a 2 o menos de ${n.nombre} (no se le puede hablar)`, [n.pos])
      if (def.tipo === 'templo' || def.tipo === 'taller' || def.tipo === 'cuartos' || def.sinMostrador) continue
      const most = (d: number) => cerca(d).filter(p => items(p).some(i => MOSTRADORES.has(i.id)))
      if (!most(2).length) add(def, 'npc_sin_mostrador', 'I6', 'aviso', `${n.nombre} no tiene mostrador a 1-2 casillas`, [n.pos])
      else if (!most(1).length) add(def, 'npc_mostrador_lejos', 'I6', 'info', `el mostrador de ${n.nombre} está a 2 casillas (Tibia: 1)`, [n.pos])
      if (esPublica(n.pos))
        add(def, 'mostrador_abierto', 'I6', 'aviso', `se puede llegar hasta ${n.nombre}: el mostrador no cierra la zona del NPC`, [n.pos])
    }
    // I10 estaciones y casillas libres
    for (const e of def.estaciones ?? []) {
      const libresAl = N8.map(([dx, dy]) => ({ x: e.pos.x + dx, y: e.pos.y + dy, z: e.pos.z })).filter(q => enSala(q) && !bloqueaEn(q))
      if (libresAl.length < 3) add(def, 'estacion_tapada', 'I10', 'aviso', `${e.nombre}: solo ${libresAl.length} casillas libres alrededor (mínimo 3)`, [e.pos])
      if (!libresAl.some(esPublica)) add(def, 'estacion_inalcanzable', 'I10', 'error', `${e.nombre}: no se llega a ninguna casilla junto a la estación`, [e.pos])
      if (e.item && !items(e.pos).some(i => i.id === e.item)) add(def, 'estacion_inalcanzable', 'I10', 'info', `${e.nombre}: el objeto ${e.item} no está en el mapa (lo crea el script al arrancar)`, [e.pos])
    }
    for (const l of def.libres ?? []) {
      if (items(l.pos).some(i => esObjeto(o, i.id) && o.bloquea(i.id))) add(def, 'libre_ocupada', 'I10', 'error', `${l.nombre} (${l.pos.x},${l.pos.y},${l.pos.z}) tiene un objeto que bloquea`, [l.pos])
      if (!esPublica(l.pos)) add(def, 'libre_inalcanzable', 'I10', 'error', `${l.nombre} no se alcanza a pie desde el templo`, [l.pos])
    }
    // I11 depot
    if (def.tipo === 'depot') {
      const lockers = todas.filter(p => items(p).some(i => LOCKERS.has(i.id)))
      if (lockers.length * CASILLAS_POR_LOCKER < area || lockers.length < 8)
        add(def, 'depot_lockers_insuficientes', 'I11', 'aviso', `${lockers.length} lockers para ${area} casillas (mínimo 8 y 1 por cada ${CASILLAS_POR_LOCKER}; Edron: 12 por planta de 132)`, [lockers[0] ?? p0])
      for (const p of lockers) {
        const it = items(p).find(i => LOCKERS.has(i.id))!
        if (def.depotId != null && it.depotId !== def.depotId) add(def, 'locker_depotid', 'I11', 'error', `locker sin depotId ${def.depotId} en ${p.x},${p.y},${p.z}`, [p])
        const vecinas = N4.map(([dx, dy]) => ({ x: p.x + dx, y: p.y + dy, z: p.z }))
        if (!vecinas.some(q => items(q).some(i => INTERRUPTORES.has(i.id)))) add(def, 'locker_sin_interruptor', 'I11', 'aviso', `locker sin interruptor (glowing switch 10145) delante en ${p.x},${p.y},${p.z}`, [p])
        if (!vecinas.some(esPublica)) add(def, 'locker_inalcanzable', 'I11', 'error', `no se llega al locker de ${p.x},${p.y},${p.z}`, [p])
      }
      if (!todas.some(p => items(p).some(i => BUZONES.has(i.id)))) add(def, 'depot_sin_buzon', 'I11', 'aviso', 'sin buzón (Edron: 1 por planta, junto a la entrada)', [p0])
      const sinPz = todas.filter(p => !((v.t(p.x, p.y, p.z)!.flags ?? 0) & 1))
      if (sinPz.length) add(def, 'depot_sin_pz', 'I11', 'aviso', `${sinPz.length} casillas del depot sin zona de protección`, sinPz.slice(0, 10))
    }
    // I13 taberna: casillas de mesa por casillas públicas
    if (def.tipo === 'taberna' || def.tipo === 'posada') {
      const pub = todas.filter(esPublica).length
      const mesas = todas.filter(p => items(p).some(i => MOSTRADORES.has(i.id) || FUNCIONALES.has(i.id) && o.bloquea(i.id) && !LOCKERS.has(i.id))).length
      if (mesas * 14 < pub) add(def, 'taberna_pocas_mesas', 'I13', 'aviso', `${mesas} casillas de mesa o barra para ${pub} casillas públicas (mínimo 1 por cada 14; Tibia 1 por 7)`, [p0])
    }
  }
  // I19-I20: fachadas de TODOS los edificios que no son casas (las casas las mira validarCasas: suelo_en_esquina)
  for (const p of revisarFachadas(v, o)) problemas.push(p)
  const resumen = { errores: 0, avisos: 0, info: 0 }
  for (const p of problemas) resumen[p.severidad === 'error' ? 'errores' : p.severidad === 'aviso' ? 'avisos' : 'info']++
  return { problemas, salas, resumen }
}

/** Letreros de tienda 5331-5386 (doodads «… shop sign», «tavern sign», «depot sign»…). */
export const LETREROS_TIENDA = new Set(Array.from({ length: 5386 - 5331 + 1 }, (_, i) => 5331 + i))

/** I19: poste de esquina NE/SO de un edificio sin houseId con el suelo del interior asomando (o flotando en una
 *  planta alta). I20: letrero de tienda colgado en la casilla del muro (en Tibia va en la casilla de fuera). */
export function revisarFachadas(v: VistaMapa, o: OraculoInteriores): ProblemaInterior[] {
  const out: ProblemaInterior[] = []
  const suelo = (t: OtbmTile | undefined) => t?.items.find(i => o.esSuelo(i.id) && !o.esBorde(i.id))?.id
  const muro = (x: number, y: number, z: number) => v.tienePared(v.t(x, y, z))
  const esquinas: Pos[] = [], letreros: Pos[] = []
  for (const t of v.tiles.values()) {
    if (t.z > 7 || t.houseId != null || !v.tienePared(t)) continue
    if (t.items.some(i => LETREROS_TIENDA.has(i.id))) letreros.push({ x: t.x, y: t.y, z: t.z })
    if (v.esPuerta(t)) continue
    const s = suelo(t); if (s == null) continue
    const { x, y, z } = t
    const ne = muro(x - 1, y, z) && muro(x, y + 1, z) && !muro(x + 1, y, z) && !muro(x, y - 1, z)
    const so = muro(x, y - 1, z) && muro(x + 1, y, z) && !muro(x - 1, y, z) && !muro(x, y + 1, z)
    if (!ne && !so) continue
    const fuera = (ne ? [[1, 0], [0, -1]] : [[-1, 0], [0, 1]]).map(([dx, dy]) => suelo(v.t(x + dx, y + dy, z))).filter((id): id is number => id != null && !o.tejado(id))
    if (fuera.includes(s)) continue
    if (!fuera.length && !v.t(x, y, z + 1)) continue
    esquinas.push({ x, y, z })
  }
  if (esquinas.length) out.push({ codigo: 'suelo_fuera_de_muros', regla: 'I19', severidad: 'aviso', interior: 'edificios', mensaje: `${esquinas.length} esquinas NE/SO de edificios (no casas) con el suelo del interior asomando fuera del muro`, posiciones: esquinas.slice(0, 50) })
  if (letreros.length) out.push({ codigo: 'letrero_en_muro', regla: 'I20', severidad: 'aviso', interior: 'edificios', mensaje: `${letreros.length} letreros de tienda colgados en la casilla del muro (van fuera: al sur de un muro horizontal o al este de uno vertical)`, posiciones: letreros })
  return out
}
