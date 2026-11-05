# Voz de Ulric por frase (Kokoro em_santa, es-419). Uso: .venv de valdren-pregonero: python voz.py guion.json salida/
import json, sys, soundfile as sf, onnxruntime as ort
from kokoro_onnx import Kokoro
V = "/root/proyectos/valdren-pregonero/voces"
g = json.load(open(sys.argv[1])); out = sys.argv[2]
k = Kokoro(f"{V}/kokoro.onnx", f"{V}/voices.bin")
dur = []
for i, l in enumerate(g["lineas"]):
    a, sr = k.create(l["dice"], voice="em_santa", speed=g.get("velocidad", 0.9), lang="es-419")
    sf.write(f"{out}/voz{i}.wav", a, sr); dur.append(len(a) / sr)
json.dump({"sr": sr, "dur": dur}, open(f"{out}/voz.json", "w"))
print(sr, [round(d, 2) for d in dur], round(sum(dur), 1))
