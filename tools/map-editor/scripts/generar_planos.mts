// Planos de las dungeons instanciadas para el cliente (vault OT-MMO/dungeons/fortaleza-v2.md §6, D31): un .otmm por
// plantilla, pintado desde (0,0). Al entrar en una copia, el cliente (modules/game_plano) lo carga movido al origen del
// hueco que le dice el servidor (opcode 123, server/scripts/dungeon.lua): minimapa y mapa M sin niebla dentro de la copia.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/generar_planos.mts [--solo fortaleza]
//
// Lee server/world/instancias/<nombre>.otbm (todas las plantillas que existan; las «prueba*» de la prueba técnica no) y
// escribe client/otclient/data/planos/<nombre>.otmm. Una plantilla cabe en un hueco de 64 × 64, que es justo un bloque
// del minimapa (MMBLOCK_SIZE = 64): un bloque por piso, en (0,0,z). No hace falta saber las filas de cada dungeon: el
// cliente cambia la x/y de cada bloque por el origen del hueco. Hay que regenerarlo (y publicar el cliente) cuando cambia
// una plantilla. Color, paso y velocidad: igual que generar_minimapa.mts (Minimap::updateTile del cliente).
import fs from 'node:fs'
import path from 'node:path'
import zlib from 'node:zlib'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const protobuf = createRequire(new URL('../yatme/package.json', import.meta.url))('protobufjs')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const ENTRADA = path.join(RAIZ, 'server/world/instancias')
const SALIDA = path.join(RAIZ, 'client/otclient/data/planos')
const SOLO = arg('--solo')

const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipo = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipo.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const flags = new Map<number, any>(dec.object.map((o: any) => [o.id, o.flags ?? {}]))

const B = 64 // MMBLOCK_SIZE
const SEEN = 1, NOT_PATHABLE = 2, NOT_WALKABLE = 4

fs.mkdirSync(SALIDA, { recursive: true })
const plantillas = fs.readdirSync(ENTRADA).filter(f => f.endsWith('.otbm') && !f.startsWith('prueba') && (!SOLO || f === `${SOLO}.otbm`))
if (!plantillas.length) { console.error(`sin plantillas en ${ENTRADA}`); process.exit(1) }
for (const f of plantillas.sort()) {
  const nombre = f.replace(/\.otbm$/, '')
  const map = parseOtbm(new Uint8Array(fs.readFileSync(path.join(ENTRADA, f))))
  const bloques = new Map<number, Uint8Array>() // z → 64*64*3 bytes (flags, color, speed)
  let n = 0
  for (const t of map.tiles.values()) {
    if (!t.items.length) continue
    if (t.x >= B || t.y >= B) throw new Error(`${f}: casilla (${t.x},${t.y},${t.z}) fuera del hueco de ${B} × ${B}`)
    const fl0 = t.items.map(i => flags.get(i.id) ?? {})
    const capa = (x: any) => x.bank ? 0 : x.clip ? 1 : x.bottom ? 2 : x.top ? 3 : -1
    let color = 255, mejor = -1
    for (const x of fl0) {
      const c = capa(x), col = x.automap?.color ?? 0
      if (c >= 0 && col && c >= mejor) { color = col; mejor = c }
    }
    let fl = SEEN
    if (!fl0[0].bank || fl0.some(x => x.unpass)) fl |= NOT_WALKABLE
    if (fl0.some(x => x.avoid)) fl |= NOT_PATHABLE
    const speed = Math.min(255, Math.ceil((fl0[0].bank?.waypoints ?? 100) / 10))
    let b = bloques.get(t.z)
    if (!b) { b = new Uint8Array(B * B * 3); for (let i = 0; i < B * B; i++) { b[i * 3 + 1] = 255; b[i * 3 + 2] = 10 } bloques.set(t.z, b) }
    const i = (t.y * B + t.x) * 3
    b[i] = fl; b[i + 1] = color; b[i + 2] = speed
    n++
  }
  // cabecera OTMM 1: firma, inicio de los datos, versión, flags, descripción
  const desc = Buffer.from(`OT-MMO plano ${nombre}`)
  const cab = Buffer.alloc(12 + 2 + desc.length)
  cab.writeUInt32LE(0x4D4d544F, 0); cab.writeUInt16LE(cab.length, 4); cab.writeUInt16LE(1, 6); cab.writeUInt32LE(0, 8)
  cab.writeUInt16LE(desc.length, 12); desc.copy(cab, 14)
  const partes: Buffer[] = [cab]
  for (const [z, b] of [...bloques].sort((a, c) => a[0] - c[0])) {
    const comp = zlib.deflateSync(b, { level: 9 })
    const h = Buffer.alloc(7); h.writeUInt16LE(0, 0); h.writeUInt16LE(0, 2); h.writeUInt8(z, 4); h.writeUInt16LE(comp.length, 5)
    partes.push(h, comp)
  }
  const fin = Buffer.alloc(5); fin.writeUInt16LE(65535, 0); fin.writeUInt16LE(65535, 2); fin.writeUInt8(255, 4)
  partes.push(fin)
  const out = path.join(SALIDA, `${nombre}.otmm`)
  fs.writeFileSync(out, Buffer.concat(partes))
  console.log(`${out}: ${n} casillas, pisos ${[...bloques.keys()].sort((a, c) => a - c).join(',')}, ${fs.statSync(out).size} bytes`)
}
