# Gunslinger (27-oct-2026)

Plan aprobado: [[OT-MMO/clases/bardo-y-gunslinger|Bardo y Gunslinger]]. Modelo de integración: el [[OT-MMO/clases/bardo|Bardo]].
Estado: **programado y probado en el Canary aislado; sin publicar, servidor real sin reiniciar** (ver «Pendiente»).

## Fantasía y números de clase
Dispara la **pólvora de ceniza**, un invento reciente de la Fundición con la ceniza del Umbral: rara, cara y algo
peligrosa. Hay pocos Gunslinger y la Vigilia los mira mal. Viste **cuero** (como el Cazador y el Bardo) y lleva un
**arma de fuego a dos manos**: no usa escudo. Clase de **daño** en sus tres ramas.
Vocación 13, `clientid` 8 (`server/xml/vocations.xml`), con los números del Cazador.

| | Gunslinger | Cazador |
|---|---|---|
| vida / maná / capacidad por nivel | 10 / 15 / 20 | 10 / 15 / 20 |
| inicial (vida, maná, cap) | 210, 110, 430 | 220, 110, 440 |

Kit inicial (`clases/gunslinger.lua`): cuero de nivel 1, las **pistolas de chispa** en las manos y el **mosquete de
aprendiz** y la **metralleta de hojalata** en la mochila, para probar las tres familias.

## Las armas y la recámara
Las armas son «varitas» con script (`Weapon(WEAPON_WAND)` en `gunslinger.lua`): el motor comprueba el alcance y la
clase, y el disparo lo hace el script. **Un disparo entero** = como el arco y la flecha de Tibia:
`0,09 × distancia × ataque del arma + nivel/5`, así que sube con la habilidad de distancia (cada ataque la entrena).

| Rama / arma | Alcance | Ritmo (ataque cada 2 s) | Daño | Recámara |
|---|---|---|---|---|
| Pistolero: pistolas dobles | 5 | 2 disparos, 180 ms entre uno y otro | 55 % cada uno | 12 |
| Tirador: rifle | 8 (tramos 1-20) · 9 | dispara un ataque sí y otro no | 220 %; **crítico seguro a 7+ casillas** | 5 |
| Ráfaga: metralleta | 4 | ráfaga de 4 o 5, 110 ms entre disparos | 27 % cada uno | 30 |

- Cada disparo, del arma o de una habilidad «de disparo», **gasta una bala**. Con la recámara vacía el arma no
  dispara (aviso «Recámara vacía: pulsa R para recargar», cada 3 s como mucho).
- Las balas se guardan por familia: cambiar de arma no rellena la recámara (no hay truco de cambiar y volver).
  La primera vez que empuñas una familia, viene llena. **No hay munición en la mochila** (decisión a revisar).
- Daño de pólvora: no lo frena la armadura (`doTargetCombatHealth` físico). Por eso el ataque de cada tramo es algo
  más bajo que el del arco y la flecha del mismo nivel.

## La recarga activa (Gears of War)
- **R** (sin chat) o **Alt+R** (con chat) empieza a recargar. El servidor elige dónde cae la **zona blanca** (22 % de
  la barra, entre el 38 % y el 80 %) y, dentro, la **dorada** (6 %, +10 % de ancho por rango de Zona Dorada), y se
  las manda al cliente. Duración de la barra: pistolas 1,6 s, metralleta 2,2 s, rifle 2,4 s (Manos Rápidas la
  acorta).
- **Segundo R**: en la **dorada**, recarga al instante y **+20 % de daño** toda esa recámara (destello dorado 425,
  balas doradas en el HUD y misil 123); en la **blanca**, recarga al instante; **fuera**, el arma se **encasquilla
  2 s** (humo 426) y luego se llena. Sin segundo R, se llena sola al final de la barra.
- **El servidor manda** (opcode **138**): guarda la recarga con SU reloj. El cliente manda «C|ms» (ms desde que
  empezó su barra); el servidor lo acepta si está a ≤ 250 ms de lo que vio él y no viene «del futuro» (+80 ms).
  Si no es plausible, se juzga con el reloj del servidor, **nunca sale dorada** y queda en el log. Cuatro doradas
  seguidas clavadas al centro (≤ 4 ms) tampoco cuentan (bot).
- Mensajes: cliente «R» · «C|ms» · «P»; servidor «S|familia|balas|capacidad|dorada|estado» · «Z|familia|dur|blanca|blanca|dorada|dorada» ·
  «E|D/B/F/N/X|ms» · «N|motivo».
- **Recargar** (hechizo 385, palabras «recargar») hace lo mismo desde la barra de acción; la segunda vez se juzga con
  el reloj del servidor. **Recarga Veloz** (maestro, nivel 12) llena al instante.

### HUD (cliente, `modules/game_gunslinger`)
- **Recámara**: placa de hierro abajo al centro, sobre las barras, solo con un arma de fuego en las manos. A la
  izquierda la silueta del arma; una bala por hueco (cargada = latón con punta de plomo; gastada = contorno hueco;
  dorada = latón claro con un rombo); a la derecha la cuenta en cifras tabulares; debajo, el estado en una línea; la
  tecla R aparece cuando falta alguna bala. La placa cambia de canto: brasa vacía, rojo encasquillada.
- **Barra de recarga**: carril encima de la recámara con la zona blanca (baja) y la dorada (alta: sobresale por arriba
  y por abajo), la aguja y la tecla. Resultado debajo: «¡Recarga dorada!», «Recarga rápida», «¡Encasquillada! 2 s»
  con el carril rayado, o «Recargada».
- Todo se distingue por forma además de por color (PRODUCT.md). Pixel art propio: `arte/gunslinger/hud.py`.

### Pulido del 28-oct
- **Recámara dorada visible:** canto de la placa, balas y cuenta en oro saturado (#F0C24A, más que el latón), con un rombo y la línea «Recámara dorada: +20 % de daño».
- **Encasquillado claro:** un solo estado. La barra quita las zonas y la aguja, el carril se llena de rayado rojo que se vacía en los 2 s, y el texto dice cuánto falta («Encasquillada: 1,0 s»). La placa de la recámara pone el canto rojo.
- **Cargador de 30:** la metralleta es una fila de segmentos en grupos de 5, en vez de 2 filas de cartuchos. Con Tambor Grande llega a 42 y sigue cabiendo.
- **Aguja y zonas alineadas.** Las zonas y el rayado se anclan al carril, y otclient las pone dentro de su padding (4 px). La aguja se ancla a `pista.left`, sin padding, así que iba 4 px por detrás de las zonas: pulsar en los últimos 4 px de la franja blanca era fallo en el servidor y **encasquillaba**, y la dorada solo mide unos 13 px. Ahora la aguja suma ese padding. El rayado, que se salía 2 px del carril, usa las mismas coordenadas.
- **Maqueta sin cliente:** `python3 -I arte/gunslinger/maqueta_hud.py [carpeta]` ejecuta el `game_gunslinger.lua` real sobre widgets hechos con la OTUI, con la disposición de otclient, y dibuja cada estado con las imágenes y las fuentes del cliente. También comprueba:
  - que la aguja cae en el borde de cada zona en el instante en que el servidor la abre y la cierra;
  - que las balas no se salen de la placa;
  - que el rayado no se sale del carril.
- **Imágenes:** las 21 del módulo coinciden píxel a píxel con lo que genera `hud.py`.

![[OT-MMO/clases/capturas-gunslinger/hud-v2.png]]
![[OT-MMO/clases/capturas-gunslinger/barra-recarga-zoom.png]]
![[OT-MMO/clases/capturas-gunslinger/hud-piezas.png]]

### Crítica (Impeccable + Taste) sobre las capturas y lo que se cambió
- v1: la barra de recarga (284 px) y la recámara (236) tenían anchos distintos y se veían desalineadas: las dos a 284.
- La «R» de la tecla tenía la pata torcida (se leía como «K»): glifo nuevo.
- El resultado dorado repetía lo que ya decía la recámara («+20 % de daño»): ahora solo «¡Recarga dorada!».
- «R otra vez en la franja» → «Pulsa R en la franja».
- Queda: la silueta del arma es pequeña (22×14) y gris; el destello dorado de la barra es discreto (a propósito:
  «nada se mueve si no informa»). La metralleta en 2 filas de 15 se lee bien, pero con Tambor Grande llega a 42 (resuelto el 28-oct: una fila de segmentos).

![[OT-MMO/clases/capturas-gunslinger/hud-v1-antes-de-la-critica.png]]

## Habilidades (31 + Carrera del Forajido)
Ids 382-413 (cliente: `gamelib/spells.lua`, íconos 174-205). «Disparo» = % de un disparo entero con el arma que
empuña; los de disparo necesitan arma y balas.

| Id | Habilidad | Nv | Maná | Espera | Fuente | Qué hace |
|---|---|---|---|---|---|---|
| 382 | Disparo Rápido | 1 | 10 | 2 s | base | 140 % al objetivo (6 casillas). 1 bala. |
| 383 | Granada de Ceniza | 1 | 30 | 10 s | base | Fuego 3×3 sobre el objetivo: 8+2L a 15+3L. |
| 384 | Culatazo | 1 | 15 | 12 s | base | Al de al lado: 6+1,2L a 12+1,8L y aturde 1,5 s (jefes: frena). |
| 385 | Recargar | 1 | 0 | — | base | Como la tecla R. |
| 386 | Doble Tiro | 10 | 15 | 6 s | Pistolero · firma | 2 × 80 % al objetivo y 80 % a otro a 3 casillas. 3 balas. |
| 387 | Disparo de Precisión | 10 | 20 | 8 s | Tirador · firma, carga 1 s | 300 %, crítico seguro a 7+. 1 bala. |
| 388 | Barrido | 10 | 25 | 8 s | Ráfaga · firma | 90 % a cada enemigo a 3 casillas (hasta 6). 1 bala cada uno. |
| 389 | Bengala | 5 | 10 | 2 s | maestro 100 | Luz 10 min. |
| 390 | Tiro al Pie | 8 | 15 | 10 s | maestro 180 | 80 % y frena un 50 % 4 s. |
| 391 | Recarga Veloz | 12 | 20 | 30 s | maestro 300 | Llena la recámara al instante. |
| 392 | Voltereta | 15 | 15 | 12 s | maestro 400 | Ruedas hasta 3 casillas lejos del objetivo. |
| 393 | Cartucho Incendiario | 20 | 25 | 30 s | maestro 550 ✦ | Los 6 próximos disparos queman. |
| 394 | Carrera del Forajido | 20 | 40 | 2 s | maestro 420 | La Prisa del Gunslinger (+30 %, como la del Cazador). |
| 395 | Abanico | 25 | 30 | 8 s | maestro 450 | 100 % al objetivo y a los 2 más cercanos. |
| 396 | Gran Disparo Rápido | 30 | 15 | 2 s | maestro 600 | Sustituye a Disparo Rápido: 220 %. |
| 397 | Fuego de Supresión | 35 | 30 | 20 s | maestro 525 | 50 % a hasta 5 a 3 casillas y frena un 30 % 4 s. |
| 398 | Bomba de Humo | 40 | 40 | 30 s | maestro 800 ✦ | A 2 casillas: silencio y frena un 40 % 4 s. |
| 399 | Bala de Ceniza | 50 | 35 | 12 s | maestro 750 | Línea de 6: 160 % como fuego a cada enemigo. |
| 400 | Dinamita | 60 | 60 | 30 s | maestro 1200 ✦, carga 1,5 s | Fuego 3×3: 30+4L a 50+5L, aturde 1 s. |
| 401 | Lluvia de Plomo | 70 | 60 | 30 s | maestro 1050 | 3 oleadas: 60 % a cada enemigo a 2 del objetivo. |
| 402 | Ojo de la Fundición | 80 | 50 | 60 s | maestro 1200 | 15 s: +15 % de daño y +15 % de crítico. |
| 403 | Vaciar el Cargador | 90 | 40 | 25 s | maestro 1350 | Todas las balas que quedan, 70 % cada una. |
| 404 | Último Cartucho | 100 | 100 | 180 s | maestro 3000 ✦, carga 2 s | Línea de 9: 600 % y fuego a cada enemigo. |
| 405 | Danza de Balas | 10+ | 35 | 15 s | Pistolero · fila 4 | 80 % a cada enemigo a 4 casillas. |
| 406 | Gatillo Rápido | 10+ | 40 | 40 s | Pistolero · fila 5 | 8 s: las pistolas sueltan 3 disparos por ataque. |
| 407 | Duelo al Sol | 10+ | 60 | 90 s | Pistolero · fila 7 | 10 s: +40 % al objetivo y cada disparo devuelve la bala. |
| 408 | Tiro a la Rodilla | 10+ | 30 | 20 s | Tirador · fila 4 | 100 % e inmoviliza 3 s (jefes: frena). |
| 409 | Posición de Tirador | 10+ | 40 | 45 s | Tirador · fila 5 | 12 s quieto: +25 % y el crítico a distancia 2 casillas antes. |
| 410 | Bala del Faro | 10+ | 70 | 120 s | Tirador · fila 7, carga 2 s | Línea de 9: 400 % a cada enemigo. |
| 411 | Granada de Fragmentación | 10+ | 40 | 18 s | Ráfaga · fila 4 | Físico 3×3: 18+2,6L a 28+3,4L y sangrado. |
| 412 | Cortina de Plomo | 10+ | 50 | 40 s | Ráfaga · fila 5 | 6 s: cada segundo, 60 % a cada enemigo a 3. |
| 413 | Tormenta de Plomo | 10+ | 70 | 90 s | Ráfaga · fila 7 | 3 s: 20 disparos (50 %) repartidos, sin gastar balas. |

Precios: `clases/maestro_precios.lua` (los mismos que el Bardo por nivel; ✦ = de misión en el diseño, por oro como las
demás clases).

## Ramas y talentos (`tools/talentos/gunslinger.json`, 15 talentos y 57 rangos cada una; todos con efecto)
| Rama | Rol en el buscador | Firma | Activas (filas 4 / 5 / 7) |
|---|---|---|---|
| **Pistolero** | Daño | Doble Tiro | Danza de Balas · Gatillo Rápido · Duelo al Sol |
| **Tirador** | Daño | Disparo de Precisión | Tiro a la Rodilla · Posición de Tirador · Bala del Faro |
| **Ráfaga** | Daño | Barrido | Granada de Fragmentación · Cortina de Plomo · Tormenta de Plomo |

Dónde vive cada efecto: atributos (distancia, vida, maná) en `ATRIBUTOS` de `talentos/efectos.lua`; «recibes menos
daño» (Chaleco de Cuero, Hombros de Yunque) con la condición de defensa de `Talentos.aplicar`; Bala Expansiva en
`multCritico`; el resto en `clases/gunslinger.lua`: Desenfundar (primer disparo tras recargar), Rebote, Plomo Caliente,
Esquirlas, Ojo de Gatillo / Punto Débil / Lluvia Caliente (crítico por `Talentos.conCritico`), Cargador Ampliado /
Cerrojo Engrasado / Tambor Grande (capacidad), Manos Rápidas, Zona Dorada, Recarga en Caliente, Mira Larga, Paciencia,
Pistolero Nato / Francotirador / Plomo sin Fin, Gatillo Largo, Metralla, los multiplicadores de las firmas, Reflejos de
Duelo y Repliegue (`GunslingerDefensa`) y Furia de la Fundición (`GunslingerAlMatar`).

## Armas (`arte/gunslinger/armas.json`, ids 60140-60178)
13 tramos por familia (nivel 1, 8, 13, 20, 30, 40, 50, 60, 70, 80, 90, 98, 100), con el material de la región:
chispa/aprendiz/hojalata, bandido, Tierras Altas/pino, hueso/Rey Hueco, fango/juncos, niebla/campanas, vidrio,
corteza, micelio/esporas, viento, Ardamar, Portaascuas/Umbral y **Faro** (heroicas). Ataque 24 → 70, distancia +0 → +13.

![[OT-MMO/clases/capturas-gunslinger/comparacion-armas.png]]

## Aspectos
- Atuendos de clase: **Ciudadano**, **Pirata** (151/155, ahora sin premium) y **Pistolero/Pistolera** propios
  (2102/2103): sombrero de forajido, guardapolvo largo, bandolera, rifle a la espalda y funda en la cadera, compuestos
  sobre el Ciudadano de Tibia con máscara de colores, 4 direcciones, 8 pasos y pose montada.
- Proyectiles y efectos propios: bala 122 y bala dorada 123; fogonazo 423, impacto 424, recarga dorada 425,
  encasquillado 426.

- **v2 (27-oct, revisión a ×4 a pie y montado en War Bear junto al Pirata y al Ciudadano):** el sombrero era más
  ancho que el de cualquier atuendo de Tibia (ala ~18 px sobre una cabeza de ~10) y el rifle de la espalda, largo y
  en diagonal, salía de la silueta por la izquierda de espaldas y montado. Sombrero más pequeño (ala 7,2 × 3,0,
  copa 3,5) y rifle más corto (15) y casi vertical: queda dentro de la silueta. El sombrero sigue a la cabeza en los
  9 cuadros de las 4 direcciones, a pie y montado; nada flota ni se despega. Se rehace con
  `arte/gunslinger/fuente/rehacer.sh`. Limitación: el rifle solo se ve de espaldas (de frente y de lado lo tapa el cuerpo).

![[OT-MMO/clases/capturas-gunslinger/lamina-x4-reposo.png]]
![[OT-MMO/clases/capturas-gunslinger/atuendo-v1-v2.png]]
![[OT-MMO/clases/capturas-gunslinger/comparacion-atuendos.png]]
![[OT-MMO/clases/capturas-gunslinger/comparacion-caminar.png]]
![[OT-MMO/clases/capturas-gunslinger/crear-pistolero.png]]
![[OT-MMO/clases/capturas-gunslinger/retrato.png]]

## Lista de comprobación de paridad (con el Bardo)
| Qué tiene cada clase | Gunslinger | Dónde |
|---|---|---|
| Vocación, vida/maná, nombre en el login | ✅ 13 / clientid 8; VOCATIONS del login y de la web | `vocations.xml`, `docker-compose.yml`, `instalar.php` |
| Crear personaje (cliente y web) | ✅ ficha, ramas, habilidades iniciales, Pirata y Pistolero/a | `crearPersonaje.lua`, `cuentas.py`, `lib.php` |
| Kit inicial | ✅ cuero + las 3 armas de nivel 1 | `clases/gunslinger.lua` |
| Hechizos por nivel (base, maestro 5-100, firma, activas) | ✅ 4 + 16 (con la Prisa) + 3 + 9 | `clases/gunslinger.lua`, `prisa.lua` |
| Maestro de clase (Corvo) | ✅ 16 con precio (4 ✦ por oro, como las demás) | `maestro_precios.lua` |
| Misión de clase | ➖ ninguna clase la tiene todavía | |
| Libro de hechizos / íconos / barra | ✅ textos, 32 íconos (174-205), perfil de barra «Gunslinger» | `game_libro/datos.lua`, `spells.lua`, actionbar |
| Gimmick con HUD propio | ✅ recámara y recarga activa (R) | `game_gunslinger` |
| Talentos (3 ramas, 15 talentos, 7 filas con efecto) | ✅ | `tools/talentos/gunslinger.json`, `efectos.lua`, `gunslinger.lua` |
| Rol en el buscador y en las mecánicas de jefe | ✅ «D» en las tres ramas; `Combate.ROL`/`ROL_RAMA` | `buscador.lua`, `combate.lua` |
| Equipo de nivel por tipo de armadura | ✅ todo el cuero (semilla «3,12,13» + migración «gunslinger-cuero») | `generar-items.py`, `equipo.lua` |
| Armas por tramo | ✅ 39 armas, 13 tramos × 3 familias | `armas.json` |
| Botín de dungeons con Necesidad | ✅ en las 11: cuero del Cazador + el arma del tramo (familia de su rama), sin flechas, solo si hay un gunslinger | `botin_dados.lua` |
| Heroicas (índice 110) y Aurelia | ✅ cuero del Faro + pistolas/rifle/metralleta del Faro; Aurelia vende la de su rama | `heroicas/*.lua` |
| Crafteo «del Crisol» y de los tramos 20-90 | ✅ Pistolas/Rifle/Metralleta del Crisol (81-83) y las 3 armas de cada tramo (8 tramos) | `crafteo/crafteo.lua` |
| Recompensas de misiones | ✅ las del Cazador, con el arma cambiada por la del tramo | `misiones.lua` |
| Atuendos bloqueados por clase | ✅ Pirata (151/155, sin premium) y Pistolero/a propios (2102/2103) | `outfits.xml`, `apariencias.lua` |
| Monturas | ✅ «Montar» y la racial admiten al Gunslinger; pose montada en el atuendo propio | `monturas.lua`, `razas.lua` |
| Nombre de clase en grupo, HUD, vitales, objetivo, dungeon, PvP (letra P), maestro, libro, logros, panel de dungeons | ✅ (pistola 9×9 en el marco de grupo) | cliente, `logros.lua`, `dungeon_admin.lua` |
| Panel (clases y tipos de armadura) | ✅ clase 13 y cuero [3, 12, 13] | `equipo-reglas.ts`, `juego.ts` |
| Wiki y portada | ✅ wiki regenerada (19 habilidades + 3 ramas + la Prisa), selector de la portada | `generar-wiki.py`, `style.css`, `portada.php` |
| Retrato de la portada | ✅ `clase-gunslinger.png` (PixelLab) | `web/portada/tema/otmmo/arte/` |
| Créditos | ✅ sección «Gunslinger» | `CREDITOS.md`, `arte/gunslinger/pixellab.md` |
| Arnés de pruebas | ✅ «Qa Siete» = Gunslinger; `!qa gs`, `!qa balas`, `!qa recargaen`, `!qa vaciar`, `!qa llenar` | `probar-juego.sh`, sonda |
| Novedad en el launcher | ⏳ al publicar | `launcher/src/lib/api.ts` |

## Pruebas (Canary aislado, copia de `probar-juego.sh` con el proyecto `otmmo-juego-gunslinger`, 27-oct)
- Arranque limpio (sin errores de los scripts nuevos); migración «gunslinger-cuero» aplicada.
- Personaje nuevo: kit, atuendos (128, 151, 2102 en hombre), cuero sí / tela no, las 39 armas de su clase.
- Pistolas: 2 disparos por ataque, 12 balas, aviso de recámara vacía y el arma deja de disparar.
- Recarga: dorada (recámara dorada, más daño), blanca, fallo (encasquillada 2 s y luego llena), sin pulsar (se llena
  al final), tiempo «del futuro» (se juzga con el reloj del servidor → fallo, nunca dorada), y por el opcode 138 con el
  cliente de protocolo («R», «C|5» → fallo, «P» estado).
- Rifle: un disparo cada dos ataques, crítico seguro a 8 casillas. Metralleta: ráfagas de 5 y 4.
- Las 19 habilidades base y del maestro (Gran Disparo Rápido sustituye a Disparo Rápido), las 3 ramas con «!qt fijar
  rama todo» (firma y 3 activas cada una), Cargador Ampliado / Cerrojo / Tambor Grande (18 / 8 / 42 balas), Reflejos de
  Duelo (escudo de 308), Repliegue (Voltereta lista), Furia de la Fundición (balas al matar) y la escalera de botín por
  rama.
- Cliente (cliente web compilado antes, con los appearances nuevos en su FS): HUD en sus 8 estados, crear personaje
  con el Gunslinger y sus atuendos, armas y atuendos dibujados por el cliente.
- **No probado**: un cliente gráfico real conectado (la tecla R con teclado de verdad y la aguja a 60 fps con latencia
  real), Alt+R con el chat abierto, PvP, misiones y Aurelia con un gunslinger de verdad (solo por lectura de código).

## Decisiones a revisar
1. **Sin munición en la mochila**: recargar es gratis (la recámara es el límite). Si se quiere economía, cartuchos de
   pólvora de ceniza que venda la Fundición o se crafteen.
2. **Nombre «Gunslinger»** en inglés, como en el plan; las ramas en español.
3. Armas a dos manos (sin escudo) y daño de pólvora que **no frena la armadura**; ataque por tramo algo más bajo.
4. **Zonas aleatorias** en cada recarga (dentro de un margen): más «activo» y peor para los macros que una zona fija.
5. Con chat abierto la tecla es **Alt+R** (Ctrl+R recarga la página del navegador).
6. Balance: los números del rifle y de Tormenta de Plomo a nivel 100 con todo el árbol son altos; medir con jugadores.

## Pendiente
- Publicar: `build-web.sh` (cliente con `game_gunslinger`, appearances y hojas nuevas) y reiniciar el servidor
  **juntos**: si el servidor manda los efectos 423-426 o los misiles 122-123 a un cliente viejo, el cliente descarta el
  paquete. El servicio de cuentas (`cuentas.py`) también hay que reiniciarlo para crear gunslingers desde la web.

## Archivos
Servidor: `server/scripts/clases/gunslinger.lua` (todo), `vocations.xml`, `outfits.xml`, `clases/prisa.lua`,
`clases/maestro_precios.lua`, `talentos/{datos,efectos,talentos}.lua`, `equipo/equipo.lua` (migración),
`equipo/semilla.lua` + `xml/items.xml` (generados), `botin_dados.lua`, `misiones/misiones.lua`,
`heroicas/{heroicas,vendedor}.lua`, `crafteo/crafteo.lua`, `buscador.lua`, `combate/combate.lua`, `apariencias.lua`,
`talkactions/clase.lua`, `monturas`, `razas`, `logros`, `dungeon_admin.lua`, `cuentas/cuentas.py`,
`deploy/docker-compose.yml`, appearances (`server/canary`). Herramientas: `scripts/generar-items.py`,
`scripts/generar-talentos.py`, `scripts/generar-wiki.py`, `scripts/arte_propio.py`, `arte/iconos-habilidades/desde_tibia.py`,
arnés (`probar-juego.sh`: «Qa Siete»; sonda). Arte: `arte/gunslinger/` (armas, atuendos, efectos, misiles, `hud.py`,
`fuente/`, `pixellab.md`).
Cliente: `modules/game_gunslinger` (nuevo), `gamelib/spells.lua`, `game_libro/datos.lua`, crear personaje,
`translateVocation` y nombres de clase, perfil de barra, `icons-vocations.png`, tiras de íconos de hechizos.
Web y panel: `lib.php`, `portada.php`, `wiki.php`, `style.css`, `wiki.json`, `instalar.php`; panel `equipo-reglas.ts` y
`juego.ts`.
