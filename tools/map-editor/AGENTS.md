# Reglas permanentes de edición de mapas

Aplicar estas reglas en toda edición o generación, también dentro de casas:

- Un mueble compuesto se coloca y valida completo. Usar `kit/reglas-compuestos.json` y las composiciones nativas; nunca elegir una mitad como objeto individual.
- Las barras continuas no son pasillos bloqueados. Para diagnosticar un pasillo usar muros laterales y comprobar conectividad.
- Farolas hacia la calle/plaza y buzones con su frente hacia una casilla pública accesible. Usar variantes direccionales reales; encendido/apagado no equivale a girar. Conservar la interacción del correo.
- Colocar iluminación de pared en cada planta habitable. Usar la orientación del muro, preferir pares o posiciones centradas, sin tapar puertas, ventanas ni otros objetos colgados.
- Interiores pavimentados sin césped bajo los muros ni bordes de hierba invadiendo el suelo. Flores exteriores solo en áreas verdes.
- Bancos, luces y adornos repetidos con distribución simétrica cuando la geometría lo permita. Toldos con apoyos completos hasta el suelo. Rejillas sobre pavimento normal, sin socavones decorativos.
- Conservar propietarios, inventarios, contenedores y atributos de uso; no modificar la BD para arreglar decoración.
- Hacer los cambios por código, revisar capturas cercanas de los defectos y comprobar las piezas completas, orientación, luz y accesos. No afirmar que todos los defectos visuales están resueltos solo por tener cero errores de un validador parcial.
- Mantener sincronizados generador, fuente y candidato. Publicar solo dentro del alcance autorizado, con respaldo, prueba aislada y verificación del arranque. Documentar el resultado en Obsidian.

Referencias: `docs/DETALLES_VIGILIA.md`, `docs/MOBILIARIO_VIGILIA.md`, scripts de validación y catálogo de composiciones.

- Comprobar también lo que Lua crea al arrancar: los nodos vegetales exteriores no deben reaparecer dentro de casas, sobre pavimento o bajo techos después de un rediseño. Reubicar sus coordenadas, validar el suelo y probar el arranque real.

- Conservar apoyos intencionados: una taquilla sobre su mostrador no es un apilado erróneo. Mantener el depotId y el acceso. El altar debe llevar sus remates y centro nativos completos. Los seis puestos del mercado de Vigilia van sin toldos ni postes (decisión del usuario).
