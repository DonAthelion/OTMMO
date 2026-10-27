#!/usr/bin/env bash
# Paso de firma Authenticode OPCIONAL. Tauri lo llama (bundle.windows.signCommand) con cada .exe que genera:
# el binario del launcher y el instalador NSIS. Sin certificado no hace nada y el instalador sale SIN FIRMAR
# (Windows SmartScreen avisará «editor desconocido» hasta que haya certificado y reputación).
#
# Para firmar, exportar antes de `pnpm tauri build`:
#   VALDREN_FIRMA_PFX=/ruta/fuera/del/repo/certificado.pfx
#   VALDREN_FIRMA_CLAVE=<contraseña del .pfx>       (opcional)
#   VALDREN_FIRMA_TSA=http://timestamp.digicert.com (opcional; sello de tiempo)
# Requiere osslsigncode (apt install osslsigncode).
set -euo pipefail
f="$1"
if [[ -z "${VALDREN_FIRMA_PFX:-}" ]]; then
  echo "firmar-windows: sin VALDREN_FIRMA_PFX, $(basename "$f") queda sin firmar"
  exit 0
fi
command -v osslsigncode >/dev/null || { echo "firmar-windows: falta osslsigncode" >&2; exit 1; }
tmp="$f.firmado"
osslsigncode sign -pkcs12 "$VALDREN_FIRMA_PFX" ${VALDREN_FIRMA_CLAVE:+-pass "$VALDREN_FIRMA_CLAVE"} \
  -n "VALDREN" -i "https://cacas.duckhosting.com.mx/" -h sha256 \
  ${VALDREN_FIRMA_TSA:+-ts "$VALDREN_FIRMA_TSA"} -in "$f" -out "$tmp"
mv "$tmp" "$f"
echo "firmar-windows: firmado $(basename "$f")"
