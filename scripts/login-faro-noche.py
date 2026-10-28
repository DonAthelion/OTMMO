# Login «El Último Faro de noche» (27-oct-2026): prepara las capas del fondo del login a partir del arte de PixelLab
# guardado en arte/login/fuente/ (ver CREDITOS.md, sección «Login de noche»). Solo retoques técnicos: luz, bordes que
# se repiten, contorno del logo; el haz, el brillo de la linterna y la ceniza son dibujo por script.
# Uso: python3 -I scripts/login-faro-noche.py   (desde la raíz del repo)
import os
import numpy as np
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(RAIZ, 'arte', 'login', 'fuente')
OUT = os.path.join(RAIZ, 'client', 'otclient', 'data', 'images', 'login')
os.makedirs(os.path.join(OUT, 'clases'), exist_ok=True)


def abrir(n):
    return Image.open(os.path.join(SRC, n)).convert('RGBA')


def guardar(im, n):
    im.save(os.path.join(OUT, n), optimize=True)


def luz(im, gamma, alza=0.0):
    """Aclara las sombras (la noche no debe leerse como un fondo negro). Mantiene el alfa."""
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb = a[:, :, :3] ** gamma
    rgb = alza + (1 - alza) * rgb
    a[:, :, :3] = rgb
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')


def continua(im, borde):
    """Tira que se repite sin costura: funde las últimas `borde` columnas sobre las primeras y la duplica."""
    a = np.asarray(im).astype(np.float32)
    w = a.shape[1]
    t = a[:, :w - borde].copy()
    k = (np.arange(borde) / borde)[None, :, None]
    t[:, :borde] = a[:, w - borde:] * (1 - k) + a[:, :borde] * k
    t = np.concatenate([t, t, t], axis=1)  # 3 vueltas: el recorte de 480 cabe en cualquier punto de una vuelta
    return Image.fromarray(np.clip(t + 0.5, 0, 255).astype(np.uint8), 'RGBA')


def rampa_alfa(im, arriba=0, abajo=0):
    a = np.asarray(im).astype(np.float32).copy()
    h = a.shape[0]
    y = np.arange(h)[:, None]
    f = np.ones((h, 1))
    if arriba:
        f = np.minimum(f, np.clip(y / arriba, 0, 1))
    if abajo:
        f = np.minimum(f, np.clip((h - 1 - y) / abajo, 0, 1))
    a[:, :, 3] *= f
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


# 1) Cielo y mar (480x270, opaco) y acantilado con el faro (240x270, transparente; va pegado a la derecha)
guardar(luz(abrir('cielo.png'), 0.78, 0.02), 'noche-cielo.png')
guardar(luz(abrir('acantilado.png'), 0.72, 0.03), 'noche-acantilado.png')

# 2) Nubes y olas: tiras continuas (tres vueltas de ancho) para desplazar el recorte. La tira de nubes trae el borde de
#    arriba cortado en seco: se funde en 14 filas.
guardar(luz(rampa_alfa(continua(abrir('nubes.png'), 64), arriba=14, abajo=6), 0.8), 'noche-nubes.png')
guardar(luz(rampa_alfa(continua(abrir('olas.png'), 64), arriba=4), 0.85), 'noche-olas.png')

# 3) Haz del faro (dibujado): cono que sale de la linterna hacia la izquierda; el origen es el borde derecho, a media
#    altura. Bandas de alfa escalonadas (sin degradado continuo) para que siga siendo pixel art al estirarlo.
L, H = 320, 72
haz = np.zeros((H, L, 4), np.float32)
c = (255, 232, 170)
for x in range(L):
    d = (L - 1 - x) / (L - 1)                     # 0 en la linterna, 1 en la punta
    medio = 2 + d * (H / 2 - 4)
    fuerza = (1 - d) ** 0.45
    for y in range(H):
        r = abs(y - (H - 1) / 2) / medio
        if r > 1:
            continue
        v = fuerza * (1 - r ** 2)
        nivel = np.floor(v * 5) / 5                # 5 escalones
        haz[y, x] = (*c, 255 * 0.9 * nivel)
guardar(Image.fromarray(haz.astype(np.uint8), 'RGBA'), 'noche-haz.png')

# 4) Brillo de la linterna (dibujado): disco en 4 anillos
R = 18
aura = np.zeros((2 * R, 2 * R, 4), np.float32)
for y in range(2 * R):
    for x in range(2 * R):
        r = ((x - R + 0.5) ** 2 + (y - R + 0.5) ** 2) ** 0.5 / R
        if r < 1:
            nivel = np.ceil((1 - r) * 4) / 4
            aura[y, x] = (255, 214, 140, 255 * 0.34 * nivel ** 1.6)
guardar(Image.fromarray(aura.astype(np.uint8), 'RGBA'), 'noche-aura.png')

# 5) Logo VALDREN a la escala del arte (112 px de ancho) con contorno oscuro de 1 px para leerse sobre el cielo.
logo = Image.open(os.path.join(OUT, 'logo.png')).convert('RGBA')
logo = logo.crop(logo.getbbox())
W = 112
peq = logo.resize((W, round(W * logo.height / logo.width)), Image.LANCZOS)
alfa = peq.getchannel('A').point(lambda v: 255 if v > 110 else 0)
peq = peq.convert('RGB').quantize(12).convert('RGBA')
peq.putalpha(alfa)
a = np.asarray(peq)
lienzo = np.zeros((a.shape[0] + 2, a.shape[1] + 2, 4), np.uint8)
lienzo[1:-1, 1:-1] = a
m = lienzo[:, :, 3] > 0
borde = np.zeros_like(m)
for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (1, 1)):
    borde |= np.roll(np.roll(m, dy, 0), dx, 1)
lienzo[borde & ~m] = (16, 22, 28, 230)
guardar(Image.fromarray(lienzo, 'RGBA'), 'noche-logo.png')

# 6) Iconos de clase (32x32, PixelLab, paleta de oro de VALDREN): copia tal cual
for n in sorted(os.listdir(os.path.join(SRC, 'clases'))):
    guardar(abrir(os.path.join('clases', n)), os.path.join('clases', n))

print('listo:', sorted(os.listdir(OUT)))

# 7) Haz hacia la derecha (el mismo, reflejado) para el barrido de vuelta
guardar(Image.open(os.path.join(OUT, 'noche-haz.png')).transpose(Image.FLIP_LEFT_RIGHT), 'noche-haz-der.png')

# 8) Sombra bajo el personaje elegido (elipse de 32x8 en 3 escalones; se dibuja a x3)
sw, sh = 32, 8
so = np.zeros((sh, sw, 4), np.float32)
for y in range(sh):
    for x in range(sw):
        r = (((x + 0.5 - sw / 2) / (sw / 2)) ** 2 + ((y + 0.5 - sh / 2) / (sh / 2)) ** 2) ** 0.5
        if r < 1:
            so[y, x] = (10, 14, 22, 255 * (0.25 + 0.35 * np.ceil((1 - r) * 3) / 3))
guardar(Image.fromarray(so.astype(np.uint8), 'RGBA'), 'noche-sombra.png')
