Creature={}
RETURNVALUE_YOUMAYNOTATTACKTHISCREATURE=1
RETURNVALUE_YOUMAYNOTATTACKTHISPLAYER=2
PARTY_PROTECTION=1
ADVANCED_SECURE_MODE=1
function IsRetroPVP() return false end
function IsExpertPVP() return false end
dofile('server/canary/data/events/scripts/creature.lua')
local function player(party)
 return {isPlayer=function() return true end,isMonster=function() return false end,
 getParty=function() return party end,hasSecureMode=function() return false end,addEventStamina=function() end}
end
local function summon(owner)
 return {isPlayer=function() return false end,isMonster=function() return true end,getMaster=function() return owner end,addEventStamina=function() end}
end
local party={}
local a,b,enemy=player(party),player(party),player({})
local sa,sb,se=summon(a),summon(b),summon(enemy)
for _, pair in ipairs({{a,sa},{a,sb},{sa,b},{sa,sb},{a,b}}) do
 assert(Creature.onTargetCombat(pair[1],pair[2])~=true,'friendly fire must be blocked')
end
assert(Creature.onTargetCombat(a,enemy)==true,'PvP against enemy must remain enabled')
assert(Creature.onTargetCombat(a,se)==true,'hostile summon must remain attackable')
assert(Creature.onTargetCombat(a,summon(nil))==true,'wild monsters must remain attackable')
print('aliados: owner, party, enemy player/summon and wild monster pass')
