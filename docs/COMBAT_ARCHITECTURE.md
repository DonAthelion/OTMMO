# Arquitectura del combate

Última actualización: 20-oct-2026. Estado real de cada pieza: `COMBAT_ROADMAP.md`. Pruebas: `COMBAT_TESTING.md`.

## 1. Auditoría (Fase 0 del combate)

**Motor:** Canary 3.6.1, protocolo 15.25, scripts Lua en `server/scripts` (montados como `data-canary/scripts/otmmo`,
orden de carga indefinido). **Cliente:** OTClient Redemption compilado a WASM y servido por WSS. Es el mismo
código que un cliente de escritorio, así que no hay dos motores de combate: toda regla vive en el servidor.

| Pieza que ya existe | Dónde | Qué se reutiliza |
|---|---|---|
| Hechizos con nombre, palabras, maná, cooldown propio y global (`groupCooldown` 1 s) | `server/scripts/clases/*.lua` (API `Spell` de Canary) | registro, coste, cooldown y GCD ya validados por el servidor |
| Amenaza por monstruo (daño × clase, curación × 0,5 repartida, provocar con bloqueo de 4 s, margen 110 %) | `server/scripts/amenaza.lua` | es el ThreatManager; falta el umbral distinto a distancia (130 %) |
| Cargas (channeling) con interrupción por moverse, morir o recibir daño, devolviendo maná y cooldown | `server/scripts/lanzamiento.lua` (opcode 101) | es el CastManager; la barra la ven todos los cercanos |
| Ataques telegrafiados por casillas (`marcar` → humo rojo → golpe solo a quien sigue encima) | `server/scripts/cripta/cripta.lua` | patrón WARNING → IMPACT; cono y línea ya existen |
| Máquina de estados del Rey Hueco (ESPERA, FASE_1..3, transiciones, DERROTA, reinicio con la sala vacía) | `cripta.lua` | base del encuentro de la Fase 7 |
| Instancias como copias fijas del mapa (4 copias) | `cripta.lua`, `scripts/generar-mapa-vacio.py` | aislamiento de grupos (D-011) |
| Condiciones de Canary (atributos, regeneración, aturdir, raíces) | hechizos de clase | StatusEffect: se extienden, no se rehacen |
| Barra de 10 atajos (1-0) con iconos y cooldowns, modo atajos por defecto | `modules/game_actionbar`, `game_console` | barra de habilidades; las teclas no disparan mientras se escribe |
| Marcos de grupo y de objetivo | `modules/game_grupo`, `game_vitals` | panel de grupo (lo amplía el agente principal: curar desde el marco, opcode 105) |

**Opcodes extendidos en uso:** 101 carga · 102 tablón · 103 crafteo · 104 mercado · 105 objetivo aliado
(reservado) · **106 avisos de jefe (nuevo)**.

**Limitaciones encontradas**
- Las columnas de piedra de Tibia (`stone pillar` 2152…) son sólidas pero **no bloquean proyectiles**:
  `Position:isSightClear` las ignora. La cobertura se marca explícitamente (ver §3).
- `attachWidget` del cliente da coordenadas inválidas en la versión web; los elementos sobre el mapa se
  colocan con `getTileRect` (así ya va la barra de carga).
- Canary no tiene esquiva ni GCD separado de los grupos de hechizos: la esquiva es trabajo nuevo (Fase 3).

## 2. Módulos

Servidor monolítico modular, todo en Lua salvo que haga falta tocar C++.

| Módulo (nombre del prompt) | Archivo | Estado |
|---|---|---|
| AbilityRegistry, CooldownManager, ResourceManager | `clases/*.lua` + API `Spell` | existe (pendiente: tabla de datos única por clase) |
| CastManager | `lanzamiento.lua` | existe |
| ThreatManager | `amenaza.lua` | existe |
| TelegraphManager | `cripta.lua` (`marcar`/`procesarMarcas`) | existe, por extraer a `combate/` cuando lo use un segundo encuentro |
| **LineOfSightManager** | `combate/linea_vision.lua` (`LineaVision`) | **nuevo** |
| **BossWarningManager** | `combate/avisos.lua` (`Avisos`) + cliente `modules/game_avisos` | **nuevo** |
| BossEncounterManager | máquina de estados por encuentro (`cripta.lua`, `combate/sala_prueba.lua`) | por generalizar con el segundo jefe |
| DodgeManager, CombatAI | — | pendiente (Fases 3 y 7) |

## 3. Flujo de un aviso con cobertura («¡ESCÓNDETE!»)

```
encuentro (servidor)                          cliente (game_avisos)
  CICLO: Avisos.temporizador(12 s)  ── T|id|Grito Sepulcral|12000 ──▶  barra «próximas»
  AVISO: Avisos.anunciar(ESCONDETE, 4 s) ── A|id|ESCONDETE|...|4000 ─▶  «¡ESCÓNDETE!» + cuenta atrás
         pinta en verde las casillas a cubierto (las calcula LineaVision)
  t ≥ fin (reloj del servidor): Avisos.cancelar ── C|id ─────────────▶  quita el aviso
         por jugador: LineaVision.expuesto(jefe, jugador) → daño o «te cubriste»
```

- **Una sola fuente de tiempo:** el encuentro programa el golpe con el mismo `ms` que pasa a `Avisos`.
  El cliente recibe milisegundos restantes y solo dibuja; el impacto no depende del reloj del navegador.
- **Destinatarios:** solo los jugadores del encuentro (la sala o la instancia), nunca todo el servidor.
- **Reconexión:** `AvisosLogin` reenvía los avisos y barras activos del jugador (por guid) con el tiempo que les queda.

**Cobertura (LineaVision)**
- Línea de centro a centro con Bresenham; no cuentan la casilla de origen ni la del destino.
- Una casilla tapa si bloquea proyectiles (muros) o si tiene un objeto con `actionid` 46400 (`LineaVision.AID_COBERTURA`),
  que es como el diseñador marca columnas, rocas y barricadas.
- Diagonal: al pasar por una esquina, la línea solo se corta si las dos casillas ortogonales tapan.
- Distinto piso = cubierto. El jugador que se mueve durante el impacto cuenta en la casilla donde está
  cuando el servidor resuelve (un único instante; todos se resuelven en el mismo tick).
- Destructibles: si el objeto desaparece, deja de tapar en el siguiente impacto (se lee el mapa cada vez).
