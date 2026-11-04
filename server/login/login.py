"""
Login HTTP de Valdren (sustituye a ghcr.io/opentibiabr/login-server, que solo sabía comparar SHA1 sin sal en SQL).
Mismo protocolo y misma respuesta que el 1.1.4 (capturada el 4-nov-2026), en el mismo sitio: servicio «login», puerto 8088,
detrás de Caddy en /login*. El cliente (OTClient, httpLogin) no nota el cambio.

  POST / | /login | /login.php   JSON {"type": ...}
    login            email + password → sesión (account_sessions, id = SHA256 de la clave, 24 h) + personajes + mundo
    boostedcreature  {"boostedcreature": true, "creatureraceid": n, "bossraceid": n}
    otro tipo        el mismo error que daba el login-server

Contraseñas: argon2id (formato PHC, el mismo que password_hash de PHP). Una cuenta con SHA1 (40 hex, las de antes) entra
si coincide y se reescribe en argon2id en ese momento: la migración es transparente. Límite: 2 peticiones/s por IP con
ráfaga de 5 (como RATE_LIMITER_RATE/BURST del login-server); la IP es la que pone Caddy en X-Forwarded-For.
"""
import hashlib
import hmac
import json
import os
import re
import secrets
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pymysql
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

PH = PasswordHasher()  # argon2id, m=64 MiB, t=3, p=4
SESION_S = 24 * 3600
VOCACIONES = os.environ.get("VOCATIONS", "").split(",")
SHA1_RE = re.compile(r"^[0-9a-f]{40}$")
ERR_MAL = {"errorCode": 3, "errorMessage": "Account email or password is not correct."}
ERR_TEMP = {"errorCode": 2, "errorMessage": "Internal error. Please try again later or contact customer support if the problem persists."}
RITMO, RAFAGA = float(os.environ.get("RATE_LIMITER_RATE", "2")), float(os.environ.get("RATE_LIMITER_BURST", "5"))

MUNDO = {
    "id": 0, "name": os.environ.get("SERVER_NAME", "Valdren"),
    "externaladdressprotected": os.environ.get("SERVER_IP", ""), "externaladdressunprotected": os.environ.get("SERVER_IP", ""),
    "externalportprotected": int(os.environ.get("SERVER_PORT", "7172")), "externalportunprotected": int(os.environ.get("SERVER_PORT", "7172")),
    "location": os.environ.get("SERVER_LOCATION", "MEX"), "anticheatprotection": False, "previewstate": 0, "pvptype": 0,
}


def bd():
    return pymysql.connect(host=os.environ["MYSQL_HOST"], port=int(os.environ.get("MYSQL_PORT", "3306")),
                           user=os.environ["MYSQL_USER"], password=os.environ["MYSQL_PASS"], database=os.environ["MYSQL_DBNAME"],
                           charset="utf8mb4", autocommit=True, cursorclass=pymysql.cursors.DictCursor)


def comprobar(clave, guardada):
    """(correcta, hash nuevo si hay que reescribirla)."""
    guardada = guardada or ""
    if guardada.startswith("$argon2"):
        try:
            PH.verify(guardada, clave)
        except (VerifyMismatchError, VerificationError, InvalidHashError):
            return False, None
        return True, (PH.hash(clave) if PH.check_needs_rehash(guardada) else None)
    if SHA1_RE.match(guardada.lower()) and hmac.compare_digest(hashlib.sha1(clave.encode()).hexdigest(), guardada.lower()):
        return True, PH.hash(clave)
    return False, None


def login(email, clave):
    if not email or not clave:
        return ERR_MAL
    with bd() as c, c.cursor() as cur:
        cur.execute("SELECT id, password, premdays FROM accounts WHERE email = %s OR name = %s LIMIT 1", (email, email))
        cuenta = cur.fetchone()
        ok, nuevo = comprobar(clave, cuenta["password"]) if cuenta else (False, None)
        if not ok:
            return ERR_MAL
        if nuevo:
            cur.execute("UPDATE accounts SET password = %s WHERE id = %s", (nuevo, cuenta["id"]))
        ahora = int(time.time())
        llave = secrets.token_hex(32)
        cur.execute("DELETE FROM account_sessions WHERE account_id = %s AND expires < %s", (cuenta["id"], ahora))
        cur.execute("INSERT INTO account_sessions (id, account_id, expires) VALUES (%s, %s, %s)",
                    (hashlib.sha256(llave.encode()).hexdigest(), cuenta["id"], ahora + SESION_S))
        cur.execute("SELECT name, level, sex, vocation, looktype, lookhead, lookbody, looklegs, lookfeet, lookaddons, lastlogin"
                    " FROM players WHERE account_id = %s", (cuenta["id"],))
        pjs = cur.fetchall()
    dias = int(cuenta["premdays"] or 0)
    return {
        "devicecookie": "", "loginemail": email,
        "playdata": {"worlds": [MUNDO], "characters": [{
            "worldid": 0, "dailyrewardstate": 0, "ishidden": False, "ismaincharacter": False, "ismale": p["sex"] == 1,
            "level": p["level"], "name": p["name"], "tutorial": False,
            "vocation": VOCACIONES[p["vocation"]] if 0 <= p["vocation"] < len(VOCACIONES) else "",
            "outfitid": p["looktype"], "addonsflags": p["lookaddons"], "detailcolor": p["lookfeet"], "headcolor": p["lookhead"],
            "legscolor": p["looklegs"], "torsocolor": p["lookbody"]} for p in pjs]},
        "session": {
            "fpstracking": False, "ispremium": dias > 0, "isreturner": False,
            "lastlogintime": max([int(p["lastlogin"] or 0) for p in pjs] or [0]), "optiontracking": False,
            "premiumuntil": ahora + dias * 86400 if dias > 0 else 0, "recoverysetupcomplete": False,
            "returnernotification": False, "sessionkey": llave, "showrewardnews": False, "status": "active"},
    }


def destacada():
    with bd() as c, c.cursor() as cur:
        cur.execute("SELECT raceid FROM boosted_creature LIMIT 1")
        cr = cur.fetchone()
        cur.execute("SELECT raceid FROM boosted_boss LIMIT 1")
        jefe = cur.fetchone()
    return {"boostedcreature": True, "creatureraceid": int(cr["raceid"]) if cr else 0, "bossraceid": int(jefe["raceid"]) if jefe else 0}


_cubos, _cerrojo = {}, threading.Lock()


def permitido(ip):
    # ponytail: cubo con fuga en memoria, global; si algún día hay varias réplicas, pasarlo a la BD o a Caddy
    with _cerrojo:
        ahora = time.monotonic()
        fichas, t = _cubos.get(ip, (RAFAGA, ahora))
        fichas = min(RAFAGA, fichas + (ahora - t) * RITMO)
        if fichas < 1:
            _cubos[ip] = (fichas, ahora)
            return False
        _cubos[ip] = (fichas - 1, ahora)
        if len(_cubos) > 50000:
            _cubos.clear()
        return True


class Manejador(BaseHTTPRequestHandler):
    def responder(self, codigo, cuerpo):
        datos = json.dumps(cuerpo, ensure_ascii=False).encode()
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(datos)))
        self.end_headers()
        self.wfile.write(datos)

    def do_POST(self):
        if self.path.split("?")[0] not in ("/", "/login", "/login.php"):
            return self.responder(404, {"error": "not found"})
        ip = (self.headers.get("X-Forwarded-For") or self.client_address[0]).split(",")[0].strip()
        if not permitido(ip):
            return self.responder(429, {"errorCode": 429, "errorMessage": "Too many requests."})
        try:
            n = int(self.headers.get("Content-Length") or 0)
            pet = json.loads(self.rfile.read(min(n, 1 << 20)) or b"{}")
        except (ValueError, json.JSONDecodeError):
            return self.responder(400, {"error": "invalid JSON"})
        tipo = pet.get("type")
        try:
            if tipo == "login":
                return self.responder(200, login(str(pet.get("email", "")).strip(), str(pet.get("password", ""))))
            if tipo == "boostedcreature":
                return self.responder(200, destacada())
        except Exception as e:  # noqa: BLE001 la BD caída no debe tumbar el servicio
            print(f"error {tipo}: {e}", flush=True)
        return self.responder(200, ERR_TEMP)

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    puerto = int(os.environ.get("LOGIN_HTTP_PORT", "8088"))
    print(f"login de Valdren en :{puerto}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", puerto), Manejador).serve_forever()
