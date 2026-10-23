// Revisa piezas con orientación de un .otbm (muros, puertas, rejas, colgados, tronos, armeros, barreras de Lua):
// reglas en tools/map-editor/yatme/src/lib/orientacion.ts. Solo informa; no cambia nada.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/validar_orientacion.mts MAPA.otbm [PLANO.json]
//
// PLANO.json (opcional): tools/map-editor/data/instancias/<dungeon>.json; de ahí salen las barreras que pone Lua.
// Sale con 1 si hay errores.
import fs from 'node:fs'
import { reg, flags } from './lib_plantilla.mts'

const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')
const { revisarOrientacion } = await import('../yatme/src/lib/orientacion.ts')

const [mapaRuta, planoRuta] = process.argv.slice(2)
if (!mapaRuta) { console.error('uso: validar_orientacion.mts MAPA.otbm [PLANO.json]'); process.exit(2) }
const map = parseOtbm(new Uint8Array(fs.readFileSync(mapaRuta)))
const barreras: Record<string, [number, number, number][]> = {}
if (planoRuta) {
  const plano = JSON.parse(fs.readFileSync(planoRuta, 'utf8')).plano ?? {}
  for (const [n, l] of Object.entries(plano.barreras ?? {})) barreras[n] = (l as any[]).map(p => [p.x, p.y, p.z])
}
const err = revisarOrientacion(map, reg, { flags, barreras })
const porTipo: Record<string, number> = {}
for (const e of err) { const k = e.split(':')[0]; porTipo[k] = (porTipo[k] ?? 0) + 1 }
console.log(`${mapaRuta}: ${err.length} piezas mal orientadas ${JSON.stringify(porTipo)}`)
for (const e of err) console.log('  ' + e)
process.exit(err.length ? 1 : 0)
