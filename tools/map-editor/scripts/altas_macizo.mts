// TIERRAS ALTAS · parte (a): el Macizo del Rompehielo, montaña de nieve y roca de 3 pisos (7→6→5→4) en las Cumbres de
// Escarcha, con el mirador y la señal (brasero vacío 2114, actionId 46550; la ventisca del clima se termina al encenderla).
// Plano: vault OT-MMO/mapas/tierras-altas-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/altas_macizo.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
//
// · L1 roca del piso 7 (terraza del 6 encima), L2 roca del 6 (terraza del 5), L3 roca del 5 (cima, piso 4).
// · Accesos: rampa por el sur de cada piso (7→6, 6→5, 5→4) y cuerda en la cara este (7→6).
// · Los spawns de trolls y lobos que quedan dentro de la roca suben a la terraza de encima (la caza sigue, pero en altura).
// · Escribe maps/vigilia/macizo-sitios.json (accesos, señal) para el clima y la cueva de hielo.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[ALTAS-MACIZO]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261108
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const brocha = (x: number, y: number, z = 7) => { const g = T(x, y, z)?.items.find((i: any) => flags(i.id).bank && !reg.borderItemIds.has(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Tierras Altas: Macizo del Rompehielo')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, extra: Record<string, unknown> = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id, ...extra }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const CAJA = [1388, 1092, 1472, 1144]
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  if (T(x, y)?.houseId) throw new Error(`casa en (${x},${y})`)
  for (const z of [4, 5, 6]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existe`)
}
const nieve = (x: number, y: number) => brocha(x, y) === 'snow'

// ── 1. Huellas ─────────────────────────────────────────────────────────────────────────────────────────────────
const C: P2 = [1430, 1118]
const elipse = (rx: number, ry: number, cx: number, cy: number, s: number, amp: number) => { const S = new Set<string>(); for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) if (Math.hypot((x - cx) / rx, (y - cy) / ry) <= 1 + (ruido(x, y, 9, s) - 0.5) * amp) S.add(k2(x, y)); return S }
const L1 = new Set([...elipse(36, 20, C[0], C[1], 1, 0.22)].filter(k => nieve(...de(k))))
const L2 = new Set([...elipse(24, 13, C[0] - 2, C[1] - 1, 2, 0.18)].filter(k => L1.has(k)))
const L3 = new Set([...elipse(12, 7, C[0] - 4, C[1] - 3, 3, 0.14)].filter(k => L2.has(k)))
for (const s of [L1, L2, L3]) for (let n = 0; n < 3; n++) for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const k = k2(x, y), v = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dy]) => s.has(k2(x + dx, y + dy))).length
  const padre = s === L1 ? null : s === L2 ? L1 : L2
  if (!s.has(k) && v >= 3 && (padre ? padre.has(k) : nieve(x, y))) s.add(k); else if (s.has(k) && v <= 1) s.delete(k)
}
const dentro = (s: Set<string>, x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => s.has(k2(x + dx, y + dy)))
const Z6 = new Set([...L1].filter(k => !L2.has(k)))   // hasta el borde: si no, la roca nevada del borde se ve negra desde arriba
const Z5 = new Set([...L2].filter(k => !L3.has(k)))
const Z4 = new Set([...L3])

// ── 2. Suelos (roca = «snowy mountain»; terrazas de nieve con algo de roca) ──────────────────────────────────────
for (const k of L1) { const [x, y] = de(k); suelo(x, y, 7, 'snowy mountain') }
for (const k of Z6) { const [x, y] = de(k); suelo(x, y, 6, 'snow') }
for (const k of L2) { const [x, y] = de(k); suelo(x, y, 6, 'snowy mountain') }
for (const k of Z5) { const [x, y] = de(k); suelo(x, y, 5, 'snow') }
for (const k of L3) { const [x, y] = de(k); suelo(x, y, 5, 'snowy mountain') }
for (const k of Z4) { const [x, y] = de(k); suelo(x, y, 4, 'snow') }

// ── 3. Accesos: una rampa por el sur de cada piso (1956 sube al norte, 1957 debajo; 469 encima) ─────────────────
const ext = (s: Set<string>, f: (x: number, y: number) => number, filtro: (x: number, y: number) => boolean) => [...s].map(de).filter(([x, y]) => filtro(x, y)).sort((a, b) => f(...b) - f(...a))[0]
const SALTOS = new Map<string, P3>()
function rampa(arriba: Set<string>, roca: Set<string>, debajo: Set<string> | null, zAbajo: number, X: number) {
  const r = ext(arriba, (_x, y) => y, x => x === X)
  if (!r) throw new Error(`sin terraza en x ${X} para la rampa del piso ${zAbajo}`)
  const [rx, ry] = r, R: P2 = [rx, ry + 1]
  // pasillo por la roca hasta el suelo de abajo
  let yt = R[1] + 2
  while (roca.has(k2(rx, yt)) && yt < R[1] + 10) yt++
  if (debajo && !debajo.has(k2(rx, yt))) { while (!debajo.has(k2(rx, yt)) && yt < R[1] + 14) yt++; if (!debajo.has(k2(rx, yt))) throw new Error(`sin suelo bajo la rampa del piso ${zAbajo}`) }
  for (let y = R[1]; y < yt; y++) { suelo(rx, y, zAbajo, zAbajo === 7 ? 'dirt mountain ground' : 'snow'); for (const dx of [-1, 1]) if (roca.has(k2(rx + dx, y)) && !(debajo?.has(k2(rx + dx, y)))) suelo(rx + dx, y, zAbajo, 'snowy mountain') }
  return { R, yt, rx }
}
const r76 = rampa(Z6, L1, null, 7, 1420)
const r65 = rampa(Z5, L2, Z6, 6, 1426)
const r54 = rampa(Z4, L3, Z5, 5, 1426)
// cuerda en la cara este del piso 7 (hoyo 386; se sube a la terraza del 6 al sur)
const yC = C[1] + 2, xe = Math.max(...[...L1].map(de).filter(([, y]) => y === yC).map(([x]) => x))
let xC = xe; while (!Z6.has(k2(xC, yC + 1)) && xC > xe - 6) xC--
if (!Z6.has(k2(xC, yC + 1))) throw new Error('la cuerda no tiene terraza al sur')
for (let x = xC; x <= xe; x++) suelo(x, yC, 7, 'dirt mountain ground')
mut.borderizeSelection(tocadas)
// los bordes de «snowy mountain» son acantilados que no se pisan y el pincel los deja sobre la nieve de al lado: se quitan
// de lo que tiene que pisarse en las terrazas y los pasillos de las rampas
const quitarAcantilado = (x: number, y: number, z: number) => { const t = T(x, y, z); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || !flags(i.id).unpass) }
for (const [s, z] of [[Z6, 6], [Z5, 5], [Z4, 4]] as [Set<string>, number][]) for (const k of s) quitarAcantilado(...de(k), z)
for (const t of tocadas) if (brocha(t.x, t.y, t.z) !== 'snowy mountain') quitarAcantilado(t.x, t.y, t.z)   // todo lo que no es roca: terrazas y pasillos
// al pie de la montaña los acantilados SE QUEDAN (son la pared de roca nevada); solo se despeja delante de la rampa y de la cuerda
for (let d = 0; d <= 3; d++) { quitarAcantilado(r76.rx, r76.yt + d, 7); quitarAcantilado(xe + 1 + d, yC, 7) }
sueloId(xC, yC, 7, 386)
for (const [r, z] of [[r76, 7], [r65, 6], [r54, 5]] as [typeof r76, number][]) {
  poner(r.rx, r.R[1], z, 1956); poner(r.rx, r.R[1] + 1, z, 1957); sueloId(r.rx, r.R[1], z - 1, 469)
  SALTOS.set(`${r.rx},${r.R[1]},${z}`, [r.rx, r.R[1] - 1, z - 1]); SALTOS.set(`${r.rx},${r.R[1]},${z - 1}`, [r.rx, r.R[1] + 1, z])
}
SALTOS.set(`${xC},${yC},7`, [xC, yC + 1, 6])

// ── 4. Mirador y señal (cima), vegetación ─────────────────────────────────────────────────────────────────────────
const cima = [...Z4].map(de), cx = Math.round(cima.reduce((a, [x]) => a + x, 0) / cima.length), cy = Math.round(cima.reduce((a, [, y]) => a + y, 0) / cima.length)
const SENAL = ext(Z4, (x, y) => -Math.hypot(x - cx, y - cy), () => true)!
poner(SENAL[0], SENAL[1], 4, 2114, { actionId: 46550 })
for (const [dx, dy] of [[-2, -1], [2, -1], [-2, 1], [2, 1]] as P2[]) if (Z4.has(k2(SENAL[0] + dx, SENAL[1] + dy))) poner(SENAL[0] + dx, SENAL[1] + dy, 4, 1855)
const PINOS = [3615, 3621], PIEDRAS = [1855, 1857, 1858]
const accesoCerca = (x: number, y: number) => [r76, r65, r54].some(r => Math.abs(x - r.rx) <= 1 && y >= r.R[1] - 2) || (y >= yC - 1 && y <= yC + 2 && x >= xC - 2) || Math.hypot(x - SENAL[0], y - SENAL[1]) < 3
for (const [s, z, p] of [[Z6, 6, 0.03], [Z5, 5, 0.015]] as [Set<string>, number, number][]) for (const k of s) { const [x, y] = de(k); if (accesoCerca(x, y)) continue; const r = Math.random(); if (r < p) poner(x, y, z, PINOS[Math.floor(Math.random() * 2)]); else if (r < p + 0.03) poner(x, y, z, PIEDRAS[Math.floor(Math.random() * 3)]) }

// ── 5. Spawns: lo que queda dentro de la roca sube a la terraza de encima ──────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
let monXml = fs.readFileSync(MONS, 'utf8'); let movidos = 0, quitados = 0
monXml = monXml.replace(/<monster centerx="(\d+)" centery="(\d+)" centerz="7"([^>]*)>([\s\S]*?)<\/monster>/g, (todo, sx, sy, resto, cuerpo) => {
  const cx0 = Number(sx), cy0 = Number(sy)
  if (cx0 < CAJA[0] || cx0 > CAJA[2] || cy0 < CAJA[1] || cy0 > CAJA[3]) return todo
  let zc = 7; for (const z of [7, 6, 5, 4]) if (transitable(cx0, cy0, z)) { zc = z; break }
  const nuevo = cuerpo.replace(/<monster name="([^"]+)" x="(-?\d+)" y="(-?\d+)" z="7"([^>]*)\/>/g, (m: string, n: string, dx: string, dy: string, r: string) => {
    const x = cx0 + Number(dx), y = cy0 + Number(dy)
    for (const z of [zc, 7, 6, 5, 4]) if (transitable(x, y, z)) { if (z !== 7) movidos++; return `<monster name="${n}" x="${dx}" y="${dy}" z="${z}"${r}/>` }
    // en el borde de la roca no hay suelo en ningún piso: la casilla libre más cercana (hasta 3), en cualquier piso
    for (let d = 1; d <= 3; d++) for (let oy = -d; oy <= d; oy++) for (let ox = -d; ox <= d; ox++) for (const z of [zc, 7, 6, 5, 4])
      if (transitable(x + ox, y + oy, z)) { movidos++; return `<monster name="${n}" x="${Number(dx) + ox}" y="${Number(dy) + oy}" z="${z}"${r}/>` }
    quitados++; return ''
  })
  return `<monster centerx="${sx}" centery="${sy}" centerz="${zc}"${resto}>${nuevo}</monster>`
})

// ── 6. Comprobaciones: BFS 3D ────────────────────────────────────────────────────────────────────────────────────
// desde Fuerte Brasa: el Paso del Norte está cerrado por el derrumbe hasta hacer la misión de Brunna, así que desde el templo no se llega
const pasos = new Set<string>(['1495,1226,7']), cola: P3[] = [[1495, 1226, 7]]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], s = SALTOS.get(`${x},${y},${z}`)
  const vs: P3[] = [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  if (s) { if (z === 7 && x === xC && y === yC) vs.push(s); else vs.length = 0, vs.push(s) }
  for (const v of vs) { const k = v.join(','); if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.add(k); cola.push(v) } }
}
const fallos: string[] = []
const pct = (s: Set<string>, z: number) => [...s].filter(k => pasos.has(`${k},${z}`)).length / Math.max(1, s.size)
if (pct(Z6, 6) < 0.9) fallos.push(`terraza 6: ${(pct(Z6, 6) * 100).toFixed(0)} % alcanzable`)
if (pct(Z5, 5) < 0.85) fallos.push(`terraza 5: ${(pct(Z5, 5) * 100).toFixed(0)} % alcanzable`)
if (pct(Z4, 4) < 0.85) fallos.push(`cima: ${(pct(Z4, 4) * 100).toFixed(0)} % alcanzable`)
if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => pasos.has(`${SENAL[0] + dx},${SENAL[1] + dy},4`))) fallos.push('la señal no se alcanza')
if (quitados > 0) fallos.push(`${quitados} monstruos sin sitio`)
console.log(`pisos: roca7 ${L1.size} · terraza6 ${Z6.size} · terraza5 ${Z5.size} · cima4 ${Z4.size} · rampas ${r76.rx},${r76.R[1]} / ${r65.rx},${r65.R[1]} / ${r54.rx},${r54.R[1]} · cuerda ${xC},${yC} · señal ${SENAL} · monstruos subidos ${movidos}`)
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: el Macizo del Rompehielo (tools/map-editor/scripts/altas_macizo.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-MACIZO-vigilia.otbm`)) }
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml)
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'macizo-sitios.json'), JSON.stringify({ rampas: [[r76.rx, r76.R[1], 7], [r65.rx, r65.R[1], 6], [r54.rx, r54.R[1], 5]], cuerda: [xC, yC, 7], senal: [...SENAL, 4], centro: [...C, 7] }, null, 1) + '\n')
console.log(`escrito ${OUT}/${path.basename(MAPA)}, ${path.basename(MONS)} y macizo-sitios.json`)
