# Bardo (27-oct-2026)

Plan aprobado: [[OT-MMO/clases/bardo-y-gunslinger|Bardo y Gunslinger]]. Modelo de integración: el [[OT-MMO/clases/brujo|Brujo]].
Estado: **programado y probado en el Canary aislado; sin publicar, servidor real sin reiniciar** (ver «Pendiente»).

## Fantasía y números de clase
«Jack of all trades» con tres ramas musicales. Viste **cuero** (como el Cazador) y su arma es un **instrumento**.
Vocación 12, `clientid` 7 (`server/xml/vocations.xml`): vida y maná entre el Cazador y los magos.

| | Bardo | Cazador | Hechicero |
|---|---|---|---|
| vida / maná por nivel | 10 / 20 | 10 / 15 | 5 / 30 |
| capacidad por nivel | 15 | 20 | 10 |
| inicial (vida, maná, cap) | 200, 140, 420 | 220, 110, 440 | 180, 180, 400 |
| multiplicadores (maza, distancia, escudo, maná) | 1,4 · 1,4 · 1,5 · 1,4 | | |

Kit inicial (en `clases/bardo.lua`, porque `send_first_items.lua` de Canary no conoce la vocación 12): cuero de nivel 1,
la **flauta de junco** en la mano y el **tambor de parche** y la **lira de aprendiz** en la mochila para probar las tres familias.

## La mecánica: canciones por estratagema
- Se **mantiene Ctrl** y se marcan **3-5 flechas**; al **soltar Ctrl** suena la canción de esa secuencia. Ctrl + flecha sigue
  girando al personaje (es el «baile» de Tibia): el módulo nuevo `client/otclient/modules/game_bardo` solo **escucha** esas
  teclas en el `gameRootPanel` (`connect(onKeyDown/onKeyUp)`), no las ata, así que el giro de las demás clases no cambia.
- Cada flecha saca sobre el bardo una **nota de Tibia** del color de la flecha, que ven todos: ↑ amarilla, → roja, ↓ azul,
  ← violeta (`CONST_ME_SOUND_*`).
- **Pulso**: una flecha cada **500 ms** desde la primera. Margen **±110 ms** (+10 ms por rango de «Afinación Fría»). Si todas
  caen a tiempo, la canción sale **«Afinada»: +15 %** de efecto (daño, cura o duración), destello dorado propio (efecto 420) y
  el bardo dice «¡Afinada!».
- **Instrumento de la familia**: +10 % a las canciones de esa familia (Guerra / Disonancia / Himno).
- **Autoridad del servidor** (`server/scripts/clases/bardo.lua`, opcode **137**): el servidor guarda cada flecha con SU reloj
  al llegar («F|dir|ms»); al soltar («S|ms,...») comprueba que la secuencia es una canción que sabes (o su «Gran» versión),
  el nivel, el maná, la recarga (la del hechizo y la del grupo), que no estés abatido ni canalizando, y el **ritmo plausible**:
  cada tiempo del cliente a ≤ 200 ms del que vio el servidor, nada más rápido que 180 ms entre flechas, nada «del futuro».
  Si no es plausible, la canción suena pero **nunca Afinada** (y queda en el log). Tres secuencias seguidas con error 0
  exacto (nadie toca así) tampoco se afinan. Mensajes: «L» libro, «A|n|ok» acuse, «R|1|nombre|afinada» / «R|0|motivo».
- **DECISIÓN del 27-oct: las canciones se tocan SOLO por estratagema.** Siguen registradas como hechizos (libro de
  hechizos, maestro, player_spells, recarga en el cliente), pero por palabras o desde la barra el servidor las rechaza
  con «Las canciones se tocan con Ctrl + flechas». En la barra, el botón de una canción enseña su secuencia en flechas
  pequeñas y la recarga, y al pulsarlo abre el libro de canciones en esa canción. El perfil de barra del Bardo trae
  pociones y la piedra de hogar. Al pulsar Ctrl la tira aparece en oro («Toca una canción»); la primera vez que entra un
  bardo, aviso en el HUD y en el chat («Mantén Ctrl y marca las flechas; J abre tu libro de canciones»).
- **Arreglo del 27-oct (cliente de Windows: «no avanza de la primera columna»):** el motor no marca Ctrl en
  `isKeyPressed` ni manda su KeyUp (Ctrl solo cambia los modificadores en platformwindow.cpp). El módulo daba por
  soltado Ctrl a los 150 ms de la primera flecha y el resto se perdía. Ahora mira `g_window.getKeyboardModifiers()`.
  Probado con el cliente de Windows publicado en wine contra el arnés: antes, cada flecha era una secuencia de 1;
  después, ↑→↓, ↓↑↑ rápido y ↓←↓←↓ se registran enteras.

### HUD y libro (cliente)
- HUD «partitura» (aparece con la primera flecha, abajo al centro sobre las barras): cinco casillas sobre un pentagrama,
  las flechas en pixel art, y debajo una **barra de pulso** por casilla: la siguiente late en oro al compás; las ya
  marcadas quedan **llenas** (a tiempo) o **rayadas** (fuera de pulso). A la derecha, la canción que se está formando,
  su maná y si va a tiempo. Al soltar: el nombre, «¡Afinada!» con la placa entera en oro y el destello, o el motivo en rojo.
  Se distingue por forma además de por color (daltonismo: PRODUCT.md).
- **Libro de canciones (J)**: lista «Las que sabes / Por aprender» con la secuencia en flechas pequeñas y el nivel; a la
  derecha, el ícono, la secuencia grande sobre el pentagrama con su ritmo, maná, espera, nivel y qué hace.
- Diseño con las skills Impeccable y Taste: piel pizarra de la guía (DESIGN.md), oro #C7A86B solo donde importa, pixel
  art propio (`arte/bardo/hud.py`). Capturas en «Capturas».

## Canciones (31 + Paso de Danza)
Daños sin talentos; L = nivel. Base = desde nivel 1; maestro = Corvo, precio en `clases/maestro_precios.lua` (✦ = de
misión de clase en el diseño; hasta que existan, por oro, como las demás clases).

| Id | Canción | Secuencia | Nv | Maná | Espera | Fuente | Qué hace |
|---|---|---|---|---|---|---|---|
| 350 | Acorde Hiriente | ↑ → ↓ | 1 | 12 | 2 s | base | Una nota afilada contra un enemigo a 4 casillas: daño de sonido. |
| 351 | Tonada de Ánimo | ↓ ↑ ↑ | 1 | 20 | 6 s | base | Cura un poco a tu grupo a 3 casillas, a ti incluido. |
| 352 | Marcha Ligera | → → ↑ | 1 | 25 | 15 s | base | Tú y tu grupo a 3 casillas se mueven un 25 % más rápido durante 6 s. |
| 353 | Canción de Cuna | ↓ ← ↓ | 1 | 20 | 20 s | base | Adormece a un monstruo 4 s: no se mueve ni ataca de lejos. No vale con jefes. |
| 354 | Redoble | → → ↓ | 10+ | 15 | 6 s | Guerra · firma nv 10 | Golpe con el instrumento al enemigo de al lado; tu grupo a 3 casillas hace un 10 % más de daño 6 s. |
| 355 | Nota Quebrada | ← → ↑ | 10+ | 20 | 6 s | Disonancia · firma nv 10 | Una nota que estalla al llegar: daño de sonido al objetivo y un 60 % a los que tiene al lado. |
| 356 | Himno de Alivio | ↓ ↑ → | 10+ | 25 | 6 s | Himno · firma nv 10 | Cura a tu grupo a 3 casillas y le deja una regeneración de 6 s. |
| 357 | Nota de Luz | ↑ ↓ ↑ | 5 | 10 | 2 s | maestro 100 oro | Una nota que queda brillando a tu alrededor 10 min. |
| 358 | Pulla | ← → ← | 8 | 10 | 10 s | maestro 180 oro | Una copla burlona: daño pequeño y el objetivo recibe un 10 % más de daño de todos durante 8 s. |
| 359 | Coro de Guerra | ↑ → ↑ → | 12 | 30 | 30 s | maestro 300 oro | Tu grupo a 4 casillas hace un 10 % más de daño durante 10 s. |
| 360 | Grito Agudo | ↓ ↓ ↑ ↑ | 15 | 25 | 18 s | maestro 400 oro | Aturde a un monstruo 2 s (ni anda ni lanza hechizos). En los jefes solo los frena. |
| 361 | Balada de Valor | ↑ ← ↑ → ↑ | 20 | 40 | 40 s | maestro 550 oro ✦ | Tu grupo a 4 casillas recibe un 10 % menos de daño durante 12 s. |
| 363 | Estruendo | ← ↓ → | 25 | 35 | 10 s | maestro 450 oro | Golpe de sonido a los enemigos de alrededor; los frena un 30 % 2 s. |
| 364 | Gran Acorde Hiriente | ↑ → ↓ | 30 | 18 | 2 s | maestro 600 oro | Sustituye a Acorde Hiriente (misma secuencia): bastante más daño. |
| 365 | Contrapunto | → ← → ← | 35 | 30 | 25 s | maestro 525 oro | Una melodía que tapa la del enemigo: el monstruo no lanza hechizos durante 4 s. |
| 366 | Réquiem | ↓ ← ↓ ← ↓ | 40 | 60 | 25 s | maestro 800 oro ✦ | Los enemigos a 3 casillas reciben daño de sonido cada 2 s durante 10 s. |
| 367 | Canon | ↑ → ↓ ← ↑ | 50 | 50 | 60 s | maestro 750 oro | La próxima canción que toques en 8 s vuelve a sonar sola al 60 %, sin coste. |
| 368 | Oda a los Caídos | ↓ ↑ ↓ ↑ ↓ | 60 | 60 | 600 s | maestro 1200 oro ✦ | Levanta al compañero abatido más cercano a 4 casillas, con el 40 % de vida. |
| 369 | Fermata | ← ← → → | 70 | 60 | 45 s | maestro 1050 oro | Una nota sostenida: los monstruos a 3 casillas se quedan quietos 3 s (los jefes, frenados). |
| 370 | Sinfonía de Batalla | ↑ ↑ → ↓ ↓ | 80 | 90 | 90 s | maestro 1200 oro | Tu grupo a 4 casillas hace un 20 % más de daño y regenera el 2 % de su vida cada 2 s durante 10 s. |
| 371 | Lamento | ← ↓ ↓ → | 90 | 70 | 30 s | maestro 1350 oro | Daño de sonido a los enemigos a 3 casillas; un 30 % de lo hecho vuelve como maná a tu grupo. |
| 372 | Gran Final | ↑ ↓ ← → ↑ | 100 | todo | 180 s | maestro 3000 oro ✦ | La última nota: gran daño a los enemigos a 4 casillas y cura el 30 % de la vida a tu grupo. Gasta todo tu maná. |
| 373 | Tambor de Guerra | ↓ ↓ → → | 10+ | 40 | 45 s | Guerra · activa del árbol | Tu grupo a 4 casillas gana un 8 % de vida máxima y anda un 15 % más deprisa durante 15 s. |
| 374 | Golpe de Platillo | → ↓ → | 10+ | 35 | 15 s | Guerra · activa del árbol | Un golpe de platillo: daño al objetivo y aturde 2 s a los enemigos que tienes al lado. |
| 375 | Carga Épica | → → → ↑ | 10+ | 60 | 60 s | Guerra · activa del árbol | Saltas junto al objetivo con un acorde de guerra: tu grupo hace un 25 % más de daño durante 8 s. |
| 376 | Chirrido | ↑ ↑ ← | 10+ | 35 | 12 s | Disonancia · activa del árbol | Onda en línea de 4 casillas hacia el objetivo: daño de sonido y frena un 40 % 4 s. |
| 377 | Grito Aturdidor | ↓ ↑ ↓ | 10+ | 45 | 30 s | Disonancia · activa del árbol | Los monstruos a 2 casillas quedan aturdidos 3 s (los jefes, frenados). |
| 378 | Crescendo | ← ↑ → ↓ | 10+ | 70 | 45 s | Disonancia · activa del árbol | Cinco notas al objetivo, una cada 0,6 s, cada una un cuarto más fuerte que la anterior. |
| 379 | Nana Sanadora | ↓ ← ↓ → | 10+ | 35 | 10 s | Himno · activa del árbol | Al compañero con menos vida a 5 casillas (o a ti): cura cada 2 s durante 12 s. |
| 380 | Coral | ↑ ↓ ↑ ↓ | 10+ | 50 | 30 s | Himno · activa del árbol | Tu grupo a 4 casillas recibe un escudo que absorbe 20 + 3 por nivel de daño durante 10 s. |
| 381 | Aria de Renacer | ↑ ↑ ↓ → ↑ | 10+ | 100 | 180 s | Himno · activa del árbol | Cura el 40 % de la vida a tu grupo a 5 casillas y levanta a los abatidos a 4. |

Fórmulas principales: Acorde Hiriente 10+2,2L a 18+3L (Gran: 22+3,6L a 34+4,8L) · Redoble 15+2,6L a 24+3,4L físico ·
Nota Quebrada 14+2,4L a 22+3,2L (60 % alrededor) · Tonada de Ánimo 6+1,2L a 10+1,6L · Himno de Alivio 10+2L a 16+2,6L +
3 golpes de 2+0,4L · Réquiem 5 golpes de 4+0,8L · Lamento 20+2L a 30+2,6L (30 % vuelve como maná al grupo) · Gran Final
60+6L a 90+8L y cura el 30 % · Crescendo 5 notas desde 10+1,5L, cada una ×1,25.
**Paso de Danza** (362, nivel 20, 50 maná, 420 oro): la Prisa del Bardo, +50 % de velocidad 30 s (entre la suave y la rápida).

## Ramas y talentos (`tools/talentos/bardo.json`, 15 talentos y 57 rangos cada una)
| Rama | Rol en el buscador | Firma (nv 10) | Activas (filas 4 / 5 / 7) |
|---|---|---|---|
| **Canción de Guerra** | Daño | Redoble (→ → ↓) | Tambor de Guerra · Golpe de Platillo · Carga Épica |
| **Disonancia** | Daño | Nota Quebrada (← → ↑) | Chirrido · Grito Aturdidor · Crescendo |
| **Himno** | Sanador | Himno de Alivio (↓ ↑ →) | Nana Sanadora · Coral · Aria de Renacer |

Talentos con efecto ya programado (como en las demás clases, filas 1-2 y los atributos): Brazo Rítmico (+maza), Redoble
Firme, Cuero Tensado, Compás Vivo, Golpe Sonoro, Aguante Coral, Marcha Firme, Tensión · Oído Fino, Timbre Agrio (crítico),
Voz Templada, Eco Largo, Disonante, Garganta de Hierro, Afinación Fría, Cuerdas Tensas · Voz Clara, Alma Serena, Piel
Coral, Estrofa Larga, Pausa para Respirar, Voz Firme. El resto de las filas 3-7: «sin efecto hasta el tramo 2».

## Instrumentos (`arte/bardo/instrumentos.json`, ids 60100-60138)
13 tramos por familia (nivel 1, 8, 13, 20, 30, 40, 50, 60, 70, 80, 90, 98, 100). Cifras copiadas de las armas de Tibia del
mismo nivel:
- **Guerra** (tambores y bandurrias, cuerpo a cuerpo, maza): ataque 12 → 54, defensa 8 → 20, +cuerpo a cuerpo 0 → 13.
- **Disonancia** (flautas y cuernos, energía como las varitas): 8-18 → 113-125, maná 1 → 21, alcance 3 → 6, +nivel mágico 0 → 13.
- **Himno** (liras y arpas, sagrado): el 80 % del daño de las varitas, +maná (3 por nivel del tramo) y +nivel mágico.
Nombres sin tildes (items.xml llega al cliente tal cual): «bandurria» en lugar de laúd. El de nivel 100 es el de las heroicas
(índice 110): bandurria, cuerno y arpa del Faro.

## Lista de comprobación de paridad (con el Brujo y el Cazador)
| Qué tiene cada clase | Bardo | Dónde |
|---|---|---|
| Vocación, vida/maná, nombre en el login | ✅ 12 / clientid 7; VOCATIONS del login y de la web | `vocations.xml`, `docker-compose.yml`, `instalar.php` |
| Crear personaje (cliente y web) | ✅ ficha, ramas, habilidades iniciales, Bufón y Trovador/a | `crearPersonaje.lua`, `cuentas.py`, `lib.php` |
| Kit inicial | ✅ cuero + los 3 instrumentos de nivel 1 | `clases/bardo.lua` |
| Hechizos por nivel (base, maestro 5-100, firma, activas 30/50/70) | ✅ 4 + 15 (con Paso de Danza) + 3 + 9 | `clases/bardo.lua`, `prisa.lua` |
| Maestro de clase (Corvo) | ✅ 15 canciones con precio (4 ✦ por oro, como las demás) | `maestro_precios.lua`, `game_maestro` |
| Misión de clase | ➖ ninguna clase la tiene todavía: los ✦ se compran al maestro | |
| Libro de hechizos / íconos / barra | ✅ textos, 32 íconos (135-166), perfil de barra «Bardo» | `game_libro/datos.lua`, `spells.lua`, actionbar |
| Libro de canciones y HUD propio | ✅ nuevo (J) | `game_bardo` |
| Talentos (3 ramas, 15 talentos, ventana) | ✅ filas 1-2 y atributos con efecto; resto «tramo 2» como las demás | `tools/talentos/bardo.json` |
| Rol en el buscador | ✅ «SD»: Guerra y Disonancia = daño, Himno = sanador | `buscador.lua` |
| Equipo de nivel por tipo de armadura | ✅ todo el cuero del Cazador (semilla «3,12» + migración «bardo-cuero» para la base ya creada) | `generar-items.py`, `equipo.lua` |
| Armas por tramo | ✅ 39 instrumentos, 13 tramos × 3 familias | `instrumentos.json` |
| Botín de dungeons con Necesidad | ✅ en las 11: su lista = cuero del Cazador + instrumento del tramo (familia de su rama), solo si hay un bardo en el grupo | `botin_dados.lua` |
| Heroicas (índice 110) y Aurelia | ✅ cuero del Faro + bandurria/cuerno/arpa del Faro; Aurelia vende el instrumento de su rama | `heroicas/*.lua` |
| Recompensas de misiones | ✅ las del Cazador, con el arma cambiada por el instrumento | `misiones.lua` |
| Recetas de crafteo por clase | ➖ no existen por clase en el juego | |
| Piezas PvP por clase | ➖ no existen por clase (templanza/ferocidad van en piezas comunes) | |
| Atuendos bloqueados por clase | ✅ Bufón (273/270, ahora sin premium) y Trovador/a propios (2100/2101; variante B elegida el 27-oct: sombrero de fieltro con pluma, sin laúd) | `outfits.xml`, `apariencias.lua` |
| Addons | ➖ ninguna clase los tiene | |
| Monturas | ✅ «Montar» y la racial admiten al Bardo; `puedeLlevar` solo mira la raza; pose montada en el atuendo propio | `monturas.lua`, `razas.lua` |
| Grupo, HUD, vitales, objetivo, dungeon, PvP, logros, panel de dungeons | ✅ nombre de clase (y laúd 9×9 en el marco de grupo; letra T en PvP) | cliente y `logros.lua`, `dungeon_admin.lua` |
| Panel (clases y tipos de armadura) | ✅ clase 12 y cuero [3, 12] | `equipo-reglas.ts`, `juego.ts` |
| Wiki y portada | ✅ wiki regenerada (19 canciones + 3 ramas), selector de la portada | `generar-wiki.py`, `style.css`, `portada.php` |
| Retrato de la portada | ✅ `clase-bardo.png` (PixelLab, con el del Brujo de referencia de estilo) | `web/portada/tema/otmmo/arte/` |
| Créditos | ✅ sección «Bardo» a mano | `CREDITOS.md` |
| Arnés de pruebas | ✅ «Qa Seis» = Bardo; `!qa aprender`, `!qa canciones`, `!qa arma`, `!qa bardo` | `probar-juego.sh`, sonda |
| Novedad en el launcher | ⏳ al publicar (como «Llega el Brujo») | `launcher/src/lib/api.ts` |
| Mecánicas de jefe que buscan al sanador | ⏳ algunas miran `getBaseId() == 2` (Druida, p. ej. la Abadía): el Bardo de Himno no cuenta como sanador ahí | dungeons |
| Talentos de las filas 3-7 | ⏳ sin efecto (igual que en las demás clases) | |

## Pruebas (Canary aislado, `tools/map-editor/probar-juego.sh`, 27-oct)
- Bardo nuevo: kit, atuendos (128, 273, 2100 en hombre), cuero sí / tela, arco y varita no, instrumentos sí.
- Ritmo: a 500 ms → «Afinada»; 0/900/1400 → suena sin afinar; tiempos inventados (cliente 0/500/1000, servidor
  0/901/1406) → «no plausible», sin afinar y al log; 3 secuencias con error 0 → no se afinan.
- Rechazos: secuencia inexistente, canción no aprendida, < 3 o > 5 notas, en recarga, sin maná, nivel; Oda sin abatidos.
- Las 31 canciones por estratagema: base, las 15 del maestro (Gran Acorde sustituye a Acorde con la misma secuencia), y
  las 3 ramas (firma + 3 activas cada una) a nivel 100 con su plan de talentos y reinicio entre ramas. Daños, curas al
  grupo (Qa Uno), prisas, bonos de daño (1,10/1,20/1,25), aturdir, silencio, frenar, Gran Final deja el maná a 0.
- Por palabras (barra): suenan, nunca afinadas. Instrumentos: autoataque de flauta y lira a distancia y bandurria cuerpo
  a cuerpo; botín por rama (Himno → liras y arpas de su tramo).
- Cliente (cliente web compilado antes, con los appearances nuevos cargados en su FS): HUD en todos sus estados, libro,
  crear personaje con el Bardo, atuendos e instrumentos dibujados por el cliente.
- **No probado**: un cliente gráfico real conectado al servidor (Ctrl + flechas con teclado de verdad, girar mientras se
  marca, ver las notas de otro jugador), el pulso a 60 fps en el navegador con latencia real, la pose montada en el juego.

## Pendiente
- Publicar: `build-web.sh` (cliente con `game_bardo`, appearances y hojas nuevas) y reiniciar el servidor **juntos**: si el
  servidor manda los efectos 420-422 o los misiles 120-121 a un cliente viejo, el cliente descarta el paquete.
- Las decisiones a revisar están en el informe del 27-oct (palabras sin afinar, pulso fijo de 500 ms, «bandurria»).

## Archivos
Servidor: `server/scripts/clases/bardo.lua` (todo), `vocations.xml` (12/7), `clases/prisa.lua` (Paso de Danza),
`clases/maestro_precios.lua`, `talentos/{datos,efectos,talentos}.lua`, `clases/maestro.lua` (manda el libro), `equipo/equipo.lua`
(migración «bardo-cuero»), `equipo/semilla.lua` + `xml/items.xml` (generados), `botin_dados.lua`, `misiones/misiones.lua`,
`heroicas/{heroicas,vendedor}.lua`, `buscador.lua`, `combate/combate.lua`, `apariencias.lua`, `talkactions/clase.lua`, `monturas`,
`razas`, `logros`, `dungeon_admin.lua`, `cuentas/cuentas.py`, `deploy/docker-compose.yml`. Herramientas: `scripts/generar-items.py`,
`scripts/generar-talentos.py`, `scripts/generar-wiki.py`, `scripts/arte_propio.py` (nuevo) + `anadir-criaturas.py`, arnés
(`probar-juego.sh`: «Qa Seis» es el Bardo; sonda: `!qa aprender`, `!qa canciones`, `!qa arma`).
Cliente: `modules/game_bardo` (nuevo), `gamelib/spells.lua` (ids 350-381, íconos 135-166), `game_libro/datos.lua`, crear
personaje, `translateVocation` y nombres de clase en HUD/vitales/grupo/buscador/objetivo/dungeon/PvP/maestro, perfil de
barra «Bardo», `icons-vocations.png` (laúd 9×9 para el marco de grupo).
Web y panel: `lib.php`, portada, `style.css`, wiki (`wiki.json` regenerado), `instalar.php`; panel `equipo-reglas.ts` y `juego.ts`.
