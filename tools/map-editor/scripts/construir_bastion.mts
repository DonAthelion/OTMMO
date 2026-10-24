// EL BASTIÓN DEL CAMPANARIO HUNDIDO: plantilla de instancia de la región 4 (vault OT-MMO/mapas/costa-campanas/plano.md
// §6, dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío (lib_plantilla.mts).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_bastion.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/bastion.otbm      plantilla desde (0,0), ≤ 56 × 56, pisos z7-z10 (va a server/world/instancias
//                                             AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/bastion/plano.lua           puntos relativos (BastionPlano) para bastion/bastion.lua (generado)
//   tools/map-editor/data/instancias/bastion.json   plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, faroles, campana, palanca, cofre y portal los pone Lua.
//
// Recorrido (3 secciones, D2; 4 pisos, D22):
//   z7  La Puerta de Mar: llegada (hoguera 1) → Muelle de los botes (P1) → Patio de los Barriles (P2) → rastrillo →
//       J1 Brea en la Dársena 13 × 11 (4 carriles de 3, borde este y fila sur de agua) → Casa de botes (hoguera 2,
//       palanca → Bodega del Raque, opcional) → trampilla
//   z8  El Archivo Ahogado: Sala de los legajos (P3) → puente de piedra sobre el canal → Galería de los mapas (P4) → reja
//       → J2 el Archivero en la Sala de las Cartas 15 × 11 (rosa de los vientos: 4 franjas de rumbo) → Capilla de los
//       Ahogados (hoguera 3) → agujero sin vuelta
//   z9  La Torre Volcada: fuste de 5 × 35 (P5) → rellano de las gárgolas (P6) → J3 Capitán Neral en la Cámara de la
//       Campana 15 × 11 (campana tumbada al norte, 4 postes de farol, la brecha al sur)
//   z10 el foso de la resaca (9 × 5) bajo la brecha, con escala (Lua) de vuelta a la cámara
import fs from 'node:fs'
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/bastion.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/bastion/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/bastion.json')

const C = await plantilla({ nombre: 'Bastión del Campanario Hundido', lado: 56, semilla: 20261025, descripcion: '[INSTANCIA] El Bastion del Campanario Hundido (tools/map-editor/scripts/construir_bastion.mts)' })
const { T, elegir, azar } = C

// ── Plano ────────────────────────────────────────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 44, 34, 52], MUELLE: R = [20, 26, 33, 37], AGUA_MUELLE: R = [34, 26, 37, 37], PATIO: R = [4, 19, 16, 32]
const DARSENA: R = [6, 4, 18, 14], CASA: R = [20, 4, 30, 12], BODEGA: R = [32, 4, 40, 12]
const LEGAJOS: R = [16, 2, 38, 14], PUENTE: R = [39, 6, 45, 8], GALERIA: R = [46, 2, 53, 29], SALA: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const FUSTE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12], FOSO: R = [5, 14, 13, 18]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'stone floor'], [7, 'paso del muelle', [28, 38, 30, 43], 'wooden floor'], [7, 'muelle de los botes', MUELLE, 'wooden floor'],
  [7, 'paso del patio', [17, 30, 19, 32], 'wooden floor'], [7, 'patio de los barriles', PATIO, 'cobblestone'], [7, 'rastrillo', [6, 15, 8, 18], 'cobblestone'],
  [7, 'dársena', DARSENA, 'wooden floor'], [7, 'pasarela de la casa', [18, 8, 19, 8], 'wooden floor'], [7, 'casa de botes', CASA, 'wooden floor'],
  [7, 'puerta de la bodega', [31, 8, 31, 8], 'wooden floor'], [7, 'bodega del raque', BODEGA, 'wooden floor'],
  [8, 'sala de los legajos', LEGAJOS, 'dark tiled stone floor'], [8, 'puente del canal', PUENTE, 'stone floor'], [8, 'galería de los mapas', GALERIA, 'dark tiled stone floor'],
  [8, 'reja', [48, 30, 50, 31], 'stone floor'], [8, 'sala de las cartas', SALA, 'white marble floor'], [8, 'puerta de la capilla', [39, 36, 39, 38], 'stone floor'], [8, 'capilla de los ahogados', CAPILLA, 'stone floor'],
  [9, 'fuste de la torre', FUSTE, 'gray stone tiles'], [9, 'rellano de las gárgolas', RELLANO, 'gray stone tiles'], [9, 'paso de la cámara', [17, 8, 19, 10], 'gray stone tiles'],
  [9, 'cámara de la campana', CAMARA, 'stone floor'], [10, 'foso de la resaca', FOSO, 'cave'],
]
const P = {
  entrada: [29, 49, 7] as Pt, P1: [26, 31, 7] as Pt, P2: [10, 25, 7] as Pt, brea: [11, 7, 7] as Pt, hoguera1: [26, 46, 7] as Pt, hoguera2: [24, 6, 7] as Pt,
  palanca: [29, 11, 7] as Pt, puertaBodega: [31, 8, 7] as Pt, Op: [36, 8, 7] as Pt, cofre: [39, 5, 7] as Pt, teodoro: [39, 11, 7] as Pt,
  bajada7: [22, 11, 7] as Pt, llegada8: [22, 10, 8] as Pt, P3: [32, 6, 8] as Pt, P4: [49, 18, 8] as Pt, archivero: [47, 37, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  neral: [9, 7, 9] as Pt, campana: [8, 3, 9] as Pt, salida: [9, 10, 9] as Pt, vuelta: [11, 10, 9] as Pt, foso: [9, 16, 10] as Pt, escala: [9, 17, 10] as Pt,
}
const CAMPANA: Pt[] = [[8, 3, 9], [9, 3, 9], [8, 4, 9], [9, 4, 9]]                       // la campana tumbada (agua del hueco, no se pisa)
const FAROLES: Pt[] = [[5, 5, 9], [13, 5, 9], [5, 9, 9], [13, 9, 9]]                     // NO, NE, SO, SE: un poste en el centro de cada cuarto
const CUARTOS: R[] = [[2, 3, 8, 6], [10, 3, 16, 6], [2, 8, 8, 11], [10, 8, 16, 11]]       // 7 × 4 (la columna 9 y la fila 7 no son de nadie)
const BRECHA = 12                                                                         // la fila sur de la cámara: agua
const CARRILES = [[6, 8], [9, 11], [12, 14], [15, 17]]                                    // los 4 carriles de la Dársena (de norte a sur)
const RUMBOS: Record<string, R> = { Norte: [44, 32, 50, 34], Sur: [44, 40, 50, 42], Oeste: [40, 35, 43, 39], Este: [51, 35, 54, 39] }
const BARRERAS: Record<string, Pt[]> = {
  rastrillo: [[6, 17, 7], [7, 17, 7], [8, 17, 7]], casa: [[19, 8, 7]],
  archivo: [[48, 30, 8], [49, 30, 8], [50, 30, 8]], capilla: [[39, 36, 8], [39, 37, 8], [39, 38, 8]],
  camara: [[17, 8, 9], [17, 9, 9], [17, 10, 9]],
}
const ARENAS: Record<string, [R, number]> = { brea: [DARSENA, 7], archivero: [SALA, 8], neral: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Raquero del Bastion', [25, 30, 7]], ['Raquero del Bastion', [27, 30, 7]], ['Raquero de Garfio del Bastion', [26, 33, 7]]],
  P2: [['Raquero del Bastion', [9, 24, 7]], ['Raquero del Bastion', [11, 24, 7]], ['Farolero del Bastion', [10, 27, 7]]],
  Op: [['Raquero del Bastion', [35, 7, 7]], ['Raquero del Bastion', [37, 7, 7]], ['Raquero de Garfio del Bastion', [36, 10, 7]]],
  P3: [['Eco de la Guarnicion del Bastion', [31, 5, 8]], ['Eco de la Guarnicion del Bastion', [33, 5, 8]], ['Amortajado del Bastion', [32, 8, 8]]],
  P4: [['Amortajado del Bastion', [48, 17, 8]], ['Amortajado del Bastion', [50, 17, 8]], ['Eco de la Guarnicion del Bastion', [49, 20, 8]]],
  P5: [['Contramaestre del Bastion', [35, 25, 9]], ['Raquero de Garfio del Bastion', [34, 27, 9]], ['Farolero del Bastion', [36, 27, 9]]],
  P6: [['Gargola del Bastion', [23, 3, 9]], ['Gargola del Bastion', [25, 3, 9]], ['Raquero del Bastion', [24, 6, 9]]],
}
const ADDS = { brea: [[16, 5, 7], [16, 12, 7]] as Pt[], archivero: [[42, 33, 8], [53, 41, 8]] as Pt[], neral: [[4, 4, 9], [14, 4, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// agua que no se pisa: la dársena (columna este y fila sur, menos el carril 1 que da al rastrillo), el muelle, el canal,
// el hueco de la campana y la brecha; ventanas de la torre volcada (huecos de agua a los lados del fuste)
C.agua(7, AGUA_MUELLE, 'sea')
for (let y = DARSENA[1]; y <= DARSENA[3]; y++) if (y !== 8) C.agua(7, [18, y, 18, y], 'sea', false)
C.agua(7, [9, 14, 17, 14], 'sea', false)
C.agua(8, [39, 2, 45, 5], 'sea'); C.agua(8, [39, 9, 45, 14], 'sea')
for (const p of CAMPANA) C.agua(9, [p[0], p[1], p[0], p[1]], 'sea', false)
C.agua(9, [CAMARA[0], BRECHA, CAMARA[2], BRECHA], 'sea', false)
for (let y = FUSTE[1] + 3; y <= FUSTE[3] - 4; y += 7) for (const x of [FUSTE[0], FUSTE[2]]) if (azar() < 0.8) C.agua(9, [x, y, x, y + 1], 'sea', false)
// muros: toda casilla vacía pegada a la plantilla (8 vecinos)
const BROCHA_MURO: Record<number, string> = { 7: 'stone wall', 8: 'stone wall', 9: 'stone wall', 10: 'stone wall' }
for (const z of [7, 8, 9, 10]) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, BROCHA_MURO[z], x, y, x, y) }
}
const quiero = new Set(C.pisable)
C.cerrarSuelos({ 7: 'stone floor', 8: 'stone floor', 9: 'stone floor', 10: 'cave' })
// la orilla que el pincel pone sobre lo pisable (agua de la dársena, del canal, de la brecha) no se pisa y estrecharía los
// carriles: fuera de las casillas que el plano quiere pisables (como el estanque de la Abadía)
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
// cambios de piso: trampilla (485) de la casa de botes al archivo (1954 sube de vuelta), agujero (385) de la capilla a la torre
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
C.sueloId(...P.escala, 386, 'escala')                                                    // la escala del foso: Lua la sube a la cámara
// puerta de la bodega (cerrada; la abre la palanca)
C.poner(...P.puertaBodega, 1631); C.pisable.delete(`${P.puertaBodega.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.palanca, P.puertaBodega, P.cofre, P.teodoro, P.salida, P.vuelta, P.foso, P.escala, ...FAROLES]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.brea, 2); C.reservar(P.archivero, 3); C.reservar(P.neral, 3)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: el bote volcado con cajas de raque (set-piece, hito de la llegada), redes y barriles; postes de farol en el patio
C.deco(31, 46, 7, 5455, 'set-piece'); C.deco(32, 46, 7, 5456, 'set-piece'); C.deco(31, 47, 7, 5457, 'set-piece'); C.deco(32, 47, 7, 5458, 'set-piece')
C.HITOS.push(['entrada', [31, 46, 7], 'el bote volcado'])
C.deco(30, 51, 7, 2523); C.deco(25, 51, 7, 2521); C.deco(33, 50, 7, 2745)
C.salpicar(7, MUELLE, 0.05, [2523, 2521, 2745, 4973, 5441], 'muelle')
C.salpicar(7, PATIO, 0.05, [2523, 2521, 2520, 2742], 'patio', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
C.decoFuera(7, 3, 7, 2523); C.decoFuera(13, 3, 7, 2521)   // la rampa de los barriles (sobre el muro norte de la Dársena)
C.HITOS.push(['casa de botes', [24, 9, 7], 'redes de la casa de botes']); C.deco(24, 9, 7, 2745)
C.salpicar(7, CASA, 0.06, [2523, 2745, 5441, 2742], 'casa', (x, y) => y !== 8 && Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2)
C.salpicar(7, BODEGA, 0.08, [2523, 2521, 2520, 25356], 'bodega')
// z8: estanterías y legajos (hito de la llegada), canal, galería de los mapas, rosa de los vientos (sol de nueve rayos)
C.HITOS.push(['archivo', [20, 7, 8], 'estanterías de legajos'])
for (const x of [18, 20, 26, 28, 36]) for (const y of [3, 13]) C.deco(x, y, 8, elegir([2525, 3687, 3686]), 'estanterias')
C.salpicar(8, LEGAJOS, 0.05, [2140, 1855, 6475, 4579], 'legajos')
C.salpicar(8, GALERIA, 0.05, [2525, 3687, 6475, 4579], 'galeria', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
C.deco(47, 36, 8, 5679, 'set-piece')   // el sol de nueve rayos: una concha dorada en el centro de la rosa (la pinta Lua con efectos)
C.salpicar(8, CAPILLA, 0.08, [2516, 2518, 17415, 3115], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: algas, conchas y escombros en el fuste (cada ≤ 20 casillas, D18); gárgolas caídas en el rellano; postes de farol
C.HITOS.push(['torre volcada', [35, 36, 9], 'escombros del fuste'])
for (let y = FUSTE[1] + 2; y <= FUSTE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([1855, 1857, 6475]), 'escombros')
C.deco(36, 36, 9, 1857, 'escombros')
C.salpicar(9, FUSTE, 0.05, [5679, 5680, 17881, 4579], 'fuste')
C.salpicar(9, RELLANO, 0.05, [1855, 6475, 5681], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
for (const p of FAROLES) { C.reservado.delete(p.join(',')); C.poner(...p, 2107); C.pisable.delete(p.join(',')); C.suma('postes') }
C.poner(...P.campana, 30324)
C.salpicar(10, FOSO, 0.08, [5679, 17881, 5420], 'foso')
// antorchas de muro (D19): las de la llegada arden; las demás se encienden al limpiar cada tramo (Lua: inst:encender)
const tea = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  for (const d of [0, 1, -1, 2, -2]) { const [a, b] = C.muro.has(`${x},${y + d},${z}`) && (C.pisable.has(`${x},${y + d + 1},${z}`) || C.pisable.has(`${x + 1},${y + d},${z}`)) ? [x, y + d] : [x + d, y]
    if (C.muro.has(`${a},${b},${z}`) && (C.pisable.has(`${a},${b + 1},${z}`) || C.pisable.has(`${a + 1},${b},${z}`)) && !T(a, b, z)!.items.some((i: any) => [2928, 2929, 2930, 2931].includes(i.id))) { C.antorcha(a, b, z, encendida, grupo); return } }
  throw new Error(`sin muro para la antorcha cerca de (${x},${y},${z})`)
}
tea(26, 43, 7, true); tea(32, 43, 7, true)
for (const [x, y] of [[22, 25], [30, 25], [3, 22], [3, 29], [10, 3], [16, 3]]) tea(x, y, 7, false, 's1')
for (const [x, y, z] of [[22, 3, 7], [28, 3, 7], [19, 1, 8], [27, 1, 8], [35, 1, 8], [45, 18, 8], [45, 26, 8]]) tea(x, y, z, false, 's2')
for (const [x, y, z] of [[44, 31, 8], [53, 31, 8], [30, 31, 8], [36, 31, 8], [32, 14, 9], [32, 22, 9], [32, 30, 9], [32, 38, 9]]) tea(x, y, z, false, 's3')
for (const [x, y] of [[21, 1], [30, 1], [38, 1], [4, 1], [14, 1]]) tea(x, y, 9, false, 's4')
C.fin()

// ── Comprobaciones ──────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['casa de botes', [24, 8, 7]], ['archivo', P.llegada8], ['torre volcada', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.brea, [24, 8, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.archivero, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.neral, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Brea: P.brea, Archivero: P.archivero, Neral: P.neral },
  PUERTAS: [1631], cerradas: [P.puertaBodega],
  enlacesLua: [[P.escala, P.vuelta], [[9, 11, 9], P.foso]],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'palanca', 'puertaBodega', 'cofre', 'teodoro', 'campana', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.brea, P.llegada8, P.archivero, P.llegada9, P.neral, P.Op],
  secciones: [[P.llegada8, [P.archivero, P.llegada9]], [P.llegada9, [P.neral, P.salida]]],
  limites: { trans: [1200, 3200], pasos: [200, 500] },
})
// D tiempos: casilla más lejana de un cuarto ≤ 8 (Neral, fase 1: 1 s + 8 × 0,4 = 4,2 s < 5 s); franja de rumbo ≤ 7 (Archivero)
let peorCuarto = 0
for (let y = CAMARA[1]; y < BRECHA; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) for (const q of CUARTOS) peorCuarto = Math.max(peorCuarto, Math.max(0, q[0] - x, x - q[2], q[1] - y, y - q[3]))
r.informe.push(`Neral: cuarto más lejano desde una casilla útil: ${peorCuarto} casillas`)
if (peorCuarto > 8) r.fallos.push(`Neral: un cuarto queda a ${peorCuarto} (> 8)`)
for (const p of FAROLES) if (!CUARTOS.some(q => p[0] >= q[0] && p[0] <= q[2] && p[1] >= q[1] && p[1] <= q[3])) r.fallos.push(`farol ${p} fuera de su cuarto`)
for (const [n, f] of Object.entries(RUMBOS)) { let u = 0; for (let y = f[1]; y <= f[3]; y++) for (let x = f[0]; x <= f[2]; x++) if (r.transitable(x, y, 8, true)) u++; r.informe.push(`Archivero: franja ${n} ${u} casillas útiles`); if (u < 12) r.fallos.push(`franja ${n}: ${u}`) }
for (const [a, b] of CARRILES) for (let x = a; x <= b; x++) for (let y = DARSENA[1]; y <= 13; y++) if (!r.transitable(x, y, 7, true) && !(x === P.brea[0] && y === P.brea[1])) r.fallos.push(`carril ${a}-${b}: (${x},${y}) no se pisa`)
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: C.LADO, pisos: [7, 10], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  faroles: FAROLES.map(pt), campana: CAMPANA.map(pt), cuartos: CUARTOS.map(q => ({ x0: q[0], y0: q[1], x1: q[2], y1: q[3], z: 9 })), brecha: BRECHA,
  camara: { x0: CAMARA[0], y0: CAMARA[1], x1: CAMARA[2], y1: CAMARA[3], z: 9 }, carriles: CARRILES, darsena: { x0: DARSENA[0], y0: DARSENA[1], x1: DARSENA[2], y1: 13, z: 7 },
  rumbos: mapa(RUMBOS, (f: R) => ({ x0: f[0], y0: f[1], x1: f[2], y1: f[3], z: 8 })), sala: { x0: SALA[0], y0: SALA[1], x1: SALA[2], y1: SALA[3], z: 8 },
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'BastionPlano', generador: 'tools/map-editor/scripts/construir_bastion.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
