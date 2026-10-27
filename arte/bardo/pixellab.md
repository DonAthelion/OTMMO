# Arte del Bardo: registro de PixelLab y retoque

Fecha: 2026-10-27. Herramientas PixelLab vía MCP (cuenta Tier 1).

## Saldo
- Antes: 1668 generaciones disponibles (332 usadas de 2000), créditos $5.00.
- Después: 1271 disponibles (729 usadas), créditos $5.00 sin tocar.
- Gasto propio de este trabajo: ~226 generaciones (detalle abajo). La diferencia con el contador
  de la cuenta (397) son trabajos de otra sesión que corrían a la vez en la misma cuenta.

## Generaciones
| Herramienta | Pieza | Generaciones |
|---|---|---|
| `edit_image` ×2 (8 cuadros cada una) | Bocetos de trovador/trovadora sobre el reposo del Ciudadano/Ciudadana (128/136) en las 4 direcciones | 20 |
| `create_image_pixflux` ×1 | Prueba de tambor (descartada) | 1 |
| `create_image_pro_flash` ×41 (32×32, imagen de estilo = sprite real de Tibia: laúd 2950, tambor 2952, lira 2949, cuerno 2958, flauta de Pan 2953) | 39 íconos de instrumento + 2 repeticiones (tambor de vidrio 60106 y de micelio 60108, que salían de pie) | 205 |

## Qué se hizo a mano (Python/Pillow, scripts en `fuente/`)
- **Atuendos** (`componer.py`, `sombrero2d.py`, `bardo3d.py`): los bocetos de `edit_image` sirvieron de
  referencia de diseño, pero redibujaban todo el cuerpo y no se podían propagar a los pasos de caminar.
  El atuendo final se compone sobre las láminas reales del Ciudadano (128) y la Ciudadana (136) de Tibia,
  que aportan cuerpo, pasos de caminar, pose montada y máscara. Encima se dibuja, anclado a la caja
  amarilla de la cabeza de cada cuadro:
  - sombrero de ala ancha con copa inclinada hacia arriba-izquierda (vertical de Tibia), en grises,
    teñible con el color de CABEZA;
  - pluma roja larga (curva de Bézier, 3 tonos + contorno), sin teñir;
  - laúd a la espalda (modelo 3D simple proyectado con la oblicua de Tibia: caja abombada con costillas,
    mástil y clavijero), madera sin teñir; detrás del cuerpo de frente, encima de espaldas y de lado;
  - correa de cuero en el pecho (vistas S/E/O) y capa corta sobre los hombros (grises más oscuros con
    borde, teñible con el color de CUERPO).
  Alfa solo 0/255; máscara exacta píxel a píxel (sombrero amarillo, laúd/pluma/correa fuera de máscara).
- **Íconos**: solo se binarizó el alfa (no había píxeles intermedios).
- **Efectos 420-422 y misiles 120-121** (`efectos.py`): dibujados a mano, sin PixelLab, con la corchea
  a la escala de los efectos 19-25 de Tibia (8×11) y su forma de deshacerse en contorno punteado.

## Base de Tibia usada (para CREDITOS.md)
Los atuendos trovador/trovadora derivan de los sprites del Ciudadano (128) y la Ciudadana (136) de los
assets de Tibia 15.25 (CipSoft), con añadidos propios.
