// LA BATERÍA DEL CIELO: plantilla de instancia de la región 8 (vault OT-MMO/mapas/region-8/plano.md §7,
// dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío (lib_plantilla.mts). Modelo:
// construir_archivo.mts (misma rejilla de salas que la Fundición, el Santuario y el Archivo: cambian el bioma, los objetos
// de cada jefe y los packs).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_bateria.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/bateria.otbm     plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9 (va a server/world/instancias
//                                           AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/bateria/plano.lua         puntos relativos (BateriaPlano) para bateria/bateria.lua (generado)
//   tools/map-editor/data/instancias/bateria.json   plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, las Bobinas, el cartucho suelto, el cofre y el portal los pone
// Lua; los cuatro parapetos del Patio de Armas y las cuatro palancas del Puesto de Mando son deco fija (Lua les pone la
// acción a las palancas).
//
// Recorrido (3 secciones, D2; 3 pisos, D22):
//   z7  el Patio de Armas: llegada (hoguera 1, los armeros) → galería de los cañones (P1) → cuerpo de guardia (P2) → puerta
//       → J1 La Veleta en el Patio de Armas 15 × 11 (cuatro parapetos) → el Polvorín (hoguera 2; el cartucho suelto → la
//       sala opcional: cofre con un parte de Edric) → trampilla
//   z8  la Sala de las Bobinas: galería de los condensadores (P3) → pasarela sobre el aljibe → sala de los cables (P4) →
//       reja → J2 El Condensador en la Sala de las Bobinas 15 × 11 → capilla de la Guarnición (hoguera 3) → agujero sin
//       vuelta (D23)
//   z9  el Puesto de Mando: nave de los proyectiles 5 × 35 (P5) → rellano (P6) → J3 El Mariscal Lorre en el Puesto de
//       Mando 15 × 11 (cuatro palancas en las esquinas)
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/bateria.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/bateria/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/bateria.json')

const C = await plantilla({ nombre: 'Batería del Cielo', lado: 56, semilla: 20261031, descripcion: '[INSTANCIA] La Bateria del Cielo (tools/map-editor/scripts/construir_bateria.mts)' })
const { T, elegir, azar } = C

// ── Plano (la rejilla de salas de la Fundición y el Archivo) ─────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 45, 34, 53], ARCOS: R = [18, 25, 38, 38], JARDIN_P: R = [2, 23, 12, 37], JARDIN: R = [2, 8, 16, 18]
const PESADOR: R = [18, 9, 26, 16], CINCEL: R = [28, 2, 40, 16]
const TELARES: R = [12, 4, 32, 18], PASARELA: R = [33, 10, 44, 12], HUSOS_S: R = [45, 2, 53, 29], TELAR: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const NAVE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'rocky red floor'], [7, 'paso de los cañones', [28, 39, 30, 44], 'stone floor'], [7, 'galería de los cañones', ARCOS, 'rocky ground'],
  [7, 'paso del cuerpo de guardia', [13, 29, 17, 31], 'stone floor'], [7, 'cuerpo de guardia', JARDIN_P, 'rocky red floor'], [7, 'puerta del patio', [6, 19, 8, 22], 'stone floor'],
  [7, 'patio de armas', JARDIN, 'stone floor'], [7, 'paso del polvorín', [17, 12, 17, 14], 'stone floor'], [7, 'polvorín', PESADOR, 'rocky ground'],
  [7, 'puerta de la sala opcional', [27, 12, 27, 12], 'stone floor'], [7, 'sala opcional', CINCEL, 'rocky red floor'],
  [8, 'galería de los condensadores', TELARES, 'iron floor'], [8, 'pasarela del aljibe', PASARELA, 'wooden floor'], [8, 'sala de los cables', HUSOS_S, 'stone floor'],
  [8, 'reja', [48, 30, 50, 31], 'stone floor'], [8, 'sala de las bobinas', TELAR, 'iron floor'], [8, 'puerta de la capilla', [39, 35, 39, 37], 'stone floor'], [8, 'capilla de la Guarnición', CAPILLA, 'rocky red floor'],
  [9, 'nave de los proyectiles', NAVE, 'stone floor'], [9, 'rellano del mando', RELLANO, 'rocky ground'], [9, 'paso del mando', [17, 4, 17, 6], 'stone floor'],
  [9, 'puesto de mando', CAMARA, 'dark stone floor'],
]
const P = {
  entrada: [29, 51, 7] as Pt, P1: [28, 31, 7] as Pt, P2: [6, 30, 7] as Pt, veleta: [9, 13, 7] as Pt, hoguera1: [26, 48, 7] as Pt, hoguera2: [24, 11, 7] as Pt,
  ficha: [25, 15, 7] as Pt, puertaCincel: [27, 12, 7] as Pt, Op: [34, 9, 7] as Pt, cofre: [39, 4, 7] as Pt, herramientas: [39, 14, 7] as Pt,
  bajada7: [20, 15, 7] as Pt, llegada8: [20, 14, 8] as Pt, P3: [29, 8, 8] as Pt, P4: [49, 16, 8] as Pt, condensador: [47, 37, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  lorre: [9, 7, 9] as Pt, salida: [9, 10, 9] as Pt,
}
// J1 · La Veleta: los cuatro parapetos (deco fija que no se pisa; a sotavento de cada uno, una casilla a salvo del Rumbo)
const PARAPETOS: Pt[] = [[5, 11, 7], [13, 11, 7], [5, 15, 7], [13, 15, 7]]
// J2 · el Condensador: dónde se encienden las dos Bobinas (fase 2), en los extremos de la Sala de las Bobinas
const BOBINAS: Pt[] = [[41, 33, 8], [53, 41, 8]]
// J3 · el Mariscal Lorre: las cuatro palancas de las esquinas (Lua les pone la acción)
const PALANCAS: Pt[] = [[3, 3, 9], [15, 3, 9], [3, 11, 9], [15, 11, 9]]
const BARRERAS: Record<string, Pt[]> = {
  puerta: [[6, 20, 7], [7, 20, 7], [8, 20, 7]], pesador: [[17, 12, 7], [17, 13, 7], [17, 14, 7]],
  reja: [[48, 31, 8], [49, 31, 8], [50, 31, 8]], capilla: [[39, 35, 8], [39, 36, 8], [39, 37, 8]],
  camara: [[17, 4, 9], [17, 5, 9], [17, 6, 9]],
}
const ARENAS: Record<string, [R, number]> = { veleta: [JARDIN, 7], condensador: [TELAR, 8], lorre: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Centinela de la Bateria', [27, 30, 7]], ['Centinela de la Bateria', [29, 30, 7]], ['Chispa de la Bateria', [28, 33, 7]]],
  P2: [['Grifo de la Bateria', [5, 29, 7]], ['Grifo de la Bateria', [7, 29, 7]], ['Rinoceronte de la Bateria', [6, 32, 7]]],
  Op: [['Buscador de la Bateria', [33, 8, 7]], ['Buscador de la Bateria', [35, 8, 7]], ['Elemental de la Bateria', [34, 11, 7]]],
  P3: [['Elemental de la Bateria', [28, 7, 8]], ['Elemental de la Bateria', [30, 7, 8]], ['Chispa de la Bateria', [29, 10, 8]]],
  P4: [['Behemot de la Bateria', [48, 15, 8]], ['Centinela de la Bateria', [50, 15, 8]], ['Arpia de la Bateria', [49, 18, 8]]],
  P5: [['Centinela de la Bateria', [34, 25, 9]], ['Centinela de la Bateria', [36, 25, 9]], ['Elemental de la Bateria', [35, 28, 9]]],
  P6: [['Behemot de la Bateria', [23, 3, 9]], ['Grifo de la Bateria', [25, 3, 9]], ['Elemental de la Bateria', [24, 6, 9]]],
}
const ADDS = { veleta: [[15, 12, 7], [3, 13, 7], [9, 17, 7]] as Pt[], condensador: [[42, 37, 8], [44, 40, 8], [43, 34, 8]] as Pt[], lorre: [[5, 6, 9], [13, 6, 9], [9, 11, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// el aljibe (agua negra que no se pisa) a los dos lados de la pasarela; el canal del borde de la Sala de las Bobinas
C.agua(8, [33, 6, 44, 9], 'dark swamp'); C.agua(8, [33, 13, 44, 16], 'dark swamp')
C.agua(8, [TELAR[0], TELAR[3] + 1, TELAR[2], TELAR[3] + 1], 'dark swamp')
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
// cambios de piso: trampilla (485) del polvorín a la galería de los condensadores (1954 sube de vuelta), agujero (385) de la capilla a la nave
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
// puerta de la sala opcional (cerrada; la abre el cartucho suelto)
C.poner(...P.puertaCincel, 1628); C.pisable.delete(`${P.puertaCincel.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.ficha, P.puertaCincel, P.cofre, P.herramientas, P.salida, ...PARAPETOS, ...BOBINAS]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.veleta, 2); C.reservar(P.condensador, 3); C.reservar(P.lorre, 3)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: los armeros de la llegada (set-piece) y los cañones de la galería
C.deco(31, 47, 7, 2525, 'set-piece'); C.deco(32, 47, 7, 3687, 'set-piece'); C.deco(30, 47, 7, 3686, 'set-piece')
C.HITOS.push(['entrada', [31, 47, 7], 'los armeros de la Guarnición: «aquí se apuntó contra la luz»'])
C.deco(33, 52, 7, 14952); C.deco(25, 52, 7, 14952)
C.salpicar(7, ARCOS, 0.05, [2525, 3687, 3686, 1855, 1857], 'galeria', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(7, JARDIN_P, 0.06, [1856, 1858, 10336, 2525], 'guardia', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
// el Patio de Armas: la rosa de los vientos (sobre el muro norte) y los cuatro parapetos (no se pisan)
C.decoFuera(9, JARDIN[1] - 1, 7, 3687)
for (const p of PARAPETOS) { C.reservado.delete(p.join(',')); C.poner(...p, 2200); C.pisable.delete(p.join(',')); C.suma('parapetos') }
C.HITOS.push(['polvorin', [22, 10, 7], 'el polvorín']); C.deco(22, 10, 7, 3686)
C.salpicar(7, PESADOR, 0.06, [1855, 2525, 3687], 'polvorin', (x, y) => Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2 && Math.abs(x - P.ficha[0]) + Math.abs(y - P.ficha[1]) > 1)
C.salpicar(7, CINCEL, 0.08, [2525, 3687, 10336, 2742], 'opcional', (x, y) => Math.abs(x - P.Op[0]) + Math.abs(y - P.Op[1]) > 3)
// z8: los condensadores de la galería (hito de la llegada) y los cables
C.HITOS.push(['bobinas', [18, 8, 8], 'los condensadores de la galería'])
for (const x of [14, 16, 18, 24, 26]) for (const y of [5, 17]) C.deco(x, y, 8, elegir([2525, 3687, 3686]), 'condensadores')
C.deco(18, 8, 8, 14952, 'set-piece')
C.salpicar(8, TELARES, 0.04, [1855, 1857, 14952], 'galeria8')
C.salpicar(8, HUSOS_S, 0.05, [2525, 3687, 1856], 'cables', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
C.decoFuera(TELAR[2] + 1, 37, 8, 3687)
for (const p of BOBINAS) if (!C.pisable.has(p.join(','))) throw new Error(`bobina ${p}: no se pisa`)
C.salpicar(8, CAPILLA, 0.06, [1855, 14952, 2525], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: proyectiles y armeros en la nave (recodos cada ≤ 20 casillas, D18); las cuatro palancas del Puesto de Mando
C.HITOS.push(['mando', [35, 36, 9], 'proyectiles apilados en la nave'])
for (let y = NAVE[1] + 4; y <= NAVE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([2525, 3687, 3686]), 'proyectiles')
C.deco(36, 36, 9, 3686, 'proyectiles')
C.salpicar(9, NAVE, 0.04, [1856, 1858, 14952], 'nave')
C.salpicar(9, RELLANO, 0.05, [2525, 1855, 10336], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
for (const p of PALANCAS) { C.reservado.delete(p.join(',')); C.poner(...p, 2772); C.pisable.delete(p.join(',')); C.suma('palancas') }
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
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['polvorin', [22, 13, 7]], ['bobinas', P.llegada8], ['mando', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.veleta, [22, 13, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.condensador, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.lorre, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Veleta: P.veleta, Condensador: P.condensador, Lorre: P.lorre },
  PUERTAS: [1628], cerradas: [P.puertaCincel],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'ficha', 'puertaCincel', 'cofre', 'herramientas', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.veleta, P.llegada8, P.condensador, P.llegada9, P.lorre, P.Op],
  secciones: [[P.llegada8, [P.condensador, P.llegada9]], [P.llegada9, [P.lorre, P.salida]]],
  limites: { trans: [1600, 3400], pasos: [200, 520] },
})
// D tiempos: a sotavento de algún parapeto (barra de 6 s, ≤ 8 casillas) y la palanca más lejana ≤ 8
const N4P = [[1, 0], [-1, 0], [0, 1], [0, -1]]
let peorSotavento = 0, peorPalanca = 0
for (let y = JARDIN[1]; y <= JARDIN[3]; y++) for (let x = JARDIN[0]; x <= JARDIN[2]; x++) if (r.transitable(x, y, 7, true)) peorSotavento = Math.max(peorSotavento, Math.min(...PARAPETOS.flatMap(q => N4P.map(([dx, dy]) => Math.max(Math.abs(q[0] + dx - x), Math.abs(q[1] + dy - y))))))
for (let y = CAMARA[1]; y <= CAMARA[3]; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) peorPalanca = Math.max(peorPalanca, Math.min(...PALANCAS.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
r.informe.push(`Veleta: sotavento más lejano ${peorSotavento} · Lorre: palanca más lejana ${peorPalanca}`)
if (peorSotavento > 8) r.fallos.push(`Veleta: una casilla queda a ${peorSotavento} del sotavento más cercano (> 8)`)
if (peorPalanca > 8) r.fallos.push(`Lorre: una palanca queda a ${peorPalanca} (> 8)`)
for (const p of PARAPETOS) for (const [dx, dy] of N4P) if (!r.transitable(p[0] + dx, p[1] + dy, p[2], true)) r.fallos.push(`(${p[0] + dx},${p[1] + dy}) debería pisarse (sotavento del parapeto ${p})`)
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
  parapetos: PARAPETOS.map(pt), bobinas: BOBINAS.map(pt), palancas: PALANCAS.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'BateriaPlano', generador: 'tools/map-editor/scripts/construir_bateria.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
