import assert from 'node:assert/strict'
import { elegirFrente, orientarCiudad, frenteAccesible } from './orientacion_vigilia.mts'

const tiles=new Map<string,any>()
const poner=(x:number,y:number,id:number,houseId?:number)=>tiles.set(`${x},${y},7`,{x,y,z:7,houseId,items:[{id}]})
for(let y=1398;y<=1406;y++)for(let x=1408;x<=1420;x++)poner(x,y,y===1398?2:1)
poner(1414,1399,2109);poner(1417,1399,3501)
tiles.get('1410,1405,7').items.push({id:100,uniqueId:65000})
for(let y=1410;y<=1416;y++)for(let x=1430;x<=1436;x++)poner(x,y,x===1430||x===1436||y===1410||y===1416?2:1,x>1430&&x<1436&&y>1410&&y<1416?1:undefined)
for(let x=1431;x<=1435;x++)poner(x,1409,2)
for(let y=1411;y<=1415;y++)poner(1429,y,2)
poner(1433,1410,3,1);poner(1430,1413,3,1)
const ctx={flags:(id:number)=>id===1?{bank:true}:id===2929||id===2931?{hang:true,light:{brightness:6}}:{unpass:true},tipo:(id:number)=>id===3?'door':undefined,esCambioPiso:()=>false,nombre:()=>'',reg:{isWallItem:(id:number)=>id===2,borderItemIds:new Set(),getBrushForItem:()=>({name:'cobblestone'})},calles:[],plazas:[]}
const map={tiles}
assert.equal(elegirFrente(map,ctx,tiles.get('1414,1399,7'),['N','E','S','O']),'S')
assert.equal(frenteAccesible(map,ctx,1414,1399,7,'N'),false)
const r=orientarCiudad(map,ctx)
assert.equal(tiles.get('1414,1399,7').items[0].id,8664)
const buzon=tiles.get('1417,1399,7').items[0]
assert.equal(buzon.id,23399)
assert.equal(buzon.uniqueId,65001)
assert.ok(r.cuenta.luces_pared>=2)
assert.equal(r.cuenta.plantas_iluminadas,1)
assert.equal(orientarCiudad(map,ctx).cambios.length,0)
console.log('OK: frentes hacia la calle, buzón fijo sin colisión de UID, luz de pared e idempotencia')
