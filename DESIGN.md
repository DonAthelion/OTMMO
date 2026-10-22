# Design

Tokens del Design System de OT-MMO (cliente OTUI y web). Normativa completa: vault `OT-MMO/diseno/guia-de-diseno.md`.

## Color (estrategia Restrained: pizarra + un acento)

| Token | Valor | Uso |
|---|---|---|
| bg | #10161C | fondo principal |
| bg-2 | #192127 | interior de ventana, fondo secundario |
| surface | #232C32 | cabeceras, botones, casillas |
| border | #39444C | bordes de 1 px |
| text | #E2E5E6 | texto principal |
| text-2 | #9AA7AE | texto secundario |
| accent | #C1A16B | selección, foco, título activo (≤ 10 %) |
| hp | #C94242 | vida |
| mana | #347CCD | maná |
| xp | #C8A34B | experiencia |
| ok | #52A674 | éxito |
| warn | #D99A45 | advertencia |
| error-text | #DC6B6B | texto de error de un campo (hp aclarado solo por contraste: 4,9:1 sobre bg-2) |

## Forma
Bordes 1 px. Radio 2-5 px. Sombras mínimas. Gradientes casi imperceptibles. Separadores de 1 px.

## Espaciado
4 / 8 / 12 / 16 / 24 / 32.

## Tipografía
Sans legible (Geist; alternativa Verdana-TTF del cliente). Números en Geist Mono tabular.
Escala: 11-12 secundaria · 12-13 valores/etiquetas · 13-14 texto y botones · 15-16 encabezados · 18-20 títulos.
Sin serif ni versalitas decorativas en la UI.

## Estados
normal · hover · pressed (1 px abajo) · selected (acento) · disabled (texto-2 al 50 %) · focused (borde acento) · loading · error (hp).

## Capas
0 mundo · 1 info del mundo · 2 HUD · 3 ventanas · 4 tooltips/menús/avisos · 5 modales.
