# Diseño de combate

Combate híbrido **tab target + acción táctica** sobre el movimiento por casillas de Tibia. El ataque básico
sigue siendo automático pero secundario; ganan las habilidades, el posicionamiento y la coordinación.

## Reglas que ya se cumplen
- **Servidor autoritativo:** el cliente solo pide (palabras del hechizo, opcodes); daño, curación, maná,
  cooldowns, amenaza y avisos se calculan en el servidor.
- **GCD de 1 s** (`groupCooldown`) y cooldown propio por habilidad; coste en maná.
- **Cargas** interrumpibles (moverse, morir, recibir daño según la habilidad) que devuelven el maná.
- **Amenaza:** daño × clase (Guardián ×2), curación × 0,5 repartida, provocar fija 4 s, margen de 110 % para cambiar de objetivo.
- **Controles:** 1-0 lanzan (modo atajos por defecto), WASD camina, Enter abre el chat para un mensaje y
  vuelve a los atajos; las teclas de combate no se disparan mientras se escribe.
- **Ataques telegrafiados** con casillas rojas y golpe solo a quien sigue encima (Cripta).

## Diferencias con el prompt maestro (decisiones provisionales)
- Multiplicador de amenaza del tanque: hoy ×2, el prompt propone ×3. Pendiente de probar con grupo real.
- Umbral a distancia del 130 %: no está; hoy 110 % para todos.
- Seis habilidades por clase: hoy tres. El MVP sigue siendo Guardián, Druida y Hechicero.
- Teclas: Q/E, ESPACIO (esquiva) y TAB (siguiente objetivo) no están asignadas todavía; Q/E chocan con WASD
  diagonal de OTClient (Q = noroeste, E = noreste) y hay que decidir.

## Cobertura
Ver `BOSS_WARNING_SYSTEM.md` y `COMBAT_ARCHITECTURE.md` §3. Lo que el jugador ve en verde durante
«¡ESCÓNDETE!» lo calcula la misma función que resuelve el golpe. La sombra de una columna sigue la recta que
sale del jefe: pegarse a la columna sin estar en esa recta no protege.
