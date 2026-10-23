// LA CRIPTA DEL REY HUECO v2: plantilla de instancia (vault OT-MMO/dungeons/cripta-v2.md, reglas-dungeons.md D1-D40,
// piloto-fortaleza.md §8, lore/etapa-b-cierre.md). Reproducible: mapa vacío + semilla fija (lib_plantilla.mts).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_cripta_v2.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   server/world/instancias/cripta.otbm        plantilla dibujada desde (0,0), 56 × 56, pisos z8-z10, sin pueblos ni XML
//   server/scripts/cripta/plano.lua             puntos relativos que usa cripta.lua (CriptaPlano; generado)
//   tools/map-editor/data/instancias/cripta.json  plano por casilla (render y minimapa)
// Solo suelo, muros y deco fija (D40): monstruos, barreras, la palanca y la puerta del relicario, el cofre, el portal de
// salida, las columnas con cobertura (actionid de LineaVision) y los actionid los pone Lua (cripta.lua + dungeon.lua).
// «Donde hay luz, no hay ceniza»: las luces se encienden al limpiar (D19).
//
// Pisos (relativo a la esquina del hueco):
//   z8  La Galería de los Juramentos (cripta de piedra): escalinata (entrada, hoguera 1) → P1 nichos de la guardia →
//       P2 capilla de las velas [palanca → el Relicario, opcional] → la sala de la guardia se abre → J1 Capitán Osario
//       (barrido en cono; «¡Formen filas!» levanta esqueletos de los sarcófagos) → el suelo cede (agujero, sin vuelta)
//   z9  El Osario (cueva de huesos, canal de agua negra): derrumbe → P3 el osario mayor → P4 la fosa común → puente
//       sobre el canal → J2 Campeón Caído en su fosa (15 × 9: cargas en línea) → la escalinata del rey
//   z10 La Cámara del Juramento (mármol, estatuas de reyes): antesala → P5 galería de los reyes → P6 sala del sello →
//       el sello → J3 Rey Hueco en la sala del trono (15 × 11, 3 columnas para el Grito Sepulcral)
import path from 'node:path'
import { plantilla, RAIZ, k3, pt, mapa, db, cbr, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/cripta.otbm'))
const SALIDA_LUA = path.resolve(arg('--salida-lua') ?? path.join(RAIZ, 'server/scripts/cripta/plano.lua'))
const SALIDA_JSON = path.resolve(arg('--salida-json') ?? path.join(RAIZ, 'tools/map-editor/data/instancias/cripta.json'))

const LADO = 56
const C = await plantilla({ nombre: 'Cripta v2', lado: LADO, semilla: 20261025, descripcion: '[INSTANCIA] La Cripta del Rey Hueco v2 (tools/map-editor/scripts/construir_cripta_v2.mts)' })
const { T, azar, elegir, pisable, reservar, deco, decoFuera, doodad, luz, antorcha, salpicar, poner, HITOS, LUCES } = C

// ── Puntos con nombre (los usa cripta.lua) ───────────────────────────────────────────────────────────────────
const P: Record<string, Pt> = {
  entrada: [5, 52, 8],
  agujero: [51, 15, 8], llegadaOsario: [51, 15, 9],              // el suelo de la cripta cede: sin vuelta (D23)
  escaleraArriba: [4, 24, 9], escaleraAbajo: [4, 24, 10], llegadaCamara: [4, 23, 10], subidaCamara: [4, 25, 9],
  P1: [6, 28, 8], P2: [28, 26, 8], Op: [28, 37, 8],
  P3: [32, 19, 9], P4: [30, 42, 9],
  P5: [28, 19, 10], P6: [27, 37, 10],
  capitan: [46, 26, 8], campeon: [8, 36, 9], rey: [48, 35, 10],
  hoguera1: [8, 53, 8], hoguera2: [41, 29, 8], hoguera3: [12, 23, 9],
  palanca: [34, 22, 8], puertaRelicario: [28, 33, 8], cofreOpcional: [31, 39, 8], inscripcion: [25, 35, 8],
  pila: [11, 29, 9],                                              // respiro tras el Campeón: pila de agua bendita (vigor)
  trono: [51, 35, 10], salida: [50, 32, 10],
}
const BARRERAS: Record<string, Pt[]> = {
  guardia: [[39, 26, 8], [39, 27, 8], [39, 28, 8]],               // S1 → J1 (P1+P2; se cierra al pelear)
  osario: [[51, 20, 8], [52, 20, 8]],                             // al agujero, hasta matar al Capitán
  canal: [],                                                      // S2 → J2 (P3+P4; se cierra al pelear): x 22, lo que se pise
  escalinata: [[7, 31, 9], [8, 31, 9], [9, 31, 9]],               // J2 → S3, hasta matar al Campeón
  sello: [[37, 34, 10], [37, 35, 10], [37, 36, 10]],              // S3 → J3 (P5+P6; se sella en la fase 1 del rey)
}
const ARENAS: Record<string, [R, number]> = {
  capitan: [[40, 21, 52, 31], 8], campeon: [[3, 32, 17, 40], 9], rey: [[38, 30, 52, 40], 10],
}
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Esqueleto Errante', [5, 27, 8]], ['Esqueleto Errante', [7, 27, 8]], ['Esqueleto Errante', [6, 30, 8]]],
  P2: [['Esqueleto Errante', [27, 25, 8]], ['Esqueleto Errante', [29, 25, 8]], ['Espectro Juramentado', [28, 28, 8]]],
  Op: [['Guardia Hueco', [27, 36, 8]], ['Guardia Hueco', [29, 36, 8]], ['Espectro Juramentado', [28, 39, 8]]],
  P3: [['Necrofago del Osario', [31, 18, 9]], ['Necrofago del Osario', [33, 18, 9]], ['Espectro Juramentado', [32, 21, 9]]],
  P4: [['Esqueleto Errante', [29, 41, 9]], ['Esqueleto Errante', [31, 41, 9]], ['Guardia Hueco', [30, 44, 9]]],
  P5: [['Guardia Hueco', [27, 18, 10]], ['Guardia Hueco', [29, 18, 10]], ['Doliente', [28, 21, 10]]],
  P6: [['Espectro Juramentado', [26, 39, 10]], ['Guardia Hueco', [26, 36, 10]], ['Espectro Juramentado', [28, 39, 10]]],
}
const ADDS: Record<string, Pt[]> = {
  filas: [[43, 23, 8], [50, 23, 8], [43, 29, 8], [50, 29, 8]],    // «¡Formen filas!»: junto a los sarcófagos
  siervos: [[42, 31, 10], [42, 39, 10], [51, 31, 10], [51, 39, 10]], // Llamado de los Muertos (fase 2 del rey)
}
const COLUMNAS: Pt[] = [[44, 31, 10], [44, 39, 10], [41, 35, 10]]   // Grito Sepulcral: cobertura (Lua les pone el actionid)
const SARCOFAGOS: [number, number, number][] = [[42, 21, 1], [49, 21, 1], [42, 30, 1], [49, 30, 1]]

// ── z8 · Sección 1: la Galería de los Juramentos ─────────────────────────────────────────────────────────────
C.sala(8, 'escalinata de entrada', [2, 45, 9, 53], 'dark stone floor')
C.sala(8, 'corredor de los nichos', [4, 34, 6, 44], 'dark stone floor')
C.sala(8, 'nichos de la guardia', [1, 23, 12, 33], 'gray stone tiles')
C.sala(8, 'paso este', [13, 27, 21, 29], 'dark stone floor')
C.sala(8, 'capilla de las velas', [22, 21, 34, 32], 'gray stone tiles')
C.sala(8, 'el relicario', [24, 34, 32, 40], 'black marble floor')
C.sala(8, 'puerta del relicario', [28, 33, 28, 33], 'black marble floor')
C.sala(8, 'paso a la guardia', [35, 26, 39, 28], 'dark stone floor')
C.sala(8, 'sala de la guardia', [40, 21, 52, 31], 'gray stone tiles')
C.sala(8, 'boca del derrumbe', [51, 20, 52, 20], 'dark stone floor')
C.sala(8, 'cripta rota', [49, 14, 53, 19], 'dark stone floor')
C.contorno(8, 'stone wall', [2, 45, 9, 53], [[4, 44], [5, 44], [6, 44]])
C.linea(8, 'stone wall', 3, 34, 3, 43); C.linea(8, 'stone wall', 7, 34, 7, 43)
C.contorno(8, 'stone wall', [1, 23, 12, 33], [[4, 34], [5, 34], [6, 34], [13, 27], [13, 28], [13, 29]])
C.linea(8, 'stone wall', 13, 26, 21, 26); C.linea(8, 'stone wall', 13, 30, 21, 30)
C.contorno(8, 'stone wall', [22, 21, 34, 32], [[21, 27], [21, 28], [21, 29], [35, 26], [35, 27], [35, 28], [28, 33]])
C.contorno(8, 'stone wall', [24, 34, 32, 40], [[28, 33]])
C.linea(8, 'stone wall', 35, 25, 39, 25); C.linea(8, 'stone wall', 35, 29, 39, 29)
C.contorno(8, 'stone wall', [40, 21, 52, 31], [[39, 26], [39, 27], [39, 28], [51, 20], [52, 20]])
C.contorno(8, 'ruin wall', [49, 14, 53, 19], [[51, 20], [52, 20]])

// ── z9 · Sección 2: el Osario (cueva; los bordes del agua negra se comen 1 casilla: el puente se dibuja de 5) ──
const huesos = (x: number, y: number) => { const v = Math.sin(x * 0.66 + y * 0.35) + Math.cos(y * 0.58 - x * 0.24); return v > 1.2 ? 'dark dirt' : 'cave' }
C.sala(9, 'el derrumbe', [46, 11, 54, 20], huesos)
C.sala(9, 'galería de calaveras', [40, 17, 45, 22], huesos)
C.sala(9, 'el osario mayor', [26, 13, 39, 25], huesos)
C.sala(9, 'bajada a la fosa', [29, 26, 33, 33], huesos)
C.sala(9, 'la fosa común', [24, 34, 36, 45], huesos)
C.sala(9, 'puente del canal', [18, 37, 23, 41], 'stone floor')
C.sala(9, 'la fosa del campeón', [3, 32, 17, 40], 'cave')
C.sala(9, 'paso a la escalinata', [7, 31, 9, 31], 'cave')
C.sala(9, 'la escalinata del rey', [3, 22, 13, 30], 'stone floor')
C.contorno(9, 'bone wall', [3, 22, 13, 30], [[7, 31], [8, 31], [9, 31]])

// ── z10 · Sección 3: la Cámara del Juramento ─────────────────────────────────────────────────────────────────
C.sala(10, 'antesala real', [3, 16, 13, 26], 'white marble floor')
C.sala(10, 'galería de los reyes (paso)', [14, 19, 21, 21], 'black marble floor')
C.sala(10, 'galería de los reyes', [22, 14, 34, 24], 'white marble floor')
C.sala(10, 'paso del sello', [27, 25, 29, 31], 'black marble floor')
C.sala(10, 'sala del sello', [21, 32, 33, 42], 'black marble floor')
C.sala(10, 'puerta del trono', [34, 34, 37, 36], 'black marble floor')
C.sala(10, 'sala del trono', [38, 30, 52, 40], 'white marble floor')
C.contorno(10, 'marble wall', [3, 16, 13, 26], [[14, 19], [14, 20], [14, 21]])
C.linea(10, 'marble wall', 14, 18, 21, 18); C.linea(10, 'marble wall', 14, 22, 21, 22)
C.contorno(10, 'marble wall', [22, 14, 34, 24], [[21, 19], [21, 20], [21, 21], [27, 25], [28, 25], [29, 25]])
C.linea(10, 'marble wall', 26, 26, 26, 31); C.linea(10, 'marble wall', 30, 26, 30, 31)
C.contorno(10, 'marble wall', [21, 32, 33, 42], [[27, 31], [28, 31], [29, 31], [34, 34], [34, 35], [34, 36]])
C.linea(10, 'marble wall', 34, 33, 37, 33); C.linea(10, 'marble wall', 34, 37, 37, 37)
C.contorno(10, 'marble wall', [38, 30, 52, 40], [[37, 34], [37, 35], [37, 36]])

// Cambios de piso: el derrumbe (385) y la escalinata del rey (485 arriba, 1954 abajo)
C.sueloUnico(...P.agujero, 385)
C.sueloUnico(...P.escaleraArriba, 485)
poner(...P.escaleraAbajo, 1954)

// Bordes que no se pisan: el canal de agua negra (D35) y charcos en el osario
for (let y = 28; y <= 48; y++) for (let x = 18; x <= 23; x++) if (!T(x, y, 9)) C.suelo(x, y, 9, 'dirty water', false)
C.cerrarSuelos({ 8: 'dark stone floor', 9: 'stone floor', 10: 'white marble floor' })
const roca: Record<number, [number, number][]> = { 8: C.anillo(8, 'mountain'), 9: C.anillo(9, 'mountain'), 10: C.anillo(10, 'mountain') }
C.mut.borderizeSelection([...C.map.tiles.values()].map(t => ({ x: t.x, y: t.y, z: t.z })))
const comidas = C.reconciliar()
for (let y = 34; y <= 44; y++) if (pisable.has(k3(22, y, 9))) BARRERAS.canal.push([22, y, 9])
// Puerta fija del relicario (cerrada; la palanca de la capilla la abre desde Lua)
poner(...P.puertaRelicario, 6256); pisable.delete(k3(...P.puertaRelicario))
// Columnas del trono: sólidas, Lua les pone el actionid de cobertura (combate/linea_vision.lua)
for (const p of COLUMNAS) { poner(...p, 2152); pisable.delete(k3(...p)) }

// ── Reservas ─────────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { reservar(P[k], 0); for (const [, p] of PACKS[k]) reservar(p, 0) }
for (const k of ['entrada', 'llegadaOsario', 'llegadaCamara', 'subidaCamara', 'capitan', 'campeon', 'rey', 'salida', 'puertaRelicario', 'cofreOpcional', 'palanca', 'inscripcion', 'pila', 'agujero', 'escaleraArriba']) reservar(P[k], 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of ADDS[k]) reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) reservar(p, 0)
reservar(P.capitan, 3); reservar(P.rey, 3); reservar(P.campeon, 2)            // D13
for (let x = 3; x <= 17; x++) for (let y = 34; y <= 38; y++) C.reservado.add(k3(x, y, 9))   // las líneas de carga del Campeón, limpias

// ── Texturas (D34) ───────────────────────────────────────────────────────────────────────────────────────────
C.manchas(8, [0, 14, 55, 55], 'broken stone tile (tiny)', 1.15, 11); C.manchas(8, [0, 14, 55, 55], 'dark rock (tiny)', 1.5, 12)
C.manchas(9, [0, 0, 55, 55], 'gravel ground (tiny)', 1.25, 13); C.manchas(9, [0, 0, 55, 55], 'cave ground (tiny)', 1.5, 14)
C.manchas(10, [0, 0, 55, 55], 'broken stone tile (tiny)', 1.5, 15)

// ── Luces y hogueras («donde hay luz, no hay ceniza») ───────────────────────────────────────────────────────
const BRASERO_ON = 2111, FUEGO_OFF = 30252, HOGUERA_ON = 30254, HOGUERA_OFF = 30252, CARBON = 171
for (const [p, id] of [[P.hoguera1, HOGUERA_ON], [P.hoguera2, HOGUERA_OFF], [P.hoguera3, HOGUERA_OFF]] as [Pt, number][]) { poner(...p, id); pisable.delete(k3(...p)); C.suma('luces') }
// z8: la escalinata alumbrada; los nichos y la capilla, con antorchas apagadas que se encienden al limpiarlos (s1)
luz([8, 46, 8], CARBON); antorcha(3, 44, 8, true)
antorcha(3, 38, 8, false, 's1'); antorcha(4, 22, 8, false, 's1'); antorcha(10, 22, 8, false, 's1'); antorcha(0, 28, 8, false, 's1')
antorcha(25, 20, 8, false, 's1'); antorcha(31, 20, 8, false, 's1'); antorcha(21, 23, 8, false, 's1'); antorcha(21, 31, 8, false, 's1'); antorcha(37, 25, 8, false, 's1')
for (const p of [[40, 21, 8], [52, 21, 8], [40, 31, 8], [52, 31, 8]] as Pt[]) { C.reservado.delete(k3(...p)); luz(p, CARBON) }        // D15
antorcha(26, 33, 8, true); antorcha(31, 33, 8, true)
// z9: el osario a oscuras hasta matar al Capitán (s2)
for (const p of [[53, 12, 9], [41, 21, 9], [27, 14, 9], [38, 24, 9], [25, 44, 9], [35, 35, 9]] as Pt[]) luz(p, FUEGO_OFF, 's2')
for (const p of [[3, 32, 9], [17, 32, 9], [3, 40, 9], [17, 40, 9]] as Pt[]) { C.reservado.delete(k3(...p)); luz(p, BRASERO_ON) }  // la fosa del campeón (D15)
antorcha(4, 21, 9, false, 's3'); antorcha(12, 21, 9, false, 's3')
// z10: la cámara del juramento (s3 al matar al Campeón) y el trono (al limpiar P5 y P6)
antorcha(5, 15, 10, false, 's3'); antorcha(11, 15, 10, false, 's3'); antorcha(24, 13, 10, false, 's3'); antorcha(32, 13, 10, false, 's3')
antorcha(20, 34, 10, false, 's3'); antorcha(20, 40, 10, false, 's3'); antorcha(26, 28, 10, false, 's3')
for (const p of [[38, 30, 10], [52, 30, 10], [38, 40, 10], [52, 40, 10]] as Pt[]) { C.reservado.delete(k3(...p)); luz(p, 2115) }
antorcha(40, 29, 10, false, 'trono'); antorcha(50, 29, 10, false, 'trono'); antorcha(37, 31, 10, false, 'trono'); antorcha(37, 39, 10, false, 'trono')

// ── Decoración y set-pieces (D32, D34) ───────────────────────────────────────────────────────────────────────
// z8: escalinata con la estatua del rey (hito), nichos con ataúdes, la capilla con su altar y velas, el relicario
HITOS.push(['entrada', [8, 49, 8], 'estatua del rey sin rostro'])
doodad(8, 49, 8, 'king statue', 'hitos'); doodad(2, 46, 8, 'cobweb'); doodad(9, 53, 8, 'cobweb'); doodad(2, 50, 8, 'skeletons')
for (const [x, y] of [[4, 35], [6, 38], [4, 41], [6, 43]] as [number, number][]) doodad(x, y, 8, elegir(['bones', 'skeletons']))
for (const [x, y] of [[1, 23], [3, 23], [9, 23], [11, 23], [1, 32], [11, 32]] as [number, number][]) doodad(x, y, 8, 'stone coffin (no rose)', 'set-piece')
doodad(12, 25, 8, 'cobweb'); doodad(1, 26, 8, 'skeletons'); doodad(12, 31, 8, 'bones')
salpicar(8, [1, 23, 12, 33], 0.05, [3116, 3115, 3114, 2696], 'huesos')
// capilla: altar con velas al norte, bancos rotos, el cetro roto (set-piece), el relicario detrás
deco(28, 21, 8, 3524, 'set-piece'); doodad(26, 21, 8, 'lit skull lamp'); doodad(30, 21, 8, 'lit skull lamp')
doodad(23, 30, 8, 'wooden trash'); doodad(33, 30, 8, 'wooden trash'); doodad(22, 22, 8, 'cobweb'); doodad(34, 31, 8, 'skeletons')
salpicar(8, [22, 21, 34, 32], 0.05, [3116, 3115, 2696, 2697], 'huesos')
HITOS.push(['puerta de la guardia', [37, 25, 8], 'antorcha del paso'])
C.reservado.delete(k3(...P.inscripcion)); deco(...P.inscripcion, 2342, 'set-piece'); reservar(P.inscripcion, 0); doodad(24, 40, 8, 'stack of scrolls'); doodad(32, 34, 8, 'large trunk')
for (const [x, y] of [[30, 34], [24, 38], [32, 37]] as [number, number][]) deco(x, y, 8, elegir([2471, 2523]))
// sala de la guardia: 4 sarcófagos de los que se levanta la guardia, esqueletos de los que ya cayeron
for (const [x, y] of SARCOFAGOS) doodad(x, y, 8, 'sarcophagus', 'set-piece')
doodad(52, 26, 8, 'skeletons'); doodad(40, 25, 8, 'bones')
doodad(49, 14, 8, 'cobweb'); doodad(53, 18, 8, 'skeletons'); deco(50, 17, 8, 3116)
// z9: el osario — columnas de calaveras, montones de huesos, la fosa común
HITOS.push(['llegada al osario', [48, 13, 9], 'columna de calaveras'])
doodad(48, 13, 9, 'skull pillar', 'set-piece'); doodad(54, 19, 9, 'skeletons'); doodad(46, 19, 9, 'bones'); doodad(53, 16, 9, 'fossilised spine', 'set-piece')
for (const [x, y] of [[27, 14], [38, 14], [27, 24], [38, 24]] as [number, number][]) if (!C.reservado.has(k3(x, y, 9)) && pisable.has(k3(x, y, 9)) && !(x === 27 && y === 14) && !(x === 38 && y === 24)) doodad(x, y, 9, 'skull pillar', 'set-piece')
doodad(30, 13, 9, 'skeletons'); doodad(36, 25, 9, 'skeletons'); doodad(26, 20, 9, 'bones'); doodad(39, 18, 9, 'bones')
salpicar(9, [26, 13, 39, 25], 0.08, [3116, 3115, 3114, 3132, 3133], 'huesos')
doodad(24, 34, 9, 'skeletons', 'set-piece'); doodad(36, 45, 9, 'skeletons'); doodad(24, 45, 9, 'fossilised spine', 'set-piece')
salpicar(9, [24, 34, 36, 45], 0.10, [3116, 3115, 3114, 3132, 3133], 'huesos')
HITOS.push(['puente del canal', [25, 44, 9], 'fuego de la fosa'])
salpicar(9, [3, 39, 17, 40], 0.05, [3116, 3115], 'huesos')
HITOS.push(['llegada a la escalinata', [10, 28, 9], 'pila de agua bendita'])
doodad(3, 30, 9, 'skeletons'); doodad(13, 22, 9, 'cobweb')
// z10: estatuas de los reyes del juramento, alfombra roja al trono
HITOS.push(['llegada a la cámara', [11, 18, 10], 'estatua del rey'])
doodad(11, 18, 10, 'king statue', 'set-piece'); doodad(4, 17, 10, 'knight statue'); doodad(13, 25, 10, 'knight statue')
for (const [x, y, n] of [[22, 14, 'king statue'], [26, 14, 'knight statue'], [30, 14, 'king statue'], [34, 14, 'knight statue'], [22, 24, 'mage statue'], [34, 24, 'mage statue']] as [number, number, string][]) doodad(x, y, 10, n, 'set-piece')
for (let y = 19; y <= 21; y++) for (let x = 15; x <= 33; x++) C.mut.paintCarpet(x, y, 10, cbr('red carpet'))
doodad(21, 32, 10, 'cobweb'); doodad(33, 42, 10, 'skeletons'); doodad(21, 42, 10, 'stone coffin (no rose)', 'set-piece'); doodad(33, 32, 10, 'stone coffin (no rose)', 'set-piece')
salpicar(10, [21, 32, 33, 42], 0.04, [3116, 2696], 'huesos')
for (let x = 38; x <= 50; x++) C.mut.paintCarpet(x, 35, 10, cbr('red carpet'))
doodad(...P.trono, 'large throne', 'set-piece'); doodad(52, 33, 10, 'skeletons'); doodad(52, 37, 10, 'skeletons')
// sobre la roca del anillo: piedras y huesos sueltos
for (const z of [8, 9, 10]) for (const [x, y] of roca[z]) if (azar() < 0.18 && T(x, y, z)!.items.length <= 2) decoFuera(x, y, z, elegir([13157, 13158, 13159, 13160, 1855]), 'roca')
C.sellar({ 8: [13157, 13158], 9: [13157, 13158, 13159], 10: [13157, 13158] })
C.fin()

// ── Comprobaciones ───────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['llegada al osario', P.llegadaOsario], ['llegada a la cámara', P.llegadaCamara],
  ['puerta de la guardia', [38, 27, 9 - 1]], ['puente del canal', [21, 39, 9]], ['llegada a la escalinata', [8, 30, 9]]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.capitan, [51, 16, 8], P.agujero, P.llegadaOsario, P.P3, P.P4, [20, 39, 9], P.campeon, [8, 30, 9], P.escaleraArriba,
  P.llegadaCamara, P.P5, P.P6, P.rey, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Capitan: P.capitan, Campeon: P.campeon, Rey: P.rey },
  PUERTAS: [6256], cerradas: [P.puertaRelicario],
  noAlcanzar: ['agujero', 'escaleraArriba', 'escaleraAbajo', 'hoguera1', 'hoguera2', 'hoguera3', 'palanca', 'puertaRelicario', 'cofreOpcional', 'inscripcion', 'pila', 'trono'],
  cerradoNoLlega: [P.capitan, P.llegadaOsario, P.rey, P.Op],
  secciones: [[P.llegadaOsario, [P.campeon, P.escaleraArriba, P.llegadaCamara]], [P.llegadaCamara, [P.rey, P.salida]], [[44, 28, 8], [P.P3, P.llegadaOsario]]],
  limites: { trans: [1000, 3000], pasos: [250, 450] },
})
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}; barrera del canal: ${BARRERAS.canal.length}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, JSON.stringify(T(x, y, z)?.items.map(i => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'clip', 'bottom', 'top'].includes(k))]))) }
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: LADO, pisos: [8, 10], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  columnas: COLUMNAS.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'CriptaPlano', generador: 'tools/map-editor/scripts/construir_cripta_v2.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
