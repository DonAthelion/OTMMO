"""Render de una región del mapa real con sprites reales (mismo método que YATME)."""
import sys, json, bisect, pickle
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, str(Path(__file__).resolve().parent))
import tibia, numpy as np
SPR = Path('/root/proyectos/ot-mmo/tools/map-editor/data/sprites-png')
DIMS = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}
CACHE = Path(__file__).resolve().parents[2] / 'data/referencia/app.pkl'

def load_app():
    if CACHE.exists():
        return pickle.loads(CACHE.read_bytes())
    a = tibia.appearances()
    CACHE.write_bytes(pickle.dumps(a))
    return a

class Sprites:
    def __init__(self):
        cat = json.load(open(SPR / 'catalog-content.json'))
        self.sheets = sorted([(e['firstspriteid'], e['lastspriteid'], e['file'], e['spritetype']) for e in cat if e['type'] == 'sprite'])
        self.firsts = [s[0] for s in self.sheets]
        self.img = {}; self.cache = {}
    def get(self, sid):
        if sid in self.cache: return self.cache[sid]
        i = bisect.bisect_right(self.firsts, sid) - 1
        if i < 0: return None
        f, l, file, st = self.sheets[i]
        if sid > l: return None
        if file not in self.img: self.img[file] = Image.open(SPR / file).convert('RGBA')
        w, h = DIMS[st]; cols = 384 // w; off = sid - f
        sp = self.img[file].crop(((off % cols) * w, (off // cols) * h, (off % cols) * w + w, (off // cols) * h + h))
        self.cache[sid] = sp
        return sp

def sprite_id(a, x, y, z, count=1):
    si = a.get('si')
    if not si or not si['spr']: return None
    pw, ph, pd, lay = max(1, si['pw']), max(1, si['ph']), max(1, si['pd']), max(1, si['layers'])
    if a.get('cumulative') and pw == 4 and ph == 2:
        xp, yp = 0, 0
    elif a.get('liquidcontainer') or a.get('liquidpool'):
        xp, yp, zp = 0, 0, 0
    elif a.get('hang'):
        xp, yp = 0, y % ph
    else:
        xp, yp = x % pw, y % ph
    zp = z % pd
    idx = (((zp) * ph + yp) * pw + xp) * lay
    s = si['spr']
    return s[idx] if idx < len(s) else s[0]

def render(G, app, spr, x0, y0, x1, y1, zview, floors_up=0, scale=1.0, dim_upper=False, hide=set()):
    """Dibuja zview y, si floors_up>0, los pisos de encima (como el cliente al aire libre)."""
    W, H = (x1 - x0 + 1) * 32, (y1 - y0 + 1) * 32
    M = 96
    im = Image.new('RGBA', (W + 2 * M, H + 2 * M), (0, 0, 0, 255))
    for z in range(zview, zview - floors_up - 1, -1):
        sh = (zview - z) * 32
        g = G.idx[z]
        # pisos de encima: también casillas que caen dentro por el desplazamiento
        dx = zview - z
        for y in range(y0, y1 + 1 + dx + 1):
            for x in range(x0, x1 + 1 + dx + 1):
                if not (G.x0 <= x <= G.x1 and G.y0 <= y <= G.y1): continue
                r = g[y - G.y0, x - G.x0]
                if r < 0: continue
                t = G.T[r]
                bx, by = (x - x0) * 32 - sh, (y - y0) * 32 - sh
                if bx < -64 or by < -64 or bx > W or by > H: continue
                elev = 0
                for iid in t['it'][:t['n']]:
                    iid = int(iid)
                    if iid in hide: continue
                    a = app.get(iid)
                    if not a: continue
                    sid = sprite_id(a, x, y, z)
                    if not sid: continue
                    sp = spr.get(sid)
                    if sp is None: continue
                    shx, shy = a.get('shift', (0, 0))
                    px = bx + 32 - sp.width - elev - shx
                    py = by + 32 - sp.height - elev - shy
                    im.alpha_composite(sp, (px + M, py + M))
                    if a.get('elev'): elev = min(elev + a['elev'], 24)
    im = im.crop((M, M, M + W, M + H))
    if scale != 1.0:
        im = im.resize((int(W * scale), int(H * scale)), Image.LANCZOS)
    return im

def grid_labels(im, x0, y0, x1, y1, scale=1.0, step=10, color=(255, 255, 255, 120)):
    d = ImageDraw.Draw(im)
    t = 32 * scale
    for x in range(x0 - x0 % step + step, x1 + 1, step):
        d.line([((x - x0) * t, 0), ((x - x0) * t, 8)], fill=color, width=1)
        d.text(((x - x0) * t + 2, 0), str(x), fill=color)
    for y in range(y0 - y0 % step + step, y1 + 1, step):
        d.line([(0, (y - y0) * t), (8, (y - y0) * t)], fill=color, width=1)
        d.text((2, (y - y0) * t + 2), str(y), fill=color)
    return im
