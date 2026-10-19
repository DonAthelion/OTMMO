# Decisiones

Formato: qué se decidió, por qué, y qué lo haría cambiar.

## D-001 · Servidor: Canary, no TFS (19-oct-2026)
- **Canary** (protocolo 15.25) en vez de **The Forgotten Server** (13.10).
- Por qué: OTClient Redemption y Canary son del mismo equipo y la versión 15.25 coincide en servidor, cliente y paquete de assets. Para 13.10 no hay paquete de assets publicado (dudantas/tibia-client salta de 12.91 a 13.16).
- A favor de TFS, para el registro: código más pequeño y login HTTP integrado (`httpPort`), sin servicio extra.
- Cambiaría si: Canary resulta demasiado acoplado a sistemas de Tibia real (forja, rueda, etc.) como para reemplazarlos limpiamente.

## D-002 · Cliente web: OTClient Redemption principal, compilado a WebAssembly (19-oct-2026)
- El soporte de navegador ya vive en `opentibiabr/otclient` (`browser/`, `Dockerfile.browser`). El fork de OTArchive está detenido desde el 25-jun-2025.
- **Mismo código** para el cliente descargable y el web: los módulos Lua y la UI se comparten tal cual. Solo cambia el transporte (`Connection` TCP vs `WebConnection` WebSocket) y el empaquetado.
- Descartado `davideluque/otclient-web` (TypeScript/PixiJS): solo protocolo 7.6, sería un segundo juego que mantener.

## D-003 · Un solo origen HTTPS para el navegador (19-oct-2026)
- `web` (Caddy) sirve página, `/login.php` y el WebSocket de juego en el mismo host:puerto.
- Por qué: login-server no envía cabeceras CORS. Mismo origen = no hace falta CORS ni el fork `login-server-cors`.
- El WebSocket se reconoce por las cabeceras `Upgrade` en la ruta raíz, porque el cliente abre `wss://host:puerto/` sin ruta.

## D-004 · Datapack `data-canary` y mapa `canary.otbm` (19-oct-2026)
- Datapack mínimo de Canary en vez de `data-otservbr-global` (réplica de Tibia real). Es la base sobre la que se construye lo propio.
- Ciudades del mapa (leídas del .otbm): 1 Montag (5010,4998,7), 2 Tihamah, 3 Tps Room, 4 Nahag Village, 5 Alexandria, 6 Thalom, 7 Katorga, 8 Strongarm.

## D-005 · Builds en contenedor, versiones fijas (19-oct-2026)
- `Dockerfile.x86` de Canary exige un feed NuGet privado (token de GitHub): no se usa. Builder propio `scripts/build-server.sh`.
- `Dockerfile.browser` de OTClient usa emsdk `latest`: se reemplaza por `scripts/build-web.sh` con emsdk **6.0.11** fijo.
- Ambos limitados a 5-6 CPU y `nice 10`: la máquina comparte CPU con los servidores de Eldervale.

## D-006 · Canary viejo de /opt/canary borrado (19-oct-2026, pedido por el usuario)
- Se borraron contenedores, imágenes, código, base de datos y MyAAC del Canary de mayo (protocolo 15.00).
- **Se conservaron** `canary-caddy` y `giga-captcha` (y `Caddyfile`, `caddy-data`, `caddy-config`): ese Caddy publica los puertos 80/443 de todos los demás proyectos. Respaldo del compose: `/opt/canary/docker-compose.yml.bak-pre-borrar-canary-20261019`.
- Pendiente: el `handle` final de `cacas.duckhosting.com.mx` aún apunta a `canary-myaac` (ya estaba caído desde hace 2 semanas).

## D-007 · Publicación por el Caddy compartido (19-oct-2026, con OK del usuario)
- `/opt/canary/Caddyfile` (bloque `cacas.duckhosting.com.mx`): `/ot/*` → `otmmo-web:8080` y el WebSocket en la raíz exacta `/` (solo con `Upgrade: websocket`) → `otmmo-web:8080`. Respaldo: `Caddyfile.bak-2026-10-19-otmmo`.
- ⚠ El Caddyfile está montado como **archivo**: si un editor lo reemplaza (nuevo inode), el contenedor sigue viendo el viejo y `caddy reload` recarga lo viejo. Se aplicó en caliente copiándolo a `caddy-config/Caddyfile.activo` (`/config` dentro del contenedor) y recargando desde ahí. Al reiniciar el contenedor lee el archivo del host, que es idéntico.
- `deploy/.env`: `PUBLIC_HOST=cacas.duckhosting.com.mx`, `PUBLIC_GAME_PORT=7172` (el cliente web lo convierte en 443).

## Deuda conocida

- **D-SEC-1 · Contraseñas en SHA1 sin sal.** login-server 1.1.4 solo compara `SHA1(password)` (`src/database/account.go:47-53`). Canary ya soporta Argon2 (`passwordType`). Arreglo: parchear login-server para Argon2 (es AGPL-3.0: si lo modificamos y lo servimos, hay que publicar el código). Bloquea abrir el servidor al público.
- **D-SEC-2 · Cuenta `god` del schema.** `server/canary/schema.sql` inserta una cuenta admin con contraseña conocida. `scripts/seed-dev.sh` la bloquea con un hash aleatorio; en producción hay que borrarla o no importarla.
