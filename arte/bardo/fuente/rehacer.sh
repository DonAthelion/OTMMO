#!/usr/bin/env bash
# Rehace trovador/trovadora desde los atuendos 128/136 de Tibia. Sin laúd (pedido del usuario).
# 28-oct (v4): sombrero T4 (fieltro marrón de copa redonda con el ala vuelta y pluma carmesí pegada a la cinta) hecho con
# PixelLab inpaint_image_pro_flash sobre el reposo real del Ciudadano/Ciudadana (sombreros/T4.json; alternativas T1 ala
# ancha y T2 boina verde con pluma blanca), pegado en los 9 cuadros de las 4 direcciones, a pie y montado, por
# capa_sombrero.py. Antes (27-oct): v3/pixel.py variante B, sombrero dibujado por fórmula (20-24 px, pluma flotando).
# Uso: arte/bardo/fuente/rehacer.sh   (SOMBRERO=T2 para otra variante). Después: python3 -I scripts/anadir-criaturas.py
set -euo pipefail
R="$(cd "$(dirname "$0")/../../.." && pwd)"
SOMBRERO="${SOMBRERO:-T4}"
# Ajustes del editor de anclas (/ot-admin/atuendos/anclas), si existen.
AJ=(); [ -f "$R/arte/anclas/bardo-$SOMBRERO.json" ] && AJ=("$R/arte/anclas/bardo-$SOMBRERO.json")
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
python3 -I "$R/arte/bardo/exportar_atuendo.py" 128 "$T/128" >/dev/null
python3 -I "$R/arte/bardo/exportar_atuendo.py" 136 "$T/136" >/dev/null
python3 -I "$R/arte/bardo/fuente/capa_sombrero.py" "$T/128" "$R/arte/bardo/atuendos/trovador" "$R/arte/bardo/fuente/sombreros/$SOMBRERO.json" 0 "${AJ[@]}"
python3 -I "$R/arte/bardo/fuente/capa_sombrero.py" "$T/136" "$R/arte/bardo/atuendos/trovadora" "$R/arte/bardo/fuente/sombreros/$SOMBRERO.json" 1 "${AJ[@]}"
