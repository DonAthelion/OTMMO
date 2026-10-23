// Plantillas .otbm de PRUEBA para el sistema de instancias (server/scripts/instancias.lua; vault OT-MMO/dungeons/instancias.md).
// Solo para el Canary aislado: no son dungeons de verdad. Dibujadas desde (0,0), sin pueblos, sin XML laterales.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/plantilla_prueba_instancias.mts [--salida DIR]
//
// Escribe en DIR (por defecto tools/map-editor/data/instancias-prueba/):
//   prueba.otbm       ~1 000 casillas: z7 30 × 30 (muro, tabique con PUERTA 1629 en (15,10), escalera 485 en (5,20))
//                     + z8 12 × 12 bajo la escalera (1954 «sube al sur»), para probar mover/combatir/objetos/pisos
//   prueba-3000.otbm  ~3 100 casillas: z7 56 × 56 (el tamaño máximo de plantilla, D38) + el mismo sótano; para medir
//                     el tiempo de carga y la memoria
// Las cabeceras dicen 2 048 × 2 048 como el mapa principal: Canary pisa map.width/height con los de la última carga y
// solo los usa para reservar memoria y para el estado del servidor (protocolstatus).
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const { createEmptyMap, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')

const AQUI = path.dirname(fileURLToPath(import.meta.url))
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SALIDA = path.resolve(arg('--salida') ?? path.join(AQUI, '../data/instancias-prueba'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('nunca sobre server/')

const HIERBA = 4515, TIERRA = 10480, MURO = 1294, PUERTA = 1629, BAJA = 485, SUBE = 1954

function plantilla(lado: number) {
  const map = createEmptyMap()
  map.version = 2; map.width = 2048; map.height = 2048; map.majorItems = 4; map.minorItems = 4
  map.rawDescriptions = ['[INSTANCIA-PRUEBA]']; map.description = '[INSTANCIA-PRUEBA]'
  const poner = (x: number, y: number, z: number, ids: number[]) =>
    map.tiles.set(tileKey(x, y, z), { x, y, z, flags: 0, items: ids.map(id => ({ id })) })
  // z7: suelo con muro alrededor y un tabique en x = 15 con una puerta
  for (let x = 0; x < lado; x++) for (let y = 0; y < lado; y++) {
    const borde = x === 0 || y === 0 || x === lado - 1 || y === lado - 1
    const tabique = x === 15 && y > 0 && y < lado - 1
    if (tabique && y === 10) poner(x, y, 7, [HIERBA, PUERTA])
    else poner(x, y, 7, borde || tabique ? [HIERBA, MURO] : [HIERBA])
  }
  poner(5, 20, 7, [BAJA])
  // z8: sótano 12 × 12 alrededor de la escalera, con muro
  for (let x = 0; x <= 11; x++) for (let y = 14; y <= 25; y++) {
    const borde = x === 0 || y === 14 || x === 11 || y === 25
    poner(x, y, 8, borde ? [TIERRA, MURO] : [TIERRA])
  }
  poner(5, 20, 8, [TIERRA, SUBE])
  return map
}

fs.mkdirSync(SALIDA, { recursive: true })
for (const [nombre, lado] of [['prueba', 30], ['prueba-3000', 56]] as const) {
  const map = plantilla(lado)
  const bytes = await serializeOtbm(map)
  fs.writeFileSync(path.join(SALIDA, `${nombre}.otbm`), bytes)
  console.log(`${nombre}.otbm: ${map.tiles.size} casillas, ${bytes.length} bytes`)
}
