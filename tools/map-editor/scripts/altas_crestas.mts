// TIERRAS ALTAS · parte (c): las Crestas del Desfiladero. Los dos muros de roca del Desfiladero de los Colmillos (piso 7)
// pasan a ser crestas de 1 piso: encima de cada muro, un sendero de vigía de nieve en el piso 6, con una rampa de subida en
// su punta sur. En cada cresta, dos atalayas orcas DECORATIVAS (empalizada, tótem y huesos; guardadas por orcos cuerpo a
// cuerpo: las atalayas NO disparan, decisión del 5-nov). En la punta norte de la cresta este, el nido de los vigías con un
// cofre de una vez por personaje (actionId 46552, server/scripts/tierras_altas/crestas.lua).
// Plano: vault OT-MMO/mapas/tierras-altas-diversidad.md. Requiere [ALTAS-MACIZO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/altas_crestas.mts \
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
const MARCA = '[ALTAS-CRESTAS]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261109
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[ALTAS-MACIZO]'))) throw new Error('falta [ALTAS-MACIZO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Tierras Altas: las Crestas del Desfiladero')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: Record<string, unknown> = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id, ...extra }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const V4: P2[] = [[1, 0], [-1, 0], [0, 1], [0, -1]]

// ── 1. Los muros: casillas de «mountain» del piso 7 en la caja del Desfiladero, separadas en dos componentes ───────────
const CAJA = [1498, 1102, 1550, 1192]
const roca = new Set<string>()
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) if (brocha(x, y) === 'mountain') roca.add(k2(x, y))
const muros: Set<string>[] = []
const visto = new Set<string>()
for (const k of roca) {
  if (visto.has(k)) continue
  const C = new Set<string>([k]), cola = [k]; visto.add(k)
  for (let i = 0; i < cola.length; i++) { const [x, y] = de(cola[i]); for (const [dx, dy] of V4) { const n = k2(x + dx, y + dy); if (roca.has(n) && !visto.has(n)) { visto.add(n); C.add(n); cola.push(n) } } }
  if (C.size >= 150) muros.push(C)
}
if (muros.length !== 2) throw new Error(`esperaba 2 muros, hay ${muros.length} (${muros.map(m => m.size).join(', ')})`)
const xMedia = (S: Set<string>) => [...S].reduce((a, k) => a + de(k)[0], 0) / S.size
muros.sort((a, b) => xMedia(a) - xMedia(b))
const [OESTE, ESTE] = muros
for (const M of muros) for (const k of M) { const [x, y] = de(k); if (T(x, y, 6)) throw new Error(`(${x},${y},6) ya existe`); if (T(x, y)?.houseId) throw new Error(`casa en (${x},${y})`) }

// ── 2. El sendero de vigía: nieve en el piso 6 encima de cada muro, de borde a borde ──────────────────────────────────
for (const M of muros) for (const k of M) suelo(...de(k), 6, 'snow')

// ── 3. Rampas en la punta sur (1956 sube al norte, 1957 debajo; 469 encima) ─────────────────────────────────────────
const pisable7 = (x: number, y: number) => { const t = T(x, y); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass) && !roca.has(k2(x, y)) }
const SALTOS = new Map<string, P3>()
function rampa(M: Set<string>) {
  const c = [...M].map(de).filter(([x, y]) => M.has(k2(x, y - 1)) && M.has(k2(x, y - 2)) && pisable7(x, y + 1) && pisable7(x, y + 2))
    .sort((a, b) => b[1] - a[1] || Math.abs(a[0] - xMedia(M)) - Math.abs(b[0] - xMedia(M)))[0]
  if (!c) throw new Error('sin sitio para la rampa')
  const [x, y] = c
  suelo(x, y, 7, 'dirt mountain ground')
  return { x, y }
}
const rampas = muros.map(rampa)

// ── 4. Bordes: lo que se pisa arriba queda sin acantilados ──────────────────────────────────────────────────────────
mut.borderizeSelection(tocadas)
const quitar = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || !flags(i.id).unpass) }
for (const M of muros) for (const k of M) quitar(...de(k), 6)
for (const r of rampas) for (let d = 0; d <= 2; d++) quitar(r.x, r.y + d, 7)
for (const r of rampas) {
  poner(r.x, r.y, 7, 1956); poner(r.x, r.y + 1, 7, 1957); sueloId(r.x, r.y, 6, 469)
  SALTOS.set(`${r.x},${r.y},7`, [r.x, r.y - 1, 6]); SALTOS.set(`${r.x},${r.y},6`, [r.x, r.y + 1, 7])
}

// ── 5. Atalayas (decorado) y nido ──────────────────────────────────────────────────────────────────────────────────
// Una atalaya: torre de madera de 2x2 en el borde de fuera (muro de madera en el piso 6, plataforma de tablones con su
// empalizada en el piso 5, que no se pisa: decorado), un tótem al lado; el paso por la cresta queda libre por dentro.
const filas = (M: Set<string>) => { const F = new Map<number, number[]>(); for (const k of M) { const [x, y] = de(k); F.set(y, [...(F.get(y) ?? []), x].sort((a, b) => a - b)) } return F }
const atalayas: { c: P2; z: number }[] = []
const torres = new Set<string>()
function atalaya(M: Set<string>, fuera: 'oeste' | 'este', f: number) {
  const F = filas(M), ys = [...F.keys()].sort((a, b) => a - b)
  let y = ys[Math.floor(ys.length * f)]
  // fila con al menos 4 de ancho en y e y+1, para dejar 2 de paso
  for (let n = 0; n < 8 && !((F.get(y)?.length ?? 0) >= 4 && (F.get(y + 1)?.length ?? 0) >= 4); n++) y++
  const xs0 = F.get(y)!, xs1 = F.get(y + 1)!
  if (xs0.length < 4 || xs1.length < 4) throw new Error(`cresta demasiado estrecha para la atalaya en y ${y}`)
  const bx = (xs: number[]) => fuera === 'oeste' ? xs[0] : xs[xs.length - 1]
  const s = fuera === 'oeste' ? 1 : -1
  const torre: P2[] = [[bx(xs0), y], [bx(xs0) + s, y], [bx(xs1), y + 1], [bx(xs1) + s, y + 1]]
  for (const [x, yy] of torre) if (!M.has(k2(x, yy))) throw new Error(`la torre se sale de la cresta en (${x},${yy})`)
  for (const [x, yy] of torre) { mut.paintWall(x, yy, 6, wb('wooden wall')); torres.add(k2(x, yy)) }
  for (const [x, yy] of torre) suelo(x, yy, 5, 'wooden floor')   // como el piso de arriba de una casa: el cliente la pinta encima de la torre
  for (const [x, yy] of torre) mut.paintWall(x, yy, 5, wb('palisade'))   // la baranda de troncos de la plataforma
  const dentro = fuera === 'oeste' ? xs0[xs0.length - 1] : xs0[0]
  if (M.has(k2(dentro, y - 1)) && !torres.has(k2(dentro, y - 1))) mut.paintDoodad(dentro, y - 1, 6, db('totem poles'))
  atalayas.push({ c: [bx(xs0) + 2 * s, y], z: 6 })   // la casilla de paso junto a la torre
}
atalaya(OESTE, 'oeste', 0.33); atalaya(OESTE, 'oeste', 0.7)
atalaya(ESTE, 'este', 0.4); atalaya(ESTE, 'este', 0.75)
// nido: punta norte de la cresta este, cofre y huesos
const FE = filas(ESTE), yN = Math.min(...FE.keys()) + 2, xsN = FE.get(yN)!
const NIDO: P2 = [xsN[Math.floor(xsN.length / 2)], yN]
poner(NIDO[0], NIDO[1], 6, 2472, { actionId: 46552 })
for (const [dx, dy] of [[-1, 1], [1, 1]] as P2[]) if (ESTE.has(k2(NIDO[0] + dx, NIDO[1] + dy))) mut.paintDoodad(NIDO[0] + dx, NIDO[1] + dy, 6, db('bones'))

// ── 6. Comprobaciones: BFS 3D desde la boca sur del Desfiladero ───────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const INI: P3 = [1514, 1195, 7]
if (!transitable(...INI)) throw new Error(`el inicio ${INI} no es transitable`)
const pasos = new Set<string>([INI.join(',')]), cola: P3[] = [INI]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], s = SALTOS.get(`${x},${y},${z}`)
  const vs: P3[] = s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  for (const v of vs) { const k = v.join(','); if (Math.abs(v[0] - 1525) > 60 || Math.abs(v[1] - 1150) > 70) continue; if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.add(k); cola.push(v) } }
}
const fallos: string[] = []
for (const [M, n] of [[OESTE, 'oeste'], [ESTE, 'este']] as [Set<string>, string][]) {
  const pct = [...M].filter(k => pasos.has(`${k},6`)).length / M.size
  if (pct < 0.85) fallos.push(`cresta ${n}: ${(pct * 100).toFixed(0)} % alcanzable`)
}
if (!V4.some(([dx, dy]) => pasos.has(`${NIDO[0] + dx},${NIDO[1] + dy},6`))) fallos.push('el nido no se alcanza')
for (const a of atalayas) if (!pasos.has(`${a.c[0]},${a.c[1]},6`)) fallos.push(`atalaya ${a.c} no se alcanza`)
console.log(`crestas: oeste ${OESTE.size} · este ${ESTE.size} · rampas ${rampas.map(r => `${r.x},${r.y}`).join(' / ')} · atalayas ${atalayas.map(a => a.c.join(',')).join(' / ')} · nido ${NIDO},6`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: las Crestas del Desfiladero (tools/map-editor/scripts/altas_crestas.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-CRESTAS-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-CRESTAS-vigilia-monster.xml`)) }
// spawns: 2 guerreros por atalaya, un berserker en el nido (todos cuerpo a cuerpo)
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes('centerz="6" radius="2">\n\t\t<monster name="Orco Guerrero"')) throw new Error(`${MONS}: sin </monsters> o ya tiene los spawns de las crestas`)
const libreSpawn = (c: P2, z: number) => { for (let d = 1; d <= 3; d++) for (const [dx, dy] of [[0, d], [0, -d], [d, 0], [-d, 0], [d, d], [-d, -d]]) { const x = c[0] + dx, y = c[1] + dy; if (transitable(x, y, z) && pasos.has(`${x},${y},${z}`)) return [dx, dy] as P2 } throw new Error(`sin sitio de spawn junto a ${c}`) }
const grupo = (c: P2, z: number, ms: string[]) => { const usados = new Set<string>(); return [`\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="${z}" radius="2">`,
  ...ms.map(n => { let o = libreSpawn(c, z); for (let d = 1; usados.has(o.join(',')) && d < 4; d++) { const alt: P2 = [o[0], o[1] + (d % 2 ? d : -d)]; if (transitable(c[0] + alt[0], c[1] + alt[1], z)) o = alt } usados.add(o.join(',')); return `\t\t<monster name="${n}" x="${o[0]}" y="${o[1]}" z="${z}" spawntime="75" />` }), '\t</monster>'].join('\n') }
const spawns = [...atalayas.map(a => grupo(a.c, 6, ['Orco Guerrero', 'Orco Guerrero'])), grupo(NIDO, 6, ['Orco Berserker'])]
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawns.join('\n') + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(path.dirname(MAPA), 'crestas-sitios.json'), JSON.stringify({ rampas: rampas.map(r => [r.x, r.y, 7]), atalayas: atalayas.map(a => [...a.c, 6]), nido: [...NIDO, 6] }, null, 1))
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
