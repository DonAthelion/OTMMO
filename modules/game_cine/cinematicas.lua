-- OT-MMO: cinemáticas con ilustraciones (las pinta cinematica.lua). Datos, no código: una entrada por id.
-- El servidor solo manda el id (server/scripts/cinematica.lua, opcode 107 «I|id»); imágenes y textos viven aquí.
--   musica   = pista de data/sounds sin extensión (p. ej. 'cinematicas/vigilia'); si el archivo no existe, en silencio
--   carpeta  = carpeta de las ilustraciones (320x180, se escalan por entero sin suavizar)
--   escenas  = { { img = '01', lugar = 'rótulo opcional', musica = 'cambia la pista', cajas = { 'texto', ... } } }
--   final    = cartel al terminar { titulo, sub } (opcional)
-- Para dungeons y raids: Cinematicas['cripta'] = { carpeta = '/images/cine/cripta', escenas = { ... } } y en el
-- servidor Cinematica.reproducir(jugadores, 'cripta'). Textos: sin guiones largos ni puntos suspensivos de un carácter (la fuente no los tiene).
Cinematicas = Cinematicas or {}

-- Diseño: vault OT-MMO/cinematicas/creacion-personaje.md. Narrador anónimo, una sola para todos los pueblos.
Cinematicas['creacion'] = {
    titulo = 'La luz de Vigilia',
    carpeta = '/images/cine/creacion',
    musica = 'startup', -- el tema del login (Leap into Eternity, CC-BY; créditos en la web)
    escenas = {
        { img = '01', lugar = 'Cabo de Vigilia', cajas = {
            'En el extremo este de la isla, un faro sigue encendido.',
            'Nadie recuerda quién lo encendió por primera vez.',
        } },
        { img = '02', lugar = 'Vigilia', cajas = {
            'Vigilia es un puerto. Se vende pescado, se levantan casas, se forjan armas.',
            'La vida continúa.',
        } },
        { img = '03', lugar = 'Los muelles', cajas = {
            'Los pescadores temen la niebla.',
            'Los mercaderes desconfían de los caminos de montaña.',
        } },
        { img = '04', lugar = 'Más allá del mar', cajas = {
            'Los ancianos cuentan que una noche se apagaron ocho fuegos más allá del mar.',
            'Sus torres siguen en pie, oscuras. Nadie se pone de acuerdo en por qué.',
            'Y sobre todas ellas, en lo más alto, se alza la Ciudadela del Faro Muerto.',
            'Dicen que algún día alguien subirá hasta su cima y la recuperará.',
        } },
        { img = '05', lugar = 'El cargamento', cajas = {
            'Llegan cargamentos con marcas de nueve rayos que nadie sabe leer.',
            'Y el faro pide cuidados que sus propios fareros apenas comprenden.',
        } },
        { img = '06', lugar = 'La llegada', cajas = {
            'Y tú llegas, como llegan todos: con poco equipaje y muchas preguntas.',
            'Alguien tiene que seguir caminando hacia el faro.',
        } },
        { img = '07', lugar = 'El último faro', cajas = {
            'El último faro sigue encendido.',
            'Por ahora.',
        } },
    },
    final = { logo = true, titulo = 'VALDREN', sub = 'El último faro' },
}

-- La Voz del Pozo (raid 3; vault OT-MMO/raids/voz-del-pozo.md §11): sale una vez por personaje al cruzar por primera vez la
-- Boca de la Grieta (server/scripts/raid/voz.lua). Ilustraciones: PixelLab (8-nov-2026).
Cinematicas['voz'] = {
    titulo = 'La Voz del Pozo',
    carpeta = '/images/cine/voz',
    musica = 'startup',
    escenas = {
        { img = '01', lugar = 'El Faro del Umbral', cajas = {
            'Encendimos el faro entre muchos.',
            'Abajo, algo dejó de tener quien le obedeciera.',
        } },
        { img = '02', lugar = 'La Boca de la Grieta', cajas = {
            'La ceniza sube, no cae.',
        } },
        { img = '03', lugar = 'Los que la oyeron', cajas = {
            'Le habló a la Corona. A Edric. Al primero que se ató. A Severo.',
            'Siempre lo mismo.',
        } },
        { img = '04', lugar = 'La Garganta', cajas = {
            'Que pague uno.',
        } },
        { img = '05', lugar = 'La Voz', cajas = {
            'No soy el Pozo. Soy lo que pide.',
            'Y hoy no pido: presto.',
        } },
    },
    final = { titulo = 'LA VOZ DEL POZO', sub = 'Raid de 8 a 20 · nivel 100' },
}

-- El Primer Farero (raid 1; vault OT-MMO/raids/plan-raids.md §1.1): sale una vez por personaje al entrar por primera vez
-- (server/scripts/raid/farero.lua, F.CINE). Ilustraciones: PixelLab (10-nov-2026, arte/cine/build.py).
Cinematicas['farero'] = {
    titulo = 'El Primer Farero',
    carpeta = '/images/cine/farero',
    musica = 'startup',
    escenas = {
        { img = '01', lugar = 'El faro de Vigilia', cajas = {
            'Bajo el faro de Vigilia hay una escalera que no sale en ningún plano.',
            'Solo la abre la Llave del Farero.',
        } },
        { img = '02', lugar = 'Los Siete Braseros', cajas = {
            'Siete fuegos guardan la cámara. Cuando se apagan, el frío del Pozo sube por las losas.',
            'Hace siglos que nadie cuida los siete a la vez.',
        } },
        { img = '03', lugar = 'La primera noche', cajas = {
            'Aquí se pagó la primera noche, para que el faro no se apagara.',
            'El que la pagó sigue abajo, cuidando la llama.',
        } },
    },
    final = { titulo = 'EL PRIMER FARERO', sub = 'Raid de 8 a 10 · nivel 100' },
}

-- La Ciudadela del Faro Muerto (raid final; vault OT-MMO/raids/ciudadela.md, «Trama»): sale una vez por personaje al
-- entrar por primera vez (server/scripts/raid/ciudadela.lua, E.CINE). Ilustraciones: PixelLab (10-nov-2026).
Cinematicas['ciudadela'] = {
    titulo = 'La Ciudadela del Faro Muerto',
    carpeta = '/images/cine/ciudadela',
    musica = 'startup',
    escenas = {
        { img = '01', lugar = 'El décimo faro', cajas = {
            'El antiguo reino nunca encendió el décimo faro: pedía un sacrificio por noche.',
            'El Cónclave lo encendió.',
        } },
        { img = '02', lugar = 'Los prisioneros', cajas = {
            'Lo alimentan con la memoria de sus prisioneros.',
            'Su luz ya no sella el Pozo. Lo alimenta.',
        } },
        { img = '03', lugar = 'La Escollera', cajas = {
            'Del rompeolas a la linterna: cuatro alas, doce guardianes.',
            'Hay que apagarla y volver a levantar el sello sin que pague nadie.',
        } },
    },
    final = { titulo = 'LA CIUDADELA DEL FARO MUERTO', sub = 'Raid de 8 a 20 · nivel 100' },
}
