# Vigilia — progreso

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
