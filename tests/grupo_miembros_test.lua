local events={}
local function event(n) local e={register=function() end};events[n]=e;return e end
GlobalEvent=event CreatureEvent=event
local pending
function addEvent(f) pending=f end
local party={}
local function member(id)
 return {getGuid=function() return id end,getId=function() return id end,getName=function() return 'Player'..id end,
 getParty=function() return party end,getPosition=function() return {z=7,x=100,y=100,getDistance=function() return 0 end} end,
 getVocation=function() return {getId=function() return 4 end} end,getLevel=function() return 10 end,
 getHealth=function() return 100 end,getMaxHealth=function() return 100 end,getMana=function() return 50 end,getMaxMana=function() return 50 end}
end
local leader,other,stale=member(1),member(2),member(3)
stale.getParty=function() return nil end
party.getLeader=function() return leader end
party.getMembers=function() return {leader,other,other,stale} end
local sent
leader.sendExtendedOpcode=function(_,_,s) sent=s end
Game={getPlayers=function() return {leader} end}
dofile('server/scripts/grupo.lua')
events.GrupoArranque.onStartup();pending()
local n=0;for _ in sent:gmatch('Player')do n=n+1 end
assert(n==2 and not sent:find('Player3'))
print('party: leader/member duplicates and departed member filtered')
