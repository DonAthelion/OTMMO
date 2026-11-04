// CALZADA VIEJA · parte (d): Los Sin Bandera, desertores de la Guardia de la Brasa acampados en la cima de El Lomo (piso 5).
// Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3, campamento 2). Requiere [CALZADA-LOMO] y [CALZADA-RASTROJO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_bandera.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// · Empalizada en el centro de la cima con la entrada al norte (la rampa de la terraza llega por el norte), tiendas,
//   hoguera, estandarte y el arado robado a los colonos. NPC: Odila (jefa de los desertores) en la cima y el sargento
//   Ferro de la Guardia junto a la calzada, al sur del puente.
// · Nodos de «recoger»: pruebas (3 documentos en las tiendas), lena (3 montones en la falda sur, junto a la calzada:
//   los fuegos que despistan a la patrulla) y arado (1, dentro de la empalizada).
// · Escribe server/scripts/calzada/bandera.lua (CalzadaBandera: npc, nodos) para misiones/datos_calzada.lua.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[CALZADA-BANDERA]'
type P2 = [number, number]; type P3 = [number, number, number]

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm') for (const m of ['[CALZADA-LOMO]', '[CALZADA-RASTROJO]']) if (!map.rawDescriptions.some((d: string) => d.includes(m))) throw new Error(`falta ${m}`)
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: Los Sin Bandera')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const despejar = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }

// ── 1. Empalizada en la cima (z5) ───────────────────────────────────────────────────────────────────────────────
const Z = 5
const E = { x0: 1350, y0: 1738, x1: 1365, y1: 1754 }
const ENTRADA = new Set(['1357,1738', '1358,1738'])
for (let y = E.y0 - 1; y <= E.y1 + 1; y++) for (let x = E.x0 - 1; x <= E.x1 + 1; x++) {
  if (!T(x, y, Z)?.items.some((i: any) => flags(i.id).bank)) throw new Error(`(${x},${y},${Z}) sin suelo: la empalizada se sale de la cima`)
  despejar(x, y, Z)
}
// tierra pisada: plaza de la hoguera y el paso de la entrada
const HOGUERA: P2 = [1357, 1746]
for (let y = E.y0; y <= E.y1; y++) for (let x = E.x0; x <= E.x1; x++) if (Math.hypot(x - HOGUERA[0], y - HOGUERA[1]) <= 3.2 || (x >= 1357 && x <= 1358 && y <= 1744)) suelo(x, y, Z, 'dirt')
for (let y = E.y0 - 6; y < E.y0; y++) for (const x of [1357, 1358]) { despejar(x, y, Z); suelo(x, y, Z, 'dirt') }
mut.borderizeSelection(tocadas)
const pal = wb('palisade')
for (let x = E.x0; x <= E.x1; x++) for (const y of [E.y0, E.y1]) if (!ENTRADA.has(`${x},${y}`)) mut.paintWall(x, y, Z, pal)
for (let y = E.y0 + 1; y < E.y1; y++) for (const x of [E.x0, E.x1]) mut.paintWall(x, y, Z, pal)

// ── 2. Tiendas, hoguera, estandarte, arado ───────────────────────────────────────────────────────────────────────
mut.paintDoodad(1352, 1741, Z, db('red striped tent')); mut.paintDoodad(1362, 1741, Z, db('gray striped tent')); mut.paintDoodad(1352, 1750, Z, db('garish striped tent'))
poner(HOGUERA[0], HOGUERA[1], Z, 1998)
mut.paintDoodad(1356, 1739, Z, db('barbarian banner'))
for (const [x, y, id] of [[1363, 1752, 2523], [1364, 1752, 2523], [1351, 1745, 2523], [1361, 1748, 8771]] as P3[]) poner(x, y, Z, id)

// ── 3. NPC y nodos ───────────────────────────────────────────────────────────────────────────────────────────────
const NPC: Record<string, P3> = { Odila: [1359, 1745, Z], Ferro: [1407, 1702, 7] }
const nodos: Record<string, { item: number; verbo: string; pos: P3[] }> = {
  pruebas: { item: 637, verbo: 'Leyendo los papeles', pos: [[1354, 1742, Z], [1364, 1743, Z], [1354, 1752, Z]] },
  arado: { item: 3451, verbo: 'Cargando la reja del arado', pos: [[1362, 1751, Z]] },
  lena: { item: 5901, verbo: 'Encendiendo un fuego de señal', pos: [] },
}
for (const [x, y, z] of [...Object.values(NPC), ...nodos.pruebas.pos, ...nodos.arado.pos]) despejar(x, y, z)

// ── 4. Comprobaciones: BFS por pisos con las escaleras de El Lomo ──────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const pisable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
function bfs(x0: number, y0: number, z: number) {
  const vis = new Set<string>([`${x0},${y0}`]), cola: P2[] = [[x0, y0]]
  for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!vis.has(k) && pisable(x + dx, y + dy, z)) { vis.add(k); cola.push([x + dx, y + dy]) } } }
  return vis
}
const cima = bfs(1357, 1714, Z)   // la casilla al sur de la escalera de llegada (485 en 1357,1713)
const llano = bfs(1512, 1397, 7)  // desde el templo de Vigilia
// leña: 3 casillas libres junto a la calzada, al sur de El Lomo (donde pasaría la patrulla), separadas entre sí
for (const [cx, cy] of [[1398, 1766], [1394, 1778], [1402, 1756]] as P2[]) {
  let m: P2 | null = null
  for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const x = cx + dx, y = cy + dy; if (llano.has(`${x},${y}`) && T(x, y, 7)!.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - cx, m[1] - cy))) m = [x, y] }
  if (m) nodos.lena.pos.push([m[0], m[1], 7])
}
const fallos: string[] = []
const junto = (vis: Set<string>, x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => vis.has(`${x + dx},${y + dy}`))
const acceso = (z: number) => z === Z ? cima : llano
for (const [n, [x, y, z]] of Object.entries(NPC)) if (!acceso(z).has(`${x},${y}`)) fallos.push(`NPC ${n} (${x},${y},${z}) inalcanzable`)
for (const [clave, n] of Object.entries(nodos)) { if (!n.pos.length) fallos.push(`sin nodos de ${clave}`); for (const [x, y, z] of n.pos) if (!junto(acceso(z), x, y)) fallos.push(`nodo ${clave} (${x},${y},${z}) sin acceso`) }
if (!cima.has(`${HOGUERA[0]},${HOGUERA[1] - 2}`)) fallos.push('la plaza de la hoguera queda fuera de la empalizada')
console.log(`cima: ${cima.size} casillas pisables · NPC ${JSON.stringify(NPC)} · leña ${JSON.stringify(nodos.lena.pos)}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: Los Sin Bandera (tools/map-editor/scripts/calzada_bandera.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-BANDERA-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = (p: number[]) => `{ ${p.join(', ')} }`
const plano = `-- GENERADO por tools/map-editor/scripts/calzada_bandera.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (Los Sin Bandera) para los scripts del servidor.
CalzadaBandera = {
\tnpc = { ${Object.entries(NPC).map(([n, p]) => `${n} = ${lua(p)}`).join(', ')} },
\thoguera = ${lua([...HOGUERA, Z])},
\tnodos = { ${Object.entries(nodos).map(([k, n]) => `${k} = { item = ${n.item}, verbo = "${n.verbo}", pos = { ${n.pos.map(lua).join(', ')} } }`).join(', ')} },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaBandera.nodos) do
\tfor _, p in ipairs(n.pos) do
\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
\tend
end
`
const PLANO = path.join(RAIZ, 'server/scripts/calzada/bandera.lua')
fs.writeFileSync(PLANO, plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${PLANO}`)
