// Aplica al mapa fuente un plan ya validado sobre producción, sin tocar servidor.
import fs from 'node:fs'
import path from 'node:path'
import { parseOtbm, serializeOtbm } from '../yatme/src/lib/otbm.ts'
const raiz = path.resolve(import.meta.dirname, '../../..')
const out = path.resolve(process.argv[2])
const plan = JSON.parse(fs.readFileSync(path.join(out, 'informe.json'), 'utf8'))
const map = parseOtbm(new Uint8Array(fs.readFileSync(path.join(raiz, 'maps/vigilia/vigilia.otbm'))))
for (const h of plan.cambios) {
  const t = map.tiles.get(h.pos.join(','))
  if (!t || JSON.stringify(t.items) !== JSON.stringify(h.antes)) throw new Error('Fuente divergente: ' + h.pos)
  t.items = h.despues
}
fs.writeFileSync(path.join(out, 'vigilia.otbm'), await serializeOtbm(map))
for (const n of ['house', 'zones', 'monster', 'npc']) fs.copyFileSync(path.join(raiz, `server/world/otmmo-${n}.xml`), path.join(out, `otmmo-${n}.xml`))
console.log(`Fuente preparada: ${plan.cambios.length} casillas; XML conservados`)
