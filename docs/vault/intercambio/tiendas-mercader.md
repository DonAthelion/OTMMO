# Tiendas de mercader (como los Merchant de Ragnarok Online)

> 27-oct-2026. Pedido del usuario. Solo plan: nada construido. Depende del [[OT-MMO/correo/correo|correo]] (el oro y lo no vendido llegan por carta).

## Decisiones del usuario
| Tema | Decisión |
|---|---|
| Dónde | Solo en las casillas marcadas de la **plaza del mercado** de Vigilia; más adelante, en los mercados de otras ciudades. |
| Sin conexión | El botón **«Salir y dejar la tienda»** deja al personaje sentado vendiendo **hasta 24 h** o hasta vender todo. El oro y lo no vendido llegan por correo. |
| Cómo se abre | Con el ítem **Puesto de mercader**, que se gasta. La Liga del Puerto se queda un pequeño porcentaje de cada venta. |
| Compra | **También tiendas de compra**: «Compro 50 lingotes a 20 de oro» con el oro reservado, y los demás venden a la tienda. |

## Notas técnicas a resolver
- Canary no mantiene en el mundo a un jugador desconectado. Cuando el dueño sale, la tienda se representa con un NPC dinámico que lleva su aspecto, su nombre y el cartel de la tienda. Al volver a entrar, el personaje reaparece junto al puesto o en el templo.
- Hay que guardar la tienda en la base de datos de forma atómica: los objetos salen del inventario al abrirla, el oro se reserva en las de compra, y nada se duplica ni se pierde si el servidor cae.
- La ventana es estilo VALDREN con pixel art: un cartel sobre la cabeza con el título de la tienda y la lista con precios.
