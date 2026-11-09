-- Fisica del minijuego de pesca "Tira y afloja" (vault OT-MMO/diseno/pesca.md par. 2.2). Pura y de paso fijo (10 ms), sin
-- funciones trascendentes (solo + - * / y comparaciones), para que el servidor (Canary) y el cliente (OTClient nativo
-- o web) den EXACTAMENTE el mismo resultado con la misma semilla y los mismos tiempos de entrada: el dibujo puede ir a
-- tirones (WASM), el resultado no. El mismo archivo vive en server/scripts/pesca/fisica.lua y en
-- client/otclient/modules/game_pesca/fisica.lua: si se cambia uno, se copia tal cual al otro (solo ASCII).
--
-- Pista vertical de 0 (fondo) a 1000 (arriba). Sedal: franja [b, b + alto] que sube mientras se mantiene y cae al
-- soltar, con inercia y rebote suave en el fondo. Pez: un punto que persigue una meta; la semilla decide cuando cambia
-- de meta y a donde (comportamiento y dificultad). Medidor: empieza en 0,30, sube con el pez dentro y baja fuera;
-- 1 = lo sacas, 0 = se escapa. Captura perfecta: el pez no sale del sedal ni un paso. Cofre: aparece en cofreT ms a la
-- altura cofreY y su anillo solo avanza con el cofre dentro del sedal.
-- Entradas: lista ordenada { { ms, mantiene }, ... } en el reloj del cliente (ms desde que llego "S"). El paso que
-- empieza en t usa todas las entradas con ms <= t.

PescaFisica = PescaFisica or {}
local F = PescaFisica

F.PASO = 10
F.LEAD = 600 -- ms quietos al empezar (para situarse)
F.MAX_MS = 30000 -- se cansa el sedal: se escapa
F.INICIO = 0.30
F.SUBE = 0.0018 -- aceleracion del sedal al mantener (unidades / ms2)
F.CAE = 0.0016 -- al soltar
F.CAE_ASISTIDO = 0.0011
F.VMAX = 1.2
F.REBOTE = 0.5
F.LLENA = 0.00017 -- medidor por ms con el pez dentro
F.VACIA = 0.00011 -- fuera, mas F.VACIA_DIF por punto de dificultad
F.VACIA_DIF = 0.0000008
F.VACIA_ASISTIDO = 0.75
F.COFRE_SUBE = 0.00045
F.COFRE_BAJA = 0.0002

-- Comportamientos (pesca.md par. 2.2): probabilidad de cambiar de meta por paso, velocidad maxima (unidades / ms), suavidad
-- de la aceleracion, probabilidad de tiron (salto al otro extremo) y sesgo (-1 hacia el fondo, 1 hacia arriba).
F.COMP = {
	tranquilo = { cambio = 0.006, vel = 0.18, suave = 0.035, tiron = 0, sesgo = 0 },
	mixto = { cambio = 0.009, vel = 0.22, suave = 0.05, tiron = 0.003, sesgo = 0 },
	fondo = { cambio = 0.010, vel = 0.24, suave = 0.05, tiron = 0.002, sesgo = -1 },
	boyante = { cambio = 0.010, vel = 0.24, suave = 0.05, tiron = 0.002, sesgo = 1 },
	huidizo = { cambio = 0.016, vel = 0.30, suave = 0.09, tiron = 0.006, sesgo = 0 },
}

-- Park-Miller (como Crafteo): determinista y sin desbordar el double.
local function azar(s)
	s = (s * 16807) % 2147483647
	return s, s / 2147483647
end
F.azar = azar

-- p = { semilla, comp, dif (0-100), alto (sedal, 0-1000), asistido, cofreT (ms, 0 = sin cofre), cofreY (0-1000) }
function F.nuevo(p)
	local e = { t = 0, s = p.semilla, pez = p.alto / 2, pv = 0, meta = p.alto / 2, b = 0, bv = 0, m = F.INICIO,
		perfecta = true, dentro = true, hold = false, i = 1, fin = nil, tfin = nil }
	if p.cofreT and p.cofreT > 0 then
		e.cofre = { t = p.cofreT, y = p.cofreY, p = 0, hecho = false, visto = false }
	end
	return e
end

local function paso(e, p, c)
	local t, h, d = e.t, p.alto, p.dif
	local s, a, b = e.s, 0, 0
	s, a = azar(s)
	s, b = azar(s)
	e.s = s
	if t >= F.LEAD then
		-- pez
		if a < c.tiron then
			if e.pez > 500 then e.meta = b * 200 else e.meta = 800 + b * 200 end
		elseif a < c.tiron + c.cambio * (1 + d / 40) then
			-- nunca la meta en el fondo: ahi descansa el sedal y el pez se pescaria sin tocar nada
			if c.sesgo < 0 then
				e.meta = 300 + 650 * b * b
			elseif c.sesgo > 0 then
				e.meta = 1000 - 650 * b * b
			else
				e.meta = 300 + 680 * b
			end
		end
		local vmax = c.vel * (1 + d / 80)
		local quiere = (e.meta - e.pez) * 0.004
		if quiere > vmax then quiere = vmax elseif quiere < -vmax then quiere = -vmax end
		e.pv = e.pv + (quiere - e.pv) * c.suave
		e.pez = e.pez + e.pv * F.PASO
		if e.pez < 0 then
			e.pez, e.pv = 0, 0
		elseif e.pez > 1000 then
			e.pez, e.pv = 1000, 0
		end
		-- sedal
		if e.hold then
			e.bv = e.bv + F.SUBE * F.PASO
		elseif p.asistido then
			e.bv = e.bv - F.CAE_ASISTIDO * F.PASO
		else
			e.bv = e.bv - F.CAE * F.PASO
		end
		if e.bv > F.VMAX then e.bv = F.VMAX elseif e.bv < -F.VMAX then e.bv = -F.VMAX end
		e.b = e.b + e.bv * F.PASO
		if e.b < 0 then
			e.b = 0
			if e.bv < -0.05 then e.bv = -e.bv * F.REBOTE else e.bv = 0 end
		elseif e.b > 1000 - h then
			e.b, e.bv = 1000 - h, 0
		end
		-- medidor
		e.dentro = e.pez >= e.b and e.pez <= e.b + h
		if e.dentro then
			e.m = e.m + F.LLENA * F.PASO
		else
			local baja = (F.VACIA + F.VACIA_DIF * d) * F.PASO
			if p.asistido then baja = baja * F.VACIA_ASISTIDO end
			e.m = e.m - baja
			e.perfecta = false
		end
		-- cofre
		local k = e.cofre
		if k and not k.hecho and t >= k.t then
			k.visto = true
			if k.y >= e.b and k.y <= e.b + h then
				k.p = k.p + F.COFRE_SUBE * F.PASO
				if k.p >= 1 then k.p, k.hecho = 1, true end
			else
				k.p = k.p - F.COFRE_BAJA * F.PASO
				if k.p < 0 then k.p = 0 end
			end
		end
	end
	e.t = t + F.PASO
	if e.m >= 1 then
		e.m, e.fin, e.tfin = 1, "atrapado", e.t
	elseif e.m <= 0 then
		e.m, e.fin, e.tfin = 0, "escapado", e.t
	elseif e.t >= F.MAX_MS then
		e.fin, e.tfin = "escapado", e.t
	end
end

-- Avanza hasta "hasta" ms (o hasta el final). eventos = { { ms, mantiene }, ... } ordenados.
function F.avanzar(e, p, eventos, hasta)
	local c = F.COMP[p.comp] or F.COMP.mixto
	while not e.fin and e.t + F.PASO <= hasta do
		while eventos[e.i] and eventos[e.i][1] <= e.t do
			e.hold = eventos[e.i][2]
			e.i = e.i + 1
		end
		paso(e, p, c)
	end
	return e
end

-- Partida entera (servidor): el resultado con esas entradas.
function F.simular(p, eventos)
	return F.avanzar(F.nuevo(p), p, eventos, F.MAX_MS + F.PASO)
end
