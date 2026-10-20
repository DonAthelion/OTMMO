# Boss Warning System

Sistema propio de avisos de jefe, inspirado en la idea de Deadly Boss Mods. **No usa** su código, sonidos,
voces ni gráficos. Servidor: `server/scripts/combate/avisos.lua` (`Avisos`). Cliente: `modules/game_avisos`.

## Protocolo (opcode extendido 106, servidor → cliente)

| Mensaje | Significado |
|---|---|
| `A\|id\|tipo\|habilidad\|msRestantes` | aviso principal, arriba al centro, con cuenta atrás |
| `T\|id\|habilidad\|msRestantes` | barra de «próximas habilidades» |
| `C\|id` | quitar un aviso o una barra (resuelto o cancelado) |

- Se mandan **milisegundos restantes**, nunca una hora: no influye la diferencia de relojes y la latencia
  solo retrasa el dibujo. El golpe lo decide siempre el servidor.
- Cada ejecución lleva un `id` único, así un aviso viejo se puede cancelar sin tocar el nuevo.
- El cliente no envía nada: el aviso no es una acción del jugador.

## Tipos

| Clave | Título en pantalla | Comprobación del servidor |
|---|---|---|
| `ESCONDETE` | ¡ESCÓNDETE! | línea de visión jefe → jugador (`LineaVision.expuesto`) — **construido** |
| `DEFIENDETE` | ¡DEFIÉNDETE! | defensa activa al recibir el golpe (Muro de Escudos) — pendiente |
| `INTERRUMPE` | ¡INTERRUMPE! | carga del jefe cortada antes del fin — pendiente |
| `MUEVETE` | ¡SAL DEL ÁREA! | casillas marcadas (ya existe en la Cripta) — por conectar |
| `SEPARENSE` | ¡ALÉJATE DE TUS COMPAÑEROS! | aliados en radio del marcado — pendiente |
| `AGRUPENSE` | ¡AGRÚPENSE! | daño repartido entre los que están en el área — pendiente |

## API del servidor

```lua
local id = Avisos.anunciar({ encuentro = "rey_hueco_1", tipo = "ESCONDETE", habilidad = "Grito Sepulcral",
                             ms = 4000, jugadores = jugadoresDelEncuentro })
local barra = Avisos.temporizador({ encuentro = "rey_hueco_1", habilidad = "Mazazo del Monarca", ms = 12000, jugadores = ... })
Avisos.cancelar(id)                       -- al resolver o al cancelar la habilidad
Avisos.limpiarEncuentro("rey_hueco_1")   -- reinicio, victoria o derrota
```

Reglas: no poner barras de habilidades que el encuentro aún no ha programado; usar el mismo `ms` para
programar el golpe; limpiar el encuentro al reiniciarlo.

## Pendiente
- Sonidos: infraestructura y sonidos de prueba propios (no hay audios con licencia en el repo todavía).
  El juego es jugable sin audio.
- Avisos por rol (tanque / sanador / daño): el encuentro elige destinatarios; falta la tabla de rol por clase.
- Posición, escala y volumen configurables desde Opciones.
