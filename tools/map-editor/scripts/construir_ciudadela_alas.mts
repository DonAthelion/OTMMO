// CIUDADELA DEL FARO MUERTO · alas 2, 3 y 4 (raid de 20, índice 130). Diseño: vault OT-MMO/raids/ciudadela.md.
// La 1 (La Escollera) tiene su propio script (construir_ciudadela_escollera.mts, el molde de este). Cada ala es su propia
// plantilla de 64 × 64 (Instancias.registrar no admite más) y se pasa a la siguiente por un portal; se sube por rampas.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_ciudadela_alas.mts --ala claustro|torre|linterna [--seco]
//
// Escribe (salvo --seco): server/world/instancias/ciudadela_<ala>.otbm, server/scripts/raid/ciudadela_<ala>_plano.lua
// (Ciudadela<Ala>Plano, generado) y tools/map-editor/data/instancias/ciudadela_<ala>.json.
// Solo suelo, muros y deco fija: monstruos, barreras, espejos, estatuas, sellos y portales los pone Lua.
//   claustro  z6 llegada → patio → galería (P1) → J4 la Hermana Cenicienta en la Nave → relevo → rampa
//             z5 llegada → claustro alto (P2) → J5 el Tribunal → galería (P3) → J6 el Archivista en la Biblioteca → salida
//   torre     z5 llegada → antesala (P1) → J7 El Coro (redonda, nueve estatuas) → relevo → rampa
//             z4 llegada → sala (P2) → J8 El Heraldo de Brasa (redonda) → relevo → rampa
//             z3 llegada → sala (P3) → J9 La Bestia (cumbre redonda; las escaleras del anillo las pone Lua) → salida
//   linterna  z2 llegada → antesala (P1) → J10 el Custodio de Lentes → J11 la Madre del Cónclave → relevo → rampa
//             z1 llegada → J12 El Faro Muerto en la Linterna (redonda; cuatro sellos; la lente en el centro)
import path from 'node:path'
import { plantilla, RAIZ, pt, mapa, reg, gb, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const ALA = arg('--ala') ?? ''
const SECO = process.argv.includes('--seco')

type Ala = {
  titulo: string; semilla: number; pisos: number[]
  salas: [number, string, R, string][]; circulos?: [number, string, number, number, number, string][]
  huecos?: [number, number, number, number][]   // z, cx, cy, r: núcleo macizo dentro de un círculo (el fuste del faro)
  P: Record<string, Pt>; barreras: Record<string, Pt[]>; arenas: Record<string, [R, number]>; packs: Record<string, [string, Pt][]>
  adds: Record<string, Pt[]>; mecanicas: Record<string, Pt[]>; losas?: [string, Pt[]][]
  rampas: Pt[]; hogueras: Pt[]; hitos: [string, Pt, number, string][]
  llegadas: [string, Pt][]; ruta: Pt[]; jefes: Record<string, Pt>; entradas: [string, Pt, Pt][]
  cerradoNoLlega: Pt[]; secciones: [Pt, Pt[]][]; salpicar: [number, R, number[], string, Pt][]
}

const C1 = 'gray stone tiles', OSC = 'dark stone floor', TIL = 'dark tiled stone floor'
const P5 = (n: string, a: Pt, b: Pt, c: Pt, d: Pt, e: Pt, m: string[]): [string, Pt][] => [[m[0], a], [m[0], b], [m[1], c], [m[2], d], [m[3], e]]
const MONJES = ['Acolito de Ceniza', 'Penitente del Conclave', 'Verdugo del Conclave', 'Confesor del Conclave']
const TORRE = ['Corista Sin Voz', 'Centinela de Ceniza', 'Mastin de Brea', 'Confesor del Conclave']
const CUMBRE = ['Custodio Menor', 'Centinela de Ceniza', 'Verdugo del Conclave', 'Confesor del Conclave']

const ALAS: Record<string, Ala> = {
  claustro: {
    titulo: 'El Claustro de Ceniza', semilla: 20261104, pisos: [5, 6],
    salas: [
      [6, 'llegada al Claustro', [26, 55, 37, 62], OSC], [6, 'paso al patio', [29, 47, 34, 54], C1], [6, 'patio de ceniza', [22, 30, 41, 46], 'dark cobblestone'],
      [6, 'paso a la galería', [20, 36, 21, 40], C1], [6, 'galería oeste', [2, 30, 19, 46], TIL], [6, 'puerta de la nave', [8, 26, 13, 29], C1],
      [6, 'nave de la Hermana', [2, 1, 38, 25], 'black marble floor'], [6, 'puerta del relevo', [39, 10, 43, 14], C1], [6, 'relevo de la nave', [44, 4, 62, 22], OSC],
      [5, 'llegada al claustro alto', [44, 1, 62, 10], OSC], [5, 'claustro alto', [40, 11, 62, 24], TIL], [5, 'puerta del Tribunal', [32, 14, 39, 18], C1],
      [5, 'sala del Tribunal', [1, 1, 31, 27], 'basalt floor'], [5, 'salida del Tribunal', [12, 28, 17, 31], C1], [5, 'galería de los copistas', [2, 32, 40, 38], TIL],
      [5, 'puerta de la Biblioteca', [18, 39, 23, 39], C1], [5, 'biblioteca del Archivista', [2, 40, 44, 62], 'dark parquet floor'],
      [5, 'puerta de la salida', [45, 52, 47, 56], C1], [5, 'salida a la Torre', [48, 46, 62, 62], OSC],
    ],
    P: {
      entrada: [31, 60, 6], P1: [10, 38, 6], naveEntrada: [10, 25, 6], hermana: [20, 10, 6], rampa6: [52, 6, 6], llegada5: [52, 4, 5],
      P2: [51, 18, 5], tribunalEntrada: [31, 16, 5], tribunal: [16, 12, 5], P3: [21, 35, 5], archivoEntrada: [20, 40, 5], archivista: [23, 53, 5],
      salida: [55, 54, 5], portal: [58, 50, 5],
    },
    barreras: {
      nave: [[8, 27, 6], [9, 27, 6], [10, 27, 6], [11, 27, 6], [12, 27, 6], [13, 27, 6]], relevo6: [[40, 10, 6], [40, 11, 6], [40, 12, 6], [40, 13, 6], [40, 14, 6]],
      tribunal: [[35, 14, 5], [35, 15, 5], [35, 16, 5], [35, 17, 5], [35, 18, 5]], salidaTribunal: [[12, 29, 5], [13, 29, 5], [14, 29, 5], [15, 29, 5], [16, 29, 5], [17, 29, 5]],
      archivo: [[18, 39, 5], [19, 39, 5], [20, 39, 5], [21, 39, 5], [22, 39, 5], [23, 39, 5]], salida: [[46, 52, 5], [46, 53, 5], [46, 54, 5], [46, 55, 5], [46, 56, 5]],
    },
    arenas: { hermana: [[2, 1, 38, 25], 6], tribunal: [[1, 1, 31, 27], 5], archivista: [[2, 40, 44, 62], 5] },
    packs: {
      P1: P5('P1', [7, 35, 6], [13, 35, 6], [7, 41, 6], [13, 41, 6], [10, 43, 6], MONJES),
      P2: P5('P2', [48, 15, 5], [54, 15, 5], [48, 21, 5], [54, 21, 5], [51, 22, 5], MONJES),
      P3: P5('P3', [18, 33, 5], [24, 33, 5], [28, 36, 5], [14, 36, 5], [21, 37, 5], MONJES),
    },
    adds: { acolitos: [[8, 6, 6], [32, 6, 6], [8, 20, 6], [32, 20, 6]] },
    mecanicas: { jueces: [[8, 10, 5], [16, 7, 5], [24, 10, 5]], espejos: [[4, 42, 5], [14, 42, 5], [32, 42, 5], [42, 42, 5], [4, 60, 5], [14, 60, 5], [32, 60, 5], [42, 60, 5]] },
    rampas: [[52, 6, 6]], hogueras: [[28, 58, 6], [32, 40, 6], [58, 8, 5], [58, 58, 5]],
    hitos: [['entrada', [35, 58, 6], 1992, 'el sarcófago del primer custodio que se negó a pagar'], ['llegada5', [47, 3, 5], 2049, 'el atril vacío del último confesor']],
    llegadas: [['entrada', [31, 60, 6]], ['llegada5', [52, 4, 5]]],
    ruta: [[31, 60, 6], [31, 40, 6], [10, 38, 6], [10, 25, 6], [20, 10, 6], [42, 12, 6], [52, 6, 6], [52, 4, 5], [51, 18, 5], [31, 16, 5], [16, 12, 5], [14, 30, 5], [21, 35, 5], [20, 40, 5], [23, 53, 5], [55, 54, 5]],
    jefes: { Hermana: [20, 10, 6], Tribunal: [16, 12, 5], Archivista: [23, 53, 5] },
    entradas: [['hermana', [10, 25, 6], [20, 10, 6]], ['tribunal', [31, 16, 5], [16, 12, 5]], ['archivista', [20, 40, 5], [23, 53, 5]]],
    cerradoNoLlega: [[20, 10, 6], [52, 4, 5], [16, 12, 5], [23, 53, 5], [55, 54, 5]],
    secciones: [[[52, 4, 5], [[16, 12, 5], [23, 53, 5]]]],
    salpicar: [[6, [22, 30, 41, 46], [2140, 1856, 3134], 'patio', [32, 40, 6]], [6, [2, 30, 19, 46], [2140, 10336], 'galeria', [10, 38, 6]], [5, [40, 11, 62, 24], [2140, 2525, 10336], 'claustro', [51, 18, 5]]],
  },
  torre: {
    titulo: 'La Torre de las Nueve Voces', semilla: 20261105, pisos: [3, 5],
    salas: [
      [5, 'llegada a la Torre', [24, 56, 39, 62], OSC], [5, 'escalera de la antesala', [29, 54, 34, 55], C1], [5, 'antesala del Coro', [20, 46, 43, 53], TIL], [5, 'puerta del Coro', [29, 43, 34, 45], C1],
      [5, 'salida del Coro', [9, 22, 13, 26], C1], [5, 'relevo del Coro', [1, 14, 8, 34], OSC],
      [4, 'llegada al Heraldo', [1, 8, 12, 20], OSC], [4, 'sala de las brasas', [1, 21, 14, 40], TIL], [4, 'puerta del Heraldo', [15, 28, 16, 32], C1],
      [4, 'salida del Heraldo', [57, 28, 58, 32], C1], [4, 'relevo del Heraldo', [59, 18, 63, 40], OSC],
      [3, 'llegada a la cumbre', [56, 8, 63, 18], OSC], [3, 'galería de la cumbre', [56, 19, 63, 44], TIL], [3, 'puerta de la cumbre', [53, 30, 55, 34], C1],
      [3, 'puerta de la salida', [3, 30, 5, 34], C1], [3, 'salida al faro', [0, 22, 2, 42], OSC],
    ],
    circulos: [[5, 'El Coro', 32, 24, 18, 'basalt floor'], [4, 'El Heraldo de Brasa', 36, 30, 20, 'black marble floor'], [3, 'la cumbre de la Bestia', 29, 32, 23, 'dark cobblestone']],
    P: {
      entrada: [31, 60, 5], P1: [31, 49, 5], coroEntrada: [31, 42, 5], coro: [32, 24, 5], rampa5: [4, 30, 5], llegada4: [4, 28, 4],
      P2: [7, 36, 4], heraldoEntrada: [16, 30, 4], heraldo: [36, 30, 4], rampa4: [61, 22, 4], llegada3: [61, 20, 3],
      P3: [60, 30, 3], bestiaEntrada: [53, 32, 3], bestia: [29, 32, 3], salida: [1, 32, 3], portal: [1, 25, 3],
    },
    barreras: {
      coro: [[29, 44, 5], [30, 44, 5], [31, 44, 5], [32, 44, 5], [33, 44, 5], [34, 44, 5]], relevo5: [[11, 22, 5], [11, 23, 5], [11, 24, 5], [11, 25, 5], [11, 26, 5]],
      heraldo: [[15, 28, 4], [15, 29, 4], [15, 30, 4], [15, 31, 4], [15, 32, 4]], relevo4: [[58, 28, 4], [58, 29, 4], [58, 30, 4], [58, 31, 4], [58, 32, 4]],
      bestia: [[54, 30, 3], [54, 31, 3], [54, 32, 3], [54, 33, 3], [54, 34, 3]], salida: [[4, 30, 3], [4, 31, 3], [4, 32, 3], [4, 33, 3], [4, 34, 3]],
    },
    arenas: { coro: [[14, 6, 50, 42], 5], heraldo: [[16, 10, 56, 50], 4], bestia: [[6, 9, 52, 55], 3] },
    packs: {
      P1: P5('P1', [26, 48, 5], [36, 48, 5], [26, 51, 5], [36, 51, 5], [31, 52, 5], TORRE),
      P2: P5('P2', [4, 33, 4], [10, 33, 4], [4, 38, 4], [10, 38, 4], [7, 39, 4], TORRE),
      P3: P5('P3', [58, 25, 3], [62, 25, 3], [58, 36, 3], [62, 36, 3], [60, 40, 3], CUMBRE),
    },
    adds: {},
    mecanicas: {
      estatuas: Array.from({ length: 9 }, (_, i) => [Math.round(32 + 14 * Math.cos(i * 2 * Math.PI / 9)), Math.round(24 + 14 * Math.sin(i * 2 * Math.PI / 9)), 5] as Pt),
      escaleras: [[29, 10, 3], [43, 32, 3], [29, 54, 3], [15, 32, 3]],
    },
    rampas: [[4, 30, 5], [61, 22, 4]], hogueras: [[27, 58, 5], [2, 16, 5], [2, 10, 4], [62, 38, 4], [1, 40, 3]],
    hitos: [['entrada', [36, 58, 5], 2049, 'el atril con la partitura de las nueve voces'], ['llegada4', [2, 23, 4], 1992, 'el sarcófago de la voz que calló'], ['llegada3', [63, 17, 3], 2049, 'el pedestal de la campana robada']],
    llegadas: [['entrada', [31, 60, 5]], ['llegada4', [4, 28, 4]], ['llegada3', [61, 20, 3]]],
    ruta: [[31, 60, 5], [31, 49, 5], [31, 42, 5], [32, 24, 5], [11, 24, 5], [4, 30, 5], [4, 28, 4], [7, 36, 4], [16, 30, 4], [36, 30, 4], [58, 30, 4], [61, 22, 4], [61, 20, 3], [60, 30, 3], [53, 32, 3], [29, 32, 3], [4, 32, 3], [1, 32, 3]],
    jefes: { Coro: [32, 24, 5], Heraldo: [36, 30, 4], Bestia: [29, 32, 3] },
    entradas: [['coro', [31, 42, 5], [32, 24, 5]], ['heraldo', [16, 30, 4], [36, 30, 4]], ['bestia', [53, 32, 3], [29, 32, 3]]],
    cerradoNoLlega: [[32, 24, 5], [4, 28, 4], [36, 30, 4], [61, 20, 3], [29, 32, 3], [1, 32, 3]],
    secciones: [[[4, 28, 4], [[36, 30, 4], [61, 20, 3]]], [[61, 20, 3], [[29, 32, 3], [1, 32, 3]]]],
    salpicar: [[5, [20, 46, 43, 53], [2140, 10336], 'antesala', [31, 49, 5]], [4, [1, 21, 14, 40], [2140, 1856], 'brasas', [7, 36, 4]], [3, [56, 19, 63, 44], [2140, 3134], 'galeria', [60, 30, 3]]],
  },
  linterna: {
    titulo: 'La Linterna Apagada', semilla: 20261106, pisos: [1, 2],
    salas: [
      [2, 'llegada a la galería', [24, 56, 39, 62], OSC], [2, 'escalera de la antesala', [29, 54, 34, 55], C1], [2, 'antesala de las lentes', [18, 44, 45, 53], TIL], [2, 'puerta del Custodio', [12, 31, 17, 44], C1],
      [2, 'galería del Custodio', [1, 1, 31, 30], 'black marble floor'], [2, 'paso de la galería', [32, 12, 32, 16], C1], [2, 'galería de la Madre', [33, 1, 62, 30], 'basalt floor'],
      [2, 'bajada de la galería', [55, 31, 59, 33], C1], [2, 'relevo de la Madre', [52, 34, 62, 43], OSC],
      [1, 'llegada a la Linterna', [54, 30, 63, 44], OSC], [1, 'puerta de la Linterna', [50, 35, 53, 39], C1],
    ],
    circulos: [[1, 'la Linterna', 28, 30, 22, 'shiny white marble floor1']],
    huecos: [[1, 28, 30, 2]],
    P: {
      entrada: [31, 60, 2], P1: [31, 48, 2], custodioEntrada: [14, 31, 2], custodio: [16, 14, 2], madreEntrada: [33, 14, 2], madre: [48, 14, 2],
      rampa2: [58, 36, 2], llegada1: [58, 33, 1], faroEntrada: [51, 37, 1], faro: [28, 18, 1],
    },
    barreras: {
      custodio: [[12, 33, 2], [13, 33, 2], [14, 33, 2], [15, 33, 2], [16, 33, 2], [17, 33, 2]], madre: [[32, 12, 2], [32, 13, 2], [32, 14, 2], [32, 15, 2], [32, 16, 2]],
      relevo2: [[55, 32, 2], [56, 32, 2], [57, 32, 2], [58, 32, 2], [59, 32, 2]], faro: [[52, 35, 1], [52, 36, 1], [52, 37, 1], [52, 38, 1], [52, 39, 1]],
    },
    arenas: { custodio: [[1, 1, 31, 30], 2], madre: [[33, 1, 62, 30], 2], faro: [[6, 8, 50, 52], 1] },
    packs: {
      P1: P5('P1', [24, 46, 2], [38, 46, 2], [24, 51, 2], [38, 51, 2], [31, 52, 2], CUMBRE),
    },
    adds: { devotos: [[36, 4, 2], [60, 4, 2], [36, 27, 2], [60, 27, 2]] },
    mecanicas: {
      espejos: [[6, 6, 2], [26, 6, 2], [6, 25, 2], [26, 25, 2], [16, 4, 2], [4, 16, 2]], altar: [[48, 4, 2]],
      sellos: [[17, 19, 1], [39, 19, 1], [17, 41, 1], [39, 41, 1]], lente: [[28, 30, 1]],
    },
    losas: [['ornamented stone floor 2', [[17, 19, 1], [39, 19, 1], [17, 41, 1], [39, 41, 1]]]],
    rampas: [[58, 36, 2]], hogueras: [[27, 58, 2], [61, 42, 2], [62, 43, 1]],
    hitos: [['entrada', [36, 58, 2], 2049, 'el pedestal de la lente que el Cónclave se llevó'], ['llegada1', [61, 31, 1], 1992, 'el sarcófago del último farero que dijo que no']],
    llegadas: [['entrada', [31, 60, 2]], ['llegada1', [58, 33, 1]]],
    ruta: [[31, 60, 2], [31, 48, 2], [14, 40, 2], [14, 31, 2], [16, 14, 2], [32, 14, 2], [48, 14, 2], [57, 32, 2], [58, 36, 2], [58, 33, 1], [51, 37, 1], [28, 18, 1]],
    jefes: { Custodio: [16, 14, 2], Madre: [48, 14, 2], Faro: [28, 18, 1] },
    entradas: [['custodio', [14, 31, 2], [16, 14, 2]], ['madre', [33, 14, 2], [48, 14, 2]], ['faro', [51, 37, 1], [28, 18, 1]]],
    cerradoNoLlega: [[16, 14, 2], [48, 14, 2], [58, 33, 1], [28, 18, 1]],
    secciones: [],
    salpicar: [[2, [18, 44, 45, 53], [2140, 10336], 'antesala', [31, 48, 2]], [1, [54, 30, 63, 44], [2140], 'llegada1', [58, 33, 1]]],
  },
}

const A = ALAS[ALA]
if (!A) { console.error(`--ala ${Object.keys(ALAS).join('|')}`); process.exit(2) }
const SALIDA = path.join(RAIZ, `server/world/instancias/ciudadela_${ALA}.otbm`)
const SALIDA_LUA = path.join(RAIZ, `server/scripts/raid/ciudadela_${ALA}_plano.lua`)
const SALIDA_JSON = path.join(RAIZ, `tools/map-editor/data/instancias/ciudadela_${ALA}.json`)
const GLOBAL = `Ciudadela${ALA[0].toUpperCase()}${ALA.slice(1)}Plano`
const C = await plantilla({ nombre: `Ciudadela: ${A.titulo}`, lado: 64, semilla: A.semilla, descripcion: `[INSTANCIA] Ciudadela del Faro Muerto, ${A.titulo} (tools/map-editor/scripts/construir_ciudadela_alas.mts)` })
const { T } = C
const ZS: number[] = []; for (let z = A.pisos[0]; z <= A.pisos[1]; z++) ZS.push(z)

// ── Construcción ──────────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of A.salas) C.sala(z, n, r, b)
for (const [z, n, cx, cy, r, b] of A.circulos ?? []) C.circulo(z, n, cx, cy, r, b)
for (const z of ZS) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, 'stone wall', x, y, x, y) }
}
const quiero = new Set(C.pisable)
C.cerrarSuelos(Object.fromEntries(ZS.map(z => [z, 'stone floor'])))
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
for (const p of A.rampas) { C.poner(...p, 1956); C.suma('rampas') }
for (const [b, l] of A.losas ?? []) { const id = reg.pickRandomItem(gb(b)); for (const p of l) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const q: Pt = [p[0] + dx, p[1] + dy, p[2]]; if (C.pisable.has(q.join(','))) { C.sueloUnico(...q, id); C.suma('losas') } } }

// ── Decoración ────────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(A.packs)) { C.reservar(A.P[k], 0); for (const [, p] of A.packs[k]) C.reservar(p, 0) }
for (const [n, p] of Object.entries(A.P)) if (!/^P\d$/.test(n)) C.reservar(p, 1)
for (const k of Object.keys(A.barreras)) for (const p of A.barreras[k]) C.reservar(p, 1)
for (const k of Object.keys(A.adds)) for (const p of A.adds[k]) C.reservar(p, 0)
for (const k of Object.keys(A.mecanicas)) for (const p of A.mecanicas[k]) C.reservar(p, 1)
for (const p of A.hogueras) C.reservar(p, 0)
for (const [r, z] of Object.values(A.arenas)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
A.hogueras.forEach((p, i) => { C.poner(...p, i === 0 ? 30254 : 30252); C.pisable.delete(p.join(',')); C.suma('luces') })
for (const [n, p, id, t] of A.hitos) { C.deco(...p, id, 'set-piece'); C.HITOS.push([n, p, t]) }
for (const [z, r, ids, n, centro] of A.salpicar) C.salpicar(z, r, 0.05, ids, n, (x, y) => Math.abs(x - centro[0]) + Math.abs(y - centro[1]) > 3)
// antorchas: en el muro norte de cada sala (las llegadas encendidas; las demás, apagadas por grupo de sala)
const tea = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  for (const d of [0, 1, -1, 2, -2, 3, -3]) for (const [a, b] of [[x, y + d], [x + d, y]]) {
    if (C.muro.has(`${a},${b},${z}`) && (C.pisable.has(`${a},${b + 1},${z}`) || C.pisable.has(`${a + 1},${b},${z}`)) && !T(a, b, z)!.items.some((i: any) => [2928, 2929, 2930, 2931].includes(i.id))) { C.antorcha(a, b, z, encendida, grupo); return true }
  }
  return false
}
for (const [z, n, r] of A.salas) {
  if (r[2] - r[0] < 6) continue
  const llegada = /llegada|relevo|salida/.test(n)
  for (const x of [r[0] + 2, Math.round((r[0] + r[2]) / 2), r[2] - 2]) tea(x, r[1] - 1, z, llegada, llegada ? undefined : n.split(' ').slice(-1)[0])
}
for (const [z, n, cx, cy, r] of A.circulos ?? []) for (const a of [0, 1.57, 3.14, 4.71]) tea(Math.round(cx + (r + 1) * Math.cos(a)), Math.round(cy + (r + 1) * Math.sin(a)), z, false, n.split(' ').slice(-1)[0])
C.fin()
// el fuste / la lente: núcleo macizo en el centro de la Linterna (después de cerrar: no es pisable)
for (const [z, cx, cy, r] of A.huecos ?? []) for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (dx * dx + dy * dy <= r * r + r) { C.poner(cx + dx, cy + dy, z, 2049); C.pisable.delete(`${cx + dx},${cy + dy},${z}`) }

// ── Comprobaciones ────────────────────────────────────────────────────────────────────────────────────────────
const r = C.comprobar({
  P: A.P, PACKS: A.packs, ADDS: A.adds, BARRERAS: A.barreras, ARENAS: {}, LLEGADAS: A.llegadas, RUTA: A.ruta, JEFES: A.jefes,
  noAlcanzar: ['rampa2', 'rampa4', 'rampa5', 'rampa6'], cerradoNoLlega: A.cerradoNoLlega, secciones: A.secciones,
  limites: { trans: [2500, 9000], pasos: [120, 900] },
})
for (const [n, [rr, z]] of Object.entries(A.arenas)) {
  let util = 0; for (let y = rr[1]; y <= rr[3]; y++) for (let x = rr[0]; x <= rr[2]; x++) if (r.transitable(x, y, z, true)) util++
  r.informe.push(`arena de raid ${n}: ${util} casillas útiles`)
  if (util < 800) r.fallos.push(`arena ${n}: solo ${util} casillas útiles (< 800 para 20)`)
}
for (const [n, e, j] of A.entradas) { const d = Math.max(Math.abs(e[0] - j[0]), Math.abs(e[1] - j[1])); r.informe.push(`entrada → jefe ${n}: ${d}`); if (d < 8) r.fallos.push(`entrada de ${n} a ${d} del jefe (< 8)`) }
for (const k of Object.keys(A.mecanicas)) for (const p of A.mecanicas[k]) if (k !== 'lente' && !r.transitable(p[0], p[1], p[2], true)) r.fallos.push(`mecánica ${k} ${p}: no se pisa`)
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: C.LADO, pisos: A.pisos, llegada: pt(A.P.entrada),
  P: mapa(A.P, pt), barreras: mapa(A.barreras, (l: Pt[]) => l.map(pt)), adds: mapa(A.adds, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(A.packs, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(A.arenas, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  mecanicas: mapa(A.mecanicas, (l: Pt[]) => l.map(pt)),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: GLOBAL, generador: 'tools/map-editor/scripts/construir_ciudadela_alas.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
