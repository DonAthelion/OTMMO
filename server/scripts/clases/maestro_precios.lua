-- Hechizos que enseña el maestro de clase (Corvo, en el templo de Vigilia: npcs/vigilia.lua) y su PRECIO EN ORO.
-- Este es el ÚNICO sitio donde se cambian precios y niveles: maestro.lua lo lee al hablar, no hay que tocar nada más.
-- Diseño: vault OT-MMO/clases/hechizos-por-nivel.md. Tanda 1 (23-oct): Guardián y Cazador.
--
-- Cómo se eligieron los precios (economía real del servidor el 23-oct):
--   * Botín medio por muerte (probabilidad del oro × media de 1..máximo, server/scripts/monstruos):
--       Bosque 1-10 ≈ 2-12 · Tierras Altas 10-20 ≈ 9 · Marismas de Cenagal 20-30 ≈ 10 (hasta 15 los más duros).
--   * Unas 3 muertes por minuto cazando solo => ≈ 27 oro/min a nivel 15-20 y ≈ 30 oro/min a nivel 25-30.
--     Las misiones dan 40-200 de oro cada una (misiones/datos_*.lua); un caballo cuesta 300 (monturas.lua) y una poción
--     de vida 50 (Maren).
--   * Del nivel 30 en adelante aún no hay contenido: se EXTRAPOLA ≈ 1 oro/min por nivel (nv 40 ≈ 40/min, nv 60 ≈ 60,
--     nv 80 ≈ 80, nv 100 ≈ 100). Revisar cuando existan las regiones 30+.
--   * Objetivo: un hechizo normal ≈ 15 min de caza a su nivel; una versión «Gran» o uno ✦ ≈ 20 min; el definitivo
--     de nivel 100 ≈ 30 min. Sin monetización real: solo oro del juego (encima o en el banco).
--
-- Campos: nombre (cp1252, IGUAL que spell:name del hechizo: learnSpell va por nombre y player_spells lo guarda así),
--   nivel (mínimo para aprenderlo; el hechizo también lo exige), precio (oro),
--   mision = true: en el diseño es de MISIÓN DE CLASE (✦). Hasta que existan esas misiones lo enseña el maestro,
--     por oro, y lo dice al ofrecerlo. Para pasarlo a misión: quitarlo de aquí y dar learnSpell en la recompensa.
--   reemplaza = nombre del hechizo que sustituye (versiones «Gran …»: mismo hueco de la barra; ver maestro.lua).
Maestro = Maestro or {}

Maestro.HECHIZOS = {
	guardian = {
		{ nombre = "Grito de Guerra", nivel = 15, precio = 400 },                     -- 15 min × 27/min
		{ nombre = "Embestida", nivel = 20, precio = 550, mision = true },            -- ✦ 20 min × 28/min
		{ nombre = "Interponerse", nivel = 25, precio = 450 },                        -- 15 min × 30/min
		{ nombre = "Gran Golpe Aturdidor", nivel = 30, precio = 600, reemplaza = "Golpe Aturdidor" }, -- 20 min × 30/min
		{ nombre = "Cadena", nivel = 40, precio = 800, mision = true },               -- ✦ 20 min × 40/min
		{ nombre = "Pisot\243n", nivel = 50, precio = 750 },                          -- 15 min × 50/min
		{ nombre = "Desaf\237o", nivel = 60, precio = 1200, mision = true },          -- ✦ 20 min × 60/min
		{ nombre = "Remolino de Cadenas", nivel = 80, precio = 1200 },                -- 15 min × 80/min
		{ nombre = "\218ltimo Basti\243n", nivel = 100, precio = 3000, mision = true }, -- ✦ 30 min × 100/min
	},
	cazador = {
		{ nombre = "Salto Atr\225s", nivel = 15, precio = 400 },
		{ nombre = "Marca del Cazador", nivel = 20, precio = 550, mision = true },
		{ nombre = "Disparo Conmocionante", nivel = 25, precio = 450 },
		{ nombre = "Gran Disparo Certero", nivel = 30, precio = 600, reemplaza = "Disparo Certero" },
		{ nombre = "Disparo M\250ltiple", nivel = 40, precio = 800, mision = true },
		{ nombre = "Flecha Envenenada", nivel = 50, precio = 750 },
		{ nombre = "Ojo de Halc\243n", nivel = 60, precio = 1200, mision = true },
		{ nombre = "Andanada", nivel = 80, precio = 1200 },
		{ nombre = "Flecha del \218ltimo Faro", nivel = 100, precio = 3000, mision = true },
	},
}
