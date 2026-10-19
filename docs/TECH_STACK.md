# Stack técnico (Fase 0)

Versiones fijadas el 19-oct-2026. Cambiar una versión = actualizar esta tabla y `DECISIONS.md`.

| Pieza | Proyecto | Versión fijada | Licencia | Dónde |
|---|---|---|---|---|
| Servidor del juego | [opentibiabr/canary](https://github.com/opentibiabr/canary) | commit `52550d5e3c0f` (v3.6.0-106), protocolo **15.25** | GPL-2.0 | `server/canary` (submódulo) |
| Cliente (nativo y web) | [opentibiabr/otclient](https://github.com/opentibiabr/otclient) (Redemption) | commit `53d3a8ac2a09` (4.1-27) | MIT | `client/otclient` (submódulo) |
| Login HTTP | [opentibiabr/login-server](https://github.com/opentibiabr/login-server) | imagen `ghcr.io/opentibiabr/login-server:1.1.4` (build 22-may-2026) | AGPL-3.0 | contenedor `login` |
| Base de datos | MariaDB | `mariadb:11.4.13` | GPL-2.0 | contenedor `db` |
| Puente WebSocket→TCP | [novnc/websockify](https://github.com/novnc/websockify) | `0.13.0` (pip) | LGPL-3.0 | contenedor `ws` |
| Servicio de cuentas | propio (`server/cuentas`) | Python 3.12.12 + PyMySQL 1.2.3 | — / MIT | contenedor `cuentas` |
| Web / TLS | Caddy | `caddy:2.11.2-alpine` | Apache-2.0 | contenedor `web` |
| Compilador web | Emscripten (emsdk) | `6.0.11` | MIT/NCSA | `scripts/build-web.sh` |
| Dependencias C++ | vcpkg | baseline `9e593bb18ea6` (la misma en Canary y OTClient) | MIT | caché en `.cache/` |
| Assets gráficos | dudantas/tibia-client (archivos de CipSoft) | tag `15.25.0a00a0` | **Propiedad de CipSoft**, no redistribuir | `client/assets/` (ignorado por git) |

## Por qué esta combinación

- **Canary + OTClient Redemption** son de la misma organización (opentibiabr) y avanzan juntos: Canary declara `CLIENT_VERSION = 1525` y OTClient lista 1525 en `g_game.getSupportedClients()` (`modules/gamelib/game.lua:64`).
- Hay assets publicados exactamente para 15.25. Para TFS (13.10) no existe un paquete 13.10 (el más cercano es 13.16): ver `DECISIONS.md` D-001.
- El soporte de navegador **ya está en la rama principal de OTClient** (`browser/`, `src/framework/net/webconnection.cpp`). El fork de OTArchive no se mueve desde el 25-jun-2025; `davideluque/otclient-web` solo habla el protocolo 7.6.

## Protocolos y puertos

| Tramo | Protocolo | Puerto |
|---|---|---|
| Navegador → `web` | HTTPS (página + `/login.php`) | local 7443 |
| Navegador → `web` → `ws` → `server` | WSS → TCP (protocolo de juego Tibia 15.25, XTEA/RSA) | `ws` 7900 → `server` 7172 |
| `login` → `db` | MySQL | 3306 (interno) |
| `server` → `db` | MySQL | 3306 (interno) |

El cliente moderno **no usa** el puerto de login TCP 7171: hace login por HTTP (JSON) y luego abre el socket de juego.
En la build web, el cliente abre `wss://<host>:<puerto>/` usando el host/puerto que devuelve el login (`externaladdressprotected`/`externalportprotected`); si el puerto es 7172 lo cambia a **443** (`src/client/protocolgame.cpp:36-41`).

## Limitaciones del cliente WebAssembly (comprobadas en el código)

- Build **Release** fuerza `wss://`; **Debug** usa `ws://` (`webconnection.cpp:95-99`).
- Usa pthreads → necesita `SharedArrayBuffer` → la página debe servirse con `COOP: same-origin` y `COEP: require-corp`, y en contexto seguro (HTTPS o `localhost`).
- Memoria fija de 1 GiB (`INITIAL_MEMORY=1073741824`, `ALLOW_MEMORY_GROWTH=0`).
- `data/`, `modules/`, `mods/` e `init.lua` se empaquetan en `otclient.data` **al compilar** (`--preload-file`, `src/CMakeLists.txt:947-951`). Cambiar un módulo Lua del cliente = volver a enlazar la build web.
