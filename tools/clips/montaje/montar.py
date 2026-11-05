#!/usr/bin/env python3
"""Monta un Short vertical (1080 × 1920) de Ulric: gameplay arriba (recorte central 1:1 de las tomas de tools/clips, sin
escalar: el pixel art queda nítido), Ulric animado abajo sobre el muelle de Vigilia, cartel y subtítulos.

  1) voz:   /root/proyectos/valdren-pregonero/.venv/bin/python voz.py GUION.json TRABAJO/
  2) video: python3 montar.py GUION.json TRABAJO/ SALIDA.mp4

GUION.json: tomas (carpeta de grabar.sh), musica (opcional), lineas[]: dice, cartel, tomas[], pose, animo,
campana (opcional, campanadas antes de la frase), final (cartel de cierre con la marca).
Arte de Ulric: /root/proyectos/valdren-pregonero/arte (capas: pose + caja de cara del ánimo + boca/ojos).
"""
import json, math, os, random, subprocess, sys, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

G, TR, SAL = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3]
AQUI = __file__.rsplit("/", 1)[0]
if not os.path.exists(f"{AQUI}/Cinzel.ttf"):   # OFL, Google Fonts: la de la marca en la web; no va en git
    subprocess.run(["curl", "-sL", "-o", f"{AQUI}/Cinzel.ttf", "https://github.com/google/fonts/raw/main/ofl/cinzel/Cinzel%5Bwght%5D.ttf"], check=True)
ARTE = "/root/proyectos/valdren-pregonero/arte"
W, H, FPS, SR = 1080, 1920, 30, 24000
ARR = 950                       # alto del gameplay (recorte x 420-1500, y 0-950 de la toma 1920×1080: fuera chat y barras)
PANEL = H - ARR
ORO, TEXTO, TEXTO2, FONDO = (193, 161, 107), (233, 228, 216), (201, 208, 211), (16, 22, 28)
PAUSA, CAMPANA, COLA, DESDE = 0.5, 1.5, 1.6, 1.0
random.seed(5)

# --- audio: campana + frases --------------------------------------------------------------------------------------
vj = json.load(open(f"{TR}/voz.json"))
def leer(p):
    with wave.open(p) as w:
        return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
def campanada(f0):
    t = np.arange(int(SR * 1.6)) / SR; s = np.zeros_like(t)
    for r, a, dec in [(1, 1, 2.2), (2.32, .55, 3.5), (2.97, .35, 4.5), (4.18, .25, 6), (5.43, .15, 8)]:
        s += a * np.sin(2 * math.pi * f0 * r * t + random.random()) * np.exp(-dec * t)
    s[:int(SR * .004)] += np.random.uniform(-.6, .6, int(SR * .004))
    return s * 0.16
tramos, t = [], 0.0
for i, l in enumerate(G["lineas"]):
    ini = t + (CAMPANA if l.get("campana") else 0)
    d = vj["dur"][i]
    fin = ini + d + (COLA if l.get("final") else PAUSA)
    tramos.append({"l": l, "t0": t, "voz": ini, "vfin": ini + d, "fin": fin, "campana": (t, ini) if l.get("campana") else None})
    t = fin
DUR = t
voz = np.zeros(int(DUR * SR) + SR, np.float32); audio = voz.copy()
golpes = []
for i, tr in enumerate(tramos):
    a = leer(f"{TR}/voz{i}.wav"); s = int(tr["voz"] * SR); voz[s:s + len(a)] += a
    if tr["campana"]:
        g = tr["campana"][0] + 0.1
        while g < tr["campana"][1] - 0.2: golpes.append(g); g += random.uniform(0.24, 0.32)
audio += voz
for g in golpes:
    c = campanada(1250 * random.uniform(.985, 1.015)); s = int(g * SR); audio[s:s + len(c)] += c[:len(audio) - s]
audio /= max(1, np.abs(audio).max() / 0.95)
with wave.open(f"{TR}/voz_campana.wav", "w") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((audio * 32767).astype(np.int16).tobytes())

# --- gameplay: un tramo por toma, recorte central 1:1 -------------------------------------------------------------
segs = []
for tr in tramos:
    n = len(tr["l"]["tomas"]); d = (tr["fin"] - tr["t0"]) / n
    for k, toma in enumerate(tr["l"]["tomas"]): segs.append((f'{G["tomas"]}/{toma}.mp4', d))
cmd = ["ffmpeg", "-y", "-v", "error"]
for f, d in segs: cmd += ["-ss", str(DESDE), "-t", f"{d:.3f}", "-i", f]
# ×2 entero centrado en el personaje (centro de la vista ≈ 960,477) para paisaje y combate; 1:1 en las tomas con ventanas
VENTANAS = ("talentos", "buscador", "herreria")
def recorte(f):
    if any(v in f for v in VENTANAS): return f"crop=1080:{ARR}:420:0"
    return f"crop=540:{ARR // 2}:690:{477 - ARR // 4},scale=1080:{ARR}:flags=neighbor"
filt = "".join(f"[{i}:v]{recorte(f)},fps={FPS},setsar=1,format=yuv420p[v{i}];" for i, (f, _) in enumerate(segs))
filt += "".join(f"[v{i}]" for i in range(len(segs))) + f"concat=n={len(segs)}:v=1:a=0[out]"
subprocess.run(cmd + ["-filter_complex", filt, "-map", "[out]", "-c:v", "libx264", "-crf", "16", "-preset", "medium", f"{TR}/arriba.mp4"], check=True)

# --- panel de Ulric -----------------------------------------------------------------------------------------------
def fuente(n, s): return ImageFont.truetype(n, s)
VB = f"{ARTE}/fuentes/verdana-bold.ttf"; VR = f"{ARTE}/fuentes/Verdana.ttf"
CART, SUBT, MARCA_P = fuente(VB, 58), fuente(VR, 36), fuente(f"{AQUI}/Cinzel.ttf", 116)
MARCA_P.set_variation_by_name("Bold")
fondo = Image.open(f"{ARTE}/fondo_muelle.png").convert("RGB").resize((384 * 5, 216 * 5), Image.NEAREST)
fondo = fondo.crop((840, 1080 - PANEL, 1920, 1080))
velo = Image.new("RGB", fondo.size, FONDO)
mask = Image.linear_gradient("L").resize(fondo.size).point(lambda v: 235 - int(v * 0.55))   # oscuro arriba (texto), se ve el muelle abajo
base = Image.composite(velo, fondo, mask)
ImageDraw.Draw(base).rectangle((0, 0, W, 2), fill=ORO)
cache = {}
def capa(n):
    if n not in cache: cache[n] = Image.open(f"{ARTE}/ulric_{n}.png").convert("RGBA")
    return cache[n]
CAJA = (46, 30, 86, 68)
def ulric(pose, animo, boca, ojos):
    im = capa(pose).copy(); f = capa(animo).copy()
    if boca: f.paste(capa(animo + "_boca").crop((52, 52, 76, 64)), (52, 52))
    if ojos: f.paste(capa(animo + "_ojos").crop((50, 38, 78, 48)), (50, 38))
    im.paste(f.crop(CAJA), CAJA[:2]); return im.resize((512, 512), Image.NEAREST)
def lineas(txt, f, ancho):
    out, cur = [], ""
    for p in txt.split():
        prueba = (cur + " " + p).strip()
        if f.getlength(prueba) <= ancho: cur = prueba
        else: out.append(cur); cur = p
    return out + ([cur] if cur else [])
def texto(d, xy, s, f, color, sombra=6):
    sh = Image.new("RGBA", (W, PANEL), (0, 0, 0, 0)); ImageDraw.Draw(sh).text(xy, s, font=f, fill=(0, 0, 0, 200), anchor="ma")
    d._image.alpha_composite(sh.filter(ImageFilter.GaussianBlur(sombra)))
    d.text(xy, s, font=f, fill=color, anchor="ma")

N = int(DUR * FPS); spf = SR // FPS
env = np.array([np.sqrt(np.mean(voz[i * spf:(i + 1) * spf] ** 2)) for i in range(N)])
env = np.convolve(env, [.25, .5, .25], "same"); umbral = env.max() * 0.15
parpadeo = set(); tb = 1.2
while tb < DUR: parpadeo.update(range(int(tb * FPS), int(tb * FPS) + 4)); tb += random.uniform(2.5, 5.5)
ff = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{PANEL}", "-r", str(FPS), "-i", "-",
                       "-c:v", "libx264", "-crf", "16", "-preset", "medium", "-pix_fmt", "yuv420p", f"{TR}/abajo.mp4"], stdin=subprocess.PIPE)
boca, quieto = False, 9
for i in range(N):
    t = i / FPS
    tr = next(x for x in tramos if t < x["fin"]) if t < DUR else tramos[-1]
    l = tr["l"]
    if tr["campana"] and t < tr["voz"]:
        pose = "izq" if sum(1 for g in golpes if g <= t) % 2 else "der"
    else:
        pose = l.get("pose", "abajo")
    quiere = env[i] > umbral; quieto += 1
    if quiere != boca and quieto >= 4: boca, quieto = quiere, 0
    fr = base.convert("RGBA"); d = ImageDraw.Draw(fr)
    resp = 2 if math.sin(2 * math.pi * t / 3.6) > 0.2 else 0
    # aparición suave del cartel de cada frase (opacidad por los primeros 0,25 s)
    a = min(1, (t - tr["t0"]) / 0.25)
    if l.get("final"):
        texto(d, (W // 2, 46), "VALDREN", MARCA_P, TEXTO)
        texto(d, (W // 2, 196), l["cartel"], CART, ORO)
    else:
        texto(d, (W // 2, 56), l["cartel"], CART, tuple(int(c * a + FONDO[k] * (1 - a)) for k, c in enumerate(ORO)))
        if t >= tr["voz"] - 0.1:
            for k, s in enumerate(lineas(l["dice"], SUBT, 940)[:3]):
                texto(d, (W // 2, 150 + k * 50), s, SUBT, TEXTO2, 4)
    fr.alpha_composite(ulric(pose, l.get("animo", "neutral"), boca, i in parpadeo), (W // 2 - 256, PANEL - 512 - 150 + resp))
    ff.stdin.write(fr.convert("RGB").tobytes())
ff.stdin.close(); ff.wait()

# --- unir: gameplay arriba, panel abajo, voz + campana + música baja con fundido ----------------------------------
mus = G.get("musica")
cmd = ["ffmpeg", "-y", "-v", "error", "-i", f"{TR}/arriba.mp4", "-i", f"{TR}/abajo.mp4", "-i", f"{TR}/voz_campana.wav"]
if mus:
    cmd += ["-stream_loop", "-1", "-i", mus]
    af = f"[3:a]volume=0.13,afade=t=out:st={DUR - 2:.2f}:d=2,atrim=0:{DUR:.2f}[m];[2:a]aresample=48000[v];[v][m]amix=inputs=2:duration=first:normalize=0[a]"
else:
    af = "[2:a]aresample=48000[a]"
subprocess.run(cmd + ["-filter_complex", f"[0:v][1:v]vstack=inputs=2[vid];{af}", "-map", "[vid]", "-map", "[a]",
                      "-t", f"{DUR:.2f}", "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p",
                      "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", SAL], check=True)
print(f"{SAL}: {DUR:.1f} s, {len(segs)} tomas")
