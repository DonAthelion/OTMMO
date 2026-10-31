#!/usr/bin/env python3
"""Planos esquemáticos de Vigilia generados por código (sin capturas del juego).

  python3 -I tools/map-editor/scripts/plano_vigilia.py actual    SALIDA.png
  python3 -I tools/map-editor/scripts/plano_vigilia.py propuesta SALIDA.png [maps/vigilia/rediseno-plano.json]

actual: minimapa del piso 7 (colores de automapa del cliente) del volcado de maps/vigilia/vigilia.otbm
        (tools/map-editor/data/referencia/vigilia-dump, ver referencia/descargar.sh y otbmdump) con encima casas,
        servicios (del inventario de coordenadas) y la Ciudad Alta (piso 6).
propuesta: el plano por barrios de rediseno-plano.json (rectángulos/polígonos por barrio, calles, servicios,
        buzones, farolas guía) sobre el contorno de tierra/agua actual, con leyenda.
"""
import json, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent / 'referencia'))
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import tibia, render

RAIZ = Path(__file__).resolve().parents[3]
import os
DUMP = Path(os.environ.get('VIGILIA_DUMP', RAIZ / 'tools/map-editor/data/referencia/vigilia-dump'))
CAJA = (1360, 1270, 1700, 1530)
ESC = 4
FUENTE = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
FB = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'


def fuente(t, b=False):
    try: return ImageFont.truetype(FB if b else FUENTE, t)
    except Exception: return ImageFont.load_default()


def base():
    tibia.DUMP = DUMP
    T = tibia.tiles(); APP = render.load_app()
    x0, y0, x1, y1 = CAJA
    G = tibia.Grid(T, x0, y0, x1, y1, zs=[5, 6, 7, 8])
    m7 = tibia.minimap(G, APP, 7); m6 = tibia.minimap(G, APP, 6)
    casa7 = np.zeros(G.idx[7].shape, np.int64); g = G.idx[7]; ok = g >= 0; casa7[ok] = np.asarray(T['house'][g[ok]])
    alta = (G.idx[6] >= 0)
    return G, m7, m6, casa7, alta


def px(x, y):
    return ((x - CAJA[0]) * ESC, (y - CAJA[1]) * ESC)


def etiqueta(d, x, y, txt, color=(255, 255, 255), t=13, b=True, fondo=(0, 0, 0, 170)):
    f = fuente(t, b); X, Y = px(x, y)
    bb = d.textbbox((X, Y), txt, font=f); d.rectangle((bb[0] - 3, bb[1] - 2, bb[2] + 3, bb[3] + 2), fill=fondo)
    d.text((X, Y), txt, fill=color, font=f)


def servicios():
    """Servicios de hoy, del inventario (inventario_vigilia.py) — nada escrito a mano salvo la etiqueta."""
    out = subprocess.run([sys.executable, '-I', str(RAIZ / 'tools/map-editor/scripts/inventario_vigilia.py')], capture_output=True, text=True, check=True).stdout
    return json.loads(out)


def actual(salida):
    G, m7, m6, casa7, alta = base()
    img = m7.astype(np.float32)
    # Ciudad Alta (piso 6): se mezcla encima en tono más claro
    sel = alta & (m6.sum(-1) > 0)
    img[sel] = 0.45 * img[sel] + 0.55 * m6[sel]
    im = Image.fromarray(img.astype(np.uint8)).resize(((CAJA[2] - CAJA[0] + 1) * ESC, (CAJA[3] - CAJA[1] + 1) * ESC), Image.NEAREST).convert('RGBA')
    capa = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(capa)
    inv = servicios()
    duenos = {26: 'Popo'}
    inv['casas'] = inv['casas']   # otmmo_casas/houses (solo lectura, 31-oct): única casa con dueño
    for h in inv['casas']:
        ys, xs = np.nonzero(casa7 == h['id'])
        col = (255, 60, 60, 200) if h['id'] in duenos else ((255, 215, 0, 110) if h['sede'] else (80, 170, 255, 90))
        for yy, xx in zip(ys, xs):
            X, Y = xx * ESC, yy * ESC; d.rectangle((X, Y, X + ESC - 1, Y + ESC - 1), fill=col)
    for h in inv['casas']:
        if h['id'] in duenos: etiqueta(d, h['entrada'][0] + 2, h['entrada'][1] - 1, f"casa {h['id']} ({duenos[h['id']]})", (255, 120, 120), 12)
    marcas = []
    for c in inv['codigo']:
        if 'pos' not in c or 'house.xml' in c['archivo'] or 'rediseno-plano' in c['archivo']: continue
        t = c['texto']; a = c['archivo'].split('/')[-1].replace('.lua', '')
        import re
        m = re.search(r'nombre = "([^"]+)"', t)
        nom = m.group(1) if m else {'crafteo': re.search(r'(\w+) = \{ nombre', t).group(1) if re.search(r'(\w+) = \{ nombre', t) else 'estación'}.get(a, a)
        marcas.append((c['pos'], 'buzón' if a == 'correo' else nom))
    for m in inv['mapa']:
        if m['depot']: marcas.append((m['pos'], 'taquilla'))
    vistos = set()
    for (x, y, z), nom in marcas:
        if z != 7 and z != 6: continue
        X, Y = px(x, y); d.ellipse((X - 4, Y - 4, X + 4, Y + 4), fill=(255, 255, 255, 255), outline=(0, 0, 0, 255))
        clave = (nom, x // 12, y // 12)
        if clave in vistos or nom == 'taquilla': continue
        vistos.add(clave); etiqueta(d, x + 1.5, y - 0.5, nom, (255, 255, 255), 11, False)
    im = Image.alpha_composite(im, capa); d = ImageDraw.Draw(im)
    # rótulos de zona (zonas.lua: los nombres que ve el jugador)
    rotulos = [(b['rotulo'][0], b['rotulo'][1], b['nombre']) for b in json.loads((RAIZ / 'maps/vigilia/rediseno-plano.json').read_text())['barrios']] if os.environ.get('TITULO') else None
    for (x, y, txt) in rotulos or [(1508, 1380, 'TEMPLO'), (1503, 1420, 'Plaza del Faro'), (1528, 1426, 'Banco/Depósito'), (1466, 1340, 'Talleres'),
                        (1560, 1350, 'CIUDAD ALTA (piso 6)'), (1560, 1440, 'Puerto / malecón'), (1598, 1478, 'Último Faro'), (1380, 1394, 'Aldea del Molino'),
                        (1490, 1300, 'Paso del Norte'), (1446, 1400, 'Puerta Oeste')]:
        etiqueta(d, x, y, txt, (255, 240, 160), 14)
    leyenda(d, im.size, [((80, 170, 255), 'casa en alquiler'), ((255, 215, 0), 'sede de gremio'), ((255, 60, 60), 'casa con dueño (no se toca)'), ((255, 255, 255), 'servicio / NPC / estación (del código)')],
            os.environ.get('TITULO', 'VIGILIA HOY (piso 7; Ciudad Alta = piso 6 aclarado) — 55 casas, 1 buzón, servicios en 2 calles'))
    rejilla(d, im.size)
    im.convert('RGB').save(salida); print(salida, im.size)


def rejilla(d, size, paso=20):
    f = fuente(10, False)
    for x in range(CAJA[0] - CAJA[0] % paso + paso, CAJA[2], paso):
        X, _ = px(x, 0); d.line((X, 0, X, size[1]), fill=(255, 255, 255, 40)); d.text((X + 2, 2), str(x), fill=(220, 220, 220), font=f)
    for y in range(CAJA[1] - CAJA[1] % paso + paso, CAJA[3], paso):
        _, Y = px(0, y); d.line((0, Y, size[0], Y), fill=(255, 255, 255, 40)); d.text((2, Y + 2), str(y), fill=(220, 220, 220), font=f)


def leyenda(d, size, items, titulo):
    f = fuente(13, True); g = fuente(12, False)
    W = 18 + max(d.textlength(t, font=g) for _, t in items) + 30
    h = 26 + 18 * len(items)
    x0, y0 = size[0] - W - 10, 30   # arriba a la derecha (mar abierto en Vigilia)
    d.rectangle((x0, y0, size[0] - 10, y0 + h), fill=(0, 0, 0, 200))
    for i, (c, t) in enumerate(items):
        y = y0 + 24 + 18 * i; d.rectangle((x0 + 8, y, x0 + 22, y + 12), fill=tuple(c) + (255,)); d.text((x0 + 28, y - 1), t, fill=(255, 255, 255), font=g)
    d.rectangle((0, 0, d.textlength(titulo, font=f) + 16, 22), fill=(0, 0, 0, 210)); d.text((8, 3), titulo, fill=(255, 255, 255), font=f)


def propuesta(salida, plano_json):
    P = json.loads(Path(plano_json).read_text())
    G, m7, m6, casa7, alta = base()
    # fondo: tierra/agua de hoy, desaturado (para ver dónde cabe la ciudad)
    gris = m7.mean(-1, keepdims=True).repeat(3, -1) * 0.35 + 20
    agua = (m7[..., 2] > m7[..., 0] + 30) & (m7[..., 2] > 120)
    gris[agua] = (30, 60, 110)
    im = Image.fromarray(gris.astype(np.uint8)).resize(((CAJA[2] - CAJA[0] + 1) * ESC, (CAJA[3] - CAJA[1] + 1) * ESC), Image.NEAREST).convert('RGBA')
    capa = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(capa)
    for b in P['barrios']:
        col = tuple(b['color'])
        for r in b['zonas']:
            if all(isinstance(v, (int, float)) for v in r): d.rectangle((*px(r[0], r[1]), *px(r[2] + 1, r[3] + 1)), fill=col + (120,), outline=col + (255,), width=2)
            else: d.polygon([px(*p) for p in r], fill=col + (120,), outline=col + (255,))
    for c in P['calles']:
        w = max(1, int(c.get('ancho', 3) * ESC * 0.8))
        d.line([px(*p) for p in c['trazo']], fill=(235, 225, 200, 230), width=w)
    for m in P.get('murallas', []):
        d.line([px(*p) for p in m['trazo']], fill=(120, 120, 120, 255), width=ESC * 2)
        for p in m.get('puertas', []): X, Y = px(*p); d.rectangle((X - 6, Y - 6, X + 6, Y + 6), fill=(250, 250, 250, 255), outline=(0, 0, 0, 255))
    im = Image.alpha_composite(im, capa); d = ImageDraw.Draw(im)
    SIM = {'servicio': ((255, 255, 255), 5), 'buzon': ((255, 80, 200), 4), 'estacion': ((255, 140, 0), 4), 'viaje': ((0, 230, 255), 5), 'portal': ((180, 120, 255), 5), 'npc': ((255, 255, 120), 3), 'farola': ((255, 230, 120), 1)}
    for s in P['servicios']:   # flechas de lo que se mueve (desde → nuevo sitio)
        if s.get('cambia') and s.get('desde'):
            d.line([px(*s['desde'][:2]), px(*s['pos'][:2])], fill=(255, 255, 255), width=2)
            X, Y = px(*s['desde'][:2]); d.ellipse((X - 3, Y - 3, X + 3, Y + 3), outline=(255, 255, 255), width=2)
    for s in P['servicios']:
        col, r = SIM.get(s['tipo'], ((255, 255, 255), 4)); X, Y = px(*s['pos'][:2])
        if s['tipo'] == 'buzon': d.rectangle((X - r, Y - r, X + r, Y + r), fill=col, outline=(0, 0, 0))
        else: d.ellipse((X - r, Y - r, X + r, Y + r), fill=col, outline=(0, 0, 0))
        if s.get('rotulo'): etiqueta(d, s['pos'][0] + 1.5, s['pos'][1] - 1, s['rotulo'], col, 11, False)
    for b in P['barrios']:
        etiqueta(d, b['rotulo'][0], b['rotulo'][1], b['nombre'], tuple(b['color']), 15)
        if b.get('sub'): etiqueta(d, b['rotulo'][0], b['rotulo'][1] + 5, b['sub'], (230, 230, 230), 11, False)
    for (x, y), t in [(tuple(p['pos']), p['texto']) for p in P.get('notas', [])]: etiqueta(d, x, y, t, (255, 255, 255), 11, False, (60, 0, 0, 190))
    leyenda(d, im.size, [(tuple(b['color']), f"{b['nombre']} — {b['estilo']}") for b in P['barrios']] +
            [((255, 80, 200), 'buzón de la Liga del Puerto (13)'), ((255, 255, 255), 'línea blanca: se mueve desde ○'), ((255, 140, 0), 'estación de oficio'), ((0, 230, 255), 'agente de viaje / muelle'), ((180, 120, 255), 'portal'), ((255, 255, 255), 'servicio')],
            P['titulo'])
    rejilla(d, im.size)
    im.convert('RGB').save(salida); print(salida, im.size)


if __name__ == '__main__':
    modo, sal = sys.argv[1], sys.argv[2]
    if modo == 'actual': actual(sal)
    else: propuesta(sal, sys.argv[3] if len(sys.argv) > 3 else RAIZ / 'maps/vigilia/rediseno-plano.json')
