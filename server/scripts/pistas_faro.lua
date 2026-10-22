-- Pistas del faro (Etapa B, 22-oct; vault OT-MMO/lore/etapa-b-avance.md). Objetos de lectura que se dan UNA vez por
-- personaje (storage) al derrotar a un jefe: se leen mirándolos. Regla de la Biblia §5 para el tramo 1-20: hablan de
-- marcas de nueve rayos y de material del faro, NUNCA de qué es el Pozo.
-- Los llaman cripta/cripta.lua (Rey Hueco) y gorruk/gorruk.lua (Gorruk Rompehielos) con «if Pistas then … end»:
-- Canary carga los scripts sin orden fijo, pero esto solo se usa en tiempo de juego.

Pistas = Pistas or {}

Pistas.LISTA = {
	-- 7528 «piece of a broken amulet»: sin ranura de equipo, no lo usa ningún otro sistema
	medallon = {
		storage = 47300, item = 7528, nombre = "medallón de nueve rayos",
		descripcion = "Un medallón viejo y frío. Nueve rayos grabados alrededor de una llama: uno conserva el dorado, "
			.. "los otros ocho están negros como el hollín. El farero del Último Faro querría verlo.",
		aviso = "Entre la ceniza del Rey Hueco queda un medallón con nueve rayos. Solo uno brilla.",
	},
	-- 637 «document» (no se puede escribir encima)
	registro = {
		storage = 47301, item = 637, nombre = "registro de envíos",
		descripcion = "Hojas cosidas con cordel. Cargas de hierro de Hondahierro pagadas por adelantado a los Colmillos. "
			.. "Cada entrega lleva la marca de nueve rayos y el mismo destino: «almacén del malecón, Vigilia». Ninguna firma.",
		aviso = "Junto al trono de Gorruk encuentras un registro de envíos con la marca de nueve rayos.",
	},
}

function Pistas.dar(player, clave)
	local p = Pistas.LISTA[clave]
	if not p or not player or player:getStorageValue(p.storage) == 1 then
		return false
	end
	local item = Game.createItem(p.item, 1)
	if not item then
		return false
	end
	item:setAttribute(ITEM_ATTRIBUTE_NAME, Cine.limpio(p.nombre))
	item:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "un")
	item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, Cine.limpio(p.descripcion))
	if player:addItemEx(item, false) ~= RETURNVALUE_NOERROR then
		local buzon = player:getInbox() -- el buzón solo acepta con FLAG_NOLIMIT (como en misiones.lua)
		if not buzon or buzon:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= RETURNVALUE_NOERROR then
			return false
		end
	end
	player:setStorageValue(p.storage, 1)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, Cine.limpio(p.aviso .. " (Míralo para leerlo.)"))
	return true
end
