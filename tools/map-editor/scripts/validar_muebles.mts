// Validador (y corrector) de muebles y mobiliario urbano: reglas medidas en el mapa global de Tibia
// (kit/reglas-muebles.json, scripts/referencia/medir_muebles.py) + reglas de paso. Solo LEE salvo con reparar.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/validar_muebles.mts [--mapa RUTA.otbm] [--caja x0,y0,x1,y1] [--json SALIDA]
//
// Reglas (código · qué):
//   colgado_sin_muro      objeto de pared (antorcha, lámpara, pizarra, cuadro, tapiz…) en una casilla sin muro
//   colgado_orientacion   pieza del muro horizontal en un muro vertical o al revés (Tibia: 2929/2910/2597/2596/2599 en H,
//                         2931/2908/2602/2601/2600 en V) o mirando a una casilla que no se pisa
//   pared_sin_muro        mueble de pared (estantería, armario, cómoda, horno, chimenea…) sin muro al lado
//   pared_orientacion     con muro, pero en un lado que Tibia no usa para ese id (p. ej. 2436 estantería: muro al N)
//   cama_rota             media cama sin su otra mitad en el sitio que Tibia usa (2487 + 2488 al S, etc.)
//   silla_sin_mesa        silla sin mesa al lado · silla_orientacion: mesa en otro lado del que mira la silla
//   puerta_tapada         algo que no se pisa en la puerta o en la casilla de delante/detrás
//   escalera_tapada       algo encima de una escalera, rampa, rejilla o escalera de mano
//   apilado               dos muebles que no se pisan en la misma casilla · duplicado: el mismo id dos veces
//   paso_cortado          mueble que no se pisa en un pasillo de 1 (vecinos libres solo en una línea)
//   alfombra_fuera        alfombra fuera de una sala (sin techo) o encima de un muro
//   calle_sin_muro        barril, caja o farola en la calle sin fachada al lado (las farolas valen en el borde de la plaza)
import { FAROLAS, BUZONES, frenteAccesible } from './orientacion_vigilia.mts'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const REGLAS = JSON.parse(fs.readFileSync(path.join(AQUI, '../kit/reglas-muebles.json'), 'utf8'))
const COMPUESTOS = JSON.parse(fs.readFileSync(path.join(AQUI, '../kit/reglas-compuestos.json'), 'utf8'))
const POR_PIEZA = new Map<number, any[]>()
for (const r of COMPUESTOS) for (const p of r.tiles) for (const id of p.ids) POR_PIEZA.set(id, [...(POR_PIEZA.get(id) ?? []), { r, p }])
const N4: [string, number, number][] = [['N', 0, -1], ['S', 0, 1], ['E', 1, 0], ['O', -1, 0]]
export const COLGAR_H: Record<number, number> = { 2929: 2931, 2910: 2908, 2597: 2602, 2596: 2601, 2599: 2600, 2928: 2930, 9517: 9516, 2603: 2604, 2671: 2672, 2677: 2678 }
export const COLGAR_V: Record<number, number> = Object.fromEntries(Object.entries(COLGAR_H).map(([h, v]) => [v, +h]))
const SILLA_DIR: Record<number, string> = { 2358: 'N', 2359: 'E', 2360: 'S', 2361: 'O' }
const SILLA_POR_DIR: Record<string, number> = { N: 2358, E: 2359, S: 2360, O: 2361 }
// gemelos de mueble de pared (el mismo mueble para el otro muro), medidos: 2433 muro N / 2434 muro O; 2436 N / 2439 O
const GEMELO: Record<number, number> = { 2433: 2434, 2434: 2433, 2436: 2439, 2439: 2436 }

export interface Ctx {
  tiles: Map<string, any>; reg: any; flags: (id: number) => any; tipo: (id: number) => string | undefined; nombre: (id: number) => string
  esCambioPiso: (id: number) => boolean; caja: [number, number, number, number]; zs?: number[]; noTocar?: (x: number, y: number, z: number) => boolean
}
export interface Hallazgo { codigo: string; pos: [number, number, number]; id: number; arreglo?: string }

export function revisar(c: Ctx, reparar = false): { hallazgos: Hallazgo[]; arreglos: Record<string, number> } {
  const T = (x: number, y: number, z: number) => c.tiles.get(`${x},${y},${z}`)
  const esMuroId = (id: number) => c.reg.isWallItem(id) && c.tipo(id) !== 'door'
  const muroEn = (x: number, y: number, z: number) => !!T(x, y, z)?.items.some((i: any) => esMuroId(i.id))
  const suelo = (id: number) => !!c.flags(id).bank
  const borde = (id: number) => c.reg.borderItemIds.has(id)
  const esPuerta = (id: number) => c.tipo(id) === 'door'
  const bloquea = (id: number) => !!c.flags(id).unpass && !esMuroId(id) && !esPuerta(id) && !suelo(id)
  const pisable = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some((i: any) => suelo(i.id)) && !t.items.some((i: any) => (c.flags(i.id).unpass && !esPuerta(i.id)) || esMuroId(i.id)) }
  const techo = (x: number, y: number, z: number) => !!T(x, y, z - 1)
  const cama = (id: number) => !!REGLAS.cama[id]
  const mesa = (id: number) => /\btable\b|counter/.test(c.nombre(id)) || !!c.reg.isTableItem?.(id)
  const hall: Hallazgo[] = [], arreglos: Record<string, number> = {}
  const quitar = (t: any, idx: number, cod: string) => { t.items.splice(idx, 1); arreglos[cod] = (arreglos[cod] ?? 0) + 1 }
  const cambiar = (t: any, idx: number, id: number, cod: string) => { t.items[idx] = { ...t.items[idx], id }; arreglos[cod] = (arreglos[cod] ?? 0) + 1 }
  const [x0, y0, x1, y1] = c.caja
  for (const t of [...c.tiles.values()]) {
    if (t.x < x0 || t.x > x1 || t.y < y0 || t.y > y1 || (c.zs && !c.zs.includes(t.z))) continue
    const { x, y, z } = t
    const intocable = c.noTocar?.(x, y, z) ?? false
    const fix = reparar && !intocable
    const H = muroEn(x - 1, y, z) || muroEn(x + 1, y, z), V = muroEn(x, y - 1, z) || muroEn(x, y + 1, z)
    const enMuro = t.items.some((i: any) => esMuroId(i.id))
    if(z===7&&x>=1500&&x<=1524&&y>=1380&&y<=1400&&t.items.some((i:any)=>/grass|moss/.test(c.nombre(i.id)))) hall.push({codigo:'cesped_en_templo',pos:[x,y,z],id:0})
    const bloqueantes=t.items.filter((i:any)=>bloquea(i.id)&&!c.esCambioPiso(i.id))
    const apoyoDepot=bloqueantes.length===2&&bloqueantes.some((i:any)=>c.tipo(i.id)==='depot')&&bloqueantes.some((i:any)=>[2326,2323,2327].includes(i.id))
    if(z===7&&x>=1527&&x<=1541&&y>=1402&&y<=1424&&t.items.some((i:any)=>c.tipo(i.id)==='depot')&&!apoyoDepot)hall.push({codigo:'depot_sin_base',pos:[x,y,z],id:0})
    const vistos = new Set<number>()
    let bloqueos = 0
    for (let k = t.items.length - 1; k >= 0; k--) {
      const id = t.items[k].id
      const frente = Object.entries(FAROLAS).find(([,v])=>v===id)?.[0] ?? Object.entries(BUZONES).find(([,v])=>v===id)?.[0]
      if(frente&&!frenteAccesible({tiles:c.tiles},c,x,y,z,frente))hall.push({codigo:'frente_bloqueado',pos:[x,y,z],id})
      if(Object.values(BUZONES).includes(id)&&!t.houseId&&!t.items[k].uniqueId)hall.push({codigo:'buzon_publico_sin_fijar',pos:[x,y,z],id})
      if (suelo(id) || borde(id) || esMuroId(id) || esPuerta(id) || t.items[k].actionId || t.items[k].uniqueId) continue
      const nom = c.nombre(id)
      const add = (codigo: string, arreglo?: () => void, desc?: string) => { hall.push({ codigo, pos: [x, y, z], id, arreglo: desc }); if (fix && arreglo) arreglo() }
      // duplicado y apilado
      if (vistos.has(id)) { add('duplicado', () => quitar(t, k, 'duplicado')); continue }
      vistos.add(id)
      if (bloquea(id) && !c.esCambioPiso(id)) { bloqueos++; if (bloqueos > 1 && !apoyoDepot) { add('apilado', () => quitar(t, k, 'apilado')); continue } }
      // Las mitades de armarios, sofás y otros compuestos deben tener pareja.
      const composiciones = POR_PIEZA.get(id)
      if (composiciones && !composiciones.some(({r,p}) => r.tiles.every((q:any) => q.ids.every((otro:number) => T(x-p.dx+q.dx,y-p.dy+q.dy,z)?.items.some((i:any)=>i.id===otro))))) {
        add('compuesto_incompleto'); continue
      }
      // colgados
      const colgado = COLGAR_H[id] !== undefined || COLGAR_V[id] !== undefined || (!!c.flags(id).hang && !!REGLAS.colgado[id])
      if (colgado) {
        if (!enMuro) { add('colgado_sin_muro', () => quitar(t, k, 'colgado_sin_muro')); continue }
        const quiere = COLGAR_H[id] !== undefined ? 'H' : COLGAR_V[id] !== undefined ? 'V' : REGLAS.colgado[id]?.manda
        let es = H && !V ? 'H' : V && !H ? 'V' : 'esquina'
        // Una medianera doble puede tener muro detrás: juzgar la cara libre.
        if(es==='esquina'&&quiere==='H'&&muroEn(x-1,y,z)&&muroEn(x+1,y,z)&&pisable(x,y+1,z))es='H'
        if(es==='esquina'&&quiere==='V'&&muroEn(x,y-1,z)&&muroEn(x,y+1,z)&&pisable(x+1,y,z))es='V'
        const mira = quiere === 'H' ? pisable(x, y + 1, z) : quiere === 'V' ? pisable(x + 1, y, z) : true
        if ((quiere === 'H' || quiere === 'V') && (es !== quiere || !mira)) {
          const otro = COLGAR_H[id] ?? COLGAR_V[id]
          const otroMira = es === 'H' ? pisable(x, y + 1, z) : es === 'V' ? pisable(x + 1, y, z) : false
          if (otro && es !== 'esquina' && es !== quiere && otroMira) add('colgado_orientacion', () => cambiar(t, k, otro, 'colgado_orientacion'), `→ ${otro}`)
          else add('colgado_orientacion', () => quitar(t, k, 'colgado_orientacion'))
        }
        continue
      }
      // muebles de pared
      const rp = REGLAS.pared[id]
      if (rp && rp.n >= 15 && !enMuro) {
        const tot = rp.n, lados = Object.entries(rp.reparto as Record<string, number>).filter(([, n]) => n / tot >= 0.2).map(([d]) => d)
        const conMuro = N4.filter(([, dx, dy]) => muroEn(x + dx, y + dy, z)).map(([d]) => d)
        if (!conMuro.length) { add('pared_sin_muro', () => quitar(t, k, 'pared_sin_muro')); continue }
        if (!conMuro.some(d => lados.includes(d))) {
          const g = GEMELO[id], rg = g ? REGLAS.pared[g] : null
          const ladosG = rg ? Object.entries(rg.reparto as Record<string, number>).filter(([, n]) => n / rg.n >= 0.2).map(([d]) => d) : []
          if (g && conMuro.some(d => ladosG.includes(d))) add('pared_orientacion', () => cambiar(t, k, g, 'pared_orientacion'), `→ ${g}`)
          else add('pared_orientacion', () => quitar(t, k, 'pared_orientacion'))
        }
        continue
      }
      // camas
      if (cama(id)) {
        const rc = REGLAS.cama[id]
        const pares = Object.entries(rc.reparto as Record<string, number>).filter(([, n]) => n / rc.n >= 0.1).map(([k2]) => k2)
        const ok = pares.some(p => { const [d, otro] = p.split(':'); const v = N4.find(q => q[0] === d)!; return !!T(x + v[1], y + v[2], z)?.items.some((i: any) => i.id === +otro) })
        if (!ok) add('cama_rota', () => quitar(t, k, 'cama_rota'))
        continue
      }
      // sillas
      if (SILLA_DIR[id] || REGLAS.silla[id]) {
        const conMesa = N4.filter(([, dx, dy]) => T(x + dx, y + dy, z)?.items.some((i: any) => mesa(i.id))).map(([d]) => d)
        // Asientos de culto: filas mirando al altar norte, sin mesas.
        if (!conMesa.length && id === 2358 && z === 7 && x >= 1505 && x <= 1519 && [1386, 1388, 1394, 1396].includes(y)) continue
        if (!conMesa.length) { add('silla_sin_mesa', () => quitar(t, k, 'silla_sin_mesa')); continue }
        const quiere = SILLA_DIR[id] ?? REGLAS.silla[id]?.manda
        if (!conMesa.includes(quiere)) {
          if (SILLA_DIR[id]) add('silla_orientacion', () => cambiar(t, k, SILLA_POR_DIR[conMesa[0]], 'silla_orientacion'), `→ ${SILLA_POR_DIR[conMesa[0]]}`)
          else add('silla_orientacion', () => quitar(t, k, 'silla_orientacion'))
        }
        continue
      }
      // alfombras (ids de brocha de alfombra): dentro de una sala
      if (c.reg.isCarpetItem?.(id) && /carpet/.test(nom)) { if (!techo(x, y, z) || enMuro) add('alfombra_fuera', () => quitar(t, k, 'alfombra_fuera')); continue }
      // calle: barriles, cajas, farolas
      if (!techo(x, y, z) && /barrel|cask|crate|^box$|street lamp/.test(nom)) {
        const fachada = N4.some(([, dx, dy]) => muroEn(x + dx, y + dy, z))
        const bordePlaza = /street lamp/.test(nom) && N4.some(([, dx, dy]) => { const v = T(x + dx, y + dy, z); const g0 = t.items.find((i: any) => suelo(i.id))?.id; const g1 = v?.items.find((i: any) => suelo(i.id))?.id; return !v || (g1 !== undefined && g0 !== undefined && c.reg.getBrushForItem(g1)?.name !== c.reg.getBrushForItem(g0)?.name) })
        if (!fachada && !bordePlaza) { add('calle_sin_muro', () => quitar(t, k, 'calle_sin_muro')); continue }
      }
      // paso cortado: lo que no se pisa en un pasillo de 1
      if (bloquea(id) && !c.esCambioPiso(id) && (techo(x, y, z) || !/tree|bush|fir|sycamore|poplar|willow|beech|birch|maple|palm|plant|fern|stone|rock/.test(nom))) {
        const p = Object.fromEntries(N4.map(([d, dx, dy]) => [d, pisable(x + dx, y + dy, z) || !!T(x + dx, y + dy, z)?.items.some((i: any) => esPuerta(i.id))]))
        // Una barra no es un pasillo: los laterales deben ser MUROS, no otros muebles.
        const paredesEO = muroEn(x - 1, y, z) && muroEn(x + 1, y, z)
        const paredesNS = muroEn(x, y - 1, z) && muroEn(x, y + 1, z)
        if ((p.N && p.S && paredesEO) || (p.E && p.O && paredesNS)) add('paso_cortado', () => quitar(t, k, 'paso_cortado'))
      }
    }
    // puertas: ni en la casilla ni delante/detrás
    if (t.items.some((i: any) => esPuerta(i.id))) {
      const eje = muroEn(x - 1, y, z) || muroEn(x + 1, y, z) ? [[0, -1], [0, 1]] : [[-1, 0], [1, 0]]
      for (const [dx, dy] of [[0, 0], ...eje]) {
        const v = T(x + dx, y + dy, z); if (!v) continue
        for (let k = v.items.length - 1; k >= 0; k--) {
          const id = v.items[k].id
          if (bloquea(id) && !c.esCambioPiso(id) && !v.items[k].actionId) { hall.push({ codigo: 'puerta_tapada', pos: [x + dx, y + dy, z], id }); if (reparar && !(c.noTocar?.(x + dx, y + dy, z))) quitar(v, k, 'puerta_tapada') }
        }
      }
    }
    // escaleras y rejillas: nada encima
    if (t.items.some((i: any) => c.esCambioPiso(i.id) || i.id === 435 || i.id === 1948)) {
      for (let k = t.items.length - 1; k >= 0; k--) {
        const id = t.items[k].id
        if (suelo(id) || borde(id) || esMuroId(id) || c.esCambioPiso(id) || id === 435 || id === 1948 || t.items[k].actionId) continue
        if (bloquea(id) || c.flags(id).unmove === undefined) { hall.push({ codigo: 'escalera_tapada', pos: [x, y, z], id }); if (fix) quitar(t, k, 'escalera_tapada') }
      }
    }
  }
  if(T(1511,1382,7)||T(1512,1382,7)||T(1513,1382,7))for(const [x,id]of [[1511,3517],[1512,3524],[1513,3518]]) {
    if(!T(x,1382,7)?.items.some((i:any)=>i.id===id))hall.push({codigo:'altar_incompleto',pos:[x,1382,7],id})
  }
  return { hallazgos: hall, arreglos }
}

// ── Uso por línea de comandos (solo lectura) ─────────────────────────────────────────────────────────────────────
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { createRequire } = await import('node:module')
  const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
  const { JSDOM } = requireYatme('jsdom'); (globalThis as any).DOMParser = new JSDOM('').window.DOMParser
  const protobuf = requireYatme('protobufjs')
  const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')
  const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
  const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
  const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
  const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
  const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')
  const RAIZ = path.resolve(AQUI, '../../..'), MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
  const leer = (p: string) => fs.readFileSync(p, 'utf8')
  const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
  const things = path.join(RAIZ, 'client/otclient/data/things/1525')
  const dec: any = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances').decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
  const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
  const tipo = new Map<number, string>(), nombre = new Map<number, string>(), cp = new Set<number>()
  for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item ([^>]*?)(\/>|>([\s\S]*?)<\/item>)/g)) {
    const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a = m[1].match(/toid="(\d+)"/), n = m[1].match(/name="([^"]*)"/)
    const ids = id ? [+id[1]] : de && a ? Array.from({ length: +a[1] - +de[1] + 1 }, (_, i) => +de[1] + i) : []
    const t = m[3]?.match(/key="type" value="([a-z]+)"/)?.[1], f = /key="floorchange"/.test(m[3] ?? '')
    for (const i of ids) { if (n) nombre.set(i, n[1]); if (t) tipo.set(i, t); if (f) cp.add(i) }
  }
  const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml'))), nextId = { value: 1 }
  const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
  const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
  const doodads: any[] = [], carpets: any[] = [], tables: any[] = []
  for (const f of ['doodads.xml', 'tiny_borders.xml', 'trees.xml']) { const xml = leer(path.join(MAT, 'brushs', f)); const cc = parseCarpetBrushesXml(xml, nextId); carpets.push(...cc.carpets); tables.push(...cc.tables); doodads.push(...parseDoodadBrushesXml(xml, nextId)) }
  const reg = new BrushRegistry(grounds, borders, walls, carpets, tables, doodads)
  const mapa = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
  const map = parseOtbm(new Uint8Array(fs.readFileSync(mapa)))
  const caja = (arg('--caja') ?? '1366,1300,1660,1495').split(',').map(Number) as [number, number, number, number]
  const { hallazgos } = revisar({ tiles: map.tiles, reg, flags: id => objetos.get(id)?.flags ?? {}, tipo: id => tipo.get(id), nombre: id => nombre.get(id) ?? '', esCambioPiso: id => cp.has(id), caja, zs: [4, 5, 6, 7] })
  const cuenta: Record<string, number> = {}
  for (const h of hallazgos) cuenta[h.codigo] = (cuenta[h.codigo] ?? 0) + 1
  console.log(`${path.basename(mapa)} caja ${caja.join(',')}: ${hallazgos.length} errores ${JSON.stringify(cuenta)}`)
  for (const h of hallazgos.slice(0, 40)) console.log(`  ${h.codigo} ${h.pos.join(',')} id ${h.id} ${nombre.get(h.id) ?? ''}`)
  if (arg('--json')) fs.writeFileSync(arg('--json')!, JSON.stringify({ cuenta, hallazgos }, null, 1))
  process.exit(hallazgos.length ? 1 : 0)
}
