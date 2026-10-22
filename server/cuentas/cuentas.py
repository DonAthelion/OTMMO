"""Servicio de creación de cuentas para la ventana «Crear cuenta» de OTClient.

Habla el protocolo que espera client/otclient/modules/client_entergame/createAccount.lua
(el de MyAAC clientcreateaccount.php): POST JSON con "type" = getaccountcreationstatus |
generatecharactername | checkcharactername | checkemail | checkpassword | createaccountandcharacter.

La autoridad es este servicio: el cliente solo propone; aquí se valida todo otra vez antes de escribir.
"""
import hashlib
import json
import os
import random
import re
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pymysql

DB = dict(
    host=os.environ.get("DB_HOST", "db"),
    user=os.environ.get("DB_USER", "otmmo"),
    password=os.environ["DB_PASSWORD"],
    database=os.environ.get("DB_NAME", "otmmo"),
    charset="utf8mb4",
    autocommit=False,
)
WORLD = os.environ.get("SERVER_NAME", "OT-MMO")
CREATE_LIMIT = int(os.environ.get("CREATE_LIMIT_PER_HOUR", "3"))  # cuentas CREADAS por IP y hora
TRY_LIMIT = 30  # intentos de crear (con o sin éxito) por IP y hora: un error de tecleo no debe bloquear
CHECK_LIMIT = 120  # consultas de validación por IP y minuto

# Personaje inicial: ciudad 1 («Refugio») del mapa propio server/world/otmmo.otbm.
TOWN_ID = 1
# Clases de la Fase 1. Los valores base deben coincidir con CLASES en server/scripts/talkactions/clase.lua.
CLASES = {
    "guardian": {"vocation": 4, "vida": 300, "mana": 40, "cap": 470},
    "druida": {"vocation": 2, "vida": 200, "mana": 160, "cap": 420},
    "hechicero": {"vocation": 1, "vida": 180, "mana": 180, "cap": 400},
    "cazador": {"vocation": 3, "vida": 220, "mana": 110, "cap": 440},
    "brujo": {"vocation": 11, "vida": 180, "mana": 180, "cap": 400},
}
# El cliente manda el TEXTO del botón elegido: «male/female» o, traducido en es.lua, «hombre/mujer».
LOOKTYPE = {"male": 128, "female": 136, "hombre": 128, "mujer": 136}
SEX = {"male": 1, "female": 0, "hombre": 1, "mujer": 0}

EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,24}$")
# ponytail: solo A-Z. Canary manda el nombre al cliente tal cual está en la BD (UTF-8) y el cliente
# pinta cp1252, así que «Muñoz» saldría roto en el juego. Acentos y ñ cuando se resuelva la codificación.
NAME_WORD_RE = re.compile(r"^[A-Z][a-z']{1,13}$")
RESERVED = ("gm", "god", "admin", "cm", "tutor", "staff", "soporte", "moderador")
NAME_PARTS = (
    ["Aldric", "Bran", "Caelan", "Dorian", "Edric", "Fenwick", "Garrick", "Hollis", "Ivar", "Jorund",
     "Kael", "Lucan", "Maren", "Nyra", "Orin", "Rowena", "Seren", "Tamsin", "Ulric", "Vesna"],
    ["Ceniza", "Cuervo", "Espina", "Hierro", "Niebla", "Ruina", "Sombra", "Brasa", "Escarcha", "Musgo"],
)

_hits = {}
_hits_lock = threading.Lock()


def allowed(ip, bucket, limit, window, record=True):
    """Ventana deslizante en memoria. ponytail: un solo proceso; si hay varias réplicas, mover a la BD."""
    now = time.time()
    with _hits_lock:
        times = [t for t in _hits.get((ip, bucket), []) if now - t < window]
        if len(times) >= limit:
            _hits[(ip, bucket)] = times
            return False
        if record:
            times.append(now)
        _hits[(ip, bucket)] = times
        return True


def db():
    return pymysql.connect(**DB)


def account_name(email):
    """accounts.name es varchar(32) y UNIQUE; accounts.email no es único. Derivar el nombre del email
    hace que la propia BD impida dos cuentas con el mismo email."""
    return "e" + hashlib.sha1(email.lower().encode()).hexdigest()[:31]


def email_error(email):
    if not email or len(email) > 254 or not EMAIL_RE.match(email):
        return "El email no tiene un formato válido."
    with db() as c, c.cursor() as cur:
        cur.execute("SELECT 1 FROM accounts WHERE email = %s OR name = %s", (email, account_name(email)))
        if cur.fetchone():
            return "Ya existe una cuenta con ese email."
    return None


def password_requirements(pw):
    pw = pw or ""
    return {
        "PasswordLength": 8 <= len(pw) <= 64,
        "HasLowerCase": bool(re.search(r"[a-z]", pw)),
        "HasUpperCase": bool(re.search(r"[A-Z]", pw)),
        "HasNumber": bool(re.search(r"[0-9]", pw)),
        # "InvalidCharacters" en el cliente significa «no tiene caracteres inválidos»: solo ASCII imprimible.
        "InvalidCharacters": bool(pw) and all(33 <= ord(ch) <= 126 for ch in pw),
    }


def name_error(name):
    if not name or not 3 <= len(name) <= 25:
        return "El nombre debe tener entre 3 y 25 letras."
    words = name.split(" ")
    if len(words) > 3 or not all(NAME_WORD_RE.match(w) for w in words):
        return "Usa solo letras sin acentos; cada palabra empieza con mayúscula (máx. 3 palabras)."
    if any(w.lower() in RESERVED for w in words):
        return "Ese nombre está reservado."
    with db() as c, c.cursor() as cur:
        cur.execute("SELECT 1 FROM players WHERE name = %s", (name,))
        if cur.fetchone():
            return "Ese nombre ya está en uso."
    return None


def create(email, password, name, sex, clase):
    """Cuenta + personaje en una sola transacción: o se crean los dos o ninguno."""
    if sex not in SEX:
        return "Elige el sexo del personaje."
    if clase not in CLASES:
        return "Elige la clase del personaje."
    base = CLASES[clase]
    err = email_error(email) or name_error(name)
    if err:
        return err
    if not all(password_requirements(password).values()):
        return "La contraseña no cumple los requisitos."
    # ponytail: SHA1 sin sal porque es lo único que acepta login-server 1.1.4 (deuda D-SEC-1 en docs/DECISIONS.md).
    pw_hash = hashlib.sha1(password.encode()).hexdigest()
    c = db()
    try:
        with c.cursor() as cur:
            cur.execute(
                "INSERT INTO accounts (name, email, password, type, creation) VALUES (%s, %s, %s, 1, %s)",
                (account_name(email), email, pw_hash, int(time.time())),
            )
            account_id = cur.lastrowid
            cur.execute(
                "INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience,"
                " looktype, lookhead, lookbody, looklegs, lookfeet, mana, manamax, town_id, conditions, cap, sex)"
                " VALUES (%s, 1, %s, 1, %s, %s, %s, 0, %s, 78, 106, 116, 95, %s, %s, %s, '', %s, %s)",
                (name, account_id, base["vocation"], base["vida"], base["vida"], LOOKTYPE[sex],
                 base["mana"], base["mana"], TOWN_ID, base["cap"], SEX[sex]),
            )
        c.commit()
        return None
    except pymysql.err.IntegrityError:
        c.rollback()  # carrera: otro registro tomó el email o el nombre entre la validación y el INSERT
        return "Ese email o nombre acaba de ser registrado. Prueba con otro."
    finally:
        c.close()


def suggest_name():
    for _ in range(20):
        name = f"{random.choice(NAME_PARTS[0])} {random.choice(NAME_PARTS[1])}"
        if not name_error(name):
            return name
    return ""


def handle(req, ip):
    kind = req.get("type")
    if kind == "createaccountandcharacter":
        # Solo las cuentas creadas cuentan para el límite de 3; los intentos fallidos tienen su propio tope.
        if not allowed(ip, "create", CREATE_LIMIT, 3600, record=False) or not allowed(ip, "create_try", TRY_LIMIT, 3600):
            return {"Success": False, "errorCode": 429,
                    "errorMessage": "Demasiadas cuentas creadas desde tu conexión. Intenta más tarde."}
    elif not allowed(ip, "check", CHECK_LIMIT, 60):
        return {"errorCode": 429, "errorMessage": "Demasiadas solicitudes. Espera un momento."}

    if kind == "getaccountcreationstatus":
        return {"RecommendedWorld": WORLD, "IsCaptchaDeactivated": True, "Worlds": [{
            "Name": WORLD, "Region": "América", "PvPType": "Open PvP", "PlayersOnline": 0,
            "PremiumOnly": 0, "TransferType": "Blocked", "CreationDate": 1792368000,
            "BattlEyeActivationTimestamp": 0, "BattlEyeInitiallyActive": 0}]}
    if kind == "generatecharactername":
        return {"GeneratedName": suggest_name()}
    if kind == "checkcharactername":
        name = str(req.get("CharacterName", ""))
        err = name_error(name)
        return {"CharacterName": name, "IsAvailable": err is None, **({"errorCode": 99, "errorMessage": err} if err else {})}
    if kind == "checkemail":
        email = str(req.get("Email", "")).strip().lower()
        err = email_error(email)
        return {"EMail": email, "IsValid": err is None, **({"errorCode": 59, "errorMessage": err} if err else {})}
    if kind == "checkpassword":
        reqs = password_requirements(str(req.get("Password1", "")))
        ok = sum(reqs.values())
        return {"PasswordValid": all(reqs.values()), "PasswordRequirements": reqs,
                "PasswordStrength": ok, "PasswordStrengthColor": "#76EE00" if ok == 5 else "#EC644B"}
    if kind == "createaccountandcharacter":
        err = create(str(req.get("EMail", "")).strip().lower(), str(req.get("Password", "")),
                     str(req.get("CharacterName", "")).strip(), str(req.get("CharacterSex", "")).lower(),
                     str(req.get("CharacterVocation", "")).lower())
        if err:
            return {"Success": False, "errorCode": 1, "errorMessage": err}
        allowed(ip, "create", CREATE_LIMIT, 3600)  # registra la cuenta creada
        print(f"cuenta creada desde {ip}", flush=True)
        return {"Success": True}
    return {"errorCode": 400, "errorMessage": "Solicitud desconocida."}


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        # Detrás de dos Caddy: el primero de X-Forwarded-For es el jugador (web/Caddyfile confía en los proxies privados).
        ip = (self.headers.get("X-Forwarded-For") or self.client_address[0]).split(",")[0].strip()
        try:
            length = int(self.headers.get("Content-Length", 0))
            if length > 4096:
                raise ValueError("cuerpo demasiado grande")
            raw = self.rfile.read(length) or b"{}"
            try:
                text = raw.decode("utf-8")
            except UnicodeDecodeError:
                text = raw.decode("cp1252", errors="replace")  # el cliente escribe en cp1252
            req = json.loads(text)
            if not isinstance(req, dict):
                raise ValueError("no es un objeto JSON")
            body = handle(req, ip)
        except (ValueError, json.JSONDecodeError):
            body = {"errorCode": 400, "errorMessage": "Solicitud inválida."}
        except pymysql.err.MySQLError as e:
            print(f"error de base de datos: {e}", flush=True)
            body = {"Success": False, "errorCode": 500, "errorMessage": "Error del servidor. Intenta de nuevo."}
        # El cliente pinta el texto como cp1252 (data/locales/*.lua): en UTF-8 «conexión» sale «conexiÃ³n».
        data = json.dumps(body, ensure_ascii=False).encode("cp1252", errors="replace")
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=windows-1252")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        pass  # sin log por petición: solo eventos (cuentas creadas, errores)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8090), Handler).serve_forever()
