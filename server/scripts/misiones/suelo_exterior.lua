-- Predicado compartido por colocación inicial, adopción y refuerzo de vegetación.
return function(pos)
	local tile = Tile(pos)
	if not tile or tile:getHouse() then return false end
	local ground = tile:getGround()
	if not ground or ground:getName() ~= "grass" then return false end
	local arriba = pos.z > 0 and Tile(Position(pos.x, pos.y, pos.z - 1))
	return not arriba or not arriba:getGround()
end
