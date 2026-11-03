// CALZADA VIEJA · parte (b): la Galería del Turbal, cueva de caza 12-18 bajo El Lomo (pisos 8-9).
// Plano: vault OT-MMO/mapas/diversidad-zonas.md (paso 3). Requiere [CALZADA-LOMO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/calzada_turbal.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
//
// · Boca oeste (pie oeste de El Lomo) y boca este (turbera, ≈1478,1760): agujero (385) en el piso 7 y escala (1948) debajo.
// · Piso 8: Gran Galería bajo la montaña, Charcas al norte, paso bajo la calzada y Sala del Turbal: atajo de boca a boca.
// · Piso 9 (escalera 485/1954 desde la Gran Galería): la Hondonada (guarida de la élite, otra tanda) y, al final de una
//   grieta de 1 de ancho marcada con una piedra musgosa, la sala secreta (el cofre llega con su misión).
// · Spawns de Murcielago/Sapo/Arana del Turbal (server/scripts/monstruos/turbal.lua).
// Comprobación: BFS 3D desde el templo hasta las dos bocas, las salas, la secreta y cada spawn; Juncobruma sigue abierta.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CALZADA-TURBAL]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261104
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (path.basename(MAPA) === 'vigilia.otbm' && !map.rawDescriptions.some((d: string) => d.includes('[CALZADA-LOMO]'))) throw new Error('falta [CALZADA-LOMO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Calzada: Galeria del Turbal')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const despejar = (x: number, y: number, z = 7) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── 1. Bocas ─────────────────────────────────────────────────────────────────────────────────────────────────
// oeste: primera fila (y 1764-1776) con 3 casillas pisables delante de la roca de El Lomo
let BO: P2 | null = null
for (const y of [1768, 1766, 1770, 1764, 1772, 1776]) {
  let x = 1328; while (x < 1360 && brocha(x, y) !== 'mountain') x++
  if (x < 1360 && [x - 1, x - 2, x - 3].every(a => /grass|dirt|muddy/.test(brocha(a, y) ?? '')) && /grass|dirt|muddy/.test(brocha(x - 2, y + 1) ?? '')) { BO = [x - 2, y]; break }
}
if (!BO) throw new Error('no hay sitio para la boca oeste')
// este: la casilla de tierra más cercana a (1478,1760) con su fila sur libre
let BE: P2 | null = null, mejor = 1e9
for (let y = 1752; y <= 1768; y++) for (let x = 1470; x <= 1486; x++) {
  const d = Math.hypot(x - 1478, y - 1760)
  if (d < mejor && [[0, 0], [0, 1], [1, 0], [-1, 0]].every(([dx, dy]) => { const b = brocha(x + dx, y + dy) ?? ''; return /grass|dirt|muddy/.test(b) && !T(x + dx, y + dy)?.houseId }) ) { mejor = d; BE = [x, y] }
}
if (!BE) throw new Error('no hay sitio para la boca este')

// ── 2. Salas y galerías ──────────────────────────────────────────────────────────────────────────────────────
const SALAS: Record<string, { c: P2; r: number; z: number }> = {
  boca_oeste: { c: [BO[0] + 3, BO[1]], r: 3.2, z: 8 }, galeria: { c: [1362, 1740], r: 9, z: 8 }, charcas: { c: [1352, 1712], r: 6, z: 8 },
  paso: { c: [1404, 1752], r: 3.6, z: 8 }, turbal: { c: [1440, 1758], r: 7, z: 8 }, boca_este: { c: [BE[0] - 3, BE[1]], r: 3.2, z: 8 },
  hondonada: { c: [1372, 1728], r: 7.5, z: 9 }, secreta: { c: [1338, 1736], r: 2.6, z: 9 },
}
const GALERIAS: { pts: P2[]; r: number; z: number }[] = [
  { pts: [SALAS.boca_oeste.c, [1350, 1752], SALAS.galeria.c], r: 1.4, z: 8 },
  { pts: [SALAS.galeria.c, [1358, 1724], SALAS.charcas.c], r: 1.3, z: 8 },
  { pts: [SALAS.galeria.c, [1384, 1748], SALAS.paso.c, [1422, 1762], SALAS.turbal.c], r: 1.3, z: 8 },
  { pts: [SALAS.turbal.c, [1460, 1764], SALAS.boca_este.c], r: 1.3, z: 8 },
  { pts: [SALAS.galeria.c, [1368, 1750]], r: 1.2, z: 8 },
  { pts: [[1368, 1748], [1370, 1738], SALAS.hondonada.c], r: 1.4, z: 9 },
  { pts: [SALAS.hondonada.c, [1360, 1722], [1350, 1726], [1346, 1732], SALAS.secreta.c], r: 0.8, z: 9 },   // la grieta
]
const ENLACE: P2 = [1368, 1748]   // 485 en el piso 8, 1954 en el piso 9
const cueva: Record<number, Set<string>> = { 8: new Set(), 9: new Set() }
for (const s of Object.values(SALAS)) for (let dy = -10; dy <= 10; dy++) for (let dx = -10; dx <= 10; dx++) {
  const x = s.c[0] + dx, y = s.c[1] + dy
  if (Math.hypot(dx, dy * 1.1) <= s.r * (0.82 + ruido(x, y, 4, s.z) * 0.36)) cueva[s.z].add(k2(x, y))
}
for (const g of GALERIAS) { const xs = g.pts.map(p => p[0]), ys = g.pts.map(p => p[1]); for (let y = Math.min(...ys) - 3; y <= Math.max(...ys) + 3; y++) for (let x = Math.min(...xs) - 3; x <= Math.max(...xs) + 3; x++) { let m = 1e9; for (let i = 0; i + 1 < g.pts.length; i++) m = Math.min(m, dSeg(x, y, g.pts[i], g.pts[i + 1])); if (m <= g.r + (g.r > 1 ? (ruido(x, y, 3, 7) - 0.5) * 0.8 : 0)) cueva[g.z].add(k2(x, y)) } }
for (const [x, y] of [BO, BE]) for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) cueva[8].add(k2(x + dx, y + dy))
for (const dy of [0, 1]) cueva[8].add(k2(ENLACE[0], ENLACE[1] + dy)); for (const dy of [0, -1]) cueva[9].add(k2(ENLACE[0], ENLACE[1] + dy))
for (const z of [8, 9]) for (const k of cueva[z]) { const [x, y] = de(k); if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existe`) }
// charcas de turba (no se pisan), lejos de pasos, bocas y enlace
const charca = new Set<string>()
for (const [n, cx, cy] of [['charcas', 1347, 1709], ['charcas', 1357, 1708], ['turbal', 1444, 1754], ['hondonada', 1377, 1723]] as [string, number, number][]) {
  const z = SALAS[n].z
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 2 && cueva[z].has(k2(cx + dx, cy + dy))) charca.add(`${cx + dx},${cy + dy},${z}`)
}
for (const z of [8, 9]) for (const k of cueva[z]) {
  const [x, y] = de(k)
  if (charca.has(`${k},${z}`)) { suelo(x, y, z, 'dark swamp'); continue }
  suelo(x, y, z, ruido(x, y, 4, 30 + z) > 0.7 ? 'rock soil' : 'cave'); suma(`cueva_z${z}`)
}
// bocas en el piso 7: despejar alrededor y dejar suelo de tierra
for (const [x, y] of [BO, BE]) for (let dy = -1; dy <= 2; dy++) for (let dx = -1; dx <= 1; dx++) despejar(x + dx, y + dy)
mut.borderizeSelection(tocadas)
for (const [x, y] of [BO, BE]) { sueloId(x, y, 7, 385); poner(x, y, 8, 1948) }
poner(ENLACE[0], ENLACE[1], 8, 485); poner(ENLACE[0], ENLACE[1], 9, 1954)
const GRIETA = GALERIAS[GALERIAS.length - 1].pts, enGrieta = (x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < GRIETA.length; i++) m = Math.min(m, dSeg(x, y, GRIETA[i], GRIETA[i + 1])); return m <= 1.2 }
const BOCA_GRIETA = [...cueva[9]].map(de).filter(([x, y]) => !enGrieta(x, y) && !charca.has(`${x},${y},9`)).sort((a, b) => Math.hypot(a[0] - 1361, a[1] - 1723) - Math.hypot(b[0] - 1361, b[1] - 1723))[0]
poner(BOCA_GRIETA[0], BOCA_GRIETA[1], 9, 1847)   // piedra musgosa junto a la boca de la grieta, fuera del paso
// piedras sueltas
const reservado = (x: number, y: number) => [BO, BE, ENLACE].some(([a, b]) => Math.abs(a - x) <= 1 && Math.abs(b - y) <= 2)
for (const z of [8, 9]) for (const k of cueva[z]) { const [x, y] = de(k); if (charca.has(`${k},${z}`) || reservado(x, y)) continue; const r = Math.random(); if (r < 0.035) poner(x, y, z, [1855, 1857, 1858][Math.floor(r * 90) % 3]) }

// ── 3. Spawns ────────────────────────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const MURC = 'Murcielago del Turbal', SAPO = 'Sapo del Turbal', ARANA = 'Arana del Turbal'
const SPAWNS: { sala: string; quien: [string, number][] }[] = [
  { sala: 'galeria', quien: [[ARANA, 2], [MURC, 2]] }, { sala: 'charcas', quien: [[SAPO, 3]] }, { sala: 'paso', quien: [[MURC, 2]] },
  { sala: 'turbal', quien: [[SAPO, 3], [ARANA, 1]] }, { sala: 'hondonada', quien: [[ARANA, 3]] },
]
const spawnXml: string[] = []
let monstruos = 0
for (const s of SPAWNS) {
  const { c, z } = SALAS[s.sala], radio = Math.min(5, Math.floor(SALAS[s.sala].r) - 1)
  const libres = [...cueva[z]].map(de).filter(([x, y]) => Math.hypot(x - c[0], y - c[1]) <= radio && transitable(x, y, z) && !reservado(x, y)).filter((_, i) => i % 3 === 0)
  spawnXml.push(`\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="${z}" radius="${radio}">`)
  let i = 0
  for (const [nombre, n] of s.quien) for (let j = 0; j < n; j++, i++) {
    const p = libres[(i * 7) % libres.length]; if (!p) throw new Error(`no cupo ${nombre} en ${s.sala}`)
    spawnXml.push(`\t\t<monster name="${nombre}" x="${p[0] - c[0]}" y="${p[1] - c[1]}" z="${z}" spawntime="90" />`); monstruos++
  }
  spawnXml.push('\t</monster>')
}
suma('monstruos', monstruos)

// ── 4. Comprobaciones: BFS 3D ────────────────────────────────────────────────────────────────────────────────
const SALTOS = new Map<string, P3>(), EXTRA = new Map<string, P3>()
for (const [x, y] of [BO, BE]) { SALTOS.set(`${x},${y},7`, [x, y, 8]); EXTRA.set(`${x},${y},8`, [x, y + 1, 7]) }
SALTOS.set(`${ENLACE[0]},${ENLACE[1]},8`, [ENLACE[0], ENLACE[1] - 1, 9]); SALTOS.set(`${ENLACE[0]},${ENLACE[1]},9`, [ENLACE[0], ENLACE[1] + 1, 8])
const pasos = new Map<string, number>([['1512,1397,7', 0]]), cola: P3[] = [[1512, 1397, 7]]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], d = pasos.get(`${x},${y},${z}`)!, s = SALTOS.get(`${x},${y},${z}`), e = EXTRA.get(`${x},${y},${z}`)
  const vs: P3[] = s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  if (e) vs.push(e)
  for (const v of vs) { const k = v.join(','); if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.set(k, d + 1); cola.push(v) } }
}
const fallos: string[] = []
if (!pasos.has('1400,1971,7')) fallos.push('Juncobruma inalcanzable')
for (const [n, s] of Object.entries(SALAS)) if (!pasos.has(`${s.c[0]},${s.c[1]},${s.z}`)) fallos.push(`sala ${n} ${s.c},${s.z} inalcanzable`)
const ok = (z: number) => [...cueva[z]].filter(k => pasos.has(`${k},${z}`)).length
for (const z of [8, 9]) if (ok(z) < (cueva[z].size - [...charca].filter(c => c.endsWith(`,${z}`)).length) * 0.9) fallos.push(`piso ${z}: solo ${ok(z)}/${cueva[z].size} alcanzables`)
// atajo: de boca a boca por dentro, sin salir al piso 7
{ const vis = new Set([`${BO[0]},${BO[1]}`]), q: P2[] = [BO]; for (let i = 0; i < q.length; i++) { const [x, y] = q[i]; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = k2(x + dx, y + dy); if (!vis.has(k) && transitable(x + dx, y + dy, 8)) { vis.add(k); q.push([x + dx, y + dy]) } } } if (!vis.has(k2(...BE))) fallos.push('el atajo boca oeste → boca este no pasa por el piso 8') }
const recorrido = pasos.get(`${BE[0]},${BE[1]},8`)! - pasos.get(`${BO[0]},${BO[1]},8`)!
console.log(`boca oeste ${BO} · boca este ${BE} · enlace ${ENLACE} · cueva z8 ${ok(8)}/${cueva[8].size} · z9 ${ok(9)}/${cueva[9].size} · ${monstruos} monstruos en ${SPAWNS.length} spawns`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: Galeria del Turbal (tools/map-editor/scripts/calzada_turbal.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco', recorrido); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-TURBAL-vigilia.otbm`)) }
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes(MURC)) throw new Error(`${MONS}: sin </monsters> o ya tiene los del Turbal`)
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawnXml.join('\n') + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'turbal-sitios.json'), JSON.stringify({ boca_oeste: [...BO, 7], boca_este: [...BE, 7], enlace: [...ENLACE, 8], salas: SALAS, boca_grieta: [...BOCA_GRIETA, 9], secreta_cofre: [...SALAS.secreta.c, 9], elite_madre: [...SALAS.hondonada.c, 9] }, null, 1) + '\n')
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
