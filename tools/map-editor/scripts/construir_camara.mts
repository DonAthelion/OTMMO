// LA CÁMARA DEL NOVENO SELLO: plantilla de instancia de la región 10, la última dungeon de la campaña (vault
// OT-MMO/mapas/region-10/plano.md §7, dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío
// (lib_plantilla.mts). Modelo: construir_palacio.mts (misma rejilla de salas que la Fundición, el Santuario, el Archivo, la
// Batería y el Palacio: cambian el bioma, los objetos de cada jefe y los packs).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_camara.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/camara.otbm      plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9 (va a server/world/instancias
//                                           AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/camara/plano.lua          puntos relativos (CamaraPlano) para camara/camara.lua (generado)
//   tools/map-editor/data/instancias/camara.json    plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, el sello suelto, el cofre y el portal los pone Lua; las cuatro
// argollas de la Sala de los Grilletes, la raya de basalto que parte en dos la Sala de las Cadencias y el Noveno Sello (3 × 3
// de mármol negro en el Salón del Sello) son del mapa.
//
// Recorrido (3 secciones, D2; 3 pisos, D22):
//   z7  la Antesala de la Brasa: llegada (hoguera 1) → galería de las ascuas (P1) → antesala (P2) → puerta → J1 El Carcelero
//       de Ascuas en la Sala de los Grilletes 15 × 11 → la herrería del Cónclave (hoguera 2; el sello suelto → la sala
//       opcional: cofre con el primer libro de turnos) → trampilla
//   z8  la Sala de las Cadencias: galería de las lentes (P3) → pasarela sobre la lava → sala de los crisoles (P4) → reja → J2
//       La Lectora de Cadencias en la Sala de las Cadencias 15 × 11 (dos mitades, oeste y este) → capilla de la Guardia
//       (hoguera 3) → agujero sin vuelta (D23)
//   z9  el Salón del Sello: nave de los turnos 5 × 35 (P5) → rellano (P6) → J3 El Portaascuas en el Salón del Sello 15 × 11
//       (el Noveno Sello, 3 × 3, en el centro)
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, gb, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/camara.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/camara/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/camara.json')

const C = await plantilla({ nombre: 'Cámara del Noveno Sello', lado: 56, semilla: 20261110, descripcion: '[INSTANCIA] La Camara del Noveno Sello (tools/map-editor/scripts/construir_camara.mts)' })
const { T, elegir, azar } = C

// ── Plano (la rejilla de salas de la Fundición y el Archivo) ─────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 45, 34, 53], ARCOS: R = [18, 25, 38, 38], JARDIN_P: R = [2, 23, 12, 37], JARDIN: R = [2, 8, 16, 18]
const PESADOR: R = [18, 9, 26, 16], CINCEL: R = [28, 2, 40, 16]
const TELARES: R = [12, 4, 32, 18], PASARELA: R = [33, 10, 44, 12], HUSOS_S: R = [45, 2, 53, 29], TELAR: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const NAVE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'basalt floor'], [7, 'paso de las ascuas', [28, 39, 30, 44], 'stone floor'], [7, 'galería de las ascuas', ARCOS, 'dark stone floor'],
  [7, 'paso de la antesala', [13, 29, 17, 31], 'stone floor'], [7, 'antesala', JARDIN_P, 'rocky red floor'], [7, 'puerta de los grilletes', [6, 19, 8, 22], 'stone floor'],
  [7, 'sala de los grilletes', JARDIN, 'basalt floor'], [7, 'paso de la herrería', [17, 12, 17, 14], 'stone floor'], [7, 'herrería', PESADOR, 'dark wooden floor'],
  [7, 'puerta de la sala opcional', [27, 12, 27, 12], 'stone floor'], [7, 'sala opcional', CINCEL, 'dark wooden floor'],
  [8, 'galería de las lentes', TELARES, 'dark stone floor'], [8, 'pasarela de la lava', PASARELA, 'stone floor'], [8, 'sala de los crisoles', HUSOS_S, 'rocky red floor'],
  [8, 'reja', [48, 30, 50, 31], 'stone floor'], [8, 'sala de las cadencias', TELAR, 'basalt floor'], [8, 'puerta de la capilla', [39, 35, 39, 37], 'stone floor'], [8, 'capilla de la Guardia', CAPILLA, 'dark stone floor'],
  [9, 'nave de los turnos', NAVE, 'dark stone floor'], [9, 'rellano del sello', RELLANO, 'rocky red floor'], [9, 'paso del sello', [17, 4, 17, 6], 'stone floor'],
  [9, 'salón del sello', CAMARA, 'basalt floor'],
]
const P = {
  entrada: [29, 51, 7] as Pt, P1: [28, 31, 7] as Pt, P2: [6, 30, 7] as Pt, carcelero: [9, 13, 7] as Pt, hoguera1: [26, 48, 7] as Pt, hoguera2: [24, 11, 7] as Pt,
  ficha: [25, 15, 7] as Pt, puertaCincel: [27, 12, 7] as Pt, Op: [34, 9, 7] as Pt, cofre: [39, 4, 7] as Pt, herramientas: [39, 14, 7] as Pt,
  bajada7: [20, 15, 7] as Pt, llegada8: [20, 14, 8] as Pt, P3: [29, 8, 8] as Pt, P4: [49, 16, 8] as Pt, lectora: [47, 34, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  portaascuas: [9, 4, 9] as Pt, salida: [9, 11, 9] as Pt,
}
// J1 · El Carcelero de Ascuas: cuatro argollas de hierro en el suelo de la Sala de los Grilletes (deco fija, se pisan)
const ARGOLLAS: Pt[] = [[5, 11, 7], [13, 11, 7], [5, 15, 7], [13, 15, 7]]
// J2 · la Lectora de Cadencias: la Sala de las Cadencias se parte en dos mitades por la raya de basalto (x 47, se pisa): oeste
// (x 40-46) y este (x 48-54); las cadencias golpean una mitad y luego la otra
const RAYA = 47
// J3 · el Portaascuas: el Noveno Sello, 3 × 3 de mármol negro en el centro del Salón del Sello (La Contención: todos encima)
const SELLO: Pt[] = []
for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) SELLO.push([9 + dx, 8 + dy, 9])
const BRASEROS: Pt[] = [[3, 3, 9], [15, 3, 9], [3, 11, 9], [15, 11, 9]]
const BARRERAS: Record<string, Pt[]> = {
  puerta: [[6, 20, 7], [7, 20, 7], [8, 20, 7]], pesador: [[17, 12, 7], [17, 13, 7], [17, 14, 7]],
  reja: [[48, 31, 8], [49, 31, 8], [50, 31, 8]], capilla: [[39, 35, 8], [39, 36, 8], [39, 37, 8]],
  camara: [[17, 4, 9], [17, 5, 9], [17, 6, 9]],
}
const ARENAS: Record<string, [R, number]> = { carcelero: [JARDIN, 7], lectora: [TELAR, 8], portaascuas: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Custodio de la Camara', [27, 30, 7]], ['Elector de la Camara', [29, 30, 7]], ['Igneo de la Camara', [28, 33, 7]]],
  P2: [['Golem de la Camara', [5, 29, 7]], ['Portaantorchas de la Camara', [7, 29, 7]], ['Elector de la Camara', [6, 32, 7]]],
  Op: [['Igneo de la Camara', [33, 8, 7]], ['Igneo de la Camara', [35, 8, 7]], ['Acechador de la Camara', [34, 11, 7]]],
  P3: [['Acechador de la Camara', [28, 7, 8]], ['Elector de la Camara', [30, 7, 8]], ['Golem de la Camara', [29, 10, 8]]],
  P4: [['Custodio de la Camara', [48, 15, 8]], ['Portaantorchas de la Camara', [50, 15, 8]], ['Igneo de la Camara', [49, 18, 8]]],
  P5: [['Custodio de la Camara', [34, 25, 9]], ['Custodio de la Camara', [36, 25, 9]], ['Acechador de la Camara', [35, 28, 9]]],
  P6: [['Golem de la Camara', [23, 3, 9]], ['Portaantorchas de la Camara', [25, 3, 9]], ['Elector de la Camara', [24, 6, 9]]],
}
const ADDS = { carcelero: [[15, 12, 7], [3, 13, 7], [9, 17, 7]] as Pt[], lectora: [[42, 37, 8], [52, 37, 8], [47, 41, 8]] as Pt[], portaascuas: [[4, 5, 9], [14, 5, 9], [4, 10, 9], [14, 10, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// la lava (no se pisa) a los dos lados de la pasarela; el canal del borde de la Sala de las Cadencias
C.agua(8, [33, 6, 44, 9], 'lava'); C.agua(8, [33, 13, 44, 16], 'lava')
C.agua(8, [TELAR[0], TELAR[3] + 1, TELAR[2], TELAR[3] + 1], 'lava')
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
// la lava del pincel mezcla piezas que se pisan: todas a la que no se pisa
for (const [k, b] of C.brocha) if (b === 'lava') { const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (t && t.items.length && !flags(t.items[0].id).unpass) { t.items[0] = { id: 728 }; C.suma('lava endurecida') } }
// cambios de piso: trampilla (485) de la herrería a la galería de las lentes (1954 sube de vuelta), agujero (385) de la capilla a la nave
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
// puerta de la sala opcional (cerrada; la abre el sello suelto)
C.poner(...P.puertaCincel, 1628); C.pisable.delete(`${P.puertaCincel.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.ficha, P.puertaCincel, P.cofre, P.herramientas, P.salida, ...ARGOLLAS, ...SELLO]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.carcelero, 2); C.reservar(P.lectora, 3); C.reservar(P.portaascuas, 2)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: el brasero apagado de la llegada (set-piece: «aquí abajo la luz la paga uno») y las ascuas de la galería
C.deco(31, 47, 7, 2114, 'set-piece'); C.deco(32, 47, 7, 2140, 'set-piece'); C.deco(30, 47, 7, 2140, 'set-piece')
C.HITOS.push(['entrada', [31, 47, 7], 'el brasero apagado de la Cámara: «aquí abajo la luz la paga uno»'])
C.deco(33, 52, 7, 2110); C.deco(25, 52, 7, 2110)
C.salpicar(7, ARCOS, 0.05, [2140, 3134, 17679, 1855, 1857], 'galeria', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(7, JARDIN_P, 0.06, [1856, 1858, 10336, 2140], 'antesala', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
// la Sala de los Grilletes: el yunque del Carcelero (sobre el muro norte) y las cuatro argollas (se pisan)
C.decoFuera(9, JARDIN[1] - 1, 7, 2049)
for (const p of ARGOLLAS) { if (!C.pisable.has(p.join(','))) throw new Error(`argolla ${p}: no se pisa`); C.reservado.delete(p.join(',')); C.poner(...p, 5840); C.suma('argollas') }
C.HITOS.push(['herreria', [22, 10, 7], 'la herrería del Cónclave']); C.deco(22, 10, 7, 2525)
C.salpicar(7, PESADOR, 0.06, [1855, 2525, 3687], 'herreria', (x, y) => Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2 && Math.abs(x - P.ficha[0]) + Math.abs(y - P.ficha[1]) > 1)
C.salpicar(7, CINCEL, 0.08, [2525, 3687, 10336, 2742], 'opcional', (x, y) => Math.abs(x - P.Op[0]) + Math.abs(y - P.Op[1]) > 3)
// z8: los soportes de lentes en la galería (hito de la llegada) y los crisoles
C.HITOS.push(['cadencias', [18, 8, 8], 'los soportes de las ocho lentes'])
for (const x of [14, 16, 18, 24, 26]) for (const y of [5, 17]) C.deco(x, y, 8, elegir([2062, 28008, 17679]), 'lentes')
C.deco(18, 8, 8, 2110, 'set-piece')
C.salpicar(8, TELARES, 0.04, [1855, 1857, 2140], 'galeria8')
C.salpicar(8, HUSOS_S, 0.05, [2140, 3134, 1856], 'crisoles', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
C.decoFuera(TELAR[2] + 1, 37, 8, 2049)
// la raya de basalto: la columna x = RAYA de la Sala de las Cadencias, de losa oscura (se pisa)
{ const raya = reg.pickRandomItem(gb('dark stone floor')); for (let y = TELAR[1]; y <= TELAR[3]; y++) { const k = `${RAYA},${y},8`; if (C.pisable.has(k)) { C.sueloUnico(RAYA, y, 8, raya); C.suma('raya') } } }
C.salpicar(8, CAPILLA, 0.06, [1855, 2110, 2140], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: estelas en la nave (recodos cada ≤ 20 casillas, D18); el Noveno Sello y los cuatro braseros del Salón
C.HITOS.push(['sello', [35, 36, 9], 'las estelas de los turnos en la nave'])
for (let y = NAVE[1] + 4; y <= NAVE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([1992, 2062, 28008]), 'estelas')
C.deco(36, 36, 9, 1992, 'estelas')
C.salpicar(9, NAVE, 0.04, [1856, 1858, 2140], 'nave')
C.salpicar(9, RELLANO, 0.05, [2140, 1855, 10336], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
{ const negro = reg.pickRandomItem(gb('black marble floor')); for (const p of SELLO) { if (!C.pisable.has(p.join(','))) throw new Error(`sello ${p}: no se pisa`); C.sueloUnico(...p, negro); C.suma('sello') } }
for (const p of BRASEROS) { C.reservado.delete(p.join(',')); C.poner(...p, 2110); C.pisable.delete(p.join(',')); C.suma('braseros') }
C.decoFuera(9, CAMARA[1] - 1, 9, 2049)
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
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['herreria', [22, 13, 7]], ['cadencias', P.llegada8], ['sello', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.carcelero, [22, 13, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.lectora, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.portaascuas, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Carcelero: P.carcelero, Lectora: P.lectora, Portaascuas: P.portaascuas },
  PUERTAS: [1628], cerradas: [P.puertaCincel],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'ficha', 'puertaCincel', 'cofre', 'herramientas', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.carcelero, P.llegada8, P.lectora, P.llegada9, P.portaascuas, P.Op],
  secciones: [[P.llegada8, [P.lectora, P.llegada9]], [P.llegada9, [P.portaascuas, P.salida]]],
  limites: { trans: [1600, 3400], pasos: [200, 520] },
})
// D tiempos: las dos mitades de la Sala de las Cadencias se cruzan en ≤ 8 (cadencias de 1,5 s por golpe); desde cualquier
// casilla del Salón del Sello se llega al Sello en ≤ 8 (barra de 6 s)
let peorMitad = 0, peorSello = 0
for (let y = TELAR[1]; y <= TELAR[3]; y++) for (let x = TELAR[0]; x <= TELAR[2]; x++) if (r.transitable(x, y, 8, true)) peorMitad = Math.max(peorMitad, Math.abs(x - RAYA) + 1)
for (let y = CAMARA[1]; y <= CAMARA[3]; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) peorSello = Math.max(peorSello, Math.min(...SELLO.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
r.informe.push(`Lectora: mitad más lejana ${peorMitad} · Portaascuas: sello más lejano ${peorSello}`)
if (peorMitad > 8) r.fallos.push(`Lectora: una casilla queda a ${peorMitad} de la otra mitad (> 8)`)
if (peorSello > 8) r.fallos.push(`Portaascuas: una casilla queda a ${peorSello} del Sello (> 8)`)
for (const p of SELLO) if (!r.transitable(p[0], p[1], p[2], true)) r.fallos.push(`casilla del Sello ${p}: no se pisa`)
for (const p of ARGOLLAS) if (!r.transitable(p[0], p[1], p[2], true)) r.fallos.push(`argolla ${p}: no se pisa`)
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
  argollas: ARGOLLAS.map(pt), raya: RAYA, sello: SELLO.map(pt), braseros: BRASEROS.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'CamaraPlano', generador: 'tools/map-editor/scripts/construir_camara.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
