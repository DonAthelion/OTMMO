# Publicar el panel en https://cacas.duckhosting.com.mx/ot-admin/

Estado (21-oct, noche): **código listo, nada desplegado.** El usuario autorizó publicar el panel y activar los botones
reales, pero el sistema de permisos de la sesión bloqueó instalar las unidades de systemd del host y desplegar; hace
falta que el usuario lo ejecute o lo permita explícitamente. No se ha tocado `/opt/canary/Caddyfile` ni se ha levantado
el contenedor `panel`.

## Qué hay en el repo

| Pieza | Archivo |
|---|---|
| Imagen del panel (Node 24.19.0 bookworm-slim, pnpm 11.0.9, basePath `/ot-admin`, usuario `node`, sin secretos) | `tools/panel/Dockerfile`, `.dockerignore` |
| Servicio `panel` (sin puertos; redes `default` + `canary` con alias `otmmo-panel`; `env_file` = `.env.local`) | `deploy/docker-compose.yml` |
| Ejecutor del host con lista blanca (`en-seco`, `publicar`, `reiniciar`), registra en `otmmo_panel_log` | `tools/panel/ejecutor.sh` |
| Unidades systemd: ejecutor (path + service) y estado de docker (timer + service) | `tools/panel/systemd/` |

El contenedor solo monta lo que necesita: `maps/`, `server/world/` y `.git/` en solo lectura (mapas e historial) y
`tools/panel/trabajos/` con escritura (peticiones y ensayos), más `/var/lib/otmmo-panel/estado` en solo lectura (docker ps).
No ve `deploy/.env`, `key.pem` ni el socket de docker.

### Cómo funcionan los botones reales

1. El panel (rol admin) muestra la lista REAL de conectados (consulta fresca al protocolo de estado) y pide escribir
   `REINICIAR` o `PUBLICAR`. Al enviar, el servidor vuelve a consultar: si la lista cambió, rechaza (409) con la nueva.
2. Escribe `trabajos/peticiones/<id>.json` (escritura atómica) y lo apunta en `otmmo_panel_log`.
3. `otmmo-panel-ejecutor.path` (PathExistsGlob) lanza `ejecutor.sh` como root: valida acción/usuario/ids con expresiones
   fijas, mueve la petición a `peticiones-hechas/`, corre el script fijo y escribe `<id>.log` + `<id>.fin`, y lo apunta en
   `otmmo_panel_log` (`ejecutor.<acción>`).
4. El panel enseña el log y el resultado (`/api/acciones/<id>`).

## Pasos pendientes (en orden; los ejecuta el usuario o con su permiso)

```bash
cd /root/proyectos/ot-mmo
# 1. Directorios y dueño (el contenedor corre como uid 1000)
mkdir -p tools/panel/trabajos/peticiones /var/lib/otmmo-panel/estado
chown -R 1000:1000 tools/panel/trabajos

# 2. Unidades del host
cp tools/panel/systemd/otmmo-panel-* /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now otmmo-panel-docker.timer otmmo-panel-ejecutor.path

# 3. Prueba de la cadena SIN tocar el juego: un ensayo en seco por el ejecutor
id=$(date -u +%Y%m%dT%H%M%S)-abcdef
echo "{\"accion\":\"en-seco\",\"id\":\"$id\",\"usuario\":\"prueba\"}" > tools/panel/trabajos/peticiones/$id.json
sleep 90; cat tools/panel/trabajos/$id.fin; tail tools/panel/trabajos/$id.log   # 0 y «RESULTADO: OK»

# 4. Solo el panel (no recrea los demás servicios)
docker compose -f deploy/docker-compose.yml --env-file deploy/.env build panel
docker compose -f deploy/docker-compose.yml --env-file deploy/.env up -d --no-deps panel
docker exec canary-caddy wget -qSO- http://otmmo-panel:3020/ot-admin/login 2>&1 | head -1   # 200
```

5. **Caddy compartido** (`/opt/canary/Caddyfile`, sitio `cacas.duckhosting.com.mx`, justo después del bloque `/ot/*` y
   antes de `@otmmoJuego`). El archivo está montado como archivo suelto: editarlo EN SITIO (sin renombrar), o el
   contenedor seguiría viendo el viejo.
   ```bash
   cp -a /opt/canary/Caddyfile /opt/canary/Caddyfile.bak-$(date +%Y%m%d-%H%M%S)-otadmin
   ```
   ```diff
        handle_path /ot/* {
            reverse_proxy otmmo-web:8080
        }
   +    # /ot-admin/* — panel de administración de OT-MMO (contenedor otmmo-panel, basePath /ot-admin).
   +    redir /ot-admin /ot-admin/
   +    handle /ot-admin/* {
   +        reverse_proxy otmmo-panel:3020
   +    }
        # Mundo de OT-MMO: el cliente abre wss://cacas.duckhosting.com.mx/ en la RAÍZ (sin ruta).
   ```
   ```bash
   docker exec canary-caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
   docker exec canary-caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile
   ```
   Medir antes y después los códigos de todas las rutas del Caddyfile en los dos dominios y comparar. La foto de
   «antes» del 21-oct está guardada en el informe; varias rutas ya daban 502 (servicios apagados), eso es lo normal.
   Si algo que no sea `/ot-admin*` cambia: restaurar el respaldo (`cat respaldo > /opt/canary/Caddyfile`) y recargar.
6. **Comprobar desde fuera**: `/ot-admin` → 308 a `/ot-admin/` → redirección a `/ot-admin/login`; `/ot-admin/api/resumen`
   → 401; «Entrar con Discord» lleva a discord.com con `redirect_uri=https://cacas.duckhosting.com.mx/ot-admin/api/auth/callback/discord`;
   el formulario de emergencia no aparece; cookies `__Secure-otadmin.*` con `Path=/ot-admin`.
7. **Activar los botones reales**: en `deploy/docker-compose.yml`, `PANEL_PUBLICAR_HABILITADO: "1"` y
   `up -d --no-deps panel`. Antes no: sin el ejecutor instalado, las peticiones se quedarían en cola y se ejecutarían de
   golpe al instalarlo.

## Editor de mapas (YATME)

Escucha en 127.0.0.1:5180 del servidor y no tiene login: NO se publica. «Editar» en el panel avisa de que solo funciona
desde el propio servidor o con un túnel SSH (`ssh -L 5180:127.0.0.1:5180 servidor`). Pasarlo por el panel (proxy con
sesión) queda para otra tanda.

## Acceso de emergencia en producción

`PANEL_LOCAL_LOGIN: "0"` en el contenedor. Desde fuera nunca se cumpliría (Caddy añade `X-Forwarded-For` y el Host es el
público), pero así ni existe. El acceso de emergencia sigue disponible ejecutando el panel en el host
(`tools/panel/panel.sh start`, 127.0.0.1:3020, túnel SSH).
