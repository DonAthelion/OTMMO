// Prefabs explícitos: altar con remates, taquillas apoyadas y mercado abierto.
export function corregirTemploDepotMercado(map:any,c:any) {
  const local=[...map.tiles.values()].filter((t:any)=>t.x>=1366&&t.x<=1700&&t.y>=1300&&t.y<=1495)
  const antes=new Map(local.map((t:any)=>[`${t.x},${t.y},${t.z}`,JSON.stringify(t.items)]))
  const T=(x:number,y:number,z:number)=>map.tiles.get(`${x},${y},${z}`)
  const cuenta:Record<string,number>={},add=(k:string)=>cuenta[k]=(cuenta[k]??0)+1
  // La antigua «stone altar» era una barra de piedra. Usar el altar nativo,
  // con extremo izquierdo, centro y extremo derecho distintos.
  for(const [x,id] of [[1511,3517],[1512,3524],[1513,3518]]) {
    const t=T(x,1382,7)
    if(!t)throw new Error('Falta la tarima del altar')
    const viejos=[2342,2343,2344,2345,3515,3516,3517,3518,3523,3524]
    if(t.items.some((i:any)=>viejos.includes(i.id)&&i.id!==id)||!t.items.some((i:any)=>i.id===id)) {
      t.items=t.items.filter((i:any)=>!viejos.includes(i.id));t.items.push({id});add('piezas_altar')
    }
  }
  // Las cajas conservan posición y depotId: añadir solo la base que el corrector
  // eliminó al confundir mesa+taquilla con un apilado accidental.
  for(const t of local)if(t.z>=7&&t.z<=8&&t.x>=1527&&t.x<=1541&&t.y>=1402&&t.y<=1424&&t.items.some((i:any)=>[3497,3498,3499,3500].includes(i.id))) {
    const id=[1528,1532,1536].includes(t.x)?2326:[1530,1534,1538].includes(t.x)?2327:0
    if(!id)throw new Error(`Taquilla fuera de su módulo ${t.x},${t.y}`)
    if(!t.items.some((i:any)=>i.id===id)) {
      const at=t.items.findIndex((i:any)=>[3497,3498,3499,3500].includes(i.id))
      t.items.splice(at,0,{id});add('bases_depot')
    }
    const locker=t.items.find((i:any)=>[3497,3498,3499,3500].includes(i.id))
    if(locker.depotId!==1)throw new Error('Cambió el depósito de Vigilia')
  }
  // Solo los seis toldos de los puestos: conservar mostradores y mercancías.
  for(const [x,y] of [[1517,1432],[1524,1432],[1531,1432],[1517,1442],[1524,1442],[1531,1442]]) {
    for(let dy=-1;dy<=2;dy++)for(let dx=0;dx<=4;dx++) {
      const t=T(x+dx,y+dy,6);if(!t)continue
      const n=t.items.length;t.items=t.items.filter((i:any)=>!/marquee/.test(c.nombre(i.id)))
      if(t.items.length!==n)add('casillas_toldo_retiradas')
    }
    for(const a of [x,x+2]) {
      const t=T(a,y+2,7);if(!t)continue
      const n=t.items.length;t.items=t.items.filter((i:any)=>![5186,5202,5227].includes(i.id))
      if(t.items.length!==n)add('postes_retirados')
    }
    for(const a of [x,x+1,x+2])if(!T(a,y,7)?.items.some((i:any)=>[2317,2318].includes(i.id)))throw new Error('Falta mostrador de tienda')
  }
  const cambios=local.filter((t:any)=>JSON.stringify(t.items)!==antes.get(`${t.x},${t.y},${t.z}`)).map((t:any)=>({pos:[t.x,t.y,t.z],antes:JSON.parse(antes.get(`${t.x},${t.y},${t.z}`)!),despues:t.items}))
  return {cuenta,cambios}
}
