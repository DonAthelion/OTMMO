-- Run from the client root: lua tests/lua/admin_build_stamp_test.lua
-- Exercise the real onInit with UI construction isolated from file access.
Controller = { new = function() return {} end }
assert(loadfile('modules/game_admin/game_admin.lua'))()
for i = 1, 100 do
    local name = debug.getupvalue(adminController.onInit, i)
    if not name then break end
    if name:match('^montar') then
        debug.setupvalue(adminController.onInit, i, function() end)
    end
end
local label
local widget = {
    hide = function() end, setId = function() end,
    setIcon = function() end, setText = function() end,
    version = { setText = function(_, text) label = text end }
}
g_ui = {
    importStyle = function() end,
    displayUI = function() return widget end,
    createWidget = function() return widget end
}
OtmmoVentanas = { recordar = function() end }
ProtocolGame = { registerExtendedOpcode = function() end }
g_game = { isOnline = function() return false end }
local reads
local function run(exists, contents)
    reads = 0
    g_resources = {
        fileExists = function(path)
            assert(path == '/data/version-cliente.txt')
            return exists
        end,
        readFileContents = function(path)
            reads = reads + 1
            assert(exists, 'Missing optional file must never reach native read')
            assert(path == '/data/version-cliente.txt')
            return contents
        end
    }
    adminController:onInit()
end
run(false)
assert(reads == 0)
assert(label == 'Cliente: sin sello (compilado a mano)')
run(true, '02-11-2026 01:00 UTC\r\n')
assert(reads == 1)
assert(label == 'Cliente: 02-11-2026 01:00 UTC')
print('PASS: admin initialization with missing and present build stamps')
