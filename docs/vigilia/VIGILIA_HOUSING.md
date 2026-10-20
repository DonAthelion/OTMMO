# Vigilia — casas y sedes de gremio (E4)

Las 52 viviendas de `maps/vigilia/vigilia-house.xml` (44 casas, ids 1-44, y 8 sedes de gremio, ids 101-108) están
**cerradas, con puerta de casa real y transitables**. Las construyó `tools/map-editor/scripts/construir_vigilia.mts`
sobre los lotes de la base; el detalle de cada una está en `maps/vigilia/construccion.json`.

## Cómo es cada casa

- **Paredes** en el borde del lote: `brick wall` o `framework wall` (casas, alternando por id) y `stone wall` (sedes).
  Las paredes **no** son casilla de casa; el interior y la casilla de la puerta sí.
- **Puerta de casa**: una puerta normal *cerrada* de Canary (la `closedDoor` de `data/libs/tables/doors.lua`, no la
  `lockedDoor` que el pincel de YATME elige a veces) con **house door id = 1** (atributo OTBM 14) sobre una casilla
  de casa. Canary la registra como puerta de la casa (comprobado: `getDoorCount() > 0` en las 52).
- La **entrada** (`entryx/entryy`) es la casilla de calle justo fuera de la puerta. En la sede 103 la entrada de la
  base caía frente a una esquina: la puerta se corrió una casilla y la entrada con ella (pavimentada).
- **Ventanas**: una en el centro de cada pared de 6+ casillas que no tenga la puerta (ventana del mismo muro).
- **Techo**: `flat roof` en el piso 6 sobre todo el lote (el cliente lo oculta al entrar).
- **Sin camas ni muebles**: Canary 3.6.1 *ignora* las camas de las casillas de casa al leer el OTBM (`iomap.cpp`:
  camas y papeleras de casas se saltan; viven en la base de datos, `tile_store`) y descarta cualquier objeto movible
  en una casa. `validar_otbm.py` da error si aparece un objeto movible en una casa.
- Tamaño = casillas interiores + puerta; alquiler provisional = tamaño × 10 (casas) o × 20 (sedes).

Accesibilidad comprobada por el script (BFS desde la plaza por casillas transitables según `appearances.dat`, con
las puertas como paso): todas las puertas y todas las casillas libres del interior son alcanzables.

## Listado

| Id | Nombre | Tipo | Muro | Exterior (x0-x1 × y0-y1) | Interior | Puerta (house door id 1) | Entrada | Tamaño | Alquiler |
|---|---|---|---|---|---|---|---|---|---|
| 101 | Sede de gremio 01 | sede de gremio | stone wall | 1445-1454 × 1404-1412 | 8×7 | 1446,1404 | 1446,1403 | 57 | 1140 |
| 102 | Sede de gremio 02 | sede de gremio | stone wall | 1373-1382 × 1378-1386 | 8×7 | 1374,1386 | 1374,1387 | 57 | 1140 |
| 103 | Sede de gremio 03 | sede de gremio | stone wall | 1356-1365 × 1422-1430 | 8×7 | 1365,1429 | 1366,1429 | 57 | 1140 |
| 104 | Sede de gremio 04 | sede de gremio | stone wall | 1439-1448 × 1371-1379 | 8×7 | 1439,1378 | 1438,1378 | 57 | 1140 |
| 105 | Sede de gremio 05 | sede de gremio | stone wall | 1407-1416 × 1436-1444 | 8×7 | 1408,1436 | 1408,1435 | 57 | 1140 |
| 106 | Sede de gremio 06 | sede de gremio | stone wall | 1439-1448 × 1414-1422 | 8×7 | 1439,1415 | 1438,1415 | 57 | 1140 |
| 107 | Sede de gremio 07 | sede de gremio | stone wall | 1351-1360 × 1376-1384 | 8×7 | 1360,1382 | 1361,1382 | 57 | 1140 |
| 108 | Sede de gremio 08 | sede de gremio | stone wall | 1420-1429 × 1358-1366 | 8×7 | 1421,1366 | 1421,1367 | 57 | 1140 |
| 1 | Casa 01 | casa | framework wall | 1445-1449 × 1389-1394 | 3×4 | 1445,1391 | 1444,1391 | 13 | 130 |
| 2 | Casa 02 | casa | brick wall | 1452-1458 × 1390-1394 | 5×3 | 1455,1394 | 1455,1395 | 16 | 160 |
| 3 | Casa 03 | casa | brick wall | 1405-1409 × 1357-1362 | 3×4 | 1407,1362 | 1407,1363 | 13 | 130 |
| 4 | Casa 04 | casa | framework wall | 1426-1432 × 1410-1414 | 5×3 | 1432,1413 | 1433,1413 | 16 | 160 |
| 5 | Casa 05 | casa | brick wall | 1425-1429 × 1427-1432 | 3×4 | 1429,1428 | 1430,1428 | 13 | 130 |
| 6 | Casa 06 | casa | brick wall | 1397-1403 × 1356-1361 | 5×4 | 1400,1361 | 1400,1362 | 21 | 210 |
| 7 | Casa 07 | casa | framework wall | 1433-1437 × 1389-1394 | 3×4 | 1437,1391 | 1438,1391 | 13 | 130 |
| 8 | Casa 08 | casa | brick wall | 1366-1370 × 1400-1404 | 3×3 | 1366,1403 | 1365,1403 | 10 | 100 |
| 9 | Casa 09 | casa | brick wall | 1387-1392 × 1436-1441 | 4×4 | 1389,1436 | 1389,1435 | 17 | 170 |
| 10 | Casa 10 | casa | framework wall | 1395-1400 × 1422-1427 | 4×4 | 1400,1424 | 1401,1424 | 17 | 170 |
| 11 | Casa 11 | casa | brick wall | 1421-1426 × 1402-1407 | 4×4 | 1422,1402 | 1422,1401 | 17 | 170 |
| 12 | Casa 12 | casa | brick wall | 1407-1412 × 1422-1427 | 4×4 | 1407,1424 | 1406,1424 | 17 | 170 |
| 13 | Casa 13 | casa | framework wall | 1367-1372 × 1358-1362 | 4×3 | 1368,1362 | 1368,1363 | 13 | 130 |
| 14 | Casa 14 | casa | brick wall | 1347-1352 × 1396-1400 | 4×3 | 1348,1396 | 1348,1395 | 13 | 130 |
| 15 | Casa 15 | casa | brick wall | 1374-1379 × 1359-1364 | 4×4 | 1378,1364 | 1378,1365 | 17 | 170 |
| 16 | Casa 16 | casa | framework wall | 1374-1380 × 1433-1438 | 5×4 | 1379,1433 | 1379,1432 | 21 | 210 |
| 17 | Casa 17 | casa | brick wall | 1377-1381 × 1371-1375 | 3×3 | 1381,1373 | 1382,1373 | 10 | 100 |
| 18 | Casa 18 | casa | brick wall | 1385-1389 × 1351-1355 | 3×3 | 1389,1354 | 1390,1354 | 10 | 100 |
| 19 | Casa 19 | casa | framework wall | 1413-1418 × 1402-1406 | 4×3 | 1415,1402 | 1415,1401 | 13 | 130 |
| 20 | Casa 20 | casa | brick wall | 1373-1378 × 1396-1401 | 4×4 | 1377,1396 | 1377,1395 | 17 | 170 |
| 21 | Casa 21 | casa | brick wall | 1413-1418 × 1360-1364 | 4×3 | 1415,1364 | 1415,1365 | 13 | 130 |
| 22 | Casa 22 | casa | framework wall | 1390-1394 × 1444-1449 | 3×4 | 1394,1445 | 1395,1445 | 13 | 130 |
| 23 | Casa 23 | casa | brick wall | 1438-1444 × 1428-1432 | 5×3 | 1438,1431 | 1437,1431 | 16 | 160 |
| 24 | Casa 24 | casa | brick wall | 1359-1363 × 1365-1369 | 3×3 | 1363,1366 | 1364,1366 | 10 | 100 |
| 25 | Casa 25 | casa | framework wall | 1382-1386 × 1398-1403 | 3×4 | 1385,1398 | 1385,1397 | 13 | 130 |
| 26 | Casa 26 | casa | brick wall | 1401-1405 × 1443-1447 | 3×3 | 1401,1445 | 1400,1445 | 10 | 100 |
| 27 | Casa 27 | casa | brick wall | 1393-1398 × 1412-1417 | 4×4 | 1398,1413 | 1399,1413 | 17 | 170 |
| 28 | Casa 28 | casa | framework wall | 1365-1369 × 1391-1396 | 3×4 | 1367,1391 | 1367,1390 | 13 | 130 |
| 29 | Casa 29 | casa | brick wall | 1411-1416 × 1392-1396 | 4×3 | 1413,1396 | 1413,1397 | 13 | 130 |
| 30 | Casa 30 | casa | brick wall | 1428-1432 × 1380-1384 | 3×3 | 1432,1381 | 1433,1381 | 10 | 100 |
| 31 | Casa 31 | casa | framework wall | 1368-1372 × 1434-1438 | 3×3 | 1368,1435 | 1367,1435 | 10 | 100 |
| 32 | Casa 32 | casa | brick wall | 1407-1411 × 1415-1420 | 3×4 | 1407,1417 | 1406,1417 | 13 | 130 |
| 33 | Casa 33 | casa | brick wall | 1413-1417 × 1371-1375 | 3×3 | 1415,1371 | 1415,1370 | 10 | 100 |
| 34 | Casa 34 | casa | framework wall | 1401-1405 × 1347-1351 | 3×3 | 1401,1348 | 1400,1348 | 10 | 100 |
| 35 | Casa 35 | casa | brick wall | 1343-1347 × 1383-1388 | 3×4 | 1346,1388 | 1346,1389 | 13 | 130 |
| 36 | Casa 36 | casa | brick wall | 1354-1359 × 1395-1399 | 4×3 | 1359,1397 | 1360,1397 | 13 | 130 |
| 37 | Casa 37 | casa | framework wall | 1438-1443 × 1365-1369 | 4×3 | 1438,1366 | 1437,1366 | 13 | 130 |
| 38 | Casa 38 | casa | brick wall | 1432-1436 × 1358-1362 | 3×3 | 1435,1362 | 1435,1363 | 10 | 100 |
| 39 | Casa 39 | casa | brick wall | 1386-1390 × 1424-1429 | 3×4 | 1388,1429 | 1388,1430 | 13 | 130 |
| 40 | Casa 40 | casa | framework wall | 1425-1430 × 1390-1394 | 4×3 | 1427,1394 | 1427,1395 | 13 | 130 |
| 41 | Casa 41 | casa | brick wall | 1456-1460 × 1402-1407 | 3×4 | 1458,1402 | 1458,1401 | 13 | 130 |
| 42 | Casa 42 | casa | brick wall | 1442-1447 × 1381-1386 | 4×4 | 1442,1385 | 1441,1385 | 17 | 170 |
| 43 | Casa 43 | casa | framework wall | 1431-1435 × 1403-1408 | 3×4 | 1434,1403 | 1434,1402 | 13 | 130 |
| 44 | Casa 44 | casa | brick wall | 1427-1433 × 1434-1439 | 5×4 | 1433,1435 | 1434,1435 | 21 | 210 |
