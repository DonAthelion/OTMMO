// CALZADA VIEJA · parte (e): la cartógrafa de la Liga del Puerto (boca este de la Galería del Turbal), su ayudante perdido
// en las Charcas, la Madre del Turbal (élite, Hondonada del piso 9) y el cofre de la sala secreta.
// Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3, campamento 3). Requiere [CALZADA-TURBAL].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_cartografa.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
//
// · Fuera de la boca este (piso 7): tienda, mesa con mapas y hoguera apagada. NPC: Maela (cartógrafa) e Iker (en las Charcas).
// · Nodos de «recoger»: marca (3 puntos de medida: Gran Galería, Charcas y el paso bajo la calzada).
// · Cofre de la sala secreta (piso 9) con actionId 46510 (server/scripts/calzada/cofre.lua: una vez por personaje).
// · Spawn de la Madre del Turbal en la Hondonada (reaparece a los 10 min).
// · Escribe server/scripts/calzada/cartografa.lua (CalzadaCartografa: npc, nodos, cofre).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CALZADA-CARTOGRAFA]'
type P2 = [number, number]; type P3 = [number, number, number]
const SITIOS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/vigilia/turbal-sitios.json'), 'utf8'))

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[CALZADA-TURBAL]'))) throw new Error('falta [CALZADA-TURBAL] (parte b)')
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: la cartógrafa')
const poner = (x: number, y: number, z: number, id: number, extra: Record<string, unknown> = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id, ...extra }) }
const despejar = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const libre = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.some((i: any) => flags(i.id).bank) && t.items.every((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }

// ── BFS: llano desde el templo; cueva desde la boca este (la escala de la boca deja en boca_este del piso 8) ───────────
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
const p9 = bfs(SITIOS.salas.hondonada.c[0], SITIOS.salas.hondonada.c[1], 9)
// casilla libre y alcanzable más cercana a (cx, cy)
function cerca(vis: Set<string>, z: number, cx: number, cy: number, r = 6, evitar: P2[] = []): P3 {
  let m: P2 | null = null
  for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const x = cx + dx, y = cy + dy; if (vis.has(`${x},${y}`) && libre(x, y, z) && evitar.every(([ex, ey]) => Math.abs(ex - x) + Math.abs(ey - y) > 1) && (!m || Math.hypot(dx, dy) < Math.hypot(m[0] - cx, m[1] - cy))) m = [x, y] }
  if (!m) throw new Error(`sin casilla libre cerca de (${cx},${cy},${z})`)
  return [m[0], m[1], z]
}

// ── 1. Campamento de la Liga, fuera de la boca este ──────────────────────────────────────────────────────────────
const [bx, by] = SITIOS.boca_este
const CAMPO: P2 = [bx + 5, by - 3]
for (let y = CAMPO[1] - 3; y <= CAMPO[1] + 3; y++) for (let x = CAMPO[0] - 3; x <= CAMPO[0] + 3; x++) if (llano.has(`${x},${y}`)) despejar(x, y, 7)
mut.paintDoodad(CAMPO[0] + 1, CAMPO[1] - 2, 7, db('gray striped tent'))
const MESA = cerca(llano, 7, CAMPO[0] - 1, CAMPO[1], 3)
poner(MESA[0], MESA[1], 7, 2822, { actionId: 46511 })   // un mapa a medio dibujar, junto a la tienda (fijo: nodos_fijos.lua)
const NPC: Record<string, P3> = {
  Maela: cerca(llano, 7, CAMPO[0], CAMPO[1] + 1, 3, [[MESA[0], MESA[1]]]),
  Iker: cerca(p8, 8, SITIOS.salas.charcas.c[0], SITIOS.salas.charcas.c[1], 5),
}
// ── 2. Estacas, cofre y élite ────────────────────────────────────────────────────────────────────────────────────
const nodos: Record<string, { item: number; verbo: string; pos: P3[] }> = {
  marca: { item: 2822, verbo: 'Anotando la medida en el plano', pos: [
    cerca(p8, 8, SITIOS.salas.galeria.c[0] + 3, SITIOS.salas.galeria.c[1] + 2, 5),
    cerca(p8, 8, SITIOS.salas.charcas.c[0] + 3, SITIOS.salas.charcas.c[1] + 2, 5, [[NPC.Iker[0], NPC.Iker[1]]]),
    cerca(p8, 8, SITIOS.salas.paso.c[0], SITIOS.salas.paso.c[1], 4),
  ] },
}
const [sx, sy] = SITIOS.secreta_cofre
const COFRE: P3 = [sx, sy, 9]
if (!p9.has(`${sx},${sy}`) && ![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => p9.has(`${sx + dx},${sy + dy}`))) throw new Error('la sala secreta no se alcanza desde la Hondonada')
despejar(sx, sy, 9)
poner(sx, sy, 9, 2472, { actionId: 46510 })
const MADRE: P3 = cerca(p9, 9, SITIOS.elite_madre[0], SITIOS.elite_madre[1], 4)

const fallos: string[] = []
for (const [n, [x, y, z]] of Object.entries(NPC)) if (!(z === 7 ? llano : p8).has(`${x},${y}`)) fallos.push(`NPC ${n} inalcanzable`)
if (!llano.has(`${bx},${by - 1}`) && !llano.has(`${bx},${by + 1}`) && !llano.has(`${bx - 1},${by}`) && !llano.has(`${bx + 1},${by}`)) fallos.push('boca este sin acceso desde el llano')
console.log(`NPC ${JSON.stringify(NPC)} · marcas ${JSON.stringify(nodos.marca.pos)} · cofre ${COFRE} · Madre ${MADRE} · cueva: ${p8.size} casillas en el 8, ${p9.size} en el 9`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: la cartógrafa (tools/map-editor/scripts/calzada_cartografa.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-CARTOGRAFA-vigilia.otbm`)) }
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes('Madre del Turbal')) throw new Error(`${MONS}: sin </monsters> o ya tiene a la Madre del Turbal`)
const spawn = `\t<monster centerx="${MADRE[0]}" centery="${MADRE[1]}" centerz="9" radius="2">\n\t\t<monster name="Madre del Turbal" x="0" y="0" z="9" spawntime="600" />\n\t</monster>`
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawn + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = (p: number[]) => `{ ${p.join(', ')} }`
const plano = `-- GENERADO por tools/map-editor/scripts/calzada_cartografa.mts: no editar a mano (se sobrescribe).
-- Puntos de la Calzada Vieja (la cartógrafa, Galería del Turbal) para los scripts del servidor.
CalzadaCartografa = {
\tnpc = { ${Object.entries(NPC).map(([n, p]) => `${n} = ${lua(p)}`).join(', ')} },
\tcofre = ${lua(COFRE)}, mesa = ${lua(MESA)},
\tnodos = { ${Object.entries(nodos).map(([k, n]) => `${k} = { item = ${n.item}, verbo = "${n.verbo}", pos = { ${n.pos.map(lua).join(', ')} } }`).join(', ')} },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(CalzadaCartografa.nodos) do
\tfor _, p in ipairs(n.pos) do
\t\tMisiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
\tend
end
`
const PLANO = path.join(RAIZ, 'server/scripts/calzada/cartografa.lua')
fs.writeFileSync(PLANO, plano)
console.log(`escrito ${OUT}/${path.basename(MAPA)}, ${path.basename(MONS)} y ${PLANO}`)
