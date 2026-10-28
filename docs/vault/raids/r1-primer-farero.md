# R1 · El Primer Farero (lo construido)

> 28-oct-2026. Construida y **APAGADA** (`Raid.ACTIVA = false` en `server/scripts/raid/raid.lua`). Sin probar con jugadores ni con bots, sin publicar.
> Diseño: [[plan-raids]] §1.1. Ramas `wip/agentes` (servidor y mapa) y `wip/agentes-cliente` (ventana de raid, `modules/game_raid`, opcode 127).

## Archivos
| Archivo | Qué es |
|---|---|
| `server/scripts/raid/raid.lua` | Lo común de toda raid: **el interruptor**, el progreso de la semana (raid ID), los emblemas del Umbral, el reinicio semanal (martes 06:00, configurable en `otmmo_raid_config`) y el opcode 127. |
| `server/scripts/raid/farero.lua` | La raid: portal, instancia, packs, los 4 jefes, botín, rabia y comandos de prueba (`!farero`, solo con `MODO_PRUEBAS` o `PRUEBA_JUEGO` y personajes «Qa …»). |
| `server/scripts/raid/farero_monstruos.lua` | Los tipos de monstruo. Se registran siempre, pero no cuestan nada si no se crean. |
| `server/scripts/raid/farero_plano.lua` | Puntos del mapa. **Generado**: no se edita a mano. |
| `server/world/instancias/raid_farero.otbm` | Plantilla de 64 × 64, pisos z8-z11, bajo el Último Faro de Vigilia. |
| `tools/map-editor/scripts/construir_raid_farero.mts` | Genera la plantilla y el plano, y hace sus comprobaciones: ruta transitable, arenas de 25 × 19, entrada a 6 o más del jefe, losas pisables. Necesita los appearances del cliente, que solo están en el servidor del proyecto. |

## El recorrido
| Piso | Sala | Jefe | Lo que pide |
|---|---|---|---|
| z8 | La Escalera de la Guardia (P1, P2) | **Los Guardianes de Brasa** (Custodio Diestro y Siniestro) | Un tanque para cada uno. Separarlos, porque la cadena quema a 6 casillas o menos. Que caigan casi a la vez: el superviviente se enfurece a los 15 s. Rabia a los 7 min. |
| z9 | La Rueda de los Siete Braseros (P3, P4) | **Los Siete Braseros** (sin cuerpo) | El Frío llega cada 18 s: hay que estar en la losa de un brasero encendido. Interrumpir a los acólitos que los apagan. Pisar la losa de oro para reavivar. Tres oleadas; la última trae al Celador de la Rueda. |
| z10 | El Coro de Ceniza (P5, P6) | **El Acólito de Ceniza** | Interrumpir el Cántico (5 s). Cambio de tanque a las 4 Marcas de Ceniza. Matar los tizones antes de que lleguen a él. Rabia a los 8 min. |
| z11 | La Cámara del Primer Sacrificio (P7) | **El Primer Farero**, en 3 fases | **F1** (100-70 %): Peso de la Luz con cambio de tanque a las 3, y torres de luz, una por subgrupo. **F2** (70-35 %): oscuridad y Vínculo entre dos jugadores, que corren cada uno a su lado. **F3** (< 35 %): mantener encendidos 3 de los 4 braseros de las esquinas. Rabia a los 10 min. |

**Al caer:**
- Abatido, con 3 resurrecciones por combate de jefe. Si caen todos, es wipe.
- Sin límite de intentos.
- El progreso es por semana (raid ID): los jefes muertos siguen muertos al volver.

**Botín:**
- 2 piezas por jefe, 3 el Farero, a dados.
- Equipo de índice 120 por clase. Bardo y Gunslinger reciben cuero y accesorios; sus armas de 120 necesitan arte propio.
- Emblemas del Umbral para todos: 1 por jefe, 2 el Farero.
- La apariencia del Primer Farero, con un 5 % personal.

## El interruptor
- Con `Raid.ACTIVA = false`, al arrancar no se toca nada:
  - ni tablas, ni portal, ni instancia, ni registro en el admin de dungeons;
  - el opcode 127 no contesta y `!raid` pasa como texto normal;
  - las piezas del Farero **no** se anuncian como fuente de equipo.
- **Para probarla:** en el Canary aislado se cambia la línea de `raid.lua` en SU copia de los scripts, nunca en el repositorio. Para encenderla en el servidor real hace falta que el usuario lo apruebe.

## Revisión del 28-oct (en la nube)
- **Action ids:** el portal y la salida usaban 45401 y 45402, que ya eran de las Mesetas: el portal de vuelta al malecón (`npcs/mesetas.lua`) y el pararrayos de la tormenta (`mesetas/tormenta.lua`, que también está en `otmmo.otbm`).
  - Los MoveEvent de la raid se registran siempre, incluso apagada. Canary rechaza el segundo registro del mismo aid («duplicate move event found»), así que al encenderla el portal de la raid no habría funcionado.
  - Peor aún, pisar un pararrayos habría llamado a la salida de la raid.
  - Ahora usan **45470 y 45471**, libres en todos los scripts y en los 15 mapas.
- **Fuentes de equipo:** con la raid apagada, `equipo.lua` escribía «Raid: El Primer Farero» como fuente de sus 19 piezas en `otmmo_equipo.fuente`, que leen el panel y la web. Ahora cada fuente puede llevar una condición `si`, que se mira al arrancar, con todo cargado.
- **Comprobado:**
  - los 179 puntos del plano caen en casillas con suelo del `.otbm`;
  - las 27 funciones de otros sistemas que usa la raid existen;
  - el opcode 127 del servidor cuadra con `game_raid` del cliente.
- **Arnés:** `scripts/probar-raid.py` carga los cuatro archivos sobre un motor de mentira, apagados y encendidos, y comprueba todo lo anterior y que sus action ids no los use nadie más.

## Pendiente (antes de encenderla)
1. `construir_raid_farero.mts` en el servidor del proyecto, para confirmar con sus comprobaciones que la plantilla sigue siendo la que genera.
2. Bots de 10 (`tools/map-editor/balance.sh`, ampliado) para medir los jefes. Las cifras de `CFG` en `farero.lua` son provisionales.
3. Prueba real con 10 personas: plan §8, P6.
4. Arte de las armas de índice 120 de Bardo y Gunslinger.
5. La aprobación del usuario para `Raid.ACTIVA = true`.
