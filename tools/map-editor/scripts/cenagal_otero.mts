// MARISMAS DE CENAGAL · parte (b): el Otero de las Garzas, la única loma de la ciénaga (pisos 7-6-5), entre las Turberas
// y el Bosque Ahogado. Arriba, la garcera (árboles muertos, garzas y un cofre de una vez por personaje: actionId 46553,
// server/scripts/cenagal/otero.lua) y un catalejo de mirador hacia el campanario hundido. Accesos: rampa al sur (7→6),
// cuerda en la cara este (7→6) y rampa a la cima (6→5). Al pie oeste, una gruta excavada en la roca del piso 7 (con el
// piso 6 de techo) donde duermen dos Durmientes de la Turba. Plano: vault OT-MMO/mapas/marismas-diversidad.md.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/cenagal_otero.mts \
//        [--mapa RUTA.otbm] [--monstruos RUTA-monster.xml] [--salida CARPETA] [--seco]
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA), SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null, SECO = process.argv.includes('--seco')
const MONS = path.resolve(arg('--monstruos') ?? path.join(DIR, 'vigilia-monster.xml'))
const MARCA = '[CENAGAL-OTERO]'
type P2 = [number, number]; type P3 = [number, number, number]
let semilla = 20261105
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, e: number, s: number) => { const fx = x / e, fy = y / e, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s); return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy }

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}`)
if (!map.rawDescriptions.some((d: string) => d.includes('[CENAGAL-CANALES]'))) throw new Error('falta [CENAGAL-CANALES] (parte a)')
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Cenagal: el Otero de las Garzas')
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, z: number, n: string) => { mut.setTileItems(x, y, z, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z }) }
const sueloId = (x: number, y: number, z: number, id: number) => { mut.setTileItems(x, y, z, [{ id }]); tocadas.push({ x, y, z }) }
const poner = (x: number, y: number, z: number, id: number, attrs: any = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); mut.addItem(x, y, z, { id, ...attrs }) }
const k2 = (x: number, y: number) => `${x},${y}`, de = (k: string) => k.split(',').map(Number) as P2
const cifras: Record<string, number> = {}, suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }

// ── 0. Caja libre y puntos protegidos (cenagal/plano.lua) ─────────────────────────────────────────────────────────────
const C: P2 = [1293, 2161], CAJA = [1272, 2143, 1316, 2180]
const lua = fs.readFileSync(path.join(RAIZ, 'server/scripts/cenagal/plano.lua'), 'utf8')
const puntos: P2[] = [...lua.matchAll(/\{ (\d+), (\d+), 7 \}/g)].map(m => [Number(m[1]), Number(m[2])])
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  if (T(x, y)?.houseId) throw new Error(`casa en (${x},${y})`)
  for (const z of [5, 6]) if (T(x, y, z)) throw new Error(`(${x},${y},${z}) ya existe`)
}

// ── 1. Huellas: L1 roca del piso 7 · L2 roca del piso 6 con la cima encima ───────────────────────────────────────────
const L1 = new Set<string>(), L2 = new Set<string>()
for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const d1 = Math.hypot((x - C[0]) / 17, (y - C[1]) / 14), d2 = Math.hypot((x - C[0] - 1) / 9, (y - C[1] + 2) / 7)
  if (d1 <= 1 + (ruido(x, y, 7, 21) - 0.5) * 0.26) L1.add(k2(x, y))
  if (d2 <= 1 + (ruido(x, y, 6, 22) - 0.5) * 0.18) L2.add(k2(x, y))
}
for (const k of L2) if (!L1.has(k)) L2.delete(k)
for (const s of [L1, L2]) for (let n = 0; n < 3; n++) for (let y = CAJA[1]; y <= CAJA[3]; y++) for (let x = CAJA[0]; x <= CAJA[2]; x++) {
  const k = k2(x, y), v = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dy]) => s.has(k2(x + dx, y + dy))).length
  if (!s.has(k) && v >= 3 && (s === L1 || L1.has(k))) s.add(k); else if (s.has(k) && v <= 1) s.delete(k)
}
const choques = [...L1].filter(k => { const [x, y] = de(k); return puntos.some(([px, py]) => Math.max(Math.abs(px - x), Math.abs(py - y)) <= 2) })
if (choques.length) throw new Error(`la loma pisa puntos de plano.lua: ${choques.slice(0, 8).join(' ')}`)
const dentro = (s: Set<string>, x: number, y: number) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => s.has(k2(x + dx, y + dy)))
const Z6 = new Set([...L1].filter(k => dentro(L1, ...de(k)) && !L2.has(k)))
const Z5 = new Set([...L2].filter(k => dentro(L2, ...de(k))))

// ── 2. La gruta: pasillo desde la cara oeste (y 2153) y una sala; todo con techo en el piso 6 ──────────────────────────
const YG = 2153
let xW = C[0]; while (L1.has(k2(xW - 1, YG))) xW--
const GRUTA = new Set<string>(), SALA: P2 = [xW + 9, YG]
for (let x = xW; x <= xW + 6; x++) for (const y of [YG, YG + 1]) GRUTA.add(k2(x, y))
for (let y = SALA[1] - 3; y <= SALA[1] + 3; y++) for (let x = SALA[0] - 3; x <= SALA[0] + 3; x++) if (Math.hypot(x - SALA[0], (y - SALA[1]) * 1.2) <= 3.2) GRUTA.add(k2(x, y))
for (const k of GRUTA) { const [x, y] = de(k); if (x > xW && !(Z6.has(k) || L2.has(k)) ) throw new Error(`gruta sin techo en (${k})`); if (!dentro(L1, x, y) && x > xW) throw new Error(`gruta pegada al borde en (${k})`) }

// ── 3. Pintar ─────────────────────────────────────────────────────────────────────────────────────────────────────────
for (const k of L1) { const [x, y] = de(k); suelo(x, y, 7, 'mountain'); suma('roca_z7') }
for (const k of Z6) { const [x, y] = de(k); suelo(x, y, 6, ruido(x, y, 5, 23) < 0.8 ? 'grass' : 'dirt'); suma('terraza_z6') }
for (const k of L2) { const [x, y] = de(k); if (!Z6.has(k) && dentro(L1, x, y)) suelo(x, y, 6, 'mountain') }
for (const k of Z5) { const [x, y] = de(k); suelo(x, y, 5, ruido(x, y, 4, 24) < 0.8 ? 'grass' : 'dirt'); suma('cima_z5') }
for (const k of GRUTA) { const [x, y] = de(k); suelo(x, y, 7, 'dirt'); suma('gruta') }

const ext = (s: Set<string>, f: (x: number, y: number) => number, filtro: (x: number, y: number) => boolean) => [...s].map(de).filter(([x, y]) => filtro(x, y)).sort((a, b) => f(...b) - f(...a))[0]
// rampa sur (1956 en el 7 sube al norte; 1957 debajo; 469 arriba)
const XR = C[0]
const [rsx, rsy] = ext(Z6, (_x, y) => y, x => x === XR)
const RS: P2 = [rsx, rsy + 1]
for (let y = RS[1]; L1.has(k2(rsx, y)); y++) { suelo(rsx, y, 7, 'dirt mountain ground'); for (const dx of [-1, 1]) if (!L1.has(k2(rsx + dx, y))) suelo(rsx + dx, y, 7, 'mountain') }
let pieS = RS[1]; while (L1.has(k2(rsx, pieS + 1))) pieS++
// cuerda este (386) a y 2160: se sube al sur (2161) del piso 6
const yC = 2158, xe = Math.max(...[...L1].map(de).filter(([, y]) => y === yC).map(([x]) => x))
let xC = xe; while (!Z6.has(k2(xC, yC + 1)) && xC > xe - 6) xC--
if (!Z6.has(k2(xC, yC + 1))) throw new Error('la cuerda no tiene terraza al sur')
for (let x = xC; x <= xe; x++) suelo(x, yC, 7, 'dirt mountain ground')
// cima: rampa 1954 (piso 6) bajo el 485 (piso 5), cara norte
const XN = C[0] + 1
const [cnx, cny] = ext(Z5, (_x, y) => -y, x => x === XN)
if (!Z6.has(k2(cnx, cny - 2)) && !L2.has(k2(cnx, cny - 2))) throw new Error('sin terraza al norte de la cima')
for (const y of [cny - 2, cny - 1]) suelo(cnx, y, 6, 'dirt mountain ground')
suelo(cnx, cny - 1, 5, 'dirt mountain ground')
// delante de las bocas, suelo pisable (al oeste de la gruta hay charcas)
for (const [x, y] of [1, 2].flatMap(d => [[xW - d, YG], [xW - d, YG + 1]] as P2[])) { const t = T(x, y); if (t && !L1.has(k2(x, y)) && t.items.some((i: any) => flags(i.id).bank && flags(i.id).unpass)) { suelo(x, y, 7, 'dirt mud'); suma('orilla_gruta') } }
mut.borderizeSelection(tocadas.filter(t => !(t.z === 7 && GRUTA.has(k2(t.x, t.y)))))
sueloId(xC, yC, 7, 386)
poner(rsx, RS[1], 7, 1956); poner(rsx, RS[1] + 1, 7, 1957); sueloId(rsx, rsy + 1, 6, 469)
poner(cnx, cny - 1, 6, 1954); poner(cnx, cny - 1, 5, 485)

// ── 4. Garcera (cima): árboles muertos, el cofre en el centro, el catalejo del mirador en la punta este ────────────────
const cima = [...Z5].map(de)
const COFRE = cima.filter(([x, y]) => Math.abs(x - cnx) > 2 || y > cny + 2).sort((a, b) => Math.hypot(a[0] - C[0] - 1, a[1] - C[1] + 2) - Math.hypot(b[0] - C[0] - 1, b[1] - C[1] + 2))[0]
const MIRADOR = cima.sort((a, b) => b[0] - a[0])[0]
const libreDeco = (x: number, y: number) => Math.abs(x - cnx) > 1 && Math.abs(x - COFRE[0]) + Math.abs(y - COFRE[1]) > 2 && Math.abs(x - MIRADOR[0]) + Math.abs(y - MIRADOR[1]) > 1
poner(COFRE[0], COFRE[1], 5, 2472, { actionId: 46553 })
poner(MIRADOR[0], MIRADOR[1], 5, 3484)
const MUERTOS = [3627, 3628], MATAS = [21935, 6217, 6218], PIEDRAS = [1855, 1857, 1858]
const elegir = (l: number[]) => l[Math.floor(Math.random() * l.length)]
for (const [x, y] of cima) { if (!libreDeco(x, y)) continue; const r = Math.random(); if (r < 0.09) { poner(x, y, 5, elegir(MUERTOS)); suma('muertos_z5') } else if (r < 0.15) poner(x, y, 5, elegir(MATAS)) }
const libreZ6 = (x: number, y: number) => Math.abs(x - rsx) > 1 && Math.abs(x - cnx) > 1 && !(y >= yC - 1 && y <= yC + 2 && x >= xC - 2)
for (const k of Z6) { const [x, y] = de(k); if (!libreZ6(x, y)) continue; const r = Math.random(); if (r < 0.04) { poner(x, y, 6, elegir(MUERTOS)); suma('muertos_z6') } else if (r < 0.13) poner(x, y, 6, elegir(MATAS)); else if (r < 0.15) poner(x, y, 6, elegir(PIEDRAS)) }
for (const [x, y] of [SALA, [SALA[0] + 2, SALA[1] - 1]] as P2[]) poner(x, y, 7, elegir(PIEDRAS))
const despejar = (x: number, y: number) => { const t = T(x, y); if (t) t.items = t.items.filter((i: any) => flags(i.id).bank || reg.borderItemIds.has(i.id)) }
const ANTES: P2[] = [1, 2].flatMap(d => [[rsx, pieS + d], [xe + d, yC], [xW - d, YG]] as P2[])
for (const [x, y] of ANTES) despejar(x, y)

// ── 5. BFS 3D desde la plaza de Juncobruma ────────────────────────────────────────────────────────────────────────────
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8'), puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) { if (!/key="type" value="door"/.test(m[2])) continue; const id = m[1].match(/\bid="(\d+)"/), d0 = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/); for (let i = Number(id?.[1] ?? d0?.[1]); i <= Number(id?.[1] ?? a_?.[1]); i++) puertas.add(i) }
const transitable = (x: number, y: number, z: number) => { const t = T(x, y, z); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false; return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id)) }
const SALTOS = new Map<string, P3>([
  [`${rsx},${RS[1]},7`, [rsx, RS[1] - 1, 6]], [`${rsx},${RS[1]},6`, [rsx, RS[1] + 1, 7]],
  [`${xC},${yC},7`, [xC, yC + 1, 6]],
  [`${cnx},${cny - 1},6`, [cnx, cny, 5]], [`${cnx},${cny - 1},5`, [cnx, cny - 2, 6]],
])
const INI: P3 = [1400, 1995, 7]
const pasos = new Map<string, number>([[INI.join(','), 0]]), cola: P3[] = [INI]
for (let i = 0; i < cola.length; i++) {
  const [x, y, z] = cola[i], d = pasos.get(`${x},${y},${z}`)!, s = SALTOS.get(`${x},${y},${z}`)
  const vs: P3[] = [[x + 1, y, z], [x - 1, y, z], [x, y + 1, z], [x, y - 1, z]]
  if (s) { if (z === 7 && x === xC && y === yC) vs.push(s); else vs.length = 0, vs.push(s) }
  for (const v of vs) { if (v[0] < 1230 || v[0] > 1570 || v[1] < 1965 || v[1] > 2210) continue; const k = v.join(','); if (!pasos.has(k) && (transitable(...v) || SALTOS.has(k))) { pasos.set(k, d + 1); cola.push(v) } }
}
const fallos: string[] = []
const cerca = (p: P3) => [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => pasos.get(`${p[0] + dx},${p[1] + dy},${p[2]}`)).filter(v => v !== undefined).sort((a, b) => a! - b!)[0]
const medir: [string, P3][] = [['rampa sur (arriba)', [rsx, RS[1] - 1, 6]], ['cuerda (arriba)', [xC, yC + 1, 6]], ['cima', [cnx, cny, 5]],
  ['cofre', [COFRE[0], COFRE[1], 5]], ['mirador', [MIRADOR[0], MIRADOR[1], 5]], ['sala de la gruta', [SALA[0], SALA[1], 7]]]
const medidas: string[] = []
for (const [n, p] of medir) { const d = cerca(p); if (d === undefined) fallos.push(`${n} ${p} inalcanzable`); else medidas.push(`${n} ${d}`) }
for (const [x, y] of ANTES) if (!transitable(x, y, 7)) fallos.push(`(${x},${y},7) delante de un acceso no se pisa`)
const z6ok = [...Z6].filter(k => pasos.has(`${k},6`)).length, z5ok = [...Z5].filter(k => pasos.has(`${k},5`)).length
if (z6ok < Z6.size * 0.9) fallos.push(`terraza: solo ${z6ok}/${Z6.size}`)
if (z5ok < Z5.size * 0.9) fallos.push(`cima: solo ${z5ok}/${Z5.size}`)
for (const [x, y] of puntos) if (y >= 2020 && !cerca([x, y, 7])) fallos.push(`punto de plano.lua (${x},${y}) inalcanzable`)
console.log(`rampa ${RS} · cuerda ${xC},${yC} · cima ${cnx},${cny - 1} · cofre ${COFRE} · mirador ${MIRADOR} · gruta boca ${xW},${YG} sala ${SALA} · terraza ${z6ok}/${Z6.size} · cima ${z5ok}/${Z5.size}`)
console.log(`pasos desde la plaza: ${medidas.join(' · ')}`)
console.log(JSON.stringify(cifras))
if (fallos.length) { console.error(`FALLOS:\n${fallos.join('\n')}`); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: el Otero de las Garzas (tools/map-editor/scripts/cenagal_otero.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco'); process.exit(0) }

// ── 6. Monstruos: los del piso 7 que quedan en la roca, a la orilla; garzas en la terraza y la cima, Durmientes en la gruta
let monXml = fs.readFileSync(MONS, 'utf8'); let movidos = 0, quitados = 0
monXml = monXml.replace(/<monster centerx="(\d+)" centery="(\d+)" centerz="7"([^>]*)>([\s\S]*?)<\/monster>/g, (todo, sx, sy, resto, cuerpo) => {
  const cx = Number(sx), cy = Number(sy)
  if (cx < CAJA[0] - 8 || cx > CAJA[2] + 8 || cy < CAJA[1] - 8 || cy > CAJA[3] + 8) return todo
  const nuevo = cuerpo.replace(/<monster name="([^"]+)" x="(-?\d+)" y="(-?\d+)" z="7"([^>]*)\/>/g, (m: string, n: string, dx: string, dy: string, r: string) => {
    const x = cx + Number(dx), y = cy + Number(dy)
    if (transitable(x, y, 7) && pasos.has(`${x},${y},7`)) return m
    for (let d = 1; d <= 6; d++) for (let oy = -d; oy <= d; oy++) for (let ox = -d; ox <= d; ox++) if (transitable(x + ox, y + oy, 7) && pasos.has(`${x + ox},${y + oy},7`) && !GRUTA.has(k2(x + ox, y + oy))) { movidos++; return `<monster name="${n}" x="${Number(dx) + ox}" y="${Number(dy) + oy}" z="7"${r}/>` }
    quitados++; return ''
  })
  return `<monster centerx="${sx}" centery="${sy}" centerz="7"${resto}>${nuevo}</monster>`
})
const spawn = (c: P3, lista: [string, number, number][]) => `\t<monster centerx="${c[0]}" centery="${c[1]}" centerz="${c[2]}" radius="3">\n${lista.map(([n, dx, dy]) => `\t\t<monster name="${n}" x="${dx}" y="${dy}" z="${c[2]}" spawntime="75" />`).join('\n')}\n\t</monster>\n`
const libreSpawn = (x: number, y: number, z: number) => transitable(x, y, z) && pasos.has(`${x},${y},${z}`)
const garzas = (z: number, set: Set<string>, n: number, sem: number) => { const l = [...set].map(de).filter(([x, y]) => libreSpawn(x, y, z)); const out: P2[] = []; for (let i = 0; i < n && l.length; i++) out.push(l[Math.floor(hash(i, z, sem) * l.length)]); return out }
let nuevos = ''
for (const [x, y] of garzas(6, Z6, 4, 31)) nuevos += spawn([x, y, 6], [['Garza Zancuda', 0, 0]])
for (const [x, y] of garzas(5, Z5, 2, 32)) nuevos += spawn([x, y, 5], [['Garza Zancuda', 0, 0]])
nuevos += spawn([SALA[0], SALA[1], 7], [['Durmiente de la Turba', -1, 0], ['Durmiente de la Turba', 1, 1]])
monXml = monXml.replace(/<\/monsters>\s*$/, nuevos + '</monsters>\n')
console.log(`spawns: ${movidos} movidos, ${quitados} quitados; nuevos: 6 garzas y 2 Durmientes`)
const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
if (!SALIDA) { const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'), marca = new Date().toISOString().replace(/[:.]/g, '-'); fs.copyFileSync(MAPA, path.join(resp, `${marca}-OTERO-vigilia.otbm`)); fs.copyFileSync(MONS, path.join(resp, `${marca}-OTERO-vigilia-monster.xml`)) }
fs.writeFileSync(path.join(OUT, path.basename(MONS)), monXml)
fs.writeFileSync(path.join(OUT, path.basename(MAPA)), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'otero-sitios.json'), JSON.stringify({ rampa_sur: [...RS, 7], cuerda: [xC, yC, 7], cima: [cnx, cny - 1, 6], cofre: [...COFRE, 5], mirador: [...MIRADOR, 5], gruta: [xW, YG, 7], sala: [...SALA, 7] }, null, 1) + '\n')
console.log(`escrito ${OUT}/${path.basename(MAPA)}`)
