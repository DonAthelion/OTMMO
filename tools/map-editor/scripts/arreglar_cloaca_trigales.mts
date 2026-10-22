// Arreglos de Vigilia 2 vistos el 22-oct (se puede repetir: no hace nada si ya está aplicado).
//   1. Cloaca (z8): los bordes del agua sucia (12583-12594) no se pueden pisar y tapaban los pasillos a los dos
//      lados del canal; cada rejilla bajaba a un hueco cerrado. Se quitan: el canal queda de una casilla y se camina
//      por las dos orillas.
//   2. Trigales de la Aldea: el trigo 3652 («avoid») y 3653 (no se puede pisar) atrapaba el ir con clic; todo pasa
//      a 3651, que se pisa.
//   3. Farolas (2109) pegadas a un edificio: su dibujo ocupa 2×2 casillas hacia arriba a la izquierda y se pintaba
//      encima de paredes y tejados (lo vio el usuario el 22-oct). Se mueven una casilla hacia la calle o se quitan.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/arreglar_cloaca_trigales.mts [--mapa RUTA.otbm] [--salida RUTA.otbm]
//
// Por defecto lee y reescribe maps/vigilia/vigilia.otbm. Después: combinar_mundo.py, copiar maps/staging a
// server/world y reiniciar el servidor.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')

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
// Farolas medidas el 22-oct sobre server/world/otmmo.otbm (vecina de arriba o de la izquierda con muro, casa o tejado).
const FAROLAS: [number, number, number][] = [[1352, 1402, 7], [1485, 1374, 7], [1501, 1419, 7], [1508, 1405, 7],
  [1516, 1405, 7], [1552, 1375, 6], [1560, 1394, 6], [1582, 1356, 6]]
const T = (x: number, y: number, z: number) => map.tiles.get(tileKey(x, y, z))
const libre = (x: number, y: number, z: number) => { const t = T(x, y, z); return !!t && t.items.length === 1 && !t.houseId }
let movidas = 0, quitadas = 0
for (const [x, y, z] of FAROLAS) {
  const t = T(x, y, z); const i = t ? t.items.findIndex(it => it.id === 2109) : -1
  if (i < 0) continue // ya arreglada
  const [lampara] = t!.items.splice(i, 1)
  // a la derecha o abajo (alejándose del edificio), con las casillas de arriba-izquierda del destino también libres
  const destino = [[x + 1, y], [x, y + 1], [x + 1, y + 1], [x + 2, y], [x, y + 2]].find(([a, b]) =>
    libre(a, b, z) && libre(a - 1, b, z) && libre(a, b - 1, z) && libre(a - 1, b - 1, z) && !T(a - 1, b - 1, z - 1))
  if (destino) { T(destino[0], destino[1], z)!.items.push(lampara); movidas++ } else quitadas++
}
fs.writeFileSync(SALIDA, await serializeOtbm(map))
console.log(`${SALIDA}: ${bordes} bordes de agua sucia quitados, ${trigo} trigos cambiados a 3651, farolas ${movidas} movidas y ${quitadas} quitadas`)
