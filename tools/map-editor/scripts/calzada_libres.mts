// CALZADA VIEJA · parte (f): los Libres de Hondahierro, orcos escapados de la mina que acampan en la turbera junto al Lago
// Gris (≈1480,1882) camino de Candela Baja. No hablan nuestro idioma: responden con gestos.
// Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3, campamento 4). Requiere [CALZADA-TURBAL].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_libres.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
//
// · Empalizada con entradas al oeste y al norte, suelo de tierra, 2 tiendas y hoguera. NPC: Tarn (el que manda) en el
//   campamento y Urak, atrapado en la Sala del Turbal (piso 8).
// · Nodos de «recoger»: herramientas (3 cajas de las que se llevaron al huir, en la Sala del Turbal).
// · Spawn del Lobo de Turbera (uno, reaparece a los 5 min) en la turbera al oeste del campamento.
// · Escribe server/scripts/calzada/libres.lua (CalzadaLibres: npc, hoguera, nodos).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CALZADA-LIBRES]'
type P2 = [number, number]; type P3 = [number, number, number]
const SITIOS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/vigilia/turbal-sitios.json'), 'utf8'))

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[CALZADA-TURBAL]'))) throw new Error('falta [CALZADA-TURBAL] (parte b)')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: los Libres de Hondahierro')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const despejar = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const libre = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some((i: any) => flags(i.id).bank) && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }

// ── 1. Empalizada, suelo y campamento ────────────────────────────────────────────────────────────────────────────
const E = { x0: 1474, y0: 1876, x1: 1487, y1: 1888 }
const ENTRADAS = new Set(['1474,1881', '1474,1882', '1480,1876', '1481,1876'])
for (let y = E.y0 - 2; y <= E.y1 + 2; y++) for (let x = E.x0 - 2; x <= E.x1 + 2; x++) {
  const t = T(x, y, 7); if (!t) throw new Error(`(${x},${y}) sin suelo`); if (t.houseId) throw new Error(`casa en (${x},${y})`)
  const dentro = x >= E.x0 && x <= E.x1 && y >= E.y0 && y <= E.y1
  if (dentro && /water|sea/.test(brocha(x, y) ?? 'sea')) suelo(x, y, 7, 'dirt')   // charcas dentro: se rellenan
  despejar(x, y, 7)
}
const HOGUERA: P2 = [1481, 1883]
for (let y = E.y0 + 1; y < E.y1; y++) for (let x = E.x0 + 1; x < E.x1; x++) if (Math.hypot(x - HOGUERA[0], y - HOGUERA[1]) <= 4.2 || (y >= 1881 && y <= 1882) || (x >= 1480 && x <= 1481)) suelo(x, y, 7, 'dirt')
for (const [x, y] of [[1472, 1881], [1473, 1881], [1472, 1882], [1473, 1882], [1480, 1874], [1481, 1874], [1480, 1875], [1481, 1875]] as P2[]) if (!/water|sea/.test(brocha(x, y) ?? 'sea')) suelo(x, y, 7, 'dirt')
mut.borderizeSelection(tocadas)
const pal = wb('palisade')
for (let x = E.x0; x <= E.x1; x++) for (const y of [E.y0, E.y1]) if (!ENTRADAS.has(`${x},${y}`)) mut.paintWall(x, y, 7, pal)
for (let y = E.y0 + 1; y < E.y1; y++) for (const x of [E.x0, E.x1]) if (!ENTRADAS.has(`${x},${y}`)) mut.paintWall(x, y, 7, pal)
mut.paintDoodad(1477, 1878, 7, db('gray striped tent')); mut.paintDoodad(1485, 1886, 7, db('red striped tent'))
poner(HOGUERA[0], HOGUERA[1], 7, 1998)
for (const [x, y, id] of [[1486, 1878, 2523], [1476, 1886, 2523], [1477, 1886, 8771]] as P3[]) poner(x, y, 7, id)

// ── 2. BFS, NPC, nodos y spawn ────────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
function bfs(x0: number, y0: number, z: number) {
  const vis = new Set<string>([`${x0},${y0}`]), cola: P2[] = [[x0, y0]]
  for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!vis.has(k) && pisable(x + dx, y + dy, z)) { vis.add(k); cola.push([x + dx, y + dy]) } } }
  return vis
}
const llano = bfs(1512, 1397, 7)
const p8 = bfs(SITIOS.salas.boca_este.c[0], SITIOS.salas.boca_este.c[1], 8)
function cerca(vis: Set<string>, z: number, cx: number, cy: number, r = 6, evitar: P2[] = []): P3 {
  let m: P2 | null = null
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const x = cx + dx, y = cy + dy; if (vis.has(`${x},${y}`) && libre(x, y, z) && evitar.every(([ex, ey]) => Math.abs(ex - x) + Math.abs(ey - y) > 1) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - cx, m[1] - cy))) m = [x, y] }
  if (!m) throw new Error(`sin casilla libre cerca de (${cx},${cy},${z})`)
  return [m[0], m[1], z]
}
const [tx, ty] = SITIOS.salas.turbal.c
const NPC: Record<string, P3> = { Tarn: cerca(llano, 7, HOGUERA[0] + 1, HOGUERA[1] - 1, 2), Urak: cerca(p8, 8, tx - 3, ty, 4) }
const nodos: Record<string, { item: number; verbo: string; pos: P3[] }> = { herramientas: { item: 2469, verbo: 'Rebuscando entre las telarañas', pos: [] } }
for (const [dx, dy] of [[4, -2], [2, 4], [-1, -4]] as P2[]) nodos.herramientas.pos.push(cerca(p8, 8, tx + dx, ty + dy, 3, [[NPC.Urak[0], NPC.Urak[1]], ...nodos.herramientas.pos.map(p => [p[0], p[1]] as P2)]))
const LOBO = cerca(llano, 7, 1462, 1884, 6)
const fallos: string[] = []
if (!llano.has(`${NPC.Tarn[0]},${NPC.Tarn[1]}`)) fallos.push('Tarn inalcanzable')
if (!llano.has('1473,1881') && !llano.has('1480,1875')) fallos.push('las entradas no se alcanzan desde Vigilia')
console.log(`NPC ${JSON.stringify(NPC)} · herramientas ${JSON.stringify(nodos.herramientas.pos)} · lobo ${LOBO} · Tarn a ${[...llano].length} casillas exploradas`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: los Libres de Hondahierro (tools/map-editor/scripts/calzada_libres.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-LIBRES-vigilia.otbm`)) }
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes('Lobo de Turbera')) throw new Error(`${MONS}: sin </monsters> o ya tiene al Lobo de Turbera`)
const spawn = `\t<monster centerx="${LOBO[0]}" centery="${LOBO[1]}" centerz="7" radius="3">\n\t\t<monster name="Lobo de Turbera" x="0" y="0" z="7" spawntime="300" />\n\t</monster>`
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawn + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = (p: number[]) => `{ ${p.join(', ')} }`
const plano = `-- GENERADO por tools/map-editor/scripts/calzada_libres.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (los Libres de Hondahierro) para los scripts del servidor.
CalzadaLibres = {
\tnpc = { ${Object.entries(NPC).map(([n, p]) => `${n} = ${lua(p)}`).join(', ')} },
\thoguera = ${lua([...HOGUERA, 7])},
\tnodos = { ${Object.entries(nodos).map(([k, n]) => `${k} = { item = ${n.item}, verbo = "${n.verbo}", pos = { ${n.pos.map(lua).join(', ')} } }`).join(', ')} },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaLibres.nodos) do
\tfor _, p in ipairs(n.pos) do
\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
\tend
end
`
const PLANO = path.join(RAIZ, 'server/scripts/calzada/libres.lua')
fs.writeFileSync(PLANO, plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)}, ${path.basename(MONS)} y ${PLANO}`)
