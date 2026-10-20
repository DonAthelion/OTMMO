# Vigilia — progreso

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
