#!/usr/bin/env bash
# Rehace trovador/trovadora desde los atuendos 128/136 de Tibia (27-oct, v2: sombrero, pluma y laúd más pequeños,
# el laúd casi vertical a la espalda para que la figura no se lea «tumbada»). Uso: arte/bardo/fuente/rehacer.sh
set -euo pipefail
R="$(cd "$(dirname "$0")/../../.." && pwd)"
T="$(mktemp -d)"
python3 -I "$R/arte/bardo/exportar_atuendo.py" 128 "$T/128" >/dev/null
python3 -I "$R/arte/bardo/exportar_atuendo.py" 136 "$T/136" >/dev/null
P='{"sombrero2d": {"a_ala": 7.0, "b_ala": 3.3, "a_copa": 3.9, "b_copa": 2.1, "alto": [-2.6, -4.3]}, "pluma_escala": 0.62, "pluma_ancho": 0.8, "laud": {"mastil": 6.5, "incl": 0.3, "centro_z": -10.0}}'
cd "$R/arte/bardo/fuente"
python3 componer.py "$T/128" "$R/arte/bardo/atuendos/trovador" "$P"
python3 componer.py "$T/136" "$R/arte/bardo/atuendos/trovadora" "$P"
rm -rf "$T"
