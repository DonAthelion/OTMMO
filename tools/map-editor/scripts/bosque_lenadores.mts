// BOSQUE DEL TUERTO · parte (d): el campamento de los leñadores, en la orilla este del Arroyo del Tuerto, al norte del
// Camino de Poniente. Plano: vault OT-MMO/mapas/bosque-tuerto-diversidad.md. Requiere [BOSQUE-ARROYO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/bosque_lenadores.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// · Claro de tierra pisada con troncos apilados, carro, 2 chozas (tiendas) y hoguera; cerca baja por el lado del bosque.
//   NPC: Abel (el capataz).
// · Nodos de «recoger»: tronco (5 tocones marcados en el bosque de alrededor) y rueda (1, en la orilla del vado).
// · Escribe server/scripts/bosque/lenadores_plano.lua (BosqueLenadores: npc, hoguera, nodos).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[BOSQUE-LENADORES]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261106
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[BOSQUE-ARROYO]'))) throw new Error('falta [BOSQUE-ARROYO] (parte b)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number) => { const g = T(x, y)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Bosque: los leñadores')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const poner = (x: number, y: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, 7, { id }) }
const despejar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const agua = (x: number, y: number) => /water|sea/.test(brocha(x, y) ?? 'sea')
const libre = (x: number, y: number) => { const t = T(x, y); return !!t && !agua(x, y) && t.items.some((i: any) => flags(i.id).bank) && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }

// ── 1. Claro, tierra pisada y cerca ───────────────────────────────────────────────────────────────────────────────
const C: P2 = [1289, 1372]
for (let y = C[1] - 7; y <= C[1] + 7; y++) for (let x = C[0] - 6; x <= C[0] + 7; x++) {
  const d = Math.hypot((x - C[0]) / 6.5, (y - C[1]) / 6.5)
  const t = T(x, y); if (!t || agua(x, y)) continue; if (t.houseId) throw new Error(`casa en (${x},${y})`)
  if (d <= 1 || Math.random() < 0.6 - (d - 1) * 2) despejar(x, y)
  if (d <= 0.62 + (Math.random() - 0.5) * 0.15) suelo(x, y, 'dirt')
}
mut.borderizeSelection(tocadas)
const cerca = wb('small wooden fence')
for (let y = C[1] - 4; y <= C[1] + 4; y++) if (y !== C[1] && !agua(C[0] + 6, y)) mut.paintWall(C[0] + 6, y, 7, cerca)   // lado del bosque (este), con paso en el centro
mut.paintDoodad(C[0] - 2, C[1] - 4, 7, db('gray striped tent')); mut.paintDoodad(C[0] + 3, C[1] - 4, 7, db('red striped tent'))
mut.paintDoodad(C[0] + 3, C[1] + 3, 7, db('cart'))
for (const [dx, dy] of [[-3, 2], [-2, 2], [-3, 3]] as P2[]) poner(C[0] + dx, C[1] + dy, 7960)   // tocones de lo ya talado
const HOGUERA: P2 = [C[0], C[1] + 1]
poner(HOGUERA[0], HOGUERA[1], 1998)

// ── 2. BFS, NPC y nodos ───────────────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
function bfs() { const vis = new Set<string>(['1512,1397']), cola: P2[] = [[1512, 1397]]; for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!vis.has(k) && pisable(x + dx, y + dy)) { vis.add(k); cola.push([x + dx, y + dy]) } } } return vis }
let llano = bfs()
const junto = (x: number, y: number) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => llano.has(`${x + dx},${y + dy}`))
function cerca2(cx: number, cy: number, r: number, ok: (x: number, y: number) => boolean, evitar: P2[] = []): P2 {
  let m: P2 | null = null
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const x = cx + dx, y = cy + dy; if (ok(x, y) && evitar.every(([ex, ey]) => Math.abs(ex - x) + Math.abs(ey - y) > 2) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - cx, m[1] - cy))) m = [x, y] }
  if (!m) throw new Error(`sin sitio cerca de (${cx},${cy})`)
  return m
}
const NPC: Record<string, P3> = { Abel: [...cerca2(C[0] + 1, C[1] - 1, 2, (x, y) => llano.has(`${x},${y}`) && libre(x, y)), 7] }
// tocones: en el bosque alrededor del claro (a 9-14 casillas), con una casilla pisable al lado; el tocón no se pisa
const tocones: P2[] = []
for (const [dx, dy] of [[-10, -6], [9, -9], [12, 4], [-9, 8], [2, 12]] as P2[]) tocones.push(cerca2(C[0] + dx, C[1] + dy, 4, (x, y) => libre(x, y) && junto(x, y), [...tocones, [NPC.Abel[0], NPC.Abel[1]]]))
for (const [x, y] of tocones) poner(x, y, 7957)
// rueda: en la orilla del vado (casilla libre y pisable junto al arroyo, al lado del vado)
const RUEDA = cerca2(1297, 1423, 4, (x, y) => libre(x, y) && junto(x, y) && [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => agua(x + dx, y + dy)))
poner(RUEDA[0], RUEDA[1], 1941)
llano = bfs()
const fallos: string[] = []
if (!llano.has(`${NPC.Abel[0]},${NPC.Abel[1]}`)) fallos.push('Abel inalcanzable')
for (const [x, y] of [...tocones, RUEDA]) if (!junto(x, y)) fallos.push(`nodo (${x},${y}) sin casilla pisable al lado`)
for (const [n, x, y] of [['Torre del Linde', 1317, 1392], ['vado oeste', 1291, 1424], ['vado este', 1297, 1424]] as [string, number, number][]) if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => llano.has(`${x + dx},${y + dy}`))) fallos.push(`${n} inalcanzable`)
console.log(`Abel ${NPC.Abel} · tocones ${JSON.stringify(tocones)} · rueda ${RUEDA} · hoguera ${HOGUERA}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: los leñadores (tools/map-editor/scripts/bosque_lenadores.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-LENADORES-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = (p: number[]) => `{ ${p.join(', ')} }`
const plano = `-- GENERADO por tools/map-editor/scripts/bosque_lenadores.mts: no editar a mano (se sobrescribe).
BosqueLenadores = {
\tnpc = { Abel = ${lua(NPC.Abel)} },
\thoguera = ${lua([...HOGUERA, 7])},
\tnodos = {
\t\ttronco = { item = 7957, verbo = "Talando el tronco marcado", pos = { ${tocones.map(p => lua([...p, 7])).join(', ')} } },
\t\trueda = { item = 1941, verbo = "Sacando la rueda del barro", pos = { ${lua([...RUEDA, 7])} } },
\t},
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(BosqueLenadores.nodos) do
\tfor _, p in ipairs(n.pos) do
\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
\tend
end
`
fs.writeFileSync(path.join(RAIZ, 'server/scripts/bosque/lenadores_plano.lua'), plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)} y server/scripts/bosque/lenadores_plano.lua`)
