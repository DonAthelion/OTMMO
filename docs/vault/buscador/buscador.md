# Buscador de grupo por rol (22-oct-2026)

Punto 4 del roadmap. Como el «Dungeon Finder» de WoW: marcas tu rol y las mazmorras, el buscador junta **1 Protector + 1 Sanador + 2 Daño** por orden de llegada, avisa a los cuatro («¡Grupo listo!», 30 s) y, si todos aceptan, forma el grupo del juego con el Protector de líder y los mete dentro.

- Tecla **O** (la I ya es «Personaje») y botón de la **bola de cristal** en el micromenú, tras la corona del grupo.
- Servidor: `server/scripts/buscador.lua` (opcode 112). Cliente: `client/otclient/modules/game_buscador/`.
- Sin construir, sin commit, sin publicar (falta `build-web.sh`).

## Reglas (decisiones por defecto; se pueden cambiar)

| Clase | Roles | Sugerido |
|---|---|---|
| Guardián | Protector o Daño | Protector (Verdugo → Daño) |
| Druida | Sanador o Daño | Sanador (Tormenta → Daño) |
| Cazador | Daño | Daño |
| Hechicero | Daño | Daño |

- El rol sugerido sale de la rama de talentos; se puede marcar otro que la clase permita (o varios: el buscador elige).
- **Mazmorras:** la Fortaleza de los Bandidos (nivel 8-12) y la Cripta del Rey Hueco (nivel 1+). Cada una publica su ficha (`Fortaleza.FICHA`, `Cripta.FICHA`) y el buscador entra con su propia función (`Fortaleza.entrar`, `Cripta.entrar`): no duplica copias ni lógica.
- Con la Cripta bloqueada hoy («Ya recibiste su botín hoy») no te puedes apuntar a ella.
- **Grupo ya formado:** lo apunta el líder y entra entero; los demás del grupo van con todos los roles de su clase y el buscador completa los huecos. Si el grupo cambia mientras espera, sale de la cola.
- **¡Grupo listo!:** 30 s. Quien rechaza o no contesta sale de la cola; los demás vuelven con su antigüedad.
- Solo en la isla y fuera de combate (`Hogar.enIsla`, `Hogar.enCombate`, los mismos de la Piedra de Hogar): ni en combate, ni dentro de una mazmorra, ni en una expedición. Al aceptar se vuelve a mirar: si alguien entró en combate, se le retira el «sí» y el grupo espera.
- Los rechazos del servidor salen **dentro de la ventana** (en óxido, 6 s), además del aviso del centro, que la ventana tapaba.
- Mientras esperas: pastilla arriba al centro «Buscando grupo · 01:23» (con clic abre la ventana) y, en la ventana, qué le falta al grupo que se te está armando («Faltan: Protector · Daño»).

## Probado en el juego (22-oct, cuatro personajes kit en pestañas propias)

- Ventana: roles con objeto de Tibia (escudo, ankh, espada), los que tu clase no puede apagados, «Sugerido» en oro; mazmorras con nivel. Con ratón real: marcar Sanador, quitar Daño, quitar la Cripta, «Buscar grupo»; y abrir desde la bola de cristal del micromenú.
- Cola: druida (Sanador), cazadora y hechicero (Daño); el «Faltan» de cada uno se actualiza solo y el tiempo se conserva aunque se recargue el módulo.
- Al apuntarse el guardián: «¡Grupo listo!» a los cuatro, ordenados por rol, cuenta atrás. Aceptar con ratón y por Lua; «3 de 4 aceptaron», «Aceptó» en verde, botones bloqueados.
- Con los cuatro «sí»: grupo del juego con Kitguardian de líder (escudo amarillo) y los tres de miembros; los cuatro dentro de la copia 1 de la Fortaleza con sus objetivos.
- Vencimiento: tardé más de 30 s y los cuatro salieron de la cola, como dice la regla.
- Grupo ya formado: el druida (no líder) intenta apuntarlo → «Solo el líder del grupo puede apuntar al grupo»; el líder lo apunta → aviso al instante con el druida de Sanador; el druida rechaza → «Kitdruida rechazó: el grupo sale de la cola».
- En combate (druida rodeado de lobos) → «No puedes usar el buscador en combate»; así se vio que la ventana tapaba el aviso y se añadió el aviso dentro de la ventana (probado: «Marca al menos un rol.»).

![[OT-MMO/buscador/capturas/ventana.png]]
![[OT-MMO/buscador/capturas/en-cola.png]]
![[OT-MMO/buscador/capturas/grupo-listo.png]]
![[OT-MMO/buscador/capturas/dentro-fortaleza.png]]
![[OT-MMO/buscador/capturas/grupo-formado-y-rechazo.png]]
![[OT-MMO/buscador/capturas/aviso-en-ventana.png]]
![[OT-MMO/buscador/capturas/micromenu.png]]

## Pendiente

- Publicar el cliente (`build-web.sh`) y commit.
- Sonido del «¡Grupo listo!»: el cliente no trae sonidos (`data/sounds` vacío).
- El reparto es voraz por antigüedad: con colas largas puede no ver una combinación posible; probar más órdenes si pasa.
- Los demás de un grupo ya formado no eligen rol (van con todos los de su clase).
- Si la mazmorra está llena al aceptar, el grupo queda formado pero no entra (la mazmorra avisa «está llena»).
- Sin probar: la Cripta por el buscador, el bloqueo diario de la Cripta, alguien que se desconecta con el aviso abierto.
