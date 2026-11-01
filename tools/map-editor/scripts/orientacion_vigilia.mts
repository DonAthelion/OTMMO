export const FAROLAS: Record<string,number> = { N:8660, E:8662, S:8664, O:8666 }
export const BUZONES: Record<string,number> = { S:23399, E:23400 }
export const VECTORES: Record<string,number[]> = { N:[0,-1], E:[1,0], S:[0,1], O:[-1,0] }

export function frenteAccesible(map:any,c:any,x:number,y:number,z:number,d:string) {
  const [dx,dy]=VECTORES[d],t=map.tiles.get(`${x+dx},${y+dy},${z}`)
  return !!t&&!t.houseId&&t.items.some((i:any)=>c.flags(i.id).bank)&&!t.items.some((i:any)=>c.flags(i.id).unpass||c.reg.isWallItem(i.id)||c.tipo(i.id)==='door'||c.esCambioPiso(i.id))
}

export function elegirFrente(map:any,c:any,t:any,opciones:string[]) {
  const T=(x:number,y:number)=>map.tiles.get(`${x},${y},${t.z}`)
  const valores=opciones.filter(d=>frenteAccesible(map,c,t.x,t.y,t.z,d)).map(d=>{
    const [dx,dy]=VECTORES[d];let puntos=0
    const atras=T(t.x-dx,t.y-dy)
    if(atras?.items.some((i:any)=>c.reg.isWallItem(i.id)))puntos+=20
    for(let r=1;r<=3;r++)for(let k=-1;k<=1;k++) {
      const v=T(t.x+dx*r+dy*k,t.y+dy*r+dx*k)
      if(!v||v.houseId||v.items.some((i:any)=>c.flags(i.id).unpass||c.reg.isWallItem(i.id)))continue
      const suelo=v.items.find((i:any)=>c.flags(i.id).bank)
      if(suelo)puntos+=(/cobble|tiles|stone|pavement|wooden floor|dirt/.test(c.reg.getBrushForItem(suelo.id)?.name??'')?8:1)/r
    }
    if(t.z===7)for(const a of [...(c.calles??[]),...(c.plazas??[])]) {
      if(t.x<a[0]-1||t.x>a[2]+1||t.y<a[1]-1||t.y>a[3]+1)continue
      const vx=(a[0]+a[2])/2-t.x,vy=(a[1]+a[3])/2-t.y
      if(Math.abs(vx)+Math.abs(vy)>0)puntos+=15*(dx*vx+dy*vy)/(Math.abs(vx)+Math.abs(vy))
    }
    return {d,puntos}
  }).sort((a,b)=>b.puntos-a.puntos)
  if(!valores.length)throw new Error(`Sin frente público ${t.x},${t.y},${t.z}`)
  return valores[0].d
}

export function orientarCiudad(map:any,c:any) {
  const local=[...map.tiles.values()].filter((t:any)=>t.x>=1366&&t.x<=1700&&t.y>=1300&&t.y<=1495)
  const antes=new Map(local.map((t:any)=>[`${t.x},${t.y},${t.z}`,JSON.stringify(t.items)]))
  const T=(x:number,y:number,z:number)=>map.tiles.get(`${x},${y},${z}`)
  const cuenta:Record<string,number>={},add=(k:string,n=1)=>cuenta[k]=(cuenta[k]??0)+n
  const idsFarola=[2108,2109,...Object.values(FAROLAS)],idsBuzon=[3501,3508,...Object.values(BUZONES)]
  const usados=new Set<number>()
  for(const t of map.tiles.values())for(const i of t.items)if(i.uniqueId)usados.add(i.uniqueId)
  let uid=65000
  for(const t of local)for(const i of t.items) {
    if(idsFarola.includes(i.id)) {const id=FAROLAS[elegirFrente(map,c,t,Object.keys(FAROLAS))];if(id!==i.id){i.id=id;add('farolas_orientadas')}}
    if(idsBuzon.includes(i.id)) {const id=BUZONES[elegirFrente(map,c,t,Object.keys(BUZONES))];if(id!==i.id){i.id=id;add('buzones_orientados')}
      if(!i.uniqueId){while(usados.has(uid))uid++;if(uid>65535)throw new Error('Sin UID para buzón fijo');i.uniqueId=uid;usados.add(uid++)}}
  }
  // El césped y sus bordes permanecían bajo el perímetro del templo.
  for(const t of local)if(t.z===7&&t.x>=1500&&t.x<=1524&&t.y>=1380&&t.y<=1400) {
    const hierba=(i:any)=>/grass|moss/.test(c.nombre(i.id))
    if(t.items.some(hierba)) {
      for(const i of t.items)if(c.flags(i.id).bank&&hierba(i))i.id=409
      t.items=t.items.filter((i:any)=>!hierba(i))
      if(!t.items.some((i:any)=>c.flags(i.id).bank))t.items.unshift({id:409})
      add('cesped_templo_retirado')
    }
  }
  // Iluminación por planta: contar solo luces que miran al interior de esa casa.
  const casas=new Map<string,any[]>()
  for(const t of local)if(t.houseId){const k=`${t.houseId},${t.z}`;casas.set(k,[...(casas.get(k)??[]),t])}
  const pared=(t:any)=>t?.items.some((i:any)=>c.reg.isWallItem(i.id))
  const apto=(x:number,y:number,z:number,id:number,casa:number)=>{
    const t=T(x,y,z),h=id===2929
    if(!pared(t)||t.items.some((i:any)=>c.flags(i.id).hang||i.actionId||i.uniqueId||c.tipo(i.id)==='door'||/window/.test(c.nombre(i.id))))return false
    const dentro=T(x+(h?0:1),y+(h?1:0),z)
    if(dentro?.houseId!==casa||dentro.items.some((i:any)=>c.flags(i.id).unpass))return false
    return h?pared(T(x-1,y,z))&&pared(T(x+1,y,z))&&!pared(T(x,y+1,z)):pared(T(x,y-1,z))&&pared(T(x,y+1,z))&&!pared(T(x+1,y,z))
  }
  let plantas=0
  for(const [key,ts] of casas) {
    const [casa,z]=key.split(',').map(Number),interior=ts.filter(t=>!t.items.some((i:any)=>c.reg.isWallItem(i.id)||c.tipo(i.id)==='door'))
    if(!interior.length)continue
    const xs=interior.map(t=>t.x),ys=interior.map(t=>t.y),x0=Math.min(...xs),x1=Math.max(...xs),y0=Math.min(...ys),y1=Math.max(...ys)
    const luces=()=>local.filter(t=>t.z===z&&t.items.some((i:any)=>(i.id===2929&&T(t.x,t.y+1,z)?.houseId===casa)||(i.id===2931&&T(t.x+1,t.y,z)?.houseId===casa))).length
    const minimo=Math.max(2,2*Math.ceil(ts.length/64));let n=luces()
    for(let x=x0;x<=Math.floor((x0+x1)/2)&&n<minimo;x++) {
      const b=x0+x1-x,ps=[...new Set([x,b])].map(a=>[a,y0-1,2929])
      if(ps.every(([a,b,id])=>apto(a,b,z,id,casa))){for(const [a,b,id]of ps)T(a,b,z).items.push({id});n+=ps.length;add('luces_pared',ps.length)}
    }
    for(let y=y0;y<=Math.floor((y0+y1)/2)&&n<minimo;y++) {
      const b=y0+y1-y,ps=[...new Set([y,b])].map(a=>[x0-1,a,2931])
      if(ps.every(([a,b,id])=>apto(a,b,z,id,casa))){for(const [a,b,id]of ps)T(a,b,z).items.push({id});n+=ps.length;add('luces_pared',ps.length)}
    }
    // En plantas pequeñas, la puerta y el armario pueden impedir el par del
    // perímetro. Priorizar entonces dos luces a ambos lados de la puerta.
    for(const puerta of ts.filter(t=>t.items.some((i:any)=>c.tipo(i.id)==='door')))if(n<minimo){
      const opciones=[[[puerta.x-1,puerta.y,2929],[puerta.x+1,puerta.y,2929]],[[puerta.x,puerta.y-1,2931],[puerta.x,puerta.y+1,2931]]]
      for(const ps of opciones)if(n<minimo&&ps.every(([a,b,id])=>apto(a,b,z,id,casa))){for(const [a,b,id]of ps)T(a,b,z).items.push({id});n+=ps.length;add('luces_pared',ps.length)}
    }
    // Si una ventana impide el reflejo, elegir los huecos más centrados que
    // quedan libres, sin alterar ventanas ni muebles para forzar la simetría.
    const huecos=[] as number[][]
    for(let x=x0;x<=x1;x++)if(apto(x,y0-1,z,2929,casa))huecos.push([x,y0-1,2929,Math.abs(x-(x0+x1)/2)])
    for(let y=y0;y<=y1;y++)if(apto(x0-1,y,z,2931,casa))huecos.push([x0-1,y,2931,Math.abs(y-(y0+y1)/2)])
    for(const [a,b,id]of huecos.sort((a,b)=>a[3]-b[3]))if(n<minimo&&apto(a,b,z,id,casa)){T(a,b,z).items.push({id});n++;add('luces_pared')}
    if(n===0)throw new Error(`Casa sin iluminación ${key}`)
    plantas++
  }
  cuenta.plantas_iluminadas=plantas
  const cambios=local.filter((t:any)=>JSON.stringify(t.items)!==antes.get(`${t.x},${t.y},${t.z}`)).map((t:any)=>({pos:[t.x,t.y,t.z],antes:JSON.parse(antes.get(`${t.x},${t.y},${t.z}`)!),despues:t.items}))
  return {cuenta,cambios}
}
