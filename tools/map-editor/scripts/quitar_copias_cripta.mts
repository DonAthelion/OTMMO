// VERSIÓN SOLO CRIPTA de quitar_copias_dungeons.mts (la Fortaleza y Gorruk ya se quitaron con quitar_copias_fortaleza.mts
// y quitar_copias_gorruk.mts). La Cripta del Rey Hueco ya es instancia (server/world/instancias/cripta.otbm, cripta.lua
// v2 del 27-oct; vault OT-MMO/dungeons/cripta-v2.md §5): sus 4 copias viejas del piso 8 sobran.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/quitar_copias_cripta.mts [--origen DIR] [--salida DIR] [--seco]
//
//   --origen DIR   carpeta con vigilia.otbm y construccion.json (por defecto maps/vigilia)
//   --salida DIR   dónde escribir (por defecto, la misma carpeta de --origen; si es otra, copia también lo que no cambia)
//   --seco         solo comprueba e informa
//
// La Cripta NO vive en vigilia.otbm: sus copias (z8, x 1100-1171, y 900-1039) están en server/world/otmmo.otbm y
// combinar_mundo.py las copia al combinado (recuadro CRIPTA = x 1095-1180, y 895-1065, z8). Este script no quita
// casillas: deja en vigilia.otbm la marca «[SIN-COPIAS-CRIPTA]» y combinar_mundo.py, al verla, deja de copiar ese
// recuadro. El primer combinado después de aplicarlo sale sin ellas y, una vez publicado, server/world/otmmo.otbm
// tampoco las tiene. Antes comprueba (y se niega si no): que en el recuadro de server/world/otmmo.otbm solo hay casillas
// del piso 8, sin casas, y que vigilia.otbm no tiene nada en el recuadro (lo que se quita es exactamente la Cripta vieja),
// que el portal del malecón (1556,1432,7) queda fuera y que tras escribir vigilia.otbm conserva todas sus casillas.
//
// Después: combinar_mundo.py → candidato en maps/staging → ensayo en seco del panel → publicar (reinicio) →
// generar_minimapa.mts (mapa-mundo.otmm sin las copias).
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
const MUNDO = path.join(RAIZ, 'server/world/otmmo.otbm') // SOLO LECTURA
const SECO = process.argv.includes('--seco')
const MARCA = '[SIN-COPIAS-CRIPTA]'
for (const d of [ORIGEN, SALIDA]) if (d.includes(`${path.sep}server${path.sep}`) || d.endsWith(`${path.sep}server`)) throw new Error('nunca sobre server/')

// el mismo recuadro que CRIPTA / CRIPTA_Z de combinar_mundo.py
const R = { x0: 1095, y0: 895, x1: 1180, y1: 1065, z: 8 }
const COPIAS = { x0: 1100, y0: 900, x1: 1171, y1: 1039 } // donde de verdad estaban (cripta.lua vieja, CFG.ANTIGUAS de la v2)
const ESPERADAS = 2816 // 4 copias (medido el 26-oct en el combinado: combinar_mundo.py «cripta: 2816»)
const PORTAL = [1556, 1432, 7]
const en = (r: { x0: number, y0: number, x1: number, y1: number }, x: number, y: number) => x >= r.x0 && x <= r.x1 && y >= r.y0 && y <= r.y1

const fallos: string[] = []
const MAPA = path.join(ORIGEN, 'vigilia.otbm')
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) { console.error(`${MAPA} ya tiene ${MARCA}: no hay nada que quitar.`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[SIN-COPIAS-DUNGEONS]'))) { console.error(`${MAPA} ya tiene [SIN-COPIAS-DUNGEONS]: la Cripta ya no se copia.`); process.exit(1) }
if (!map.rawDescriptions.some((d: string) => d.includes('[SIN-COPIAS-GORRUK]'))) fallos.push(`${MAPA} sin [SIN-COPIAS-GORRUK]: aplicar antes quitar_copias_gorruk.mts`)

// vigilia.otbm: nada en el recuadro del piso 8 (si hubiera algo, sería de Vigilia y combinar_mundo.py ya chocaría)
let enVigilia = 0
for (const t of map.tiles.values()) if (t.z === R.z && en(R, t.x, t.y)) enVigilia++
if (enVigilia) fallos.push(`vigilia.otbm tiene ${enVigilia} casillas en el recuadro de la Cripta (z8): no es solo la Cripta vieja`)

// server/world/otmmo.otbm (solo lectura): lo que combinar_mundo.py copiaría del recuadro
const mundo = parseOtbm(new Uint8Array(fs.readFileSync(MUNDO)))
let copias = 0, fueraCopias = 0, casas = 0
const zonas = new Map<number, number>()
for (const t of mundo.tiles.values()) {
  if (t.z !== R.z || !en(R, t.x, t.y)) continue
  copias++
  if (!en(COPIAS, t.x, t.y)) fueraCopias++
  if (t.houseId) casas++
  for (const z of t.zones ?? []) zonas.set(z, (zonas.get(z) ?? 0) + 1)
}
if (copias !== ESPERADAS) fallos.push(`otmmo.otbm: ${copias} casillas en el recuadro (se esperaban ${ESPERADAS})`)
if (fueraCopias) fallos.push(`otmmo.otbm: ${fueraCopias} casillas del recuadro fuera de las copias (x 1100-1171, y 900-1039)`)
if (casas) fallos.push(`otmmo.otbm: ${casas} casillas con casa en el recuadro`)
if (PORTAL[2] === R.z && en(R, PORTAL[0], PORTAL[1])) fallos.push('el portal del malecón cae en el recuadro')

console.log(`Cripta vieja: x ${R.x0}-${R.x1}, y ${R.y0}-${R.y1}, z${R.z}: ${copias} casillas en server/world/otmmo.otbm` +
  ` (zonas: ${[...zonas].map(([z, n]) => `${z}×${n}`).join(', ') || 'ninguna'}); en vigilia.otbm: ${enVigilia}`)
if (fallos.length) { console.error(`FALLOS (${fallos.length}):\n` + fallos.join('\n')); process.exit(1) }

// ── Escribir: solo la marca (las casillas de vigilia.otbm no cambian) ─────────────────────────────────────────
const antes = map.tiles.size
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: la Cripta del Rey Hueco ya es instancia; combinar_mundo.py deja de copiar sus 4 copias viejas del piso 8 (tools/map-editor/scripts/quitar_copias_cripta.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const sello = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of ['vigilia.otbm', 'construccion.json']) if (fs.existsSync(path.join(ORIGEN, f))) fs.copyFileSync(path.join(ORIGEN, f), path.join(resp, `${sello}-SIN-COPIAS-CRIPTA-${f}`))
fs.mkdirSync(SALIDA, { recursive: true })
if (SALIDA !== ORIGEN) for (const f of fs.readdirSync(ORIGEN).filter(f => /^vigilia-[^.]*\.(xml|json)$/.test(f) || f === 'construccion.json' || f === 'reservas.json')) fs.copyFileSync(path.join(ORIGEN, f), path.join(SALIDA, f))
const bytes = await serializeOtbm(map)
fs.writeFileSync(path.join(SALIDA, 'vigilia.otbm'), bytes)
const vuelta = parseOtbm(new Uint8Array(fs.readFileSync(path.join(SALIDA, 'vigilia.otbm'))))
if (vuelta.tiles.size !== antes || !vuelta.rawDescriptions.some((d: string) => d.includes(MARCA))) { console.error(`la relectura no cuadra: ${vuelta.tiles.size} casillas (antes ${antes})`); process.exit(1) }
const cj = path.join(SALIDA, 'construccion.json')
if (fs.existsSync(cj)) {
  const c = JSON.parse(fs.readFileSync(cj, 'utf8'))
  c.sin_copias_cripta = { fecha: sello, rectangulo: R, quitadas: copias, nota: 'marca para combinar_mundo.py; las casillas estaban en server/world/otmmo.otbm' }
  fs.writeFileSync(cj, JSON.stringify(c, null, 1))
}
console.log(`${path.join(SALIDA, 'vigilia.otbm')}: ${bytes.length} bytes, ${vuelta.tiles.size} casillas (sin cambios) + ${MARCA}; respaldo ${resp}/${sello}-SIN-COPIAS-CRIPTA-*`)
