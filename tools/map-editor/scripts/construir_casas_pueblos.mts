// Casas de alquiler en los pueblos (parte 3 del Portador de Luz: vault OT-MMO/premium/plan-portador-y-casas.md).
// Convierte edificios YA construidos y sin uso (sin NPC, sin misión) de la Aldea del Molino, Fuerte Brasa, Juncobruma,
// Salmuera y Hollín Alto en casas de Canary: casillas de casa (houseId) en el interior y en la puerta, doorId = 1 en la
// puerta, fuera lo movible y las camas del mapa (Canary los descarta en una casa), y su entrada en vigilia-house.xml.
// No levanta paredes ni tejados: los edificios ya los tienen (Regla 16: no se rehace nada a mano).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_casas_pueblos.mts [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// Por defecto lee y ESCRIBE maps/vigilia/vigilia.otbm + vigilia-house.xml (la fuente que publica el panel), con copia
// vigilia.otbm.bak-antes-casas-pueblos-AAAAMMDD al lado. --salida: escribe en otra carpeta y no toca la fuente.
// --seco: solo dice lo que haría. Se niega si alguna casa del plan ya existe (no se corre dos veces) o si la validación
// de la Regla 15 (reglasCasas.validarCasas) da errores en las casas nuevas.
// Las de Vigilia NO se tocan: las 55 ya existen; el juego (server/scripts/casas/datos.lua) elige cuáles se alquilan.
import fs from 'node:fs'
import path from 'node:path'
import { cargarContexto, reglas, RAIZ } from './casas_node.mts'

const { serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { serializeHousesXml } = await import('../yatme/src/lib/sidecars.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = path.resolve(arg('--salida') ?? path.dirname(MAPA))
const SECO = process.argv.includes('--seco')
if (SALIDA.includes(`${path.sep}server${path.sep}`)) { console.error('nunca escribir en server/'); process.exit(2) }

// puerta = la casilla de la puerta del edificio (ya está en el mapa). El alquiler de verdad lo decide el juego
// (datos.lua); aquí se escribe el mismo para que houses.xml no diga otra cosa.
const PLAN = [
  { id: 56, nombre: 'Aldea del Molino, casa del Camino', puerta: [1374, 1385, 7], alquiler: 75 },
  { id: 57, nombre: 'Aldea del Molino, casa del Río', puerta: [1408, 1398, 7], alquiler: 60 },
  { id: 58, nombre: 'Fuerte Brasa, cabaña del Pinar', puerta: [1517, 1217, 7], alquiler: 40 },
  { id: 59, nombre: 'Fuerte Brasa, casa de la Empalizada', puerta: [1505, 1220, 7], alquiler: 110 },
  { id: 60, nombre: 'Juncobruma, casa de los Juncos', puerta: [1395, 1981, 7], alquiler: 110 },
  { id: 61, nombre: 'Juncobruma, casa del Embarcadero', puerta: [1420, 1988, 7], alquiler: 110 },
  { id: 62, nombre: 'Salmuera, casa de la Lonja', puerta: [997, 1996, 7], alquiler: 110 },
  { id: 63, nombre: 'Salmuera, casa del Acantilado', puerta: [1008, 1996, 7], alquiler: 110 },
  { id: 64, nombre: 'Hollín Alto, casa de la Forja', puerta: [1088, 2711, 7], alquiler: 180 },
]
const MAX_CASILLAS = 150

const { map, ctx, rutaCasas } = cargarContexto(MAPA)
const o = ctx.objetos
const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
const tieneSuelo = (t: any) => !!t && t.items.some((i: any) => o.esSuelo(i.id))
const esMuro = (t: any) => !!t && t.items.some((i: any) => o.esPared(i.id))
const esPuerta = (t: any) => !!t && t.items.some((i: any) => o.tipo(i.id) === 'door')
const DIR = [[0, -1], [0, 1], [-1, 0], [1, 0]]

const yaHay = new Set(ctx.casas.map((c: any) => c.id))
const repetidas = PLAN.filter(p => yaHay.has(p.id))
if (repetidas.length) { console.error(`ya existen en ${rutaCasas}: ${repetidas.map(p => p.id).join(', ')} (no se corre dos veces)`); process.exit(1) }
const casillasCasa = new Set<string>()
for (const t of map.tiles.values()) if ((t as any).houseId) casillasCasa.add(`${t.x},${t.y},${t.z}`)

const nuevas: any[] = []
const informe: string[] = []
for (const p of PLAN) {
  const [px, py, pz] = p.puerta
  const tp = T(px, py, pz)
  if (!esPuerta(tp)) throw new Error(`casa ${p.id}: en ${px},${py},${pz} no hay puerta`)
  // dentro = la vecina pisable desde la que el relleno queda cerrado por muros; fuera = la opuesta
  let interior: Set<string> | null = null, fuera: number[] | null = null
  for (const [dx, dy] of DIR) {
    const ini = [px + dx, py + dy]
    if (!tieneSuelo(T(ini[0], ini[1], pz)) || esMuro(T(ini[0], ini[1], pz))) continue
    const vistos = new Set<string>([`${ini[0]},${ini[1]},${pz}`]), cola = [ini]
    let fuga = false
    while (cola.length && !fuga) {
      const [x, y] = cola.pop()!
      for (const [ex, ey] of [...DIR, [1, 1], [1, -1], [-1, 1], [-1, -1]]) {
        const nx = x + ex, ny = y + ey, k = `${nx},${ny},${pz}`
        if (vistos.has(k) || (nx === px && ny === py)) continue
        const t = T(nx, ny, pz)
        if (esMuro(t)) continue
        if (!tieneSuelo(t)) { fuga = true; break }          // borde abierto al vacío
        if (Math.abs(ex) + Math.abs(ey) === 2) {            // en diagonal solo si no la cierran dos muros
          if (esMuro(T(x + ex, y, pz)) && esMuro(T(x, y + ey, pz))) continue
        }
        vistos.add(k); cola.push([nx, ny])
        if (vistos.size > MAX_CASILLAS) { fuga = true; break }
      }
    }
    if (!fuga) { interior = vistos; fuera = [px - dx, py - dy, pz]; break }
  }
  if (!interior || !fuera) throw new Error(`casa ${p.id}: desde la puerta ${px},${py},${pz} no hay un interior cerrado (≤ ${MAX_CASILLAS} casillas)`)
  for (const k of interior) if (casillasCasa.has(k)) throw new Error(`casa ${p.id}: ${k} ya es de otra casa`)
  if (!tieneSuelo(T(fuera[0], fuera[1], fuera[2])) || esMuro(T(fuera[0], fuera[1], fuera[2]))) throw new Error(`casa ${p.id}: la salida ${fuera} no es pisable`)

  const quitados: string[] = []
  for (const k of [...interior, `${px},${py},${pz}`]) {
    const t: any = map.tiles.get(k)
    const antes = t.items.length
    const fuera_ = t.items.filter((i: any) => o.movible(i.id) || o.tipo(i.id) === 'bed')
    t.items = t.items.filter((i: any) => !(o.movible(i.id) || o.tipo(i.id) === 'bed'))
    if (t.items.length !== antes) quitados.push(`${k} ${fuera_.map((i: any) => i.id).join('+')}`)
    t.houseId = p.id
    casillasCasa.add(k)
  }
  const puerta = tp!.items.find((i: any) => o.tipo(i.id) === 'door') as any
  puerta.houseDoorId = 1
  nuevas.push({ id: p.id, name: p.nombre, entryX: fuera[0], entryY: fuera[1], entryZ: fuera[2], rent: p.alquiler, townId: 1, size: 0, clientId: 0, guildhall: false, beds: 0 })
  informe.push(`casa ${p.id} «${p.nombre}»: ${interior.size} casillas + puerta ${px},${py},${pz} · salida ${fuera.join(',')}${quitados.length ? ` · quitado: ${quitados.join('; ')}` : ''}`)
}

// size = área transitable medida (la misma cuenta que el validador), y validación de las casas nuevas
ctx.casas.push(...nuevas)
for (const c of nuevas) c.size = reglas.areaTransitable(ctx, c.id).total
const v = reglas.validarCasas(ctx, { soloCasas: nuevas.map(c => c.id) })
console.log(informe.join('\n'))
console.log(`\nvalidación de las casas nuevas: ${v.resumen.errores} errores, ${v.resumen.avisos} avisos, ${v.resumen.info} info`)
for (const pr of v.problemas)
  console.log(`  [${pr.severidad}] casa ${pr.casa} ${pr.codigo}: ${pr.mensaje} ${pr.posiciones.slice(0, 4).map(q => `${q.x},${q.y},${q.z}`).join(' ')}`)
for (const c of nuevas) console.log(`  ${c.id} size=${c.size} rent=${c.rent} entry=${c.entryX},${c.entryY},${c.entryZ}`)
if (v.resumen.errores) { console.error('\nHay errores: no se escribe nada.'); process.exit(1) }
if (SECO) { console.log('\n--seco: no se escribe nada.'); process.exit(0) }

fs.mkdirSync(SALIDA, { recursive: true })
const destMapa = path.join(SALIDA, path.basename(MAPA))
if (destMapa === MAPA) {
  const hoy = new Date().toISOString().slice(0, 10).replace(/-/g, '')
  fs.copyFileSync(MAPA, `${MAPA}.bak-antes-casas-pueblos-${hoy}`)
}
fs.writeFileSync(destMapa, await serializeOtbm(map))
fs.writeFileSync(path.join(SALIDA, path.basename(rutaCasas)), serializeHousesXml(ctx.casas as any))
if (SALIDA !== path.dirname(MAPA)) for (const suf of ['zones', 'monster', 'npc']) {
  const f = path.join(path.dirname(MAPA), `${path.basename(MAPA, '.otbm')}-${suf}.xml`)
  if (fs.existsSync(f)) fs.copyFileSync(f, path.join(SALIDA, path.basename(f)))
}
console.log(`\nescrito: ${destMapa} y ${path.join(SALIDA, path.basename(rutaCasas))}`)
