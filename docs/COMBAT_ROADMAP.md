# Roadmap del combate

Leyenda: ✅ probado en el juego · 🧪 probado fuera del juego (luajit) · 🔨 escrito sin probar · ⏳ pendiente.

| Fase | Contenido | Estado |
|---|---|---|
| 0 Auditoría | motor, cliente, combate, hechizos, red, IA, interfaz | ✅ (`COMBAT_ARCHITECTURE.md` §1) |
| 1 Núcleo | habilidades con coste, cooldown, GCD, cargas, barra 1-0, objetivo | ✅ en su mayoría (registro como tabla de datos ⏳) |
| 2 Roles | Guardián, Druida, Hechicero; amenaza, curación, mitigación | ✅ básico; interrupción por habilidad ⏳; curar desde el marco de grupo ⏳ (agente principal) |
| 3 Movimiento táctico | esquiva, áreas, telegrafiados | telegrafiados ✅ (Cripta); esquiva ⏳ |
| 4 Boss Warnings | gestor, aviso principal, barras, cancelación, reconexión | 🧪 servidor (`tests/avisos_test.lua`) · 🔨 cliente `game_avisos` |
| 5 Cobertura y defensa | línea de visión, obstáculos, ¡ESCÓNDETE!, ¡DEFIÉNDETE! | ✅ ¡ESCÓNDETE! en el juego · 🧪 ¡DEFIÉNDETE! (Mazazo + Muro de Escudos, simulado) |
| 6 Alertas especiales | ¡INTERRUMPE!, ¡SEPÁRENSE!, ¡AGRÚPENSE!, rol, sonido | 🧪 ¡INTERRUMPE! (Maldición + Golpe Aturdidor) y avisos por rol, simulados · resto ⏳ |
| 7 Rey Hueco | tres fases con las mecánicas nuevas | máquina de estados ✅; mecánicas nuevas ⏳ |
| 8 Validación | 4 jugadores, latencia, reconexión, rendimiento | ⏳ |

**Siguiente tarea:** probar en el juego ¡DEFIÉNDETE! e ¡INTERRUMPE! en la sala (`COMBAT_TESTING.md`);
después ¡SEPÁRENSE! / ¡AGRÚPENSE! y llevar las mecánicas al Rey Hueco.
