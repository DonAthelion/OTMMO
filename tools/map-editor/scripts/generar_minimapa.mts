// Minimapa completo del mundo para el cliente (formato OTMM de OTClient, src/client/minimap.cpp): el mapa del juego
// (tecla M) y el minimapa muestran toda la isla desde el primer día, no solo lo que el jugador ya vio.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/generar_minimapa.mts [--mapa server/world/otmmo.otbm] [--salida RUTA.otmm]
//
// Escribe client/otclient/data/mapa-mundo.otmm (game_minimap lo carga encima del minimapa guardado del jugador).
// Hay que regenerarlo y recompilar el cliente cada vez que se publica un mapa nuevo.
// Color, paso y velocidad por casilla, como Minimap::updateTile del cliente: el color es el del objeto de más arriba
// con color de automapa (sin contar objetos sueltos), «no se pisa» si algún objeto tiene unpass, «no se pasa con
// ir con clic» si alguno tiene avoid, y la velocidad sale del suelo (bank.waypoints).
import fs from 'node:fs'
import path from 'node:path'
import zlib from 'node:zlib'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'

const protobuf = createRequire(new URL('../yatme/package.json', import.meta.url))('protobufjs')
const { parseOtbm } = await import('../yatme/src/lib/otbm.ts')

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..')
const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'server/world/otmmo.otbm'))
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'client/otclient/data/mapa-mundo.otmm'))   // --salida: probar sin tocar el cliente

const things = path.join(RAIZ, 'client/otclient/data/things/1525')
const tipo = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances')
const dec: any = tipo.decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
const flags = new Map<number, any>(dec.object.map((o: any) => [o.id, o.flags ?? {}]))

const B = 64 // MMBLOCK_SIZE
const SEEN = 1, NOT_PATHABLE = 2, NOT_WALKABLE = 4
const bloques = new Map<string, Uint8Array>() // "bx,by,z" → 64*64*3 bytes (flags, color, speed)

const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
for (const t of map.tiles.values()) {
  if (!t.items.length) continue
  const f = t.items.map(i => flags.get(i.id) ?? {})
  // orden del cliente: suelo, bordes (clip), abajo (bottom), arriba (top); los objetos sueltos no pintan
  const capa = (x: any) => x.bank ? 0 : x.clip ? 1 : x.bottom ? 2 : x.top ? 3 : -1
  let color = 255, mejor = -1
  for (const x of f) {
    const c = capa(x), col = x.automap?.color ?? 0
    if (c >= 0 && col && c >= mejor) { color = col; mejor = c }
  }
  let fl = SEEN
  if (!f[0].bank || f.some(x => x.unpass)) fl |= NOT_WALKABLE
  if (f.some(x => x.avoid)) fl |= NOT_PATHABLE
  const speed = Math.min(255, Math.ceil((f[0].bank?.waypoints ?? 100) / 10))
  const bx = t.x - t.x % B, by = t.y - t.y % B, k = `${bx},${by},${t.z}`
  let b = bloques.get(k)
  if (!b) { b = new Uint8Array(B * B * 3); for (let i = 0; i < B * B; i++) { b[i * 3 + 1] = 255; b[i * 3 + 2] = 10 } bloques.set(k, b) }
  const i = ((t.y % B) * B + (t.x % B)) * 3
  b[i] = fl; b[i + 1] = color; b[i + 2] = speed
}

// cabecera OTMM 1: firma, inicio de los datos, versión, flags, descripción
const desc = Buffer.from('OT-MMO mapa del mundo')
const cab = Buffer.alloc(12 + 2 + desc.length)
cab.writeUInt32LE(0x4D4d544F, 0); cab.writeUInt16LE(cab.length, 4); cab.writeUInt16LE(1, 6); cab.writeUInt32LE(0, 8)
cab.writeUInt16LE(desc.length, 12); desc.copy(cab, 14)
const partes: Buffer[] = [cab]
for (const [k, b] of [...bloques].sort()) {
  const [x, y, z] = k.split(',').map(Number)
  const comp = zlib.deflateSync(b, { level: 9 })
  const h = Buffer.alloc(7); h.writeUInt16LE(x, 0); h.writeUInt16LE(y, 2); h.writeUInt8(z, 4); h.writeUInt16LE(comp.length, 5)
  partes.push(h, comp)
}
const fin = Buffer.alloc(5); fin.writeUInt16LE(65535, 0); fin.writeUInt16LE(65535, 2); fin.writeUInt8(255, 4)
partes.push(fin)
fs.writeFileSync(SALIDA, Buffer.concat(partes))
console.log(`${SALIDA}: ${bloques.size} bloques de ${B}x${B}, ${fs.statSync(SALIDA).size} bytes (desde ${MAPA})`)
