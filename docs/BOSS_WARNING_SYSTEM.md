# Boss Warning System

Sistema propio de avisos de jefe, inspirado en la idea de Deadly Boss Mods. **No usa** su código, sonidos,
voces ni gráficos. Servidor: `server/scripts/combate/avisos.lua` (`Avisos`) y `combate/combate.lua`
(`Combate`: roles, defensas, interrupciones). Cliente: `modules/game_avisos`.

## Protocolo (opcode extendido 106, servidor → cliente)

| Mensaje | Significado |
|---|---|
| `A\|id\|tipo\|habilidad\|msRestantes` | aviso principal, arriba al centro, con cuenta atrás |
| `S\|id\|texto\|msRestantes` | alerta secundaria, una línea, para quien no es el afectado |
| `T\|id\|habilidad\|msRestantes` | barra de «próximas habilidades» (el cliente las ordena por tiempo) |
| `C\|id` | quitar un aviso, una alerta o una barra (resuelto o cancelado) |

- Se mandan **milisegundos restantes**, nunca una hora: no influye la diferencia de relojes y la latencia
  solo retrasa el dibujo. El golpe lo decide siempre el servidor.
- Cada ejecución lleva un `id` único, así un aviso viejo se puede cancelar sin tocar el nuevo.
- El cliente no envía nada: el aviso no es una acción del jugador.
- Al reconectar se reenvían los activos en el orden en que se crearon.

## Tipos

| Clave | Título en pantalla | Comprobación del servidor | Estado |
|---|---|---|---|
| `ESCONDETE` | ¡ESCÓNDETE! | línea de visión jefe → jugador (`LineaVision.expuesto`) | ✅ en el juego |
| `DEFIENDETE` | ¡DEFIÉNDETE! | el ataque declara qué defensas valen (`defensas = { "muro" }`); `Combate.golpe` | 🧪 simulado |
| `INTERRUMPE` | ¡INTERRUMPE! | `Combate.registrarInterrumpible` durante la carga; Golpe Aturdidor llama `Combate.interrumpir` | 🧪 simulado |
| `MUEVETE` | ¡SAL DEL ÁREA! | casillas marcadas (ya existe en la Cripta) | por conectar |
| `SEPARENSE` | ¡ALÉJATE DE TUS COMPAÑEROS! | aliados en radio del marcado | ⏳ |
| `AGRUPENSE` | ¡AGRÚPENSE! | daño repartido entre los que están en el área | ⏳ |

## Defensas declaradas

Cada habilidad enemiga dice qué defensas le valen. `Combate.DEFENSAS.muro` es Muro de Escudos (condición
`CONDITION_ATTRIBUTES`, subid `AttrSubId_BloodRageProtector`, buff de daño recibido al 50 % que aplica el motor).
- Ataque que admite el muro: el motor reduce y el script no añade nada (no hay doble reducción).
- Ataque imparable (`defensas = {}`): si el objetivo tiene el muro, el script multiplica por 2 para anular la reducción del motor.

## Avisos por rol

`Combate.rol(player)` según la vocación **base** (`server/xml/vocations.xml`): 4 Guardián = `tanque`,
2 Druida = `sanador`, 1 Hechicero = `danio`. El encuentro elige destinatarios:
- ¡DEFIÉNDETE! solo al objetivo del golpe; los demás reciben «Mazazo del Monarca sobre X».
- ¡INTERRUMPE! al tanque y a los de daño; el sanador recibe «Maldición: prepara curación». Si no hay quien
  pueda cortar, todos reciben el aviso principal.
- ¡ESCÓNDETE! a todos: es una amenaza universal.

## API del servidor

```lua
local id = Avisos.anunciar({ encuentro = "rey_hueco_1", tipo = "ESCONDETE", habilidad = "Grito Sepulcral",
                             ms = 4000, jugadores = jugadoresDelEncuentro })
Avisos.secundario({ encuentro = "rey_hueco_1", texto = "Mazazo del Monarca sobre X", ms = 3000, jugadores = otros })
local barra = Avisos.temporizador({ encuentro = "rey_hueco_1", habilidad = "Mazazo del Monarca", ms = 12000, jugadores = ... })
Avisos.cancelar(id)                       -- al resolver o al cancelar la habilidad
Avisos.limpiarEncuentro("rey_hueco_1")   -- reinicio, victoria o derrota

Combate.golpe(jefe, objetivo, { 60, 70 }, COMBAT_PHYSICALDAMAGE, efecto, { "muro" }) --> "Muro de Escudos" o nil
Combate.registrarInterrumpible(jefe, function(fuente) ... return true end)
Combate.quitarInterrumpible(jefe)
```

Reglas: las barras son una cola de habilidades **ya programadas** (la sala mantiene las 3 siguientes); el
encuentro usa la misma hora para el golpe; limpiar el encuentro al reiniciarlo.

## Pendiente
- Sonidos: infraestructura y sonidos de prueba propios (no hay audios con licencia en el repo todavía).
  El juego es jugable sin audio.
- Posición, escala y volumen configurables desde Opciones.
