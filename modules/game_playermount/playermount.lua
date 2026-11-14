function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    offline()
end

function online()
    if g_game.getFeature(GamePlayerMounts) then
        Keybind.new("Movement", "Mount/dismount", "Ctrl+R", "")
        Keybind.bind("Movement", "Mount/dismount", {
            {
              type = KEY_DOWN,
              callback = toggleMount,
            }
          })
    end
end

function offline()
    if g_game.getFeature(GamePlayerMounts) then
        Keybind.delete("Movement", "Mount/dismount")
    end
end

-- OT-MMO (14-nov): la tecla de montar lanza la habilidad «Montar» (server/scripts/monturas/monturas.lua): a pie llama a
-- la montura favorita (la que se elige en la ventana Monturas, game_monturas) con su carga de 1,5 s; montado, baja al
-- instante. Antes mandaba el paquete de montar de Tibia y el servidor contestaba «Usa la habilidad Montar».
function toggleMount()
    if g_game.getLocalPlayer() then
        g_game.talk('montar')
    end
end

function mount()
    local player = g_game.getLocalPlayer()
    if player then
        player:mount()
    end
end

function dismount()
    local player = g_game.getLocalPlayer()
    if player then
        player:dismount()
    end
end
