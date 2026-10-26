// ARENAS PvP (vault OT-MMO/pvp/plan-pvp.md §5 paso 2, arenas.md): dos plantillas de instancia pequeñas y propias para las
// arenas 2v2 / 3v3 / 4v4 de nivel 100. Reproducible: parte de un mapa vacío (lib_plantilla.mts), semilla fija.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/construir_arenas.mts [--seco]
//
// Escribe (salvo --seco):
//   maps/staging/instancias/arena_patio.otbm, arena_cantera.otbm   plantillas desde (0,0), 36 × 36, solo z7 (van a
//                                                                  server/world/instancias AL PUBLICAR, no desde aquí)
//   server/scripts/pvp/plano_arenas.lua                            puntos relativos (ArenasPlano) para pvp/arena.lua
//   tools/map-editor/data/instancias/arena_*.json                  plano por casilla
// Todas las casillas llevan la marca de ZONA PvP del OTBM (OTBM_TILEFLAG_PVPZONE = 16): Canary no pone calaveras ni
// quita experiencia u objetos a quien muere ahí (player.cpp: onKilledPlayer / dropCorpse); eso neutraliza los skulls.
// Cada arena: dos salas de salida (una por equipo) con una puerta de 4 casillas que Lua cierra con barricadas durante los
// 30 s de preparación; en el centro, columnas que cortan la línea de visión (lo que hace interesante una arena pequeña).
//
//   Patio del Faro       losas grises y anillo de mármol alrededor de la base del faro (2 × 2 en el centro); 4 columnas;
//                        salas al oeste y al este
//   Cantera de Basalto   basalto y tierra roja; dos charcas de lava (se ve por encima, no se pisa) y 4 peñascos de roca;
//                        salas al norte y al sur
import path from 'node:path'
import { plantilla, RAIZ, pt, type R, type Pt } from './lib_plantilla.mts'

const SECO = process.argv.includes('--seco')
const SALIDA_LUA = path.join(RAIZ, 'server/scripts/pvp/plano_arenas.lua')
const PVPZONE = 16
const LADO = 36

type Arena = {
  id: string; nombre: string; semilla: number
  suelo: string; anillo: string; muro: string
  salaA: R; salaB: R; puertaA: Pt[]; puertaB: Pt[]; campo: R
  columnas: [number, number][]           // esquina NO de cada bloque 2 × 2 de muro
  lava?: R[]
  salidaA: Pt[]; salidaB: Pt[]           // casillas de salida de cada equipo (4 por sala)
  centro: Pt                             // casilla libre cerca del centro (comprobación y efectos)
}

const ARENAS: Arena[] = [
  {
    id: 'arena_patio', nombre: 'Patio del Faro', semilla: 20261027, suelo: 'gray stone tiles', anillo: 'white marble floor', muro: 'stone wall',
    salaA: [1, 14, 4, 21], salaB: [31, 14, 34, 21], puertaA: [[5, 16, 7], [5, 17, 7], [5, 18, 7], [5, 19, 7]],
    puertaB: [[30, 16, 7], [30, 17, 7], [30, 18, 7], [30, 19, 7]], campo: [6, 6, 29, 29],
    columnas: [[11, 11], [23, 11], [11, 23], [23, 23], [17, 17]],
    salidaA: [[2, 16, 7], [3, 17, 7], [2, 19, 7], [3, 20, 7]], salidaB: [[33, 16, 7], [32, 17, 7], [33, 19, 7], [32, 20, 7]], centro: [18, 14, 7],
  },
  {
    id: 'arena_cantera', nombre: 'Cantera de Basalto', semilla: 20261028, suelo: 'basalt floor', anillo: 'rocky red floor', muro: 'rocky wall',
    salaA: [14, 1, 21, 4], salaB: [14, 31, 21, 34], puertaA: [[16, 5, 7], [17, 5, 7], [18, 5, 7], [19, 5, 7]],
    puertaB: [[16, 30, 7], [17, 30, 7], [18, 30, 7], [19, 30, 7]], campo: [6, 6, 29, 29],
    columnas: [[10, 12], [24, 12], [10, 22], [24, 22]], lava: [[15, 15, 20, 16], [15, 19, 20, 20]],
    salidaA: [[16, 2, 7], [17, 3, 7], [19, 2, 7], [18, 3, 7]], salidaB: [[16, 33, 7], [17, 32, 7], [19, 33, 7], [18, 32, 7]], centro: [18, 18, 7],
  },
]

const plano: Record<string, any> = {}
let hayFallos = false
for (const A of ARENAS) {
  const C = await plantilla({ nombre: A.nombre, lado: LADO, semilla: A.semilla, descripcion: `[INSTANCIA] ${A.nombre} (arena PvP, tools/map-editor/scripts/construir_arenas.mts)` })
  const { T } = C
  const cx = (A.campo[0] + A.campo[2]) / 2, cy = (A.campo[1] + A.campo[3]) / 2
  // suelo: campo con un anillo de otra losa a media distancia del centro; salas y puertas
  C.sala(7, 'campo', A.campo, (x, y) => { const d = Math.hypot(x - cx, y - cy); return d > 5.5 && d < 7.5 ? A.anillo : A.suelo })
  C.sala(7, 'sala de salida A', A.salaA, 'dark tiled stone floor')
  C.sala(7, 'sala de salida B', A.salaB, 'dark tiled stone floor')
  for (const p of [...A.puertaA, ...A.puertaB]) C.suelo(p[0], p[1], 7, A.suelo)
  for (const r of A.lava ?? []) for (let y = r[1]; y <= r[3]; y++) for (let x = r[0]; x <= r[2]; x++) C.suelo(x, y, 7, 'lava', false)
  // columnas 2 × 2 (muro: cortan la visión) y muro alrededor de todo lo pisable
  for (const [x, y] of A.columnas) C.linea(7, A.muro, x, y, x + 1, y + 1)
  const nuevas = new Set<string>()
  for (const t of [...C.map.tiles.values()]) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
    const x = t.x + dx, y = t.y + dy
    if (x < 0 || y < 0 || x >= LADO || y >= LADO || T(x, y, 7)) continue
    nuevas.add(`${x},${y}`)
  }
  for (const k of nuevas) { const [x, y] = k.split(',').map(Number); C.linea(7, A.muro, x, y, x, y) }
  C.cerrarSuelos({ 7: A.suelo })
  C.reconciliar()
  // la lava del pincel mezcla piezas que se pisan: todas a la que no se pisa (como la Cámara)
  for (const [k, b] of C.brocha) if (b === 'lava') { const [x, y, z] = k.split(',').map(Number); const t = T(x, y, z); if (t && t.items.length) { t.items[0] = { id: 728 }; C.pisable.delete(k) } }
  // reservas: salidas, puertas y una casilla alrededor; el campo queda limpio salvo un poco de grava suelta
  for (const p of [...A.salidaA, ...A.salidaB]) C.reservar(p, 0)
  for (const p of [...A.puertaA, ...A.puertaB]) C.reservar(p, 1)
  // braseros encendidos en las esquinas del campo (no se pisan) y antorchas en las salas
  for (const [x, y] of [[A.campo[0], A.campo[1]], [A.campo[2], A.campo[1]], [A.campo[0], A.campo[3]], [A.campo[2], A.campo[3]]]) C.deco(x, y, 7, 2110, 'braseros')
  // antorchas encendidas en el muro norte y oeste del campo (cuelgan hacia dentro)
  for (const x of [A.campo[0] + 3, A.campo[0] + 9, A.campo[2] - 9, A.campo[2] - 3]) if (C.muro.has(`${x},${A.campo[1] - 1},7`)) C.antorcha(x, A.campo[1] - 1, 7, true)
  for (const y of [A.campo[1] + 4, A.campo[3] - 4]) if (C.muro.has(`${A.campo[0] - 1},${y},7`)) C.antorcha(A.campo[0] - 1, y, 7, true)
  C.salpicar(7, A.campo, 0.025, [2140, 1855, 1857], 'grava', (x, y) => Math.abs(x - cx) + Math.abs(y - cy) > 3)
  C.fin()
  for (const t of C.map.tiles.values()) t.flags |= PVPZONE

  const P: Record<string, Pt> = { entrada: A.salidaA[0], salidaB: A.salidaB[0], centro: A.centro }
  const r = C.comprobar({
    P, PACKS: {}, ADDS: {}, BARRERAS: { puertaA: A.puertaA, puertaB: A.puertaB }, ARENAS: {}, LLEGADAS: [], JEFES: {},
    RUTA: [A.salidaA[0], P.centro, A.salidaB[0]], cerradoNoLlega: [P.centro, A.salidaB[0]],
    limites: { trans: [400, 1100], pasos: [20, 80] },
  })
  for (const p of [...A.salidaA, ...A.salidaB, ...A.puertaA, ...A.puertaB]) if (!r.transitable(p[0], p[1], p[2], true)) r.fallos.push(`${A.id}: ${p} no se pisa`)
  console.log(`── ${A.nombre}\n` + r.informe.join('\n'))
  if (r.fallos.length) { console.error('FALLOS:\n' + r.fallos.join('\n')); hayFallos = true; continue }
  plano[A.id] = {
    nombre: A.nombre, lado: LADO, pisos: [7, 7], llegada: pt(A.salidaA[0]),
    salidaA: A.salidaA.map(pt), salidaB: A.salidaB.map(pt), puertaA: A.puertaA.map(pt), puertaB: A.puertaB.map(pt), centro: pt(P.centro),
  }
  if (!SECO) {
    const bytes = await C.escribir({ salida: path.join(RAIZ, `maps/staging/instancias/${A.id}.otbm`), salidaLua: SALIDA_LUA, salidaJson: path.join(RAIZ, `tools/map-editor/data/instancias/${A.id}.json`),
      global: 'ArenasPlano', generador: 'tools/map-editor/scripts/construir_arenas.mts', plano, transitable: r.transitable, informe: r.informe })
    console.log(`${A.id}.otbm: ${bytes} bytes, ${C.map.tiles.size} casillas`)
  }
}
if (hayFallos) process.exit(1)
if (SECO) console.log('--seco: no se escribe nada')
