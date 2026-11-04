"""Servicio de creación de cuentas para la ventana «Crear cuenta» de OTClient.

Habla el protocolo que espera client/otclient/modules/client_entergame/createAccount.lua
(el de MyAAC clientcreateaccount.php): POST JSON con "type" = getaccountcreationstatus |
generatecharactername | checkcharactername | checkemail | checkpassword | createaccountandcharacter.

La autoridad es este servicio: el cliente solo propone; aquí se valida todo otra vez antes de escribir.
"""
import hashlib
import json
import os
import hmac
import random
import re
import secrets
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

# Roadmap 0.5: las cuentas nuevas se crean en la web con Discord (web/portada/plugin/otmmo/discord.php); el cliente
# solo crea personajes en cuentas que ya existen. DISCORD_OBLIGATORIO=0 lo vuelve a abrir.
DISCORD_OBLIGATORIO = os.environ.get("DISCORD_OBLIGATORIO", "1") != "0"

import pymysql
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError

PH = PasswordHasher()


def clave_correcta(clave, guardada):
    """argon2id (las nuevas) o SHA1 sin sal (las de antes del 4-nov; server/login/login.py las migra al entrar)."""
    guardada = guardada or ""
    if guardada.startswith("$argon2"):
        try:
            return PH.verify(guardada, clave)
        except (VerificationError, InvalidHashError):
            return False
    return hmac.compare_digest(hashlib.sha1(clave.encode()).hexdigest(), guardada.lower())

DB = dict(
    host=os.environ.get("DB_HOST", "db"),
    user=os.environ.get("DB_USER", "otmmo"),
    password=os.environ["DB_PASSWORD"],
    database=os.environ.get("DB_NAME", "otmmo"),
    charset="utf8mb4",
    autocommit=False,
)
WORLD = os.environ.get("SERVER_NAME", "Valdren")
CREATE_LIMIT = int(os.environ.get("CREATE_LIMIT_PER_HOUR", "3"))  # cuentas CREADAS por IP y hora
SLOTS, SLOTS_PREMIUM = 2, 5  # personajes por cuenta (decisión 22-oct)
TRY_LIMIT = 30  # intentos de crear (con o sin éxito) por IP y hora: un error de tecleo no debe bloquear
CHECK_LIMIT = 120  # consultas de validación por IP y minuto

# Personaje inicial: ciudad 1 («Refugio») del mapa propio server/world/otmmo.otbm.
TOWN_ID = 1
# Clases de la Fase 1. Los valores base deben coincidir con CLASES en server/scripts/talkactions/clase.lua.
CLASES = {
    "guardian": {"vocation": 4, "vida": 300, "mana": 40, "cap": 470},
    "druida": {"vocation": 2, "vida": 200, "mana": 160, "cap": 420},
    "hechicero": {"vocation": 1, "vida": 180, "mana": 180, "cap": 400},
    "cazador": {"vocation": 3, "vida": 210, "mana": 120, "cap": 440},
    "brujo": {"vocation": 11, "vida": 180, "mana": 180, "cap": 400},
    "bardo": {"vocation": 12, "vida": 200, "mana": 140, "cap": 420},
    "gunslinger": {"vocation": 13, "vida": 220, "mana": 100, "cap": 440},
}
# El cliente manda el TEXTO del botón elegido: «male/female» o, traducido en es.lua, «hombre/mujer».
LOOKTYPE = {"male": 128, "female": 136, "hombre": 128, "mujer": 136}
SEX = {"male": 1, "female": 0, "hombre": 1, "mujer": 0}
# Atuendos por clase (22-oct): Ciudadano para todos + 2 de la clase. Misma tabla que server/scripts/apariencias.lua
# (que los da al entrar) y client_entergame/crearPersonaje.lua. El resto se desbloquea jugando.
ATUENDOS_CLASE = {  # vocación -> {sexo: (looktypes)}; sexo 1 = hombre, 0 = mujer
    4: {1: (128, 131, 134), 0: (136, 139, 142)},  # Guardián: Ciudadano, Caballero, Guerrero
    2: {1: (128, 144, 1824), 0: (136, 148, 1825)},  # Druida: Ciudadano, Druida, Monje
    1: {1: (128, 130, 145), 0: (136, 138, 149)},  # Hechicero: Ciudadano, Mago, Hechicero Arcano
    3: {1: (128, 129, 143), 0: (136, 137, 147)},  # Cazador: Ciudadano, Cazador, Bárbaro
    11: {1: (128, 154, 133), 0: (136, 158, 141)},  # Brujo: Ciudadano, Chamán, Invocador
    12: {1: (128, 273, 2100), 0: (136, 270, 2101)},  # Bardo: Ciudadano, Bufón, Trovador (propio: arte/bardo/atuendos)
    13: {1: (128, 151, 2102), 0: (136, 155, 2103)},  # Gunslinger: Ciudadano, Pirata, Pistolero (propio: arte/gunslinger/atuendos)
}
# Razas (25-oct, pruebas): Humano por defecto (atuendos de clase) y Orco, Elfo y Enano con atuendos propios para los
# dos sexos (criaturas de CipSoft: cambiarlas por arte propio antes del lanzamiento público). Misma tabla que
# server/scripts/razas/razas.lua y client_entergame/crearPersonaje.lua (RAZAS). Se guarda en players.race
# (server/sql/20261025_players_race.sql).
RAZAS = {
    "humano": None,
    # Orco, Elfo y Enano retirados el 25-oct: sus atuendos de criatura no pueden montar y todos deben poder montar.
}
COLORES_DEF = (78, 106, 116, 95)  # cabeza, torso, piernas, pies por defecto
# Profesión (30-oct): una por personaje, elegida al crearlo (la Cocina es libre). Se guarda en el storage 47106
# (PROFESION_ELEGIDA de server/scripts/crafteo/crafteo.lua) con el índice de la lista. Los clientes de antes no la mandan:
# el personaje la elige en la ventana al entrar al juego.
PROFESION_STORAGE = 47106
PROFESIONES = {"herreria": 1, "alquimia": 2, "carpinteria": 3, "sastreria": 4}

EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,24}$")
# ponytail: solo A-Z. Canary manda el nombre al cliente tal cual está en la BD (UTF-8) y el cliente
# pinta cp1252, así que «Muñoz» saldría roto en el juego. Acentos y ñ cuando se resuelva la codificación.
NAME_WORD_RE = re.compile(r"^[A-Z][a-z']{1,13}$")
RESERVED = ("gm", "god", "admin", "cm", "tutor", "staff", "soporte", "moderador")
NAME_PARTS = (
    ["Aldric", "Bran", "Caelan", "Dorian", "Fenwick", "Garrick", "Hollis", "Ivar", "Jorund",
     "Kael", "Lucan", "Nyra", "Orin", "Rowena", "Seren", "Tamsin", "Ulric", "Vesna"],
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


def client_ip(xff, peer):
    """IP real del jugador. Detrás de dos Caddy, la cadena es «lo que mande el cliente…, IP real, proxies privados»:
    la primera la puede inventar el jugador, así que se toma la última IP pública leyendo de derecha a izquierda."""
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


def create(email, password, name, sex, clase, req=None, raza="humano", profesion=""):
    """Cuenta + personaje en una sola transacción: o se crean los dos o ninguno."""
    if sex not in SEX:
        return "Elige el sexo del personaje."
    if clase not in CLASES:
        return "Elige la clase del personaje."
    if raza not in RAZAS:
        return "Elige la raza del personaje."
    if profesion and profesion not in PROFESIONES:
        return "Elige la profesión del personaje."
    base = CLASES[clase]
    err = email_error(email) or name_error(name)
    if err:
        return err
    if not all(password_requirements(password).values()):
        return "La contraseña no cumple los requisitos."
    pw_hash = PH.hash(password)  # argon2id; server/login/login.py y la web aceptan también las SHA1 viejas
    c = db()
    try:
        with c.cursor() as cur:
            cur.execute(
                "INSERT INTO accounts (name, email, password, type, creation) VALUES (%s, %s, %s, 1, %s)",
                (account_name(email), email, pw_hash, int(time.time())),
            )
            account_id = cur.lastrowid
            insert_player(cur, account_id, name, base, sex, apariencia(req or {}, sex, base["vocation"], raza), raza, profesion)
        c.commit()
        return None
    except pymysql.err.IntegrityError:
        c.rollback()  # carrera: otro registro tomó el email o el nombre entre la validación y el INSERT
        return "Ese email o nombre acaba de ser registrado. Prueba con otro."
    finally:
        c.close()


def apariencia(req, sex, vocacion, raza="humano"):
    """LookType/LookHead/LookBody/LookLegs/LookFeet del cliente, validados. Lo que falte o no valga queda por
    defecto: atuendo Citizen del sexo y los colores de siempre. Colores = índice 0-132 de la paleta de Tibia."""
    sexo = SEX[sex]
    try:
        tipo = int(req.get("LookType", LOOKTYPE[sex]))
    except (TypeError, ValueError):
        tipo = LOOKTYPE[sex]
    propios = RAZAS.get(raza)
    if propios:
        if tipo not in propios:
            tipo = propios[0]
    elif tipo not in ATUENDOS_CLASE[vocacion][sexo]:
        tipo = LOOKTYPE[sex]
    colores = []
    for clave, defecto in zip(("LookHead", "LookBody", "LookLegs", "LookFeet"), COLORES_DEF):
        try:
            v = int(req.get(clave, defecto))
        except (TypeError, ValueError):
            v = defecto
        colores.append(v if 0 <= v <= 132 else defecto)
    return (tipo, *colores)


def insert_player(cur, account_id, name, base, sex, look=None, raza="humano", profesion=""):
    look = look or (LOOKTYPE[sex], *COLORES_DEF)
    # El humano no escribe `race` (vale el DEFAULT de la columna): así crear humanos sigue funcionando aunque la
    # migración server/sql/20261025_players_race.sql aún no esté aplicada.
    con_raza = raza != "humano"
    cur.execute(
        "INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience,"
        " looktype, lookhead, lookbody, looklegs, lookfeet, mana, manamax, town_id, conditions, cap, sex"
        + (", race" if con_raza else "") + ")"
        " VALUES (%s, 1, %s, 1, %s, %s, %s, 0, %s, %s, %s, %s, %s, %s, %s, %s, '', %s, %s" + (", %s" if con_raza else "") + ")",
        (name, account_id, base["vocation"], base["vida"], base["vida"], *look,
         base["mana"], base["mana"], TOWN_ID, base["cap"], SEX[sex], *((raza,) if con_raza else ())),
    )
    if profesion in PROFESIONES:
        cur.execute("INSERT INTO player_storage (player_id, `key`, value) VALUES (%s, %s, %s)",
                    (cur.lastrowid, PROFESION_STORAGE, PROFESIONES[profesion]))


def create_character(email, password, name, sex, clase, req=None, raza="humano", profesion=""):
    """Personaje nuevo en una cuenta que ya existe. Se autentica con el mismo email y contraseña del login."""
    if sex not in SEX:
        return "Elige el sexo del personaje."
    if clase not in CLASES:
        return "Elige la clase del personaje."
    if raza not in RAZAS:
        return "Elige la raza del personaje."
    if profesion and profesion not in PROFESIONES:
        return "Elige la profesión del personaje."
    err = name_error(name)
    if err:
        return err
    c = db()
    try:
        with c.cursor() as cur:
            # FOR UPDATE: dos peticiones a la vez no pueden pasar las dos el límite.
            # Por email, como login-server: las cuentas hechas a mano (kits, admin) no tienen el name derivado.
            cur.execute("SELECT id, lastday, premdays, type, password FROM accounts WHERE email = %s"
                        " ORDER BY id LIMIT 1 FOR UPDATE", (email,))
            row = cur.fetchone()
            if not row or not clave_correcta(password, row[4]):
                c.rollback()
                return "Email o contraseña incorrectos."
            account_id, lastday, premdays, tipo = row[:4]
            # Portador de Luz = días premium nativos de Canary: accounts.lastday en el futuro (premdays se deriva de él).
            # Compatibilidad: días puestos a mano solo en premdays (lastday = 0) también cuentan, como antes; ver
            # server/sql/20261031_portador.sql. El staff (type >= 3) también tiene 5.
            portador = lastday > time.time() or (lastday == 0 and premdays > 0)
            limite = SLOTS_PREMIUM if portador or tipo >= 3 else SLOTS
            cur.execute("SELECT COUNT(*) FROM players WHERE account_id = %s AND deletion = 0", (account_id,))
            n = cur.fetchone()[0]
            if n >= limite:
                c.rollback()
                return f"Tu cuenta ya tiene {n} personajes y el máximo es {limite}." + ("" if limite == SLOTS_PREMIUM else
                       f" Con Portador de Luz son {SLOTS_PREMIUM}.")
            insert_player(cur, account_id, name, CLASES[clase], sex,
                          apariencia(req or {}, sex, CLASES[clase]["vocation"], raza), raza, profesion)
        c.commit()
        return None
    except pymysql.err.IntegrityError:
        c.rollback()
        return "Ese nombre acaba de ser registrado. Prueba con otro."
    finally:
        c.close()


def delete_character(email, password, name):
    """Borra un personaje de la cuenta (22-oct: botón «Borrar personaje» de la lista). Se autentica como createcharacter.
    No borra si está conectado, si tiene casa o si funda un gremio: así no quedan casas ni gremios huérfanos."""
    c = db()
    try:
        with c.cursor() as cur:
            cur.execute("SELECT id, password FROM accounts WHERE email = %s ORDER BY id LIMIT 1", (email,))
            row = cur.fetchone()
            if row and not clave_correcta(password, row[1]):
                row = None
            if not row:
                return "Email o contraseña incorrectos."
            cur.execute("SELECT id FROM players WHERE name = %s AND account_id = %s FOR UPDATE", (name, row[0]))
            pj = cur.fetchone()
            if not pj:
                c.rollback()
                return "Ese personaje no es de tu cuenta."
            pid = pj[0]
            cur.execute("SELECT 1 FROM players_online WHERE player_id = %s", (pid,))
            if cur.fetchone():
                c.rollback()
                return "Sal del juego con ese personaje antes de borrarlo."
            cur.execute("SELECT 1 FROM houses WHERE owner = %s", (pid,))
            if cur.fetchone():
                c.rollback()
                return "Ese personaje tiene una casa. Déjala antes de borrarlo."
            cur.execute("SELECT 1 FROM guilds WHERE ownerid = %s", (pid,))
            if cur.fetchone():
                c.rollback()
                return "Ese personaje lidera un gremio. Pasa el liderazgo antes de borrarlo."
            cur.execute("DELETE FROM players WHERE id = %s", (pid,))
        c.commit()
        return None
    finally:
        c.close()


def suggest_name():
    for _ in range(20):
        name = f"{random.choice(NAME_PARTS[0])} {random.choice(NAME_PARTS[1])}"
        if not name_error(name):
            return name
    return ""


def profesion_de(req):
    """CharacterProfession del cliente (30-oct); los clientes de antes no la mandan y se elige al entrar al juego."""
    return str(req.get("CharacterProfession", "") or "").lower()


def raza_de(req):
    """CharacterRace del cliente; los clientes de antes no lo mandan y crean humanos."""
    return str(req.get("CharacterRace", "") or "humano").lower()


def handle(req, ip):
    kind = req.get("type")
    if kind in ("createcharacter", "deletecharacter"):
        if not allowed(ip, "create_try", TRY_LIMIT, 3600):
            return {"Success": False, "errorCode": 429, "errorMessage": "Demasiados intentos. Intenta más tarde."}
    elif kind == "createaccountandcharacter":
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
    if kind == "createaccountandcharacter" and DISCORD_OBLIGATORIO:
        return {"Success": False, "errorCode": 1,
                "errorMessage": "Las cuentas de Valdren van ligadas a Discord: créala en valdren-online.com/account/create."}
    if kind == "createaccountandcharacter":
        err = create(str(req.get("EMail", "")).strip().lower(), str(req.get("Password", "")),
                     str(req.get("CharacterName", "")).strip(), str(req.get("CharacterSex", "")).lower(),
                     str(req.get("CharacterVocation", "")).lower(), req, raza_de(req), profesion_de(req))
        if err:
            return {"Success": False, "errorCode": 1, "errorMessage": err}
        allowed(ip, "create", CREATE_LIMIT, 3600)  # registra la cuenta creada
        print(f"cuenta creada desde {ip}", flush=True)
        return {"Success": True}
    if kind == "createcharacter":
        err = create_character(str(req.get("EMail", "")).strip().lower(), str(req.get("Password", "")),
                               str(req.get("CharacterName", "")).strip(), str(req.get("CharacterSex", "")).lower(),
                               str(req.get("CharacterVocation", "")).lower(), req, raza_de(req), profesion_de(req))
        if err:
            return {"Success": False, "errorCode": 1, "errorMessage": err}
        print(f"personaje creado desde {ip}", flush=True)
        return {"Success": True}
    if kind == "deletecharacter":
        err = delete_character(str(req.get("EMail", "")).strip().lower(), str(req.get("Password", "")),
                               str(req.get("CharacterName", "")).strip())
        if err:
            return {"Success": False, "errorCode": 1, "errorMessage": err}
        print(f"personaje borrado desde {ip}", flush=True)
        return {"Success": True}
    return {"errorCode": 400, "errorMessage": "Solicitud desconocida."}


# --- Portador de Luz: webhook de Ko-fi (31-oct) ----------------------------------------------------------------------
# Ko-fi avisa de cada pago con un POST form-urlencoded «data=<JSON>» (https://ko-fi.com/manage/webhooks). Se valida su
# verification_token (KOFI_VERIFICATION_TOKEN, en server/cuentas/.env.local: fuera de git y de la imagen) y se registra
# UNA vez por kofi_transaction_id en otmmo_portador (UNIQUE origen+referencia: Ko-fi reintenta si no recibe 200).
# Si el email del pago es el de una cuenta, le suma los días; si no, genera un código de canje (otmmo_portador_codigos)
# que el bot anuncia al staff en #registro-bot para que se lo mande al jugador (no hay servidor de correo propio).
# Días: 30 por cada 10 USD (un solo nivel). La suscripción mensual de 10 USD = 30 días. Lo que no cuadre (otra moneda,
# menos de 10, pedidos de tienda) queda registrado con 0 días para que el staff lo revise.
# Misma regla de días que tools/bot/portador.js y web/portada/plugin/otmmo/lib.php (otmmo_portador_sumar).
KOFI_TOKEN = os.environ.get("KOFI_VERIFICATION_TOKEN", "")
KOFI_MONEDA = os.environ.get("KOFI_MONEDA", "USD")
PORTADOR_PRECIO, PORTADOR_DIAS, PORTADOR_MAX_DIAS = 10.0, 30, 360
CODIGO_CADUCA_DIAS = 180
ALFABETO = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # sin 0/O ni 1/I, como /vincular

TABLAS_PORTADOR = (
    """CREATE TABLE IF NOT EXISTS otmmo_portador (
  id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, account_id INT NULL, origen VARCHAR(12) NOT NULL,
  referencia VARCHAR(100) NOT NULL, dias INT NOT NULL, fecha INT NOT NULL, detalle VARCHAR(255) NOT NULL DEFAULT '',
  UNIQUE KEY origen_ref (origen, referencia), KEY account_id (account_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
    """CREATE TABLE IF NOT EXISTS otmmo_portador_codigos (
  codigo VARCHAR(20) NOT NULL PRIMARY KEY, dias INT NOT NULL, creado INT NOT NULL, caduca INT NOT NULL,
  origen VARCHAR(12) NOT NULL, referencia VARCHAR(100) NOT NULL DEFAULT '', nota VARCHAR(255) NOT NULL DEFAULT '',
  avisado TINYINT(1) NOT NULL DEFAULT 0, canjeado_por INT NULL, canjeado_en INT NULL,
  KEY pendientes (canjeado_por, caduca)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
)

# Suma (o resta) días al tiempo nativo de Canary. Las asignaciones de un UPDATE se aplican en orden: premdays y
# premdays_purchased ya ven el lastday nuevo. Si el resultado no queda en el futuro, la cuenta queda sin días.
# Base: lo que ya tenía (o ahora); los días viejos puestos solo en premdays (lastday = 0) se respetan.
_BASE = "IF(lastday = 0 AND premdays > 0, UNIX_TIMESTAMP() + premdays * 86400, GREATEST(lastday, UNIX_TIMESTAMP()))"
SQL_SUMAR_DIAS = (
    f"UPDATE accounts SET lastday = IF({_BASE} + %s * 86400 > UNIX_TIMESTAMP(), {_BASE} + %s * 86400, 0),"
    " premdays = IF(lastday > UNIX_TIMESTAMP(), FLOOR((lastday - UNIX_TIMESTAMP()) / 86400), 0),"
    " premdays_purchased = premdays_purchased + GREATEST(%s, 0) WHERE id = %s")


def crear_tablas_portador():
    try:
        with db() as c, c.cursor() as cur:
            for t in TABLAS_PORTADOR:
                cur.execute(t)
            c.commit()
    except pymysql.err.MySQLError as e:
        print(f"portador: no se pudieron crear las tablas: {e}", flush=True)


def nuevo_codigo():
    parte = lambda: "".join(secrets.choice(ALFABETO) for _ in range(4))  # noqa: E731
    return f"LUZ-{parte()}-{parte()}"


def dias_kofi(d):
    """Días que da un pago de Ko-fi (0 = registrar y que lo revise el staff)."""
    try:
        cantidad = float(str(d.get("amount", "0")).replace(",", "."))
    except ValueError:
        return 0
    if str(d.get("currency", "")).upper() != KOFI_MONEDA or cantidad + 1e-9 < PORTADOR_PRECIO:
        return 0
    if d.get("type") not in ("Donation", "Subscription"):
        return 0
    return min(PORTADOR_MAX_DIAS, int(cantidad // PORTADOR_PRECIO + 1e-9) * PORTADOR_DIAS)


def kofi(form):
    """Devuelve (código HTTP, texto). 200 también para lo repetido: así Ko-fi deja de reintentar."""
    if not KOFI_TOKEN:
        return 503, "ko-fi sin configurar"
    try:
        d = json.loads((form.get("data") or [""])[0])
        if not isinstance(d, dict):
            raise ValueError
    except ValueError:
        return 400, "datos inválidos"
    if not hmac.compare_digest(str(d.get("verification_token", "")).encode(), KOFI_TOKEN.encode()):
        print("kofi: token incorrecto", flush=True)
        return 403, "token incorrecto"
    ref = str(d.get("kofi_transaction_id") or d.get("message_id") or "").strip()[:100]
    if not ref:
        return 400, "sin kofi_transaction_id"
    email = str(d.get("email", "")).strip().lower()[:254]
    dias = dias_kofi(d)
    resumen = f"{d.get('type', '?')} {d.get('amount', '?')} {d.get('currency', '?')}"
    ahora = int(time.time())
    c = db()
    try:
        with c.cursor() as cur:
            try:
                cur.execute("INSERT INTO otmmo_portador (account_id, origen, referencia, dias, fecha, detalle)"
                            " VALUES (NULL, 'kofi', %s, 0, %s, %s)", (ref, ahora, f"{resumen} · {email}"[:255]))
            except pymysql.err.IntegrityError:
                c.rollback()
                print(f"kofi: pago {ref} repetido (ya registrado)", flush=True)
                return 200, "repetido"
            fila = cur.lastrowid
            if dias <= 0:
                cur.execute("UPDATE otmmo_portador SET detalle = %s WHERE id = %s",
                            (f"REVISAR: {resumen} · {email}"[:255], fila))
                c.commit()
                print(f"kofi: pago {ref} registrado sin días ({resumen}): revisar", flush=True)
                return 200, "registrado para revisar"
            cuenta = None
            if email and EMAIL_RE.match(email):
                cur.execute("SELECT id FROM accounts WHERE LOWER(email) = %s ORDER BY id LIMIT 1", (email,))
                r = cur.fetchone()
                cuenta = r[0] if r else None
            if cuenta:
                cur.execute(SQL_SUMAR_DIAS, (dias, dias, dias, cuenta))
                cur.execute("UPDATE otmmo_portador SET account_id = %s, dias = %s WHERE id = %s", (cuenta, dias, fila))
                c.commit()
                print(f"kofi: pago {ref} -> cuenta {cuenta}, +{dias} días", flush=True)
                return 200, "días sumados"
            for _ in range(5):
                codigo = nuevo_codigo()
                try:
                    cur.execute("INSERT INTO otmmo_portador_codigos (codigo, dias, creado, caduca, origen, referencia, nota)"
                                " VALUES (%s, %s, %s, %s, 'kofi', %s, %s)",
                                (codigo, dias, ahora, ahora + CODIGO_CADUCA_DIAS * 86400, ref,
                                 f"{email} · {str(d.get('from_name', ''))[:60]}"[:255]))
                    break
                except pymysql.err.IntegrityError:
                    continue
            else:
                raise pymysql.err.MySQLError("no se pudo generar un código único")
            cur.execute("UPDATE otmmo_portador SET detalle = %s WHERE id = %s",
                        (f"{resumen} · {email} · sin cuenta: código {codigo}"[:255], fila))
            c.commit()
            print(f"kofi: pago {ref} sin cuenta: código generado para el staff (+{dias} días)", flush=True)
            return 200, "código generado"
    except pymysql.err.MySQLError:
        c.rollback()
        raise
    finally:
        c.close()


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path.split("?")[0].rstrip("/") == "/kofi":
            return self.post_kofi()
        ip = client_ip(self.headers.get("X-Forwarded-For"), self.client_address[0])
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

    def post_kofi(self):
        try:
            length = int(self.headers.get("Content-Length", 0))
            if length > 65536:
                code, text = 413, "cuerpo demasiado grande"
            else:
                code, text = kofi(parse_qs(self.rfile.read(length).decode("utf-8", errors="replace")))
        except ValueError:
            code, text = 400, "solicitud inválida"
        except pymysql.err.MySQLError as e:
            print(f"kofi: error de base de datos: {e}", flush=True)
            code, text = 500, "error del servidor"  # Ko-fi reintenta
        data = text.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        pass  # sin log por petición: solo eventos (cuentas creadas, errores)


if __name__ == "__main__":
    crear_tablas_portador()
    ThreadingHTTPServer(("0.0.0.0", 8090), Handler).serve_forever()
