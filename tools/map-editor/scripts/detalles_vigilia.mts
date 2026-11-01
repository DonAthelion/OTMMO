import fs from 'node:fs'
const reglas = JSON.parse(fs.readFileSync(new URL('../kit/reglas-compuestos.json', import.meta.url), 'utf8'))

export function repararDetalles(map: any, c: any) {
  const local = [...map.tiles.values()].filter((t:any)=>t.x>=1366&&t.x<=1700&&t.y>=1300&&t.y<=1495)
  const antes = new Map(local.map((t:any)=>[`${t.x},${t.y},${t.z}`,JSON.stringify(t.items)]))
  const T=(x:number,y:number,z:number)=>map.tiles.get(`${x},${y},${z}`)
  const cuenta:Record<string,number>={}, add=(k:string)=>cuenta[k]=(cuenta[k]??0)+1
  const pared=(x:number,y:number,z:number)=>T(x,y,z)?.items.some((i:any)=>c.reg.isWallItem(i.id))
  const admite=(t:any,origen:any)=>t&&t.houseId===origen.houseId&&t.items.some((i:any)=>c.flags(i.id).bank)&&t.items.every((i:any)=>c.flags(i.id).bank||c.reg.borderItemIds.has(i.id))
  // El generador elegía 2427 como objeto individual. Es media composición.
  // Elegir una composición completa respaldada por el muro N u O.
  for(const t of local) for(const i of [...t.items]) if(i.id===2427 && !T(t.x+1,t.y,t.z)?.items.some((j:any)=>j.id===2428)) {
    const opciones=[
      {p:[[t.x-1,t.y,2427],[t.x,t.y,2428]],muro:pared(t.x-1,t.y-1,t.z)&&pared(t.x,t.y-1,t.z)},
      {p:[[t.x,t.y,2427],[t.x+1,t.y,2428]],muro:pared(t.x,t.y-1,t.z)&&pared(t.x+1,t.y-1,t.z)},
      {p:[[t.x,t.y-1,2429],[t.x,t.y,2430]],muro:pared(t.x-1,t.y-1,t.z)&&pared(t.x-1,t.y,t.z)},
      {p:[[t.x,t.y,2429],[t.x,t.y+1,2430]],muro:pared(t.x-1,t.y,t.z)&&pared(t.x-1,t.y+1,t.z)},
    ]
    const vale=(o:any)=>o.p.every(([x,y]:number[])=>x===t.x&&y===t.y||admite(T(x,y,t.z),t))
    // Mantener el contenedor original de la casa de Popo, para conservar su contenido.
    const o=t.houseId===26 ? opciones.find(o=>o.p.some(([x,y,id])=>x===t.x&&y===t.y&&id===i.id)&&vale(o)) : opciones.find(o=>o.muro&&vale(o))
    if(!o) {
      // Cuarto público estrecho: una cajonera entera cabe donde dos piezas no.
      if(!t.houseId && (pared(t.x,t.y-1,t.z)||pared(t.x-1,t.y,t.z))) {
        i.id=pared(t.x,t.y-1,t.z)?2433:2434;add('muebles_enteros_sustituidos');continue
      }
      throw new Error(`No cabe armario completo ${t.x},${t.y},${t.z}`)
    }
    for(const [x,y,id] of o.p){const v=T(x,y,t.z);if(v===t)i.id=id;else v.items.push({id})}
    add('armarios_completados')
  }
  // Alcantarillas: retirar la textura de socavón, conservar rejilla y atributos.
  for(const [x,y] of [[1490,1386],[1479,1432],[1513,1430]]) {
    const suelos:number[]=[]
    for(let dy=-2;dy<=2;dy++)for(let dx=-2;dx<=2;dx++)for(const i of T(x+dx,y+dy,7)?.items??[])
      if(c.flags(i.id).bank&&c.nombre(i.id)!=='brown pavement'&&/cobble|gray stone tiles|stone tile/.test(c.reg.getBrushForItem(i.id)?.name??''))suelos.push(i.id)
    const suelo=suelos.sort((a,b)=>suelos.filter(i=>i===b).length-suelos.filter(i=>i===a).length)[0]??429
    for(let dy=-1;dy<=1;dy++)for(let dx=-1;dx<=1;dx++) {
      const t=T(x+dx,y+dy,7);if(!t||t.houseId||t.items.some((i:any)=>c.reg.isWallItem(i.id)))continue
      if(!t.items.some((i:any)=>c.nombre(i.id)==='brown pavement'||(i.id>=4531&&i.id<=4538)||(i.id>=7605&&i.id<=7616)))continue
      t.items=t.items.filter((i:any)=>!((i.id>=4531&&i.id<=4538)||(i.id>=7605&&i.id<=7616)))
      for(const i of t.items)if(c.flags(i.id).bank)i.id=suelo
      add('pavimentos_rejilla')
    }
  }
  // Continuación de los postes al suelo. El tramo de z6 se proyecta (-1,-1);
  // su pie de z7 va en (x-1,y), justo un tramo más abajo en pantalla.
  for(const [x,y,poste] of [[1517,1432,5186],[1524,1432,5202],[1531,1432,5227],[1517,1442,5186],[1524,1442,5202],[1531,1442,5227]]) {
    for(const a of [x,x+2]) {
      const t=T(a,y+2,7)
      if(!t||t.houseId||t.items.some((i:any)=>c.reg.isWallItem(i.id)||c.tipo(i.id)==='door'||i.actionId))throw new Error('Apoyo de toldo ocupado')
      if(!t.items.some((i:any)=>i.id===poste)){t.items.push({id:poste});add('apoyos_toldos')}
    }
  }
  // Todos los muebles compuestos conocidos, incluyendo interiores de casas.
  const faltan:any[]=[]
  for(const t of local)for(const i of t.items){
    const opciones=reglas.flatMap((r:any)=>r.tiles.filter((p:any)=>p.ids.includes(i.id)).map((p:any)=>({r,p})))
    if(opciones.length&&!opciones.some(({r,p}:any)=>r.tiles.every((q:any)=>q.ids.every((id:number)=>T(t.x-p.dx+q.dx,t.y-p.dy+q.dy,t.z)?.items.some((j:any)=>j.id===id)))))faltan.push([t.x,t.y,t.z,i.id])
  }
  if(faltan.length)throw new Error('Muebles incompletos: '+JSON.stringify(faltan))
  const cambios=local.filter((t:any)=>JSON.stringify(t.items)!==antes.get(`${t.x},${t.y},${t.z}`)).map((t:any)=>({pos:[t.x,t.y,t.z],antes:JSON.parse(antes.get(`${t.x},${t.y},${t.z}`)!),despues:t.items}))
  return {cuenta,cambios}
}
