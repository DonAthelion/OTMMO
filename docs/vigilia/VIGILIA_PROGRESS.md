# Vigilia — progreso

## El Último Faro (21-oct-2026)

`tools/map-editor/scripts/construir_faro.mts` sobre el mapa decorado (marca `[FARO]`, respaldo `*-FARO-*`), y
`maps/staging/` regenerado con `combinar_mundo.py`. Torre de 4 alturas (z7-z4) en un islote de rocas al suroeste del
puerto, espigón desde el paseo marítimo, 3 escaleras reales, almacén, cuarto del farero, almacén de aceite y
linterna con balcón (coordenadas y luces en `VIGILIA_CITY_DESIGN.md`).

Comprobado: recorrido desde la plaza hasta la puerta, las 3 escaleras (subida, llegada y vuelta) y las 12 casillas
del balcón; `validar_otbm.py` 0 errores (Vigilia y combinado); `probar-en-canary.sh maps/staging/otmmo.otbm` OK —
316/316 casillas de muestra (incluidas 13 del faro en los 4 pisos), **8/8 cambios de piso** con destino transitable
según las reglas de Canary (2 de la taberna + 6 del faro), 52 casas con puerta. Capturas `vigilia-faro-*.png`
(el editor solo dibuja el piso elegido; el cliente dibuja los pisos de arriba desde fuera).

## Redecoración según la guía de mapping (21-oct-2026)

Guía: vault `OT-MMO/mapas/guia-mapping-tibia.md` («Aplicar a Vigilia»). Script
`tools/map-editor/scripts/decorar_vigilia.mts`, aplicado una vez sobre el mapa E5 (marca `[DECO]`, respaldo en
`tools/map-editor/data/respaldos/*-DECO-*`). Después se regeneró `maps/staging/` con `combinar_mundo.py`.
Medición reproducible: `python3 -I tools/map-editor/scripts/medir_deco.py maps/vigilia/vigilia.otbm`.

| Cifra (isla, piso 7) | Antes | Después | Objetivo de la guía |
|---|---|---|---|
| Decoración sobre hierba | 0,03 / casilla | **0,32** | 0,30-0,45 (0,20-0,30 intramuros) |
| Matas por 100 casillas de hierba | 0 | **17,0** | 15-20 |
| Árboles + arbustos por 100 | 2,0 | **11,1** | 9-15 fuera, menos dentro |
| Flores / piedras por 100 | 0 / 0 | 0,7 / 2,2 | 0,5-1 / 1-3 |
| Decoración sobre calle | 0,06 | 0,09 | 0,06-0,15 |
| Bordes de hierba encima del pavimento | 1,08 / casilla | **0** | 0 |
| Bancos | 71 piezas sueltas | **22 pares**, 0 sueltas | pares, ≈ 30 |
| Farolas 2109 | 19 (mediana 22 casillas) | **60** (mín. 7, mediana 11) | 6-10 |
| Prueba del vacío (200 pantallas 15×11) | 0 % | **86 %** | — |

Qué hizo cada paso (cifras exactas en `construccion.json` → `deco.cifras`):
1. **Bancos**: fuera los 71 `2370` sueltos; 22 pares (`2370+2371` respaldo N, `2372+2373` respaldo W) en templo (4),
   plaza (2), parque (3), plazas secundarias (3), malecón (3), paseo (2) y gradas del coliseo (5). Las sillas de la
   taberna ya miraban a su mesa (2360 al N de la mesa, 2358 al S).
2. **Casas**: techo a dos aguas (`wooden roof` up/horizontal/down o left/vertical/right) en 30 casas (2 de cada 3;
   las sedes conservan el plano); tercer muro `wooden wall` en el barrio suroeste (6 casas, con su puerta de casa
   repuesta); un objeto junto a cada puerta (barril de lluvia 8550, leña 2742 o cajas 8771, todos inamovibles);
   lámpara de muro 2908 en el muro norte de 49 casas.
3. **Plaza Central**: estatua 2027 desplazada del centro, 2 parches de hierba 3×3 con árbol + arbusto, 2 bancos
   mirando a la estatua, papelera 2526, cartel 2012, farolas en las entradas.
4. **Puerto y costa**: 7 bolardos, 6 amarras, 2 barcas; piedras y matas en la arena; 42 parches de tierra en el borde
   hierba/arena. (Las «rocks 1100-1111» de la guía son piezas de borde: sueltas parecen trozos de muro; no se usan.)
5. **Muralla**: hiedra cada 10-14 tramos con piedra y arbusto al pie por dentro.
6. **Vegetación**: 82 abedules pasados a especies estándar; 298 árboles añadidos en grupos alrededor de los árboles
   aislados de fuera; racimos de 2-3 arbustos 3681 / abetos pequeños 3682 (≈ 8,5 % de la hierba fuera, 3,5 % dentro).
7. **Farolas** hasta 60, en la hierba pegada al bordillo de calles y malecón, a ≥ 7 casillas entre sí.
8. **Matas** 6218 : 6217 : 21935 : 6215 = 7 : 6 : 5 : 1,5 al 15-18 % (27 % junto a calle, muro o casa); flores
   3654/3656; piedras 1856 (+1857 al W) / 1855 / 1858; piedrecitas en el borde de las calles.
9. **Pavimento sin borde de hierba**: quitados 1 865 bordes de hierba de las calles y losas (al final, tras todo el
   cálculo de bordes).

Reglas respetadas y comprobadas antes de escribir: solo objetos inamovibles; nada movible en casas; nada encima ni
al lado de las casillas reservadas (NPC, portales 201-205, estaciones, lockers, puertas, entradas, escalera, camino
de la tienda); **ninguna casilla que antes se alcanzaba desde la plaza queda encerrada** (14 objetos que encerraban
algo se quitaron solos); todas las puertas, entradas, estaciones, lockers, portales, tablones y Maren accesibles.
`validar_otbm.py` 0 errores; `probar-en-canary.sh maps/staging/otmmo.otbm` OK (312/312, 52 casas con puerta, 5
estaciones, 2/2 escaleras, PvP del coliseo). Capturas: `vigilia-deco-*.png`.

Pendiente de la lista de la guía: 8 (mercado: no se quitaron puestos porque sus zonas 101-130 las usa el script del
mercado), 11 (interiores: Canary descarta las camas de casa y todo lo movible; habría que elegir muebles
inamovibles) y los anexos/patios de casas (6c).

## Activación · mapa combinado candidato (21-oct-2026)

`maps/staging/` tiene el mundo listo para el servidor, con **los mismos nombres de archivo** que usa hoy
(`mapName = "otmmo/otmmo"` en `deploy/server/config.lua`; el `.otbm` referencia sus XML por nombre):
`otmmo.otbm`, `otmmo-house.xml`, `otmmo-zones.xml`, `otmmo-monster.xml`, `otmmo-npc.xml`.

Contenido (66 394 casillas, pisos 5-8):
- **Vigilia tal cual** (48 228 casillas): casas, zonas, pueblo 1 «Vigilia» con templo (1400,1377,7).
- **Del mundo actual** (`server/world/`, solo lectura): Tierras Grises 1049-1130 × 960-1040 (6 642), Campamento
  1040-1048 × 995-1005 (99, PZ), las 4 copias de la Cripta del piso 8 (2 816) y la sala de prueba
  1200-1214 × 1000-1010 (165). Casilla por casilla idénticas al origen salvo la reserva nueva del Campamento.
- **Quitado**: la isla de Refugio, el puente 1033-1039 × 999-1001 y el mar viejo. El Campamento queda rodeado de
  agua por el oeste.
- **Mar**: agua 622 en todo el piso 7 a menos de 14 casillas de cualquier casilla pisable (8 444 casillas nuevas),
  también entre las zonas: desde ningún borde transitable se ve vacío.
- **Spawns**: 9 conservados (Tierras Grises; la Cripta los crea por script), 3 del entorno de Refugio quitados.
- **Reservas nuevas** (zonas, casillas libres y pisables):

  | Zona | Para qué | Casilla |
  |---|---|---|
  | 201 | Portal a la Cripta | 1418,1470,7 (malecón) |
  | 202 | Portal de expediciones | 1413,1470,7 (malecón) |
  | 203 | Portal a la sala de prueba | **1411,1470,7** (malecón) |
  | 204 | Salida de reserva | **1420,1470,7** (malecón) |
  | 205 | Portal de vuelta a Vigilia | **1041,1000,7** (Campamento, lado oeste; el tablón sigue en 1047,997) |

Comprobado: `validar_otbm.py` 0 errores, 0 avisos; `probar-en-canary.sh maps/staging/otmmo.otbm` OK — 318/318
casillas de muestra (incluidas Vigilia, Tierras Grises, Campamento, las 4 Criptas, la sala, el mar del antiguo puente
y las 5 reservas), pueblo «Vigilia», 52 casas con puerta, 5 estaciones, 2/2 escaleras, PvP del coliseo.

Regenerar (si cambia Vigilia o el mundo viejo): `python3 -I tools/map-editor/scripts/combinar_mundo.py`
y volver a pasar `validar_otbm.py` y `probar-en-canary.sh`. El paso a `server/world/` lo hace el responsable del
servidor (no este script). Ojo: desde la activación, la fuente de verdad del mundo pasa a ser este combinado (o lo
que se edite a partir de él en el editor); `scripts/generar-mapa-vacio.py` ya no debe regenerar `server/world/`.

## E5 · terminar la ciudad (20-oct-2026)

Hecho (`tools/map-editor/scripts/completar_vigilia.mts`, aplicado una vez sobre el mapa E3; respaldo previo):
- [x] Coliseo: arena con **zona PvP real** (flag de casilla PVPZONE), gradas con bancos, barrera, 2 salas de
      preparación (PZ) con puerta a la arena, entrada de espectadores fuera de la arena.
- [x] Parque del Faro (paseos, fuente, bancos, farolas), 3 plazas secundarias, paseo marítimo por la costa sur.
- [x] Tienda general de Maren (edificio nuevo), tablones del mercado y del puerto, reservas de los 2 portales.
- [x] Estaciones inamovibles: carpintería 2319 → **2743**, alquimia 27665 → **8995** (actualizar `crafteo.lua`).
- [x] Posiciones de NPC documentadas (sin scripts): sacerdote, banquero, tabernero, Maren, tablones, portales.
- [x] `validar_otbm.py` 0 errores; `probar-en-canary.sh` OK: 308/308 casillas de muestra **incluidas sus banderas de
      zona** (PvP en la arena, PZ en las salas), 52 casas con puerta, 5 estaciones (ids nuevos), 2/2 escaleras.
- [x] Accesibilidad: objetivos nuevos + todas las puertas de casa y estaciones de E3 siguen accesibles.

Nota técnica: la hierba (y la hierba «lush») dibuja su borde encima de un camino de 1 casilla y lo «tapa» (se puede
pisar, pero no se ve): los caminos nuevos son de 2-3 de ancho. Y `light wooden floor` pone fuera de sus bordes piezas
«clip + unpass» que bloquean una puerta: la tienda usa `wooden floor`.

## E3-E4 · edificios y casas (20-oct-2026)

Hecho (`tools/map-editor/scripts/construir_vigilia.mts`, aplicado UNA vez sobre `maps/vigilia/vigilia.otbm`; respaldo
previo en `tools/map-editor/data/respaldos/`):
- [x] Templo del Último Faro con altar, columnas, velas, braseros, fuente y bancos; templo del pueblo transitable.
- [x] Depot (5 lockers reales con depot id 1) + Banco (mostrador).
- [x] Gran Mercado: 30 puestos con mostrador, lado vendedor/cliente y toldo en el piso 6; zonas conservadas.
- [x] Taberna del Faro de 2 plantas con escalera real (sube y baja, comprobado dentro de Canary) y techo.
- [x] Talleres: Herrería, Carpintería, Sastrería, Alquimia y Cocina con las estaciones de `crafteo.lua` y su actionId.
- [x] Puerto: almacén, grúa, farolas.
- [x] 44 casas + 8 sedes: paredes, puerta de casa real (house door id), ventanas, techo; cerradas y transitables.
- [x] Bahía con arena entre hierba y agua.
- [x] `validar_otbm.py`: 0 errores, 0 avisos. `probar-en-canary.sh`: OK — 52 casas, **52 con puerta reconocida**,
      5 estaciones con su actionId, 2/2 cambios de piso con destino transitable, templo transitable, 300+ casillas.
- [x] Accesibilidad (BFS del script): 1 137 objetivos (puertas, interiores, lockers, estaciones, puestos, planta alta) sin fallos.
- [x] Editor: abrir, editar (barril) y **crear una casilla nueva** (piso 6) → guardar → la casilla nueva persiste
      (arreglado un fallo de YATME que las perdía) → validar y Canary OK.

Hallazgos:
- **Camas en casas**: Canary 3.6.1 ignora las camas de casillas de casa al cargar el OTBM (viven en `tile_store`).
  Las casas se entregan sin camas; las 2 camas de la posada (no es casa) sí cargan.
- **Canary crea las casillas de forma perezosa**: puertas y camas se registran en la casa al materializar su casilla;
  la sonda las materializa antes de contar.
- **YATME perdía casillas nuevas al guardar** (solo escribía las del orden original de áreas). Parcheado en
  `yatme/src/lib/otbm.ts` (`OT-MMO:`); sin el parche, este paso habría perdido 2 505 casillas (pisos 5 y 6).

Siguiente:
- [ ] Al activar Vigilia: mover las `pos` de `crafteo.lua` a las de `VIGILIA_CITY_DESIGN.md`, revisar scripts con
      coordenadas de Refugio, cargar `vigilia-house.xml`.
- [ ] Decoración fina a mano en el editor (calles, plaza, interiores públicos).

## E2 · base (20-oct-2026)

Hecho:
- [x] Prerrequisitos del editor:
  - XML de criaturas con los 12 monstruos propios (`tools/map-editor/scripts/generar_criaturas.py`; se regenera en cada `arrancar.sh`).
  - Canary aislado `tools/map-editor/probar-en-canary.sh`.
- [x] Mapa nuevo `maps/vigilia/vigilia.otbm`, generado por `tools/map-editor/scripts/generar_vigilia.mts` con los pinceles de YATME:
  - Isla de 204×180 con costa orgánica, playa con bordes automáticos y mar alrededor.
  - Muralla de piedra cerrada con 4 puertas.
  - 4 calles principales curvas, calle de ronda, 4 callejones y 2 caminos de tierra.
  - Plaza Central.
- [x] Reservas marcadas como **zonas** del OTBM (`vigilia-zones.xml`): Templo del Último Faro, Depot+Banco, Gran Mercado (con 30 puestos, cada uno con su zona), Talleres, Taberna, Coliseo, Puerto (malecón y muelles) y Parque del Faro.
- [x] 44 casas + 8 sedes de gremio como **casas reales** del OTBM (`vigilia-house.xml`), mezcladas y con su entrada a la calle.
- [x] Zona protegida en plaza, templo, depot, mercado y taberna.
- [x] Pueblo 1 «Vigilia», templo en (1400,1377,7).
- [x] Validación:
  - `validar_otbm.py`: 0 errores, 0 avisos.
  - `probar-en-canary.sh`: Canary aislado carga el mapa, 301/301 casillas de muestra correctas y 52 casas cargadas.
- [x] Se abre y se edita en el editor; prueba de guardado descrita en «Pruebas».

No hecho (siguiente trabajo, **en el editor**):
- [ ] Paredes, techos, puertas de casa (`house door`) y camas en casas y sedes. Sin puerta, Canary no tiene por dónde dejar entrar al dueño.
- [ ] Edificios de las reservas: templo (con el faro), depot con armarios y banco, taberna, talleres con mesas de oficio, coliseo con gradas en altura, puerto con barco.
- [ ] Decoración: plaza (fuente, faroles), mercado (toldos, mostradores), calles (farolas, bancos).
- [ ] NPC y spawns fuera de la ciudad.
- [ ] Afinar la costa y la bahía a mano. Hoy la bahía es una media elipse y sus orillas pasan de hierba a agua sin arena.
- [ ] Pisos superiores e inferiores (alcantarillas, sótanos).
- [ ] Decidir el cambio de Refugio a Vigilia: es una decisión del usuario. Cuando llegue:
  - Copiar a `server/world/` (o montar `maps/vigilia/` y cambiar `mapName`).
  - Revisar los scripts que usan coordenadas de Refugio (cripta, expedición, sala de prueba, `createLuaItemsOnMap`).

## Pruebas

| Prueba | Resultado |
|---|---|
| `python3 -I tools/map-editor/scripts/validar_otbm.py maps/vigilia/vigilia.otbm` | 0 errores, 0 avisos; 745 casillas con 2 suelos (orilla sobre arena; ver compatibilidad) |
| `tools/map-editor/probar-en-canary.sh maps/vigilia/vigilia.otbm` | OK: `[PruebaMapa] casas=52`, `RESUMEN casillas_ok=301 fallos=0` |
| Editor: abrir Vigilia, vista general y zooms | capturas `vigilia-0*.png` |
| Editor: barril en la plaza → guardar → validar + Canary | ver el informe de la tanda |

## Notas técnicas

- En 15.x el pincel de arena pone en la orilla objetos «shallow water» que también son suelo (`ground_equivalent`). YATME deja la arena debajo; Canary se queda con el último suelo, así que en el juego queda igual que con RME.
- YATME no escribía `clientid` en las casas, y Canary registraba «[cast] Invalid argument» por cada una. Ya está parcheado (`OT-MMO:` en `src/lib/sidecars.ts`).
