// TIERRAS ALTAS · parte (b): la Cueva de Hielo, por dentro del Macizo del Rompehielo. Atajo de 2 pisos de la llanura
// (boca en la cara oeste, piso 7) a la terraza alta (piso 5): piso 7 con la Sala de los Trolls y la Sala del Gólem, rampa
// al piso 6, galería helada y rampa de salida a la terraza del 5. En la galería, una grieta estrecha lleva a la sala
// secreta con un cofre de una vez por personaje (actionId 46551, server/scripts/tierras_altas/cueva.lua). Niveles 14-18.
// Plano: vault OT-MMO/mapas/tierras-altas-diversidad.md. Requiere [ALTAS-MACIZO].
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/altas_cueva.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[ALTAS-CUEVA]'
type P2 = [number, number]; type P3 = [number, number, number]

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[ALTAS-MACIZO]'))) throw new Error('falta [ALTAS-MACIZO] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const roca = (x: number, y: number, z: number) => brocha(x, y, z) === 'snowy mountain'
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Tierras Altas: la Cueva de Hielo')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: Record<string, unknown> = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id, ...extra }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2

// ── 1. Trazado (a mano sobre el volcado del macizo; ver la cabecera de altas_macizo.mts) ────────────────────────────
const cave7 = new Set<string>(), cave6 = new Set<string>(), secreta = new Set<string>()
const linea = (S: Set<string>, a: P2, b: P2) => { let [x, y] = a; S.add(k2(x, y)); while (x !== b[0] || y !== b[1]) { if (x !== b[0]) x += Math.sign(b[0] - x); else y += Math.sign(b[1] - y); S.add(k2(x, y)) } }
const ancho = (S: Set<string>, a: P2, b: P2) => { linea(S, a, b); const dx = Math.sign(b[0] - a[0]), dy = Math.sign(b[1] - a[1]); linea(S, [a[0] + (dy ? 1 : 0), a[1] + (dx ? 1 : 0)], [b[0] + (dy ? 1 : 0), b[1] + (dx ? 1 : 0)]) }
const sala = (S: Set<string>, c: P2, rx: number, ry: number) => { for (let y = c[1] - ry; y <= c[1] + ry; y++) for (let x = c[0] - rx; x <= c[0] + rx; x++) if (Math.hypot((x - c[0]) / (rx + 0.4), (y - c[1]) / (ry + 0.4)) <= 1) S.add(k2(x, y)) }
// piso 7: boca oeste en y 1118 → Sala de los Trolls → pasillo → Sala del Gólem, con la rampa al 6 en su cara norte
let xBoca = 1400; while (roca(xBoca - 1, 1118, 7)) xBoca--
const BOCA: P2 = [xBoca - 1, 1118]
const TROLLS: P2 = [1408, 1121], GOLEM: P2 = [1425, 1120]
ancho(cave7, [xBoca, 1118], [1406, 1118]); sala(cave7, TROLLS, 4, 2)
ancho(cave7, [1412, 1121], [1416, 1121]); ancho(cave7, [1416, 1122], [1422, 1122]); sala(cave7, GOLEM, 4, 3)
const R76: P2 = [1425, 1116]                       // 1956 en el 7, 469 en el 6, se llega a (1425,1115,6)
cave7.add(k2(...R76)); cave7.add(k2(R76[0], R76[1] + 1))
// piso 6: llegada (1425,1115) → galería al oeste por y 1115 → rampa de salida a la terraza del 5 en (1410,1113)
const R65: P2 = [1410, 1113]                       // 1956 en el 6, 469 en el 5 (la boca en la terraza), se llega a (1410,1112,5)
ancho(cave6, [1426, 1114], [1412, 1114]); cave6.add(k2(1425, 1116)); cave6.add(k2(1426, 1116))
linea(cave6, [1411, 1114], [1410, 1114]); linea(cave6, [1410, 1115], [1411, 1115]); cave6.add(k2(...R65))
// grieta (1 de ancho, en zigzag) desde la galería al sur, hasta la sala secreta
const SECRETA: P2 = [1419, 1121]
linea(secreta, [1418, 1116], [1418, 1117]); linea(secreta, [1418, 1117], [1417, 1117]); linea(secreta, [1417, 1118], [1417, 1120])
sala(secreta, SECRETA, 2, 1)
for (const k of secreta) cave6.add(k)

// ── 2. Comprobar la roca: el piso 7 dentro de la roca del 7 y el piso 6 dentro de la del 6, con un margen ────────────
const fallos: string[] = []
const margen = (S: Set<string>, z: number, d: number, salvo: Set<string>) => { for (const k of S) { if (salvo.has(k)) continue; const [x, y] = de(k); for (let oy = -d; oy <= d; oy++) for (let ox = -d; ox <= d; ox++) if (!S.has(k2(x + ox, y + oy)) && !roca(x + ox, y + oy, z)) { fallos.push(`piso ${z}: (${x},${y}) a ${Math.max(Math.abs(ox), Math.abs(oy))} del borde de la roca (${x + ox},${y + oy})`); return } } }
const bocaCerca = new Set<string>(); for (let x = xBoca; x <= xBoca + 1; x++) for (const y of [1118, 1119]) bocaCerca.add(k2(x, y))
margen(cave7, 7, 1, bocaCerca)
margen(cave6, 6, 1, new Set())
for (const k of cave7) if (!roca(...de(k), 7)) fallos.push(`piso 7: (${k}) no es roca`)
for (const k of cave6) if (!roca(...de(k), 6)) fallos.push(`piso 6: (${k}) no es roca`)
for (const k of cave6) { const [x, y] = de(k); if (!T(x, y, 5)) fallos.push(`piso 6: (${k}) sin techo en el 5`) }
for (const [x, y] of [[R65[0], R65[1]], [R65[0], R65[1] - 1]] as P2[]) if (brocha(x, y, 5) !== 'snow') fallos.push(`la salida (${x},${y},5) no está en la terraza del 5`)
if (fallos.length) { console.error(`FALLOS de trazado:\n${fallos.slice(0, 12).join('\n')}`); process.exit(1) }

// ── 3. Suelos, bordes, rampas ────────────────────────────────────────────────────────────────────────────────────
// suelo de nieve plana (6580-6591: el pincel «snow» también saca baldosas de hielo que parecen roca)
const nieve = (x: number, y: number, z: number) => sueloId(x, y, z, 6580 + Math.floor(Math.random() * 12))
for (const k of cave7) nieve(...de(k), 7)
for (const k of cave6) nieve(...de(k), 6)

suelo(BOCA[0], BOCA[1], 7, 'snow')
// sin bordes por dentro: los de «snowy mountain» contra un suelo hundido salen como bloques negros; solo la boca
mut.borderizeSelection(tocadas.filter(t => t.z === 7 && t.x <= BOCA[0] + 1))
// muro de hielo en la roca que toca la cueva (la cara de la pared que se ve desde dentro)
const MURO = process.env.MURO ?? 'frozen wall'
const anillo = (S: Set<string>, z: number) => { const R = new Set<string>(); for (const k of S) { const [x, y] = de(k); for (let oy = -1; oy <= 1; oy++) for (let ox = -1; ox <= 1; ox++) { const n = k2(x + ox, y + oy); if (!S.has(n) && roca(x + ox, y + oy, z) && x + ox > BOCA[0]) R.add(n) } } return R }
const muros: [number, number, number][] = []
// la roca nevada se dibuja una casilla más arriba: junto a un hueco deja la suya en negro. El anillo lleva nieve debajo
// del muro para que los postes y esquinas no enseñen ese negro
const aros = ([[cave7, 7], [cave6, 6]] as [Set<string>, number][]).map(([S, z]) => [anillo(S, z), z] as [Set<string>, number])
for (const [R, z] of aros) for (const k of R) nieve(...de(k), z)
if (MURO !== 'no') for (const [R, z] of aros) for (const k of R) { const [x, y] = de(k); mut.paintWall(x, y, z, wb(MURO)); muros.push([x, y, z]) }
// los bordes de «snowy mountain» son acantilados que no se pisan: fuera de lo que se camina por dentro
const quitar = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || !flags(i.id).unpass) }
for (const k of cave7) quitar(...de(k), 7)
for (const k of cave6) quitar(...de(k), 6)
for (let d = 0; d <= 2; d++) quitar(BOCA[0] - d, BOCA[1], 7)
const SALTOS = new Map<string, P3>()
for (const [r, z] of [[R76, 7], [R65, 6]] as [P2, number][]) {
  poner(r[0], r[1], z, 1956); poner(r[0], r[1] + 1, z, 1957); sueloId(r[0], r[1], z - 1, 469)
  SALTOS.set(`${r[0]},${r[1]},${z}`, [r[0], r[1] - 1, z - 1]); SALTOS.set(`${r[0]},${r[1]},${z - 1}`, [r[0], r[1] + 1, z])
}

// ── 4. Ambiente: estalagmitas de hielo y piedras sueltas, cofre ──────────────────────────────────────────────────────
const COFRE: P2 = [SECRETA[0] + 1, SECRETA[1] - 1]
poner(COFRE[0], COFRE[1], 6, 2472, { actionId: 46551 })
const libre = (S: Set<string>, x: number, y: number) => S.has(k2(x, y)) && [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => S.has(k2(x + dx, y + dy)))
const ADORNOS: [number, number, number][] = [[TROLLS[0] - 3, TROLLS[1] - 1, 7], [TROLLS[0] + 3, TROLLS[1] + 1, 7], [GOLEM[0] - 3, GOLEM[1] + 2, 7], [GOLEM[0] + 3, GOLEM[1] - 1, 7], [GOLEM[0] + 2, GOLEM[1] + 2, 7], [SECRETA[0] - 2, SECRETA[1], 6]]
let adornos = 0
for (const [x, y, z] of ADORNOS) if (libre(z === 7 ? cave7 : cave6, x, y) && k2(x, y) !== k2(...COFRE)) { poner(x, y, z, [1855, 1857, 1858][adornos % 3]); adornos++ }

// ── 5. Comprobaciones: BFS 3D desde la boca; se llega a la terraza del 5 y al cofre ──────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const dentro = (x: number, y: number, z: number) => z === 7 ? cave7.has(k2(x, y)) || k2(x, y) === k2(...BOCA) : z === 6 ? cave6.has(k2(x, y)) : z === 5 && x === R65[0] && y === R65[1] - 1
const ini = `${BOCA[0]},${BOCA[1]},7`, pasos = new Set<string>([ini]), cola: P3[] = [[BOCA[0], BOCA[1], 7]]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], s = SALTOS.get(`${x},${y},${z}`)
  const vs: P3[] = s ? [s] : [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  for (const v of vs) { const k = v.join(','); if (!pasos.has(k) && dentro(...v) && (transitable(...v) || SALTOS.has(k))) { pasos.add(k); cola.push(v) } }
}
if (!pasos.has(`${R65[0]},${R65[1] - 1},5`)) fallos.push('no se sale a la terraza del 5')
if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => pasos.has(`${COFRE[0] + dx},${COFRE[1] + dy},6`))) fallos.push('el cofre no se alcanza')
const sueltas = [...cave7].filter(k => !pasos.has(`${k},7`)).concat([...cave6].filter(k => !pasos.has(`${k},6`)).map(k => k + ' (6)'))
if (sueltas.length > 2) fallos.push(`${sueltas.length} casillas de cueva inalcanzables: ${sueltas.slice(0, 6).join(' ')}`)
console.log(`boca ${BOCA} · piso 7 ${cave7.size} · piso 6 ${cave6.size} (secreta ${secreta.size}) · rampas ${R76} / ${R65} · cofre ${COFRE},6 · adornos ${adornos}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: la Cueva de Hielo del Rompehielo (tools/map-editor/scripts/altas_cueva.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-CUEVA-HIELO-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-CUEVA-HIELO-vigilia-monster.xml`)) }
// spawns: trolls en su sala, escarabajos en el pasillo y con el gólem, dos trolls en la galería
const monXml = fs.readFileSync(MONS, 'utf8')
if (!monXml.includes('</monsters>') || monXml.includes(`centerx="${TROLLS[0]}" centery="${TROLLS[1]}" centerz="7"`)) throw new Error(`${MONS}: sin </monsters> o ya tiene los spawns de la cueva`)
const grupo = (c: P2, z: number, r: number, ms: [string, number, number][]) => [`\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="${z}" radius="${r}">`,
  ...ms.map(([n, dx, dy]) => { if (!transitable(c[0] + dx, c[1] + dy, z)) throw new Error(`spawn ${n} en (${c[0] + dx},${c[1] + dy},${z}) no es transitable`); return `\t\t<monster name="${n}" x="${dx}" y="${dy}" z="${z}" spawntime="75" />` }), '\t</monster>'].join('\n')
const spawns = [
  grupo(TROLLS, 7, 3, [['Troll de Escarcha', -2, 0], ['Troll de Escarcha', 1, -1], ['Troll de Escarcha', 2, 1]]),
  grupo([1416, 1121], 7, 2, [['Escarabajo de Roca', 0, 0], ['Escarabajo de Roca', 3, 1]]),
  grupo(GOLEM, 7, 3, [['Golem de Piedra', 0, 0], ['Escarabajo de Roca', -2, 1], ['Escarabajo de Roca', 2, -1]]),
  grupo([1418, 1114], 6, 3, [['Troll de Escarcha', 0, 0], ['Troll de Escarcha', -4, 1]]),
]
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml.replace('</monsters>', spawns.join('\n') + '\n</monsters>'))
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(path.dirname(MAPA), 'cueva-hielo-sitios.json'), JSON.stringify({ boca: [...BOCA, 7], rampas: [[...R76, 7], [...R65, 6]], cofre: [...COFRE, 6], secreta: [...SECRETA, 6] }, null, 1))
console.log(`escrito ${OUT}/${path.basename(MAPA)} y ${path.basename(MONS)}`)
