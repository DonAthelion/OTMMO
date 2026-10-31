"""Biblioteca de análisis del mapa real (otservbr.otbm volcado por otbmdump.c)."""
import numpy as np, xml.etree.ElementTree as ET, json, os
from pathlib import Path
RAIZ = Path(__file__).resolve().parents[2] / 'data/referencia'
DUMP = RAIZ / 'dump'
REPO = Path(__file__).resolve().parents[4]
APP = REPO / 'server/canary/data/items/appearances.dat'
ITEMS_XML = REPO / 'server/xml/items.xml'
NMAX = 14
DT = np.dtype([('x', '<u2'), ('y', '<u2'), ('z', 'u1'), ('n', 'u1'), ('ntot', '<u2'), ('flags', '<u4'), ('house', '<u4'), ('it', '<u2', (NMAX,))])

def tiles():
    return np.memmap(DUMP / 'tiles.bin', dtype=DT, mode='r')

def _varint(b, i):
    r = sh = 0
    while True:
        c = b[i]; i += 1; r |= (c & 0x7F) << sh; sh += 7
        if c < 0x80: return r, i

def _campos(b):
    i = 0
    while i < len(b):
        k, i = _varint(b, i); f, w = k >> 3, k & 7
        if w == 0: v, i = _varint(b, i)
        elif w == 2:
            n, i = _varint(b, i); v, i = b[i:i + n], i + n
        elif w == 5: v, i = b[i:i + 4], i + 4
        elif w == 1: v, i = b[i:i + 8], i + 8
        else: raise ValueError(w)
        yield f, v

def _sub(v):
    return dict((f, x) for f, x in _campos(v))

def _packed(v):
    out = []; i = 0
    while i < len(v):
        x, i = _varint(v, i); out.append(x)
    return out

def appearances(path=APP):
    """{id: dict(flags...)} para objetos."""
    res = {}
    for f, v in _campos(path.read_bytes()):
        if f != 1: continue
        a = {}; fg = None
        for f2, v2 in _campos(v):
            if f2 == 1: a['id'] = v2
            elif f2 == 2 and fg is None:
                fgd = list(_campos(v2))
                for f3, v3 in fgd:
                    if f3 == 3:
                        si = {'pw': 1, 'ph': 1, 'pd': 1, 'layers': 1, 'spr': [], 'phases': 1}
                        for f4, v4 in _campos(v3):
                            if f4 == 1: si['pw'] = v4
                            elif f4 == 2: si['ph'] = v4
                            elif f4 == 3: si['pd'] = v4
                            elif f4 == 4: si['layers'] = v4
                            elif f4 == 5:
                                if isinstance(v4, int): si['spr'].append(v4)
                                else: si['spr'] += _packed(v4)
                            elif f4 == 6:
                                n = sum(1 for f5, _ in _campos(v4) if f5 == 6)
                                si['phases'] = max(1, n)
                        fg = si
            elif f2 == 3:
                for f3, v3 in _campos(v2):
                    if f3 == 1:
                        a['ground'] = True; a['speed'] = _sub(v3).get(1, 0)
                    elif f3 in (2, 3, 4): a[{2: 'clip', 3: 'bottom', 4: 'top'}[f3]] = True
                    elif f3 == 13: a['unpass'] = True
                    elif f3 == 14: a['unmove'] = True
                    elif f3 == 15: a['unsight'] = True
                    elif f3 == 16: a['avoid'] = True
                    elif f3 == 6: a['cumulative'] = True
                    elif f3 == 12: a['liquidpool'] = True
                    elif f3 == 19: a['liquidcontainer'] = True
                    elif f3 == 20: a['hang'] = True
                    elif f3 == 18: a['take'] = True
                    elif f3 == 23: s = _sub(v3); a['light'] = (s.get(1, 0), s.get(2, 0))
                    elif f3 == 26: s = _sub(v3); a['shift'] = (s.get(1, 0), s.get(2, 0))
                    elif f3 == 27: a['elev'] = _sub(v3).get(1, 0)
                    elif f3 == 30: a['automap'] = _sub(v3).get(1, 0)
                    elif f3 == 32: a['fullbank'] = True
        a['si'] = fg
        if 'id' in a: res[a['id']] = a
    return res

def items_xml(path=ITEMS_XML):
    names, fc, extra = {}, {}, {}
    for it in ET.parse(path).getroot():
        ids = [int(it.get('id'))] if it.get('id') else range(int(it.get('fromid')), int(it.get('toid')) + 1)
        at = {a.get('key'): a.get('value') for a in it.findall('attribute')}
        for i in ids:
            names[i] = it.get('name', '')
            if 'floorchange' in at: fc[i] = at['floorchange']
            extra[i] = at
    return names, fc, extra

def towns():
    t = {}
    for l in open(DUMP / 'towns.tsv'):
        p = l.rstrip('\n').split('\t')
        if p[0] == 'town': t[p[2]] = (int(p[3]), int(p[4]), int(p[5]))
    return t

def extra():
    rows = []
    for l in open(DUMP / 'extra.tsv', encoding='latin-1'):
        p = l.rstrip('\n').split('\t')
        rows.append(p)
    return rows

class Grid:
    """Índice denso por piso dentro de una caja: idx[z][y-y0, x-x0] = fila de tiles.bin o -1."""
    def __init__(self, T, x0, y0, x1, y1, zs=range(0, 16)):
        self.T, self.x0, self.y0, self.x1, self.y1 = T, x0, y0, x1, y1
        sel = (T['x'] >= x0) & (T['x'] <= x1) & (T['y'] >= y0) & (T['y'] <= y1)
        rows = np.nonzero(sel)[0]
        self.idx = {}
        sub = T[rows]
        for z in zs:
            g = np.full((y1 - y0 + 1, x1 - x0 + 1), -1, dtype=np.int64)
            m = sub['z'] == z
            g[sub['y'][m] - y0, sub['x'][m] - x0] = rows[m]
            self.idx[z] = g
    def tile(self, x, y, z):
        if not (self.x0 <= x <= self.x1 and self.y0 <= y <= self.y1): return None
        r = self.idx[z][y - self.y0, x - self.x0]
        if r < 0: return None
        t = self.T[r]
        return t
    def items(self, x, y, z):
        t = self.tile(x, y, z)
        if t is None: return []
        return [int(i) for i in t['it'][:t['n']]]

def pal(c):
    return ((c // 36) % 6 * 51, (c // 6) % 6 * 51, c % 6 * 51)

def minimap(G, app, z, x0=None, y0=None, x1=None, y1=None):
    """Matriz RGB uint8 con el color de minimapa (objeto superior con automap) de cada casilla."""
    from PIL import Image
    x0 = G.x0 if x0 is None else x0; y0 = G.y0 if y0 is None else y0
    x1 = G.x1 if x1 is None else x1; y1 = G.y1 if y1 is None else y1
    lut = np.zeros((65536, 3), np.uint8); has = np.zeros(65536, bool)
    for i, a in app.items():
        if 'automap' in a and i < 65536:
            lut[i] = pal(a['automap']); has[i] = True
    g = G.idx[z][y0 - G.y0:y1 - G.y0 + 1, x0 - G.x0:x1 - G.x0 + 1]
    out = np.zeros(g.shape + (3,), np.uint8)
    m = g >= 0
    rows = g[m]
    its = np.asarray(G.T['it'][rows]); ns = np.asarray(G.T['n'][rows])
    col = np.zeros((len(rows), 3), np.uint8)
    for k in range(NMAX):
        ids = its[:, k]
        ok = (k < ns) & has[ids]
        col[ok] = lut[ids[ok]]
    out[m] = col
    return out
