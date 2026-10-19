# Levantar el proyecto en local

Probado el 19-oct-2026 en Ubuntu 24.04 con Docker 29.4 y Compose 5.1. Solo hace falta Docker y git.

## 1. Código
```bash
git clone --recurse-submodules <repo> ot-mmo && cd ot-mmo
```

## 2. Assets de Tibia 15.25 (no se versionan)
Descargar el tag `15.25.0a00a0` de `dudantas/tibia-client` y copiar a `client/otclient/data/things/1525/`:
- todo `assets/` (si un archivo existe también en `.lzma`, basta la versión sin comprimir), y
- **`assets.json.sha256` de la raíz del paquete**. Sin este archivo el cliente dice «Assets for client 15.25 are not installed».

## 3. Compilar (la primera vez tarda ~1 h cada uno; después, minutos)
```bash
./scripts/build-server.sh               # -> server/bin/canary
./scripts/build-web.sh                  # -> web/dist-release/  (BUILD_TYPE=Debug para ws:// sin TLS)
```
Cada vez que cambien `data/` o `modules/` del cliente hay que volver a correr `build-web.sh`: van empaquetados dentro de `otclient.data`.

## 4. Configurar y arrancar
```bash
cp deploy/.env.example deploy/.env      # y cambiar TODAS las contraseñas
docker compose -f deploy/docker-compose.yml --env-file deploy/.env up -d --build
./scripts/seed-dev.sh                   # cuentas dev1@local y dev2@local (clave = DEV_PASSWORD)
```
El servidor está listo cuando el log dice `OT-MMO Dev server online!`:
`docker compose -f deploy/docker-compose.yml --env-file deploy/.env logs -f server`

## 5. Jugar desde el navegador
Público: **https://cacas.duckhosting.com.mx/ot/otclient.html** → **Start** → email y contraseña → **Ingresar**.

El cliente ya trae fijo el servidor (`https://cacas.duckhosting.com.mx/ot/login.php`, versión 1525, puerto 443) y arranca en español,
así que no muestra Servidor, Versión ni Puerto (modo `EnterGame.setUniqueServer` de OTClient al haber un solo servidor en `Servers_init`).
Si el login falla, el cliente borra email y contraseña: hay que volver a escribirlos.

Cuentas de prueba: `dev1@local` y `dev2@local`, contraseña = `DEV_PASSWORD` de `deploy/.env`.

⚠ Si algún día se vuelve a mostrar el campo Puerto: **nunca 7171** (con 7171 el cliente usa el login TCP antiguo y falla con «ERROR 73», `entergame.lua:827`).
