"""Sombrero de trovador dibujado en 2D: ala elíptica ancha + copa inclinada arriba-izquierda
(la vertical de Tibia). Coordenadas relativas al centro de la base de la copa.
Devuelve dict (x, y) -> (tono gris 1..8 | 'o', parte)."""


def en_elipse(x, y, cx, cy, a, b):
    return ((x - cx) / a) ** 2 + ((y - cy) / b) ** 2 <= 1.0


def sombrero(a_ala=9.2, b_ala=4.2, a_copa=4.6, b_copa=2.4, alto=(-3.2, -5.2), cola_izq=1.5, caida_der=1.0):
    pix = {}
    tx, ty = alto
    for y in range(-16, 10):
        for x in range(-16, 16):
            px, py = x + 0.5, y + 0.5
            # copa = envolvente de las elipses de base y de tapa
            en_copa = False
            t_hit = None
            for k in range(0, 41):
                t = k / 40
                if en_elipse(px, py, tx * t, ty * t, a_copa * (1 - 0.1 * t), b_copa * (1 - 0.1 * t)):
                    en_copa = True
                    t_hit = t if t_hit is None else max(t_hit, t)
            if en_copa:
                tapa = en_elipse(px, py, tx, ty, a_copa * 0.9 * 0.85, b_copa * 0.9 * 0.85)
                # posición lateral respecto al eje de la copa
                ex = px - tx * t_hit
                lat = ex / a_copa
                if tapa:
                    tono = 2 if lat < -0.3 else 3
                    if abs(lat) < 0.25 and py - ty < 0.3:
                        tono = 4  # hendidura de la tapa
                else:
                    tono = 2 if lat < -0.45 else 3 if lat < 0.15 else 4 if lat < 0.6 else 5
                    if t_hit < 0.22:
                        tono = 6 if lat < 0.3 else 7  # cinta
                pix[(x, y)] = (tono, 'copa')
                continue
            # ala: elipse ancha; el borde izquierdo se levanta y el derecho cae
            dy = 0.0
            nx = px / a_ala
            if nx < -0.55:
                dy = -cola_izq * ((-nx - 0.55) / 0.45) ** 1.5
            elif nx > 0.6:
                dy = caida_der * ((nx - 0.6) / 0.4) ** 1.5
            if en_elipse(px, py - dy, 0.0, 0.6, a_ala, b_ala):
                r = ((px / a_ala) ** 2 + ((py - dy - 0.6) / b_ala) ** 2) ** 0.5
                arriba = (py - dy - 0.6) < 0
                if r > 0.78:
                    tono = 2 if arriba and px < 3 else 5 if not arriba and px > -2 else 4
                else:
                    tono = 3 if px < 0 else 4
                pix[(x, y)] = (tono, 'ala')
    # sombra de la copa sobre el ala (debajo y a la derecha de la copa)
    for (x, y), (t, p) in list(pix.items()):
        if p == 'ala':
            if pix.get((x, y - 1), (0, ''))[1] == 'copa' or pix.get((x - 1, y), (0, ''))[1] == 'copa':
                pix[(x, y)] = (7, 'ala')
            elif pix.get((x + 1, y), (0, ''))[1] == 'copa' or pix.get((x, y + 1), (0, ''))[1] == 'copa':
                pix[(x, y)] = (8, 'ala')
    return pix
