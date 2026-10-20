# Pruebas del combate

## Fuera del servidor (luajit, sin motor)

Desde la raíz del repo:

```
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/linea_vision_test.lua
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/avisos_test.lua
docker run --rm -v "$PWD":/r:ro -w /r nickblah/luajit:2.1 luajit tests/sintaxis.lua
```

| Prueba | Qué comprueba | Resultado (20-oct) |
|---|---|---|
| `linea_vision_test.lua` | detrás/delante/al lado de una columna, sombra, diagonales (una esquina no tapa, dos sí), 4 direcciones, geometría real de la sala de prueba | pasa: `linea_vision: todas las pruebas pasan` |
| `avisos_test.lua` | mensajes A/T/C exactos, reenvío al reconectar con ms restantes, cancelar sin duplicar, limpiar encuentro, tipo inválido = error, cp1252, vencidos no se reenvían | pasa: `avisos: todas las pruebas pasan` |
| `sintaxis.lua` | los tres scripts de `combate/` compilan | pasa |

Hallazgo de la prueba: pegarse a una columna fuera de la recta jefe → columna **no** cubre. Por eso la
sala pinta en verde las casillas seguras durante el aviso.

## En el juego — PENDIENTE (no validado)

Requiere regenerar el mapa (`scripts/generar-mapa-vacio.py`), reiniciar el servidor y publicar el cliente.

1. Prueba Uno y Prueba Dos dicen `!sala` → aparecen en la entrada (1212,1005,7). El Centinela está en (1203,1005).
2. Aparece la barra «Grito Sepulcral 12,0 s». Al llegar a 0: «¡ESCÓNDETE!» con cuenta atrás de 4 s y casillas verdes.
3. Prueba Uno se coloca en una casilla verde (p. ej. (1209,1002), tras la columna norte); Prueba Dos se queda en la entrada.
4. Esperado: Uno lee «Te cubriste tras la columna» y no pierde vida; Dos recibe 60-90 de daño y «te alcanzó».
   Registro del servidor: `[SalaPrueba] Prueba Uno a cubierto…` / `Prueba Dos expuesto…`.
5. Reconectar a Dos durante la cuenta atrás: al volver ve el aviso con el tiempo que queda.
6. Salir los dos (`!sala`): el registro no muestra más avisos y la barra desaparece (vuelta a ESPERA).
7. Latencia: repetir con el navegador limitado a 200 ms (DevTools) y comprobar que 4 s siguen dando tiempo.
