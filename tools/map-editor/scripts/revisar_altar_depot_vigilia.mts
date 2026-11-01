// Ejecutar desde tools/map-editor/yatme: node --max-old-space-size=12000 --import tsx ../scripts/revisar_altar_depot_vigilia.mts
// Solo escribe un candidato y su informe en data/mobiliario-vigilia; no publica.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { revisar } from './validar_muebles.mts'
const AQUI = path.dirname(fileURLToPath(import.meta.url))
  const { createRequire } = await import('node:module')
  const requireYatme = createRequire(new URL('../yatme/package.json', import.meta.url))
  const { JSDOM } = requireYatme('jsdom'); (globalThis as any).DOMParser = new JSDOM('').window.DOMParser
  const protobuf = requireYatme('protobufjs')
  const { parseOtbm, serializeOtbm } = await import('../yatme/src/lib/otbm.ts')
  const { BrushRegistry } = await import('../yatme/src/lib/brushes/BrushRegistry.ts')
  const { parseBordersXml, parseGroundBrushesXml } = await import('../yatme/src/lib/brushes/BrushLoader.ts')
  const { parseWallBrushesXml } = await import('../yatme/src/lib/brushes/WallLoader.ts')
  const { parseCarpetBrushesXml } = await import('../yatme/src/lib/brushes/CarpetLoader.ts')
  const { parseDoodadBrushesXml } = await import('../yatme/src/lib/brushes/DoodadLoader.ts')
  const RAIZ = path.resolve(AQUI, '../../..'), MAT = path.join(RAIZ, 'tools/map-editor/yatme/data/materials')
  const leer = (p: string) => fs.readFileSync(p, 'utf8')
  const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
  const things = path.join(RAIZ, 'client/otclient/data/things/1525')
  const dec: any = protobuf.loadSync(path.join(RAIZ, 'tools/map-editor/yatme/appearances.proto')).lookupType('Appearances').decode(new Uint8Array(fs.readFileSync(path.join(things, fs.readdirSync(things).find(f => f.startsWith('appearances-'))!))))
  const objetos = new Map<number, any>(dec.object.map((o: any) => [o.id, o]))
  const tipo = new Map<number, string>(), nombre = new Map<number, string>(), cp = new Set<number>()
  for (const m of leer(path.join(RAIZ, 'server/xml/items.xml')).matchAll(/<item ([^>]*?)(\/>|>([\s\S]*?)<\/item>)/g)) {
    const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a = m[1].match(/toid="(\d+)"/), n = m[1].match(/name="([^"]*)"/)
    const ids = id ? [+id[1]] : de && a ? Array.from({ length: +a[1] - +de[1] + 1 }, (_, i) => +de[1] + i) : []
    const t = m[3]?.match(/key="type" value="([a-z]+)"/)?.[1], f = /key="floorchange"/.test(m[3] ?? '')
    for (const i of ids) { if (n) nombre.set(i, n[1]); if (t) tipo.set(i, t); if (f) cp.add(i) }
  }
  const borders = parseBordersXml(leer(path.join(MAT, 'borders/borders.xml'))), nextId = { value: 1 }
  const grounds = parseGroundBrushesXml(leer(path.join(MAT, 'brushs/grounds.xml')), borders, nextId)
  const walls = parseWallBrushesXml(leer(path.join(MAT, 'brushs/walls.xml')), nextId)
  const doodads: any[] = [], carpets: any[] = [], tables: any[] = []
  for (const f of ['doodads.xml', 'tiny_borders.xml', 'trees.xml']) { const xml = leer(path.join(MAT, 'brushs', f)); const cc = parseCarpetBrushesXml(xml, nextId); carpets.push(...cc.carpets); tables.push(...cc.tables); doodads.push(...parseDoodadBrushesXml(xml, nextId)) }
  const reg = new BrushRegistry(grounds, borders, walls, carpets, tables, doodads)

const { corregirTemploDepotMercado } = await import('./templo_depot_mercado.mts')
const { doTables } = await import('../yatme/src/lib/brushes/CarpetSystem.ts')
const calles = [[1427, 1396, 1498, 1399], [1491, 1336, 1494, 1395], [1495, 1396, 1499, 1421], [1427, 1422, 1510, 1424], [1511, 1420, 1514, 1452], [1427, 1446, 1510, 1448], [1440, 1367, 1441, 1445], [1442, 1381, 1490, 1382], [1466, 1400, 1467, 1445], [1427, 1352, 1490, 1354], [1395, 1402, 1397, 1476], [1397, 1351, 1399, 1366]], plazas = [[1500, 1404, 1526, 1421], [1515, 1426, 1537, 1452], [1479, 1338, 1490, 1351], [1386, 1351, 1410, 1356], [1444, 1384, 1454, 1393], [1470, 1449, 1482, 1457]]
const ruta = path.join(RAIZ, 'server/world/otmmo.otbm')
let map = parseOtbm(new Uint8Array(fs.readFileSync(ruta)))
const ctx = { reg, flags: (id: number) => objetos.get(id)?.flags ?? {}, tipo: (id: number) => tipo.get(id), nombre: (id: number) => nombre.get(id) ?? '', esCambioPiso: (id: number) => cp.has(id), calles, plazas }
const informe = corregirTemploDepotMercado(map, ctx)
// Reorientar las piezas de barra después de completar sus huecos.
for (const h of informe.cambios) {
 const t = map.tiles.get(h.pos.join(','))!
 const ids = doTables(t.x,t.y,t.z,map,reg)
 if (ids.length) { const at = t.items.findIndex(i => reg.isTableItem(i.id)); t.items = t.items.filter(i => !reg.isTableItem(i.id)); t.items.splice(at,0,...ids) }
 h.despues = t.items
}
const out = path.join(RAIZ, 'tools/map-editor/data/altar-depot-vigilia')
fs.mkdirSync(out,{recursive:true})
fs.writeFileSync(path.join(out,'informe.json'),JSON.stringify(informe,null,1))
console.log(informe.cuenta, 'casillas', informe.cambios.length)
// Conservar exactamente atributos y toda casilla ajena al plan. La fuente debe
// coincidir con los objetos de producción antes de aplicar el mismo parche.
// Conectividad: conservar el acceso a puertas, buzones, escaleras y estaciones.
const previo = new Map([...map.tiles].filter(([,t])=>t.x>=1366&&t.x<=1700&&t.y>=1300&&t.y<=1495))
for (const h of informe.cambios) previo.set(h.pos.join(','), { ...previo.get(h.pos.join(','))!, items:h.antes })
const puede = (tiles:any,x:number,y:number,z:number) => {
 const t=tiles.get(`${x},${y},${z}`); if(!t)return false
 if(t.items.some((i:any)=>tipo.get(i.id)==='door'))return true
 return t.items.some((i:any)=>ctx.flags(i.id).bank) && !t.items.some((i:any)=>ctx.flags(i.id).unpass || reg.isWallItem(i.id))
}
const bfs = (tiles:any,root:number[]) => {
 const cola=[root],vistos=new Set([root.join(',')])
 for(let k=0;k<cola.length;k++){const [x,y,z]=cola[k];for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){const p=[x+dx,y+dy,z],key=p.join(',');if(!vistos.has(key)&&previo.has(key)&&puede(tiles,...p as [number,number,number])){vistos.add(key);cola.push(p)}}}
 return vistos
}
let accesos=0
for(const root of [[1512,1391,7],[1575,1372,6]]) {
 const a=bfs(previo,root),b=bfs(map.tiles,root)
 const cerca=(v:Set<string>,t:any)=>[[0,0],[1,0],[-1,0],[0,1],[0,-1]].some(([dx,dy])=>v.has(`${t.x+dx},${t.y+dy},${t.z}`))
 for(const t of previo.values()) if(t.z===root[2]&&t.items.some((i:any)=>tipo.get(i.id)==='door'||cp.has(i.id)||i.actionId||i.id===3501)) {
  if(cerca(a,t)){accesos++;if(!cerca(b,t))throw new Error(`Acceso perdido ${t.x},${t.y},${t.z}`)}
 }
}
console.log('Accesos conservados:',accesos)
fs.writeFileSync(path.join(out,'accesos.json'),JSON.stringify({accesos}))
const tiles = [...previo.values()].map((t:any)=>[t.x,t.y,(map.tiles.get(`${t.x},${t.y},${t.z}`)!.items.map(i=>i.id)),t.z])
const usados = new Set<number>(tiles.flatMap(t=>t[2]))
const aps:Record<number,any>={}
for(const id of usados){const o=objetos.get(id);if(!o)continue;const si=o.frameGroup?.[0]?.spriteInfo??{},f=o.flags??{};aps[id]={spr:si.spriteId??[],pw:si.patternWidth??1,ph:si.patternHeight??1,pd:si.patternDepth??1,layers:si.layers??1,sx:f.shift?.x??0,sy:f.shift?.y??0,elev:f.height?.elevation??0,top:!!f.top,bottom:!!f.bottom,clip:!!f.clip,bank:!!f.bank}}
const mini={rect:[1366,1300,1700,1495],z:7,tiles,aps}
fs.writeFileSync(path.join(out,'vista.json'),JSON.stringify(mini))
const selected = new Map([...map.tiles].filter(([,t])=>t.x>=1366&&t.x<=1700&&t.y>=1300&&t.y<=1495))
const resultado = revisar({ ...ctx, tiles:selected, caja:[1366,1300,1700,1495], zs:[4,5,6,7] }, false)
fs.writeFileSync(path.join(out,'validacion-muebles.json'),JSON.stringify(resultado,null,1))
console.log('Validador:',resultado.hallazgos.length,JSON.stringify(resultado.hallazgos.slice(0,12)))
if (resultado.hallazgos.length) throw new Error('Revisar hallazgos antes de publicar')
for(const h of informe.cambios){const t=map.tiles.get(h.pos.join(','));if(t&&!t.items.length&&!t.houseId&&!t.flags&&!t.zones?.length)map.tiles.delete(h.pos.join(','))}
fs.writeFileSync(path.join(out,'otmmo.otbm'),await serializeOtbm(map))
map = null as any
;(globalThis as any).gc?.()
const fuente = parseOtbm(new Uint8Array(fs.readFileSync(path.join(RAIZ,'maps/vigilia/vigilia.otbm'))))
for (const h of informe.cambios) {
 const t = fuente.tiles.get(h.pos.join(','))
 if (!t || JSON.stringify(t.items)!==JSON.stringify(h.antes)) throw new Error('Fuente divergente en '+h.pos)
 t.items = structuredClone(h.despues)
}
for(const h of informe.cambios){const t=fuente.tiles.get(h.pos.join(','));if(t&&!t.items.length&&!t.houseId&&!t.flags&&!t.zones?.length)fuente.tiles.delete(h.pos.join(','))}
fs.writeFileSync(path.join(out,'vigilia.otbm'),await serializeOtbm(fuente))
for (const n of ['house','zones','monster','npc']) fs.copyFileSync(path.join(RAIZ,`server/world/otmmo-${n}.xml`),path.join(out,`otmmo-${n}.xml`))
