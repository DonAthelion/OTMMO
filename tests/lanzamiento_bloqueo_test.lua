-- Behavioral regression: every custom spell must reject a second cast during a channel.
local now, events, spells = 0, {}, {}
Talentos = {}
function systemTime() return now end
function addEvent(fn, ms, ...) events[#events+1] = {fn=fn, args={...}} end
local function run() local e=table.remove(events,1) if e then e.fn(unpack(e.args)) end end
Game = { getSpectators=function() return {} end, createMonsterType=function() return {register=function() end} end }
function GlobalEvent() return {register=function() end, interval=function() end} end
function CreatureEvent() return {register=function() end} end
function TalkAction() return {register=function() end,separator=function() end,groupType=function() end} end
local p = {pos={x=1,y=1,z=7},health=100,mana=100,errors=0}
function p:getId() return 42 end
function p:isPlayer() return true end
function p:getPosition() return {x=self.pos.x,y=self.pos.y,z=self.pos.z} end
function p:getHealth() return self.health end
function p:addMana(n) self.mana=self.mana+n end
function p:removeCondition() end
function p:sendCancelMessage() self.errors=self.errors+1 end
function Player(id) return id==42 and p or nil end
local function obj() return setmetatable({}, {__index=function(_,k) return function(self,...) return self end end}) end
function Combat() return obj() end
function Condition() return obj() end
function createCombatArea() return {} end
function Spell()
 local s=obj()
 function s:register() spells[#spells+1]=self end
 return s
end
setmetatable(_G,{__index=function(_,k) if k:match('^[A-Z][A-Z0-9_]+$') then return k end end})
dofile('server/scripts/lanzamiento.lua')
local fired=0
assert(Lanzamiento.iniciar(p,88,10,'Prueba',1000,function() fired=fired+1 end))
assert(not Lanzamiento.iniciar(p,99,20,'Otra',1000,function() error('overlapping cast') end))
for _,file in ipairs({'guardian','druida','hechicero','cazador','brujo'}) do dofile('server/scripts/clases/'..file..'.lua') end
dofile('server/scripts/talentos/firmas.lua')
assert(#spells >= 25)
for _,spell in ipairs(spells) do assert(spell.onCastSpell(p,{})==false,'spell allowed during channel') end
assert(fired==0)
now=1000; run()
assert(fired==1 and Lanzamiento.permitir(p))
assert(Lanzamiento.iniciar(p,88,10,'Prueba',1000,function() fired=fired+1 end))
p.pos.x=2; run()
assert(fired==1 and p.mana==110 and not Lanzamiento.cargando(p),'movement must cancel and refund')
assert(Lanzamiento.iniciar(p,88,10,'Prueba',1000,function() fired=fired+1 end))
Lanzamiento.cancelar(p); now=5000; run()
assert(fired==1 and not Lanzamiento.cargando(p),'death/logout must not execute queued spell')
print('lanzamiento: '..#spells..' spells blocked; completion, movement and cancellation pass')
