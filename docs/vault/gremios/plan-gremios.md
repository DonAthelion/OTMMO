# Plan de gremios

> 27-oct-2026. Petición del usuario: «que tener gremio dé alguna forma de ventajas». Solo plan: nada construido.
> Reglas de la [[OT-MMO/lore/biblia-del-mundo-valdren|Biblia]]: sedes en Ciudad Alta (Vigilia), guerras optativas por fuertes/puertos/rutas, **ninguna ventaja de poder indispensable ganada solo por PvP**.

## 0. Decisiones del usuario (27-oct)
| Tema | Decisión |
|---|---|
| Fuerza de las ventajas | **Pequeñas y de comodidad**: sede, banco, cofre, mesa, teletransporte a la sede, estandartes de 1 h (+5 %), +1 emblema en heroica con grupo de gremio, cosmética. Jugar sin gremio sigue siendo viable. |
| Sedes de Ciudad Alta | **Por Renombre + alquiler**: las 3 grandes, para los gremios con más Renombre de la temporada, con alquiler semanal; el resto usa una casa grande normal como sede, con las mismas mejoras. |
| Gestión | **Juego + web**: se funda con el NPC de Vigilia y se gestiona en la ventana G; la web permite invitar, editar la carta y reclutar. |
| Premium | **No da nada al gremio**: las ventajas de gremio se ganan jugando. |

## 1. Lo que ya tenemos
- Canary trae las tablas `guilds`, `guild_ranks`, `guild_membership`, `guild_invites`, `guild_wars`, `guildwar_kills`, más el canal de gremio y la guerra de gremios de Tibia. Hoy hay 0 gremios.
- La web tiene `gremios.php`, pero es solo de lectura: no se puede fundar ni gestionar un gremio.
- Sistemas a los que engancharse: dungeons y heroicas (Emblemas del Faro), raids (por hacer), crafteo por tramos y del Crisol, PvP (arenas y campos de batalla), viaje rápido de la Liga del Puerto, misiones, el Premium (sin diseñar) y las 3 sedes de gremio de Ciudad Alta en el mapa.

## 2. Cómo lo hacen otros juegos
| Juego | Ventajas de gremio | Qué enseña |
|---|---|---|
| WoW Cataclysm (2010-2014) | Niveles de gremio con bonos: +XP, +montura, resurrección masiva, menos reparación | Funcionó, pero **obligaba** a unirse a gremios grandes; Blizzard lo quitó en Warlords of Draenor (2014). Las ventajas de poder separan a los jugadores solos. |
| WoW actual | Banco con pestañas, logros de gremio, monturas y tabardos cosméticos, buscador de gremios | Lo que queda es conveniencia y cosmética. |
| FFXIV (Free Company) | «Acciones» temporales que se compran con créditos de la compañía (+XP, menos durabilidad, +recolección), casa, taller con barcos y submarinos que traen materiales | Ventajas pequeñas, que eligen los propios miembros, pagadas con actividad conjunta. |
| Guild Wars 2 | Guild Hall que se mejora con misiones de gremio semanales, buffs, decoración | Metas semanales cooperativas que dan progreso compartido. |
| Albion | Territorios, hideouts, impuestos y temporadas | PvP de territorio: bueno para los hardcore, duro con la población baja. |
| Lost Ark / BDO | Investigación de gremio, tareas semanales, «sueldo», habilidades de gremio | Progreso visible por contribución, con tope para que no gane solo el que más horas echa. |
| Tibia | Guild halls, guerras, rangos, ranking | Lo social y el prestigio pesan más que los bonos. |

**Conclusión:** las ventajas que funcionan son pequeñas, de conveniencia o de progreso compartido. Se ganan con actividad semanal **escalada por miembro activo** y tienen tope, para que un gremio de 5 personas avance casi igual que uno de 100. Lo que no funciona son los bonos de poder grandes y los rankings que premian solo el tamaño.

## 3. Propuesta para VALDREN
### Fundar y gestionar
- Se funda en Vigilia con el Registrador de Gremios. Pide nivel 20, oro y 3 miembros fundadores.
- Rangos editables: Líder, Oficial, Miembro, Recluta. Permisos: invitar, expulsar, banco y mejoras.
- Ventana de gremio en el cliente (tecla G, estilo VALDREN): miembros, rangos, metas semanales, mejoras, banco y registro.
- Gestión también desde la web: fundar, invitar, carta del gremio, emblema y reclutamiento.

### Progreso: «Renombre» semanal
- Los miembros suman **Renombre** con lo que ya hacen:
  - dungeons y heroicas **en grupo de gremio** (3 o más del mismo gremio);
  - raids;
  - misiones de región;
  - entregas de crafteo y recolección al gremio;
  - arenas y campos de batalla.
- Cada semana hay 3 **Encargos de gremio** (p. ej. «Limpiad la Cripta 3 veces», «Entregad 200 lingotes»). La meta escala por miembros activos esa semana.
- Tope semanal por miembro: el gremio avanza con muchos jugadores un poco, no con uno muchísimo.
- El Renombre sube el **Nivel de la sede** (1-10) y da **Sellos de gremio** para gastar.

### Ventajas (pequeñas y de conveniencia; nada indispensable)
| Tipo | Ejemplos |
|---|---|
| Sede en Ciudad Alta | Se alquila o se gana una de las 3 sedes, o una casa grande normal. Banco compartido, cofre de materiales, mesa de crafteo del gremio, baúl de trofeos de jefes. |
| Mejoras de sede (por nivel) | Teletransporte a la sede desde la piedra de hogar (como la Liga, con recarga); estación de reparación; mesa de crafteo con un 5 % menos de materiales; pabellón de monturas. |
| Estandartes (activos, se compran con Sellos) | Durante 1 h para miembros en zona: +5 % de XP de misiones, +5 % de recolección o −10 % de reparación. Solo uno activo y que no se acumulen, al estilo de las acciones de la Free Company. |
| Bono de grupo de gremio | Dungeon con 3 o más del gremio: +1 Emblema del Faro en heroica y botín de cofre de gremio. Es un pequeño empujón para jugar juntos sin castigar al grupo aleatorio. |
| Cosmética y prestigio | Tabardo o capa con el emblema, monturas y títulos de gremio por logros (primer clear de raid, etc.), nombre en el ranking web. |
| Expediciones (más adelante) | Barcos de la Liga que el gremio envía unas horas y vuelven con materiales, como los submarinos de FFXIV. Encaja con el lore de puertos. |

### Guerras (después, optativas)
- Las de Canary se mantienen: declarar la guerra, aceptarla y contar las muertes.
- Más adelante, la disputa de fuertes, puertos y rutas por temporada que pide la Biblia. Da prestigio y un pequeño impuesto o cosmética, nunca poder indispensable.

## 4. Riesgos
- Población baja: con pocos jugadores, las metas por miembro activo y los topes evitan que un único gremio grande se lo lleve todo.
- Premium: decidir si el Premium da algo al gremio. Recomendación: no, para que el gremio no sea pagado.
- Sedes: solo hay 3. Habría que definir alquiler, subasta o renombre, y qué pasa si el gremio se inactiva.

## 5. Orden propuesto
1. Base: fundar en el NPC, rangos y ventana G (con el canal y la base de Canary). Web de gestión.
2. Renombre, Encargos semanales y nivel de sede.
3. Sedes de Ciudad Alta: banco, cofre, mesa y teletransporte.
4. Estandartes y bono de grupo de gremio.
5. Cosmética (tabardo, títulos y monturas) y ranking web.
6. Expediciones de la Liga.
7. Guerras por fuertes, puertos y rutas.

## 6. Paso 1 «Base»: construido (28-oct)
Sin probar en el servidor del proyecto y sin publicar (ramas `wip/agentes` y `wip/agentes-cliente`).

| Parte | Dónde | Qué hace |
|---|---|---|
| Registrador | `server/scripts/gremios/registrador.lua` | Maese Ivo, en la plaza de la Ciudad Alta (1575, 1372, 6). El líder (nivel 20, 5 000 de oro) dice {fundar} y el nombre; dos personas de **otras cuentas** (distintas también de la del líder) le dicen {firmar} en 15 minutos. Con la segunda firma cobra y funda. |
| Gremio | `server/scripts/gremios/gremios.lua` (opcode 140) | Rangos Líder, Oficial, Miembro y Recluta (niveles 3 a 0) con permisos: invitar, expulsar, rangos y carta. Quien entra empieza de Recluta; solo se actúa sobre rangos por debajo del propio y nadie da permisos que no tiene. Ceder el liderazgo, salir y disolver (el último que sale). |
| Ventana G | `client/otclient/modules/game_gremio/` | Miembros (en línea, rango, clase), invitaciones, carta, rangos y el canal del gremio del motor. Pestañas apagadas para Renombre, Encargos y Mejoras. |
| Web | `web/portada/plugin/otmmo/gremios.php` | Lista y ficha públicas. Con sesión, quien tenga el permiso puede invitar, retirar invitaciones, escribir la carta y el texto de reclutamiento. Los rangos, expulsar y salir siguen en el juego. |

**Nombres de rango.** El motor pone `guild_ranks.name` tal cual al mirar a un jugador, y el cliente pinta cp1252. Por eso ahí va el nombre sin tildes («Lider»). El nombre con tildes («Líder») va en `otmmo_gremio_rangos.nombre`, que es el que leen la ventana G y la web. El motor no relee los rangos de un gremio ya cargado: un nombre cambiado se ve al mirar cuando el gremio se vuelve a cargar.

**Pruebas sin servidor:**
- `scripts/probar-gremios.py`: los dos scripts reales sobre MariaDB con el esquema de Canary. Prueba el acta, las firmas, el cobro, los permisos, los rangos, la carta, expulsar, ceder, salir, disolver y los nombres repetidos.
- `scripts/probar-gremios-web.php`: la ficha, la lista y la de personaje reales. Prueba permisos, CSRF, invitar, retirar, carta y reclutamiento.

**Falta:**
- Probarlo en el servidor del proyecto con tres cuentas, mirando el log: `[Gremios] el gremio ... no se pudo cargar en memoria` indicaría que falló el truco de cargar el gremio con todos conectados.
- Comprobar que Maese Ivo aparece en su sitio y que el canal del gremio se abre al fundar.
