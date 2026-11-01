# Vigilia: armarios completos, rejillas y toldos — 1-nov-2026

Seguimiento de [[vigilia-mobiliario]]. El usuario seguía viendo medio mueble junto a Popo (posición guardada 1503,1434,7), rejilla sobre un «pozo» y toldos flotantes. La revisión anterior excluía interiores privados y no comprobaba todas las composiciones.

## Causas y cambios
- Había **85 armarios con solo la pieza 2427**. `amueblarCasa` escogía esa mitad como un objeto fijo individual. Se completaron 84 armarios, orientados según su muro; en un cuarto público estrecho se sustituyó el restante por una cajonera completa. El generador coloca ahora el armario entero y el kit excluye mitades de composiciones del relleno individual.
- Las 3 rejillas estaban sobre pavimento hundido: suelo brown pavement y bordes 7605–7616, más restos 4531–4538. Se limpió el parche y se conservó cada rejilla 435 y sus atributos sobre pavimento normal.
- Los 6 toldos solo tenían tramos de postes en z6. Se añadieron 12 apoyos hasta el suelo z7, alineados con la proyección del toldo.
- **195 casillas**; sin cambios en casas/propietarios, XML, NPC ni base de datos. Los objetos del jugador se conservan.

## Comprobaciones
- Catálogo de **42 composiciones nativas** (armarios, camas, sofás, bancos…): ninguna incompleta en el candidato, incluyendo casas.
- Validador de muebles: **0 errores**. Conectividad: **227 accesos conservados**.
- Pruebas de regresión: detecta medio armario, acepta pareja completa, conserva barras y detecta pasillos bloqueados.
- Kit: 14 plantillas × 14 estilos × 5 semillas, **0 errores**.
- Capturas cercanas revisadas: `/tmp/detalle-popo.png`, `/tmp/detalle-alcantarilla.png`, `/tmp/detalle-toldo.png`.
- Candidato: `tools/map-editor/data/detalles-vigilia/`. Canary aislado aprobado: 308/308, 0 fallos. Publicación del seguimiento iniciada 1-nov-2026 a las 19:28 CET; respaldo `tools/map-editor/data/respaldos/world-20261101-192857`.

Scripts: detalles_vigilia.mts, revisar_detalles_vigilia.mts, aplicar_plan_fuente.mts. Catálogo: kit/reglas-compuestos.json. Los preparadores liberan el mundo antes de cargar la fuente para evitar mantener dos mapas completos en memoria.

**PUBLICADO y en línea:** 1-nov-2026, 19:29 CET; confirmado `Valdren server online!`.
