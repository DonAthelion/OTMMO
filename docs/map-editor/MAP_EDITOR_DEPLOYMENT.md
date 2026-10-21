# Editor de mapas — puesta en marcha

## En producción: https://cacas.duckhosting.com.mx/ot-admin/editor/ (detrás del login del panel)

El editor se sirve como contenedor `editor` (`tools/map-editor/Dockerfile`, servicio en `deploy/docker-compose.yml`)
**sin puertos publicados**, solo en la red `canary` con alias `otmmo-editor` (puerto interno 8080). El Caddy compartido
lo pone detrás de un `forward_auth` contra el panel: cada petición (página, JS, sprites, `/data/*`, `/api/*`) se
pregunta antes a `/ot-admin/api/verificar`, que responde:

| Situación | Respuesta de `verificar` → lo que ve el navegador |
|---|---|
| Sesión con rol **mapper** o **admin** | 200 → el Caddy pasa la petición al editor (con `X-Otmmo-Usuario` y `X-Otmmo-Rol` para el registro de guardados) |
| Sin sesión, navegación HTML | 302 → `/ot-admin/login?callbackUrl=/ot-admin/editor/` (al entrar vuelve al editor) |
| Sin sesión, recurso o API | 401 JSON |
| Sesión con rol viewer | 403 JSON |

Detalles:
- El basePath de Next quita `/ot-admin`: la ruta es `tools/panel/app/api/verificar/route.ts` (`/api/verificar` para
  Next) y el middleware la deja pasar para que decida ella. El login solo acepta `callbackUrl` que empiecen por
  `/ot-admin/editor/` (sin redirecciones abiertas).
- El frontend se compila con `EDITOR_BASE=/ot-admin/editor` (base de Vite) y el servidor de YATME cuelga todo de ese
  prefijo (`EDITOR_BASE` en tiempo de ejecución): `src/lib/base.ts` y `server/index.ts`, parches `OT-MMO:`.
- La imagen no lleva assets de Tibia ni mapas. Volúmenes: `tools/map-editor/data/sprites-png` → `/assets` (ro),
  `tools/map-editor/data/editor` → `/editor-data` (ro, `monsters.xml`), `server/xml/items.xml` → `/items.xml` (ro),
  `maps/vigilia` → `/maps` (rw: lo único que escribe, al guardar). Sistema de archivos de solo lectura, sin
  capacidades; corre como root porque `maps/vigilia` es de root en el host.
- El editor no tiene autenticación propia: su única puerta es el Caddy. No publicar nunca su puerto.

### Bloque para `/opt/canary/Caddyfile` (sitio `cacas.duckhosting.com.mx`), ANTES del `handle /ot-admin*` del panel

```caddy
    # /ot-admin/editor/* — editor de mapas YATME (contenedor otmmo-editor), solo con sesión del panel (mapper/admin).
    # «route» fija el orden: primero se borran las cabeceras X-Otmmo-* que mande el cliente, luego forward_auth
    # (que pone las verdaderas), luego el proxy.
    handle /ot-admin/editor* {
        route {
            request_header -X-Otmmo-Usuario
            request_header -X-Otmmo-Rol
            forward_auth otmmo-panel:3020 {
                uri /ot-admin/api/verificar
                copy_headers X-Otmmo-Usuario X-Otmmo-Rol
            }
            reverse_proxy otmmo-editor:8080
        }
    }
```

(Sin `route`, Caddy ordena `request_header` DESPUÉS de `forward_auth` y borraría las cabeceras buenas: comprobado.)

### Desplegar (lo hace el responsable del servidor)

```bash
cd /root/proyectos/ot-mmo
# 0. Requisitos en el host (una vez): sprites convertidos y XML de criaturas
tools/map-editor/preparar.sh                                   # crea tools/map-editor/data/sprites-png
python3 -I tools/map-editor/scripts/generar_criaturas.py      # crea tools/map-editor/data/editor/monsters.xml
# 1. Editor y panel (el panel cambia: /api/verificar, middleware, login con vuelta y botón «Editar»)
docker compose -f deploy/docker-compose.yml --env-file deploy/.env build editor panel
docker compose -f deploy/docker-compose.yml --env-file deploy/.env up -d --no-deps editor panel
# 2. Caddy: añadir el bloque de arriba antes de «handle /ot-admin*» y recargar (el Caddyfile está montado como
#    archivo: ver docs/DECISIONS.md D-007 sobre editar sin cambiar el inodo)
docker exec canary-caddy caddy reload --config /etc/caddy/Caddyfile
```

Comprobar después: `curl -s -o /dev/null -w '%{http_code}' https://cacas.duckhosting.com.mx/ot-admin/editor/` → 401;
con `Accept: text/html` → 302 al login; desde el navegador con sesión de mapper/admin → carga, y `docker logs
otmmo-editor-1 | grep guardado` registra quién guardó.

### Prueba local hecha (21-oct-2026), sin tocar canary-caddy ni otmmo

Tres contenedores en la red del host, todo en 127.0.0.1: el editor (imagen del Dockerfile, mapa en una copia), un panel
de prueba (imagen de `tools/panel` con login de emergencia y secretos aleatorios, sin la `.env.local` real) y un Caddy
`caddy:2.11.2-alpine` propio con el bloque de arriba. Resultados:
- Sin sesión: página → 302 al login; JS, sprites, `catalog-content.json`, `/data/items.xml`, `/data/creatures/monsters.xml`,
  `appearances.dat` y `/api/map` → **401**; POST de guardado → 401; variantes (`/OT-ADMIN/EDITOR/…`, `..`, `%2F`) → 401.
- Login de emergencia con `callbackUrl=/ot-admin/editor/` → vuelve al editor. Con la cookie: página, JS (1 MB), catálogo,
  items.xml y mapa → 200.
- Chrome (contexto aislado): sin cookie termina en el login; con cookie el editor carga (48 363 casillas), se pone un
  barril y Ctrl+S → `200 {"ok":true}`; el diff del validador da exactamente esa casilla.
- Cabecera `X-Otmmo-Usuario` falsificada por el cliente → reemplazada por la real («Admin local (admin)») en el registro.

## En local (sin panel)

Herramienta **local**. Los assets de Tibia son propiedad de CipSoft: el editor escucha solo en `127.0.0.1`, no pasa por
el Caddy compartido y no se publica en ninguna ruta pública. Nada de `tools/map-editor/data/` entra en git.

## Requisitos

- Node 22+ (probado con 24.19), Python 3 (validador), los assets 15.25 en `client/otclient/data/things/1525/`.
- ~300 MB de disco: `node_modules` (~140 MB) y `data/sprites-png` (163 MB).

## Preparar (una vez, o tras cambiar los assets)

```bash
tools/map-editor/preparar.sh                 # copia el mapa, instala, convierte sprites (~2 min), compila
tools/map-editor/preparar.sh --recopiar-mapa # vuelve a copiar server/world/ → data/maps y data/original (PISA la copia de trabajo)
```

Qué hace:
1. Copia `server/world/otmmo.otbm` y sus XML a `data/maps/` (copia de trabajo) y a `data/original/` (referencia intacta).
   **Nunca escribe en `server/`.**
2. `npm ci --ignore-scripts` y luego `npm rebuild esbuild lzma-native sharp`: son los únicos paquetes con script de
   instalación (revisados: comprobación del binario de esbuild, `node-gyp-build` con binarios ya incluidos, comprobación de
   libvips de sharp). `protobufjs` tiene un postinstall que no se ejecuta y no hace falta.
3. Convierte las 4 927 hojas `.bmp.lzma` a PNG en `data/sprites-png/` (copia también `appearances-*.dat` y el catálogo).
4. `VITE_STORAGE=server npm run build` → `yatme/dist/`.

## Arrancar

```bash
tools/map-editor/arrancar.sh            # http://127.0.0.1:5180
PORT=5190 tools/map-editor/arrancar.sh  # otro puerto
```

Abrir otro mapa (p. ej. Vigilia, sobre una copia):
```bash
mkdir -p tools/map-editor/data/vigilia-prueba && cp maps/vigilia/vigilia* tools/map-editor/data/vigilia-prueba/
MAP_DIR=$PWD/tools/map-editor/data/vigilia-prueba MAP_FILE=vigilia.otbm tools/map-editor/arrancar.sh
```
Para editar el Vigilia del repo directamente: `MAP_DIR=$PWD/maps/vigilia MAP_FILE=vigilia.otbm` (Ctrl+S escribe ahí).

Variables: `HOST` (127.0.0.1), `PORT` (5180), `MAP_DIR` (`data/maps`; se niega si apunta dentro de `server/`),
`MAP_FILE` (`otmmo.otbm`). `ITEMS_XML` apunta al `items.xml` del servidor (solo lectura).

Desde otra máquina: túnel SSH, nunca abrir el puerto:
```bash
ssh -L 5180:127.0.0.1:5180 usuario@servidor   # y abrir http://127.0.0.1:5180 en el navegador local
```

## Uso básico

| Acción | Cómo |
|---|---|
| Zoom | rueda o Ctrl + `=` / Ctrl + `-` / Ctrl + `0` |
| Panorámica | arrastrar con el botón central |
| Piso | PageUp / PageDown o el selector de la derecha |
| Ir a posición | Ctrl + G |
| Seleccionar casilla | herramienta flecha + clic |
| Cambiar suelo / poner objeto | paleta → pestaña RAW → buscar por id o nombre → clic en el mapa |
| Deshacer / rehacer | Ctrl + Z / Ctrl + Y |
| Guardar | Ctrl + S (escribe `data/maps/otmmo.otbm` y sus XML, de forma atómica) |

## Probar en un Canary aislado

```bash
tools/map-editor/probar-en-canary.sh maps/vigilia/vigilia.otbm   # ~1 min; deja el log en data/canary-check/<fecha>/
```
Ver `MAP_FORMAT_COMPATIBILITY.md`. No toca el proyecto `otmmo` ni publica puertos.

## Validar antes de proponer un mapa

```bash
cd tools/map-editor
python3 -I scripts/validar_otbm.py data/original/otmmo.otbm data/maps/otmmo.otbm
```
Debe dar `0 errores` y un diff con solo lo que se quiso cambiar. Llevar el mapa a `server/world/` y reiniciar el servidor
es un paso **manual** del responsable del servidor (fuera del alcance del editor; ver `MAP_FORMAT_COMPATIBILITY.md`).

## Prueba E2E automática (opcional)

Con el editor arrancado y un Chrome con depuración remota en `127.0.0.1:9333`:
```bash
cp data/original/* data/maps/            # partir del original
node scripts/flujo.cjs                   # cambia el suelo de 998,998,7, pone un barril en 1002,998,7 y guarda
node scripts/recarga.cjs                 # recarga, zoom, panorámica, piso 8
python3 -I scripts/validar_otbm.py data/original/otmmo.otbm data/maps/otmmo.otbm   # 2 casillas distintas
```
Las capturas van a `$SALIDA_CAPTURAS` (por defecto `/tmp/map-editor-capturas/`). Los scripts abren su propia pestaña y la
cierran al terminar.

## Docker (alternativa, no usada)

YATME trae `Dockerfile` y `docker-compose.yml`. Si se usa: proyecto Compose propio (no `otmmo`), publicar como
`127.0.0.1:5180:8080` (nunca `5180:8080`), montar los assets en solo lectura y `data/maps` como mapas.

## Parar

`Ctrl+C` en la terminal de `arrancar.sh`, o `pkill -f 'tsx server/index.ts'` si se lanzó en segundo plano (ojo: comprobar
antes con `pgrep -af` que no mata otro proceso tsx).

## Actualizar YATME

La copia está fijada en 0.2.4 (`6d2816b`). Para actualizar: clonar la nueva versión en un directorio vacío, comparar con
`git diff --no-index`, volver a aplicar los parches marcados `OT-MMO:` (lista en `MAP_EDITOR_ARCHITECTURE.md` §4), revisar
los scripts de instalación del nuevo `package-lock.json` y repetir las pruebas de ida y vuelta.
