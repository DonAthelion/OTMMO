// CIUDADELA DEL FARO MUERTO · las 4 alas (raid de 20, índice 130). Diseño: vault OT-MMO/raids/ciudadela.md.
// Cada ala es su propia plantilla de 64 × 64 (Instancias.registrar no admite más) y se pasa a la siguiente por un portal;
// se sube por rampas. Modelo: construir_raid_farero.mts.
// Pase de detalle con las reglas aprendidas (vault OT-MMO/dungeons/reglas-dungeons.md, mapas/guia-mapping-tibia.md,
// mapas/pulido-visual.md): bioma propio por sección (D30: suelo + muro + deco), ≥ 4 variantes de suelo pintadas en
// manchas, nunca casilla a casilla (D34, P3); bordes que se ven y no se pisan (mar, lava: D33, D35); salas que no son
// rectángulos (D33: entrante en las esquinas); 2-4 columnas por arena lejos del jefe (D13); 4 luces en las esquinas de cada
// arena (D15); un set-piece por sección (D32); muros con vida (hiedra cada 10-15 casillas); muelle con amarres y norays
// cada 4-6 casillas (guía §3.4); solo objetos inamovibles (nadie se los lleva de la copia).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_ciudadela_alas.mts --ala escollera|claustro|torre|linterna [--seco]
//
// Escribe (salvo --seco): server/world/instancias/ciudadela_<ala>.otbm, server/scripts/raid/ciudadela_<ala>_plano.lua
// (Ciudadela<Ala>Plano, generado) y tools/map-editor/data/instancias/ciudadela_<ala>.json.
// Solo suelo, muros y deco fija: monstruos, barreras, cañones, barriles, espejos, estatuas, sellos y portales los pone Lua.
//   escollera z7 llegada → muelle (P1, P2) → J1 Contramaestre en la Cubierta → relevo → rampa
//             z6 llegada → espigón (P3) → J2 la Marea Gris (tres plataformas) → relevo → rampa
//             z5 llegada → la punta (P4) → J3 el Ancla Rota (cuatro postes) → salida con el portal al Claustro
//   claustro  z6 llegada → patio → galería (P1) → J4 la Hermana Cenicienta en la Nave → relevo → rampa
//             z5 llegada → claustro alto (P2) → J5 el Tribunal → galería (P3) → J6 el Archivista en la Biblioteca → salida
//   torre     z5 llegada → antesala (P1) → J7 El Coro (redonda, nueve estatuas) → relevo → rampa
//             z4 llegada → sala (P2) → J8 El Heraldo de Brasa (redonda) → relevo → rampa
//             z3 llegada → sala (P3) → J9 La Bestia (cumbre redonda; las escaleras del anillo las pone Lua) → salida
//   linterna  z2 llegada → antesala (P1) → J10 el Custodio de Lentes → J11 la Madre del Cónclave → relevo → rampa
//             z1 llegada → J12 El Faro Muerto en la Linterna (redonda; cuatro sellos; la lente en el centro)
import path from 'node:path'
import { plantilla, RAIZ, pt, mapa, reg, gb, cbr, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const ALA = arg('--ala') ?? ''
const SECO = process.argv.includes('--seco')

type Ala = {
  titulo: string; semilla: number; pisos: number[]
  salas: Sala[]; circulos?: [number, string, number, number, number, Suelo, string?][]
  huecos?: [number, number, number, number][]   // z, cx, cy, r: núcleo macizo dentro de un círculo (el fuste del faro)
  P: Record<string, Pt>; barreras: Record<string, Pt[]>; arenas: Record<string, [R, number]>; packs: Record<string, [string, Pt][]>
  adds: Record<string, Pt[]>; mecanicas: Record<string, Pt[]>; losas?: [string, Pt[], number?][]
  bordes?: [number, R, string][]                 // mar o lava que se ve y no se pisa
  setpieces?: [string, number, [number, number, number][], Pt][] // nombre, z, piezas [dx, dy, id], ancla
  columnas?: [Pt, number][]                     // D13: columnas dentro de las arenas (id de pilar)
  amarres?: [number, R][]                       // guía §3.4: norays y amarres en el borde de muelle que da al mar
  muros: [string, string][]                     // D30: [trozo del nombre de la sala, muro]; el primero que coincide
  muro: string                                  // muro por defecto del ala
  // Pase 2 (estudio de calabozos de Tibia, vault OT-MMO/dungeons/estudio-calabozos-tibia.md, E1-E14):
  manchas?: [number, R, string, number, number, number?][] // E8/E9: z, zona, pincel «(tiny)», umbral, semilla, solo a ≤ n del borde
  ceremonias?: [string, string, string][]       // E4/E5: arena, alfombra de la puerta al estrado, suelo del estrado
  marcos?: [string, number][]                   // E13/E14: arena, objeto en pareja flanqueando su entrada
  agujeros?: [number, [number, number][]][]     // E1/E12: z, centros de agujeros (al mar) en la cubierta
  chaflan?: string[]                            // E7: arenas rectangulares con las esquinas achaflanadas
  rampas: Pt[]; hogueras: Pt[]; hitos: [string, Pt, number, string][]
  llegadas: [string, Pt][]; ruta: Pt[]; jefes: Record<string, Pt>; entradas: [string, Pt, Pt][]
  cerradoNoLlega: Pt[]; secciones: [Pt, Pt[]][]; salpicar: [number, R, number[], string, Pt][]
}

// Una sala: [z, nombre, rect, suelo (o lista de variantes: la 1.ª manda, las demás en manchas), muro de su bioma]
type Suelo = string | string[]
type Sala = [number, string, R, Suelo, string?]
const C1 = 'gray stone tiles', OSC = ['dark stone floor', 'dark tiled stone floor', 'gray stone tiles'], TIL = ['dark tiled stone floor', 'dark stone floor', 'drab tiled stone floor']
const MADERA = ['grimy wooden plank horizontal', 'dark wooden floor', 'darkest wooden floor'], CUBIERTA_S = ['dark wooden floor', 'darkest wooden floor', 'grimy wooden plank vertical']
const ADOQUIN = ['dark cobblestone', 'dark stone floor', 'dark pavement'], BASALTO = ['basalt floor', 'dark stone floor', 'dark tiled stone floor'], MARMOL = ['black marble floor', 'dark tiled stone floor', 'basalt floor']
const P5 = (n: string, a: Pt, b: Pt, c: Pt, d: Pt, e: Pt, m: string[]): [string, Pt][] => [[m[0], a], [m[0], b], [m[1], c], [m[2], d], [m[3], e]]
const MONJES = ['Acolito de Ceniza', 'Penitente del Conclave', 'Verdugo del Conclave', 'Confesor del Conclave']
const TORRE = ['Corista Sin Voz', 'Centinela de Ceniza', 'Mastin de Brea', 'Confesor del Conclave']
const CUMBRE = ['Custodio Menor', 'Centinela de Ceniza', 'Verdugo del Conclave', 'Confesor del Conclave']

const ALAS: Record<string, Ala> = {
  escollera: {
    titulo: 'La Escollera', semilla: 20261103, pisos: [5, 7],
    salas: [
      [7, 'llegada a la Escollera', [24, 52, 39, 61], OSC], [7, 'paso al muelle', [29, 45, 34, 51], MADERA],
      [7, 'muelle del Cónclave', [6, 34, 57, 44], MADERA], [7, 'pasarela a la cubierta', [29, 29, 34, 33], CUBIERTA_S],
      [7, 'cubierta del Contramaestre', [12, 1, 51, 28], CUBIERTA_S], [7, 'puerta del relevo', [52, 9, 52, 13], C1], [7, 'relevo del muelle', [53, 3, 62, 17], OSC],
      [6, 'llegada al rompeolas', [53, 1, 62, 9], OSC], [6, 'bajada al espigón', [55, 10, 60, 14], C1], [6, 'espigón', [40, 15, 62, 25], ADOQUIN],
      [6, 'boca de la Marea', [38, 18, 39, 22], C1], [6, 'la Marea Gris', [2, 2, 37, 29], BASALTO], [6, 'salida de la Marea', [17, 30, 22, 33], C1], [6, 'relevo del rompeolas', [10, 34, 30, 42], OSC],
      [5, 'llegada a la punta', [12, 34, 30, 44], OSC], [5, 'paso a la punta', [41, 47, 45, 51], C1], [5, 'la punta del rompeolas', [6, 45, 40, 54], ADOQUIN],
      [5, 'subida al Ancla', [46, 26, 50, 51], C1], [5, 'el Ancla Rota', [12, 1, 48, 25], MARMOL], [5, 'puerta de la salida', [49, 10, 52, 14], C1], [5, 'salida al Claustro', [53, 5, 62, 19], OSC],
    ],
    muros: [['muelle', 'wooden wall'], ['cubierta', 'wooden wall'], ['pasarela', 'wooden wall'], ['espigón', 'ornamented low stone-wooden wall'], ['Marea', 'heavy stones wall'], ['punta', 'ornamented low stone-wooden wall'], ['Ancla', 'heavy stones wall']],
    muro: 'stone wall',
    bordes: [[7, [0, 30, 5, 50], 'sea'], [7, [58, 30, 63, 50], 'sea'], [7, [6, 45, 28, 51], 'sea'], [7, [35, 45, 57, 51], 'sea'], [7, [0, 0, 11, 29], 'sea'], [7, [52, 18, 63, 29], 'sea']],
    amarres: [[7, [6, 44, 57, 44]], [7, [6, 34, 6, 44]], [7, [57, 34, 57, 44]]],
    manchas: [[7, [6, 34, 57, 44], 'dirt mud (tiny)', 1.3, 21], [6, [40, 15, 62, 25], 'gravel ground (tiny)', 1.2, 22],
      [6, [2, 2, 37, 29], 'dark rock (tiny)', 1.05, 23, 4], [5, [6, 45, 40, 54], 'gravel ground (tiny)', 1.2, 24], [5, [12, 1, 48, 25], 'broken stone tile (tiny)', 1.3, 25, 3]],
    marcos: [['ancla', 5443], ['marea', 2264]],
    agujeros: [[7, [[18, 6], [45, 9], [20, 24], [44, 20], [33, 5]]]],
    chaflan: ['contramaestre', 'marea', 'ancla'],
    P: {
      entrada: [31, 58, 7], P1: [16, 39, 7], P2: [46, 39, 7], cubiertaEntrada: [31, 27, 7], contramaestre: [31, 10, 7], rampa7: [58, 9, 7], llegada6: [58, 7, 6],
      P3: [51, 20, 6], mareaEntrada: [37, 20, 6], marea: [18, 14, 6], rampa6: [20, 40, 6], llegada5: [20, 38, 5],
      P4: [23, 49, 5], anclaEntrada: [48, 23, 5], ancla: [30, 13, 5], portal: [58, 11, 5], salida: [56, 14, 5],
    },
    barreras: {
      cubierta: [[29, 29, 7], [30, 29, 7], [31, 29, 7], [32, 29, 7], [33, 29, 7], [34, 29, 7]], relevo7: [[52, 9, 7], [52, 10, 7], [52, 11, 7], [52, 12, 7], [52, 13, 7]],
      marea: [[38, 18, 6], [38, 19, 6], [38, 20, 6], [38, 21, 6], [38, 22, 6]], relevo6: [[17, 30, 6], [18, 30, 6], [19, 30, 6], [20, 30, 6], [21, 30, 6], [22, 30, 6]],
      ancla: [[46, 26, 5], [47, 26, 5], [48, 26, 5], [49, 26, 5], [50, 26, 5]], salida: [[49, 10, 5], [49, 11, 5], [49, 12, 5], [49, 13, 5], [49, 14, 5]],
    },
    arenas: { contramaestre: [[12, 1, 51, 28], 7], marea: [[2, 2, 37, 29], 6], ancla: [[12, 1, 48, 25], 5] },
    packs: {
      P1: [['Grumete del Hollin', [13, 37, 7]], ['Grumete del Hollin', [19, 37, 7]], ['Arponero del Hollin', [13, 41, 7]], ['Arponero del Hollin', [19, 41, 7]], ['Calafate del Conclave', [16, 42, 7]]],
      P2: [['Grumete del Hollin', [43, 37, 7]], ['Grumete del Hollin', [49, 37, 7]], ['Arponero del Hollin', [43, 41, 7]], ['Mastin de Brea', [49, 41, 7]], ['Calafate del Conclave', [46, 42, 7]]],
      P3: [['Centinela de Ceniza', [48, 18, 6]], ['Centinela de Ceniza', [54, 18, 6]], ['Arponero del Hollin', [48, 22, 6]], ['Mastin de Brea', [54, 22, 6]], ['Calafate del Conclave', [51, 23, 6]]],
      P4: [['Centinela de Ceniza', [20, 47, 5]], ['Centinela de Ceniza', [26, 47, 5]], ['Mastin de Brea', [20, 51, 5]], ['Mastin de Brea', [26, 51, 5]], ['Calafate del Conclave', [23, 52, 5]]],
    },
    adds: { elementales: [[3, 28, 6], [36, 28, 6], [3, 3, 6], [36, 3, 6], [19, 28, 6], [19, 3, 6]] },
    mecanicas: {
      canones: [[14, 3, 7], [49, 3, 7], [14, 26, 7], [49, 26, 7]], barriles: [[24, 7, 7], [38, 7, 7], [24, 21, 7], [38, 21, 7], [31, 17, 7], [20, 14, 7], [43, 14, 7]],
      plataformas: [[9, 8, 6], [18, 22, 6], [30, 8, 6]], postes: [[14, 3, 5], [46, 3, 5], [14, 23, 5], [46, 23, 5]],
    },
    losas: [['ornamented stone floor 2', [[9, 8, 6], [18, 22, 6], [30, 8, 6]], 2], ['orange tiled floor', [[14, 3, 5], [46, 3, 5], [14, 23, 5], [46, 23, 5]], 1]],
    columnas: [[[22, 4, 7], 1748], [[42, 24, 7], 1748], [[24, 12, 5], 2263], [[38, 12, 5], 2264]],
    setpieces: [
      ['desembarco', 7, [[0, 0, 116], [1, 0, 116], [0, 1, 116], [3, 0, 4973], [2, 2, 6391], [3, 2, 4972]], [34, 54, 7]],
      ['puente del Contramaestre', 7, [[0, 0, 5425], [2, 0, 3488], [1, 1, 116], [-1, 1, 116]], [44, 3, 7]],
      ['ancla del espigón', 6, [[0, 0, 5443], [1, 1, 1840], [-1, 1, 2140], [2, 0, 6391]], [58, 24, 6]],
      ['la punta', 5, [[0, 0, 2264], [1, 0, 1840], [0, 1, 2140], [2, 1, 2263]], [9, 47, 5]],
    ],
    rampas: [[58, 9, 7], [20, 40, 6]], hogueras: [[27, 55, 7], [60, 15, 7], [12, 40, 6], [60, 17, 5]],
    hitos: [['entrada', [36, 55, 7], 4976, 'el ancla del primer barco del Cónclave: «aquí desembarcaban»'], ['llegada6', [61, 3, 6], 1992, 'el ataúd del primer ahogado del rompeolas'], ['llegada5', [24, 36, 5], 2049, 'el pedestal del ancla que ya no está']],
    llegadas: [['entrada', [31, 58, 7]], ['llegada6', [58, 7, 6]], ['llegada5', [20, 38, 5]]],
    ruta: [[31, 58, 7], [16, 39, 7], [46, 39, 7], [31, 27, 7], [31, 10, 7], [56, 11, 7], [58, 9, 7], [58, 7, 6], [51, 20, 6], [37, 20, 6], [18, 14, 6], [20, 35, 6], [20, 40, 6], [20, 38, 5], [23, 49, 5], [48, 23, 5], [30, 13, 5], [56, 14, 5]],
    jefes: { Contramaestre: [31, 10, 7], Marea: [18, 14, 6], Ancla: [30, 13, 5] },
    entradas: [['contramaestre', [31, 27, 7], [31, 10, 7]], ['marea', [37, 20, 6], [18, 14, 6]], ['ancla', [48, 23, 5], [30, 13, 5]]],
    cerradoNoLlega: [[31, 10, 7], [58, 7, 6], [18, 14, 6], [20, 38, 5], [30, 13, 5], [56, 14, 5]],
    secciones: [[[58, 7, 6], [[18, 14, 6], [20, 38, 5]]], [[20, 38, 5], [[30, 13, 5], [56, 14, 5]]]],
    salpicar: [[7, [53, 3, 62, 17], [2140, 1840], 'relevo', [58, 9, 7]], [6, [40, 15, 62, 25], [2140, 1840], 'espigon', [51, 20, 6]], [5, [6, 45, 40, 54], [2140, 1840], 'punta', [23, 49, 5]]],
  },
  claustro: {
    titulo: 'El Claustro de Ceniza', semilla: 20261104, pisos: [5, 6],
    salas: [
      [6, 'llegada al Claustro', [26, 55, 37, 62], OSC], [6, 'paso al patio', [29, 47, 34, 54], C1], [6, 'patio de ceniza', [22, 30, 41, 46], ['dark cobblestone', 'dark dirt', 'dark pavement']],
      [6, 'paso a la galería', [20, 36, 21, 40], C1], [6, 'galería oeste', [2, 30, 19, 46], TIL], [6, 'puerta de la nave', [17, 26, 21, 29], C1],
      [6, 'nave de la Hermana', [2, 1, 38, 25], MARMOL], [6, 'puerta del relevo', [39, 10, 43, 14], C1], [6, 'relevo de la nave', [44, 4, 62, 22], OSC],
      [5, 'llegada al claustro alto', [44, 1, 62, 10], OSC], [5, 'claustro alto', [40, 11, 62, 24], TIL], [5, 'puerta del Tribunal', [32, 14, 39, 18], C1],
      [5, 'sala del Tribunal', [1, 1, 31, 27], BASALTO], [5, 'salida del Tribunal', [12, 28, 17, 31], C1], [5, 'galería de los copistas', [2, 32, 40, 38], TIL],
      [5, 'puerta de la Biblioteca', [18, 39, 23, 39], C1], [5, 'biblioteca del Archivista', [2, 40, 44, 62], ['dark parquet floor', 'dark wooden floor', 'darkest wooden floor']],
      [5, 'puerta de la salida', [45, 52, 47, 56], C1], [5, 'salida a la Torre', [48, 46, 62, 62], OSC],
    ],
    manchas: [[6, [22, 30, 41, 46], 'broken stone tile (tiny)', 1.2, 31], [6, [2, 30, 19, 46], 'moldy floor (tiny)', 1.3, 32],
      [5, [40, 11, 62, 24], 'broken stone tile (tiny)', 1.3, 33], [5, [2, 32, 40, 38], 'moldy floor (tiny)', 1.3, 34], [6, [2, 1, 38, 25], 'broken stone tile (tiny)', 1.35, 35, 3]],
    ceremonias: [['hermana', 'red carpet', 'ornamented stone floor 1'], ['tribunal', 'red carpet', 'ornamented stone floor 1']],
    marcos: [['hermana', 2025], ['tribunal', 2026], ['archivista', 8523]],
    chaflan: ['hermana', 'archivista'], // el Tribunal no: con el estrado enmarcado se queda en 799 útiles
    muros: [['nave', 'marble wall'], ['Tribunal', 'ornamented wall'], ['biblioteca', 'archwood brick wall'], ['patio', 'ruin wall'], ['galería', 'dark stone wall'], ['claustro alto', 'dark stone wall']],
    muro: 'stone wall',
    columnas: [[[10, 6, 6], 2153], [[30, 6, 6], 2153], [[10, 20, 6], 2153], [[30, 20, 6], 2153], [[6, 22, 5], 2152], [[26, 22, 5], 2152]],
    setpieces: [
      ['bancos de la nave', 6, [[-6, 0, 25240], [-4, 0, 25240], [-2, 0, 25240], [2, 0, 25240], [4, 0, 25240], [6, 0, 25240],
        [-6, 2, 25240], [-4, 2, 25240], [-2, 2, 25240], [2, 2, 25240], [4, 2, 25240], [6, 2, 25240]], [19, 17, 6]],
      ['altar del patio', 6, [[0, 0, 2049], [-1, 0, 8523], [1, 0, 8523], [0, 1, 171]], [26, 33, 6]],
      ['estrado del Tribunal', 5, [[0, 0, 2606], [4, 0, 2606], [8, 0, 2606], [-1, 1, 8523], [9, 1, 8523]], [12, 3, 5]],
      ['estantes de los copistas', 5, [[0, 0, 6367], [1, 0, 6368], [2, 0, 6369], [3, 0, 6370], [6, 0, 6367], [7, 0, 6368], [8, 0, 6369]], [26, 32, 5]],
      ['estantes de la Biblioteca', 5, [[0, 0, 6367], [1, 0, 6368], [2, 0, 6369], [3, 0, 6370], [8, 0, 6367], [9, 0, 6368], [10, 0, 6369], [11, 0, 6370]], [17, 62, 5]],
    ],
    P: {
      entrada: [31, 60, 6], P1: [10, 38, 6], naveEntrada: [19, 25, 6], hermana: [19, 10, 6], rampa6: [52, 6, 6], llegada5: [52, 4, 5],
      P2: [51, 18, 5], tribunalEntrada: [31, 16, 5], tribunal: [12, 16, 5], P3: [21, 35, 5], archivoEntrada: [20, 40, 5], archivista: [23, 53, 5],
      salida: [55, 54, 5], portal: [58, 50, 5],
    },
    barreras: {
      nave: [[17, 27, 6], [18, 27, 6], [19, 27, 6], [20, 27, 6], [21, 27, 6]], relevo6: [[40, 10, 6], [40, 11, 6], [40, 12, 6], [40, 13, 6], [40, 14, 6]],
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
    mecanicas: { jueces: [[12, 9, 5], [6, 16, 5], [12, 23, 5]], espejos: [[4, 42, 5], [14, 42, 5], [32, 42, 5], [42, 42, 5], [4, 60, 5], [14, 60, 5], [32, 60, 5], [42, 60, 5]] },
    rampas: [[52, 6, 6]], hogueras: [[28, 58, 6], [32, 40, 6], [58, 8, 5], [58, 58, 5]],
    hitos: [['entrada', [35, 58, 6], 1992, 'el sarcófago del primer custodio que se negó a pagar'], ['llegada5', [47, 3, 5], 2049, 'el atril vacío del último confesor']],
    llegadas: [['entrada', [31, 60, 6]], ['llegada5', [52, 4, 5]]],
    ruta: [[31, 60, 6], [31, 40, 6], [10, 38, 6], [19, 25, 6], [19, 10, 6], [42, 12, 6], [52, 6, 6], [52, 4, 5], [51, 18, 5], [31, 16, 5], [12, 16, 5], [14, 30, 5], [21, 35, 5], [20, 40, 5], [23, 53, 5], [55, 54, 5]],
    jefes: { Hermana: [19, 10, 6], Tribunal: [12, 16, 5], Archivista: [23, 53, 5] },
    entradas: [['hermana', [19, 25, 6], [19, 10, 6]], ['tribunal', [31, 16, 5], [12, 16, 5]], ['archivista', [20, 40, 5], [23, 53, 5]]],
    cerradoNoLlega: [[19, 10, 6], [52, 4, 5], [12, 16, 5], [23, 53, 5], [55, 54, 5]],
    secciones: [[[52, 4, 5], [[12, 16, 5], [23, 53, 5]]]],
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
    circulos: [[5, 'El Coro', 32, 24, 18, BASALTO], [4, 'El Heraldo de Brasa', 36, 30, 20, MARMOL], [3, 'la cumbre de la Bestia', 29, 32, 23, ADOQUIN]],
    manchas: [[4, [1, 21, 14, 40], 'small lava cracks (tiny)', 1.2, 41], [4, [16, 10, 56, 50], 'cave ground lava (tiny)', 1.2, 42, 4],
      [3, [6, 9, 52, 55], 'dark rock (tiny)', 1.15, 43, 5], [5, [20, 46, 43, 53], 'broken stone tile (tiny)', 1.3, 44]],
    marcos: [['coro', 2025], ['heraldo', 171], ['bestia', 2264]],
    muros: [['Coro', 'dark block wall'], ['Heraldo', 'red stone wall'], ['brasas', 'red stone wall'], ['cumbre', 'rocky wall'], ['Bestia', 'rocky wall']],
    muro: 'dark stone wall',
    bordes: [[4, [18, 22, 21, 27], 'lava'], [4, [50, 33, 53, 38], 'lava'], [4, [29, 45, 34, 48], 'lava']],
    columnas: [[[24, 17, 5], 2152], [[40, 31, 5], 2152], [[24, 22, 3], 2264], [[38, 42, 3], 2263]],
    setpieces: [
      ['atriles del Coro', 5, [[0, 0, 8523], [6, 0, 8523], [3, -1, 2049]], [29, 47, 5]],
      ['brasero del Heraldo', 4, [[0, 0, 171], [1, 0, 171], [0, 1, 2140], [1, 1, 1840]], [3, 22, 4]],
      ['campana caída', 3, [[0, 0, 2264], [1, 0, 1840], [0, 1, 2140], [1, 1, 2263]], [57, 41, 3]],
    ],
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
    circulos: [[1, 'la Linterna', 28, 30, 22, ['shiny white marble floor1', 'shiny white marble floor2', 'white marble floor']]],
    huecos: [[1, 28, 30, 1]],
    manchas: [[2, [18, 44, 45, 53], 'broken stone tile (tiny)', 1.3, 51]],
    ceremonias: [['madre', 'red carpet', 'ornamented stone floor 1']],
    marcos: [['custodio', 2153], ['madre', 2026], ['faro', 8523]],
    chaflan: ['custodio', 'madre'],
    muros: [['Custodio', 'clean marble wall'], ['Madre', 'ornamented wall'], ['Linterna', 'white stone wall'], ['antesala', 'clean marble wall']],
    muro: 'white stone wall',
    columnas: [[[8, 22, 2], 2153], [[24, 8, 2], 2153], [[40, 22, 2], 2153], [[56, 8, 2], 2153]],
    setpieces: [
      ['telescopios de la antesala', 2, [[0, 0, 750], [8, 0, 750], [4, 1, 8523]], [21, 45, 2]],
      ['altar de la Madre', 2, [[0, 0, 2606], [2, 0, 8523], [-2, 0, 8523], [0, 2, 171]], [48, 2, 2]],
    ],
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
    losas: [['ornamented stone floor 2', [[17, 19, 1], [39, 19, 1], [17, 41, 1], [39, 41, 1]], 1]],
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
// Suelo: UNO por sala (sus variantes internas ya varían la casilla). Mezclar materiales en manchas sin borde deja cortes
// duros de camuflaje (el defecto P2/P3 de la auditoría de Vigilia): la variedad la dan el bioma de cada sección, el muro
// y la deco. Las listas de suelos quedan para elegir a mano (la 1.ª manda). El ruido se usa para la hiedra y los amarres.
const hash = (x: number, y: number) => { let h = (x * 374761393 + y * 668265263 + A.semilla) | 0; h = (h ^ (h >>> 13)) * 1274126177; return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number) => {
  const cx = Math.floor(x / 5), cy = Math.floor(y / 5), fx = x / 5 - cx, fy = y / 5 - cy
  const l = (a: number, b: number, t: number) => a + (b - a) * (t * t * (3 - 2 * t))
  return l(l(hash(cx, cy), hash(cx + 1, cy), fx), l(hash(cx, cy + 1), hash(cx + 1, cy + 1), fx), fy)
}
const suelo = (b: Suelo) => typeof b === 'string' ? b : b[0]
void ruido
for (const [z, n, r, b] of A.salas) C.sala(z, n, r, suelo(b))
for (const [z, n, cx, cy, r, b] of A.circulos ?? []) C.circulo(z, n, cx, cy, r, suelo(b))
// puntos que nada puede tapar (entrantes, columnas, set-pieces)
const ESPECIAL = new Set<string>()
const marcar = (p: Pt, rad = 1) => { for (let dy = -rad; dy <= rad; dy++) for (let dx = -rad; dx <= rad; dx++) ESPECIAL.add(`${p[0] + dx},${p[1] + dy},${p[2]}`) }
for (const p of Object.values(A.P)) marcar(p, 2)
for (const l of [...Object.values(A.barreras), ...Object.values(A.adds), ...Object.values(A.mecanicas)]) for (const p of l) marcar(p, 1)
for (const l of Object.values(A.packs)) for (const [, p] of l) marcar(p, 1)
for (const p of [...A.hogueras, ...A.rampas]) marcar(p, 1)
for (const [, p] of A.hitos) marcar(p, 1)
for (const [, p, rad] of (A.losas ?? []).flatMap(([b, l, rad]) => l.map(p => [b, p, rad ?? 1] as [string, Pt, number]))) marcar(p, rad + 1)
// bordes que se ven y no se pisan (D33, D35): el mar junto al muelle, lava en el Heraldo
// (la lava, en charcos de contorno redondeado: sin las cuatro esquinas, P3)
for (const [z, r, b] of A.bordes ?? []) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
  if (b === 'lava' && (x === r[0] || x === r[2]) && (y === r[1] || y === r[3])) continue
  C.agua(z, [x, y, x, y], b, false); C.pisable.delete(`${x},${y},${z}`)
}
// D33: entrante de 2 × 2 en una esquina de cada sala grande que no es arena ni pasillo
const arenaEn = (x: number, y: number, z: number) => Object.values(A.arenas).some(([r, az]) => az === z && x >= r[0] && x <= r[2] && y >= r[1] && y <= r[3])
const entrantes: Pt[] = []
for (const [z, n, r] of A.salas) {
  const w = r[2] - r[0] + 1, h = r[3] - r[1] + 1
  if (w < 8 || h < 7 || arenaEn(r[0] + 1, r[1] + 1, z)) continue
  for (const [x0, y0] of [[r[2] - 1, r[1]], [r[0], r[1]], [r[2] - 1, r[3] - 1], [r[0], r[3] - 1]]) {
    const bloque: [number, number][] = [[x0, y0], [x0 + 1, y0], [x0, y0 + 1], [x0 + 1, y0 + 1]]
    const tocaOtra = bloque.some(([x, y]) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => {
      const a = x + dx, b = y + dy; if (a >= r[0] && a <= r[2] && b >= r[1] && b <= r[3]) return false
      return C.pisable.has(`${a},${b},${z}`)
    }))
    if (tocaOtra || bloque.some(([x, y]) => ESPECIAL.has(`${x},${y},${z}`))) continue
    for (const [x, y] of bloque) { C.map.tiles.delete(`${x},${y},${z}`); C.pisable.delete(`${x},${y},${z}`) }
    entrantes.push([x0, y0, z]); C.suma('entrantes'); break
  }
}
// E7: esquinas achaflanadas (triángulo de 6 casillas) en las arenas rectangulares
for (const k of A.chaflan ?? []) {
  const [r, z] = A.arenas[k]
  for (const [cx, cy, sx, sy] of [[r[0], r[1], 1, 1], [r[2], r[1], -1, 1], [r[0], r[3], 1, -1], [r[2], r[3], -1, -1]]) {
    const tri: [number, number][] = []
    for (let dy = 0; dy <= 2; dy++) for (let dx = 0; dx <= 2 - dy; dx++) tri.push([cx + sx * dx, cy + sy * dy])
    if (tri.some(([x, y]) => ESPECIAL.has(`${x},${y},${z}`))) continue
    for (const [x, y] of tri) { C.map.tiles.delete(`${x},${y},${z}`); C.pisable.delete(`${x},${y},${z}`) }
    C.suma('chaflanes')
  }
}
// E1/E12: agujeros en la cubierta por los que se ve el mar (centro + vecinos, forma irregular)
const BORDE_AGUJERO: [number, number][] = []
for (const [z, l] of A.agujeros ?? []) for (const [x, y] of l) {
  // paseo al azar de 7 pasos desde el centro: forma irregular (Tentugly), nunca un cuadrado
  const blob = new Map<string, [number, number]>([[`${x},${y}`, [x, y]]])
  let a = x, b = y
  for (let i = 0; i < 7; i++) {
    const d = [[1, 0], [-1, 0], [0, 1], [0, -1]][Math.floor(hash(a * 7 + i, b * 3 - i) * 4)]
    const na = a + d[0], nb = b + d[1]
    if (ESPECIAL.has(`${na},${nb},${z}`) || !C.pisable.has(`${na},${nb},${z}`)) continue // el paseo no pisa lo especial
    a = na; b = nb; blob.set(`${a},${b}`, [a, b])
  }
  const casillas = [...blob.values()]
  if (casillas.some(([u, v]) => ESPECIAL.has(`${u},${v},${z}`) || !C.pisable.has(`${u},${v},${z}`))) throw new Error(`agujero ${x},${y}: el centro toca algo especial`)
  for (const [u, v] of casillas) { C.agua(z, [u, v, u, v], 'sea', false); C.pisable.delete(`${u},${v},${z}`); BORDE_AGUJERO.push([u, v]) }
  C.suma('agujeros')
}
// muros con el bioma de la sala que tocan (D30)
const muroDe = (x: number, y: number, z: number) => {
  for (const [sz, n, r] of A.salas) if (sz === z && x >= r[0] - 1 && x <= r[2] + 1 && y >= r[1] - 1 && y <= r[3] + 1) { const m = A.muros.find(([t]) => n.includes(t)); if (m) return m[1] }
  for (const [cz, n, cx, cy, rr] of A.circulos ?? []) if (cz === z && (x - cx) ** 2 + (y - cy) ** 2 <= (rr + 2) ** 2) { const m = A.muros.find(([t]) => n.includes(t)); if (m) return m[1] }
  return A.muro
}
for (const z of ZS) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z && C.pisable.has(`${t.x},${t.y},${z}`)) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, muroDe(x, y, z), x, y, x, y) }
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
const ESTRADOS: Pt[] = []
// E4/E5: alfombra de la puerta al estrado (en L: primero el eje largo) y estrado de 5 × 5 de otro suelo bajo el jefe
for (const [k, alfombra, estrado] of A.ceremonias ?? []) {
  const e = A.entradas.find(([n]) => n === k)!, z = e[1][2], [ex, ey] = e[1], [jx, jy] = e[2]
  const idE = reg.pickRandomItem(gb(estrado))
  for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (C.pisable.has(`${jx + dx},${jy + dy},${z}`)) { C.sueloUnico(jx + dx, jy + dy, z, idE); C.suma('estrados') }
  const camino: [number, number][] = []
  let x = ex, y = ey
  const paso = (tx: number, ty: number) => { while (x !== tx || y !== ty) { if (x !== tx) x += Math.sign(tx - x); else y += Math.sign(ty - y); camino.push([x, y]) } }
  if (Math.abs(jx - ex) > Math.abs(jy - ey)) { paso(jx - Math.sign(jx - ex) * 3, ey); paso(x, jy) } else { paso(ex, jy - Math.sign(jy - ey) * 3); paso(jx, y) }
  const b = cbr(alfombra)
  for (const [a, c] of camino) for (const [da, dc] of [[0, 0], [Math.abs(jx - ex) > Math.abs(jy - ey) ? 0 : 1, Math.abs(jx - ex) > Math.abs(jy - ey) ? 1 : 0]]) {
    const q = `${a + da},${c + dc},${z}`
    if (C.pisable.has(q) && Math.max(Math.abs(a + da - jx), Math.abs(c + dc - jy)) > 2) { C.mut.paintCarpet(a + da, c + dc, z, b); ESPECIAL.add(q); C.suma('alfombra') }
  }
  for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) ESPECIAL.add(`${jx + dx},${jy + dy},${z}`) // el estrado, libre
  ESTRADOS.push([jx, jy, z])
}
for (const [b, l, rad = 1] of A.losas ?? []) { const id = reg.pickRandomItem(gb(b)); for (const p of l) for (let dy = -rad; dy <= rad; dy++) for (let dx = -rad; dx <= rad; dx++) { const q: Pt = [p[0] + dx, p[1] + dy, p[2]]; if (C.pisable.has(q.join(','))) { C.sueloUnico(...q, id); C.suma('losas') } } }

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
const vale = (x: number, y: number, z: number) => C.pisable.has(`${x},${y},${z}`) && !ESPECIAL.has(`${x},${y},${z}`) && !(T(x, y, z)?.items.length! > 1)
const cercaDe = (o: Pt) => { const l: [number, number][] = []; for (let d = 0; d <= 8; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === d) l.push([o[0] + dx, o[1] + dy]); return l }
// E8/E9: manchas «(tiny)» con su borde sobre el suelo de la sala; con borde = n, solo a ≤ n de un muro (el entorno invade)
for (const [z, r, b, umbral, semilla, borde] of A.manchas ?? []) {
  const cerca = (x: number, y: number) => {
    if (!borde) return true
    for (let d = 1; d <= borde; d++) for (const [dx, dy] of [[d, 0], [-d, 0], [0, d], [0, -d]]) if (C.muro.has(`${x + dx},${y + dy},${z}`)) return true
    return false
  }
  C.manchas(z, r, b, umbral, semilla, (x, y) => !ESPECIAL.has(`${x},${y},${z}`) && cerca(x, y))
}
// E13/E14: pareja de objetos flanqueando la entrada de cada arena, una casilla hacia dentro
for (const [k, id] of A.marcos ?? []) {
  const e = A.entradas.find(([n]) => n === k)!, z = e[1][2], [ex, ey] = e[1], [jx, jy] = e[2]
  const horiz = Math.abs(jx - ex) > Math.abs(jy - ey), dentro = horiz ? [Math.sign(jx - ex), 0] : [0, Math.sign(jy - ey)]
  for (const lado of [-2, 2]) {
    const x0 = ex + dentro[0] * 2 + (horiz ? 0 : lado), y0 = ey + dentro[1] * 2 + (horiz ? lado : 0)
    const sitio = [[x0, y0], [x0 + dentro[0], y0 + dentro[1]], [x0 + (horiz ? 0 : Math.sign(lado)), y0 + (horiz ? Math.sign(lado) : 0)]].find(([x, y]) => vale(x, y, z))
    if (sitio) { C.reservado.delete(`${sitio[0]},${sitio[1]},${z}`); C.deco(sitio[0], sitio[1], z, id, 'marcos'); marcar([sitio[0], sitio[1], z], 0) }
  }
}
// E5: candelabros grandes en las cuatro esquinas del estrado, por fuera
for (const [jx, jy, z] of ESTRADOS) for (const [dx, dy] of [[-3, -3], [3, -3], [-3, 3], [3, 3]]) {
  const x = jx + dx, y = jy + dy
  if (C.pisable.has(`${x},${y},${z}`) && !(T(x, y, z)?.items.length! > 1)) { C.reservado.delete(`${x},${y},${z}`); C.deco(x, y, z, 8523, 'estrados') }
}
// D13: columnas en las arenas (nunca a ≤ 3 del jefe ni encima de una mecánica)
const jefes = Object.values(A.jefes)
for (const [p, id] of A.columnas ?? []) {
  const sitio = cercaDe(p).find(([x, y]) => vale(x, y, p[2]) && !jefes.some(j => j[2] === p[2] && Math.max(Math.abs(j[0] - x), Math.abs(j[1] - y)) <= 3)
    && [[1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => C.pisable.has(`${x + dx},${y + dy},${p[2]}`)))
  if (!sitio) throw new Error(`columna ${p}: sin sitio cerca`)
  C.reservado.delete(`${sitio[0]},${sitio[1]},${p[2]}`); C.deco(sitio[0], sitio[1], p[2], id, 'columnas'); marcar([sitio[0], sitio[1], p[2]], 1)
}
// D32: set-pieces (se saltan las piezas que caerían en algo especial o fuera del suelo)
// el ancla es orientativa: se busca el sitio más cercano donde caben TODAS las piezas (un set-piece a medias se nota)
for (const [n, z, piezas, a] of A.setpieces ?? []) {
  const sitio = cercaDe([a[0], a[1], z]).find(([x, y]) => piezas.every(([dx, dy]) => vale(x + dx, y + dy, z)))
  if (!sitio) throw new Error(`set-piece «${n}»: no cabe cerca de ${a}`)
  for (const [dx, dy, id] of piezas) { const q: Pt = [sitio[0] + dx, sitio[1] + dy, z]; C.reservado.delete(q.join(',')); C.deco(...q, id, 'set-piece'); marcar(q, 0) }
}
// guía §3.4: norays (4972) y amarres (6391) cada 4-6 casillas del borde del muelle que da al mar
for (const [z, r] of A.amarres ?? []) {
  let paso = 0
  for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
    if (++paso < 5 + Math.floor(hash(x, y) * 2)) continue
    const k = `${x},${y},${z}`
    if (ESPECIAL.has(k) || !C.pisable.has(k) || C.reservado.has(k)) continue
    C.deco(x, y, z, hash(y, x) < 0.5 ? 4972 : 6391, 'amarres'); paso = 0
  }
}
// D15: 4 luces en las esquinas de cada arena (brasero encendido 171), a 2 del borde, donde se pueda
for (const [n, [r, z]] of Object.entries(A.arenas)) {
  for (const [x, y] of [[r[0] + 2, r[1] + 2], [r[2] - 2, r[1] + 2], [r[0] + 2, r[3] - 2], [r[2] - 2, r[3] - 2]]) {
    const k = `${x},${y},${z}`
    let q: [number, number] | null = null
    for (const [dx, dy] of [[0, 0], [1, 1], [-1, -1], [2, 2], [-2, -2], [3, 3], [-3, -3], [4, 4], [-4, -4], [5, 5], [-5, -5]]) {
      const a = x + Math.sign(r[0] + r[2] - 2 * x) * Math.abs(dx), b = y + Math.sign(r[1] + r[3] - 2 * y) * Math.abs(dy)
      if (C.pisable.has(`${a},${b},${z}`) && !ESPECIAL.has(`${a},${b},${z}`)) { q = [a, b]; break }
    }
    if (!q) continue
    C.reservado.delete(`${q[0]},${q[1]},${z}`); C.deco(q[0], q[1], z, 171, 'luces de arena')
  }
}
// muros con vida: hiedra (6219) en ~1 de cada 12 casillas de muro que dan a una sala
for (const k of C.muro) {
  const [x, y, z] = k.split(',').map(Number)
  if (hash(x * 3, y * 7 + z) > 1 / 12 || ![[0, 1], [1, 0]].some(([dx, dy]) => C.pisable.has(`${x + dx},${y + dy},${z}`))) continue
  const t = T(x, y, z); if (!t || t.items.some((i: any) => [2928, 2929, 2930, 2931, 2907, 2908].includes(i.id))) continue
  C.poner(x, y, z, 6219); C.suma('hiedra')
}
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
// E1/E12: tablones rotos alrededor de los agujeros de la cubierta (se pisan, no se mueven)
for (const [z] of A.agujeros ?? []) for (const [u, v] of BORDE_AGUJERO) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
  const x = u + dx, y = v + dy
  if (!vale(x, y, z) || hash(x * 5, y * 11) > 0.45) continue
  C.reservado.delete(`${x},${y},${z}`); C.deco(x, y, z, [5295, 5296, 5297, 5298][Math.floor(hash(y, x) * 4)], 'tablones')
}
// E10: antorchas cada 5 casillas en los dos muros de los pasillos largos
for (const [z, n, r] of A.salas) {
  const w = r[2] - r[0] + 1, h = r[3] - r[1] + 1
  if (!/^(paso|puerta|bajada|subida|escalera|salida del|boca)/.test(n) || Math.max(w, h) < 6) continue
  if (h >= w) for (let y = r[1] + 2; y <= r[3] - 1; y += 5) { tea(r[0] - 1, y, z, false, 'pasillos'); tea(r[2] + 1, y, z, false, 'pasillos') }
  else for (let x = r[0] + 2; x <= r[2] - 1; x += 5) { tea(x, r[1] - 1, z, false, 'pasillos') }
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
  P: mapa({ ...A.P, ...Object.fromEntries(A.hogueras.map((h, i) => [`hoguera${i + 1}`, h])) }, pt), barreras: mapa(A.barreras, (l: Pt[]) => l.map(pt)), adds: mapa(A.adds, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(A.packs, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(A.arenas, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  mecanicas: mapa(A.mecanicas, (l: Pt[]) => l.map(pt)),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: GLOBAL, generador: 'tools/map-editor/scripts/construir_ciudadela_alas.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
