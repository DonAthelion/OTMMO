// Arreglos de Vigilia 2 vistos el 22-oct (se puede repetir: no hace nada si ya está aplicado).
//   1. Cloaca (z8): los bordes del agua sucia (12583-12594) no se pueden pisar y tapaban los pasillos a los dos
//      lados del canal; cada rejilla bajaba a un hueco cerrado. Se quitan: el canal queda de una casilla y se camina
//      por las dos orillas.
//   2. Trigales de la Aldea: el trigo 3652 («avoid») y 3653 (no se puede pisar) atrapaba el ir con clic; todo pasa
//      a 3651, que se pisa.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/arreglar_cloaca_trigales.mts [--mapa RUTA.otbm] [--salida RUTA.otbm]
//
// Por defecto lee y reescribe maps/vigilia/vigilia.otbm. Después: combinar_mundo.py, copiar maps/staging a
// server/world y reiniciar el servidor.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const { parseOtbm, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = path.resolve(arg('--salida') ?? MAPA)
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

const CLOACA = { x0: 1460, y0: 1360, x1: 1530, y1: 1455, z: 8 }   // CLOACA_EJES y CISTERNAS de rehacer_vigilia.mts
const ALDEA = { x0: 1338, y0: 1365, x1: 1445, y1: 1420, z: 7 }    // los 5 CAMPOS de rehacer_vigilia.mts
const dentro = (r: typeof CLOACA, x: number, y: number, z: number) => z === r.z && x >= r.x0 && x <= r.x1 && y >= r.y0 && y <= r.y1

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
let bordes = 0, trigo = 0
for (const t of map.tiles.values()) {
  if (dentro(CLOACA, t.x, t.y, t.z)) {
    const antes = t.items.length
    t.items = t.items.filter(i => i.id < 12583 || i.id > 12594)
    bordes += antes - t.items.length
  } else if (dentro(ALDEA, t.x, t.y, t.z)) {
    for (const i of t.items) if (i.id === 3652 || i.id === 3653) { i.id = 3651; trigo++ }
  }
}
fs.writeFileSync(SALIDA, await serializeOtbm(map))
console.log(`${SALIDA}: ${bordes} bordes de agua sucia quitados, ${trigo} trigos cambiados a 3651`)
