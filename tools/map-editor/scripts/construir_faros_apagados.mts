// FAROS APAGADOS de las regiones 3-6 (vault OT-MMO/lore/red-de-faros.md §3, aprobado): en cada región un decorado pequeño
// del faro y la placa para «apuntar la cadencia» (faros/faros.lua, actionid 45390). Sin rehacer regiones: solo objetos
// sobre lo que ya hay, salvo el islote del Faro Anegado (Cenagal), que se levanta en el agua con una pasarela corta.
//   · 3 Cenagal: Faro Anegado, torre de 3 × 3 con la linterna rota en un islote de cañas, al este de la Abadía.
//   · 4 Costa: Faro del Cabo Roto, el marco de la lente (anillo de hierro) en la torre caída de la Escollera.
//   · 5 Cicatriz: Faro Caído, la linterna rota junto a la torre de vigía caída de la Posta.
//   · 6 Raíz: Faro de la Raíz, el anillo de la lente incrustado al pie de los árboles enormes de la Raíz Antigua.
// El Faro de Levante (región 7) lo pone construir_micelio.mts. Se aplica UNA vez (marca «[FAROS]»), con respaldo.
//
//   cd tools/map-editor/yatme && NODE_OPTIONS=--max-old-space-size=12000 npx tsx ../scripts/construir_faros_apagados.mts [--mapa RUTA.otbm] [--seco]
//
// Regenera server/scripts/faros/plano.lua (FarosPlano: dónde está cada placa).
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, wb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')
const PLANO_LUA = path.join(RAIZ, 'server/scripts/faros/plano.lua')
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (!map.rawDescriptions.some((d: string) => d.includes('[RAIZ]'))) { console.error(`${MAPA} no tiene [RAIZ]`); process.exit(1) }
if (map.rawDescriptions.some((d: string) => d.includes('[FAROS]'))) { console.error(`${MAPA} ya tiene los faros apagados. Restaura un respaldo.`); process.exit(1) }
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('Faros apagados')
type P = [number, number, number]
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const tocadas: { x: number; y: number; z: number }[] = []
const suelo = (x: number, y: number, n: string) => { mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(n)) }]); tocadas.push({ x, y, z: 7 }) }
const esBorde = (id: number) => reg.borderItemIds.has(id)
const poner = (x: number, y: number, id: number, extra: object = {}) => { if (!objetos.has(id)) throw new Error(`id ${id}`); if (!T(x, y)) throw new Error(`(${x},${y}) sin casilla`); mut.addItem(x, y, 7, { id, ...extra }) }
const pisa = (x: number, y: number) => { const t = T(x, y); return !!t && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => flags(i.id).unpass) && !t.houseId }
const soloSuelo = (x: number, y: number) => { const t = T(x, y); return !!t && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) }
const agua = (x: number, y: number) => { const t = T(x, y); return !!t && !!t.items[0] && !!flags(t.items[0].id).unpass && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) }
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const usadas = new Set<string>()
// casilla libre (solo suelo) con sus 4 vecinas pisables, lo más cerca posible de (x0, y0)
function libre(x0: number, y0: number, r = 6, evitar: P[] = []) {
  for (let d = 0; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const x = x0 + dx, y = y0 + dy
    if (usadas.has(`${x},${y}`) || !pisa(x, y) || !soloSuelo(x, y) || evitar.some(p => Math.abs(p[0] - x) + Math.abs(p[1] - y) <= 2)) continue
    if (!N4.every(([a, b]) => pisa(x + a, y + b))) continue
    usadas.add(`${x},${y}`); for (const [a, b] of N4) usadas.add(`${x + a},${y + b}`)
    return [x, y, 7] as P
  }
  throw new Error(`sin casilla libre junto a (${x0},${y0})`)
}
const construccion = JSON.parse(fs.readFileSync(path.join(DIR, 'construccion.json'), 'utf8'))
const FAROS: Record<string, { nombre: string; region: number; cadencia: string; placa: P; deco: P[] }> = {}

// 3 · Cenagal: el Faro Anegado en un islote de cañas en el agua somera de la ciénaga, al este de la Abadía (el agua se
// vadea: la ciénaga de Cenagal se pisa)
{
  let c: [number, number] | null = null
  for (let d = 0; d <= 14 && !c; d++) for (let dy = -d; dy <= d && !c; dy++) for (let dx = -d; dx <= d && !c; dx++) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) !== d) continue
    const cx = 1512 + dx, cy = 2186 + dy
    let ok = true
    for (let yy = -3; yy <= 3 && ok; yy++) for (let xx = -3; xx <= 3 && ok; xx++) { const t = T(cx + xx, cy + yy); if (!t || t.houseId || !pisa(cx + xx, cy + yy)) ok = false }
    if (ok) c = [cx, cy]
  }
  if (!c) throw new Error('sin sitio en la ciénaga para el Faro Anegado')
  const [cx, cy] = c
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (Math.abs(dx) + Math.abs(dy) <= 3) suelo(cx + dx, cy + dy, 'muddy sand')
  mut.borderizeSelection(tocadas)
  for (const q of tocadas) { const t = T(q.x, q.y); if (t) t.items = t.items.filter((i: any, j: number) => j === 0 || !(esBorde(i.id) && flags(i.id).unpass)) }
  // la torre de 3 × 3: muro de piedra con la linterna rota dentro (la mitad norte del islote); la placa al sur
  const tx = cx, ty = cy - 1
  for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (dx || dy) mut.paintWall(tx + dx, ty + dy, 7, wb('stone wall'))
  poner(tx, ty, 3263)
  const pp: P = [cx + 1, cy + 2, 7]
  poner(pp[0], pp[1], 31518, { actionId: 45390 })
  for (const [dx, dy] of [[-2, 1], [2, 1], [-1, 2]]) if (soloSuelo(cx + dx, cy + dy)) poner(cx + dx, cy + dy, 3688)   // cañas
  FAROS.anegado = { nombre: 'Faro Anegado', region: 3, cadencia: '2+2', placa: pp, deco: [[tx, ty, 7]] }
  console.log(`Faro Anegado: islote ${cx},${cy}; placa ${pp}`)
}
// 4 · Costa: el Faro del Cabo Roto, la torre caída al final de la Escollera (junto al portal del Bastión)
{
  const pb: P = construccion.costa.portal_bastion
  const evitar: P[] = [pb]
  const anillo = libre(pb[0] + 3, pb[1] - 1, 5, evitar); poner(anillo[0], anillo[1], 20245)
  const placa = libre(pb[0] + 4, pb[1] + 2, 6, [...evitar, anillo]); poner(placa[0], placa[1], 31518, { actionId: 45390 })
  FAROS.cabo_roto = { nombre: 'Faro del Cabo Roto', region: 4, cadencia: '1+1+3', placa, deco: [anillo] }
}
// 5 · Cicatriz: el Faro Caído en la Posta (la torre de vigía caída), con su linterna rota
{
  const posta: [number, number] = [884, 2330]
  const lint = libre(posta[0] + 2, posta[1] - 2, 6); poner(lint[0], lint[1], 3263)
  const placa = libre(posta[0] + 3, posta[1] + 1, 6, [lint]); poner(placa[0], placa[1], 31518, { actionId: 45390 })
  FAROS.caido = { nombre: 'Faro Caído', region: 5, cadencia: '4', placa, deco: [lint] }
}
// 6 · Raíz: el Faro de la Raíz, el anillo de la lente al pie de los árboles enormes de la Raíz Antigua
{
  const ps: P = construccion.raiz.portal_santuario
  const corona: P[] = construccion.raiz.corona
  const c = corona.reduce((m, p) => Math.hypot(p[0] - ps[0], p[1] - ps[1]) < Math.hypot(m[0] - ps[0], m[1] - ps[1]) ? p : m)
  const anillo = libre(c[0] + 1, c[1] + 3, 6, [ps]); poner(anillo[0], anillo[1], 20245)
  const placa = libre(c[0] + 4, c[1] + 2, 7, [ps, anillo]); poner(placa[0], placa[1], 31518, { actionId: 45390 })
  FAROS.raiz = { nombre: 'Faro de la Raíz', region: 6, cadencia: '1+2', placa, deco: [anillo] }
}
mut.commitBatch()
for (const [k, f] of Object.entries(FAROS)) { if (!N4.some(([a, b]) => pisa(f.placa[0] + a, f.placa[1] + b))) throw new Error(`${k}: la placa no tiene casilla al lado`); console.log(k, f.nombre, 'placa', f.placa.join(','), 'deco', f.deco.map(d => d.join(',')).join(' ')) }
map.rawDescriptions = [...map.rawDescriptions, 'Vigilia [FAROS]: faros apagados de las regiones 3-6 (tools/map-editor/scripts/construir_faros_apagados.mts)']
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }
const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
const marca = new Date().toISOString().replace(/[:.]/g, '-')
for (const f of ['vigilia.otbm', 'construccion.json']) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-FAROS-${f}`))
fs.writeFileSync(MAPA, await serializeOtbm(map))
construccion.faros_apagados = FAROS
fs.writeFileSync(path.join(DIR, 'construccion.json'), JSON.stringify(construccion, null, 1))
const lua = (v: any): string => Array.isArray(v) ? `{ ${v.map(lua).join(', ')} }` : typeof v === 'object' ? `{ ${Object.entries(v).map(([k, x]) => `${/^[A-Za-z_]\w*$/.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x)}`).join(', ')} }` : typeof v === 'string' ? JSON.stringify(v) : String(v)
fs.mkdirSync(path.dirname(PLANO_LUA), { recursive: true })
fs.writeFileSync(PLANO_LUA, `-- GENERADO por tools/map-editor/scripts/construir_faros_apagados.mts: no editar a mano (se sobrescribe).\n-- Dónde está la placa de cadencia de cada faro apagado de las regiones 3-6 (el de Levante: MicelioPlano.faro_placa).\nFarosPlano = ${lua(Object.fromEntries(Object.entries(FAROS).map(([k, f]) => [k, { placa: f.placa }])))}\n`)
console.log(`${MAPA} (respaldo ${resp}/${marca}-FAROS-*); ${PLANO_LUA}`)
