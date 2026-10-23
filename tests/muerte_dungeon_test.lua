-- Native death must handle XP/loot/temple without interception or duplicate penalties.
local events={}
setmetatable(_G,{__index=function(_,k) if k:match('^[A-Z][A-Z0-9_]+$') then return k end end})
function Condition() return {setParameter=function() end} end
function CreatureEvent(name) local e={register=function() end} events[name]=e return e end
dofile('server/scripts/dungeon.lua')
local xp, loot, cancels, consumes=10000,0,0,0
local position={x=4100,y=4100,z=7}
local p={}
function p:getPlayer() return self end
function p:getGuid() return 123 end
function p:getPosition() return position end
function p:getExperience() return xp end
function p:getDeathPenalty() return 10 end
function p:getSex() return PLAYERSEX_FEMALE end
function p:removeExperience(n) xp=xp-n end
function p:hasBlessing(n) return n==2 end
function p:removeBlessing() consumes=consumes+1 end
function p:getSlotItem() return nil end
function p:sendTextMessage() end
local corpse={setAttribute=function() end,decay=function() end}
Game={createItem=function(id,n,pos) assert(id==4247 and pos==position) return corpse end}
Blessings={PlayerDeath=function(who,c) assert(who==p and c==corpse) loot=loot+1 end}
Lanzamiento={cancelar=function() cancels=cancels+1 end}
local inst={miembros={[123]=true},caidos={},muertes=0}
function inst:caer() error('Must not respawn at bonfire') end
Dungeon.instEn=function() return inst end
assert(events.DungeonCaer.onPrepareDeath(p,nil)==true)
assert(xp==10000 and loot==0 and consumes==0,'native engine alone applies penalties')
assert(cancels==1 and inst.muertes==1)
Dungeon.instEn=function() return nil end
assert(events.DungeonCaer.onPrepareDeath(p,nil)==true)
print('muerte: native death inside/outside dungeon; no duplicate penalty or bonfire respawn')
