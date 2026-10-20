# Pruebas del combate

## Fuera del servidor (luajit, sin motor)

Desde la raíz del repo:

```
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/linea_vision_test.lua
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/avisos_test.lua
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/sala_prueba_test.lua
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/sintaxis.lua
```

| Prueba | Qué comprueba | Resultado (20-oct) |
|---|---|---|
| `linea_vision_test.lua` | detrás/delante/al lado de una columna, sombra, diagonales (una esquina no tapa, dos sí), 4 direcciones, geometría real de la sala de prueba | pasa |
| `avisos_test.lua` | mensajes A/T/C exactos, reenvío al reconectar con ms restantes, cancelar sin duplicar, limpiar encuentro, tipo inválido = error, cp1252, vencidos no se reenvían | pasa |
| `sala_prueba_test.lua` | motor simulado con un Guardián (expuesto) y una Druida (a cubierto): 3 próximas en orden y con tiempos crecientes; el Grito solo daña al expuesto (25-35 %); la cola se repone; ¡DEFIÉNDETE! solo al objetivo y alerta secundaria a la Druida; Mazazo con Muro sin doble reducción; ¡INTERRUMPE! al tanque y secundaria a la sanadora; Golpe Aturdidor la corta (sin daño) y fuera de la carga no corta nada; sin interrumpir daña a todos (20-25 %); imparable con Muro = factor 2; roles por vocación base; al vaciarse la sala se cancelan las próximas | pasa |
| `sintaxis.lua` | `combate/*.lua` y `clases/guardian.lua` compilan | pasa |

Hallazgo: pegarse a una columna fuera de la recta jefe → columna **no** cubre. Por eso la sala pinta en
verde las casillas seguras durante ¡ESCÓNDETE!.

## En el juego

**¡ESCÓNDETE! — ✅ probado el 20-oct** (integración `20d1605`): Prueba Uno en (1209,1002) «a cubierto» sin
daño; en la entrada «expuesto» y recibe el golpe.

**¡DEFIÉNDETE! e ¡INTERRUMPE! — PENDIENTE.** Rotación del Centinela: Grito (4 s) → Mazazo (3 s) → Maldición
(3 s), con 6 s entre una y otra. Prueba Uno = Guardián, Prueba Dos = Druida.

1. Los dos dicen `!sala`. Debajo del aviso salen 3 barras en orden: Grito, Mazazo, Maldición.
2. Grito: como antes.
3. Mazazo: Uno (objetivo del jefe o el tanque) ve «¡DEFIÉNDETE!»; Dos ve «Mazazo del Monarca sobre Prueba Uno».
   - Sin Muro: Uno pierde 60-70 % de su vida. Registro: `[SalaPrueba] Mazazo: Prueba Uno sin defensa`.
   - Con Muro de Escudos (tecla de Muro durante la cuenta atrás): pierde 30-35 % y lee «Muro de Escudos absorbe parte del Mazazo».
4. Maldición: Uno ve «¡INTERRUMPE!»; Dos ve «Maldición: prepara curación».
   - Uno, pegado al jefe con él como objetivo, usa Golpe Aturdidor: el aviso desaparece, «Prueba Uno interrumpe la Maldición», nadie recibe daño.
   - Sin interrumpir: los dos pierden 20-25 %; registro `Maldicion: no interrumpida`.
5. Reconectar a Dos durante una barra: al volver ve las barras en el mismo orden.
6. Salir los dos: barras y avisos desaparecen (vuelta a ESPERA).
