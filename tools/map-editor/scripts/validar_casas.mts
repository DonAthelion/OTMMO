// Validador de viviendas (Regla 15 de vault OT-MMO/mapas/reglas-casas.md) sobre un mapa OTBM. Solo LEE.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/validar_casas.mts [--mapa RUTA.otbm] [--casas RUTA-house.xml]
//        [--meta RUTA-casas.json] [--json SALIDA.json] [--casa ID[,ID…]] [--sin-info] [--estricto]
//        [--proponer-meta SALIDA-casas.json]
//
// Por defecto valida maps/vigilia/vigilia.otbm (la fuente que se edita en el editor) con vigilia-house.xml.
// --estricto: sale con 1 si hay errores (para los constructores y la publicación en seco).
// --proponer-meta: escribe metadatos ampliados (Regla 12) medidos del mapa, sin tocar el mapa ni el original.
import fs from 'node:fs'
import path from 'node:path'
import { cargarContexto, reglas, RAIZ } from './casas_node.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const solo = arg('--casa')?.split(',').map(Number)
const t0 = Date.now()
const { ctx, rutaCasas, rutaMeta } = cargarContexto(MAPA, { casas: arg('--casas') ?? undefined, meta: arg('--meta') ?? undefined })
const res = reglas.validarCasas(ctx, solo ? { soloCasas: solo } : {})
let problemas = res.problemas
if (process.argv.includes('--sin-info')) problemas = problemas.filter(p => p.severidad !== 'info')

const f = (p: { x: number; y: number; z: number }) => `${p.x},${p.y},${p.z}`
console.log(`Mapa: ${MAPA}`)
console.log(`Casas: ${rutaCasas} (${ctx.casas.length} en el XML, ${res.casas.size} con casillas) · metadatos ampliados: ${rutaMeta ?? 'no hay'}`)
console.log(`Pueblos: ${ctx.pueblos.map(t => `${t.id} ${t.name} (templo ${t.templeX},${t.templeY},${t.templeZ})`).join('; ')}`)
console.log(`Resultado: ${res.resumen.errores} errores, ${res.resumen.avisos} avisos, ${res.resumen.info} info; ${res.resumen.casasConErrores} casas con errores (${((Date.now() - t0) / 1000).toFixed(1)} s)\n`)

const orden = { error: 0, aviso: 1, info: 2 } as const
const porCasa = new Map<string, typeof problemas>()
for (const p of problemas) { const k = p.casa != null ? `casa ${p.casa}` : 'general'; porCasa.set(k, [...(porCasa.get(k) ?? []), p]) }
const claves = [...porCasa.keys()].sort((a, b) => (a === 'general' ? -1 : b === 'general' ? 1 : +a.split(' ')[1] - +b.split(' ')[1]))
for (const k of claves) {
  const ps = porCasa.get(k)!.sort((a, b) => orden[a.severidad] - orden[b.severidad])
  const info = k !== 'general' ? res.casas.get(+k.split(' ')[1]) : null
  const cab = info ? ` — ${info.datos?.name ?? '(sin nombre)'} · ${reglas.nombreCategoria(info.categoria)} · ${info.area} tiles (${Object.entries(info.areaPorPlanta).map(([z, n]) => `z${z}: ${n}`).join(', ')}) · plantas ${info.plantas.join('/')}` : ''
  console.log(`■ ${k}${cab}`)
  for (const p of ps) {
    const pos = p.posiciones.slice(0, 8).map(f).join(' ')
    console.log(`  [${p.severidad.toUpperCase()}] ${p.codigo} (${p.regla}) ${p.mensaje}${pos ? `\n      en ${pos}${p.posiciones.length > 8 ? ` … (+${p.posiciones.length - 8})` : ''}` : ''}`)
  }
}

const cuenta = new Map<string, number>()
for (const p of problemas) cuenta.set(`${p.severidad} ${p.codigo}`, (cuenta.get(`${p.severidad} ${p.codigo}`) ?? 0) + 1)
console.log('\nPor código:')
for (const [k, n] of [...cuenta].sort()) console.log(`  ${k}: ${n}`)

const salidaJson = arg('--json')
if (salidaJson) {
  if (/\/server\//.test(path.resolve(salidaJson))) throw new Error('nunca escribir en server/')
  const casas = [...res.casas.values()].map(c => ({ id: c.id, nombre: c.datos?.name, categoria: c.categoria, area: c.area, areaPorPlanta: c.areaPorPlanta, plantas: c.plantas, puertas: c.puertas, caja: c.caja }))
  fs.writeFileSync(salidaJson, JSON.stringify({ mapa: MAPA, fecha: new Date().toISOString(), resumen: res.resumen, casas, problemas }, null, 1))
  console.log(`\nJSON: ${salidaJson}`)
}
const salidaMeta = arg('--proponer-meta')
if (salidaMeta) {
  if (/\/server\//.test(path.resolve(salidaMeta))) throw new Error('nunca escribir en server/')
  const meta = reglas.proponerMetadatos(ctx, 'medido por validar_casas.mts')
  meta.mapa = path.basename(MAPA)
  fs.writeFileSync(salidaMeta, JSON.stringify(meta, null, 1))
  console.log(`Metadatos propuestos: ${salidaMeta}`)
}
if (process.argv.includes('--estricto') && res.resumen.errores > 0) process.exit(1)
