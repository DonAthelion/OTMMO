# OT-MMO · Panel de administración

register: product

## Usuarios
El equipo que opera el servidor OT-MMO (Canary 3.6.1): el dueño del servidor y, más adelante, unos pocos moderadores
(rol Lector), mapeadores (rol Mapeador) y administradores. Lo abren a menudo de noche, en el mismo monitor donde juegan o
editan el mapa, en un cuarto con poca luz, para una tarea concreta: ver quién está dentro, buscar un personaje, banear o
levantar un baneo, sacar a alguien atascado al templo, o comprobar un mapa antes de publicarlo.

## Propósito
Operar el servidor sin abrir una terminal ni la base de datos: leer el estado real (protocolo de estado de Canary, no la
tabla players_online), hacer las pocas escrituras seguras (baneos, mover desconectados) con registro de quién hizo qué, y
ensayar en seco la publicación de mapas. Las acciones que reinician el juego van detrás de una autorización explícita.

## Tono y marca
Hermano del panel de Eldervale: oscuro carbón, un único acento dorado (#c7a86b), sobrio y fiable. Herramienta, no
escaparate: la interfaz desaparece en la tarea. Español neutro, frases cortas, verbos concretos.

## Anti-referencias
Plantillas SaaS con números gigantes en tarjetas iguales; morados/neón; brillos; animaciones decorativas; tarjetas dentro
de tarjetas; textos de relleno.

## Principios
1. El estado real primero: si un dato puede estar atrasado (players_online), se dice al lado.
2. Lo peligroso se ve peligroso y pide confirmación; lo que reinicia el juego no se puede pulsar sin autorización.
3. Densidad de herramienta: tablas legibles, números tabulares, nada de relleno.
4. Funciona en el móvil (consultar y banear desde el teléfono).
