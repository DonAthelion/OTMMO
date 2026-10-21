# Panel de administración (tools/panel)

Next.js 15.5 + Auth.js (next-auth 5 beta) + Tailwind 4 + mysql2, como el panel de Eldervale pero en su propia carpeta y
con dependencias de versión fija (`tools/panel/package.json`, instaladas con `pnpm install --ignore-scripts`; ninguna
trae scripts de instalación). Corre SOLO en `127.0.0.1:3020`.

```bash
cd tools/panel
pnpm install --ignore-scripts      # primera vez
./panel.sh build                   # next build (en su carpeta; no toca nada más)
./panel.sh start | stop | status   # para SOLO el next-server cuyo cwd es tools/panel (nunca pkill)
```

Abrir http://127.0.0.1:3020 (o por túnel SSH: `ssh -L 3020:127.0.0.1:3020 servidor`; el login de emergencia también
funciona por el túnel porque la conexión llega desde 127.0.0.1).

## Configuración: `tools/panel/.env.local` (permisos 600, ignorado por git)

| Variable | Qué es |
|---|---|
| `DISCORD_CLIENT_ID`, `DISCORD_CLIENT_SECRET` | App de Discord propia de OT-MMO (ver «Discord» abajo). Vacías = solo emergencia. |
| `PANEL_ADMINS`, `PANEL_MAPPERS`, `PANEL_VIEWERS` | Lista blanca: ids de Discord separados por comas. Quien no está, no entra. |
| `AUTH_SECRET` | Firma de la cookie de sesión (aleatorio). Cambiarlo cierra todas las sesiones. |
| `PANEL_LOCAL_LOGIN` | `1` = acceso de emergencia activo (solo admin, solo 127.0.0.1). `0` lo apaga. |
| `PANEL_LOCAL_PASSWORD` | Contraseña de emergencia (aleatoria, generada al instalar). Solo está en este archivo. |
| `DB_HOST`, `DB_PORT`, `DB_NAME` | MariaDB del juego. `docker:otmmo-db-1` = IP del contenedor vía `docker inspect`. |
| `DB_USER`, `DB_PASSWORD` | Cuenta normal del juego (`otmmo`): solo para escrituras (baneos, mover, registro). |
| `DB_RO_USER`, `DB_RO_PASSWORD` | `otmmo_panel_ro`: solo `SELECT ON otmmo.*`, para todas las vistas. |
| `GAME_STATUS_HOST`, `GAME_STATUS_PORT` | Protocolo de estado de Canary (`docker:otmmo-server-1`, 7173). |
| `PANEL_BAN_PLAYER_ID` | Opcional. Personaje que figura como autor en `account_bans.banned_by` (FK a players). Sin él: el de mayor `group_id`. |
| `PANEL_PUBLICAR_HABILITADO` | `0`. El paso real de publicar mapa (copiar + reiniciar) está pendiente de autorización. |
| `PANEL_MAP_EDITOR_URL` | Opcional. Enlace de «Editar» (por defecto http://127.0.0.1:5180/). |

## Acceso

- **Discord (OAuth2, scope `identify`)**: el id de Discord se compara EN CADA PETICIÓN con las listas de `.env.local`; quitar a
  alguien de la lista y reiniciar el panel le corta el acceso aunque conserve la cookie.
- **Emergencia (contraseña)**: solo rol admin y solo si la petición es local directa: `Host` 127.0.0.1/localhost,
  `X-Forwarded-For` local y sin cabeceras de proxy (`Via`, `Forwarded`, `X-Real-IP`, `X-Forwarded-Host` ajeno). Detrás
  del Caddy nunca se cumple. 5 fallos por IP = 15 min bloqueado. El formulario ni se muestra si no se cumple.
- Cookie de sesión JWT de Auth.js: `HttpOnly`, `SameSite=Lax` (Strict rompería la vuelta desde Discord), 8 h, `Secure` en https.
- API: middleware (runtime Node) responde 401 sin sesión; cada ruta vuelve a comprobar rol y, en métodos que escriben, el
  `Origin`. Páginas: el layout redirige a `/login` sin sesión.

| Rol | Puede |
|---|---|
| viewer (Lector) | Ver resumen, personajes, cuentas, baneos, mapas. |
| mapper (Mapeador) | Lo anterior + publicar mapa en seco. |
| admin (Administrador) | Todo: banear/levantar, mover al templo, registro, (paso final de publicar cuando se autorice). |

Todas las acciones (y los inicios de sesión, también los rechazados) quedan en la tabla `otmmo_panel_log` de la MariaDB
del juego (fecha UTC, usuario, proveedor, rol, acción, objetivo, detalle JSON, IP, resultado). Página `/registro`.

## Discord: crear la aplicación (hecho por el usuario el 21-oct; para referencia)

1. https://discord.com/developers/applications → *New Application* → nombre «OT-MMO Admin». NO reutilizar la de Eldervale.
2. *OAuth2* → copiar *Client ID* y *Client Secret* (Reset Secret) a `DISCORD_CLIENT_ID` / `DISCORD_CLIENT_SECRET`.
3. *OAuth2 → Redirects*, añadir exactamente:
   - `http://127.0.0.1:3020/api/auth/callback/discord` (local)
   - `https://cacas.duckhosting.com.mx/ot-admin/api/auth/callback/discord` (público)
4. No hace falta bot ni permisos: el panel solo pide el scope `identify`.
5. Tu id de Discord (Ajustes → Avanzado → Modo desarrollador → clic derecho en tu nombre → *Copiar ID*) va en `PANEL_ADMINS`.
6. `./panel.sh stop && ./panel.sh start` (Next lee `.env.local` al arrancar).

## Datos: de dónde sale cada cosa

- **Conectados (fiable)**: protocolo de estado de Canary en el puerto 7173, petición `0x01` con
  `REQUEST_PLAYERS_INFO|REQUEST_EXT_PLAYERS_INFO` (0x28). Lo fiable es la LISTA (bloque 0x21, sale de `getPlayers()`:
  todos los personajes dentro, en tiempo real). El NÚMERO (bloque 0x20, y el `online=` del XML que lee
  `scripts/jugadores-en-linea.sh`) es `filteredOnlinePlayers` (`Game::getPlayerStats`, game.cpp): excluye a quien lleva
  más de 15 min inactivo y cuenta como máximo 4 por IP (regla de otservlist). Por eso el panel cuenta la lista y enseña el
  número público solo si difiere; `jugadores-en-linea.sh` puede decir de menos con gente quieta dentro. Canary limita a 1 consulta cada 5 s por IP: el
  panel cachea 10 s y, si la necesita fresca (mover al templo), reintenta a los 5,5 s.
- **players_online (no fiable)**: Canary la vacía y reescribe cada 10 min (`UPDATE_PLAYERS_ONLINE_DB` en
  `server/canary/src/game/game.hpp`). Se muestra al lado, marcada como orientativa.
- **Contenedores**: `docker ps -a --filter label=com.docker.compose.project=otmmo` (solo lectura). Solo desarrollo: ver PUBLICAR.md.
- **Baneos**: tablas reales de Canary `account_bans` (activos, PK `account_id`, `expires_at = 0` permanente) y
  `account_ban_history`. Levantar hace lo mismo que Canary al caducar (`IOBan::isAccountBanned`): copia a historial y borra.
  Canary comprueba el baneo AL ENTRAR: no expulsa a quien ya está dentro.
- **Mover al templo** (1400,1377,7, pueblo 1 Vigilia): `UPDATE players SET posx/posy/posz` solo si el protocolo de estado
  (consulta fresca) dice que NO está conectado; si el estado no responde, se niega.

## Mapas

- `/mapas`: `maps/vigilia` (fuente del editor), `maps/staging` (combinado versionado), `server/world` (en vivo) con huella
  sha256 y si coincide con el servidor; historial `git log -- maps/ server/world/`; «Editar» abre YATME (127.0.0.1:5180).
- `/mapas/publicar` → `tools/panel/publicar-en-seco.sh`: valida la fuente, ejecuta `combinar_mundo.py` en un árbol
  temporal (copias de los scripts + enlaces de solo lectura; la salida va a `tools/panel/trabajos/<id>/`, NO a
  `maps/staging`), valida el combinado, lo carga en `probar-en-canary.sh` (Canary aislado `otmmo-mapas`, red interna, BD
  efímera), muestra diferencias contra `server/world` y `maps/staging` y los jugadores conectados.
- Paso final «Copiar a server/world y reiniciar»: implementado en `publicarDeVerdad()` (lib/mapas.ts) → `tools/panel/publicar.sh
  --go <candidato>` (respaldo en `tools/map-editor/data/respaldos/world-*`, copia atómica, `docker compose restart server`,
  espera «server online»). Deshabilitado: la API responde 423 «pendiente de autorización» mientras
  `PANEL_PUBLICAR_HABILITADO` no sea `1`. Sin `--go` el script solo describe lo que haría.

Publicar en la web: [PUBLICAR.md](PUBLICAR.md).
