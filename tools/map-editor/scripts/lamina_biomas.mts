// Lámina de comparación de la paleta de biomas (paleta_biomas.mts): un recorte de 40×40 de cada bioma, pintado con
// las mismas funciones que el mapa, en un .otbm de prueba. Para revisar que se distinguen a simple vista.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/lamina_biomas.mts SALIDA.otbm
//   después: volcar_region.mts + render_region.py de cada recorte (lo hace el propio script si se pasa --png SALIDA.png)
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { reg, gb, objetos, RAIZ, AQUI } from './lib_plantilla.mts'
import { suelo, deco, BIOMAS_PALETA, AGUA_PALETA, OBJETOS_PALETA } from './paleta_biomas.mts'

const { createEmptyMap, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')
const salida = path.resolve(process.argv[2])
const png = process.argv.includes('--png') ? path.resolve(process.argv[process.argv.indexOf('--png') + 1]) : null
for (const id of OBJETOS_PALETA) if (!objetos.has(id)) throw new Error(`objeto ${id} no existe`)
let semilla = 7
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const map = createEmptyMap()
map.version = 2; map.width = 2048; map.height = 2048; map.majorItems = 4; map.minorItems = 4
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch('lamina')
const LADO = 40, PASO = 44, COLS = 4, X0 = 1000, Y0 = 1000
const origen = (i: number) => [X0 + (i % COLS) * PASO, Y0 + Math.floor(i / COLS) * PASO]
const tocadas: any[] = [], suelos = new Map<string, string>()
BIOMAS_PALETA.forEach((b, i) => {
  const [ox, oy] = origen(i)
  for (let y = oy; y < oy + LADO; y++) for (let x = ox; x < ox + LADO; x++) {
    const borde = Math.min(x - ox, y - oy, ox + LADO - 1 - x, oy + LADO - 1 - y)
    const s = suelo(b, x, y, { agua: 99, pozos: borde > 2, libre: true })
    mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(s)) }]); tocadas.push({ x, y, z: 7 }); suelos.set(`${x},${y}`, s)
  }
})
mut.borderizeSelection(tocadas)
BIOMAS_PALETA.forEach((b, i) => {
  const [ox, oy] = origen(i)
  for (let y = oy; y < oy + LADO; y++) for (let x = ox; x < ox + LADO; x++) {
    const s = suelos.get(`${x},${y}`)!
    if (AGUA_PALETA.has(s) && b !== 'cienaga') continue
    const id = deco(b, x, y, { agua: 99, pozos: true, libre: true }, Math.random(), s)
    if (id) mut.addItem(x, y, 7, { id })
  }
})
fs.writeFileSync(salida, await serializeOtbm(map))
console.log(`lámina: ${salida} (${BIOMAS_PALETA.length} biomas)`)
if (png) {
  const filas = Math.ceil(BIOMAS_PALETA.length / COLS)
  const js = salida.replace(/\.otbm$/, '.json')
  fs.writeFileSync(js, execFileSync('npx', ['tsx', path.join(AQUI, 'volcar_region.mts'), salida, String(X0), String(Y0), String(X0 + COLS * PASO), String(Y0 + filas * PASO)], { maxBuffer: 1 << 30 }))
  execFileSync('python3', ['-I', path.join(AQUI, 'render_region.py'), js, png, '--escala', '0.375'])
  // rótulos
  const etiquetas = JSON.stringify(BIOMAS_PALETA.map((b, i) => [b, (origen(i)[0] - X0) * 12, (origen(i)[1] - Y0) * 12]))
  execFileSync('python3', ['-I', '-c', `
import json,sys
from PIL import Image, ImageDraw, ImageFont
im=Image.open(sys.argv[1]); d=ImageDraw.Draw(im); f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22)
for b,x,y in json.loads(sys.argv[2]):
    d.rectangle([x+4,y+4,x+16+len(b)*14,y+34],fill=(0,0,0)); d.text((x+10,y+6),b,fill=(255,255,255),font=f)
im.save(sys.argv[1])`, png, etiquetas])
  console.log(`png: ${png}`)
}
