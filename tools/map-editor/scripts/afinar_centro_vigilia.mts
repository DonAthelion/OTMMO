// Corrección acotada e idempotente del candidato; nunca publica el mapa.
import fs from 'node:fs'
import { pathToFileURL } from 'node:url'
import { parseOtbm, serializeOtbm } from '../yatme/src/lib/otbm.ts'

export function afinarCentro(map: ReturnType<typeof parseOtbm>) {
  let asientos = 0
  for (const t of map.tiles.values()) {
    if (t.z !== 7) continue
    // Restos del cráter preservado junto con el atril; conservar el atril y sus atributos.
    if (t.x >= 1509 && t.x <= 1511 && t.y >= 1416 && t.y <= 1418) {
      t.items = t.items.filter(i => i.id < 7597 || i.id > 7616)
      if (t.x === 1510 && t.y === 1417 && !t.items.some(i => i.id === 429)) t.items.unshift({ id: 429 })
    }
    // Los bancos 2370/2371 solo miran al sur: usar asientos de madera mirando al altar (norte).
    if (t.x >= 1505 && t.x <= 1519 && [1386, 1388, 1394, 1396].includes(t.y)) {
      for (const i of t.items) if (i.id === 2370 || i.id === 2371) { i.id = 2358; asientos++ }
    }
    // Pavimento centrado en la huella 2x2 real de la fuente, no en su esquina NO.
    if (t.x >= 1505 && t.x <= 1521 && t.y >= 1405 && t.y <= 1420) {
      const x = t.x, y = t.y
      const d = Math.min(Math.abs(x - 1513), Math.abs(x - 1514)) + Math.min(Math.abs(y - 1412), Math.abs(y - 1413))
      const eje = x === 1513 || x === 1514 || y === 1412 || y === 1413
      const ground = t.items.find(i => [409, 410, 429].includes(i.id))
      if (ground) ground.id = d <= 2 ? 410 : d === 3 || d === 6 || (eje && d <= 8) ? 409 : 429
    }
  }
  return { asientos }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const ruta = process.argv[2]
  if (!ruta || ruta.includes('/server/')) throw new Error('Indica un mapa candidato, fuera de server/')
  const bytes = fs.readFileSync(ruta), map = parseOtbm(bytes)
  const antes26 = JSON.stringify([...map.tiles.values()].filter(t => t.houseId === 26))
  console.log(afinarCentro(map))
  if (JSON.stringify([...map.tiles.values()].filter(t => t.houseId === 26)) !== antes26) throw new Error('Casa 26 alterada')
  if (!fs.existsSync(ruta + '.antes-centro.bak')) fs.writeFileSync(ruta + '.antes-centro.bak', bytes)
  fs.writeFileSync(ruta, await serializeOtbm(map))
}
