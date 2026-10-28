# Tiendas de mercader (como los Merchant de Ragnarok Online)

> 27-oct-2026: pedido del usuario y plan. **28-oct-2026: construidas en la nube**, probadas con arneses, sin probar en el servidor del proyecto y sin publicar. Depende del [[OT-MMO/correo/correo|correo]]: el oro y lo no vendido llegan por carta.
> Ramas `wip/agentes` (servidor) y `wip/agentes-cliente` (módulo `game_tiendas`, opcode 141).

## Decisiones del usuario
| Tema | Decisión |
|---|---|
| Dónde | Solo en las casillas marcadas de la **plaza del mercado** de Vigilia; más adelante, en los mercados de otras ciudades. |
| Sin conexión | El botón **«Salir y dejar la tienda»** deja la tienda abierta **hasta 24 h** o hasta vender todo. El oro y lo no vendido llegan por correo. |
| Cómo se abre | Con el ítem **Puesto de mercader**, que se gasta. La Liga del Puerto se queda un pequeño porcentaje de cada venta. |
| Compra | **También tiendas de compra**: «Compro 50 lingotes a 20 de oro» con el oro reservado, y los demás venden a la tienda. |

## Archivos
| Archivo | Qué es |
|---|---|
| `server/scripts/tiendas/tiendas.lua` | Todo el servidor: puestos, abrir, comprar, vender, cerrar, tienda sin conexión, resolver de operaciones y opcode 141. |
| `server/scripts/correo/correo.lua` | `Correo.cartaSistema`: carta de la Liga (remitente 0) que llega al momento. No se puede devolver y no caduca mientras traiga algo. |
| `server/scripts/npcs/vigilia.lua` | Oren, el banquero de la Plaza del Faro, vende el puesto de mercader (500 de oro) y explica cómo se usa. |
| `scripts/generar-items.py` → `server/xml/items.xml` | Objeto propio 6498, «puesto de mercader». |
| `client/otclient/modules/game_tiendas/` | Ventana de la tienda, editor para montar la propia, panel de tu tienda abierta y aviso de puesto libre. |
| `client/otclient/modules/game_interface/gameinterface.lua` | Clic derecho sobre el vendedor (o su NPC): «Ver tienda: …». |
| `scripts/probar-tiendas.py` | Arnés del servidor sobre MariaDB (Lua real con lupa). |
| `scripts/probar-tiendas-cliente.py` | Arnés del módulo del cliente con widgets de mentira. |

## Cómo funciona
**Los puestos**
- Al arrancar se buscan **6 casillas** alrededor del tablón del mercado (1504, 1417, 7):
  - libres, sin casa ni escalera;
  - con sus ocho vecinas libres, para no cortar ningún paso;
  - a 3 o más una de otra.
- Las posiciones salen en el log. **Pendiente:** confirmarlas con el usuario y fijarlas en el mapa.
- En el cliente:
  - un puesto libre lleva **«Puesto libre»** en el suelo;
  - uno ocupado lleva el **nombre de la tienda** sobre la cabeza del vendedor.

**Montar una tienda**
1. Se pisa un puesto libre. Sale el aviso «Estás en un puesto de mercader libre» con el botón **Montar una tienda**.
2. El editor tiene dos pestañas:
   - **Vender**: hasta 8 objetos de la mochila, con cantidad y precio.
   - **Comprar**: hasta 6 objetos del catálogo (materiales de oficio y pociones) o de lo apilable que lleves, con cantidad y precio.
3. El nombre de la tienda es opcional. Sin nombre se usa «Tienda de X» o «Compra X».
4. Al abrirla:
   - se gasta un puesto de mercader;
   - los objetos salen de la mochila;
   - en una de compra, el oro se reserva (primero del banco y, si no alcanza, de lo que llevas).

**Comprar y vender a una tienda**
- Clic derecho sobre el vendedor y «Ver tienda». Hay que estar a 4 casillas o menos.
- Quien **compra** paga del banco (y, si no alcanza, de lo que lleva) y recibe el objeto en la mochila.
- Quien **vende** a una tienda de compra cobra en el banco.
- La Liga se queda el **3 %** de cada venta, redondeado a la baja en cada una.

**Cierre**
- La tienda se cierra:
  - a las 24 h;
  - al venderse o comprarse todo;
  - con «Cerrar la tienda»;
  - si el dueño se aleja más de 3 casillas;
  - si sale del juego sin «Salir y dejar la tienda».
- Al cerrarse, todo llega en **una sola transacción** por cartas de la Liga, con hasta 6 objetos por carta:
  - el oro ganado y lo no vendido;
  - en las de compra, lo comprado y el oro sin gastar.

**Sin conexión**
- «Salir y dejar la tienda» saca al personaje del juego.
- En el puesto queda un NPC con su aspecto y su nombre, y la tienda sigue abierta.
- Al volver a entrar, el NPC desaparece y el personaje aparece junto a su puesto.

## Seguridad de objetos y oro
Sigue el mismo patrón de operaciones con número que el correo:
1. Una transacción guarda la reserva (unidades, oro) y apunta la operación en `otmmo_tienda_ops`.
2. Se toca la mochila, se pone `ST_OP = n` (storage 48141) y se llama a `player:save()`.
3. Si `ST_OP = n` ya está en `player_storage`, otra transacción aplica la operación.

`Tiendas.resolver` corre al arrancar y cada minuto. Completa las operaciones cuyo número llegó a guardarse y deshace las demás.

Tablas:
- `otmmo_tiendas`: estado 0, 1 o 2, ausente, aspecto, ganado, reservado, motivo;
- `otmmo_tienda_lineas`;
- `otmmo_tienda_ops`.

## Opcode 141
El formato está en la cabecera de `tiendas.lua` y de `game_tiendas.lua`.
- Servidor:
  - `P`: puestos, con el id de la tienda para el clic derecho;
  - `S`: puesto libre;
  - `E`: editor;
  - `V`: una tienda;
  - `G`: la tuya;
  - `M`: aviso;
  - `X`: cerrar.
- Cliente: `P`, `E`, `O`, `V`, `C`, `S`, `Q`, `D`.

## Arneses (28-oct)
- `probar-tiendas.py` tiene 7 grupos:
  - montar;
  - comprar;
  - caídas antes y después del guardado;
  - guardado fallido que reintenta la ronda;
  - cerrar con carta de la Liga, que no se devuelve ni caduca;
  - tienda de compra;
  - salir y dejar la tienda, volver, alejarse, sin puestos.
  
  En cada paso comprueba que el total de objetos y oro se mantiene, sin contar el puesto gastado ni la comisión.
- `probar-tiendas-cliente.py` comprueba:
  - carteles;
  - clic derecho;
  - ver, comprar y vender;
  - editor de venta y de compra, con avisos de precio, cantidad, oro y puestos;
  - panel de la tienda abierta.

## Pendiente
1. Probarlo en el servidor del proyecto:
   - confirmar las 6 posiciones de los puestos;
   - ver que el NPC sin conexión aparece con el aspecto del dueño.
2. Arte de los puestos en el mapa (PixelLab): ahora es solo el texto «Puesto libre».
3. Puestos en los mercados de otras ciudades.
