// EL SANTUARIO DE LOS JURAMENTOS: plantilla de instancia de la región 6 (vault OT-MMO/mapas/region-6/plano.md §7,
// dungeons/reglas-dungeons.md, instancias.md). Reproducible: parte de un mapa vacío (lib_plantilla.mts). Modelo:
// construir_fundicion.mts (misma rejilla de salas: lo que cambia es el bioma, los objetos de cada jefe y los packs).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_santuario.mts [--seco] [--salida RUTA.otbm]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/santuario.otbm     plantilla desde (0,0), ≤ 56 × 56, pisos z7-z9 (va a server/world/instancias
//                                             AL PUBLICAR; no se escribe en server/ desde aquí)
//   server/scripts/santuario/plano.lua         puntos relativos (SantuarioPlano) para santuario/santuario.lua (generado)
//   tools/map-editor/data/instancias/santuario.json   plano por casilla
// Solo suelo, muros y deco fija (D40): monstruos, barreras, pilares de juramento (su acción), pedestales, el hilo, el
// cofre y el portal los pone Lua.
//
// Recorrido (3 secciones, D2; 3 pisos, D22). El plano pedía la sección 3 en los pisos 9-10 y un foso en el 10: aquí la
// Cámara del Corazón va en el 9 (como la Fundición) y no hay foso (nadie empuja a un pozo en esta versión).
//   z7  El Atrio de las Cortezas: llegada (hoguera 1, el juramento tallado con la línea falsa) → arcos de raíz (P1) →
//       jardín podado (P2) → puerta de madera → J1 Cardo en el Jardín Podado 15 × 11 (fuente de savia al norte, cuatro
//       piedras pequeñas en las esquinas) → Claro del pesador de hilos (hoguera 2, el hilo que brilla → Cámara del Cincel,
//       opcional) → trampilla
//   z8  La Sala de los Hilos: galería de los telares (P3) → pasarela de 3 sobre el canal de savia → sala de los husos (P4)
//       → reja → J2 Mirra en la Sala del Telar 15 × 11 (seis husos, el telar al fondo, pedestales de las tres palabras) →
//       Capilla del Hilo (hoguera 3) → agujero sin vuelta (D23)
//   z9  El Corazón de la Raíz: nave de las tallas 5 × 35 (P5) → rellano de los pilares (P6) → J3 Guardián de Corteza en la
//       Cámara del Corazón 15 × 11 (cuatro pilares de juramento en las esquinas, el círculo del centro)
import path from 'node:path'
import { plantilla, RAIZ, flags, reg, pt, mapa, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'maps/staging/instancias/santuario.otbm'))
if (SALIDA.includes(`${path.sep}server${path.sep}`)) throw new Error('la plantilla no se escribe en server/: se copia al publicar')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/santuario/plano.lua')
const SALIDA_JSON = path.join(RAIZ, 'tools/map-editor/data/instancias/santuario.json')

const C = await plantilla({ nombre: 'Santuario de los Juramentos', lado: 56, semilla: 20261028, descripcion: '[INSTANCIA] El Santuario de los Juramentos (tools/map-editor/scripts/construir_santuario.mts)' })
const { T, elegir, azar } = C

// ── Plano (la rejilla de salas de la Fundición) ─────────────────────────────────────────────────────────────────
const ENTRADA: R = [24, 45, 34, 53], ARCOS: R = [18, 25, 38, 38], JARDIN_P: R = [2, 23, 12, 37], JARDIN: R = [2, 8, 16, 18]
const PESADOR: R = [18, 9, 26, 16], CINCEL: R = [28, 2, 40, 16]
const TELARES: R = [12, 4, 32, 18], PASARELA: R = [33, 10, 44, 12], HUSOS_S: R = [45, 2, 53, 29], TELAR: R = [40, 32, 54, 42], CAPILLA: R = [28, 32, 38, 42]
const NAVE: R = [33, 8, 37, 42], RELLANO: R = [18, 2, 40, 7], CAMARA: R = [2, 2, 16, 12]
const SALAS: [number, string, R, string][] = [
  [7, 'llegada', ENTRADA, 'mossy floor'], [7, 'paso de los arcos', [28, 39, 30, 44], 'light wooden floor'], [7, 'arcos de raíz', ARCOS, 'grass (jungle)'],
  [7, 'paso del jardín', [13, 29, 17, 31], 'light wooden floor'], [7, 'jardín podado', JARDIN_P, 'grass (lush)'], [7, 'puerta de madera', [6, 19, 8, 22], 'light wooden floor'],
  [7, 'el jardín de Cardo', JARDIN, 'grass (lush)'], [7, 'paso del claro', [17, 12, 17, 14], 'light wooden floor'], [7, 'claro del pesador de hilos', PESADOR, 'mossy floor'],
  [7, 'puerta del cincel', [27, 12, 27, 12], 'light wooden floor'], [7, 'cámara del cincel', CINCEL, 'light wooden floor'],
  [8, 'galería de los telares', TELARES, 'light wooden floor'], [8, 'pasarela del canal', PASARELA, 'wooden floor'], [8, 'sala de los husos', HUSOS_S, 'light wooden floor'],
  [8, 'reja', [48, 30, 50, 31], 'wooden floor'], [8, 'sala del telar', TELAR, 'light wooden floor'], [8, 'puerta de la capilla', [39, 35, 39, 37], 'wooden floor'], [8, 'capilla del hilo', CAPILLA, 'mossy floor'],
  [9, 'nave de las tallas', NAVE, 'light wooden floor'], [9, 'rellano de los pilares', RELLANO, 'mossy floor'], [9, 'paso de la cámara', [17, 4, 17, 6], 'wooden floor'],
  [9, 'cámara del corazón', CAMARA, 'mossy floor'],
]
const P = {
  entrada: [29, 51, 7] as Pt, P1: [28, 31, 7] as Pt, P2: [6, 30, 7] as Pt, cardo: [9, 13, 7] as Pt, hoguera1: [26, 48, 7] as Pt, hoguera2: [24, 11, 7] as Pt,
  hilo: [25, 15, 7] as Pt, puertaCincel: [27, 12, 7] as Pt, Op: [34, 9, 7] as Pt, cofre: [39, 4, 7] as Pt, herramientas: [39, 14, 7] as Pt,
  bajada7: [20, 15, 7] as Pt, llegada8: [20, 14, 8] as Pt, P3: [29, 8, 8] as Pt, P4: [49, 16, 8] as Pt, mirra: [50, 36, 8] as Pt,
  hoguera3: [30, 34, 8] as Pt, agujero8: [35, 40, 8] as Pt, llegada9: [35, 40, 9] as Pt, P5: [35, 26, 9] as Pt, P6: [24, 4, 9] as Pt,
  guardian: [9, 7, 9] as Pt, salida: [9, 10, 9] as Pt,
}
// J1 · Cardo: la fuente de savia al norte (sobre el muro) y las cuatro piedras pequeñas de las esquinas
const PIEDRAS_J1: Pt[] = [[3, 9, 7], [15, 9, 7], [3, 17, 7], [15, 17, 7]]
// J2 · Mirra: seis husos en círculo (no se pisan), el telar al fondo (sobre el muro este) y los pedestales (Lua los marca)
const HUSOS: Pt[] = [[44, 34, 8], [50, 34, 8], [42, 37, 8], [52, 39, 8], [44, 40, 8], [50, 40, 8]]
const PEDESTALES: Pt[] = [[42, 33, 8], [53, 33, 8], [47, 41, 8], [47, 34, 8]]
// J3 · Guardián: los cuatro pilares de juramento en las esquinas de la cámara (Lua les pone la acción) y el círculo
const PILARES: Pt[] = [[3, 3, 9], [15, 3, 9], [3, 11, 9], [15, 11, 9]]
const BARRERAS: Record<string, Pt[]> = {
  puerta: [[6, 20, 7], [7, 20, 7], [8, 20, 7]], pesador: [[17, 12, 7], [17, 13, 7], [17, 14, 7]],
  reja: [[48, 31, 8], [49, 31, 8], [50, 31, 8]], capilla: [[39, 35, 8], [39, 36, 8], [39, 37, 8]],
  camara: [[17, 4, 9], [17, 5, 9], [17, 6, 9]],
}
const ARENAS: Record<string, [R, number]> = { cardo: [JARDIN, 7], mirra: [TELAR, 8], guardian: [CAMARA, 9] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Retono Arraigado del Santuario', [27, 30, 7]], ['Retono Arraigado del Santuario', [29, 30, 7]], ['Zarcillo Errante del Santuario', [28, 33, 7]]],
  P2: [['Zarcillo Errante del Santuario', [5, 29, 7]], ['Oso de Musgo del Santuario', [7, 29, 7]], ['Retono Arraigado del Santuario', [6, 32, 7]]],
  Op: [['Olvidado del Santuario', [33, 8, 7]], ['Olvidado del Santuario', [35, 8, 7]], ['Olvidado del Santuario', [34, 11, 7]]],
  P3: [['Driada Marchita del Santuario', [28, 7, 8]], ['Driada Marchita del Santuario', [30, 7, 8]], ['Olvidado del Santuario', [29, 10, 8]]],
  P4: [['Lobo de Corteza del Santuario', [48, 15, 8]], ['Lobo de Corteza del Santuario', [50, 15, 8]], ['Driada Marchita del Santuario', [49, 18, 8]]],
  P5: [['Ent de Raiz del Santuario', [34, 25, 9]], ['Eco de Juramento del Santuario', [36, 25, 9]], ['Eco de Juramento del Santuario', [35, 28, 9]]],
  P6: [['Ent de Raiz del Santuario', [23, 3, 9]], ['Olvidado del Santuario', [25, 3, 9]], ['Eco de Juramento del Santuario', [24, 6, 9]]],
}
const ADDS = { cardo: [[15, 10, 7], [15, 16, 7]] as Pt[], mirra: [[41, 40, 8], [53, 41, 8]] as Pt[], guardian: [[5, 6, 9], [13, 6, 9], [9, 11, 9]] as Pt[] }

// ── Construcción ────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
// el canal de savia (no se pisa) a los dos lados de la pasarela; los canales del borde de la Sala del Telar
C.agua(8, [33, 6, 44, 9], 'clear water'); C.agua(8, [33, 13, 44, 16], 'clear water')
C.agua(8, [TELAR[0], TELAR[3] + 1, TELAR[2], TELAR[3] + 1], 'clear water')
// muros: toda casilla vacía pegada a la plantilla (8 vecinos)
const BROCHA_MURO: Record<number, string> = { 7: 'wooden wall', 8: 'wooden wall', 9: 'wooden wall' }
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
C.cerrarSuelos({ 7: 'light wooden floor', 8: 'light wooden floor', 9: 'light wooden floor' })
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
// cambios de piso: trampilla (485) del claro a la Sala de los Hilos (1954 sube de vuelta), agujero (385) de la capilla a la nave
C.sueloUnico(...P.bajada7, 485); C.poner(P.bajada7[0], P.bajada7[1], 8, 1954)
C.sueloUnico(...P.agujero8, 385)
// puerta de la Cámara del Cincel (cerrada; la abre el hilo que brilla)
C.poner(...P.puertaCincel, 1628); C.pisable.delete(`${P.puertaCincel.join(',')}`)

// ── Decoración ──────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar((P as any)[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada8, P.llegada9, P.bajada7, P.agujero8, P.hilo, P.puertaCincel, P.cofre, P.herramientas, P.salida, ...PEDESTALES]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of (ADDS as any)[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3]) C.reservar(p, 0)
C.reservar(P.cardo, 2); C.reservar(P.mirra, 3); C.reservar(P.guardian, 3)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
// hogueras: la de la llegada arde; las otras dos, apagadas
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// z7: el juramento tallado con la línea falsa (set-piece de la llegada); arcos de raíz y arbustos podados
C.deco(31, 47, 7, 2152, 'set-piece'); C.deco(32, 48, 7, 21425, 'set-piece'); C.deco(30, 48, 7, 38333, 'set-piece')
C.HITOS.push(['entrada', [31, 47, 7], 'el juramento tallado: «y no volverá»'])
C.deco(33, 52, 7, 3901); C.deco(25, 52, 7, 3901)
C.salpicar(7, ARCOS, 0.05, [38331, 38333, 38335, 2152, 3901], 'arcos', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3)
C.salpicar(7, JARDIN_P, 0.06, [3681, 3901, 3752, 38331], 'jardin', (x, y) => Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3)
// el Jardín de Cardo: la fuente de savia (sobre el muro norte) y las cuatro piedras pequeñas (no se pisan)
C.decoFuera(9, JARDIN[1] - 1, 7, 2006)
for (const p of PIEDRAS_J1) { C.reservado.delete(p.join(',')); C.poner(...p, 2256); C.pisable.delete(p.join(',')); C.suma('piedras pequeñas') }
C.HITOS.push(['pesador', [22, 10, 7], 'la balanza del pesador de hilos']); C.deco(22, 10, 7, 5543)
C.salpicar(7, PESADOR, 0.06, [3901, 38333, 21425], 'pesador', (x, y) => Math.abs(x - P.bajada7[0]) + Math.abs(y - P.bajada7[1]) > 2 && Math.abs(x - P.hilo[0]) + Math.abs(y - P.hilo[1]) > 1)
C.salpicar(7, CINCEL, 0.08, [2152, 21425, 3115, 2742], 'cincel', (x, y) => Math.abs(x - P.Op[0]) + Math.abs(y - P.Op[1]) > 3)
// z8: los telares (hito de la llegada), husos y canastos; el telar grande de Mirra
C.HITOS.push(['hilos', [18, 8, 8], 'los telares de savia'])
for (const x of [14, 16, 18, 24, 26]) for (const y of [5, 17]) C.deco(x, y, 8, elegir([2525, 3687, 3686]), 'telares')
C.deco(18, 8, 8, 2006, 'set-piece')
C.salpicar(8, TELARES, 0.04, [3901, 38331, 2152], 'telares')
C.salpicar(8, HUSOS_S, 0.05, [2525, 3687, 38333], 'husos', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3)
for (const p of HUSOS) { C.reservado.delete(p.join(',')); C.poner(...p, 2152); C.pisable.delete(p.join(',')); C.suma('husos') }
C.decoFuera(TELAR[2] + 1, 37, 8, 2525)
C.salpicar(8, CAPILLA, 0.06, [3901, 38333, 2140], 'capilla', (x, y) => Math.abs(x - P.agujero8[0]) + Math.abs(y - P.agujero8[1]) > 2)
// z9: tallas y raíces en la nave (recodos cada ≤ 20 casillas, D18); el círculo del Corazón; los pilares de juramento
C.HITOS.push(['corazon', [35, 36, 9], 'tallas de juramentos en la nave'])
for (let y = NAVE[1] + 4; y <= NAVE[3] - 3; y += 9) C.deco(elegir([33, 37]), y, 9, elegir([2152, 38331, 38333]), 'tallas')
C.deco(36, 36, 9, 2152, 'tallas')
C.salpicar(9, NAVE, 0.04, [38335, 19375, 2140], 'nave')
C.salpicar(9, RELLANO, 0.05, [38331, 2152, 2140], 'rellano', (x, y) => Math.abs(x - P.P6[0]) + Math.abs(y - P.P6[1]) > 2)
for (const p of PILARES) { C.reservado.delete(p.join(',')); C.poner(...p, 2255); C.pisable.delete(p.join(',')); C.suma('pilares de juramento') }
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
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['pesador', [22, 13, 7]], ['hilos', P.llegada8], ['corazon', P.llegada9]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.cardo, [22, 13, 7], P.bajada7, P.llegada8, P.P3, P.P4, P.mirra, [33, 37, 8], P.agujero8, P.llegada9, P.P5, P.P6, P.guardian, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS, LLEGADAS, RUTA,
  JEFES: { Cardo: P.cardo, Mirra: P.mirra, Guardian: P.guardian },
  PUERTAS: [1628], cerradas: [P.puertaCincel],
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'hilo', 'puertaCincel', 'cofre', 'herramientas', 'bajada7', 'agujero8'],
  cerradoNoLlega: [P.cardo, P.llegada8, P.mirra, P.llegada9, P.guardian, P.Op],
  secciones: [[P.llegada8, [P.mirra, P.llegada9]], [P.llegada9, [P.guardian, P.salida]]],
  limites: { trans: [1600, 3400], pasos: [200, 520] },
})
// D tiempos: el pedestal más lejano ≤ 7 (Mirra: 1 s + 7 × 0,4 = 3,8 s < 10 s); el pilar más lejano ≤ 8 (Guardián: 4,2 s ≤ 5 s)
let peorPedestal = 0, peorPilar = 0
for (let y = TELAR[1]; y <= TELAR[3]; y++) for (let x = TELAR[0]; x <= TELAR[2]; x++) if (r.transitable(x, y, 8, true)) peorPedestal = Math.max(peorPedestal, Math.min(...PEDESTALES.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
for (let y = CAMARA[1]; y <= CAMARA[3]; y++) for (let x = CAMARA[0]; x <= CAMARA[2]; x++) if (r.transitable(x, y, 9, true)) peorPilar = Math.max(peorPilar, Math.min(...PILARES.map(q => Math.max(Math.abs(q[0] - x), Math.abs(q[1] - y)))))
r.informe.push(`Mirra: pedestal más lejano ${peorPedestal} · Guardián: pilar más lejano ${peorPilar}`)
if (peorPedestal > 7) r.fallos.push(`Mirra: un pedestal queda a ${peorPedestal} (> 7)`)
if (peorPilar > 8) r.fallos.push(`Guardián: un pilar queda a ${peorPilar} (> 8)`)
for (const p of PEDESTALES) if (!r.transitable(...p, true)) r.fallos.push(`(${p}) debería pisarse (pedestal)`)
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
  piedras_j1: PIEDRAS_J1.map(pt), husos: HUSOS.map(pt), pedestales: PEDESTALES.map(pt), pilares: PILARES.map(pt),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'SantuarioPlano', generador: 'tools/map-editor/scripts/construir_santuario.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
