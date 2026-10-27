#!/usr/bin/env bash
# Publica el cliente de Windows de VALDREN para ValdrenLauncher.
#
#   scripts/publicar-windows.sh              # último run VERDE de «VALDREN - Windows» (rama otclient)
#   scripts/publicar-windows.sh --run 123    # un run concreto
#   scripts/publicar-windows.sh --seco       # todo menos escribir en /srv (enseña qué cambiaría)
#
# Qué hace:
#   1. Baja el artefacto `valdren-windows` del run (gh run download): Valdren.exe, data/, modules/, mods/, init.lua...
#   2. Le añade data/things/1525 del submódulo local (los assets propios no están en git; son los mismos que
#      empaqueta el cliente web).
#   3. Guarda cada archivo por su sha256 en $DESTINO/objetos/ab/abcdef... (direccionado por contenido: lo que no
#      cambió no se vuelve a subir ni a bajar, y un jugador que esté descargando nunca ve un archivo a medias).
#   4. Escribe $DESTINO/manifest.json de golpe (tmp + mv) y guarda el anterior en $DESTINO/historial/.
#
# Se sirve en https://cacas.duckhosting.com.mx/skymp/valdren/ (canary-caddy monta /srv/skymp-updates en /skymp/*).
# No reinicia nada ni toca el servidor del juego.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD

REPO=DonAthelion/OTMMO
WORKFLOW=valdren-windows.yml
DESTINO=${DESTINO:-/srv/skymp-updates/valdren}
THINGS=$ROOT/client/otclient/data/things/1525
RUN=""
SECO=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --run) RUN="$2"; shift 2 ;;
    --seco) SECO=1; shift ;;
    -h|--help) sed -n 2,17p "$0"; exit 0 ;;
    *) echo "opción desconocida: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$RUN" ]]; then
  RUN=$(gh run list -R "$REPO" --workflow "$WORKFLOW" --branch otclient --status success -L 1 --json databaseId -q '.[0].databaseId')
  [[ -n "$RUN" ]] || { echo "no hay ningún run verde de $WORKFLOW" >&2; exit 1; }
fi
read -r SHA FECHA < <(gh run view "$RUN" -R "$REPO" --json headSha,updatedAt -q '.headSha+" "+.updatedAt')
echo "==> Run $RUN (commit ${SHA:0:9}, $FECHA)"

[[ -f "$THINGS/catalog-content.json" ]] || { echo "faltan los assets en $THINGS" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
gh run download "$RUN" -R "$REPO" -n valdren-windows -D "$TMP/cliente"
[[ -f "$TMP/cliente/Valdren.exe" ]] || { echo "el artefacto no trae Valdren.exe" >&2; exit 1; }
mkdir -p "$TMP/cliente/data/things"
cp -r "$THINGS" "$TMP/cliente/data/things/1525"
rm -f "$TMP/cliente/data/things/1525/"*.bak* 2>/dev/null || true

VERSION="$(date -u +%Y.%m.%d)-${SHA:0:7}"
python3 -I - "$TMP/cliente" "$DESTINO" "$VERSION" "$SECO" <<'PY'
import hashlib, json, os, shutil, sys, time
src, dest, version, seco = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1"
files, nuevos, nuevos_bytes = [], 0, 0
for base, dirs, names in os.walk(src):
    dirs.sort()
    for n in sorted(names):
        p = os.path.join(base, n)
        rel = os.path.relpath(p, src).replace(os.sep, "/")
        h = hashlib.sha256()
        with open(p, "rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        sha, size = h.hexdigest(), os.path.getsize(p)
        obj = f"objetos/{sha[:2]}/{sha}"
        files.append({"path": rel, "sha256": sha, "size": size, "url": obj})
        if not os.path.exists(os.path.join(dest, obj)):
            nuevos += 1; nuevos_bytes += size
            if not seco:
                os.makedirs(os.path.join(dest, "objetos", sha[:2]), exist_ok=True)
                tmp = os.path.join(dest, obj + ".tmp")
                shutil.copyfile(p, tmp); os.chmod(tmp, 0o644); os.replace(tmp, os.path.join(dest, obj))
manifest = {
    "client_version": version,
    "released_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "exe": "Valdren.exe",
    # El launcher borra lo que sobre aquí dentro. El cliente escribe su config en %APPDATA%, no en estas carpetas.
    "managed_prefixes": ["data/", "modules/", "mods/"],
    "files": files,
}
total = sum(f["size"] for f in files)
print(f"    {len(files)} archivos, {total/1e6:.1f} MB; nuevos en el almacén: {nuevos} ({nuevos_bytes/1e6:.1f} MB)")
if seco:
    print("    --seco: no se escribió nada"); sys.exit(0)
os.makedirs(os.path.join(dest, "historial"), exist_ok=True)
actual = os.path.join(dest, "manifest.json")
if os.path.exists(actual):
    viejo = json.load(open(actual))
    shutil.copyfile(actual, os.path.join(dest, "historial", f"manifest-{viejo.get('client_version','x')}.json"))
tmp = actual + ".tmp"
with open(tmp, "w") as f:
    json.dump(manifest, f, ensure_ascii=False, indent=1)
os.chmod(tmp, 0o644); os.replace(tmp, actual)
print(f"    manifest.json → {version}")
PY

if [[ $SECO == 0 ]]; then
  URL=https://cacas.duckhosting.com.mx/skymp/valdren/manifest.json
  echo "==> Comprobando $URL"
  curl -fsS "$URL" | python3 -c 'import json,sys; m=json.load(sys.stdin); print("    sirve", m["client_version"], "con", len(m["files"]), "archivos")'
fi
