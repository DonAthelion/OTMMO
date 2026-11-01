# Vigilia: reglas permanentes, orientación y luz — 1-nov-2026

Pedido del usuario: conservar las reglas para futuras ediciones; orientar farolas/buzones hacia el espacio público; eliminar el césped del perímetro interior del templo; iluminar las paredes de las casas para la noche.

## Reglas persistentes
`tools/map-editor/AGENTS.md` obliga a validar composiciones completas también dentro de casas, frentes accesibles, iluminación por planta, muros sin césped interior, flores en verde, apoyos de toldos, simetría y preservación de inventarios. El generador ejecuta `orientarCiudad` y el validador comprueba frentes y césped.

## Candidato
- 96 farolas orientadas: el modelo 2109 solo tenía encendido/apagado; se usa la familia direccional 8660/8662/8664/8666 hacia calles y plazas.
- 22 buzones orientados con modelos 23399/23400, ambos registrados en Correo. Se les asigna un UID libre desde 65000 para impedir mover, girar o envolver mobiliario público, sin alterar el comportamiento del mobiliario privado. Correo reconoce ambas orientaciones al nombrarlos.
- Césped/bordes retirados de 166 casillas del templo: incluidos el suelo bajo los muros y las orillas interiores. Exterior verde conservado.
- 322 luces de pared añadidas. Las 153 plantas habitables revisadas tienen iluminación, preferentemente en pares o centrada; se evitan ventanas, puertas, otros colgados y muebles altos.
- Medianeras dobles: la orientación del colgado se decide por la cara libre, no por confundir el muro trasero con una esquina.
- Total: 606 casillas. Candidato `tools/map-editor/data/orientacion-vigilia/`; informe.json, accesos.json y validacion-muebles.json.

## Verificado
- 0 errores de mobiliario y frentes; 227 accesos conservados.
- Pruebas de orientación, UID sin colisión, luz por planta, medianeras dobles e idempotencia aprobadas; regresiones de muebles aprobadas; Lua de Correo compila.
- Datos reales de Canary: antorchas 2929/2931 con brillo 6; farolas direccionales con brillo 7.
- Capturas cercanas revisadas: `/tmp/luz-templo.png`, `/tmp/luz-casa.png`, `/tmp/luz-buzones.png`, `/tmp/luz-plaza.png`.
- Canary aislado aprobado: 308/308 y 12 nodos exteriores válidos. Publicación iniciada 1-nov-2026 a las 21:29 CET; respaldo `tools/map-editor/data/respaldos/world-20261101-212905`.

No se garantiza que todo defecto visual futuro quede cubierto por estos controles: revisar capturas de los cambios y ampliar las reglas cuando aparezca un caso nuevo.

## Arbusto de Calle Mayor 1
No era una pieza del OTBM: Misiones creaba arándanos en la antigua posición (1437,1393,7), ahora dentro de la casa 4. Reubicados los 8 nodos originales al verde entre la Aldea y la Puerta Oeste. El predicado `misiones/suelo_exterior.lua` impide colocación, adopción o refuerzo en casas, pavimento o bajo techo. Prueba Lua aprobada y sonda de Canary confirmó 12 nodos exteriores válidos y ausencia del arbusto en esa casa.

Las repeticiones de la prueba pueden reutilizar una muestra solo si el mapa es idéntico byte a byte; siempre arrancan Canary de nuevo con los scripts actuales.

**PUBLICADO y en línea:** 1-nov-2026, 21:29 CET; `Valdren server online!` confirmado.
