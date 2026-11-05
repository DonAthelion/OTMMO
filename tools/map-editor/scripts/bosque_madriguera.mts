// BOSQUE DEL TUERTO · parte (c): la Madriguera de la Loma, un pasadizo de cueva por dentro de la roca de la Loma del
// Tuerto (piso 7, tapado por la terraza del piso 6) que une la ladera oeste con la este: el primer atajo del juego, sin
// escaleras. Una sala a mitad con ratas y serpientes (niveles 3-6) y un cofre de una vez por personaje (actionId 46521,
// server/scripts/bosque/madriguera.lua). Debajo de la loma ya está la Cueva de los Contrabandistas (pisos 8-9): por eso
// va en el piso 7. Plano: vault OT-MMO/mapas/bosque-tuerto-diversidad.md. Requiere [BOSQUE-LOMA].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/bosque_madriguera.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[BOSQUE-MADRIGUERA]'
type P2 = [number, number]

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[BOSQUE-LOMA]'))) throw new Error('falta [BOSQUE-LOMA] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Bosque: la Madriguera de la Loma')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const k2 = (x: number, y: number) => `${x},${y}`

// ── 1. El pasadizo: de oeste a este a la altura de y 1354, con una sala en el centro ─────────────────────────────
const Y = 1354, SALA: P2 = [1240, 1353]
const roca = (x: number, y: number) => brocha(x, y) === 'mountain'
let x0 = 1243; while (roca(x0 - 1, Y)) x0--   // primera casilla de roca por el oeste
let x1 = 1243; while (roca(x1 + 1, Y)) x1++   // última por el este
if (x1 - x0 < 20) throw new Error(`la loma en y ${Y} solo tiene ${x1 - x0 + 1} casillas de roca`)
const tunel = new Set<string>()
// zigzag suave: la fila Y siempre, y la de al lado (arriba o abajo) donde serpentea: así nunca queda un paso en diagonal
for (let x = x0; x <= x1; x++) { const dy = Math.round(Math.sin((x - x0) / 4) * 0.8); tunel.add(k2(x, Y)); if (dy) tunel.add(k2(x, Y + dy)) }
for (let y = SALA[1] - 2; y <= SALA[1] + 2; y++) for (let x = SALA[0] - 4; x <= SALA[0] + 4; x++) if (Math.hypot((x - SALA[0]) / 4.5, (y - SALA[1]) / 2.6) <= 1) tunel.add(k2(x, y))
for (const k of tunel) { const [x, y] = k.split(',').map(Number); if (!T(x, y, 6) && x > x0 + 2 && x < x1 - 2) throw new Error(`(${x},${y}) sin techo en el piso 6`); suelo(x, y, 'cave') }
// bocas: la primera casilla de fuera de cada lado, de tierra
suelo(x0 - 1, Y, 'dirt'); suelo(x1 + 1, Y, 'dirt')
mut.borderizeSelection(tocadas)
const COFRE: P2 = [SALA[0] + 3, SALA[1] - 1]
mut.addItem(COFRE[0], COFRE[1], 7, { id: 2472, actionId: 46521 })
for (const [x, y, id] of [[SALA[0] - 3, SALA[1] + 1, 1855], [SALA[0] - 2, SALA[1] - 1, 3653]] as [number, number, number][]) if (k2(x, y) !== k2(...COFRE) && objetos.has(id)) mut.addItem(x, y, 7, { id: id === 3653 ? 1857 : id })

// ── 2. Comprobaciones: se cruza de punta a punta y se llega desde el templo ───────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const vis = new Set<string>(['1512,1397']), cola: P2[] = [[1512, 1397]]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } }
const fallos: string[] = []
for (const k of tunel) if (!vis.has(k)) { const [x, y] = k.split(",").map(Number); fallos.push(`(${k}) del pasadizo inalcanzable: ${T(x, y)?.items.map((i: any) => i.id + (flags(i.id).unpass ? "!" : "")).join("/")}`) }
if (!vis.has(k2(x0 - 1, Y)) || !vis.has(k2(x1 + 1, Y))) fallos.push('alguna boca no se alcanza desde fuera')
// cruzar: BFS solo por el pasadizo de boca a boca
const dentro = new Set([...tunel, k2(x0 - 1, Y), k2(x1 + 1, Y)]), v2 = new Set([k2(x0 - 1, Y)]), c2: P2[] = [[x0 - 1, Y]]
for (let i = 0; i < c2.length; i++) { const [x, y] = c2[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (!v2.has(k) && dentro.has(k) && pisable(x + dx, y + dy)) { v2.add(k); c2.push([x + dx, y + dy]) } } }
if (!v2.has(k2(x1 + 1, Y))) fallos.push('el pasadizo no se cruza de oeste a este')
const libres = [...tunel].filter(k => Math.hypot(Number(k.split(',')[0]) - SALA[0], Number(k.split(',')[1]) - SALA[1]) <= 4 && k !== k2(...COFRE)).map(k => k.split(',').map(Number) as P2)
console.log(`pasadizo x ${x0}-${x1} (${tunel.size} casillas) · sala ${SALA} · cofre ${COFRE} · sitios de spawn ${libres.length}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.slice(0, 10).join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: la Madriguera de la Loma (tools/map-editor/scripts/bosque_madriguera.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-MADRIGUERA-vigilia.otbm`)) }
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes(`centerx="${SALA[0]}" centery="${SALA[1]}" centerz="7"`)) throw new Error(`${MONS}: sin </monsters> o ya tiene el spawn de la madriguera`)
const elegidos = [0, 0.33, 0.66, 0.9].map(f => libres[Math.floor(f * libres.length)])
const spawn = [`\t<monster centerx="${SALA[0]}" centery="${SALA[1]}" centerz="7" radius="4">`,
  ...elegidos.map(([x, y], i) => `\t\t<monster name="${i % 2 ? 'Serpiente' : 'Rata'}" x="${x - SALA[0]}" y="${y - SALA[1]}" z="7" spawntime="60" />`), '\t</monster>'].join('\n')
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawn + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
