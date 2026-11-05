#!/usr/bin/env python3
"""Reinicios del servidor del juego programados desde el panel (sección «Reinicios»). Corre en el HOST, como root.

  reinicio-programado.py --tick      lo lanza otmmo-panel-reinicio.timer cada minuto. NO hace nada mientras
                                     otmmo_reinicio_config.activado = 0 (el valor por defecto): el panel es el interruptor.
  reinicio-programado.py --ahora N   lo lanza el ejecutor (ejecutor.sh, acción «reiniciar-aviso») con N validado (0-10):
                                     avisa con cuenta atrás de N minutos y reinicia.

Seguridad: lo leído de la BD se valida con expresiones fijas (horas HH:MM, zona de zoneinfo, enteros); los avisos se
construyen SOLO con plantillas fijas y números. Nada pasa por una shell: todo son listas de argumentos.
Avisos: si el juego tiene los anuncios (server/scripts/anuncios.lua escribe un latido en otmmo_anuncios_estado cada
30 s), se deja UN anuncio «mantenimiento» en otmmo_anuncios con la cuenta atrás hasta el reinicio: el cliente lo pinta
como banner y lo vuelve a sacar en las marcas (60/30/15/10/5/3/2/1 min), y el bot lo copia en #avisos de Discord. Si no
hay latido reciente (servidor con scripts viejos), como antes: texto en otmmo_avisos en cada marca, que dungeon_admin.lua
emite como mensaje global.
"""
import fcntl, json, os, re, subprocess, sys, time
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.realpath(__file__)), "..", ".."))
ESTADO = "/var/lib/otmmo-panel/reinicio-estado.json"
HORA_RE = re.compile(r"^([01][0-9]|2[0-3]):[0-5][0-9]$")
MARCAS = (60, 30, 15, 10, 5, 3, 2, 1)


def sql(consulta, salida=False):
    p = subprocess.run(["docker", "exec", "-i", "otmmo-db-1", "sh", "-c", 'mariadb -N -B -uotmmo -p"$MARIADB_PASSWORD" otmmo'],
                       input=consulta, capture_output=True, text=True, timeout=30)
    if p.returncode != 0:
        raise RuntimeError("mariadb: " + p.stderr.strip()[:200])
    return p.stdout if salida else None


def texto_aviso(minutos):
    if minutos <= 0:
        return "El servidor se reinicia AHORA. Volverá en unos minutos."
    return "El servidor se reiniciará en %d minuto%s. Termina lo que estés haciendo y ponte a salvo." % (minutos, "" if minutos == 1 else "s")


def avisar(minutos):
    print("aviso:", texto_aviso(minutos), flush=True)
    sql("INSERT INTO otmmo_avisos (texto, creado) VALUES ('%s', UNIX_TIMESTAMP())" % texto_aviso(minutos).replace("'", ""))


def con_anuncios():
    """¿El juego emite otmmo_anuncios? (latido de anuncios.lua en los últimos 120 s)"""
    try:
        v = sql("SELECT valor FROM otmmo_anuncios_estado WHERE clave = 'latido'", True).strip()
        return v.isdigit() and time.time() - int(v) <= 120
    except Exception:
        return False


def anunciar(segundos):
    """Un anuncio de mantenimiento con cuenta atrás de «segundos» (plantillas fijas y un entero: nada de la BD)."""
    segundos = max(5, int(segundos))
    minutos = (segundos + 59) // 60
    if segundos <= 30:
        titulo, texto = "El servidor se reinicia ahora", "Volverá en unos minutos."
    else:
        titulo = "Reinicio en %d minuto%s" % (minutos, "" if minutos == 1 else "s")
        texto = "Termina lo que estés haciendo y ponte a salvo. Volverá en unos minutos."
    print("anuncio:", titulo, "(%d s)" % segundos, flush=True)
    sql("INSERT INTO otmmo_anuncios (tipo, titulo, texto, duracion, sonido, cuenta, proximo, origen, creado_por, creado_por_id, creado) "
        "VALUES ('mantenimiento', '%s', '%s', 10, 'alerta', %d, UNIX_TIMESTAMP(), 'reinicios', 'Reinicio programado', 'reinicios', UNIX_TIMESTAMP())"
        % (titulo, texto, segundos))


def reiniciar():
    desde = datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
    dc = ["docker", "compose", "-f", RAIZ + "/deploy/docker-compose.yml", "--env-file", RAIZ + "/deploy/.env"]
    print("Reiniciando el servidor del juego a las", desde, flush=True)
    r = subprocess.run(dc + ["restart", "server"])
    if r.returncode != 0:
        return 1
    for t in range(0, 400, 5):
        logs = subprocess.run(dc + ["logs", "--since", desde, "--no-color", "server"], capture_output=True, text=True).stdout
        if "server online" in logs:
            print("Servidor en línea tras %d s" % t)
            return 0
        time.sleep(5)
    print("El servidor no dijo «server online» en 400 s")
    return 1


def registrar(accion, objetivo, codigo):
    try:
        sql("INSERT INTO otmmo_panel_log (creado, usuario, usuario_nombre, proveedor, rol, accion, objetivo, detalle, ip, resultado) "
            "VALUES (UTC_TIMESTAMP(3), 'reinicio-programado', 'reinicio programado', 'host', 'root', 'reinicio.%s', '%s', 'codigo=%d', 'host', '%s')"
            % (re.sub(r"[^a-z-]", "", accion), re.sub(r"[^0-9A-Za-z:T_-]", "", objetivo)[:64], codigo, "ok" if codigo == 0 else "error"))
    except Exception as e:
        print("registro:", e)


def ahora_n(n):
    if con_anuncios():
        anunciar(n * 60)  # un solo anuncio: la cuenta atrás y las marcas las pinta el cliente
        time.sleep(max(5, n * 60))
        c = reiniciar()
        registrar("ahora", "ahora-%d" % n, c)
        return c
    marcas = sorted([m for m in MARCAS if m <= n], reverse=True)
    if n not in marcas and n > 0:
        marcas.insert(0, n)
    previo = None
    for m in marcas:
        if previo is not None:
            time.sleep((previo - m) * 60)
        avisar(m)
        previo = m
    if previo:
        time.sleep(previo * 60)
    avisar(0)
    time.sleep(5)
    c = reiniciar()
    registrar("ahora", "ahora-%d" % n, c)
    return c


def tick():
    lock = open("/run/otmmo-panel-ejecutor.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return 0  # el ejecutor está ocupado (un reinicio manual, una publicación): se salta este minuto
    fila = sql("SELECT activado, horas, zona, aviso_min FROM otmmo_reinicio_config WHERE id = 1", True).strip()
    if not fila:
        return 0
    activado, horas, zona, aviso = (fila.split("\t") + ["", "", "", ""])[:4]
    if activado != "1":
        return 0
    try:
        tz = ZoneInfo(zona) if re.fullmatch(r"[A-Za-z0-9_+/-]{1,40}", zona) else None
        aviso = int(aviso)
    except Exception:
        tz = None
    horas = [h for h in horas.split(",") if HORA_RE.match(h)]
    if tz is None or not horas or not 0 <= aviso <= 60:
        print("configuración no válida; no se hace nada")
        return 0
    try:
        hechos = set(json.load(open(ESTADO)).get("hechos", []))
    except Exception:
        hechos = set()
    ahora = datetime.now(tz)
    for dia in (0, 1):
        for h in horas:
            hh, mm = int(h[:2]), int(h[3:])
            objetivo = (ahora + timedelta(days=dia)).replace(hour=hh, minute=mm, second=0, microsecond=0)
            falta = (objetivo - ahora).total_seconds()
            clave = objetivo.strftime("%Y-%m-%dT%H:%M")
            if -90 <= falta <= 5:
                if clave + "!" in hechos:
                    continue
                hechos.add(clave + "!")
                guardar(hechos)
                if clave + "@anuncio" not in hechos:  # con anuncio, su cuenta atrás ya llega a 0 en pantalla
                    if con_anuncios():
                        anunciar(5)
                    else:
                        avisar(0)
                time.sleep(5)
                c = reiniciar()
                registrar("programado", clave, c)
                return c
            if 5 < falta <= aviso * 60 + 30:
                if clave + "@anuncio" in hechos:
                    continue
                if con_anuncios():  # un solo anuncio con la cuenta atrás entera
                    hechos.add(clave + "@anuncio")
                    guardar(hechos)
                    anunciar(falta - 3)
                    continue
                minutos = int((falta + 59) // 60)
                marcas = [m for m in MARCAS if m < aviso] + [aviso]
                if minutos in marcas and "%s@%d" % (clave, minutos) not in hechos:
                    hechos.add("%s@%d" % (clave, minutos))
                    guardar(hechos)
                    avisar(minutos)
    return 0


def guardar(hechos):
    os.makedirs(os.path.dirname(ESTADO), exist_ok=True)
    corte = (datetime.utcnow() - timedelta(days=3)).strftime("%Y-%m-%d")
    json.dump({"hechos": sorted(h for h in hechos if h[:10] >= corte)}, open(ESTADO, "w"))


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["--tick"]:
        sys.exit(tick())
    if len(a) == 2 and a[0] == "--ahora" and re.fullmatch(r"[0-9]{1,2}", a[1]) and int(a[1]) <= 10:
        sys.exit(ahora_n(int(a[1])))
    print(__doc__)
    sys.exit(2)
