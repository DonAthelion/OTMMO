#!/usr/bin/env python3
"""Arte PROPIO (no del OpenTibia Sprite Pack) en los appearances del cliente y del servidor: el del Bardo
(arte/bardo, 27-oct) y el del Gunslinger (arte/gunslinger, 27-oct: armas 60140-60178 con los flags de la ballesta 3349,
efectos 423-426, misiles 122-123, atuendos 2102/2103; parte hecha con PixelLab, ver arte/bardo/pixellab.md y CREDITOS.md).

No se corre solo: lo llama scripts/anadir-criaturas.py (el ÚNICO camino que escribe los appearances), detrás de las
criaturas y del OTSP, siempre desde el respaldo. Qué añade:
  - objetos 60100-60138: los instrumentos (arte/bardo/instrumentos.json + instrumentos/<id>.png, 32×32). Los flags se
    copian de un arma de Tibia del mismo tipo (maza 3286 para la percusión y las bandurrias; varita 3074 para flautas,
    cuernos, liras y arpas): ranura de mano, tipo de arma, calidad (marco de rareza); el mercado y el nombre, propios;
    sin la lista de NPC de Tibia que los compran.
  - efectos 420-422 (arte/bardo/efectos/<id>/NN.png, 32×32 o 64×64, una pasada a 100 ms por cuadro).
  - misiles 120-121 (arte/bardo/misiles/<id>/0..8.png, 32×32, rejilla 3×3 de direcciones).
  - atuendos de jugador 2100/2101 (arte/bardo/atuendos/<carpeta>/: base, mascara, montado, montado_mascara en láminas
    de 9×4 casillas de 64; ver arte/bardo/exportar_atuendo.py). Se copian la estructura y los flags del Ciudadano
    (128/136): 4 direcciones, reposo + 8 pasos, addons vacíos (no tienen) y la capa de máscara de colores.
Lo que no tenga PNG se salta con un aviso (no se escribe nada a medias de esa pieza).
"""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
ARTE = RAIZ / "arte/bardo"
MARCA = "otmmo-propio"
EFECTOS = {420: "Destello afinado", 421: "Onda de sonido", 422: "Himno"}
MISILES = {120: "Nota disonante", 121: "Nota dorada"}
ATUENDOS = [("trovador", 2100, 128), ("trovadora", 2101, 136)]  # carpeta, id nuevo, atuendo de Tibia que da la estructura
# Gunslinger (27-oct, arte/gunslinger): armas 60140-60178, efectos 423-426, misiles 122-123, atuendos 2102/2103
ARTE_G = RAIZ / "arte/gunslinger"
EFECTOS_G = {423: "Fogonazo", 424: "Impacto de bala", 425: "Recarga dorada", 426: "Encasquillado"}
MISILES_G = {122: "Bala", 123: "Bala dorada"}
ATUENDOS_G = [("pistolero", 2102, 128), ("pistolera", 2103, 136)]
LAYOUT = {(32, 32): 0, (32, 64): 1, (64, 32): 2, (64, 64): 3}


def _campos_otsp():
    import importlib.util
    spec = importlib.util.spec_from_file_location("importar_otsp", RAIZ / "scripts/importar-otsp.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def _cosa(AC, data, campo, cid):
    for f, t, v, _ in AC.campos(data):
        if f == campo:
            for f2, t2, v2, _ in AC.campos(v):
                if f2 == 1:
                    if v2 == cid:
                        return v
                    break
    return None


def _flags_de(AC, msg):
    for f, t, v, _ in AC.campos(msg):
        if f == 3:
            return v
    return b""


def _flags_objeto(AC, OT, base_flags, nid, nombre):
    """Flags del arma de Tibia sin su mercado ni sus NPC, con el mercado propio."""
    partes, categoria = [], None
    for f, t, v, crudo in AC.campos(base_flags):
        if f == 40:
            continue  # NPC de Tibia que lo compran/venden
        if f == 36:
            categoria = next(v2 for f2, t2, v2, _ in AC.campos(v) if f2 == 1)
            continue
        if f == 44:
            partes.append(AC.ld(44, OT.vi(1, nid)))  # el objeto que «enseña» (propio)
            continue
        partes.append((f, crudo))
    out = []
    for f, crudo in [p if isinstance(p, tuple) else (None, p) for p in partes]:
        out.append(crudo)
    mercado = AC.ld(36, OT.vi(1, categoria or 21) + OT.vi(2, nid) + OT.vi(3, nid) + AC.ld(4, nombre.encode("cp1252")))
    # el orden de los campos no importa en protobuf; el mercado va al final
    return b"".join(out) + mercado


def construir(AC, base, siguiente, things):
    """base = appearances del respaldo; siguiente = primer sprite libre. Devuelve (bytes, entradas del catálogo, siguiente)."""
    OT = _campos_otsp()
    piezas = []  # (tipo, id, g, [imágenes], flags, nombre)
    # instrumentos
    inst = json.loads((ARTE / "instrumentos.json").read_text(encoding="utf-8"))["instrumentos"]
    mazo, varita = _flags_de(AC, _cosa(AC, base, 1, 3286)), _flags_de(AC, _cosa(AC, base, 1, 3074))
    faltan = []
    for e in inst:
        png = ARTE / "instrumentos" / f"{e['id']}.png"
        if not png.exists():
            faltan.append(e["id"])
            continue
        im = Image.open(png).convert("RGBA")
        if im.size != (32, 32):
            sys.exit(f"{png}: debe medir 32×32")
        fl = _flags_objeto(AC, OT, mazo if e["familia"] == "guerra" else varita, e["id"], e["nombre"])
        piezas.append(("objeto", e["id"], {"frames": 1, "px": 1, "py": 1, "pz": 1, "layers": 1}, [im], fl, e["nombre"]))
    # armas del Gunslinger: flags de la ballesta de Tibia (3349): ranura de mano, arma a distancia, marco de rareza
    ballesta = _flags_de(AC, _cosa(AC, base, 1, 3349))
    armas_g = ARTE_G / "armas.json"
    for e in (json.loads(armas_g.read_text(encoding="utf-8"))["armas"] if armas_g.exists() else []):
        png = ARTE_G / "armas" / f"{e['id']}.png"
        if not png.exists():
            faltan.append(e["id"])
            continue
        im = Image.open(png).convert("RGBA")
        if im.size != (32, 32):
            sys.exit(f"{png}: debe medir 32×32")
        fl = _flags_objeto(AC, OT, ballesta, e["id"], e["nombre"])
        piezas.append(("objeto", e["id"], {"frames": 1, "px": 1, "py": 1, "pz": 1, "layers": 1}, [im], fl, e["nombre"]))
    # gemas (3-nov, arte/gemas/<tipo>.png, server/scripts/equipo/gemas.lua): flags de la gema roja de Tibia (3039) sin
    # «apilable» (campo 6: cada gema lleva su marco de rareza), con «usar con» (9) y clasificación 1 (48: el tier viaja y
    # el cliente dibuja el marco). 4 objetos por tipo (una rareza cada uno) con la misma imagen.
    gema_base = b"".join(crudo for f, t, v, crudo in AC.campos(_flags_de(AC, _cosa(AC, base, 1, 3039))) if f not in (6, 9, 48))
    gema_base += bytes([0x48, 0x01]) + bytes([0x82, 0x03, 0x02, 0x08, 0x01])
    _spec_g = __import__("importlib.util").util.spec_from_file_location("gi", RAIZ / "scripts/generar-items.py")
    _gi = __import__("importlib.util").util.module_from_spec(_spec_g)
    _spec_g.loader.exec_module(_gi)
    for n, (nombre, _prisma) in enumerate(_gi.tipos_gema()):
        png = RAIZ / "arte/gemas" / f"{n + 1}.png"
        if not png.exists():
            faltan.append(f"gema {n + 1}")
            continue
        im = Image.open(png).convert("RGBA")
        for r, rareza in enumerate(("poco común", "rara", "épica", "legendaria")):
            gid = _gi.GEMA_PRIMERA + n * 4 + r
            fl = _flags_objeto(AC, OT, gema_base, gid, f"{nombre} ({rareza})")
            piezas.append(("objeto", gid, {"frames": 1, "px": 1, "py": 1, "pz": 1, "layers": 1}, [im], fl, f"{nombre} ({rareza})"))
    if faltan:
        print(f"arte propio: sin ícono (se saltan) {faltan}")
    for eid, nombre, raiz in [(k, v, ARTE) for k, v in EFECTOS.items()] + [(k, v, ARTE_G) for k, v in EFECTOS_G.items()]:
        d = raiz / "efectos" / str(eid)
        cuadros = sorted(d.glob("*.png")) if d.exists() else []
        if not cuadros:
            print(f"arte propio: efecto {eid} sin cuadros (se salta)")
            continue
        ims = [Image.open(c).convert("RGBA") for c in cuadros]
        piezas.append(("efecto", eid, {"frames": len(ims), "px": 1, "py": 1, "pz": 1, "layers": 1}, ims, b"", None))
    for mid, nombre, raiz in [(k, v, ARTE) for k, v in MISILES.items()] + [(k, v, ARTE_G) for k, v in MISILES_G.items()]:
        d = raiz / "misiles" / str(mid)
        if not all((d / f"{k}.png").exists() for k in range(9)):
            print(f"arte propio: misil {mid} incompleto (se salta)")
            continue
        ims = [Image.open(d / f"{k}.png").convert("RGBA") for k in range(9)]
        piezas.append(("misil", mid, {"frames": 1, "px": 3, "py": 3, "pz": 1, "layers": 1}, ims, b"", None))
    atuendos = []
    for carpeta, oid, base_id, raiz in [(*a, ARTE) for a in ATUENDOS] + [(*a, ARTE_G) for a in ATUENDOS_G]:
        d = raiz / "atuendos" / carpeta
        hojas = {k: d / f"{k}.png" for k in ("base", "mascara", "montado", "montado_mascara")}
        if not all(h.exists() for h in hojas.values()):
            print(f"arte propio: atuendo {carpeta} incompleto (se salta)")
            continue
        lam = {k: Image.open(h).convert("RGBA") for k, h in hojas.items()}
        for k, l in lam.items():
            if l.size != (576, 256):
                sys.exit(f"{hojas[k]}: debe medir 576×256 (9×4 casillas de 64)")
        vacio = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        def celda(nombre, col, fila):
            return lam[nombre].crop((col * 64, fila * 64, col * 64 + 64, fila * 64 + 64))
        # orden de appearances: grupo (reposo: 1 cuadro; caminar: 8), cuadro, z (montado), y (addon), x (dirección), capa
        ims = []
        for cuadros, col0 in ((1, 0), (8, 1)):
            for a in range(cuadros):
                for z in range(2):
                    for y in range(3):
                        for x in range(4):
                            for capa in range(2):
                                if y > 0:
                                    ims.append(vacio)
                                else:
                                    n = ("montado" if z else "base") + ("_mascara" if capa else "")
                                    n = "mascara" if n == "base_mascara" else n
                                    ims.append(celda(n, col0 + a, x))
        atuendos.append((oid, base_id, ims))
    # hojas: una por tamaño (las imágenes repetidas comparten sprite)
    por_tam, unico, planes = {}, {}, []
    def ref(im):
        tam = im.size
        if tam not in LAYOUT:
            sys.exit(f"tamaño {tam} sin hoja")
        k = (tam, im.tobytes())
        if k not in unico:
            por_tam.setdefault(tam, []).append(im)
            unico[k] = (tam, len(por_tam[tam]) - 1)
        return unico[k]
    for p in piezas:
        planes.append((p, [ref(im) for im in p[3]]))
    planes_at = [(oid, b, [ref(im) for im in ims]) for oid, b, ims in atuendos]
    entradas, sid = [], {}
    for tam in sorted(por_tam):
        w, h = tam
        cap = (384 // w) * (384 // h)
        lista = por_tam[tam]
        for i in range(0, len(lista), cap):
            trozo = lista[i:i + cap]
            hoja = AC.cip_lzma(OT.hoja_bmp(trozo, w, h))
            fichero = f"sprites-{hashlib.sha256(hoja).hexdigest()}.bmp.lzma"
            (things / fichero).write_bytes(hoja)
            for k in range(len(trozo)):
                sid[(tam, i + k)] = siguiente + k
            entradas.append({"type": "sprite", "file": fichero, "spritetype": LAYOUT[tam], "firstspriteid": siguiente,
                             "lastspriteid": siguiente + len(trozo) - 1, "area": 0, MARCA: f"{w}x{h}"})
            siguiente += len(trozo)
    extra = b""
    for (tipo, nid, g, _, fl, nombre), refs in planes:
        extra += OT.apariencia(tipo, nid, g, [sid[r] for r in refs], fl, nombre)
    for oid, base_id, refs in planes_at:
        b = AC.outfit_de(base, base_id)
        extra += AC.ld(2, AC.renumerar(b, oid, [sid[r] for r in refs]))
    print(f"arte propio: {len(piezas)} cosas y {len(planes_at)} atuendos, {len(sid)} sprites en {len(entradas)} hojas")
    return extra, entradas, siguiente
