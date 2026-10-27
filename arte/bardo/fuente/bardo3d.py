"""Piezas del trovador (sombrero, pluma, laúd, correa) dibujadas en 3D y proyectadas
con la proyección oblicua de Tibia (lo vertical se va arriba-izquierda).
Cada pieza devuelve listas de (sx, sy, profundidad, material, luz)."""
import math

EX = (1.0, 0.0)          # x del mundo (este)
EY = (0.35, 0.60)        # y del mundo (sur), acortado y algo diagonal
EZ = (-0.65, -0.85)      # z del mundo (arriba): arriba-izquierda
D = (0.154, 1.417, 1.0)  # hacia la cámara
_L = (-0.55, 0.15, 1.0)
LN = math.sqrt(sum(c * c for c in _L))
LUZ = tuple(c / LN for c in _L)

DIRS = {  # adelante f, derecha del personaje r
    'N': ((0, -1, 0), (1, 0, 0)),
    'E': ((1, 0, 0), (0, 1, 0)),
    'S': ((0, 1, 0), (-1, 0, 0)),
    'O': ((-1, 0, 0), (0, -1, 0)),
}


def add(*v):
    return tuple(sum(c) for c in zip(*v))


def mul(v, k):
    return tuple(c * k for c in v)


def norm(v):
    n = math.sqrt(sum(c * c for c in v)) or 1
    return tuple(c / n for c in v)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def proy(p):
    return (p[0] * EX[0] + p[1] * EY[0] + p[2] * EZ[0], p[0] * EX[1] + p[1] * EY[1] + p[2] * EZ[1])


def punto(out, p, n, mat):
    sx, sy = proy(p)
    out.append((sx, sy, dot(p, D), mat, dot(norm(n), LUZ), dot(norm(n), norm(D))))


def sombrero(d, R=6.3, zb=3.7, hc=4.6, rc=3.5, pluma=True, ala_caida=1.0, girar=0.0):
    f, r = DIRS[d]
    z = (0, 0, 1)
    out = []
    # ala: disco con caída hacia los bordes delante y detrás (sombrero flexible)
    for i in range(0, 61):
        rr = R * i / 60
        for j in range(0, 240):
            t = 2 * math.pi * j / 240
            dirv = add(mul(f, math.cos(t)), mul(r, math.sin(t)))
            caida = ala_caida * (rr / R) ** 2 * (0.55 + 0.45 * math.cos(2 * t))
            # se levanta un poco del lado izquierdo (ala "pícara")
            caida -= 0.9 * (rr / R) ** 2 * max(0, -math.sin(t)) ** 2
            p = add(mul(dirv, rr), (0, 0, zb - caida))
            dz = 2 * ala_caida * rr / R ** 2 + 0.0001
            n = norm(add(mul(dirv, dz * 0.9), z))
            mat = 'ala'
            punto(out, p, n, mat)
            punto(out, p, mul(n, -1), 'ala_abajo')
    # copa: sólido de revolución, se estrecha un poco y cae hacia atrás
    for i in range(0, 41):
        h = hc * i / 40
        rad = rc * (1 - 0.18 * (h / hc) ** 2)
        for j in range(0, 200):
            t = 2 * math.pi * j / 200
            dirv = add(mul(f, math.cos(t)), mul(r, math.sin(t)))
            p = add(mul(dirv, rad), (0, 0, zb + h), mul(f, -0.5 * h / hc))
            n = norm(add(dirv, (0, 0, 0.25)))
            mat = 'cinta' if h < 1.3 else 'copa'
            punto(out, p, n, mat)
    # tapa de la copa, con una hendidura
    for i in range(0, 25):
        rr = rc * 0.82 * i / 24
        for j in range(0, 160):
            t = 2 * math.pi * j / 160
            dirv = add(mul(f, math.cos(t)), mul(r, math.sin(t)))
            hund = 0.8 * math.exp(-(math.cos(t) * rr) ** 2 / 2) * (1 - rr / (rc * 0.82))
            p = add(mul(dirv, rr), (0, 0, zb + hc - hund), mul(f, -0.5))
            n = norm(add(mul(r, 0.5 * math.sin(t) * (rr > 0.5)), (0, 0, 1)))
            punto(out, p, n, 'copa')
    if pluma:
        out += pluma_larga(d, zb, rc)
    return out


def pluma_larga(d, zb, rc, largo=12.0):
    f, r = DIRS[d]
    out = []
    base = add(mul(r, -rc * 0.95), (0, 0, zb + 1.3), mul(f, 0.6))
    for i in range(0, 300):
        t = i / 299
        # sube y se curva hacia atrás, con la punta que cae
        p = add(base, mul(f, -largo * t), mul(r, -2.2 * t), (0, 0, 9.0 * t - 5.5 * t * t))
        tang = norm(add(mul(f, -largo), mul(r, -2.2), (0, 0, 9.0 - 11 * t)))
        ancho = 0.9 * math.sin(math.pi * min(1, t * 1.1)) + 0.3
        lado = norm(cross(tang, (0, 0, 1)))
        if lado == (0, 0, 0):
            lado = r
        up = norm(cross(lado, tang))
        for k in range(-6, 7):
            s = k / 6
            q = add(p, mul(lado, s * ancho))
            n = norm(add(up, mul(lado, s * 0.6)))
            mat = 'pluma_cana' if abs(s) < 0.2 else 'pluma'
            punto(out, q, n, mat)
    return out


def laud(d, centro_z=-11.0, atras=3.5, lado=1.0, incl=0.8, mastil=11.0, giro=None):
    """Laúd a la espalda: caja abombada hacia fuera, mástil sobre el hombro derecho."""
    f, r = DIRS[d]
    z = (0, 0, 1)
    g = {'E': 0.6, 'O': -0.6}.get(d, 0.0) if giro is None else giro
    # girar el laúd alrededor de la vertical para que de lado se vea algo de la caja
    f2 = norm(add(mul(f, math.cos(g)), mul(r, math.sin(g))))
    r = norm(add(mul(r, math.cos(g)), mul(f, -math.sin(g))))
    f = f2
    o = mul(f, -1)                      # hacia fuera de la espalda
    a = norm(add(z, mul(r, incl)))      # eje del laúd (hacia el mástil)
    b = norm(cross(o, a))
    c = add(mul(f, -atras), mul(r, lado), (0, 0, centro_z))
    A, B, C = 5.6, 3.9, 2.4
    out = []
    for i in range(0, 90):
        for j in range(0, 90):
            u = -1 + 2 * i / 89
            v = -1 + 2 * j / 89
            # pera: más ancha abajo
            w = 1 - u * u
            ancho = 1.0 - 0.28 * (u + 1) / 2
            if v * v > w:
                continue
            h = math.sqrt(max(0, w - v * v))
            p = add(c, mul(a, u * A), mul(b, v * B * ancho), mul(o, h * C))
            n = norm(add(mul(a, u / A), mul(b, v / (B * ancho)), mul(o, h / C)))
            ang = math.atan2(v, h + 1e-6)
            costilla = (int((ang + math.pi / 2) / (math.pi / 7)) % 2)
            punto(out, p, n, 'caja2' if costilla else 'caja')
            # tapa (cara pegada a la espalda) por si se ve de canto
            p2 = add(c, mul(a, u * A), mul(b, v * B * ancho))
            punto(out, p2, mul(o, -1), 'tapa')
    # mástil
    for i in range(0, 120):
        u = A * 0.8 + mastil * i / 119
        for k in range(-4, 5):
            for m in range(0, 3):
                p = add(c, mul(a, u), mul(b, k / 4 * 0.95), mul(o, 0.3 + 0.45 * m))
                n = norm(add(o, mul(b, k / 8)))
                punto(out, p, n, 'mastil')
    # clavijero, doblado hacia atrás
    top = add(c, mul(a, A * 0.8 + mastil))
    for i in range(0, 60):
        t = i / 59
        q = add(top, mul(a, 2.6 * t), mul(o, -2.0 * t))
        for k in range(-4, 5):
            for m in range(0, 3):
                p = add(q, mul(b, k / 4 * 1.05), mul(o, 0.45 * m))
                n = norm(add(o, a, mul(b, k / 8)))
                punto(out, p, n, 'clavijero')
    # clavijas doradas
    for t in (0.3, 0.65, 0.95):
        q = add(top, mul(a, 2.6 * t), mul(o, -2.0 * t))
        for s in (-1, 1):
            p = add(q, mul(b, s * 1.8), mul(o, 0.6))
            punto(out, p, add(o, a), 'oro')
    return out


def correa(d):
    """Polilínea de la correa por delante del pecho (mundo, relativa al centro de la cabeza)."""
    f, r = DIRS[d]
    pts = [add(mul(r, 3.5), mul(f, 0.5), (0, 0, -6.5)),
           add(mul(r, 1.0), mul(f, 3.2), (0, 0, -9.5)),
           add(mul(r, -2.0), mul(f, 3.4), (0, 0, -13.5)),
           add(mul(r, -4.0), mul(f, 2.4), (0, 0, -16.5))]
    return [proy(p) + (dot(p, D),) for p in pts]
