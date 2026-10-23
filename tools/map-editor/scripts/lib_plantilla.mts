// Biblioteca común de los constructores de plantillas de instancia (dungeons instanciadas: vault OT-MMO/dungeons/
// reglas-dungeons.md D1-D40, instancias.md). Sale de construir_fortaleza_v2.mts (que sigue siendo independiente) y la
// usan construir_gorruk_v2.mts y construir_cripta_v2.mts. Todo es reproducible: mapa vacío + semilla fija.
//
//   const C = await plantilla({ nombre, lado, semilla, descripcion })
//   C.sala(z, nombre, [x0,y0,x1,y1], brocha | (x,y) => brocha)    suelo pisable
//   C.circulo(z, nombre, cx, cy, r, brocha)                      sala redonda (dx² + dy² ≤ r² + r)
//   C.linea(z, 'stone wall', x0, y0, x1, y1, salvo?)             muros (se pintan en C.cerrarSuelos())
//   C.agua(z, rect, brocha)                                      borde que no se pisa (agua, lava, vacío con suelo)
//   C.cerrarSuelos()                                             suelo bajo los muros, bordes y muros
//   C.deco / C.doodad / C.luz / C.antorcha / C.reservar ...      decoración con comprobaciones
//   C.comprobar(cfg) -> { fallos, informe }                      BFS, D5, D9, D10, D19, D21, D31, D39
//   C.escribir(cfg)                                              .otbm + plano.lua + .json
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser
const protobuf = requireYatme('protobufjs')

const { createEmptyMap, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')

export const AQUI = path.dirname(fileURLToPath(import.meta.url))
export const RAIZ = path.resolve(AQUI, '../../..')
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
export type R = [number, number, number, number]   // x0, y0, x1, y1 (incluidos)
export type Pt = [number, number, number]           // x, y, z
export const k3 = (x: number, y: number, z: number) => `${x},${y},${z}`
export const cheb = (a: Pt, b: Pt) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1]))

const leer = (p: string) => fs.readFileSync(p, 'utf8')

// Datos del juego (los mismos que usa el servidor), cargados una vez
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
export const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
export const outfits = new Set<number>(dec.outfit.map((o: any) => o.id))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
export const flags = (id: number) => objetos.get(id)?.flags ?? {}
export const cambioPiso = new Map<number, string>()   // items.xml: floorchange
for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) {
  const fc = m[2].match(/key="floorchange" value="([a-z]+)"/)
  if (!fc) continue
  const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/)
  const a = Number(id?.[1] ?? de?.[1]), b = Number(id?.[1] ?? a_?.[1])
  for (let i = a; i <= b; i++) cambioPiso.set(i, fc[1])
}
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
const walls = [...parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId), ...parseWallBrushesXml(leer(path.join(MAT, 'brushs/doodads.xml')), nextId)]
const doodads: any[] = [], carpets: any[] = [], tables: any[] = []
for (const f of ['doodads.xml', 'tiny_borders.xml', 'trees.xml']) {
  const xml = leer(path.join(MAT, 'brushs', f)); const c = parseCarpetBrushesXml(xml, nextId)
  carpets.push(...c.carpets); tables.push(...c.tables); doodads.push(...parseDoodadBrushesXml(xml, nextId))
}
export const reg = new BrushRegistry(grounds, borders, walls, carpets, tables, doodads)
export const gb = (n: string) => reg.getBrushByName(n) ?? (() => { throw new Error(`suelo «${n}»`) })()
export const wb = (n: string) => reg.getWallBrushByName(n) ?? (() => { throw new Error(`pared «${n}»`) })()
export const db = (n: string) => reg.getDoodadBrushByName(n) ?? (() => { throw new Error(`doodad «${n}»`) })()
export const cbr = (n: string) => reg.getCarpetBrushByName(n) ?? (() => { throw new Error(`alfombra «${n}»`) })()

export async function plantilla(o: { nombre: string; lado: number; semilla: number; descripcion: string }) {
  let semilla = o.semilla
  const azar = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
  const elegir = <X,>(l: X[]) => l[Math.floor(azar() * l.length)]
  const LADO = o.lado
  const map = createEmptyMap()
  map.version = 2; map.width = 2048; map.height = 2048; map.majorItems = 4; map.minorItems = 4
  map.rawDescriptions = [o.descripcion]; map.description = o.descripcion
  const mut = new MapMutator(map, appearances)
  mut.brushRegistry = reg
  mut.beginBatch(o.nombre)
  const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
  const tocadas: { x: number; y: number; z: number }[] = []
  const brocha = new Map<string, string>()   // "x,y,z" -> brocha de suelo
  const pisable = new Set<string>()
  const reservado = new Set<string>()
  const MUROS: [number, string, Pt[]][] = []
  const muro = new Set<string>()
  const cifras: Record<string, number> = {}
  const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
  const LUCES: Record<string, Pt[]> = {}
  const HITOS: [string, Pt, string][] = []
  const zonas: [number, string, R][] = []

  const dentro = (x: number, y: number) => x >= 0 && y >= 0 && x < LADO && y < LADO
  const suelo = (x: number, y: number, z: number, n: string, pisa = true) => {
    if (!dentro(x, y)) throw new Error(`(${x},${y},${z}) fuera de la plantilla`)
    mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }); brocha.set(k3(x, y, z), n)
    if (pisa) pisable.add(k3(x, y, z)); else pisable.delete(k3(x, y, z))
  }
  const sueloId = (x: number, y: number, z: number, id: number, nombre: string, pisa = true) => {
    if (!flags(id).bank) throw new Error(`${id} no es un suelo`)
    if (!dentro(x, y)) throw new Error(`(${x},${y},${z}) fuera de la plantilla`)
    mut.setTileItems(x, y, z, [{ id }]); brocha.set(k3(x, y, z), nombre)
    if (pisa) pisable.add(k3(x, y, z)); else pisable.delete(k3(x, y, z))
  }
  const sueloUnico = (x: number, y: number, z: number, id: number) => {   // casilla cuyo suelo es un cambio de piso
    if (!flags(id).bank) throw new Error(`${id} no es un suelo`)
    mut.setTileItems(x, y, z, [{ id }]); brocha.set(k3(x, y, z), 'paso'); pisable.add(k3(x, y, z))
  }
  const poner = (x: number, y: number, z: number, id: number, extra: object = {}) => {
    if (!objetos.has(id)) throw new Error(`id ${id} no existe en appearances`)
    if (!T(x, y, z)) throw new Error(`(${x},${y},${z}) sin casilla para ${id}`)
    mut.addItem(x, y, z, { id, ...extra })
  }
  type Br = string | ((x: number, y: number) => string)
  const sala = (z: number, nombre: string, r: R, b: Br) => {
    zonas.push([z, nombre, r])
    for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) suelo(x, y, z, typeof b === 'string' ? b : b(x, y))
  }
  const enCirculo = (cx: number, cy: number, r: number, x: number, y: number) => (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r
  const circulo = (z: number, nombre: string, cx: number, cy: number, r: number, b: Br) => {
    zonas.push([z, nombre, [cx - r, cy - r, cx + r, cy + r]])
    for (let y = cy - r; y <= cy + r; y++) for (let x = cx - r; x <= cx + r; x++) if (enCirculo(cx, cy, r, x, y)) suelo(x, y, z, typeof b === 'string' ? b : b(x, y))
  }
  // Borde visible que no se pisa (agua, lava): suelo de verdad, pero fuera de «pisable». Respeta lo ya pisable.
  const agua = (z: number, r: R, b: string, siVacio = true) => {
    for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
      if (siVacio && T(x, y, z)) continue
      suelo(x, y, z, b, false)
    }
  }
  const linea = (z: number, b: string, x0: number, y0: number, x1: number, y1: number, salvo: (x: number, y: number) => boolean = () => false) => {
    const c: Pt[] = []
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (!salvo(x, y)) { c.push([x, y, z]); muro.add(k3(x, y, z)) }
    MUROS.push([z, b, c])
  }
  // Muro alrededor de un rectángulo (por fuera), con huecos: lista de casillas del contorno que quedan abiertas
  const contorno = (z: number, b: string, r: R, huecos: [number, number][] = []) => {
    const h = new Set(huecos.map(([x, y]) => `${x},${y}`))
    const salvo = (x: number, y: number) => h.has(`${x},${y}`)
    linea(z, b, r[0] - 1, r[1] - 1, r[2] + 1, r[1] - 1, salvo); linea(z, b, r[0] - 1, r[3] + 1, r[2] + 1, r[3] + 1, salvo)
    linea(z, b, r[0] - 1, r[1], r[0] - 1, r[3], salvo); linea(z, b, r[2] + 1, r[1], r[2] + 1, r[3], salvo)
  }
  // Suelo bajo los muros (el del vecino pisable), bordes de suelo y muros pintados con su brocha
  const cerrarSuelos = (porDefecto: Record<number, string>) => {
    for (const [z, , cas] of MUROS) for (const [x, y] of cas) {
      const t = T(x, y, z)
      if (t && brocha.has(k3(x, y, z))) { pisable.delete(k3(x, y, z)); continue }
      const v = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]
        .map(([dx, dy]) => [brocha.get(k3(x + dx, y + dy, z)), pisable.has(k3(x + dx, y + dy, z))] as [string | undefined, boolean])
        .find(([b, p]) => b && p && b !== 'paso' && b !== 'cave')?.[0]
      suelo(x, y, z, v ?? porDefecto[z] ?? 'stone floor', false)
    }
    mut.borderizeSelection(tocadas)
    for (const [z, b, cas] of MUROS) for (const [x, y] of cas) { mut.paintWall(x, y, z, wb(b)); pisable.delete(k3(x, y, z)) }
  }
  const reservar = (p: Pt, r = 1) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) reservado.add(k3(p[0] + dx, p[1] + dy, p[2])) }
  const libre = (x: number, y: number, z: number) => {
    const t = T(x, y, z); if (!t || !pisable.has(k3(x, y, z)) || reservado.has(k3(x, y, z))) return false
    return t.items.length === 1 || t.items.slice(1).every(i => flags(i.id).clip)
  }
  const deco = (x: number, y: number, z: number, id: number, etiqueta = 'deco') => {
    if (reservado.has(k3(x, y, z))) { suma('omitidas (casilla reservada)'); return }
    poner(x, y, z, id); if (flags(id).unpass) pisable.delete(k3(x, y, z)); suma(etiqueta)
  }
  // deco sobre suelo que no se pisa (roca, agua) o muro: sin comprobar reserva
  const decoFuera = (x: number, y: number, z: number, id: number, etiqueta = 'deco') => { poner(x, y, z, id); suma(etiqueta) }
  const doodad = (x: number, y: number, z: number, n: string, etiqueta = 'deco') => {
    if (reservado.has(k3(x, y, z))) { suma('omitidas (casilla reservada)'); return }
    const antes = map.tiles.size
    mut.paintDoodad(x, y, z, db(n)); suma(etiqueta)
    for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
      const t = T(x + dx, y + dy, z); if (!t) continue
      if (t.items.some(i => flags(i.id).unpass)) pisable.delete(k3(x + dx, y + dy, z))
    }
    if (map.tiles.size !== antes) throw new Error(`doodad «${n}» creó casillas fuera del plano en (${x},${y},${z})`)
  }
  const grupoLuz = (g?: string) => { if (g && !LUCES[g]) LUCES[g] = []; return g }
  const luz = (p: Pt, id: number, grupo?: string) => { deco(p[0], p[1], p[2], id, 'luces'); if (grupoLuz(grupo)) LUCES[grupo!].push(p) }
  // Antorcha de muro: 2928 en muros horizontales (cuelga al sur), 2930 en verticales (al este); apagadas → 2929/2931
  const antorcha = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
    if (!muro.has(k3(x, y, z))) throw new Error(`antorcha: (${x},${y},${z}) no es un muro`)
    const horizontal = pisable.has(k3(x, y + 1, z)) && !pisable.has(k3(x + 1, y, z))
    if (!horizontal && !pisable.has(k3(x + 1, y, z))) throw new Error(`antorcha: (${x},${y},${z}) no da a una sala por el sur ni por el este`)
    const id = horizontal ? (encendida ? 2929 : 2928) : (encendida ? 2931 : 2930)
    poner(x, y, z, id); suma('luces'); if (grupoLuz(grupo)) LUCES[grupo!].push([x, y, z])
  }
  // Salpica una sala con objetos sueltos (D34): prob por casilla libre
  const salpicar = (z: number, r: R, prob: number, ids: number[], etiqueta = 'deco', filtro: (x: number, y: number) => boolean = () => true) => {
    for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) if (libre(x, y, z) && filtro(x, y) && azar() < prob) deco(x, y, z, elegir(ids), etiqueta)
  }

  // Manchas de otra textura sobre el suelo (alfombras de detalle «(tiny)», grava): D34, ≥ 4 variantes por bioma
  const ruido = (x: number, y: number, f: number, s: number) => Math.sin(x * 0.53 * f + y * 0.29 * f + s) + Math.cos(y * 0.47 * f - x * 0.31 * f + s * 1.7)
  const manchas = (z: number, r: R, nombre: string, umbral: number, s = 0, filtro: (x: number, y: number) => boolean = () => true) => {
    const b = cbr(nombre)
    for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
      if (!pisable.has(k3(x, y, z)) || reservado.has(k3(x, y, z)) || !filtro(x, y)) continue
      const t = T(x, y, z); if (!t || t.items.length > 1) continue
      if (ruido(x, y, 1, s) > umbral) { mut.paintCarpet(x, y, z, b); suma('manchas') }
    }
  }
  // Tras los bordes: lo que un borde volvió «unpass» (orillas, montaña de hielo) deja de ser pisable en el plano
  const reconciliar = () => {
    let n = 0
    for (const k of [...pisable]) {
      const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z)
      if (t && t.items.some(i => flags(i.id).unpass) && !t.items.some(i => cambioPiso.has(i.id))) { pisable.delete(k); n++ }
    }
    return n
  }
  // Anillo de roca alrededor de lo que hay en el piso (para que la cueva tenga paredes); con deco suelta encima
  const anillo = (z: number, brochaRoca: string, ancho = 1) => {
    const nuevas: [number, number][] = []
    for (let d = 0; d < ancho; d++) {
      const ya = [...map.tiles.values()].filter(t => t.z === z).map(t => [t.x, t.y] as [number, number])
      for (const [x, y] of ya) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const nx = x + dx, ny = y + dy
        if (!dentro(nx, ny) || T(nx, ny, z)) continue
        suelo(nx, ny, z, brochaRoca, false); nuevas.push([nx, ny])
      }
    }
    return nuevas
  }

  // Lo que el plano dice que no se pisa pero el motor sí (orillas, márgenes de la roca): en el borde de lo pisable
  // se le pone un objeto que no se pisa (rocas, témpanos) para que el motor y el plano coincidan.
  const sellar = (ids: Record<number, number[]>) => {
    let n = 0
    for (const t of [...map.tiles.values()]) {
      const k = k3(t.x, t.y, t.z); if (pisable.has(k) || !ids[t.z]) continue
      if (!t.items.length || !flags(t.items[0].id).bank || t.items.some(i => flags(i.id).unpass) || t.items.some(i => cambioPiso.has(i.id))) continue
      if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => pisable.has(k3(t.x + dx, t.y + dy, t.z)))) continue
      poner(t.x, t.y, t.z, elegir(ids[t.z])); n++
    }
    suma('sellos', n)
    return n
  }

  // ── Comprobaciones ─────────────────────────────────────────────────────────────────────────────────────────
  type Cfg = {
    P: Record<string, Pt>; PACKS: Record<string, [string, Pt][]>; ADDS: Record<string, Pt[]>; BARRERAS: Record<string, Pt[]>
    ARENAS: Record<string, [R, number]>; LLEGADAS: [string, Pt][]; JEFES: Record<string, Pt>; RUTA: Pt[]
    PUERTAS?: number[]; cerradas?: Pt[]; enlacesLua?: [Pt, Pt][]; noAlcanzar?: string[]; cerradoNoLlega?: Pt[]
    secciones?: [Pt, Pt[]][]   // con las barreras cerradas, desde cada llegada no se llega a esos puntos
    limites: { trans: [number, number]; pasos: [number, number] }
  }
  const comprobar = (cfg: Cfg) => {
    const fallos: string[] = [], informe: string[] = []
    const PUERTAS = new Set(cfg.PUERTAS ?? [])
    const barrera = new Set<string>(); for (const k of Object.keys(cfg.BARRERAS)) for (const p of cfg.BARRERAS[k]) barrera.add(k3(...p))
    for (const p of cfg.cerradas ?? []) barrera.add(k3(...p))
    const transitable = (x: number, y: number, z: number, abiertas: boolean) => {
      const t = T(x, y, z); if (!t || !t.items.length || !flags(t.items[0].id).bank) return false
      if (t.items.some(i => flags(i.id).unpass && !(abiertas && PUERTAS.has(i.id)))) return false
      if (!abiertas && barrera.has(k3(x, y, z))) return false
      return true
    }
    for (const t of map.tiles.values()) {
      if (!t.items.length || !flags(t.items[0].id).bank) fallos.push(`(${t.x},${t.y},${t.z}) sin suelo`)
      for (const i of t.items) if (!objetos.has(i.id)) fallos.push(`id ${i.id} inexistente en (${t.x},${t.y},${t.z})`)
      if (t.x >= LADO || t.y >= LADO) fallos.push(`(${t.x},${t.y}) fuera de ${LADO} × ${LADO}`)
    }
    const lua = new Map<string, Pt[]>(); for (const [a, b] of cfg.enlacesLua ?? []) lua.set(k3(...a), [...(lua.get(k3(...a)) ?? []), b])
    // Enlaces entre pisos como los resuelve Canary: «down» → (x, y+dy, z+1) según la subida de abajo; «north» →
    // (x, y-1, z-1); «south» → (x, y+1, z-1); la escala 1948 sube al sur (o al norte si no hay paso)
    const enlaces = (x: number, y: number, z: number): Pt[] => {
      const t = T(x, y, z); if (!t) return []
      const r: Pt[] = [...(lua.get(k3(x, y, z)) ?? [])]
      for (const i of t.items) {
        const fc = cambioPiso.get(i.id)
        if (fc === 'down') {
          const abajo = T(x, y, z + 1); let dy = 0, dx = 0
          for (const j of abajo?.items ?? []) { const f = cambioPiso.get(j.id); if (f === 'north') dy = 1; if (f === 'south') dy = -1; if (f === 'east') dx = -1; if (f === 'west') dx = 1 }
          r.push([x + dx, y + dy, z + 1])
        } else if (fc === 'north') r.push([x, y - 1, z - 1])
        else if (fc === 'south') r.push([x, y + 1, z - 1])
        else if (fc === 'east') r.push([x + 1, y, z - 1])
        else if (fc === 'west') r.push([x - 1, y, z - 1])
        if (i.id === 1948) r.push(transitable(x, y + 1, z - 1, true) ? [x, y + 1, z - 1] : [x, y - 1, z - 1])
      }
      return r
    }
    const bfs = (desde: Pt, abiertas: boolean) => {
      const prev = new Map<string, string | null>([[k3(...desde), null]]); const cola: Pt[] = [desde]
      while (cola.length) {
        const [x, y, z] = cola.shift()!
        const sig: Pt[] = enlaces(x, y, z)
        if (!T(x, y, z)?.items.some(i => cambioPiso.has(i.id))) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) sig.push([x + dx, y + dy, z])
        for (const n of sig) {
          const k = k3(...n)
          if (prev.has(k)) continue
          if (!transitable(...n, abiertas)) continue
          prev.set(k, k3(x, y, z)); cola.push(n)
        }
      }
      return prev
    }
    const camino = (prev: Map<string, string | null>, a: Pt) => { let k: string | null | undefined = k3(...a), n = 0; if (!prev.has(k)) return -1; while ((k = prev.get(k!)) != null) n++; return n }
    const todo = bfs(cfg.P.entrada, true)
    for (const [n, p] of Object.entries(cfg.P)) if (!(cfg.noAlcanzar ?? []).includes(n) && !todo.has(k3(...p))) fallos.push(`${n} ${p} inalcanzable con todo abierto`)
    for (const k of Object.keys(cfg.PACKS)) for (const [m, p] of cfg.PACKS[k]) {
      if (!todo.has(k3(...p))) fallos.push(`${k} ${m} ${p} inalcanzable`)
      if (reservado.has(k3(...p)) && T(...p)!.items.some(i => flags(i.id).unpass)) fallos.push(`${k} ${m} ${p} sobre algo que no se pisa`)
    }
    for (const k of Object.keys(cfg.ADDS)) for (const p of cfg.ADDS[k]) if (!todo.has(k3(...p))) fallos.push(`add ${k} ${p} inalcanzable`)
    const cerrado = bfs(cfg.P.entrada, false)
    for (const p of cfg.cerradoNoLlega ?? []) if (cerrado.has(k3(...p))) fallos.push(`con las barreras cerradas se llega a ${p}`)
    for (const [desde, no] of cfg.secciones ?? []) { const b = bfs(desde, false); for (const p of no) if (b.has(k3(...p))) fallos.push(`con las barreras cerradas, desde ${desde} se llega a ${p}`) }
    const packs = Object.keys(cfg.PACKS).filter(k => /^P\d$/.test(k)).map(k => [k, cfg.P[k]] as [string, Pt])
    for (let i = 0; i < packs.length; i++) for (let j = i + 1; j < packs.length; j++) {
      const [a, pa] = packs[i], [b, pb] = packs[j]; if (pa[2] !== pb[2]) continue
      const d = cheb(pa, pb); informe.push(`D5 ${a}-${b} z${pa[2]}: ${d}`); if (d < 12) fallos.push(`D5 ${a}-${b} a ${d} (< 12)`)
    }
    for (const [n, l] of cfg.LLEGADAS) {
      const ps = packs.filter(([, p]) => p[2] === l[2])
      if (ps.length) {
        const [k, d] = ps.map(([k, p]) => [k, cheb(l, p)] as [string, number]).sort((a, b) => a[1] - b[1])[0]
        informe.push(`D9 ${n} -> ${k}: ${d}`); if (d < 8) fallos.push(`D9 ${n} a ${d} de ${k} (< 8)`)
      }
      for (const [j, p] of Object.entries(cfg.JEFES)) if (p[2] === l[2] && cheb(l, p) < 5) fallos.push(`D9 ${n} a ${cheb(l, p)} del jefe ${j}`)
      const h = HITOS.find(([hn]) => hn === n); if (!h) fallos.push(`D31 ${n}: sin hito`); else { const d = cheb(l, h[1]); informe.push(`D31 ${n}: ${h[2]} a ${d}`); if (d > 7) fallos.push(`D31 hito de ${n} a ${d} (> 7)`) }
    }
    for (const [n, [r, z]] of Object.entries(cfg.ARENAS)) {
      let util = 0; for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) if (transitable(x, y, z, true)) util++
      const w = r[2] - r[0] + 1, h = r[3] - r[1] + 1
      informe.push(`D10 arena ${n}: ${w} × ${h}, ${util} casillas útiles`); if (w > 15 || h > 11) fallos.push(`D10 arena ${n} no cabe (${w} × ${h})`)
    }
    let pasos = 0
    for (let i = 1; i < cfg.RUTA.length; i++) {
      const n = camino(bfs(cfg.RUTA[i - 1], true), cfg.RUTA[i])
      if (n < 0) { fallos.push(`ruta: de ${cfg.RUTA[i - 1]} a ${cfg.RUTA[i]} no hay camino`); continue }
      pasos += n
    }
    let trans = 0; const porPiso: Record<number, number> = {}
    for (const t of map.tiles.values()) if (transitable(t.x, t.y, t.z, true)) { trans++; porPiso[t.z] = (porPiso[t.z] ?? 0) + 1 }
    informe.push(`D39 casillas transitables: ${trans} (${Object.entries(porPiso).map(([z, n]) => `z${z} ${n}`).join(', ')}); casillas en total: ${map.tiles.size}`)
    informe.push(`D21 recorrido principal: ${pasos} pasos (≈ ${(pasos * 0.4 / 60).toFixed(1)} min andando)`)
    const luces = cifras.luces ?? 0
    informe.push(`D19 luces: ${luces} (${(100 * luces / trans).toFixed(1)} por 100 casillas transitables); se encienden: ${Object.entries(LUCES).map(([g, l]) => `${g} ${l.length}`).join(', ')}`)
    let decoN = 0; for (const [k, v] of Object.entries(cifras)) if (k !== 'luces') decoN += v
    informe.push(`D34 objetos de deco: ${decoN} (${(decoN / trans).toFixed(2)} por casilla transitable)`)
    if (trans < cfg.limites.trans[0] || trans > cfg.limites.trans[1]) fallos.push(`D39: ${trans} casillas transitables (${cfg.limites.trans.join('-')})`)
    if (pasos < cfg.limites.pasos[0] || pasos > cfg.limites.pasos[1]) fallos.push(`D21: ${pasos} pasos (${cfg.limites.pasos.join('-')})`)
    return { fallos, informe, transitable, pasos, trans }
  }

  // ── Salida ─────────────────────────────────────────────────────────────────────────────────────────────────
  const escribir = async (cfg: { salida: string; salidaLua: string; salidaJson: string; global: string; generador: string; plano: any; transitable: (x: number, y: number, z: number, a: boolean) => boolean; informe: string[] }) => {
    fs.mkdirSync(path.dirname(cfg.salida), { recursive: true })
    const bytes = await serializeOtbm(map)
    fs.writeFileSync(cfg.salida, bytes)
    const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
    fs.mkdirSync(path.dirname(cfg.salidaLua), { recursive: true })
    fs.writeFileSync(cfg.salidaLua, `-- GENERADO por ${cfg.generador}: no editar a mano (se sobrescribe).\n` +
      `-- Puntos de la plantilla ${path.relative(RAIZ, cfg.salida)}, relativos a la esquina del hueco.\n` +
      `${cfg.global} = ${lua(cfg.plano).replace(/, (\w+ = \{)/g, ',\n\t$1')}\n`)
    fs.mkdirSync(path.dirname(cfg.salidaJson), { recursive: true })
    const casillas: Record<string, string> = {}
    for (const t of map.tiles.values()) casillas[k3(t.x, t.y, t.z)] = (cfg.transitable(t.x, t.y, t.z, true) ? 'p:' : 'b:') + (brocha.get(k3(t.x, t.y, t.z)) ?? '?')
    fs.writeFileSync(cfg.salidaJson, JSON.stringify({ lado: LADO, plano: cfg.plano, casillas, informe: cfg.informe }, null, 0))
    return bytes.length
  }

  return {
    LADO, map, mut, T, azar, elegir, brocha, pisable, reservado, muro, cifras, suma, LUCES, HITOS, zonas, MUROS,
    suelo, sueloId, sueloUnico, poner, sala, circulo, enCirculo, agua, linea, contorno, cerrarSuelos, reservar, libre,
    deco, decoFuera, doodad, luz, antorcha, salpicar, sellar, manchas, reconciliar, anillo, comprobar, escribir,
    fin: () => mut.commitBatch(),
  }
}

// Utilidades para pasar el plano a Lua
export const pt = (p: Pt) => ({ x: p[0], y: p[1], z: p[2] })
export const mapa = (o: Record<string, any>, f: (v: any) => any) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, f(v)]))
