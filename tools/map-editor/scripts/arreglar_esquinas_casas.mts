// ARREGLO PROPUESTO (sin aplicar): «cuadros que no van ahí» de las casas construidas por script (rehacer_vigilia.mts
// pintaba el suelo del interior en todo el rectángulo, muros incluidos). En las esquinas NE y SO la pared es un poste
// y deja ver el suelo de su casilla: asoma un cuadro de tarima fuera de la casa (en las plantas altas, flotando sobre
// la calle). Lo detecta validar_casas.mts (código suelo_en_esquina, Reglas 8 y 14 de vault OT-MMO/mapas/reglas-casas.md).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/arreglar_esquinas_casas.mts --salida CARPETA [--mapa RUTA.otbm]
//
// Lee el mapa (por defecto maps/vigilia/vigilia.otbm, la fuente del editor) y escribe la COPIA arreglada en CARPETA
// (con su -house.xml, -zones.xml, -monster.xml y -npc.xml copiados tal cual). Nunca escribe sobre el mapa de entrada
// ni en server/. Arreglo: en la planta de la casa que pisa el terreno, el suelo de la esquina pasa a ser el de fuera
// (hierba, roca…), sin recalcular bordes (el pincel pondría hierba sobre las tarimas vecinas). En las plantas altas
// (y en los pisos «en el aire» de un bloque) se quita el suelo y queda solo el poste de la pared, como en Tibia: en el
// mapa real (Thais, Carlin, Venore, Ab'Dendriel, Liberty Bay, Port Hope) las esquinas NE y SO de las plantas altas
// no llevan suelo en 104 de 148 casos (validar_otbm.py avisa «casilla sin suelo»: es lo esperado ahí).
// Además (Regla 6): las ventanas que dan contra un muro o una valla pasan a ser la pared de al lado (misma pieza).
// Después vuelve a validar.
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
import { cargarContexto, reglas, RAIZ } from './casas_node.mts'

const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
const protobuf = requireYatme('protobufjs')
const { serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
if (!SALIDA) { console.error('falta --salida CARPETA (este script nunca reescribe el mapa de entrada)'); process.exit(2) }
if (SALIDA.includes(`${path.sep}server${path.sep}`) || path.resolve(SALIDA) === path.dirname(MAPA)) { console.error('--salida no puede ser server/ ni la carpeta del mapa de entrada'); process.exit(2) }

const leer = (p: string) => fs.readFileSync(p, 'utf8')
const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipoApp = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipoApp.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
const appearances = { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any
const flags = (id: number) => objetos.get(id)?.flags ?? {}
const MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml')))
const nextId = { value: 1 }
const reg = new BrushRegistry(parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId), borders, parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId))

const { map, ctx } = cargarContexto(MAPA)
const antes = reglas.validarCasas(ctx)
const esquinas = antes.problemas.filter(p => p.codigo === 'suelo_en_esquina')
const mut = new MapMutator(map, appearances)
mut.brushRegistry = reg
mut.beginBatch('Esquinas de casas')
const T = (x: number, y: number, z: number) => map.tiles.get(`${x},${y},${z}`)
const esSuelo = (id: number) => !!flags(id).bank && !reg.borderItemIds.has(id)
const cambios: string[] = []
for (const p of esquinas) {
  const casa = antes.casas.get(p.casa!)!
  const zBase = casa.plantas[0]
  for (const q of p.posiciones) {
    const t = T(q.x, q.y, q.z)!
    const resto = t.items.filter(i => !flags(i.id).bank)
    if (q.z !== zBase) {
      mut.setTileItems(q.x, q.y, q.z, resto)
      cambios.push(`casa ${p.casa} ${q.x},${q.y},${q.z}: planta alta, sin suelo (queda el poste)`)
      continue
    }
    {
      // suelo de fuera: el de una vecina N/S/E/O sin pared ni casa (la más repetida)
      const fuera = [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => T(q.x + dx, q.y + dy, q.z))
        .filter(n => n && n.houseId == null && !n.items.some(i => reg.isWallItem(i.id)))
        .map(n => n!.items.find(i => esSuelo(i.id))?.id).filter((id): id is number => !!id)
      if (!fuera.length) {
        mut.setTileItems(q.x, q.y, q.z, resto)
        cambios.push(`casa ${p.casa} ${q.x},${q.y},${q.z}: en el aire (piso de un bloque), sin suelo (queda el poste)`)
        continue
      }
      const id = fuera.sort((a, b) => fuera.filter(v => v === b).length - fuera.filter(v => v === a).length)[0]
      mut.setTileItems(q.x, q.y, q.z, [{ id }, ...resto])
      cambios.push(`casa ${p.casa} ${q.x},${q.y},${q.z}: suelo → ${id} (${reg.getBrushForItem(id)?.name ?? '?'})`)
    }
  }
}
// Ventanas contra un muro: la pieza de pared de la vecina en la misma línea (mismo pincel y alineación)
for (const p of antes.problemas.filter(q => q.codigo === 'ventana_mal_puesta')) for (const q of p.posiciones) {
  const t = T(q.x, q.y, q.z)!
  const iv = t.items.findIndex(i => ctx.objetos.esVentana(i.id))
  const brocha = ctx.objetos.brochaPared(t.items[iv].id)
  const fuera = [[1, 0], [-1, 0], [0, 1], [0, -1]].find(([dx, dy]) => T(q.x + dx, q.y + dy, q.z)?.houseId === p.casa)!
  const linea = [[fuera[1], fuera[0]], [-fuera[1], -fuera[0]]]   // a lo largo del muro
  const pieza = linea.map(([dx, dy]) => T(q.x + dx, q.y + dy, q.z)?.items.find(i => ctx.objetos.esPared(i.id) && !ctx.objetos.esVentana(i.id) && ctx.objetos.tipo(i.id) !== 'door' && ctx.objetos.brochaPared(i.id) === brocha)).find(Boolean)
  if (!pieza) { cambios.push(`casa ${p.casa} ventana ${q.x},${q.y},${q.z}: sin pieza de pared al lado, se deja`); continue }
  const vieja = t.items[iv].id
  const items = t.items.map((i, k) => (k === iv ? { id: pieza.id } : i))
  mut.setTileItems(q.x, q.y, q.z, items)
  cambios.push(`casa ${p.casa} ventana ${q.x},${q.y},${q.z}: ${vieja} → pared ${pieza.id} (${brocha})`)
}
mut.commitBatch()

const despues = reglas.validarCasas(ctx)
const n = (r: typeof antes, c: string) => r.problemas.filter(p => p.codigo === c).reduce((a, p) => a + p.posiciones.length, 0)
console.log(cambios.join('\n'))
console.log(`\nesquinas: ${n(antes, 'suelo_en_esquina')} → ${n(despues, 'suelo_en_esquina')} · ventanas: ${n(antes, 'ventana_mal_puesta')} → ${n(despues, 'ventana_mal_puesta')} · errores ${antes.resumen.errores} → ${despues.resumen.errores} · avisos ${antes.resumen.avisos} → ${despues.resumen.avisos}`)
const nuevos = despues.problemas.filter(p => !antes.problemas.some(a => a.codigo === p.codigo && a.casa === p.casa))
if (nuevos.length) console.log('problemas NUEVOS tras el arreglo:\n  ' + nuevos.map(p => `${p.codigo} ${p.mensaje}`).join('\n  '))

fs.mkdirSync(SALIDA, { recursive: true })
const base = path.basename(MAPA, '.otbm')
fs.writeFileSync(path.join(SALIDA, path.basename(MAPA)), await serializeOtbm(map))
for (const suf of ['house', 'zones', 'monster', 'npc']) {
  const f = path.join(path.dirname(MAPA), `${base}-${suf}.xml`)
  if (fs.existsSync(f)) fs.copyFileSync(f, path.join(SALIDA, path.basename(f)))
}
console.log(`candidato: ${path.join(SALIDA, path.basename(MAPA))} (el original no se ha tocado)`)
