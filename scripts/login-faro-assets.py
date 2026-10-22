# Genera data/images/login/* del cliente a partir del kit «El Último Faro» (solo lectura del kit).
# Uso: python3 -I scripts/login-faro-assets.py <dir_kit> client/otclient/data/images/login
import sys, math
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

KIT, OUT = sys.argv[1], sys.argv[2]
BANDA = 41          # banda oscura de arriba (artefacto del recorte) + 2 filas de bloques de mezcla (29-40)
LX, LY = 1600, 201 - BANDA   # linterna medida en el arte (centroide del brillo), ya sin la banda

# 1) Fondo: versión «suave» sin la banda (23-oct: la pixel se veía «super pixelada») -> 1920x1039
fondo = Image.open(KIT + '/fondo_faro_suave_1920x1080.webp').convert('RGB').crop((0, BANDA, 1920, 1080))
fondo.save(OUT + '/fondo.png', optimize=True)

# 2) Logo: recorte al contenido, y el corte duro de abajo y de la derecha se funde (el kit lo trae cortado)
logo = Image.open(KIT + '/logo_valdren_transparente.png').convert('RGBA')
logo = logo.crop(logo.getbbox())
a = np.asarray(logo).astype(np.float32).copy()
h, w = a.shape[:2]
y = np.arange(h)[:, None]; x = np.arange(w)[None, :]
fy = np.clip((h - 1 - y) / 70.0, 0, 1) ** 1.6      # 70 px de fundido abajo
fx = np.clip((w - 1 - x) / 14.0, 0, 1)              # 14 px a la derecha
a[:, :, 3] *= fy * fx
logo = Image.fromarray(a.astype(np.uint8), 'RGBA')
logo = logo.resize((600, round(600 * h / w)), Image.LANCZOS)
# sombra suave debajo (como el drop-shadow del kit): legible sobre la torre iluminada en pantallas estrechas
PAD = 14
lienzo = Image.new('RGBA', (logo.width + 2 * PAD, logo.height + 2 * PAD), (0, 0, 0, 0))
sombra = Image.new('RGBA', lienzo.size, (0, 0, 0, 0))
sombra.paste((4, 8, 12, 255), (PAD, PAD + 4), logo.getchannel('A'))
sombra = sombra.filter(ImageFilter.GaussianBlur(7))
sa = np.asarray(sombra).astype(np.float32); sa[..., 3] *= 0.75
lienzo = Image.alpha_composite(Image.fromarray(sa.astype(np.uint8), 'RGBA'), lienzo)
lienzo.alpha_composite(logo, (PAD, PAD))
logo = lienzo
logo.save(OUT + '/logo.png', optimize=True)

# 3) Haz: cuña cálida hacia la izquierda desde la linterna, a media resolución (va difuminada).
#    El widget lo escala x2. El borde derecho de la imagen = la linterna (centro de giro).
ESC = 2
LARGO, ALTO = 1700 // ESC, 520 // ESC
haz = Image.new('RGBA', (LARGO, ALTO), (0, 0, 0, 0))
cy = ALTO // 2
ang = math.radians(6.5)   # semiapertura
m = Image.new('L', (LARGO, ALTO), 0)
d = ImageDraw.Draw(m)
d.polygon([(LARGO, cy - 2), (0, cy - LARGO * math.tan(ang)), (0, cy + LARGO * math.tan(ang) * 0.75), (LARGO, cy + 2)], fill=255)
m = m.filter(ImageFilter.GaussianBlur(10))
mm = np.asarray(m).astype(np.float32) / 255
xx = np.arange(LARGO)[None, :] / LARGO          # 0 lejos, 1 en la linterna
grad = xx ** 1.35                                # se apaga hacia la izquierda
alpha = mm * grad * 0.42
col = np.zeros((ALTO, LARGO, 4), np.float32)
col[..., 0], col[..., 1], col[..., 2] = 255, 214, 150
col[..., 3] = alpha * 255
Image.fromarray(col.astype(np.uint8), 'RGBA').save(OUT + '/haz.png', optimize=True)

# 4) Aura de la linterna: radial
N = 128
yy, xx = np.mgrid[0:N, 0:N]
r = np.hypot(xx - (N - 1) / 2, yy - (N - 1) / 2) / (N / 2)
al = np.clip(1 - r, 0, 1) ** 2.2
aura = np.zeros((N, N, 4), np.float32)
aura[..., 0], aura[..., 1], aura[..., 2] = 255, 222, 150
aura[..., 3] = al * 255 * 0.85
Image.fromarray(aura.astype(np.uint8), 'RGBA').save(OUT + '/aura.png', optimize=True)

# 5) Reflejo en el mar: elipse muy suave
W2, H2 = 256, 32
yy, xx = np.mgrid[0:H2, 0:W2]
r = np.hypot((xx - (W2 - 1) / 2) / (W2 / 2), (yy - (H2 - 1) / 2) / (H2 / 2))
al = np.clip(1 - r, 0, 1) ** 1.5
ref = np.zeros((H2, W2, 4), np.float32)
ref[..., 0], ref[..., 1], ref[..., 2] = 255, 216, 140
ref[..., 3] = al * 255
Image.fromarray(ref.astype(np.uint8), 'RGBA').save(OUT + '/reflejo.png', optimize=True)
print('ok', fondo.size, logo.size, (LARGO, ALTO), 'linterna', LX, LY)
