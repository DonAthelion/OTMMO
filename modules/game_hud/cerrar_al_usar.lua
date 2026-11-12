-- OT-MMO (11-nov): «CloseOnUse». Algunos objetos se usan sobre el mundo (pescar, cavar, subir con cuerda, regar...):
-- al usarlos se cierran el inventario (Personaje / Bolsas) y las ventanas de tus mochilas para dejarte ver dónde
-- apuntas. Vale para las dos vistas del inventario y para la barra de atajos.
-- Configurable aquí: añadir o quitar ids (id de cliente). Es solo del cliente: el servidor no cambia.
CERRAR_AL_USAR = {
    [3003] = 'cuerda', [646] = 'cuerda élfica',
    [3457] = 'pala', [5710] = 'pala ligera',
    [3456] = 'pico',
    [3308] = 'machete',
    [3453] = 'guadaña', [3293] = 'hoz',
    [3304] = 'palanca',
    [3483] = 'caña de junco', [9306] = 'caña de fresno / ribera', [29950] = 'caña de raíz / de la Puerta',
    [36605] = 'caña de basalto', [60297] = 'caña dorada',
    [650] = 'regadera', -- granjas (server/scripts/granjas/huerta.lua)
    [8827] = 'Piedra de Hogar', -- server/scripts/hogar.lua (12-nov: que se vea la carga)
}

local originales = {}

local function idDe(cosa)
    if type(cosa) == 'number' then return cosa end
    return cosa and cosa.isItem and cosa:isItem() and cosa:getId() or nil
end

-- Cierra lo que tapa el mundo: Personaje (con la bolsa) y pliega las ventanas de tus bolsas que estén a la vista.
-- Las bolsas NO se cierran en el servidor: el objeto que se está usando vive en una de ellas y el «usar con» que
-- llega después (al apuntar) manda su casilla; con la bolsa cerrada el servidor ya no lo encontraría.
function cerrarVentanasAlUsar()
    -- hijo directo del panel del juego: una búsqueda recursiva desde la raíz daba antes con la tarjeta «personaje» del
    -- panel de administración y, para el staff, la ventana no se cerraba
    local personaje = modules.game_interface.getRootPanel():getChildById('personaje')
    if personaje and personaje:isVisible() and togglePersonaje then togglePersonaje() end
    local espalda = g_game.getLocalPlayer() and g_game.getLocalPlayer():getInventoryItem(InventorySlotBack)
    for id = 0, 31 do
        local c = g_game.getContainer(id)
        local w = c and not c:isClosed() and c.window
        if w and w:isVisible() and w.minimize and not (w.isOn and w:isOn()) then
            local it = c:getContainerItem()
            -- solo las bolsas del jugador (con padre, o la de la espalda); un cofre o un cadáver se quedan
            if c:hasParent() or (espalda and it and it:getId() == espalda:getId()) then w:minimize() end
        end
    end
end

local function envolver(tabla, nombre, posicion)
    local original = tabla[nombre]
    if type(original) ~= 'function' then return end
    originales[#originales + 1] = { tabla, nombre, original }
    tabla[nombre] = function(...)
        local id = idDe((select(posicion, ...)))
        -- primero lo de siempre (el paquete sale con la casilla real), luego se despeja la pantalla
        local r = { original(...) }
        if id and CERRAR_AL_USAR[id] then cerrarVentanasAlUsar() end
        return unpack(r)
    end
end

function instalarCerrarAlUsar()
    if #originales > 0 then return end
    -- g_game.use(item), g_game.useWith(item, destino), g_game.useInventoryItem(id), g_game.useInventoryItemWith(id, ...)
    envolver(g_game, 'use', 1)
    envolver(g_game, 'useWith', 1)
    envolver(g_game, 'useInventoryItem', 1)
    envolver(g_game, 'useInventoryItemWith', 1)
    -- apuntar con la cruz (clic derecho en la caña, la cuerda...): se cierra al empezar a apuntar
    if modules.game_interface then envolver(modules.game_interface, 'startUseWith', 1) end
end

function quitarCerrarAlUsar()
    for i = #originales, 1, -1 do
        local o = originales[i]
        o[1][o[2]] = o[3]
    end
    originales = {}
end
