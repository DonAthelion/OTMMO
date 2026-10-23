// EL ESPINAZO EXPLORABLE (sin que sirva de atajo): dos subidas al piso 6 y un sendero por la cresta con miradores.
// Solo terreno; los sitios de contenido (vetas, élite, ermita, cofre) quedan marcados en maps/vigilia/espinazo-sitios.json
// para otra tanda (sin monstruos ni scripts).
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/espinazo_explorable.mts \
//        [--mapa RUTA.otbm] [--salida CARPETA] [--seco]
//
// · Subida 1 (cerca de Vigilia, borde sur de la región 1): El Espinazo se prolonga al norte (y 1436-1517, solo sobre mar
//   de relleno) hasta quedar frente a la costa SE de Vigilia; una pasarela de madera de 27 casillas lleva a una rampa
//   (1950, sube hacia el este) en su cara oeste.
// · Subida 2 (a mitad de la Calzada Vieja): un puente de madera cruza el Lago Gris por su parte más estrecha (y 1676-1696, al norte del Arroyo del Espinazo)
//   desde el istmo hasta la orilla este, y allí otra rampa sube a la cresta.
// · Sendero (piso 6, 3 de ancho, con roca a los lados) por encima de la montaña entre las dos rampas, con 4 miradores
//   (2 al lago, 2 al mar del este), un claro para la ermita y un ramal ciego para el cofre.
// No hay más bajadas que las dos rampas. Comprobación: BFS 3D (pisos 6 y 7 con las rampas) templo → Juncobruma sigue en
// 738 pasos, y nada del piso 6 queda sin montaña debajo.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MARCA = '[ESPINAZO-EXPLORABLE]'
const ATLAS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/atlas/isla.json'), 'utf8'))
type P2 = [number, number]
let semilla = 20261028
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }
const ESP: P2[] = ATLAS.cordillera.espinazo.eje
const ejeX = (y: number) => { for (let i = 0; i + 1 < ESP.length; i++) { const [ax, ay] = ESP[i], [bx, by] = ESP[i + 1]; if (y >= ay && y <= by) return ax + (bx - ax) * (y - ay) / (by - ay || 1) } return ESP[ESP.length - 1][0] }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const esBorde = (id: number) => reg.borderItemIds.has(id)
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !esBorde(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Espinazo explorable')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id }) }
const relleno = (x: number, y: number) => { const t = T(x, y); return !t || (!t.houseId && !(t.zones?.length) && brocha(x, y) === 'sea' && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id))) }
const limpiar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || esBorde(i.id)) }
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── 1. El Espinazo se prolonga al norte, frente a Vigilia (solo sobre mar de relleno) ─────────────────────────
const RAMPA1: P2 = [1631, 1440]          // 1950 (sube al este) en la cara oeste; 1951 en (1630,1440)
// borde irregular: la cara oeste se abre en lenguas (salvo junto a la rampa) y el frente norte baja en escalones
const caraO = (y: number) => Math.abs(y - RAMPA1[1]) <= 3 ? RAMPA1[0] : Math.min(y < 1470 ? 1640 : 1660, RAMPA1[0] + Math.round(Math.abs(ruido(0, y, 7, 5) - 0.35) * 26 + ruido(0, y, 3, 15) * 4))   // sin morder el sendero
const frenteN = (x: number) => 1426 + Math.round(ruido(x, 0, 8, 16) * 12 + Math.max(0, x - 1690) * 0.6)
for (let y = 1422; y <= 1526; y++) {   // hasta coser con la montaña del tramo 1 (empieza en y ≈ 1521)
  const xo = caraO(y), xe = 1704 + Math.floor(ruido(1, y, 11, 6) * 14) - Math.max(0, Math.floor((1450 - y) * 1.2))
  for (let x = xo; x <= xe; x++) if ((Math.abs(y - RAMPA1[1]) <= 3 || y >= frenteN(x)) && relleno(x, y)) { suelo(x, y, 7, 'mountain'); suma('montana_norte') }
}
// pasarela Vigilia → rampa 1 (3 de ancho entre vallas) y la rampa
const [r1x, r1y] = RAMPA1
let x0p = r1x - 2
while (x0p > 1580 && relleno(x0p, r1y)) x0p--          // primera casilla de Vigilia (tierra) al oeste
if (!T(x0p, r1y) || flags(T(x0p, r1y)!.items[0].id).unpass) throw new Error(`la pasarela no llega a tierra de Vigilia (${x0p},${r1y})`)
for (let x = x0p + 1; x <= r1x - 2; x++) {
  for (const dy of [-1, 0, 1]) if (relleno(x, r1y + dy) || brocha(x, r1y + dy) === 'mountain') suelo(x, r1y + dy, 7, 'wooden floor')
  suma('pasarela_vigilia')
}
for (const [x, y] of [[r1x - 1, r1y], [r1x, r1y]] as P2[]) suelo(x, y, 7, 'dirt mountain ground')
for (const dy of [-1, 1]) for (const x of [r1x - 1, r1x]) suelo(x, r1y + dy, 7, 'mountain')

// ── 2. Puente sobre el Lago Gris en su parte más estrecha (y 1676-1696, al norte del Arroyo del Espinazo) ──────────────────────────────────────
const anchoLago = (y: number) => { let x = 1440; while (x < 1700 && brocha(x, y) !== 'sea') x++; const xw = x - 1; while (x < 1700 && brocha(x, y) === 'sea') x++; return { xw, xe: x, ancho: x - xw - 1 } }
let yB = 1686, mejor = 1e9
// al norte del Arroyo del Espinazo, que corta la cresta en y ≈ 1700-1745
for (let y = 1676; y <= 1696; y++) { const a = anchoLago(y), b = anchoLago(y - 2), c = anchoLago(y + 2); const w = Math.max(a.ancho, b.ancho, c.ancho); if (w < mejor && Math.abs(a.xw - b.xw) + Math.abs(a.xw - c.xw) < 8) { mejor = w; yB = y } }
const { xw: lagoW, xe: lagoE } = anchoLago(yB)
for (let x = lagoW + 1; x < lagoE; x++) {
  for (const dy of [-1, 0, 1]) if (brocha(x, yB + dy) === 'sea' || !T(x, yB + dy)) suelo(x, yB + dy, 7, 'wooden floor')
  suma('puente_lago')
}
for (const x of [lagoW - 1, lagoW, lagoE, lagoE + 1]) for (const dy of [-1, 0, 1]) limpiar(x, yB + dy)   // las cabeceras, sin árboles
// rampa 2: primera montaña al este de la orilla, en la fila del puente
// (la cara de verdad: 7 casillas de montaña seguidas en las 3 filas; los peñascos sueltos de delante se atraviesan)
const macizo = (x: number) => [0, 1, 2, 3, 4, 5, 6].every(k => [-1, 0, 1].every(dy => brocha(x + k, yB + dy) === 'mountain'))
let xm = lagoE
while (xm < 1760 && !macizo(xm)) xm++
if (xm >= 1760) throw new Error('no se encuentra la cara oeste de la montaña junto al puente')
for (let x = lagoE; x < xm - 1; x++) { limpiar(x, yB); if (brocha(x, yB) === 'mountain' || brocha(x, yB) === 'sea') suelo(x, yB, 7, 'dirt mountain ground') }   // camino libre del puente a la rampa
const RAMPA2: P2 = [xm, yB]
for (const [x, y] of [[xm - 1, yB], [xm, yB]] as P2[]) suelo(x, y, 7, 'dirt mountain ground')
for (const dy of [-1, 1]) for (const x of [xm - 1, xm]) if (brocha(x, yB + dy) !== 'mountain') suelo(x, yB + dy, 7, 'mountain')

// ── 3. Sendero de la cresta (piso 6) ─────────────────────────────────────────────────────────────────────────
const dSeg = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => { const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); return Math.hypot(x - ax - t * vx, y - ay - t * vy) }
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSeg(x, y, pts[i], pts[i + 1])); return m }
const cresta = (y: number) => Math.round(ejeX(y) - 6 + (ruido(2, y, 30, 8) - 0.5) * 10)
const EJE: P2[] = [[r1x + 1, r1y], [r1x + 12, r1y], [1662, 1462], [1672, 1490]]
for (let y = 1515; y <= yB - 14; y += 15) EJE.push([cresta(y), y])
EJE.push([cresta(yB - 4), yB - 4], [xm + 8, yB], [xm + 1, yB])
const borde = (x: number, y: number, dx: number) => { let k = x; while (brocha(k + dx, y) === 'mountain') k += dx; return k }   // última montaña hacia dx
const RAMALES: { tipo: string; nombre: string; pts: P2[]; ancho: number }[] = []
const mirador = (y: number, lado: -1 | 1, nombre: string) => {
  const xc = cresta(y), xb = borde(xc, y, lado) - lado * 3
  RAMALES.push({ tipo: 'mirador', nombre, pts: [[xc, y], [xb, y]], ancho: 1.2 })
  RAMALES.push({ tipo: 'plataforma', nombre, pts: [[xb, y - 1], [xb, y + 1]], ancho: 2.2 })
  return [xb, y] as P2
}
const MIRADORES0 = [mirador(1530, 1, 'Mirador del Mar (norte)'), mirador(1575, -1, 'Mirador del Lago (norte)'), mirador(1612, 1, 'Mirador del Mar (sur)'), mirador(1648, -1, 'Mirador del Lago (sur)')]
const yErmita = 1630, xErmita = cresta(yErmita) + 7   // (MIRADORES: los que sobreviven a la poda, más abajo)
RAMALES.push({ tipo: 'claro', nombre: 'claro de la ermita', pts: [[cresta(yErmita), yErmita], [xErmita, yErmita]], ancho: 1.2 })
RAMALES.push({ tipo: 'claro', nombre: 'claro de la ermita', pts: [[xErmita, yErmita - 1], [xErmita, yErmita + 1]], ancho: 3.2 })
const yCofre = 1555, xCofre = cresta(yCofre) - 9
RAMALES.push({ tipo: 'ramal', nombre: 'ramal ciego del cofre', pts: [[cresta(yCofre), yCofre], [cresta(yCofre) - 4, yCofre + 2], [xCofre, yCofre + 2]], ancho: 0.6 })
const z6Camino = new Set<string>()
const ys = EJE.map(p => p[1]), xs = EJE.map(p => p[0])
const caja = [Math.min(...xs) - 30, Math.min(...ys) - 6, Math.max(...xs) + 40, Math.max(...ys) + 6]
for (let y = caja[1]; y <= caja[3]; y++) for (let x = caja[0]; x <= caja[2]; x++) {
  const enEje = dLinea(EJE, x, y) <= 1.2, enRamal = RAMALES.some(r => dLinea(r.pts, x, y) <= r.ancho)
  if (enEje || enRamal) z6Camino.add(`${x},${y}`)
}
const sinMonte: string[] = []
for (const k of z6Camino) { const [x, y] = k.split(',').map(Number); if (brocha(x, y) !== 'mountain' && !(x === r1x + 1 && y === r1y) && !(x === xm + 1 && y === yB)) sinMonte.push(k) }
for (const k of sinMonte) z6Camino.delete(k)        // nada del piso 6 sin montaña debajo
{ // solo lo que queda unido a la llegada de la rampa 1 (un ramal cortado por un hueco de la montaña se quita)
  const unido = new Set<string>([`${r1x + 1},${r1y}`]), cola = [`${r1x + 1},${r1y}`]
  while (cola.length) { const [x, y] = cola.pop()!.split(',').map(Number); for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const q = `${x + dx},${y + dy}`; if (z6Camino.has(q) && !unido.has(q)) { unido.add(q); cola.push(q) } } }
  for (const k of [...z6Camino]) if (!unido.has(k)) { z6Camino.delete(k); sinMonte.push(k) }
  if (!unido.has(`${xm + 1},${yB}`)) throw new Error('el sendero no llega a la rampa 2')
}
const MIRADORES = MIRADORES0.filter(([x, y]) => z6Camino.has(`${x},${y}`))
for (const k of z6Camino) { const [x, y] = k.split(',').map(Number); suelo(x, y, 6, 'dirt mountain ground') }
// roca del piso 6 a los lados del sendero (1-2 casillas), solo sobre montaña
for (const k of z6Camino) { const [x, y] = k.split(',').map(Number); for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const q = `${x + dx},${y + dy}`; if (z6Camino.has(q) || T(x + dx, y + dy, 6) || brocha(x + dx, y + dy) !== 'mountain') continue; if (Math.max(Math.abs(dx), Math.abs(dy)) === 2 && ruido(x + dx, y + dy, 3, 9) < 0.5) continue; suelo(x + dx, y + dy, 6, 'mountain') } }
// cabezas de rampa en el piso 6: 469 («stairs down») baja al lado de la rampa, como la Cornisa del Paso del Norte
sueloId(r1x, r1y, 6, 469); sueloId(xm, yB, 6, 469)
mut.borderizeSelection(tocadas)
// rampas y vallas (después del borderize)
poner(r1x, r1y, 7, 1950); poner(r1x - 1, r1y, 7, 1951); poner(xm, yB, 7, 1950); poner(xm - 1, yB, 7, 1951)
const valla: P2[] = []
const VALLA_H = 2174   // tramo horizontal de la valla («fence», doodads.xml): las vallas de los puentes van de este a oeste
for (let x = x0p + 1; x <= r1x - 2; x++) for (const dy of [-2, 2]) if (relleno(x, r1y + dy)) { suelo(x, r1y + dy, 7, 'wooden floor'); valla.push([x, r1y + dy]) }
for (let x = lagoW + 1; x < lagoE; x++) for (const dy of [-2, 2]) if (brocha(x, yB + dy) === 'sea') { suelo(x, yB + dy, 7, 'wooden floor'); valla.push([x, yB + dy]) }
mut.borderizeSelection(tocadas)
for (const [x, y] of valla) poner(x, y, 7, VALLA_H)
for (const k of z6Camino) { const [x, y] = k.split(',').map(Number); const r = Math.random(); if (r < 0.06) poner(x, y, 6, [1855, 1857, 1858][Math.floor(r * 50) % 3]) }
for (const [x, y] of MIRADORES) poner(x, y, 6, 1847)     // un mojón (piedra musgosa) marca cada mirador
suma('sendero_z6', z6Camino.size)

// ── 4. Comprobaciones: BFS 3D con las rampas ──────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? de?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const SALTOS = new Map<string, [number, number, number]>([
  [`${r1x},${r1y},7`, [r1x + 1, r1y, 6]], [`${r1x},${r1y},6`, [r1x - 1, r1y, 7]],
  [`${xm},${yB},7`, [xm + 1, yB, 6]], [`${xm},${yB},6`, [xm - 1, yB, 7]],
])
function bfs3(o: [number, number, number]) {
  const p = new Map<string, number>([[o.join(','), 0]]), cola = [o]
  for (let i = 0; i < cola.length; i++) {
    const [x, y, z] = cola[i], d = p.get(`${x},${y},${z}`)!
    const salto = SALTOS.get(`${x},${y},${z}`)
    const vecinos: [number, number, number][] = salto ? [salto] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
    for (const v of vecinos) { const k = v.join(','); if (!p.has(k) && (transitable(v[0], v[1], v[2]) || SALTOS.has(k))) { p.set(k, d + 1); cola.push(v) } }
  }
  return p
}
const pasos = bfs3([1512, 1397, 7])
const fallos: string[] = []
const jb = pasos.get('1400,1971,7')
if (jb !== 738) fallos.push(`Juncobruma a ${jb} pasos (debe seguir en 738)`)
for (const [n, k] of [['rampa 1 (arriba)', `${r1x + 1},${r1y},6`], ['rampa 2 (arriba)', `${xm + 1},${yB},6`], ['rampa 2 (abajo, desde el puente)', `${xm - 1},${yB},7`]]) if (!pasos.has(k)) fallos.push(`${n} inalcanzable`)
let z6Sueltas = 0
const sueltas: string[] = []
for (const k of z6Camino) if (!pasos.has(`${k},6`)) { z6Sueltas++; sueltas.push(k) }
if (sueltas.length) console.log('sueltas (muestra):', sueltas.filter((_, i) => i % 8 === 0).join(' '), 'quitadas:', sinMonte.filter((_, i) => i % 3 === 0).join(' '))
const z6Bajan = [...map.tiles.values()].filter((t: any) => t.z === 6 && z6Camino.has(`${t.x},${t.y}`) && t.items.some((i: any) => [469, 485, 1954, 1956, 1950, 1952].includes(i.id))).length
if (z6Bajan) fallos.push(`${z6Bajan} bajadas no previstas en el sendero`)
if (MIRADORES.length < 3) fallos.push(`solo ${MIRADORES.length} miradores sobreviven`)
if (sinMonte.length > 400) fallos.push(`${sinMonte.length} casillas del sendero sin montaña debajo (se quitaron)`)
console.log(`puente del lago en y ${yB} (x ${lagoW + 1}-${lagoE - 1}); rampa 1 ${RAMPA1}, rampa 2 ${RAMPA2}; sendero ${z6Camino.size} casillas (${z6Sueltas} no alcanzables), quitadas por no tener montaña: ${sinMonte.length}`)
console.log(`BFS 3D: Juncobruma ${jb}; cifras ${JSON.stringify(cifras)}`)

// ── 5. Sitios para otra tanda ─────────────────────────────────────────────────────────────────────────────────
const enCamino = [...z6Camino].map(k => k.split(',').map(Number) as P2).filter(([x, y]) => dLinea(EJE, x, y) <= 1.2).sort((a, b) => a[1] - b[1])
const vetas: P2[] = []
for (let i = 1; i <= 5; i++) {   // rocas del piso 6 pegadas al sendero, repartidas a lo largo
  const [x, y] = enCamino[Math.floor(i * enCamino.length / 6)]
  const roca = [[2, 0], [-2, 0], [2, 1], [-2, -1]].map(([dx, dy]) => [x + dx, y + dy] as P2).find(([a, b]) => brocha(a, b, 6) === 'mountain')
  if (roca) vetas.push(roca)
}
const sitios = {
  nota: 'Sitios marcados para la tanda de contenido de El Espinazo (sin monstruos ni scripts todavía). Piso 6 salvo lo indicado.',
  rampas: [{ nombre: 'Subida de Vigilia', z7: RAMPA1, z6_llegada: [r1x + 1, r1y] }, { nombre: 'Subida del Puente del Lago', z7: RAMPA2, z6_llegada: [xm + 1, yB] }],
  puente_lago: { y: yB, x: [lagoW + 1, lagoE - 1], z: 7 }, pasarela_vigilia: { y: r1y, x: [x0p + 1, r1x - 2], z: 7 },
  miradores: MIRADORES0.map((p, i) => ({ nombre: RAMALES.filter(r => r.tipo === 'mirador')[i].nombre, pos: [...p, 6] })).filter(m => z6Camino.has(`${m.pos[0]},${m.pos[1]}`)),
  vetas: vetas.map(p => ({ pos: [...p, 6], nota: 'roca junto al sendero: poner aquí la veta de mineral' })),
  elite: { pos: [...MIRADORES[MIRADORES.length - 1], 6], radio: 4, nota: 'élite raro (cabra o grifo de las cumbres) en el Mirador del Lago (sur)' },
  ermita: { pos: [xErmita, yErmita, 6], area: [xErmita - 3, yErmita - 3, xErmita + 3, yErmita + 3], nota: 'claro de 7×7 reservado para una ermita o ruina con historia' },
  cofre: { pos: [xCofre, yCofre + 2, 6], nota: 'final del ramal ciego al oeste del sendero' },
}
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: rampas, puente y sendero de la cresta (tools/map-editor/scripts/espinazo_explorable.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-ESPINAZO-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'espinazo-sitios.json'), JSON.stringify(sitios, null, 1) + '\n')
console.log(`escrito ${OUT}/vigilia.otbm y espinazo-sitios.json`)
