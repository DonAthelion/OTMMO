// Quita del mapa principal las COPIAS VIEJAS de las dungeons que ya son instancias (plantillas .otbm en
// server/world/instancias/, vault OT-MMO/dungeons/instancias.md §5 paso 5): la Fortaleza de los Bandidos (z7, en el mar
// al este), el salón de Gorruk (z10) y, por el combinado, la Cripta del Rey Hueco (z8). Se aplica UNA vez (marca
// «[SIN-COPIAS-DUNGEONS]» en la descripción del mapa), con respaldo y comprobaciones.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/quitar_copias_dungeons.mts [--origen DIR] [--salida DIR] [--seco]
//
//   --origen DIR   carpeta con vigilia.otbm, vigilia-*.xml y construccion.json (por defecto maps/vigilia)
//   --salida DIR   dónde escribir (por defecto, la misma carpeta de --origen; si es otra, copia también lo que no cambia)
//   --seco         solo comprueba e informa
//
// Qué quita (rectángulos medidos en maps/vigilia/vigilia.otbm el 23-oct; el script se niega si encuentra otra cosa):
//   Fortaleza  x 1796-1883, y 1166-1415, z7: 4 copias de 60 × 30 (zona 35) + 14 casillas de bosque de relleno
//              alrededor (construir_fortaleza.mts, después movidas al mar del este). 20 416 casillas.
//   Gorruk     x 1800-1851, y 960-1133, z10: 4 copias de 52 × 30 (zona 56, construir_tierras_altas.mts). 6 240.
//   Zonas 35 y 56 de vigilia-zones.xml (ningún script de server/scripts las usa). No hay spawns ni NPC en esos
//   rectángulos (los monstruos de las copias los creaba Lua).
// No toca los portales del mundo (Fortaleza 1178,1400,7 · Gorruk 1640,1121,10 · Cripta 1556,1432,7) ni nada fuera de
// los rectángulos (lo comprueba casilla a casilla antes de escribir).
//
// La CRIPTA no vive en vigilia.otbm: sus 4 copias (z8, x 1100-1171, y 903-1039) están en server/world/otmmo.otbm y
// combinar_mundo.py las copia al combinado (recuadro CRIPTA). Cuando vigilia.otbm lleva la marca [SIN-COPIAS-DUNGEONS],
// combinar_mundo.py deja de copiarlas: el primer combinado después de aplicar este script ya sale sin ellas y, una
// vez publicado, server/world/otmmo.otbm tampoco las tiene.
//
// Después: ensayo en seco del panel → publicar (reinicio) → generar_minimapa.mts (mapa-mundo.otmm sin las copias).
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const { JSDOM } = requireYatme('jsdom')
;(globalThis as any).DOMParser = new JSDOM('').window.DOMParser

const { parseOtbm, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const RAIZ = path.resolve(AQUI, '../../..')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const ORIGEN = path.resolve(arg('--origen') ?? path.join(RAIZ, 'maps/vigilia'))
const SALIDA = path.resolve(arg('--salida') ?? ORIGEN)
const SECO = process.argv.includes('--seco')
const MARCA = '[SIN-COPIAS-DUNGEONS]'
for (const d of [ORIGEN, SALIDA]) if (d.includes(`${path.sep}server${path.sep}`) || d.endsWith(`${path.sep}server`)) throw new Error('nunca sobre server/')

type Rect = { nombre: string, x0: number, y0: number, x1: number, y1: number, z: number, zona: number }
const RECTS: Rect[] = [
  { nombre: 'Fortaleza', x0: 1796, y0: 1166, x1: 1883, y1: 1415, z: 7, zona: 35 },
  { nombre: 'Gorruk', x0: 1800, y0: 960, x1: 1851, y1: 1133, z: 10, zona: 56 },
]
const PORTALES: [string, number, number, number][] = [['Fortaleza', 1178, 1400, 7], ['Gorruk', 1640, 1121, 10], ['Cripta', 1556, 1432, 7]]
const enRect = (r: Rect, x: number, y: number) => x >= r.x0 && x <= r.x1 && y >= r.y0 && y <= r.y1

const MAPA = path.join(ORIGEN, 'vigilia.otbm')
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) { console.error(`${MAPA} ya tiene ${MARCA}: no hay nada que quitar.`); process.exit(1) }
if (!map.rawDescriptions.some((d: string) => d.includes('[TIERRASALTAS]'))) { console.error(`${MAPA} no tiene [TIERRASALTAS]`); process.exit(1) }

// ── Comprobar y quitar ───────────────────────────────────────────────────────────────────────────────────────
const fallos: string[] = []
const quitar: string[] = []
const quitarSet = new Set<string>()
const informe: Record<string, { casillas: number, enZona: number }> = {}
const antes = new Map<string, any>()
for (const [k, t] of map.tiles) antes.set(k, t)
for (const r of RECTS) informe[r.nombre] = { casillas: 0, enZona: 0 }
for (const [k, t] of map.tiles) {
  for (const r of RECTS) {
    if (!enRect(r, t.x, t.y)) continue
    // en el recuadro solo puede haber la copia (su piso) y nada de otro piso, casa ni zona ajena: si no, alguien
    // construyó encima (p. ej. la región 3) y el script se niega
    if (t.z !== r.z) { fallos.push(`${r.nombre}: casilla en otro piso (${t.x},${t.y},${t.z})`); continue }
    if (t.houseId) fallos.push(`${r.nombre}: casa ${t.houseId} en (${t.x},${t.y},${t.z})`)
    const zonas: number[] = t.zones ?? []
    if (zonas.some(z => z !== r.zona)) fallos.push(`${r.nombre}: zona ajena ${zonas} en (${t.x},${t.y},${t.z})`)
    informe[r.nombre].casillas++
    if (zonas.includes(r.zona)) informe[r.nombre].enZona++
    quitar.push(k); quitarSet.add(k)
  }
}
// las zonas 35 y 56 no pueden quedar fuera de su recuadro (sería otra cosa con el mismo número)
for (const t of map.tiles.values()) for (const r of RECTS) if ((t.zones ?? []).includes(r.zona) && !(enRect(r, t.x, t.y) && t.z === r.z)) fallos.push(`zona ${r.zona} fuera del recuadro en (${t.x},${t.y},${t.z})`)
for (const [n, x, y, z] of PORTALES) if (RECTS.some(r => r.z === z && enRect(r, x, y))) fallos.push(`el portal de ${n} cae dentro de un recuadro`)
if (informe.Fortaleza.enZona !== 7200) fallos.push(`Fortaleza: ${informe.Fortaleza.enZona} casillas de la zona 35 (se esperaban 7 200 = 4 × 60 × 30)`)
if (informe.Gorruk.enZona !== 6240) fallos.push(`Gorruk: ${informe.Gorruk.enZona} casillas de la zona 56 (se esperaban 6 240 = 4 × 52 × 30)`)
for (const k of quitar) map.tiles.delete(k)
// diff casilla a casilla: fuera de los recuadros no cambia nada (el mismo objeto de casilla)
let iguales = 0
for (const [k, t] of antes) {
  const quitada = quitarSet.has(k)
  if (quitada) { if (map.tiles.has(k)) fallos.push(`no se quitó ${k}`); continue }
  if (map.tiles.get(k) !== t) fallos.push(`cambió ${k} fuera de los recuadros`); else iguales++
}
if (map.tiles.size !== antes.size - quitar.length) fallos.push('el recuento de casillas no cuadra')

// zonas XML
const zonasXml = fs.readFileSync(path.join(ORIGEN, 'vigilia-zones.xml'), 'utf8')
let zonasNuevo = zonasXml
for (const r of RECTS) {
  const re = new RegExp(`\\s*<zone [^>]*zoneid="${r.zona}"[^>]*/>`)
  if (!re.test(zonasNuevo)) fallos.push(`vigilia-zones.xml sin la zona ${r.zona}`)
  zonasNuevo = zonasNuevo.replace(re, '')
}
// spawns y NPC dentro de los recuadros (no debería haber)
for (const f of ['vigilia-monster.xml', 'vigilia-npc.xml']) {
  const xml = fs.readFileSync(path.join(ORIGEN, f), 'utf8')
  for (const m of xml.matchAll(/centerx="(\d+)" centery="(\d+)" centerz="(\d+)"/g)) {
    const [x, y, z] = [+m[1], +m[2], +m[3]]
    if (RECTS.some(r => r.z === z && enRect(r, x, y))) fallos.push(`${f}: spawn en (${x},${y},${z}) dentro de un recuadro`)
  }
}

for (const r of RECTS) console.log(`${r.nombre}: x ${r.x0}-${r.x1}, y ${r.y0}-${r.y1}, z${r.z}: ${informe[r.nombre].casillas} casillas (${informe[r.nombre].enZona} de la zona ${r.zona})`)
console.log(`total quitadas ${quitar.length}; casillas que quedan ${map.tiles.size} (antes ${antes.size}); sin cambios fuera: ${iguales}`)
console.log('Cripta: sus 4 copias (z8) no están aquí; combinar_mundo.py deja de copiarlas al ver la marca ' + MARCA)
if (fallos.length) { console.error(`FALLOS (${fallos.length}):\n` + fallos.slice(0, 40).join('\n')); process.exit(1) }

// ── Escribir ───────────────────────────────────────────────────────────────────────────────────────────────────
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: sin las copias viejas de la Fortaleza, Gorruk y la Cripta (ya son instancias; tools/map-editor/scripts/quitar_copias_dungeons.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const sello = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of fs.readdirSync(ORIGEN).filter(f => /^vigilia[^.]*\.(otbm|xml)$/.test(f) || f === 'construccion.json')) fs.copyFileSync(path.join(ORIGEN, f), path.join(resp, `${sello}-SIN-COPIAS-${f}`))
fs.mkdirSync(SALIDA, { recursive: true })
if (SALIDA !== ORIGEN) for (const f of fs.readdirSync(ORIGEN).filter(f => /^vigilia-[^.]*\.(xml|json)$/.test(f) || f === 'construccion.json' || f === 'reservas.json')) fs.copyFileSync(path.join(ORIGEN, f), path.join(SALIDA, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(SALIDA, 'vigilia.otbm'), bytes)
fs.writeFileSync(path.join(SALIDA, 'vigilia-zones.xml'), zonasNuevo)
const cj = path.join(SALIDA, 'construccion.json')
if (fs.existsSync(cj)) {
  const c = JSON.parse(fs.readFileSync(cj, 'utf8'))
  c.sin_copias_dungeons = { fecha: sello, rectangulos: RECTS, quitadas: Object.fromEntries(RECTS.map(r => [r.nombre, informe[r.nombre].casillas])), cripta: 'la quita combinar_mundo.py (recuadro CRIPTA, z8)' }
  fs.writeFileSync(cj, JSON.stringify(c, null, 1))
}
console.log(`${path.join(SALIDA, 'vigilia.otbm')}: ${bytes.length} bytes, ${map.tiles.size} casillas; respaldo ${resp}/${sello}-SIN-COPIAS-*`)
