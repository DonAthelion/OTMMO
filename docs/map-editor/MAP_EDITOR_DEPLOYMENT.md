# Editor de mapas — puesta en marcha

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
