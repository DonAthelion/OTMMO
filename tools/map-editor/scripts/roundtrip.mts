// Ida y vuelta con el parser/serializador de YATME (sin navegador): lee ENTRADA.otbm, lo vuelve a
// escribir en SALIDA.otbm y relee la salida. Luego compara con validar_otbm.py (implementación independiente).
// Uso (desde tools/map-editor/yatme): npx tsx ../scripts/roundtrip.ts ENTRADA.otbm SALIDA.otbm
import fs from 'node:fs'
import path from 'node:path'
import { parseOtbm, serializeOtbm } from '../yatme/src/lib/otbm.ts'

const [entrada, salida] = process.argv.slice(2)
if (!entrada || !salida) { console.error('uso: roundtrip.ts ENTRADA.otbm SALIDA.otbm'); process.exit(2) }
if (/\/server\//.test(fs.realpathSync(path.dirname(path.resolve(salida))) + '/')) {
  console.error('SALIDA no puede estar en server/ (trabajar sobre copias)'); process.exit(2)
}
const original = new Uint8Array(fs.readFileSync(entrada))
const mapa = parseOtbm(original)
const bytes = await serializeOtbm(mapa)
fs.writeFileSync(salida, bytes)
const relectura = parseOtbm(new Uint8Array(fs.readFileSync(salida)))
const n = (m: typeof mapa) => [...m.tiles.values()].reduce((a, t) => a + t.items.length, 0)
console.log(`original: v${mapa.version} ${mapa.tiles.size} casillas, ${n(mapa)} objetos, ${original.length} bytes`)
console.log(`salida:   v${relectura.version} ${relectura.tiles.size} casillas, ${n(relectura)} objetos, ${bytes.length} bytes`)
let distintas = 0
for (const [k, t] of mapa.tiles) {
  const u = relectura.tiles.get(k)
  if (!u || JSON.stringify(t.items) !== JSON.stringify(u.items) || t.flags !== u.flags || t.houseId !== u.houseId
      || JSON.stringify(t.zones ?? []) !== JSON.stringify(u.zones ?? [])) distintas++
}
console.log(`casillas distintas tras ida y vuelta: ${distintas}`)
process.exit(distintas === 0 && relectura.tiles.size === mapa.tiles.size ? 0 : 1)
