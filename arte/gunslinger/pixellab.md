# Arte del Gunslinger: registro de PixelLab y retoque

Fecha: 2026-10-27. Herramientas PixelLab vía MCP (cuenta Tier 1).

## Saldo
- Antes: 1110 generaciones disponibles (890 usadas de 2000), créditos $5.00.
- Después: 920 disponibles (1080 usadas), créditos $5.00 sin tocar.
- Gasto: 190 generaciones (detalle abajo), igual a la diferencia del contador de la cuenta.

## Generaciones
| Herramienta | Pieza | Generaciones |
|---|---|---|
| `create_image_pro` ×3 (32×32, 64 candidatos por llamada; imagen de estilo = sprite real de Tibia: ballesta 3349 para las pistolas, arbalest 5803 para el rifle, chain bolter 8022 para la metralleta) | Forma base de las tres familias, en hierro y madera | 30 |
| `create_image_pro` ×15 (32×32, 64 candidatos; imagen de estilo = el ícono base elegido de cada familia, copiando contorno, detalle y sombreado pero no la paleta) | Materiales: hueso, vidrio, corteza/micelio, ascua (Umbral/Portaascuas) y oro (Faro), uno por llamada y familia | 150 |
| `create_image_pro` ×1 (128×128, 4 candidatos; estilo = clase-bardo.png, referencia = clase-brujo.png) | Retrato de la portada (`web/portada/tema/otmmo/arte/clase-gunslinger.png`, candidato 3 de 4) | 10 |

Dos llamadas fallaron antes de empezar (imagen de estilo en base64 dañada en tránsito) y no cobraron; se
repitieron subiendo la imagen con `get_upload_url`.

Por qué `create_image_pro` y no `create_image_pro_flash` como el Bardo: a 32×32 cuesta 10 generaciones por
llamada y devuelve 64 candidatos, así que con 18 llamadas hubo más de mil candidatos para elegir 26 íconos.

## Qué se hizo a mano (Python/Pillow, scripts en `fuente/`)
- **Íconos** (`armas.py` + `armas_eleccion.json`): 26 de los 39 son candidatos de PixelLab tal cual; los otros 13
  son candidatos retenidos por script (se cambia el tono de la madera, el metal y el latón, sin tocar contorno
  ni sombreado): bandido (madera ennegrecida), fango/juncos (oliva cenagoso), niebla/campanas (acero azul y
  bronce), viento (plata pálida), Ardamar (bronce con verdín), pino y hojalata. Alfa binarizado a 0/255.
- **Atuendos** (`pistolero.py`): se componen sobre las láminas reales del Ciudadano (128) y la Ciudadana (136)
  de Tibia, que aportan cuerpo, pasos de caminar, pose montada y máscara. Encima, anclado a la caja amarilla
  de la cabeza de cada cuadro:
  - sombrero de forajido de ala ancha con los lados rizados y la copa pellizcada, en grises (CABEZA);
  - guardapolvo largo: los muslos pasan a ser faldones del abrigo (CUERPO), con el hueco entre las piernas
    rellenado y un dobladillo oscuro; se calcula por cuadro sobre el eje cabeza-pies, así sigue a los pasos;
    montado, el faldón es corto;
  - bandolera de cuero con cartuchos de latón (sin teñir);
  - rifle a la espalda (modelo 3D proyectado con la oblicua de Tibia: culata, llave, caja y cañón), encima
    de espaldas y detrás del cuerpo en las demás vistas (asoma la boca);
  - funda de pistola en la cadera (sin teñir), recortada a la silueta.
  No se usó `edit_image` para bocetos: el diseño se iteró directamente sobre el script.
- **Efectos 423-426 y misiles 122-123** (`efectos.py`): dibujados a mano, sin PixelLab. Las bocanadas siguen
  la forma de las nubes de Tibia (efecto 3: bolas con contorno, luz arriba-izquierda). Misiles en el orden de
  Tibia (índice = y*3 + x, 0 = noroeste; comprobado con la flecha, misil 3).

## Base de Tibia usada (para CREDITOS.md)
Los atuendos pistolero/pistolera derivan de los sprites del Ciudadano (128) y la Ciudadana (136) de los
assets de Tibia 15.25 (CipSoft), con añadidos propios. Los íconos de armas usaron como imagen de estilo en
PixelLab los objetos 3349, 5803 y 8022 de Tibia (no se copia ningún píxel).
