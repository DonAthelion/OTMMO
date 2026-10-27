# Monta images/elite-retrato.png: aro de oro del retrato + el dragón de PixelLab (dragon-pixellab.png) reflejado.
# Uso: python3 retrato.py 18m 8 2 40   (candidato, dx, dy, x del hueco del retrato)
import sys
from PIL import Image, ImageOps
idx, dx, dy = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
O=(16,22,28,255); L=(199,168,107,255); G=(147,125,91,255); D=(99,81,52,255); H=(238,209,151,255)
W,Hh=(int(sys.argv[4]) if len(sys.argv)>4 else 28)+64,88
im=Image.new('RGBA',(W,Hh),(0,0,0,0))
hx,hy,hs=int(sys.argv[4]) if len(sys.argv)>4 else 28,16,56
for i in range(-2,hs+2):
    for (x,y) in ((hx+i,hy-2),(hx+i,hy+hs+1),(hx-2,hy+i),(hx+hs+1,hy+i)): im.putpixel((x,y),O)
for i in range(-1,hs+1):
    im.putpixel((hx+i,hy-1),L); im.putpixel((hx+i,hy+hs),D); im.putpixel((hx-1,hy+i),G); im.putpixel((hx+hs,hy+i),G)
# remaches en las esquinas de la derecha
for (x,y) in ((hx+hs,hy-1),(hx+hs,hy+hs)): im.putpixel((x,y),H)
d=ImageOps.mirror(Image.open('dragon-pixellab.png').convert('RGBA'))
im.alpha_composite(d,(dx,dy))
for y in range(hy,hy+hs):
    for x in range(hx,hx+hs): im.putpixel((x,y),(0,0,0,0))
im.save('elite-retrato.png')
fondo=Image.new('RGBA',(W,Hh),(25,33,39,255)); fondo.alpha_composite(im)
fondo.resize((W*4,Hh*4),Image.NEAREST).save('ver-retrato.png')
