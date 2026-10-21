# Publicar el panel en https://cacas.duckhosting.com.mx/ot-admin/

Estado (21-oct): el panel solo corre en local (`127.0.0.1:3020`). Nada de esto está hecho: hace falta el permiso del
usuario para tocar el Caddy compartido (`/opt/canary/Caddyfile`, contenedor `canary-caddy`) y, aparte, para habilitar los
botones que reinician el juego.

## Por qué no basta con apuntar el Caddy al puerto 3020

El Caddy compartido es un CONTENEDOR (red `canary_canary_net`): `127.0.0.1:3020` del host no le es accesible. Y en el host
el panel usa `docker inspect`/`docker ps` (desarrollo), que en producción no queremos: nada de socket de docker en el panel.

## Opción recomendada: el panel como contenedor del proyecto otmmo

1. **Imagen**: `tools/panel/Dockerfile` (por escribir) con `node:24.19.0-slim`, `pnpm install --frozen-lockfile --ignore-scripts`,
   `PANEL_BASE_PATH=/ot-admin pnpm build` (el basePath de Next es de compilación) y `next start -H 0.0.0.0 -p 3020`. Usuario
   no root.
2. **Servicio** en `deploy/docker-compose.yml` (sin `ports:`; solo redes internas):
   ```yaml
   panel:
     build: ../tools/panel
     restart: unless-stopped
     env_file: ../tools/panel/.env.local          # secretos fuera de git
     environment:
       AUTH_URL: https://cacas.duckhosting.com.mx/ot-admin/api/auth
       DB_HOST: db                                 # ya no docker:otmmo-db-1
       GAME_STATUS_HOST: server
       PANEL_LOCAL_LOGIN: "0"                      # o 1: igual solo valdría desde dentro del contenedor
       OTMMO_RAIZ: /repo
     volumes:
       - ../:/repo:ro                              # mapas, git log y scripts (solo lectura)
       - ../tools/panel/trabajos:/repo/tools/panel/trabajos   # salida de los ensayos en seco
       - /var/lib/otmmo-panel/estado:/estado:ro    # docker ps lo escribe el host (paso 4)
     networks:
       default:
       canary:
         aliases: [otmmo-panel]
     depends_on: [db]
   ```
   Desde ahí la MariaDB es `db:3306` y el estado `server:7173`, sin publicar puertos en el host.
3. **Caddy compartido** (`/opt/canary/Caddyfile`, dentro del sitio cacas.duckhosting.com.mx, antes del `handle` final), con
   respaldo `Caddyfile.bak-<fecha>-otadmin` y `caddy validate` antes de recargar:
   ```caddy
   # /ot-admin/* — panel de OT-MMO. Proyecto: /root/proyectos/ot-mmo/tools/panel (contenedor otmmo-panel)
   redir /ot-admin /ot-admin/
   handle /ot-admin/* {
       reverse_proxy otmmo-panel:3020
   }
   ```
   `handle` y no `handle_path`: Next espera recibir `/ot-admin/...` porque se compiló con ese basePath. Caddy reenvía el
   `Host` original y pone `X-Forwarded-For`/`-Proto`; con eso el login de emergencia queda siempre rechazado desde fuera.
4. **Estado de contenedores sin socket**: un timer de systemd del host (cada 30 s) escribe
   `docker ps -a --filter label=com.docker.compose.project=otmmo --format '{{json .}}' > /var/lib/otmmo-panel/estado/docker.jsonl`.
   Cambio pendiente en `lib/estado.ts`: leer ese archivo cuando exista `PANEL_DOCKER_ESTADO=/estado/docker.jsonl`.
5. **Ensayo en seco de mapas desde el contenedor**: `probar-en-canary.sh` levanta un Compose aislado, y eso exige docker. Sin
   socket, se hace igual que el paso 6: el panel deja una petición y un servicio del host la ejecuta.
6. **Botones reales (reiniciar / publicar mapa)**: el panel NO ejecuta docker. Escribe una petición
   (`/repo/tools/panel/trabajos/peticiones/<id>.json`, montada con escritura) y una unidad `systemd.path` del host la
   recoge y corre `tools/panel/publicar-en-seco.sh` o `tools/panel/publicar.sh --go <candidato>` como root, y escribe el
   resultado junto a la petición. Activarlo exige además `PANEL_PUBLICAR_HABILITADO=1` y el permiso del usuario, porque
   reinicia Canary y tira a los jugadores conectados.
7. **Discord**: la redirect pública `https://cacas.duckhosting.com.mx/ot-admin/api/auth/callback/discord` ya está prevista
   en la app de Discord. Con `AUTH_URL` en https las cookies pasan a `__Secure-otadmin.*`, `Secure`, `Path=/ot-admin`.

## Opción alternativa (más rápida, menos aislada): el panel en el host

Como Eldervale (`next-server` escuchando en la IP de la puerta de enlace de la red de docker, p. ej. `172.x.0.1:3020`),
con un usuario de sistema propio `otmmo-panel` (no root, NO en el grupo docker), un servicio `systemd --user` o de sistema,
`DB_HOST` apuntando a un `127.0.0.1:3307:3306` publicado SOLO en loopback en el compose (cambio en `deploy/docker-compose.yml`),
y el Caddy apuntando a `172.x.0.1:3020`. Los botones reales, igual que en el paso 6 (unidad path del host).

## Lista de lo que hace falta, en orden

1. Permiso del usuario para tocar `/opt/canary/Caddyfile` (compartido por varios proyectos) y para añadir el servicio `panel`.
2. Dockerfile + servicio `panel` + `PANEL_DOCKER_ESTADO` (cambio pequeño en `lib/estado.ts`) + timer del host.
3. `PANEL_BASE_PATH=/ot-admin pnpm build` y prueba por la URL pública: sin sesión 401/redirección, Discord con la lista
   blanca, emergencia rechazada desde fuera.
4. Aparte y con permiso explícito: la unidad `systemd.path` y `PANEL_PUBLICAR_HABILITADO=1` para el paso final de mapas.
