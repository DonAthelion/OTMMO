# Vigilia: mobiliario y simetría (1-nov-2026)

Causa comprobada: el corrector confundía el centro de una barra con un pasillo bloqueado. Ahora exige muros laterales, no muebles. Prueba de regresión aprobada.

Cambios: 15 piezas recuperadas en banco, taberna, tienda de Maren, mercado, altar y servicios de la Aldea; una silla de la taberna recuperada; cuatro bancos completos y simétricos en la plaza; 48 flores/macetas trasladadas del pavimento al verde; 64 farolas dispuestas en pares en calles y plazas del plano. Se mantienen separados los muebles que son composiciones distintas.

273 casillas modificadas. Casas y muebles privados conservados; sin cambios de suelo, NPC, puertas, estaciones ni buzones. Los cuatro XML de producción son idénticos.

Verificado: validador de muebles 0 errores; 227 accesos conservados entre antes y después; capturas acotadas revisadas. Canary aislado aprobado: 308/308 comprobaciones, 0 fallos. Publicación iniciada el 1-nov a las 19:03 CET; respaldo `tools/map-editor/data/respaldos/world-20261101-190356`.

Candidato e informes: `tools/map-editor/data/mobiliario-vigilia/` (informe.json, validacion-muebles.json, accesos.json). Scripts: mobiliario_vigilia.mts, revisar_mobiliario_vigilia.mts, validar_muebles.test.mts. El generador aplica el mismo pulido y deja de colocar flores sobre calles.

Capturas: `/tmp/vigilia-final-plaza.png`, `/tmp/vigilia-final-taberna.png`, `/tmp/vigilia-final-mercado.png`.

**PUBLICADO:** 1-nov-2026, 19:04 CET. Confirmado `Valdren server online!`.
