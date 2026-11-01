import assert from 'node:assert/strict'
import { corregirTemploDepotMercado } from './templo_depot_mercado.mts'
const tiles=new Map<string,any>()
const poner=(x:number,y:number,z:number,...ids:number[])=>tiles.set(`${x},${y},${z}`,{x,y,z,items:ids.map(id=>({id,...(id===3499?{depotId:1}:{})}))})
for(const [x,id]of [[1511,2342],[1512,2343],[1513,2343]])poner(x,1382,7,1,id)
for(const x of [1528,1530,1532,1534])poner(x,1410,7,1,3499)
for(const [x,y]of [[1517,1432],[1524,1432],[1531,1432],[1517,1442],[1524,1442],[1531,1442]]) {
 for(let dx=0;dx<3;dx++)poner(x+dx,y,7,1,dx?2318:2317)
 for(let dx=0;dx<=4;dx++)for(let dy=-1;dy<=2;dy++)poner(x+dx,y+dy,6,5159)
 for(const a of [x,x+2])poner(a,y+2,7,1,5186)
 poner(x,y-1,7,1,116)
}
const map={tiles},ctx={nombre:(id:number)=>id===5159?'marquee':''}
const r=corregirTemploDepotMercado(map,ctx)
assert.deepEqual(r.cuenta,{piezas_altar:3,bases_depot:4,casillas_toldo_retiradas:120,postes_retirados:12})
assert.equal(tiles.get('1513,1382,7').items.at(-1).id,3518)
assert.equal(tiles.get('1528,1410,7').items[1].id,2326)
assert.equal(tiles.get('1528,1410,7').items[2].depotId,1)
assert.ok(tiles.get('1517,1431,7').items.some((i:any)=>i.id===116))
assert.equal(corregirTemploDepotMercado(map,ctx).cambios.length,0)
console.log('OK: altar completo, taquillas apoyadas y mercado sin toldos; operación idempotente')
