"""Servicio de fotos del juego (plan Portador de Luz, parte 4: fotos en marcos y galería con votos). 31-oct-2026.

El cliente hace la foto, pide al juego un permiso de un solo uso (opcode 160 «T», server/scripts/fotos/fotos.lua) y la
sube aquí por HTTP. Este servicio es la única puerta de entrada de imágenes:

  POST /fotos/subir?t=PERMISO&titulo=...   cuerpo = la imagen (PNG o WebP, como mucho MAX_SUBIDA bytes)
  GET|POST /fotos/img/<clave>-<v>.png       lo que pinta el cliente: g (vista grande), s / e (textura del marco en una
                                            pared con gancho al sur / al este). Solo fotos pendientes o aprobadas.
  GET /fotos/salud

Seguridad: el tipo se mira por la firma de los bytes y Pillow tiene que poder decodificarla entera (no se mira la
extensión ni el Content-Type); la imagen se vuelve a codificar desde los píxeles (sin EXIF, ICC ni texto), con nombre
aleatorio (secrets.token_hex), extensión fija y sin nada ejecutable. Lo que sirve la web (WebP grande y miniatura) lo
lee la portada del volumen en solo lectura y solo si la foto está aprobada (plugin/otmmo/galeria-imagen.php).

Archivos en FOTOS_DIR (volumen /var/lib/otmmo-fotos, fuera de git):
  <clave>.webp     la foto (como mucho 1280 px de lado y 1 MB)       → web y panel
  <clave>-t.webp   miniatura de 480 px                                → cuadrícula de la galería y cola del panel
  <clave>-g.png    vista grande del cliente (como mucho 640×400, 256 colores)
  <clave>-s.png    textura del marco en una pared con gancho al sur (4× de la casilla, 256×256)
  <clave>-e.png    lo mismo con gancho al este
Tablas: server/sql/20261031_fotos.sql (las crea también este servicio al arrancar).
"""
import hashlib
import io
import json
import os
import re
import secrets
import threading
import time
import unicodedata
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

import pymysql
from PIL import Image, ImageDraw

DB = dict(
    host=os.environ.get("DB_HOST", "db"),
    user=os.environ.get("DB_USER", "otmmo"),
    password=os.environ["DB_PASSWORD"],
    database=os.environ.get("DB_NAME", "otmmo"),
    charset="utf8mb4",
    autocommit=False,
)
DIR = os.environ.get("FOTOS_DIR", "/fotos")
PUERTO = int(os.environ.get("FOTOS_PUERTO", "8091"))

# Límites (a revisar: vault OT-MMO/premium/plan-portador-y-casas.md, parte 4).
MAX_SUBIDA = 4 * 1024 * 1024   # lo que manda el motor es un PNG casi sin comprimir: se acepta hasta 4 MB y se re-codifica
MAX_GUARDADA = 1024 * 1024     # la foto que se guarda (WebP) no pasa de 1 MB
LADO_MAX = 1280                # ni de ancho ni de alto
LADO_MIN = 160
PIXELES_MAX = 4096 * 4096      # bomba de descompresión: Pillow se niega por encima
POR_PERSONAJE = 30             # fotos vivas (pendientes + aprobadas) por personaje
PENDIENTES_CUENTA = 10         # sin revisar a la vez por cuenta
POR_HORA_CUENTA = 6
POR_DIA_CUENTA = 20
ESPERA_ENTRE = 15              # segundos entre dos subidas del mismo personaje
POR_HORA_IP = 30               # intentos (con o sin éxito) por IP
TITULO_MAX = 60
PURGA_RECHAZADAS = 7 * 86400

Image.MAX_IMAGE_PIXELS = PIXELES_MAX
CLAVE_RE = re.compile(r"^/fotos/img/([0-9a-f]{32})-([gse])\.png$")

TABLAS = [
    """CREATE TABLE IF NOT EXISTS `otmmo_fotos` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY, `clave` CHAR(32) NOT NULL, `player_id` INT NOT NULL, `account_id` INT NOT NULL,
	`titulo` VARCHAR(60) NOT NULL DEFAULT '', `creado` INT NOT NULL, `ancho` SMALLINT NOT NULL DEFAULT 0, `alto` SMALLINT NOT NULL DEFAULT 0,
	`bytes` INT NOT NULL DEFAULT 0, `estado` TINYINT NOT NULL DEFAULT 0, `motivo` VARCHAR(255) NOT NULL DEFAULT '',
	`moderador` VARCHAR(100) NOT NULL DEFAULT '', `moderado` INT NOT NULL DEFAULT 0, `votos` INT NOT NULL DEFAULT 0,
	`avisado` TINYINT NOT NULL DEFAULT 0, `discord` TINYINT NOT NULL DEFAULT 0, `archivos` TINYINT NOT NULL DEFAULT 1,
	UNIQUE KEY `clave` (`clave`), KEY `autor` (`player_id`, `estado`), KEY `cuenta` (`account_id`, `creado`),
	KEY `cola` (`estado`, `creado`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
    """CREATE TABLE IF NOT EXISTS `otmmo_fotos_votos` (
	`foto_id` INT NOT NULL, `account_id` INT NOT NULL, `fecha` INT NOT NULL,
	PRIMARY KEY (`foto_id`, `account_id`), KEY `fecha` (`fecha`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
    """CREATE TABLE IF NOT EXISTS `otmmo_fotos_tokens` (
	`token` CHAR(64) NOT NULL PRIMARY KEY, `player_id` INT NOT NULL, `account_id` INT NOT NULL, `creado` INT NOT NULL,
	`caduca` INT NOT NULL, `usado` TINYINT NOT NULL DEFAULT 0, KEY `caduca` (`caduca`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
]

_hits, _hits_lock = {}, threading.Lock()


def permitido(ip, limite, ventana=3600):
    ahora = time.time()
    with _hits_lock:
        t = [x for x in _hits.get(ip, []) if ahora - x < ventana]
        ok = len(t) < limite
        if ok:
            t.append(ahora)
        _hits[ip] = t
        return ok


def ip_cliente(xff, peer):
    """Como server/cuentas/cuentas.py: la última IP pública de X-Forwarded-For leyendo de derecha a izquierda."""
    import ipaddress
    for parte in reversed([x.strip() for x in (xff or "").split(",") if x.strip()]):
        try:
            if not ipaddress.ip_address(parte).is_private:
                return parte
        except ValueError:
            continue
    return peer


def db():
    return pymysql.connect(**DB)


def crear_tablas():
    c = db()
    try:
        with c.cursor() as cur:
            for t in TABLAS:
                cur.execute(t)
        c.commit()
    finally:
        c.close()


def limpiar_titulo(t):
    """Una línea, sin caracteres de control, espacios juntos, como mucho TITULO_MAX caracteres."""
    t = "".join(ch for ch in (t or "") if unicodedata.category(ch)[0] != "C")
    t = re.sub(r"\s+", " ", t).strip()
    return t[:TITULO_MAX].strip()


def tipo_real(datos):
    if datos[:8] == b"\x89PNG\r\n\x1a\n":
        return "PNG"
    if len(datos) > 12 and datos[:4] == b"RIFF" and datos[8:12] == b"WEBP":
        return "WEBP"
    return None


def decodificar(datos):
    """Imagen RGB limpia (solo píxeles) o ValueError con el motivo para el jugador."""
    tipo = tipo_real(datos)
    if not tipo:
        raise ValueError("La foto tiene que ser PNG o WebP.")
    try:
        im = Image.open(io.BytesIO(datos))
        if im.format != tipo:
            raise ValueError("Formato inesperado.")
        im.verify()  # estructura; después hay que volver a abrir
        im = Image.open(io.BytesIO(datos))
        im.load()
    except (Image.DecompressionBombError, OSError, SyntaxError, ValueError, Image.UnidentifiedImageError):
        raise ValueError("No se pudo leer la imagen.")
    if getattr(im, "n_frames", 1) > 1:
        im.seek(0)
    w, h = im.size
    if w < LADO_MIN or h < LADO_MIN // 2:
        raise ValueError("La foto es demasiado pequeña.")
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        fondo = Image.new("RGB", im.size, (16, 22, 28))
        fondo.paste(im, mask=im.getchannel("A"))
        im = fondo
    else:
        im = im.convert("RGB")
    # solo los píxeles: una imagen nueva no arrastra EXIF, ICC, texto ni nada del archivo original
    limpia = Image.new("RGB", im.size)
    limpia.paste(im)
    return limpia


def encajar(im, lado):
    im = im.copy()
    im.thumbnail((lado, lado), Image.Resampling.LANCZOS)
    return im


def webp(im, maximo, calidad=84):
    while True:
        b = io.BytesIO()
        im.save(b, "WEBP", quality=calidad, method=4)
        if b.tell() <= maximo or calidad <= 40:
            return b.getvalue()
        calidad -= 8


def png(im):
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return b.getvalue()


# ── Textura del marco en la pared ──────────────────────────────────────────────────────────────────────────────────
# Coordenadas del objeto de 64×64 del marco (el «picture» 2639 de Tibia: su variante con gancho al sur es un
# paralelogramo con la altura en diagonal arriba-izquierda; la del este, en columnas). Una pared tiene la cara a la vista
# de 32 de ancho: a la altura h sobre el suelo, la cara sur va de x = 32-h a 64-h en la fila y = 64-h, y la cara este de
# y = 32-h a 64-h en la columna x = 64-h. El cuadro: ANCHO_M de ancho y ALTO_M de alto, desde la altura BASE_M,
# a MARGEN_M del canto de la pared. K = escala de la textura (más detalle con el zoom del cliente).
K = 4
ANCHO_M, ALTO_M, BASE_M, MARGEN_M = 28, 20, 9, 2
MARCO_OSCURO, MARCO_ORO, MARCO_SOMBRA = (22, 16, 10), (199, 168, 107), (110, 82, 44)


def enmarcado(im):
    """La foto recortada a la proporción del cuadro, con su moldura (oscuro, oro, sombra) pintada alrededor."""
    fw, fh = ANCHO_M * 16, ALTO_M * 16
    borde = 30
    dentro = (fw - 2 * borde, fh - 2 * borde)
    w, h = im.size
    obj = dentro[0] / dentro[1]
    if w / h > obj:
        nw = int(h * obj)
        im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
    else:
        nh = int(w / obj)
        im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    im = im.resize(dentro, Image.Resampling.LANCZOS)
    f = Image.new("RGB", (fw, fh), MARCO_ORO)
    d = ImageDraw.Draw(f)
    d.rectangle((0, 0, fw - 1, fh - 1), outline=MARCO_OSCURO, width=9)
    d.rectangle((borde - 5, borde - 5, fw - borde + 4, fh - borde + 4), outline=MARCO_SOMBRA, width=6)
    d.line((10, 11, fw - 11, 11), fill=(232, 211, 162), width=3)  # luz del canto de arriba
    f.paste(im, (borde, borde))
    return f


def pared(im, gancho):
    """Textura RGBA de 64K×64K: la foto enmarcada, deformada como un cuadro colgado en la cara sur o este de la pared."""
    f = enmarcado(im)
    fw, fh = f.size
    W, H, hb, m = ANCHO_M, ALTO_M, BASE_M, MARGEN_M
    if gancho == "s":
        # u = (sx - sy + 32 - m) / W ; v = (sy + hb + H - 64) / H   con sx = X/K, sy = Y/K
        coef = (fw / (W * K), -fw / (W * K), fw * (32 - m) / W,
                0, fh / (H * K), fh * (hb + H - 64) / H)
    else:
        # u = 1 - (sy - sx + 32 - m) / W ; v = (sx + hb + H - 64) / H   (la izquierda de la foto queda al sur)
        coef = (fw / (W * K), -fw / (W * K), fw - fw * (32 - m) / W,
                fh / (H * K), 0, fh * (hb + H - 64) / H)
    lado = 64 * K
    rgb = f.transform((lado, lado), Image.Transform.AFFINE, coef, resample=Image.Resampling.BICUBIC)
    mascara = Image.new("L", (fw, fh), 255).transform((lado, lado), Image.Transform.AFFINE, coef,
                                                       resample=Image.Resampling.BILINEAR, fill=0)
    rgb.putalpha(mascara)
    return rgb


def derivados(im):
    """{sufijo: bytes} de todo lo que se guarda."""
    grande = encajar(im, LADO_MAX)
    principal = webp(grande, MAX_GUARDADA)
    vista = im.copy()
    vista.thumbnail((640, 400), Image.Resampling.LANCZOS)
    # el cliente solo lee PNG: con 256 colores (pixel art) pesa la mitad y se descarga antes
    vista = vista.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG)
    return {
        ".webp": principal,
        "-t.webp": webp(encajar(im, 480), 200 * 1024, 80),
        "-g.png": png(vista),
        "-s.png": png(pared(im, "s")),
        "-e.png": png(pared(im, "e")),
    }, grande.size, len(principal)


def guardar(clave, archivos):
    for suf, datos in archivos.items():
        final = os.path.join(DIR, clave + suf)
        tmp = final + ".tmp"
        with open(tmp, "wb") as fh:
            fh.write(datos)
        os.chmod(tmp, 0o644)
        os.replace(tmp, final)


def borrar_archivos(clave):
    for suf in (".webp", "-t.webp", "-g.png", "-s.png", "-e.png"):
        try:
            os.remove(os.path.join(DIR, clave + suf))
        except FileNotFoundError:
            pass


def subir(token, titulo, datos):
    """(código HTTP, cuerpo) — el cuerpo siempre es {"ok", "mensaje", ...}."""
    if not token or not re.fullmatch(r"[0-9a-f]{32}", token):
        return 403, {"ok": False, "mensaje": "Permiso de subida no válido. Vuelve a intentarlo."}
    ahora = int(time.time())
    c = db()
    try:
        with c.cursor() as cur:
            cur.execute("SELECT `player_id`, `account_id` FROM `otmmo_fotos_tokens` WHERE `token` = %s AND `usado` = 0"
                        " AND `caduca` > %s FOR UPDATE", (hashlib.sha256(token.encode()).hexdigest(), ahora))
            fila = cur.fetchone()
            if not fila:
                c.rollback()
                return 403, {"ok": False, "mensaje": "El permiso de subida caducó. Vuelve a intentarlo."}
            pid, cuenta = fila
            cur.execute("UPDATE `otmmo_fotos_tokens` SET `usado` = 1 WHERE `token` = %s",
                        (hashlib.sha256(token.encode()).hexdigest(),))
            c.commit()  # el permiso se gasta aunque la foto no valga: un solo intento por permiso
            cur.execute("SELECT SUM(`player_id` = %s AND `estado` IN (0, 1)), SUM(`estado` = 0),"
                        " SUM(`creado` > %s), SUM(`creado` > %s), MAX(IF(`player_id` = %s, `creado`, 0))"
                        " FROM `otmmo_fotos` WHERE `account_id` = %s",
                        (pid, ahora - 3600, ahora - 86400, pid, cuenta))
            vivas, pendientes, hora, dia, ultima = [int(x or 0) for x in cur.fetchone()]
            if vivas >= POR_PERSONAJE:
                return 429, {"ok": False, "mensaje": f"Ya tienes {POR_PERSONAJE} fotos. Borra alguna para hacer sitio."}
            if pendientes >= PENDIENTES_CUENTA:
                return 429, {"ok": False, "mensaje": "Tienes muchas fotos esperando revisión. Espera a que el staff las mire."}
            if hora >= POR_HORA_CUENTA or dia >= POR_DIA_CUENTA:
                return 429, {"ok": False, "mensaje": "Has subido muchas fotos seguidas. Prueba más tarde."}
            if ahora - ultima < ESPERA_ENTRE:
                return 429, {"ok": False, "mensaje": "Espera unos segundos antes de guardar otra foto."}
        try:
            im = decodificar(datos)
        except ValueError as e:
            return 400, {"ok": False, "mensaje": str(e)}
        archivos, (ancho, alto), tam = derivados(im)
        clave = secrets.token_hex(16)
        guardar(clave, archivos)
        try:
            with c.cursor() as cur:
                cur.execute("INSERT INTO `otmmo_fotos` (`clave`, `player_id`, `account_id`, `titulo`, `creado`, `ancho`, `alto`, `bytes`)"
                            " VALUES (%s, %s, %s, %s, %s, %s, %s, %s)", (clave, pid, cuenta, titulo, ahora, ancho, alto, tam))
                fid = cur.lastrowid
            c.commit()
        except pymysql.err.MySQLError:
            borrar_archivos(clave)
            raise
        print(f"foto {fid} de {pid} ({ancho}x{alto}, {tam} bytes)", flush=True)
        return 200, {"ok": True, "id": fid, "quedan": POR_PERSONAJE - vivas - 1,
                     "mensaje": "Foto guardada. Ya puedes colgarla en un marco de tu casa; el staff la revisará para la galería."}
    except pymysql.err.MySQLError:
        c.rollback()
        raise
    finally:
        c.close()


def imagen(clave, v):
    """Bytes de la variante pedida o None (no existe, rechazada o borrada)."""
    c = db()
    try:
        with c.cursor() as cur:
            cur.execute("SELECT 1 FROM `otmmo_fotos` WHERE `clave` = %s AND `estado` IN (0, 1)", (clave,))
            if not cur.fetchone():
                return None
    finally:
        c.close()
    try:
        with open(os.path.join(DIR, f"{clave}-{v}.png"), "rb") as fh:
            return fh.read()
    except FileNotFoundError:
        return None


def purgar():
    """Cada 10 min: archivos de las borradas y de las rechazadas hace más de 7 días; permisos viejos."""
    while True:
        try:
            c = db()
            try:
                with c.cursor() as cur:
                    cur.execute("SELECT `id`, `clave` FROM `otmmo_fotos` WHERE `archivos` = 1 AND (`estado` = 3 OR"
                                " (`estado` = 2 AND `moderado` < %s)) LIMIT 200", (int(time.time()) - PURGA_RECHAZADAS,))
                    for fid, clave in cur.fetchall():
                        borrar_archivos(clave)
                        cur.execute("UPDATE `otmmo_fotos` SET `archivos` = 0 WHERE `id` = %s", (fid,))
                    cur.execute("DELETE FROM `otmmo_fotos_tokens` WHERE `caduca` < %s", (int(time.time()) - 86400,))
                c.commit()
            finally:
                c.close()
        except pymysql.err.MySQLError as e:
            print(f"purga: {e}", flush=True)
        time.sleep(600)


class Handler(BaseHTTPRequestHandler):
    server_version = "fotos"
    sys_version = ""

    def responder(self, codigo, cuerpo, tipo="application/json; charset=windows-1252", cache="no-store"):
        if isinstance(cuerpo, dict):
            # el cliente pinta cp1252 (como cuentas.py)
            cuerpo = json.dumps(cuerpo, ensure_ascii=False).encode("cp1252", errors="replace")
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(cuerpo)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", cache)
        self.send_header("Content-Security-Policy", "default-src 'none'")
        self.end_headers()
        self.wfile.write(cuerpo)

    def leer_cuerpo(self, maximo):
        try:
            n = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return None
        if n <= 0 or n > maximo:
            return None
        return self.rfile.read(n)

    def servir_imagen(self, ruta):
        m = CLAVE_RE.match(ruta)
        if not m:
            return self.responder(404, {"ok": False, "mensaje": "No existe."})
        datos = imagen(m.group(1), m.group(2))
        if datos is None:
            return self.responder(404, {"ok": False, "mensaje": "No existe."})
        self.responder(200, datos, "image/png", "private, max-age=3600")

    def do_GET(self):
        ruta = urlsplit(self.path).path
        try:
            if ruta == "/fotos/salud":
                return self.responder(200, {"ok": True})
            return self.servir_imagen(ruta)
        except pymysql.err.MySQLError as e:
            print(f"error de base de datos: {e}", flush=True)
            self.responder(503, {"ok": False, "mensaje": "Error del servidor."})

    def do_POST(self):
        partes = urlsplit(self.path)
        ip = ip_cliente(self.headers.get("X-Forwarded-For"), self.client_address[0])
        try:
            if partes.path.startswith("/fotos/img/"):
                # el cliente web solo recibe respuestas de POST (protocolhttp.cpp: fetch síncrono), así que también aquí
                self.leer_cuerpo(256)
                return self.servir_imagen(partes.path)
            if partes.path.rstrip("/") != "/fotos/subir":
                return self.responder(404, {"ok": False, "mensaje": "No existe."})
            if not permitido(ip, POR_HORA_IP):
                return self.responder(429, {"ok": False, "mensaje": "Demasiados intentos. Prueba más tarde."})
            datos = self.leer_cuerpo(MAX_SUBIDA)
            if datos is None:
                return self.responder(413, {"ok": False, "mensaje": "La foto es demasiado grande."})
            q = parse_qs(partes.query)
            # el cliente manda cp1252 en la URL (%F1 = ñ); la web o una prueba, UTF-8
            try:
                titulo = parse_qs(partes.query, encoding="utf-8", errors="strict").get("titulo", [""])[0]
            except UnicodeDecodeError:
                titulo = parse_qs(partes.query, encoding="cp1252", errors="replace").get("titulo", [""])[0]
            codigo, cuerpo = subir(q.get("t", [""])[0], limpiar_titulo(titulo), datos)
            self.responder(codigo, cuerpo)
        except pymysql.err.MySQLError as e:
            print(f"error de base de datos: {e}", flush=True)
            self.responder(503, {"ok": False, "mensaje": "Error del servidor. Intenta de nuevo."})

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    os.makedirs(DIR, exist_ok=True)
    crear_tablas()
    threading.Thread(target=purgar, daemon=True).start()
    print(f"fotos en :{PUERTO}, archivos en {DIR}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PUERTO), Handler).serve_forever()
