# Balance de dungeons con bots (23/24-oct-2026)

Objetivo (usuario, 23-oct): cada dungeon un reto justo para su rango. Al nivel mínimo **difícil** (algún wipe
posible), al máximo **cómodo con atención**; jefes **2-4 min**; dungeon completa **15-25 min**.

## Método

- Canary AISLADO (`tools/map-editor/balance.sh`, encima de `probar-juego.sh`), nunca el servidor real.
- 4 bots «Qa»: Guardián (tanque, rama Protector), Druida (sanador, Sanación), Cazador (Puntería), Hechicero (Fuego).
  Bots en `tools/map-editor/sonda/bot_balance.lua`; lanzan los hechizos reales (su `onCastSpell`, capturado por
  `sonda/bot_cabecera.lua`) con maná, esperas y espera global de 1 s.
- Realistas, no inflados: nivel exacto, **equipo de misión/botín del tramo** (calidad normal: T8 misión de nivel 8,
  T12 + botín de la Fortaleza, T13/T17 Tierras Altas y Gorruk, T24/T28 Cenagal), habilidades de arma/escudo
  10 + 2×nivel, talentos de su nivel (5+5+resto en la fila 1-2 de su rama), solo hechizos de su nivel, 5 pociones
  de vida y de maná con la espera compartida de 60 s en combate.
- IA: el tanque provoca/grita a los sueltos, usa Muro de Escudos bajo 45 %, guarda el Golpe Aturdidor para
  INTERRUMPE; el sanador cura al más herido (umbral 65 %, 50 % si le queda <35 % de maná), Regeneración al tanque,
  Círculo de Sanación con 3 heridos; los de daño siguen su rotación y con jefe matan antes los adds. Todos salen de
  las zonas PELIGRO/MUEVETE/SEPARENSE y entran en las SEGURO con **0,7 s de reacción**; AGRUPENSE = al tanque.
  Entre packs descansan hasta vida ≥85 %, maná del sanador ≥70 %, resto ≥30 %.
- Muerte: desde el 23-oct es la nativa (templo y volver). El bot no reconecta: la emula con **60 s fuera** y vuelve
  en la última hoguera con todo lleno. Wipe = los 4 caídos a la vez.
- Caminos: BFS por casillas en 4 direcciones a la velocidad real del personaje; escaleras y trampillas se
  teletransportan y se suma el tiempo estimado («camino teletransportado»).

Limitaciones: ESCONDETE sin zona SEGURO no se sabe esquivar (la Cripta sí pinta SEGURO). Interrumpir solo con el
Golpe Aturdidor del tanque. Una pasada por nivel y configuración: la varianza entre pasadas iguales es grande
(Garra ×1 a nivel 8: 40 s y 107 s), los números son orientativos.

## Hallazgos generales

- **El maná manda.** En combate el maná sube 1 %/2 s: a nivel 8 los de daño se vacían en ~15 s y el daño
  sostenido del grupo cae a ~10-15/s. Con más vida un jefe no se alarga de forma lineal: se alarga y además se
  vuelve mucho más peligroso (sanador sin maná).
- **La armadura anula a los packs cuerpo a cuerpo**: con el equipo de misión el tanque recibe 0-3 de daño por
  segundo de casi todos los packs. El multiplicador de daño se aplica después de la armadura (onHealthChange), así
  que un golpe que la armadura para del todo sigue en 0: solo sube lo que ya pasaba (arqueros, hechizos, jefes).
- **El salto 8→12 es enorme** (firma de rama a nivel 10, el doble de maná): con el mismo multiplicador el Domador
  dura 253 s a nivel 8 y 100 s a nivel 12. Se priorizó: mínimo difícil, máximo cómodo.

## Fortaleza de los Bandidos (8-12)

| Pasada | Garra | Domador | Varg | Caídas / wipes | Total |
|---|---|---|---|---|---|
| Antes ×1, nivel 8 | 40-107 s | 13-25 s | no muere (502 s, 7 caídas) | 7 / 0-1 | >17 min sin terminar |
| Antes ×1, nivel 12 | 11 s | 4 s | 116 s | 1 / 0 | 9,5 min |
| Prueba 1 (packs 1,2/1,5; Garra 3; Dom. 5; Varg 0,8), nv 8 | 102 s | 183 s | wipe a los 128 s | 2 / 1 | — |
| Prueba 1, nivel 12 | 87 s | 58 s | 67 s | 0 / 0 | 10,6 min |
| Prueba 2 (packs 1,5/1,3; Garra 4; Dom. 6,5; Varg 1), nv 8 | 524 s | 243 s | 2 wipes (~40 % vida) | 10 / 2 | >27 min |
| Final (Varg 0,65), nivel 12 | 56 s | 100 s | 94 s | 0 / 0 | 10,7 min |
| Final (Varg 0,65), nivel 8 | 114 s | 253 s | 2 wipes (35-40 %) | 8 / 2 | ~17 min hasta Varg |
| Final (Varg 0,6), nivel 8, solo Varg desde fresco | — | — | 96 s, sanador al 10 % | 0 / 0 | — |

Multiplicadores (server/scripts/dungeon_balance.lua): packs vida ×1,5 daño ×1,3 · Sargento Garra vida ×3 ·
Domador vida ×6,5 daño ×1,3 · Varg vida ×0,6 · Perro de Guerra ×1 (también es la jauría).
Lo que mata a nivel 8 es la **jauría de Varg** (4 perros a por sanador y daño con todos sin maná).
A nivel 12 la Fortaleza queda cómoda y corta (≈11 min, por debajo de 15): subir más la vida la haría imposible
a nivel 8. Recomendación: si se quiere 15 min también a nivel 12, el rango tendría que ser 9-12 o 10-12.

## Élite (27-oct-2026)

Pedido del usuario: «los monstruos normales en dungeon deben ser Élite como lo hace WoW, más retadores que los
monstruos normales». **Sin publicar** (scripts en `server/scripts`, que el servidor real cargará en su próximo reinicio;
cliente sin compilar para publicar).

### Qué hace

- **Quién**: todo monstruo de un *pack* (`Inst:pack` de `dungeon.lua`), normal y heroica. Jefes y sus adds no.
- **Vida y daño** (`dungeon_balance.lua`): `DB.ELITE` general y `elite = { vida, danio }` por dungeon; es el multiplicador
  FINAL (sustituye al general de la dungeon, la Fortaleza no se multiplica dos veces). El daño del élite se aplica
  **antes de la armadura** (EventCallback `creatureOnCombat`, como la heroica): con el ×1,3 de antes, aplicado después, el
  tanque recibía 0-15 de daño en un pack entero. En heroica, el reescalado heroico va encima (sin medir).
- **Se nota**: al mirarlo «Ves un arquero bandido (Élite).»; opcode **139** `E|id,id,…` (los élites vivos de la copia,
  a cada miembro dentro y otra vez al reconectar) → módulo `game_elite` del cliente: marco de oro y hierro con dos alas
  alrededor de la barra de vida (dibujado por el propio cliente: `Creature::setHealthBarFrame`, C++ nuevo, porque
  `attachWidget` daba coordenadas basura en el cliente web) y, en el marco de objetivo, «Élite» en oro y un dragón dorado
  (PixelLab) guardando el retrato.
- **Una habilidad por tipo** (`dungeon_elite.lua`, con los avisos de jefe a escala pequeña):
  - cuerpo a cuerpo: **Furia** bajo el 30 %, una vez: +50 % de daño y más velocidad, aviso DEFIÉNDETE a su objetivo;
  - distancia/mago: **Golpe cargado** cada 14 s: zona roja en cruz sobre su objetivo 2 s, 12-16 % de su vida (×élite);
  - sanador: **Sanar aliado** cada 12 s si un élite cercano está bajo el 70 %: canaliza 2 s (INTERRUMPE), cura un 30 %;
  - bestia: **Aullido** al entrar en combate, una vez: llama al élite quieto más cercano (≤ 5 casillas).
  - Tipo por nombre (`DungeonElite.TIPOS`) o por `targetDistance`. «ninguna» donde el monstruo ya canaliza con su
    propio script (Chamán Orco de Gorruk, Farolero del Bastión).

### Multiplicadores finales

| Dungeon | Élite vida / daño | Estado |
|---|---|---|
| Fortaleza (8-12) | ×1,5 / ×1,4 | medido |
| Gorruk (16-20) | ×2,5 / ×1,7 | **sin medir** (entre Fortaleza y Cripta) |
| Cripta (22-26) | ×4 / ×2,2 | medido |
| Archivo (66-70) | ×3 / ×1,8 | medido |
| General (Abadía, Bastión, Fundición, Santuario, Batería, Palacio, Cámara) | ×3 / ×1,8 | **sin medir** (= Archivo) |

### Mediciones (bots, mismo método que arriba; harness propio `otmmo-juego-elite`/`-elite2`)

| Pasada | Packs (pelea) | Tanque en packs | Sanador (maná mín.) | Caídas / wipes | Total |
|---|---|---|---|---|---|
| Fortaleza 8, antes | 41-77 s | 0-3 /s (0-111 en todo el pack) | 86-100 % | 1 / 0 (jefes) | 10,5 min |
| Fortaleza 8, élite ×2,5/×1,6 | 69-386 s | 3-4 /s | 0-28 % | 3 / tanque muerto en P4 | sin terminar |
| Fortaleza 8, élite ×1,8/×1,4 | 27-100 s | 1-7 /s | 0-55 % | 6 / 1 (P5) | 22,0 min |
| Fortaleza 8, élite ×1,5/×1,4 | 29-58 s | 0-2 /s | 20-39 % | 0 en packs (2 wipes en Garra, jefe sin cambios) | parcial (fallo del bot) |
| Fortaleza 12, antes | 9-98 s | 0 /s | 91-100 % | 0 / 0 | 12,4 min |
| Fortaleza 12, élite ×1,8/×1,4 | 14-83 s | 0-1 /s | 53-100 % | wipe en P4 (6 élites) | — |
| Fortaleza 12, élite ×1,5/×1,4 | 12-100 s | 0-2 /s | 83-100 % | 0 / 0 (P4: el bot se colgó) | ≈ 12-13 min en dos tramos |
| Cripta 22, antes | 4-76 s | 0-1 /s | 91-100 % | 0 / 0 | 8,0 min |
| Cripta 22, élite ×2,5/×1,7 | 8-38 s | 0-9 /s | 50-100 % | 0 / 0 | 9,5 min |
| Cripta 22, élite ×4/×2,2 | 10-104 s | 2-18 /s (picos 51 en 5 s) | 43-96 % | 0 / 0 | 10,9 min |
| Cripta 26, antes | 3-44 s | 0-1 /s | 93-100 % | 0 / 0 | 7,8 min |
| Cripta 26, élite ×4/×2,2 | 10-144 s | 5-21 /s (picos 72) | 43-96 % | 0 / 0 | 12,5 min |
| Archivo 66, antes (jefes muertos al llegar) | 6-27 s | 0-50 /s | 100 % | 0 / 0 | 4,7 min |
| Archivo 66, élite ×3,5/×2 | 27-85 s | 16-89 /s | 94-100 % | 0 / 0 | 8,2 min |
| Archivo 66, élite ×3/×1,8 | 21-48 s | 32-104 /s (picos 205) | 96 % | 5 en P2 / 0 | 7,0 min |
| Archivo 70, antes | 10-57 s | 0-33 /s | 100 % | 0 / 0 | 5,1 min |
| Archivo 70, élite ×3,5/×2 | — | — | — | wipe en P2 (12 caídas) | — |
| Archivo 70, élite ×3/×1,8 | 22-94 s | 18-93 /s (picos 217) | 96 % | 0 / 0 | 7,7 min |

### Lectura

- **Objetivo cumplido en los packs**: antes el tanque no recibía casi nada en ningún pack; ahora los packs le hacen 2-21 /s
  (Cripta) y 18-104 /s (Archivo) con picos del 10-12 % de su vida por segundo, y a nivel mínimo de la Fortaleza el sanador
  baja al 20-40 % de maná en cada pack. A nivel máximo no hubo wipes en trash con los multiplicadores finales.
- **20-30 min no se alcanza con bots**: los bots tardan 8-13 min (Archivo sin jefes, 7-8 min). Los bots no se paran,
  no se pierden y van en línea recta; además los jefes (sin tocar) son cortos con los bots (Campeón Caído 11-15 s,
  Capitán Osario 10-45 s). Subir más la vida del trash para estirar el tiempo hace que a niveles bajos el grupo se quede
  sin maná (la Fortaleza con ×2,5 no se pudo terminar). Si se quiere 20-30 min, hay que alargar los jefes o añadir
  packs, no inflar el trash.
- **El sanador de los bots casi no gasta maná a nivel 66-70** (96 %+): los bots llevan el mejor equipo de
  `equipo/semilla.lua` de su nivel, probablemente mejor que el de un jugador real. Con jugadores, el Archivo apretará más.
- **El P4 de la galería de la Fortaleza** (2 perros, 2 matones, carcelero y contable: 6 élites) es el pack más duro del
  juego para su nivel; con vida ×1,8 mata a nivel 12. Por eso la Fortaleza se queda en vida ×1,5.

### Limitaciones de la medición

- El bot se **cuelga a veces en la galería de la Fortaleza** (P4, ya pasaba en la pasada «antes» sin élites): deja de
  registrar y los Qa siguen sin IA, así que las caídas posteriores no cuentan. Se repitió desde el paso 8 (`DESDE=8`).
- Una pasada por configuración; la varianza es grande (Garra a nivel 8: 0 a 2 wipes sin cambiar nada).
- Bots nuevos para medir: rutas de la **Cripta v2** y del **Archivo** (los jefes del Archivo se matan al llegar con el paso
  `matar`), y equipo de nivel > 30 sacado de `EquipoSemilla` (`tools/map-editor/sonda/bot_balance.lua`).
- Sin medir: Gorruk, Abadía, Bastión, Fundición, Santuario, Batería, Palacio, Cámara y todas las heroicas.

### Capturas (cliente web contra el Canary aislado, Fortaleza)

![[OT-MMO/dungeons/capturas-elite/01-fortaleza-elite-objetivo-y-barras.png]]
![[OT-MMO/dungeons/capturas-elite/02-objetivo-dragon-zoom.png]]
![[OT-MMO/dungeons/capturas-elite/03-barra-elite-zoom.png]]
![[OT-MMO/dungeons/capturas-elite/04-golpe-cargado-zona.png]]
![[OT-MMO/dungeons/capturas-elite/05-mirar-elite.png]]

Crítica (Impeccable + Taste) sobre las capturas: el primer dragón miraba hacia el retrato y el hueco le cortaba la cabeza;
se reflejó para que mire hacia fuera con el ala apoyada en el marco. La primera barra llevaba una cresta que tocaba el nombre:
quitada. El marco de la barra es discreto a propósito (la guía prohíbe ornamentos que tapen el mundo): se lee por el aro de oro
y las dos alas, no por tamaño. Pendiente: las alas de la barra son muy pequeñas en zooms de mapa grandes.
