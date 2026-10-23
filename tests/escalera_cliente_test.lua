function extends() return {} end
UIMap={}
dofile('client/otclient/modules/game_interface/widgets/uigamemap.lua')
local function item(id,ground) return {getId=function() return id end,isGround=function() return ground end} end
local sand,ladder,chest=item(8770,true),item(1948,false),item(2472,false)
local selected,items=sand,{sand,ladder}
local tile={getTopUseThing=function() return selected end,getItems=function() return items end}
assert(UIGameMap.getUseThingForTile(tile)==ladder,'ladder must beat usable sand')
items={sand}; assert(UIGameMap.getUseThingForTile(tile)==sand,'bare sand unchanged')
selected=chest;items={sand,ladder,chest}; assert(UIGameMap.getUseThingForTile(tile)==chest,'top item preserved')
selected=nil; assert(UIGameMap.getUseThingForTile(tile)==nil,'empty tile safe')
print('escalera: arena no oculta la escala; suelo, objetos y casilla vacía conservados')
