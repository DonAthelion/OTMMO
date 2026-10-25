// LA FUNDICIÓN DEL SOL ROTO: plantilla de instancia de la región 5 (vault OT-MMO/mapas/cicatriz/plano.md §7,
// dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío (lib_plantilla.mts). Modelo:
// construir_bastion.mts.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_fundicion.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/fundicion.otbm     plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9 (va a server/world/instancias
//                                             AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/fundicion/plano.lua         puntos relativos (FundicionPlano) para fundicion/fundicion.lua (generado)
//   tools/map-editor/data/instancias/fundicion.json   plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, yunques, cautivos, pilas, pilares, palanca, cofre y portal
// los pone Lua.
//
// Recorrido (3 secciones, D2; 3 pisos, D22). El foso del plano (piso 10) no va: en esta versión nadie empuja a un pozo.
//   z7  El Patio de Escoria: llegada (hoguera 1, la vagoneta volcada con lingotes marcados) → Patio de las vagonetas (P1)
//       → Almacén de moldes (P2) → puerta de hierro → J1 Hurgón en la Sala de la Carga 15 × 11 (yunques, cinta, fuelle
//       al oeste) → Casilla del pesador (hoguera 2, palanca → Galería de los Cautivos, opcional) → trampilla
//   z8  La Vidriería: Sala de los moldes (P3) → pasarela de 3 sobre el canal de escoria → Galería de las lentes (P4) → reja
//       → J2 Vitra en la Sala de los Soplos 15 × 11 (horno de soplo central) → Capilla del Crisol (hoguera 3) → agujero
//       sin vuelta (la rampa de combustible, D23)
//   z9  El Sol Roto: nave de los espejos 5 × 35 (P5) → rellano del horno (P6) → J3 Maese Urd en la Cámara del Sol Roto
//       15 × 11 (la Lente Madre al norte, pilas de agua NO/NE, bocas de horno SO/SE, dos pilares de vidrio)
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/fundicion.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/fundicion/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/fundicion.json')

const C = await plantilla({ nombre: 'Fundición del Sol Roto', lado: 56, semilla: 20261026, descripcion: '[INSTANCIA] La Fundicion del Sol Roto (tools/map-editor/scripts/construir_fundicion.mts)' })
const { T, elegir, azar } = C

// ── Plano ────────────────────────────────────────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 45, 34, 53], PATIO: R = [18, 25, 38, 38], ALMACEN: R = [2, 23, 12, 37], CARGA: R = [2, 8, 16, 18]
const PESADOR: R = [18, 9, 26, 16], GALERIA_C: R = [28, 2, 40, 16]
const MOLDES: R = [12, 4, 32, 18], PASARELA: R = [33, 10, 44, 12], LENTES: R = [45, 2, 53, 29], SOPLOS: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const NAVE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'stone floor'], [7, 'paso del patio', [28, 39, 30, 44], 'dark stone floor'], [7, 'patio de las vagonetas', PATIO, 'dark stone floor'],
  [7, 'paso del almacén', [13, 29, 17, 31], 'dark stone floor'], [7, 'almacén de moldes', ALMACEN, 'basalt floor'], [7, 'puerta de hierro', [6, 19, 8, 22], 'stone floor'],
  [7, 'sala de la carga', CARGA, 'gray stone tiles'], [7, 'paso del pesador', [17, 12, 17, 14], 'stone floor'], [7, 'casilla del pesador', PESADOR, 'stone floor'],
  [7, 'puerta de la galería', [27, 12, 27, 12], 'stone floor'], [7, 'galería de los cautivos', GALERIA_C, 'basalt floor'],
  [8, 'sala de los moldes', MOLDES, 'dark tiled stone floor'], [8, 'pasarela del canal', PASARELA, 'stone floor'], [8, 'galería de las lentes', LENTES, 'dark tiled stone floor'],
  [8, 'reja', [48, 30, 50, 31], 'stone floor'], [8, 'sala de los soplos', SOPLOS, 'gray stone tiles'], [8, 'puerta de la capilla', [39, 35, 39, 37], 'stone floor'], [8, 'capilla del crisol', CAPILLA, 'stone floor'],
  [9, 'nave de los espejos', NAVE, 'crystal glass floor'], [9, 'rellano del horno', RELLANO, 'dark stone floor'], [9, 'paso de la cámara', [17, 4, 17, 6], 'stone floor'],
  [9, 'cámara del sol roto', CAMARA, 'gray stone tiles'],
]
const P = {
  entrada: [29, 51, 7] as Pt, P1: [28, 31, 7] as Pt, P2: [6, 30, 7] as Pt, hurgon: [9, 13, 7] as Pt, hoguera1: [26, 48, 7] as Pt, hoguera2: [24, 11, 7] as Pt,
  palanca: [25, 15, 7] as Pt, puertaGaleria: [27, 12, 7] as Pt, Op: [34, 9, 7] as Pt, cofre: [39, 4, 7] as Pt, tobias: [39, 14, 7] as Pt,
  bajada7: [20, 15, 7] as Pt, llegada8: [20, 14, 8] as Pt, P3: [29, 8, 8] as Pt, P4: [49, 16, 8] as Pt, vitra: [50, 37, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  urd: [9, 7, 9] as Pt, salida: [9, 10, 9] as Pt,
}
// J1 · Hurgón: cuatro yunques (parapetos que pone Lua), la cinta (de este a oeste por la fila 9) y el horno de carga al final
const YUNQUES: Pt[] = [[6, 11, 7], [12, 11, 7], [6, 15, 7], [12, 15, 7]]
const CINTA: Pt[] = []; for (let x = 15; x >= 4; x--) CINTA.push([x, 9, 7])
const HORNO_CARGA: Pt = [3, 9, 7]
// J2 · Vitra: el horno de soplo central (2 × 2, no se pisa)
const HORNO_SOPLO: Pt[] = [[46, 36, 8], [47, 36, 8], [46, 37, 8], [47, 37, 8]]
// J3 · Maese Urd: la Lente Madre (2 × 2), las pilas (2 × 1, se usan), las bocas de horno (2 × 1) y los dos pilares (Lua)
const LENTE: Pt[] = [[8, 2, 9], [9, 2, 9], [8, 3, 9], [9, 3, 9]]
const PILAS: Pt[][] = [[[3, 5, 9], [4, 5, 9]], [[14, 5, 9], [15, 5, 9]]]
const BOCAS: Pt[][] = [[[3, 12, 9], [4, 12, 9]], [[14, 12, 9], [15, 12, 9]]]
const PILARES: Pt[] = [[6, 8, 9], [12, 8, 9]]
const BARRERAS: Record<string, Pt[]> = {
  puerta: [[6, 20, 7], [7, 20, 7], [8, 20, 7]], pesador: [[17, 12, 7], [17, 13, 7], [17, 14, 7]],
  reja: [[48, 31, 8], [49, 31, 8], [50, 31, 8]], capilla: [[39, 35, 8], [39, 36, 8], [39, 37, 8]],
  camara: [[17, 4, 9], [17, 5, 9], [17, 6, 9]],
}
const ARENAS: Record<string, [R, number]> = { hurgon: [CARGA, 7], vitra: [SOPLOS, 8], urd: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Ciclope de Carga de la Fundicion', [27, 30, 7]], ['Ciclope de Carga de la Fundicion', [29, 30, 7]], ['Guardia Colmillo de la Fundicion', [28, 33, 7]]],
  P2: [['Guardia Colmillo de la Fundicion', [5, 29, 7]], ['Guardia Colmillo de la Fundicion', [7, 29, 7]], ['Contrabandista de la Fundicion', [6, 32, 7]]],
  Op: [['Guardia Colmillo de la Fundicion', [33, 8, 7]], ['Guardia Colmillo de la Fundicion', [35, 8, 7]], ['Contrabandista de la Fundicion', [34, 11, 7]]],
  P3: [['Arana de Cristal de la Fundicion', [28, 7, 8]], ['Arana de Cristal de la Fundicion', [30, 7, 8]], ['Contrabandista de la Fundicion', [29, 10, 8]]],
  P4: [['Gusano de Fulgurita de la Fundicion', [48, 15, 8]], ['Gusano de Fulgurita de la Fundicion', [50, 15, 8]], ['Elemental de Destello de la Fundicion', [49, 18, 8]]],
  P5: [['Golem de Vidrio de la Fundicion', [34, 25, 9]], ['Golem de Vidrio de la Fundicion', [36, 25, 9]], ['Golem de Vidrio de la Fundicion', [35, 28, 9]]],
  P6: [['Ciclope Fundidor de la Fundicion', [23, 3, 9]], ['Elemental de Destello de la Fundicion', [25, 3, 9]], ['Golem de Vidrio de la Fundicion', [24, 6, 9]]],
}
const ADDS = { hurgon: [[15, 10, 7], [15, 16, 7]] as Pt[], vitra: [[42, 33, 8], [53, 41, 8]] as Pt[], urd: [[3, 11, 9], [15, 11, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// el canal de escoria líquida (no se pisa) a los dos lados de la pasarela; los canales de los bordes de la Sala de los Soplos
C.agua(8, [33, 6, 44, 9], 'lava'); C.agua(8, [33, 13, 44, 16], 'lava')
C.agua(8, [SOPLOS[0], SOPLOS[3] + 1, SOPLOS[2], SOPLOS[3] + 1], 'lava')
// ventanas del Sol Roto a los lados de la nave (vidrio que no se pisa), cada 7 casillas
for (let y = NAVE[1] + 3; y <= NAVE[3] - 4; y += 7) for (const x of [NAVE[0] - 1, NAVE[2] + 1]) if (azar() < 0.8) C.agua(8 + 1, [x, y, x, y + 1], 'crystal wall')
// muros: toda casilla vacía pegada a la plantilla (8 vecinos)
const BROCHA_MURO: Record<number, string> = { 7: 'stone wall', 8: 'stone wall', 9: 'stone wall' }
for (const z of [7, 8, 9]) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, BROCHA_MURO[z], x, y, x, y) }
}
const quiero = new Set(C.pisable)
C.cerrarSuelos({ 7: 'stone floor', 8: 'stone floor', 9: 'stone floor' })
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
// cambios de piso: trampilla (485) del pesador a la vidriería (1954 sube de vuelta), agujero (385) de la capilla a la nave
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
// puerta de la Galería de los Cautivos (cerrada; la abre la palanca)
C.poner(...P.puertaGaleria, 1628); C.pisable.delete(`${P.puertaGaleria.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.palanca, P.puertaGaleria, P.cofre, P.tobias, P.salida, ...YUNQUES, ...CINTA, ...PILARES]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.hurgon, 2); C.reservar(P.vitra, 3); C.reservar(P.urd, 3)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: la vagoneta volcada con lingotes marcados (set-piece de la llegada); vagonetas y montones de mineral en el patio
C.deco(31, 47, 7, 7131, 'set-piece'); C.deco(32, 48, 7, 11540, 'set-piece'); C.deco(30, 48, 7, 25112, 'set-piece')
C.HITOS.push(['entrada', [31, 47, 7], 'la vagoneta volcada con lingotes marcados'])
C.deco(33, 52, 7, 2523); C.deco(25, 52, 7, 9169)
C.salpicar(7, PATIO, 0.05, [7131, 5543, 25112, 1852, 9169], 'patio', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(7, ALMACEN, 0.06, [7815, 9169, 2523, 25112], 'almacen', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
// la Sala de la Carga: el horno de carga (al final de la cinta) y el fuelle gigante (al oeste) van sobre el muro
for (const p of CINTA) { C.reservado.delete(p.join(',')) }
C.decoFuera(HORNO_CARGA[0] - 1, HORNO_CARGA[1], 7, 8524); C.decoFuera(1, 13, 7, 7857)
C.HITOS.push(['pesador', [22, 10, 7], 'la báscula del pesador']); C.deco(22, 10, 7, 5543)
C.salpicar(7, PESADOR, 0.06, [9169, 2523, 25112], 'pesador', (x, y) => Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2 && Math.abs(x - P.palanca[0]) + Math.abs(y - P.palanca[1]) > 1)
C.salpicar(7, GALERIA_C, 0.08, [5480, 18435, 2516, 2518, 3115], 'galeria', (x, y) => Math.abs(x - P.Op[0]) + Math.abs(y - P.Op[1]) > 3)
// z8: estanterías con lentes (hito de la llegada), mesas de soplo, el horno central
C.HITOS.push(['vidrieria', [18, 8, 8], 'estanterías de lentes'])
for (const x of [14, 16, 18, 24, 26]) for (const y of [5, 17]) C.deco(x, y, 8, elegir([2525, 3687, 3686]), 'estanterias')
C.deco(18, 8, 8, 14958, 'set-piece')
C.salpicar(8, MOLDES, 0.04, [7815, 1852, 14952], 'moldes')
C.salpicar(8, LENTES, 0.05, [14952, 14958, 2525, 3687], 'lentes', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
for (const p of HORNO_SOPLO) { C.reservado.delete(p.join(',')); C.poner(...p, 7857); C.pisable.delete(p.join(',')); C.suma('horno') }
C.salpicar(8, CAPILLA, 0.06, [2114, 3115, 2140], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: escombros y cristales en la nave (recodos cada ≤ 20 casillas, D18); chimeneas rotas en el rellano
C.HITOS.push(['torre', [35, 36, 9], 'cristales caídos de la nave'])
for (let y = NAVE[1] + 4; y <= NAVE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([7809, 7810, 1852]), 'escombros')
C.deco(36, 36, 9, 7811, 'escombros')
C.salpicar(9, NAVE, 0.04, [39484, 39485, 15846, 2140], 'nave')
C.salpicar(9, RELLANO, 0.05, [2114, 1852, 2140], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
for (const p of LENTE) { C.reservado.delete(p.join(',')); C.poner(...p, 7805 + LENTE.indexOf(p)); C.pisable.delete(p.join(',')); C.suma('lente madre') }
for (const par of BOCAS) for (const p of par) { C.reservado.delete(p.join(',')); C.poner(...p, 8524); C.pisable.delete(p.join(',')); C.suma('bocas de horno') }
for (const par of PILAS) for (const p of par) { C.reservado.delete(p.join(',')); C.poner(...p, 1926 + PILAS.flat().indexOf(p) % 2); C.pisable.delete(p.join(',')); C.suma('pilas de agua') }
// antorchas de muro (D19): las de la llegada arden; las demás se encienden al limpiar cada tramo (Lua: inst:encender)
const tea = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  for (const d of [0, 1, -1, 2, -2]) { const [a, b] = C.muro.has(`${x},${y + d},${z}`) && (C.pisable.has(`${x},${y + d + 1},${z}`) || C.pisable.has(`${x + 1},${y + d},${z}`)) ? [x, y + d] : [x + d, y]
    if (C.muro.has(`${a},${b},${z}`) && (C.pisable.has(`${a},${b + 1},${z}`) || C.pisable.has(`${a + 1},${b},${z}`)) && !T(a, b, z)!.items.some((i: any) => [2928, 2929, 2930, 2931].includes(i.id))) { C.antorcha(a, b, z, encendida, grupo); return } }
  throw new Error(`sin muro para la antorcha cerca de (${x},${y},${z})`)
}
tea(26, 44, 7, true); tea(32, 44, 7, true)
for (const [x, y] of [[22, 24], [32, 24], [1, 26], [1, 33], [6, 7], [12, 7]]) tea(x, y, 7, false, 's1')
for (const [x, y, z] of [[20, 8, 7], [24, 8, 7], [15, 3, 8], [22, 3, 8], [29, 3, 8], [44, 18, 8], [44, 26, 8]]) tea(x, y, z, false, 's2')
for (const [x, y, z] of [[44, 31, 8], [53, 31, 8], [30, 31, 8], [36, 31, 8], [32, 14, 9], [32, 22, 9], [32, 30, 9], [32, 38, 9]]) tea(x, y, z, false, 's3')
for (const [x, y] of [[21, 1], [30, 1], [38, 1], [4, 1], [14, 1]]) tea(x, y, 9, false, 's4')
C.fin()

// ── Comprobaciones ──────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['pesador', [22, 13, 7]], ['vidrieria', P.llegada8], ['torre', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.hurgon, [22, 13, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.vitra, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.urd, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Hurgon: P.hurgon, Vitra: P.vitra, Urd: P.urd },
  PUERTAS: [1628], cerradas: [P.puertaGaleria],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'palanca', 'puertaGaleria', 'cofre', 'tobias', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.hurgon, P.llegada8, P.vitra, P.llegada9, P.urd, P.Op],
  secciones: [[P.llegada8, [P.vitra, P.llegada9]], [P.llegada9, [P.urd, P.salida]]],
  limites: { trans: [1600, 3400], pasos: [200, 520] },
})
// D tiempos: yunque más cercano ≤ 7 desde cualquier casilla útil de la Carga (Hurgón: 1 s + 7 × 0,4 = 3,8 s > 2 s se
// pre-posiciona); pilar ≤ 8 y pila ≤ 7 desde cualquier casilla útil de la cámara (Urd)
let peorYunque = 0, peorPilar = 0, peorPila = 0
for (let y = CARGA[1]; y <= CARGA[3]; y++) for (let x = CARGA[0]; x <= CARGA[2]; x++) if (r.transitable(x, y, 7, true)) peorYunque = Math.max(peorYunque, Math.min(...YUNQUES.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
for (let y = CAMARA[1]; y <= CAMARA[3]; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) {
  peorPilar = Math.max(peorPilar, Math.min(...PILARES.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
  peorPila = Math.max(peorPila, Math.min(...PILAS.flat().map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
}
r.informe.push(`Hurgón: yunque más lejano ${peorYunque} · Urd: pilar más lejano ${peorPilar}, pila más lejana ${peorPila}`)
if (peorYunque > 7) r.fallos.push(`Hurgón: un yunque queda a ${peorYunque} (> 7)`)
if (peorPilar > 8) r.fallos.push(`Urd: un pilar queda a ${peorPilar} (> 8)`)
if (peorPila > 7) r.fallos.push(`Urd: una pila queda a ${peorPila} (> 7)`)
for (const p of [...YUNQUES, ...CINTA, ...PILARES]) if (!r.transitable(...p, true)) r.fallos.push(`(${p}) debería pisarse (Lua pone el objeto encima)`)
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: C.LADO, pisos: [7, 9], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  yunques: YUNQUES.map(pt), cinta: CINTA.map(pt), horno_carga: pt(HORNO_CARGA), horno_soplo: HORNO_SOPLO.map(pt),
  lente: LENTE.map(pt), pilas: PILAS.map(l => l.map(pt)), bocas: BOCAS.map(l => l.map(pt)), pilares: PILARES.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'FundicionPlano', generador: 'tools/map-editor/scripts/construir_fundicion.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
