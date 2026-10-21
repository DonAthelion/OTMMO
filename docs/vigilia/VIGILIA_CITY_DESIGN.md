# Vigilia 2 (21-oct-2026) — la ciudad actual

> La ciudad de abajo (base E2, óvalo amurallado en 1400,1398) **ya no existe**: la sustituyó Vigilia 2, construida por
> `tools/map-editor/scripts/rehacer_vigilia.mts` con las reglas medidas en el mapa real de Tibia (vault
> `OT-MMO/mapas/reglas-ciudades-cuevas.md`). Lo de abajo queda como historia.

- **Ciudad de puerto** al este de la isla (caja x 1450-1612, y 1316-1478), alrededor de una bahía con el **Último Faro** en
  el cabo (1606,1467; 4 alturas, PZ). Un río baja de los montes del norte y desemboca en la bahía.
- **Templo del Último Faro** (1503-1521 × 1388-1404, pueblo 1 en **1512,1397,7**) al norte de la **Plaza del Faro**
  (fuente, bancos, puestos y el tablón del mercado en 1504,1417). Depot y banco junto a la plaza (12 lockers).
- **Puerto**: malecón 1548-1596 × 1430-1436, dos muelles, taberna de Brann (2 plantas), tienda de Maren, almacén y los
  portales (expediciones 1552,1432 · Cripta 1556,1432 · sala de prueba 1560,1432).
- **Talleres** (1466-1484 × 1344-1362): las 5 estaciones de crafteo. **Ciudad Alta**: meseta un piso arriba (z6) con 3 sedes
  de gremio, la plazuela del centinela y La Atalaya; se sube por rampas (sur 1572-1574,1404 y oeste 1550,1376-1378).
- **Cloaca** (z8) bajo el centro: 3 rejillas (usar para bajar, escalera de mano para subir) y ratas para los niveles 1-3.
- 55 casas (casas de 1 y 2 plantas, bloques de pisos y 3 sedes) a lo largo de las calles; pavimento oscuro único.
- **Campo** donde estaba la ciudad vieja: Camino del Molino por la **Aldea del Molino** (posada de Aldo, puesto de Mirta,
  molino de agua, trigales) hasta la **Torre del Linde** y el Bosque del Tuerto. Templo → linde: 231 pasos (~2 min).
- Las 4 copias de la Fortaleza de los Bandidos se movieron 220 casillas al este (ORIGEN 1810,1180).

---

# Vigilia — diseño de la ciudad (base E2)

Mapa **nuevo y separado** en `maps/vigilia/`. No reemplaza a Refugio: el servidor sigue usando
`server/world/otmmo.otbm` hasta que el usuario decida el cambio.

| Archivo | Qué es |
|---|---|
| `maps/vigilia/vigilia.otbm` | El mapa (OTBM v2, ~447 KB, 45 675 casillas, piso 7). **Se edita en el editor web.** |
| `vigilia-house.xml` | 44 casas + 8 sedes de gremio, cerradas con puerta de casa (ver `VIGILIA_HOUSING.md`) |
| `vigilia-zones.xml` | Zonas de reserva (ids 1-9) y los 30 puestos del mercado (ids 101-130) |
| `vigilia-monster.xml`, `vigilia-npc.xml` | Vacíos |
| `reservas.json` | Coordenadas exactas de todo lo de abajo (lo escribe el generador; es la referencia para scripts) |
| `construccion.json` | Lo que añadió E3: edificios, puertas, lockers, estaciones, escalera, casas (lo escribe `construir_vigilia.mts`) |

La base la produjo `tools/map-editor/scripts/generar_vigilia.mts` con los pinceles de YATME (bordes automáticos,
muralla con paredes alineadas, árboles). **Es solo el punto de partida**: desde ahora la fuente de verdad es el
`.otbm` editado en el editor. El generador se niega a sobrescribirlo salvo con `--forzar`.

## Ubicación

- Isla de ~204 × 180 casillas centrada en **(1400, 1398, 7)**; caja con mar: x 1288-1512, y 1298-1500.
- No choca con nada existente: Refugio 968-1032, Tierras Grises 1033-1130 × 960-1040, Cripta 1100+ × 900+ z8,
  sala de prueba 1200-1214 × 1000-1010. El hueco mínimo es de 74 casillas en x (1214 → 1288).
- Pueblo: **id 1 «Vigilia»**, templo en **(1400, 1377, 7)** (dentro del Templo del Último Faro). Se eligió id 1 para
  que, si algún día se cambia de mapa, los personajes con `town_id = 1` sigan siendo válidos.

## Estructura

```
            mar / playa
          Parque del Faro (fuera de la muralla, al norte)
     ┌──────── puerta N (1398-1400,1342) ────────┐
     │   anillo exterior: casas, gremios, parque │
     │   ┌──── calle de ronda (elipse 40×35) ───┐ │
 W ──┤   │ Templo · Plaza · Depot · Mercado ·    │ ├── E ── Coliseo
puerta│   │ Taberna (barrio central)             │ │ puerta
(1335,│   └──────────────────────────────────────┘ │ (1464-1465,1397-1399)
1394-95)  Talleres (oeste)                         │
     └──────── puerta S (1399-1400,1454) ────────┘
                 Calle del Muelle → Puerto (bahía al sur)
```

- **Costa**: elipse 102×90 con ondulación (tres senos) → costa orgánica; playa de arena en el borde (bordes
  arena/mar automáticos).
- **Muralla**: `stone wall`, elipse 64×56 ondulada, 477 tramos, cerrada salvo 4 puertas donde la cruzan las calles
  principales (el generador comprueba con un recorrido BFS que desde la plaza solo se sale por las puertas).
- **Calles** (adoquín `cobblestone`, ancho 3; callejones ancho 2): trazadas con curvas Catmull-Rom, no en cuadrícula.

| Calle | Recorrido (puntos de control) |
|---|---|
| Calle del Faro (N) | plaza (1394,1392) → rodea el templo por el oeste → puerta N → parque (1400,1330) |
| Calle de la Arena (E) | plaza (1407,1398) → puerta E (1464,1398) → camino de tierra al Coliseo |
| Calle del Muelle (S) | plaza (1400,1405) → puerta S (1400,1454) → malecón (1400,1466) |
| Calle de Poniente (W) | plaza (1393,1396) → puerta W (1335,1394) → camino de tierra a la costa oeste (1306,1400) |
| Calle de ronda | elipse 40×35 ondulada alrededor del barrio central |
| Callejones NE, SE, SW, NW | de la ronda hacia la muralla, sin salida |

## Reservas (coordenadas absolutas, piso 7; rectángulos inclusivos)

| Zona (id) | Reserva | x0-x1 | y0-y1 | Suelo base | PZ |
|---|---|---|---|---|---|
| 9 | **Plaza Central** | círculo r = 8 en (1400,1398) + atrio 1397-1403 × 1385-1390 | | gray stone tiles | sí |
| 1 | **Templo del Último Faro** | 1393-1407 | 1370-1384 | white marble floor | sí |
| 2 | **Depot + Banco** | 1413-1425 | 1378-1388 | black marble floor | sí |
| 3 | **Gran Mercado** (30 puestos) | 1372-1390 | 1405-1420 | dark cobblestone | sí |
| 101-130 | Puestos del mercado 2×2 (6 col × 5 filas, pasillos de 1) | 1373+3·col … | 1406+3·fila … | light tiled stone floor | sí |
| 4 | **Talleres** | 1342-1358 | 1402-1418 | small tiled gray stone | no |
| 5 | **Taberna** | 1413-1424 | 1410-1419 | light wooden floor | sí |
| 6 | **Coliseo** (graderío elipse 12,5×13,5, arena de 0,62) | 1469-1493 | 1385-1411 | dark stone floor + arena | no |
| 7 | **Puerto** (malecón 1378-1422 × 1467-1473, muelles x 1390-1391 y 1408-1409 hasta y 1488, espigón y 1487-1488) | 1376-1424 | 1465-1494 | gray stone tiles + wooden floor | no |
| 8 | **Parque del Faro** (fuera de la muralla, árboles) | 1382-1418 | 1318-1336 | grass (lush) | no |

Puesto *n* (1-30): columna `c = (n-1) % 6`, fila `f = (n-1) // 6`, esquina `(1373 + 3c, 1406 + 3f)`, 2×2.

## Casas y sedes de gremio

52 lotes **mezclados** por toda la ciudad intramuros: sedes y casas compiten por los mismos huecos barajados (semilla
fija), así que no hay «barrio de gremios». Cada lote está a 1-2 casillas de una calle y su casilla de entrada
(`entryx/entryy` en `vigilia-house.xml`) está pavimentada y unida a la calle. Suelo: casas `wooden floor`, sedes
`dark wooden floor`. Alquiler provisional: tamaño × 10 (casas) o × 20 (sedes). Desde E4 tienen paredes, puerta y techo: ver `VIGILIA_HOUSING.md` (la tabla de abajo es la de los lotes de la
base; la de `VIGILIA_HOUSING.md` tiene la puerta real).

| Id | Tipo | x0-x1 | y0-y1 | Entrada |
|---|---|---|---|---|
| 101 | Sede de gremio 01 | 1445-1454 | 1404-1412 | 1446,1403 |
| 102 | Sede de gremio 02 | 1373-1382 | 1378-1386 | 1374,1387 |
| 103 | Sede de gremio 03 | 1356-1365 | 1422-1430 | 1366,1430 |
| 104 | Sede de gremio 04 | 1439-1448 | 1371-1379 | 1438,1379 |
| 105 | Sede de gremio 05 | 1407-1416 | 1436-1444 | 1408,1435 |
| 106 | Sede de gremio 06 | 1439-1448 | 1414-1422 | 1438,1414 |
| 107 | Sede de gremio 07 | 1351-1360 | 1376-1384 | 1361,1382 |
| 108 | Sede de gremio 08 | 1420-1429 | 1358-1366 | 1420,1367 |
| 1 | Casa 01 | 1445-1449 | 1389-1394 | 1444,1391 |
| 2 | Casa 02 | 1452-1458 | 1390-1394 | 1455,1395 |
| 3 | Casa 03 | 1405-1409 | 1357-1362 | 1407,1363 |
| 4 | Casa 04 | 1426-1432 | 1410-1414 | 1433,1414 |
| 5 | Casa 05 | 1425-1429 | 1427-1432 | 1430,1427 |
| 6 | Casa 06 | 1397-1403 | 1356-1361 | 1400,1362 |
| 7 | Casa 07 | 1433-1437 | 1389-1394 | 1438,1391 |
| 8 | Casa 08 | 1366-1370 | 1400-1404 | 1365,1403 |
| 9 | Casa 09 | 1387-1392 | 1436-1441 | 1389,1435 |
| 10 | Casa 10 | 1395-1400 | 1422-1427 | 1401,1424 |
| 11 | Casa 11 | 1421-1426 | 1402-1407 | 1422,1401 |
| 12 | Casa 12 | 1407-1412 | 1422-1427 | 1406,1424 |
| 13 | Casa 13 | 1367-1372 | 1358-1362 | 1367,1363 |
| 14 | Casa 14 | 1347-1352 | 1396-1400 | 1348,1395 |
| 15 | Casa 15 | 1374-1379 | 1359-1364 | 1378,1365 |
| 16 | Casa 16 | 1374-1380 | 1433-1438 | 1379,1432 |
| 17 | Casa 17 | 1377-1381 | 1371-1375 | 1382,1373 |
| 18 | Casa 18 | 1385-1389 | 1351-1355 | 1390,1355 |
| 19 | Casa 19 | 1413-1418 | 1402-1406 | 1415,1401 |
| 20 | Casa 20 | 1373-1378 | 1396-1401 | 1378,1395 |
| 21 | Casa 21 | 1413-1418 | 1360-1364 | 1415,1365 |
| 22 | Casa 22 | 1390-1394 | 1444-1449 | 1395,1445 |
| 23 | Casa 23 | 1438-1444 | 1428-1432 | 1437,1431 |
| 24 | Casa 24 | 1359-1363 | 1365-1369 | 1364,1365 |
| 25 | Casa 25 | 1382-1386 | 1398-1403 | 1385,1397 |
| 26 | Casa 26 | 1401-1405 | 1443-1447 | 1400,1445 |
| 27 | Casa 27 | 1393-1398 | 1412-1417 | 1399,1413 |
| 28 | Casa 28 | 1365-1369 | 1391-1396 | 1367,1390 |
| 29 | Casa 29 | 1411-1416 | 1392-1396 | 1413,1397 |
| 30 | Casa 30 | 1428-1432 | 1380-1384 | 1433,1381 |
| 31 | Casa 31 | 1368-1372 | 1434-1438 | 1367,1435 |
| 32 | Casa 32 | 1407-1411 | 1415-1420 | 1406,1417 |
| 33 | Casa 33 | 1413-1417 | 1371-1375 | 1415,1370 |
| 34 | Casa 34 | 1401-1405 | 1347-1351 | 1400,1347 |
| 35 | Casa 35 | 1343-1347 | 1383-1388 | 1347,1389 |
| 36 | Casa 36 | 1354-1359 | 1395-1399 | 1360,1397 |
| 37 | Casa 37 | 1438-1443 | 1365-1369 | 1437,1365 |
| 38 | Casa 38 | 1432-1436 | 1358-1362 | 1435,1363 |
| 39 | Casa 39 | 1386-1390 | 1424-1429 | 1388,1430 |
| 40 | Casa 40 | 1425-1430 | 1390-1394 | 1427,1395 |
| 41 | Casa 41 | 1456-1460 | 1402-1407 | 1458,1401 |
| 42 | Casa 42 | 1442-1447 | 1381-1386 | 1441,1386 |
| 43 | Casa 43 | 1431-1435 | 1403-1408 | 1434,1402 |
| 44 | Casa 44 | 1427-1433 | 1434-1439 | 1434,1434 |

Las 52 casas las carga Canary (comprobado: `Game.getHouses()` = 52 en el Canary aislado).

## Plano (1 carácter = 2×2 casillas; generado con `--plano`)

Leyenda: `~` mar · `:` playa · `.` hierba · `#` muralla · `=` calle · `_` camino de tierra · `P` plaza/atrio ·
`T` templo · `D` depot+banco · `M`/`m` mercado/puesto · `W` talleres · `B` taberna · `C`/`a` coliseo/arena ·
`H`/`h` malecón/muelles · `p` parque · `c` casa · `G` sede de gremio.

Ver `docs/vigilia/plano-vigilia.txt`.

## Edificios construidos (E3, `construir_vigilia.mts` sobre el mapa existente)

| Edificio | Qué tiene | Accesos |
|---|---|---|
| **Templo del Último Faro** (1393-1407 × 1370-1384) | `marble wall`; altar de piedra (1399-1401,1372), braseros encendidos a los lados, cuenco de fuego «el último faro» (1400,1374), velas en el muro norte, 6 columnas (x 1395/1405, y 1375/1378/1381), 8 bancos (y 1379 y 1381), fuente 2×2 (1405-1406,1371-1372). **Templo del pueblo (1400,1377,7) libre y transitable** | Entrada abierta de 3 (1399-1401,1384) al atrio |
| **Depot + Banco** (1413-1425 × 1378-1388) | `stone wall` con tabique en x 1419. Depot: 5 **lockers reales** (3497, tipo `depot` en items.xml) en (1414-1418,1379) con **depot id 1** (= pueblo Vigilia). Banco: mostrador (1420-1424,1382), sitio del cajero (1422,1380) | Puertas (1416,1388) y (1422,1388) |
| **Gran Mercado** | 30 puestos con mostrador y toldo; ver `VIGILIA_MARKET.md` | Abierto |
| **Taberna del Faro** (1413-1424 × 1410-1419) | Planta baja: barra (1421,1412-1416), 2 mesas con 4 sillas cada una, cajas. **Escalera real**: «wooden stairs» 1958 (floorchange north) en (1414,1417,7) → sube a (1414,1416,6); en (1414,1417,6) el suelo «stairs» 413 (floorchange down) → baja a (1414,1418,7). Planta alta: dos salas (tabique x 1419 con puerta), 2 camas de posada. Techo plano en el piso 5 | Puerta (1417,1410) |
| **Talleres** (1342-1358 × 1402-1418) | `stone wall`, pasillo y = 1410 y 5 salas con puerta, cada una con **la estación que usa `server/scripts/crafteo/crafteo.lua`** y su actionId (tabla abajo) | Puerta exterior (1358,1410) |
| **Puerto** | Almacén `framework wall` (1379-1386 × 1464-1470) con cajas, puerta (1383,1470) al malecón; grúa (1395,1473); farolas en el malecón; muelles de la base | — |
| **Bahía** | 36 casillas de hierba pasadas a arena alrededor de la bahía; bordes arena/agua automáticos | — |

Estaciones de crafteo (cuando Vigilia sea el mapa activo hay que cambiar las `pos` de `crafteo.lua` por estas):

| Estación | Item | actionId | Posición |
|---|---|---|---|
| Herrería | 3458 (yunque) | 46101 | 1344,1405,7 |
| Carpintería | **2743** (block of wood; antes 2319) | 46103 | 1349,1405,7 |
| Sastrería | 24414 (mesa de costura) | 46104 | 1355,1405,7 |
| Alquimia | **8995** (alchemical apparatus; antes 27665) | 46102 | 1346,1415,7 |
| Cocina | 2535 (horno) | 46105 | 1354,1415,7 |

**E5**: 2319 y 27665 eran **movibles** (sin flag `unmove` en appearances.dat): un jugador podía empujarlas. Se
cambiaron por equivalentes inamovibles del mismo oficio: **2743 «block of wood»** (carpintería, con leña 2742 al lado)
y **8995 «alchemical apparatus»** (alquimia); mismo actionId. **Al activar Vigilia, en `crafteo.lua` poner
`carpinteria.estacion.item = 2743` y `alquimia.estacion.item = 8995`** (el arranque recrea la estación si no encuentra
ese id en su posición: con el id viejo pondría un duplicado).

## E5: coliseo, parque, plazas, paseo y tienda (`completar_vigilia.mts`)

| Qué | Dónde | Detalle |
|---|---|---|
| **Coliseo** | reserva 1469-1493 × 1385-1411, centro 1481,1398 | Muro exterior `stone wall` con **entrada de espectadores** al oeste (1469-1470 × 1397-1399, frente al camino del Coliseo). Gradas (`dark stone floor`) en anillo con 32 bancos y 3 braseros. Barrera baja (`low stone-wooden wall`) alrededor de la arena: los espectadores no entran. **Arena**: 105 casillas (y 1395-1401) con el flag **PVPZONE** (zona 11). **2 salas de preparación** (norte y sur, 38 casillas cada una, **PZ**, zonas 12 y 13): se entra desde las gradas por (1481,1389) / (1481,1407) y se pasa a la arena por las puertas (1481,1394) / (1481,1402). |
| **Parque del Faro** | 1382-1418 × 1318-1336 (zona 8) | Paseos de 3 en cruz (y 1326-1328, x 1399-1401) unidos a la calle del Faro, plazoleta con fuente 2×2 en (1400,1327), 12 bancos, 4 farolas, los árboles de la base |
| **Plazas secundarias** | (1363,1373) estatua · (1435,1372) fuente · (1435,1424) estatua | Disco de losas r = 3, 4 bancos, farola, vereda a la calle; zonas 20-22 |
| **Paseo marítimo** | costa sur, de (1330,1458) a (1470,1448), 415 casillas (zona 14) | Losas grises entre la hierba y la playa, farolas y bancos cada 9 casillas; pasa junto al puerto |
| **Tienda de Maren** | 1411-1418 × 1353-1358 (zona 10) | `framework wall`, puerta (1412,1358) con camino a la calle, mostrador y estantes; techo |
| **Tablones** | mercado (1381,1404) · puerto (1406,1468) | Letrero 2012 con texto («Tablon del mercado de jugadores», «Tablon de contratos y expediciones») |

Zonas PvP en Canary 3.6.1 (comprobado en el código y en el Canary aislado): el OTBM marca cada casilla con
`OTBM_ATTR_TILE_FLAGS`; `iomap.cpp` aplica **una sola**: PZ (1) > sin PvP (4) > PvP (16) → `TILESTATE_PVPZONE`.
La arena no lleva PZ; el resto de la ciudad conserva sus PZ (plaza, templo, depot, mercado, taberna, salas de
preparación) y las calles quedan como antes (sin bandera).

## El Último Faro (`construir_faro.mts`)

Torre de 4 alturas en un islote de rocas al suroeste del puerto, unida al paseo marítimo por un espigón de losas
(x 1375-1376, y 1477-1480). No es casa (sin house tiles); zona protegida y zona 15 «Ultimo Faro» en todos sus pisos,
la base y el espigón.

| Qué | Coordenadas |
|---|---|
| Centro de la torre | 1376,1486 (planta octogonal 7×7 sin esquinas: x 1373-1379, y 1483-1489) |
| Puerta (cerrada normal, pública) | 1376,1483,7 (lado norte, frente al espigón) |
| Base de rocas | anillo de `rocky ground` hasta 5 casillas del centro, con 2 rocas 2×2 (1783-1786) y piedras; oleaje = borde automático del mar |
| z7 | entrada y almacén (barriles de lluvia 8550, cajas 8771/116), lámpara 2908 |
| Escalera 1 | sube en 1377,1487,7 (1958) → 1377,1486,6; baja en 1377,1487,6 (413) → 1377,1488,7 |
| z6 | cuarto del farero: cama 2487+2488 (1378,1485-1486), mesa y silla, lámpara, 3 ventanas |
| Escalera 2 | sube en 1375,1487,6 → 1375,1486,5; baja en 1375,1487,5 → 1375,1488,6 |
| z5 | almacén de aceite (4 barriles 8550, caja), lámpara, 3 ventanas |
| Escalera 3 | sube en 1374,1486,5 → 1374,1485,4; baja en 1374,1486,4 → 1374,1487,5 |
| z4 | linterna y balcón: barandilla baja (`low stone-wooden wall`) en el borde; en el centro hoguera **31150** «blazing bonfire» (luz 9, color 206), 4 braseros **2110** «coal basin» (luz 8, color 207) en cruz y 4 cuencos **31283** «fire bowl» (luz 12, color 199) en las diagonales |

Luz (de `appearances.dat`, flag `light`: brillo/color): 31283 es el objeto inamovible con más brillo que no es de
quest raro (12); no es campo de fuego (sin `type` ni daño en items.xml) y se puede pisar. 31150 y 2110 bloquean el
paso. Recorrido comprobado desde la plaza hasta las 12 casillas del balcón y junto a la linterna.

## NPC y objetos de script (posiciones para cuando se active Vigilia)

Casillas libres y transitables; los scripts los crean. También en `maps/vigilia/construccion.json` → `npc`.

| Quién / qué | Posición | Nota |
|---|---|---|
| Sacerdote | 1400,1371,7 | detrás del altar del templo |
| Banquero | 1422,1380,7 | detrás del mostrador del banco |
| Tabernero | 1422,1414,7 | detrás de la barra |
| Tendera Maren | 1414,1354,7 | detrás del mostrador de su tienda (se llega por el extremo libre) |
| Tablón del mercado de jugadores | 1381,1404,7 | ya puesto (letrero 2012); al norte del mercado |
| Tablón de contratos / expediciones | 1406,1468,7 | ya puesto (letrero 2012); en el malecón |
| Portal a la Cripta | 1418,1470,7 | casilla reservada en el malecón (zona 201) |
| Portal de expediciones | 1413,1470,7 | casilla reservada en el malecón (zona 202) |
| Portal a la sala de prueba | 1411,1470,7 | zona 203 (solo en el mapa combinado `maps/staging/`) |
| Salida de reserva | 1420,1470,7 | zona 204 (solo en el combinado) |
| Portal de vuelta a Vigilia (Campamento) | 1041,1000,7 | zona 205 (solo en el combinado) |

## Pendiente (edición en el editor, no por script)

Scripts de NPC/portales/tablones (posiciones arriba), decoración fina de calles, interiores de casas (los pone cada
dueño), spawns fuera de la ciudad. Ver `VIGILIA_PROGRESS.md`.
