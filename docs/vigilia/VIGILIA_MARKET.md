# Vigilia — Gran Mercado (E3)

Reserva `mercado` (zona 3): x 1372-1390 × y 1405-1420, suelo `dark cobblestone`, zona protegida. **30 puestos** de 2×2
en 6 columnas × 5 filas con pasillos de 1 casilla; cada puesto conserva su zona propia (`Mercado puesto NN`, ids
101-130) para que los scripts de mercado (`server/scripts/mercado/`) puedan reconocer quién vende dónde.

Cada puesto:
- **Mostrador** (`wooden counter`, pincel de mesa: las dos piezas se alinean) en la fila norte del puesto.
- **Vendedor** en la fila sur del puesto (detrás del mostrador); se llega desde el pasillo sur.
- **Cliente** en el pasillo norte, frente al mostrador.
- **Toldo** en el piso 6 sobre las 4 casillas, alternando 4 telas (rayas rojo/blanco, azul/amarillo, verde, azul).
- Farolas (`street lamp` 2109) en las cuatro esquinas del mercado.

Comprobado por `construir_vigilia.mts`: el lado del vendedor y el del cliente de los 30 puestos son alcanzables
desde la plaza. Captura: `vigilia-e3-mercado.png` y `vigilia-e3-mercado-toldos.png` (piso 6).

## Puestos

| Puesto | Zona | Mostrador (2 casillas) | Vendedor | Cliente | Toldo (piso 6) |
|---|---|---|---|---|---|
| 01 | 101 | 1373,1406 y 1374,1406 | 1373,1407 y 1374,1407 | 1373,1405 y 1374,1405 | striped marquee red white (horizontal) |
| 02 | 102 | 1376,1406 y 1377,1406 | 1376,1407 y 1377,1407 | 1376,1405 y 1377,1405 | striped marquee blue yellow (horizontal) |
| 03 | 103 | 1379,1406 y 1380,1406 | 1379,1407 y 1380,1407 | 1379,1405 y 1380,1405 | marquee green (horizontal) |
| 04 | 104 | 1382,1406 y 1383,1406 | 1382,1407 y 1383,1407 | 1382,1405 y 1383,1405 | marquee blue (horizontal) |
| 05 | 105 | 1385,1406 y 1386,1406 | 1385,1407 y 1386,1407 | 1385,1405 y 1386,1405 | striped marquee red white (horizontal) |
| 06 | 106 | 1388,1406 y 1389,1406 | 1388,1407 y 1389,1407 | 1388,1405 y 1389,1405 | striped marquee blue yellow (horizontal) |
| 07 | 107 | 1373,1409 y 1374,1409 | 1373,1410 y 1374,1410 | 1373,1408 y 1374,1408 | striped marquee blue yellow (horizontal) |
| 08 | 108 | 1376,1409 y 1377,1409 | 1376,1410 y 1377,1410 | 1376,1408 y 1377,1408 | marquee green (horizontal) |
| 09 | 109 | 1379,1409 y 1380,1409 | 1379,1410 y 1380,1410 | 1379,1408 y 1380,1408 | marquee blue (horizontal) |
| 10 | 110 | 1382,1409 y 1383,1409 | 1382,1410 y 1383,1410 | 1382,1408 y 1383,1408 | striped marquee red white (horizontal) |
| 11 | 111 | 1385,1409 y 1386,1409 | 1385,1410 y 1386,1410 | 1385,1408 y 1386,1408 | striped marquee blue yellow (horizontal) |
| 12 | 112 | 1388,1409 y 1389,1409 | 1388,1410 y 1389,1410 | 1388,1408 y 1389,1408 | marquee green (horizontal) |
| 13 | 113 | 1373,1412 y 1374,1412 | 1373,1413 y 1374,1413 | 1373,1411 y 1374,1411 | marquee green (horizontal) |
| 14 | 114 | 1376,1412 y 1377,1412 | 1376,1413 y 1377,1413 | 1376,1411 y 1377,1411 | marquee blue (horizontal) |
| 15 | 115 | 1379,1412 y 1380,1412 | 1379,1413 y 1380,1413 | 1379,1411 y 1380,1411 | striped marquee red white (horizontal) |
| 16 | 116 | 1382,1412 y 1383,1412 | 1382,1413 y 1383,1413 | 1382,1411 y 1383,1411 | striped marquee blue yellow (horizontal) |
| 17 | 117 | 1385,1412 y 1386,1412 | 1385,1413 y 1386,1413 | 1385,1411 y 1386,1411 | marquee green (horizontal) |
| 18 | 118 | 1388,1412 y 1389,1412 | 1388,1413 y 1389,1413 | 1388,1411 y 1389,1411 | marquee blue (horizontal) |
| 19 | 119 | 1373,1415 y 1374,1415 | 1373,1416 y 1374,1416 | 1373,1414 y 1374,1414 | marquee blue (horizontal) |
| 20 | 120 | 1376,1415 y 1377,1415 | 1376,1416 y 1377,1416 | 1376,1414 y 1377,1414 | striped marquee red white (horizontal) |
| 21 | 121 | 1379,1415 y 1380,1415 | 1379,1416 y 1380,1416 | 1379,1414 y 1380,1414 | striped marquee blue yellow (horizontal) |
| 22 | 122 | 1382,1415 y 1383,1415 | 1382,1416 y 1383,1416 | 1382,1414 y 1383,1414 | marquee green (horizontal) |
| 23 | 123 | 1385,1415 y 1386,1415 | 1385,1416 y 1386,1416 | 1385,1414 y 1386,1414 | marquee blue (horizontal) |
| 24 | 124 | 1388,1415 y 1389,1415 | 1388,1416 y 1389,1416 | 1388,1414 y 1389,1414 | striped marquee red white (horizontal) |
| 25 | 125 | 1373,1418 y 1374,1418 | 1373,1419 y 1374,1419 | 1373,1417 y 1374,1417 | striped marquee red white (horizontal) |
| 26 | 126 | 1376,1418 y 1377,1418 | 1376,1419 y 1377,1419 | 1376,1417 y 1377,1417 | striped marquee blue yellow (horizontal) |
| 27 | 127 | 1379,1418 y 1380,1418 | 1379,1419 y 1380,1419 | 1379,1417 y 1380,1417 | marquee green (horizontal) |
| 28 | 128 | 1382,1418 y 1383,1418 | 1382,1419 y 1383,1419 | 1382,1417 y 1383,1417 | marquee blue (horizontal) |
| 29 | 129 | 1385,1418 y 1386,1418 | 1385,1419 y 1386,1419 | 1385,1417 y 1386,1417 | striped marquee red white (horizontal) |
| 30 | 130 | 1388,1418 y 1389,1418 | 1388,1419 y 1389,1419 | 1388,1417 y 1389,1417 | striped marquee blue yellow (horizontal) |
