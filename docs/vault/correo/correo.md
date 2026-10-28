# Correo de la Liga del Puerto

> 28-oct-2026. Construido, sin probar en el servidor real y sin publicar (ramas `wip/agentes` y `wip/agentes-cliente`).
> Servidor: `server/scripts/correo/correo.lua` (opcode 150). Cliente: `client/otclient/modules/game_correo/`.
> Lo usarán las [[OT-MMO/intercambio/tiendas-mercader|tiendas de mercader]] (el oro y lo no vendido llegan por carta).

## Decisiones del usuario
| Tema | Decisión |
|---|---|
| Dónde | En los **buzones de la Liga del Puerto**, uno junto a cada agente de viaje. |
| Mensajes | Solo texto: llegan **al instante**. |
| Objetos y oro | Llegan a los **30 minutos**. Entre personajes de la **misma cuenta**, al instante. |
| Adjuntos | Hasta **6 objetos** y oro por carta. |
| Pago contra entrega | **No hay.** |

## Cómo funciona
- Al usar un buzón se abre la ventana (estilo VALDREN): a la izquierda, la bandeja y lo que tienes «En camino»; a la derecha, la carta abierta o el borrador.
- **Escribir:** destinatario (se comprueba mientras escribes y avisa si es de tu cuenta), asunto (40), texto (600), oro y hasta 6 objetos arrastrados desde la mochila.
- **Franqueo:** 5 de oro la carta de texto, 15 la que lleva objetos u oro. Se cobra primero del banco y luego de la mochila.
- **Recoger:** todo de una vez, un objeto suelto (clic en él) o solo el oro, que va al banco. Lo que no cabe (sitio o peso) se queda en la carta.
- **Devolver:** la carta vuelve entera al remitente, marcada como «Devuelta». Una devuelta no puede volver otra vez.
- **Borrar:** solo cuando ya no le queda nada.
- **Caducidad:** a los 30 días de llegar. Si tiene adjuntos, vuelve al remitente; si no, se borra. Una devuelta con adjuntos no caduca: nada se pierde.
- **Aviso:** al entrar al juego y cuando llega una carta, sale el cartel «Carta nueva» y un sobre con el número de cartas sin leer junto al minimapa.

## Qué no viaja
Monedas como objeto (el oro va en su casilla), la Piedra de Hogar, bolsas y mochilas, objetos con dueño, de la tienda, con unique id, los que se están gastando y lo que llevas puesto (solo se manda lo que está en la mochila).

## Límites contra abusos
| Límite | Valor |
|---|---|
| Entre dos envíos | 5 s |
| Cartas por hora y personaje | 30 |
| Cartas en la bandeja del destinatario | 60 (llena = no recibe) |
| Oro por carta | 10 000 000 |
| Distancia al buzón | 2 casillas (la ventana se cierra al alejarse) |

## Seguridad de los objetos
Un objeto no puede existir dos veces ni desaparecer, aunque el servidor caiga a mitad de una operación.

- Canary guarda mochila, banco y storages del jugador en **una sola transacción**. Cada operación de correo lleva un número por jugador (storage 48150). Que ese número esté guardado en `player_storage` significa que lo que hizo la operación en la mochila también lo está.
- **Enviar:** la carta se crea pendiente, salen los objetos y el oro, se guarda el jugador y, solo si el número ya está en la tabla, la carta pasa a visible.
- **Recoger:** se dan los objetos y la carta apunta lo recogido como pendiente. El `UPDATE` solo vale si la carta sigue como se leyó, y se comprueba releyéndola. Después se guarda el jugador.
- **Si algo falla:** la ronda de cada minuto (y el arranque) mira el número guardado. Si alcanza la operación, la completa. Si el jugador sigue conectado, vuelve a marcar el número y a guardarlo. Si no está conectado, la deshace: la carta pendiente se borra y lo recogido vuelve a la carta.
- **Ojo con Canary:** `player:save()` con el jugador conectado devuelve siempre `true`, aunque el guardado falle (`SaveManager::schedulePlayer`). Además, un guardado fallido da el storage por escrito. Por eso se comprueba la tabla y se vuelve a marcar el número antes de cada reintento y al salir.
- **Pruebas:** `scripts/probar-correo.py` ejecuta el script con Lua real y SQLite. Simula caídas antes y después del guardado, guardados fallidos, recogidas dobles, mochila llena, devoluciones y caducidad, y comprueba que el total de objetos y de oro no cambia.

## Buzones en el mapa
- Son el buzón de Tibia (3501). Al arrancar se renombran como «buzón de la Liga del Puerto».
- **Vigilia:** el de la Plaza del Faro (1528, 1414, 7) ya está en el mapa.
- **Resto de paradas:** el script pone un buzón al arrancar junto al agente de la Liga, en una casilla libre pegada a una pared que no corta ningún paso. Las posiciones salen en el log (`[Correo] buzón de ... en ...`).
- **Pendiente:** confirmar esas posiciones en el servidor del proyecto y, cuando estén bien, ponerlas en el mapa y quitarlas de `Correo.BUZONES`.
- El cliente dibuja encima de cada buzón el arte de la Liga como efecto adjunto (id 1550, `images/buzon-mapa.png`), sin tocar las apariencias.

## Pendiente
- Probarlo en el servidor del proyecto: dos cuentas, envío con objetos de calidad, caída a mitad (matar el proceso) y revisar el log.
- Confirmar las posiciones de los buzones (ver arriba).
- Los buzones aceptan paquetes de Tibia tirados encima (`type="mailbox"`). Hoy no hay paquetes ni etiquetas en el juego. Si aparecen, hay que bloquearlo.
- Mandar solo una parte de un montón (hoy va el montón entero que arrastras).
