-- OT-MMO: beneficios y perjuicios arriba a la izquierda, estilo WoW, con el tiempo que les queda.
-- El servidor (server/scripts/estados.lua) manda por el opcode 121 la lista de estados del jugador:
--   «E|clave^c^ms^total^extra~...»  c = b (beneficio) | p (perjuicio) | n (neutro); ms = -1 si es permanente.
-- Entre mensaje y mensaje la cuenta atrás es local. Fila de beneficios y debajo la de perjuicios (con borde del color
-- de su tipo). Sustituye a la columna de íconos de estado de Tibia (game_healthcircle/statusiconbar.lua), que ya no
-- se muestra.
local OPCODE = 121
local MARGEN = 12 -- px desde la esquina del mapa (escala de 4 de la guía)
local PASO = 36 -- celda de 32 (casilla de 30) + 4 de hueco: «18 s» cabe debajo sin pisar al vecino
local ALTO = 45 -- casilla + tiempo debajo
local AVISO = 5000 -- ms: en los últimos 5 s el ícono parpadea suave

-- Colores de la guía (data/styles/0-vars.otui)
local C = OtmmoTheme.color
local BORDE, VERDE, NARANJA, ROJO, AZUL, ACENTO, GRIS = C.border, C.ok, C.warn, C.hp, C.mana, C.accent, C.text2

local CONDICION = '/game_healthcircle/images/conditions/player-state-flags-%s.png'
local function cond(n) return { imagen = CONDICION:format(n) } end
local function hechizo(clientId) return { hechizo = clientId } end -- índice en la tira de íconos de habilidad

-- Al hacer clic en el ícono de un estado local
local CLIC = {
    autobotin = function() if modules.game_autobotin then modules.game_autobotin.alternar() end end,
}

-- clave del servidor -> nombre, qué hace, ícono, color del borde (solo perjuicios) y de dónde viene (8-nov: la ficha del
-- tooltip lo enseña todo; corelib/ui/tooltip.lua, UIWidget:setFicha)
local TIBIA = 'Golpes o hechizos de criaturas y jugadores'
local PVP = 'PvP dinámico: pelear contra jugadores'
local ESTADOS = {
    -- perjuicios
    veneno = { 'Envenenado', 'Pierdes vida poco a poco por daño de tierra.', cond('00'), VERDE, TIBIA },
    fuego = { 'Ardiendo', 'Pierdes vida poco a poco por daño de fuego.', cond('01'), NARANJA, TIBIA },
    energia = { 'Electrizado', 'Pierdes vida poco a poco por daño de energía.', cond('02'), AZUL, TIBIA },
    sangrado = { 'Sangrando', 'Pierdes vida poco a poco por una herida abierta.', cond('15'), ROJO, TIBIA },
    ahogo = { 'Ahogándote', 'Te falta el aire: pierdes vida mientras sigas así.', cond('08'), AZUL, 'Estar bajo el agua sin aire' },
    congelacion = { 'Congelado', 'Pierdes vida poco a poco por daño de hielo.', cond('09'), AZUL, TIBIA },
    deslumbrado = { 'Deslumbrado', 'Pierdes vida poco a poco por daño sagrado.', cond('10'), ACENTO, TIBIA },
    maldicion = { 'Maldito', 'Pierdes cada vez más vida por daño de muerte.', cond('11'), GRIS, TIBIA },
    lentitud = { 'Ralentizado', 'Te mueves más despacio (o no te mueves si te aturdieron).', cond('05'), ACENTO, TIBIA },
    inmovil = { 'Inmovilizado', 'No puedes moverte.', cond('19'), ACENTO, TIBIA },
    miedo = { 'Aterrado', 'Huyes sin control.', cond('20'), ACENTO, TIBIA },
    borracho = { 'Borracho', 'Te cuesta caminar en línea recta.', cond('03'), ACENTO, 'Bebida o golpe que marea' },
    pz_bloqueado = { 'Marcado', 'Atacaste a otro jugador: no puedes entrar en zona segura ni salir del juego.', cond('13'), ROJO, 'Atacar a otro jugador' },
    en_combate = { 'En combate', 'No regeneras vida ni puedes usar la piedra de hogar hasta pasar 10 s sin pelear.', cond('07'), GRIS, 'Dar o recibir un golpe' },
    -- PvP dinámico (server/scripts/pvp/dinamico.lua)
    agotamiento = { 'Agotamiento', 'La pelea contra jugadores se alarga: las curas que recibes rinden menos.', cond('24'), ROJO, PVP },
    herida = { 'Herida', 'Las curas que recibes rinden un 25 % menos.', cond('21'), ROJO, PVP },
    huida = { 'Sin escapatoria', 'Peleaste con otro jugador: no puedes entrar en zona segura, cambiar de piso ni viajar.', cond('13'), ROJO, PVP },
    firme_aturdir = { 'Firme', 'Inmune a los aturdimientos por un momento.', cond('26'), nil, 'Te aturdieron hace poco (PvP)' },
    firme_raiz = { 'Firme', 'Inmune a las raíces por un momento.', cond('26'), nil, 'Te enraizaron hace poco (PvP)' },
    firme_incapacitar = { 'Firme', 'Inmune a dormir, aterrar, silenciar y convertir en oveja por un momento.', cond('26'), nil, 'Te incapacitaron hace poco (PvP)' },
    firme_desplazar = { 'Firme', 'Inmune a que te arrastren o te teletransporten por un momento.', cond('26'), nil, 'Te desplazaron hace poco (PvP)' },
    -- La Voz del Pozo (server/scripts/raid/voz.lua): la deuda de memoria con su número, el embargo y el préstamo
    deuda = { 'Deuda de memoria', 'Lo que la Voz te prestó. Se paga en un refugio (12 por segundo). A 60, aura de ceniza; a 100, Embargado.', cond('11'), GRIS, 'La Voz del Pozo (raid)' },
    embargado = { 'Embargado', 'Sin hechizos: la Voz cobra lo que debías. Solo el ataque básico.', cond('22'), ROJO, 'La Voz del Pozo: deuda a 100' },
    prestamo = { 'Préstamo', '+25 % de daño y curación. La Acreedora lo apunta en tu deuda.', cond('12'), nil, 'La Acreedora (La Voz del Pozo)' },
    -- Monje del Eco (server/scripts/clases/monje.lua)
    disperso = { 'Disperso', 'Tu espíritu se quedó sin Concentración: no puedes manifestarlo hasta que pase.', { hab = 'Manifestar' }, ACENTO, 'El espíritu llegó a 0 de Concentración' },
    -- Umbral de Brasa (server/scripts/umbral/brasa.lua)
    brasa = { 'Brasa', 'Carga de la Grieta: sube al raso (menos si vas en grupo). A 10 se desborda: pierdes un 25 % de vida y quema a los de al lado. Descárgala en una linterna de contención.', cond('01'), NARANJA, 'Andar al raso por el Umbral de Brasa' },
    -- beneficios
    prisa = { 'Prisa', 'Te mueves más rápido.', cond('06'), nil, 'Un hechizo o una poción de prisa' },
    invisible = { 'Invisible', 'Los monstruos no te ven.', cond('12'), nil, 'Un hechizo o un objeto' },
    zona_segura = { 'Zona segura', 'Aquí nadie puede atacarte.', cond('14'), nil, 'El lugar donde estás' },
    luz_portador = { 'Bono del Portador', '+10 % de experiencia de monstruos para ti y tu grupo. Dura las 2 primeras horas de juego de cada día.', cond('12'), nil, 'El Portador de Luz (bono diario)' },
    templado = { 'Templado', 'Los monstruos del Umbral te hacen un 15 % menos de daño.', { objeto = 22724 }, nil, 'Descargar la brasa en una linterna de contención' },
    tenacidad = { 'Tenacidad', 'Tu gremio tiene menos gente dentro que el más grande: más Templanza (aguantas mejor el control).', cond('12'), nil, 'Prueba de la Llama (Custodias)' },
    -- estandartes del gremio (server/scripts/gremios/valor.lua)
    gremio_brasa = { 'Brasa del Faro', '+5 % de experiencia de monstruos.', cond('12'), nil, 'Estandarte de tu gremio' },
    gremio_mano = { 'Mano del Gremio', '+10 % de experiencia de oficio y a veces un material de más al recolectar.', cond('12'), nil, 'Estandarte de tu gremio' },
    gremio_bolsa = { 'Bolsa Común', 'El viaje de la Liga del Puerto cuesta un 10 % menos.', cond('12'), nil, 'Estandarte de tu gremio' },
    -- 0.7: sets de equipo, frascos y descanso (server/scripts/equipo/bufos.lua)
    set_faro = { 'Set del Faro', '(2) +4 % de vida o maná máximo.\n(4) +1 a tu habilidad principal (placas: +1 escudo y armadura).', { objeto = 39147 }, nil, 'Equipo de Heroica y Crisol: mismas piezas de armadura' },
    set_farero = { 'Set del Primer Farero', '(2) +5 % de vida y maná máximos.\n(4) +2 a tu habilidad principal (cuero: +3 % de velocidad; placas: +2 escudo y -3 % de daño).', { objeto = 28719 }, nil, 'Equipo de la raid del Primer Farero' },
    frasco_vigor = { 'Frasco de Vigor', '+5 % de vida máxima. Se conserva al morir.', { objeto = 5885 }, nil, 'Frasco de alquimia' },
    frasco_claridad = { 'Frasco de Claridad', '+5 % de maná máximo y más regeneración de maná. Se conserva al morir.', { objeto = 6558 }, nil, 'Frasco de alquimia' },
    frasco_acierto = { 'Frasco del Acierto', '+1 a tu habilidad principal. Se conserva al morir.', { objeto = 9112 }, nil, 'Frasco de alquimia' },
    descanso = { 'Descansado', '+50 % de experiencia de monstruos hasta gastar la reserva.', { objeto = 2394 }, nil, 'Estar desconectado en una ciudad o en tu casa' },
    -- tabernas y posadas (server/scripts/taberna.lua)
    taberna = { 'Descansado junto al fuego', '+50 % de experiencia de monstruos (no de misiones). Dura 2 horas reales, también desconectado.', { objeto = 1998 }, nil, 'Pasar 5 minutos en una taberna o posada, o salir del juego en un templo y volver tras 1 hora' },
    montado = { 'Montado', 'Vas un 20 % más rápido. No puedes atacar ni lanzar hechizos.', hechizo(23), nil, 'Tu montura' },
    escudo_arcano = { 'Escudo Arcano', 'El daño se descuenta de tu maná en vez de tu vida.', hechizo(8), nil, 'Hechizo del Hechicero' },
    muro_escudos = { 'Muro de Escudos', 'Recibes la mitad del daño.', hechizo(2), nil, 'Hechizo del Guardián' },
    regeneracion = { 'Regeneración', 'Recuperas vida cada 2 segundos.', hechizo(4), nil, 'Hechizo del Druida' },
    floracion = { 'Floración', 'Recuperas vida cada 1,5 segundos.', hechizo(16), nil, 'Hechizo del Druida' },
    corteza = { 'Corteza Protectora', 'Una corteza absorbe el daño que recibes.', hechizo(17), nil, 'Hechizo del Druida' },
    corteza_ligera = { 'Corteza Ligera', 'Te mueves más rápido mientras dura la corteza.', hechizo(17), nil, 'Talento del Druida' },
    golpe_escudo = { 'Golpe de Escudo', 'Tu escudo absorbe el daño que recibes.', hechizo(12), nil, 'Habilidad del Guardián' },
    cargas_arcanas = { 'Cargas Arcanas', 'Cada carga: +20 % de daño y +50 % de coste a Descarga Arcana.', hechizo(21), nil, 'Descarga Arcana (Hechicero)' },
    -- escudos de talentos y habilidades (server/scripts/talentos/efectos.lua, Talentos.escudo)
    coral = { 'Coral', 'Un escudo absorbe el daño que recibes.', { hab = 'Coral' }, nil, 'Canción del Bardo' },
    escudo_eco = { 'Escudo del Eco', 'Un escudo absorbe el daño que recibes.', { hab = 'Escudo del Eco' }, nil, 'Habilidad del Monje del Eco' },
    ultimo_bastion = { 'Último Bastión', 'Bajaste del 30 % de vida: un escudo absorbe el daño que recibes.', hechizo(12), nil, 'Talento del Guardián' },
    ultimo_verso = { 'Último Verso', 'Bajaste del 30 % de vida: un escudo absorbe el daño que recibes.', hechizo(12), nil, 'Talento del Bardo' },
    reflejos_duelo = { 'Reflejos de Duelo', 'Bajaste del 30 % de vida: un escudo absorbe el daño que recibes.', hechizo(12), nil, 'Talento del Gunslinger' },
    escudo = { 'Escudo', 'Un escudo absorbe el daño que recibes.', hechizo(12), nil, 'Un talento' },
    comida_regen = { 'Caldo de huesos', 'Recuperas 8 de vida cada 2 segundos.', { objeto = 9079 }, nil, 'Comida de la Cocina' },
    comida_vigor = { 'Asado del cazador', '+10 % de vida máxima.', { objeto = 22187 }, nil, 'Comida de la Cocina' },
    -- 8-nov: buffs de clase que no salían (server/scripts/estados.lua: subids de prisa y defensa y X.estadosClase de cada
    -- clase). Textos: los del libro de hechizos (game_libro/datos.lua), contados desde quien lo lleva encima.
    -- Prisas (una por clase: el mismo subid 4977) y demás velocidad
    prisa_guardian = { 'Prisa', 'Te mueves un 30 % más rápido.', { hab = 'Prisa' }, nil, 'Habilidad del Guardián' },
    paso_ciervo = { 'Paso del Ciervo', 'Te mueves un 70 % más rápido.', { hab = 'Paso del Ciervo' }, nil, 'Habilidad del Druida' },
    zancada_pozo = { 'Zancada del Pozo', 'Te mueves un 70 % más rápido.', { hab = 'Zancada del Pozo' }, nil, 'Habilidad del Brujo' },
    prisa_arcana = { 'Prisa Arcana', 'Te mueves un 70 % más rápido.', { hab = 'Prisa Arcana' }, nil, 'Habilidad del Hechicero' },
    paso_danza = { 'Paso de Danza', 'Te mueves un 50 % más rápido.', { hab = 'Paso de Danza' }, nil, 'Habilidad del Bardo' },
    paso_ligero = { 'Paso Ligero', 'Te mueves un 30 % más rápido.', { hab = 'Paso Ligero' }, nil, 'Habilidad del Monje del Eco' },
    prisa_clase = { 'Prisa', 'Te mueves más rápido.', cond('06'), nil, 'La habilidad de prisa de tu clase' },
    salto_ciervo = { 'Salto del Ciervo', 'Te mueves un 40 % más rápido. Al usarlo te quitaste las ralentizaciones.', { hab = 'Salto del Ciervo' }, nil, 'Habilidad del Druida' },
    paso_rastreador = { 'Paso del Rastreador', 'Corres un 50 % más rápido mientras no golpeas: cada flecha o hechizo con daño te frena y la velocidad vuelve 1,5 s después.', { hab = 'Paso del Rastreador' }, nil, 'Habilidad del Cazador' },
    carrera_forajido = { 'Carrera del Forajido', 'Corres un 45 % más rápido.', { hab = 'Carrera del Forajido' }, nil, 'Habilidad del Gunslinger (o una recarga en la franja dorada)' },
    -- Guardián (server/scripts/clases/guardian.lua)
    bastion_aguante = { 'Último Bastión', 'Ningún golpe te baja de 1 de vida y los enemigos a 7 casillas quedan fijados en ti.', { hab = 'Último Bastión' }, nil, 'Habilidad del Guardián' },
    bastion_inquebrantable = { 'Bastión Inquebrantable', 'Ningún golpe te baja de 1 de vida y generas el doble de amenaza.', { hab = 'Bastión Inquebrantable' }, nil, 'Habilidad del Guardián (Protector)' },
    muralla_viva = { 'Muralla Viva', 'Recibes un 20 % menos de daño.', { hab = 'Muralla Viva' }, nil, 'Habilidad del Guardián (Protector)' },
    interponerse = { 'Interponerse', 'Un Guardián recibe por ti el daño que te hacen.', { hab = 'Interponerse' }, nil, 'Habilidad de un Guardián' },
    -- Druida (server/scripts/clases/druida.lua)
    semilla_vida = { 'Semilla de Vida', 'Si bajas del 30 % de vida, la semilla brota y te cura.', { hab = 'Semilla de Vida' }, nil, 'Habilidad del Druida' },
    escudo_savia = { 'Escudo de Savia', 'Un escudo de savia absorbe el daño que recibes.', { hab = 'Escudo de Savia' }, nil, 'Habilidad del Druida' },
    renacer = { 'Renacer', 'Si un golpe fuera a matarte, te quedas en pie con el 40 % de vida.', { hab = 'Renacer' }, nil, 'Habilidad del Druida' },
    espinas = { 'Espinas', 'Quien te pega cuerpo a cuerpo recibe daño de tierra.', { hab = 'Espinas' }, nil, 'Habilidad del Druida' },
    sauce_lloron = { 'Sauce Llorón', 'Recibes un 15 % menos de daño y recuperas vida cada 2 segundos.', { hab = 'Sauce Llorón' }, nil, 'Habilidad del Druida' },
    piel_roble = { 'Piel de Roble', 'Recibes un 25 % menos de daño.', { hab = 'Piel de Roble' }, nil, 'Habilidad del Druida' },
    muralla_verde = { 'Muralla Verde', 'Dentro del círculo de raíces recibes un 30 % menos de daño y te curas cada segundo.', { hab = 'Muralla Verde' }, nil, 'Habilidad del Druida' },
    -- Hechicero, Brujo y Cazador
    barrera_mana = { 'Barrera de Maná', 'El daño sale de tu maná en vez de tu vida y recibes un 20 % menos.', { hab = 'Barrera de Maná' }, nil, 'Habilidad del Hechicero' },
    claridad = { 'Claridad', 'Tu próximo hechizo no cuesta maná.', hechizo(21), nil, 'Talento del Hechicero (Arcano)' },
    pacto_sangre = { 'Pacto de Sangre', 'Haces un 30 % más de daño.', { hab = 'Pacto de Sangre' }, nil, 'Habilidad del Brujo' },
    despertar_pozo = { 'Despertar del Pozo', 'Tus hechizos cuestan vida en vez de maná (nunca bajas de 1) y haces un 20 % más de daño.', { hab = 'Despertar del Pozo' }, nil, 'Habilidad del Brujo' },
    furia_siervo = { 'Furia del Siervo', 'Tus demonios hacen el doble de daño y ningún golpe los baja de 1 de vida.', { hab = 'Furia del Siervo' }, nil, 'Habilidad del Brujo' },
    ojo_halcon = { 'Ojo de Halcón', 'Tus hechizos de arco llegan 2 casillas más lejos.', { hab = 'Ojo de Halcón' }, nil, 'Habilidad del Cazador' },
    sangre_fria = { 'Sangre Fría', 'Tu próximo Disparo Certero puede ser crítico (33, 66 o 100 %, según el talento).', { hab = 'Disparo Certero' }, nil, 'Talento del Cazador (Puntería)' },
    -- Bardo (server/scripts/clases/bardo.lua): canciones que te tocan a ti o a tu grupo
    marcha_ligera = { 'Marcha Ligera', 'Te mueves un 25 % más rápido.', { hab = 'Marcha Ligera' }, nil, 'Canción del Bardo' },
    tambor_guerra = { 'Tambor de Guerra', '+8 % de vida máxima y te mueves un 15 % más rápido.', { hab = 'Tambor de Guerra' }, nil, 'Canción del Bardo' },
    redoble = { 'Redoble', 'Haces un 10 % más de daño.', { hab = 'Redoble' }, nil, 'Canción del Bardo' },
    coro_guerra = { 'Coro de Guerra', 'Haces un 10 % más de daño.', { hab = 'Coro de Guerra' }, nil, 'Canción del Bardo' },
    sinfonia_batalla = { 'Sinfonía de Batalla', 'Haces un 20 % más de daño y recuperas el 2 % de tu vida cada 2 segundos.', { hab = 'Sinfonía de Batalla' }, nil, 'Canción del Bardo' },
    carga_epica = { 'Carga Épica', 'Haces un 25 % más de daño.', { hab = 'Carga Épica' }, nil, 'Canción del Bardo' },
    balada_valor = { 'Balada de Valor', 'Recibes un 10 % menos de daño.', { hab = 'Balada de Valor' }, nil, 'Canción del Bardo' },
    canon = { 'Canon', 'La próxima canción que toques vuelve a sonar sola al 60 %, sin coste.', { hab = 'Canon' }, nil, 'Canción del Bardo' },
    himno_alivio = { 'Himno de Alivio', 'Recuperas vida cada 2 segundos.', { hab = 'Himno de Alivio' }, nil, 'Canción del Bardo' },
    nana_sanadora = { 'Nana Sanadora', 'Recuperas vida cada 2 segundos.', { hab = 'Nana Sanadora' }, nil, 'Canción del Bardo' },
    -- Gunslinger (server/scripts/clases/gunslinger.lua)
    ojo_fundicion = { 'Ojo de la Fundición', 'Tus disparos hacen un 15 % más de daño y tienen un 15 % más de crítico.', { hab = 'Ojo de la Fundición' }, nil, 'Habilidad del Gunslinger' },
    gatillo_rapido = { 'Gatillo Rápido', 'Cada ataque con las pistolas suelta 3 disparos en lugar de 2.', { hab = 'Gatillo Rápido' }, nil, 'Habilidad del Gunslinger (Pistolero)' },
    posicion_tirador = { 'Posición de Tirador', '+25 % de daño con el rifle y su crítico a distancia empieza 2 casillas antes. Se rompe si te mueves.', { hab = 'Posición de Tirador' }, nil, 'Habilidad del Gunslinger (Tirador)' },
    duelo_sol = { 'Duelo al Sol', 'Tus disparos a tu rival hacen un 40 % más de daño y cada uno te devuelve la bala.', { hab = 'Duelo al Sol' }, nil, 'Habilidad del Gunslinger (Pistolero)' },
    cartucho_incendiario = { 'Cartucho Incendiario', 'Tus próximos disparos llevan pólvora viva: queman al objetivo.', { hab = 'Cartucho Incendiario' }, nil, 'Habilidad del Gunslinger' },
    -- Monje del Eco (server/scripts/clases/monje.lua)
    piel_piedra = { 'Piel de Piedra', 'Recibes un 20 % menos de daño.', { hab = 'Piel de Piedra' }, nil, 'Habilidad del Monje del Eco' },
    eco_protector = { 'Eco Protector', 'Si un golpe te iba a matar, tu espíritu lo recibe, se dispersa y te deja con un 20 % de vida.', { hab = 'Eco Protector' }, nil, 'Habilidad del Monje del Eco' },
    espiritu_firme = { 'Espíritu Firme', 'Tu espíritu no gasta Concentración.', { hab = 'Espíritu Firme' }, nil, 'Habilidad del Monje del Eco' },
    colera_eco = { 'Cólera del Eco', 'El golpe extra del espíritu pasa del 40 al 80 % y tus golpes de puño cargan la mitad de Concentración.', { hab = 'Cólera del Eco' }, nil, 'Habilidad del Monje del Eco' },
    memoria_herida = { 'Memoria de la Herida', 'Tu espíritu te devuelve en vida el 30 % de cada golpe que recibes.', { hab = 'Memoria de la Herida' }, nil, 'Habilidad del Monje del Eco' },
    otro_yo = { 'El Otro Yo', 'Tu espíritu se planta a tu lado y los enemigos cercanos lo atacan a él; el Lazo te pasa una parte.', { hab = 'El Otro Yo' }, nil, 'Habilidad del Monje del Eco' },
    recuerdo_inquebrantable = { 'Recuerdo Inquebrantable', 'Recibes un 40 % menos de daño y tu vida máxima sube un 20 %.', { hab = 'Recuerdo Inquebrantable' }, nil, 'Habilidad del Monje del Eco' },
    relevo = { 'Relevo', 'Un Monje recibe la mitad de tus golpes.', { hab = 'Relevo' }, nil, 'Habilidad de un Monje del Eco' },
    cubierto = { 'Cubierto', 'El espíritu de un Monje recibe tus golpes.', { hab = 'Cubrir' }, nil, 'Habilidad de un Monje del Eco' },
    alas_djinn = { 'Alas del Djinn', 'El espíritu de un Monje recibe la mitad de tus golpes y cura a los que tiene cerca.', { hab = 'Alas del Djinn' }, nil, 'Habilidad de un Monje del Eco' },
    -- Velador de la Llama (server/scripts/clases/velador.lua)
    paso_ronda = { 'Paso de Ronda', 'Te mueves un 45 % más rápido.', { hab = 'Paso de Ronda' }, nil, 'Habilidad del Velador' },
    carga_compartida = { 'Carga Compartida', 'El daño que reciben los de tu luz se reparte entre todos.', { hab = 'Carga Compartida' }, nil, 'Habilidad del Velador' },
    pacto_voluntario = { 'Pacto Voluntario', 'El daño de tu grupo se reparte entre todos y baja un 25 %.', { hab = 'Pacto Voluntario' }, nil, 'Habilidad del Velador (Velo)' },
    turno_guardia = { 'Turno de Guardia', 'Ningún golpe te quita más del 15 % de tu vida: el resto lo reparte un Velador.', { hab = 'Turno de Guardia' }, nil, 'Habilidad de un Velador' },
    absolver = { 'Absolver', 'Tu próximo golpe fuerte se reparte entre el grupo.', { hab = 'Absolver' }, nil, 'Habilidad de un Velador' },
    constelacion = { 'Constelación', 'El daño que recibes se reparte entre los enlazados.', { hab = 'Constelación' }, nil, 'Habilidad de un Velador' },
    -- Ladrón (server/scripts/clases/ladron.lua)
    paso_gato = { 'Paso de Gato', 'Te mueves un 45 % más rápido.', { hab = 'Paso de Gato' }, nil, 'Habilidad del Ladrón' },
    sigilo = { 'Sigilo', 'Los monstruos no te ven. Dejas huellas de ceniza.', { hab = 'Sigilo' }, nil, 'Habilidad del Ladrón' },
    veneno_cenagal = { 'Veneno de Cenagal', 'Tus golpes pueden envenenar.', { hab = 'Veneno de Cenagal' }, nil, 'Habilidad del Ladrón' },
    danza_filos = { 'Danza de Filos', 'Cada ataque son tres golpes.', { hab = 'Danza de Filos' }, nil, 'Habilidad del Ladrón' },
    golpe_siglo = { 'Golpe del Siglo', 'Cada golpe roba.', { hab = 'Golpe del Siglo' }, nil, 'Habilidad del Ladrón' },
    noche_sin_luna = { 'Noche Sin Luna', 'Tu sigilo no se rompe y cada golpe es una emboscada.', { hab = 'Noche Sin Luna' }, nil, 'Habilidad del Ladrón' },
    -- Activas raciales (server/scripts/razas/razas.lua)
    furia_hondahierro = { 'Furia de Hondahierro', 'Haces un 10 % más de daño a los monstruos.', { hab = 'Furia de Hondahierro' }, nil, 'Activa racial del orco' },
    forma_piedra = { 'Forma de Piedra', 'Recibes un 10 % menos de daño.', { hab = 'Forma de Piedra' }, nil, 'Activa racial del enano' },
    don_raiz = { 'Don de la Raíz', 'Recuperas el 3 % de tu vida máxima cada segundo.', { hab = 'Don de la Raíz' }, nil, 'Activa racial del elfo' },
    -- del propio cliente (fijarLocal): no los manda el opcode 121
    autobotin = { 'Botín automático', 'Lo que sueltan las criaturas va directo a tu mochila.',
                  { imagen = '/images/game/hud/iconos/botin', chico = true }, nil, 'Tu opción de botín (clic para apagarlo)' },
    correo = { 'Cartas sin leer', '', { imagen = '/game_correo/images/sobre', pixel = true }, nil, 'Correo de la Liga del Puerto' },
}
-- Escudos que absorben daño: el número extra es lo que aún absorben
local ESCUDOS = { corteza = true, golpe_escudo = true, coral = true, escudo_eco = true, ultimo_bastion = true,
    ultimo_verso = true, reflejos_duelo = true, escudo = true, floracion = true, escudo_savia = true, cubierto = true }
local DESCONOCIDO = { 'Efecto', '', cond('12'), GRIS, nil }

estadosController = Controller:new()

local panel = nil
local lista = {} -- { clave, c, fin (g_clock.millis), total, extra }
local locales = {} -- [clave] = extra (número o true): estados que pone el propio cliente (autobotín, correo)
local reloj = nil

-- «12 s», «3 m», «2 h»: redondeando hacia arriba, como WoW.
local function texto(ms)
    if ms < 0 then
        return ''
    end
    local s = math.ceil(ms / 1000)
    if s < 60 then
        return s .. ' s'
    elseif s < 3600 then
        return math.ceil(s / 60) .. ' m'
    elseif s < 172800 then
        return math.ceil(s / 3600) .. ' h'
    end
    return math.floor(s / 86400) .. ' d' -- 11-nov: los días del Portador de Luz
end

-- «Quedan 1 min 05 s»
local function quedan(resta)
    local s = math.ceil(resta / 1000)
    if s < 60 then
        return s .. ' s'
    elseif s < 3600 then
        return math.floor(s / 60) .. ' min ' .. string.format('%02d', s % 60) .. ' s'
    elseif s >= 172800 then
        local d = math.floor(s / 86400)
        return d .. ' días ' .. math.floor(s / 3600) % 24 .. ' h'
    end
    return math.floor(s / 3600) .. ' h ' .. string.format('%02d', math.floor(s / 60) % 60) .. ' min'
end

-- Ficha del tooltip: qué es (nombre y si es beneficio o perjuicio), qué hace, el dato del momento (escudo, cargas,
-- piezas...), cuánto le queda y de dónde viene.
local function ficha(e, resta)
    local d = ESTADOS[e.clave] or DESCONOCIDO
    local f = { titulo = d[1], texto = d[2] }
    if not ESTADOS[e.clave] then
        f.titulo = (e.clave:gsub('_', ' '):gsub('^%l', string.upper))
    end
    if e.c == 'b' then
        f.sub, f.subColor = 'Beneficio', VERDE
    elseif e.c == 'p' then
        f.sub, f.subColor = 'Perjuicio', C.errorText
    else
        f.sub, f.subColor = 'Estado', GRIS
    end
    if e.clave == 'correo' then
        local n = tonumber(e.extra) or 1
        f.texto = (n == 1 and 'Tienes 1 carta' or ('Tienes ' .. n .. ' cartas')) .. ' sin leer. Ve a un buzón de la Liga para leerlas.'
    end
    local x = e.extra
    if x and ESCUDOS[e.clave] then
        f.extra = 'Absorbe ' .. x .. ' de daño más.'
    elseif x and e.clave == 'cargas_arcanas' then
        f.extra = 'Cargas: ' .. x .. ' de 4.'
    elseif x and e.clave:sub(1, 4) == 'set_' then
        f.extra = 'Llevas ' .. x .. ' de 4 piezas.'
    elseif x and e.clave == 'descanso' then
        f.extra = 'Te queda el ' .. x .. ' % de la reserva.'
    elseif x and e.clave == 'deuda' then
        f.extra = 'Debes ' .. x .. ' de 100.'
    elseif x and e.clave == 'agotamiento' then
        f.extra = 'Tus curas: -' .. x .. ' %.'
    elseif x and e.clave == 'brasa' then
        f.extra = 'Llevas ' .. (string.format('%.1f', x / 10):gsub('%.0$', ''):gsub('%.', ',')) .. ' de 10 puntos.'
    elseif x and e.clave == 'tenacidad' then
        f.extra = '+' .. x .. ' % de Templanza.'
    elseif x and e.clave == 'cartucho_incendiario' then
        f.extra = x == 1 and 'Queda 1 disparo.' or ('Quedan ' .. x .. ' disparos.')
    end
    if resta >= 0 then
        f.etiqueta = quedan(resta)
    end
    f.meta = d[5] and ('Origen: ' .. d[5]) or nil
    if resta < 0 and e.clave ~= 'correo' and e.clave ~= 'autobotin' and e.clave ~= 'cartucho_incendiario' and e.clave ~= 'claridad' then
        f.meta = (f.meta and (f.meta .. '\n') or '') .. 'Sin tiempo: dura mientras siga la causa.'
    end
    if CLIC[e.clave] then
        f.aviso, f.avisoColor = 'Clic para apagarlo.', GRIS
    end
    return f
end

local function pintarIcono(w, e)
    local d = ESTADOS[e.clave] or DESCONOCIDO
    local ic = d[3]
    local c = w.casilla
    if ic.objeto then
        c.imagen:hide()
        c.objeto:setItemId(ic.objeto)
        c.objeto:show()
    else
        c.objeto:hide()
        c.imagen:show()
        local hab = ic.hab and SpellInfo.Default[ic.hab]
        if ic.hechizo or hab then
            c.imagen:setImageSource(SpelllistSettings.Default.iconFile)
            c.imagen:setImageClip(Spells.getImageClip(hab and hab.clientId or ic.hechizo, 'Default'))
        else
            c.imagen:setImageSource(ic.imagen)
        end
        c.imagen:setMargin(ic.chico and 6 or 1) -- íconos de línea de 18 px del HUD: centrados, sin estirar
        c.imagen:setImageSmooth(not (ic.chico or ic.pixel))
        c.imagen:setImageColor(ic.chico and C.accent or '#FFFFFF') -- el ícono de línea, en el oro de la guía
    end
    -- perjuicios: borde del color de su tipo; beneficios, el borde neutro de la guía
    c:setBorderColor(e.c ~= 'b' and ((e.clave == 'deuda' and (e.extra or 0) >= 60) and ROJO or (d[4] or ROJO)) or BORDE)
    c.cuenta:setText((e.clave == 'cargas_arcanas' or e.clave == 'correo' or e.clave == 'cartucho_incendiario') and e.extra and tostring(e.extra)
        or (e.clave:sub(1, 4) == 'set_' and e.extra and (e.extra .. '/4'))
        or (e.clave == 'agotamiento' and e.extra and ('-' .. e.extra))
        or (e.clave == 'deuda' and e.extra and tostring(e.extra)) or '')
end

-- Tiempo, barrido y parpadeo. Lo llama el reloj cada 100 ms.
local function avanzar()
    if not panel then
        return
    end
    local ahora = g_clock.millis()
    for _, fila in ipairs({ panel.beneficios, panel.perjuicios }) do
        for _, w in ipairs(fila:getChildren()) do
            local e = w.estado
            if e then
                local resta = e.fin and math.max(0, e.fin - ahora) or -1
                w.tiempo:setText(texto(resta))
                local alto = 0
                if resta >= 0 and e.total and e.total > 0 then
                    alto = math.floor(28 * math.min(1, 1 - resta / e.total))
                end
                w.casilla.barrido:setHeight(alto)
                if resta >= 0 and resta < AVISO then
                    -- parpadeo suave: la opacidad va y viene entre 1 y 0,45 una vez por segundo
                    w:setOpacity(0.725 + 0.275 * math.cos(ahora / 1000 * 2 * math.pi))
                else
                    w:setOpacity(1)
                end
                local seg = resta >= 0 and math.ceil(resta / 1000) or -1
                if w:isHovered() and w.segFicha ~= seg then
                    w.segFicha = seg
                    w:setFicha(ficha(e, resta))
                end
            end
        end
    end
end

-- Hasta dónde puede crecer la fila sin meterse bajo el marco de objetivo (game_objetivo: borde derecho en el centro
-- menos 216 y 268 de ancho).
local function ancho()
    local raiz = modules.game_interface.getRootPanel()
    local libre = math.floor(raiz:getWidth() / 2) - 216 - 268 - MARGEN - 8
    return math.max(PASO * 4, libre)
end

-- Los marcos de grupo están debajo (game_grupo, arriba a la izquierda): si el jugador no los movió, se bajan lo
-- justo para no quedar debajo de los estados.
local GRUPO_TOP = 120
local function ajustarGrupo(bajo)
    local g = modules.game_grupo and modules.game_grupo.grupoController and modules.game_grupo.grupoController.ui
    if not g then
        return
    end
    local ajustes = g_settings.getNode('game_grupo') or {}
    if ajustes.x and ajustes.y then
        return -- lo colocó el jugador
    end
    g:setMarginTop(math.max(GRUPO_TOP, bajo + 8))
end

local function categoria(clave)
    if clave:sub(1, 7) == 'comida_' then return 1 end
    if clave:sub(1, 7) == 'frasco_' then return 2 end
    if clave:sub(1, 7) == 'gremio_' then return 3 end
    if clave == 'luz_portador' then return 4 end
    if clave == 'descanso' or clave == 'taberna' then return 5 end
    if clave:sub(1, 4) == 'set_' then return 6 end
    return 7
end

local GRUPO_HUECO = 8 -- px de más entre categorías de beneficios (comida, frasco, gremio...): agrupa sin líneas ni cajas
local function colocarFila(fila, estados, max)
    fila:destroyChildren()
    local x, y, ancho, filas, previa = 0, 0, 0, #estados > 0 and 1 or 0, nil
    for i, e in ipairs(estados) do
        local cat = categoria(e.clave)
        if previa and cat ~= previa and x > 0 then
            x = x + GRUPO_HUECO
        end
        if x > 0 and x + PASO - 4 > max then -- no cabe: fila siguiente
            x, y, filas = 0, y + ALTO + 4, filas + 1
        end
        previa = cat
        local w = g_ui.createWidget('EstadoIcono', fila)
        w.estado = e
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
        w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        w:setMarginLeft(x)
        w:setMarginTop(y)
        x = x + PASO
        ancho = math.max(ancho, x - 4)
        pintarIcono(w, e)
        w:setFicha(function() return ficha(e, e.fin and math.max(0, e.fin - g_clock.millis()) or -1) end)
        if CLIC[e.clave] then
            w:setPhantom(false)
            w.onClick = CLIC[e.clave]
        end
    end
    fila:setWidth(math.max(1, ancho))
    fila:setHeight(filas > 0 and (filas * (ALTO + 4) - 4) or 0)
    return filas
end

local function dibujar()
    if not panel then
        return
    end
    local buenos, malos = {}, {}
    for _, e in ipairs(lista) do
        table.insert(e.c == 'b' and buenos or malos, e)
    end
    for clave, extra in pairs(locales) do
        buenos[#buenos + 1] = { clave = clave, c = 'b', extra = tonumber(extra) }
    end
    -- Beneficios agrupados por categoría (0.7): comida, frasco, gremio, Portador, descanso, equipo, y después hechizos y
    -- lo demás; dentro de cada grupo, primero los que tienen tiempo (de menos a más) y después los permanentes.
    local function orden(a, b)
        local ca, cb = categoria(a.clave), categoria(b.clave)
        if ca ~= cb then
            return ca < cb
        end
        local ta, tb = a.fin or math.huge, b.fin or math.huge
        if ta ~= tb then
            return ta < tb
        end
        return a.clave < b.clave
    end
    table.sort(buenos, orden)
    table.sort(malos, orden)
    local max = ancho()
    colocarFila(panel.beneficios, buenos, max)
    colocarFila(panel.perjuicios, malos, max)
    panel.perjuicios:setMarginTop(#buenos > 0 and 4 or 0)
    local alto = panel.beneficios:getHeight() + panel.perjuicios:getHeight() + (#buenos > 0 and #malos > 0 and 4 or 0)
    panel:setSize({ width = math.max(panel.beneficios:getWidth(), panel.perjuicios:getWidth()), height = math.max(1, alto) })
    local hay = #buenos + #malos > 0
    panel:setVisible(hay)
    ajustarGrupo(MARGEN + (hay and alto or 0))
    avanzar()
end

-- Estados que no vienen del servidor por el 121 sino de otros módulos del cliente: fijarLocal('correo', 3) lo pone (o
-- cambia su número), fijarLocal('correo', nil) lo quita. Permanentes (sin tiempo), en la fila de beneficios.
function fijarLocal(clave, extra)
    if locales[clave] == extra then
        return
    end
    locales[clave] = extra
    dibujar()
end

local function onOpcode(protocol, opcode, buffer)
    if buffer:sub(1, 2) ~= 'E|' then
        return
    end
    local ahora = g_clock.millis()
    lista = {}
    for _, item in ipairs(buffer:sub(3):split('~')) do
        local f = item:split('^')
        local ms = tonumber(f[3])
        if f[1] and f[1] ~= '' and ms then
            local total = tonumber(f[4]) or -1
            lista[#lista + 1] = { clave = f[1], c = f[2], fin = ms >= 0 and (ahora + ms) or nil,
                                  total = total > 0 and total or nil, extra = tonumber(f[5]) }
        end
    end
    dibujar()
end

function estadosController:onInit()
    ProtocolGame.registerExtendedOpcode(OPCODE, onOpcode)
    if g_game.isOnline() then -- recargado a mitad de partida
        self:onGameStart()
    end
end

function estadosController:onGameStart()
    if not panel then
        panel = g_ui.loadUI('estados', modules.game_interface.getRootPanel())
        panel:addAnchor(AnchorTop, 'parent', AnchorTop)
        panel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        panel:setMarginTop(MARGEN)
        panel:setMarginLeft(MARGEN)
        panel:hide()
        connect(modules.game_interface.getRootPanel(), { onGeometryChange = dibujar })
    end
    if not reloj then
        reloj = cycleEvent(avanzar, 100)
    end
    lista = {}
    dibujar()
    -- Al entrar se pide la lista: lo que el servidor manda en el primer instante del login puede perderse.
    scheduleEvent(function()
        local protocol = g_game.getProtocolGame()
        if protocol then
            protocol:sendExtendedOpcode(OPCODE, 'P')
        end
    end, 1000)
end

function estadosController:onGameEnd()
    lista = {}
    dibujar()
    if reloj then
        removeEvent(reloj)
        reloj = nil
    end
end

function estadosController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if reloj then
        removeEvent(reloj)
        reloj = nil
    end
    if panel then
        disconnect(modules.game_interface.getRootPanel(), { onGeometryChange = dibujar })
        panel:destroy()
        panel = nil
    end
    lista = {}
end
