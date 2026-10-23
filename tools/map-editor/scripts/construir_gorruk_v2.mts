// EL SALÓN DE GORRUK v2: plantilla de instancia (vault OT-MMO/dungeons/gorruk-v2.md, reglas-dungeons.md D1-D40,
// piloto-fortaleza.md §8). Reproducible: parte de un mapa vacío y escribe la plantilla entera (lib_plantilla.mts).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_gorruk_v2.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   server/world/instancias/gorruk.otbm        plantilla dibujada desde (0,0), 56 × 56, pisos z9-z11, sin pueblos ni XML
//   server/scripts/gorruk/plano.lua             puntos relativos que usa gorruk.lua (GorrukPlano; generado)
//   tools/map-editor/data/instancias/gorruk.json  plano por casilla (render y minimapa)
// Solo suelo, muros y deco fija (D40): monstruos, barreras, la puerta del almacén que se abre, el cofre, el barril,
// el portal de salida y los actionid los pone Lua (gorruk.lua + dungeon.lua). Luces de las secciones 2 y 3 y hogueras
// 2 y 3 APAGADAS: Lua las enciende al limpiar (D19).
//
// Pisos (relativo a la esquina del hueco):
//   z9  Las galerías de los esclavistas (mina: raíles, vagonetas, celdas): boca del pozo de carga (entrada, hoguera 1)
//       → P1 galería de las vagonetas → P2 las celdas (esclavo encadenado: abre el almacén) → [almacén de lingotes,
//       opcional] → el patio de carga se abre → J1 Capataz Skarn (carriles de vagoneta) → la grieta helada (agujero)
//   z10 El Pozo Helado (hielo, lago helado como borde): repisa → P3 cueva de los trolls → orilla oeste → P4 altar de
//       escarcha → puente de hielo → J2 Rompehielo en la isla (redonda, diámetro 11) → puente este → la escalera tallada
//   z11 Las fraguas de los Colmillos (piedra tallada, lava): rellano → P5 la fragua → P6 la sala de armas →
//       J3 Gorruk Rompehielos en el trono tallado (13 × 11) con dos cuarteles laterales
import path from 'node:path'
import { plantilla, RAIZ, k3, pt, mapa, wb, db, cbr, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/gorruk.otbm'))
const SALIDA_LUA = path.resolve(arg('--salida-lua') ?? path.join(RAIZ, 'server/scripts/gorruk/plano.lua'))
const SALIDA_JSON = path.resolve(arg('--salida-json') ?? path.join(RAIZ, 'tools/map-editor/data/instancias/gorruk.json'))

const LADO = 56
const C = await plantilla({ nombre: 'Gorruk v2', lado: LADO, semilla: 20261024, descripcion: '[INSTANCIA] El salón de Gorruk v2 (tools/map-editor/scripts/construir_gorruk_v2.mts)' })
const { T, azar, elegir, pisable, reservar, deco, decoFuera, doodad, luz, antorcha, salpicar, poner, HITOS, LUCES } = C

// ── Puntos con nombre (los usa gorruk.lua) ───────────────────────────────────────────────────────────────────
const P: Record<string, Pt> = {
  entrada: [5, 50, 9],
  agujero: [51, 15, 9], llegadaPozo: [51, 15, 10],              // la grieta helada: agujero sin vuelta (D23)
  escaleraArriba: [37, 25, 10], escaleraAbajo: [37, 25, 11], llegadaFragua: [37, 24, 11], subidaFragua: [37, 26, 10],
  P1: [6, 28, 9], P2: [28, 26, 9], Op: [28, 37, 9],
  P3: [32, 6, 10], P4: [7, 25, 10],
  P5: [22, 19, 11], P6: [20, 39, 11],
  skarn: [46, 26, 9], rompehielo: [23, 26, 10], gorruk: [39, 38, 11],
  hoguera1: [3, 52, 9], hoguera2: [41, 30, 9], hoguera3: [39, 29, 10],
  esclavo: [33, 23, 9], puertaAlmacen: [28, 33, 9], cofreOpcional: [31, 39, 9],
  barrilEscarcha: [35, 23, 10],                                   // respiro tras Rompehielo: aguamiel helada
  trono: [43, 38, 11], salida: [41, 35, 11],
}
const ISLA = { c: [23, 26] as [number, number], r: 6 }             // la orilla se come el anillo exterior: queda ≈ diámetro 11
const BARRERAS: Record<string, Pt[]> = {
  patio: [[39, 26, 9], [39, 27, 9], [39, 28, 9]],                 // S1 → J1 (abre al limpiar P1+P2; se cierra al pelear)
  grieta: [[51, 20, 9], [52, 20, 9]],                             // al agujero, hasta matar a Skarn
  puente: [],                                                     // S2 → J2 (P3+P4; se cierra al pelear): x 16, lo que se pise
  escalera: [],                                                   // J2 → S3, hasta matar a Rompehielo: x 30, lo que se pise
  trono: [[30, 37, 11], [30, 38, 11], [30, 39, 11]],              // S3 → J3 (P5+P6; se cierra al pelear)
  cuartelN: [[37, 32, 11]], cuartelS: [[37, 44, 11]],             // la guardia de Gorruk al 50 %
}
const ARENAS: Record<string, [R, number]> = {
  skarn: [[40, 21, 52, 31], 9], rompehielo: [[18, 21, 28, 31], 10], gorruk: [[31, 33, 43, 43], 11],
}
// J1: cuatro carriles de vagoneta de 3 de ancho (franjas, D11: 4 × 3 = 12 × 11) que cruzan el patio de norte a sur
const CARRILES: [number, number][] = [[40, 42], [43, 45], [46, 48], [49, 51]]
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Orco Minero', [5, 27, 9]], ['Orco Minero', [7, 27, 9]], ['Orco Berserker', [6, 30, 9]]],
  P2: [['Orco Berserker', [27, 25, 9]], ['Orco Berserker', [29, 25, 9]], ['Chaman Orco', [28, 28, 9]]],
  Op: [['Orco Guerrero', [27, 36, 9]], ['Orco Guerrero', [29, 36, 9]], ['Orco Lancero', [28, 39, 9]]],
  P3: [['Orco Berserker', [32, 7, 10]], ['Troll de Escarcha', [31, 5, 10]], ['Troll de Escarcha', [33, 5, 10]]],
  P4: [['Troll de Escarcha', [6, 24, 10]], ['Troll de Escarcha', [8, 24, 10]], ['Chaman Orco', [7, 27, 10]]],
  P5: [['Orco Guerrero', [21, 18, 11]], ['Orco Guerrero', [23, 18, 11]], ['Chaman Orco', [22, 21, 11]]],
  P6: [['Orco Lancero', [20, 41, 11]], ['Orco Berserker', [19, 38, 11]], ['Orco Berserker', [21, 38, 11]]],
}
const ADDS: Record<string, Pt[]> = {
  skarnMina: [[41, 22, 9], [51, 22, 9]],                          // «¡A picar!» al 50 %: dos mineros por las bocas del patio
  grietas: [[19, 23, 10], [27, 23, 10], [19, 29, 10], [27, 29, 10]], // trolls del Aullido helado
  guardiaN: [[37, 30, 11], [37, 31, 11]], guardiaS: [[37, 46, 11], [37, 45, 11]],
}

// ── z9 · Sección 1: la mina de los esclavistas ───────────────────────────────────────────────────────────────
const vetas = (x: number, y: number) => { const v = Math.sin(x * 0.7 + y * 0.31) + Math.cos(y * 0.53 - x * 0.27); return v > 1.15 ? 'dark dirt' : v < -1.2 ? 'rock soil' : 'cave' }
C.sala(9, 'boca del pozo de carga', [2, 45, 9, 53], vetas)
C.sala(9, 'túnel sur', [4, 34, 6, 44], vetas)
C.sala(9, 'galería de las vagonetas', [1, 23, 12, 33], vetas)
C.sala(9, 'paso este', [13, 27, 21, 29], vetas)
C.sala(9, 'las celdas', [22, 21, 34, 32], 'stone floor')
C.sala(9, 'almacén de lingotes', [24, 34, 32, 40], 'wooden floor')
C.sala(9, 'puerta del almacén', [28, 33, 28, 33], 'wooden floor')
C.sala(9, 'paso al patio', [35, 26, 39, 28], 'stone floor')
C.sala(9, 'patio de carga', [40, 21, 52, 31], (x) => CARRILES.some(([a, b]) => x === (a + b) / 2) ? 'rock soil' : 'stone floor')
C.sala(9, 'boca de la grieta', [51, 20, 52, 20], 'cave')
C.sala(9, 'repisa de la grieta', [49, 14, 53, 19], 'cave')
// celdas al norte de la sala (barrotes en la pared; dentro, paja y huesos)
const CELDAS: [number, number][] = [[24, 19], [27, 19], [30, 19], [33, 19]]
for (const [cx, cy] of CELDAS) { C.suelo(cx, cy, 9, 'stone floor', false); C.suelo(cx, cy + 1, 9, 'stone floor', false) }
C.contorno(9, 'stone wall', [22, 21, 34, 32], [[21, 27], [21, 28], [21, 29], [35, 26], [35, 27], [35, 28], [28, 33], ...CELDAS.map(([x]) => [x, 20] as [number, number])])
for (const [cx, cy] of CELDAS) { C.linea(9, 'stone wall', cx - 1, cy - 1, cx - 1, cy); C.linea(9, 'stone wall', cx + 1, cy - 1, cx + 1, cy); C.linea(9, 'stone wall', cx, cy - 1, cx, cy - 1) }
C.contorno(9, 'wooden wall', [24, 34, 32, 40], [[28, 33]])
C.linea(9, 'stone wall', 35, 25, 39, 25); C.linea(9, 'stone wall', 35, 29, 39, 29)
C.contorno(9, 'stone wall', [40, 21, 52, 31], [[39, 26], [39, 27], [39, 28], [51, 20], [52, 20]])

// ── z10 · Sección 2: el Pozo Helado (los bordes de la orilla y de la montaña de hielo se comen 1 casilla: las salas
// se dibujan 1 más grandes por esos lados) ────────────────────────────────────────────────────────────────────
C.sala(10, 'repisa helada', [45, 10, 55, 20], 'ice')
C.sala(10, 'orilla norte', [21, 6, 47, 11], 'ice')
C.sala(10, 'cueva de los trolls', [25, 1, 39, 6], 'ice')
C.sala(10, 'orilla oeste', [9, 6, 21, 11], 'ice')
C.sala(10, 'bajada oeste', [8, 11, 13, 19], 'ice')
C.sala(10, 'altar de escarcha', [1, 19, 13, 32], 'ice')
C.sala(10, 'puente de hielo oeste', [14, 24, 16, 28], 'ice stone floor')
C.circulo(10, 'la isla de Rompehielo', ISLA.c[0], ISLA.c[1], ISLA.r, 'ice')
C.sala(10, 'puente de hielo este', [30, 24, 33, 28], 'ice stone floor')
C.sala(10, 'cámara de la escalera', [34, 22, 40, 30], 'ice stone floor')
C.contorno(10, 'frozen wall', [34, 22, 40, 30], [[33, 24], [33, 25], [33, 26], [33, 27], [33, 28]])

// ── z11 · Sección 3: las fraguas y el trono ─────────────────────────────────────────────────────────────────
C.sala(11, 'rellano de la fragua', [33, 18, 42, 26], 'dark stone floor')
C.sala(11, 'paso a la fragua', [29, 19, 32, 21], 'dark stone floor')
C.sala(11, 'la fragua', [16, 14, 28, 24], 'dark stone floor')
C.sala(11, 'pasillo sur', [20, 25, 22, 33], 'dark stone floor')
C.sala(11, 'sala de armas', [14, 34, 26, 43], 'dark stone floor')
C.sala(11, 'puerta del trono', [27, 37, 30, 39], 'dark stone floor')
C.sala(11, 'el trono tallado', [31, 33, 43, 43], 'dark stone floor')
C.sala(11, 'cuartel norte', [36, 29, 38, 32], 'dark stone floor')
C.sala(11, 'cuartel sur', [36, 44, 38, 47], 'dark stone floor')
C.contorno(11, 'stone wall', [33, 18, 42, 26], [[32, 19], [32, 20], [32, 21]])
C.contorno(11, 'stone wall', [16, 14, 28, 24], [[29, 19], [29, 20], [29, 21], [20, 25], [21, 25], [22, 25]])
C.linea(11, 'stone wall', 19, 26, 19, 33); C.linea(11, 'stone wall', 23, 26, 23, 33)
C.contorno(11, 'stone wall', [14, 34, 26, 43], [[20, 33], [21, 33], [22, 33], [27, 37], [27, 38], [27, 39]])
C.linea(11, 'stone wall', 27, 36, 30, 36); C.linea(11, 'stone wall', 27, 40, 30, 40)
C.contorno(11, 'stone wall', [31, 33, 43, 43], [[30, 37], [30, 38], [30, 39], [37, 32], [37, 44]])
C.contorno(11, 'stone wall', [36, 29, 38, 31], [[37, 32]]); C.contorno(11, 'stone wall', [36, 45, 38, 47], [[37, 44]])
C.linea(11, 'stone wall', 36, 32, 36, 32); C.linea(11, 'stone wall', 38, 32, 38, 32); C.linea(11, 'stone wall', 36, 44, 36, 44); C.linea(11, 'stone wall', 38, 44, 38, 44)

// Cambios de piso: el agujero de la grieta (385) y la escalera tallada (485 arriba, 1954 abajo)
C.sueloUnico(...P.agujero, 385)
C.sueloUnico(...P.escaleraArriba, 485)
poner(...P.escaleraAbajo, 1954)

// Bordes que no se pisan: el lago helado (agua) en z10; la lava de la fragua en z11 (D33, D35)
for (let y = 12; y <= 36; y++) for (let x = 14; x <= 44; x++) if (!T(x, y, 10)) C.suelo(x, y, 10, 'sea', false)
for (let y = 15; y <= 16; y++) for (let x = 24; x <= 27; x++) C.sueloId(x, y, 11, 728, 'lava', false)
for (const [x, y] of [[17, 23], [18, 23], [17, 24], [18, 24]] as [number, number][]) C.sueloId(x, y, 11, 728, 'lava', false)
// Muros con su suelo debajo; roca alrededor (1 casilla): montaña en la mina y la fragua, montaña de hielo en el pozo
C.cerrarSuelos({ 9: 'stone floor', 10: 'ice stone floor', 11: 'dark stone floor' })
const roca: Record<number, [number, number][]> = { 9: C.anillo(9, 'mountain'), 10: C.anillo(10, 'ice mountain'), 11: C.anillo(11, 'mountain') }
C.mut.borderizeSelection([...C.map.tiles.values()].map(t => ({ x: t.x, y: t.y, z: t.z })))
const comidas = C.reconciliar()
// las barreras de los puentes: toda la columna que quede pisable
for (const [n, x] of [['puente', 16], ['escalera', 30]] as [string, number][]) for (let y = 22; y <= 30; y++) if (pisable.has(k3(x, y, 10))) BARRERAS[n].push([x, y, 10])
// Raíles (visuales, se pisan; los topes de los extremos no: acaban dentro de la roca o del muro)
const wbRail = wb('railways')
const rail = (z: number, x0: number, y0: number, x1: number, y1: number) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) C.mut.paintWall(x, y, z, wbRail) }
rail(9, 5, 22, 5, 54)
for (const [a, b] of CARRILES) rail(9, (a + b) / 2, 20, (a + b) / 2, 32)
for (const t of C.map.tiles.values()) if (pisable.has(k3(t.x, t.y, t.z)) && t.items.some(i => flags(i.id).unpass)) throw new Error(`un raíl bloquea (${t.x},${t.y},${t.z})`)
// Puerta fija del almacén (cerrada; Lua le pone actionid y la abre)
poner(...P.puertaAlmacen, 6256); pisable.delete(k3(...P.puertaAlmacen))

// ── Reservas (nada de deco donde van monstruos, llegadas, barreras, usables y jefes) ─────────────────────────
for (const k of Object.keys(PACKS)) { reservar(P[k], 0); for (const [, p] of PACKS[k]) reservar(p, 0) }
for (const k of ['entrada', 'llegadaPozo', 'llegadaFragua', 'subidaFragua', 'skarn', 'rompehielo', 'gorruk', 'salida', 'puertaAlmacen', 'cofreOpcional', 'esclavo', 'barrilEscarcha', 'agujero', 'escaleraArriba']) reservar(P[k], 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of ADDS[k]) reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) reservar(p, 0)
reservar(P.skarn, 3); reservar(P.gorruk, 3); reservar(P.rompehielo, 2)        // D13
for (const [a, b] of CARRILES) for (let y = 21; y <= 31; y++) for (let x = a; x <= b; x++) C.reservado.add(k3(x, y, 9))   // carriles limpios

// ── Texturas (D34: ≥ 4 variantes por bioma) ──────────────────────────────────────────────────────────────────
C.manchas(9, [2, 21, 21, 53], 'loose gravel', 1.35, 1); C.manchas(9, [22, 21, 34, 32], 'broken stone tile (tiny)', 1.2, 2)
C.manchas(9, [35, 26, 52, 31], 'rock ground (tiny)', 1.45, 3, x => !CARRILES.some(([a, b]) => x >= a && x <= b))
C.manchas(10, [0, 0, 55, 40], 'snow (tiny)', 1.05, 4); C.manchas(10, [0, 0, 55, 40], 'ice2 (tiny)', 1.4, 7)
C.manchas(11, [14, 14, 42, 43], 'dark rock (tiny)', 1.2, 5); C.manchas(11, [16, 14, 28, 24], 'small lava cracks (tiny)', 1.5, 6)

// ── Luces y hogueras ─────────────────────────────────────────────────────────────────────────────────────────
const BRASERO_ON = 2111, FUEGO_OFF = 30252, HOGUERA_ON = 30254, HOGUERA_OFF = 30252
for (const [p, id] of [[P.hoguera1, HOGUERA_ON], [P.hoguera2, HOGUERA_OFF], [P.hoguera3, HOGUERA_OFF]] as [Pt, number][]) { poner(...p, id); pisable.delete(k3(...p)); C.suma('luces') }
// z9: la mina está habitada (luces encendidas, como el campamento de la Fortaleza)
luz([8, 46, 9], BRASERO_ON); luz([2, 25, 9], BRASERO_ON); luz([11, 31, 9], BRASERO_ON); luz([17, 27, 9], BRASERO_ON)
antorcha(25, 20, 9, true); antorcha(31, 20, 9, true); antorcha(21, 23, 9, true); antorcha(21, 31, 9, true); antorcha(37, 25, 9, true); antorcha(25, 33, 9, true)
for (const p of [[40, 21, 9], [52, 21, 9], [40, 31, 9], [52, 31, 9]] as Pt[]) { C.reservado.delete(k3(...p)); luz(p, BRASERO_ON) }  // D15: 4 luces en las esquinas
// z10: el pozo a oscuras hasta matar a Skarn (s2)
for (const p of [[47, 18, 10], [24, 8, 10], [37, 3, 10], [11, 8, 10], [3, 21, 10], [11, 30, 10]] as Pt[]) luz(p, FUEGO_OFF, 's2')
for (const p of [[19, 22, 10], [27, 22, 10], [19, 30, 10], [27, 30, 10]] as Pt[]) if (pisable.has(k3(...p)) && !C.reservado.has(k3(...p))) luz(p, BRASERO_ON)
antorcha(36, 21, 10, false, 's3'); antorcha(33, 29, 10, false, 's3')
// z11: la fragua (s3, al matar a Rompehielo) y el trono (al limpiar P5 y P6)
for (const p of [[34, 19, 11], [41, 25, 11]] as Pt[]) luz(p, FUEGO_OFF, 's3')
antorcha(18, 13, 11, false, 's3'); antorcha(26, 13, 11, false, 's3'); antorcha(13, 36, 11, false, 's3'); antorcha(13, 41, 11, false, 's3'); antorcha(19, 29, 11, false, 's3')
for (const p of [[31, 33, 11], [43, 33, 11], [31, 43, 11], [43, 43, 11]] as Pt[]) { C.reservado.delete(k3(...p)); luz(p, 2115) }
antorcha(33, 32, 11, false, 'trono'); antorcha(41, 32, 11, false, 'trono'); antorcha(30, 34, 11, false, 'trono'); antorcha(30, 42, 11, false, 'trono')

// ── Decoración y set-pieces (D32, D34) ───────────────────────────────────────────────────────────────────────
const PIEDRAS = [1855, 1856, 1857, 1858, 4579]
// Boca del pozo de carga: vagoneta cargada (hito de la entrada), herramientas, cajas
doodad(8, 48, 9, 'railway cart', 'hitos'); HITOS.push(['entrada', [8, 48, 9], 'vagoneta cargada'])
doodad(2, 46, 9, 'toolbox'); doodad(9, 52, 9, 'lumberjack stuff'); deco(2, 49, 9, 2471); deco(3, 49, 9, 2471)
salpicar(9, [2, 45, 9, 53], 0.12, PIEDRAS, 'piedras')
salpicar(9, [4, 34, 6, 44], 0.10, PIEDRAS, 'piedras', x => x !== 5)
// Galería de las vagonetas (P1): vagoneta volcada, carro orco, chatarra, puntales
doodad(10, 24, 9, 'railway cart 2', 'set-piece'); doodad(2, 32, 9, 'orc wagon', 'set-piece'); doodad(11, 27, 9, 'metal trash', 'set-piece')
doodad(2, 23, 9, 'leaning planks'); doodad(12, 33, 9, 'planks'); deco(1, 28, 9, 2523); deco(12, 23, 9, 2471)
salpicar(9, [1, 23, 12, 33], 0.10, PIEDRAS, 'piedras', x => x !== 5)
salpicar(9, [13, 27, 21, 29], 0.08, PIEDRAS, 'piedras')
// Las celdas (P2): barrotes, paja y huesos dentro; el esclavo encadenado (set-piece y usable: abre el almacén)
for (const [cx, cy] of CELDAS) { poner(cx, cy + 1, 9, 2184); pisable.delete(k3(cx, cy + 1, 9)); if (azar() < 0.5) C.mut.paintDoodad(cx, cy, 9, db('bones')); else poner(cx, cy, 9, elegir([5484, 5486, 5488])) }
C.reservado.delete(k3(...P.esclavo)); doodad(...P.esclavo, 'cage with a victim', 'set-piece'); reservar(P.esclavo, 0)
doodad(23, 22, 9, 'wall chain', 'set-piece'); doodad(22, 31, 9, 'pillory', 'set-piece'); doodad(34, 31, 9, 'torture machine', 'set-piece')
doodad(23, 30, 9, 'bones'); doodad(32, 30, 9, 'bones'); deco(34, 21, 9, 2523)
salpicar(9, [22, 21, 34, 32], 0.10, [5484, 5485, 5486, 5487, 5488, 5489, 5490], 'paja')
HITOS.push(['puerta del patio', [37, 25, 9], 'antorcha del paso'])
// Almacén de lingotes (opcional, D29c): cajas, rollos de cuentas, un arcón (el cofre usable lo pone Lua)
for (const [x, y] of [[24, 34], [25, 34], [24, 35], [32, 34], [32, 35], [24, 40]] as [number, number][]) deco(x, y, 9, elegir([2471, 2473, 2523]))
doodad(26, 40, 9, 'stack of scrolls', 'set-piece'); doodad(30, 34, 9, 'wooden chest')
salpicar(9, [24, 34, 32, 40], 0.10, [2471, 2473, 2523, 3141], 'cajas')
// Paso al patio y patio de carga (J1): mineral y chatarra fuera de los carriles
salpicar(9, [35, 26, 39, 28], 0.06, PIEDRAS, 'piedras')
deco(52, 26, 9, 2523); deco(52, 27, 9, 2471); doodad(52, 24, 9, 'metal trash')
// La grieta: hielo que sube por el agujero, huesos
doodad(49, 14, 9, 'hanging ice', 'set-piece'); doodad(53, 18, 9, 'small snowy rocks'); doodad(49, 18, 9, 'bones')
// z10: el pozo helado — esclavos congelados, témpanos en el lago, montones de nieve
HITOS.push(['llegada al pozo', [48, 12, 10], 'esclavo congelado'])
doodad(48, 12, 10, 'frozen human (warrior)', 'set-piece'); doodad(54, 19, 10, 'snow drift'); doodad(46, 19, 10, 'small snowy rocks')
doodad(28, 2, 10, 'snowy rocks', 'set-piece'); doodad(36, 6, 10, 'bones', 'set-piece'); doodad(26, 5, 10, 'frozen human (wizard male)', 'set-piece')
doodad(2, 20, 10, 'snow drift'); doodad(12, 31, 10, 'frozen human (druid)', 'set-piece'); doodad(2, 31, 10, 'small snowy rocks')
salpicar(10, [0, 0, 55, 40], 0.03, [1855, 1857], 'piedras')
HITOS.push(['puente de la isla', [11, 30, 10], 'fuego del altar'])
for (let y = 12; y <= 36; y++) for (let x = 14; x <= 44; x++) {
  const t = T(x, y, 10); if (!t || C.brocha.get(k3(x, y, 10)) !== 'sea' || t.items.length > 1) continue
  if (azar() < 0.05) { C.mut.paintCarpet(x, y, 10, cbr('ice floe')); C.suma('témpanos') }
}
doodad(40, 15, 10, 'iceberg', 'set-piece'); doodad(16, 34, 10, 'iceberg', 'set-piece'); doodad(42, 33, 10, 'floating ice')
doodad(25, 31, 10, 'bones'); doodad(21, 21, 10, 'bones')
HITOS.push(['llegada a la escalera', [36, 25, 10], 'la escalera tallada'])
doodad(40, 22, 10, 'snow drift'); doodad(34, 30, 10, 'small snowy rocks')
// z11: la fragua (caldero, armeros, chatarra), la sala de armas (estandartes, trofeos), el trono tallado
HITOS.push(['llegada a la fragua', [40, 20, 11], 'caldero de la fragua'])
doodad(40, 20, 11, 'large cauldron', 'set-piece'); doodad(33, 25, 11, 'metal trash'); deco(42, 18, 11, 2523)
doodad(17, 14, 11, 'weapon rack', 'set-piece'); doodad(28, 23, 11, 'armor rack', 'set-piece'); doodad(16, 21, 11, 'metal trash')
doodad(20, 22, 11, 'wooden trash'); doodad(26, 20, 11, 'metal trash'); doodad(18, 16, 11, 'metal trash')
salpicar(11, [16, 14, 28, 24], 0.09, [1855, 1857, 3116, 2471, 2523], 'piedras')
doodad(14, 34, 11, 'weapon rack'); doodad(26, 34, 11, 'weapon rack'); doodad(14, 43, 11, 'armor rack'); doodad(26, 43, 11, 'orc trophy', 'set-piece')
for (const x of [16, 24]) deco(x, 34, 11, elegir([7789, 7790, 7791]), 'estandartes')
doodad(17, 36, 11, 'weapon rack'); doodad(23, 36, 11, 'weapon rack'); doodad(15, 40, 11, 'metal trash')
salpicar(11, [14, 34, 26, 43], 0.08, [1855, 3116, 2471, 2523], 'piedras')
salpicar(11, [33, 18, 42, 26], 0.06, [1855, 3116, 2471], 'piedras')
// trono: el sitial de Gorruk al este, estandartes de los Colmillos, 2 columnas fuera del radio del jefe, la alfombra,
// la mesa con el registro de envíos (la pista del faro la da Lua al morir Gorruk)
doodad(...P.trono, 'stone throne', 'set-piece')
for (let x = 32; x <= 42; x++) C.mut.paintCarpet(x, 38, 11, cbr('red carpet'))
for (const [x, y] of [[43, 35], [43, 41]] as [number, number][]) deco(x, y, 11, elegir([7792, 7793, 7794]), 'estandartes')
deco(34, 35, 11, 2152, 'columnas'); deco(34, 41, 11, 2152, 'columnas')
doodad(43, 40, 11, 'stack of scrolls', 'set-piece'); doodad(33, 42, 11, 'bones'); doodad(32, 34, 11, 'orc trophy')
doodad(37, 29, 11, 'weapon rack'); doodad(37, 47, 11, 'weapon rack')
// sobre la roca del anillo: piedras y bloques sueltos (que el borde no sea una franja vacía)
for (const z of [9, 10, 11]) for (const [x, y] of roca[z]) if (azar() < 0.18 && T(x, y, z)!.items.length <= 2) decoFuera(x, y, z, z === 10 ? elegir([7001, 6999, 7000]) : elegir([13157, 13158, 13159, 13160, 1855]), 'roca')

// el motor y el plano, iguales: lo que el motor dejaría pisar y el plano no, con una roca encima
C.sellar({ 9: [13157, 13158], 10: [7001, 6999, 7000, 7002, 7003], 11: [13157, 13158, 13159] })
C.fin()

// ── Comprobaciones ───────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['llegada al pozo', P.llegadaPozo], ['llegada a la fragua', P.llegadaFragua],
  ['puerta del patio', [38, 27, 9]], ['puente de la isla', [15, 26, 10]], ['llegada a la escalera', [35, 26, 10]]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.skarn, [51, 16, 9], P.agujero, P.llegadaPozo, P.P3, P.P4, P.rompehielo, [35, 26, 10], P.escaleraArriba,
  P.llegadaFragua, P.P5, P.P6, P.gorruk, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Skarn: P.skarn, Rompehielo: P.rompehielo, Gorruk: P.gorruk },
  PUERTAS: [6256], cerradas: [P.puertaAlmacen],
  noAlcanzar: ['agujero', 'escaleraArriba', 'escaleraAbajo', 'hoguera1', 'hoguera2', 'hoguera3', 'esclavo', 'puertaAlmacen', 'cofreOpcional', 'barrilEscarcha', 'trono'],
  cerradoNoLlega: [P.skarn, P.llegadaPozo, P.gorruk, P.Op],
  secciones: [[P.llegadaPozo, [P.rompehielo, P.escaleraArriba, P.llegadaFragua]], [P.llegadaFragua, [P.gorruk, P.salida]], [[44, 28, 9], [P.P3, P.llegadaPozo]]],
  limites: { trans: [1000, 3000], pasos: [250, 450] },
})
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}; barreras de los puentes: puente ${BARRERAS.puente.length}, escalera ${BARRERAS.escalera.length}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (process.env.VER) for (const c of process.env.VER.split(';')) { const [x, y, z] = c.split(',').map(Number); console.log('VER', c, JSON.stringify(T(x, y, z)?.items.map(i => [i.id, Object.keys(flags(i.id)).filter(k => ['bank', 'unpass', 'clip', 'bottom', 'top'].includes(k))]))) }
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: LADO, pisos: [9, 11], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  isla: { x: ISLA.c[0], y: ISLA.c[1], r: ISLA.r - 1 },
  carriles: CARRILES.map(([a, b]) => ({ x0: a, x1: b, y0: 21, y1: 31, z: 9 })),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'GorrukPlano', generador: 'tools/map-editor/scripts/construir_gorruk_v2.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
