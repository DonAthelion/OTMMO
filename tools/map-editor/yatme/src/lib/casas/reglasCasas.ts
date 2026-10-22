// OT-MMO — Reglas de viviendas (vault: OT-MMO/mapas/reglas-casas.md). Módulo PURO: sin DOM, sin fs, sin pixi.
// Lo usan el editor (modo diagnóstico, src/components/HouseDiagnosticsPanel.tsx) y los scripts de construcción
// (tools/map-editor/scripts/validar_casas.mts, rehacer_vigilia.mts). Todo lo que se mide aquí se apoya en lo que
// Canary 3.6.1 hace de verdad (ver la nota casas-implementacion.md del vault):
//   - Una casa = las casillas OTBM_HOUSETILE con su houseId (iomap.cpp → Houses::addHouse).
//   - houses.xml solo aporta nombre, entrada (entryx/y/z), rent, size, townid, clientid, guildhall y beds; si una casa
//     del XML no tiene casillas en el mapa, Houses::loadHousesXML se corta ahí (Map::loadMap no mira el resultado): las
//     casas que vienen DETRÁS en el XML se quedan sin nombre, salida ni alquiler.
//   - Puerta de casa = objeto type="door" sobre casilla de casa con doorId (OTBM_ATTR_HOUSEDOORID, u8) ≠ 0
//     (HouseTile::updateHouse → House::addDoor). Las listas de acceso van por doorId: deben ser únicos en la casa.
//   - A los expulsados (aleta som / house kick) se les lleva a la entrada; !buyhouse (apagado mientras
//     toggleCyclopediaHouseAuction = true, como en deploy/server/config.lua) exige estar en ella mirando a la casa.
//   - Canary descarta al cargar los objetos movibles de casillas de casa (y no carga camas ni papeleras del mapa).
//   - Cambios de piso: Tile::queryDestination (floorchange down / north / south / east / west / southalt / eastalt).
import type { OtbmTile, OtbmTown } from '../otbm'
import type { HouseData } from '../sidecars'

// ── Tipos públicos ───────────────────────────────────────────────────────────────────────────────────────────

export interface Pos { x: number; y: number; z: number }
export type Severidad = 'error' | 'aviso' | 'info'

/** Códigos estables (los usan el editor, el CLI y los constructores). */
export type CodigoProblema =
  | 'id_duplicado' | 'nombre_duplicado' | 'clientid_duplicado' | 'doorid_duplicado' | 'uniqueid_duplicado'
  | 'casa_sin_casillas' | 'casilla_sin_registro'
  | 'town_inexistente'
  | 'sin_salida' | 'salida_invalida'
  | 'sin_puerta' | 'puerta_sin_conexion' | 'puerta_sin_doorid' | 'puerta_fuera_de_casa' | 'puerta_pared_distinta'
  | 'privado_compartido' | 'sin_acceso_publico'
  | 'escalera_rota' | 'escalera_ajena'
  | 'habitacion_inaccesible' | 'casilla_casa_bloqueada'
  | 'pared_incompleta' | 'cierre_sin_pared'
  | 'tejado_flotante' | 'tejado_incompleto' | 'tejado_mixto'
  | 'superposicion' | 'planta_sin_apoyo'
  | 'metadatos_incompletos' | 'size_distinto'
  | 'objeto_inexistente' | 'objeto_sin_items_xml' | 'objeto_movible_en_casa' | 'cama_en_mapa'
  | 'ventana_mal_puesta' | 'reborde_viejo' | 'suelo_en_esquina'
  | 'categoria_fuera_de_rango' | 'gremios_concentrados'

export interface Problema {
  codigo: CodigoProblema
  /** Regla del documento normativo («R15», «R3/R15»…). */
  regla: string
  severidad: Severidad
  casa?: number
  mensaje: string
  /** Casillas a resaltar (la primera es la principal: «ir a»). */
  posiciones: Pos[]
}

/** Lo que el validador necesita saber de cada id de objeto. Se construye con crearOraculo(). */
export interface OraculoObjetos {
  existe(id: number): boolean            // tiene apariencia (appearances.dat del cliente)
  enItemsXml(id: number): boolean        // aparece en el items.xml del servidor
  esSuelo(id: number): boolean           // flag bank (ground)
  bloquea(id: number): boolean           // flag unpass
  movible(id: number): boolean           // sin flag unmove (Canary: iType.movable)
  tipo(id: number): string | undefined   // items.xml type: door, bed, ladder, teleport, trashholder…
  cambioPiso(id: number): string | undefined
  esPared(id: number): boolean           // pieza de walls.xml (paredes, puertas y ventanas)
  esVentana(id: number): boolean         // puerta de walls.xml de tipo window / hatch window
  brochaPared(id: number): string | undefined
  /** Material del tejado si el id es suelo de un pincel «… roof» de grounds.xml. */
  tejado(id: number): string | undefined
  /** Pincel de suelo (grounds.xml) del id, si es suelo de pincel. */
  brochaSuelo(id: number): string | undefined
  /** Si el id es pieza de un borde exterior: los pinceles de suelo que lo ponen (grass, sand…). */
  duenosBorde(id: number): string[] | undefined
}

/** Metadatos ampliados nuestros (Regla 12), en <mapa>-casas.json junto al mapa. Canary no los lee. */
export interface MetaCasa {
  categoria?: Categoria
  tipo?: 'residencial' | 'gremio'
  estado?: 'libre' | 'alquilada' | 'reservada' | 'bloqueada'
  acceso?: 'privada' | 'gremio' | 'publica'
  estilo?: string
  barrio?: string
  /** Regla 16: una casa tocada a mano no la regenera ningún constructor automático. */
  editadaAMano?: boolean
  origen?: string
  precioManual?: number | null
  notas?: string
  [extra: string]: unknown
}
export interface MetadatosCasas {
  version: 1
  mapa?: string
  casas: Record<string, MetaCasa>
}
export const CAMPOS_META_OBLIGATORIOS = ['categoria', 'tipo', 'estado', 'acceso'] as const

export interface ContextoCasas {
  tiles: Map<string, OtbmTile>
  casas: HouseData[]
  pueblos: OtbmTown[]
  objetos: OraculoObjetos
  /** Metadatos ampliados; si falta, se informa una sola vez (no un error por casa). */
  meta?: MetadatosCasas | null
  /** Revisar objetos de TODO el mapa (no solo de las casas). Por defecto true. */
  objetosDeTodoElMapa?: boolean
}

// ── Regla 2: categorías por área ─────────────────────────────────────────────────────────────────────────────

export type Categoria = 'habitacion' | 'pequena' | 'mediana' | 'grande' | 'mansion' | 'gremio'
export const CATEGORIAS: { id: Categoria; nombre: string; min: number; max: number }[] = [
  { id: 'habitacion', nombre: 'Habitación o apartamento', min: 9, max: 20 },
  { id: 'pequena', nombre: 'Casa pequeña', min: 20, max: 35 },
  { id: 'mediana', nombre: 'Casa mediana', min: 36, max: 65 },
  { id: 'grande', nombre: 'Casa grande', min: 66, max: 110 },
  { id: 'mansion', nombre: 'Mansión', min: 111, max: 200 },
  { id: 'gremio', nombre: 'Guild House', min: 120, max: Infinity },
]
/** Categoría orientativa por área transitable (las Guild Houses van por el flag guildhall, no por área). */
export function categoriaPorArea(area: number, gremio = false): Categoria {
  if (gremio) return 'gremio'
  if (area <= 20) return 'habitacion'
  if (area <= 35) return 'pequena'
  if (area <= 65) return 'mediana'
  if (area <= 110) return 'grande'
  return 'mansion'
}
export const nombreCategoria = (c: Categoria) => CATEGORIAS.find(k => k.id === c)?.nombre ?? c

// ── Utilidades de casilla ────────────────────────────────────────────────────────────────────────────────────

const clave = (x: number, y: number, z: number) => `${x},${y},${z}`
const N4: [number, number][] = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const N8: [number, number][] = [...N4, [1, 1], [1, -1], [-1, 1], [-1, -1]]
const P = (x: number, y: number, z: number): Pos => ({ x, y, z })
const NATURALES = new Set(['grass', 'sand', 'snow', 'dirt'])
const fmt = (p: Pos) => `(${p.x}, ${p.y}, ${p.z})`

export class VistaMapa {
  readonly tiles: Map<string, OtbmTile>
  readonly o: OraculoObjetos
  constructor(tiles: Map<string, OtbmTile>, o: OraculoObjetos) { this.tiles = tiles; this.o = o }
  t(x: number, y: number, z: number) { return this.tiles.get(clave(x, y, z)) }
  tieneSuelo(t: OtbmTile | undefined) { return !!t && t.items.some(i => this.o.esSuelo(i.id)) }
  esPuerta(t: OtbmTile | undefined) { return !!t && t.items.some(i => this.o.tipo(i.id) === 'door') }
  tienePared(t: OtbmTile | undefined) { return !!t && t.items.some(i => this.o.esPared(i.id)) }
  tieneVentana(t: OtbmTile | undefined) { return !!t && t.items.some(i => this.o.esVentana(i.id)) }
  cambio(t: OtbmTile | undefined): string | undefined {
    if (!t) return undefined
    for (const i of t.items) { const c = this.o.cambioPiso(i.id); if (c) return c }
    return undefined
  }
  tejado(t: OtbmTile | undefined): string | undefined {
    if (!t) return undefined
    for (const i of t.items) { const m = this.o.tejado(i.id); if (m) return m }
    return undefined
  }
  private cacheTransitable = new Map<OtbmTile, boolean>()
  /** Se puede pisar (las puertas cuentan como pisables: se abren al usarlas). Memorizado por validación. */
  transitable(t: OtbmTile | undefined): boolean {
    if (!t) return false
    let v = this.cacheTransitable.get(t)
    if (v === undefined) {
      v = this.tieneSuelo(t) && !t.items.some(i => this.o.bloquea(i.id) && this.o.tipo(i.id) !== 'door')
      this.cacheTransitable.set(t, v)
    }
    return v
  }
  transitableEn(x: number, y: number, z: number) { return this.transitable(this.t(x, y, z)) }
  /** Destino al pisar una casilla con cambio de piso (Tile::queryDestination de Canary). null = sin cambio. */
  destinoCambio(x: number, y: number, z: number): Pos | null {
    const c = this.cambio(this.t(x, y, z))
    if (!c) return null
    if (c === 'down') {
      const dz = z + 1
      let dx = x, dy = y
      if (this.cambio(this.t(x, y - 1, dz)) === 'southalt') return P(x, y - 2, dz)
      if (this.cambio(this.t(x - 1, y, dz)) === 'eastalt') return P(x - 2, y, dz)
      const abajo = this.cambio(this.t(x, y, dz))
      if (abajo === 'north') dy++
      if (abajo === 'south') dy--
      if (abajo === 'southalt') dy -= 2
      if (abajo === 'east') dx--
      if (abajo === 'eastalt') dx -= 2
      if (abajo === 'west') dx++
      return P(dx, dy, dz)
    }
    const d: Record<string, [number, number]> = { north: [0, -1], south: [0, 1], east: [1, 0], west: [-1, 0], southalt: [0, 2], eastalt: [2, 0] }
    const v = d[c]
    return v ? P(x + v[0], y + v[1], z - 1) : null
  }
  /** Escalera de mano (items.xml type="ladder"): se usa desde al lado y deja en (x, y+1, z-1) (Position:moveUpstairs). */
  destinoEscaleraMano(x: number, y: number, z: number): Pos | null {
    const t = this.t(x, y, z)
    if (!t || t.items.length < 2) return null   // una escalera de mano va sobre un suelo
    return t.items.some(i => this.o.tipo(i.id) === 'ladder') ? P(x, y + 1, z - 1) : null
  }
  teletransporte(x: number, y: number, z: number): Pos | null {
    const t = this.t(x, y, z)
    const it = t?.items.find(i => i.teleportDestination)
    return it?.teleportDestination ? { ...it.teleportDestination } : null
  }
}

// ── Datos derivados por casa ─────────────────────────────────────────────────────────────────────────────────

export interface InfoCasa {
  id: number
  datos?: HouseData
  casillas: OtbmTile[]
  plantas: number[]                     // z de mayor a menor (7, 6, 5…)
  areaPorPlanta: Record<number, number> // casillas transitables sin la puerta ni los cambios de piso
  area: number
  puertas: { pos: Pos; doorId: number; itemId: number }[]
  categoria: Categoria
  caja: { x0: number; y0: number; x1: number; y1: number }
}

export function indexarCasas(ctx: ContextoCasas, vista = new VistaMapa(ctx.tiles, ctx.objetos)): Map<number, InfoCasa> {
  const porId = new Map<number, InfoCasa>()
  const datos = new Map(ctx.casas.map(h => [h.id, h]))
  for (const t of ctx.tiles.values()) {
    if (t.houseId == null) continue
    let c = porId.get(t.houseId)
    if (!c) {
      c = { id: t.houseId, datos: datos.get(t.houseId), casillas: [], plantas: [], areaPorPlanta: {}, area: 0, puertas: [], categoria: 'habitacion', caja: { x0: t.x, y0: t.y, x1: t.x, y1: t.y } }
      porId.set(t.houseId, c)
    }
    c.casillas.push(t)
    c.caja.x0 = Math.min(c.caja.x0, t.x); c.caja.y0 = Math.min(c.caja.y0, t.y)
    c.caja.x1 = Math.max(c.caja.x1, t.x); c.caja.y1 = Math.max(c.caja.y1, t.y)
    for (const i of t.items) if (vista.o.tipo(i.id) === 'door') c.puertas.push({ pos: P(t.x, t.y, t.z), doorId: i.houseDoorId ?? 0, itemId: i.id })
    const esPuerta = vista.esPuerta(t)
    if (!esPuerta && !vista.cambio(t) && vista.transitable(t)) c.areaPorPlanta[t.z] = (c.areaPorPlanta[t.z] ?? 0) + 1
  }
  for (const c of porId.values()) {
    c.plantas = [...new Set(c.casillas.map(t => t.z))].sort((a, b) => b - a)
    c.area = Object.values(c.areaPorPlanta).reduce((a, b) => a + b, 0)
    c.categoria = categoriaPorArea(c.area, !!c.datos?.guildhall)
  }
  return porId
}

/** Área transitable de una casa por planta (Regla 2: tiles interiores transitables, sin puerta ni escaleras). */
export function areaTransitable(ctx: ContextoCasas, houseId: number): { porPlanta: Record<number, number>; total: number } {
  const c = indexarCasas(ctx).get(houseId)
  return { porPlanta: c?.areaPorPlanta ?? {}, total: c?.area ?? 0 }
}

// ── Red pública: casillas alcanzables a pie desde los templos sin pisar casas ────────────────────────────────

export function redPublica(vista: VistaMapa, origenes: Pos[], objetivos?: Pos[]): Set<string> {
  const visto = new Set<string>()
  const faltan = new Set((objetivos ?? []).map(p => clave(p.x, p.y, p.z)))
  const hayObjetivos = faltan.size > 0
  const cola: Pos[] = []
  const meter = (p: Pos) => {
    const k = clave(p.x, p.y, p.z)
    if (visto.has(k)) return
    const t = vista.t(p.x, p.y, p.z)
    if (!t || t.houseId != null) return
    if (!vista.transitable(t) && !vista.cambio(t)) return
    visto.add(k); cola.push(p); faltan.delete(k)
  }
  for (const o of origenes) meter(o)
  for (let i = 0; i < cola.length; i++) {
    if (hayObjetivos && faltan.size === 0) break   // ya se llegó a todas las salidas pedidas
    const { x, y, z } = cola[i]
    const salto = vista.destinoCambio(x, y, z) ?? vista.teletransporte(x, y, z)
    if (salto) { meter(salto); continue }   // al pisarla te mueve: no se queda uno ahí
    for (const [dx, dy] of N8) {
      meter(P(x + dx, y + dy, z))
      const e = vista.destinoEscaleraMano(x + dx, y + dy, z)
      if (e) meter(e)
    }
  }
  return visto
}

// ── Validación completa (Regla 15) ───────────────────────────────────────────────────────────────────────────

export interface ResultadoValidacion {
  problemas: Problema[]
  casas: Map<number, InfoCasa>
  resumen: { casas: number; errores: number; avisos: number; info: number; casasConErrores: number }
}

export function validarCasas(ctx: ContextoCasas, opciones: { soloCasas?: number[] } = {}): ResultadoValidacion {
  const vista = new VistaMapa(ctx.tiles, ctx.objetos)
  const o = ctx.objetos
  const casas = indexarCasas(ctx, vista)
  const problemas: Problema[] = []
  const filtro = opciones.soloCasas ? new Set(opciones.soloCasas) : null
  const add = (p: Problema) => { if (!filtro || p.casa == null || filtro.has(p.casa)) problemas.push(p) }
  const nombre = (id: number) => { const d = casas.get(id)?.datos ?? ctx.casas.find(h => h.id === id); return d?.name ? `casa ${id} «${d.name}»` : `casa ${id}` }
  const centro = (c: InfoCasa): Pos => { const t = c.casillas[0]; return P(t.x, t.y, t.z) }

  // 1. IDs duplicados (houses.xml, doorId por casa, uniqueId en todo el mapa) — R15 / R17
  const vistos = new Map<number, number>()
  for (const h of ctx.casas) vistos.set(h.id, (vistos.get(h.id) ?? 0) + 1)
  for (const [id, n] of vistos) if (n > 1) add({ codigo: 'id_duplicado', regla: 'R15/R17', severidad: 'error', casa: id, mensaje: `houseid ${id} aparece ${n} veces en houses.xml (dos registros para las mismas casillas)`, posiciones: casas.get(id) ? [centro(casas.get(id)!)] : [] })
  const porNombre = new Map<string, number[]>()
  for (const h of ctx.casas) if (h.name) porNombre.set(h.name.trim().toLowerCase(), [...(porNombre.get(h.name.trim().toLowerCase()) ?? []), h.id])
  for (const ids of porNombre.values()) if (ids.length > 1) for (const id of ids) add({ codigo: 'nombre_duplicado', regla: 'R1/R15', severidad: 'aviso', casa: id, mensaje: `${nombre(id)}: el nombre se repite en las casas ${ids.join(', ')}`, posiciones: casas.get(id) ? [centro(casas.get(id)!)] : [] })
  const porCliente = new Map<number, number[]>()
  for (const h of ctx.casas) if (h.clientId) porCliente.set(h.clientId, [...(porCliente.get(h.clientId) ?? []), h.id])
  for (const [cid, ids] of porCliente) if (ids.length > 1) for (const id of ids) add({ codigo: 'clientid_duplicado', regla: 'R15/R17', severidad: 'error', casa: id, mensaje: `${nombre(id)}: clientid ${cid} repetido en ${ids.join(', ')} (Houses::addHouseClientId solo guarda uno)`, posiciones: [] })
  const unicos = new Map<number, Pos[]>()
  for (const t of ctx.tiles.values()) for (const i of t.items) if (i.uniqueId) unicos.set(i.uniqueId, [...(unicos.get(i.uniqueId) ?? []), P(t.x, t.y, t.z)])
  for (const [uid, ps] of unicos) if (ps.length > 1) add({ codigo: 'uniqueid_duplicado', regla: 'R17', severidad: 'error', mensaje: `uniqueId ${uid} repetido ${ps.length} veces`, posiciones: ps })

  // 2. Registro: casas del XML sin casillas (Canary no carga el mapa) y casillas de casas sin registro
  const registradas = new Set(ctx.casas.map(h => h.id))
  for (const h of ctx.casas) if (!casas.has(h.id)) add({ codigo: 'casa_sin_casillas', regla: 'R12/R17', severidad: 'error', casa: h.id, mensaje: `${nombre(h.id)} está en houses.xml pero no tiene casillas en el mapa: Houses::loadHousesXML se corta ahí y las casas que van detrás en el XML quedan sin nombre ni salida`, posiciones: h.entryX ? [P(h.entryX, h.entryY, h.entryZ)] : [] })
  for (const c of casas.values()) if (!registradas.has(c.id)) add({ codigo: 'casilla_sin_registro', regla: 'R12/R15', severidad: 'error', casa: c.id, mensaje: `houseId ${c.id} en ${c.casillas.length} casillas sin entrada en houses.xml (casa sin nombre ni salida)`, posiciones: c.casillas.map(t => P(t.x, t.y, t.z)) })

  // 3. Town inexistente y metadatos (R12)
  const pueblos = new Set(ctx.pueblos.map(t => t.id))
  for (const h of ctx.casas) {
    const c = casas.get(h.id)
    const pos = c ? [centro(c)] : []
    if (!pueblos.has(h.townId)) add({ codigo: 'town_inexistente', regla: 'R12/R15', severidad: 'error', casa: h.id, mensaje: `${nombre(h.id)}: townid ${h.townId} no existe (pueblos del mapa: ${[...pueblos].join(', ') || 'ninguno'}); el alquiler no se cobra (Houses::payHouses)`, posiciones: pos })
    const faltan: string[] = []
    if (!h.name?.trim()) faltan.push('nombre')
    if (!h.rent) faltan.push('rent')
    if (!h.size) faltan.push('size')
    if (faltan.length) add({ codigo: 'metadatos_incompletos', regla: 'R12/R15', severidad: 'aviso', casa: h.id, mensaje: `${nombre(h.id)}: houses.xml sin ${faltan.join(', ')}`, posiciones: pos })
    if (c && h.size && Math.abs(h.size - c.area) > Math.max(2, c.area * 0.1)) add({ codigo: 'size_distinto', regla: 'R12/R13', severidad: 'info', casa: h.id, mensaje: `${nombre(h.id)}: size=${h.size} en houses.xml, área transitable medida ${c.area} (el precio de Canary es housePriceEachSQM × size)`, posiciones: pos })
  }
  if (ctx.meta === undefined || ctx.meta === null) {
    add({ codigo: 'metadatos_incompletos', regla: 'R12', severidad: 'info', mensaje: `No hay archivo de metadatos ampliados (<mapa>-casas.json): categoría, estado, tipo y reglas de acceso no están guardados (se calculan al vuelo)`, posiciones: [] })
  } else {
    for (const h of ctx.casas) {
      const m = ctx.meta.casas[String(h.id)]
      const faltan = CAMPOS_META_OBLIGATORIOS.filter(k => m?.[k] == null)
      if (faltan.length) add({ codigo: 'metadatos_incompletos', regla: 'R12/R15', severidad: 'aviso', casa: h.id, mensaje: `${nombre(h.id)}: metadatos ampliados sin ${faltan.join(', ')}`, posiciones: casas.get(h.id) ? [centro(casas.get(h.id)!)] : [] })
      if (m?.tipo === 'gremio' && !h.guildhall) add({ codigo: 'metadatos_incompletos', regla: 'R11/R12', severidad: 'aviso', casa: h.id, mensaje: `${nombre(h.id)}: tipo «gremio» en los metadatos pero guildhall=false en houses.xml`, posiciones: [] })
      const c = casas.get(h.id)
      if (m?.categoria && c) {
        const k = CATEGORIAS.find(q => q.id === m.categoria)
        if (k && (c.area < k.min || c.area > k.max)) add({ codigo: 'categoria_fuera_de_rango', regla: 'R2', severidad: 'aviso', casa: h.id, mensaje: `${nombre(h.id)}: categoría «${k.nombre}» (${k.min}–${k.max}) con ${c.area} tiles transitables`, posiciones: [centro(c)] })
      }
    }
  }

  // 4. Red pública (desde los templos, sin atravesar casas) — R3
  const origenes = ctx.pueblos.map(t => P(t.templeX, t.templeY, t.templeZ))
  const publica = redPublica(vista, origenes, ctx.casas.filter(h => h.entryX || h.entryY).map(h => P(h.entryX, h.entryY, h.entryZ)))

  // 5. Por casa: salida, puertas, accesibilidad interior, cierres, escaleras, plantas, tejado, objetos
  for (const c of casas.values()) {
    if (filtro && !filtro.has(c.id)) continue
    const h = c.datos
    const deLaCasa = (x: number, y: number, z: number) => vista.t(x, y, z)?.houseId === c.id

    // 5.1 Salida (entry) — R3/R12/R15
    if (h) {
      const e = P(h.entryX, h.entryY, h.entryZ)
      if (!h.entryX && !h.entryY && !h.entryZ) add({ codigo: 'sin_salida', regla: 'R12/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: sin salida configurada (entryx/y/z = 0)`, posiciones: [centro(c)] })
      else {
        const te = vista.t(e.x, e.y, e.z)
        const motivos: string[] = []
        if (!te) motivos.push('no hay casilla')
        else {
          if (te.houseId != null) motivos.push(te.houseId === c.id ? 'está dentro de la propia casa' : `está dentro de la casa ${te.houseId}`)
          if (!vista.transitable(te)) motivos.push('no es transitable')
          if (vista.cambio(te)) motivos.push('es un cambio de piso')
        }
        const frenteAPuerta = N4.some(([dx, dy]) => { const t = vista.t(e.x + dx, e.y + dy, e.z); return t?.houseId === c.id && vista.esPuerta(t) })
        const frenteACasa = N4.some(([dx, dy]) => deLaCasa(e.x + dx, e.y + dy, e.z))
        if (!frenteACasa) motivos.push('no toca ninguna casilla de la casa (la salida debe estar delante de la puerta)')
        else if (!frenteAPuerta) motivos.push('no está frente a la puerta de la casa')
        if (motivos.length) add({ codigo: 'salida_invalida', regla: 'R3/R5/R15', severidad: motivos.length === 1 && !frenteAPuerta && frenteACasa ? 'aviso' : 'error', casa: c.id, mensaje: `${nombre(c.id)}: salida ${fmt(e)} ${motivos.join('; ')}`, posiciones: [e] })
        else if (!publica.has(clave(e.x, e.y, e.z))) add({ codigo: 'sin_acceso_publico', regla: 'R3/R10/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: la salida ${fmt(e)} no se alcanza desde el templo sin atravesar otras casas`, posiciones: [e] })
      }
    }

    // 5.2 Puertas — R5/R15
    const conId = c.puertas.filter(p => p.doorId > 0)
    if (!conId.length) add({ codigo: 'sin_puerta', regla: 'R3/R5/R15', severidad: 'error', casa: c.id, mensaje: c.puertas.length ? `${nombre(c.id)}: tiene puertas pero ninguna con doorId (Canary no la registra como puerta de la casa: sin listas de acceso)` : `${nombre(c.id)}: sin ninguna puerta sobre casillas de la casa`, posiciones: [centro(c)] })
    const porDoorId = new Map<number, Pos[]>()
    for (const p of conId) porDoorId.set(p.doorId, [...(porDoorId.get(p.doorId) ?? []), p.pos])
    for (const [d, ps] of porDoorId) if (ps.length > 1) add({ codigo: 'doorid_duplicado', regla: 'R5/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: doorId ${d} en ${ps.length} puertas (House::getDoorByNumber solo devuelve la primera)`, posiciones: ps })
    for (const p of c.puertas) {
      const { x, y, z } = p.pos
      // Lados opuestos: uno dentro (de la casa, transitable) y otro fuera (transitable, fuera de la casa) — o
      // puerta interior entre dos estancias de la misma casa. Los lados perpendiculares, pared.
      let eje: [number, number] | null = null, exterior = false
      for (const [dx, dy] of [[1, 0], [0, 1]] as [number, number][]) {
        const a = vista.t(x + dx, y + dy, z), b = vista.t(x - dx, y - dy, z)
        const ta = vista.transitable(a) || !!vista.cambio(a), tb = vista.transitable(b) || !!vista.cambio(b)
        if (!ta || !tb) continue
        const da = a!.houseId === c.id, db = b!.houseId === c.id
        if (!da && !db) continue
        eje = [dx, dy]; exterior = da !== db
        break
      }
      if (!eje) { add({ codigo: 'puerta_sin_conexion', regla: 'R5/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: la puerta ${fmt(p.pos)} no une dos casillas transitables opuestas (da a una pared, al vacío o a otra propiedad)`, posiciones: [p.pos] }); continue }
      const l1 = vista.t(x + eje[1], y + eje[0], z), l2 = vista.t(x - eje[1], y - eje[0], z)
      if (!vista.tienePared(l1) || !vista.tienePared(l2)) add({ codigo: 'puerta_sin_conexion', regla: 'R5', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: la puerta ${fmt(p.pos)} no está entre dos paredes (orientación o muro incompleto)`, posiciones: [p.pos] })
      const bp = o.brochaPared(p.itemId)
      const bl = [l1, l2].flatMap(t => (t?.items ?? []).map(i => o.brochaPared(i.id)).filter((n): n is string => !!n))
      if (bp && bl.length && !bl.includes(bp)) add({ codigo: 'puerta_pared_distinta', regla: 'R5', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: la puerta ${fmt(p.pos)} es de «${bp}» y la pared de al lado de «${bl[0]}»`, posiciones: [p.pos] })
      if (p.doorId > 0 && !exterior) add({ codigo: 'puerta_sin_conexion', regla: 'R5', severidad: 'info', casa: c.id, mensaje: `${nombre(c.id)}: la puerta ${fmt(p.pos)} (doorId ${p.doorId}) es interior: no da fuera de la casa`, posiciones: [p.pos] })
      if (p.doorId === 0 && exterior) add({ codigo: 'puerta_sin_doorid', regla: 'R5', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: la puerta exterior ${fmt(p.pos)} no tiene doorId (cualquiera la abre; no entra en «aleta sio»)`, posiciones: [p.pos] })
    }

    // 5.3 Recorrido interior desde las puertas: habitaciones inaccesibles y escaleras — R7/R15
    const inicio = c.puertas.map(p => p.pos)
    if (!inicio.length && h) for (const [dx, dy] of N4) if (deLaCasa(h.entryX + dx, h.entryY + dy, h.entryZ)) inicio.push(P(h.entryX + dx, h.entryY + dy, h.entryZ))
    const alcanzada = new Set<string>()
    const cola: Pos[] = []
    const visitar = (p: Pos) => { const k = clave(p.x, p.y, p.z); if (!alcanzada.has(k)) { alcanzada.add(k); cola.push(p) } }
    for (const p of inicio) visitar(p)
    const rotas = new Map<string, Problema>()
    for (let i = 0; i < cola.length; i++) {
      const { x, y, z } = cola[i]
      const d = vista.destinoCambio(x, y, z)
      if (d) {
        const td = vista.t(d.x, d.y, d.z)
        const k = clave(x, y, z)
        if (!td || (!vista.transitable(td) && !vista.cambio(td))) rotas.set(k, { codigo: 'escalera_rota', regla: 'R7/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: el cambio de piso ${fmt(P(x, y, z))} lleva a ${fmt(d)}, que ${td ? 'no es transitable' : 'no existe'}`, posiciones: [P(x, y, z), d] })
        else if (td.houseId !== c.id) rotas.set(k, { codigo: 'escalera_ajena', regla: 'R7/R10', severidad: td.houseId != null ? 'error' : 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: el cambio de piso ${fmt(P(x, y, z))} sale a ${fmt(d)}, ${td.houseId != null ? `de la casa ${td.houseId}` : 'fuera de la casa'}`, posiciones: [P(x, y, z), d] })
        else visitar(d)
        continue
      }
      for (const [dx, dy] of N8) {
        const t = vista.t(x + dx, y + dy, z)
        if (t?.houseId !== c.id) continue
        if (vista.transitable(t) || vista.cambio(t)) visitar(P(t.x, t.y, t.z))
        const e = vista.destinoEscaleraMano(t.x, t.y, t.z)
        if (e && deLaCasa(e.x, e.y, e.z)) visitar(e)
      }
    }
    for (const p of rotas.values()) add(p)
    const sueltas: Pos[] = [], bloqueadasPared: Pos[] = []
    for (const t of c.casillas) {
      const k = clave(t.x, t.y, t.z)
      if (vista.transitable(t) || vista.cambio(t)) { if (!alcanzada.has(k)) sueltas.push(P(t.x, t.y, t.z)) }
      else if (!vista.esPuerta(t) && vista.tienePared(t)) bloqueadasPared.push(P(t.x, t.y, t.z))
    }
    if (sueltas.length) add({ codigo: 'habitacion_inaccesible', regla: 'R4/R7/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: ${sueltas.length} casilla(s) de la casa no se alcanzan desde su puerta${inicio.length ? '' : ' (no hay puerta)'}`, posiciones: sueltas })
    if (bloqueadasPared.length) add({ codigo: 'casilla_casa_bloqueada', regla: 'R12/R15', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${bloqueadasPared.length} casilla(s) de pared marcadas como casa (las paredes no deben ser casa; inflan el registro)`, posiciones: bloqueadasPared })

    // 5.4 Cierres: interior que se toca con la calle u otra casa sin pared — R3/R10/R15
    const fugas: Pos[] = [], compartidas = new Map<number, Pos[]>(), sinPared: Pos[] = []
    for (const t of c.casillas) {
      if (vista.esPuerta(t) || (!vista.transitable(t) && !vista.cambio(t))) continue
      for (const [dx, dy] of N8) {
        const n = vista.t(t.x + dx, t.y + dy, t.z)
        if (n?.houseId === c.id) continue
        const diagonal = dx !== 0 && dy !== 0
        if (n && vista.transitable(n)) {
          if (n.houseId != null) compartidas.set(n.houseId, [...(compartidas.get(n.houseId) ?? []), P(t.x, t.y, t.z), P(n.x, n.y, n.z)])
          else fugas.push(P(n.x, n.y, n.z))
        } else if (!diagonal && !vista.tienePared(n) && !(n && vista.esPuerta(n))) sinPared.push(P(t.x + dx, t.y + dy, t.z))
      }
    }
    if (fugas.length) add({ codigo: 'pared_incompleta', regla: 'R3/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: el interior se toca con ${dedupe(fugas).length} casilla(s) transitables de fuera sin pared ni puerta (se entra sin pasar por la puerta)`, posiciones: dedupe(fugas) })
    for (const [otra, ps] of compartidas) add({ codigo: 'privado_compartido', regla: 'R10/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)} y casa ${otra} se tocan sin pared: el espacio privado queda compartido`, posiciones: dedupe(ps) })
    if (sinPared.length) add({ codigo: 'cierre_sin_pared', regla: 'R8/R15', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${dedupe(sinPared).length} borde(s) del interior sin pared (cerrados por vacío, roca u objetos)`, posiciones: dedupe(sinPared) })

    // 5.5 Plantas superiores sobre algo construido — R7
    const zMax = c.plantas[0]
    const volada: Pos[] = []
    for (const t of c.casillas) {
      if (t.z === zMax) continue
      const abajo = vista.t(t.x, t.y, t.z + 1)
      if (!abajo) { volada.push(P(t.x, t.y, t.z)); continue }
      if (abajo.houseId != null || vista.tienePared(abajo) || !vista.transitable(abajo)) continue
      if (!entreMuros(vista, t.x, t.y, t.z)) volada.push(P(t.x, t.y, t.z))
    }
    if (volada.length) add({ codigo: 'planta_sin_apoyo', regla: 'R7', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${volada.length} casilla(s) de planta alta sin construcción debajo`, posiciones: volada })

    // 5.6 Tejado: toda casilla de la casa (y sus paredes) con algo encima; un solo material — R8
    const huella = new Map<string, Pos>()
    for (const t of c.casillas) {
      huella.set(clave(t.x, t.y, t.z), P(t.x, t.y, t.z))
      // paredes pegadas por los lados (las esquinas son postes: pueden no llevar suelo encima)
      for (const [dx, dy] of N4) { const n = vista.t(t.x + dx, t.y + dy, t.z); if (n && n.houseId == null && vista.tienePared(n)) huella.set(clave(n.x, n.y, n.z), P(n.x, n.y, n.z)) }
    }
    const sinTecho: Pos[] = []
    const materiales = new Map<string, Pos[]>()
    for (const p of huella.values()) {
      const arriba = vista.t(p.x, p.y, p.z - 1)
      // cubre: suelo (tejado o planta) o una pieza de borde de tejado (en Tibia la fila norte y la columna oeste
      // del edificio llevan solo el borde del tejado, sin suelo)
      const bordeTejado = !!arriba?.items.some(i => o.duenosBorde(i.id)?.some(b => /\broof\b/.test(b)))
      if (!vista.tieneSuelo(arriba) && !bordeTejado) sinTecho.push(P(p.x, p.y, p.z - 1))
      const m = vista.tejado(arriba)
      if (m) materiales.set(m, [...(materiales.get(m) ?? []), P(p.x, p.y, p.z - 1)])
    }
    if (sinTecho.length) add({ codigo: 'tejado_incompleto', regla: 'R8/R15', severidad: sinTecho.length > huella.size / 2 ? 'error' : 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${sinTecho.length} de ${huella.size} casillas (interior y muros) sin tejado ni planta encima`, posiciones: sinTecho })
    if (materiales.size > 1) {
      const lista = [...materiales].sort((a, b) => b[1].length - a[1].length)
      add({ codigo: 'tejado_mixto', regla: 'R8', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: tejado con ${lista.map(([m, ps]) => `${m} (${ps.length})`).join(', ')}`, posiciones: lista.slice(1).flatMap(([, ps]) => ps) })
    }

    // 5.7 Ventanas: hacia la calle o un patio, no contra una pared ni dentro de otra propiedad — R6
    const malas: Pos[] = []
    const ventanasVistas = new Set<string>()
    for (const t of c.casillas) for (const [dx, dy] of N4) {
      const w = vista.t(t.x + dx, t.y + dy, t.z)
      if (!w || !vista.tieneVentana(w) || ventanasVistas.has(clave(w.x, w.y, w.z))) continue
      ventanasVistas.add(clave(w.x, w.y, w.z))
      const fuera = vista.t(w.x + dx, w.y + dy, w.z)
      if (fuera && ((fuera.houseId != null && fuera.houseId !== c.id) || (vista.tienePared(fuera) && !vista.tieneVentana(fuera)))) malas.push(P(w.x, w.y, w.z))
    }
    if (malas.length) add({ codigo: 'ventana_mal_puesta', regla: 'R6', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${malas.length} ventana(s) que dan contra una pared o a otra propiedad`, posiciones: malas })

    // 5.8 Objetos en casillas de casa — R9/R15
    const movibles: Pos[] = [], camas: Pos[] = []
    for (const t of c.casillas) for (const i of t.items) {
      const tp = o.tipo(i.id)
      if (tp === 'bed') camas.push(P(t.x, t.y, t.z))
      else if (tp !== 'trashholder' && o.existe(i.id) && o.movible(i.id) && !o.esSuelo(i.id)) movibles.push(P(t.x, t.y, t.z))
    }
    if (movibles.length) add({ codigo: 'objeto_movible_en_casa', regla: 'R9/R15', severidad: 'error', casa: c.id, mensaje: `${nombre(c.id)}: ${movibles.length} objeto(s) movibles en la casa: Canary los descarta al cargar`, posiciones: movibles })
    if (camas.length) add({ codigo: 'cama_en_mapa', regla: 'R9', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${camas.length} cama(s) en el mapa: Canary 3.6.1 las ignora en casillas de casa (viven en la BD)`, posiciones: camas })

    // 5.9 «Cuadros que no van ahí»: rebordes de suelo natural pegados a la casa que ya no tienen ese suelo al
    //     lado (quedan al construir encima de la hierba). Vault: mapas/pulido-visual.md, regla P2. — R8/R16
    const viejos: Pos[] = []
    const alrededor = new Set<string>()
    for (const t of c.casillas) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
      const n = vista.t(t.x + dx, t.y + dy, t.z)
      if (!n || n.houseId != null || alrededor.has(clave(n.x, n.y, n.z))) continue
      alrededor.add(clave(n.x, n.y, n.z))
      for (const it of n.items) {
        const d = o.duenosBorde(it.id)
        if (!d || !d.some(b => NATURALES.has(b))) continue
        const hay = N8.some(([ax, ay]) => vista.t(n.x + ax, n.y + ay, n.z)?.items.some(i => { const b = o.brochaSuelo(i.id); return !!b && d.includes(b) }))
        if (!hay) { viejos.push(P(n.x, n.y, n.z)); break }
      }
    }
    if (viejos.length) add({ codigo: 'reborde_viejo', regla: 'R8/R16', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${viejos.length} casilla(s) junto a la casa con reborde de ${'hierba/arena/nieve/tierra'} sin ese suelo al lado (franja que «no va ahí»; la quita pulir_mapa.mts)`, posiciones: viejos })

    // 5.10 «Cuadros que no van ahí» (2): en las esquinas NE y SO de un edificio la pared es solo un poste y deja ver
    //      el suelo de su casilla. Si ese suelo es el del interior (el constructor pintó el rectángulo entero), asoma
    //      un cuadro de tarima fuera de la casa (en una planta alta, flotando sobre la calle). — R8/R14
    const sueloDe = (t: OtbmTile | undefined) => { for (const i of t?.items ?? []) { const b = o.brochaSuelo(i.id); if (b) return b } return undefined }
    const esquinas: Pos[] = []
    const vistas = new Set<string>()
    for (const t of c.casillas) for (const [dx, dy] of [[1, -1], [-1, 1]] as [number, number][]) {
      const w = vista.t(t.x + dx, t.y + dy, t.z)
      if (!w || w.houseId != null || !vista.tienePared(w) || vistas.has(clave(w.x, w.y, w.z))) continue
      vistas.add(clave(w.x, w.y, w.z))
      if (N4.some(([ax, ay]) => vista.t(w.x + ax, w.y + ay, w.z)?.houseId === c.id)) continue   // no es esquina
      // poste: hacia fuera (las dos direcciones contrarias al interior) no sigue ninguna pared (si sigue, es una T)
      if ([vista.t(w.x + dx, w.y, w.z), vista.t(w.x, w.y + dy, w.z)].some(n => n && (vista.tienePared(n) || n.houseId != null))) continue
      const s = sueloDe(w)
      if (!s || s !== sueloDe(t)) continue
      const fuera = N4.map(([ax, ay]) => vista.t(w.x + ax, w.y + ay, w.z)).filter(n => !n || (n.houseId == null && !vista.tienePared(n)))
      if (fuera.some(n => sueloDe(n) !== s)) esquinas.push(P(w.x, w.y, w.z))
    }
    if (esquinas.length) add({ codigo: 'suelo_en_esquina', regla: 'R8/R14', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: ${esquinas.length} esquina(s) con el suelo del interior asomando fuera de la pared (cuadro de tarima suelto)`, posiciones: esquinas })

    // 5.11 Categoría (R2) y Guild House (R11)
    if (h?.guildhall && c.area < 120) add({ codigo: 'categoria_fuera_de_rango', regla: 'R2/R11', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: Guild House con ${c.area} tiles transitables (orientativo: 120 o más)`, posiciones: [centro(c)] })
    if (!h?.guildhall && c.area < 9) add({ codigo: 'categoria_fuera_de_rango', regla: 'R2', severidad: 'aviso', casa: c.id, mensaje: `${nombre(c.id)}: solo ${c.area} tiles transitables (mínimo orientativo: 9)`, posiciones: [centro(c)] })
  }

  // 6. Superposición: cajas de dos casas en la misma planta que se cruzan (más allá de compartir una pared) — R15
  const lista = [...casas.values()]
  for (let i = 0; i < lista.length; i++) for (let j = i + 1; j < lista.length; j++) {
    const a = lista[i], b = lista[j]
    if (filtro && !filtro.has(a.id) && !filtro.has(b.id)) continue
    for (const z of a.plantas) {
      if (!b.plantas.includes(z)) continue
      const ca = cajaPlanta(a, z), cb = cajaPlanta(b, z)
      const x0 = Math.max(ca.x0, cb.x0), x1 = Math.min(ca.x1, cb.x1), y0 = Math.max(ca.y0, cb.y0), y1 = Math.min(ca.y1, cb.y1)
      if (x1 < x0 || y1 < y0) continue
      // casillas de una casa dentro de la caja de la otra
      const dentro = [...a.casillas.filter(t => t.z === z && t.x >= cb.x0 && t.x <= cb.x1 && t.y >= cb.y0 && t.y <= cb.y1), ...b.casillas.filter(t => t.z === z && t.x >= ca.x0 && t.x <= ca.x1 && t.y >= ca.y0 && t.y <= ca.y1)]
      if (dentro.length) add({ codigo: 'superposicion', regla: 'R15', severidad: 'aviso', casa: a.id, mensaje: `casa ${a.id} y casa ${b.id} se encajan en la planta ${z} (${dentro.length} casillas de una dentro del rectángulo de la otra)`, posiciones: dentro.map(t => P(t.x, t.y, t.z)) })
    }
  }

  // 7. Tejados flotantes (en todo el mapa): tejado que se sale de los muros o no tiene nada debajo — R8/R15
  for (const p of tejadosFlotantes(vista)) add(p)

  // 8. Guild Houses repartidas (R11)
  const gremios = lista.filter(c => c.datos?.guildhall)
  if (gremios.length >= 2) {
    const cx = (c: InfoCasa) => [(c.caja.x0 + c.caja.x1) / 2, (c.caja.y0 + c.caja.y1) / 2]
    let maxD = 0
    for (const a of gremios) for (const b of gremios) { const [ax, ay] = cx(a), [bx, by] = cx(b); maxD = Math.max(maxD, Math.hypot(ax - bx, ay - by)) }
    if (maxD < 60) add({ codigo: 'gremios_concentrados', regla: 'R11', severidad: 'aviso', mensaje: `Las ${gremios.length} Guild Houses (${gremios.map(g => g.id).join(', ')}) están a menos de ${Math.ceil(maxD)} casillas entre sí: repartirlas por barrios`, posiciones: gremios.flatMap(g => g.puertas.slice(0, 1).map(d => d.pos)) })
  }

  // 9. Objetos incompatibles con el motor — R9/R15
  const inexistentes = new Map<number, Pos[]>(), sinXml = new Map<number, Pos[]>()
  const revisar = (t: OtbmTile) => {
    const ver = (i: { id: number; items?: { id: number; items?: unknown[] }[] }) => {
      if (!o.existe(i.id)) inexistentes.set(i.id, [...(inexistentes.get(i.id) ?? []), P(t.x, t.y, t.z)])
      else if (!o.enItemsXml(i.id)) sinXml.set(i.id, [...(sinXml.get(i.id) ?? []), P(t.x, t.y, t.z)])
      for (const s of (i.items ?? []) as { id: number }[]) ver(s)
    }
    for (const i of t.items) ver(i)
  }
  if (ctx.objetosDeTodoElMapa !== false) for (const t of ctx.tiles.values()) revisar(t)
  else for (const c of casas.values()) for (const t of c.casillas) revisar(t)
  for (const [id, ps] of inexistentes) add({ codigo: 'objeto_inexistente', regla: 'R9/R15', severidad: 'error', mensaje: `objeto ${id} sin apariencia en el cliente (${ps.length} veces)`, posiciones: ps.slice(0, 200) })
  for (const [id, ps] of sinXml) add({ codigo: 'objeto_sin_items_xml', regla: 'R9/R15', severidad: 'info', mensaje: `objeto ${id} sin entrada en items.xml del servidor (${ps.length} veces)`, posiciones: ps.slice(0, 200) })

  const errores = problemas.filter(p => p.severidad === 'error')
  return {
    problemas,
    casas,
    resumen: {
      casas: casas.size, errores: errores.length, avisos: problemas.filter(p => p.severidad === 'aviso').length,
      info: problemas.filter(p => p.severidad === 'info').length, casasConErrores: new Set(errores.map(p => p.casa).filter(x => x != null)).size,
    },
  }
}

function dedupe(ps: Pos[]): Pos[] {
  const m = new Map<string, Pos>()
  for (const p of ps) m.set(clave(p.x, p.y, p.z), p)
  return [...m.values()]
}
function cajaPlanta(c: InfoCasa, z: number) {
  const ts = c.casillas.filter(t => t.z === z)
  return { x0: Math.min(...ts.map(t => t.x)), y0: Math.min(...ts.map(t => t.y)), x1: Math.max(...ts.map(t => t.x)), y1: Math.max(...ts.map(t => t.y)) }
}
/**
 * ¿La casilla (x, y, z+1) queda dentro de los muros del edificio que tiene encima (en z)? 4 rayos en z+1: en cada
 * dirección, mientras siga habiendo algo construido encima, se busca una pared o una casa. Basta con 3 de 4 (una
 * entrada ancha sin puerta, como la del templo, deja salir un rayo y no por eso el tejado está volado).
 */
export function entreMuros(vista: VistaMapa, x0: number, y0: number, zArriba: number): boolean {
  let topes = 0
  for (const [dx, dy] of N4) {
    let x = x0, y = y0
    for (let n = 0; n < 40; n++) {
      x += dx; y += dy
      const ab = vista.t(x, y, zArriba + 1)
      if (ab && (vista.tienePared(ab) || ab.houseId != null)) { topes++; break }
      if (!vista.tieneSuelo(vista.t(x, y, zArriba))) break
    }
  }
  return topes >= 3
}

/**
 * Tejado flotante: casilla con suelo de tejado (pincel «… roof») cuya casilla de debajo no existe, o está fuera de
 * los muros. «Fuera» se mide con 4 rayos en el piso de abajo: desde la casilla, bajo el mismo tejado, hasta topar
 * con una pared. Si en alguna dirección el tejado se acaba antes de encontrar pared, ese trozo de tejado sobresale.
 */
export function tejadosFlotantes(vista: VistaMapa): Problema[] {
  const sueltas: Pos[] = []
  for (const t of vista.tiles.values()) {
    if (!vista.tejado(t)) continue
    const abajo = vista.t(t.x, t.y, t.z + 1)
    if (!abajo) { sueltas.push(P(t.x, t.y, t.z)); continue }
    if (abajo.houseId != null || vista.tienePared(abajo) || !vista.transitable(abajo)) continue
    const fuera = !entreMuros(vista, t.x, t.y, t.z)
    if (fuera) sueltas.push(P(t.x, t.y, t.z))
  }
  if (!sueltas.length) return []
  // agrupar por manchas 8-conexas para que el informe sea legible
  const resto = new Map(sueltas.map(p => [clave(p.x, p.y, p.z), p]))
  const out: Problema[] = []
  for (const [k0, p0] of resto) {
    if (!resto.has(k0)) continue
    const grupo: Pos[] = []; const cola = [p0]; resto.delete(k0)
    while (cola.length) {
      const p = cola.pop()!; grupo.push(p)
      for (const [dx, dy] of N8) { const k = clave(p.x + dx, p.y + dy, p.z); const q = resto.get(k); if (q) { resto.delete(k); cola.push(q) } }
    }
    out.push({ codigo: 'tejado_flotante', regla: 'R8/R15', severidad: 'aviso', mensaje: `tejado que sobresale de los muros o sin nada debajo: ${grupo.length} casilla(s) en z ${p0.z} cerca de ${fmt(p0)}`, posiciones: grupo })
  }
  return out
}

// ── Regla 14: colocación de una vivienda nueva ───────────────────────────────────────────────────────────────

export interface Rect { x0: number; y0: number; x1: number; y1: number }
export interface PlanCasa {
  id: number
  townId: number
  nombre: string
  /** Rectángulo del edificio (muros incluidos) por planta. */
  plantas: { z: number; rect: Rect }[]
  puerta: Pos
  salida: Pos
  gremio?: boolean
  categoria?: Categoria
  /** Casillas que el propio constructor considera «parcela» (p. ej. hierba libre). Si falta, basta con suelo sin casa. */
  parcelaValida?: (x: number, y: number, z: number) => boolean
}
export interface ResultadoColocacion { valida: boolean; criticos: string[]; avisos: string[] }

/**
 * Pasos 1-9 de la Regla 14 ANTES de construir (el 10, validar la propiedad completa, es validarCasas(ctx,
 * { soloCasas: [id] }) DESPUÉS de construir). Si hay críticos, el constructor no debe colocarla.
 * `publica` (opcional) es la red pública ya calculada (redPublica) para no recalcularla en cada lote.
 */
export function comprobarColocacion(ctx: ContextoCasas, plan: PlanCasa, publica?: Set<string>): ResultadoColocacion {
  const vista = new VistaMapa(ctx.tiles, ctx.objetos)
  const criticos: string[] = [], avisos: string[] = []
  const celdas = (r: Rect) => { const o: [number, number][] = []; for (let y = r.y0; y <= r.y1; y++) for (let x = r.x0; x <= r.x1; x++) o.push([x, y]); return o }
  if (!plan.plantas.length) criticos.push('sin plantas')
  const base = plan.plantas.reduce((a, b) => (b.z > a.z ? b : a), plan.plantas[0])
  // 1. parcela válida
  for (const { z, rect } of plan.plantas) {
    if (z !== base.z) continue
    const malas = celdas(rect).filter(([x, y]) => {
      const t = vista.t(x, y, z)
      if (!t || !vista.tieneSuelo(t)) return true
      return plan.parcelaValida ? !plan.parcelaValida(x, y, z) : false
    })
    if (malas.length) criticos.push(`1 parcela: ${malas.length} casillas sin suelo válido en z ${z} (p. ej. ${malas[0].join(',')})`)
  }
  // 2. dimensiones
  const area = plan.plantas.reduce((a, { rect }) => a + Math.max(0, rect.x1 - rect.x0 - 1) * Math.max(0, rect.y1 - rect.y0 - 1), 0)
  const cat = plan.categoria ?? categoriaPorArea(area, plan.gremio)
  const k = CATEGORIAS.find(c => c.id === cat)!
  if (area < 9) criticos.push(`2 dimensiones: ${area} tiles interiores (mínimo orientativo 9)`)
  else if (area < k.min || area > k.max) avisos.push(`2 dimensiones: ${area} tiles fuera de «${k.nombre}» (${k.min}–${k.max})`)
  for (const { rect } of plan.plantas) if (rect.x1 - rect.x0 < 3 || rect.y1 - rect.y0 < 3) criticos.push('2 dimensiones: un lado del edificio de menos de 4 casillas')
  // 3. acceso desde la calle
  const red = publica ?? redPublica(vista, ctx.pueblos.map(t => P(t.templeX, t.templeY, t.templeZ)))
  if (!red.has(clave(plan.salida.x, plan.salida.y, plan.salida.z))) criticos.push(`3 acceso: la salida ${fmt(plan.salida)} no se alcanza desde el templo`)
  if (Math.abs(plan.salida.x - plan.puerta.x) + Math.abs(plan.salida.y - plan.puerta.y) !== 1 || plan.salida.z !== plan.puerta.z) criticos.push('3 acceso: la salida debe estar pegada (N/S/E/O) a la puerta')
  // 4. no invadir otra propiedad
  for (const { z, rect } of plan.plantas) {
    const ajenas = celdas({ x0: rect.x0 - 1, y0: rect.y0 - 1, x1: rect.x1 + 1, y1: rect.y1 + 1 }).filter(([x, y]) => { const h = vista.t(x, y, z)?.houseId; return h != null && h !== plan.id })
    const dentro = ajenas.filter(([x, y]) => x >= rect.x0 && x <= rect.x1 && y >= rect.y0 && y <= rect.y1)
    if (dentro.length) criticos.push(`4 invade: ${dentro.length} casillas de otra casa dentro del edificio en z ${z}`)
    else if (ajenas.length) avisos.push(`4 colinda con otra casa en z ${z}: la pared debe separarlas`)
  }
  // 5. pisos implicados
  for (const { z, rect } of plan.plantas) {
    if (z < 0 || z > 15) criticos.push(`5 pisos: z ${z} fuera de 0-15`)
    if (z !== base.z && (rect.x0 < base.rect.x0 || rect.x1 > base.rect.x1 || rect.y0 < base.rect.y0 || rect.y1 > base.rect.y1)) criticos.push(`5 pisos: la planta z ${z} se sale de la planta baja`)
  }
  const zTecho = Math.min(...plan.plantas.map(p => p.z)) - 1
  if (zTecho < 0) criticos.push('5 pisos: no queda piso para el tejado')
  // 6. colisiones (objetos que estorban en el solar de la planta baja)
  const estorbos = celdas(base.rect).filter(([x, y]) => { const t = vista.t(x, y, base.z); return !!t && t.items.some(i => !ctx.objetos.esSuelo(i.id) && ctx.objetos.bloquea(i.id)) })
  if (estorbos.length) avisos.push(`6 colisiones: ${estorbos.length} casillas con objetos que bloquean (se sustituirán)`)
  for (const { z, rect } of plan.plantas) if (z !== base.z) {
    const ocupadas = celdas(rect).filter(([x, y]) => vista.tieneSuelo(vista.t(x, y, z)))
    if (ocupadas.length) criticos.push(`6 colisiones: ya hay ${ocupadas.length} casillas construidas en z ${z}`)
  }
  // 7. metadatos
  if (ctx.casas.some(h => h.id === plan.id)) criticos.push(`7 metadatos: houseid ${plan.id} ya existe`)
  if (!ctx.pueblos.some(t => t.id === plan.townId)) criticos.push(`7 metadatos: townid ${plan.townId} no existe`)
  if (!plan.nombre.trim()) criticos.push('7 metadatos: sin nombre')
  // 8. puerta en el perímetro de la planta baja
  const r = base.rect
  const enBorde = (plan.puerta.x === r.x0 || plan.puerta.x === r.x1) !== (plan.puerta.y === r.y0 || plan.puerta.y === r.y1)
  if (plan.puerta.z !== base.z || !enBorde) criticos.push('8 puertas: la puerta debe ir en un muro (no en esquina) de la planta baja')
  // 9. tejado: el piso de encima debe estar libre
  const techoOcupado = celdas(plan.plantas.find(p => p.z === Math.min(...plan.plantas.map(q => q.z)))!.rect).filter(([x, y]) => vista.tieneSuelo(vista.t(x, y, zTecho)))
  if (techoOcupado.length) avisos.push(`9 tejado: ${techoOcupado.length} casillas ya ocupadas en z ${zTecho}`)
  return { valida: criticos.length === 0, criticos, avisos }
}

// ── Regla 13: precio sugerido (configurable; el precio real lo pone Canary con housePriceEachSQM × size) ─────

export interface ConfigPrecio { porTile: number; porPlantaExtra: number; multCategoria: Partial<Record<Categoria, number>>; porCasillaAlDepot?: number }
export const PRECIO_POR_DEFECTO: ConfigPrecio = { porTile: 10, porPlantaExtra: 0.1, multCategoria: { gremio: 2 } }
export function precioSugerido(c: InfoCasa, cfg: ConfigPrecio = PRECIO_POR_DEFECTO, distanciaDepot?: number): number {
  const base = c.area * cfg.porTile * (cfg.multCategoria[c.categoria] ?? 1) * (1 + cfg.porPlantaExtra * Math.max(0, c.plantas.length - 1))
  const cerca = distanciaDepot != null && cfg.porCasillaAlDepot ? Math.max(0, 1 - distanciaDepot * cfg.porCasillaAlDepot) : 0
  return Math.round(base * (1 + cerca))
}

/** Metadatos ampliados propuestos a partir de lo medido (no pisa lo que ya existe; respeta editadaAMano). */
export function proponerMetadatos(ctx: ContextoCasas, origen = 'medido'): MetadatosCasas {
  const casas = indexarCasas(ctx)
  const out: MetadatosCasas = { version: 1, casas: {} }
  for (const h of ctx.casas) {
    const previo = ctx.meta?.casas[String(h.id)] ?? {}
    const c = casas.get(h.id)
    out.casas[String(h.id)] = {
      categoria: c?.categoria ?? (h.guildhall ? 'gremio' : undefined),
      tipo: h.guildhall ? 'gremio' : 'residencial',
      estado: 'libre',
      acceso: h.guildhall ? 'gremio' : 'privada',
      origen,
      ...previo,
    }
  }
  return out
}

/** Construye el oráculo a partir de tablas simples (sirve igual en el navegador y en Node). */
export function crearOraculo(f: {
  flags: (id: number) => { bank?: unknown; unpass?: boolean; unmove?: boolean } | undefined
  items: Map<number, { tipo?: string; cambioPiso?: string }>
  paredes?: { isWallItem(id: number): boolean; getDoorInfo(id: number): { type: number } | undefined; getWallBrushForItem(id: number): { name: string } | undefined }
  suelos?: {
    getBrushForItem(id: number): { name: string } | undefined
    allGroundBrushes?(): { name: string; borders: { outer: boolean; autoborder: { tiles: (number | null)[] } | null }[] }[]
  }
}): OraculoObjetos {
  const DOOR_WINDOW = 6, DOOR_HATCH_WINDOW = 7
  const duenos = new Map<number, string[]>()
  for (const b of f.suelos?.allGroundBrushes?.() ?? []) for (const bl of b.borders) {
    if (!bl.outer || !bl.autoborder) continue
    for (const id of bl.autoborder.tiles) if (id != null) { const l = duenos.get(id) ?? []; if (!l.includes(b.name)) l.push(b.name); duenos.set(id, l) }
  }
  return {
    existe: id => f.flags(id) !== undefined,
    enItemsXml: id => f.items.has(id),
    esSuelo: id => !!f.flags(id)?.bank,
    bloquea: id => !!f.flags(id)?.unpass,
    movible: id => { const fl = f.flags(id); return !!fl && !fl.unmove },
    tipo: id => f.items.get(id)?.tipo,
    cambioPiso: id => f.items.get(id)?.cambioPiso,
    esPared: id => f.paredes?.isWallItem(id) ?? false,
    esVentana: id => { const d = f.paredes?.getDoorInfo(id); return !!d && (d.type === DOOR_WINDOW || d.type === DOOR_HATCH_WINDOW) },
    brochaPared: id => f.paredes?.getWallBrushForItem(id)?.name,
    tejado: id => {
      const n = f.suelos?.getBrushForItem(id)?.name
      return n && /\broof\b/.test(n) ? n.replace(/,.*$/, '') : undefined
    },
    brochaSuelo: id => f.suelos?.getBrushForItem(id)?.name,
    duenosBorde: id => duenos.get(id),
  }
}

/** items.xml → tipo y floorchange por id (sin DOM: sirve en Node y en el navegador). */
export function parsearItemsXml(texto: string): Map<number, { tipo?: string; cambioPiso?: string }> {
  const out = new Map<number, { tipo?: string; cambioPiso?: string }>()
  const re = /<item\s+([^>]*?)(\/?)>/g
  let m: RegExpExecArray | null
  while ((m = re.exec(texto))) {
    const at = m[1]
    const num = (k: string) => { const r = new RegExp(`\\b${k}="(\\d+)"`).exec(at); return r ? +r[1] : undefined }
    const id = num('id'), desde = num('fromid'), hasta = num('toid')
    let cuerpo = ''
    if (!m[2]) { const fin = texto.indexOf('</item>', re.lastIndex); const sig = texto.indexOf('<item', re.lastIndex); cuerpo = texto.slice(re.lastIndex, fin < 0 ? undefined : (sig >= 0 && sig < fin ? sig : fin)) }
    const tipo = /key="type"\s+value="([^"]+)"/i.exec(cuerpo)?.[1]?.toLowerCase()
    const cambioPiso = /key="floorchange"\s+value="([^"]+)"/i.exec(cuerpo)?.[1]?.toLowerCase()
    const info = { ...(tipo ? { tipo } : {}), ...(cambioPiso ? { cambioPiso } : {}) }
    if (id != null) out.set(id, info)
    else if (desde != null && hasta != null) for (let i = desde; i <= hasta; i++) out.set(i, info)
  }
  return out
}
