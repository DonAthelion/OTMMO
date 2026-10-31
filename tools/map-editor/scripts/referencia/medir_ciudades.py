#!/usr/bin/env python3
"""Mide TODAS las ciudades del mapa global de Tibia (otservbr.otbm volcado por descargar.sh) y escribe las reglas.

  python3 -I tools/map-editor/scripts/referencia/medir_ciudades.py [Ciudad ...]

Salida: tools/map-editor/kit/reglas-tibia.json (solo cifras e ids de objeto; ningún trazado del mapa).

Por ciudad (caja = casas de su townid, percentiles 3-97 + 18 casillas; sin casas: templo ± 55), en el piso del templo:
- calle = casilla pisable, sin techo encima, fuera de casa, a ≤ 6 de un edificio; edificio = casilla con techo (hay
  casilla en z-1) o de casa. Ancho de calle en el eje (como anchos.py de la nota reglas-ciudades-cuevas).
- manzanas = componentes de edificio (8-vecinos); casas: tamaño (xml), pisos por casa, camas.
- paleta: suelos de calle, suelos interiores, muros, tejados (suelo en z-1 sobre edificio + objetos «roof»), vegetación.
- mobiliario urbano por categoría: cuántos por 100 casillas de calle, junto a muro/puerta, y distancias
  (farola más cercana desde cada casilla de calle; buzón más cercano desde cada puerta de casa, en pasos BFS).
- salas interiores (componentes de interior entre muros, sin puertas) clasificadas por su contenido (templo, depósito,
  banco, tienda, taberna, herrería, dormitorio, cocina, biblioteca…): objetos por casilla y frecuencia de cada categoría.
- forma: casillas por piso (alturas, subsuelo), agua, arena, nieve, hierba, selva.
"""
import collections, json, re, sys
from collections import deque
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from scipy import ndimage as ndi
import tibia, render, mundo

OUT = Path(__file__).resolve().parents[2] / 'kit/reglas-tibia.json'
# --mapa DIR_VOLCADO CASAS.xml SALIDA.json: mide un mapa propio con las mismas reglas (p. ej. Vigilia de hoy)
PROPIO = '--mapa' in sys.argv
if PROPIO:
    i = sys.argv.index('--mapa'); tibia.DUMP = Path(sys.argv[i + 1]); _casas = Path(sys.argv[i + 2]); OUT = Path(sys.argv[i + 3])
    del sys.argv[i:i + 4]
T = tibia.tiles(); APP = render.load_app(); NAMES, FC, EX = tibia.items_xml()
if PROPIO:
    import xml.etree.ElementTree as _ET
    HOUSES = [dict(h.attrib) for h in _ET.parse(_casas).getroot()]; NPCS = []
else:
    HOUSES = mundo.houses(); NPCS = mundo.npcs()
TOWNS = {}
for l in open(tibia.DUMP / 'towns.tsv'):
    p = l.rstrip('\n').split('\t')
    if p[0] == 'town': TOWNS[p[2]] = (int(p[1]), int(p[3]), int(p[4]), int(p[5]))
FUERA = {'Dawnport Tutorial', 'Island of Destiny'}

# ---------- categorías por nombre (items.xml del servidor = mismos ids 15.25) ----------
CAT = [  # (clave, regex sobre el nombre) — el primer acierto gana
    ('buzon', r'^(ornate )?mailbox$'), ('farola', r'^street lamp$|lamp ?post|^lantern post'),
    ('antorcha_pared', r'wall torch|torch bearer|wall lamp'), ('lampara', r'\blamp\b|candelabrum|candlestick|chandelier|lantern'),
    ('cartel', r'^(street |advertisement |warning )?sign$|signpost|^notice board|blackboard'),
    ('fuente', r'fountain'), ('pozo', r'^(draw |marble |large |antic )?well$'),
    ('banco_asiento', r'^(venorean |knightly )?bench$'), ('silla', r'chair|throne|stool|sofa'), ('mesa', r'\btable\b'),
    ('barril', r'barrel|keg|cask'), ('caja', r'^(old |supply |food |weapons |marked )?crate$|^box$|^chest$|trunk'),
    ('flores', r'flower|blossom|^(potted|pot of)|plant$|^flowerpot|tulip|rose\b|lily|sunflower|petunia|bonsai|^christmas tree'),
    ('arbol', r'\b(tree|fir|beech|willow|poplar|sycamore|pine|maple|birch|palm|cypress|mangrove|bamboo)\b'),
    ('arbusto', r'\bbush\b|shrub|hedge|fern|reed'),
    ('estatua', r'statue|bust\b|monument|obelisk'), ('estandarte', r'banner|flag|tapestry'),
    ('mostrador', r'^counter$|^(market )?stand$|stall|^shop counter|vendor'), ('cama', r'(^| )bed$|^bed |bunk'),
    ('armario', r'wardrobe|cupboard|dresser|drawers|cabinet|chest of drawers'), ('estanteria', r'bookcase|shelf|shelves|rack'),
    ('chimenea', r'fireplace|chimney'), ('horno', r'^oven|stove|kitchen'), ('alfombra', r'carpet|rug\b|^mat$'),
    ('cuadro', r'painting|picture|portrait|mirror'), ('yunque', r'anvil|forge$|smelter|grindstone|bellows'),
    ('altar', r'altar|\bpew|prayer|incense|holy water|offering'), ('deposito', r'^locker$|^depot (chest|box)'),
    ('libro', r'^book|scroll|parchment|inkwell'), ('cofre_valor', r'^(golden |treasure )?chest$|coin|safe'),
    ('ancla_barco', r'anchor|hawser|bollard|rope|net$|fishing|oar|boat|buoy'), ('valla', r'fence|railing|bollard'),
    ('cubo_basura', r'dustbin|trash'), ('maceta', r'^(empty )?flower pot|bowl of|flower bowl|basin with'),
    ('herramienta', r'hammer|saw|pick|shovel|scythe|pitchfork|axe$|hoe'), ('cuerpo', r'dead |remains|skeleton|bones'),
]
CATRX = [(k, re.compile(r, re.I)) for k, r in CAT]
CATS = [k for k, _ in CAT]
LUT = np.full(65536, -1, np.int16)        # categoría de mobiliario
ESG = np.zeros(65536, bool); UNP = np.zeros(65536, bool); MURO = np.zeros(65536, bool); PUERTA = np.zeros(65536, bool)
TECHO = np.zeros(65536, bool); LUZ = np.zeros(65536, bool); BORDE = np.zeros(65536, bool); ESC = np.zeros(65536, bool)
for i, a in APP.items():
    if i >= 65536: continue
    n = NAMES.get(i, '') or ''; e = EX.get(i, {})
    ESG[i] = bool(a.get('ground')); UNP[i] = bool(a.get('unpass')); BORDE[i] = bool(a.get('clip')) and not ESG[i]
    PUERTA[i] = e.get('type') == 'door' or 'door' in n or 'gate' in n
    LUZ[i] = bool(a.get('light') and a['light'][0] >= 2) and not a.get('ground') and not re.search(r'fire|lava|flame|coal|ember|campfire|oven|fireplace', n, re.I)
    ESC[i] = i in FC or e.get('type') == 'ladder' or n in ('ladder', 'sewer grate')
    TECHO[i] = 'roof' in n
    MURO[i] = not ESG[i] and not PUERTA[i] and (('wall' in n and 'lamp' not in n and 'torch' not in n and 'fountain' not in n) or
                                                n in ('archway', 'battlement', 'pillar', 'framework', 'stone wall') or 'pillar' in n
                                                or 'window' in n or 'railing' in n or ('fence' in n))
    if ESG[i] or BORDE[i] or MURO[i] or PUERTA[i]: continue
    for k, (c, rx) in enumerate(CATRX):
        if rx.search(n): LUT[i] = k; break
K = {c: k for k, c in enumerate(CATS)}
URBANO = ['farola', 'antorcha_pared', 'buzon', 'cartel', 'banco_asiento', 'barril', 'caja', 'flores', 'maceta', 'fuente', 'pozo',
          'arbol', 'arbusto', 'estatua', 'estandarte', 'mostrador', 'valla', 'cubo_basura', 'ancla_barco', 'mesa', 'silla']
NOMB = lambda i: NAMES.get(int(i), '?')
TERR = [('agua', r'water|sea|ocean|swamp'), ('arena', r'sand|desert|dune'), ('nieve', r'snow|ice|frozen|glacier'),
        ('hierba', r'grass|lawn|meadow'), ('selva', r'jungle|rainforest|moss'), ('tierra', r'earth|mud|dirt|soil|ground$'),
        ('roca', r'rock|stone|gravel|cave|mountain'), ('lava', r'lava')]

NATURAL = np.array([i for i in range(65536) if ESG[i] and re.search(r'grass|lawn|meadow|water|swamp|jungle|moss', NAMES.get(i, '') or '', re.I)])
NPCINFO = {}


def rol_npc(n):
    if n not in NPCINFO: NPCINFO[n] = mundo.npc_info(n)
    d = NPCINFO[n]
    for k in ('banco', 'viaje', 'bendicion', 'hechizos', 'promocion'):
        if d.get(k): return k
    return 'tienda' if d.get('tienda') else 'npc'


def medir_arena(nombre, x, y, z):
    G = tibia.Grid(T, x - 40, y - 40, x + 40, y + 40, zs=range(max(0, z - 2), min(16, z + 3)))
    m, its, H = capa(G, z)
    idx_last = np.where(ESG[its], np.arange(tibia.NMAX)[None, None, :], -1).max(-1)
    walk = m & (idx_last >= 0) & ~UNP[its].any(-1) & ~MURO[its].any(-1)
    lab, n = ndi.label(walk); k = lab[40, 40] or (lab[39:42, 39:42].max())
    if not k: return dict(arena=nombre, area=0)
    A = lab == k
    ys, xs = np.nonzero(A)
    ground = np.take_along_axis(its, np.clip(idx_last, 0, None)[..., None], -1)[..., 0]
    bb = (ys.min(), xs.min(), ys.max(), xs.max())
    ring = ndi.binary_dilation(A, iterations=3) & ~A & m
    cat = LUT[its]
    deco = collections.Counter(CATS[c] for c in cat[A | ring].ravel().tolist() if c >= 0)
    mur = collections.Counter(its[ring[..., None] & MURO[its]].tolist())
    otros = {str(zz): int(((G.idx[zz] >= 0)[bb[0]:bb[2] + 1, bb[1]:bb[3] + 1]).sum()) for zz in G.idx if zz != z}
    return dict(arena=nombre, pos=[x, y, z], area=int(A.sum()), lado=[int(bb[3] - bb[1] + 1), int(bb[2] - bb[0] + 1)],
                suelo=top(collections.Counter(ground[A].tolist()), 4), borde_muros=top(mur, 5), deco=dict(deco.most_common(10)),
                casillas_otros_pisos=otros)


CAJA_FIJA = None
if '--caja' in sys.argv:
    i = sys.argv.index('--caja'); CAJA_FIJA = [int(v) for v in sys.argv[i + 1].split(',')]; del sys.argv[i:i + 2]


def caja(nombre):
    tid, tx, ty, tz = TOWNS[nombre]
    if CAJA_FIJA: return CAJA_FIJA, [h for h in HOUSES if CAJA_FIJA[0] <= int(h['entryx']) <= CAJA_FIJA[2] and CAJA_FIJA[1] <= int(h['entryy']) <= CAJA_FIJA[3]]
    hs = [h for h in HOUSES if h.get('townid') == str(tid)]
    xs = [int(h['entryx']) for h in hs]; ys = [int(h['entryy']) for h in hs]
    if len(hs) >= 8:
        x0, x1 = np.percentile(xs, 3), np.percentile(xs, 97); y0, y1 = np.percentile(ys, 3), np.percentile(ys, 97)
        x0, x1 = min(x0, tx), max(x1, tx); y0, y1 = min(y0, ty), max(y1, ty)
        b = [int(x0) - 18, int(y0) - 18, int(x1) + 18, int(y1) + 18]
        # nunca más de 260 de lado centrado en el templo (ciudades con casas sueltas lejos)
        for a, c in ((0, tx), (1, ty)):
            if b[a + 2] - b[a] > 260: b[a], b[a + 2] = max(b[a], c - 130), min(b[a + 2], c + 130)
        return b, hs
    return [tx - 55, ty - 55, tx + 55, ty + 55], hs


def capa(G, z):
    """Matrices del piso z: filas, n, ids (h, w, 14)."""
    g = G.idx[z]; m = g >= 0
    its = np.zeros(g.shape + (tibia.NMAX,), np.int32); ns = np.zeros(g.shape, np.int32); hs = np.zeros(g.shape, np.int64)
    r = g[m]
    its[m] = np.asarray(T['it'][r]); ns[m] = np.asarray(T['n'][r]); hs[m] = np.asarray(T['house'][r])
    valid = np.arange(tibia.NMAX)[None, None, :] < ns[..., None]
    its = np.where(valid, its, 0)
    return m, its, hs


def bfs(walk, fuentes, maxd=400):
    d = np.full(walk.shape, -1, np.int32); q = deque()
    for (y, x) in fuentes:
        if 0 <= y < walk.shape[0] and 0 <= x < walk.shape[1]:
            d[y, x] = 0; q.append((y, x))
    while q:
        y, x = q.popleft(); v = d[y, x]
        if v >= maxd: continue
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if (dy or dx) and 0 <= yy < walk.shape[0] and 0 <= xx < walk.shape[1] and d[yy, xx] < 0 and walk[yy, xx]:
                    d[yy, xx] = v + 1; q.append((yy, xx))
    return d


def runs(mask):
    h = np.zeros(mask.shape, int); v = np.zeros(mask.shape, int)
    for M, o in ((mask, h), (mask.T, v.T)):
        for i in range(M.shape[0]):
            row = M[i]; j = 0
            while j < len(row):
                if row[j]:
                    k = j
                    while k < len(row) and row[k]: k += 1
                    o[i, j:k] = k - j; j = k
                else: j += 1
    return h, v


def q(a, ps=(10, 25, 50, 75, 90)):
    a = np.asarray(a)
    return {f'p{p}': round(float(np.percentile(a, p)), 1) for p in ps} if len(a) else {}


def top(counter, n=8):
    return [[int(i), NOMB(i), int(c)] for i, c in counter.most_common(n)]


def medir(nombre):
    tid, tx, ty, tz = TOWNS[nombre]
    (x0, y0, x1, y1), hs = caja(nombre)
    G = tibia.Grid(T, x0, y0, x1, y1, zs=range(0, 16))
    R = dict(ciudad=nombre, caja=[x0, y0, x1, y1], templo=[tx, ty, tz])
    # ---- forma: pisos ----
    pisos = {z: int((G.idx[z] >= 0).sum()) for z in range(16)}
    R['pisos'] = {str(z): c for z, c in pisos.items() if c}
    R['subsuelo_vs_superficie'] = round(sum(c for z, c in pisos.items() if z > 7) / max(1, sum(c for z, c in pisos.items() if z <= 7)), 2)
    hz = {zz: int((np.asarray(T['house'][G.idx[zz][G.idx[zz] >= 0]]) > 0).sum()) for zz in range(16)}
    z = 7 if hz[7] >= 0.5 * max(hz.values()) or not any(hz.values()) else max(hz, key=hz.get)
    R['piso_principal'] = z
    m, its, H = capa(G, z)
    mU, itsU, _ = capa(G, z - 1) if z > 0 else (np.zeros_like(m), None, None)
    flat = its.reshape(-1, tibia.NMAX)
    esg = ESG[its]; unp = UNP[its].any(-1); muro = MURO[its].any(-1); puerta = PUERTA[its].any(-1)
    ground = np.where(esg, its, 0).max(-1)  # el último suelo de la pila suele ser el mayor id; basta para paleta
    # el suelo «de arriba» real: el último índice con suelo
    idx_last = np.where(esg, np.arange(tibia.NMAX)[None, None, :], -1).max(-1)
    ground = np.take_along_axis(its, np.clip(idx_last, 0, None)[..., None], -1)[..., 0] * (idx_last >= 0)
    techo = mU & (H == 0) | (H > 0)
    techo = mU | (H > 0)
    walk = m & (idx_last >= 0) & ~unp & ~muro
    casa = H > 0
    edif = (techo | muro) & m
    cerca = ndi.binary_dilation(edif, iterations=6)
    calle = walk & ~techo & ~casa & cerca
    natural = np.isin(ground, NATURAL)
    nucleo = calle & ~natural & ndi.binary_dilation(edif, iterations=3)  # calle «de ciudad» (sin hierba)
    R['ocupacion'] = dict(casillas=int(m.sum()), edificio=int(edif.sum()), casa=int(casa.sum()), calle=int(calle.sum()),
                          construido_sobre_urbano=round(float(edif.sum() / max(1, edif.sum() + calle.sum())), 3))
    # terreno
    ter = collections.Counter()
    for gid, c in zip(*np.unique(ground[m & ~techo], return_counts=True)):
        n = NOMB(gid)
        for k, rx in TERR:
            if re.search(rx, n, re.I): ter[k] += int(c); break
        else: ter['otro'] += int(c)
    tot = max(1, sum(ter.values())); R['terreno_exterior'] = {k: round(v / tot, 3) for k, v in ter.most_common()}
    # ancho de calle en el eje
    hh, vv = runs(calle)
    d = ndi.distance_transform_cdt(np.pad(calle, 1), metric='taxicab')[1:-1, 1:-1]
    eje = calle & (d == ndi.maximum_filter(d, size=3)) & (d > 0)
    w = np.minimum(np.minimum(hh, vv)[eje], 12)
    R['calle'] = dict(ancho=q(w), pct={str(a): round(float((w == a).mean()), 3) for a in range(1, 9)})
    # plazas: núcleo ≥ 7×7 libre de calle
    dc = ndi.distance_transform_cdt(calle, metric='chessboard')
    lab, n = ndi.label(ndi.binary_dilation(dc >= 4, iterations=3) & calle)
    R['plazas'] = sorted([int((lab == k).sum()) for k in range(1, n + 1)], reverse=True)[:6]
    # manzanas
    lab, n = ndi.label(edif, structure=np.ones((3, 3)))
    ar = ndi.sum(np.ones_like(lab), lab, range(1, n + 1)) if n else []
    ar = [a for a in ar if a >= 9]
    R['manzanas'] = dict(n=len(ar), area=q(ar))
    # casas (xml) y pisos por casa
    sizes = [int(h['size']) for h in hs if h.get('guildhall') != 'true']
    zc = collections.defaultdict(set)
    for zz in range(16):
        g = G.idx[zz]; mm = g >= 0
        if not mm.any(): continue
        hz = np.asarray(T['house'][g[mm]]); hz = hz[hz > 0]
        for hid in np.unique(hz): zc[int(hid)].add(zz)
    pis = collections.Counter(len(zc.get(int(h['houseid']), ())) for h in hs)
    R['casas'] = dict(n=len(hs), sedes=sum(1 for h in hs if h.get('guildhall') == 'true'), tam=q(sizes),
                      camas_por_casa=q([int(h.get('beds', 0)) for h in hs if h.get('guildhall') != 'true']),
                      pisos_por_casa={str(k): v for k, v in sorted(pis.items())})
    # ---- paleta ----
    gc = lambda mask: collections.Counter(dict(zip(*[a.tolist() for a in np.unique(ground[mask & (ground > 0)], return_counts=True)])))
    pal = dict(suelo_calle=top(gc(calle), 6), suelo_interior=top(gc(techo & walk), 6))
    mc = collections.Counter(); tc = collections.Counter(); vc = collections.Counter(); pc = collections.Counter()
    for arr, ms, cnt in ((its, MURO, mc), (its, PUERTA, pc)):
        ids = arr[ms[arr] & m[..., None]]
        cnt.update(collections.Counter(ids.tolist()))
    for zz in range(max(0, z - 3), z):
        mz, iz, _ = capa(G, zz)
        ids = iz[mz[..., None] & (ESG[iz] | TECHO[iz]) & edif[..., None]]
        tc.update(collections.Counter(ids.tolist()))
    for k in ('arbol', 'arbusto', 'flores'):
        ids = its[(LUT[its] == K[k]) & m[..., None]]; vc.update(collections.Counter(ids.tolist()))
    pal.update(muros=top(mc, 8), puertas=top(pc, 5), tejados=top(tc, 6), vegetacion=top(vc, 10))
    R['paleta'] = pal
    # ---- mobiliario urbano ----
    cat = np.where(m[..., None], LUT[its], -1)
    pres = {c: (cat == K[c]).any(-1) for c in URBANO + ['deposito', 'altar', 'cama', 'yunque', 'horno', 'chimenea', 'alfombra', 'cuadro', 'estanteria', 'armario', 'lampara', 'libro']}
    ext = calle | (walk & ~techo)  # exterior pisable
    exter = ndi.binary_dilation(calle, iterations=1) & ~techo  # incluye la casilla de calle y su orla no techada
    junto_muro = ndi.binary_dilation(edif, iterations=1)
    junto_puerta = ndi.binary_dilation(puerta & m, structure=np.ones((3, 3)), iterations=2)
    ncal = max(1, int(calle.sum()))
    urb = {}
    for c in URBANO:
        pm = pres[c] & (exter | (c == 'antorcha_pared') & junto_muro & ~techo)
        k = int(pm.sum())
        if not k: continue
        ids = collections.Counter(its[pm][(LUT[its[pm]] == K[c])].tolist())
        urb[c] = dict(n=k, por_100_calle=round(100 * k / ncal, 2), junto_muro=round(float((pm & junto_muro).sum() / k), 2),
                      junto_puerta=round(float((pm & junto_puerta).sum() / k), 2), ids=top(ids, 4))
    R['urbano'] = urb
    # farolas: distancia (Chebyshev) desde cada casilla de calle a la luz exterior más cercana (farola o antorcha de muro)
    calle_todo = calle; calle = nucleo
    luz = (LUZ[its] & m[..., None]).any(-1) & (exter | junto_muro & ~techo)
    if luz.any():
        dl = ndi.distance_transform_cdt(~luz, metric='chessboard')[calle]
        lp = np.argwhere(luz)
        from scipy.spatial import cKDTree
        tr = cKDTree(lp); dd, _ = tr.query(lp, k=2, p=np.inf) if len(lp) > 1 else (np.zeros((1, 2)), None)
        R['luz_exterior'] = dict(n=int(luz.sum()), desde_calle=q(dl, (50, 90, 99)), max=int(dl.max()),
                                 vecina_mas_cercana=q(dd[:, 1], (25, 50, 75)))
    # buzones
    bz = np.argwhere(pres['buzon'])
    walk_pub = walk & ~casa | puerta
    ent = [(int(h['entryy']) - y0, int(h['entryx']) - x0) for h in hs if int(h['entryz']) == z]
    lk = np.argwhere(pres['deposito'])
    tem = (ty - y0, tx - x0)
    if len(bz):
        db = bfs(walk_pub, [tuple(p) for p in bz])
        de = [db[y, x] for (y, x) in ent if 0 <= y < db.shape[0] and 0 <= x < db.shape[1] and db[y, x] >= 0]
        dtem = int(db[tem]) if 0 <= tem[0] < db.shape[0] and 0 <= tem[1] < db.shape[1] else -1
        dn = ndi.grey_erosion(np.where(db < 0, 10**6, db), size=3)
        vs = [int(dn[y, x]) for y, x in lk if dn[y, x] < 10**6]
        ddep = min(vs) + 1 if vs else -1
        R['buzones'] = dict(n=int(len(bz)), casas_por_buzon=round(len(hs) / len(bz), 1), pasos_desde_puerta_de_casa=q(de, (50, 90)),
                            max_desde_casa=int(max(de)) if de else -1, pasos_templo=dtem, pasos_deposito=ddep,
                            junto_muro=round(float(junto_muro[tuple(bz.T)].mean()), 2), en_calle=round(float(calle[tuple(bz.T)].mean() + techo[tuple(bz.T)].mean() * 0), 2),
                            bajo_techo=round(float(techo[tuple(bz.T)].mean()), 2))
    else:
        R['buzones'] = dict(n=0)
    # ---- salas interiores (todos los pisos ≤ 7 y el del templo) ----
    salas = []
    for zz in sorted(set([z, z - 1, z - 2]) & set(range(16))):
        mz, iz, Hz = capa(G, zz)
        if not mz.any(): continue
        mU2 = (G.idx[zz - 1] >= 0) if zz > 0 else np.zeros_like(mz)
        esgz = ESG[iz].any(-1); murz = MURO[iz].any(-1); puz = PUERTA[iz].any(-1)
        inter = mz & esgz & ~murz & ~puz & (mU2 | (Hz > 0))
        lab, n = ndi.label(inter)
        if not n: continue
        catz = np.where(mz[..., None], LUT[iz], -1)
        objs = (catz >= 0).sum(-1)
        # los muebles de pared (taquillas, estanterías, antorchas, cuadros) están en la casilla del muro: se suman a la sala
        anillo = ndi.grey_dilation(lab, size=3) * (murz & (lab == 0))
        lab2 = np.where(lab > 0, lab, anillo)
        luzz = LUZ[iz].any(-1) & mz
        objs_tot = ndi.sum(objs, lab2, range(1, n + 1)); area = ndi.sum(np.ones_like(lab), lab, range(1, n + 1))
        luces = ndi.sum(luzz, lab2, range(1, n + 1))
        casa_r = ndi.maximum(Hz, lab, range(1, n + 1))
        sls = ndi.find_objects(lab)
        rolsala = {}
        for nn, nx, ny, nz in NPCS:
            if nz == zz and x0 <= nx <= x1 and y0 <= ny <= y1 and lab[ny - y0, nx - x0]:
                rolsala.setdefault(int(lab[ny - y0, nx - x0]) - 1, []).append(rol_npc(nn))
        for k_ in range(n):
            if area[k_] < 6 or area[k_] > 900: continue
            s = tuple(slice(max(0, q_.start - 1), q_.stop + 1) for q_ in sls[k_]); msk = lab2[s] == k_ + 1
            cc = catz[s][msk]; cc = cc[cc >= 0]
            cnt = collections.Counter(CATS[c] for c in cc.tolist())
            ii = iz[s][msk]; ci = catz[s][msk]; sel_ = ci >= 0
            idsc = collections.Counter(f'{CATS[c]}:{i}' for c, i in zip(ci[sel_].tolist(), ii[sel_].tolist()))
            salas.append(dict(z=zz, area=int(area[k_]), objetos=int(objs_tot[k_]), casa=bool(casa_r[k_] > 0), cat=dict(cnt), luces=int(luces[k_]), ids=dict(idsc), npc=rolsala.get(k_, [])))
    R['_salas'] = salas
    # arena / coliseo (marcadores con «arena»)
    return R


def limpio(v):
    if isinstance(v, float) and v != v: return None
    if isinstance(v, dict): return {k: limpio(x) for k, x in v.items()}
    if isinstance(v, (list, tuple)): return [limpio(x) for x in v]
    return v


def tipo_sala(s):
    c = s['cat']; g = c.get; r = s.get('npc', [])
    if g('deposito', 0) < 2:
        if 'banco' in r: return 'banco'
        if 'bendicion' in r or 'hechizos' in r or 'promocion' in r: return 'templo' if g('altar', 0) or s['area'] >= 40 else 'gremio'
        if 'viaje' in r: return 'muelle_viaje'
        if 'tienda' in r and g('yunque', 0): return 'herreria'
        if 'tienda' in r and g('mesa', 0) >= 3: return 'taberna'
        if 'tienda' in r: return 'tienda'
    if g('deposito', 0) >= 2: return 'deposito'
    if g('altar', 0) >= 1 and s['area'] >= 25: return 'templo'
    if g('yunque', 0): return 'herreria'
    if g('cofre_valor', 0) >= 2 and g('mostrador', 0): return 'banco'
    if g('mesa', 0) >= 3 and (g('barril', 0) or g('mostrador', 0)): return 'taberna'
    if g('mostrador', 0): return 'tienda'
    if g('cama', 0): return 'dormitorio'
    if g('horno', 0): return 'cocina'
    if g('estanteria', 0) >= 3 or g('libro', 0) >= 3: return 'biblioteca'
    if g('barril', 0) + g('caja', 0) >= 5: return 'almacen'
    if g('mesa', 0) and g('silla', 0): return 'sala_estar'
    return None


def resumen_salas(salas):
    por = collections.defaultdict(list)
    for s in salas:
        if s['casa']: continue  # las casas de Tibia salen vacías (los muebles los pone el jugador)
        t = tipo_sala(s)
        if t: por[t].append(s)
    out = {}
    for t, L in por.items():
        cats = collections.Counter(); con = collections.Counter(); ids = collections.defaultdict(collections.Counter)
        for s in L:
            cats.update(s['cat']); con.update(set(s['cat']))
            for k, v in s.get('ids', {}).items():
                c_, i_ = k.split(':'); ids[c_][int(i_)] += v
        out[t] = dict(n=len(L), area=q([s['area'] for s in L], (25, 50, 75)),
                      objetos_por_casilla=q([s['objetos'] / s['area'] for s in L], (25, 50, 75)),
                      casillas_por_luz=q([s['area'] / s['luces'] for s in L if s['luces']], (25, 50, 75)), sin_luz=round(sum(1 for s in L if not s['luces']) / len(L), 2),
                      categorias={k: dict(en_pct_salas=round(con[k] / len(L), 2), media=round(cats[k] / len(L), 1), ids=top(ids[k], 5))
                                  for k, _ in con.most_common(14)})
    return out


if __name__ == '__main__':
    sel = sys.argv[1:] or [t for t in TOWNS if t not in FUERA]
    prev = json.loads(OUT.read_text()) if OUT.exists() and not PROPIO else {}
    ciudades = prev.get('ciudades', {}); salas_todas = []
    for nm in sel:
        R = medir(nm); s = R.pop('_salas')
        R['salas'] = resumen_salas(s); ciudades[nm] = R; salas_todas += s
        u = R['urbano']; b = R['buzones']; lz = R.get('luz_exterior', {})
        print(f"{nm:16s} calle {R['ocupacion']['calle']:6d} constr {R['ocupacion']['construido_sobre_urbano']:.2f} ancho p50 {R['calle']['ancho'].get('p50')} p90 {R['calle']['ancho'].get('p90')}"
              f" | casas {R['casas']['n']} tam p50 {R['casas']['tam'].get('p50')} | buzones {b['n']} | luz p90 {lz.get('desde_calle', {}).get('p90')}"
              f" | farolas/100 {u.get('farola', {}).get('por_100_calle')} salas {sum(v['n'] for v in R['salas'].values())}", flush=True)
    ARENAS = [('Rathleton (PvP/PvE)', 33602, 31888, 6), ('Kazordoon (PvE/PvP)', 32602, 31915, 8)]
    arenas = [] if PROPIO else [medir_arena(*a) for a in ARENAS]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    glob = resumen_salas(salas_todas) if len(sel) > 3 else prev.get('salas_global', {})
    OUT.write_text(json.dumps(limpio(dict(fuente='otservbr.otbm (Canary v3.6.1), medido por medir_ciudades.py', ciudades=ciudades,
                                   salas_global=glob, arenas=arenas, categorias=CAT)), ensure_ascii=False, indent=1))
    print('escrito', OUT)
