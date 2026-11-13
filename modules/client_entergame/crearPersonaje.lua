-- OT-MMO: crear personaje a pantalla completa (22-oct). Dos modos:
--   'cuenta'    -> desde «Crear cuenta»: manda createaccountandcharacter con el email y la contraseña ya validados.
--   'personaje' -> desde «Nuevo personaje» de la lista: manda createcharacter (server/cuentas/cuentas.py valida el
--                  límite de 2 personajes, 5 con Premium, y vuelve a validar todo lo demás).
CrearPersonaje = {}

-- Habilidades = las de nivel 1 de cada vocación en gamelib/spells.lua (el ícono sale de ahí).
local CLASES = {
    { id = 'guardian', nombre = 'Guardián', resumen = 'Aguanta golpes y protege al grupo.',
      roles = 'Tanque · Cuerpo a cuerpo', dificultad = 2,
      vida = 300, mana = 40, cap = 470,
      texto = 'Acero y escudo entre el grupo y lo que viene. Atrae los golpes, los aguanta y no deja que nadie de los suyos caiga. Si prefieres el hacha a dos manos, también sabe terminar peleas.',
      specs = { { 'Protector', 'Tanque' }, { 'Verdugo', 'Daño cuerpo a cuerpo' } },
      habs = { 'Golpe Aturdidor', 'Provocación', 'Muro de Escudos' } },
    { id = 'druida', nombre = 'Druida', resumen = 'Cura al grupo o trae la tormenta.',
      roles = 'Sanador · Apoyo · Daño', dificultad = 2,
      vida = 200, mana = 160, cap = 420,
      texto = 'Habla con la savia y la tormenta. Mantiene vivo al grupo, lo cubre con corteza o hace caer el cielo sobre el enemigo. El grupo lo busca antes que a nadie.',
      specs = { { 'Sanación', 'Curación' }, { 'Amparo', 'Apoyo' }, { 'Tormenta', 'Daño a distancia' } },
      habs = { 'Curación Directa', 'Regeneración', 'Raíces' } },
    { id = 'hechicero', nombre = 'Hechicero', resumen = 'Fuego, hielo y maná desde lejos.',
      roles = 'Daño mágico a distancia', dificultad = 2,
      vida = 180, mana = 180, cap = 400,
      texto = 'Fuego, hielo o maná puro. Frágil de cerca, devastador desde lejos: quema, congela o guarda el maná para una sola ráfaga que lo decide todo.',
      specs = { { 'Fuego', 'Daño y quemaduras' }, { 'Hielo', 'Daño y control' }, { 'Arcano', 'Ráfagas de daño' } },
      habs = { 'Proyectil Arcano', 'Nova de Hielo', 'Escudo Arcano' } },
    { id = 'cazador', nombre = 'Cazador', resumen = 'Arco y lobo. La más fácil.',
      roles = 'Distancia · Mascota', dificultad = 1,
      vida = 210, mana = 120, cap = 440,
      texto = 'Arco, flechas y un lobo que no se separa de él. Caza solo con comodidad y en grupo pone el daño desde atrás. La clase más amable para empezar.',
      specs = { { 'Bestias', 'Daño con bestias' }, { 'Puntería', 'Daño a distancia' } },
      habs = { 'Disparo Certero', 'Lluvia de Flechas', 'Llamar al Lobo' } },
    { id = 'brujo', nombre = 'Brujo', resumen = 'Roba vida y la da a sus invocaciones.',
      roles = 'Daño en el tiempo · Invocaciones', dificultad = 3,
      vida = 180, mana = 180, cap = 400,
      texto = 'Firmó un contrato con las manifestaciones del Pozo. Roba la vida del enemigo, la convierte en Reserva de Ceniza y la gasta en sus invocaciones o en ráfagas de fuego gris. Exigente, pero nadie aguanta tanto solo.',
      specs = { { 'Marchitez', 'Daño en el tiempo' }, { 'Vínculo', 'Invocaciones del Pozo' }, { 'Brasa', 'Ráfagas del Pozo' } },
      habs = { 'Saeta de Ceniza', 'Beber Aliento', 'Llamar al Tizón' } },
    { id = 'bardo', nombre = 'Bardo', resumen = 'Canta para golpear, herir o curar.',
      roles = 'Cuerpo a cuerpo · Distancia · Sanador', dificultad = 3,
      vida = 200, mana = 140, cap = 420,
      texto = 'Toca la guerra, la disonancia o el himno. Sus hechizos son canciones: mantén Ctrl y marca las flechas al pulso, y si caen a tiempo la canción sale Afinada. Sirve para todo, pero hay que llevar el ritmo.',
      specs = { { 'Canción de Guerra', 'Daño cuerpo a cuerpo' }, { 'Disonancia', 'Daño a distancia' }, { 'Himno', 'Curación' } },
      habs = { 'Acorde Hiriente', 'Tonada de Ánimo', 'Marcha Ligera' } },
    { id = 'gunslinger', nombre = 'Gunslinger', resumen = 'Pistolas, rifle o metralleta de ceniza.',
      roles = 'Distancia · Recarga activa', dificultad = 3,
      vida = 220, mana = 100, cap = 440,
      texto = 'Dispara la pólvora de ceniza que inventó la Fundición. Cuenta las balas de su recámara y recarga con R: si vuelves a pulsar en la franja dorada, la recámara pega más; si fallas, el arma se encasquilla. La Vigilia lo mira mal.',
      specs = { { 'Pistolero', 'Daño a distancia corta' }, { 'Tirador', 'Daño a gran distancia' }, { 'Ráfaga', 'Daño en área cercana' } },
      habs = { 'Disparo Rápido', 'Granada de Ceniza', 'Culatazo' } },
    { id = 'monje', nombre = 'Monje del Eco', resumen = 'Puños y un espíritu a su lado.',
      roles = 'Cuerpo a cuerpo · Distancia · Sanador', dificultad = 3,
      vida = 210, mana = 130, cap = 430,
      texto = 'Entrena el recuerdo de sí mismo hasta que toma forma: su Reflejo. Pelea con los puños y saca al espíritu para el momento fuerte; fuera gasta Concentración y guardado la recupera. Viste tela y no usa escudo.',
      specs = { { 'Ira', 'Daño cuerpo a cuerpo' }, { 'Alcance', 'Daño a distancia' }, { 'Amparo del Eco', 'Curación' } },
      habs = { 'Manifestar', 'Golpe de Palma', 'Barrido de Pierna' } },
    { id = 'velador', nombre = 'Velador', resumen = 'Faroles que curan y queman la Ceniza.',
      roles = 'Sanador · Apoyo · Daño sagrado', dificultad = 3,
      vida = 205, mana = 150, cap = 420,
      texto = 'Vela la llama del Último Faro. Pone faroles en el suelo: su luz cura al grupo y quema a los no-muertos. Cuando el grupo aguanta golpes en su luz gana Llama, y con ella aviva los faroles o reparte la carga para que nadie la lleve solo.',
      specs = { { 'Candil', 'Curación con faroles' }, { 'Velo', 'Repartir el daño' }, { 'Juicio', 'Daño sagrado' } },
      habs = { 'Encender Farol', 'Candela', 'Destello' } },
    { id = 'ladron', nombre = 'Ladrón', resumen = 'Dagas en pares, robo y sigilo.',
      roles = 'Cuerpo a cuerpo · Utilidad', dificultad = 3,
      vida = 215, mana = 100, cap = 430,
      texto = 'Pega con dos dagas: cada ataque son dos golpes y cada golpe puede robarle algo al monstruo. Se esconde en las sombras, pero sus pasos dejan huellas de ceniza. Frágil: vive de la espalda del enemigo y de no dejarse rodear.',
      specs = { { 'Rapiña', 'Robo y utilidad' }, { 'Sombra', 'Sigilo y emboscada' }, { 'Filos Gemelos', 'Daño sostenido y veneno' } },
      habs = { 'Corte Doble', 'Hurtar', 'Sigilo' } },
}
-- Atuendos por clase (22-oct): Ciudadano para todos + 2 de la clase. Misma tabla que ATUENDOS_CLASE de
-- server/cuentas/cuentas.py y server/scripts/apariencias.lua. El resto se desbloquea jugando. El primero es el de por defecto.
local CIUDADANO = { hombre = { 128, 'Ciudadano' }, mujer = { 136, 'Ciudadana' } }
local ATUENDOS_CLASE = {
    guardian = { hombre = { { 131, 'Caballero' }, { 134, 'Guerrero' } }, mujer = { { 139, 'Caballera' }, { 142, 'Guerrera' } } },
    druida = { hombre = { { 144, 'Druida' }, { 1824, 'Monje' } }, mujer = { { 148, 'Druida' }, { 1825, 'Monja' } } },
    hechicero = { hombre = { { 130, 'Mago' }, { 145, 'Hechicero arcano' } }, mujer = { { 138, 'Maga' }, { 149, 'Hechicera arcana' } } },
    cazador = { hombre = { { 129, 'Cazador' }, { 143, 'Bárbaro' } }, mujer = { { 137, 'Cazadora' }, { 147, 'Bárbara' } } },
    brujo = { hombre = { { 154, 'Chamán' }, { 133, 'Invocador' } }, mujer = { { 158, 'Chamana' }, { 141, 'Invocadora' } } },
    bardo = { hombre = { { 273, 'Bufón' }, { 2100, 'Trovador' } }, mujer = { { 270, 'Bufona' }, { 2101, 'Trovadora' } } },
    gunslinger = { hombre = { { 151, 'Pirata' }, { 2102, 'Pistolero' } }, mujer = { { 155, 'Pirata' }, { 2103, 'Pistolera' } } },
    monje = { hombre = { { 146, 'Oriental' }, { 1837, 'Artista marcial' } }, mujer = { { 150, 'Oriental' }, { 1838, 'Artista marcial' } } },
    velador = { hombre = { { 1023, 'Sacerdote del Sol' }, { 695, 'Ceremonial' } }, mujer = { { 1024, 'Sacerdotisa del Sol' }, { 694, 'Ceremonial' } } },
    ladron = { hombre = { { 152, 'Asesino' }, { 1581, 'Loto sombrío' } }, mujer = { { 156, 'Asesina' }, { 1582, 'Loto sombrío' } } },
}
-- Razas (25-oct, pruebas; server/scripts/razas/razas.lua). El Humano viste los de clase; Orco, Elfo y Enano, los suyos
-- (los mismos para hombre y mujer). Misma tabla que RAZAS de server/cuentas/cuentas.py y Razas.DATOS de razas.lua.
-- ARTE: criaturas de CipSoft, solo para las pruebas; reemplazar por arte propio antes del lanzamiento público.
-- tine = el atuendo admite los 4 colores (los de criatura casi nunca).
local RAZAS = {
    { id = 'humano', nombre = 'Humano',
      texto = 'Gente de Vigilia. Activa: Voluntad de Vigilia (te libra de parálisis y raíces). Pasivas: 5 % menos daño de muerte; +10 % de experiencia de Sastrería.' },
    -- ponytail: Orco, Elfo y Enano retirados el 25-oct (sus atuendos no pueden montar). Ver git 9e02dbc5a para volver.
}
local PARTES = { { 'head', 'Cabeza' }, { 'body', 'Torso' }, { 'legs', 'Piernas' }, { 'feet', 'Pies' } }
local NUM_COLORES = 133 -- paleta de atuendos de Tibia (la de game_outfit), índices 0-132
local look = { atuendo = 1, head = 78, body = 106, legs = 116, feet = 95 } -- por defecto = cuentas.py
local parte = 'head'
-- Suelo bajo el personaje: 3x3 baldosas de piedra oscura del juego (410), que casan con la pizarra. Los sprites de Tibia proyectan la altura
-- hacia arriba a la izquierda (el atuendo 2x2 se dibuja con desplazamiento 8,8): sobre fondo liso parece inclinado
-- o tumbado; con su baldosa debajo se lee de pie, como en el juego. No es un frame ni una dirección.
local SUELO = 410
-- Espejo de los tokens de data/styles/0-vars.otui (Lua no lee $otmmo-*)
local T = { acento = '#C1A16B', borde = '#39444C', hp = '#C94242', mana = '#347CCD' }

local ventana, botones, opciones, giro
local elegida, sexo, raza = CLASES[1], 'hombre', RAZAS[1]
local medidores = {}
-- Columnas según el ancho de la ventana (7-nov). Las fija ajustar(); pintarClase() las usa para partir textos.
local cols = { lista = 280, ficha = 400, compacta = false }

-- Ancho real de un texto con la fuente de `estilo` (CPMedidaSm o CPMedidaMd, ver el .otui).
local function anchoDe(estilo, texto)
    local m = medidores[estilo]
    if not m then
        m = g_ui.createWidget(estilo, ventana)
        medidores[estilo] = m
    end
    m:setText(texto)
    return m:getTextSize().width
end

-- Parte `texto` en líneas de `ancho` px como mucho y ajusta el alto del widget. Sustituye a text-wrap, que mide distinto
-- de como dibuja: se pasaba del borde (Brujo) o cortaba antes de tiempo en las líneas con acentos (Gunslinger).
local function envolver(w, estilo, texto, ancho, altoLinea)
    local lineas, actual = {}, ''
    for palabra in texto:gmatch('%S+') do
        local prueba = actual == '' and palabra or (actual .. ' ' .. palabra)
        if actual ~= '' and anchoDe(estilo, prueba) > ancho then
            table.insert(lineas, actual)
            actual = palabra
        else
            actual = prueba
        end
    end
    if actual ~= '' then table.insert(lineas, actual) end
    w:setText(table.concat(lineas, '\n'))
    w:setHeight(math.max(1, #lineas) * altoLinea)
    return #lineas
end
-- Profesión (30-oct): una por personaje; server/cuentas/cuentas.py la guarda y crafteo.lua la hace cumplir.
local OFICIOS = {
    { id = 'herreria', nombre = 'Herrería', estacion = 3458, texto = 'Armaduras de placas, armas del Guardián y lingotes.' },
    { id = 'alquimia', nombre = 'Alquimia', estacion = 8995, texto = 'Pociones y esencias: las piden todas las demás.' },
    { id = 'carpinteria', nombre = 'Carpintería', estacion = 2743, texto = 'Arcos, varas, varitas, instrumentos y armas de fuego.' },
    { id = 'sastreria', nombre = 'Sastrería', estacion = 24414, texto = 'Túnicas de tela y jubones de cuero.' },
}
local oficio = nil
local botonesOficio = {}
local function atuendos()
    if raza.atuendos then
        return raza.atuendos
    end
    local l = { CIUDADANO[sexo] }
    for _, a in ipairs(ATUENDOS_CLASE[elegida.id][sexo]) do l[#l + 1] = a end
    return l
end

local function post(cuerpo, callback)
    HTTP.post(Services.createAccount, json.encode(cuerpo), function(message, err)
        local parte = not err and message and message:match('{.*}')
        local ok, r = pcall(json.decode, parte or '')
        callback(ok and type(r) == 'table' and r or nil)
    end, false)
end

local function iconoDe(widget, nombreHabilidad)
    local s = SpellInfo and SpellInfo.Default and SpellInfo.Default[nombreHabilidad]
    if s then
        widget:setImageSource(SpelllistSettings.Default.iconFile)
        widget:setImageClip(Spells.getImageClip(s.clientId, 'Default'))
    end
end

local function apariencia() return ventana.escena.grupo.apariencia end

local function pintarFigura()
    local a = apariencia()
    local at = atuendos()[look.atuendo]
    ventana.escena.grupo.figura:setOutfit({ type = at[1], head = look.head, body = look.body, legs = look.legs,
                                            feet = look.feet })
    a.sexo.hombre:setChecked(sexo == 'hombre')
    a.sexo.mujer:setChecked(sexo == 'mujer')
    a.atuendo.nombre:setText(at[2])
    for _, w in ipairs(a.razas:getChildren()) do
        w:setChecked(w.raza == raza)
    end
    a.razaTexto:setText(raza.texto)
    local tine = not raza.atuendos or at.tine -- los atuendos de criatura no se tiñen: se avisa en el título
    a.tituloColores:setText(tine and tr('Colores') or tr('Colores (este atuendo no se tiñe)'))
    for _, w in ipairs(a.partes:getChildren()) do
        w:setChecked(w.parte == parte)
        w.muestra:setBackgroundColor(getOutfitColor(look[w.parte]))
    end
    for _, w in ipairs(a.paleta:getChildren()) do
        w:setChecked(w.color == look[parte])
    end
end

function CrearPersonaje.atuendo(paso)
    local n = #atuendos()
    look.atuendo = (look.atuendo - 1 + paso) % n + 1
    pintarFigura()
end

function CrearPersonaje.parte(p)
    parte = p
    pintarFigura()
end

function CrearPersonaje.color(c)
    look[parte] = c
    pintarFigura()
end

function CrearPersonaje.azar()
    look.atuendo = math.random(#atuendos())
    for _, p in ipairs(PARTES) do
        look[p[1]] = math.random(0, NUM_COLORES - 1)
    end
    pintarFigura()
end

function CrearPersonaje.raza(r)
    raza = r
    look.atuendo = raza.atuendos and 1 or math.min(2, #atuendos())
    pintarFigura()
end

local function crearApariencia()
    local a = apariencia()
    for _, r in ipairs(RAZAS) do
        local w = g_ui.createWidget('Button', a.razas)
        w.raza = r
        w:setText(tr(r.nombre))
        w.onClick = function() CrearPersonaje.raza(r) end
    end
    for _, p in ipairs(PARTES) do
        local w = g_ui.createWidget('CPParte', a.partes)
        w.parte = p[1]
        w:setText(tr(p[2]))
        w.onClick = function() CrearPersonaje.parte(p[1]) end
    end
    for c = 0, NUM_COLORES - 1 do
        local w = g_ui.createWidget('CPColor', a.paleta)
        w.color = c
        w:setBackgroundColor(getOutfitColor(c))
        w.onClick = function() CrearPersonaje.color(c) end
    end
end

local function cifra(w, etiqueta, valor, color)
    w.etiqueta:setText(etiqueta)
    w.valor:setText(tostring(valor))
    if color then w.valor:setColor(color) end
end

local function pintarClase()
    local c = elegida
    for _, b in ipairs(botones) do
        b:setChecked(b.clase == c)
        if b.clase ~= c then -- divisor de 1 px entre filas (el marco de la lista ya cierra la última)
            b:setBorderWidth(0)
            b:setBorderWidthBottom(b.ultima and 0 or 1)
            b:setBorderColorBottom(T.borde)
        end
    end
    local f = ventana.ficha
    f.nombre:setText(c.nombre)
    f.roles:setText(c.roles)
    f.dificultad.texto:setText(tr('Dificultad') .. ' ' .. ({ 'baja', 'media', 'alta' })[c.dificultad])
    for i, barra in ipairs(f.dificultad.barras:getChildren()) do
        barra:setBackgroundColor(i <= c.dificultad and T.acento or T.borde)
    end
    local interior = cols.ficha - 56 -- padding de la ficha: 24 + 32
    envolver(f.texto, 'CPMedidaMd', c.texto, interior, 18)
    f.specs:destroyChildren()
    for _, s in ipairs(c.specs) do
        local w = g_ui.createWidget('CPEspecialidad', f.specs)
        w.n:setText(s[1])
        w.r:setText(s[2])
    end
    f.habs:destroyChildren()
    local celda = math.floor((interior - 16) / 3) -- tres por fila, separadas 8
    local lineas = 1
    for _, nombre in ipairs(c.habs) do
        local w = g_ui.createWidget('CPHabilidad', f.habs)
        w:setWidth(celda)
        lineas = math.max(lineas, envolver(w.nombre, 'CPMedidaSm', nombre, celda, 17))
        w:setTooltip(nombre)
        iconoDe(w.marco.icono, nombre)
    end
    local alto = 36 + 6 + lineas * 17
    f.habs:setHeight(alto)
    for _, w in ipairs(f.habs:getChildren()) do w:setHeight(alto) end
    cifra(f.cifras.vida, tr('Vida'), c.vida, T.hp)
    cifra(f.cifras.mana, tr('Maná'), c.mana, T.mana)
    cifra(f.cifras.carga, tr('Carga'), c.cap)
    ventana.pie.centro.crear:setText(tr('Crear') .. ' ' .. c.nombre:lower())
end

-- En pantallas anchas el contenido no pasa de ANCHO_MAX: los márgenes laterales crecen (no se estira la ficha).
local ANCHO_MAX = 1440
-- Columnas de mayor a menor (7-nov). Se usa la primera en la que suelo + apariencia caben entre la lista y la ficha.
-- Antes solo había 4x/3x con lista 280 y ficha 400: por debajo de ~1310 px el suelo pisaba la lista y la ficha.
-- compacta = la lista enseña solo los íconos (nombre y resumen van al tooltip).
local DISPOSICIONES = {
    { lista = 280, ficha = 400, hueco = 40, escala = 4 },
    { lista = 280, ficha = 400, hueco = 40, escala = 3 },
    { lista = 280, ficha = 352, hueco = 24, escala = 3 },
    { lista = 280, ficha = 352, hueco = 24, escala = 2 },
    { lista = 58, ficha = 400, hueco = 24, escala = 2, compacta = true },
    { lista = 58, ficha = 352, hueco = 16, escala = 2, compacta = true },
}

local function ajustarPie(lado)
    local pie = ventana.pie
    local disponible = ventana:getWidth() - 2 * lado
    -- Profesiones: 124 si cabe todo como en el diseño (1232 px); si no, 118 (lo justo para «Carpintería» + ícono).
    local bw = disponible >= 1232 and 124 or 118
    for _, b in ipairs(pie.oficio.botones:getChildren()) do b:setWidth(bw) end
    local ow = 4 * (bw + 8)
    pie.oficio:setWidth(ow)
    local c = pie.centro
    local cw = math.min(680, disponible - ow - 24)
    local crear = cw >= 680 and 248 or math.max(160, math.floor(cw * 0.36))
    local dado = cw >= 600 and 96 or 80
    local hueco = cw >= 680 and 32 or 16
    c:setWidth(cw)
    c.crear:setWidth(crear)
    c.dado:setWidth(dado)
    c.nombre:setWidth(cw - crear - dado - 8 - hueco)
end

local function ajustar()
    if not ventana then return end
    local lado = math.max(24, math.floor((ventana:getWidth() - ANCHO_MAX) / 2))
    ventana.barra.volver:setMarginLeft(lado)
    ventana.barra.cupo:setMarginRight(lado)
    ventana.tituloLista:setMarginLeft(lado)
    ventana.ficha:setMarginRight(lado - 24)
    ventana.pie.centro:setMarginRight(lado)
    ventana.pie.oficio:setMarginLeft(lado)
    ajustarPie(lado)
    local esc = ventana.escena
    local g = esc.grupo
    local aw = g.apariencia:getWidth()
    local altoEsc = ventana:getHeight() - ventana.barra:getHeight() - ventana.pie:getHeight()
    local d
    for _, x in ipairs(DISPOSICIONES) do
        d = x
        local anchoEsc = ventana:getWidth() - lado - x.lista - x.ficha - (lado - 24)
        if anchoEsc >= 96 * x.escala + x.hueco + aw + 32 and altoEsc >= math.max(96 * x.escala, g.apariencia:getHeight()) + 32 then
            break
        end
    end
    local cambia = cols.lista ~= d.lista or cols.ficha ~= d.ficha
    cols = d
    ventana.lista:setWidth(d.lista)
    ventana.tituloLista:setWidth(d.lista)
    ventana.ficha:setWidth(d.ficha)
    -- 13-nov: con 10 clases, las filas de 56 px pisaban el pie a 720 de alto. La fila mide lo que cabe entre el título
    -- de la lista y el pie (como mucho 56); por debajo de 40 px se esconde el resumen (sale en el tooltip).
    local n = math.max(1, #(botones or {}))
    local cabe = ventana:getHeight() - ventana.barra:getHeight() - ventana.pie:getHeight()
        - ventana.tituloLista:getHeight() - 24 - 8 - 16
    local alto = math.max(28, math.min(56, math.floor((cabe - 2) / n)))
    local conResumen = not d.compacta and alto >= 40
    for _, b in ipairs(botones or {}) do
        b:setHeight(alto)
        b.nombre:setVisible(not d.compacta)
        b.resumen:setVisible(conResumen)
        b.nombre:setMarginTop(conResumen and math.max(2, math.floor((alto - 37) / 2)) or math.floor((alto - 18) / 2))
        if not conResumen then b:setTooltip(b.clase.nombre .. '\n' .. b.clase.resumen) else b:removeTooltip() end
    end
    local escala = d.escala
    local baldosa = 32 * escala
    g.suelo:setSize({ width = baldosa * 3, height = baldosa * 3 })
    g.suelo:getLayout():setCellSize({ width = baldosa, height = baldosa })
    g.figura:setSize({ width = 64 * escala, height = 64 * escala })
    g.figura:setMarginRight(baldosa + 8 * escala) -- baldosa central + desplazamiento 8,8 del atuendo
    g.figura:setMarginBottom(baldosa + 8 * escala)
    g:setSize({ width = baldosa * 3 + d.hueco + aw, height = math.max(baldosa * 3, g.apariencia:getHeight()) })
    if cambia and botones then pintarClase() end -- la ficha cambió de ancho: volver a partir sus textos
end

local function avisar(texto)
    if not ventana then return end
    local c = ventana.pie.centro
    c.nombre:setOn(texto ~= nil)
    -- Los errores del servidor llegan a ~95 caracteres: se parten en líneas que crecen hacia arriba, sobre «Nombre».
    local ancho = c:getWidth() - c.etiqueta:getWidth() - 12
    envolver(c.error, 'CPMedidaSm', texto or '', ancho, 17)
end

function CrearPersonaje.sexo(s)
    sexo = s
    pintarFigura()
end

function CrearPersonaje.sugerir()
    post({ type = 'generatecharactername' }, function(r)
        if ventana and r and r.GeneratedName then
            ventana.pie.centro.nombre:setText(r.GeneratedName)
            avisar(nil)
        end
    end)
end

-- opts = { modo = 'cuenta'|'personaje', email, password, llave (Beta Cerrada, opcional), cupo = 'Personaje 2 de 2', alCrear = fn(), alVolver = fn() }
function CrearPersonaje.abrir(opts)
    CrearPersonaje.cerrar()
    opciones = opts
    look = { atuendo = 2, head = 78, body = 106, legs = 116, feet = 95 } -- el primero de la clase (1 = Ciudadano)
    parte = 'head'
    raza = RAZAS[1]
    medidores = {}
    cols = { lista = 280, ficha = 400, compacta = false }
    ventana = g_ui.displayUI('crearPersonaje')
    ventana.barra.titulo:setText(opts.modo == 'cuenta' and tr('Tu primer personaje') or tr('Nuevo personaje'))
    ventana.barra.cupo:setText(opts.cupo or '')
    botones = {}
    for _, c in ipairs(CLASES) do
        local b = g_ui.createWidget('CPClase', ventana.lista)
        b.clase = c
        iconoDe(b.icono, c.habs[1])
        b.nombre:setText(c.nombre)
        b.resumen:setText(c.resumen)
        b.onClick = function()
            elegida = c
            -- 13-nov: al elegir clase se ve su primer atuendo (antes el Ciudadano: parecía que la clase no tenía)
            look.atuendo = math.min(2, #atuendos())
            pintarClase()
            pintarFigura()
        end
        table.insert(botones, b)
    end
    botones[#botones].ultima = true -- el marco de la lista ya dibuja su borde de abajo
    for _ = 1, 9 do
        g_ui.createWidget('CPBaldosa', ventana.escena.grupo.suelo):setItemId(SUELO)
    end
    crearApariencia()
    oficio, botonesOficio = nil, {}
    for _, o in ipairs(OFICIOS) do
        local b = g_ui.createWidget('CPOficio', ventana.pie.oficio.botones)
        b:setText(o.nombre)
        b.icono:setItemId(o.estacion)
        b:setTooltip(o.texto .. '\n' .. tr('La Cocina es libre para todos.'))
        b.onClick = function()
            oficio = o
            for _, x in ipairs(botonesOficio) do x:setChecked(x == b) end
            avisar(nil)
        end
        table.insert(botonesOficio, b)
    end
    ventana.pie.centro.nombre.onTextChange = function() avisar(nil) end
    ventana.onGeometryChange = ajustar
    ajustar()
    pintarClase()
    pintarFigura()
    -- Gira al personaje como en la pantalla de WoW: una dirección cada 2 s.
    local dir = 2
    giro = cycleEvent(function()
        if ventana then
            dir = (dir + 1) % 4
            ventana.escena.grupo.figura:setDirection(dir)
        end
    end, 2000)
    -- El nombre empieza vacío (7-nov): solo se propone uno si el jugador pulsa «Sugerir».
    ventana.pie.centro.nombre:focus()
end

function CrearPersonaje.cerrar()
    if giro then
        removeEvent(giro)
        giro = nil
    end
    if ventana then
        ventana:destroy()
        ventana = nil
    end
end

function CrearPersonaje.volver()
    local f = opciones and opciones.alVolver
    CrearPersonaje.cerrar()
    if f then f() end
end

function CrearPersonaje.crear()
    local o = opciones
    local boton = ventana.pie.centro.crear
    local nombre = ventana.pie.centro.nombre:getText():trim()
    if not oficio then
        avisar(tr('Elige tu profesión (abajo a la izquierda).'))
        return
    end
    boton:disable()
    post({
        type = o.modo == 'cuenta' and 'createaccountandcharacter' or 'createcharacter',
        EMail = o.email, Password = o.password, BetaKey = o.llave, -- llave de Beta Cerrada (solo modo 'cuenta')
        CharacterName = nombre, CharacterSex = sexo, CharacterVocation = elegida.id, CharacterRace = raza.id,
        CharacterProfession = oficio.id,
        LookType = atuendos()[look.atuendo][1],
        LookHead = look.head, LookBody = look.body, LookLegs = look.legs, LookFeet = look.feet,
    }, function(r)
        if not ventana then return end
        boton:enable()
        if not r then
            avisar(tr('No se pudo contactar al servidor. Intenta de nuevo.'))
        elseif not r.Success then
            avisar(r.errorMessage or tr('No se pudo crear el personaje.'))
        else
            local f = o.alCrear
            CrearPersonaje.cerrar()
            if f then f() end
        end
    end)
end
