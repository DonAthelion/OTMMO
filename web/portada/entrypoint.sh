#!/bin/sh
# MyAAC lee config.lua evaluando con eval() lo que no reconoce, y no entiende `os.getenv(...)` ni comentarios tras un
# booleano. Se le da una copia reducida: solo líneas `clave = literal` (número, producto de números como
# `5 * 1000`, texto, true/false), sin comentarios.
# `os.getenv("X") or Y` se queda con Y; los que no tienen valor por defecto (mysqlPass) quedan vacíos: la contraseña
# real nunca se escribe en disco. La BD la toma MyAAC del entorno (config.portada.php).
set -eu
sed -E \
	-e 's/^([A-Za-z_]+) = os\.getenv\("[A-Z_]+"\) or (.*)$/\1 = \2/' \
	-e 's/^([A-Za-z_]+) = os\.getenv\("[A-Z_]+"\)[[:space:]]*$/\1 = ""/' \
	/srv/config-canary.lua \
| sed -E -n 's/^([A-Za-z_][A-Za-z0-9_]*) = ("[^"]*"|-?[0-9]+(\.[0-9]+)?( \* [0-9]+)*|true|false)[[:space:]]*(--.*)?$/\1 = \2/p' \
| sed -E 's/^statusProtocolPort = ([0-9]+)$/statusProtocolPort = "\1"/' \
	> /srv/servidor/config.lua
# ^ El puerto de estado va entre comillas a propósito: system/status.php de MyAAC 1.9.5 comprueba el puerto con
#   isset($puerto[0]), que con un número da falso y lo cambia por 7171 (el mundo salía «fuera de línea»).
exec docker-php-entrypoint "$@"
