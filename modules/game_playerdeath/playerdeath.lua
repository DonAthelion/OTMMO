local deathTexts = {
    regular = {
        text = 'Has caído, aventurero.\nPero no todo está perdido: los dioses te devolverán\na este mundo a cambio de un pequeño sacrificio.\n\nPulsa Aceptar para seguir tu viaje.',
        height = 140,
        width = 0
    },
    unfair = {
        text = 'Has caído, aventurero.\nPero no todo está perdido: los dioses te devolverán\na este mundo a cambio de un pequeño sacrificio.\n\nEl castigo se reduce un %i%%\nporque fue una pelea injusta.\n\nPulsa Aceptar para seguir tu viaje.',
        height = 185,
        width = 0
    },
    blessed = {
        text = 'Has caído, aventurero.\nPero no todo está perdido: los dioses te devolverán a este mundo.\n\nEsta vez no pierdes nada\nporque tienes la bendición del aventurero.\n\nPulsa Aceptar para seguir tu viaje.',
        height = 170,
        width = 90
    }
}

deathController = Controller:new()
function deathController:onInit()
    deathController:registerEvents(g_game, {
        onDeath = display,
    })
end

function deathController:onTerminate()
   deathController.ui = destroyWindows()
end

function deathController:onGameEnd()
    deathController.ui = destroyWindows()
end

function destroyWindows()
    if deathController.ui and not deathController.ui:isDestroyed() then
        deathController.ui:destroy()
    end
    return nil
end

-- OT-MMO: sin ventana modal. A 0 de vida se queda abatido (modules/game_abatido, server/scripts/abatido.lua); la muerte
-- de verdad llega cuando se acepta («Ir al templo»), se acaba el tiempo o hay un wipe: solo el aviso y vuelta a entrar.
function display(deathType, penalty)
    pcall(displayDeadMessage) -- un fallo del aviso no puede impedir volver a entrar
    deathController:scheduleEvent(function()
        deathController.ui = destroyWindows()
        g_game.cancelLogin()
        CharacterList.doLogin()
    end, 1500, 'otmmoReentrar')
end

function displayDeadMessage()
    -- OT-MMO (14-nov): el HUD propio no tiene 'middleCenterLabel'; sin esta guarda display() fallaba aqui y no se
    -- volvia a entrar tras morir (el personaje quedaba tirado a 0 de vida).
    local advanceLabel = modules.game_interface.getRootPanel():recursiveGetChildById('middleCenterLabel')
    if advanceLabel and advanceLabel:isVisible() then
        return
    end

    modules.game_textmessage.displayGameMessage(tr('You are dead.'))
end

function openWindow(deathType, penalty)
    deathController.ui = destroyWindows()
    deathController.ui = g_ui.displayUI('deathwindow', rootWidget)

    local textLabel = deathController.ui:getChildById('labelText')
    if deathType == DeathType.Regular then
        if penalty == 100 then
            textLabel:setText(deathTexts.regular.text)
            deathController.ui:setHeight(deathController.ui.baseHeight + deathTexts.regular.height)
            deathController.ui:setWidth(deathController.ui.baseWidth + deathTexts.regular.width)
        else
            textLabel:setText(string.format(deathTexts.unfair.text, 100 - penalty))
            deathController.ui:setHeight(deathController.ui.baseHeight + deathTexts.unfair.height)
            deathController.ui:setWidth(deathController.ui.baseWidth + deathTexts.unfair.width)
        end
    elseif deathType == DeathType.Blessed then
        textLabel:setText(deathTexts.blessed.text)
        deathController.ui:setHeight(deathController.ui.baseHeight + deathTexts.blessed.height)
        deathController.ui:setWidth(deathController.ui.baseWidth + deathTexts.blessed.width)
    end

    local okButton = deathController.ui:getChildById('buttonOk')
    local cancelButton = deathController.ui:getChildById('buttonCancel')

    local okFunc = function()
        CharacterList.doLogin()
        deathController.ui = destroyWindows()
    end
    local cancelFunc = function()
        g_game.safeLogout()
        deathController.ui = destroyWindows()
    end

    deathController.ui.onEnter = okFunc
    deathController.ui.onEscape = cancelFunc

    okButton.onClick = okFunc
    cancelButton.onClick = cancelFunc
end

function scheduleReconnect()
    if not g_settings.getBoolean('autoReconnect') then
        return
    end
    deathController:scheduleEvent(function()
        deathController.ui = destroyWindows()
        g_game.cancelLogin()
        CharacterList.doLogin()
    end, 2000, 'scheduleAutoReconnect')
end
