# Trabajo pendiente para sesiones en la nube (28-oct-2026)

Rama `wip/agentes` (repo principal) y `wip/agentes-cliente` (cliente, submódulo `client/otclient`, mismo repo GitHub).
Todo esto quedó **a medias**: lo dejaron agentes que se pausaron. Nada está publicado.
Notas de diseño copiadas del vault en `docs/vault/` (la Biblia del mundo es canon: `docs/vault/lore/biblia-del-mundo-valdren.md`).

## Reglas para trabajar en la nube
- Trabaja **solo en estas ramas**. No toques `main` ni la rama `otclient`, porque de ahí se publica.
- No publiques nada. La publicación y las pruebas con el servidor real se hacen en el servidor del proyecto.
- El cliente (`client/otclient`) es un submódulo. Haz checkout de `wip/agentes-cliente` dentro de él.
- Los Lua y OTUI del cliente están en **cp1252**: edítalos con Python (`encoding='cp1252'`) y usa `grep -a`.
- En los Lua del servidor, revisa la codificación con `file`. Los acentos que se muestran en el cliente van con escapes cp1252, como `\243`.
- Español neutro, sin guiones largos.
- Interfaces: estilo VALDREN (`docs/vault/mundo/estilo-valdren.md`; `client/otclient/modules/game_viaje/valdren.otui`), oro `#c7a86b`, pixel art.
- Opcodes extendidos usados: 101-139, más los nuevos de estos módulos. Los 127-130 están reservados para raids. Antes de elegir uno, compruébalo con grep.
- `server/canary` (el motor) tiene cambios que solo existen en el servidor del proyecto (appearances.dat). Aquí no compiles ni regeneres assets.
- Commits con los trailers del proyecto.

## Tareas
| # | Tarea | Dónde está | Lo que falta |
|---|---|---|---|
| 1 | **Gremios, paso 1** (fundar con el Registrador en Vigilia, rangos, ventana G, gestión web) | `server/scripts/gremios/`, `client/otclient/modules/game_gremio/`, `web/portada/plugin/otmmo/gremios.php`, plan en `docs/vault/gremios/plan-gremios.md` (sección 6), arneses `scripts/probar-gremios.py` y `scripts/probar-gremios-web.php` | **Hecho en la nube (28-oct)**: web terminada, flujo revisado y probado con los arneses sobre MariaDB; el módulo del cliente ya se carga. Falta probarlo en el servidor del proyecto con tres cuentas. |
| 2 | **Correo** en buzones de la Liga (mensajes al instante; objetos y oro en 30 min, o al instante en la misma cuenta; hasta 6 objetos; sin pago contra entrega) | `server/scripts/correo/correo.lua`, `client/otclient/modules/game_correo/`, nota en `docs/vault/correo/correo.md`, arnés `scripts/probar-correo.py` | **Hecho en la nube (28-oct)**: seguridad de objetos cerrada y probada con el arnés, buzones renombrados y nota de diseño. Falta probarlo en el servidor del proyecto y confirmar ahí las posiciones de los buzones que se ponen al arrancar. |
| 3 | **Objetivo**: Tab y Shift+Tab, aro bajo el objetivo, objetivo del objetivo, foco con Alt+clic | `server/scripts/objetivo.lua`, `client/otclient/modules/game_apuntar/`, `game_objetivo/`, nota en `docs/vault/diseno/objetivo.md` | **Revisado en la nube (28-oct)**: aro rojo al atacar a un jugador no hostil, «Ataca a ti», consejo del foco y nota de diseño. Faltan las capturas y la prueba en el servidor del proyecto (aquí no hay cliente compilado). |
| 4 | **Buscador de dungeons (O)**: solo las descubiertas y pestaña Heroicas | `server/scripts/buscador.lua`, `client/otclient/modules/game_buscador/`, `docs/vault/buscador/buscador.md`, arnés `scripts/probar-buscador.py` | **Hecho en la nube (28-oct)**: siembra revisada y ampliada a los cofres únicos de cada mazmorra, probada con el arnés sobre MariaDB; textos repasados. Falta probarlo en el servidor del proyecto con un personaje nuevo y uno antiguo. |
| 5 | **Tutorial** con consejos contextuales desactivables y una guía consultable | `server/scripts/consejos.lua`, `client/otclient/modules/game_consejos/`, nota en `docs/vault/diseno/tutorial.md`, arnés `scripts/probar-consejos.py` | **Hecho en la nube (28-oct)**: 37 consejos (activados Gremios, Correo y Objetivo; nuevos Bardo, Gunslinger, Hogar e Intercambio; «Atacar» corregido), «Gremio» en el menú «Más». Faltan iconos propios para los nuevos (PixelLab) y verlo en el juego. |
| 6 | **Pulido del Gunslinger** (recámara dorada visible, encasquillado claro, cargador de 30) y **sombreros** del Trovador y del Pistolero | `server/scripts/clases/gunslinger.lua`, `modules/game_gunslinger/`, `arte/gunslinger/` (maqueta: `maqueta_hud.py`), `arte/bardo/fuente/sombreros/` | **HUD hecho en la nube (28-oct)**: aguja alineada con las zonas (iba 4 px por detrás: encasquillaba dentro de la franja), rayado dentro del carril y maqueta que dibuja cada estado con el código real. Los sombreros necesitan PixelLab y los assets del servidor: **no los hagas en la nube**. |
| 7 | **Raid R1 «El Primer Farero»** (10 jugadores, nivel 100) | `server/scripts/raid/`, `server/world/instancias/raid_farero.otbm`, `docs/vault/raids/plan-raids.md`, nota en `docs/vault/raids/r1-primer-farero.md`, arnés `scripts/probar-raid.py` | **Revisada en la nube (28-oct), sigue APAGADA**: action ids que chocaban con las Mesetas cambiados (45470/45471), sus piezas ya no salen como fuente de equipo con la raid apagada, plano y llamadas comprobados. Falta medirla con bots de 10, probarla con gente y que el usuario apruebe encenderla. |
| 8 | **Tiendas de mercader** (venta, compra y tienda sin conexión 24 h) | Plan en `docs/vault/intercambio/tiendas-mercader.md` | Sin empezar. Depende del correo. |
