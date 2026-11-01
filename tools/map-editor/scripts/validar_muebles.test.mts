import assert from 'node:assert/strict'
import { revisar } from './validar_muebles.mts'

const ctx = (walls: boolean) => {
  const tiles = new Map<string, any>()
  for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) {
    const id = y === 0 ? (x === 0 || !walls ? 90000 : 90001) : 1
    tiles.set(`${x},${y},7`, { x, y, z: 7, items: [{ id }] })
  }
  return { tiles, reg: { isWallItem: (id: number) => id === 90001, borderItemIds: new Set() }, flags: (id: number) => id === 1 ? { bank: true } : { unpass: true }, tipo: (_id:number): string|undefined => undefined, nombre: () => '', esCambioPiso: () => false, caja: [0, 0, 0, 0] as [number, number, number, number] }
}
const barra = ctx(false)
assert.equal(revisar(barra, true).hallazgos.length, 0)
assert.equal(barra.tiles.get('0,0,7').items[0].id, 90000)
const pasillo = ctx(true)
assert.equal(revisar(pasillo, false).hallazgos.filter(h => h.codigo === 'paso_cortado').length, 1)
console.log('OK: conserva barras completas y detecta pasillos entre muros bloqueados')

const armario = ctx(false)
armario.tiles.get('0,0,7').items=[{id:2427}]
assert.equal(revisar(armario,false).hallazgos.filter(h=>h.codigo==='compuesto_incompleto').length,1)
armario.tiles.get('1,0,7').items=[{id:2428}]
assert.equal(revisar(armario,false).hallazgos.filter(h=>h.codigo==='compuesto_incompleto').length,0)
console.log('OK: detecta medio armario y acepta su composición completa')

for(const orden of [[2326,3499],[3499,2326]]) {
 const depot=ctx(false)
 depot.tipo=(id:number)=>id===3499?'depot':undefined
 depot.tiles.get('0,0,7').items=orden.map(id=>({id}))
 depot.tiles.get('-1,0,7').items=[{id:90001}]
 depot.tiles.get('0,-1,7').items=[{id:90001}]
 assert.equal(revisar(depot,true).hallazgos.filter(h=>h.codigo==='apilado').length,0)
 assert.deepEqual(depot.tiles.get('0,0,7').items.map((i:any)=>i.id),orden)
}
console.log('OK: conserva base y taquilla en ambos órdenes de apilado')
