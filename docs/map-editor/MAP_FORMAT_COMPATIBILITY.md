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

## ¿Lo carga Canary? `probar-en-canary.sh` (hecho en E2)

```bash
tools/map-editor/probar-en-canary.sh RUTA/mapa.otbm                       # mapa + sus XML del mismo directorio
INCLUIR="998,998,7;1002,998,7" tools/map-editor/probar-en-canary.sh ...    # casillas que se comprueban sí o sí
```

- Proyecto Compose **`otmmo-mapas`**, red `internal: true` (sin salida), **sin puertos publicados**, MariaDB efímera
  (tmpfs + `schema.sql`) con contraseña aleatoria por ejecución (no se escribe en ningún archivo).
- Mismo binario `server/bin/canary`, misma imagen `otmmo-server`, mismos montajes que el servidor real, todo en solo
  lectura; el mapa se copia a una carpeta temporal y se monta como `data-canary/world/otmmo/otmmo.otbm`.
- **Hallazgo importante**: Canary **no se detiene** con un mapa corrupto: `Map::load` captura la excepción, registra
  `The map in folder … is missing or corrupted` y arranca con el mundo vacío («server online» igual). Por eso «arrancó»
  no prueba nada, y el script exige además una **sonda Lua** (`sonda/prueba_mapa.lua`, copiada solo en el Canary
  aislado) que, al arrancar, compara ~300 casillas de muestra (suelo final + objetos, extraídas del propio `.otbm` por
  `validar_otbm.py --muestra-lua`), los pueblos y el número de casas con lo que Canary tiene en memoria.
- Éxito = `[PruebaMapa] RESUMEN … fallos=0` + `server online` y ninguna línea de mapa corrupto / XML que falte.
- Al terminar: `down -v` (no queda nada). Un arranque tarda ~15-20 s.

Resultados (20-oct-2026):

| Mapa | Resultado |
|---|---|
| `otmmo.otbm` original | OK, 300/300 casillas |
| `otmmo.otbm` guardado por el editor (suelo cambiado + barril) | OK, 302/302 (incluidas las 2 editadas) |
| `otmmo.otbm` truncado a 60 KB (control negativo, `SIN_VALIDAR=1`) | **FALLO** detectado («missing or corrupted») |
| `maps/vigilia/vigilia.otbm` (base E2) | OK, 301/301 casillas, `casas=52` |
| `maps/vigilia/vigilia.otbm` (E3-E4) | OK, 303/303, `casas=52 con_puerta=52 aids=5`, `cambios_de_piso=2/2` |
| ese mismo guardado por el editor con una casilla NUEVA en el piso 6 | OK, 48 181 casillas (la nueva incluida) |
| `maps/vigilia/vigilia.otbm` (E5) | OK, 308/308 con banderas, `casillas_pvp_comprobadas=3`, 52 casas con puerta, 5 aids, 2/2 escaleras |

La sonda además comprueba (E3): casas con puerta reconocida por Canary (`House:getDoorCount`), casilla del templo de
cada pueblo transitable, objetos con actionId (estaciones) y cada cambio de piso (escaleras, agujeros): que Canary
vea el flag y que el destino calculado con las reglas de `Tile::queryDestination` exista y se pueda pisar. Antes de
contar puertas materializa las casillas de casa, porque **Canary crea las casillas de forma perezosa** (`MapCache`):
una puerta o cama solo se registra en su casa cuando su casilla se crea.

Desde E5 cada casilla de muestra lleva también sus banderas OTBM y la sonda comprueba que Canary aplique la misma
(PZ / sin PvP / PvP). Ojo: Canary usa **LuaJIT 2.1** (Lua 5.1): nada de operadores de bits `&`, se usa `bit.band`.

Reglas de Canary 3.6.1 que afectan al mapa (de `iomap.cpp`):
- Banderas de zona: PZ (1), sin PvP (4), PvP (16), sin logout (8). Si hay varias, **solo una** de las tres de zona:
  PZ > sin PvP > PvP.
- En casillas de **casa** se descartan los objetos **movibles** (aviso en el log) y las **camas y papeleras** (sin
  aviso: viven en la base de datos). `validar_otbm.py` da error con objetos movibles en casas.
- Puerta de casa = objeto `type="door"` en una casilla de casa con house door id (atributo 14) distinto de 0.
- Locker = objeto `type="depot"` con depot id (atributo 10) = id del pueblo.

Matiz de 15.x: el pincel de arena de RME/YATME pone en la orilla objetos «shallow water» que también son suelo
(`ground_equivalent`). YATME deja la arena debajo; Canary se queda con el **último** suelo, así que en el juego queda
igual que con RME. `validar_otbm.py` lo cuenta como «info» y la muestra usa el último suelo, como Canary.

## Codificación de textos

Canary trata las cadenas como bytes. El generador Python escribía latin-1; YATME lee y escribe UTF-8. Hoy no importa
(«Refugio» es ASCII y la descripción se reemplaza), pero un pueblo/casa/texto con acentos guardado por YATME quedaría en
UTF-8. El cliente 15.x y los XML ya son UTF-8, así que la recomendación es **UTF-8 en todo** y cambiar el generador a
`encode("utf-8")` si se vuelve a usar.

## Reglas para quien edite el mapa

- No elegir OTBM 1.1.0 / 0.7.0 en «Map Properties» (ya están deshabilitadas).
- Pasar siempre `validar_otbm.py ORIGINAL NUEVO` antes de proponer un mapa para el servidor: debe dar 0 errores y un
  diff que solo contenga lo que se quiso cambiar.
