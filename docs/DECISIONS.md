# Decisiones

Formato: qué se decidió, por qué, y qué lo haría cambiar.

## D-001 · Servidor: Canary, no TFS (19-oct-2026)
- **Canary** (protocolo 15.25) en vez de **The Forgotten Server** (13.10).
- Por qué: OTClient Redemption y Canary son del mismo equipo y la versión 15.25 coincide en servidor, cliente y paquete de assets. Para 13.10 no hay paquete de assets publicado (dudantas/tibia-client salta de 12.91 a 13.16).
- A favor de TFS, para el registro: código más pequeño y login HTTP integrado (`httpPort`), sin servicio extra.
- Cambiaría si: Canary resulta demasiado acoplado a sistemas de Tibia real (forja, rueda, etc.) como para reemplazarlos limpiamente.

## D-002 · Cliente web: OTClient Redemption principal, compilado a WebAssembly (19-oct-2026)
- El soporte de navegador ya vive en `opentibiabr/otclient` (`browser/`, `Dockerfile.browser`). El fork de OTArchive está detenido desde el 25-jun-2025.
- **Mismo código** para el cliente descargable y el web: los módulos Lua y la UI se comparten tal cual. Solo cambia el transporte (`Connection` TCP vs `WebConnection` WebSocket) y el empaquetado.
- Descartado `davideluque/otclient-web` (TypeScript/PixiJS): solo protocolo 7.6, sería un segundo juego que mantener.

## D-003 · Un solo origen HTTPS para el navegador (19-oct-2026)
- `web` (Caddy) sirve página, `/login.php` y el WebSocket de juego en el mismo host:puerto.
- Por qué: login-server no envía cabeceras CORS. Mismo origen = no hace falta CORS ni el fork `login-server-cors`.
- El WebSocket se reconoce por las cabeceras `Upgrade` en la ruta raíz, porque el cliente abre `wss://host:puerto/` sin ruta.

## D-004 · Datapack `data-canary` y mapa `canary.otbm` (19-oct-2026)
- Datapack mínimo de Canary en vez de `data-otservbr-global` (réplica de Tibia real). Es la base sobre la que se construye lo propio.
- Ciudades del mapa (leídas del .otbm): 1 Montag (5010,4998,7), 2 Tihamah, 3 Tps Room, 4 Nahag Village, 5 Alexandria, 6 Thalom, 7 Katorga, 8 Strongarm.

## D-005 · Builds en contenedor, versiones fijas (19-oct-2026)
- `Dockerfile.x86` de Canary exige un feed NuGet privado (token de GitHub): no se usa. Builder propio `scripts/build-server.sh`.
- `Dockerfile.browser` de OTClient usa emsdk `latest`: se reemplaza por `scripts/build-web.sh` con emsdk **6.0.11** fijo.
- Ambos limitados a 5-6 CPU y `nice 10`: la máquina comparte CPU con los servidores de Eldervale.

## D-006 · Canary viejo de /opt/canary borrado (19-oct-2026, pedido por el usuario)
- Se borraron contenedores, imágenes, código, base de datos y MyAAC del Canary de mayo (protocolo 15.00).
- **Se conservaron** `canary-caddy` y `giga-captcha` (y `Caddyfile`, `caddy-data`, `caddy-config`): ese Caddy publica los puertos 80/443 de todos los demás proyectos. Respaldo del compose: `/opt/canary/docker-compose.yml.bak-pre-borrar-canary-20261019`.
- Pendiente: el `handle` final de `cacas.duckhosting.com.mx` aún apunta a `canary-myaac` (ya estaba caído desde hace 2 semanas).

## D-007 · Publicación por el Caddy compartido (19-oct-2026, con OK del usuario)
- `/opt/canary/Caddyfile` (bloque `cacas.duckhosting.com.mx`): `/ot/*` → `otmmo-web:8080` y el WebSocket en la raíz exacta `/` (solo con `Upgrade: websocket`) → `otmmo-web:8080`. Respaldo: `Caddyfile.bak-2026-10-19-otmmo`.
- ⚠ El Caddyfile está montado como **archivo**: si un editor lo reemplaza (nuevo inode), el contenedor sigue viendo el viejo y `caddy reload` recarga lo viejo. Se aplicó en caliente copiándolo a `caddy-config/Caddyfile.activo` (`/config` dentro del contenedor) y recargando desde ahí. Al reiniciar el contenedor lee el archivo del host, que es idéntico.
- `deploy/.env`: `PUBLIC_HOST=cacas.duckhosting.com.mx`, `PUBLIC_GAME_PORT=7172` (el cliente web lo convierte en 443).

## D-008 · Cuentas desde el cliente con un servicio propio (20-oct-2026)
- OTClient ya trae la ventana «Crear cuenta» con el protocolo de MyAAC (`clientcreateaccount.php`). En vez de instalar MyAAC entero, `server/cuentas/cuentas.py` (Python + PyMySQL) implementa solo esas 6 peticiones.
- `accounts.name` = `"e" + sha1(email)[:31]`: `accounts.email` no es único en el schema y `name` sí; así la BD impide dos cuentas con el mismo email.
- Textos en **cp1252**: el cliente pinta cp1252; en UTF-8 «conexión» sale «conexiÃ³n». Por lo mismo los nombres de personaje van sin acentos ni ñ por ahora.
- El cliente manda el sexo como el **texto** del botón («hombre/mujer» al estar traducido): el servicio acepta ambas formas.

## D-009 · HTTP POST del cliente web: fetch síncrono en tarea aparte (20-oct-2026)
- En WASM, `emscripten_fetch` asíncrono nunca entregaba la respuesta (el hilo del juego no vuelve al bucle de eventos del navegador). Se cambió `Http::post` (`src/framework/net/protocolhttp.cpp`) al mismo patrón que `httplogin.cpp`. `Http::get` y `Http::download` tienen el mismo problema; no se tocaron porque hoy no se usan en la web.
- Arranque: `onRuntimeInitialized` se ignora (no está en `INCOMING_MODULE_JS_API`); el juego arranca desde `postRun`.

## D-010 · HUD flotante y cambio mínimo en C++ del cliente (20-oct-2026)
- `data/setup.otml`: `extended-view-ui: true` (modo 2): mapa a pantalla completa, paneles laterales transparentes, chat arrastrable. La barra de habilidades va centrada abajo y el chat flota abajo a la izquierda (`layoutFloatingHud` en `gameinterface.lua`).
- El chat se desvanece al 25 % tras 6 s sin uso (sondeo cada 400 ms; se despierta con el ratón, con texto escrito o con un mensaje nuevo).
- **Cambio en C++ justificado** (`src/framework/ui/uiwidget.cpp`): la opacidad de un widget hijo se aplicaba al *pool* actual en todas las pasadas de dibujo; en la pasada del mapa ese pool es el del mapa, que se prepara en paralelo, y cualquier panel semitransparente dejaba el mapa negro u oscuro. Ahora solo se aplica en la pasada `FOREGROUND`.
- 19 módulos de Tibia fuera de `game_interface/interface.otmod` (Store, Cyclopedia, Prey, Forja, Rueda, Market, Unjustified Points…); se conservan `game_ruleviolation` y `game_bugreport` porque el menú contextual los llama sin protección.

## D-011 · Instancias de dungeon = copias fijas del mapa (20-oct)

Canary no tiene instancias. La Cripta del Rey Hueco está dibujada **4 veces** bajo tierra
(`scripts/generar-mapa-vacio.py`, `CRIPTA_COPIAS`) y `server/scripts/cripta/cripta.lua` asigna una copia
libre a cada grupo, la puebla al abrirla y la limpia al terminar, al quedar vacía 5 min o a los 45 min.
Todo lo de dentro (administrador, cargas, jefe) lo mueve un único reloj de 500 ms; el jefe es una máquina
de estados con los tiempos en una tabla. Recompensa individual en la mochila, registrada en la tabla
`otmmo_recompensas` (la crea el servidor al arrancar), con bloqueo de 24 h por personaje.
Alternativa descartada: una sola copia con cola (un grupo a la vez). Límite: más grupos simultáneos que
copias esperan; subir `CRIPTA_COPIAS` (y `CFG.COPIAS`) es regenerar el mapa.

## D-012 · Expediciones: bolsa provisional en el servidor (20-oct)

Lo recolectado en Las Tierras Grises no entra en la mochila: va a una bolsa por personaje en la tabla
`otmmo_expedicion` (`server/scripts/expedicion/expedicion.lua`). Se asegura al pisar una zona protegida
(Campamento o Refugio): primero se borra de la base de datos y después se entrega, para que un fallo a
mitad pierda material en vez de duplicarlo. Al morir en la región se pierde el % de la dificultad
(30/50/80), redondeado hacia abajo por material, y queda en una bolsa en el suelo. La dificultad no crea
monstruos distintos: escala el daño recibido y divide el daño hecho (los enemigos «aguantan» más).
Alternativa descartada: objetos reales marcados en la mochila (más fácil de duplicar al moverlos).

## D-013 · Mercado: custodia en la base de datos y liquidación al abrir (20-oct)

El mercado de Refugio (`server/scripts/mercado/mercado.lua`, tabla `otmmo_mercado`) es por ciudad. Publicar
saca el objeto de la mochila primero y después escribe la fila; si la escritura falla, se devuelve. Se
guardan el id, la cantidad y los atributos que escribe el crafteo (nombre, descripción, ataque, defensa,
armadura); otros atributos de Tibia no se conservan. Se compra el lote completo al precio total; la
compra corre en el hilo del juego con consultas síncronas, así que dos compradores no pueden llevarse la
misma oferta. El vendedor no cobra en el momento: lo vendido (precio − 5 %), lo retirado y lo caducado
(48 h) se le entregan al abrir el tablón, marcando la fila como liquidada antes de entregar (si algo falla
a mitad se pierde en vez de duplicarse). Así no hay que tocar a un jugador desconectado. Límite: 10 ofertas
activas por personaje; precio de 1 a 1.000.000. La comisión desaparece (salida de oro).
Alternativa descartada: pagar al banco del vendedor al momento (el saldo en memoria de un jugador
conectado pisaría el de la base de datos).

## Deuda conocida

- **D-SEC-1 · Contraseñas en SHA1 sin sal.** login-server 1.1.4 solo compara `SHA1(password)` (`src/database/account.go:47-53`). Canary ya soporta Argon2 (`passwordType`). Arreglo: parchear login-server para Argon2 (es AGPL-3.0: si lo modificamos y lo servimos, hay que publicar el código). Bloquea abrir el servidor al público.
- **D-SEC-2 · Cuenta `god` del schema.** `server/canary/schema.sql` inserta una cuenta admin con contraseña conocida. `scripts/seed-dev.sh` la bloquea con un hash aleatorio; en producción hay que borrarla o no importarla.
