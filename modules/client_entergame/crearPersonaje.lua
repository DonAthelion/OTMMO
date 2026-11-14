-- OT-MMO: crear personaje (v2, 13-nov). Escena a pantalla completa con paneles flotantes, como la pantalla de clase de
-- WoW y la de apariencia de FFXIV; tres pasos: Clase -> Apariencia -> Nombre. Diseño y maqueta: vault
-- OT-MMO/cliente/creacion-personaje-2026-11-13 (README §7). Dos modos:
--   'cuenta'    -> desde «Crear cuenta»: manda createaccountandcharacter con el email y la contraseña ya validados.
--   'personaje' -> desde «Nuevo personaje» de la lista: manda createcharacter (server/cuentas/cuentas.py valida el
--                  límite de personajes y vuelve a validar todo lo demás).
-- Sin razas (13-nov): los atuendos de las razas no pueden montar; no se manda CharacterRace (el servidor crea Humano).
-- Rendimiento (cliente web, sin LuaJIT): un solo cycleEvent de 250 ms para toda la escena; los efectos WsT son APNG que
-- anima el motor (image-individual-animation), Lua solo los pone y los quita.
CrearPersonaje = {}
-- 14-nov: las piezas del paso Apariencia viven en apariencia.otui (las usa también la Barbería de game_npctrade)
g_ui.importStyle('/modules/client_entergame/apariencia')

-- Orden de lo conocido a lo complejo (WoW). habs = las de nivel 1 de gamelib/spells.lua (el ícono sale de ahí) con una
-- línea de qué hacen (game_libro/datos.lua) y el efecto WsT que se ve en la pose «Habilidades» (game_attachedeffects).
local CLASES = {
    { id = 'guardian', nombre = 'Guardián', resumen = 'Aguanta golpes y protege al grupo.',
      roles = { 'Tanque', 'Daño' }, dificultad = 2, vida = 300, mana = 40, cap = 470,
      frase = '«Detrás de mí, nadie cae.»',
      texto = 'Acero y escudo entre el grupo y lo que viene. Atrae los golpes, los aguanta y no deja que nadie de los suyos caiga. Si prefieres el hacha a dos manos, también sabe terminar peleas.',
      specs = { { 'Protector', 'Tanque' }, { 'Verdugo', 'Daño cuerpo a cuerpo' } },
      habs = { { 'Golpe Aturdidor', 'Deja al enemigo inmóvil 2 s', 'i_golpe_romo', 'objetivo' },
               { 'Provocación', 'Los de alrededor te atacan a ti', 'e_provocado', 'objetivo' },
               { 'Muro de Escudos', 'La mitad de daño durante 6 s', 'e_guardia' } } },
    { id = 'cazador', nombre = 'Cazador', resumen = 'Arco y lobo. La más fácil.',
      roles = { 'Daño' }, dificultad = 1, vida = 210, mana = 120, cap = 440,
      frase = '«El lobo ve lo que el arco no alcanza.»',
      texto = 'Arco, flechas y un lobo que no se separa de él. Caza solo con comodidad y en grupo pone el daño desde atrás. La clase más amable para empezar.',
      specs = { { 'Bestias', 'Daño con bestias' }, { 'Puntería', 'Daño a distancia' } },
      habs = { { 'Disparo Certero', 'Flecha potente a distancia', 'i_flecha', 'objetivo' },
               { 'Lluvia de Flechas', 'Daña y frena en 3×3', 'i_lluvia_flechas', 'objetivo' },
               { 'Llamar al Lobo', 'Tu lobo compañero aparece', 'i_naturaleza', 'objetivo' } } },
    { id = 'hechicero', nombre = 'Hechicero', resumen = 'Fuego, hielo y maná desde lejos.',
      roles = { 'Daño' }, dificultad = 2, vida = 180, mana = 180, cap = 400,
      frase = '«El maná no perdona a quien duda.»',
      texto = 'Fuego, hielo o maná puro. Frágil de cerca, devastador desde lejos: quema, congela o guarda el maná para una sola ráfaga que lo decide todo.',
      specs = { { 'Fuego', 'Daño y quemaduras' }, { 'Hielo', 'Daño y control' }, { 'Arcano', 'Ráfagas de daño' } },
      habs = { { 'Proyectil Arcano', 'Energía contra un enemigo', 'i_arcano', 'objetivo' },
               { 'Nova de Hielo', 'Daña y frena a los de cerca', 'i_nova' },
               { 'Escudo Arcano', 'El daño se paga con maná', 'e_escudo_arcano_loop' } } },
    { id = 'druida', nombre = 'Druida', resumen = 'Cura al grupo o trae la tormenta.',
      roles = { 'Sanador', 'Apoyo', 'Daño' }, dificultad = 2, vida = 200, mana = 160, cap = 420,
      frase = '«La savia recuerda cada herida.»',
      texto = 'Habla con la savia y la tormenta. Mantiene vivo al grupo, lo cubre con corteza o hace caer el cielo sobre el enemigo. El grupo lo busca antes que a nadie.',
      specs = { { 'Sanación', 'Curación' }, { 'Amparo', 'Apoyo' }, { 'Tormenta', 'Daño a distancia' } },
      habs = { { 'Curación Directa', 'Cura a un aliado o a ti', 'i_gran_cura' },
               { 'Regeneración', 'Vida poco a poco al grupo', 'c_crecimiento_loop' },
               { 'Raíces', 'El enemigo no se mueve 3 s', 'e_raiz_verde_loop', 'objetivo' } } },
    { id = 'velador', nombre = 'Velador de la Llama', resumen = 'Faroles que curan y queman la Ceniza.',
      roles = { 'Sanador', 'Apoyo', 'Daño' }, dificultad = 3, vida = 205, mana = 150, cap = 420,
      frase = '«Nadie sostiene la luz solo.»',
      texto = 'Vela la llama del Último Faro. Pone faroles en el suelo: su luz cura al grupo y quema a los no-muertos. Cuando el grupo aguanta golpes en su luz gana Llama, y con ella aviva los faroles.',
      specs = { { 'Candil', 'Curación con faroles' }, { 'Velo', 'Repartir el daño' }, { 'Juicio', 'Daño sagrado' } },
      habs = { { 'Encender Farol', 'Farol que cura durante 60 s', 'c_luz_farol_peq_loop' },
               { 'Candela', 'Cura a un aliado y da Llama', 'i_cura_luz' },
               { 'Destello', 'Quema; más a los no-muertos', 'i_destello', 'objetivo' } } },
    { id = 'monje', nombre = 'Monje del Eco', resumen = 'Puños y un espíritu a su lado.',
      roles = { 'Tanque', 'Daño', 'Sanador' }, dificultad = 3, vida = 210, mana = 130, cap = 430,
      frase = '«Lo que fui pelea a mi lado.»',
      texto = 'Entrena el recuerdo de sí mismo hasta que toma forma: su Reflejo. Pelea con los puños y saca al espíritu para el momento fuerte; fuera gasta Concentración y guardado la recupera.',
      specs = { { 'Ira', 'Daño cuerpo a cuerpo' }, { 'Baluarte', 'Tanque' }, { 'Amparo del Eco', 'Curación' } },
      habs = { { 'Manifestar', 'Tu espíritu sale o se guarda', 'i_pilar_espiritu' },
               { 'Golpe de Palma', 'Golpe al de al lado', 'i_puno', 'objetivo' },
               { 'Barrido de Pierna', 'Barres a los 8 de alrededor', 'i_torbellino' } } },
    { id = 'bardo', nombre = 'Bardo', resumen = 'Canta para golpear, herir o curar.',
      roles = { 'Daño', 'Sanador' }, dificultad = 3, vida = 200, mana = 140, cap = 420,
      frase = '«Si pierdes el pulso, pierdes la canción.»',
      texto = 'Toca la guerra, la disonancia o el himno. Sus hechizos son canciones: mantén Ctrl y marca las flechas al pulso; si caen a tiempo, la canción sale Afinada.',
      specs = { { 'Canción de Guerra', 'Cuerpo a cuerpo' }, { 'Disonancia', 'Daño a distancia' }, { 'Himno', 'Curación' } },
      habs = { { 'Acorde Hiriente', 'Nota afilada a distancia', 'i_platillo', 'objetivo' },
               { 'Tonada de Ánimo', 'Cura un poco a tu grupo', 'e_inspirado' },
               { 'Marcha Ligera', 'El grupo corre un 25 % más', 'e_prisa_ritmo' } } },
    { id = 'brujo', nombre = 'Brujo', resumen = 'Roba vida y la da a sus invocaciones.',
      roles = { 'Daño' }, dificultad = 3, vida = 180, mana = 180, cap = 400,
      frase = '«Todo contrato con el Pozo se cobra.»',
      texto = 'Firmó un contrato con las manifestaciones del Pozo. Roba la vida del enemigo, la guarda como Reserva de Ceniza y la gasta en sus invocaciones o en ráfagas de fuego gris.',
      specs = { { 'Marchitez', 'Daño en el tiempo' }, { 'Vínculo', 'Invocaciones' }, { 'Brasa', 'Ráfagas del Pozo' } },
      habs = { { 'Saeta de Ceniza', 'Proyectil de muerte; quieto', 'c_necropolis_loop' },
               { 'Beber Aliento', 'Sorbes vida y te curas', 'i_drenar', 'objetivo' },
               { 'Llamar al Tizón', 'Un Tizón del Pozo a tu lado', 'c_invocacion_loop' } } },
    { id = 'gunslinger', nombre = 'Gunslinger', resumen = 'Pistolas, rifle o metralleta de ceniza.',
      roles = { 'Daño' }, dificultad = 3, vida = 220, mana = 100, cap = 440,
      frase = '«Seis balas. Cuéntalas.»',
      texto = 'Dispara la pólvora de ceniza que inventó la Fundición. Cuenta las balas y recarga con R: si vuelves a pulsar en la franja dorada, la recámara pega más; si fallas, se encasquilla.',
      specs = { { 'Pistolero', 'Distancia corta' }, { 'Tirador', 'Gran distancia' }, { 'Ráfaga', 'Área cercana' } },
      habs = { { 'Disparo Rápido', 'Disparo fuerte; gasta 1 bala', 'e_gatillo' },
               { 'Granada de Ceniza', 'Fuego en 3×3', 'i_explosion', 'objetivo' },
               { 'Culatazo', 'Golpe que aturde 1,5 s', 'i_golpe_pesado', 'objetivo' } } },
    { id = 'ladron', nombre = 'Ladrón', resumen = 'Dagas en pares, robo y sigilo.',
      roles = { 'Daño', 'Utilidad' }, dificultad = 3, vida = 215, mana = 100, cap = 430,
      frase = '«Lo que llevas ya no es tuyo.»',
      texto = 'Pega con dos dagas: cada ataque son dos golpes y cada golpe puede robarle algo al monstruo. Se esconde en las sombras, pero sus pasos dejan huellas de ceniza.',
      specs = { { 'Rapiña', 'Robo y utilidad' }, { 'Sombra', 'Sigilo y emboscada' }, { 'Filos Gemelos', 'Daño y veneno' } },
      habs = { { 'Corte Doble', 'Dos golpes al de al lado', 'i_punalada', 'objetivo' },
               { 'Hurtar', 'Le robas algo al monstruo', 'robo', 'objetivo' },
               { 'Sigilo', 'Los monstruos dejan de verte', 'e_sigilo' } } },
}
-- Atuendos por clase (22-oct): Ciudadano para todos + 2 de la clase. Misma tabla que ATUENDOS_CLASE de
-- server/cuentas/cuentas.py y server/scripts/apariencias.lua. El resto se desbloquea jugando.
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
-- Profesión (30-oct): una por personaje; server/cuentas/cuentas.py la guarda y crafteo.lua la hace cumplir.
local OFICIOS = {
-- Textos comprobados con las recetas de server/scripts/crafteo/crafteo.lua (13-nov).
    { id = 'herreria', nombre = 'Herrería', estacion = 3458, texto = 'Armas, yelmos y armaduras de metal', para = 'Sobre todo para el cuerpo a cuerpo' },
    { id = 'alquimia', nombre = 'Alquimia', estacion = 8995, texto = 'Pociones de vida y maná, y frascos', para = 'Las usan todas las clases' },
    { id = 'carpinteria', nombre = 'Carpintería', estacion = 2743, texto = 'Arcos, flechas, lanzas y cañas', para = 'Para el Cazador y para pescar' },
    { id = 'sastreria', nombre = 'Sastrería', estacion = 24414, texto = 'Túnicas, gorros y armaduras de cuero', para = 'Sobre todo Druida y Hechicero' },
}
local ZONAS = { { 'atuendo', 'Atuendo' }, { 'head', 'Cabeza' }, { 'body', 'Cuerpo' }, { 'legs', 'Piernas' },
                { 'feet', 'Pies' }, { 'accesorios', 'Accesorios' } }
local TITULO_ZONA = { atuendo = 'Atuendo', accesorios = 'Accesorios', head = 'Color de la cabeza',
                      body = 'Color del cuerpo', legs = 'Color de las piernas', feet = 'Color de los pies' }
local PARTES = { 'head', 'body', 'legs', 'feet' }
local ES_PARTE = { head = true, body = true, legs = true, feet = true }
local NUM_COLORES = 133 -- paleta de atuendos de Tibia (la de game_outfit), índices 0-132
local COLORES_DEF = { head = 78, body = 106, legs = 116, feet = 95 } -- = COLORES_DEF de cuentas.py
local COMBOS = {
    { 'Vigilia', { 78, 106, 116, 95 } },
    { 'Ceniza', { 57, 76, 95, 114 } },
    { 'Faro', { 0, 3, 60, 97 } },
    { 'Bruma', { 31, 50, 69, 114 } },
}
local ACCESORIOS = { { 0, 'Ninguno' }, { 1, 'Accesorio 1' }, { 2, 'Accesorio 2' }, { 3, 'Los dos' } }
-- Suelo bajo el personaje: 3x3 baldosas de piedra oscura del juego (410), que casan con la pizarra. Con su baldosa
-- debajo el sprite de Tibia se lee de pie, como en el juego.
local SUELO = 410
-- Espejo de los tokens de data/styles/0-vars.otui (Lua no lee $otmmo-*)
local T = { acento = '#C1A16B', borde = '#39444C', texto = '#E2E5E6', texto2 = '#9AA7AE', hp = '#C94242',
            mana = '#347CCD', ok = '#52A674', error = '#DC6B6B', aviso = '#D99A45' }
local PASOS = { 'Clase', 'Apariencia', 'Nombre' }
-- Lo que la Barbería (game_npctrade/controllers/npc_barberia.lua) reutiliza del paso Apariencia: la misma paleta, las
-- mismas zonas y los nombres de los atuendos de clase.
CrearPersonaje.APARIENCIA = { ZONAS = ZONAS, TITULO_ZONA = TITULO_ZONA, PARTES = PARTES, ES_PARTE = ES_PARTE,
    NUM_COLORES = NUM_COLORES, ACCESORIOS = ACCESORIOS, COMBOS = COMBOS, SUELO = SUELO, T = T }
-- Nombre de un atuendo por su looktype ('hombre' o 'mujer'): Ciudadano o los de las clases; nil si no es de ahí.
function CrearPersonaje.nombreAtuendo(lt, sx)
    if CIUDADANO[sx] and CIUDADANO[sx][1] == lt then return CIUDADANO[sx][2] end
    for _, c in pairs(ATUENDOS_CLASE) do
        for _, a in ipairs(c[sx] or {}) do
            if a[1] == lt then return a[2] end
        end
    end
    return nil
end
local TICK = 250
-- Centro de la casilla del personaje dentro de las 3x3 baldosas (px de arte): ahí va el pivote de los efectos (px, py del
-- pack), igual que en el mapa (wst.lua: offset = px - (PIES - desplazamiento), dibujado en la casilla - offset). Los que en
-- el juego caen en el objetivo (golpes, proyectiles, raíces…) van a la casilla de delante (mira al sur): DELANTE.
local PIE = { x = 48, y = 48 }
local GIRO_MS, HAB_PAUSA_MS, FX_BUCLE_MS = 2000, 1400, 2600

local ventana, opciones, evento, chequeo, sello
local paso, pasoMax = 1, 1
local elegida, sexo = CLASES[1], 'hombre'
local look, deshacer = {}, {}
local zona = 'body'
local pose, addons, dir, autoGiro = 'quieto', 0, 2, true
local proxGiro, proxHab, habActual, fxHasta = 0, 0, 0, nil
local oficio, nombreEstado, nombreMsg = nil, 'vacio', nil
local creando = false
local medidores, filasClase, filasZona, filasOficio = {}, {}, {}, {}
local D = {}

-- «Reducir movimiento»: el mismo interruptor que el faro del login (client_background/faro.lua).
local function sinMovimiento()
    if g_settings.getBoolean('login-faro-quieto') then return true end
    if not g_resources.fileExists('/reducir-movimiento.txt') then return false end
    local ok, txt = pcall(g_resources.readFileContents, '/reducir-movimiento.txt')
    return ok and type(txt) == 'string' and txt:sub(1, 1) == '1'
end
CrearPersonaje.sinMovimiento = sinMovimiento -- también para la Barbería (game_npctrade)

local function anchoDe(estilo, texto)
    local m = medidores[estilo]
    if not m then
        m = g_ui.createWidget(estilo, ventana)
        medidores[estilo] = m
    end
    m:setText(texto)
    return m:getTextSize().width
end

-- Parte `texto` en líneas de `ancho` px como mucho y ajusta el alto del widget (text-wrap mide distinto de como dibuja).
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

local function atuendos()
    local l = { CIUDADANO[sexo] }
    for _, a in ipairs(ATUENDOS_CLASE[elegida.id][sexo]) do l[#l + 1] = a end
    return l
end

local function outfit(tipo, conAddons)
    return { type = tipo or atuendos()[look.atuendo][1], head = look.head, body = look.body, legs = look.legs,
             feet = look.feet, addons = conAddons and addons or 0 }
end

-- Efectos WsT ---------------------------------------------------------------------------------------------------------
-- Los datos (tamaño, ancla y capas de cada efecto) son los de game_attachedeffects (datos_wst_magia.lua, datos_wst.lua,
-- GENERADOS). Si ese módulo aún no está cargado (pantalla de entrada), se leen los archivos en una tabla aparte.
local datosFx = {}
local function listaFx(global, archivo)
    local m = modules.game_attachedeffects
    if m and m[global] then return m[global] end
    local ok, txt = pcall(g_resources.readFileContents, '/modules/game_attachedeffects/' .. archivo)
    if not ok or not txt then return {} end
    local f = loadstring(txt)
    if not f then return {} end
    local env = {}
    setfenv(f, env)
    pcall(f)
    return env[global] or {}
end

local function efecto(nombre)
    if datosFx[nombre] ~= nil then return datosFx[nombre] end
    datosFx[nombre] = false
    for _, fuente in ipairs({ { 'WST_MAGIA_DATOS', 'datos_wst_magia.lua', '/images/game/wst/magia/' },
                              { 'WST_DATOS', 'datos_wst.lua', '/images/game/wst/' } }) do
        datosFx['@' .. fuente[1]] = datosFx['@' .. fuente[1]] or listaFx(fuente[1], fuente[2])
        for _, e in ipairs(datosFx['@' .. fuente[1]]) do
            if e.nombre == nombre then
                datosFx[nombre] = { e = e, ruta = fuente[3] }
                return datosFx[nombre]
            end
        end
    end
    return false
end

local function quitarFx()
    if not ventana then return end
    ventana.escena.fxAtras:destroyChildren()
    ventana.escena.fxDelante:destroyChildren()
    fxHasta = nil
end

-- El pivote del efecto (px, py: los pies) va a los pies del personaje: la casilla central, como en el mapa.
local DELANTE = 32
local function lanzarFx(nombre, enObjetivo)
    quitarFx()
    local f = efecto(nombre)
    if not f then return 0 end
    local e, k = f.e, D.k
    -- círculos e impactos, a los pies (8 px bajo el centro del cuerpo); auras y estados, al cuerpo: como wst.lua (bajar)
    local p2 = nombre:sub(1, 2)
    local pieX, pieY = PIE.x, PIE.y + ((p2 == 'c_' or p2 == 'i_') and 8 or 0) + (enObjetivo and DELANTE or 0)
    local px, py = e.px or (e.dx + 16), e.py or (e.dy + 16)
    for _, capa in ipairs(e.capas or {}) do
        local w = g_ui.createWidget('CPFx', capa[2] and ventana.escena.fxDelante or ventana.escena.fxAtras)
        w:setImageSource(f.ruta .. e.nombre .. '_' .. capa[1])
        w:setSize({ width = e.ancho * k, height = e.alto * k })
        w:setMarginLeft((pieX - px) * k)
        w:setMarginTop((pieY - py) * k)
    end
    local dura = e.bucle and FX_BUCLE_MS or (e.ms + 80)
    fxHasta = g_clock.millis() + dura
    return dura
end

-- Escena ----------------------------------------------------------------------------------------------------------------
local function aplicarPose()
    local c = ventana and ventana.escena.figura:getCreature()
    if c then c:setStaticWalking(pose == 'caminar' and 1000 or 0) end
end

local function pintarFigura()
    local f = ventana.escena.figura
    f:setOutfit(outfit(nil, true))
    f:setDirection(dir)
    aplicarPose()
end

local function pintarHabActiva()
    for i, w in ipairs(ventana.ficha.habs:getChildren()) do
        w.marco:setBorderColor(i == habActual and T.acento or T.borde)
    end
end

function CrearPersonaje.girar(lado)
    autoGiro = false
    dir = (dir + lado) % 4
    ventana.escena.figura:setDirection(dir)
end

local function tick()
    if not ventana then return end
    local t = g_clock.millis()
    if fxHasta and t >= fxHasta then quitarFx() end
    if paso == 3 then return end
    if pose == 'habilidades' then
        if t >= proxHab then
            habActual = habActual % 3 + 1
            local h = elegida.habs[habActual]
            local dura = lanzarFx(h[3], h[4] == 'objetivo') or 0
            pintarHabActiva()
            proxHab = t + dura + HAB_PAUSA_MS
        end
    elseif autoGiro and t >= proxGiro then
        dir = (dir + 1) % 4
        ventana.escena.figura:setDirection(dir)
        proxGiro = t + GIRO_MS
    end
end

local function pintarVista()
    for _, w in ipairs(ventana.vista.pose:getChildren()) do
        if w.valor ~= nil then w:setChecked(w.valor == pose) end
    end
    for _, w in ipairs(ventana.vista.equipo:getChildren()) do
        if w.valor ~= nil then w:setChecked(w.valor == (addons > 0)) end
    end
end

function CrearPersonaje.pose(p)
    pose = p
    quitarFx()
    habActual = 0
    if p == 'habilidades' then
        dir = 2 -- de frente, para que se vea lo que lanza
        ventana.escena.figura:setDirection(dir)
        proxHab = 0
    else
        autoGiro = not sinMovimiento()
        proxGiro = g_clock.millis() + GIRO_MS
    end
    aplicarPose()
    pintarHabActiva()
    pintarVista()
end

-- Paso 1: clase ---------------------------------------------------------------------------------------------------------
local function cifra(w, etiqueta, valor, color)
    w.etiqueta:setText(etiqueta)
    w.valor:setText(tostring(valor))
    w.valor:setColor(color or T.texto)
end

local function colocarFicha()
    local f, col = ventana.ficha, ventana.clases
    local fila
    for _, b in ipairs(filasClase) do
        if b.clase == elegida then fila = b end
    end
    local arriba = col:getMarginTop()
    local abajo = ventana:getHeight() - D.m - 36 - 12 - f:getHeight()
    local y = fila and (fila:getY() - ventana:getY() - 40) or arriba
    f:setMarginTop(math.max(arriba, math.min(y, abajo)))
end

local function pintarClase()
    local c = elegida
    for _, b in ipairs(filasClase) do
        b:setChecked(b.clase == c)
        b.marco:setBorderColor(b.clase == c and T.acento or T.borde)
    end
    local f = ventana.ficha
    local interior = D.ficha - 28
    f.nombre:setText(c.nombre)
    f.resumen:setText(c.resumen)
    f.roles:destroyChildren()
    for i, r in ipairs(c.roles) do
        local w = g_ui.createWidget('CPRol', f.roles)
        w:setText(r)
        if i == 1 then w:setBorderColor(T.acento) end
    end
    f.cifras.dificultad.valor:setText(tr(({ 'Baja', 'Media', 'Alta' })[c.dificultad]))
    envolver(f.frase, 'CPMedidaSm', c.frase, interior, 18)
    f.habs:destroyChildren()
    for i, h in ipairs(c.habs) do
        local w = g_ui.createWidget('CPHab', f.habs)
        w.nombre:setText(h[1])
        w.linea:setText(h[2])
        w.tecla:setText(tostring(i))
        iconoDe(w.marco.icono, h[1])
    end
    habActual = 0
    pintarHabActiva()
    cifra(f.cifras.vida, tr('Vida'), c.vida, T.hp)
    cifra(f.cifras.mana, tr('Maná'), c.mana, T.mana)
    cifra(f.cifras.carga, tr('Carga'), c.cap)
    -- alto de la ficha = lo que ocupa
    local alto = 12 + 22 + 2 + 17 + 10 + 20 + 10 + f.frase:getHeight() + 10 + 1 + 6 + 40 * #c.habs + 10 + 34 + 10 + 16 + 14
    f:setHeight(alto)
    -- panel izquierdo: cómo juega y especializaciones
    local izq = ventana.izq
    envolver(izq.texto, 'CPMedidaSm', c.texto, D.izq - 24, 18)
    izq.specs:destroyChildren()
    for _, s in ipairs(c.specs) do
        local w = g_ui.createWidget('CPEspecialidad', izq.specs)
        w.n:setText(s[1])
        w.r:setText(s[2])
    end
    izq:setHeight(10 + 16 + 8 + 28 + 12 + 1 + 12 + 16 + 6 + izq.texto:getHeight() + 14 + 16 + 4 + 26 * #c.specs + 10)
    colocarFicha()
    addEvent(function() if ventana and paso == 1 then colocarFicha() end end) -- la fila elegida ya colocada
end

local function elegirClase(c)
    if c ~= elegida then
        elegida = c
        -- 13-nov: al elegir clase se ve su primer atuendo (antes el Ciudadano: parecía que la clase no tenía)
        look.atuendo = 2
        deshacer = {}
    end
    pintarClase()
    pintarFigura()
    if pose == 'habilidades' then proxHab = 0 end
end

-- Paso 2: apariencia ----------------------------------------------------------------------------------------------------
local function guardar()
    table.insert(deshacer, { atuendo = look.atuendo, head = look.head, body = look.body, legs = look.legs,
                             feet = look.feet })
    if #deshacer > 20 then table.remove(deshacer, 1) end
end

local pintarApariencia

local function pintarZonas()
    local ats = atuendos()
    for _, w in ipairs(filasZona) do
        local z = w.zona
        w:setChecked(z == zona)
        if ES_PARTE[z] then
            w.muestra:setBackgroundColor(getOutfitColor(look[z]))
            w.muestra:setBorderColor(T.borde)
            w.valor:setText('')
        else
            w.muestra:setBackgroundColor('alpha')
            w.muestra:setBorderColor('alpha')
            w.valor:setText(z == 'atuendo' and ats[look.atuendo][2] or (addons > 0 and tr('Vista previa') or tr('Se ganan jugando')))
        end
    end
    ventana.zonas.nota:setText((sexo == 'hombre' and tr('Hombre') or tr('Mujer')) .. '  ·  ' .. elegida.nombre)
end

pintarApariencia = function()
    if not ventana then return end
    pintarFigura()
    pintarZonas()
    local s = ventana.selector
    s.titulo:setText(tr(TITULO_ZONA[zona]))
    local esColor = ES_PARTE[zona]
    s.colores:setVisible(esColor)
    s.atuendos:setVisible(zona == 'atuendo')
    s.accesorios:setVisible(zona == 'accesorios')
    local alto = 12 + 20 + 10 + 14
    if esColor then
        local c = look[zona]
        s.colores.actual:setBackgroundColor(getOutfitColor(c))
        s.colores.actualTexto:setText('')
        for _, w in ipairs(s.colores.paleta:getChildren()) do w:setChecked(w.color == c) end
        s.colores.deshacer:setEnabled(#deshacer > 0)
        for _, w in ipairs(s.colores.combos:getChildren()) do
            local cc = w.colores
            w:setChecked(look.head == cc[1] and look.body == cc[2] and look.legs == cc[3] and look.feet == cc[4])
        end
        alto = alto + s.colores:getHeight()
    elseif zona == 'atuendo' then
        local ats = atuendos()
        for i, w in ipairs(s.atuendos.lista:getChildren()) do
            w:setChecked(i == look.atuendo)
            w.figura:setOutfit(outfit(ats[i][1], false))
            w.figura:setDirection(2)
            w.nombre:setText(ats[i][2])
        end
        alto = alto + s.atuendos:getHeight()
    else
        for _, w in ipairs(s.accesorios.botones:getChildren()) do w:setChecked(w.valor == addons) end
        alto = alto + s.accesorios:getHeight()
    end
    s:setHeight(alto)
    pintarVista()
end

function CrearPersonaje.zona(z)
    zona = z
    pintarApariencia()
end

function CrearPersonaje.color(c)
    if not ES_PARTE[zona] or look[zona] == c then return end
    guardar()
    look[zona] = c
    pintarApariencia()
end

function CrearPersonaje.atuendo(i)
    if look.atuendo == i then return end
    guardar()
    look.atuendo = i
    pintarApariencia()
end

function CrearPersonaje.azar()
    guardar()
    look.atuendo = math.random(#atuendos())
    for _, p in ipairs(PARTES) do look[p] = math.random(0, NUM_COLORES - 1) end
    pintarApariencia()
end

function CrearPersonaje.deshacer()
    local u = table.remove(deshacer)
    if not u then return end
    for k, v in pairs(u) do look[k] = v end
    pintarApariencia()
end

function CrearPersonaje.copiarATodo()
    if not ES_PARTE[zona] then return end
    local c = look[zona]
    guardar()
    for _, p in ipairs(PARTES) do look[p] = c end
    pintarApariencia()
end

function CrearPersonaje.restablecer()
    guardar()
    for _, p in ipairs(PARTES) do look[p] = COLORES_DEF[p] end
    look.atuendo = 2
    pintarApariencia()
end

function CrearPersonaje.combo(cc)
    guardar()
    for i, p in ipairs(PARTES) do look[p] = cc[i] end
    pintarApariencia()
end

function CrearPersonaje.equipo(conAddons)
    addons = conAddons and 3 or 0
    pintarFigura()
    if paso == 2 then pintarApariencia() else pintarVista() end
end

function CrearPersonaje.accesorios(a)
    addons = a
    pintarApariencia()
end

-- Paso 3: nombre, profesión y resumen -----------------------------------------------------------------------------------
local function nombreActual()
    return ventana.nombre.campo:getText():trim()
end

-- Mismas reglas que name_error() de cuentas.py: 3-25 letras, hasta 3 palabras ^[A-Z][a-z']{1,13}$, sin acentos.
local function errorLocal(n)
    if #n < 3 or #n > 25 then return tr('De 3 a 25 letras.') end
    local palabras = 0
    for p in (n .. ' '):gmatch('(.-) ') do
        palabras = palabras + 1
        if palabras > 3 or #p < 2 or #p > 14 or not p:match("^[A-Z][a-z']+$") then
            return tr('Sin acentos ni signos; cada palabra con mayúscula (hasta 3).')
        end
    end
    return nil
end

local function pintarResumen()
    local r = ventana.resumen
    r.datos:destroyChildren()
    local at = atuendos()[look.atuendo]
    local filas = {
        { tr('Clase'), elegida.nombre },
        { tr('Cuerpo'), sexo == 'hombre' and tr('Hombre') or tr('Mujer') },
        { tr('Atuendo'), at[2], true },
        { tr('Profesión'), oficio and oficio.nombre or tr('Sin elegir'), false, not oficio },
        { tr('Empieza'), tr('Templo del Último Faro') },
    }
    for _, f in ipairs(filas) do
        local w = g_ui.createWidget('CPDato', r.datos)
        w.d:setText(f[1])
        w.v:setText(f[2])
        if f[4] then w.v:setColor(T.aviso) end
        if f[3] then
            for _, p in ipairs(PARTES) do
                g_ui.createWidget('CPMuestra', w.muestras):setBackgroundColor(getOutfitColor(look[p]))
            end
        end
    end
    r:setHeight(10 + 16 + 6 + 22 * #filas + 8 + 14 + 12)
end

local function pintarNombre()
    if not ventana then return end
    local n = ventana.nombre
    local texto = nombreActual()
    local estado, color = '', T.texto2
    if nombreEstado == 'comprobando' then
        estado = tr('Comprobando...')
    elseif nombreEstado == 'ok' then
        estado, color = tr('Libre'), T.ok
    end
    n.estado:setText(estado)
    n.estado:setColor(color)
    n.campo:setOn(nombreEstado == 'error')
    local ayuda = nombreMsg or tr('De 3 a 25 letras, sin acentos; cada palabra con mayúscula.')
    if nombreEstado == 'ok' and not oficio and not creando then ayuda = tr('Ahora elige tu profesión, arriba a la izquierda.') end
    n.ayuda:setText(ayuda)
    n.ayuda:setColor(nombreEstado == 'error' and T.error or T.texto2)
    local esc = ventana.escena
    esc.placa:setText(texto)
    esc.placa:setVisible(paso == 3 and texto ~= '')
    esc.vida:setVisible(paso == 3 and texto ~= '')
    if paso == 3 then
        local b = ventana.siguiente
        b:setText(creando and tr('Creando...') or (texto ~= '' and (tr('Crear a') .. ' ' .. texto) or tr('Crear personaje')))
        b:setEnabled(not creando and nombreEstado == 'ok' and oficio ~= nil)
        if not oficio and nombreEstado == 'ok' then
            b:setTooltip(tr('Elige tu profesión (arriba a la izquierda).'))
        else
            b:removeTooltip()
        end
    end
end

local function comprobarNombre()
    chequeo = nil
    if not ventana then return end
    local n = nombreActual()
    if n == '' then
        nombreEstado, nombreMsg = 'vacio', nil
        return pintarNombre()
    end
    local err = errorLocal(n)
    if err then
        nombreEstado, nombreMsg = 'error', err
        return pintarNombre()
    end
    nombreEstado, nombreMsg = 'comprobando', nil
    pintarNombre()
    post({ type = 'checkcharactername', CharacterName = n }, function(r)
        if not ventana or nombreActual() ~= n then return end
        if not r then
            nombreEstado, nombreMsg = 'error', tr('No se pudo contactar al servidor. Intenta de nuevo.')
        elseif r.IsAvailable then
            nombreEstado, nombreMsg = 'ok', nil
        else
            nombreEstado, nombreMsg = 'error', r.errorMessage or tr('Ese nombre no se puede usar.')
        end
        pintarNombre()
    end)
end

local function alEscribir()
    if chequeo then removeEvent(chequeo) end
    nombreEstado, nombreMsg = 'escribiendo', nil
    pintarNombre()
    chequeo = scheduleEvent(comprobarNombre, 400)
end

local function ponerNombre(n)
    ventana.nombre.campo:setText(n)
    ventana.nombre.campo:setCursorPos(-1)
    ventana.nombre.campo:focus()
end

-- Tres sugerencias libres del servidor (generatecharactername da una por llamada).
function CrearPersonaje.sugerir()
    if not ventana then return end
    local caja = ventana.nombre.sugerencias
    for _, w in ipairs(caja:getChildren()) do
        if w:getId() ~= 'sugerir' then w:destroy() end
    end
    local vistos = {}
    for _ = 1, 3 do
        post({ type = 'generatecharactername' }, function(r)
            local n = ventana and r and r.GeneratedName
            if not n or n == '' or vistos[n] or #caja:getChildren() >= 4 then return end
            vistos[n] = true
            local b = g_ui.createWidget('CPSugerencia', caja)
            b:setText(n)
            b.onClick = function() ponerNombre(n) end
        end)
    end
end

local function elegirOficio(o)
    oficio = o
    for _, w in ipairs(filasOficio) do w:setChecked(w.oficio == o) end
    pintarResumen()
    pintarNombre()
end

-- Pasos y disposición ---------------------------------------------------------------------------------------------------
local function pintarPasos()
    for i, w in ipairs(ventana.pasos:getChildren()) do
        if w.paso then
            local n = w.paso
            local color = n == paso and T.acento or (n <= pasoMax and T.texto or T.texto2)
            w.num:setColor(color)
            w.texto:setColor(color)
            w:setBorderColorBottom(n == paso and T.acento or 'alpha')
            w:setEnabled(n <= pasoMax)
        end
    end
end

local function ajustar()
    if not ventana then return end
    local W, H = ventana:getWidth(), ventana:getHeight()
    local grande = W >= 1600 and H >= 900
    D = grande and { m = 24, izq = 288, col = 176, ficha = 300, fila = 46, k = 6, sel = 392, celda = 18, nombre = 480, resumen = 300 }
        or { m = 16, izq = 256, col = 140, ficha = 268, fila = 42, k = 5, sel = 352, celda = 16, nombre = 420, resumen = 272 }
    local m = D.m
    local v = ventana
    v.pasos:setMarginTop(m)
    for _, p in ipairs({ v.izq, v.zonas, v.oficios }) do
        p:setMarginTop(m)
        p:setMarginLeft(m)
    end
    v.izq:setWidth(D.izq)
    v.oficios:setWidth(D.izq)
    local of = v.oficios
    envolver(of.intro, 'CPMedidaSm', tr('Lo que sabrás fabricar. Lo demás se compra o se cambia con otros jugadores.'), D.izq - 24, 18)
    envolver(of.nota, 'CPMedidaSm', tr('Una por personaje. Se cambia con Telmo, en los Talleres, pagando oro y perdiendo el nivel de la anterior. La Cocina es para todos.'), D.izq - 24, 18)
    of:setHeight(10 + 16 + 4 + of.intro:getHeight() + 6 + #OFICIOS * 60 + 8 + of.nota:getHeight() + 12)
    v.zonas:setWidth(D.izq - 8)
    v.izq.hombre:setWidth(math.floor((D.izq - 24 - 4) / 2))
    v.izq.mujer:setWidth(math.floor((D.izq - 24 - 4) / 2))
    v.clases:setMarginTop(m + 40 + 16)
    v.clases:setMarginRight(m)
    v.clases:setWidth(D.col)
    for _, b in ipairs(filasClase) do
        b:setHeight(D.fila)
        envolver(b.nombre, 'CPMedidaFuerte', b.clase.nombre, D.col - 8 - 4 - 36 - 8 - 6, 15)
    end
    v.clases:setHeight(10 + 16 + 6 + #filasClase * (D.fila + 2) + 6)
    v.ficha:setWidth(D.ficha)
    v.selector:setMarginRight(m)
    v.selector:setMarginBottom(m + 36 + 12)
    v.selector:setWidth(D.sel)
    local pal = v.selector.colores.paleta
    pal:getLayout():setCellSize({ width = D.celda, height = D.celda })
    pal:setSize({ width = 19 * (D.celda + 1) - 1, height = 7 * (D.celda + 1) - 1 })
    local interiorSel = D.sel - 28
    v.selector.colores.combos:getLayout():setCellSize({ width = math.floor((interiorSel - 12) / 4), height = 38 })
    v.selector.colores:setHeight(28 + 10 + pal:getHeight() + 10 + 28 + 14 + 16 + 6 + 38)
    v.selector.atuendos.lista:getLayout():setCellSize({ width = math.floor((interiorSel - 12) / 3), height = 96 })
    envolver(v.selector.atuendos.texto, 'CPMedidaSm', tr('Ciudadano para todos y dos de tu clase. Más atuendos se ganan en mazmorras, raids y logros.'), interiorSel, 18)
    v.selector.atuendos:setHeight(v.selector.atuendos.texto:getHeight() + 10 + 96)
    envolver(v.selector.accesorios.texto, 'CPMedidaSm', tr('Los accesorios se ganan jugando; el personaje empieza sin ellos. Aquí puedes ver cómo le quedan.'), interiorSel, 18)
    v.selector.accesorios:setHeight(v.selector.accesorios.texto:getHeight() + 10 + 28)
    v.nombre:setMarginBottom(m + 36 + 12)
    v.nombre:setWidth(D.nombre)
    v.nombre:setHeight(10 + 16 + 6 + 40 + 6 + 16 + 8 + 28 + 12)
    v.resumen:setMarginRight(m)
    v.resumen:setMarginBottom(m + 36 + 12)
    v.resumen:setWidth(D.resumen)
    v.atras:setMarginLeft(m)
    v.atras:setMarginBottom(m)
    v.siguiente:setMarginRight(m)
    v.siguiente:setMarginBottom(m)
    v.vista:setMarginBottom(m - 1)

    -- Escena: personaje x5 a 1920x1080 y x4 a 1280x720; menos si no cabe entre los paneles.
    local arriba = m + 40 + 12
    local abajo = H - m - 36 - 12
    if paso == 3 then abajo = H - v.nombre:getMarginBottom() - v.nombre:getHeight() - 8 end
    local k = D.k
    local libreIzq = m + (paso == 1 and D.izq or (D.izq - 8)) + 8
    local libreDer = W - m - (paso == 1 and (D.col + 8 + D.ficha) or (paso == 2 and D.sel or 0)) - 8
    local function cabe(kk)
        local lado = 96 * kk
        local alto = lado + (paso == 3 and 40 or 0) -- nombre y barra encima de la cabeza
        return lado <= libreDer - libreIzq and alto <= abajo - arriba
    end
    while k > 2 and not cabe(k) do k = k - 1 end
    local cambia = D.kEscena ~= k
    D.kEscena = k
    D.k = k
    local lado = 96 * k
    local esc = v.escena
    esc:setSize({ width = lado, height = lado })
    esc.suelo:getLayout():setCellSize({ width = 32 * k, height = 32 * k })
    local top = math.floor(arriba + (abajo - arriba - lado) / 2)
    if paso == 3 then top = math.floor(abajo - lado) end
    -- centrado en la pantalla si cabe entre los paneles; si no, en el hueco que dejan
    local x = math.floor((W - lado) / 2)
    if x < libreIzq or x + lado > libreDer then x = math.floor((libreIzq + libreDer - lado) / 2) end
    esc:setMarginLeft(x)
    esc:setMarginTop(top)
    -- el atuendo (2x2 con desplazamiento 8,8) sobre la baldosa central
    esc.figura:setSize({ width = 64 * k, height = 64 * k })
    esc.figura:setMarginLeft(-8 * k)
    esc.figura:setMarginTop(-8 * k)
    esc.placa:setMarginTop(-2 * k - 4)
    esc.vida:setSize({ width = 27 * k, height = 3 * k })
    if cambia then quitarFx() end
    if paso == 1 then colocarFicha() end
end

local function mostrarPaso()
    local v = ventana
    v.izq:setVisible(paso == 1)
    v.clases:setVisible(paso == 1)
    v.ficha:setVisible(paso == 1)
    v.zonas:setVisible(paso == 2)
    v.selector:setVisible(paso == 2)
    v.oficios:setVisible(paso == 3)
    v.nombre:setVisible(paso == 3)
    v.resumen:setVisible(paso == 3)
    v.vista:setVisible(paso ~= 3)
    v.atras:setText(paso == 1 and tr('Volver') or tr('Atrás'))
    v.siguiente:setEnabled(true)
    v.siguiente:removeTooltip()
    if paso == 1 then
        v.siguiente:setText(tr('Personalizar'))
    elseif paso == 2 then
        v.siguiente:setText(tr('Siguiente: nombre'))
    end
    quitarFx()
    habActual = 0
    if paso == 3 then
        dir = 2
        pose = 'quieto'
        aplicarPose()
        v.escena.figura:setDirection(dir)
    elseif paso == 2 and pose == 'habilidades' then
        CrearPersonaje.pose('caminar')
    end
    pintarPasos()
    ajustar()
    if paso == 1 then
        pintarClase()
        pintarFigura()
        pintarVista()
    elseif paso == 2 then
        pintarApariencia()
    else
        pintarFigura()
        pintarResumen()
        pintarNombre()
        local caja = v.nombre.sugerencias
        if #caja:getChildren() <= 1 then CrearPersonaje.sugerir() end
        v.nombre.campo:focus()
    end
    if paso ~= 3 then v:focus() end
end

function CrearPersonaje.irA(n)
    if not ventana or n < 1 or n > pasoMax or creando then return end
    paso = n
    mostrarPaso()
end

function CrearPersonaje.siguiente()
    if not ventana then return end
    if paso == 3 then return CrearPersonaje.crear() end
    paso = paso + 1
    pasoMax = math.max(pasoMax, paso)
    mostrarPaso()
end

function CrearPersonaje.atras()
    if not ventana or creando then return end
    if paso > 1 then
        paso = paso - 1
        mostrarPaso()
    else
        CrearPersonaje.volver()
    end
end

function CrearPersonaje.sexo(s)
    sexo = s
    ventana.izq.hombre:setChecked(s == 'hombre')
    ventana.izq.mujer:setChecked(s == 'mujer')
    pintarFigura()
end

-- Construcción ----------------------------------------------------------------------------------------------------------
local function construir()
    local v = ventana
    -- pasos
    for i, nombre in ipairs(PASOS) do
        if i > 1 then g_ui.createWidget('CPGuion', v.pasos) end
        local w = g_ui.createWidget('CPPaso', v.pasos)
        w.paso = i
        w.num:setText(tostring(i))
        w.texto:setText(tr(nombre))
        w:setWidth(12 + anchoDe('CPMedidaSm', tostring(i)) + 8 + anchoDe('CPMedidaFuerte', tr(nombre)) + 12)
        w.onClick = function() CrearPersonaje.irA(i) end
    end
    -- clases
    filasClase = {}
    for _, c in ipairs(CLASES) do
        local b = g_ui.createWidget('CPClase', v.clases.lista)
        b.clase = c
        b.marco.icono:setImageSource('/images/login/clases/' .. c.id)
        b:setTooltip(c.resumen)
        b.onClick = function() elegirClase(c) end
        table.insert(filasClase, b)
    end
    -- escena
    for _ = 1, 9 do g_ui.createWidget('CPBaldosa', v.escena.suelo):setItemId(SUELO) end
    -- pose y equipo
    for _, p in ipairs({ { 'quieto', 'Quieto' }, { 'caminar', 'Caminar' }, { 'habilidades', 'Habilidades' } }) do
        local b = g_ui.createWidget('CPSeg', v.vista.pose)
        b.valor = p[1]
        b:setText(tr(p[2]))
        b.onClick = function() CrearPersonaje.pose(p[1]) end
    end
    for _, e in ipairs({ { false, 'Nivel 1' }, { true, 'Nivel 30' } }) do
        local b = g_ui.createWidget('CPSeg', v.vista.equipo)
        b.valor = e[1]
        b:setText(tr(e[2]))
        b:setTooltip(e[1] and tr('Con los accesorios del atuendo: se ganan jugando') or tr('Como empiezas'))
        b.onClick = function() CrearPersonaje.equipo(e[1]) end
    end
    -- zonas
    filasZona = {}
    for _, z in ipairs(ZONAS) do
        local w = g_ui.createWidget('CPZona', v.zonas.lista)
        w.zona = z[1]
        w.nombre:setText(tr(z[2]))
        w.onClick = function() CrearPersonaje.zona(z[1]) end
        table.insert(filasZona, w)
    end
    local s = v.selector
    for c = 0, NUM_COLORES - 1 do
        local w = g_ui.createWidget('CPColor', s.colores.paleta)
        w.color = c
        w:setBackgroundColor(getOutfitColor(c))
        w.onClick = function() CrearPersonaje.color(c) end
    end
    for _, cb in ipairs(COMBOS) do
        local w = g_ui.createWidget('CPCombo', s.colores.combos)
        w.colores = cb[2]
        w.nombre:setText(tr(cb[1]))
        for _, c in ipairs(cb[2]) do
            local m = g_ui.createWidget('UIWidget', w.muestras)
            m:setPhantom(true)
            m:setSize({ width = 14, height = 9 })
            m:setBackgroundColor(getOutfitColor(c))
        end
        w.onClick = function() CrearPersonaje.combo(cb[2]) end
    end
    for i = 1, 3 do
        local w = g_ui.createWidget('CPAtuendo', s.atuendos.lista)
        w.onClick = function() CrearPersonaje.atuendo(i) end
    end
    for _, a in ipairs(ACCESORIOS) do
        local b = g_ui.createWidget('CPSeg', s.accesorios.botones)
        b.valor = a[1]
        b:setText(tr(a[2]))
        b.onClick = function() CrearPersonaje.accesorios(a[1]) end
    end
    -- profesiones
    filasOficio = {}
    for _, o in ipairs(OFICIOS) do
        local w = g_ui.createWidget('CPOficio', v.oficios.lista)
        w.oficio = o
        w.icono:setItemId(o.estacion)
        w.nombre:setText(o.nombre)
        w.linea:setText(o.texto)
        w.para:setText(o.para)
        w.onClick = function() elegirOficio(o) end
        table.insert(filasOficio, w)
    end

    v.nombre.campo.onTextChange = alEscribir
end

-- opts = { modo = 'cuenta'|'personaje', email, password, llave (Beta Cerrada, opcional), cupo = 'Personaje 2 de 2',
--          alCrear = fn(nombre del personaje creado), alVolver = fn() }
function CrearPersonaje.abrir(opts)
    CrearPersonaje.cerrar()
    opciones = opts
    paso, pasoMax = 1, 1
    elegida, sexo = CLASES[1], 'hombre'
    look = { atuendo = 2, head = COLORES_DEF.head, body = COLORES_DEF.body, legs = COLORES_DEF.legs, feet = COLORES_DEF.feet }
    deshacer, zona = {}, 'body'
    local quieta = sinMovimiento()
    pose, addons, dir, autoGiro = quieta and 'quieto' or 'habilidades', 0, 2, not quieta
    proxGiro, proxHab, habActual, fxHasta = 0, 0, 0, nil
    oficio, nombreEstado, nombreMsg, creando = nil, 'vacio', nil, false
    medidores, D = {}, {}
    ventana = g_ui.displayUI('crearPersonaje')
    ventana.cupo:setText(opts.cupo or (opts.modo == 'cuenta' and tr('Tu primer personaje') or ''))
    -- el logo pequeño del fondo (client_background) quedaría debajo del panel izquierdo
    local bg = modules.client_background and modules.client_background.getBackground and modules.client_background.getBackground()
    local logo = bg and bg:getChildById('logo')
    if logo then logo:hide() end
    -- el sello de versión (client_version) va abajo a la derecha, encima del botón principal
    sello = rootWidget:recursiveGetChildById('versionCliente')
    if sello and sello:isVisible() then sello:hide() else sello = nil end
    construir()
    ventana.onGeometryChange = ajustar
    CrearPersonaje.sexo('hombre')
    mostrarPaso()
    CrearPersonaje.pose(pose)
    evento = cycleEvent(tick, TICK)
    ventana:focus()
end

function CrearPersonaje.cerrar()
    if evento then
        removeEvent(evento)
        evento = nil
    end
    if chequeo then
        removeEvent(chequeo)
        chequeo = nil
    end
    if ventana then
        local c = ventana.escena.figura:getCreature()
        if c then c:setStaticWalking(0) end
        ventana:destroy()
        ventana = nil
        local cb = modules.client_background
        if cb and cb.colocarLogo then pcall(cb.colocarLogo) end
        if sello and not sello:isDestroyed() then sello:show() end
        sello = nil
    end
    filasClase, filasZona, filasOficio, medidores = {}, {}, {}, {}
end

function CrearPersonaje.volver()
    local f = opciones and opciones.alVolver
    CrearPersonaje.cerrar()
    if f then f() end
end

function CrearPersonaje.crear()
    if not ventana or paso ~= 3 or creando then return end
    local o = opciones
    local nombre = nombreActual()
    if nombreEstado ~= 'ok' then
        if chequeo then removeEvent(chequeo) end
        comprobarNombre()
        return
    end
    if not oficio then
        nombreMsg = tr('Elige tu profesión (arriba a la izquierda).')
        ventana.nombre.ayuda:setText(nombreMsg)
        ventana.nombre.ayuda:setColor(T.error)
        nombreMsg = nil
        return
    end
    creando = true
    pintarNombre()
    post({
        type = o.modo == 'cuenta' and 'createaccountandcharacter' or 'createcharacter',
        EMail = o.email, Password = o.password, BetaKey = o.llave, -- llave de Beta Cerrada (solo modo 'cuenta')
        CharacterName = nombre, CharacterSex = sexo, CharacterVocation = elegida.id,
        CharacterProfession = oficio.id,
        LookType = atuendos()[look.atuendo][1],
        LookHead = look.head, LookBody = look.body, LookLegs = look.legs, LookFeet = look.feet,
    }, function(r)
        if not ventana then return end
        creando = false
        if not r then
            nombreEstado, nombreMsg = 'ok', nil
            pintarNombre()
            ventana.nombre.ayuda:setText(tr('No se pudo contactar al servidor. Intenta de nuevo.'))
            ventana.nombre.ayuda:setColor(T.error)
        elseif not r.Success then
            nombreEstado, nombreMsg = 'error', r.errorMessage or tr('No se pudo crear el personaje.')
            pintarNombre()
        else
            local f = o.alCrear
            CrearPersonaje.cerrar()
            if f then f(nombre) end
        end
    end)
end
