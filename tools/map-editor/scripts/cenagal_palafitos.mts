// MARISMAS DE CENAGAL · parte (c): los Palafitos de los Anguileros. El poblado de la banda, en el piso 6 sobre la laguna
// de ciénaga al norte del palafito de Cosme: tres plataformas de tablas unidas por pasarelas, con el brasero en la del
// centro, barriles y cajas; redes de pesca tendidas en la orilla de abajo. Se sube por una escalera de madera desde la
// orilla sur. Los arponeros de arriba son decorado (monstruos normales, sin ataque especial desde la altura: decisión
// del usuario del 5-nov). Plano: vault OT-MMO/mapas/marismas-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/cenagal_palafitos.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CENAGAL-PALAFITOS]'
type P2 = [number, number]; type P3 = [number, number, number]
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-CANALES]'))) throw new Error('falta [CENAGAL-CANALES]')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cenagal: los Palafitos de los Anguileros')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── 1. Plataformas y pasarelas (piso 6) ───────────────────────────────────────────────────────────────────────────────
const PLAT = { oeste: [1528, 2049, 1535, 2054], este: [1540, 2048, 1548, 2054], centro: [1535, 2056, 1541, 2060] }
const PASARELAS: [P2, P2][] = [[[1532, 2055], [1532, 2058]], [[1532, 2058], [1534, 2058]], [[1542, 2058], [1544, 2058]], [[1544, 2055], [1544, 2061]]]
const ESCALERA: P2 = [1544, 2062]   // 1958 en el 7 (sube al norte) · 469 en el 6
const Z6 = new Set<string>()
for (const [x0, y0, x1, y1] of Object.values(PLAT)) for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) Z6.add(k2(x, y))
for (const [[ax, ay], [bx, by]] of PASARELAS) for (let y = Math.min(ay, by); y <= Math.max(ay, by); y++) for (let x = Math.min(ax, bx); x <= Math.max(ax, bx); x++) Z6.add(k2(x, y))
const fallos: string[] = []
for (const k of Z6) { const [x, y] = de(k); if (T(x, y, 6)) fallos.push(`(${k},6) ya existe`); if (T(x, y)?.houseId) fallos.push(`casa en (${k})`) }
if (!/dirt|grass|mud|swampdirt/.test(brocha(...ESCALERA) ?? '')) fallos.push(`la escalera (${ESCALERA}) no está en tierra: ${brocha(...ESCALERA)}`)
if (fallos.length) { console.error(fallos.join('\n')); process.exit(1) }
for (const k of Z6) { const [x, y] = de(k); suelo(x, y, 6, 'wooden floor'); suma('tablas_z6') }
mut.borderizeSelection(tocadas)
mut.setTileItems(ESCALERA[0], ESCALERA[1], 6, [{ id: 469 }])
poner(ESCALERA[0], ESCALERA[1], 7, 1958)

// ── 2. Decorado ───────────────────────────────────────────────────────────────────────────────────────────────────────
const BRASERO: P2 = [1538, 2058]
poner(...BRASERO, 6, 3510)
for (const [x, y, id] of [[1529, 2049, 2519], [1530, 2049, 2523], [1535, 2049, 116], [1547, 2048, 2471], [1548, 2049, 2519], [1540, 2048, 117],
  [1528, 2054, 2744], [1548, 2054, 2744], [1541, 2060, 2523]] as [number, number, number][]) poner(x, y, 6, id)
// redes de pesca tendidas en la orilla sur de la laguna (piso 7), a los lados de la escalera
for (const x of [1538, 1539, 1540, 1548, 1549]) { const t = T(x, 2062); if (t && !/swamp|sea|water/.test(brocha(x, 2062) ?? 'sea')) { mut.paintWall(x, 2062, 7, wb('fishing net')); suma('redes') } }
const rack = db('weapon rack - empty'); mut.paintDoodad(1546, 2051, 6, rack)

// ── 3. BFS 3D desde la plaza de Juncobruma ────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const SALTOS = new Map<string, P3>([[`${ESCALERA[0]},${ESCALERA[1]},7`, [ESCALERA[0], ESCALERA[1] - 1, 6]], [`${ESCALERA[0]},${ESCALERA[1]},6`, [ESCALERA[0], ESCALERA[1] + 1, 7]]])
const INI: P3 = [1400, 1995, 7]
const pasos = new Map<string, number>([[INI.join(','), 0]]), cola: P3[] = [INI]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], d = pasos.get(`${x},${y},${z}`)!, s = SALTOS.get(`${x},${y},${z}`)
  const vs: P3[] = s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  for (const v of vs) { if (v[0] < 1230 || v[0] > 1570 || v[1] < 1965 || v[1] > 2210) continue; const k = v.join(','); if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.set(k, d + 1); cola.push(v) } }
}
const z6ok = [...Z6].filter(k => pasos.has(`${k},6`)).length
if (z6ok < Z6.size * 0.85) fallos.push(`plataformas: solo ${z6ok}/${Z6.size} alcanzables`)
for (const [n, p] of [['plataforma oeste', [1531, 2051, 6]], ['plataforma este', [1544, 2051, 6]], ['brasero', [1537, 2058, 6]], ['Cosme', [1527, 2085, 7]]] as [string, P3][])
  if (!pasos.has(p.join(','))) fallos.push(`${n} ${p} inalcanzable`)
console.log(`escalera ${ESCALERA} · plataformas ${z6ok}/${Z6.size} · pasos a la escalera ${pasos.get(`${ESCALERA[0]},${ESCALERA[1] + 1},7`)} · al brasero ${pasos.get('1537,2058,6')}`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: los Palafitos de los Anguileros (tools/map-editor/scripts/cenagal_palafitos.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }

// ── 4. La banda en las plataformas (decorado: monstruos normales) ─────────────────────────────────────────────────────
let monXml = fs.readFileSync(MONS, 'utf8')
const spawn = (c: P3, lista: [string, number, number][]) => `\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="${c[2]}" radius="2">\n${lista.map(([n, dx, dy]) => `\t\t<monster name="${n}" x="${dx}" y="${dy}" z="${c[2]}" spawntime="80" />`).join('\n')}\n\t</monster>\n`
const nuevos = spawn([1531, 2051, 6], [['Arponero Anguilero', 0, 0], ['Anguilero', 2, 2]])
  + spawn([1544, 2051, 6], [['Arponero Anguilero', 0, 0], ['Anguilero', 2, 1], ['Curandera de los Canales', -2, 2]])
  + spawn([1538, 2058, 6], [['Anguilero', -2, 0], ['Arponero Anguilero', 2, 1]])
for (const n of ['Arponero Anguilero', 'Anguilero', 'Curandera de los Canales']) if (!monXml.includes(`name="${n}"`)) throw new Error(`monstruo ${n} no existe en el mapa`)
monXml = monXml.replace(/<\/monsters>\s*$/, nuevos + '</monsters>\n')
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-PALAFITOS-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-PALAFITOS-vigilia-monster.xml`)) }
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml)
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)} (7 de la banda en las plataformas)`)
