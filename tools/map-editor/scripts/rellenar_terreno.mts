// RELLENA EL TERRENO DE LA ISLA siguiendo el atlas (maps/atlas/isla.json): pinta SOLO casillas vacías o de relleno
// (mar de orilla, playa de barro del tramo) para que el mundo se vea como una sola isla y no como islas pegadas.
// Sin contenido: ni NPC, ni spawns, ni misiones, ni zonas. Determinista (semilla fija por tramo) y por tramos.
//
//   cd tools/map-editor/yatme && npx tsx ../scripts/rellenar_terreno.mts --tramo vigilia-marismas [--mapa RUTA.otbm]
//        [--salida CARPETA] [--seco]
//
// Tramos (TRAMOS más abajo):
//   vigilia-marismas  istmo de la Calzada Vieja (y 1518-1976): bosque de ribera → aliseda → carrizal, Lago Gris con su
//                     orilla, Río Turbio y Arroyo del Espinazo, y El Espinazo (montaña infranqueable) hasta el mar este.
//   brezal-bahia      Brezal del oeste y Bosque templado desde el Bosque del Tuerto, la Muralla al norte del Bosque, la Bahía
//                     de las Campanas, costa acantilada y salinas alrededor de la caja VACÍA de la región 4.
//   sur-y-cierres     ceniza, Costa Caída, páramo y costa sur, Camino del Faro Caído, Ciénaga Honda (cierra Marismas → sur),
//                     tierra entre Marismas y Espinazo, fin del Espinazo y pinar del noroeste; cajas de las regiones 4 y 5 VACÍAS.
//                     Necesita NODE_OPTIONS=--max-old-space-size=12000 (unos 2-3 min).
//   relieve-espinazo  solo relieve (espolones, rocas, piedras) sobre El Espinazo ya pintado en vigilia-marismas.
// (vigilia-marismas se publicó con la versión del commit 73675b63b; repetirlo hoy daría variaciones menores.)
//
// Qué es «relleno» (lo único que se repinta):
//   · casilla vacía;
//   · casilla de mar («sea») que solo lleva suelo y bordes, sin casa;
//   · la playa de barro («muddy sand», solo suelo/bordes/deco que no bloquea) que mover_cenagal.mts dejó en la orilla
//     del tramo de la Calzada (y 1521-1966): es la franja de transición con la que se cose lo nuevo a lo construido.
// Todo lo demás (Calzada, Juncobruma, Marismas, Vigilia) se respeta: solo cambian los bordes de las casillas pegadas
// a lo nuevo (borderize), y el script lo comprueba casilla a casilla.
// Los biomas salen de los polígonos del atlas deformados con ruido (semilla del atlas, 45 casillas de amplitud) y la
// costa y el lago con un ruido más fino; dentro de cada bioma, manchas de suelo y de vegetación con ruido de valor.
// Solo se usan objetos que ya usa el mapa (se comprueba al final).
// Comprobaciones: BFS 4-vecinos templo → Juncobruma (sigue caminable y no se acorta por atajos), nada pisable al este
// de la cresta del Espinazo ni dentro del lago, lo construido intacto. Se niega a correr dos veces el mismo tramo.
import fs from 'node:fs'
import path from 'node:path'
import { reg, flags, objetos, gb, RAIZ } from './lib_plantilla.mts'

const { parseOtbm, serializeOtbm, tileKey } = await import('../yatme/src/lib/otbm.ts')
const { MapMutator } = await import('../yatme/src/lib/MapMutator.ts')

const arg = (n: string) => process.argv.includes(n) ? process.argv[process.argv.indexOf(n) + 1] : null
const TRAMO = arg('--tramo') ?? ''
const MAPA = path.resolve(arg('--mapa') ?? path.join(RAIZ, 'maps/vigilia/vigilia.otbm'))
const DIR = path.dirname(MAPA)
const SALIDA = arg('--salida') ? path.resolve(arg('--salida')!) : null
const SECO = process.argv.includes('--seco')
if (MAPA.includes(`${path.sep}server${path.sep}`) || (SALIDA && SALIDA.includes(`${path.sep}server${path.sep}`))) throw new Error('nunca sobre server/')
const ATLAS = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps/atlas/isla.json'), 'utf8'))

type P2 = [number, number]
type R4 = [number, number, number, number]
const TRAMOS: Record<string, {
  rect: [number, number, number, number]   // caja de trabajo (incluida); fuera de ella no se pinta nada
  semilla: number
  yNorte: number; ySur: number             // límites norte/sur del terreno (se deforman unas casillas con ruido)
  xOeste: (y: number) => number            // límite oeste por fila (la Senda del Salinero es otro tramo)
  rios: string[]                           // ids de atlas.rios que se pintan (solo su parte dentro del tramo)
  rioExtra?: Record<string, P2[]>          // ejes sustitutos (p. ej. el Turbio desemboca donde hay agua construida)
  arenas: { brocha: string; r: R4 }[]      // playas construidas que cuentan como relleno (solo se cubren con tierra o roca)
  templo: [number, number, number]; destino: [number, number, number]; nombreDestino: string
  espinazo?: boolean; lago?: boolean         // El Espinazo (todo lo que queda al este de su borde oeste) y el Lago Gris
  muralla?: [number, number]                 // tramo x0-x1 de la Muralla de las Tierras Altas que se pinta (banda de montaña)
  yNorteF?: (x: number) => number            // límite norte por columna (si no, yNorte + ruido)
  xEste?: number
  marForzado?: R4[]                          // agua obligatoria (canales que separan regiones: que no haya atajos)
  protegerMar?: R4[]                         // agua construida que no se repinta aunque el atlas diga tierra (ríos de Vigilia)
  cajasVacias?: R4[]                         // regiones sin construir: no se pinta nada dentro
  marLleno?: R4                              // dentro de esta caja todo el mar vacío se pinta (bahías), no solo la orilla
  acantilados?: string[]                     // biomas cuya orilla de mar es acantilado (montaña) salvo calas
  relieve?: R4                               // pasada de relieve sobre la montaña (rocas, espolones en el borde)
  soloRelieve?: boolean                      // el tramo solo aplica el relieve (no pinta terreno)
  zona?: (x: number, y: number) => boolean   // dónde trabaja el tramo dentro de la caja (si no, toda la caja)
  espinazoFin?: number                       // fila donde muere El Espinazo (se estrecha en las últimas 140)
  cienaga?: { x0: number; y0: number; y1: number }   // Ciénaga Honda: agua profunda infranqueable
  caminos?: P2[][]                           // caminos de tierra (3 de ancho) que se trazan dentro del tramo
  sinAtajo?: { desde: [number, number]; xMin: number; yMeta: number; nombre: string }[]   // BFS limitado a x ≥ xMin no llega a y ≥ yMeta
  controles?: { nombre: string; p: [number, number]; regla: 'igual' | 'inalcanzable' | 'despues_de_destino' }[]
}> = {
  'vigilia-marismas': {
    rect: [1240, 1500, 1790, 1995], semilla: 20261023, yNorte: 1518, ySur: 1976,
    // al norte de la bahía la costa del atlas manda; junto a las Marismas (y ≥ 1940) se cose también su orilla noroeste
    // hasta x ≈ 1250, con un borde irregular que el tramo de la Senda del Salinero continuará
    xOeste: (y: number) => y < 1940 ? 1290 : 1246 + Math.floor(ruido(0, y, 7, 99) * 14),
    rios: ['tuerto', 'espinazo', 'turbio'],
    // El Turbio del atlas sigue por (1500,2020) DENTRO de las Marismas ya construidas: aquí se le hace desembocar en
    // el agua que ya hay al este de la marisma (x 1490-1584, y 1976-1990), sin tocar lo construido.
    rioExtra: { turbio: [[1562, 1915], [1550, 1950], [1544, 1978], [1550, 1995]] },
    arenas: [{ brocha: 'muddy sand', r: [0, 1521, 9999, 1966] }],
    templo: [1512, 1397, 7], destino: [1400, 1971, 7], nombreDestino: 'Juncobruma', espinazo: true, lago: true,
  },
  // Tramo 2: Brezal del oeste + Bosque templado (desde el Bosque del Tuerto), la Muralla al norte del Bosque, la Bahía de
  // las Campanas (mar) y su orilla sur: costa acantilada al oeste de la región 4 y salinas entre la región 4 y las
  // Marismas (continúa la costa provisional del tramo 1). La caja de la región 4 queda VACÍA.
  'brezal-bahia': {
    rect: [590, 1240, 1345, 2250], semilla: 20261024, yNorte: 1300, ySur: 2232, xEste: 1345,
    // al norte: la Muralla (montaña) desde x 1140; al oeste de ella, costa provisional en y ≈ 1300 (el pinar es otro tramo)
    yNorteF: (x: number) => x >= 1140 ? 1258 + Math.floor((nz(x, 0, 14, 160) + 1) * 3) : 1296 + Math.floor((nz(x, 0, 18, 161) + 1) * 6),
    xOeste: () => 590,
    rios: [], muralla: [1140, 1350],
    arenas: [{ brocha: 'sand', r: [1130, 1300, 1345, 1492] }, { brocha: 'muddy sand', r: [1235, 1960, 1275, 2232] }],
    // la ría (Bosque ↔ istmo) sigue siendo agua: el atlas pone tierra en (1200-1290, 1515-1522) y eso uniría el Bosque
    // del Tuerto con el istmo sin pasar por el puente de la Calzada
    marForzado: [[1215, 1476, 1345, 1545]],
    protegerMar: [[1300, 1280, 1360, 1492], [1215, 1476, 1600, 1520]],   // el Río del Tuerto bajo la Muralla y la ría
    cajasVacias: [[830, 1936, 1024, 2200]],                             // región 4 (Costa de las Campanas), sin construir
    marLleno: [590, 1300, 1330, 1965],
    acantilados: ['costa'],
    relieve: [590, 1240, 1345, 2250],
    templo: [1512, 1397, 7], destino: [1400, 1971, 7], nombreDestino: 'Juncobruma',
    controles: [
      { nombre: 'istmo (esquina NO)', p: [1305, 1532], regla: 'igual' },
      { nombre: 'Tierras Grises (solo por portal)', p: [1080, 1000], regla: 'inalcanzable' },
      { nombre: 'salinas (solo por las Marismas)', p: [1120, 2000], regla: 'despues_de_destino' },
    ],
  },
  // Tramo 3 (el sur y los cierres): tierra de ceniza, Costa Caída (acantilado), páramo mineral y costa sur, Camino del Faro
  // Caído (región 4 → región 5), la Ciénaga Honda (corta el paso directo Marismas → Cicatriz), la tierra entre las Marismas
  // y El Espinazo, El Espinazo hasta morir junto a la Cicatriz y, al noroeste, el pinar al oeste de la Muralla hasta la
  // costa norte. Las cajas de las regiones 4 y 5 quedan VACÍAS.
  'sur-y-cierres': {
    rect: [590, 1060, 1790, 3040], semilla: 20261026, yNorte: 1060, ySur: 3040, xOeste: () => 590, arenas: [],
    // noroeste: x < 1140 (≈) y por encima de la costa provisional del tramo 2; sur: todo lo que queda por debajo de y 1958
    zona: (x: number, y: number) => (y < 1330 && x < 1140 + nz(x, y, 14, 170) * 12 && !dentroR([1010, 920, 1230, 1085], x, y)) || y >= 1958
      || dentroR([1120, 1086, 1352, 1257], x, y),
    // entre el pinar del noroeste y las Tierras Altas queda un brazo de mar (el atlas pone pinar): si fuera tierra, el
    // Brezal llegaría a las Tierras Altas por el oeste sin pasar por el Paso del Norte
    marForzado: [[1158, 1086, 1352, 1257]], marLleno: [1120, 1086, 1360, 1260],
    rios: ['turbio'],
    // el Turbio sigue por la orilla este de las Marismas (ya construidas) hasta la Ciénaga Honda
    rioExtra: { turbio: [[1550, 1988], [1562, 2060], [1566, 2150], [1558, 2250]] },
    espinazo: true, espinazoFin: 2790,
    cienaga: { x0: 1228, y0: 2244, y1: 2468 },
    caminos: [[[930, 2201], [890, 2330], [930, 2450], [990, 2560], [1030, 2649]]],   // Camino del Faro Caído (de caja a caja)
    cajasVacias: [[830, 1936, 1024, 2200], [1000, 2650, 1400, 2930]],
    acantilados: ['costa', 'ceniza'],
    relieve: [590, 1060, 1790, 3040],
    templo: [1512, 1397, 7], destino: [1400, 1971, 7], nombreDestino: 'Juncobruma',
    controles: [
      { nombre: 'istmo (esquina NO)', p: [1305, 1532], regla: 'igual' },
      { nombre: 'Tierras Grises (solo por portal)', p: [1080, 1000], regla: 'inalcanzable' },
      { nombre: 'salinas (solo por las Marismas)', p: [1120, 2000], regla: 'despues_de_destino' },
      { nombre: 'Camino del Faro Caído, llegada a la Cicatriz', p: [1030, 2648], regla: 'despues_de_destino' },
    ],
    sinAtajo: [{ desde: [1400, 1971], xMin: 1236, yMeta: 2480, nombre: 'Marismas → sur sin pasar por la Costa (x ≥ 1236)' }],
  },
  // Relieve de El Espinazo ya pintado en el tramo 1 (publicado): más rocas y espolones en su borde oeste
  'relieve-espinazo': {
    rect: [1590, 1500, 1790, 1995], semilla: 20261025, yNorte: 1500, ySur: 1995, xOeste: () => 1590, rios: [], arenas: [],
    relieve: [1590, 1500, 1790, 1995], soloRelieve: true,
    templo: [1512, 1397, 7], destino: [1400, 1971, 7], nombreDestino: 'Juncobruma',
  },
}
const C = TRAMOS[TRAMO]
if (!C) throw new Error(`--tramo ${TRAMO || '(falta)'}: tramos conocidos ${Object.keys(TRAMOS).join(', ')}`)
const MARCA = `[TERRENO-${TRAMO}]`

let semilla = C.semilla
Math.random = () => { semilla = (semilla * 1664525 + 1013904223) >>> 0; return semilla / 4294967296 }
const elegir = <X,>(l: X[]) => l[Math.floor(Math.random() * l.length)]

// ── Ruido determinista (valor, suavizado) ─────────────────────────────────────────────────────────────────────
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const ruido = (x: number, y: number, esc: number, s: number) => {
  const fx = x / esc, fy = y / esc, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
  const a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s)
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
}
const fbm = (x: number, y: number, esc: number, s: number) => 0.6 * ruido(x, y, esc, s) + 0.3 * ruido(x, y, esc / 2.3, s + 7) + 0.1 * ruido(x, y, esc / 5, s + 13)
const nz = (x: number, y: number, esc: number, s: number) => Math.max(-1, Math.min(1, (fbm(x, y, esc, s) - 0.5) * 2.6))   // ≈ -1..1
const S0 = ATLAS.ruido.semilla as number, AMP = ATLAS.ruido.amplitud_tiles as number

// ── Geometría del atlas ───────────────────────────────────────────────────────────────────────────────────────
const enPoligono = (pts: P2[], x: number, y: number) => {
  let dentro = false
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [xi, yi] = pts[i], [xj, yj] = pts[j]
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) dentro = !dentro
  }
  return dentro
}
const dSegmento = (x: number, y: number, [ax, ay]: P2, [bx, by]: P2) => {
  const vx = bx - ax, vy = by - ay, t = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1)))
  return Math.hypot(x - ax - t * vx, y - ay - t * vy)
}
const dLinea = (pts: P2[], x: number, y: number) => { let m = 1e9; for (let i = 0; i + 1 < pts.length; i++) m = Math.min(m, dSegmento(x, y, pts[i], pts[i + 1])); return m }
const COSTA: P2[] = ATLAS.costa.isla_principal
const LAGO0: P2[] = ATLAS.costa.lagos.find((l: any) => l.id === 'lago_gris').poligono
// la orilla norte del lago se sube hasta la ría (y ≤ 1517, agua ya construida): lago y ría son la misma agua, sin una
// lengua de tierra de 3 casillas entre ambas
const LAGO: P2[] = LAGO0.map(([x, y]) => [x, y <= 1530 ? 1505 : y])
const ESP: P2[] = ATLAS.cordillera.espinazo.eje, ESP_MEDIO = ATLAS.cordillera.espinazo.grosor / 2
const ejeX = (y: number) => {   // x del eje del Espinazo en la fila y (el eje baja de norte a sur)
  for (let i = 0; i + 1 < ESP.length; i++) {
    const [ax, ay] = ESP[i], [bx, by] = ESP[i + 1]
    if (y >= ay && y <= by) return ax + (bx - ax) * (y - ay) / (by - ay || 1)
  }
  return y < ESP[0][1] ? ESP[0][0] : ESP[ESP.length - 1][0]
}
const MUR: P2[] = ATLAS.cordillera.muralla_norte.eje, MUR_MEDIO = ATLAS.cordillera.muralla_norte.grosor / 2
const RIOS = C.rios.map(id => { const r = ATLAS.rios.find((q: any) => q.id === id); return { id, eje: (C.rioExtra?.[id] ?? r.eje) as P2[], medio: r.ancho / 2 } })
const BIOMAS: { id: string; poligono: P2[] }[] = ATLAS.biomas.filter((b: any) => b.poligono)

// costa y lago: deformación fina (no deben moverse mucho); biomas: la del atlas (amplitud 45)
const dentroR = (r: R4, x: number, y: number) => x >= r[0] && x <= r[2] && y >= r[1] && y <= r[3]
const warp = (x: number, y: number, esc: number, amp: number, s: number): P2 =>
  [x + nz(x, y, esc, s) * amp, y + nz(x, y, esc, s + 50) * amp]
function clase(x: number, y: number): string {
  const [cx, cy] = warp(x, y, 30, 14, S0 + 1)
  if (!enPoligono(COSTA, cx, cy)) return 'mar'
  const [rx, ry] = warp(x, y, 14, 4, S0 + 6)   // los ríos serpentean
  for (const r of RIOS) if (dLinea(r.eje, rx, ry) <= r.medio + nz(x, y, 6, S0 + 2) * 1.2) return 'agua'
  for (const r of C.marForzado ?? []) if (dentroR(r, x + nz(x, y, 12, S0 + 19) * 9, y + nz(x, y, 12, S0 + 22) * 6)) return 'mar'   // borde quebrado
  if (C.muralla && x >= C.muralla[0] + nz(x, y, 10, S0 + 13) * 16 && x <= C.muralla[1]
      && dLinea(MUR, x, y) <= MUR_MEDIO + nz(x, y, 40, S0 + 14) * 10 + nz(x, y, 7, S0 + 15) * 3) return 'montana'
  if (C.lago) {
    const [lx, ly] = warp(x, y, 24, 14, S0 + 3)   // ensenadas grandes (60) + orilla quebrada (24)
    if (enPoligono(LAGO, lx + nz(x, y, 60, S0 + 11) * 22, ly + nz(x, y, 60, S0 + 12) * 12)) return 'agua'
  }
  if (C.espinazo && (!C.espinazoFin || y <= C.espinazoFin)) {
    const ruidoBorde = nz(x, y, 55, S0 + 9) * 14 + nz(x, y, 20, S0 + 4) * 10 + nz(x, y, 6, S0 + 8) * 3
    // donde muere (espinazoFin) la cordillera se estrecha: banda alrededor del eje en vez de «todo hasta la costa»
    const fin = C.espinazoFin ? Math.max(0, Math.min(1, (C.espinazoFin - y) / 140)) : 1
    if (fin >= 1) {
      const borde = ejeX(y) - ESP_MEDIO + ruidoBorde
      if (x >= borde) return 'montana'
      if (x >= borde - 12 && ruido(x, y, 5, S0 + 5) > 0.8) return 'montana'   // peñascos sueltos al pie
    } else if (Math.abs(x - ejeX(y)) <= ESP_MEDIO * fin + ruidoBorde * fin) return 'montana'
  }
  // Ciénaga Honda: banda de agua profunda de oeste (x0) a la montaña; corta el paso directo Marismas → sur
  if (C.cienaga && y >= C.cienaga.y0 + nz(x, y, 30, S0 + 30) * 8 && y <= C.cienaga.y1 + nz(x, y, 40, S0 + 31) * 14
      && x >= Math.min(C.cienaga.x0, C.cienaga.x0 - 26 + nz(x, y, 30, S0 + 32) * 30 + nz(x, y, 8, S0 + 36) * 5)) return 'cienaga'   // borde oeste quebrado, nunca al este de x0
  return 'tierra'
}
function bioma(x: number, y: number): string {
  // como render_atlas.py: el polígono se muestrea en un punto desplazado (60 y 22 casillas) y el último gana;
  // la deformación fina (7 casillas) hace de «difuminado»: los biomas se entremeten en lenguas, sin línea recta
  let [wx, wy] = [x + (ruido(x, y, 60, S0) - 0.5) * 2 * AMP + (ruido(x, y, 22, S0 + 10) - 0.5) * 2 * AMP * 0.35,
                  y + (ruido(x, y, 60, S0 + 20) - 0.5) * 2 * AMP + (ruido(x, y, 22, S0 + 30) - 0.5) * 2 * AMP * 0.35]
  wx += (ruido(x, y, 7, S0 + 40) - 0.5) * 2 * (ATLAS.feather_tiles / 3); wy += (ruido(x, y, 7, S0 + 41) - 0.5) * 2 * (ATLAS.feather_tiles / 3)
  let b = 'monte'
  for (const p of BIOMAS) if (enPoligono(p.poligono, wx, wy)) b = p.id
  return b
}

// ── Mapa ──────────────────────────────────────────────────────────────────────────────────────────────────────
const map = parseOtbm(new Uint8Array(fs.readFileSync(MAPA)))
if (map.rawDescriptions.some((d: string) => d.includes(MARCA))) throw new Error(`el mapa ya tiene ${MARCA}: restaura el respaldo para repetirlo`)
const T = (x: number, y: number, z = 7) => map.tiles.get(tileKey(x, y, z))
const usadosAntes = new Set<number>()
for (const t of map.tiles.values()) for (const i of t.items) usadosAntes.add(i.id)
const esBorde = (id: number) => reg.borderItemIds.has(id)
const brochaDe = (t: any) => { const g = t?.items.find((i: any) => flags(i.id).bank && !esBorde(i.id)); return g ? reg.getBrushForItem(g.id)?.name : undefined }
const [RX0, RY0, RX1, RY1] = C.rect
function esRelleno(x: number, y: number): boolean {
  const t = T(x, y)
  if (!t || t.items.length === 0) return true
  if (t.houseId) return false
  const b = brochaDe(t)
  if (b === 'sea') return !(C.protegerMar ?? []).some(r => dentroR(r, x, y)) && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id))
  if (C.arenas.some(a => a.brocha === b && dentroR(a.r, x, y)))
    return t.items.every((i: any) => flags(i.id).bank || esBorde(i.id) || !flags(i.id).unpass)
  return false
}
// huella de lo construido (suelo + objetos sin bordes) para comprobar al final que no cambió
const huella = (t: any) => t ? t.items.filter((i: any) => !esBorde(i.id)).map((i: any) => i.id).join(',') + `|${t.houseId ?? 0}|${(t.zones ?? []).join(',')}` : ''
const construido = new Map<string, string>()
for (let y = RY0 - 1; y <= RY1 + 1; y++) for (let x = RX0 - 1; x <= RX1 + 1; x++) if (T(x, y) && !esRelleno(x, y)) construido.set(`${x},${y}`, huella(T(x, y)))

// BFS 4-vecinos en el piso 7 (como mover_cenagal.mts)
const xmlItems = fs.readFileSync(path.join(RAIZ, 'server/xml/items.xml'), 'utf8')
const puertas = new Set<number>()
for (const m of xmlItems.matchAll(/<item ([^>]*[^/])>((?:(?!<\/item>|<item )[\s\S])*)<\/item>/g)) {
  if (!/key="type" value="door"/.test(m[2])) continue
  const id = m[1].match(/\bid="(\d+)"/), de = m[1].match(/fromid="(\d+)"/), a_ = m[1].match(/toid="(\d+)"/)
  const a = Number(id?.[1] ?? de?.[1]), b = Number(id?.[1] ?? a_?.[1])
  for (let i = a; i <= b; i++) puertas.add(i)
}
const transitable = (x: number, y: number) => {
  const t = T(x, y); if (!t || !t.items.some((i: any) => flags(i.id).bank)) return false
  return !t.items.some((i: any) => flags(i.id).unpass && !puertas.has(i.id))
}
function bfs(origen: [number, number, number]) {
  const pasos = new Map<string, number>([[`${origen[0]},${origen[1]}`, 0]]), cola: P2[] = [[origen[0], origen[1]]]
  for (let i = 0; i < cola.length; i++) {
    const [x, y] = cola[i], p = pasos.get(`${x},${y}`)!
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const k = `${x + dx},${y + dy}`
      if (!pasos.has(k) && transitable(x + dx, y + dy)) { pasos.set(k, p + 1); cola.push([x + dx, y + dy]) }
    }
  }
  return pasos
}
const pasosAntes = bfs(C.templo)
const antes = pasosAntes.get(`${C.destino[0]},${C.destino[1]}`)
if (antes === undefined) throw new Error(`${C.nombreDestino} ya era inalcanzable antes de rellenar`)

// ── 1. Plano: clase y bioma por casilla ───────────────────────────────────────────────────────────────────────
const yN = (x: number) => C.yNorteF ? C.yNorteF(x) : C.yNorte + Math.floor((nz(x, 0, 14, S0 + 60) + 1) * 4)
const yS = (x: number) => C.ySur + Math.floor(nz(x, 0, 16, S0 + 61) * 12)
const dentroTramo = (x: number, y: number) => x >= C.xOeste(y) && x <= (C.xEste ?? 1e9) && y >= yN(x) && y <= yS(x)
  && !(C.cajasVacias ?? []).some(r => dentroR(r, x, y)) && (!C.zona || C.zona(x, y))
const plano = new Map<string, { c: string; b?: string }>()
for (let y = RY0; y <= RY1; y++) for (let x = RX0; x <= RX1; x++) {
  if (C.soloRelieve) break
  if (!dentroTramo(x, y) || !esRelleno(x, y)) continue
  const c = clase(x, y)
  if (T(x, y) && brochaDe(T(x, y)) !== 'sea' && c !== 'tierra' && c !== 'montana') continue   // la playa solo se cubre con tierra o roca
  if (T(x, y) && brochaDe(T(x, y)) === 'sea' && (c === 'mar' || c === 'agua')) continue   // ya es agua: no se repinta
  plano.set(`${x},${y}`, c === 'tierra' ? { c, b: bioma(x, y) } : { c })
}
const claseEn = (x: number, y: number) => plano.get(`${x},${y}`)?.c
const tierraNueva = [...plano].filter(([, v]) => v.c === 'tierra').map(([k]) => k)
// mar de orilla: agua en las casillas VACÍAS de la caja a menos de MAR de la tierra nueva (para que el borde de la orilla
// se calcule contra agua y no contra el vacío; combinar_mundo.py solo pone mar junto a lo PISABLE y la montaña no lo es)
const MAR = 14
{
  const cerca = new Set<string>()
  for (const [k, v] of plano) if (v.c !== 'mar' && v.c !== 'agua') {
    const [x, y] = k.split(',').map(Number)
    if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => { const c = claseEn(x + dx, y + dy); return c === 'mar' || (!plano.has(`${x + dx},${y + dy}`) && !T(x + dx, y + dy)) })) continue
    for (let dy = -MAR; dy <= MAR; dy++) for (let dx = -MAR; dx <= MAR; dx++) cerca.add(`${x + dx},${y + dy}`)
  }
  for (const k of cerca) {
    const [x, y] = k.split(',').map(Number)
    if (x < RX0 || x > RX1 || y < RY0 || y > RY1 || T(x, y) || (C.cajasVacias ?? []).some(r => dentroR(r, x, y))) continue
    if (!plano.has(k)) plano.set(k, { c: 'mar' })
  }
  // bahía: el mar vacío se pinta hasta LLENO casillas de cualquier tierra (BFS desde la tierra): en la boca abierta al oeste
  // el borde del agua pintada sigue la costa en curvas, no una línea recta
  const LLENO = 130, dTierra = new Map<string, number>()
  if (C.marLleno) {
    const cola: P2[] = []
    const [mx0, my0, mx1, my1] = C.marLleno
    for (let y = my0 - 2; y <= my1 + 2; y++) for (let x = mx0 - 2; x <= mx1 + 2; x++) {
      const v = plano.get(`${x},${y}`), t = T(x, y)
      if ((v && v.c !== 'mar' && v.c !== 'agua') || (!v && t && brochaDe(t) !== 'sea')) { dTierra.set(`${x},${y}`, 0); cola.push([x, y]) }
    }
    for (let i = 0; i < cola.length; i++) {
      const [x, y] = cola[i], d = dTierra.get(`${x},${y}`)!
      if (d >= LLENO) continue
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) {
        const a = x + dx, b = y + dy, k = `${a},${b}`
        if (a < mx0 || a > mx1 || b < my0 || b > my1 || dTierra.has(k)) continue
        dTierra.set(k, d + 1); cola.push([a, b])
      }
    }
  }
  const lleno = (k: string) => (dTierra.get(k) ?? 1e9) <= LLENO - Math.round((nz(...(k.split(',').map(Number) as P2), 25, S0 + 23) + 1) * 15)
  for (const [k, v] of [...plano]) if (v.c === 'mar' && !cerca.has(k) && !lleno(k) && !T(...(k.split(',').map(Number) as P2))) plano.delete(k)
}
// acantilados: la orilla de mar de ciertos biomas se vuelve roca (1-3 casillas), con calas de arena cada tanto
if (C.acantilados?.length) {
  const marCerca = (x: number, y: number, r: number) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (claseEn(x + dx, y + dy) === 'mar') return Math.max(Math.abs(dx), Math.abs(dy)); return 99 }
  for (const [k, v] of plano) {
    if (v.c !== 'tierra' || !C.acantilados.includes(v.b!)) continue
    const [x, y] = k.split(',').map(Number), d = marCerca(x, y, 3)
    if (d > 3 || nz(x, y, 30, S0 + 17) > 0.5) continue   // cala
    const hondo = nz(x, y, 9, S0 + 18)
    if (d === 1 || (d === 2 && hondo > -0.2) || (d === 3 && hondo > 0.35)) v.c = 'montana'
  }
}

// distancias útiles
const dist = (pred: (x: number, y: number) => boolean, r: number) => {   // casillas a ≤ r (Chebyshev) de algo que cumple pred
  const m = new Map<string, number>()
  for (const k of plano.keys()) {
    const [x, y] = k.split(',').map(Number)
    let best = 99
    for (let dy = -r; dy <= r && best > 0; dy++) for (let dx = -r; dx <= r; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) < best && pred(x + dx, y + dy)) best = Math.max(Math.abs(dx), Math.abs(dy))
    if (best <= r) m.set(k, best)
  }
  return m
}
const esAgua = (x: number, y: number) => { const c = claseEn(x, y); if (c) return c === 'agua' || c === 'mar' || c === 'cienaga'; const b = brochaDe(T(x, y)); return b === 'sea' || b === 'swamp' || b === 'dark swamp' }
const dAgua = dist(esAgua, 3)
const dMonte = dist((x, y) => claseEn(x, y) === 'montana', 3)
const calzada = (x: number, y: number) => { const b = construido.has(`${x},${y}`) ? brochaDe(T(x, y)) : undefined; return b === 'cobblestone' || b === 'wooden floor' }
const dCalzada = dist(calzada, 4)
const dConstruido = dist((x, y) => construido.has(`${x},${y}`), 2)

// ── 2. Suelos ─────────────────────────────────────────────────────────────────────────────────────────────────
const mut = new MapMutator(map, { objects: objetos, outfits: new Map(), effects: new Map(), missiles: new Map() } as any)
mut.brushRegistry = reg
mut.beginBatch(`Terreno ${TRAMO}`)
const cifras: Record<string, number> = {}
const suma = (k: string, n = 1) => { cifras[k] = (cifras[k] ?? 0) + n }
const sueloDe = new Map<string, string>()
function sueloTierra(x: number, y: number, b: string): string {
  const k = `${x},${y}`, n = fbm(x, y, 9, S0 + 70), m = ruido(x, y, 4, S0 + 71), pozo = fbm(x, y, 8, S0 + 72)
  const agua = dAgua.get(k) ?? 99, monte = dMonte.get(k) ?? 99, junto = dConstruido.has(k)
  const pozos = !junto && agua > 1 && (dCalzada.get(k) ?? 99) > 3
  if (agua === 1) {   // la orilla
    if (b === 'carrizal' || b === 'marisma') return m > 0.5 ? 'muddy floor' : 'dirt mud'
    if (b === 'aliso') return m > 0.55 ? 'muddy sand' : m > 0.3 ? 'dirt mud' : 'grass'
    return n > 0.68 ? 'sand' : 'grass'
  }
  switch (b) {
    case 'carrizal':
      if (pozos && pozo > 0.82) return 'dark swamp'
      if (pozos && pozo > 0.71) return 'swamp'
      return n > 0.62 ? 'muddy floor' : n < 0.3 && m > 0.35 ? 'grass' : 'dirt mud'
    case 'marisma':
      if (pozos && pozo > 0.78) return 'dark swamp'
      if (pozos && pozo > 0.66) return 'swamp'
      return n > 0.55 ? 'muddy floor' : 'dirt mud'
    case 'aliso':
      if (pozos && pozo > 0.8) return 'swamp'
      return n > 0.64 ? 'dirt mud' : n < 0.22 && m > 0.6 ? 'light swampdirt' : 'grass'
    case 'ribera':
      return agua <= 3 && m > 0.62 ? 'dirt mud' : n > 0.76 ? 'dirt' : 'grass'
    case 'brezal':   // monte abierto: hierba con calvas de tierra
      return n > 0.68 ? 'dirt' : 'grass'
    case 'costa':
      return n > 0.72 ? 'dirt' : 'grass'
    case 'salinas':   // eras de sal: arena con charcas de agua salada y barro
      if (pozos && pozo > 0.76) return 'sea'
      return n > 0.62 ? 'muddy sand' : 'sand'
    case 'paramo': {   // páramo mineral: roca suelta y tierra, casi sin hierba (manchas grandes)
      const g = fbm(x, y, 24, S0 + 73)
      return g > 0.47 ? 'dirt mountain ground' : g > 0.36 || m > 0.7 ? 'dirt' : 'grass'
    }
    case 'pinar':   // pinar con nieve a manchas
      return n > 0.56 ? 'snow' : 'grass'
    case 'ceniza': {   // manchas grandes de tierra quemada con hierba rala
      const g = fbm(x, y, 22, S0 + 74)
      return g > 0.5 || (g > 0.42 && m > 0.5) ? 'dirt' : 'grass'
    }   // («rocky ground» traería bordes que el mapa no usa)
    default:   // bosque, pinar_mixto, monte
      return n > 0.74 ? 'dirt' : 'grass'
  }
}
const enCamino = (x: number, y: number) => (C.caminos ?? []).some(c => dLinea(c, x + nz(x, y, 9, S0 + 34) * 2, y + nz(x, y, 9, S0 + 35) * 2) <= 1.5)
const tocadas: { x: number; y: number; z: number }[] = []
const claves = [...plano.keys()].sort((a, b) => { const [ax, ay] = a.split(',').map(Number), [bx, by] = b.split(',').map(Number); return ay - by || ax - bx })
for (const k of claves) {
  const v = plano.get(k)!, [x, y] = k.split(',').map(Number)
  const s = v.c === 'mar' || v.c === 'agua' ? 'sea' : v.c === 'montana' ? 'mountain'
    : v.c === 'cienaga' ? (nz(x, y, 11, S0 + 33) + nz(x, y, 4, S0 + 37) * 0.4 > 0.05 ? 'dark swamp' : 'swamp') : enCamino(x, y) ? 'dirt' : sueloTierra(x, y, v.b!)
  sueloDe.set(k, s)
  mut.setTileItems(x, y, 7, [{ id: reg.pickRandomItem(gb(s)) }]); tocadas.push({ x, y, z: 7 })
  suma(`clase_${v.c}`); if (v.b) suma(`bioma_${v.b}`)
}
mut.borderizeSelection(tocadas)

// ── 3. Vegetación y rocas (en manchas) ────────────────────────────────────────────────────────────────────────
const usar = (l: number[]) => { const f = l.filter(i => usadosAntes.has(i) && objetos.has(i)); if (!f.length) throw new Error(`ninguno de ${l} está en el mapa`); return f }
const V = {
  frondosos: usar([3621, 3622, 3615, 3617, 3619]), abetos: usar([3614, 3682]), sauces: usar([3616]),
  alisos: usar([5391, 5392, 5394, 5396, 5398]), secos: usar([5393, 5395, 5397]),
  arbustos: usar([3681]), bayas: usar([3699]), flores: usar([3656, 3654, 3655]), setas: usar([3725, 3726, 3723]),
  matas: usar([21935, 6217, 6218, 6215]), musgo: usar([4579]), piedras: usar([1855, 1857, 1858, 1856]),
  pinos: usar([3614, 7024, 3682]), nevados: usar([3609]), muertos: usar([3627, 3628, 3634]),
  musgoPiedra: usar([1847, 4579]),
  canas: usar([3688]), nenufares: usar([3689, 3693]), pantano: usar([3690, 3687, 3685]), raices: usar([3635, 16384]),
}
const ROCAS = [[1783, 1784, 1785, 1786], [1787, 1788, 1789, 1790]].filter(r => r.every(i => usadosAntes.has(i)))
const poner = (x: number, y: number, id: number, k: string) => { mut.addItem(x, y, 7, { id }); suma(k) }
const ocupado = new Set<string>()
const soloSuelo = (x: number, y: number) => { const t = T(x, y); return !!t && t.items.every((i: any) => flags(i.id).bank || esBorde(i.id)) }
for (const k of claves) {
  const v = plano.get(k)!, [x, y] = k.split(',').map(Number), s = sueloDe.get(k)!
  if (ocupado.has(k) || !soloSuelo(x, y)) continue
  const r = Math.random(), libre = (dCalzada.get(k) ?? 99) > 3 && !dConstruido.has(k)
    && !(C.caminos && C.caminos.some(c => dLinea(c, x, y) <= 4))   // el camino y sus orillas, sin árboles
  if (v.c === 'tierra' && C.caminos && enCamino(x, y)) continue
  const mancha = fbm(x, y, 13, S0 + 80 + (v.b?.length ?? 0)), claro = ruido(x, y, 5, S0 + 81)
  const agua = dAgua.get(k) ?? 99
  if (v.c === 'montana') {
    const interior = [[0, 0], [1, 0], [0, 1], [1, 1]].every(([dx, dy]) => sueloDe.get(`${x + dx},${y + dy}`) === 'mountain' && soloSuelo(x + dx, y + dy))
      && [-1, 0, 1, 2].every(d => ['mountain', undefined].includes(sueloDe.get(`${x + d},${y - 1}`)) && ['mountain', undefined].includes(sueloDe.get(`${x - 1},${y + d}`)))
    if (ROCAS.length && interior && r < 0.012) {
      const [a, b, c, d] = elegir(ROCAS)
      poner(x, y, a, 'rocas_2x2'); mut.addItem(x + 1, y, 7, { id: b }); mut.addItem(x, y + 1, 7, { id: c }); mut.addItem(x + 1, y + 1, 7, { id: d })
      for (const [dx, dy] of [[1, 0], [0, 1], [1, 1]]) ocupado.add(`${x + dx},${y + dy}`)
    } else if (r < 0.05) poner(x, y, elegir(V.piedras), 'piedras_monte')
    else if (r < 0.065) poner(x, y, elegir(V.musgo), 'musgo_monte')
    continue
  }
  if (v.c === 'mar' || v.c === 'agua') continue
  if (v.c === 'cienaga') { if (r < 0.05) poner(x, y, elegir(V.nenufares), 'nenufares'); else if (r < 0.058) poner(x, y, elegir(V.raices), 'raices_cienaga'); continue }
  if (s === 'sea') continue   // charca de las salinas
  if (s === 'swamp' || s === 'dark swamp') {   // charcas: nenúfares y hojas sobre el agua
    if (r < 0.14) poner(x, y, elegir(V.nenufares), 'nenufares')
    continue
  }
  const b = v.b!
  // densidad de árboles: alta dentro de las manchas (bosquetes), casi nada fuera; claros sueltos dentro de la mancha
  const enMancha = mancha > 0.56 && claro > 0.22
  const pie = (dMonte.get(k) ?? 99) <= 3
  if (pie) {
    if (libre && r < 0.05) poner(x, y, elegir(V.abetos), 'abetos_pie')
    else if (r < 0.14) poner(x, y, elegir(V.piedras), 'piedras_pie')
    else if (r < 0.2) poner(x, y, elegir(V.matas), 'matas')
    continue
  }
  if (b === 'salinas') {   // sin árboles: piedras, alguna mata y cañas junto a las charcas
    if (libre && agua <= 1 && r < 0.12) poner(x, y, elegir(V.canas), 'canas')
    else if (r < 0.03) poner(x, y, elegir(V.piedras), 'piedras')
    else if (r < 0.07) poner(x, y, elegir(V.matas), 'matas')
    continue
  }
  if (b === 'paramo') {
    if (libre && r < 0.012) poner(x, y, elegir(V.muertos), 'arboles_muertos')
    else if (r < 0.12) poner(x, y, elegir(V.piedras), 'piedras')
    continue
  }
  if (b === 'pinar' && s === 'snow') {
    if (libre && r < (enMancha ? 0.3 : 0.03)) poner(x, y, elegir(V.nevados), 'abetos_nevados')
    continue
  }
  if (b === 'ceniza') {
    if (libre && r < 0.02) poner(x, y, elegir(V.muertos), 'arboles_muertos')
    else if (r < 0.08) poner(x, y, elegir(V.piedras), 'piedras')
    continue
  }
  const pArbol = { bosque: [0.42, 0.03], pinar_mixto: [0.45, 0.03], pinar: [0.45, 0.03], ribera: [0.38, 0.02], aliso: [0.3, 0.02], carrizal: [0.1, 0.006], marisma: [0.06, 0.004], monte: [0.22, 0.012], brezal: [0.1, 0.006], costa: [0.12, 0.008] }[b] ?? [0.2, 0.01]
  const pa = enMancha ? pArbol[0] * Math.min(1, (mancha - 0.56) / 0.12 + 0.35) : pArbol[1]
  if (libre && r < pa) {
    const arbol = b === 'carrizal' || b === 'marisma' ? (Math.random() < 0.6 ? elegir(V.secos) : elegir(V.alisos))
      : b === 'aliso' ? (agua <= 3 || Math.random() < 0.35 ? elegir(V.sauces) : Math.random() < 0.6 ? elegir(V.alisos) : elegir(V.frondosos))
      : b === 'ribera' ? (agua <= 3 && Math.random() < 0.6 ? elegir(V.sauces) : Math.random() < 0.88 ? elegir(V.frondosos) : elegir(V.abetos))
      : b === 'bosque' ? (Math.random() < 0.7 ? elegir(V.frondosos) : elegir(V.abetos))
      : b === 'pinar_mixto' || b === 'pinar' ? (Math.random() < 0.65 ? elegir(V.pinos) : elegir(V.frondosos))
      : b === 'brezal' || b === 'costa' ? (Math.random() < 0.6 ? elegir(V.abetos) : elegir(V.frondosos))
      : (Math.random() < 0.7 ? elegir(V.frondosos) : elegir(V.abetos))
    poner(x, y, arbol, 'arboles'); continue
  }
  const r2 = r - pa
  if (b === 'carrizal' || b === 'marisma') {
    if (libre && agua <= 2 && r2 < 0.3) poner(x, y, elegir(V.canas), 'canas')
    else if (libre && r2 < 0.035) poner(x, y, elegir(V.pantano), 'plantas_pantano')
    else if (libre && r2 < 0.04) poner(x, y, elegir(V.raices), 'raices')
    else if (r2 < 0.2) poner(x, y, elegir([...V.matas, ...V.musgo]), 'matas')
    continue
  }
  if (b === 'brezal' || b === 'costa') {   // brezo: matorral espeso en manchas, flores y piedras sueltas
    if (libre && (enMancha || mancha > 0.45) && r2 < 0.12) poner(x, y, elegir(V.arbustos), 'arbustos')
    else if (libre && mancha > 0.4 && r2 < 0.14) poner(x, y, elegir(V.abetos), 'abetos_brezal')
    else if (ruido(x, y, 6, S0 + 91) > 0.62 && r2 < 0.3) poner(x, y, elegir(V.flores), 'flores')
    else if (r2 < 0.33) poner(x, y, elegir(V.piedras), 'piedras')
    else if (r2 < 0.5) poner(x, y, elegir(V.matas), 'matas')
    continue
  }
  if (libre && (enMancha || mancha > 0.48) && r2 < 0.05) { poner(x, y, elegir(V.arbustos), 'arbustos'); continue }
  if (libre && b === 'ribera' && enMancha && r2 < 0.058) { poner(x, y, elegir(V.bayas), 'bayas'); continue }
  if (b === 'aliso' && libre && agua <= 2 && r2 < 0.1) { poner(x, y, elegir(V.canas), 'canas'); continue }
  if (enMancha && r2 < 0.075) { poner(x, y, elegir(V.setas), 'setas'); continue }
  if (!enMancha && ruido(x, y, 6, S0 + 90) > 0.72 && r2 < 0.2) { poner(x, y, elegir(V.flores), 'flores'); continue }
  if (r2 < (b === 'aliso' ? 0.26 : 0.2)) poner(x, y, elegir(b === 'aliso' ? [...V.matas, ...V.musgo] : V.matas), 'matas')
}

// ── 3b. Relieve de la montaña ─────────────────────────────────────────────────────────────────────────────────
// Solo sobre terreno de este script: lo pintado ahora (tramos normales) o, con soloRelieve, lo de un tramo anterior
// (casillas sin casa ni zona). 1) espolones: la hierba pegada a la montaña se vuelve roca en lenguas (borde oeste
// quebrado); 2) rocas de 2×2, piedras y musgo sobre la montaña, más densos junto al borde; 3) piedras y algún árbol
// muerto al pie.
const relieveCambiadas = new Set<string>()
if (C.relieve) {
  const [ax, ay, bx, by] = C.relieve
  const propia = (x: number, y: number) => {
    const t = T(x, y); if (!t || t.houseId || (t.zones?.length ?? 0) > 0) return false
    return C.soloRelieve ? dentroR(C.relieve!, x, y) : plano.has(`${x},${y}`)
  }
  const esMonte = (x: number, y: number) => brochaDe(T(x, y)) === 'mountain'
  const dMonteR = (x: number, y: number, r: number) => { for (let d = 1; d <= r; d++) for (let dy = -d; dy <= d; dy++) for (let dx = -d; dx <= d; dx++) if (Math.max(Math.abs(dx), Math.abs(dy)) === d && esMonte(x + dx, y + dy)) return d; return 99 }
  const BLANDOS = new Set(['grass', 'dirt', 'dirt mud', 'muddy floor', 'sand', 'light swampdirt', 'rocky ground', 'muddy sand'])
  const libreDeBloqueo = (t: any) => t.items.every((i: any) => flags(i.id).bank || esBorde(i.id) || !flags(i.id).unpass)
  const espolones: { x: number; y: number; z: number }[] = []
  for (let y = ay; y <= by; y++) for (let x = ax; x <= bx; x++) {
    if (!propia(x, y) || esMonte(x, y)) continue
    const t = T(x, y)!, b = brochaDe(t)
    if (!b || !BLANDOS.has(b) || !libreDeBloqueo(t)) continue
    if (C.soloRelieve ? false : (dCalzada.get(`${x},${y}`) ?? 99) <= 6 || dConstruido.has(`${x},${y}`)) continue
    const d = dMonteR(x, y, 3), n = nz(x, y, 6, S0 + 120) + nz(x, y, 16, S0 + 121) * 0.5
    if (d === 1 && n > 0.15 || d === 2 && n > 0.45 || d === 3 && n > 0.8) espolones.push({ x, y, z: 7 })
  }
  for (const p of espolones) { mut.setTileItems(p.x, p.y, 7, [{ id: reg.pickRandomItem(gb('mountain')) }]); relieveCambiadas.add(`${p.x},${p.y}`) }
  mut.borderizeSelection(espolones)
  suma('espolones', espolones.length)
  const borde = (x: number, y: number) => [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]].some(([dx, dy]) => !esMonte(x + dx, y + dy))
  for (let y = ay; y <= by; y++) for (let x = ax; x <= bx; x++) {
    if (!propia(x, y)) continue
    const t = T(x, y)!
    if (!t.items.every((i: any) => flags(i.id).bank || esBorde(i.id))) continue
    const r = Math.random()
    if (esMonte(x, y)) {
      const bloque = [[0, 0], [1, 0], [0, 1], [1, 1]]
      if (ROCAS.length && r < 0.03 && bloque.every(([dx, dy]) => propia(x + dx, y + dy) && esMonte(x + dx, y + dy) && !borde(x + dx, y + dy)
          && T(x + dx, y + dy)!.items.every((i: any) => flags(i.id).bank || esBorde(i.id)))) {
        const ids = elegir(ROCAS)
        bloque.forEach(([dx, dy], i) => { mut.addItem(x + dx, y + dy, 7, { id: ids[i] }); relieveCambiadas.add(`${x + dx},${y + dy}`) })
        suma('relieve_rocas_2x2')
      } else if (r < (borde(x, y) ? 0.1 : 0.06)) { poner(x, y, elegir(V.piedras), 'relieve_piedras'); relieveCambiadas.add(`${x},${y}`) }
      else if (r < 0.075) { poner(x, y, elegir(V.musgoPiedra), 'relieve_musgo'); relieveCambiadas.add(`${x},${y}`) }
    } else if (dMonteR(x, y, 2) <= 2) {
      if (r < 0.06) { poner(x, y, elegir(V.piedras), 'relieve_piedras_pie'); relieveCambiadas.add(`${x},${y}`) }
      else if (r < 0.07 && (C.soloRelieve || (dCalzada.get(`${x},${y}`) ?? 99) > 6)) { poner(x, y, elegir(V.muertos), 'relieve_arboles_muertos'); relieveCambiadas.add(`${x},${y}`) }
    }
  }
}

// ── 4. Comprobaciones ─────────────────────────────────────────────────────────────────────────────────────────
const fallos: string[] = []
for (const [k, h] of construido) {
  if (relieveCambiadas.has(k) || (C.soloRelieve && C.relieve && dentroR(C.relieve, ...(k.split(',').map(Number) as P2)) && !T(...(k.split(',').map(Number) as P2))?.zones?.length)) continue
  const [x, y] = k.split(',').map(Number); if (huella(T(x, y)) !== h) fallos.push(`construido cambiado en (${x},${y}): ${h} → ${huella(T(x, y))}`)
}
const pasos = bfs(C.templo)
const despues = pasos.get(`${C.destino[0]},${C.destino[1]}`)
if (despues === undefined) fallos.push(`${C.nombreDestino} inalcanzable`)
else if (despues < antes) fallos.push(`atajo: ${C.nombreDestino} a ${despues} pasos (antes ${antes})`)
let alEste = 0, enLago = 0, alcanzablesNuevas = 0
const LAGO_ADENTRO = (x: number, y: number) => enPoligono(LAGO, x, y) && dLinea([...LAGO, LAGO[0]], x, y) > 30   // el centro del lago (la orilla se deforma hasta ~25)
for (const k of pasos.keys()) {
  const [x, y] = k.split(',').map(Number)
  if (plano.has(k)) alcanzablesNuevas++
  if ((C.espinazo || C.soloRelieve) && y >= C.yNorte && y <= (C.espinazoFin ? C.espinazoFin - 140 : C.ySur + 6) && x > ejeX(y)) alEste++
  if (LAGO_ADENTRO(x, y)) enLago++
}
if (alEste) fallos.push(`${alEste} casillas alcanzables al este de la cresta del Espinazo`)
if (enLago) fallos.push(`${enLago} casillas alcanzables dentro del Lago Gris`)
const nuevos = new Set<number>()
for (const k of plano.keys()) { const t = T(...(k.split(',').map(Number) as P2)); for (const i of t?.items ?? []) if (!usadosAntes.has(i.id)) nuevos.add(i.id) }
const desc = [...nuevos].map(i => `${i}${esBorde(i) ? '(borde)' : ''}`)
if ([...nuevos].some(i => !esBorde(i))) fallos.push(`objetos que el mapa no usaba: ${desc.join(' ')}`)
const controles: Record<string, number | string> = {}
for (const c of C.controles ?? []) {
  const a = pasosAntes.get(`${c.p[0]},${c.p[1]}`), d = pasos.get(`${c.p[0]},${c.p[1]}`)
  controles[c.nombre] = `${a ?? '—'} → ${d ?? '—'}`
  if (c.regla === 'igual' && a !== d) fallos.push(`atajo: ${c.nombre} ${a} → ${d} pasos`)
  if (c.regla === 'inalcanzable' && d !== undefined) fallos.push(`${c.nombre} se alcanza a pie (${d} pasos)`)
  if (c.regla === 'despues_de_destino' && d !== undefined && despues !== undefined && d <= despues) fallos.push(`atajo: ${c.nombre} a ${d} pasos, antes que ${C.nombreDestino} (${despues})`)
}
// Tierras Altas (y < 1262) solo por el Paso del Norte, que cambia de piso: a pie por el piso 7 no debe llegarse a nada nuevo
{
  const norte = (m: Map<string, number>) => [...m.keys()].filter(k => { const [x, y] = k.split(',').map(Number); return y < 1262 && x >= 1300 }).length
  const a = norte(pasosAntes), d = norte(pasos)
  controles['casillas alcanzables en Tierras Altas por el piso 7 (y<1262, x≥1300)'] = `${a} → ${d}`
  if (d > a) fallos.push(`atajo: ${d - a} casillas nuevas alcanzables al norte de la Muralla`)
}
for (const a of C.sinAtajo ?? []) {
  const vistos = new Set<string>([`${a.desde[0]},${a.desde[1]}`]), cola: P2[] = [a.desde]
  let llega: P2 | null = null
  for (let i = 0; i < cola.length && !llega; i++) {
    const [x, y] = cola[i]
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx, ny = y + dy, k = `${nx},${ny}`
      if (nx < a.xMin || vistos.has(k) || !transitable(nx, ny)) continue
      vistos.add(k); cola.push([nx, ny]); if (ny >= a.yMeta) { llega = [nx, ny]; break }
    }
  }
  controles[a.nombre] = llega ? `ATAJO hasta ${llega}` : `cerrado (${vistos.size} casillas exploradas)`
  if (llega) fallos.push(`atajo: ${a.nombre} llega a ${llega}`)
}
console.log(`controles BFS (antes → después): ${JSON.stringify(controles)}`)
const medidas = { [`${C.nombreDestino}_antes`]: antes, [`${C.nombreDestino}_despues`]: despues, casillas_nuevas_alcanzables: alcanzablesNuevas }
console.log(`tramo ${TRAMO}: ${plano.size} casillas pintadas; ${JSON.stringify(cifras)}`)
console.log(`medidas (pasos 4-vecinos desde el templo): ${JSON.stringify(medidas)}`)
if (nuevos.size) console.log(`piezas de borde nuevas en el mapa (las pone el borderize): ${desc.join(' ')}`)
if (fallos.length) { console.error(`FALLOS (${fallos.length}):\n` + fallos.slice(0, 40).join('\n')); process.exit(1) }
map.rawDescriptions = [...map.rawDescriptions, `Vigilia ${MARCA}: terreno del atlas (tools/map-editor/scripts/rellenar_terreno.mts)`]
map.description = map.rawDescriptions.join('')
if (SECO) { console.log('--seco: no se escribe nada'); process.exit(0) }

const OUT = SALIDA ?? DIR
fs.mkdirSync(OUT, { recursive: true })
const consRuta = path.join(DIR, 'construccion.json'), cons = JSON.parse(fs.readFileSync(consRuta, 'utf8'))
cons.terreno = { ...(cons.terreno ?? {}), [TRAMO]: { rect: C.rect, semilla: C.semilla, casillas: plano.size, cifras, medidas } }
if (!SALIDA) {
  const resp = path.join(RAIZ, 'tools/map-editor/data/respaldos'); fs.mkdirSync(resp, { recursive: true })
  const marca = new Date().toISOString().replace(/[:.]/g, '-')
  for (const f of ['vigilia.otbm', 'construccion.json']) fs.copyFileSync(path.join(DIR, f), path.join(resp, `${marca}-TERRENO-${f}`))
  console.log(`respaldo: ${resp}/${marca}-TERRENO-*`)
} else for (const f of fs.readdirSync(DIR).filter(f => f.startsWith('vigilia-') && !f.includes('.bak'))) fs.copyFileSync(path.join(DIR, f), path.join(OUT, f))
fs.writeFileSync(path.join(OUT, 'vigilia.otbm'), await serializeOtbm(map))
fs.writeFileSync(path.join(OUT, 'construccion.json'), JSON.stringify(cons, null, 1))
console.log(`escrito ${path.join(OUT, 'vigilia.otbm')}`)
