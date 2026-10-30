# Créditos

VALDREN usa arte de terceros con licencia libre. Este archivo lo genera `scripts/importar-otsp.py`; la misma lista se publica en la portada (página «Créditos»).

## OpenTibia Sprite Pack

Sprites del [OpenTibia Sprite Pack](https://github.com/peonso/opentibia_sprite_pack), de la comunidad OpenTibia, con licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Los autores no respaldan este juego.
El autor de cada sprite se dedujo comparando sus píxeles con las láminas por autor del pack (`sprites_by_author`); si no aparece, se acredita a la comunidad OpenTibia (ver AUTHORS.md del pack).

### Por autor

- **BrenoNeto**: Carcelero del Pozo (criatura 2011)
- **DawTorr**: Eco de Ceniza (criatura 2014)
- **Erick Etchebeur**: arco de fresno (objeto 60002), Zarcillo (proyectil 100)
- **Galiant**: escudo de roble (objeto 60001), Brasa que se hace ceniza (efecto 400)
- **Hunter Killer**: espada de vigia (objeto 60000)
- **la comunidad OpenTibia (ver AUTHORS.md del pack)**: Saeta de fuego (proyectil 102)
- **Landera**: Sanguijuela Gigante (criatura 2015)
- **Madarada**: tunica de ceniza (objeto 60006), barril (objeto 60008), Llamarada (efecto 401), Tierra que brota (efecto 402), Remolino de escarcha (efecto 403), Estallido arcano (efecto 404), Escarabajo del Fango (criatura 2017)
- **Nu77**: yelmo de bronce (objeto 60007)
- **Peonso**: Chispas de aturdimiento (efecto 405)
- **Shiva Shadowsong**: cetro del Pozo (objeto 60005)
- **Somni**: vara de musgo (objeto 60003), vara de escarcha (objeto 60004)
- **wesleyt10**: pila de troncos (objeto 60009)
- **Worr**: Flecha de plumas rojas (proyectil 101)

### Sprites usados

| Tipo | Id en VALDREN | Id en el pack | Nombre | Autor | Modificado |
|---|---|---|---|---|---|
| Objeto | 60000 | 1703 | espada de vigia | Hunter Killer | no |
| Objeto | 60001 | 1915 | escudo de roble | Galiant | no |
| Objeto | 60002 | 1873 | arco de fresno | Erick Etchebeur | no |
| Objeto | 60003 | 1901 | vara de musgo | Somni | no |
| Objeto | 60004 | 1900 | vara de escarcha | Somni | no |
| Objeto | 60005 | 1808 | cetro del Pozo | Shiva Shadowsong | no |
| Objeto | 60006 | 2049 | tunica de ceniza | Madarada | no |
| Objeto | 60007 | 1956 | yelmo de bronce | Nu77 | no |
| Objeto | 60008 | 1110 | barril | Madarada | no |
| Objeto | 60009 | 1140 | pila de troncos | wesleyt10 | no |
| Efecto | 400 | 13 | Brasa que se hace ceniza | Galiant | no |
| Efecto | 401 | 11 | Llamarada | Madarada | no |
| Efecto | 402 | 14 | Tierra que brota | Madarada | no |
| Efecto | 403 | 15 | Remolino de escarcha | Madarada | no |
| Efecto | 404 | 2 | Estallido arcano | Madarada | no |
| Efecto | 405 | 4 | Chispas de aturdimiento | Peonso | no |
| Proyectil | 100 | 5 | Zarcillo | Erick Etchebeur | no |
| Proyectil | 101 | 3 | Flecha de plumas rojas | Worr | no |
| Proyectil | 102 | 11 | Saeta de fuego | la comunidad OpenTibia (ver AUTHORS.md del pack) | no |
| Criatura | 2011 | 3 | Carcelero del Pozo | BrenoNeto | 3 cuadros de caminar llevados a 8 |
| Criatura | 2014 | 5 | Eco de Ceniza | DawTorr | recoloreado a gris ceniza; 3 cuadros de caminar llevados a 8 |
| Criatura | 2017 | 8 | Escarabajo del Fango | Madarada | tinte suave de barro; 3 cuadros de caminar llevados a 8 |
| Criatura | 2015 | 24 | Sanguijuela Gigante | Landera | recoloreada a pardo de barro; 3 cuadros de caminar llevados a 8 |

Conversión técnica (no cambia el arte): los cuadros del formato 10.41 se recomponen en hojas de sprites del formato 15.x, con duraciones de cuadro fijas (100 ms los efectos, 500 ms los objetos). Las criaturas del pack traen 3 cuadros de caminar y el cliente usa 8: se reparten como 1, 1, 0, 0, 2, 2, 0, 0 (eso sí cuenta como modificación y se indica en su fila, junto con el recoloreado si lo hay).

## Otros

- Tipografía Geist (Vercel), licencia SIL Open Font License 1.1 (`client/otclient/data/fonts/ttf/OFL-Geist.txt`).

<!-- A mano: lo que sigue no lo genera este script. -->

## Ilustraciones de la web

Las ilustraciones de la portada web (`web/portada/tema/otmmo/arte/`) se generaron con [PixelLab](https://pixellab.ai) el
26-oct-2026 para VALDREN, con la suscripción del proyecto y según sus [términos de servicio](https://pixellab.ai/termsofservice).
No usan sprites ni arte de Tibia/CipSoft. Ninguna se retocó a mano.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `faro-vigilia.png` (688×384) | El Último Faro de Vigilia de noche, con el puerto y los faros apagados al fondo | PixelLab Create Image (Pro) |
| `clase-guardian.png`, `clase-druida.png`, `clase-hechicero.png`, `clase-cazador.png`, `clase-brujo.png` (128×128) | Retratos de las cinco clases | PixelLab Create Image (Pro), 1 de 4 candidatos |
| `region-*.png` (320×180, 10 archivos) | Paisaje de cada región, del Bosque del Tuerto al Umbral de Brasa | PixelLab Create Image (Pro), con `faro-vigilia.png` como referencia de estilo |

- Tipografía Cinzel (Natanael Gama), licencia SIL Open Font License 1.1, servida por Google Fonts en la portada web.

## Launcher y cliente de Windows

Arte de ValdrenLauncher (`launcher/src/arte/`, `launcher/src-tauri/icons/`) y del ícono del cliente de Windows
(`client/otclient/cmake/icon/otcicon.ico`), generado con [PixelLab](https://pixellab.ai) el 26-oct-2026 para VALDREN,
con la suscripción del proyecto y según sus [términos de servicio](https://pixellab.ai/termsofservice). Sin sprites ni
arte de Tibia/CipSoft.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `faro-escalera.png` (640×360) | Fondo del launcher: el faro sobre el acantilado con la escalera iluminada y el mar a la izquierda | PixelLab Create Image (Pro), con `faro-vigilia.png` como referencia de estilo |
| `icono-64.png` (64×64) | Ícono: faro con la llama encendida en marco dorado (tamaños 48 a 256 del `.ico`) | PixelLab Create Image (Pro), 1 de 16 candidatos |
| `icono-32.png` (32×32) | Ícono pequeño (tamaños 16 a 32 del `.ico`) | PixelLab Create Image (Pro), 1 de 64 candidatos |
| `installer-sidebar.bmp` (164×314), `installer-header.bmp` (150×57) | Imágenes del instalador NSIS | Recortes a escala 1:1 de `faro-escalera.png` |

Retoque técnico, no de dibujo: el `.ico` reúne los dos íconos escalados al vecino más cercano (×2, ×4) salvo 24 y 48 px.

- Tipografías del launcher (Geist, Geist Mono, Cinzel): SIL Open Font License 1.1, empaquetadas desde Fontsource.

## Viaje rápido (cliente)

Arte de la carta de viaje y de la escena de viaje (`client/otclient/modules/game_viaje/images/`), generado con
[PixelLab](https://pixellab.ai) el 27-oct-2026 para VALDREN, con la suscripción del proyecto y según sus
[términos de servicio](https://pixellab.ai/termsofservice). Sin sprites ni arte de Tibia/CipSoft.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `carta.png` (240×272) | Carta náutica de Valdren: la isla, las islas exteriores y la costa continental | PixelLab Create Image (Pro), con una máscara de tierra y mar sacada del mapa del juego como referencia de composición y `faro-vigilia.png` como referencia de estilo |
| `marca.png` (32×32) | Faro encendido de la carta (destino descubierto) | PixelLab Create Image (Pro), 1 de 64 candidatos |
| `marca-sombra.png` | Faro en sombra (sin descubrir) | `marca.png` desaturada y oscurecida por script |
| `marco.png` (384×384) | Marco de hierro con filigrana dorada (ventana y escena, 9-slice) | PixelLab UI asset |
| `barco.png` (9 × 128×96) | Barco de dos palos con farol, animado | PixelLab Create Image (Pro), 1 de 4 candidatos; animado con PixelLab Animate Image (8 fotogramas) |
| `carro.png` (9 × 128×96) | Carreta cubierta tirada por un caballo, animada | PixelLab Create Image (Pro), 1 de 4 candidatos; animado con PixelLab Animate Image (8 fotogramas) |
| `mar-fondo.png`, `camino-fondo.png` (320×180) | Fondos de la escena: mar al atardecer con un faro en el acantilado; colinas, pinares y un castillo con luz de tarde | PixelLab Create Image (Pro), con `faro-vigilia.png` como referencia de trazo y sombreado (no de color) |
| `nubes.png`, `nubes-tarde.png`, `nubes-dia.png` | Banda de nubes (capa de paralaje), con dos versiones teñidas por script para el atardecer y el día | PixelLab Create Image (Pro) |
| `olas.png`, `camino.png` | Olas y camino de delante (capas de paralaje) | PixelLab Create Image (PixFlux) |

Retoque técnico, no de dibujo: las tiras de paralaje se hicieron continuas (fundido de los bordes) y se repiten tres
veces; el camino se tiñó de marrón y se aclaró, las olas se pasaron a verde azulado claro y el mar de la carta a azul de pergamino (solo el agua, con relleno desde los bordes); el faro en sombra lleva un contorno claro de 1 px; los fotogramas se juntaron en una hoja; el anillo de
selección (`anillo.png`) es un círculo de 2 colores dibujado por script.

## Bardo (27-oct-2026)

Arte de la clase Bardo (`arte/bardo/`, en los appearances con `scripts/arte_propio.py`; registro completo en
`arte/bardo/pixellab.md`). Lo de PixelLab se generó el 27-oct-2026 para VALDREN con la suscripción del proyecto y según
sus [términos de servicio](https://pixellab.ai/termsofservice).

| Archivo | Qué es | Origen |
|---|---|---|
| `instrumentos/60100.png` … `60138.png` (32×32) | Los 39 instrumentos del Bardo (tambores, bandurrias, flautas, cuernos, liras y arpas, 13 tramos) | PixelLab Create Image (Pro Flash), con sprites de instrumentos de Tibia (laúd, tambor, lira, cuerno, flauta de Pan) como referencia de ESTILO; solo se binarizó el alfa |
| `atuendos/trovador/`, `atuendos/trovadora/` (atuendos 2100 y 2101) | Trovador y Trovadora: sombrero de ala con pluma, capa corta, correa y laúd a la espalda | **Derivados de los sprites del Ciudadano (128) y la Ciudadana (136) de Tibia 15.25 (CipSoft)**: cuerpo, pasos de caminar, pose montada y máscara; los añadidos se dibujaron por script (`arte/bardo/fuente/`). PixelLab Edit Image solo sirvió de boceto de diseño. Como los demás atuendos de Tibia del juego, revisar la licencia antes del lanzamiento público |
| `efectos/420-422`, `misiles/120-121` | Destello afinado, onda de sonido, himno; nota disonante y nota dorada | Dibujados por script, sin PixelLab, a la escala de las notas de Tibia (efectos 19-25) |
| `client/otclient/modules/game_bardo/images/` | HUD de canciones y libro: flechas, casillas, pulso, placa, pentagrama, destello | Pixel art propio por script (`arte/bardo/hud.py`) |
| `web/portada/tema/otmmo/arte/clase-bardo.png` (128×128) | Retrato del Bardo en la portada | PixelLab Create Image (Pro), 1 de 4 candidatos, con `clase-brujo.png` como referencia de estilo |
| `client/otclient/data/images/icons/icons-vocations.png` (9×9 añadido) | Laúd del Bardo en el marco de grupo | Pixel art propio |

Gasto de PixelLab: unas 236 generaciones (2 de Edit Image, 1 de PixFlux, 41 de Pro Flash, 1 de Pro); créditos en dólares sin tocar.

## Dungeons, arenas, raids y portales (cliente)

Arte de las ventanas de dungeon, buscador de grupo, PvP y raid, de las escenas de entrada y de los portales del mapa
(`client/otclient/modules/game_viaje/images/dungeons/`, `images/portales/`, `images/marco-fino.png`), generado con
[PixelLab](https://pixellab.ai) el 27-oct-2026 para VALDREN, con la suscripción del proyecto y según sus
[términos de servicio](https://pixellab.ai/termsofservice). Sin sprites ni arte de Tibia/CipSoft.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `dungeons/fortaleza.png`, `gorruk.png`, `cripta.png`, `abadia.png`, `bastion.png`, `fundicion.png`, `santuario.png`, `archivo.png`, `bateria.png`, `palacio.png`, `camara.png` (320×180) | Una ilustración por cada una de las 11 dungeons, con luz de día o de atardecer | PixelLab Create Image (Pro), con `camino-fondo.png` como referencia de trazo y sombreado |
| `dungeons/arena_patio.png`, `dungeons/arena_cantera.png` (320×180) | Las arenas Patio del Faro y Cantera de Basalto | PixelLab Create Image (Pro), ídem |
| `dungeons/ciudadela.png` (320×180) | La Ciudadela del Faro Muerto (plantilla de raid) | PixelLab Create Image (Pro), ídem |
| `portales/<dungeon>.png` (APNG 64×64, 8 fotogramas) y `portales/<dungeon>-hoja.png` | Portal de entrada animado (arco de runas con remolino), uno por dungeon | PixelLab Create Image (Pro), 1 de 16 candidatos; animado con PixelLab Animate Image (8 fotogramas) |
| `marco-fino.png` | Marco fino de hierro y oro de las ventanas densas (9-slice) | PixelLab UI asset |

Retoque técnico, no de dibujo: las ilustraciones más oscuras (archivo, cámara, ciudadela, fundición, Gorruk, palacio, santuario) llevan una curva de gamma suave por script; los 11 colores de los portales salen del mismo portal girando el tono del remolino y de las
runas por script; el APNG y las hojas se montan por script; el marco fino se recortó a su contenido.

## Gunslinger (27-oct-2026)

Arte de la clase Gunslinger (`arte/gunslinger/`, en los appearances con `scripts/arte_propio.py`; registro completo en
`arte/gunslinger/pixellab.md`). Lo de PixelLab se generó el 27-oct-2026 para VALDREN con la suscripción del proyecto y
según sus [términos de servicio](https://pixellab.ai/termsofservice).

| Archivo | Qué es | Origen |
|---|---|---|
| `armas/60140.png` … `60178.png` (32×32) | Las 39 armas del Gunslinger (pistolas dobles, rifles y metralletas, 13 tramos) | PixelLab Create Image (Pro), con la ballesta 3349, el arbalest 5803 y el chain bolter 8022 de Tibia como imagen de ESTILO (no se copia ningún píxel); 13 retintadas por script; solo se binarizó el alfa |
| `atuendos/pistolero/`, `atuendos/pistolera/` (atuendos 2102 y 2103) | Pistolero y Pistolera: sombrero de forajido, guardapolvo largo, bandolera, rifle a la espalda y funda en la cadera | **Derivados de los sprites del Ciudadano (128) y la Ciudadana (136) de Tibia 15.25 (CipSoft)**: cuerpo, pasos, pose montada y máscara; los añadidos se dibujaron por script (`arte/gunslinger/fuente/pistolero.py`). Revisar la licencia antes del lanzamiento público |
| `efectos/423-426`, `misiles/122-123` | Fogonazo, impacto de bala, recarga dorada, encasquillado; bala y bala dorada | Dibujados por script, sin PixelLab, a la escala de los de Tibia |
| `client/otclient/modules/game_gunslinger/images/` | HUD de recámara y barra de recarga activa: balas, placa, carril, zonas, aguja, tecla, siluetas de las armas | Pixel art propio por script (`arte/gunslinger/hud.py`) |
| `web/portada/tema/otmmo/arte/clase-gunslinger.png` (128×128) | Retrato del Gunslinger en la portada | PixelLab Create Image (Pro), 1 de 4 candidatos, con `clase-bardo.png` y `clase-brujo.png` de referencia de estilo |
| `client/otclient/data/images/icons/icons-vocations.png` (9×9 añadido) | Pistola del Gunslinger en el marco de grupo | Pixel art propio |

Gasto de PixelLab: 190 generaciones (19 llamadas a Create Image Pro); créditos en dólares sin tocar.

## Élite de las dungeons (27-oct-2026)

Marcas de los monstruos élite en el cliente (`client/otclient/modules/game_elite/images/`).

| Archivo | Qué es | Origen |
|---|---|---|
| `elite-retrato.png` (104×88) | Dragón dorado que guarda el retrato del marco de objetivo, con el aro de oro del retrato | PixelLab Create Image (Pro), 1 de 25 candidatos (40×48, paleta de 7 colores del marco fino de VALDREN), reflejado y montado sobre el aro por script (`arte/elite/retrato.py`, fuente en `arte/elite/dragon-pixellab.png`) |
| `elite-barra.png` (49×12) | Marco de oro y hierro con dos alas alrededor de la barra de vida sobre la criatura | Pixel art propio por script (`arte/elite/barra.py`) |

Generado el 27-oct-2026 para VALDREN con la suscripción del proyecto y según los
[términos de servicio](https://pixellab.ai/termsofservice) de PixelLab. Gasto: 10 generaciones (1 llamada).

## Login de noche (27-oct-2026)

Arte del login «El Último Faro de noche» y de la pantalla de elegir personaje (`client/otclient/data/images/login/`,
fuentes sin retocar en `arte/login/fuente/`), generado con [PixelLab](https://pixellab.ai) el 27-oct-2026 para VALDREN,
con la suscripción del proyecto y según sus [términos de servicio](https://pixellab.ai/termsofservice). Sin sprites ni
arte de Tibia/CipSoft.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `noche-cielo.png` (480×270) | Cielo de noche con luna llena, nubes y estrellas; mar con el camino de luz de la luna y faros lejanos | PixelLab Create Image (Pro), con `faro-vigilia.png` como referencia de trazo y sombreado (no de color) |
| `noche-acantilado.png` (240×270) | Acantilado con el faro encendido, la casa del farero y la escalera con faroles | PixelLab Create Image (Pro), misma referencia |
| `noche-nubes.png`, `noche-olas.png` | Banda de nubes de noche y crestas de olas (capas que se deslizan) | PixelLab Create Image (Pro), misma referencia |
| `clases/*.png` (32×32) | Iconos de clase: Guardián, Druida, Hechicero, Cazador, Brujo, Bardo, Gunslinger | PixelLab Create Image (Pro), 1 de 64 candidatos cada uno, paleta de 6 oros de VALDREN |

Retoque técnico, no de dibujo (`scripts/login-faro-noche.py`): luz de las sombras subida (curva de gamma, para que la
noche no se lea como un fondo negro), tiras de nubes y olas hechas continuas y con el borde de arriba fundido, y el logo
del kit reducido a 112 px con contorno oscuro de 1 px (`noche-logo.png`). El haz del faro (`noche-haz*.png`), el brillo de
la linterna, la sombra bajo el personaje y la ceniza son dibujo por script. Gasto: unas 160 generaciones.

## Atlas de la web (27-oct-2026)

Mapa ilustrado de la página «Atlas» de la portada web (`web/portada/tema/otmmo/arte/atlas-valdren.png`, 462×512; fuente sin
retocar y boceto en `arte/atlas/fuente/`), generado con [PixelLab](https://pixellab.ai) el 27-oct-2026 para VALDREN, con la
suscripción del proyecto y según sus [términos de servicio](https://pixellab.ai/termsofservice). Sin sprites ni arte de
Tibia/CipSoft. No se retocó a mano.

| Archivo | Qué es | Herramienta |
|---|---|---|
| `atlas-valdren.png` (= `arte/atlas/fuente/atlas-pixellab-pro-semilla23.png`) | Las diez regiones de Valdren vistas desde arriba: la isla de Vigilia, las dos islas exteriores y la costa del continente, con su mar, cordilleras, la Grieta del Umbral y la rosa de los vientos | PixelLab Create Image (Pro), semilla 23, paleta de 32 colores de VALDREN, con el boceto como referencia de composición |
| `arte/atlas/fuente/guia.png` (936×1037) | Boceto de referencia (no se publica): la forma real de las islas sacada de `maps/atlas/isla.json` y `construido.png`, en colores de pergamino | Dibujo por script, `scripts/generar-atlas.py --guia` |

Los iconos de las marcas (ciudad, pueblo, faro, dungeon, cueva, raid, barco, carreta) son SVG de 9×9 casillas dibujados en
`web/portada/plugin/otmmo/atlas.php`. Gasto: unas 225 generaciones (dos mapas candidatos de 25, pruebas de conversión
y texturas de terreno descartadas).

Fondo de la ventana Personaje (`client/otclient/modules/game_hud/images/armeria.png`, 200×400): hornacina de armería
con un maniquí y armas, generado con [PixelLab](https://pixellab.ai) Create Image (pixflux) el 29-oct-2026, con brillo
+25 %. Gasto: 1 generación.
