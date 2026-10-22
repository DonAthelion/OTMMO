"""Valida un <clase>.json contra REGLAS.md: python3 validar.py druida.json"""
import json, re, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
mal = []
for e in d["especializaciones"]:
    T = e["talentos"]; pos = {}; por_id = {t["id"]: t for t in T}
    tot = sum(t["rangos"] for t in T)
    if not 13 <= len(T) <= 15: mal.append(f"{e['id']}: {len(T)} talentos")
    if not 55 <= tot <= 60: mal.append(f"{e['id']}: {tot} rangos")
    iconos = [t["icono"] for t in T] + [e["firma"]["icono"]]
    if len(set(iconos)) != len(iconos): mal.append(f"{e['id']}: íconos repetidos {sorted(i for i in iconos if iconos.count(i) > 1)}")
    if any(not 0 <= i < 187 for i in iconos): mal.append(f"{e['id']}: ícono fuera de rango")
    for t in T:
        k = (t["fila"], t["col"])
        if not (1 <= t["fila"] <= 7 and 1 <= t["col"] <= 4): mal.append(f"{t['id']}: fuera de la rejilla")
        if k in pos: mal.append(f"{t['id']} choca con {pos[k]}")
        pos[k] = t["id"]
        if t["rangos"] not in (1, 2, 3, 5): mal.append(f"{t['id']}: rangos {t['rangos']}")
        n = len(re.findall(r"\{([^}]*)\}", t["efecto"]))
        for g in re.findall(r"\{([^}]*)\}", t["efecto"]):
            if len(g.split("/")) != t["rangos"]: mal.append(f"{t['id']}: {{{g}}} no tiene {t['rangos']} valores")
        if t["rangos"] > 1 and n == 0: mal.append(f"{t['id']}: sin valores por rango")
        if len(t["efecto"]) > 110: mal.append(f"{t['id']}: efecto de {len(t['efecto'])} caracteres")
        if "—" in json.dumps(t, ensure_ascii=False): mal.append(f"{t['id']}: raya")
        if (t["tipo"] == "activa") != (t["activa"] is not None): mal.append(f"{t['id']}: activa mal rellenada")
        if t["tipo"] == "activa" and t["rangos"] != 1: mal.append(f"{t['id']}: activa con rangos")
    for t in T:
        r = t["requiere"]
        if not r: continue
        if r not in por_id: mal.append(f"{t['id']}: requiere desconocido {r}"); continue
        q = por_id[r]
        if q["fila"] >= t["fila"]: mal.append(f"{t['id']}: requiere una fila que no es anterior")
        elif q["col"] == t["col"]:
            for f in range(q["fila"] + 1, t["fila"]):
                if (f, t["col"]) in pos: mal.append(f"{t['id']}: la flecha desde {r} cruza {pos[(f, t['col'])]}")
        elif not (q["fila"] == t["fila"] - 1 and abs(q["col"] - t["col"]) == 1):
            mal.append(f"{t['id']}: requiere {r} que no está en la misma columna ni en la fila anterior vecina")
    act = lambda f: [t for t in T if t["fila"] == f and t["tipo"] == "activa"]
    if len(act(4)) != 1: mal.append(f"{e['id']}: fila 4 sin una activa")
    a7 = act(7)
    if len(a7) != 1: mal.append(f"{e['id']}: fila 7 sin una activa")
    elif not a7[0]["requiere"] or por_id[a7[0]["requiere"]]["fila"] != 6: mal.append(f"{e['id']}: la definitiva no requiere un talento de la fila 6")
    nreq = sum(1 for t in T if t["requiere"])
    if not 3 <= nreq <= 5: mal.append(f"{e['id']}: {nreq} requisitos")
    # Alcanzable: suma de rangos en filas < f debe permitir 5*(f-1)
    for f in range(2, 8):
        antes = sum(t["rangos"] for t in T if t["fila"] < f)
        if antes < 5 * (f - 1): mal.append(f"{e['id']}: la fila {f} no se puede abrir ({antes} rangos antes)")
    print(f"{e['nombre']}: {len(T)} talentos, {tot} rangos, {nreq} requisitos")
print("OK" if not mal else "\n".join(mal))
