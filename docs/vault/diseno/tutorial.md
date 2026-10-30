# Tutorial: consejos y Libro de la Vigía

> 28-oct-2026. Construido, sin probar en el servidor del proyecto y sin publicar (ramas `wip/agentes` y `wip/agentes-cliente`).
> Servidor: `server/scripts/consejos.lua` (opcode 171). Cliente: `client/otclient/modules/game_consejos/` (`catalogo.lua` y `game_consejos.lua`).

## Cómo funciona
- Una ventanita estilo WoW sale **la primera vez** que pasa algo. Lleva icono, título, una a tres frases, la tecla dibujada y una flecha sobre el botón de la interfaz del que habla.
- Nunca salen dos a la vez, y entre uno y otro hay una pausa de 3 s.
- Lo urgente pasa delante: abatido, vida baja y botín. Lo que tienes delante (un monstruo, un NPC con misión, un portal) caduca si te alejas.
- No toman el foco: se puede seguir caminando y escribiendo. Si nadie la cierra, la ventanita se va sola al minuto.
- **Vistos:** por personaje, en el kv del servidor.
- **Apagados:** por **cuenta**, porque quien los apaga ya conoce el juego.
- **Dónde se apagan:** en Opciones > Interfaz («Consejos del tutorial» y «Volver a ver los consejos»), en el Libro y en la propia ventanita.
- **Libro de la Vigía** (K, y en el menú «Más»): todos los consejos ya vistos, por grupos, para repasarlos.
- **Sin el módulo, nada:** el servidor no manda nada hasta que el cliente se presenta (`H`).

## Los 38 consejos
Los ids los guarda el servidor: **no cambiar un id ya publicado**. «Lo pide» dice quién detecta el momento:
- **cliente:** el nivel, los monstruos y NPC cerca, las ventanas abiertas, la vida y el combate.
- **servidor:** con `T|id`.

### Primeros pasos
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| Bienvenido a Vigilia (`bienvenida`) | Al entrar por primera vez | cliente |
| Hablar (`chat`) | Junto a un vecino, o al minuto de jugar | cliente |
| Acercar la vista (`camara`) | A los dos minutos de jugar | cliente |
| El Libro de la Vigía (`guia`) | Tras tus tres primeros consejos | cliente |

### Combate
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| Atacar (`atacar`) | Al ver el primer monstruo | cliente |
| Tus habilidades (`habilidades`) | En tu primer combate | cliente |
| El botín (`botin`) | Al matar el primer monstruo | servidor |
| Vida baja (`vida`) | Con menos de la mitad de vida | cliente |
| Cambiar de objetivo (`objetivo`) | Con dos enemigos cerca | cliente |
| Tus canciones (`bardo`) | En el primer combate de un Bardo | cliente |
| Recargar (`gunslinger`) | En el primer combate de un Gunslinger | cliente |
| Abatido (`abatido`) | La primera vez que caes | servidor |

### Misiones
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| Alguien te necesita (`misiones`) | Al ver a alguien con un «!» dorado | cliente |
| Tus misiones (`diario`) | Al aceptar tu primera misión | cliente |
| Lo que brilla (`brillo`) | Con una misión de recoger o cazar | cliente |
| Misión lista (`entregar`) | Al ver a alguien con un «?» dorado | cliente |
| Contratos (`tablon`) | Al abrir un tablón de contratos | cliente |

### Progreso
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| ¡Subiste de nivel! (`nivel`) | Al subir de nivel la primera vez | cliente |
| El maestro de tu clase (`maestro`) | En nivel 5 | cliente |
| Talentos (`talentos`) | En nivel 10 | cliente |
| Logros (`logros`) | Con tu primer logro | cliente |
| Heroicas (`heroicas`) | En nivel 100 | cliente |

### Mundo
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| El atlas (`mapa`) | En nivel 3 | cliente |
| Destino descubierto (`viaje`) | Al descubrir un destino nuevo | servidor |
| La Piedra de Hogar (`hogar`) | En nivel 4 | cliente |
| Intercambio (`intercambio`) | Al abrir tu primer intercambio | cliente |
| Monturas (`monturas`) | En nivel 10 | cliente |
| Tu primera montura (`montura`) | Con tu primera montura | servidor |
| Correo (`correo`) | Con tu primera carta | servidor |

### Grupo y mazmorras
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| En grupo (`grupo`) | Al entrar en un grupo | cliente |
| Mazmorras en grupo (`buscador`) | En nivel 8 | cliente |
| Una mazmorra (`dungeon`) | Junto al portal de una mazmorra | servidor |
| Arenas (`pvp`) | En nivel 15 | cliente |
| Gremios (`gremio`) | En nivel 20 o con tu primera invitación | servidor |

### Oficios
| Consejo | Cuándo sale | Lo pide |
|---|---|---|
| Oficios (`crafteo`) | Al abrir una mesa de oficio | cliente |
| Las Tierras Grises (`recoleccion`) | Al llegar a Las Tierras Grises | servidor |
| El mercado (`mercado`) | Al abrir el mercado | cliente |
| Tiendas de mercader (`tienda`) | Al pisar un puesto de mercader libre | servidor |

## Cambios del 28-oct
- Activados Gremios, Correo y Cambiar de objetivo, cuyos módulos ya están hechos. El servidor pide Correo al llegar una carta (`correo.lua`) y Gremios al recibir una invitación (`gremios.lua`).
- «Atacar» ya no habla de Alt y clic, que ahora marca el foco (game_apuntar): dice clic o Tab.
- Nuevos: Tus canciones (Bardo) y Recargar (Gunslinger), en el primer combate de esa clase; La Piedra de Hogar (nivel 4); Intercambio (al abrir la ventana).
- «Gremio (G)» en el menú «Más».
- Nuevo: Tiendas de mercader, que pide el servidor la primera vez que pisas un puesto libre de la plaza del mercado (`tiendas.lua`). Usa el icono del tablón del mercado.
- Prueba sin cliente: `scripts/probar-consejos.py` ejecuta los dos archivos reales del módulo con la API de otclient simulada.

## Pendiente
- Iconos propios para Hogar, Intercambio, Bardo y Gunslinger. Ahora reutilizan los de viaje, grupo y habilidades; hacen falta las ilustraciones de PixelLab, que no se hacen en la nube.
- Probarlo en el juego: la flecha sobre cada botón y la ventanita con textos largos.
