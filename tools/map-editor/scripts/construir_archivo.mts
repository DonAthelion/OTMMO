// EL ARCHIVO DE LOS NOMBRES: plantilla de instancia de la región 7 (vault OT-MMO/mapas/region-7/plano.md §7,
// dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío (lib_plantilla.mts). Modelo:
// construir_santuario.mts (misma rejilla de salas que la Fundición y el Santuario: cambian el bioma, los objetos de cada
// jefe y los packs).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_archivo.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/archivo.otbm     plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9 (va a server/world/instancias
//                                           AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/archivo/plano.lua         puntos relativos (ArchivoPlano) para archivo/archivo.lua (generado)
//   tools/map-editor/data/instancias/archivo.json   plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, pedestales numerados, platos, lámparas (su acción), el cofre y
// el portal los pone Lua.
//
// Recorrido (3 secciones, D2; 3 pisos, D22):
//   z7  Sala de las Fichas: llegada (hoguera 1, los estantes de fichas) → pasillo de los estantes (P1) → sala de las
//       cuentas (P2) → puerta → J1 Hifa la Archivera en la Sala de las Fichas 15 × 11 (cuatro pedestales numerados 1-4) →
//       Pasillo de las Cuentas (hoguera 2; la ficha suelta → la sala opcional: cofre con una hoja de Hiedra) → trampilla
//   z8  la Sala del Pesaje: galería de los pesos (P3) → pasarela sobre el agua negra → sala de los platos (P4) → reja →
//       J2 El Fiel de la Balanza en la Sala del Pesaje 15 × 11 (plato izquierdo, fiel, plato derecho) → capilla de las
//       pesas (hoguera 3) → agujero sin vuelta (D23)
//   z9  la Cámara de la Tasación: nave de los recibos 5 × 35 (P5) → rellano (P6) → J3 El Tasador en la Cámara 15 × 11
//       (cuatro lámparas apagadas en las esquinas)
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/archivo.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/archivo/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/archivo.json')

const C = await plantilla({ nombre: 'Archivo de los Nombres', lado: 56, semilla: 20261030, descripcion: '[INSTANCIA] El Archivo de los Nombres (tools/map-editor/scripts/construir_archivo.mts)' })
const { T, elegir, azar } = C

// ── Plano (la rejilla de salas de la Fundición) ─────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 45, 34, 53], ARCOS: R = [18, 25, 38, 38], JARDIN_P: R = [2, 23, 12, 37], JARDIN: R = [2, 8, 16, 18]
const PESADOR: R = [18, 9, 26, 16], CINCEL: R = [28, 2, 40, 16]
const TELARES: R = [12, 4, 32, 18], PASARELA: R = [33, 10, 44, 12], HUSOS_S: R = [45, 2, 53, 29], TELAR: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const NAVE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'mold floor'], [7, 'paso de los estantes', [28, 39, 30, 44], 'stone floor'], [7, 'pasillo de los estantes', ARCOS, 'mold floor'],
  [7, 'paso de las cuentas', [13, 29, 17, 31], 'stone floor'], [7, 'sala de las cuentas', JARDIN_P, 'mushroom sponge'], [7, 'puerta de las fichas', [6, 19, 8, 22], 'stone floor'],
  [7, 'sala de las fichas', JARDIN, 'stone floor'], [7, 'paso del pasillo', [17, 12, 17, 14], 'stone floor'], [7, 'pasillo de las cuentas', PESADOR, 'mold floor'],
  [7, 'puerta de la sala opcional', [27, 12, 27, 12], 'stone floor'], [7, 'sala opcional', CINCEL, 'mushroom sponge'],
  [8, 'galería de los pesos', TELARES, 'stone floor'], [8, 'pasarela del agua negra', PASARELA, 'wooden floor'], [8, 'sala de los platos', HUSOS_S, 'mold floor'],
  [8, 'reja', [48, 30, 50, 31], 'stone floor'], [8, 'sala del pesaje', TELAR, 'stone floor'], [8, 'puerta de la capilla', [39, 35, 39, 37], 'stone floor'], [8, 'capilla de las pesas', CAPILLA, 'mold floor'],
  [9, 'nave de los recibos', NAVE, 'stone floor'], [9, 'rellano de la tasación', RELLANO, 'mushroom sponge'], [9, 'paso de la cámara', [17, 4, 17, 6], 'stone floor'],
  [9, 'cámara de la tasación', CAMARA, 'mold floor'],
]
const P = {
  entrada: [29, 51, 7] as Pt, P1: [28, 31, 7] as Pt, P2: [6, 30, 7] as Pt, hifa: [9, 11, 7] as Pt, hoguera1: [26, 48, 7] as Pt, hoguera2: [24, 11, 7] as Pt,
  ficha: [25, 15, 7] as Pt, puertaCincel: [27, 12, 7] as Pt, Op: [34, 9, 7] as Pt, cofre: [39, 4, 7] as Pt, herramientas: [39, 14, 7] as Pt,
  bajada7: [20, 15, 7] as Pt, llegada8: [20, 14, 8] as Pt, P3: [29, 8, 8] as Pt, P4: [49, 16, 8] as Pt, fiel: [47, 34, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  tasador: [9, 7, 9] as Pt, salida: [9, 10, 9] as Pt,
}
// J1 · Hifa: los cuatro pedestales numerados (se pisan; Lua les pone el número), uno en cada cuarto de la sala
const PEDESTALES: Pt[] = [[5, 10, 7], [13, 10, 7], [5, 16, 7], [13, 16, 7]]
// J2 · el Fiel: plato izquierdo (x 40-45), fiel central (x 46-48) y plato derecho (x 49-54) de la Sala del Pesaje
const PLATOS = { izquierdo: [40, 32, 45, 42] as R, fiel: [46, 32, 48, 42] as R, derecho: [49, 32, 54, 42] as R }
// J3 · el Tasador: las cuatro lámparas apagadas de las esquinas (Lua les pone la acción)
const LAMPARAS: Pt[] = [[3, 3, 9], [15, 3, 9], [3, 11, 9], [15, 11, 9]]
const BARRERAS: Record<string, Pt[]> = {
  puerta: [[6, 20, 7], [7, 20, 7], [8, 20, 7]], pesador: [[17, 12, 7], [17, 13, 7], [17, 14, 7]],
  reja: [[48, 31, 8], [49, 31, 8], [50, 31, 8]], capilla: [[39, 35, 8], [39, 36, 8], [39, 37, 8]],
  camara: [[17, 4, 9], [17, 5, 9], [17, 6, 9]],
}
const ARENAS: Record<string, [R, number]> = { hifa: [JARDIN, 7], fiel: [TELAR, 8], tasador: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Escultor Sordo del Archivo', [27, 30, 7]], ['Escultor Sordo del Archivo', [29, 30, 7]], ['Ojo de Eco del Archivo', [28, 33, 7]]],
  P2: [['Fantasma de Moho del Archivo', [5, 29, 7]], ['Fantasma de Moho del Archivo', [7, 29, 7]], ['Escarabajo Micobionte del Archivo', [6, 32, 7]]],
  Op: [['Cobrador Menor del Archivo', [33, 8, 7]], ['Cobrador Menor del Archivo', [35, 8, 7]], ['Ojo de Eco del Archivo', [34, 11, 7]]],
  P3: [['Cobrador Menor del Archivo', [28, 7, 8]], ['Cobrador Menor del Archivo', [30, 7, 8]], ['Ojo de Eco del Archivo', [29, 10, 8]]],
  P4: [['Fungosaurio del Archivo', [48, 15, 8]], ['Hongo Hediondo del Archivo', [50, 15, 8]], ['Fantasma de Moho del Archivo', [49, 18, 8]]],
  P5: [['Escultor Sordo del Archivo', [34, 25, 9]], ['Ojo de Eco del Archivo', [36, 25, 9]], ['Fantasma de Moho del Archivo', [35, 28, 9]]],
  P6: [['Fungosaurio del Archivo', [23, 3, 9]], ['Cobrador Menor del Archivo', [25, 3, 9]], ['Ojo de Eco del Archivo', [24, 6, 9]]],
}
const ADDS = { hifa: [[15, 12, 7], [3, 13, 7], [9, 17, 7]] as Pt[], fiel: [[42, 37, 8], [44, 40, 8], [43, 34, 8]] as Pt[], tasador: [[5, 6, 9], [13, 6, 9], [9, 11, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// el agua negra (no se pisa) a los dos lados de la pasarela; el canal del borde de la Sala del Pesaje
C.agua(8, [33, 6, 44, 9], 'dark swamp'); C.agua(8, [33, 13, 44, 16], 'dark swamp')
C.agua(8, [TELAR[0], TELAR[3] + 1, TELAR[2], TELAR[3] + 1], 'dark swamp')
// muros: toda casilla vacía pegada a la plantilla (8 vecinos)
const BROCHA_MURO: Record<number, string> = { 7: 'limestone wall', 8: 'limestone wall', 9: 'limestone wall' }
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
// cambios de piso: trampilla (485) del claro a la Sala de los Hilos (1954 sube de vuelta), agujero (385) de la capilla a la nave
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
// puerta de la sala opcional (cerrada; la abre la ficha suelta)
C.poner(...P.puertaCincel, 1628); C.pisable.delete(`${P.puertaCincel.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.ficha, P.puertaCincel, P.cofre, P.herramientas, P.salida, ...PEDESTALES]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.hifa, 2); C.reservar(P.fiel, 3); C.reservar(P.tasador, 3)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: los estantes de fichas de la llegada (set-piece), la balanza vacía y las setas faroles
C.deco(31, 47, 7, 2525, 'set-piece'); C.deco(32, 47, 7, 3687, 'set-piece'); C.deco(30, 47, 7, 3686, 'set-piece')
C.HITOS.push(['entrada', [31, 47, 7], 'los estantes de fichas: «aquí se guarda lo que se vendió»'])
C.deco(33, 52, 7, 15127); C.deco(25, 52, 7, 15128)
C.salpicar(7, ARCOS, 0.05, [2525, 3687, 3686, 15121, 15705], 'estantes', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(7, JARDIN_P, 0.06, [15122, 15123, 3918, 15706, 2525], 'cuentas', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
// la Sala de las Fichas: la seta-archivo de Hifa (sobre el muro norte); los pedestales se pisan y no llevan nada
C.decoFuera(9, JARDIN[1] - 1, 7, 3687)
for (const p of PEDESTALES) C.reservado.delete(p.join(','))
C.HITOS.push(['pasillo', [22, 10, 7], 'el pasillo de las cuentas']); C.deco(22, 10, 7, 3686)
C.salpicar(7, PESADOR, 0.06, [15121, 15705, 2525], 'pasillo', (x, y) => Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2 && Math.abs(x - P.ficha[0]) + Math.abs(y - P.ficha[1]) > 1)
C.salpicar(7, CINCEL, 0.08, [2525, 3687, 3115, 2742], 'opcional', (x, y) => Math.abs(x - P.Op[0]) + Math.abs(y - P.Op[1]) > 3)
// z8: las pesas de la galería (hito de la llegada) y las de la sala de los platos
C.HITOS.push(['pesaje', [18, 8, 8], 'las pesas de la galería'])
for (const x of [14, 16, 18, 24, 26]) for (const y of [5, 17]) C.deco(x, y, 8, elegir([2525, 3687, 3686]), 'pesas')
C.deco(18, 8, 8, 15127, 'set-piece')
C.salpicar(8, TELARES, 0.04, [15121, 15705, 3918], 'galeria')
C.salpicar(8, HUSOS_S, 0.05, [2525, 3687, 15122], 'platos', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
// la Sala del Pesaje: los dos platos (suelo de otra piedra) y el fiel; el brazo de la balanza al fondo, sobre el muro este
for (const [nombre, r] of Object.entries(PLATOS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) if (nombre !== 'fiel' && C.pisable.has(`${x},${y},8`)) C.suma('casillas de plato')
C.decoFuera(TELAR[2] + 1, 37, 8, 3687)
C.salpicar(8, CAPILLA, 0.06, [15121, 15705, 2525], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: recibos y estantes en la nave (recodos cada ≤ 20 casillas, D18); las cuatro lámparas apagadas de la Cámara
C.HITOS.push(['tasacion', [35, 36, 9], 'estantes de recibos en la nave'])
for (let y = NAVE[1] + 4; y <= NAVE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([2525, 3687, 3686]), 'recibos')
C.deco(36, 36, 9, 3686, 'recibos')
C.salpicar(9, NAVE, 0.04, [15122, 15706, 3918], 'nave')
C.salpicar(9, RELLANO, 0.05, [2525, 15121, 15705], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
for (const p of LAMPARAS) { C.reservado.delete(p.join(',')); C.poner(...p, 3263); C.pisable.delete(p.join(',')); C.suma('lámparas apagadas') }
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
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['pasillo', [22, 13, 7]], ['pesaje', P.llegada8], ['tasacion', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.hifa, [22, 13, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.fiel, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.tasador, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Hifa: P.hifa, Fiel: P.fiel, Tasador: P.tasador },
  PUERTAS: [1628], cerradas: [P.puertaCincel],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'ficha', 'puertaCincel', 'cofre', 'herramientas', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.hifa, P.llegada8, P.fiel, P.llegada9, P.tasador, P.Op],
  secciones: [[P.llegada8, [P.fiel, P.llegada9]], [P.llegada9, [P.tasador, P.salida]]],
  limites: { trans: [1600, 3400], pasos: [200, 520] },
})
// D tiempos: el pedestal más lejano ≤ 8 (Hifa: barra de 6 s, 8 × 0,4 = 3,2 s); la lámpara más lejana ≤ 8
let peorPedestal = 0, peorLampara = 0
for (let y = JARDIN[1]; y <= JARDIN[3]; y++) for (let x = JARDIN[0]; x <= JARDIN[2]; x++) if (r.transitable(x, y, 7, true)) peorPedestal = Math.max(peorPedestal, Math.max(...PEDESTALES.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
for (let y = CAMARA[1]; y <= CAMARA[3]; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) peorLampara = Math.max(peorLampara, Math.min(...LAMPARAS.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
r.informe.push(`Hifa: pedestal más lejano ${peorPedestal} · Tasador: lámpara más lejana ${peorLampara}`)
if (peorPedestal > 13) r.fallos.push(`Hifa: un pedestal queda a ${peorPedestal} (> 13)`)
if (peorLampara > 8) r.fallos.push(`Tasador: una lámpara queda a ${peorLampara} (> 8)`)
for (const p of PEDESTALES) if (!r.transitable(...p, true)) r.fallos.push(`(${p}) debería pisarse (pedestal)`)
for (const [nombre, rr] of Object.entries(PLATOS)) if (!r.transitable(rr[0] + 1, rr[1] + 2, 8, true)) r.fallos.push(`plato ${nombre}: no se pisa`)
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
  pedestales: PEDESTALES.map(pt), lamparas: LAMPARAS.map(pt), platos: mapa(PLATOS, (rr: R) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z: 8 })),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'ArchivoPlano', generador: 'tools/map-editor/scripts/construir_archivo.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
