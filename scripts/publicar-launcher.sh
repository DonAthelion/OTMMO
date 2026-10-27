#!/usr/bin/env bash
# Compila ValdrenLauncher para Windows (cross-build en este host) y lo publica para la autoactualización.
#
#   scripts/publicar-launcher.sh [--sin-compilar] [notas]
#
# 1. `pnpm tauri build --target x86_64-pc-windows-gnu` en launcher/ (NSIS con makensis). La firma Authenticode es
#    opcional: launcher/scripts/firmar-windows.sh (VALDREN_FIRMA_PFX). Sin certificado sale sin firmar.
# 2. Firma minisign del instalador para tauri-plugin-updater con la clave de /root/.config/valdren-launcher/
#    (FUERA del repo; si se pierde, los launchers instalados no aceptarán más actualizaciones).
# 3. Publica en /srv/skymp-updates/valdren/launcher/: el instalador versionado + .sig, latest.json (lo lee el
#    launcher al abrir) y ValdrenLauncher-setup.exe (enlace fijo para la web).
#
# Subir la versión ANTES en launcher/src-tauri/tauri.conf.json (y Cargo.toml/package.json): el updater solo instala
# si la versión publicada es MAYOR que la instalada.
set -euo pipefail
cd "$(dirname "$0")/../launcher"
CLAVE=${VALDREN_UPDATER_KEY:-/root/.config/valdren-launcher/updater.key}
DESTINO=${DESTINO:-/srv/skymp-updates/valdren/launcher}
BASE_URL=https://cacas.duckhosting.com.mx/skymp/valdren/launcher

COMPILAR=1
if [[ "${1:-}" == "--sin-compilar" ]]; then COMPILAR=0; shift; fi
NOTAS=${1:-"Actualización de ValdrenLauncher"}

VERSION=$(python3 -c 'import json; print(json.load(open("src-tauri/tauri.conf.json"))["version"])')
[[ -f "$CLAVE" ]] || { echo "falta la clave del updater: $CLAVE" >&2; exit 1; }

if [[ $COMPILAR == 1 ]]; then
  # createUpdaterArtifacts exige la clave privada en el entorno (si no, el build termina en error tras crear el .exe).
  TAURI_SIGNING_PRIVATE_KEY="$(cat "$CLAVE")" TAURI_SIGNING_PRIVATE_KEY_PASSWORD="" \
    pnpm tauri build --target x86_64-pc-windows-gnu
fi
NSIS=src-tauri/target/x86_64-pc-windows-gnu/release/bundle/nsis
SETUP="$NSIS/ValdrenLauncher_${VERSION}_x64-setup.exe"
[[ -f "$SETUP" ]] || { echo "no encuentro $SETUP" >&2; exit 1; }

mkdir -p "$DESTINO"
NOMBRE="ValdrenLauncher_${VERSION}_x64-setup.exe"
cp "$SETUP" "$DESTINO/$NOMBRE"
TAURI_SIGNING_PRIVATE_KEY_PASSWORD="" ./node_modules/.bin/tauri signer sign -f "$CLAVE" "$DESTINO/$NOMBRE" >/dev/null
[[ -f "$DESTINO/$NOMBRE.sig" ]] || { echo "tauri signer no dejó la .sig" >&2; exit 1; }
cp "$DESTINO/$NOMBRE" "$DESTINO/ValdrenLauncher-setup.exe.tmp" && mv "$DESTINO/ValdrenLauncher-setup.exe.tmp" "$DESTINO/ValdrenLauncher-setup.exe"

python3 -I - "$DESTINO" "$VERSION" "$NOMBRE" "$BASE_URL" "$NOTAS" <<'PY'
import json, os, sys, time
dest, version, nombre, base, notas = sys.argv[1:6]
latest = {
    "version": version,
    "notes": notas,
    "pub_date": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "platforms": {"windows-x86_64": {"signature": open(os.path.join(dest, nombre + ".sig")).read().strip(), "url": f"{base}/{nombre}"}},
}
tmp = os.path.join(dest, "latest.json.tmp")
json.dump(latest, open(tmp, "w"), indent=1)
os.replace(tmp, os.path.join(dest, "latest.json"))
PY
chmod 644 "$DESTINO"/*
ls -l "$DESTINO"
echo "Publicado ValdrenLauncher $VERSION → $BASE_URL/latest.json"
echo "Descarga para la web: $BASE_URL/ValdrenLauncher-setup.exe"
