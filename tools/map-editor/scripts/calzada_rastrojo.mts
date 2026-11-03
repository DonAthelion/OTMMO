// CALZADA VIEJA · parte (c): el campamento de los Colonos del Rastrojo (≈1452,1595), en un claro del bosque al este de
// la calzada. Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3). Requiere [CALZADA-LOMO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_rastrojo.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
//
// · Claro despejado, cerca de madera con entradas al oeste (hacia la calzada) y al sur; 6 parcelas de tierra (3×3),
//   pozo seco, 3 tiendas, carro, barriles y hoguera en el centro. NPC: Brígida (da la cadena) y Tadeo (tienda).
// · Nodos de «recoger»: semilla (6, una por parcela), riego (6) y agua (4, en la orilla norte del Arroyo del Lomo).
// · Spawns del Jabali del Rastrojo fuera de la cerca (server/scripts/monstruos/turbal.lua).
// · Escribe server/scripts/calzada/plano.lua (CalzadaPlano: npc, nodos, marca) para misiones/datos_calzada.lua.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CALZADA-RASTROJO]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261105
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[CALZADA-LOMO]'))) throw new Error('falta [CALZADA-LOMO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: Colonos del Rastrojo')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const despejar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── 1. Claro y cerca ────────────────────────────────────────────────────────────────────────────────────────
const C: P2 = [1452, 1595]
const CERCA = { x0: 1439, y0: 1585, x1: 1465, y1: 1605 }
const PUERTAS = new Set(['1439,1594', '1439,1595', '1439,1596', '1451,1605', '1452,1605', '1453,1605'])
for (let y = CERCA.y0 - 3; y <= CERCA.y1 + 3; y++) for (let x = CERCA.x0 - 3; x <= CERCA.x1 + 3; x++) {
  const t = T(x, y); if (!t) throw new Error(`(${x},${y}) sin suelo`); if (t.houseId) throw new Error(`casa en (${x},${y})`)
  if (/water|sea|mountain/.test(brocha(x, y) ?? 'sea')) throw new Error(`(${x},${y}) es ${brocha(x, y)}`)
  const fuera = Math.max(CERCA.x0 - x, x - CERCA.x1, CERCA.y0 - y, y - CERCA.y1)   // >0: fuera de la cerca
  if (fuera <= 0 || Math.random() < 0.75 - fuera * 0.2) despejar(x, y)
}
// tierra pisada: la plaza de la hoguera y los caminos de las dos entradas
const pisada = (x: number, y: number) => Math.hypot(x - C[0] + 3, y - C[1]) <= 3.6 || (y >= 1594 && y <= 1596 && x <= 1450) || (x >= 1451 && x <= 1453 && y >= 1598)
for (let y = CERCA.y0; y <= CERCA.y1 + 3; y++) for (let x = CERCA.x0 - 3; x <= CERCA.x1; x++) if (pisada(x, y)) suelo(x, y, 7, 'dirt')
// 6 parcelas de 3×3 (tierra de labor) al este
const PARCELAS: P2[] = [[1455, 1587], [1459, 1587], [1455, 1591], [1459, 1591], [1455, 1595], [1459, 1595]]
for (const [px, py] of PARCELAS) for (let dy = 0; dy < 3; dy++) for (let dx = 0; dx < 3; dx++) suelo(px + dx, py + dy, 7, 'dirt')
mut.borderizeSelection(tocadas)
const cerca = wb('small wooden fence')
for (let x = CERCA.x0; x <= CERCA.x1; x++) for (const y of [CERCA.y0, CERCA.y1]) if (!PUERTAS.has(`${x},${y}`)) mut.paintWall(x, y, 7, cerca)
for (let y = CERCA.y0 + 1; y < CERCA.y1; y++) for (const x of [CERCA.x0, CERCA.x1]) if (!PUERTAS.has(`${x},${y}`)) mut.paintWall(x, y, 7, cerca)
suma('cerca', 2 * (CERCA.x1 - CERCA.x0 + CERCA.y1 - CERCA.y0) - PUERTAS.size)

// ── 2. Tiendas, pozo, carro, hoguera ────────────────────────────────────────────────────────────────────────
mut.paintDoodad(1442, 1587, 7, db('gray striped tent')); mut.paintDoodad(1447, 1587, 7, db('red striped tent')); mut.paintDoodad(1442, 1600, 7, db('gray striped tent'))
mut.paintDoodad(1446, 1601, 7, db('draw well'))
mut.paintDoodad(1462, 1601, 7, db('cart'))
const HOGUERA: P2 = [1449, 1595]
poner(HOGUERA[0], HOGUERA[1], 7, 1998)
for (const [x, y, id] of [[1441, 1591, 2523], [1442, 1591, 2523], [1446, 1591, 8771], [1463, 1586, 2742], [1464, 1586, 2742], [1461, 1599, 3594], [1457, 1600, 2873]] as P3[]) poner(x, y, 7, id)

// ── 3. NPC, nodos, spawns ───────────────────────────────────────────────────────────────────────────────────
const NPC: Record<string, P3> = { Brigida: [1451, 1593, 7], Tadeo: [1454, 1599, 7] }
const nodos: Record<string, { item: number; verbo: string; pos: P3[] }> = {
  semilla: { item: 3651, verbo: 'Sembrando la parcela', pos: PARCELAS.map(([x, y]) => [x, y + 1, 7] as P3) },
  riego: { item: 3653, verbo: 'Regando la parcela', pos: PARCELAS.map(([x, y]) => [x + 2, y + 1, 7] as P3) },
  agua: { item: 3688, verbo: 'Llenando el cubo', pos: [] },
}
// agua: casillas de prado de la orilla norte del Arroyo del Lomo (agua justo al sur), al este de la calzada, separadas
for (let x = 1414; x <= 1440 && nodos.agua.pos.length < 4; x++) for (let y = 1688; y <= 1712; y++) {
  if (/grass|dirt/.test(brocha(x, y) ?? '') && brocha(x, y + 1) === 'shallow water' && !T(x, y)!.items.some((i: any) => !flags(i.id).bank && !reg.borderItemIds.has(i.id)) && nodos.agua.pos.every(p => Math.abs(p[0] - x) >= 5)) { nodos.agua.pos.push([x, y, 7]); break }
}
if (nodos.agua.pos.length < 3) throw new Error(`solo ${nodos.agua.pos.length} sitios de agua en la orilla`)
for (const [x, y] of Object.values(NPC)) despejar(x, y)
const SPAWNS: { c: P3; n: number }[] = [{ c: [1471, 1590, 7], n: 3 }, { c: [1457, 1578, 7], n: 3 }, { c: [1470, 1608, 7], n: 2 }]

// ── 4. Comprobaciones: BFS desde el templo ────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number) => { const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const pasos = new Map<string, number>([['1512,1397', 0]]), cola: P2[] = [[1512, 1397]]
for (let i = 0; i < cola.length; i++) { const [x, y] = cola[i], d = pasos.get(`${x},${y}`)!; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = `${x + dx},${y + dy}`; if (!pasos.has(k) && transitable(x + dx, y + dy)) { pasos.set(k, d + 1); cola.push([x + dx, y + dy]) } } }
const fallos: string[] = []
const junto = (x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => pasos.has(`${x + dx},${y + dy}`))
for (const [n, [x, y]] of Object.entries(NPC)) if (!pasos.has(`${x},${y}`)) fallos.push(`NPC ${n} (${x},${y}) inalcanzable`)
for (const [clave, n] of Object.entries(nodos)) for (const [x, y] of n.pos) if (!junto(x, y)) fallos.push(`nodo ${clave} (${x},${y}) sin acceso`)
for (const s of SPAWNS) if (!pasos.has(`${s.c[0]},${s.c[1]}`)) {   // en el bosque: la casilla pisable más cercana
  let m: P2 | null = null; for (let dy = -5; dy <= 5; dy++) for (let dx = -5; dx <= 5; dx++) if (pasos.has(`${s.c[0] + dx},${s.c[1] + dy}`) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - s.c[0], m[1] - s.c[1]))) m = [s.c[0] + dx, s.c[1] + dy]
  if (m) s.c = [m[0], m[1], 7]; else fallos.push(`spawn ${s.c} inalcanzable`)
}
if (!pasos.has('1400,1971')) fallos.push('Juncobruma inalcanzable')
const spawnXml: string[] = []
for (const s of SPAWNS) {
  const libres: P2[] = []
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const x = s.c[0] + dx, y = s.c[1] + dy; if (pasos.has(`${x},${y}`) && (x < CERCA.x0 || x > CERCA.x1 || y < CERCA.y0 || y > CERCA.y1)) libres.push([x, y]) }
  if (libres.length < s.n) { fallos.push(`spawn ${s.c}: solo ${libres.length} casillas libres`); continue }
  spawnXml.push(`\t<monster centerx="${s.c[0]}" centery="${s.c[1]}" centerz="7" radius="3">`)
  for (let i = 0; i < s.n; i++) { const [x, y] = libres[Math.floor((i + 0.5) * libres.length / s.n)]; spawnXml.push(`\t\t<monster name="Jabali del Rastrojo" x="${x - s.c[0]}" y="${y - s.c[1]}" z="7" spawntime="120" />`) }
  spawnXml.push('\t</monster>')
}
console.log(`NPC ${JSON.stringify(NPC)} · agua ${JSON.stringify(nodos.agua.pos)} · Brígida a ${pasos.get(`${NPC.Brigida[0]},${NPC.Brigida[1]}`)} pasos del templo · ${JSON.stringify(cifras)}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: Colonos del Rastrojo (tools/map-editor/scripts/calzada_rastrojo.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-RASTROJO-vigilia.otbm`)) }
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes('Jabali del Rastrojo')) throw new Error(`${MONS}: sin </monsters> o ya tiene los jabalíes`)
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = (p: number[]) => `{ ${p.join(', ')} }`
const plano = `-- GENERADO por tools/map-editor/scripts/calzada_rastrojo.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (Colonos del Rastrojo) para los scripts del servidor.
CalzadaPlano = {
\tnpc = { ${Object.entries(NPC).map(([n, p]) => `${n} = ${lua(p)}`).join(', ')} },
\thoguera = ${lua([...HOGUERA, 7])},
\tnodos = { ${Object.entries(nodos).map(([k, n]) => `${k} = { item = ${n.item}, verbo = "${n.verbo}", pos = { ${n.pos.map(lua).join(', ')} } }`).join(', ')} },
}
-- Nodos de «recoger» para el motor de misiones (misiones.lua los crea al arrancar si su casilla existe)
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaPlano.nodos) do
\tfor _, p in ipairs(n.pos) do
\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
\tend
end
`
const PLANO = path.join(RAIZ, 'server/scripts/calzada/plano.lua')
fs.mkdirSync(path.dirname(PLANO), { recursive: true }); fs.writeFileSync(PLANO, plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)}, ${path.basename(MONS)} y ${PLANO}`)
