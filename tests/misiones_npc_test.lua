local events={}
local function event(name) local e=setmetatable({},{__index=function() return function() end end});events[name or tostring(e)]=e;return e end
CreatureEvent=event GlobalEvent=event Action=event EventCallback=event
function Position(x,y,z) return {x=x,y=y,z=z,getDistance=function() return 0 end,sendMagicEffect=function() end} end
function Tile() return nil end
function addEvent() end
local pos=Position(100,100,7)
local npc={getName=function() return 'Explorador' end,isNpc=function() return true end,getPosition=function() return pos end}
function Npc() return npc end
function Creature(id) return id==42 and npc or nil end
Game={getSpectators=function() return {npc} end}
db={query=function() end,storeQuery=function() return nil end,escapeString=function(s) return "'"..s.."'" end}
local output={}
local player={getId=function() return 1 end,getGuid=function() return 1 end,getLevel=function() return 10 end,getPosition=function() return pos end,
 registerEvent=function() end,sendTextMessage=function() end,sendExtendedOpcode=function(_,op,data) output[#output+1]=data end,
 getVocation=function() return {getBaseId=function() return 4 end,getId=function() return 4 end,getDemotion=function() return nil end} end}
Misiones={LISTA={}}
for i=1,12 do Misiones.LISTA[i]={id='q'..i,nombre='Mision '..i,nivel=1,da='Explorador',recibe='Explorador',objetivos={},recompensa={},intro='Hola',final='Gracias',progreso='Sigue',zona='Bosque'} end
dofile('server/scripts/misiones/misiones.lua')
events.MisionesArranque.onStartup();events.MisionesLogin.onLogin(player)
local function send(s) events.MisionesOpcode.onExtendedOpcode(player,111,s) end
send('N|42');assert(output[#output]:sub(1,2)=='L|')
local _,n=output[#output]:gsub('"modo":"ofrecer"','');assert(n==12)
for i=1,12 do send('A|q'..i) end
send('N|42');local _,n=output[#output]:gsub('"modo":"entregar"','');assert(n==12)
send('C|q7');assert(output[#output]:sub(1,2)=='L|');local _,n=output[#output]:gsub('"modo":"entregar"','');assert(n==11)
assert(not output[#output]:find('"id":"q7"'))
for i=1,12 do if i~=7 then send('C|q'..i) end end
assert(output[#output]:find('"misiones":%[%]'))
local n=#output;send('N|999');assert(#output==n)
print('misiones: 12 simultaneous turn-ins, remaining list refresh, empty list and invalid NPC pass')
