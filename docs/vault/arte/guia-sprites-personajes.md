# Guía: atuendos de personaje nuevos con PixelLab, al estilo de Tibia (27-oct-2026)

Investigación, no implementación. Objetivo: que un atuendo nuevo (como el Trovador o el Pistolero) salga **a la
primera** con el formato exacto del cliente (OTClient con assets de Tibia 15.25) y parecido a los atuendos de Tibia.

Qué salió mal antes y por qué (medido sobre `arte/bardo/atuendos/trovador` y `arte/gunslinger/atuendos/pistolero`):

| Atuendo | Medida | Tibia (Cazador 129, Pirata 151, Noble 132) |
|---|---|---|
| Trovador | sombrero de **20-24 px** de ancho que sube **4-5 px** por encima de la casilla de 32; pluma de 15 px en curva (se leía como garfio); laúd de 13 px tapado por el cuerpo | sombreros/capuchas de **10-15 px** de ancho (cabeza + 2-4 px); lo más alto de la figura sube **0-3 px** sobre la caja de la cabeza |
| Pistolero | sombrero de **16 px** que sube **3-4 px**; rifle de 21 px de largo que sale 8-10 px de la silueta | objetos a la espalda dentro de la caja del cuerpo, asoman ≤ 4-5 px (carcaj del Cazador); solo el bastón del Bufón 273 sale ~10 px, y ese atuendo tiene `displacement` 5 en vez de 8 |

Es decir: **los accesorios eran 1,5-2 veces más grandes que cualquier accesorio real de Tibia** y se dibujaron por
fórmula (elipses/3D proyectado) sin comparar lado a lado a 1×. La guía corrige las dos cosas: números máximos y un
flujo donde PixelLab dibuja el accesorio *sobre el cuerpo real* y luego se mide antes de propagar.

Láminas de apoyo en `OT-MMO/arte/guia-sprites/` (ampliadas ×6, rejilla de 32 px).

---

## 1. Formato exacto de un atuendo en este cliente

Fuentes: `scripts/anadir-criaturas.py`, `scripts/arte_propio.py`, `arte/bardo/exportar_atuendo.py`,
`client/otclient/src/protobuf/appearances.proto`, `client/otclient/src/client/thingtype.cpp` (líneas 298, 597, 801,
866-877) y `outfit.cpp` (`Outfit::getColor`); medidas tomadas de los atuendos 128, 136, 129, 151, 155, 132 y 273
exportados con `exportar_atuendo.py` (script de medida: `medir.py`, en el scratchpad de esta sesión).

### 1.1 Lienzo, ancla y desplazamiento

![[OT-MMO/arte/guia-sprites/01-formato-ciudadano.png]]

- **Sprite de 64×64** (`spritetype` 3 del catálogo; hojas BMP de 384×384 = 6×6 sprites). Equivale a 2×2 casillas de
  32. El personaje vive en la **casilla inferior derecha** (x 32-63, y 32-63). El Ciudadano 128 ocupa exactamente
  32×32; Cazador y Pirata se salen 1-2 px por arriba o por la izquierda (33×34); el Bufón, el más grande de los
  medidos, ocupa 43×38 desde (21, 26). Regla: **nada por encima de y=29 ni a la izquierda de x=29** salvo en
  cuadros puntuales; lo normal es 32×32 justo.
- **Ancla**: la esquina inferior derecha del sprite = esquina inferior derecha de la casilla del mapa. El cliente
  dibuja en `dest − displacement − (tamaño−1)·32` (`thingtype.cpp:801`): un sprite de 2×2 se pinta 32 px arriba y a
  la izquierda de la casilla, y además se corre **8 px arriba y 8 a la izquierda** por el `displacement` (flag 26
  `shift`, `{x:8, y:8}` en 128/129/136; el Bufón usa `{5,5}`). Por eso los pies del Ciudadano, que están en y 56-63
  del sprite, se ven 8 px por encima del borde inferior de la casilla. Al copiar la estructura del Ciudadano con
  `renumerar()` se hereda ese `8,8`: **no hay que compensarlo en el dibujo**.
- **Caja de la cabeza** (amarillo de la máscara) en reposo: esquina superior izquierda en **(33, 32)** mirando al
  sur, (33, 32) al norte, (32, 33) al este y (32, 33) al oeste (Ciudadano). Todo accesorio de cabeza se ancla a esa
  caja, por cuadro, como ya hacen `componer.py` y `pistolero.py`.

### 1.2 La perspectiva oblicua («la figura inclinada»)

Tibia no es top-down ni isométrico: es una **proyección oblicua** donde la vertical del mundo se va hacia
arriba-izquierda. Medido sobre el Ciudadano S en reposo: centro de la cabeza en (38, 36) y centro de los pies en
(56.5, 60) → el eje del cuerpo corre 19 px a la derecha por cada 24 px hacia abajo: **≈ 38° respecto de la vertical de
la pantalla**, siempre hacia abajo-derecha. Las constantes que ya usa el repo (`bardo3d.py`, `pistolero.py`) lo
reproducen bien:

```
EX = (1.00,  0.00)   # x del mundo (este)            → derecha
EY = (0.35,  0.60)   # y del mundo (sur)             → abajo, algo a la derecha
EZ = (-0.65, -0.85)  # z del mundo (arriba)          → arriba-izquierda (~37.4°)
LUZ = (-0.55, 0.15, 1.0) normalizado  # luz desde arriba-izquierda-delante
```

Consecuencias prácticas:
- Un **sombrero** se dibuja como un disco visto desde arriba-delante (elipse de relación ≈ 2,4:1), apoyado en la
  **mitad superior** de la caja amarilla, con la copa subiendo hacia arriba-izquierda (1 px a la izquierda por cada 2
  de alto). Nunca «flota»: el ala toca el pelo.
- Un **objeto a la espalda** no se ve de frente (S) más que como un borde que asoma por el hombro derecho de pantalla
  (el carcaj del Cazador); se ve entero de espaldas (N) y de perfil (E/O) sobre el lado de la espalda:
  mirando al **este la espalda queda a la izquierda** de la figura; mirando al **oeste, a la derecha**.
- **El mismo ángulo en las 4 direcciones**: la cámara no gira, gira el personaje. La cabeza siempre está arriba-
  izquierda de los pies, mire a donde mire (lámina 02).

### 1.3 Direcciones, cuadros, montado, addons, capas

![[OT-MMO/arte/guia-sprites/02-direcciones-y-montado.png]]
![[OT-MMO/arte/guia-sprites/03-pasos-caminar-S.png]]

Estructura del Ciudadano (la que copia `arte_propio.py` para los atuendos propios), del protobuf `SpriteInfo`:

| Campo | Valor | Significado |
|---|---|---|
| `pattern_width` | 4 | direcciones, índice x: **0 = N, 1 = E, 2 = S, 3 = O** (orden `Otc::North..West`) |
| `pattern_height` | 3 | y = 0 base, 1 = addon 1, 2 = addon 2 (el Ciudadano los tiene vacíos; los propios se rellenan con 64×64 transparente) |
| `pattern_depth` | 2 | z = 0 a pie, **z = 1 montado** |
| `layers` | 2 | capa 0 = color base, **capa 1 = máscara de colores** |
| grupo 0 (`idle`) | 1 cuadro | reposo |
| grupo 1 (`walking`) | 8 cuadros | pasos; `sprite_phase` 300/300 ms cada uno (el cliente los acelera según la velocidad real) |
| `bounding_square` | 46 (128), 35 (129), 57 (273) | radio aproximado del contenido; se hereda de la base |

Orden de los `sprite_id` (de fuera a dentro): **cuadro → z → y → x → capa**. Total 9 × 2 × 3 × 4 × 2 = 432 sprites
por atuendo (los addons vacíos se deduplican en una sola imagen).

- **Pasos de caminar**: la figura entera **oscila 1 px por la diagonal** (arriba-izquierda / abajo-derecha), no solo
  las piernas. Esquina de la caja de la cabeza (S) por cuadro: reposo (33,32) · 1 (33,32) · 2 (32,31) · 3 (33,32)
  · 4 (34,33) · 5 (33,32) · 6 (32,31) · 7 (33,32) · 8 (34,33). Cualquier accesorio debe seguir ese vaivén
  **anclándose a la caja amarilla de cada cuadro**, nunca a coordenadas fijas.
- **Pose montada** (z = 1): el jinete se redibuja sentado y **se desplaza hacia arriba-izquierda** para quedar sobre
  la montura (que es otro atuendo dibujado debajo con su propio `displacement`). Cajas del Ciudadano montado en
  reposo: N x22-54 y24-48 · E x15-43 y26-56 · **S x26-56 y15-43** · O x24-48 y22-54 (a pie: x32-63 y32-63). Las
  piernas se doblan, el torso se acorta: un abrigo largo o un objeto colgando de la cintura **tienen que recortarse**
  en esta pose (el guardapolvo del Pistolero ya lo hace). No inventar la pose montada: tomarla de la base y
  volver a pegar los accesorios anclados a la cabeza.
- **Addons**: en Tibia son capas opcionales (y = 1, y = 2) que se dibujan encima de la base con su propia máscara.
  Nuestros atuendos propios no los usan (`arte_propio.py` pone imágenes vacías); si algún día un accesorio quiere
  ser opcional, va ahí y no en la base.

### 1.4 Máscara de colores (capa 1)

Colores **exactos**, sin antialias, alfa 0 o 255:

| Color RGB | Zona | Qué tiñe el jugador |
|---|---|---|
| `(255, 255, 0)` amarillo | cabeza = **pelo** (y gorro/sombrero si se quiere teñible) | color de cabeza |
| `(255, 0, 0)` rojo | cuerpo: torso, mangas, capa corta | color de cuerpo |
| `(0, 255, 0)` verde | piernas | color de piernas |
| `(0, 0, 255)` azul | pies | color de pies |
| alfa 0 | **sin teñir**: cara y manos (piel), cuero, metal, madera, plumas, cuerdas | conserva su color de la capa 0 |

Cómo lo pinta el cliente (`thingtype.cpp:866-877`): con `layers ≥ 2` en criaturas construye **5 texturas** (base,
rojo, verde, azul, amarillo); cada píxel de máscara **multiplica el gris de la base** por el color elegido en el
atuendo (`Outfit::getColor`: tabla HSI de 133 colores = 19 tonos × 7 filas de saturación/intensidad). Por eso:

- Lo que lleve máscara en la capa 0 **debe estar en escala de grises** (el Ciudadano S tiene 14 colores: 8 grises
  48-68-95-128-161-189-218-242, 3 tonos de piel y 2 de contorno). Un gris claro da el color puro; uno oscuro, su
  sombra. Si se deja color en la base, el tinte sale sucio.
- Lo que **no** lleve máscara se ve tal cual: ahí va el color propio del accesorio (madera del laúd, latón, cuero).
- La máscara es **píxel a píxel la misma silueta** que la base: un píxel opaco en la base sin máscara = color fijo;
  un píxel de máscara sin base = no se ve. Ejemplo medido: 64 de los 539 píxeles del Ciudadano S van sin máscara
  (cara, manos, contorno de la cara).
- Las hojas se escriben como BMP BGRA con magenta transparente y `alfa < 128 = transparente` (`hoja_bmp`): **no hay
  semitransparencia**; binarizar el alfa antes de integrar.

![[OT-MMO/arte/guia-sprites/06-paleta-ciudadano-S.png]]

### 1.5 Sombreado y contorno

- **Luz arriba-izquierda** (vector de arriba). Tonos: 3-5 por material; en lo teñible, grises de la rampa del
  Ciudadano (8 pasos); en lo no teñible, rampas cortas (madera 4, cuero 4, metal 4, pluma 3).
- **Contorno de 1 px** por fuera de la silueta, casi negro: `(6, 2, 1)` y `(28, 15, 8)` en el Ciudadano; muchos
  atuendos usan negro o `(16,16,16)`. **Forma parte de la silueta** (está dentro de los 32×32), no es un halo. Las
  líneas interiores (entre brazo y torso, pliegues) van en el tono más oscuro de la rampa, no en negro.
- El contorno del accesorio y el del cuerpo **se funden**: donde el laúd cruza el cuerpo, el canto del cuerpo pasa a
  contorno (lo hace `colgar_laud` en `v3/pixel.py`).

### 1.6 Proporciones en píxeles (Ciudadano 128, S, reposo)

| Parte | Caja | Nota |
|---|---|---|
| cabeza (amarillo = pelo) | 11×9 desde (33,32) | con la cara, ~11×12. Centro ≈ (38, 36) |
| torso + brazos (rojo) | 26×16 desde (32,37) | el torso real mide ~10 px de ancho perpendicular al eje; los 26 incluyen la inclinación y los brazos |
| piernas (verde) | 19×12 desde (44,48) | |
| pies (azul) | 14×8 desde (50,56) | |
| figura entera | 32×32 | cabeza ≈ 1/3 del alto: proporción «3 cabezas» (chibi) |
| Ciudadana 136 | cabeza 13×11; pelo largo que en N/O ocupa 24×17 | la cara es 2 px más ancha; mismo cuerpo |

**Máximos para accesorios** (sacados de los atuendos reales, lámina 04):

| Accesorio | Máximo real medido | Regla para los nuestros |
|---|---|---|
| sombrero / capucha / gorro | ancho 13-15 px (cabeza 11 + 2-4); sube 0-3 px sobre la caja amarilla (Bufón: 4-6, y compensa con `displacement` 5) | **ala ≤ 15 px**, copa ≤ 5 px de alto, lo más alto ≤ 3 px por encima de la caja amarilla; el ala pisa la mitad alta de la cabeza |
| pluma / adorno | 4-6 px, pegado a la copa | ≤ 6 px, nace en la cinta, no se separa del sombrero |
| objeto a la espalda (carcaj, laúd, rifle) | dentro de la caja roja; asoma ≤ 4-5 px por un hombro | **alto ≤ 12 px, ancho ≤ 6**; en S solo asoma el borde; entero en N; en E/O por el lado de la espalda |
| capa corta / cuello | sobre el rojo, sin salir de la silueta | se tiñe con el cuerpo (máscara roja) |
| correa / bandolera | 1 px de ancho en diagonal sobre el pecho | sin máscara, cuero oscuro |
| abrigo largo / faldones | sustituye el verde por rojo en los muslos | montado se recorta |
| nada | nunca | **nada sale de 32×32 en reposo** salvo ≤ 2 px en cuadros concretos; nunca más allá de (29, 29) |

![[OT-MMO/arte/guia-sprites/04-sombreros-y-espalda-tibia.png]]
![[OT-MMO/arte/guia-sprites/05-comparacion-propios.png]]

---

## 2. Qué puede y qué no puede hacer PixelLab para esto

Cuenta Tier 1 (Pixel Apprentice). Pruebas de esta sesión: **52 generaciones** (910 → 858), 9 llamadas. Resultados en
el scratchpad `guia-sprites/pixellab/` y en las láminas 07-10.

### 2.1 Resumen de herramientas (documentación + prueba)

| Herramienta | Lienzo / vistas | Coste | Qué hace con nuestro caso | Veredicto |
|---|---|---|---|---|
| `create_character` **standard**, `view="oblique"` (beta) | 4 direcciones, ≤128 px, canvas = tamaño × 1,4 (32 → 48×48) | 1 | **Sí inclina** como Tibia (cabeza arriba-izquierda), pero a 32 px el resultado es ilegible: figura tumbada, sombrero irreconocible, sin laúd (lámina 07) | descartado |
| `create_character` standard / pro / v3, `view="low top-down"` | 4 u 8 dir., 16-256 px | 1 / 10-25 / 2-9 | Personaje legible y bonito, **pero de pie, vertical**: no es la proyección de Tibia. Sombrero de 16 px sobre cabeza de 10 (proporción de otro juego) | solo como boceto |
| `create_character` v3 con `reference_image` = sprite de Tibia (S) | rota tu sprite a 4/8 dir. | 1-2 | Conserva el S píxel a píxel (0 cambios), pero **interpreta la inclinación como ángulo de cámara**: el N sale visto desde arriba, el E/O con otra perspectiva y fuera de la casilla (lámina 08). Las direcciones de Tibia no se pueden derivar así | descartado |
| `animate_character` plantilla `walking-8-frames` | 8 cuadros exactos, 4 dir., 1 gen/dir. | 4 | Funciona (lámina 09) pero sobre el personaje vertical; el ciclo no tiene el vaivén diagonal de Tibia. v3/pixminimax: 4-16 cuadros a elección, 1-2 gen/dir a 64 px | no sirve para Tibia; los pasos vienen de la base |
| `edit_image` (texto), 4 cuadros a la vez | ≤64 px: 16 cuadros por llamada; ≤80: 9; ≤128: 4 | 10 | Pone sombrero y laúd **coherentes entre direcciones**, pero **redibuja el cuerpo** (937 px cambiados de 539 opacos; 28-33 colores) y es inconsistente (el laúd falta en S). Se pierde la máscara | solo boceto de diseño |
| `inpaint_image` (máscara rectangular) | 32-512 px; coste por imagen entera | 10 | **Lo mejor**: fuera de la máscara 0 píxeles tocados; el sombrero sale en estilo Tibia, inclinado, apoyado en la cabeza, con luz correcta (lámina 07/08). Defectos: ancho 18-26 px (hay que reducirlo), 28 colores (hay que cuantizar), rellena toda la caja de la máscara | **recomendado** |
| `inpaint_image_pro_flash` | 32-256 px | **5** | Igual de limpio (139 px cambiados), sombrero **más pequeño (≈13 px, tamaño Tibia)**, 19 colores. Sin paleta ni `max_colors` | **recomendado, probar primero** |
| `inpaint_image` para objeto a la espalda (E) | — | 10 | Dibuja un laúd legible pero **lo pone en el pecho**: no sabe que de perfil la espalda queda al lado contrario. Hay que acotar la máscara al lado de la espalda y decirlo en el texto | útil con máscara estrecha |
| `transfer_outfit` (referencia = cuadro con sombrero; 8 pasos de Tibia) | 32-64 px: 15 cuadros | 10 | Sombrero coherente en los 8 pasos, **pero redibuja el cuerpo** (≈640 px cambiados, 37-39 colores): se pierde la máscara y los grises (lámina 10) | no para propagar; sí para ver el diseño en movimiento |
| `create_image_pixflux` con `init_image` | 16-400 px; `color_image` fuerza paleta | 1 | img2img global: no preserva píxeles | no |
| `create_image_pro` / `pro_flash` con `style_image` | 32×32 | 5-10 | Ya usado con éxito para **íconos** de instrumentos y armas (64 candidatos por llamada). No para atuendos | para objetos |
| `pixelart_workbench` | cualquier | gratis | edición píxel a píxel por línea de comandos (cuantizar, contorno, mover) | útil como herramienta de retoque |

### 2.2 Lo que PixelLab NO puede hacer (comprobado)

1. **No genera la proyección oblicua de Tibia** de forma útil: `oblique` es beta, solo modo estándar, 4 direcciones,
   y a 32 px sale ilegible. `low top-down` es vertical.
2. **No rota un sprite de Tibia a las otras direcciones**: v3 lee la inclinación como cámara y produce otra
   perspectiva por dirección.
3. **No edita 36 cuadros a la vez preservando píxeles**: `edit_image` (máx. 16 por llamada a 64 px) y
   `transfer_outfit` redibujan el cuerpo; solo `inpaint` preserva, y es **una imagen por llamada** (10 o 5 gen.).
   Inpaintar 36 cuadros × 2 (montado) × 4 direcciones no tiene sentido: 288 cuadros → 1.440-2.880 generaciones.
4. **No controla paleta ni número de colores en inpaint/edit** (`palette`/`max_colors` solo en v3, pro, pro_flash
   create y transfer_outfit). Siempre hay que cuantizar después.
5. **No pinta la máscara de colores** ni sabe qué es teñible: eso se pinta por regla (ver §3.4).
6. **No respeta un tamaño máximo**: rellena la caja de la máscara entera. La máscara de inpaint debe ser **justo del
   tamaño máximo permitido** (p. ej. 16×9 para un sombrero), no generosa.
7. No distingue espalda/pecho en las vistas de perfil de Tibia: hay que acotar la máscara al lado correcto.

---

## 3. Proceso recomendado

### 3.1 Los tres enfoques comparados

| Enfoque | Qué hace | A favor | En contra | Coste PixelLab |
|---|---|---|---|---|
| **A. Personaje completo con PixelLab y adaptarlo** | `create_character` (4 dir.) + `walking-8-frames`, luego inclinar/escalar a mano | un solo personaje coherente; animación gratis | perspectiva equivocada (vertical) o ilegible (oblicua); proporciones de otro juego; hay que **redibujar** las 36 imágenes para inclinarlas y pintar la máscara desde cero; montado imposible | 5-40 + mucho retoque |
| **B. PixelLab solo para los accesorios sobre el cuerpo de Tibia** | inpaint por dirección sobre el reposo del Ciudadano/Ciudadana; extraer la capa del accesorio (diferencia con el original); limpiar y medir; **propagar por script** a los 8 pasos y a montado anclando a la caja de la cabeza/cuerpo | cuerpo, pasos, montado y máscara **ya son de Tibia**; el accesorio nace en el estilo, la luz y la inclinación correctos; medible antes de propagar | 4-8 llamadas de inpaint por atuendo (20-80 gen.); cuantizar y reducir a mano; la propagación es la de `componer.py` (ya existe) | 20-80 |
| **C. A mano o por script, PixelLab solo como boceto** | `edit_image` sobre las 4 direcciones (10 gen.) para ver el diseño; dibujar píxel a píxel con reglas (`v3/pixel.py`) | control total; es lo que ya se hizo | **es lo que falló**: sin referencia visual el sombrero salió el doble de grande; las fórmulas geométricas no «leen» a 1× | 0-10 |

**Recomendación: B**, con el boceto de C solo si el diseño no está claro. Razones: (1) la base de Tibia resuelve de
golpe lo más difícil (perspectiva, pasos, montado, máscara); (2) el inpaint demostró que respeta el estilo y la
luz y no toca nada fuera de la máscara; (3) la máscara de inpaint **es** el límite de tamaño, así que el accesorio
no puede salir grande si la máscara es pequeña; (4) la propagación por script ya existe y funciona (`componer.py`,
`pistolero.py`): solo cambia de dónde sale el dibujo del accesorio (de PixelLab, no de una elipse).

### 3.2 Paso a paso (enfoque B)

```
0. Exportar la base:   python3 -I arte/bardo/exportar_atuendo.py 128 /tmp/x/128   (y 136 para la versión femenina)
                       → base.png, mascara.png, montado.png, montado_mascara.png (576×256: 9 columnas × 4 filas N,E,S,O)
1. Cortar los 4 reposos (columna 0) a 64×64 y subirlos:  get_upload_url → curl -F file=@ciud_S.png → upload:<id>
2. Por accesorio y dirección: inpaint_image_pro_flash (5 gen.) con máscara DEL TAMAÑO MÁXIMO PERMITIDO (tabla §1.6)
   y el prompt de §4. Si no convence, repetir con otro seed o con inpaint_image (10 gen.). Máximo 2 intentos por
   dirección; a la tercera, retocar a mano con pixelart_workbench.
3. Extraer la capa: accesorio = píxeles donde resultado ≠ original (dentro de la máscara). Guardar como PNG 64×64
   transparente por dirección: acc_<nombre>_<N|E|S|O>.png. Anotar su desplazamiento respecto a la esquina de la
   caja amarilla (o roja, si es de espalda) de ese cuadro.
4. Posproceso obligatorio (§3.4): alfa 0/255, cuantizar, contorno 1 px, medir contra los máximos, pintar máscara.
5. Propagar: para cada lámina (base y montado) y cada uno de los 9 cuadros × 4 direcciones, pegar la capa del
   accesorio en (esquina de la caja amarilla del cuadro + desplazamiento anotado). Orden de capas: objeto de espalda
   DETRÁS del cuerpo en S/E/O (solo píxeles transparentes) y DELANTE en N; sombrero y pluma siempre delante.
   Montado: mismo ancla (la cabeza se mueve con el jinete); recortar lo que cuelgue bajo la cintura.
6. Comprobación (§4.2) y lámina lado a lado con el Ciudadano y con el Cazador/Pirata a 1× y a 4×.
7. Integrar: carpeta arte/<clase>/atuendos/<nombre>/{base,mascara,montado,montado_mascara}.png (576×256), entrada en
   ATUENDOS/ATUENDOS_G de scripts/arte_propio.py (id nuevo ≥ 2104, base 128 o 136), y
   python3 -I scripts/anadir-criaturas.py  → reiniciar servidor + build-web.sh. Registrar en CREDITOS.md y en
   arte/<clase>/pixellab.md (generaciones gastadas).
```

### 3.3 Dónde poner la máscara de inpaint (Ciudadano, reposo; en píxeles del 64×64)

| Accesorio | S | N | E | O |
|---|---|---|---|---|
| sombrero (16×9) | x 30-45, y 28-36 | x 30-45, y 28-36 | x 29-44, y 29-37 | x 30-45, y 29-37 |
| objeto a la espalda (8×13) | asoma por el hombro: x 44-51, y 33-45 (detrás) | entero: x 36-43, y 36-48 | lado de la espalda = izquierda: x 33-40, y 36-48 | lado de la espalda = derecha: x 45-52, y 36-48 |
| bandolera / correa | dibujar por script (1 px) | — | — | — |

Las cajas son el máximo de §1.6 más 1 px de contorno; con cabeza en (33,32) el ala de 15 px cabe en x 30-45. Si el
resultado toca los cuatro bordes de la máscara, es que quería ser más grande: **no ampliar la máscara**, pedir
«smaller» en el prompt o repetir.

### 3.4 Posproceso obligatorio (por script, Pillow)

1. **Alfa**: `a = 255 if a >= 128 else 0`. Sin semitransparencias.
2. **Cuantizar**: lo teñible a la rampa de grises del Ciudadano `[48, 68, 95, 128, 161, 189, 218, 242]` (el gris
   más cercano por luminancia); lo no teñible a una rampa de 3-4 tonos del material (madera, cuero, latón, pluma);
   contorno a `(6, 2, 1)` o `(28, 15, 8)`. Objetivo: **≤ 6 colores nuevos por accesorio**.
3. **Contorno de 1 px**: todo píxel transparente con un vecino opaco (4-conexo) pasa a contorno **solo si no es
   interior al cuerpo**; donde el accesorio cruza el cuerpo, el canto del cuerpo pasa a contorno (lo hace
   `colgar_laud`). Nunca doble contorno (dos píxeles oscuros seguidos hacia fuera).
4. **Medir** contra §1.6 antes de seguir: caja del accesorio, cuánto sube sobre la caja amarilla, cuánto sale de la
   silueta del cuerpo. Si se pasa, reducir con `Image.BOX` (como `laud_tibia(alto)`) o recortar a mano.
5. **Máscara de colores**: píxel a píxel con la misma silueta que la base. Sombrero/gorro/capucha teñible →
   amarillo; capa corta, cuello, faldones → rojo; piel, cuero, madera, metal, pluma, cuerda → sin máscara. Cinta del
   sombrero sin máscara (separa el sombrero del pelo, que llevan el mismo color).
6. **Cortar en sprites**: no hace falta hacerlo a mano. `arte_propio.py` corta las láminas de 576×256 en celdas de
   64×64 y las ordena (cuadro, z, y, x, capa); las hojas de 384×384 y el catálogo los escribe `anadir-criaturas.py`.
   Si alguna vez hiciera falta la rejilla de 32 (objetos), `spritetype` 0 = 32×32, 1 = 32×64, 2 = 64×32, 3 = 64×64,
   siempre pegados a la esquina inferior derecha del 64×64.
7. **Montado**: misma capa de accesorio, anclada a la caja amarilla del cuadro montado; recortar lo que quede bajo
   la caja roja (faldones, fundas).

---

## 4. Plantilla de prompt y parámetros, y lista de comprobación

### 4.1 Prompt para `inpaint_image_pro_flash` / `inpaint_image` (copiar y rellenar)

```
image_url:   upload:<id del reposo del Ciudadano/Ciudadana en esa dirección, 64×64>
mask:        (ver tabla 3.3; nunca más grande que el máximo de 1.6)
seed:        <fijar uno y anotarlo; cambiarlo solo para repetir>
no_background: (sin tocar: el sprite ya es transparente)
description:
  "<ACCESORIO> on the character's <head | back | chest>, drawn in the exact same pixel-art style as the sprite:
   Tibia-style oblique view (the figure leans down-right, light from the top-left), 1px dark outline,
   flat 3-4 tone shading, <COLOR: plain mid grey (it will be tinted) | natural wood / leather / brass>,
   SMALL: at most <W>x<H> pixels, resting on <the top half of the head | the upper back behind the shoulder>,
   touching the <hair | shoulder>, nothing floating, no extra items, no background."
```

Ejemplos:
- Sombrero (S): `wide-brimmed felt hat with a short red feather on the character's head, drawn in the exact same pixel-art style as the sprite: Tibia-style oblique view (the figure leans down-right, light from the top-left), 1px dark outline, flat 3-4 tone shading, plain mid grey (it will be tinted), SMALL: at most 15x8 pixels, brim resting on the top half of the head touching the hair, the feather short and attached to the hat band, nothing floating, no extra items, no background.`
- Laúd (E, espalda a la izquierda): `small wooden lute hanging on the character's back, which is the LEFT side of the figure in this side view, neck pointing up-left over the shoulder, same pixel-art style as the sprite, 1px dark outline, 3 wood tones, at most 7x12 pixels, partly hidden behind the body, no strap, no background.`

Parámetros que **no** usar para esto: `edit_image` para el resultado final, `transfer_outfit` para propagar,
`create_character` en cualquier modo para el cuerpo. Sí usar `edit_image` (4 cuadros, 10 gen.) **una sola vez** al
principio si hace falta decidir el diseño, y `create_image_pro` con `style_image` para íconos de objetos.

### 4.2 Lista de comprobación antes de integrar un atuendo

Medir por script sobre las láminas finales (base/mascara/montado/montado_mascara, 576×256); ningún punto es
«a ojo».

- [ ] **Tamaño**: en reposo, nada fuera de x 29-63 / y 29-63; en ningún cuadro más allá de (28, 28). Alfa solo 0/255.
- [ ] **Sombrero**: ancho ≤ 15 px; lo más alto ≤ 3 px por encima de la caja amarilla original; el ala **toca** el pelo
      (ningún píxel transparente entre ala y cabeza en la columna central); copa inclinada hacia arriba-izquierda.
- [ ] **Adornos** (pluma, cinta): ≤ 6 px, pegados al sombrero; sin curvas que se lean como gancho a 1×.
- [ ] **Objeto a la espalda**: ≤ 12 px de alto; en S solo asoma por un hombro; en E/O en el lado de la espalda
      (E = izquierda, O = derecha); en N entero y por delante del cuerpo; nunca atraviesa la cabeza.
- [ ] **Nada flota**: cada componente conexo del accesorio toca el cuerpo o a otro componente del accesorio.
- [ ] **Colores**: ≤ 6 nuevos por accesorio; lo teñible en la rampa de grises; contorno en `(6,2,1)`/`(28,15,8)`;
      sin píxeles sueltos de un color único.
- [ ] **Contorno**: 1 px, continuo, sin doble línea; el cruce accesorio/cuerpo tiene canto.
- [ ] **Máscara**: solo 4 colores exactos + alfa 0; misma silueta que la base (ningún píxel opaco de máscara sin base
      ni al revés salvo lo no teñible); el sombrero teñible es amarillo, la cinta no.
- [ ] **Pasos**: el accesorio sigue el vaivén diagonal (esquina de la caja amarilla por cuadro); comprobar que en los
      9 cuadros el desplazamiento accesorio–cabeza es idéntico.
- [ ] **Montado**: el accesorio está anclado a la cabeza montada; nada bajo la cintura; cabe en la caja montada de la
      base (S x26-56 y15-43, etc.).
- [ ] **Lectura a 1×**: lámina con el atuendo nuevo a tamaño real junto al Ciudadano, Cazador y Pirata; se reconoce
      el accesorio a 1× sin ampliar. Y a 4× sin «ruido» (píxeles de colores intermedios).
- [ ] **Lado a lado con Tibia**: mismas cuatro direcciones, mismo cuadro, misma fila; la silueta del nuevo no es más
      grande que la del Pirata (33×34).
- [ ] **In-game**: `--comprobar` de `anadir-criaturas.py`, reinicio, verlo andar en las 4 direcciones, montado y con
      los 4 colores a tope (rojo cabeza, verde cuerpo…) para ver que el tinte cae donde debe.
- [ ] **Registro**: generaciones gastadas en `arte/<clase>/pixellab.md`, origen (128/136) en `CREDITOS.md`.

---

## 5. Láminas de las pruebas de PixelLab

![[OT-MMO/arte/guia-sprites/07-pixellab-pruebas-1.png]]
Arriba: `create_character` estándar `oblique` (inclina, pero ilegible a 32 px). Medio: `low top-down` (legible,
vertical). Abajo: Ciudadano S e `inpaint_image` del sombrero (máscara 26×18: el sombrero salió del tamaño de la
máscara, 26 px: demasiado; de ahí la regla de máscara = máximo permitido).

![[OT-MMO/arte/guia-sprites/08-pixellab-pruebas-2.png]]
Arriba: `edit_image` sobre las 4 direcciones (coherente, pero redibuja el cuerpo y pierde la máscara). Medio: v3 con
el Ciudadano S como referencia (rota con otra cámara: inservible). Abajo: `inpaint_image` (10 gen.) frente a
`inpaint_image_pro_flash` (5 gen.): el segundo saca el sombrero a tamaño Tibia.

![[OT-MMO/arte/guia-sprites/09-pixellab-pruebas-3.png]]
Arriba: inpaint del laúd en E: lo puso en el pecho (la máscara abarcaba el torso). Abajo: `walking-8-frames` de la
plantilla sobre el personaje vertical.

![[OT-MMO/arte/guia-sprites/10-pixellab-transfer-outfit.png]]
`transfer_outfit` con el cuadro con sombrero como referencia sobre los 8 pasos de Tibia: el sombrero se mantiene,
pero el cuerpo se redibuja (≈640 px cambiados por cuadro, 37-39 colores): no vale para propagar.

Cuentas: 52 generaciones (910 → 858 restantes; créditos $5.00 sin tocar). Personajes de prueba creados en la cuenta
(`guia-prueba-oblicua`, `guia-prueba-lowtopdown`, `guia-prueba-v3-ref-ciudadano`): se pueden borrar.
