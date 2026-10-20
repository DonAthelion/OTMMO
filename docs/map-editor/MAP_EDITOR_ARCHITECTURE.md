# Editor de mapas web — arquitectura, auditoría y decisión

Fases cubiertas: **E0** (auditoría) y **E1** (editor mínimo funcional). Fecha: 20-oct-2026.

## 1. Auditoría (E0): cómo están organizados mapas y recursos

| Qué | Dónde | Notas |
|---|---|---|
| Mapa del mundo | `server/world/otmmo.otbm` (+ `otmmo-monster.xml`, `-npc.xml`, `-house.xml`, `-zones.xml`) | Generado por `scripts/generar-mapa-vacio.py`. Montado en el contenedor como `data-canary/world/otmmo/`. 12 952 casillas en los pisos 7 y 8, 1 pueblo (Refugio, templo 1000,1000,7). Sin casas, NPC ni zonas todavía. |
| Formato del mapa | OTBM **versión 2**, ancho/alto 2048, items 3.62 | El mismo de `canary.otbm`. Lo lee `server/canary/src/io/iomap.cpp` + `src/map/mapcache.cpp`. |
| Definición de objetos (servidor) | `server/canary/data/items/appearances.dat` + `items.xml` | **Mismo** `appearances.dat` (sha256 `aa44a154…`) que el cliente. En 15.x **id del servidor = id del cliente**: no hay `items.otb`. |
| Assets del cliente 15.25 | `client/otclient/data/things/1525/` (132 MB, ignorado por git) | `catalog-content.json` (4 927 hojas de sprites), `appearances-*.dat` (protobuf), `sprites-*.bmp.lzma` (hojas 384×384 con cabecera CIP + LZMA1 + BMP), `staticdata`, `map`, minimapas. **Propiedad de CipSoft.** |
| Mapa de referencia | `server/canary/data-canary/world/canary.otbm` (19 MB, 1,94 M casillas, 16 pisos, casas, teletransportes) | Usado solo como banco de pruebas de lectura/escritura (copiado a `tools/map-editor/data/pruebas/`). |
| Monstruos propios | `server/scripts/monstruos/*.lua` | No están en ningún XML de criaturas: el editor los muestra como «desconocidos» (ver §5). |

## 2. Candidatos evaluados

| | **YATME** (knobik/yatme) | **ot-otbm** (V0RT4C/ot-otbm) | **RME** (opentibiabr/remeres-map-editor) |
|---|---|---|---|
| Licencia | **MIT** | MIT | EULA freeware (`LICENSE.rtf`; GitHub: NOASSERTION) |
| Tipo | Editor web completo (React 19 + PixiJS 8 + TS + Vite) + backend Express para cargar/guardar | Solo biblioteca lectura/escritura OTBM | Editor de escritorio C++/wxWidgets |
| Versión / actividad | 0.2.4 (13-mar-2026, commit `6d2816b`), 12 ★, desarrollo intenso mar-2026, 1 autor | 0.2.0, sin cambios desde ago-2022 | v4.0 (jun-2026), activo |
| Assets 15.x | **Sí, objetivo explícito**: `appearances.dat` protobuf + hojas `.bmp.lzma` del catálogo (las convierte a PNG una vez) | No (no sabe nada de sprites; para objetos «stackable/splash» necesita `.otb`) | Sí (protobuf), pero escritorio |
| OTBM | Lee v0–v5; escribe v4/v5 desde la UI y **conserva la versión leída** (v2 en nuestro caso); ida y vuelta exacta (conserva el orden de áreas y objetos en línea) | Hasta v3 | Completo (es la referencia) |
| Casas / zonas / spawns / waypoints / pueblos | **Sí** (paletas de casas, zonas, criaturas, waypoints; edita los XML laterales) | Casas y pueblos en el árbol; nada de XML | Sí |
| Pinceles RME (bordes automáticos, paredes, alfombras, doodads) | **Sí**, con los XML de materiales de RME (`data/materials`) | No | Sí |
| Docker | Imagen y `docker-compose` propios | — | Dockerfile de compilación |
| Pruebas | 61 archivos / 1 022 pruebas vitest (pasan aquí) | Ninguna | — |

## 3. Decisión

**Adaptar YATME** (primera opción del orden de preferencia). Motivos, todos comprobados aquí y no solo leídos:

1. Es exactamente el producto buscado: editor web para Tibia 15.00+, con sprites reales de `catalog-content.json`.
2. Abre `otmmo.otbm` y lo renderiza con sprites reales sin cambios en su código de lectura/render.
3. Ida y vuelta sin pérdidas: `otmmo.otbm` (12 952 casillas) y `canary.otbm` (1 940 292 casillas, 2 522 273 objetos, con casas y atributos) → **0 casillas distintas** según un validador independiente que imita a Canary (ver `MAP_FORMAT_COMPATIBILITY.md`).
4. Editar y guardar desde el navegador cambia **solo** las casillas tocadas.
5. MIT: se puede copiar y modificar dentro del repo conservando su `LICENSE`.

Descartados: **ot-otbm** (abandonado, sin sprites, necesita `.otb` que en 15.x no existe); **RME** (escritorio, licencia poco clara; queda como referencia de formato y de pinceles); **parser propio / desde cero**: no se justifica, YATME ya cubre E1 y buena parte de lo siguiente.

Riesgos de la decisión: proyecto de un solo autor y joven (bus factor 1). Mitigación: copia fijada (`0.2.4`) dentro del repo, cambios propios mínimos y marcados con `OT-MMO:`; el validador de formato es nuestro e independiente de YATME.

## 4. Arquitectura de lo construido (E1)

```
tools/map-editor/
├── preparar.sh          copia el mapa a data/maps, convierte sprites, compila el frontend
├── arrancar.sh          servidor Express en 127.0.0.1:5180 (nunca 0.0.0.0)
├── .gitignore           data/, node_modules, dist, *.otbm, *.dat, *.bmp.lzma
├── scripts/
│   ├── validar_otbm.py  validador independiente que imita IOMap de Canary + diff semántico
│   ├── roundtrip.mts    leer→escribir→releer con el parser de YATME, sin navegador
│   ├── lib.cjs, flujo.cjs, recarga.cjs   prueba E2E con puppeteer (editar→guardar→recargar)
│   ├── vigilia_capturas.cjs   capturas de Vigilia + edición de prueba
│   ├── generar_criaturas.py   monsters.xml del editor con los monstruos propios
│   ├── generar_vigilia.mts    base del mapa de Vigilia con los pinceles de YATME (sin navegador)
│   ├── construir_vigilia.mts  E3-E4: edificios, casas y bahía SOBRE el mapa existente (con BFS de accesibilidad)
│   ├── completar_vigilia.mts  E5: coliseo PvP, parque, plazas, paseo, tienda, NPC (igual, sobre el mapa E3)
│   ├── decorar_vigilia.mts    redecoración según la guía de mapping (sobre el mapa E5)
│   ├── construir_faro.mts     el Último Faro (torre z7-z4) sobre el mapa decorado
│   ├── medir_deco.py          cifras de decoración y «prueba del vacío»
│   ├── combinar_mundo.py      mapa combinado para el servidor (maps/staging/)
│   ├── capturas_vigilia.cjs, vigilia_edicion.cjs   capturas y edición de prueba (puppeteer)
├── probar-en-canary.sh  Canary aislado (otmmo-mapas) que carga un OTBM y lo comprueba con una sonda Lua
├── sonda/prueba_mapa.lua   sonda: compara casillas de muestra, pueblos y número de casas dentro de Canary
├── yatme/               copia de knobik/yatme 0.2.4 (MIT) con parches OT-MMO
└── data/                (ignorado) maps/ = copia de trabajo, original/ = copia intacta,
                         sprites-png/ = hojas convertidas (163 MB), pruebas/
```

Flujo de datos:

```
navegador (React + PixiJS)
  GET /sprites-png/catalog-content.json, appearances-*.dat, sprites-*.png   ← data/sprites-png (assets 15.25 convertidos)
  GET /data/items.xml                                                        ← server/canary/data/items/items.xml (solo lectura)
  GET /data/materials/...                                                    ← yatme/data (pinceles RME)
  GET /api/map, /api/map/sidecars/:xml                                       ← data/maps/otmmo.otbm + XML
  POST /api/map, /api/map/sidecars/:xml  (Ctrl+S)                            → data/maps/ (escritura atómica .tmp + rename)
```

Parches a YATME (todos marcados `OT-MMO:`):

| Archivo | Cambio | Por qué |
|---|---|---|
| `server/config.ts`, `server/index.ts` | `HOST` (por defecto `127.0.0.1`) en `app.listen`; `ITEMS_XML` para servir el `items.xml` del servidor | El original escuchaba en todas las interfaces; los assets son propietarios. Nuestro `items.xml` tiene objetos que el de YATME no (22333, 25140, 45394-45398…). |
| `src/components/MapPropertiesModal.tsx` | Deshabilita las versiones OTBM 3 y 5 | Escriben `OTBM_ATTR_ATTRIBUTE_MAP` (128), que Canary 3.6.1 no lee: un objeto con actionId/uniqueId/texto rompería la carga. |
| `server/config.ts`, `server/index.ts` (2) | `CREATURES_XML`: sirve `/data/creatures/monsters.xml` generado con los monstruos propios | Antes salían «desconocidos» y sin aspecto. |
| `src/lib/otbm.ts` (serializador) | Escribe también las casillas que no estaban en el mapa leído | **Fallo de YATME**: con `_areaSequence` solo escribía las casillas del orden original; todo lo pintado donde no había casilla (otro piso, nuevas zonas) se perdía en silencio al guardar. Comprobado en el navegador: casilla nueva en el piso 6 → guardar → persiste. |
| `src/lib/sidecars.ts` | Escribe siempre `clientid` en las casas | Canary 3.6.1 hace `pugi::cast` sin comprobar y registra «[cast] Invalid argument» por casa. |
| `tsconfig.test.json` | incluye `src/types` | Sin eso `npm run build` falla (`stats.js` sin tipos) en este entorno. |
| (borrados) `.claude/`, `.mcp.json`; `CLAUDE.md` → `UPSTREAM_CLAUDE.md` | | Configuración de agente del autor original (incluía `npx chrome-devtools-mcp@latest`). |

## 5. Qué funciona (probado) y qué falta

Probado en Chrome headless (capturas en el informe): abrir el mapa, render con sprites reales, zoom (rueda, 1,00×→1,75×), panorámica (botón central), cambio de piso (PageDown, Cripta en z=8), Ir a posición (Ctrl+G), seleccionar casilla, cambiar suelo (mármol 410 → madera 408 en 998,998,7), colocar objeto (barril 2523 en 1002,998,7), guardar (Ctrl+S → `200 {"ok":true}`), recargar y ver el cambio; validador: exactamente 2 casillas distintas.

Limitaciones conocidas:
- **Monstruos propios**: resuelto en E2. `scripts/generar_criaturas.py` lee nombre y outfit de `server/scripts/monstruos/*.lua`, `cripta/monstruos.lua` y `combate/sala_prueba.lua` (12 monstruos), los antepone a la lista de YATME y `arrancar.sh` lo regenera en cada arranque. Al guardar se conservan los spawns (mismos 12 spawns y 25 criaturas; cambia el orden dentro de cada spawn).
- Al guardar, la primera descripción del mapa pasa a «Saved with YATME» e items 3.62 → 4.4 (Canary solo exige ≥3). Inofensivo.
- Cadenas con acentos: YATME lee y escribe UTF-8; el generador Python escribía latin-1. Hoy solo afecta a la descripción (que se reemplaza). Si un pueblo o casa lleva acentos, decidir una sola codificación (ver compatibilidad).
- Sin autenticación ni multiusuario: es una herramienta local. Dos pestañas guardando a la vez → gana la última.
- El inspector de casilla de YATME no apareció con un clic simple en la prueba automática; la verificación de contenido se hizo con el validador y las capturas.
