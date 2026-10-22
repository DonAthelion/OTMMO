# Product

## Register

product

## Users
Jugadores de un MMORPG de fantasía oscura que se juega desde el navegador (y luego en Windows), en pantallas de escritorio de 1366×768 a 1920×1080. Juegan en grupo: tanque, sanador y daño, con dungeons y raids donde hay que reaccionar a ataques telegrafiados. En combate miran el centro de la pantalla y leen la interfaz de reojo, en fracciones de segundo.

## Product Purpose
Convertir la tecnología de OpenTibia en un MMORPG cooperativo por clases y roles. La interfaz de juego (HUD) existe para que el jugador sepa, sin apartar la vista del combate, qué habilidades puede usar ahora, cuánto falta para las demás, cuánta vida y maná tiene, y qué tecla pulsar. Éxito: el jugador encadena habilidades por memoria muscular y nunca pierde una por no ver que estaba lista.

## Brand Personality
Funcional, sobrio, de estudio. Una evolución moderna de OTClient: pizarra fría, bordes de 1 px, esquinas de 2-5 px, un solo acento dorado apagado (#C1A16B) donde algo importa, color fuerte solo para vida, maná, experiencia, rareza y estados. Lo medieval es un matiz, no decoración. Guía completa y normativa: vault `OT-MMO/diseno/guia-de-diseno.md` (22-oct-2026), tokens en `DESIGN.md`.

## Anti-references
- Fantasía «hecha por IA»: serif Cinzel y versalitas espaciadas por todas partes, glow, degradados, tarjetas iguales en rejilla, hero gigante centrado.
- Paneles de piedra gris de Tibia/OTClient con bisel, todo del mismo peso.
- Juego móvil: colores saturados, botones redondos, brillos constantes.
- Marcos dorados gruesos, pergamino, ornamentos que tapan el mundo.
- Glassmorphism y grandes superficies transparentes que bajan la legibilidad.

## Design Principles
1. **Se lee de reojo.** Cada estado (lista, en recarga, sin maná, fuera de rango) se distingue por forma y luz, no solo por color, y se entiende en menos de medio segundo.
2. **El juego manda.** La barra ocupa lo mínimo y deja ver el mundo; nada se mueve si no está informando algo.
3. **Lo medieval es acento, no decoración.** Hierro y ceniza de base; oro apagado y brasa solo para lo que importa.
4. **Memoria muscular primero.** La tecla de cada botón siempre visible y en el mismo lugar.
5. **El servidor decide, la interfaz informa.** Recargas y costes reflejan el estado real del servidor, nunca una estimación local.

## Accessibility & Inclusion
- Ningún estado depende solo del color: recarga = barrido + número; sin maná = tinte + icono; fuera de rango = tinte + marca.
- Contraste mínimo WCAG AA en números y teclas sobre los iconos.
- Respetar «reducir movimiento»: sin destellos repetidos; el aviso de «lista» se puede desactivar.
- Pensado para daltonismo rojo-verde: vida y maná no se distinguen solo por rojo/verde, también por posición y forma.
