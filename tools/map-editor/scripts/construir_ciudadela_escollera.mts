// CIUDADELA DEL FARO MUERTO · Ala 1 «La Escollera» (raid de 20, índice 130). Diseño: vault OT-MMO/raids/ciudadela.md.
// Cada ala es su propia plantilla de 64 × 64 (Instancias.registrar no admite más) y se pasa a la siguiente por un portal.
// Modelo: construir_raid_farero.mts. Reproducible: mapa vacío + semilla fija (lib_plantilla.mts).
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_ciudadela_escollera.mts [--seco]
//
// Escribe (salvo --seco): server/world/instancias/ciudadela_escollera.otbm, server/scripts/raid/ciudadela_escollera_plano.lua
// (CiudadelaEscolleraPlano, generado) y tools/map-editor/data/instancias/ciudadela_escollera.json.
// Solo suelo, muros y deco fija: monstruos, barreras, cañones, barriles, plataformas, postes y el portal los pone Lua.
// Se sube por rampas (como la Ciudadela entera: del mar a la linterna):
//   z7  muelles: llegada (portal desde el Umbral, hoguera 1) → P1 y P2 en el muelle → J1 Contramaestre Hollín en la
//       Cubierta (40 × 28; cuatro cañones en las esquinas, barriles los pone Lua) → relevo (hoguera 2) → rampa
//   z6  rompeolas: llegada → P3 en el espigón → J2 La Marea Gris (36 × 28; tres plataformas) → relevo (hoguera 3) → rampa
//   z5  la punta: llegada → P4 → J3 El Ancla Rota (37 × 25; cuatro postes) → salida con el portal al Claustro (hoguera 4)
import path from 'node:path'
import { plantilla, RAIZ, pt, mapa, reg, gb, flags, type R, type Pt } from './lib_plantilla.mts'

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const SECO = process.argv.includes('--seco')
const SALIDA = path.resolve(arg('--salida') ?? path.join(RAIZ, 'server/world/instancias/ciudadela_escollera.otbm'))
const SALIDA_LUA = path.resolve(arg('--salida-lua') ?? path.join(RAIZ, 'server/scripts/raid/ciudadela_escollera_plano.lua'))
const SALIDA_JSON = path.resolve(arg('--salida-json') ?? path.join(RAIZ, 'tools/map-editor/data/instancias/ciudadela_escollera.json'))

const LADO = 64
const C = await plantilla({ nombre: 'Ciudadela: La Escollera', lado: LADO, semilla: 20261103, descripcion: '[INSTANCIA] Ciudadela del Faro Muerto, ala 1 La Escollera (tools/map-editor/scripts/construir_ciudadela_escollera.mts)' })
const { T } = C

// ── Plano ─────────────────────────────────────────────────────────────────────────────────────────────────────────
// z7
const LLEGADA7: R = [24, 52, 39, 61], PASO7A: R = [29, 45, 34, 51], MUELLE: R = [6, 34, 57, 44], PASO7B: R = [29, 29, 34, 33]
const CUBIERTA: R = [12, 1, 51, 28], PASO7C: R = [52, 9, 52, 13], RELEVO7: R = [53, 3, 62, 17]
// z6
const LLEGADA6: R = [53, 1, 62, 9], PASO6A: R = [55, 10, 60, 14], ESPIGON: R = [40, 15, 62, 25], PASO6B: R = [38, 18, 39, 22]
const MAREA: R = [2, 2, 37, 29], PASO6C: R = [17, 30, 22, 33], RELEVO6: R = [10, 34, 30, 42]
// z5
const LLEGADA5: R = [12, 34, 30, 44], PUNTA: R = [6, 45, 40, 54], ANCLA: R = [12, 1, 48, 25]
const PASO5B: R = [49, 10, 52, 14], SALIDA5: R = [53, 5, 62, 19]
// PUNTA: P4 entre la llegada y el Ancla, al sur (se cruza antes de subir al Ancla por PASO5C)
const PASO5C: R = [41, 47, 45, 51], PASO5D: R = [46, 26, 50, 51]

const SALAS: [number, string, R, string][] = [
  [7, 'llegada a la Escollera', LLEGADA7, 'dark stone floor'], [7, 'paso al muelle', PASO7A, 'gray stone tiles'],
  [7, 'muelle del Cónclave', MUELLE, 'grimy wooden plank horizontal'], [7, 'pasarela a la cubierta', PASO7B, 'grimy wooden plank vertical'],
  [7, 'cubierta del Contramaestre', CUBIERTA, 'dark wooden floor'], [7, 'puerta del relevo', PASO7C, 'gray stone tiles'],
  [7, 'relevo del muelle', RELEVO7, 'dark stone floor'],
  [6, 'llegada al rompeolas', LLEGADA6, 'dark stone floor'], [6, 'bajada al espigón', PASO6A, 'gray stone tiles'],
  [6, 'espigón', ESPIGON, 'dark cobblestone'], [6, 'boca de la Marea', PASO6B, 'gray stone tiles'],
  [6, 'la Marea Gris', MAREA, 'basalt floor'], [6, 'salida de la Marea', PASO6C, 'gray stone tiles'], [6, 'relevo del rompeolas', RELEVO6, 'dark stone floor'],
  [5, 'llegada a la punta', LLEGADA5, 'dark stone floor'], [5, 'paso a la punta', PASO5C, 'gray stone tiles'], [5, 'la punta del rompeolas', PUNTA, 'dark cobblestone'],
  [5, 'subida al Ancla', PASO5D, 'gray stone tiles'],
  [5, 'el Ancla Rota', ANCLA, 'black marble floor'], [5, 'puerta de la salida', PASO5B, 'gray stone tiles'], [5, 'salida al Claustro', SALIDA5, 'dark stone floor'],
]

const P: Record<string, Pt> = {
  entrada: [31, 58, 7], hoguera1: [27, 55, 7], P1: [16, 39, 7], P2: [46, 39, 7],
  cubiertaEntrada: [31, 27, 7], contramaestre: [31, 10, 7], hoguera2: [60, 15, 7], rampa7: [58, 9, 7], llegada6: [58, 7, 6],
  P3: [51, 20, 6], mareaEntrada: [37, 20, 6], marea: [18, 14, 6], hoguera3: [12, 40, 6], rampa6: [20, 40, 6], llegada5: [20, 38, 5],
  P4: [23, 49, 5], anclaEntrada: [48, 23, 5], ancla: [30, 13, 5], hoguera4: [60, 17, 5], portal: [58, 11, 5], salida: [56, 14, 5],
}
const BARRERAS: Record<string, Pt[]> = {
  cubierta: [[29, 29, 7], [30, 29, 7], [31, 29, 7], [32, 29, 7], [33, 29, 7], [34, 29, 7]],        // P1 + P2 → J1
  relevo7: [[52, 9, 7], [52, 10, 7], [52, 11, 7], [52, 12, 7], [52, 13, 7]],                       // J1 → relevo
  marea: [[38, 18, 6], [38, 19, 6], [38, 20, 6], [38, 21, 6], [38, 22, 6]],                        // P3 → J2
  relevo6: [[17, 30, 6], [18, 30, 6], [19, 30, 6], [20, 30, 6], [21, 30, 6], [22, 30, 6]],         // J2 → relevo
  ancla: [[46, 26, 5], [47, 26, 5], [48, 26, 5], [49, 26, 5], [50, 26, 5]],                        // P4 → J3
  salida: [[49, 10, 5], [49, 11, 5], [49, 12, 5], [49, 13, 5], [49, 14, 5]],                       // J3 → portal
}
const ARENAS: Record<string, [R, number]> = { contramaestre: [CUBIERTA, 7], marea: [MAREA, 6], ancla: [ANCLA, 5] }
const PACKS: Record<string, [string, Pt][]> = {
  P1: [['Grumete del Hollin', [13, 37, 7]], ['Grumete del Hollin', [19, 37, 7]], ['Arponero del Hollin', [13, 41, 7]], ['Arponero del Hollin', [19, 41, 7]], ['Calafate del Conclave', [16, 42, 7]]],
  P2: [['Grumete del Hollin', [43, 37, 7]], ['Grumete del Hollin', [49, 37, 7]], ['Arponero del Hollin', [43, 41, 7]], ['Mastin de Brea', [49, 41, 7]], ['Calafate del Conclave', [46, 42, 7]]],
  P3: [['Centinela de Ceniza', [48, 18, 6]], ['Centinela de Ceniza', [54, 18, 6]], ['Arponero del Hollin', [48, 22, 6]], ['Mastin de Brea', [54, 22, 6]], ['Calafate del Conclave', [51, 23, 6]]],
  P4: [['Centinela de Ceniza', [20, 47, 5]], ['Centinela de Ceniza', [26, 47, 5]], ['Mastin de Brea', [20, 51, 5]], ['Mastin de Brea', [26, 51, 5]], ['Calafate del Conclave', [23, 52, 5]]],
}
// Mecánicas: sitios que Lua usa (los objetos los pone Lua)
const CANONES: Pt[] = [[14, 3, 7], [49, 3, 7], [14, 26, 7], [49, 26, 7]]
const BARRILES: Pt[] = [[24, 7, 7], [38, 7, 7], [24, 21, 7], [38, 21, 7], [31, 17, 7], [20, 14, 7], [43, 14, 7]]
const PLATAFORMAS: R[] = [[6, 6, 11, 10], [16, 20, 21, 24], [28, 6, 33, 10]]
const POSTES: Pt[] = [[14, 3, 5], [46, 3, 5], [14, 23, 5], [46, 23, 5]]
const ADDS: Record<string, Pt[]> = {
  elementales: [[3, 28, 6], [36, 28, 6], [3, 3, 6], [36, 3, 6], [19, 28, 6], [19, 3, 6]],
}

// ── Construcción ──────────────────────────────────────────────────────────────────────────────────────────────────
for (const [z, n, r, b] of SALAS) C.sala(z, n, r, b)
for (const z of [7, 6, 5]) {
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) if (t.z === z) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= C.LADO || y >= C.LADO || T(x, y, z)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(z, 'stone wall', x, y, x, y) }
}
const quiero = new Set(C.pisable)
C.cerrarSuelos({ 7: 'stone floor', 6: 'stone floor', 5: 'stone floor' })
for (const k of quiero) {
  const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (!t || !t.items.length) continue
  const resto = t.items.slice(1).filter((i: any) => !(reg.borderItemIds.has(i.id) && flags(i.id).unpass))
  if (resto.length !== t.items.length - 1) { t.items = [t.items[0], ...resto]; C.pisable.add(k); C.suma('orillas quitadas') }
}
const comidas = C.reconciliar()
// rampas de subida (1956: floorchange north) — se sube hacia la llegada del piso de arriba
for (const p of [P.rampa7, P.rampa6]) { C.poner(...p, 1956); C.suma('rampas') }

// ── Losas de las mecánicas ────────────────────────────────────────────────────────────────────────────────────────
const plataforma = reg.pickRandomItem(gb('ornamented stone floor 2')), poste = reg.pickRandomItem(gb('orange tiled floor'))
for (const r of PLATAFORMAS) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) {
  if (!C.pisable.has(`${x},${y},6`)) throw new Error(`plataforma ${x},${y}: no se pisa`); C.sueloUnico(x, y, 6, plataforma); C.suma('plataformas')
}
for (const p of POSTES) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
  const q: Pt = [p[0] + dx, p[1] + dy, 5]; if (C.pisable.has(q.join(','))) { C.sueloUnico(...q, poste); C.suma('losas de los postes') }
}

// ── Decoración ────────────────────────────────────────────────────────────────────────────────────────────────
for (const k of Object.keys(PACKS)) { C.reservar(P[k], 0); for (const [, p] of PACKS[k]) C.reservar(p, 0) }
for (const p of [P.entrada, P.llegada6, P.llegada5, P.rampa7, P.rampa6, P.salida, P.portal, P.cubiertaEntrada, P.mareaEntrada, P.anclaEntrada]) C.reservar(p, 1)
for (const k of Object.keys(BARRERAS)) for (const p of BARRERAS[k]) C.reservar(p, 1)
for (const k of Object.keys(ADDS)) for (const p of ADDS[k]) C.reservar(p, 0)
for (const p of [P.hoguera1, P.hoguera2, P.hoguera3, P.hoguera4]) C.reservar(p, 0)
for (const [r, z] of Object.values(ARENAS)) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.reservado.add(`${x},${y},${z}`)
for (const [p, id] of [[P.hoguera1, 30254], [P.hoguera2, 30252], [P.hoguera3, 30252], [P.hoguera4, 30252]] as [Pt, number][]) { C.poner(...p, id); C.pisable.delete(p.join(',')); C.suma('luces') }
// hitos de cada llegada (D31)
C.deco(36, 55, 7, 2525, 'set-piece'); C.HITOS.push(['entrada', [36, 55, 7], 'los barriles con la marca del Hollín: «aquí desembarcaba el Cónclave»'])
C.deco(61, 3, 6, 1992, 'set-piece'); C.HITOS.push(['llegada6', [61, 3, 6], 'el ataúd del primer ahogado del rompeolas'])
C.deco(24, 36, 5, 2049, 'set-piece'); C.HITOS.push(['llegada5', [24, 36, 5], 'el pedestal del ancla que ya no está'])
// salpicado: cuerdas, cajas y barriles en los muelles; ceniza en el rompeolas
C.salpicar(7, MUELLE, 0.05, [2525, 2526, 3134, 2140], 'muelle', (x, y) => Math.abs(x - P.P1[0]) + Math.abs(y - P.P1[1]) > 3 && Math.abs(x - P.P2[0]) + Math.abs(y - P.P2[1]) > 3 && Math.abs(x - 31) > 3)
C.salpicar(7, RELEVO7, 0.05, [2525, 2140], 'relevo', (x, y) => Math.abs(x - P.rampa7[0]) + Math.abs(y - P.rampa7[1]) > 1)
C.salpicar(6, ESPIGON, 0.05, [2140, 3134, 1856], 'espigon', (x, y) => Math.abs(x - P.P3[0]) + Math.abs(y - P.P3[1]) > 3 && y !== 20)
C.salpicar(6, RELEVO6, 0.05, [2140, 1856], 'relevo6', (x, y) => Math.abs(x - P.rampa6[0]) + Math.abs(y - P.rampa6[1]) > 1)
C.salpicar(5, PUNTA, 0.05, [2140, 3134], 'punta', (x, y) => Math.abs(x - P.P4[0]) + Math.abs(y - P.P4[1]) > 3 && y !== 49)
C.salpicar(5, SALIDA5, 0.04, [2140, 1856], 'salida', (x, y) => Math.abs(x - P.portal[0]) + Math.abs(y - P.portal[1]) > 2)
C.decoFuera(31, CUBIERTA[1] - 1, 7, 2049); C.decoFuera(18, MAREA[1] - 1, 6, 2049); C.decoFuera(30, ANCLA[1] - 1, 5, 2049)
const tea = (x: number, y: number, z: number, encendida: boolean, grupo?: string) => {
  for (const d of [0, 1, -1, 2, -2, 3, -3]) {
    for (const [a, b] of [[x, y + d], [x + d, y]]) {
      if (C.muro.has(`${a},${b},${z}`) && (C.pisable.has(`${a},${b + 1},${z}`) || C.pisable.has(`${a + 1},${b},${z}`)) && !T(a, b, z)!.items.some((i: any) => [2928, 2929, 2930, 2931].includes(i.id))) { C.antorcha(a, b, z, encendida, grupo); return }
    }
  }
  throw new Error(`sin muro para la antorcha cerca de (${x},${y},${z})`)
}
tea(25, 51, 7, true); tea(38, 51, 7, true); tea(55, 0, 6, true); tea(14, 33, 5, true)
for (const [x, y] of [[10, 33], [30, 33], [50, 33]]) tea(x, y, 7, false, 'muelle')
for (const [x, y] of [[20, 0], [42, 0], [11, 12], [52, 18]]) tea(x, y, 7, false, 'cubierta')
for (const [x, y] of [[45, 14], [60, 14]]) tea(x, y, 6, false, 'espigon')
for (const [x, y] of [[10, 1], [30, 1], [1, 15]]) tea(x, y, 6, false, 'marea')
for (const [x, y] of [[10, 44], [36, 44]]) tea(x, y, 5, false, 'punta')
for (const [x, y] of [[20, 0], [40, 0], [11, 13]]) tea(x, y, 5, false, 'ancla')
C.fin()

// ── Comprobaciones ────────────────────────────────────────────────────────────────────────────────────────────
const LLEGADAS: [string, Pt][] = [['entrada', P.entrada], ['llegada6', P.llegada6], ['llegada5', P.llegada5]]
const RUTA: Pt[] = [P.entrada, P.P1, P.P2, P.cubiertaEntrada, P.contramaestre, [56, 11, 7], P.rampa7, P.llegada6, P.P3, P.mareaEntrada, P.marea,
  [20, 35, 6], P.rampa6, P.llegada5, P.P4, P.anclaEntrada, P.ancla, P.salida]
const r = C.comprobar({
  P, PACKS, ADDS, BARRERAS, ARENAS: {}, LLEGADAS, RUTA,
  JEFES: { Contramaestre: P.contramaestre, Marea: P.marea, Ancla: P.ancla },
  noAlcanzar: ['hoguera1', 'hoguera2', 'hoguera3', 'hoguera4', 'rampa7', 'rampa6'],
  cerradoNoLlega: [P.contramaestre, P.llegada6, P.marea, P.llegada5, P.ancla, P.salida],
  secciones: [[P.llegada6, [P.marea, P.llegada5]], [P.llegada5, [P.ancla, P.salida]]],
  limites: { trans: [3000, 8000], pasos: [200, 800] },
})
// Arenas de raid de 20 (plan §4: 35 × 27, ~945 casillas; se pide ≥ 800 útiles), entrada a ≥ 8 del jefe
for (const [n, [rr, z]] of Object.entries(ARENAS)) {
  let util = 0; for (let y = rr[1]; y <= rr[3]; y++) for (let x = rr[0]; x <= rr[2]; x++) if (r.transitable(x, y, z, true)) util++
  r.informe.push(`arena de raid ${n}: ${rr[2] - rr[0] + 1} × ${rr[3] - rr[1] + 1}, ${util} casillas útiles`)
  if (util < 800) r.fallos.push(`arena ${n}: solo ${util} casillas útiles (< 800 para 20)`)
}
for (const [n, e, j] of [['contramaestre', P.cubiertaEntrada, P.contramaestre], ['marea', P.mareaEntrada, P.marea], ['ancla', P.anclaEntrada, P.ancla]] as [string, Pt, Pt][]) {
  const d = Math.max(Math.abs(e[0] - j[0]), Math.abs(e[1] - j[1])); r.informe.push(`entrada → jefe ${n}: ${d}`); if (d < 8) r.fallos.push(`entrada de ${n} a ${d} del jefe (< 8)`)
}
for (const p of [...CANONES, ...BARRILES, ...POSTES]) if (!r.transitable(p[0], p[1], p[2], true)) r.fallos.push(`sitio de mecánica ${p}: no se pisa`)
r.informe.push(`bordes que se comieron casillas pisables: ${comidas}`)
console.log(r.informe.join('\n'))
console.log('cifras', JSON.stringify(C.cifras))
if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.slice(0, 60).join('\n')); process.exit(1) }
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const plano = {
  lado: C.LADO, pisos: [5, 7], llegada: pt(P.entrada),
  P: mapa(P, pt), barreras: mapa(BARRERAS, (l: Pt[]) => l.map(pt)), adds: mapa(ADDS, (l: Pt[]) => l.map(pt)), luces: mapa(C.LUCES, (l: Pt[]) => l.map(pt)),
  packs: mapa(PACKS, (l: [string, Pt][]) => l.map(([m, p]) => ({ m, x: p[0], y: p[1], z: p[2] }))),
  arenas: mapa(ARENAS, ([rr, z]: [R, number]) => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z })),
  canones: CANONES.map(pt), barriles: BARRILES.map(pt), postes: POSTES.map(pt),
  plataformas: PLATAFORMAS.map(rr => ({ x0: rr[0], y0: rr[1], x1: rr[2], y1: rr[3], z: 6 })),
}
const bytes = await C.escribir({ salida: SALIDA, salidaLua: SALIDA_LUA, salidaJson: SALIDA_JSON, global: 'CiudadelaEscolleraPlano', generador: 'tools/map-editor/scripts/construir_ciudadela_escollera.mts', plano, transitable: r.transitable, informe: r.informe })
console.log(`${SALIDA}: ${bytes} bytes, ${C.map.tiles.size} casillas; ${SALIDA_LUA}; ${SALIDA_JSON}`)
