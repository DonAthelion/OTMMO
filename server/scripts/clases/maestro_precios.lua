-- Hechizos que enseña el maestro de clase (Corvo, en el templo de Vigilia: npcs/vigilia.lua) y su PRECIO EN ORO.
-- Este es el ÚNICO sitio donde se cambian precios y niveles: maestro.lua lo lee al hablar, no hay que tocar nada más.
-- Diseño: vault OT-MMO/clases/hechizos-por-nivel.md. Tanda 1 (23-oct): Guardián y Cazador. Tanda 2 (23-oct): Druida,
-- Brujo, Hechicero y la Prisa de las 5 clases (nv 20; clases/prisa.lua). Bardo (27-oct): sus canciones de clase. Gunslinger (27-oct).
--
-- Cómo se eligieron los precios (economía real del servidor el 23-oct):
--   * Botín medio por muerte (probabilidad del oro × media de 1..máximo, server/scripts/monstruos):
--       Bosque 1-10 ≈ 2-12 · Tierras Altas 10-20 ≈ 9 · Marismas de Cenagal 20-30 ≈ 10 (hasta 15 los más duros).
--   * Unas 3 muertes por minuto cazando solo => ≈ 27 oro/min a nivel 15-20 y ≈ 30 oro/min a nivel 25-30.
--     Las misiones dan 40-200 de oro cada una (misiones/datos_*.lua); un caballo cuesta 300 (monturas.lua) y una poción
--     de vida 50 (Maren).
--   * Del nivel 30 en adelante aún no hay contenido: se EXTRAPOLA ≈ 1 oro/min por nivel (nv 40 ≈ 40/min, nv 60 ≈ 60,
--     nv 80 ≈ 80, nv 100 ≈ 100). Revisar cuando existan las regiones 30+.
--   * Por debajo del 15 (tanda 2): nv 5 ≈ 7 oro/min, nv 8 ≈ 12, nv 12 ≈ 20, nv 18 ≈ 28 (Bosque 1-10 y primeras Tierras
--     Altas). Entre los niveles con cifra se interpola: nv 35 ≈ 35/min, nv 45 ≈ 45, nv 70 ≈ 70, nv 90 ≈ 90.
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
		{ nombre = "Antorcha", nivel = 5, precio = 100 },                             -- luz pequeña (clases/utilidad.lua)
		{ nombre = "Grito de Guerra", nivel = 15, precio = 400 },                     -- 15 min × 27/min
		{ nombre = "Embestida", nivel = 20, precio = 550, mision = true },            -- ✦ 20 min × 28/min
		{ nombre = "Interponerse", nivel = 25, precio = 450 },                        -- 15 min × 30/min
		{ nombre = "Gran Golpe Aturdidor", nivel = 30, precio = 600, reemplaza = "Golpe Aturdidor" }, -- 20 min × 30/min
		{ nombre = "Cadena", nivel = 40, precio = 800, mision = true },               -- ✦ 20 min × 40/min
		{ nombre = "Pisot\243n", nivel = 50, precio = 750 },                          -- 15 min × 50/min
		{ nombre = "Desaf\237o", nivel = 60, precio = 1200, mision = true },          -- ✦ 20 min × 60/min
		{ nombre = "Remolino de Cadenas", nivel = 80, precio = 1200 },                -- 15 min × 80/min
		{ nombre = "\218ltimo Basti\243n", nivel = 100, precio = 3000, mision = true }, -- ✦ 30 min × 100/min
		{ nombre = "Prisa", nivel = 20, precio = 420 },                               -- 15 min × 28/min (la suave)
	},
	cazador = {
		{ nombre = "Yesca", nivel = 5, precio = 100 },                                -- luz pequeña (clases/utilidad.lua)
		{ nombre = "Rastrear", nivel = 12, precio = 300 },                            -- 15 min × 20/min
		{ nombre = "Trampa de Lazo", nivel = 12, precio = 300 },                       -- 31-oct: 15 min × 20/min
		{ nombre = "Salto Atr\225s", nivel = 15, precio = 400 },
		{ nombre = "Marca del Cazador", nivel = 20, precio = 550, mision = true },
		{ nombre = "Disparo Conmocionante", nivel = 25, precio = 450 },
		{ nombre = "Gran Disparo Certero", nivel = 30, precio = 600, reemplaza = "Disparo Certero" },
		{ nombre = "Trampa de Veneno", nivel = 35, precio = 525 },                     -- 31-oct: 15 min × 35/min
		{ nombre = "Disparo M\250ltiple", nivel = 40, precio = 800, mision = true },
		{ nombre = "Flecha Envenenada", nivel = 50, precio = 750 },
		{ nombre = "Ojo de Halc\243n", nivel = 60, precio = 1200, mision = true },
		{ nombre = "Andanada", nivel = 80, precio = 1200 },
		{ nombre = "Flecha del \218ltimo Faro", nivel = 100, precio = 3000, mision = true },
		{ nombre = "Paso del Rastreador", nivel = 20, precio = 420 },                 -- su «prisa» (31-oct; antes la Prisa)
	},
	druida = {
		{ nombre = "Luz del Bosque", nivel = 5, precio = 100 },                       -- luz grande (clases/utilidad.lua)
		{ nombre = "Torbellino", nivel = 15, precio = 380 },                          -- 15 min × 25/min
		{ nombre = "Alimento Silvestre", nivel = 5, precio = 100 },                   -- 15 min × 7/min
		{ nombre = "Semilla de Vida", nivel = 15, precio = 400 },                     -- 15 min × 27/min
		{ nombre = "C\237rculo de Sanaci\243n", nivel = 20, precio = 550, mision = true }, -- ✦ 20 min × 28/min
		{ nombre = "Paso del Ciervo", nivel = 20, precio = 420 },                     -- 15 min × 28/min
		{ nombre = "Purificar", nivel = 25, precio = 450 },                           -- 15 min × 30/min
		{ nombre = "Gran Curaci\243n", nivel = 30, precio = 600, reemplaza = "Curaci\243n Directa" }, -- 20 min × 30/min
		{ nombre = "Enlace Vital", nivel = 40, precio = 800, mision = true },          -- ✦ 20 min × 40/min
		{ nombre = "Brote", nivel = 50, precio = 750 },                               -- 15 min × 50/min
		{ nombre = "Revivir", nivel = 60, precio = 1200, mision = true },             -- ✦ 20 min × 60/min
		{ nombre = "Arboleda", nivel = 70, precio = 1050 },                           -- 15 min × 70/min
		{ nombre = "Escudo de Savia", nivel = 80, precio = 1200 },                    -- 15 min × 80/min
		{ nombre = "Renacer", nivel = 90, precio = 1350 },                            -- 15 min × 90/min
		{ nombre = "Bendici\243n del Bosque", nivel = 100, precio = 3000, mision = true }, -- ✦ 30 min × 100/min
	},
	brujo = {
		{ nombre = "Fuego Fatuo", nivel = 5, precio = 100 },                          -- luz grande (clases/utilidad.lua)
		{ nombre = "Torbellino", nivel = 15, precio = 380 },
		{ nombre = "Maldici\243n de Debilidad", nivel = 15, precio = 400 },
		{ nombre = "Miedo", nivel = 20, precio = 550, mision = true },
		{ nombre = "Zancada del Pozo", nivel = 20, precio = 420 },
		{ nombre = "Ceniza Contagiosa", nivel = 25, precio = 450 },
		{ nombre = "Gran Saeta de Ceniza", nivel = 30, precio = 600, reemplaza = "Saeta de Ceniza" },
		{ nombre = "Pacto de Sangre", nivel = 40, precio = 800, mision = true },
		{ nombre = "Maldici\243n de Lentitud", nivel = 50, precio = 750 },
		{ nombre = "Puerta del Pozo", nivel = 60, precio = 1200, mision = true },
		{ nombre = "Alma Encadenada", nivel = 70, precio = 1050 },
		{ nombre = "Lluvia de Ceniza", nivel = 80, precio = 1200 },
		{ nombre = "Drenaje Total", nivel = 90, precio = 1350 },
		{ nombre = "Despertar del Pozo", nivel = 100, precio = 3000, mision = true },
	},
	-- Bardo (27-oct; clases/bardo.lua): sus hechizos son canciones (también se tocan con Ctrl + flechas)
	bardo = {
		{ nombre = "Nota de Luz", nivel = 5, precio = 100 },                          -- 15 min × 7/min
		{ nombre = "Torbellino", nivel = 15, precio = 380 },                          -- solo Disonancia o Himno (utilidad.lua)
		{ nombre = "Pulla", nivel = 8, precio = 180 },                                -- 15 min × 12/min
		{ nombre = "Coro de Guerra", nivel = 12, precio = 300 },                      -- 15 min × 20/min
		{ nombre = "Grito Agudo", nivel = 15, precio = 400 },                         -- 15 min × 27/min
		{ nombre = "Balada de Valor", nivel = 20, precio = 550, mision = true },      -- ✦ 20 min × 28/min
		{ nombre = "Paso de Danza", nivel = 20, precio = 420 },                       -- Prisa del Bardo
		{ nombre = "Estruendo", nivel = 25, precio = 450 },
		{ nombre = "Gran Acorde Hiriente", nivel = 30, precio = 600, reemplaza = "Acorde Hiriente" },
		{ nombre = "Contrapunto", nivel = 35, precio = 525 },
		{ nombre = "R\233quiem", nivel = 40, precio = 800, mision = true },
		{ nombre = "Canon", nivel = 50, precio = 750 },
		{ nombre = "Oda a los Ca\237dos", nivel = 60, precio = 1200, mision = true },
		{ nombre = "Fermata", nivel = 70, precio = 1050 },
		{ nombre = "Sinfon\237a de Batalla", nivel = 80, precio = 1200 },
		{ nombre = "Lamento", nivel = 90, precio = 1350 },
		{ nombre = "Gran Final", nivel = 100, precio = 3000, mision = true },
	},
	-- Gunslinger (27-oct; clases/gunslinger.lua): mismos precios por nivel que el Bardo
	gunslinger = {
		{ nombre = "Bengala", nivel = 5, precio = 100 },
		{ nombre = "Tiro al Pie", nivel = 8, precio = 180 },
		{ nombre = "Recarga Veloz", nivel = 12, precio = 300 },
		{ nombre = "Voltereta", nivel = 15, precio = 400 },
		{ nombre = "Cartucho Incendiario", nivel = 20, precio = 550, mision = true },
		{ nombre = "Carrera del Forajido", nivel = 20, precio = 420 },               -- Prisa del Gunslinger
		{ nombre = "Abanico", nivel = 25, precio = 450 },
		{ nombre = "Gran Disparo R\225pido", nivel = 30, precio = 600, reemplaza = "Disparo R\225pido" },
		{ nombre = "Fuego de Supresi\243n", nivel = 35, precio = 525 },
		{ nombre = "Bomba de Humo", nivel = 40, precio = 800, mision = true },
		{ nombre = "Bala de Ceniza", nivel = 50, precio = 750 },
		{ nombre = "Dinamita", nivel = 60, precio = 1200, mision = true },
		{ nombre = "Lluvia de Plomo", nivel = 70, precio = 1050 },
		{ nombre = "Ojo de la Fundici\243n", nivel = 80, precio = 1200 },
		{ nombre = "Vaciar el Cargador", nivel = 90, precio = 1350 },
		{ nombre = "\218ltimo Cartucho", nivel = 100, precio = 3000, mision = true },
	},
	hechicero = {
		{ nombre = "Luz Arcana", nivel = 5, precio = 100 },                           -- 15 min × 7/min
		{ nombre = "Torbellino", nivel = 15, precio = 380 },
		{ nombre = "Chispa", nivel = 8, precio = 180 },                               -- 15 min × 12/min
		{ nombre = "Muro de Fuego", nivel = 12, precio = 300 },                       -- 15 min × 20/min
		{ nombre = "Parpadeo", nivel = 15, precio = 400 },                            -- 15 min × 27/min
		{ nombre = "Ralentizar", nivel = 18, precio = 420 },                          -- 15 min × 28/min
		{ nombre = "Esfera Inestable", nivel = 20, precio = 550, mision = true },     -- ✦ 20 min × 28/min
		{ nombre = "Prisa Arcana", nivel = 20, precio = 420 },
		{ nombre = "Cadena de Rayos", nivel = 25, precio = 450 },
		{ nombre = "Gran Proyectil Arcano", nivel = 30, precio = 600, reemplaza = "Proyectil Arcano" },
		{ nombre = "Silencio", nivel = 35, precio = 525 },                            -- 15 min × 35/min
		{ nombre = "Meteoro", nivel = 40, precio = 800, mision = true },
		{ nombre = "Polimorfia", nivel = 45, precio = 675 },                          -- 15 min × 45/min
		{ nombre = "Barrera de Man\225", nivel = 50, precio = 750 },
		{ nombre = "Gran Nova de Hielo", nivel = 60, precio = 1200, mision = true, reemplaza = "Nova de Hielo" }, -- ✦ Gran
		{ nombre = "Espejo", nivel = 70, precio = 1050 },
		{ nombre = "Tormenta Elemental", nivel = 80, precio = 1200 },
		{ nombre = "Robo de Man\225", nivel = 90, precio = 1350 },
		{ nombre = "Cataclismo", nivel = 100, precio = 3000, mision = true },
	},
}
