-- Comprueba que los scripts de combate compilan (sin ejecutarlos: usan el motor).
for _, f in ipairs({
	"server/scripts/combate/linea_vision.lua", "server/scripts/combate/avisos.lua", "server/scripts/combate/combate.lua",
	"server/scripts/combate/sala_prueba.lua", "server/scripts/clases/guardian.lua",
}) do
	local ok, err = loadfile(f)
	assert(ok, err)
	print("sintaxis ok " .. f)
end
