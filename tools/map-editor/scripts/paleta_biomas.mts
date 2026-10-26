// Paleta de los biomas del atlas (maps/atlas/isla.json): suelo + vegetación propios por bioma, para que al cruzar de uno
// a otro se NOTE (decisión del usuario, 23-oct). La usan repintar_biomas.mts (mapa) y lamina_biomas.mts (lámina 40×40).
// Todos los objetos existen en appearances del cliente y son fijos (no se pueden coger); los suelos son brochas de
// grounds.xml (YATME/RME), así que el borderize pone sus bordes de transición.
//
//   suelo(b, x, y, c)  → nombre de brocha de suelo        c = { agua: distancia 1..3 al agua (99 = lejos), pozos: si se
//   deco(b, x, y, c, r, s) → id de objeto o null            permiten charcas aquí, libre: si se permite algo que bloquee }
const hash = (x: number, y: number, s: number) => { let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 982451653)) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
export const ruido = (x: number, y: number, esc: number, s: number) => {
  const fx = x / esc, fy = y / esc, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
  const a = hash(x0, y0, s), b = hash(x0 + 1, y0, s), c = hash(x0, y0 + 1, s), d = hash(x0 + 1, y0 + 1, s)
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
}
export const fbm = (x: number, y: number, esc: number, s: number) => 0.6 * ruido(x, y, esc, s) + 0.3 * ruido(x, y, esc / 2.3, s + 7) + 0.1 * ruido(x, y, esc / 5, s + 13)
const S = 900   // semillas propias de la paleta

export type Ctx = { agua: number; pozos: boolean; libre: boolean }
export const AGUA_PALETA = new Set(['sea', 'swamp', 'dark swamp', 'dirty water'])   // no se pisan
export const BIOMAS_PALETA = ['monte', 'brezal', 'bosque', 'ribera', 'aliso', 'carrizal', 'marisma', 'pinar', 'pinar_mixto', 'salinas', 'cienaga', 'ceniza', 'paramo', 'costa',
  // región 4, Costa de las Campanas (construir_costa.mts): la costa de la isla con su paleta propia
  'campanas_playa', 'campanas_rocas', 'campanas_salinas', 'campanas_altos', 'campanas_cornisa', 'campanas_pueblo',
  // región 5, Cicatriz de Vidrio (construir_cicatriz.mts): gris, negro y verde botella con vetas ámbar
  'cicatriz_llanura', 'cicatriz_escoria', 'cicatriz_vidrio', 'cicatriz_hornos', 'cicatriz_cantera', 'cicatriz_pueblo', 'cicatriz_meseta',
  // región 6, Isla de la Raíz Antigua (construir_raiz.mts): selva alta de verde esmeralda y dorado; las Calvas, gris ceniza
  'raiz_ribera', 'raiz_bosque', 'raiz_claros', 'raiz_canada', 'raiz_calvas', 'raiz_pueblo', 'raiz_meseta',
  // región 7, Bóvedas de Micelio (construir_micelio.mts): micelio blanco-violeta y ocre, setas faroles azules y ámbar
  'micelio_fondeadero', 'micelio_llanura', 'micelio_bosque', 'micelio_cantera', 'micelio_crater', 'micelio_pueblo',
  // región 8, Mesetas del Viento Roto (construir_mesetas.mts): estepa roja y ocre, hierba seca, árboles torcidos por el viento
  'mesetas_costa', 'mesetas_llanos', 'mesetas_canon', 'mesetas_meseta', 'mesetas_bateria', 'mesetas_pueblo',
  // región 9, Ruinas de Ardamar (construir_ardamar.mts): el otoño que no termina, hierba dorada y naranja, cipreses, mármol
  'ardamar_costa', 'ardamar_vinedos', 'ardamar_campina', 'ardamar_coto', 'ardamar_arrabales', 'ardamar_colina', 'ardamar_pueblo',
  // región 10, Umbral de Brasa (construir_umbral.mts): basalto negro, tierra oscura, ceniza y grietas de lava; troncos calcinados
  'umbral_playa', 'umbral_llanos', 'umbral_bosque', 'umbral_conclave', 'umbral_escoria', 'umbral_grieta', 'umbral_meseta', 'umbral_pueblo']
// Las Calvas mezclan verde y gris a manchas (la ceniza «avanza»): misma prueba en suelo() y deco()
export const calvaGris = (x: number, y: number) => fbm(x, y, 11, S + 40) > 0.56

export function suelo(b: string, x: number, y: number, c: Ctx): string {
  const n = fbm(x, y, 9, S), g = fbm(x, y, 22, S + 1), m = ruido(x, y, 4, S + 2), pozo = fbm(x, y, 8, S + 3)
  switch (b) {
    case 'brezal': return n < 0.27 ? 'grass' : n > 0.79 ? 'dirt' : 'grass (dried)'
    case 'bosque': return g > 0.56 ? 'forest floor' : 'grass (dark)'
    case 'ribera': return c.agua <= 2 && m > 0.55 ? 'dirt mud' : g > 0.6 ? 'grass (dark)' : 'grass (lush)'
    case 'aliso':
      if (c.pozos && pozo > 0.77) return 'shallow water'
      return g > 0.47 ? 'venore muddy floor' : 'grass (dark)'
    case 'carrizal':
      if (c.pozos && pozo > 0.7) return 'shallow water'
      return g > 0.56 ? 'venore muddy floor' : 'reed'
    case 'marisma':
      if (c.pozos && pozo > 0.58) return 'shallow water'
      return g > 0.6 ? 'reed' : 'muddy floor'
    case 'pinar': return g > 0.58 ? 'snow' : n > 0.8 ? 'dirt' : 'forest floor'
    case 'pinar_mixto': return g < 0.42 ? 'grass (dark)' : 'forest floor'
    case 'salinas':
      if (c.pozos && pozo > 0.76) return 'shallow water'
      return g > 0.6 ? 'white gravel' : 'salt floor'
    case 'ceniza': return g > 0.6 ? 'dark dirt' : 'basalt floor'
    case 'paramo': return g > 0.52 ? 'crystal floor' : n > 0.68 ? 'white gravel' : 'glistening stone floor'
    case 'costa': return g > 0.55 ? 'grass (dried)' : 'grass'
    // Costa de las Campanas: arena con barro en la orilla, roca y arena en las Rocas, sal y grava en las eras, brezal
    // azotado (hierba seca y tierra) en los Altos y roca con hierba seca en la Cornisa (los dos, piso 6)
    case 'campanas_playa': return c.agua <= 1 && m > 0.5 ? 'muddy sand' : n > 0.8 ? 'brown sand' : 'sand'
    case 'campanas_rocas':
      if (c.pozos && pozo > 0.8) return 'shallow water'
      return g > 0.5 ? 'rocky ground' : n > 0.62 ? 'sand' : 'basalt floor'
    case 'campanas_salinas':
      if (c.pozos && pozo > 0.7) return 'shallow water'
      return g > 0.66 ? 'white gravel' : 'salt floor'
    case 'campanas_altos': return g > 0.62 ? 'dirt' : n < 0.3 ? 'grass' : 'grass (dried)'
    case 'campanas_cornisa': return g > 0.5 ? 'rocky ground' : 'grass (dried)'
    case 'campanas_pueblo': return g > 0.6 ? 'sand' : 'grass (dried)'
    // Cicatriz de Vidrio: ceniza gris fría (Llanura), escoria negra (Escoriales), vidrio verde botella con costras
    // claras (la Cicatriz), piedra oscura con vetas rojizas (Hornos Muertos), roca volcánica y ámbar (Cantera)
    case 'cicatriz_llanura': return g > 0.55 ? 'rock soil' : n > 0.7 ? 'basalt floor' : 'rocky ground'
    case 'cicatriz_escoria': return g > 0.6 ? 'dark scaled ground' : n > 0.7 ? 'basalt floor' : 'dark stone floor'
    case 'cicatriz_vidrio': return n > 0.72 || m > 0.86 ? 'crystal floor' : 'crystal glass floor'
    case 'cicatriz_hornos': return g > 0.55 ? 'dark stone floor' : n > 0.7 ? 'rocky red floor' : 'basalt floor'
    case 'cicatriz_cantera': return g > 0.5 ? 'rocky red floor' : n > 0.66 ? 'stony floor' : 'basalt floor'
    case 'cicatriz_pueblo': return g > 0.6 ? 'basalt floor' : 'dark stone floor'
    case 'cicatriz_meseta': return g > 0.55 ? 'basalt floor' : 'dark stone floor'
    // Isla de la Raíz Antigua: playa de raíces, hierba de la selva con musgo, claros de hierba alta, cañada húmeda y
    // las Calvas (manchas de grava gris y basalto entre hierba seca)
    case 'raiz_ribera': return c.agua <= 2 ? (m > 0.55 ? 'muddy sand' : 'sand') : g > 0.6 ? 'grass (lush)' : 'grass (jungle)'
    case 'raiz_bosque': return g > 0.6 ? 'mossy floor' : n > 0.78 ? 'jungle dirt' : 'grass (jungle)'
    case 'raiz_claros': return g > 0.62 ? 'grass (jungle)' : 'grass (lush)'
    case 'raiz_canada': return g > 0.55 ? 'mossy floor' : 'grass (jungle)'
    case 'raiz_calvas': return calvaGris(x, y) ? (n > 0.6 ? 'basalt floor' : 'white gravel') : (g > 0.5 ? 'grass (dried)' : 'grass (lush)')
    case 'raiz_pueblo': return g > 0.65 ? 'grass (jungle)' : 'grass (lush)'
    case 'raiz_meseta': return g > 0.5 ? 'mossy floor' : 'grass (jungle)'
    // Bóvedas de Micelio: sin verde de bosque, sin hielo, sin vidrio (plano región 7 §6)
    case 'micelio_fondeadero': return c.agua <= 2 ? (m > 0.55 ? 'muddy sand' : 'sand') : g > 0.58 ? 'mold floor' : n > 0.7 ? 'white gravel' : 'dirt'
    case 'micelio_llanura': return g > 0.62 ? 'mushroom sponge' : n > 0.8 ? 'dirt' : 'mold floor'
    case 'micelio_bosque': return g > 0.5 ? 'mushroom sponge' : n > 0.72 ? 'mold floor' : 'dirt'
    case 'micelio_cantera': return g > 0.55 ? 'white gravel' : n > 0.66 ? 'basalt floor' : 'dirt'
    case 'micelio_crater': return g > 0.45 ? 'mushroom sponge' : 'mold floor'
    case 'micelio_pueblo': return g > 0.6 ? 'mold floor' : 'dirt'
    // Mesetas del Viento Roto: sin verde de bosque, sin nieve, sin setas (plano región 8 §6)
    case 'mesetas_costa': return c.agua <= 2 ? (m > 0.5 ? 'dark sand' : 'brown sand') : g > 0.6 ? 'rocky ground' : n > 0.7 ? 'dry earth' : 'grass (dried)'
    case 'mesetas_llanos': return g > 0.64 ? 'dry earth' : n > 0.78 ? 'rocky red floor' : 'grass (dried)'
    case 'mesetas_canon': return g > 0.5 ? 'rocky red floor' : n > 0.66 ? 'dry earth' : 'rocky ground'
    case 'mesetas_meseta': return g > 0.58 ? 'rocky red floor' : n > 0.74 ? 'dry earth' : 'grass (dried)'
    case 'mesetas_bateria': return g > 0.45 ? 'rocky red floor' : n > 0.6 ? 'rocky ground' : 'dry earth'
    case 'mesetas_pueblo': return g > 0.6 ? 'dry earth' : 'grass (dried)'
    // Ruinas de Ardamar: sin verde de bosque, sin nieve, sin setas, sin vidrio, sin estepa roja (plano región 9 §6)
    case 'ardamar_costa': return c.agua <= 2 ? (m > 0.5 ? 'dark sand' : 'brown sand') : g > 0.6 ? 'krailos dirt' : n > 0.66 ? 'krailos yellow' : 'grass (krailos)'
    case 'ardamar_vinedos': return g > 0.58 ? 'krailos dirt' : n > 0.7 ? 'krailos orange' : 'grass (krailos)'
    case 'ardamar_campina': return g > 0.6 ? 'krailos orange' : n > 0.8 ? 'krailos dirt' : 'krailos yellow'
    case 'ardamar_coto': return g > 0.5 ? 'krailos orange' : n > 0.72 ? 'krailos yellow' : 'grass (krailos)'
    case 'ardamar_arrabales': return g > 0.62 ? 'krailos dirt' : n > 0.7 ? 'krailos orange' : 'grass (krailos)'
    case 'ardamar_colina': return g > 0.55 ? 'krailos orange' : n > 0.75 ? 'krailos dirt' : 'krailos yellow'
    case 'ardamar_pueblo': return g > 0.6 ? 'krailos yellow' : 'grass (krailos)'
    case 'cienaga':   // agua oscura con islotes de barro negro (los islotes no deben unirse: lo comprueba el BFS)
      if (pozo > 0.74 && n > 0.5) return 'darkest mud'
      return g > 0.5 ? 'dirty water' : 'dark swamp'
    // Umbral de Brasa: sin verde, sin nieve, sin setas, sin vidrio, sin otoño (plano región 10 §6). Más negro que la Cicatriz
    // (que es gris): tierra oscura y basalto, ceniza a manchas, roca rojiza junto a la lava
    case 'umbral_playa': return c.agua <= 2 ? (m > 0.5 ? 'dark sand' : 'new dark sand floor') : g > 0.6 ? 'basalt floor' : 'dark sand'
    case 'umbral_llanos': return g > 0.62 ? 'basalt floor' : n > 0.74 ? 'rock soil' : 'dark dirt'
    case 'umbral_bosque': return g > 0.55 ? 'earth ground' : n > 0.7 ? 'rock soil' : 'dark dirt'
    case 'umbral_conclave': return g > 0.6 ? 'rocky red floor' : n > 0.7 ? 'basalt floor' : 'dark dirt'
    case 'umbral_escoria': return g > 0.55 ? 'basalt floor' : n > 0.66 ? 'rocky red floor' : 'dark stone floor'
    case 'umbral_grieta': return g > 0.45 ? 'rocky red floor' : n > 0.6 ? 'basalt floor' : 'dark stone floor'
    case 'umbral_meseta': return g > 0.58 ? 'basalt floor' : n > 0.74 ? 'slate floor 1' : 'dark stone floor'
    case 'umbral_pueblo': return g > 0.6 ? 'basalt floor' : 'dark dirt'
    default: return n > 0.74 ? 'dirt' : 'grass'   // monte
  }
}

const L = {
  frondosos: [3621, 3622, 3615, 3617, 3619], abetos: [3614, 3682], pinos: [7024, 3626, 3614], nevados: [7023, 3609],
  sauces: [3616], alisos: [5391, 5392, 5394, 5396, 5398], secos: [5393, 5395, 5397], muertos: [958, 3627, 3628, 3634],
  arbustos: [3681], matasSecas: [3698], moradas: [38027, 38028, 30426], tinta: [30425], helechos: [18866, 18867, 18868, 18869, 18870, 18871, 18872, 18873, 18874],
  helechosGrandes: [3751, 3754], setas: [15121, 15122, 15123], matas: [21935, 6217, 6218, 6215], musgo: [4579], piedras: [1855, 1857, 1858, 1856],
  juncos: [30624, 30623], canas: [3688], nenufares: [38059, 38060], sal: [25356, 25357, 25358, 25359], raices: [38331, 38332, 38333, 38334, 38335, 38336, 38337, 38338, 38339, 38340],
  raicesGordas: [18558, 16384], huesos: [10336, 20179], cenizas: [2140], piedraOscura: [17679],
  conchas: [5679, 5680, 5681, 5682], percebes: [17881, 17882, 17883], algas: [5420], redes: [2746, 2747, 2748, 2749],
  cristales: [14952, 14958], cristalesSueltos: [39484, 39485, 39486, 39487, 39488, 15846, 15847, 15848, 15849], cristalGrande: [14951], grietas: [43902],
  // Isla de la Raíz Antigua
  jungla: [3742, 3743, 3744, 5155, 5156], abdendriel: [18442, 18443, 18444, 18445], plantasJungla: [3747, 3748, 3749, 3750, 3751, 3870],
  paraguas: [3755, 3756, 3757, 3759, 3760], floresJungla: [3752, 3753, 3871, 3872, 3880, 3895], perla: [3900, 3901], bambu: [3761, 3762],
  helechoJungla: [3745, 3746, 3754], hierbaAlta: [3695], raicitas: [19375, 19376, 19377, 19378], lianas: [6219, 6220, 6221, 6222, 6223, 6224],
  // Bóvedas de Micelio: setas pequeñas (se pisan), setas grandes (no se pisan), setas faroles (luz azul y ámbar), esporas
  setasPeq: [15121, 15122, 15123, 3918, 3919], setasGrandes: [3903, 3904, 3905, 15130, 15131, 15133, 15134, 15136, 15124, 15125, 9894, 9896],
  setasLuz: [15127, 15128, 3908, 3909, 3910, 3911], esporas: [15705, 15706, 15707, 15708],
  // Mesetas del Viento Roto: árboles muertos y torcidos por el viento, tocones, matorral seco
  torcidos: [7969, 7970], viento: [25476, 25477, 25478, 25479, 25480], tocones: [7957, 7958, 7959, 7960, 7961, 7962, 7963], rattle: [9960, 9961],
  // Ruinas de Ardamar: cipreses, árboles de hoja roja, hojarasca, trigo seco, cepas muertas, estatuas y columnas caídas
  cipreses: [20101, 20102, 20116, 20117], cipresesOscuros: [19671, 19675, 19676, 19677, 19689, 19690, 19716, 19692], otono: [9995], otonoSeco: [9996],
  rojizas: [9813, 9814], hojarasca: [11772, 11775, 11778, 11781], trigo: [3651, 3652, 3653], cepas: [3698, 958], estatuas: [2062], columnas: [28008, 28010],
  // Umbral de Brasa: troncos calcinados, ceniza, grietas pequeñas de lava (no se pisan, son el «carbón vivo» del suelo)
  calcinados: [3627, 3628, 3634, 958], ceniza2: [2140, 3134], lavitas: [5820, 5841, 5843],
}
// los huesos sueltos 6394-6400 y las grietas 6284/6285 son piezas de muro (validar_orientacion los toma por muros mal puestos)
export const OBJETOS_PALETA = [...new Set(Object.values(L).flat())]
const el = (l: number[], r: number) => l[Math.floor(r * 997) % l.length]

// r: azar 0..1 de la casilla; s: suelo ya elegido. Devuelve el objeto (o null).
export function deco(b: string, x: number, y: number, c: Ctx, r: number, s: string): number | null {
  const mancha = fbm(x, y, 13, S + 10), claro = ruido(x, y, 5, S + 11), flor = ruido(x, y, 6, S + 12)
  const enMancha = mancha > 0.55 && claro > 0.22
  const t = (p: number) => { const ok = r < p; r = ok ? r / p : (r - p) / (1 - p); return ok }   // sorteos encadenados
  if (s === 'shallow water') return t(0.18) ? el(L.nenufares, r) : c.libre && t(0.06) ? el(L.juncos, r) : null
  if (s === 'dirty water' || s === 'dark swamp') return t(0.06) ? el(L.raices, r) : t(0.012) && c.libre ? el(L.raicesGordas, r) : null
  switch (b) {
    case 'brezal':
      if (c.libre && t(enMancha ? 0.03 : 0.004)) return el(L.abetos, r)
      if (c.libre && t(mancha > 0.45 ? 0.07 : 0.02)) return el(L.matasSecas, r)
      if (flor > 0.55 && t(0.3)) return el(L.moradas, r)
      if (c.libre && t(0.01)) return el(L.tinta, r)
      if (t(0.03)) return el(L.piedras, r)
      return t(0.12) ? el(L.matas, r) : null
    case 'bosque': case 'ribera': {
      const p = b === 'bosque' ? 0.42 : 0.3
      if (c.libre && t(enMancha ? p : 0.02)) return b === 'ribera' && c.agua <= 3 && r < 0.6 ? el(L.sauces, r) : el(L.frondosos, r)
      if (c.libre && b === 'ribera' && c.agua <= 2 && t(0.12)) return el(L.juncos, r)
      if (t(enMancha ? 0.16 : 0.06)) return el(L.helechos, r)
      if (c.libre && t(0.015)) return el(L.helechosGrandes, r)
      if (t(enMancha ? 0.06 : 0.015)) return el(L.setas, r)
      return t(0.1) ? el(L.matas, r) : null
    }
    case 'aliso':
      if (c.libre && t(enMancha ? 0.28 : 0.02)) return c.agua <= 3 || r < 0.4 ? el(L.sauces, r) : el(L.alisos, r)
      if (c.libre && t(c.agua <= 2 ? 0.2 : 0.05)) return el(L.juncos, r)
      if (t(0.05)) return el(L.canas, r)
      return t(0.12) ? el([...L.musgo, ...L.helechos], r) : null
    case 'carrizal': case 'marisma':
      if (c.libre && t(b === 'carrizal' ? 0.3 : 0.18)) return el(L.juncos, r)
      if (c.libre && t(0.01)) return el(L.secos, r)
      if (t(0.06)) return el(L.canas, r)
      return t(0.06) ? el(L.musgo, r) : null
    case 'pinar': case 'pinar_mixto':
      if (c.libre && t(enMancha ? 0.4 : 0.03)) return s === 'snow' ? el(L.nevados, r) : b === 'pinar_mixto' && r < 0.35 ? el(L.frondosos, r) : el(L.pinos, r)
      if (t(0.06)) return el(L.piedras, r)
      return t(0.05) ? el(L.musgo, r) : null
    case 'salinas':
      if (t(0.05)) return el(L.sal, r)
      return t(0.02) ? el(L.piedras, r) : null
    case 'cienaga':   // islote de barro negro
      if (c.libre && t(0.18)) return el(L.muertos, r)
      if (c.libre && t(0.05)) return el(L.raicesGordas, r)
      return t(0.15) ? el(L.raices, r) : null
    case 'ceniza':
      if (c.libre && t(0.022)) return el(L.muertos, r)
      if (c.libre && t(0.012)) return el(L.huesos, r)
      if (t(0.07)) return el(L.cenizas, r)
      if (c.libre && t(0.008)) return el(L.piedraOscura, r)
      return t(0.04) ? el(L.piedras, r) : null
    case 'paramo':
      if (c.libre && t(0.007)) return el(L.cristalGrande, r)
      if (t(0.05)) return el(L.cristales, r)
      if (t(0.05)) return el(L.cristalesSueltos, r)
      return t(0.045) ? el(L.grietas, r) : null
    case 'costa':
      if (c.libre && t(enMancha ? 0.1 : 0.006)) return el(L.abetos, r)
      if (c.libre && t(0.04)) return el(L.arbustos, r)
      if (t(0.05)) return el(L.piedras, r)
      return t(0.12) ? el(L.matas, r) : null
    case 'campanas_playa':
      if (c.agua <= 2 && t(0.06)) return el(L.conchas, r)
      if (c.libre && c.agua <= 1 && t(0.03)) return el(L.algas, r)
      if (t(0.03)) return el(L.percebes, r)
      return t(0.03) ? el(L.piedras, r) : null
    case 'campanas_rocas':
      if (c.agua <= 2 && t(0.08)) return el(L.percebes, r)
      if (c.libre && t(0.02)) return el(L.algas, r)
      if (t(0.08)) return el(L.piedras, r)
      return t(0.03) ? el(L.conchas, r) : null
    case 'campanas_salinas':
      if (t(0.07)) return el(L.sal, r)
      return t(0.015) ? el(L.piedras, r) : null
    case 'campanas_altos':
      if (c.libre && t(enMancha ? 0.06 : 0.01)) return el(L.matasSecas, r)
      if (c.libre && t(0.008)) return el(L.arbustos, r)
      if (flor > 0.6 && t(0.2)) return el(L.moradas, r)
      if (t(0.05)) return el(L.piedras, r)
      return t(0.12) ? el(L.matas, r) : null
    case 'campanas_cornisa':
      if (c.libre && t(0.02)) return el(L.matasSecas, r)
      if (t(0.09)) return el(L.piedras, r)
      return t(0.08) ? el(L.matas, r) : null
    case 'campanas_pueblo':
      return t(0.04) ? el(L.matas, r) : t(0.02) ? el(L.conchas, r) : null
    case 'cicatriz_llanura':
      if (c.libre && t(0.012)) return el(L.muertos, r)
      if (c.libre && t(0.01)) return el(L.huesos, r)
      if (t(0.08)) return el(L.cenizas, r)
      return t(0.04) ? el(L.piedras, r) : null
    case 'cicatriz_escoria': case 'cicatriz_meseta':
      if (c.libre && t(0.012)) return el(L.piedraOscura, r)
      if (t(0.06)) return el(L.cenizas, r)
      if (t(0.05)) return el(L.piedras, r)
      return t(0.02) ? el(L.grietas, r) : null
    case 'cicatriz_vidrio':
      if (c.libre && t(0.006)) return el(L.cristalGrande, r)
      if (t(0.06)) return el(L.cristales, r)
      if (t(0.06)) return el(L.cristalesSueltos, r)
      return t(0.05) ? el(L.grietas, r) : null
    case 'cicatriz_hornos':
      if (t(0.05)) return el(L.cenizas, r)
      if (t(0.04)) return el(L.piedras, r)
      if (c.libre && t(0.006)) return el(L.piedraOscura, r)
      return t(0.03) ? el(L.cristalesSueltos, r) : null
    case 'cicatriz_cantera':
      if (t(0.07)) return el(L.piedras, r)
      if (c.libre && t(0.01)) return el(L.piedraOscura, r)
      return t(0.03) ? el(L.grietas, r) : null
    case 'cicatriz_pueblo':
      return t(0.03) ? el(L.cenizas, r) : t(0.02) ? el(L.piedras, r) : null
    case 'raiz_ribera':
      if (c.agua <= 2) return t(0.08) ? el(L.raices, r) : t(0.03) ? el(L.conchas, r) : null
      if (c.libre && t(enMancha ? 0.12 : 0.02)) return el(L.jungla, r)
      if (c.libre && t(0.05)) return el(L.plantasJungla, r)
      if (t(0.1)) return el([...L.raicitas, ...L.lianas], r)
      return t(0.08) ? el(L.helechos, r) : null
    case 'raiz_bosque':   // los Mil Troncos: selva cerrada con claros de luz
      if (c.libre && t(enMancha ? 0.32 : 0.05)) return r < 0.45 ? el(L.abdendriel, r) : el(L.jungla, r)
      if (c.libre && t(0.06)) return el([...L.plantasJungla, ...L.paraguas, ...L.helechoJungla], r)
      if (t(enMancha ? 0.18 : 0.08)) return el([...L.helechos, ...L.lianas], r)
      if (t(0.05)) return el(L.raicitas, r)
      return t(0.06) ? el(L.musgo, r) : null
    case 'raiz_claros':
      if (c.libre && t(enMancha ? 0.1 : 0.008)) return el(L.abdendriel, r)
      if (c.libre && flor > 0.55 && t(0.12)) return el([...L.floresJungla, ...L.perla], r)
      if (flor > 0.5 && t(0.2)) return el(L.moradas, r)
      if (t(0.12)) return el([...L.hierbaAlta, ...L.matas], r)
      return t(0.04) ? el(L.helechos, r) : null
    case 'raiz_canada': case 'raiz_meseta':
      if (c.libre && t(enMancha ? 0.16 : 0.02)) return r < 0.5 ? el(L.jungla, r) : el(L.bambu, r)
      if (c.libre && t(0.05)) return el([...L.helechoJungla, ...L.paraguas], r)
      if (t(0.12)) return el([...L.helechos, ...L.raicitas], r)
      return t(0.05) ? el(L.piedras, r) : null
    case 'raiz_calvas':
      if (calvaGris(x, y)) {   // ceniza: troncos secos y blancos, juramentos rotos
        if (c.libre && t(0.03)) return el(L.muertos, r)
        if (t(0.08)) return el(L.cenizas, r)
        if (c.libre && t(0.008)) return el(L.huesos, r)
        return t(0.04) ? el(L.piedras, r) : null
      }
      if (c.libre && t(enMancha ? 0.18 : 0.02)) return el(L.abdendriel, r)
      if (t(0.1)) return el([...L.helechos, ...L.raicitas], r)
      return t(0.06) ? el(L.matas, r) : null
    case 'raiz_pueblo':
      if (flor > 0.6 && t(0.15)) return el(L.moradas, r)
      return t(0.04) ? el([...L.helechos, ...L.raicitas], r) : null
    case 'micelio_fondeadero':
      if (c.agua <= 2) return t(0.06) ? el([...L.conchas, ...L.esporas], r) : null
      if (c.libre && t(enMancha ? 0.08 : 0.012)) return el(L.setasGrandes, r)
      if (c.libre && t(0.006)) return el(L.setasLuz, r)
      return t(0.08) ? el([...L.setasPeq, ...L.esporas], r) : null
    case 'micelio_llanura':   // alfombra de micelio: setas sueltas, esporas, huesos
      if (c.libre && t(enMancha ? 0.06 : 0.008)) return el(L.setasGrandes, r)
      if (c.libre && t(0.006)) return el(L.setasLuz, r)
      if (t(0.1)) return el([...L.setasPeq, ...L.esporas], r)
      return t(0.006) ? el(L.huesos, r) : null
    case 'micelio_bosque':   // bajo las setas altas: setas grandes apretadas, faroles en los claros
      if (c.libre && t(enMancha ? 0.24 : 0.03)) return el(L.setasGrandes, r)
      if (c.libre && t(0.012)) return el(L.setasLuz, r)
      return t(0.14) ? el([...L.setasPeq, ...L.esporas], r) : null
    case 'micelio_cantera':   // piedra pálida tallada, pocas setas
      if (c.libre && t(0.03)) return el([...L.piedraOscura, ...L.setasGrandes], r)
      if (t(0.07)) return el(L.piedras, r)
      return t(0.03) ? el(L.setasPeq, r) : null
    case 'micelio_crater':   // la zona más luminosa
      if (c.libre && t(0.03)) return el(L.setasLuz, r)
      if (c.libre && t(enMancha ? 0.06 : 0.01)) return el(L.setasGrandes, r)
      return t(0.12) ? el([...L.setasPeq, ...L.esporas], r) : null
    case 'micelio_pueblo':
      return t(0.04) ? el([...L.setasPeq, ...L.esporas], r) : null
    case 'mesetas_costa':   // guijarros, conchas y algo de matorral; casi nada que bloquee (la orilla se cruza)
      if (c.agua <= 2) return t(0.05) ? el([...L.conchas, ...L.piedras], r) : null
      if (c.libre && t(enMancha ? 0.03 : 0.004)) return el(L.torcidos, r)
      if (c.libre && t(0.02)) return el(L.matasSecas, r)
      if (t(0.04)) return el([...L.matas, ...L.piedras], r)
      return t(0.008) ? el(L.huesos, r) : null
    case 'mesetas_llanos':   // estepa: matas secas, algún árbol del viento suelto, tocones y huesos
      if (c.libre && t(enMancha ? 0.035 : 0.005)) return el([...L.viento, ...L.torcidos], r)
      if (c.libre && t(0.012)) return el(L.rattle, r)
      if (c.libre && t(0.03)) return el([...L.matasSecas, ...L.tocones], r)
      if (t(0.08)) return el([...L.matas, ...L.piedras], r)
      return t(0.006) ? el(L.huesos, r) : null
    case 'mesetas_canon':   // pasillos de roca: piedras, poco verde
      if (t(0.08)) return el(L.piedras, r)
      return t(0.03) ? el(L.matas, r) : null
    case 'mesetas_meseta':   // la planicie alta: viento, árboles torcidos en grupos, matas
      if (c.libre && t(enMancha ? 0.06 : 0.006)) return el([...L.torcidos, ...L.viento], r)
      if (c.libre && t(0.025)) return el([...L.matasSecas, ...L.tocones], r)
      if (t(0.08)) return el([...L.matas, ...L.piedras], r)
      return t(0.005) ? el(L.huesos, r) : null
    case 'mesetas_bateria':   // alrededor de la fortaleza: cascotes, huesos, casi nada vivo
      if (t(0.06)) return el([...L.piedras, ...L.huesos], r)
      return t(0.02) ? el(L.matas, r) : null
    case 'mesetas_pueblo':
      return t(0.03) ? el(L.matas, r) : null
    case 'ardamar_costa':   // arena oscura, conchas, alguna hoja que llega del interior
      if (c.agua <= 2) return t(0.05) ? el([...L.conchas, ...L.piedras], r) : null
      if (c.libre && t(enMancha ? 0.02 : 0.003)) return el(L.cipreses, r)
      if (t(0.04)) return el([...L.hojarasca, ...L.matas], r)
      return t(0.02) ? el(L.piedras, r) : null
    case 'ardamar_vinedos':   // cepas secas en hileras (la mancha), trigo seco, algún árbol rojo
      if (c.libre && (y % 4 === 0) && t(enMancha ? 0.45 : 0.06)) return el(L.cepas, r)
      if (c.libre && t(0.006)) return el(L.otono, r)
      if (t(0.06)) return el([...L.hojarasca, ...L.trigo], r)
      return t(0.03) ? el(L.piedras, r) : null
    case 'ardamar_campina':   // hierba dorada, cipreses en hilera, árboles rojos sueltos, estatuas caídas
      if (c.libre && (x % 7 === 0) && t(enMancha ? 0.5 : 0.04)) return el(L.cipreses, r)
      if (c.libre && t(enMancha ? 0.03 : 0.006)) return el(L.otono, r)
      if (c.libre && t(0.0025)) return el([...L.estatuas, ...L.columnas], r)
      if (c.libre && t(0.012)) return el(L.rojizas, r)
      if (t(0.1)) return el([...L.hojarasca, ...L.trigo, ...L.matas], r)
      return t(0.015) ? el(L.piedras, r) : null
    case 'ardamar_coto':   // el coto de caza: cipreses oscuros y árboles rojos apretados, claros de hojarasca
      if (c.libre && t(enMancha ? 0.36 : 0.05)) return r < 0.55 ? el(L.cipresesOscuros, r) : r < 0.85 ? el(L.otono, r) : el(L.otonoSeco, r)
      if (c.libre && t(0.03)) return el(L.rojizas, r)
      if (t(0.16)) return el([...L.hojarasca, ...L.matas], r)
      return t(0.01) ? el(L.huesos, r) : null
    case 'ardamar_arrabales':   // casas caídas: cascotes, columnas, estatuas, poco verde
      if (c.libre && t(0.006)) return el([...L.estatuas, ...L.columnas], r)
      if (c.libre && t(0.008)) return el(L.otonoSeco, r)
      if (t(0.08)) return el([...L.piedras, ...L.hojarasca], r)
      return t(0.006) ? el(L.huesos, r) : null
    case 'ardamar_colina':   // la Ciudad Alta: hojarasca sobre la losa, cipreses de jardín, estatuas
      if (c.libre && t(enMancha ? 0.04 : 0.006)) return el(L.cipreses, r)
      if (c.libre && t(0.004)) return el([...L.estatuas, ...L.columnas], r)
      if (t(0.12)) return el(L.hojarasca, r)
      return t(0.03) ? el(L.piedras, r) : null
    case 'ardamar_pueblo':
      return t(0.05) ? el(L.hojarasca, r) : null
    case 'umbral_playa':   // arena negra, barcas quemadas aparte (las pone el constructor), conchas y piedras
      if (c.agua <= 2) return t(0.04) ? el([...L.conchas, ...L.piedras], r) : null
      if (t(0.04)) return el(L.ceniza2, r)
      return t(0.03) ? el(L.piedras, r) : null
    case 'umbral_llanos':   // ceniza a manchas, piedra oscura, algún tronco calcinado
      if (c.libre && t(enMancha ? 0.02 : 0.004)) return el(L.calcinados, r)
      if (c.libre && t(0.006)) return el(L.piedraOscura, r)
      if (t(enMancha ? 0.12 : 0.05)) return el(L.ceniza2, r)
      return t(0.03) ? el(L.piedras, r) : null
    case 'umbral_bosque':   // el bosque que ardió: troncos negros apretados, ceniza, huesos
      if (c.libre && t(enMancha ? 0.34 : 0.05)) return el(L.calcinados, r)
      if (t(0.12)) return el(L.ceniza2, r)
      if (c.libre && t(0.01)) return el(L.huesos, r)
      return t(0.02) ? el(L.piedras, r) : null
    case 'umbral_conclave':   // las sendas: piedra, ceniza, poco más
      if (c.libre && t(0.008)) return el(L.piedraOscura, r)
      if (t(0.06)) return el([...L.ceniza2, ...L.piedras], r)
      return t(0.006) ? el(L.huesos, r) : null
    case 'umbral_escoria':   // escoria: rocas, grietas de lava, ceniza
      if (c.libre && t(enMancha ? 0.03 : 0.008)) return el(L.piedraOscura, r)
      if (t(enMancha ? 0.05 : 0.02)) return el(L.lavitas, r)
      if (t(0.06)) return el([...L.ceniza2, ...L.piedras], r)
      return null
    case 'umbral_grieta':   // los labios de la grieta: grietas de lava, ceniza gris
      if (t(0.06)) return el(L.lavitas, r)
      if (t(0.08)) return el(L.ceniza2, r)
      return t(0.02) ? el(L.piedras, r) : null
    case 'umbral_meseta':   // la meseta de basalto: roca, ceniza, troncos sueltos
      if (c.libre && t(enMancha ? 0.03 : 0.006)) return el([...L.piedraOscura, ...L.calcinados], r)
      if (t(0.07)) return el([...L.ceniza2, ...L.piedras], r)
      return t(0.01) ? el(L.lavitas, r) : null
    case 'umbral_pueblo':
      return t(0.03) ? el(L.ceniza2, r) : null
    default:   // monte
      if (c.libre && t(enMancha ? 0.22 : 0.012)) return r < 0.7 ? el(L.frondosos, r) : el(L.abetos, r)
      if (c.libre && t(enMancha || mancha > 0.48 ? 0.05 : 0.01)) return el(L.arbustos, r)
      return t(0.18) ? el(L.matas, r) : null
  }
}
