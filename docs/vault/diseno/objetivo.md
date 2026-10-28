# Objetivo: apuntar como en WoW

> 28-oct-2026. Construido, sin probar en el servidor del proyecto y sin publicar (ramas `wip/agentes` y `wip/agentes-cliente`).
> Servidor: `server/scripts/objetivo.lua` (opcode 155). Cliente: `client/otclient/modules/game_apuntar/` (Tab, aros y foco) y `game_objetivo/` (marcos).

## Teclas
| Tecla | Qué hace |
|---|---|
| **Tab** | El enemigo más cercano en pantalla. Si repites en menos de 4 s, el siguiente; al acabar la vuelta, otra vez desde el más cercano. |
| **Mayús + Tab** | El anterior de la vuelta. Si no hay vuelta empezada, el más lejano. |
| **Alt + clic** | Marca el **foco**. Alt + clic en el vacío o sobre el foco lo quita. Antes atacaba, igual que el clic normal. |
| **Esc** | Quita el objetivo («Stop All Actions» de game_interface). |
| Quitar foco | Sin tecla por defecto; se asigna en las teclas, grupo «Combate». |

**Orden del Tab.** Primero los que te atacan a ti o a tu grupo (lo dice el servidor), luego por distancia.

**A quién se puede apuntar:**
- Solo monstruos atacables: ni habitantes, ni tus invocaciones, ni las de otro salvo que vayan a por ti.
- Jugadores solo si te atacan a ti o a tu grupo, o si son tus rivales en la arena (game_pvp).

## Aros bajo los pies
Sustituyen al cuadrado rojo de Tibia. Son efectos adjuntos con textura propia (ids 9101 a 9110, en dos tamaños: el grande es para criaturas de más de una casilla). Se dibujan debajo de la criatura y la siguen al andar.

| Aro | Cuándo |
|---|---|
| Rojo | Tu objetivo enemigo. También un jugador al que atacas, aunque no sea hostil. |
| Dorado | Tu objetivo si es élite (game_elite) o jefe. |
| Verde | Tu objetivo si es aliado: tu grupo, tu invocación o un jugador al que solo sigues. |
| Claro y fino | La criatura atacable que tiene el ratón encima. |
| A trazos azules | El foco. |

## Marcos (game_objetivo)
- **Objetivo**, arriba a la izquierda del centro. Lleva retrato, nombre y qué es: enemigo, élite, jefe, jugador y su clase, invocación o habitante. También muestra la vida en %, la amenaza (opcode 119) y la barra de carga cuando canaliza (opcodes 101 y 106).
- **«Ataca a»**, debajo del marco: el objetivo de tu objetivo, con su vida. «Ataca a ti» en rojo si va a por ti.
- **Foco**, más pequeño y debajo: su vida y su carga.

## Servidor (opcode 155)
- `T|id|nombre`: a quién ataca tu objetivo; `T|-` si a nadie.
- `P|id,id,...`: criaturas en tu pantalla que te atacan a ti o a tu grupo.
- El cliente manda `R` al entrar para que el servidor lo reenvíe todo.
- Cada 500 ms, solo a quien tiene objetivo o está en combate, y solo cuando el texto cambia.

## Pendiente
- Capturas y prueba en el servidor del proyecto (aquí no hay cliente compilado ni assets).
- Los jefes son una lista a mano en game_objetivo (`RANGOS`). El servidor todavía no los marca.
