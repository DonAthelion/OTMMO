# Arquitectura (Fase 0)

```
Navegador (OTClient WASM/WebGL2)            Cliente Windows (OTClient nativo) [pendiente]
   │ HTTPS: página + POST /login.php            │ HTTP login + TCP 7172
   │ WSS:   wss://host:puerto/  (juego)         │
   ▼                                            │
 web (Caddy, un solo origen) ──/login*──► login (login-server 1.1.4) ──┐
   │ Upgrade: websocket                                                │
   ▼                                                                   ▼
 ws (websockify 7900) ──TCP──► server (Canary 15.25, :7172) ──────► db (MariaDB 11.4)
```

- **Autoridad**: toda la lógica (daño, inventario, posición, recompensas) corre en `server`. Los clientes solo envían intenciones del protocolo de Tibia; Canary las valida.
- **Login**: `login` comprueba email+contraseña, crea una fila en `account_sessions` (SHA-256 de la clave) y devuelve la lista de personajes y el mundo. El cliente abre el socket de juego con esa clave; Canary (`authType = "session"`) la valida contra `account_sessions`.
- **Web y nativo comparten** módulos Lua, UI (`.otui`) y lógica del cliente: es el mismo repositorio OTClient compilado para dos destinos. No hay una segunda interfaz HTML.

## Carpetas

| Carpeta | Contenido |
|---|---|
| `server/canary` | Submódulo Canary (motor C++ + datapack Lua). Las modificaciones propias irán en commits sobre un fork, separados y documentados. |
| `server/bin` | Binario compilado (ignorado por git). |
| `client/otclient` | Submódulo OTClient Redemption. |
| `client/assets` | Assets de CipSoft descargados (ignorado por git, NO redistribuir). |
| `web/dist-release`, `web/dist-debug` | Salida de la build WebAssembly (ignorado). |
| `deploy/` | `docker-compose.yml`, `config.lua` del servidor, Caddyfile, `.env` (ignorado). |
| `scripts/` | `build-server.sh`, `build-web.sh`, `seed-dev.sh`. |
| `docs/` | Esta documentación. |

Las carpetas `database/` y `tests/` se llenarán cuando haya migraciones y pruebas propias. Por ahora el esquema es `server/canary/schema.sql` y Canary aplica sus migraciones (`data-canary/migrations`) al arrancar.
