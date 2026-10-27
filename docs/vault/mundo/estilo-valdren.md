# Estilo VALDREN en dungeons, buscador, PvP y raids · escenas de entrada · portales animados

> 27-oct-2026. Pedido del usuario tras el viaje rápido («¡Me encanta! No pierdas ese estilo»): llevar el marco de hierro con filigrana, el pixel art y las escenas por capas a las ventanas de dungeon, buscador de grupo, PvP y raids; una transición al entrar o salir de una dungeon o arena; y portales de entrada animados al estilo WoW. **Sin publicar** (sin reinicio, sin build-web). Funcionalidad y opcodes de cada módulo intactos.

## Qué hay

- **Estilo compartido** `client/otclient/modules/game_viaje/valdren.otui`: `ValdrenVentana` (sustituye a `MainWindow`: marco fino de hierro y oro en 9-slice, título en oro claro; conserva arrastre, Escape y botones), `ValdrenMarco` (avisos que se colocan solos), `ValdrenArte` (ilustración), `ValdrenVelo` (franja oscura para texto sobre la ilustración), `ValdrenTitulo`, `ValdrenBoton`. Cada módulo lo importa con `g_ui.importStyle('/game_viaje/valdren')`.
- **Ilustraciones** (`game_viaje/images/dungeons/`, 320×180): las 11 dungeons, las 2 arenas y la Ciudadela. `modules.game_viaje.ponerArte(widget, nombre o clave, y, alto)` reconoce el nombre que manda el servidor y pone la franja elegida.
- **Dungeon** (`game_dungeon`, opcode 108 sin cambios): ventana con la ilustración de la dungeon arriba y la ficha (dificultad, nivel, jugadores, encuentros, lema) sobre el velo. HEROICA en rojo, igual que antes.
- **Buscador de grupo** (`game_buscador`, opcode 112): miniatura de cada mazmorra en su fila (apagada si no puedes) y la ilustración en «¡Grupo listo!».
- **PvP** (`game_pvp`, opcodes 133-136): ventana H con el Patio del Faro arriba; aviso «Tu partida está lista» con la Cantera; marcador final con la ilustración del mapa jugado. El HUD de arena no cambia.
- **Raid** (`game_raid`, plantilla sin lógica, NO está en `interface.otmod`): «La Ciudadela del Faro Muerto», 4 alas de 3 jefes con su progreso, bloqueo semanal, reglas (plan-raids §13) y el botón de entrar desactivado. `modules.game_raid.probar()` la enseña con datos de ejemplo.
- **Escena de entrada y salida** (opcode 132 `E|titulo^ms^clave^verbo`): 2,6 s; la ilustración se acerca despacio, la niebla pasa y, al entrar a una dungeon, su portal gira en medio; «Entrando en X» / «Saliendo de X» y debajo «Mazmorra», «Arena» o «Raid». Velo del 40 % sobre toda la pantalla. La mandan `dungeon.lua` (`meter`: portal, sala y **buscador**, que entra por `Dungeon.entrar`; `salir`; `cerrar`), `cripta/cripta.lua` (entrada) y `pvp/arena.lua` (entrar y volver). El salto se hace a la vez: la escena lo tapa.
- **Portales animados** (opcode 132 `Q|clave^x^y^z~...` al entrar al juego): un arco de runas con remolino (APNG de 8 fotogramas), **un color por dungeon** (fortaleza naranja, Gorruk azul hielo, cripta azul pálido, abadía verde, bastión verde azulado, fundición oro, santuario verde lima, archivo violeta, batería amarillo, palacio magenta, cámara rojo lava). No hacen falta apariencias nuevas: el cliente los pega encima de la casilla del portal como **efecto adjunto con textura propia** (`g_attachedEffects.registerByImage`, el sistema de `game_attachedeffects`) y los vuelve a pegar cuando la casilla entra en pantalla. El objeto 1949 y su `actionid` siguen debajo: entrar funciona igual que antes (sala de grupo y cuenta atrás → escena de entrada). Al arrancar, el servidor comprueba que las 11 casillas tienen su 1949 (`[Viaje] 11 portales de dungeon con su portal animado`).

## Probado

- Arnés aislado: llegan `Q` con los 11 portales y la comprobación de casillas pasa; `!qa dungeon fortaleza` manda `E|La Fortaleza de los Bandidos^2600^fortaleza^Entrando en` a los dos del grupo y `!salir` manda «Saliendo de»; una partida de arena 2c2 manda «Entrando en Patio del Faro» a los cuatro y «Saliendo de» al volver.
- Cliente web de prueba (datos de ejemplo, sin servidor): todas las ventanas, las escenas y la plantilla de raid (capturas abajo).

**No probado:** los portales sobre el mapa de verdad (en el cliente de prueba no hay mapa: no se vio el tamaño ni el desfase del efecto, `setOffset(16, 32)` y 64×64, ni la luz), la escena con el cliente conectado, la salida de la Cripta (su salida no pasa por `dungeon.lua`: sin escena), ni los portales de salida dentro de las copias (siguen siendo el 1949 de siempre).

## Crítica (Impeccable + Taste) sobre las capturas y lo que se cambió

- El marco fino traía 32 px de margen transparente: con el 9-slice a 40 los adornos de esquina salían repetidos en mitad de la ventana y el contenido tocaba el canto. Se recortó la imagen a su contenido, borde 32 y relleno 22.
- El contador grande del aviso de partida y el rating del marcador se montaban sobre la ilustración: bajados debajo de ella.
- Los roles del buscador se salían por la derecha con el relleno nuevo: anchos recalculados en todas las ventanas.
- La plantilla de raid dejaba media ventana vacía: alas más juntas y ventana más baja.
- Pendiente: el marco fino es discreto comparado con el grande del viaje (a propósito, para ventanas densas); si se quiere más presencia, usar el grande en la ventana de dungeon a costa de altura.

![[OT-MMO/mundo/capturas-estilo/01-dungeon.png]]
![[OT-MMO/mundo/capturas-estilo/02-dungeon-heroica.png]]
![[OT-MMO/mundo/capturas-estilo/03-dungeon-camara.png]]
![[OT-MMO/mundo/capturas-estilo/04-buscador.png]]
![[OT-MMO/mundo/capturas-estilo/05-grupo-listo.png]]
![[OT-MMO/mundo/capturas-estilo/06-pvp.png]]
![[OT-MMO/mundo/capturas-estilo/07-pvp-lista.png]]
![[OT-MMO/mundo/capturas-estilo/08-pvp-fin.png]]
![[OT-MMO/mundo/capturas-estilo/09-raid.png]]
![[OT-MMO/mundo/capturas-estilo/10-entrada-fortaleza.png]]
![[OT-MMO/mundo/capturas-estilo/11-entrada-camara.png]]
![[OT-MMO/mundo/capturas-estilo/12-entrada-arena.png]]
![[OT-MMO/mundo/capturas-estilo/13-salida-archivo.png]]
![[OT-MMO/mundo/capturas-estilo/entrada-fortaleza.gif]]
![[OT-MMO/mundo/capturas-estilo/entrada-camara.gif]]
![[OT-MMO/mundo/capturas-estilo/entrada-arena_cantera.gif]]
![[OT-MMO/mundo/capturas-estilo/portales.gif]]

Los GIF se componen con las mismas imágenes y la misma fórmula que `ponerEntrada()` sobre el marco y el título de la captura del cliente (el navegador de prueba solo saca unas 3 capturas por segundo).

## Corrección de oscuridad (27-oct)

«01-dungeon y 09-raid se ven oscuras»: las 14 ilustraciones se regeneraron con PixelLab con luz de día o de atardecer y contraste (referencia de trazo: el fondo de día del viaje); las más oscuras llevan además una curva de gamma suave. La Ciudadela sigue siendo siniestra, pero recortada contra un atardecer rojo y violeta. La franja bajo el título baja del 75 % al 50 % y el texto lleva contorno. En el buscador, los nombres largos salían cortados: la ventana es más ancha (532) y la columna del motivo solo ocupa sitio cuando hay motivo. Las versiones oscuras quedan en `capturas-estilo/v1-oscura/`.

## Decisiones a revisar

1. **Portal por efecto adjunto, no por objeto nuevo:** evita tocar `appearances.dat` (cliente y servidor tendrían que publicarse a la vez, o el protocolo se desincroniza). Contra: sin el módulo `game_viaje` el jugador ve el 1949 de siempre.
2. **Un portal, 11 colores** (tono girado por script) en lugar de 11 dibujos distintos.
3. **La escena tapa el salto** (sin retrasar el teleport en el servidor) para no tocar el flujo de las instancias.
4. **Raid sin cargar**: la plantilla no está en `interface.otmod`; añadirla cuando haya lógica.
5. Nombres de las alas de la Ciudadela («La Escollera», «El Claustro de Ceniza», «La Torre de las Nueve Voces», «La Linterna Apagada»): propuesta.

## Archivos

- Cliente: `game_viaje/valdren.otui`, `game_viaje/game_viaje.lua` (ponerArte, escena `E`, portales `Q`), `game_viaje/images/{dungeons,portales}/`, `game_viaje/images/marco-fino.png`; `game_dungeon/` (dungeon.otui, game_dungeon.lua); `game_buscador/` (buscador.otui, listo.otui, estilos.otui, game_buscador.lua); `game_pvp/` (pvp.otui, lista.otui, fin.otui, game_pvp.lua); `game_raid/` (nuevo).
- Servidor: `viaje.lua` (`Viaje.escena`, `V.PORTALES`, `Q` al entrar), una línea en `dungeon.lua` (×3), `cripta/cripta.lua` y `pvp/arena.lua` (×2).
- Créditos: `CREDITOS.md`, sección «Dungeons, arenas, raids y portales (cliente)».
