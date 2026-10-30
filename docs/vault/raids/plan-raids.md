# Plan de raids de 10 y 20 jugadores (VALDREN)

Fecha: 26-oct-2026 · Estado: **solo diseño, nada construido** · Para: Canary 3.6.1 + OTClient web, cámara cenital.
Fuentes: [[OT-MMO/lore/biblia-del-mundo-valdren|Biblia]] §10 (raids propuestas), [[OT-MMO/lore/red-de-faros|red de faros]],
[[OT-MMO/dungeons/reglas-dungeons|reglas de dungeons D1-D40]], [[OT-MMO/dungeons/botin-dados|botín a dados]],
[[OT-MMO/dungeons/instancias|instancias]], y el código: `server/scripts/instancias.lua`, `dungeon.lua`, `buscador.lua`,
`grupo.lua`, `botin_dados.lua`, `client/otclient/modules/game_grupo`. Guía visual: `DESIGN.md`.
Todas las cifras son propuestas para una primera versión; se ajustan con grupos reales.

---

## 0. Qué se pide y qué manda la Biblia

- Raids **instanciadas** de **10** y de **20** jugadores, con enemigos y jefes pensados para ese número (roles, separarse,
  interrumpir, cambiar de tanque).
- El menú de grupo debe poder **convertirse en menú de raid** (subgrupos de 5, arrastrar, roles, líder y asistentes,
  marcas, comprobación de listo, raid warnings).
- Los jefes de dungeons y raids **no atacan ni se mueven hasta que alguien los ataca**.

**Canon (Biblia §10, nivel 100):** hay **dos** raids opcionales: *El Primer Farero* (hipótesis 8-10, mecánicas de braseros,
posiciones por tiles y defensa colectiva) y *La Voz del Pozo* (deuda de memoria, refugios y sincronización de sellos).
Ninguna reemplaza al Rey Hueco ni al final de la campaña (niveles 90-100 tiene cierre para quien no hace raids).
Cualquier raid extra es **propuesta nueva** y necesita aprobación de canon (decisión 1).

## 1. Raids propuestas

| # | Raid | Tamaño | Nivel | Dónde / trama | Jefes | Estado de canon |
|---|---|---|---|---|---|---|
| R1 | **El Primer Farero** | **10** | 100 | Bajo el faro de Vigilia: sótano de la torre, la cámara donde se hizo el primer sacrificio. Entrada por el fondo de la cripta de la Guardia (puerta que solo abre la Llave del Farero, misión de 100). | 4 | Biblia §10 (cambia 8-10 a 10 fijo) |
| R2 | **La Voz del Pozo** | **20** | 100 | Profundidad bajo la grieta del Faro del Umbral (región 10), tras el final de campaña. Una manifestación del Pozo, no el Pozo entero. | 5 | Biblia §10 (tamaño nuevo: 20) |
| R3 | **La Linterna Rota** (propuesta) | 10 | 60-70 | Faro de Levante (región 7, Bóvedas): la ruina del farero-tasador; sótano de lentes. Primer contacto con raids, sin gear de 100. | 3 | Nueva; encaja con la tabla de faros |
| R4 | **La Corona Sobrecargada** (propuesta) | 20 | 90-100 | Faro de la Corona, espigón de Puerta Vieja (región 9): donde empezó la sobrecarga. | 4 | Nueva |

Recomendación: **construir R1 y R2 primero** (son canon), dejar R3 y R4 como segunda ola solo si R1 y R2 funcionan.
R1 es la raid de iniciación (10, jefes más cortos); R2 la de 20. R3 sirve para que el grupo aprenda raid antes del 100.

### 1.1 R1 · El Primer Farero (10 jugadores, 4 jefes, ~75-90 min)

Ala única, cuatro secciones bajo la torre (regla D2: sección con suelo y muro propios). Tema: **braseros y posiciones por tiles**.

| Jefe | Rol de la sala | Mecánicas (todas con aviso de 1,5 s mínimo, regla 0.2.2 del estudio de jefes) |
|---|---|---|
| **1 · Los Guardianes de Brasa** (dos, gemelos) | Enseña «dos objetivos» | Cada gemelo tiene su tanque. Si uno muere antes que el otro por más de 15 s, el vivo se enfurece (**cuentas parejas**: los de daño reparten). Se unen con cadena de fuego: **separarlos** más de 6 casillas rompe la cadena; si se acercan, pulso a todos. |
| **2 · Los Siete Braseros** (mecánica de sala, sin cuerpo) | Enseña «posiciones por tiles» | Siete braseros en círculo; la luz se apaga uno a uno. Cada jugador debe estar de pie sobre una **losa marcada** junto a un brasero encendido; 4 de ellos se **reavivan** con la misma losa (interrumpir el cántico de los acólitos). Quien queda fuera de la luz sufre Frío del Pozo. |
| **3 · El Acólito de Ceniza** | «Interrumpir» y «cambio de tanque» | Cántico de 5 s que **debe interrumpirse** (dos interruptores rotan: el Golpe Aturdidor del Guardián o un Cazador). Marca de Ceniza al tanque activo: **a las 4 marcas** hay que cambiar de tanque. Adds: Tizones que caminan hacia el jefe; matarlos antes de que lleguen. |
| **4 · El Primer Farero** | Final: todo junto en 3 fases | **F1** (100-70 %): tanque activo + cambio de tanque; torres de luz (una por subgrupo) que hay que **cubrir con un jugador** cada 40 s. **F2** (70-35 %): el sacrificio forzado: elige a 2 jugadores («Vínculo») ligados por cadena 20 s; los demás los **curan o los separan**; el faro se oscurece (visibilidad reducida a 7×5). **F3** (<35 %): **defensa colectiva**: los 4 braseros externos pierden fuego; el grupo debe **mantener 3 de 4 encendidos** mientras cae daño continuo; rabia a los 10 min. |

Pista de trama al morir el Farero: el sacrificio **no era necesario**; apunta a *La Voz del Pozo*. Botín cosmético: apariencia del Farero.

### 1.2 R2 · La Voz del Pozo (20 jugadores, 5 jefes, ~110-140 min)

Dos alas (norte: «Eco»; sur: «Hondura») y una cámara final. Tema: **deuda de memoria, refugios y sincronización de sellos**.
Cuatro subgrupos de 5, cada uno con 1 tanque, 1 sanador y 3 de daño como forma base (la raid debe poder jugar con
2 tanques + 4-5 sanadores, composición libre; ver decisión 5).

| Jefe | Mecánicas |
|---|---|
| **1 · El Eco de Cenicientos** | «Dividir y reunir». Cada 45 s la sala se parte en dos plataformas (10 + 10) por una grieta; cada mitad tiene su propio tanque; si una mitad muere o se retrasa, la otra recibe el daño por ambas. |
| **2 · Los Carceleros Gemelos** (Carcelero × 2, invocación conocida del brujo) | «Cambio de tanque en cadena». Cada golpe aplica una pila de Grillete; a 3 pilas el tanque debe soltar el jefe. Los grilletes de un subgrupo **encadenan** a 2 jugadores de otro subgrupo: se rompen golpeando el eslabón (3 s, dos jugadores deben ir juntos). |
| **3 · La Tejedora de Deudas** (mecánica estrella: **deuda de memoria**) | Cada jugador acumula **Deuda** (barra visible) cuando recibe sanación de más. A 100 de Deuda, olvida una habilidad (silencio 12 s). Se paga entrando en **Refugios** (círculos de 3×3) que se mueven; cada Refugio admite 5 y se cierra 6 s. Obliga a repartir curas y a rotar refugios por subgrupo. |
| **4 · El Ojo del Pozo** (invocación conocida) | «Línea de visión y secretos». Rayo continuo que gira; columnas donde esconderse (`actionid` 46400, LineaVision). Cada 60 s, el Ojo marca a 4 jugadores: sus rayos **cruzados** deben pasar por un *Sello* sin tocar a otros. |
| **5 · La Voz** (final, 4 fases) | **F1** Sellos: 4 sellos en las esquinas, uno por subgrupo; se activan **a la vez** en una ventana de 5 s (el líder dice «ya» con un raid warning). **F2** Deuda colectiva: todo el mundo gana deuda; los Refugios son escasos (10 plazas para 20): hay que turnarse. **F3** Silencio: la sala se queda a oscuras, solo se ve a 2 casillas; las marcas de raid (calavera, cruz…) guían. **F4** (<20 %): enrabietada, daño sostenido y sellos más rápidos; los sanadores no deben quedar sin maná (la regla del balance: «el maná manda»). |

La victoria **refuerza** la campaña; no la reemplaza ni borra el mundo (Biblia).

### 1.3 R3 y R4 (propuestas, no canon)

- **R3 La Linterna Rota (10, nivel 60-70):** 3 jefes: *El Tasador de Levante* (adds que roban objetos, «interrumpir»),
  *Los Espejos de la Lente* (separarse en dos y reflejar rayos con losas), *El Farero Hueco* (final; cambio de tanque,
  una sola fase 2 corta). Sin mecánica de visión limitada.
- **R4 La Corona Sobrecargada (20, nivel 90-100):** 4 jefes sobre «sobrecarga»: energía en barras compartidas, 4 generadores
  que cada subgrupo defiende, final con contador de carga global. Se define solo si R2 sale bien.

## 2. Escalado de vida y daño por tamaño

El motor fija a la hora de entrar el tamaño (`inst.tamano = #grupo`, ya usado en dungeon.lua). Para raids se fija al
**cerrar la entrada** (empieza cuando el líder la sella), con un tamaño mínimo (8 para raid de 10, 16 para raid de 20)
y un máximo exacto.

| Magnitud | Fórmula | 10 jugadores | 20 jugadores |
|---|---|---|---|
| **Vida del jefe** | `vida4 × (N/4)^0,85` (sublineal: más gente pierde eficiencia; el maná y las curas escalan peor) | ×2,2 de la de 4 | ×3,9 de la de 4 |
| **Daño de golpes al tanque** | `dmg4 × 1,3` fijo | ×1,3 | ×1,45 |
| **Daño raid-wide (pulso a todos)** | por **segundo de ventana**, no por jugador; sube con N: `dmg4 × (N/4)^0,5` | ×1,6 | ×2,2 |
| **Adds por oleada** | `base × N/5`, mínimo 2 | 4 | 8 |
| **Duración objetivo** | jefe de raid **4-7 min** (mayor que los 2-4 de una dungeon: hay fases) | 4-6 min | 5-8 min |
| **Rabia (enrage)** | `vida/dps raid esperado × 2,5` | 12 min | 14 min |
| **Trash entre jefes** | pack = `N/2` ± 1 monstruos (5 para raid de 10), 1-2 packs por pull, 2-3 packs por sección | | |

Reglas de balance (para validar con los bots de `tools/map-editor/balance.sh`, ampliados a 10 y 20):
- **No escalar el daño de golpes al tanque con N** (si el tanque aguanta, aguanta): lo que sube es lo que se reparte.
- Al **nivel mínimo recomendado** la raid debe ser difícil (wipe posible); al **máximo**, cómodo con atención (misma regla que `balance.md`).
- Con 2 jugadores menos del mínimo, la entrada no se abre. No hay «raid a medias» (eso lo resuelve el buscador).
- Gear check: R1 pide ítem medio 80+ por pieza de calidad normal; R2 pide calidad «rara» media. Se mide con los bots (hecho para dungeons).

## 3. Botín y bloqueo semanal

**Botín:** se reutiliza `botin_dados.lua` (Necesidad / Codicia / Pasar, 30 s, dados del servidor). Cambios:
- `BotinDados.cuantas(tamano)`: dungeon = 2 o 3 (hoy); **raid de 10**: 2 piezas por jefe, 3 el final; **raid de 20**: 4 por jefe, 5 el final.
- Calidad de tabla de raid (un peldaño por encima de la de dungeon) en `Equipo.tirarCalidad`.
- La **primera** pieza de cada jefe sigue siendo de la clase de alguien presente (garantiza un candidato de Necesidad).
- **Quien no esté vivo dentro** al morir el jefe no tira (regla actual). Quien muera antes **no pierde su sitio** en la tirada
  si volvió a la sala antes del jefe, a decidir (decisión 6).
- Ventana de botín: apilar hasta 5 tarjetas (300 px) es demasiado en pantalla; en raid se agrupan en una sola ventana
  con lista de piezas («1 de 5»). Cambio de `game_botin`.
- **Ficha del Farero / Ficha de la Voz:** moneda personal, 1 por jefe muerto en la semana; con 6-8 fichas se compra una pieza
  de la raid. Protección contra mala suerte sin romper los dados.
- **Montura rara y apariencias** siguen siendo **personales** (como en Gorruk).

**Bloqueo (lockout):**
- Semanal, por **personaje y por raid**; reinicio el **martes 06:00 hora del servidor** (decisión 7: horario).
- Se bloquea **por jefe** (se puede volver a continuar los jefes que faltan, como en WoW): guardado en un storage
  por (raid, jefe). Los de 10 y 20 de la misma raid **no comparten** bloqueo: son distintas (R1 es de 10; R2 es de 20).
- Una instancia de raid persiste los jefes ya muertos mientras haya al menos un miembro con el bloqueo (hasta el reinicio semanal);
  se cierra a las 3 h sin nadie y un minuto tras la salida de todos.
- Se ve en el buscador de grupo y en la ventana de entrada: «Bloqueada: 2 de 4 jefes» con tiempo restante.
- El ID de la instancia **no** se extiende (sin extensiones al principio; simple).

## 4. Dimensionamiento de las salas

**Hechos del motor** (de `reglas-dungeons.md §0`): el jugador ve **15 × 11** (7 a cada lado horizontal, 5 vertical); el servidor
manda ±15 × ±9; el monstruo te ve a ±11 × ±11. Las reglas D10-D11 de una dungeon (arena ≤ 15 × 11) valen para 4 jugadores;
**con 10-20 no caben todos en una pantalla**, y eso es lo deseado: la raid obliga a que nadie vea toda la sala.

| Concepto | Dungeon (4) | Raid de 10 | Raid de 20 |
|---|---|---|---|
| Superficie útil por jugador | 11×11/4 ≈ 30 | ≥ 30 | ≥ 30 |
| **Arena de jefe** (útil) | ≤ 15 × 11 | **25 × 19** (~475) | **35 × 27** (~945) |
| Forma | cuadrada o redonda 11 | rectangular o redonda de diámetro 21 | rectangular, dos mitades o redonda de 29 |
| Entrada al jefe | ≥ 5 del jefe | ≥ 8 del jefe | ≥ 10 del jefe |
| Pasillo principal | 3-4 | **5-6** (se corre en cola) | **6-8** |
| Sala de trash (pack) | 7 × 7 | 11 × 9 | 13 × 11 |
| Recorrido principal | 250-450 pasos | 500-800 | 700-1 000 |
| Anchura de puerta de barrera | 3 | 5 | 7 |

Reglas propias de raid:
- **R-1: todo aviso debe caber en la pantalla del jugador al que va.** Cada plantilla de mecánica (torre, losa, línea, charco) se
  coloca a ≤ 7 casillas en horizontal y ≤ 5 en vertical de los jugadores responsables, aunque la sala sea mayor.
- **R-2: nadie ve a todo el grupo.** Con 20, los subgrupos tienen **zonas** (norte, sur, este, oeste), así que cada uno se
  ve a sí mismo y a sus vecinos; el marco de raid (§5) sustituye la vista.
- **R-3: las columnas** (LineaVision) se usan para que haya **huecos de escondite** donde se necesiten, 0-8 por arena.
- **R-4: dos entradas de bajada y un respiro** de 25-50 casillas tras cada jefe (hoguera, pausa de descanso, suelo del botín);
  los muertos entran por una **hoguera de raid** (sin penalizar al grupo; ver decisión 4).
- **R-5: luces de contorno** (4 a 8) marcan los bordes; el suelo es firme (≤ 0,40 s/casilla).
- **Plantilla en el mapa:** un hueco de `instancias.lua` es de 64 × 64. Una arena de 35 × 27 cabe en un hueco, pero una raid de 20
  entera (2 alas + cámara) pide **2 huecos contiguos** (128 × 64). Hay que ampliar `Instancias` (ver §6).
- **Memoria:** los huecos no se descargan. Una raid de 10 ≈ 1 hueco, una de 20 ≈ 2. Con 4 copias cada una = 12 huecos de los 1 024;
  precargar solo 1 de cada una.

## 5. El menú de grupo convertido en menú de raid

### 5.1 Reglas

- Un **grupo** (party) se convierte en **raid** cuando el líder pulsa «Convertir en raid» (con ≥ 2 miembros). Hasta **20**; no antes
  de nivel 10, para no confundir al principiante.
- En una raid hay **4 grupos de 5** (G1 a G4). Cada jugador está en un grupo o en «Sin grupo» (banca).
- **Líder** (1): todo. **Asistentes** (hasta 5): invitar, mover jugadores, marcas, raid warnings, comprobación de listo.
  **Miembro:** solo ve y puede marcar su propio rol.
- **Rol** por jugador: Tanque / Sanador / Daño. Valor por defecto: el de su clase (CLASES de `game_grupo.lua`); el líder
  y asistentes pueden **cambiarlo**. En una raid de 20 un tanque puede declararse «Tanque 1», «Tanque 2», para el cambio de tanque.
- **Marcas** (8): calavera, cruz, cuadrado, luna, triángulo, diamante, círculo, estrella; sobre un monstruo o un jugador, visibles a la raid.
  Se sincronizan con la marca de objetivo del cliente (`marcasMapa` ya existe en `game_grupo.lua`).
- **Comprobación de listo:** botón «¿Listos?» (líder y asistentes). Aparece un cuadro con Sí / No y 30 s; los marcos muestran
  ✔ / ✘ / ? (verde / rojo / gris). Resultado en chat: «Listos 18/20 · faltan: Ana, Bruno».
- **Arrastrar y soltar** entre grupos (solo líder y asistentes); un intercambio entre dos ocupados cambia los sitios.
- **Raid warning:** §5.4.

### 5.2 Boceto (ventana de raid, capa 3, 560 × 380 px, plegable al marco compacto)

```
┌ Raid · El Primer Farero ───────────────────────────── 10/10 ┐
│ [¿Listos?] [Marcas ▾] [Aviso ▸]            Líder: Gael ★    │
├──────────────────────────────────────────────────────────────┤
│ Grupo 1                │ Grupo 2                              │
│ ★ T Gael         100%  │   T Ilsa           100%              │
│ ✚ Mara            92%  │ A ✚ Tomas           97%              │
│   D Rufo          88%  │   D Keth            100%             │
│   D Sel           100% │   D Ona             91%              │
│   D Lix           95%  │   D Pim             -                │
├──────────────────────────────────────────────────────────────┤
│ Grupo 3                │ Grupo 4                              │
│ (vacío, arrastra aquí) │ (vacío)                              │
├──────────────────────────────────────────────────────────────┤
│ Sin grupo: [Dara] [Eno]       ✔ 8  ✘ 1  ? 1                  │
│ Clic derecho en un nombre: Ascender · Rol ▸ · Mover a ▸ ·    │
│ Quitar de la raid · Ignorar marca                             │
└──────────────────────────────────────────────────────────────┘
 Símbolos: ★ líder · A asistente · T tanque · ✚ sanador · D daño
```

Tokens `DESIGN.md`: fondo `bg-2`, cabeceras de grupo `surface`, bordes 1 px `border`, ★ y selección en `accent`, vida en `hp`,
✔ en `ok`, ✘ en `hp`, `?` en `text-2`, números en Geist Mono. Estados: hover, drag (borde `accent`), disabled al 50 %.

**Marco de raid en pantalla** (sustituye a los 5 marcos actuales): vista compacta de **cuatro columnas de 5** (una por grupo),
cada celda de 92 × 22 px (nombre corto + barra de vida; maná solo para sanadores), total 4 × 92 + huecos = 380 × 118 px. Se arrastra
por la cabecera y se pliega a una fila de 20 cuadros de 18 px. Las marcas, el ✔/✘ y el icono de rol van a la izquierda de la celda.
Ya funciona con `forma` (columna / fila / rejilla) de hoy: se añade la forma «raid».

### 5.3 Qué pasa con el menú de party de hoy

El marco actual (`G|id^nombre^vocacion^vida%^mana%^lider^cerca~…`, opcode 105, 190 × 44 por miembro) **sigue igual** para grupos de
1 a 5. Solo cuando `raid = true` se activa la forma raid. Esto evita tocar el comportamiento ya probado.

### 5.4 Raid warnings (aviso grande)

- **Quién envía:** solo el **líder y los asistentes**; el servidor lo comprueba (el cliente no manda el nivel, lo conoce el servidor).
- **Cómo:** botón «Aviso ▸» (o `/rw texto` y `/raid texto` para el chat de raid). Límite **80 caracteres**, **1 cada 3 s** por persona
  y 6 por minuto por raid; texto limpio de caracteres de control.
- **Qué se ve:** banda en el centro superior de la pantalla (capa 4), texto 20 px Geist SemiBold, fondo `bg` al 90 % con borde
  `accent` (o `warn` para avisos automáticos del jefe), **5 s** de duración, entrada y salida suaves (sin parpadeo). Una cola de
  **2 avisos** visibles; el nuevo desplaza al viejo. Sonido breve de campana (configurable).
- **Dónde más:** línea en el chat de raid con quién lo mandó; guardado en el registro de la raid.
- **Avisos del servidor:** mismo componente con color `warn`: «Cántico del Acólito en 3 s», «Sellos listos: ¡ahora!», y los que ya
  emiten los jefes. Para quien deba actuar, un aviso **personal** corto («¡Tú tienes la marca!») sube a la misma banda.
- **Accesibilidad:** no depende solo del color (siempre texto), y se puede silenciar el sonido y reducir el tamaño.

## 6. Cómo encaja con el código actual

| Pieza | Hoy | Para raids |
|---|---|---|
| **Instancias** (`instancias.lua`) | Hueco 64 × 64, copia por plantilla, abrir/cerrar, recarga asíncrona | **Reutilizar.** Nuevo: plantillas de **2 huecos contiguos** (`ancho` > 64 → ocupa varios), y que la copia no se cierre al salir el último de la raid mientras haya bloqueo (cierre a los X minutos) |
| **Dungeon** (`dungeon.lua`) | Entrar, `inst.tamano`, barreras, hogueras, reaparición, plano sin niebla (opcode 123) | **Reutilizar.** Nuevo: `tamano` fijado al sellar la entrada, jefes muertos persistentes (por raid), hoguera de raid, `D.escalar(inst, base)` para vida y adds |
| **Jefe ESPERA** (`fortaleza.lua`, etc.) | Ya existe el estado ESPERA «quieto hasta el primer golpe». Aparece en `fortaleza`, `bastion`, `abadia`, `archivo`, `palacio`, `fundicion`, `bateria` | **Auditar** que lo cumplan **todos**, incluidos **cripta** y **gorruk** (no aparece la palabra ESPERA en esos dos archivos: hay que comprobar que no se muevan ni ataquen), y sacar el estado a una función común |
| **Buscador** (`buscador.lua`, opcode 112) | Cola por roles, propuesta, entrada de 2-4 | **Ampliar**: actividades «raid 10» y «raid 20» con cupos por rol (10: 2 T + 2-3 S + resto D; 20: 2-3 T + 4-6 S + resto D), propuesta con aceptación de todos, y «reservar plaza» de bloqueo |
| **Grupo** (`grupo.lua`, opcode 105) | Lee el grupo nativo (party de Canary) y manda `G|…` por segundo | **Reutilizar la party nativa** (hasta 20) como contenedor (compartir experiencia, invitar) y poner una **capa Lua** `Raid` encima: subgrupos, asistentes, roles, listo. Verificar en el fork que `Party` acepta 20 miembros y que el reparto de experiencia no se rompe con 20 |
| **Marco de grupo** (`game_grupo`) | Marcos de 190 × 44, forma columna/fila/rejilla, clic para elegir aliado | **Ampliar** con la forma raid compacta (§5.2) y la ventana de gestión; el flujo de curar al aliado elegido no cambia |
| **Botín a dados** (`botin_dados.lua`, opcode 122) | 2-3 piezas por jefe, 30 s, Necesidad/Codicia/Pasar | **Reutilizar** con `cuantas()` para raids y una tarjeta agrupada para N piezas; fichas y bloqueo nuevos |
| **Equipo** (`Equipo.tirarCalidad`, tabla `otmmo_equipo`) | Calidades de dungeon | Tabla de calidades de raid y piezas de raid (nuevo en `otmmo_equipo`) |
| **Plano de dungeon** (opcode 123) | Plano sin niebla | Dibujar las **zonas** del grupo sobre el plano de la raid |
| **Mecánicas** (zonas PELIGRO/MUEVETE/SEPARENSE/SEGURO, LineaVision, interrupciones del tanque) | Probadas con bots | Reutilizar; nuevo: **torres por subgrupo, losas por jugador, vínculos entre dos jugadores, deuda** |
| **Bots de balance** (`tools/map-editor/balance.sh`) | 4 bots | Ampliar a 10 y 20 bots (carga del servidor aislada); es la forma de medir sin 20 personas |

### Opcodes nuevos (libres desde el 127; ocupados 101-126 sin huecos)

| Opcode | Dirección | Función | Mensajes |
|---|---|---|---|
| **127** `raid` | S→C, C→S | Estado de la raid y gestión | S→C `R|id|raid|lider|asistentes…`, `M|id^nombre^vocacion^rol^grupo^vida%^mana%^listo^marca…~…`, `L|…` (listo); C→S `mover|id|grupo|pos`, `rol|id|rol`, `ascender|id`, `convertir`, `listo`, `salir` |
| **128** `aviso` | S→C | Raid warning y avisos del servidor | `W|nivel|quien|texto` (nivel 1 = líder/asistente, 2 = servidor, 3 = personal) |
| **129** `marca` | ambos | Marcas de objetivo (8) y tablero de marcas | `K|marca|idCriatura`, `U|marca` (quitar) |
| **130** `listo` | ambos | Comprobación de listo | S→C `P|idComp|segundos`, `V|idComp|listos|total|faltan`; C→S `Y|idComp`, `N|idComp` |

Las tres últimas pueden fusionarse en 127 si se prefiere un único canal con sub-comandos; recomendación: **separar 128** (el aviso
no depende del estado de la raid y debe ser barato) y dejar marca y listo dentro de 127.
Todo mensaje a un cliente usa los mismos separadores («|», «^», «~») que el resto; nada con backticks (trampa de `makeEventSource`).

### Archivos nuevos (servidor / cliente)
- `server/scripts/raid/raid.lua` (grupos, asistentes, roles, listo, avisos), `raid/escalado.lua` (vida/daño/adds), `raid/<nombre>.lua` por raid y `raid/bloqueo.lua`.
- `client/otclient/modules/game_raid/` (ventana de gestión, marco compacto, banda de aviso); `game_grupo` se amplía para la forma raid.
- Plantillas `server/world/instancias/raid_primer_farero.otbm`, `raid_voz_pozo.otbm` (más mapa en el vault `mapas/raids/`).

## 7. Jefes que no atacan ni se mueven hasta que los atacan

Una regla común para dungeons y raids:

1. **ESPERA:** el jefe (y sus adds fijos) no se mueve, no lanza habilidades, no apunta; ignora `canSee` de ±11. Solo se despierta con **daño recibido
   de un jugador** o su mascota/invocación (no con aparecer en pantalla, ni con área ajena, ni con otro jefe).
2. **Reinicio** si la arena se queda sin vivos: vuelve a ESPERA con vida completa y adds reiniciados (el estado ya está en `fortaleza.lua`).
3. **Sin atajos:** el jefe no debe poder ser empujado fuera de su sitio por daño de otro monstruo; el jefe ignora «pull» por área, solo daño directo o de un jugador.
4. **Raid:** además, **el primer golpe** también cierra la barrera de la arena (D14) y arranca el contador de rabia.
5. **Auditoría pendiente:** abrir cripta y gorruk para confirmar que el comportamiento coincide con ESPERA. Para los jefes de dungeons futuros (R3, R4) se usa la función común.

## 8. Fases de implementación y estimación

Cifras en **jornadas de una persona** (ordenes de magnitud, sin probar). Hacer diseño → servidor → cliente → pruebas.

| Fase | Contenido | Estim. |
|---|---|---|
| **P0** | Auditoría ESPERA en todos los jefes; función común. Validaciones del §9 (grupos reales de 4) | 1-2 |
| **P1** | `Raid` en servidor (party nativa + subgrupos + asistentes + roles) y opcode 127; ventana de gestión y marco compacto en el cliente | 6-8 |
| **P2** | Raid warnings (opcode 128, límites, banda en cliente), marcas y comprobación de listo | 3-4 |
| **P3** | Instancias: plantillas de varios huecos, persistencia de jefes muertos, `tamano` al sellar, hoguera de raid, bloqueo semanal | 4-5 |
| **P4** | Buscador: actividades raid 10 y 20 con cupos por rol | 2-3 |
| **P5** | **R1 El Primer Farero**: mapa (plano + mapping), 4 jefes, trash, botín con fichas y dados; bots de 10 | 14-18 |
| **P6** | Prueba real con 10 personas, ajuste (2 sesiones) | 3-5 |
| **P7** | **R2 La Voz del Pozo**: 2 alas, 5 jefes, mecánicas nuevas (deuda, vínculos, refugios); bots de 20 | 22-30 |
| **P8** | Prueba real con 20, ajuste, publicación | 4-6 |
| (opc.) | R3 y R4 | 10-14 + 18-24 |

Total para R1+R2: **≈ 60-80 jornadas** (3-4 meses de una persona). El marco y la ventana de raid (P1-P2) se pueden probar sin raids con grupos de 6-10 en una zona de la isla.

## 9. Qué validar antes (regla del proyecto)

La fase 5 (raids) iba **después** de validar las fases 1-4 con jugadores reales (roadmap). Hoy: la fase 1 «falta la prueba de grupo real»,
las fases 2-4 están «construidas y probadas con personajes de prueba», no con gente. Antes de empezar R1:

1. **Prueba de grupo real de 4** en Cripta, Fortaleza y Gorruk: ¿el tanque aguanta, el sanador cura, el botín a dados funciona con humanos?
   Es la prueba de la que depende todo lo demás (pendiente en la fase 1).
2. **Roles reales en juego**: ¿las clases se reparten bien en T/S/D? Si falta un rol la cola del buscador no llena; no vale la pena una raid con el mismo problema.
3. **Carga del servidor** con 20 jugadores y 40-60 criaturas en una instancia + marcos a 1 Hz (`grupo.lua` manda a todos cada segundo): prueba de carga con bots antes de construir.
4. **Party nativo de 20** en el fork de Canary: reparto de experiencia, invitar, `getMembers`.
5. **Cliente web**: ¿20 marcos + banda de aviso + botín sobreviven a 60 fps en un portátil normal? Medir antes de dibujar.

Lo que se puede hacer **ya** sin esperar: P0 (auditoría), el diseño del marco de raid (maqueta HTML) y el trabajo del mapa en papel.
**No** empezar P5 hasta cerrar 1-3.

## 10. Decisiones abiertas

| # | Pregunta | Recomendación |
|---|---|---|
| 1 | ¿Añadir R3 y R4 (no canon) o solo las dos de la Biblia? | Solo R1 y R2 primero; R3/R4 tras validarlas |
| 2 | ¿R1 fija en 10 o variable 8-10 (Biblia)? | Fija 10; mínimo 8 para entrar |
| 3 | ¿La raid corre con party nativa o con un sistema propio? | Party nativa + capa Lua `Raid` (menos código, comparte experiencia) |
| 4 | ¿Qué pasa al morir en raid? | Sin salida al templo: «hoguera de raid» tras 30 s, con un máximo de 3 resurrecciones por jefe; si todos caen, wipe |
| 5 | ¿Composición libre o mínima por rol? | Mínimo 2 tanques y 3 sanadores en la de 20; 1 T y 2 S en la de 10 |
| 6 | ¿El muerto que vuelve antes del jefe puede tirar los dados? | Sí, si está dentro de la sala al morir el jefe |
| 7 | Día y hora del reinicio semanal | Martes 06:00 del servidor (el reinicio ya existe) |
| 8 | ¿Daño de área de curación (Círculo de Sanación) reparte a toda la raid o al subgrupo? | Al subgrupo de 5 (como el aviso de WoW), para que los grupos pesen |
| 9 | ¿Cuántos asistentes? | Hasta 5; el líder puede cambiarlos |
| 10 | ¿Mínimo de nivel para convertir en raid? | 10 (grupo normal sin cambios) |
| 11 | ¿Fichas de mala suerte desde el primer día? | Sí, 1 por jefe, 6-8 por pieza |

## 11. Resumen

- Cuatro raids propuestas, **dos canon primero** (R1 de 10, R2 de 20).
- Escalado sublineal de vida, daño raid-wide con la raíz de N, golpe al tanque casi fijo.
- Salas de 25 × 19 (10) y 35 × 27 (20); los avisos caben en la pantalla del jugador (15 × 11).
- Menú de raid sobre el grupo actual, con avisos por opcode 128 y gestión por 127.
- Antes de nada: **probar 4 jugadores reales** y medir la carga con 20.

## 12. Decisiones del usuario (26-oct)

1. Solo R1 (El Primer Farero) y R2 (La Voz del Pozo) primero; R3/R4 tras validarlas.
2. R1 fija en 10, mínimo 8 para entrar.
3. Hoguera de raid tras 30 s y máximo 3 resurrecciones por jefe; si caen todos, wipe. **En la interfaz debe verse claro cuántas resurrecciones/intentos quedan** (contador visible en el marco de raid y en el aviso de muerte).
4. **Sin composición mínima por rol**: queda a criterio de la raid (no se bloquea la entrada por roles; a lo sumo un aviso informativo).
5. Reinicio semanal el martes 06:00, **configurable desde el panel de administración** (día y hora).
6. Curas de área al subgrupo de 5. **Debe notarse quién está en tu subgrupo** con una marca propia sobre el personaje y en el marco. Quitar la calavera verde actual de los miembros del grupo (no le gusta al usuario) y reemplazarla por esa marca, también en grupos normales.
7. Las decisiones menores 7-11 de la tabla quedan con la recomendación.

## 13. Decisiones del usuario (26-oct, segunda tanda)

1. **Raid final de la expansión: una raid larga estilo Ciudadela de la Corona de Hielo** (≈ 12 jefes en 4 alas que se abren en orden, portal entre alas). Es el cierre de la expansión, después de la región 10 (Umbral de Brasa); R1 y R2 siguen como raids previas.
2. **Progreso guardado como en WoW (bloqueo / raid ID):** al matar el primer jefe quedas atado a ese progreso hasta el reinicio semanal. Se puede salir y volver a entrar: los jefes muertos siguen muertos y los enemigos de las alas limpias no reaparecen. El progreso es **del grupo**: entras en la raid de quien te invita solo si coincide con tu bloqueo (o si aún no tienes uno).
3. **Sin límite de intentos:** se puede seguir intentando toda la semana. Esto **sustituye** al contador de «intentos/wipes que quedan» del §12.3. (Pendiente de confirmar: si se conservan las resurrecciones en combate por jefe.)
4. **Monturas de botín (propuesta aceptada en principio):** escasas y con porcentaje muy bajo, **entran en la tirada Necesidad/Codicia/Paso**, y salen sobre todo en raids. Propuesta: dungeons solo jefe final 0,2 %; raids 1 % por jefe y 2 % el último, más 2-3 monturas exclusivas de raid; máximo 1 montura por jefe; fuera de los jefes de mundo; las 6 actuales (regiones 5-10) pasan a esta regla.
5. **Dungeons heroicas (como WoW)** — construido 26-oct, ver [[../dungeons/heroicas]]: cada dungeon existente (las 11) tiene su versión **heroica**, solo a **nivel 100**, **1 vez cada 24 h por personaje** (bloqueo diario). Da **equipo de nivel máximo**. Misma instancia y plano; jefes y enemigos reescalados a 100 con mecánicas más duras.
6. **Escalera de equipo hasta el endgame:** crafteo de nivel 100 + heroicas → R1 El Primer Farero (10) y R2 La Voz del Pozo (20) → **la raid larga estilo Ciudadela = endgame de la expansión**. Cada escalón da el equipo que hace falta para el siguiente (propuesta: índice de objeto 100 → crafteo/heroica 110 → R1/R2 120 → raid final 130; la raid final pide un mínimo orientativo, no bloqueo duro).
7. **Calidades aprobadas** (100 → 110 → 120 → 130).
8. **Emblemas (como WotLK):** cada jefe de heroica da emblemas a todos los del grupo (y los de raid, emblemas de nivel superior). Un **vendedor de equipo heroico** en Vigilia cambia emblemas por piezas que **forman parte de la escalera** (propuesta: Emblema del Faro → piezas 110; Emblema del Umbral, de R1/R2 → piezas 120 y fichas para mejorar; los de la raid final → 125, por debajo del botín de sus jefes, 130). Sirve de red contra la mala suerte en los dados. Las «fichas de mala suerte» del §10.11 se funden con esto. **Hecho 26-oct para las heroicas** (Emblema del Faro, vendedora Aurelia): [[../dungeons/heroicas]].
9. **Resurrecciones en combate: se mantiene el máximo de 3 por combate de jefe, en raids Y en dungeons** (sin límite de intentos por semana, §13.3).
10. **Abatido en vez de la ventana de muerte (aprobado 26-oct):** a 0 de vida quedas abatido 60 s (sin moverte ni atacar, los monstruos te ignoran); un compañero te levanta con un hechizo de resurrección o a mano (canalización de unos segundos), con poca vida y sin penalización; botón «Ir al templo» para aceptar la muerte (penalización normal), automático al acabar el tiempo; solo y sin grupo, el botón sale enseguida; todos abatidos a la vez = wipe; cada levantamiento en combate de jefe gasta una de las 3.
