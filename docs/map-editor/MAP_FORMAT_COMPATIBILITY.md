# Compatibilidad de formato: editor web ↔ Canary 3.6.1

## Cadena de datos en 15.x

```
otmmo.otbm (ids de objeto) ──► appearances.dat (mismo id: sprites + flags) ──► catalog-content.json ──► sprites-*.bmp.lzma
                         └──► items.xml (nombres y propiedades del servidor)
```

- En 15.x **id del servidor = id del cliente**. El servidor carga `server/canary/data/items/appearances.dat`, que es
  byte a byte el mismo que `client/otclient/data/things/1525/appearances-aa44a154….dat`. No hay `items.otb`.
- Hojas de sprites: cabecera CIP de 32 bytes + LZMA1 (lc/lp/pb + diccionario + 8 bytes de tamaño) + BMP 384×384 BGRA
  con magenta = transparente y filas invertidas. YATME las convierte una sola vez a PNG (`scripts/convert-sprites.ts`):
  4 927/4 927 hojas convertidas sin errores con los assets 15.25. **El formato 15.25 no fue un bloqueo.**

## Qué lee Canary (resumen de `src/io/iomap.cpp` y `src/map/mapcache.cpp`)

| Regla de Canary | Qué escribe YATME | ¿Compatible? |
|---|---|---|
| Versión OTBM ≤ 5 | Conserva la leída (2). Desde la UI: 4 (las 3 y 5 quedan deshabilitadas por el parche OT-MMO) | Sí |
| `majorVersionItems` ≥ 3 | Escribe 4 / 4 (antes 3 / 62) | Sí |
| Atributos de mapa 1, 11, 13, 23, 24 (descripción, monstruos, casas, npc, zonas) | Los mismos | Sí (la 1.ª descripción pasa a «Saved with YATME») |
| Casilla: `OTBM_TILE`/`OTBM_HOUSETILE`, flags (3), **un** objeto en línea (9), luego nodos `OTBM_ITEM`/`OTBM_TILE_ZONE` | Igual; como mucho 1 objeto en línea y solo si no tiene atributos | Sí |
| Atributos de objeto sueltos: depot 10, door 14, tele 8, count 15, charges 22, aid 4, uid 5, text 6, desc 7 | Modo «atributos sueltos» para v0-2 y v4 | Sí |
| `OTBM_ATTR_ATTRIBUTE_MAP` (128) | Solo en v3/v5 → **no se usa** | Canary 3.6.1 **no** lo lee (lo rompería) |
| duration/decaying/writtenDate/sleeper (16-21) | YATME los lee pero **no** los escribe | Canary tampoco los lee del OTBM: correcto |
| `OTBM_TOWNS` y `OTBM_WAYPOINTS` obligatorios tras las áreas | Siempre los escribe (aunque estén vacíos) | Sí |
| Cadenas | `u16` longitud + bytes; YATME escribe **UTF-8** | Ver «Codificación» |

## Pruebas hechas (reproducibles)

Todas sobre copias en `tools/map-editor/data/`; nunca sobre `server/world/` ni `server/canary/`.

1. **Validador independiente** `tools/map-editor/scripts/validar_otbm.py`: reimplementa en Python, regla por regla, el
   lector de Canary (escape 0xFD, nodos, `isProp`, `readAttr`, pueblos y waypoints obligatorios) y comprueba contra
   `appearances.dat` que cada id exista y que el primer objeto sea un suelo. Con dos archivos hace un diff semántico
   casilla a casilla.
2. **Ida y vuelta sin navegador** (`scripts/roundtrip.mts`, parser y serializador de YATME):

   | Mapa | Casillas | Objetos | Casillas distintas tras leer→escribir→releer |
   |---|---|---|---|
   | `otmmo.otbm` | 12 952 | 12 952 | **0** (y los 105 173 bytes que siguen a la descripción, idénticos) |
   | `canary.otbm` (casas, teletransportes, 16 pisos) | 1 940 292 | 2 522 273 | **0** (validador Python: 0 errores; los 49 313 avisos «primer objeto no es suelo» ya están en el original) |

3. **Editar en el navegador → guardar → recargar** (puppeteer, `scripts/flujo.cjs` + `scripts/recarga.cjs`):
   diff original ↔ guardado = **exactamente 2 casillas**:
   ```
   (998, 998, 7):  [410 mármol]          -> [408 madera]
   (1002, 998, 7): [410 mármol]          -> [410 mármol, 2523 barril]
   ```
   Las flags de zona protegida (1) se conservan. `otmmo-monster.xml`: mismos 12 spawns y 25 criaturas (cambia el
   orden dentro de cada spawn y la cabecera XML); `npc`, `house`, `zones`: idénticos.

Comandos:
```bash
cd tools/map-editor
python3 -I scripts/validar_otbm.py data/original/otmmo.otbm data/maps/otmmo.otbm
(cd yatme && npx tsx ../scripts/roundtrip.mts ../data/original/otmmo.otbm ../data/rt.otbm)
```

## ¿Lo cargaría Canary? Cómo comprobarlo sin tocar el servidor compartido

El validador da una respuesta estática fiel al código de lectura. La prueba definitiva es cargar el mapa en **otro**
Canary. **No se hizo** (regla: no tocar `otmmo`). Procedimiento propuesto para E2:

1. Proyecto Compose aparte (`docker compose -p otmmo-mapcheck`), **sin puertos publicados**, con la misma imagen del
   servidor y su propia base MariaDB vacía (`schema.sql`), en una red interna.
2. Montar una copia de `data-canary/` con `world/otmmo/otmmo.otbm` reemplazado por el exportado, y `config.lua` copiado
   con `mapName`/credenciales de la base de pruebas.
3. Arrancar, esperar «Map Loaded … in N milliseconds» o una `IOMapException` en el log, y apagar (`down -v`).
   Opcional: `canary --check-map` no existe; el log de arranque es la señal.
4. Automatizable como `tools/map-editor/scripts/probar-en-canary.sh` (no creado todavía).

## Codificación de textos

Canary trata las cadenas como bytes. El generador Python escribía latin-1; YATME lee y escribe UTF-8. Hoy no importa
(«Refugio» es ASCII y la descripción se reemplaza), pero un pueblo/casa/texto con acentos guardado por YATME quedaría en
UTF-8. El cliente 15.x y los XML ya son UTF-8, así que la recomendación es **UTF-8 en todo** y cambiar el generador a
`encode("utf-8")` si se vuelve a usar.

## Reglas para quien edite el mapa

- No elegir OTBM 1.1.0 / 0.7.0 en «Map Properties» (ya están deshabilitadas).
- Pasar siempre `validar_otbm.py ORIGINAL NUEVO` antes de proponer un mapa para el servidor: debe dar 0 errores y un
  diff que solo contenga lo que se quiso cambiar.
