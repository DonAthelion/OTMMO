# Roadmap del combate

Leyenda: ✅ probado en el juego · 🧪 probado fuera del juego (luajit) · 🔨 escrito sin probar · ⏳ pendiente.

| Fase | Contenido | Estado |
|---|---|---|
| 0 Auditoría | motor, cliente, combate, hechizos, red, IA, interfaz | ✅ (`COMBAT_ARCHITECTURE.md` §1) |
| 1 Núcleo | habilidades con coste, cooldown, GCD, cargas, barra 1-0, objetivo | ✅ en su mayoría (registro como tabla de datos ⏳) |
| 2 Roles | Guardián, Druida, Hechicero; amenaza, curación, mitigación | ✅ básico; interrupción por habilidad ⏳; curar desde el marco de grupo ⏳ (agente principal) |
| 3 Movimiento táctico | esquiva, áreas, telegrafiados | telegrafiados ✅ (Cripta); esquiva ⏳ |
| 4 Boss Warnings | gestor, aviso principal, barras, cancelación, reconexión | 🧪 servidor (`tests/avisos_test.lua`) · 🔨 cliente `game_avisos` |
| 5 Cobertura y defensa | línea de visión, obstáculos, ¡ESCÓNDETE!, ¡DEFIÉNDETE! | 🧪 línea de visión · 🔨 sala de prueba con columnas · ¡DEFIÉNDETE! ⏳ |
| 6 Alertas especiales | ¡INTERRUMPE!, ¡SEPÁRENSE!, ¡AGRÚPENSE!, rol, sonido | ⏳ |
| 7 Rey Hueco | tres fases con las mecánicas nuevas | máquina de estados ✅; mecánicas nuevas ⏳ |
| 8 Validación | 4 jugadores, latencia, reconexión, rendimiento | ⏳ |

**Siguiente tarea:** integrar y probar en el juego la sala de prueba (`COMBAT_TESTING.md`), después
¡DEFIÉNDETE! con Muro de Escudos y ¡INTERRUMPE! con Golpe Aturdidor sobre una carga del jefe.
