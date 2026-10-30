// R1 · EL PRIMER FARERO: plantilla de la primera raid (10 jugadores, nivel 100). Diseño: vault OT-MMO/raids/plan-raids.md
// §1.1 y §4 (dimensiones de raid) y OT-MMO/raids/r1-primer-farero.md (lo construido). Reproducible: mapa vacío + semilla
// fija (lib_plantilla.mts). Modelo: construir_camara.mts y construir_cripta_v2.mts.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_raid_farero.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   server/world/instancias/raid_farero.otbm      plantilla desde (0,0), 64 × 64 (un hueco entero), pisos z8-z11
//   server/scripts/raid/farero_plano.lua           puntos relativos que usa raid/farero.lua (FareroPlano; generado)
//   tools/map-editor/data/instancias/raid_farero.json   plano por casilla
// Solo suelo, muros y deco fija: monstruos, barreras, torres de luz, el portal de salida y los actionid los pone Lua.
// La plantilla no se carga mientras Raid.ACTIVA sea false (raid/raid.lua): no se registra la instancia.
//
// Bajo el Último Faro de Vigilia (Biblia §10). Las arenas son de raid (plan §4: 25 × 19 útil, entrada a ≥ 8 del jefe,
// pasillos de 5, puertas de barrera de 5), así que la regla D10 de dungeon (≤ 15 × 11) no se aplica: se comprueba aparte.
//   z8  La Escalera de la Guardia: llegada (hoguera 1) → P1 cuerpo de guardia → P2 armería → J1 Los Guardianes de Brasa en
//       la Sala de los Dos Puestos (25 × 19; dos puestos marcados, oeste y este) → sala del relevo (hoguera 2) → pozo
//   z9  La Rueda de los Siete Braseros: llegada → P3 galería de las lámparas → P4 sala de las mechas → J2 Los Siete Braseros
//       en la Rueda (círculo de 21; siete braseros con dos losas cada uno; cuatro reavivables con losa de oro) →
//       capilla (hoguera 3) → pozo
//   z10 El Coro de Ceniza: llegada → P5 nave del coro → P6 sacristía → J3 El Acólito de Ceniza en el coro (25 × 19) →
//       cripta del relevo (hoguera 4) → pozo
//   z11 La Cámara del Primer Sacrificio: llegada → P7 antecámara → J4 El Primer Farero (25 × 19; cuatro braseros de
//       esquina con sus losas, dos sitios de torre)
import path from 'node:path'
import { plantilla, RAIZ, k3, pt, mapa, reg, gb, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/raid_farero.otbm'))
const SALIDA_LUA = path.resolve(arg('--salida-lua') ?? path.join(RAIZ, 'server/scripts/raid/farero_plano.lua'))
const SALIDA_JSON = path.resolve(arg('--salida-json') ?? path.join(RAIZ, 'tools/map-editor/data/instancias/raid_farero.json'))

const LADO = 64
const C = await plantilla({ nombre: 'Raid El Primer Farero', lado: LADO, semilla: 20261028, descripcion: '[INSTANCIA] R1 El Primer Farero (tools/map-editor/scripts/construir_raid_farero.mts)' })
const { T, elegir, deco, decoFuera, salpicar, poner, HITOS } = C

// ── Plano ─────────────────────────────────────────────────────────────────────────────────────────────────────────
// z8
const LLEGADA8: R = [25, 53, 38, 61], PASO8A: R = [29, 46, 34, 52], GUARDIA: R = [22, 33, 41, 45], PASO8B: R = [11, 37, 21, 41]
const PASO8C: R = [11, 25, 15, 36], ARMERIA: R = [5, 12, 21, 24], PASO8D: R = [22, 15, 27, 19], PUESTOS: R = [28, 3, 52, 21]
const PASO8E: R = [53, 10, 53, 14], RELEVO8: R = [54, 7, 62, 17]
// z9 (la Rueda es un círculo de radio 10 alrededor de RUEDA_C)
const LLEGADA9: R = [53, 6, 62, 17], PASO9A: R = [55, 18, 60, 27], LAMPARAS: R = [44, 28, 62, 40], PASO9B: R = [37, 32, 43, 36]
const MECHAS: R = [25, 29, 36, 43], PASO9C: R = [13, 32, 24, 36], PASO9D: R = [13, 28, 17, 31], PASO9E: R = [13, 1, 17, 6], CAPILLA9: R = [18, 1, 30, 4]
const RUEDA_C: [number, number] = [15, 17], RUEDA_R = 10
// z10
const LLEGADA10: R = [22, 1, 34, 8], PASO10A: R = [26, 9, 30, 16], CORO_N: R = [19, 17, 37, 28], PASO10B: R = [38, 20, 44, 24]
const SACRISTIA: R = [45, 14, 60, 29], PASO10C: R = [50, 30, 54, 34], CORO: R = [36, 35, 60, 53], PASO10D: R = [33, 42, 35, 46], RELEVO10: R = [23, 39, 32, 51]
// z11
const LLEGADA11: R = [23, 43, 33, 52], PASO11A: R = [26, 37, 30, 42], ANTECAMARA: R = [20, 30, 36, 36], PASO11B: R = [26, 29, 30, 29], CAMARA: R = [16, 10, 40, 28]

const SALAS: [number, string, R, string][] = [
  [8, 'escalera de la guardia', LLEGADA8, 'dark stone floor'], [8, 'paso al cuerpo de guardia', PASO8A, 'gray stone tiles'],
  [8, 'cuerpo de guardia', GUARDIA, 'dark tiled stone floor'], [8, 'paso a la armería', PASO8B, 'gray stone tiles'], [8, 'subida a la armería', PASO8C, 'gray stone tiles'],
  [8, 'armería', ARMERIA, 'dark tiled stone floor'], [8, 'puerta de los puestos', PASO8D, 'gray stone tiles'], [8, 'sala de los dos puestos', PUESTOS, 'basalt floor'],
  [8, 'puerta del relevo', PASO8E, 'gray stone tiles'], [8, 'sala del relevo', RELEVO8, 'dark stone floor'],
  [9, 'pie del pozo', LLEGADA9, 'dark stone floor'], [9, 'paso a las lámparas', PASO9A, 'gray stone tiles'], [9, 'galería de las lámparas', LAMPARAS, 'dark tiled stone floor'],
  [9, 'paso a las mechas', PASO9B, 'gray stone tiles'], [9, 'sala de las mechas', MECHAS, 'dark tiled stone floor'], [9, 'paso a la Rueda', PASO9C, 'gray stone tiles'],
  [9, 'puerta de la Rueda', PASO9D, 'gray stone tiles'], [9, 'salida de la Rueda', PASO9E, 'gray stone tiles'], [9, 'capilla de las mechas', CAPILLA9, 'dark stone floor'],
  [10, 'pie del pozo del coro', LLEGADA10, 'dark stone floor'], [10, 'paso a la nave', PASO10A, 'gray stone tiles'], [10, 'nave del coro', CORO_N, 'dark tiled stone floor'],
  [10, 'paso a la sacristía', PASO10B, 'gray stone tiles'], [10, 'sacristía', SACRISTIA, 'dark tiled stone floor'], [10, 'puerta del coro', PASO10C, 'gray stone tiles'],
  [10, 'coro de ceniza', CORO, 'basalt floor'], [10, 'puerta del relevo del coro', PASO10D, 'gray stone tiles'], [10, 'cripta del relevo', RELEVO10, 'dark stone floor'],
  [11, 'pie del último pozo', LLEGADA11, 'dark stone floor'], [11, 'paso a la antecámara', PASO11A, 'gray stone tiles'], [11, 'antecámara', ANTECAMARA, 'dark tiled stone floor'],
  [11, 'umbral de la cámara', PASO11B, 'gray stone tiles'], [11, 'cámara del primer sacrificio', CAMARA, 'black marble floor'],
]

const P: Record<string, Pt> = {
  entrada: [31, 59, 8], hoguera1: [27, 55, 8], P1: [31, 39, 8], P2: [13, 17, 8],
  puestosEntrada: [30, 17, 8], custodioDiestro: [44, 12, 8], custodioSiniestro: [36, 12, 8], puestoOeste: [31, 12, 8], puestoEste: [49, 12, 8],
  hoguera2: [60, 9, 8], pozo8: [58, 15, 8], llegada9: [58, 15, 9],
  P3: [53, 34, 9], P4: [30, 36, 9], ruedaEntrada: [15, 28, 9], rueda: [15, 17, 9], hoguera3: [28, 2, 9], pozo9: [24, 3, 9], llegada10: [24, 3, 10],
  P5: [28, 22, 10], P6: [52, 21, 10], coroEntrada: [52, 36, 10], acolito: [48, 46, 10], hoguera4: [25, 41, 10], pozo10: [28, 48, 10], llegada11: [28, 48, 11],
  P7: [28, 33, 11], camaraEntrada: [28, 27, 11], farero: [28, 15, 11], salida: [28, 25, 11],
}
const BARRERAS: Record<string, Pt[]> = {
  puestos: [[27, 15, 8], [27, 16, 8], [27, 17, 8], [27, 18, 8], [27, 19, 8]],   // P1 + P2 → J1 (se cierra al pelear)
  relevo8: [[53, 10, 8], [53, 11, 8], [53, 12, 8], [53, 13, 8], [53, 14, 8]],     // J1 → pozo
  rueda: [[13, 29, 9], [14, 29, 9], [15, 29, 9], [16, 29, 9], [17, 29, 9]],       // P3 + P4 → J2
  salidaRueda: [[13, 5, 9], [14, 5, 9], [15, 5, 9], [16, 5, 9], [17, 5, 9]],       // J2 → capilla
  coro: [[50, 32, 10], [51, 32, 10], [52, 32, 10], [53, 32, 10], [54, 32, 10]],   // P5 + P6 → J3
  relevo10: [[34, 42, 10], [34, 43, 10], [34, 44, 10], [34, 45, 10], [34, 46, 10]], // J3 → pozo
  camara: [[26, 29, 11], [27, 29, 11], [28, 29, 11], [29, 29, 11], [30, 29, 11]], // P7 → J4
}
const ARENAS: Record<string, [R, number]> = { guardianes: [PUESTOS, 8], braseros: [[5, 7, 25, 27], 9], acolito: [CORO, 10], farero: [CAMARA, 11] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Centinela del Faro', [29, 37, 8]], ['Centinela del Faro', [33, 37, 8]], ['Ballestero del Faro', [29, 41, 8]], ['Ballestero del Faro', [33, 41, 8]], ['Capellan del Faro', [31, 42, 8]]],
  P2: [['Centinela del Faro', [11, 15, 8]], ['Centinela del Faro', [15, 15, 8]], ['Mastin de Brasa', [11, 19, 8]], ['Mastin de Brasa', [15, 19, 8]], ['Capellan del Faro', [13, 21, 8]]],
  P3: [['Portalampara', [51, 32, 9]], ['Portalampara', [55, 32, 9]], ['Centinela del Faro', [51, 36, 9]], ['Ballestero del Faro', [55, 36, 9]], ['Capellan del Faro', [53, 38, 9]]],
  P4: [['Centinela del Faro', [28, 34, 9]], ['Mastin de Brasa', [32, 34, 9]], ['Mastin de Brasa', [28, 38, 9]], ['Portalampara', [32, 38, 9]], ['Capellan del Faro', [30, 40, 9]]],
  P5: [['Corista de Ceniza', [26, 20, 10]], ['Corista de Ceniza', [30, 20, 10]], ['Centinela del Faro', [26, 24, 10]], ['Centinela del Faro', [30, 24, 10]], ['Capellan del Faro', [28, 26, 10]]],
  P6: [['Corista de Ceniza', [50, 19, 10]], ['Mastin de Brasa', [54, 19, 10]], ['Ballestero del Faro', [50, 23, 10]], ['Portalampara', [54, 23, 10]], ['Capellan del Faro', [52, 25, 10]]],
  P7: [['Centinela del Faro', [26, 32, 11]], ['Centinela del Faro', [30, 32, 11]], ['Corista de Ceniza', [24, 34, 11]], ['Corista de Ceniza', [32, 34, 11]], ['Capellan del Faro', [28, 35, 11]]],
}

// J2: los siete braseros en círculo (radio 7) y sus dos losas cada uno, hacia el centro; los reavivables (4 de 7) tienen losa
// de oro (orange tiled floor), los otros tres, ornamentada oscura
const BRASEROS9: Pt[] = [], LOSAS9: Pt[][] = [], REAVIVA = [0, 2, 4, 5]
for (let k = 0; k < 7; k++) {
  const a = -Math.PI / 2 + 2 * Math.PI * k / 7
  const bx = Math.round(RUEDA_C[0] + 7 * Math.cos(a)), by = Math.round(RUEDA_C[1] + 7 * Math.sin(a))
  BRASEROS9.push([bx, by, 9])
  // las dos casillas de radio 5-6 más cerca del brasero (sin repetir), hacia dentro
  const cand: [number, number, number][] = []
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
    const x = bx + dx, y = by + dy, r = Math.hypot(x - RUEDA_C[0], y - RUEDA_C[1])
    if ((dx || dy) && r < 6.6 && r > 4.4) cand.push([x, y, Math.hypot(dx, dy)])
  }
  cand.sort((p, q) => p[2] - q[2])
  LOSAS9.push(cand.slice(0, 2).map(([x, y]) => [x, y, 9] as Pt))
}
// J4: cuatro braseros en las esquinas de la Cámara (a 2 del borde) con dos losas cada uno, hacia dentro; dos sitios de torre
const BRASEROS11: Pt[] = [[18, 12, 11], [38, 12, 11], [18, 26, 11], [38, 26, 11]]
const LOSAS11: Pt[][] = BRASEROS11.map(([x, y]) => { const sx = x < 28 ? 1 : -1, sy = y < 19 ? 1 : -1; return [[x + sx, y, 11], [x, y + sy, 11]] as Pt[] })
const TORRES11: Pt[] = [[21, 19, 11], [35, 19, 11], [28, 23, 11], [28, 12, 11]]
// adds: Tizones del J3 (bordes del coro), Acólitos Apagadores del J2 (borde de la Rueda), puntos de spawn
const ADDS: Record<string, Pt[]> = {
  tizones: [[37, 36, 10], [59, 36, 10], [37, 52, 10], [59, 52, 10], [48, 36, 10], [48, 52, 10]],
  apagadores: [[15, 8, 9], [24, 17, 9], [15, 26, 9], [6, 17, 9], [22, 11, 9], [8, 23, 9]],
  farero: [[17, 11, 11], [39, 11, 11], [17, 27, 11], [39, 27, 11]],
}

// ── Construcción ──────────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
C.circulo(9, 'la Rueda de los Siete Braseros', RUEDA_C[0], RUEDA_C[1], RUEDA_R, 'basalt floor')
// muros: toda casilla vacía pegada a la plantilla (8 vecinos)
for (const z of [8, 9, 10, 11]) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, 'stone wall', x, y, x, y) }
}
const quiero = new Set(C.pisable)
C.cerrarSuelos({ 8: 'stone floor', 9: 'stone floor', 10: 'stone floor', 11: 'stone floor' })
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
// pozos: agujeros sin vuelta (D23) entre pisos
for (const p of [P.pozo8, P.pozo9, P.pozo10]) C.sueloUnico(...p, 385)

// ── Losas y braseros (mecánicas: deben pisarse) ───────────────────────────────────────────────────────────────────
const oro = reg.pickRandomItem(gb('orange tiled floor')), oscura = reg.pickRandomItem(gb('ornamented stone floor 2')), negra = reg.pickRandomItem(gb('ornamented stone floor 1'))
const marcar = (p: Pt, id: number, que: string) => { if (!C.pisable.has(p.join(','))) throw new Error(`${que} ${p}: no se pisa`); C.sueloUnico(...p, id); C.suma(que) }
BRASEROS9.forEach((b, k) => { for (const l of LOSAS9[k]) marcar(l, REAVIVA.includes(k) ? oro : oscura, 'losas de la Rueda') })
for (const l of LOSAS11) for (const p of l) marcar(p, oro, 'losas de la Cámara')
for (const p of [P.puestoOeste, P.puestoEste]) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) marcar([p[0] + dx, p[1] + dy, 8], negra, 'puestos')

// ── Decoración ────────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar(P[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada9, P.llegada10, P.llegada11, P.pozo8, P.pozo9, P.pozo10, P.salida, P.puestosEntrada, P.ruedaEntrada, P.coroEntrada, P.camaraEntrada]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of ADDS[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3, P.hoguera4]) C.reservar(p, 0)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252], [P.hoguera4, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// braseros (encendidos en la plantilla: coal basin 2110; Lua los apaga a 2114)
for (const p of [...BRASEROS9, ...BRASEROS11]) { if (!C.pisable.has(p.join(','))) throw new Error(`brasero ${p}: no se pisa`); C.reservado.delete(p.join(',')); C.poner(...p, 2110); C.pisable.delete(p.join(',')); C.suma('braseros') }
// hitos de cada llegada (D31)
C.deco(33, 56, 8, 2114, 'set-piece'); C.deco(34, 56, 8, 2140, 'set-piece')
HITOS.push(['entrada', [33, 56, 8], 'el brasero frío del primer turno: «aquí empezó a pagarla uno»'])
C.deco(61, 13, 9, 1992, 'set-piece'); HITOS.push(['llegada9', [61, 13, 9], 'el sarcófago del primer relevo'])
C.deco(31, 3, 10, 28008, 'set-piece'); C.deco(25, 3, 10, 28008, 'set-piece'); HITOS.push(['llegada10', [31, 3, 10], 'las columnas torcidas del coro'])
C.deco(31, 45, 11, 2049, 'set-piece'); HITOS.push(['llegada11', [31, 45, 11], 'el pedestal vacío de la primera lente'])
// salpicado
C.salpicar(8, GUARDIA, 0.05, [2140, 3134, 17679, 1856], 'guardia', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(8, ARMERIA, 0.06, [2525, 3134, 10336, 2742], 'armeria', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
C.salpicar(8, RELEVO8, 0.05, [2140, 1856], 'relevo', (x, y) => Math.abs(x - P.pozo8[0]) + Math.abs(y - P.pozo8[1]) > 1)
C.salpicar(9, LAMPARAS, 0.05, [2140, 3134, 1855, 17679], 'lamparas', (x, y) => Math.abs(x - P.P3[0]) + Math.abs(y - P.P3[1]) > 3)
C.salpicar(9, MECHAS, 0.06, [2140, 2525, 3134], 'mechas', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
C.salpicar(9, CAPILLA9, 0.05, [2140, 1856], 'capilla', (x, y) => Math.abs(x - P.pozo9[0]) + Math.abs(y - P.pozo9[1]) > 1)
C.salpicar(10, CORO_N, 0.05, [2140, 3134, 10336], 'nave', (x, y) => Math.abs(x - P.P5[0]) + Math.abs(y - P.P5[1]) > 3)
C.salpicar(10, SACRISTIA, 0.06, [2525, 2140, 1857], 'sacristia', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 3)
C.salpicar(10, RELEVO10, 0.05, [2140, 10336], 'cripta', (x, y) => Math.abs(x - P.pozo10[0]) + Math.abs(y - P.pozo10[1]) > 1)
C.salpicar(11, ANTECAMARA, 0.05, [2140, 3134], 'antecamara', (x, y) => Math.abs(x - P.P7[0]) + Math.abs(y - P.P7[1]) > 3)
// fuera de las arenas, en el muro: pedestales con el jefe (el cliente los ve al entrar)
C.decoFuera(40, PUESTOS[1] - 1, 8, 2049); C.decoFuera(48, CORO[1] - 1, 10, 2049); C.decoFuera(28, CAMARA[1] - 1, 11, 2049)
// antorchas de muro: las de las llegadas arden; las demás se encienden al limpiar cada tramo (inst:encender)
const tea = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  for (const d of [0, 1, -1, 2, -2, 3, -3]) {
    for (const [a, b] of [[x, y + d], [x + d, y]]) {
      if (C.muro.has(`${a},${b},${z}`) && (C.pisable.has(`${a},${b + 1},${z}`) || C.pisable.has(`${a + 1},${b},${z}`)) && !T(a, b, z)!.items.some((i: any) => [2928, 2929, 2930, 2931].includes(i.id))) { C.antorcha(a, b, z, encendida, grupo); return }
    }
  }
  throw new Error(`sin muro para la antorcha cerca de (${x},${y},${z})`)
}
tea(27, 52, 8, true); tea(36, 52, 8, true); tea(55, 6, 9, true); tea(24, 0, 10, true); tea(25, 42, 11, true)
for (const [x, y] of [[24, 32], [38, 32], [21, 38], [6, 11], [18, 11]]) tea(x, y, 8, false, 's1')
for (const [x, y] of [[32, 2], [44, 2], [27, 14], [28, 2]]) tea(x, y, 8, false, 'puestos')
for (const [x, y] of [[46, 27], [58, 27], [27, 28], [34, 28]]) tea(x, y, 9, false, 's2')
for (const [x, y] of [[21, 16], [37, 16], [47, 13], [57, 13]]) tea(x, y, 10, false, 's3')
for (const [x, y] of [[38, 34], [58, 34], [44, 34]]) tea(x, y, 10, false, 'coro')
for (const [x, y] of [[22, 29], [34, 29], [18, 9], [38, 9]]) tea(x, y, 11, false, 's4')
C.fin()

// ── Comprobaciones ────────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['llegada9', P.llegada9], ['llegada10', P.llegada10], ['llegada11', P.llegada11]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.puestosEntrada, P.custodioSiniestro, [56, 12, 8], P.pozo8, P.llegada9, P.P3, P.P4, P.ruedaEntrada, P.rueda,
  [15, 3, 9], P.pozo9, P.llegada10, P.P5, P.P6, P.coroEntrada, P.acolito, [30, 44, 10], P.pozo10, P.llegada11, P.P7, P.camaraEntrada, P.farero]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS: {}, LLEGADAS, RUTA,
  JEFES: { Guardianes: P.custodioDiestro, Acolito: P.acolito, Farero: P.farero },
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'hoguera4', 'pozo8', 'pozo9', 'pozo10'],
  cerradoNoLlega: [P.custodioDiestro, P.llegada9, P.rueda, P.llegada10, P.acolito, P.llegada11, P.farero],
  secciones: [[P.llegada9, [P.rueda, P.llegada10]], [P.llegada10, [P.acolito, P.llegada11]], [P.llegada11, [P.farero]]],
  limites: { trans: [3000, 6000], pasos: [300, 800] },
})
// Arenas de raid (plan §4): 25 × 19 útil (o círculo de 21), entrada a ≥ 8 del jefe, todo aviso a ≤ 7 × 5 de quien lo cubre
for (const [n, [rr, z]] of Object.entries(ARENAS)) {
  let util = 0; for (let y = rr[1]; y <= rr[3]; y++) for (let x = rr[0]; x <= rr[2]; x++) if (r.transitable(x, y, z, true)) util++
  r.informe.push(`arena de raid ${n}: ${rr[2] - rr[0] + 1} × ${rr[3] - rr[1] + 1}, ${util} casillas útiles`)
  if (util < 300) r.fallos.push(`arena ${n}: solo ${util} casillas útiles (< 300 para 10)`)
}
for (const [n, e, j] of [['guardianes', P.puestosEntrada, P.custodioSiniestro], ['braseros', P.ruedaEntrada, P.rueda], ['acolito', P.coroEntrada, P.acolito], ['farero', P.camaraEntrada, P.farero]] as [string, Pt, Pt][]) {
  const d = Math.max(Math.abs(e[0] - j[0]), Math.abs(e[1] - j[1])); r.informe.push(`entrada → jefe ${n}: ${d}`); if (d < 6) r.fallos.push(`entrada de ${n} a ${d} del jefe (< 6)`)
}
for (const l of [...LOSAS9.flat(), ...LOSAS11.flat(), ...TORRES11]) if (!r.transitable(l[0], l[1], l[2], true)) r.fallos.push(`losa o torre ${l}: no se pisa`)
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: C.LADO, pisos: [8, 11], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  rueda: { x: RUEDA_C[0], y: RUEDA_C[1], z: 9, r: RUEDA_R },
  braseros9: BRASEROS9.map(pt), losas9: LOSAS9.map(l => l.map(pt)), reaviva9: REAVIVA.map(k => k + 1),
  braseros11: BRASEROS11.map(pt), losas11: LOSAS11.map(l => l.map(pt)), torres11: TORRES11.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'FareroPlano', generador: 'tools/map-editor/scripts/construir_raid_farero.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
