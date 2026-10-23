local function test(name, fn)
    local ok, err = pcall(fn)
    print('UI_REVIEW ' .. name .. ': ' .. (ok and 'PASS' or tostring(err)))
end
modules.client_entergame.EnterGame.hide()
local root = modules.game_interface.getRootPanel()
root:show()
test('hud', function() modules.game_hud.hudController:onGameStart() end)
test('bars', function()
    local a = modules.game_actionbar
    for i = 1, 2 do
        local bar = g_ui.loadUI('/modules/game_actionbar/otui/actionbar', root)
        bar:setId('actionbar.' .. i)
        bar.n = i
        a.actionBars[i] = bar
        for n = 1, 10 do
            local w = g_ui.createWidget('ActionButton', bar.tabBar)
            w:setId(i .. '.' .. n)
            w.hotkeyLabel:setText(tostring(n % 10))
        end
        bar:setOn(true)
    end
    a.instalarFlotantes()
    for _, cols in ipairs({1,2,5,10}) do
        a.actionBars[1].otmmoColumnas = cols
        a.colocarFlotante(a.actionBars[1])
        assert(a.actionBars[1].tabBar:getChildCount() == 10)
    end
end)
test('vitals', function()
    local c = modules.game_vitals.vitalsController
    c:onGameStart()
    c.ui:show()
    c.ui.health.text:setText('240 / 240')
    c.ui.mana.text:setText('180 / 180')
    c.ui:raise()
    assert(c.ui:isVisible())
    assert(c.ui:getWidth() == 470)
    assert(c.ui:getHeight() >= 54)
    assert(c.ui:getY() >= root:getY())
    assert(c.ui:getY() + c.ui:getHeight() <= root:getY() + root:getHeight())
end)
test('party', function()
    ProtocolGame.onExtendedOpcode({}, 105, 'G|1^Alia Test^4^80^60^1^1^24^800^1000^1000^1000^7~2^Druida Test^2^50^70^0^1^22^350^700^1002^1000^7')
    assert(modules.game_grupo.grupoController.ui.lista:getChildByIndex(1).pct:getText() == '800 / 1000')
    ProtocolGame.onExtendedOpcode({},105,'G|1^Alia Test^4^80^60^1^1^24^800^1000^1000^1000^7~1^Alia Test^4^80^60^1^1^24^800^1000^1000^1000^7')
    assert(modules.game_grupo.grupoController.ui.lista:getChildCount()==1,'duplicate member rendered')
    modules.game_grupo.pintarAliados()
end)
test('quests', function()
    modules.game_misiones.probar('E', json.encode({ activas = {{id='qa',nombre='Explorar el sendero',completa=false,color='amarillo',recibe='Explorador',objetivos={{actual=1,total=3,texto='Recorre el sendero'}},donde={}}}, marcas={} }))
    modules.game_misiones.probar('L', json.encode({npc='Explorador',misiones={{id='qa',nombre='Explorar el sendero',modo='ofrecer'},{id='qb',nombre='Restos del bosque',modo='entregar'}}}))
    local c = modules.game_npctrade.controllerNpcTrader
    c.legacyMode = false
    c:initNpcWindow({getName=function() return 'Explorador' end,getId=function() return 42 end,getOutfit=function() return {type=128} end})
    scheduleEvent(function()
        test('npc-integrated-list',function()
            local host=c.ui:getChildById('npcMisiones')
            assert(host and host:isVisible())
            assert(host.lista:getChildCount()==2)
            assert(not c.ui.otmmoClose and not c.ui.otmmoCollapse)
            modules.game_misiones.probar('V',json.encode({npc='Explorador',id='qa',nombre='Explorar el sendero',modo='entregar',zona='Vigilia',cadena='',color='amarillo',nivel=1,texto='Gracias por explorar el sendero.',objetivos={{texto='Explora',actual=3,total=3}},recompensa={exp=100,oro=5,objetos={}},repetible=''}))
            scheduleEvent(function()
                test('npc-integrated-detail',function()
                    assert(host.scroll:isVisible())
                    assert(host.scroll:getChildCount()==1)
                    assert(host.volver:isVisible())
                    c.ui:show() c.ui:raise()
                end)
            end,300)
        end)
    end,300)
end)
test('close-collapse-resize', function()
    local w = g_ui.createWidget('MainWindow', root)
    w:setText('Prueba de ventana')
    w:resize(280,180)
    w:setPosition({x=30,y=350})
    OtmmoVentanas.recordar(w, 'qa-window')
    assert(w.otmmoClose and w.otmmoCollapse)
    local b = g_ui.createWidget('Button', w)
    b:setText('Contenido')
    local h = w:getHeight()
    OtmmoVentanas.plegar(w)
    assert(not b:isExplicitlyVisible())
    OtmmoVentanas.plegar(w)
    assert(w:getHeight() == h and b:isExplicitlyVisible())
    OtmmoVentanas.redimensionar(w,150,100)
    g_settings.set('otmmo-ui-locked',false)
    assert(w.otmmoResize:onDragEnter({x=0,y=0}))
    w.otmmoResize:onDragMove({x=20,y=30})
    assert(w:getWidth() == 300)
    g_settings.set('otmmo-ui-locked',true)
    assert(w.otmmoResize:onDragEnter({x=0,y=0}) == false)
    g_settings.set('otmmo-ui-locked',false)
end)
test('bags', function() modules.game_hud.toggleBolsas() end)
print('UI_REVIEW COMPLETE')

scheduleEvent(function()
    for _,w in ipairs(rootWidget:getChildren()) do if w ~= root and w:getId() ~= 'windowTrader' then w:hide() end end
    root:show() root:raise()
    root:setBackgroundColor('#10161C')
end, 3000)

scheduleEvent(function()
 test('actionbar-persistence',function()
    local api=modules.game_actionbar.ApiJson
    if api.setCurrentHotkeySetName('QA:Persist') then
        assert(api.getMapping(1,3).actionsetting.chatText=='curar','mapping lost after reload')
        print('UI_REVIEW persisted-after-reload: PASS')
    end
    api.createHotkeySet('QA:Persist','Knight')
    assert(api.setCurrentHotkeySetName('QA:Persist'))
    api.createOrUpdateText(1,3,'curar',true)
    local saved=json.decode(g_resources.readFileContents('/settings/otmmo-clientoptions.json'))
    local mappings=saved.hotkeyOptions.hotkeySets['QA:Persist'].actionBarOptions.mappings
    local found=false
    for _,m in ipairs(mappings) do if m.actionBar==1 and m.actionButton==3 then assert(m.actionsetting.chatText=='curar') found=true end end
    assert(found,'new mapping must reach disk immediately')
    assert(api.loadData('/settings/otmmo-clientoptions.json'))
    assert(api.setCurrentHotkeySetName('QA:Persist'))
    assert(api.getMapping(1,3).actionsetting.chatText=='curar')
 end)
end,1000)

scheduleEvent(function()
 local c=modules.game_npctrade.controllerNpcTrader
 if c.ui then c.ui:show() c.ui:raise() end
end,4000)

scheduleEvent(function()
 test('party-invitation',function()
    local oldPlayer,oldCreature,oldJoin=g_game.getLocalPlayer,g_map.getCreatureById,g_game.partyJoin
    local joined=nil
    local leader={getName=function() return 'Lider QA' end,getId=function() return 999 end,getShield=function() return ShieldWhiteYellow end}
    local ok,err=pcall(function()
        g_game.getLocalPlayer=function() return {getShield=function() return ShieldNone end} end
        g_map.getCreatureById=function() return leader end
        g_game.partyJoin=function(id) joined=id end
        modules.game_grupo.invitacionGrupo(leader,ShieldWhiteYellow)
        local box=nil
        for _,w in ipairs(rootWidget:getChildren()) do if w.content and w.content:getText():find('Lider QA') then box=w end end
        assert(box,'invitation popup missing')
        signalcall(box.onEnter,box)
        assert(joined==999,'accept did not join inviter')
    end)
    g_game.getLocalPlayer,g_map.getCreatureById,g_game.partyJoin=oldPlayer,oldCreature,oldJoin
    assert(ok,err)
 end)
 modules.game_misiones.mostrarNpcMisiones()
 local c=modules.game_npctrade.controllerNpcTrader
 if c.ui then c.ui:show() c.ui:raise() end
end,5000)
