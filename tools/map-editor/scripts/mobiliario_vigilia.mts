import { doTables } from '../yatme/src/lib/brushes/CarpetSystem.ts'
// Reparación conservadora: composiciones completas, flores sobre verde y luz en pares.
// No cambia casas, NPC, suelo, puertas ni atributos de objetos.
export function pulirMobiliario(map: any, c: any) {
  const box = [1366, 1300, 1700, 1495]
  const local = [...map.tiles.values()].filter((t: any) => t.x >= box[0] && t.x <= box[2] && t.y >= box[1] && t.y <= box[3])
  const T = (x: number, y: number, z = 7) => map.tiles.get(`${x},${y},${z}`)
  const nombre = c.nombre, flags = c.flags, reg = c.reg
  const cambios: any[] = [], cuenta: Record<string, number> = {}
  const antes = new Map(local.map((t: any) => [`${t.x},${t.y},${t.z}`, JSON.stringify(t.items)]))
  const add = (n: string) => cuenta[n] = (cuenta[n] ?? 0) + 1
  const protegido = (t: any) => !t || !!t.houseId || t.items.some((i: any) => i.actionId || i.uniqueId)
  const bloquea = (id: number) => flags(id).unpass || flags(id).unsight || reg.isWallItem(id) || c.tipo(id) === 'door' || c.esCambioPiso(id)
  const libre = (t: any) => !protegido(t) && t.items.some((i: any) => flags(i.id).bank) && !t.items.some((i: any) => bloquea(i.id))
  const verde = (t: any) => t && /^(grass|forest floor)/.test(reg.getBrushForItem(t.items.find((i: any) => flags(i.id).bank)?.id)?.name ?? '')
  const fuera = (t: any) => t && t.z === 7 && !T(t.x, t.y, 6) && !t.houseId
  const seguro = (t: any) => libre(t) && ![-1, 0, 1].some(dx => [-1, 0, 1].some(dy => T(t.x + dx, t.y + dy, t.z)?.items.some((i: any) => c.tipo(i.id) === 'door' || c.esCambioPiso(i.id))))

  // Recuperar huecos interiores, sin unir mesas separadas: la pieza al otro lado
  // NO puede ser un comienzo de composición (west/north). No rellenar accesos.
  for (const t of local) for (const i of [...t.items]) {
    if (protegido(t)) continue
    const b = reg.getTableBrushForItem(i.id)
    if (!b || !/counter|altar|bookcase|table/.test(b.name)) continue
    for (const [dx, dy, inicio, medio] of [[1, 0, 3, 4], [0, 1, 0, 5]]) {
      if (![...b.tableItems[inicio].items, ...b.tableItems[medio].items].some((j: any) => j.id === i.id)) continue
      if (reg.getTableBrushForItem(T(t.x + dx, t.y + dy, t.z)?.items.find((j: any) => reg.getTableBrushForItem(j.id)?.id === b.id)?.id)?.id === b.id) continue
      const hueco: any[] = []
      for (let n = 1; n <= 4; n++) {
        const v = T(t.x + dx * n, t.y + dy * n, t.z)
        const extremo = v?.items.find((j: any) => reg.getTableBrushForItem(j.id)?.id === b.id)
        if (extremo) {
          if (!hueco.length || ![...b.tableItems[medio].items, ...b.tableItems[dx ? 2 : 1].items].some((j: any) => j.id === extremo.id)) break
          const id = b.tableItems[medio].items[0]?.id
          if (id) for (const h of hueco) { h.items.push({ id }); add('piezas_restauradas') }
          break
        }
        if (!seguro(v) || v.houseId || v.items.some((j: any) => !flags(j.id).bank && !reg.borderItemIds.has(j.id))) break
        hueco.push(v)
      }
    }
  }

  // Completar asientos enfrentados de mesas públicas cuando el hueco está libre.
  for (const t of local) if (!protegido(t) && t.items.some((i: any) => reg.isTableItem(i.id) || /table|counter/.test(nombre(i.id)))) {
    for (const [dx,dy,id,opuesto] of [[0,-1,2360,2358],[0,1,2358,2360],[-1,0,2359,2361],[1,0,2361,2359]]) {
      const a=T(t.x+dx,t.y+dy,t.z),b=T(t.x-dx,t.y-dy,t.z)
      if (a?.items.some((i:any)=>i.id===id) && seguro(b) && b.items.every((i:any)=>reg.borderItemIds.has(i.id) || flags(i.id).bank)) {
        b.items.push({id:opuesto});add('asientos_completados')
      }
    }
  }
  // Comprobar bancos de dos piezas; conservar todos los existentes salvo los que
  // se recolocan explícitamente, en pares, en la Plaza del Faro.
  const pares = [[2370, 2371, 1, 0], [2372, 2373, 0, 1]]
  for (const t of local) if (!protegido(t)) for (const [a, b, dx, dy] of pares) {
    for (const [id, otro, sx, sy] of [[a, b, dx, dy], [b, a, -dx, -dy]]) if (t.items.some((i: any) => i.id === id)) {
      const v = T(t.x + sx, t.y + sy, t.z)
      if (!v?.items.some((i: any) => i.id === otro) && seguro(v)) { v.items.push({ id: otro }); add('medias_bancas_restauradas') }
    }
  }
  // Flores y macetas de exterior: mover solo a hierba, nunca a otra calle.
  const flor = (id: number) => [3654, 3655, 3656, 3657, 2981, 30620, 30621].includes(id) || /flower/.test(nombre(id))
  for (const t of local) if (fuera(t) && !protegido(t) && !verde(t)) {
    for (const i of [...t.items]) if (flor(i.id)) {
      t.items.splice(t.items.indexOf(i), 1); add('flores_fuera_de_calle')
      let destino: any
      for (let r = 1; r <= 12 && !destino; r++) for (let dy = -r; dy <= r && !destino; dy++) for (let dx = -r; dx <= r && !destino; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue
        const v = T(t.x + dx, t.y + dy, 7)
        if (fuera(v) && verde(v) && seguro(v) && !v.items.some((j: any) => flor(j.id))) destino = v
      }
      if (destino) { destino.items.push(i); add('flores_en_verde') }
    }
  }

  // Plaza central: cuatro bancos completos, reflejados alrededor de la fuente.
  const central = (t: any) => t.z === 7 && t.x >= 1500 && t.x <= 1526 && t.y >= 1404 && t.y <= 1421
  for (const t of local) if (central(t) && !protegido(t)) t.items = t.items.filter((i: any) => ![2370, 2371, 2372, 2373].includes(i.id))
  for (const x of [1506, 1520]) for (const y of [1407, 1418]) {
    const a = T(x, y), b = T(x + 1, y)
    if (!seguro(a) || !seguro(b)) throw new Error(`Banco simétrico sin sitio ${x},${y}`)
    a.items.push({ id: 2370 }); b.items.push({ id: 2371 }); add('bancos_plaza')
  }

  // Farolas: pares transversales a cada calle, con cadencia fija. En callejones
  // estrechos se ponen en las dos orillas exteriores; si un lado no cabe, no se
  // instala solo el otro. Plazas: puntos reflejados respecto a ambos ejes.
  const rects = c.calles as number[][], plazas = c.plazas as number[][]
  const zona = (t: any, r: number[], m = 0) => t.z === 7 && t.x >= r[0] - m && t.x <= r[2] + m && t.y >= r[1] - m && t.y <= r[3] + m
  const cubierto = (t: any) => rects.some(r => zona(t, r, 1)) || plazas.some(r => zona(t, r))
  for (const t of local) if (fuera(t) && cubierto(t) && !protegido(t)) t.items = t.items.filter((i: any) => i.id !== 2109)
  const nuevos: number[][] = []
  const farolaAdmisible = (x: number, y: number) => {
    const t = T(x,y), id = t?.items.find((i: any) => flags(i.id).bank)?.id
    const suelo = reg.getBrushForItem(id)?.name
    return [[1,0],[-1,0],[0,1],[0,-1]].some(([dx,dy]) => {
      const v = T(x+dx,y+dy)
      return v?.items.some((i: any) => reg.isWallItem(i.id)) || (v && reg.getBrushForItem(v.items.find((i:any)=>flags(i.id).bank)?.id)?.name !== suelo)
    })
  }
  const pareja = (ps: number[][]) => {
    if (!ps.every(([x, y]) => fuera(T(x, y)) && seguro(T(x, y)) && farolaAdmisible(x, y))) return
    if (ps.some(([x, y]) => nuevos.some(([a, b]) => Math.max(Math.abs(a - x), Math.abs(b - y)) < 4))) return
    for (const [x, y] of ps) { T(x, y)!.items.push({ id: 2109 }); nuevos.push([x, y]); add('farolas_en_pares') }
  }
  for (const r of plazas) {
    const [x0, y0, x1, y1] = r
    for (let x = x0 + 2; x <= Math.floor((x0 + x1) / 2); x += 8) {
      const xs = [...new Set([x, x0 + x1 - x])]
      pareja(xs.flatMap(a => [[a, y0], [a, y1]]))
    }
    if (y1 - y0 >= 10) pareja([[x0, y0 + 4], [x1, y0 + 4], [x0, y1 - 4], [x1, y1 - 4]])
  }
  for (const r of rects) {
    const [x0, y0, x1, y1] = r, h = x1 - x0 >= y1 - y0
    const a = h ? x0 : y0, b = h ? x1 : y1
    const margin = h ? (y1 - y0 < 2 ? 1 : 0) : (x1 - x0 < 2 ? 1 : 0)
    const n = Math.max(1, Math.floor((b - a - 4) / 10)), step = (b - a - 4) / n
    for (let j = 0; j <= n; j++) {
      const v = Math.round(a + 2 + j * step)
      const ps = h ? [[v, y0 - margin], [v, y1 + margin]] : [[x0 - margin, v], [x1 + margin, v]]
      if (ps.some(([x, y]) => plazas.some(p => zona({ x, y, z: 7 }, p, 1)))) continue
      pareja(ps)
    }
  }

  // Alinear los remates y tramos tras restaurar una composición.
  for (const t of local) if (!protegido(t) && JSON.stringify(t.items) !== antes.get(`${t.x},${t.y},${t.z}`)) {
    const ids = doTables(t.x, t.y, t.z, map, reg)
    if (ids.length) {
      const at = t.items.findIndex((i: any) => reg.isTableItem(i.id))
      t.items = t.items.filter((i: any) => !reg.isTableItem(i.id))
      t.items.splice(at, 0, ...ids)
    }
  }
  // Verificación de las composiciones: ningún banco medio y ninguna flor en pavimento.
  for (const t of local) {
    if (fuera(t) && !protegido(t) && !verde(t) && t.items.some((i: any) => flor(i.id))) throw new Error('Flor en calle')
    if (t.houseId === 26 && JSON.stringify(t.items) !== antes.get(`${t.x},${t.y},${t.z}`)) throw new Error('Casa 26 modificada')
    const previo = antes.get(`${t.x},${t.y},${t.z}`)
    if (JSON.stringify(t.items) !== previo) cambios.push({ pos: [t.x, t.y, t.z], antes: JSON.parse(previo!), despues: t.items })
  }
  return { cuenta, cambios, farolas: nuevos }
}
