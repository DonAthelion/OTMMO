-- Run from the client root: lua tests/lua/login_background_test.lua
-- Desktop must load the scene without trying to read a browser-only file.
g_platform = { getOSName = function() return 'Windows' end }
for _, script in ipairs({'background', 'faro'}) do
    arrancarFaro = nil
    assert(loadfile('modules/client_background/' .. script .. '.lua'))()
    assert(type(arrancarFaro) == 'function', script .. ' must load on Windows')
    local preference
    for i = 1, 100 do
        local name, value = debug.getupvalue(arrancarFaro, i)
        if not name then break end
        if name == 'sinMovimiento' then preference = value end
    end
    assert(preference, 'Missing movement preference function')
    local reads, exists, quiet, contents = 0, false, false, '0'
    g_settings = { getBoolean = function() return quiet end }
    g_resources = {
        fileExists = function(path)
            assert(path == '/reducir-movimiento.txt')
            return exists
        end,
        readFileContents = function()
            reads = reads + 1
            assert(exists, 'Missing browser file must not reach native read')
            return contents
        end
    }
    assert(preference() == false and reads == 0)
    quiet = true
    assert(preference() == true and reads == 0)
    quiet, exists, contents = false, true, '1\n'
    assert(preference() == true and reads == 1)
    contents = '0\n'
    assert(preference() == false and reads == 2)
end
print('PASS: desktop scene and optional movement preferences')
