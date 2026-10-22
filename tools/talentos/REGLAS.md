# Reglas comunes de los árboles de talentos (OT-MMO)

Decisiones del usuario (22-oct):
- **Especialización + cuadros**: a nivel 10 eliges UNA especialización (define el rol y da su habilidad de firma) y repartes puntos en el árbol de ESA especialización. Cuadros con rangos (0/3, 0/5) como WoW Classic, con toque propio.
- **Puntos**: 1 al llegar a nivel 10 y 1 más cada 2 niveles → nivel L da `floor((L-10)/2)+1` puntos; **46 a nivel 100** (tope futuro: el contenido llegará a 100 y subir debe ser difícil; hoy el tope de contenido es 10).
- **Reinicio**: con oro en un maestro de clase (el precio sube con cada reinicio y baja con el tiempo). Cambiar de especialización = reiniciar.
- Especializaciones: Guardián **Protector** (tanque) y **Verdugo** (daño cuerpo a cuerpo). Cazador **Bestias** (el lobo y más bestias) y **Puntería** (arco). Druida **Sanación** (cura), **Amparo** (apoyo con bendiciones y escudos, cura algo) y **Tormenta** (daño de naturaleza, aún cura un poco). Hechicero **Fuego**, **Hielo** y **Arcano**.
- Ninguna especialización del Druida se queda solo como curandero. Todas las de daño deben poder jugar solas en el área 1-10.

## Forma del árbol
- 7 filas × 4 columnas. La fila `f` se abre con `5*(f-1)` puntos gastados en el árbol (fila 7 = 30 puntos ≈ nivel 68).
- 13 a 15 talentos; **55 a 60 rangos en total** (con 46 puntos no se puede tener todo: hay que elegir).
- Rangos permitidos: 1, 2, 3 o 5.
- **Fila 4**: una habilidad activa nueva (1/1).
- **Fila 7**: la habilidad definitiva (1/1), que requiere un talento de la fila 6 al máximo.
- `requiere`: id de un talento de una fila anterior que debe estar al máximo; se dibuja con una flecha, así que debe estar **en la misma columna** (flecha recta hacia abajo) o en la fila inmediatamente anterior y columna vecina (flecha en L). Usar con mesura (3 a 5 por árbol).
- La habilidad de **firma** (al elegir la especialización, nivel 10) no está en el árbol: va aparte.

## Qué se puede implementar (Canary + nuestros scripts Lua)
Diseña solo con estas piezas:
- **Atributo**: vida máx +%, maná máx +%, armadura +N, velocidad +N, nivel mágico +N, distancia +N, cuerpo a cuerpo +N, escudo +N, regeneración de vida/maná por tick.
- **Mejora** de una habilidad existente o de la especialización: daño/curación +%, tiempo de espera −s, coste de maná −%, duración +s, área mayor, carga más corta, añade un efecto (ralentizar, aturdir N s, raíces, quemadura/veneno/sangrado en el tiempo, curación en el tiempo, escudo que absorbe N de daño).
- **Crítico**: +% de probabilidad / +% de daño crítico (nuestro callback de daño).
- **Disparador**: al golpear / curar / recibir daño / matar, N % de probabilidad de un efecto de la lista.
- **Amenaza**: +% o −% de amenaza generada (`server/scripts/amenaza.lua`).
- **Mascota** (Cazador): vida/daño del lobo +%, el lobo provoca, una segunda bestia, curar al lobo, etc. (`clases/cazador.lua`).
- **Activa**: habilidad nueva con nombre, coste de maná, espera, carga (si tiene, en ms), alcance y efecto concreto.
- Evitar: invisibilidad, vuelo, control mental, resucitar en combate, cosas que necesiten interfaz nueva.

Habilidades que ya existen (`server/scripts/clases/*.lua`; léelas para las fórmulas):
- Guardián: Provocación, Muro de Escudos, Golpe Aturdidor.
- Druida: Curación Directa, Regeneración (carga), Raíces.
- Hechicero: Proyectil Arcano, Nova de Hielo (carga), Escudo Arcano.
- Cazador: Disparo Certero, Lluvia de Flechas (carga), Llamar al Lobo (+ el lobo).

## Íconos
Elige cada ícono por su número en `iconos-tibia.png` (hoja `spell-icons-32x32.png` del cliente, 187 íconos, índice = columna). Léela con Read. Prefiere íconos que se lean bien con el tema; no repitas ícono dentro de una especialización; evita las runas (60-92) salvo que encajen mucho.

## Texto
Español neutro. Nombres evocadores y cortos (1-3 palabras), estilo dark fantasy, nada de nombres de WoW tal cual. Efecto ≤ 110 caracteres, con los números por rango entre llaves: «Proyectil Arcano hace {5/10/15} % más daño.». Sin rayas (—). Sin emojis.

## Entrega
Escribe `<clase>.json` en este directorio con esta forma exacta:
```json
{
  "clase": "hechicero",
  "especializaciones": [
    {
      "id": "fuego", "nombre": "Fuego", "rol": "Daño a distancia", "lema": "una línea de fantasía",
      "color": "#d0703a",
      "firma": { "nombre": "...", "icono": 25, "mana": 20, "espera_s": 6, "carga_ms": 1500, "alcance": 5, "efecto": "...", "implementacion": "nota técnica breve" },
      "talentos": [
        { "id": "chispa", "nombre": "...", "fila": 1, "col": 1, "rangos": 5, "tipo": "atributo|mejora|critico|disparador|amenaza|mascota|activa",
          "icono": 26, "requiere": null, "efecto": "texto con {1/2/3/4/5}",
          "activa": null,
          "implementacion": "nota técnica breve (qué función/archivo tocar)" }
      ]
    }
  ]
}
```
Para `tipo: "activa"` rellena `activa` con `{ "mana", "espera_s", "carga_ms", "alcance", "efecto" }`.
Comprueba al final con un script: filas 1-7, columnas 1-4 sin choques, rangos totales 55-60, `requiere` válido (misma columna o fila anterior/columna vecina), fila 4 y fila 7 con su activa.
