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
1. Abrir `https://localhost:7443/otclient.html` (certificado local de Caddy: aceptar la advertencia) y pulsar **Start**.
2. En la pantalla de login:
   - **Versión del cliente: 1525**
   - **Servidor:** `https://localhost:7443/login.php`
   - **Puerto: 7443**. ⚠ Cualquier valor que **no sea 7171**: con 7171 el cliente intenta el login TCP antiguo y falla con «ERROR 73» (`modules/client_entergame/entergame.lua:827`).
   - Email `dev1@local`, contraseña = `DEV_PASSWORD` de `deploy/.env`.
3. El cliente borra email y contraseña después de un error: hay que volver a escribirlos.

Todos los puertos escuchan solo en `127.0.0.1`. Para abrirlo a internet ver `DEVELOPMENT_STATUS.md` (pendiente).

## Probar desde otro PC sin abrir nada a internet (túnel SSH)
```bash
ssh -N -L 7443:127.0.0.1:7443 root@195.26.241.62
```
Con el túnel abierto, el navegador del PC usa `https://localhost:7443/otclient.html` como si fuera local.
El cliente ya trae precargado el servidor `https://localhost:7443/login.php` (puerto 7443, versión 1525):
solo hay que elegirlo en «Servidor» y escribir email y contraseña.
