local caso = {}
Position = function(x,y,z) return {x=x,y=y,z=z} end
Tile = function(p)
	if p.z == 6 then return caso.techo and {getGround=function() return {} end} or nil end
	return {getHouse=function() return caso.casa end, getGround=function() return {getName=function() return caso.suelo or "grass" end} end}
end
local exterior = dofile("../../../server/scripts/misiones/suelo_exterior.lua")
local p = Position(1401,1404,7)
assert(exterior(p))
caso.casa = {}; assert(not exterior(p))
caso.casa = nil; caso.suelo = "wooden floor"; assert(not exterior(p))
caso.suelo = "grass"; caso.techo = true; assert(not exterior(p))
print("OK: arándanos en verde, sin casas, pavimento ni techo")
