# UI y reglas de juego — 23 octubre 2026

Estado: ACTIVADO el 23-10-2026 a las 08:45 Europe/Berlin, con autorización expresa del usuario. Cliente completo publicado en `web/dist-release`; servidor reiniciado y online desde 06:45:53 UTC. Comprobación posterior: protocolo de estado responde, 4 jugadores conectados.

## Cambios

- Cursor de juego limpio y eliminación de tooltips persistentes al entrar en el mapa.
- Apertura de mochila basada en el objeto equipado, sin depender del indicador de contenedor de las apariencias; actualización al cambiar equipamiento.
- Experiencia de monstruos: multiplicador 0,35 → 0,175, sin bonus de nivel bajo. No se reduce la recompensa fija de misiones.
- Cierre y plegado de ventanas registradas; cierre de mensajes de mirar y ventanas de texto.
- Bloqueo de las 32 magias personalizadas mientras otra se canaliza; limpieza al morir y desconectar.
- Muerte en instancias: pérdida nativa de experiencia, cadáver y pérdida de objetos con las protecciones de bendiciones/amuleto; mantiene la reaparición en hoguera y evita cobrar dos veces durante el derribo. Fuera de instancias permanece la muerte nativa. Eliminada bendición automática de aventurero.
- Party: nivel, icono de clase, HP actual/máximo y marcadores de aliados en minimapa y mapa grande, en la planta visible.
- Dos barras de habilidades flotantes: arrastrar cabecera; botón # alterna 10, 5, 2 y 1 columnas.
- Seguimiento de misiones y minimapa movibles por su cabecera; posiciones guardadas.
- Botón del micromenú para bloquear movimiento, redimensionado y cambio de forma de la UI.
- Seguimiento de misión: ruta de hasta 32 casillas visibles calculada sobre el mapa conocido, recalculada al desplazarse. No mueve automáticamente al personaje; no calcula rutas entre plantas.
- PvP: el mundo ya estaba en modo PvP; nuevo botón permite alternar combate seguro y modo PvP del cliente. Se conservan zonas protegidas y protección de nivel.
- Ataques agresivos/AoE bloqueados contra invocaciones propias y de miembros de la party; se permite combatir invocaciones enemigas.
- Bolsas redimensionables con rejilla y scroll. Se interpretó «bolas» como «bolsas», pendiente aclaración si se refería a orbes.
- NPC: listado de todas las misiones disponibles/en progreso/para entregar; selección validada en servidor.

## Validación

- Sintaxis de 337 archivos Lua de módulos cliente y scripts personalizados del servidor.
- Pruebas existentes: avisos, línea de visión y sala de combate.
- Nuevas regresiones: `tests/lanzamiento_bloqueo_test.lua`, `tests/aliados_combate_test.lua`, `tests/muerte_dungeon_test.lua`.
- Chromium/WASM a 1366×768: arranque, HUD, cuatro formas de barra, HP numérico, selector de dos misiones, cierre, plegado, redimensionado, bloqueo y apertura de bolsas.
- Candidato final con manifiesto continuo y tamaño verificado, sin fixture ni arranque de pruebas. Binario WASM conservado; solo se reempaquetaron recursos Lua/OTUI.
- No se ha realizado una sesión real de combate multijugador con estos cambios. Los tests de interfaz usan datos simulados; falta confirmar en juego mochila equipada, navegación en escenario y duelo con invocaciones.

## Procedimiento de activación (completado)

Publicar juntos `otclient.js` y `otclient.data` del candidato, conservando copia del cliente anterior, y reiniciar exclusivamente `otmmo-server-1`. Verificar logs y conexión. El servidor carga scripts/configuración montados desde este árbol; el reinicio también carga otros cambios preexistentes del proyecto. Copia de fuentes anterior a esta revisión: `/root/otmmo-ui-review-backup/pre-cambios.tar`.

## Parche puntual de escalera publicado

La escala del foso del Domador, relativa (15,13,9), estaba sobre arena 8770 con `forceuse`; `Tile::getTopUseThing()` seleccionaba el suelo antes que la escala 1948. Se publicó exclusivamente el ajuste de selección en `uigamemap.lua` sobre el paquete público anterior, conservando el resto de recursos (sin publicar el candidato completo de UI). Chromium arranca y `tests/escalera_cliente_test.lua` pasa. Los jugadores deben recargar el cliente para recibirlo; no se reinició el servidor ni se cerró su instancia.

También corregidos el suelo de esa única casilla en la plantilla, su generador y la creación futura de la escala. Generador `--seco` validado. Copia anterior de mapa y cliente: `/root/otmmo-ui-review-backup/ladder/`. Falta confirmación del jugador en su instancia viva.

## Verificación después de activar

Confirmados en el contenedor: worldType=pvp, experiencia de monstruos=0.175, lowLevelBonusExp=0 y adventurersBlessingLevel=0, y presencia del guard de canalización. Fortaleza precargada: 2 huecos, 0 fallos. Arranque del cliente completo validado en Chromium. Copia del cliente anterior: /root/otmmo-ui-review-backup/activacion-20261023-084526.

Persisten errores anteriores ajenos a este cambio: Knight familiar referencia ice strike y taskboard reclama monster race id inexistente al matar monstruos propios. No impiden el arranque; no se afirma que el log esté libre de errores.

## Corrección de vitales publicada

Vida/maná conservaban anclas al contenedor antiguo de habilidades. Se independizaron con posición propia, arrastre por la insignia de nivel y bloqueo UI. Prueba Chromium de visibilidad y geometría pasada, captura inspeccionada; paquete publicado sin fixture ni reinicio del servidor. Backup: /root/otmmo-ui-review-backup/vitals-20261023.

## NPC, party, cuevas y persistencia — activado 09:09 Europe/Berlin

- Misiones integradas en la misma ventana del NPC, con retrato, botón Misiones, lista con iconos !/? y detalle con Volver. Eliminados los controles genéricos duplicados de cerrar/plegar en ese diálogo. Comercio/conversación recuperan su panel al cambiar. Los tablones mantienen su lista independiente.
- Consulta N|creatureId validada por NPC/proximidad en servidor. Aceptar y entregar renuevan todas las opciones, incluida lista vacía tras entregar la última.
- Party deduplicada por GUID en servidor y nombre en cliente; se filtran miembros que ya no pertenecen al grupo. Popup de invitación con Aceptar/Rechazar y validación del invitante al aceptar.
- Muerte de jugadores dentro de dungeon devuelve true al motor: muerte normal, cadáver, pérdida nativa y templo. Sustituye expresamente la anterior reaparición en hoguera; no aplica penalizaciones manuales duplicadas.
- Guardado inmediato de asignaciones de barras y posiciones de UI, además de guardado al desconectar.
- MapView compilado de nuevo: bajo tierra, último piso dibujado = piso de la cámara. No se altera el rango de pisos recibido por el protocolo.

Validación: tests Lua de muerte nativa, deduplicación de party y 12 misiones pendientes entregadas en secuencia; Chromium comprobó lista/detalle integrados, ausencia de botones duplicados, popup que llama partyJoin y persistencia de habilidades tras recargar la página. Capturas inspeccionadas. Paquete final sin fixture, arranque del cliente y servidor comprobados. Falta observación de combate/navegación reales por jugadores.

Backup previo del cliente completo: /root/otmmo-ui-review-backup/npc-party-20261023-090922.

### Hallazgo durante el reinicio: guardado de SWAG

A las 07:09:24 UTC el guardado de SWAG falló por el byte cp1252 del nombre Floración en player_spells.name (VARCHAR UTF-8). Esa transacción del personaje no se guardó; no se han inventado ni reconstruido sus datos de sesión. Se respaldó la tabla en otmmo_backup_player_spells_20261023 y se cambió la columna a VARBINARY(255), preservando los identificadores tal como los usa el motor. Migración: server/sql/20261023_spell_names_binary.sql. Probada inserción del literal cp1252 para player 40 y lectura HEX exacta, dentro de una transacción revertida; las tres filas previas se conservaron. No requiere otro reinicio. Persisten las advertencias previas de taskboard y Knight familiar, ajenas a estas correcciones.
