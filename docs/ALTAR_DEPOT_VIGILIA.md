# Vigilia: altar, bases del depot y mercado sin toldos — 1-nov-2026

Pedido: el altar parecía incompleto; las cajas del depot de la planta de calle estaban en el suelo; quitar los toldos de los puestos de tienda.

- El altar se estaba representando con la barra `stone altar` (objetos llamados counter). Se sustituye por el altar decorativo nativo completo, 3517 + 3524 + 3518, sobre la tarima existente. El generador usa la misma composición y el validador exige sus tres piezas.
- El corrector de apilados había eliminado las bases 2326/2327 bajo cuatro taquillas 3499 de z7. Se restauran. El par base+taquilla queda permitido; el resto de apilados sigue revisándose. Las 16 taquillas de z7/z8 conservan posición y depotId=1: sin cambios de inventario.
- Se retiran los seis toldos de tiendas, 120 casillas de techo z6 y 12 postes z7. Se conservan las seis barras de mostrador y sus mercancías. El generador ya no crea toldos ni sus apoyos.
- Total: 139 casillas con cambios de objetos; se eliminan los tiles aéreos vacíos al serializar.

Verificación: 0 errores de muebles; accesos comprobados conservados; pruebas de altar/remates, bases de taquillas en ambos órdenes de apilado, retirada de toldos e idempotencia aprobadas. Capturas `/tmp/fix-altar.png`, `/tmp/fix-depot.png`, `/tmp/fix-tiendas.png`. Candidato `tools/map-editor/data/altar-depot-vigilia/`. Canary aprobado: 309/309 comprobaciones y 12 nodos exteriores válidos. Publicación iniciada 1-nov-2026 a las 23:32 CET; respaldo `tools/map-editor/data/respaldos/world-20261101-233223`.

Scripts: templo_depot_mercado.mts, revisar_altar_depot_vigilia.mts, templo_depot_mercado.test.mts. Reglas añadidas a tools/map-editor/AGENTS.md.

**PUBLICADO y en línea:** 1-nov-2026, 23:32 CET; `Valdren server online!` confirmado.
