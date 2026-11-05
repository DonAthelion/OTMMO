// TIERRAS ALTAS · parte (e): los Pastores del Collado. Campamento amistoso al pie sur del Macizo del Rompehielo, junto al
// nacimiento del Río del Deshielo: dos tiendas, la hoguera y un corral VACÍO (las cabras se perdieron en la ventisca). La
// pastora Aldra da la cadena «El rebaño de Aldra» (misiones/datos_pastores.lua): 4 rastros de cabra en las terrazas del
// macizo (nodos «recoger», mechones de pelo), lobos invernales y subir al mirador. Escribe
// server/scripts/tierras_altas/pastores_plano.lua (posiciones para los scripts). Requiere [ALTAS-MACIZO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/altas_pastores.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, db, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[ALTAS-PASTORES]'
type P2 = [number, number]; type P3 = [number, number, number]

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[ALTAS-MACIZO]'))) throw new Error('falta [ALTAS-MACIZO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Tierras Altas: los Pastores del Collado')
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }

// ── 1. El campamento: se despejan los árboles (solo queda el suelo de nieve) ──────────────────────────────────────────
const CAMPO = { x0: 1423, y0: 1140, x1: 1440, y1: 1150 }
for (let y = CAMPO.y0; y <= CAMPO.y1; y++) for (let x = CAMPO.x0; x <= CAMPO.x1; x++) {
  const t = T(x, y); if (!t) throw new Error(`sin casilla en (${x},${y})`)
  if (t.houseId) throw new Error(`casa en (${x},${y})`)
  if (brocha(x, y) !== 'snow') continue
  t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id))
}
const HOGUERA: P3 = [1431, 1144, 7], NPC: P3 = [1430, 1146, 7]
poner(HOGUERA[0], HOGUERA[1], 7, 1998)
mut.paintDoodad(1426, 1142, 7, db('gray striped tent'))
mut.paintDoodad(1435, 1142, 7, db('red striped tent'))
// corral de cabras (vacío): empalizada con la portilla al oeste
const CORRAL = { x0: 1433, y0: 1146, x1: 1439, y1: 1150 }, PORTILLA = `${CORRAL.x0},1148`
for (let x = CORRAL.x0; x <= CORRAL.x1; x++) for (const y of [CORRAL.y0, CORRAL.y1]) mut.paintWall(x, y, 7, wb('palisade'))
for (let y = CORRAL.y0 + 1; y < CORRAL.y1; y++) for (const x of [CORRAL.x0, CORRAL.x1]) if (`${x},${y}` !== PORTILLA) mut.paintWall(x, y, 7, wb('palisade'))

// ── 2. BFS 3D genérico (rampas 1956 / 469, cuerda 386) desde la hoguera ──────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const tiene = (x: number, y: number, z: number, id: number) => !!T(x, y, z)?.items.some((i: any) => i.id === id)
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const salto = (x: number, y: number, z: number): P3 | null => tiene(x, y, z, 1956) ? [x, y - 1, z - 1] : tiene(x, y, z, 469) ? [x, y + 1, z + 1] : tiene(x, y, z, 386) ? [x, y + 1, z - 1] : null
const INI: P3 = [NPC[0], NPC[1] - 1, 7]
const pasos = new Set<string>([INI.join(',')]), cola: P3[] = [INI]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], s = salto(x, y, z)
  const vs: P3[] = s && !(z === 7 && tiene(x, y, z, 386)) ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z], ...(s ? [s] : [])]
  for (const v of vs) { const k = v.join(','); if (Math.abs(v[0] - 1430) > 70 || Math.abs(v[1] - 1130) > 60) continue; if (!pasos.has(k) && (transitable(...v) || salto(...v))) { pasos.add(k); cola.push(v) } }
}

// ── 3. Rastros de cabra: 4 mechones de pelo en la terraza del 6, repartidos alrededor del macizo ───────────────────────
const C: P2 = [1430, 1118], PELO = 3105
const terraza = [...pasos].map(k => k.split(',').map(Number) as P3).filter(([x, y, z]) => z === 6 && brocha(x, y, 6) === 'snow' && !salto(x, y, z)
  && [[1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => pasos.has(`${x + dx},${y + dy},6`)))
const rastros: P3[] = []
for (const ang of [200, 290, 20, 110]) {   // oeste, norte, este, sur (grados, y hacia abajo)
  const a = ang * Math.PI / 180
  const c = terraza.filter(([x, y]) => Math.abs(Math.atan2(y - C[1], x - C[0]) - Math.atan2(Math.sin(a), Math.cos(a))) < 0.35)
    .sort((p, q) => Math.hypot(q[0] - C[0], q[1] - C[1]) - Math.hypot(p[0] - C[0], p[1] - C[1]))[0]
  if (!c) throw new Error(`sin terraza alcanzable hacia ${ang}°`)
  rastros.push(c)
}
for (const [x, y, z] of rastros) poner(x, y, z, PELO)

const fallos: string[] = []
if (!pasos.has(`${HOGUERA[0] + 1},${HOGUERA[1]},7`) && !pasos.has(`${HOGUERA[0]},${HOGUERA[1] + 1},7`)) fallos.push('la hoguera no se alcanza')
if (![[1426, 1132, 6], [1424, 1113, 4], [1428, 1113, 4], [1426, 1116, 4]].some(p => pasos.has(p.join(',')))) fallos.push('desde el campamento no se sube al mirador')
console.log(`campamento ${CAMPO.x0},${CAMPO.y0}-${CAMPO.x1},${CAMPO.y1} · NPC ${NPC} · hoguera ${HOGUERA} · rastros ${rastros.map(p => p.join(',')).join(' / ')} · terraza alcanzable ${terraza.length}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: los Pastores del Collado (tools/map-editor/scripts/altas_pastores.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-PASTORES-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
const lua = `-- GENERADO por tools/map-editor/scripts/altas_pastores.mts: no editar a mano (se sobrescribe).
-- Puntos de los Pastores del Collado (Tierras Altas, parte e) para los scripts del servidor.
AltasPastores = {
	npc = { Aldra = { ${NPC.join(', ')} } },
	hoguera = { ${HOGUERA.join(', ')} },
	mirador = { 1422, 1111, 1430, 1119, 4 },
	nodos = { cabra = { item = ${PELO}, verbo = "Siguiendo el rastro", pos = { ${rastros.map(p => `{ ${p.join(', ')} }`).join(', ')} } } },
}
Misiones = Misiones or {}
Misiones.NODOS = Misiones.NODOS or {}
for clave, n in pairs(AltasPastores.nodos) do
	for _, p in ipairs(n.pos) do
		Misiones.NODOS[#Misiones.NODOS + 1] = { clave = clave, item = n.item, verbo = n.verbo, pos = Position(p[1], p[2], p[3]) }
	end
end
`
fs.writeFileSync(path.join(RAIZ, 'server/scripts/tierras_altas/pastores_plano.lua'), lua)
console.log(`escrito ${OUT}/${path.basename(MAPA)} y server/scripts/tierras_altas/pastores_plano.lua`)
