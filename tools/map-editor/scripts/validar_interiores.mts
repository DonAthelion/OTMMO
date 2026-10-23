// Valida los interiores de negocios contra las reglas I1-I18 (vault OT-MMO/mapas/reglas-interiores.md). Solo lee.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/validar_interiores.mts [--mapa RUTA.otbm] [--defs RUTA.json]
//        [--interior depot,banco] [--sin-info] [--json informe.json] [--estricto]
//
// Por defecto: maps/vigilia/vigilia.otbm con maps/vigilia/vigilia-interiores.json. --estricto sale con 1 si hay errores.
import fs from 'node:fs'
import path from 'node:path'
import { cargarInteriores, RI, RAIZ } from './interiores_node.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const { ctx } = cargarInteriores(MAPA, arg('--defs') ? path.resolve(arg('--defs')!) : undefined)
const solo = arg('--interior')?.split(',')
if (solo) ctx.interiores = ctx.interiores.filter((d: any) => solo.includes(d.id))
const r = RI.validarInteriores(ctx)
const sinInfo = process.argv.includes('--sin-info')
const f2 = (n: number) => n.toFixed(2).replace('.', ',')
console.log(`[${MAPA}] ${ctx.interiores.length} interiores`)
for (const [id, s] of r.salas) {
  const area = s.salas.reduce((a, x) => a + x.casillas.length, 0)
  const sum = (k: keyof typeof s.medidas[0]) => s.medidas.reduce((a, m) => a + (m[k] as number), 0)
  const vis = sum('murosVisibles')
  console.log(`  ${id.padEnd(16)} ${s.def.tipo.padEnd(8)} plantas ${s.salas.map(x => x.z).join('/')}  casillas ${String(area).padStart(3)}  obj/cas ${f2(sum('objetos') / area)}  bloq ${Math.round(100 * sum('bloqueadas') / area)} %  luz/100 ${f2(100 * sum('luces') / area)}  pared/10 ${f2(10 * sum('colgados') / Math.max(1, vis))}  alfombra ${Math.round(100 * sum('alfombra') / area)} %`)
}
for (const p of r.problemas) {
  if (sinInfo && p.severidad === 'info') continue
  console.log(`  ${p.severidad.toUpperCase().padEnd(5)} ${p.regla.padEnd(4)} ${p.codigo}: ${p.mensaje}  @ ${p.posiciones.slice(0, 3).map(q => `${q.x},${q.y},${q.z}`).join(' ')}`)
}
console.log(`  -> ${r.resumen.errores} errores, ${r.resumen.avisos} avisos, ${r.resumen.info} info`)
const j = arg('--json')
if (j) fs.writeFileSync(j, JSON.stringify({ problemas: r.problemas, resumen: r.resumen }, null, 1))
if (process.argv.includes('--estricto') && r.resumen.errores) process.exit(1)
