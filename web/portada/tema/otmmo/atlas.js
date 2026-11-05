/*
 * Atlas de VALDREN (ruta atlas, plugin/otmmo/atlas.php). Sin dependencias.
 * - Zoom y arrastre con pointer events y transform (translate + scale, origen arriba a la izquierda): ratón (arrastrar,
 *   rueda), táctil (un dedo arrastra cuando hay zoom; dos dedos pellizcan) y teclado en el mapa (flechas, + y −, 0).
 * - Capas: cada botón apaga o enciende las marcas con su data-capa (se recuerda en este navegador).
 * - Región: al tocarla en el mapa o en la lista se abre su ficha en el panel y el mapa se acerca a ella; en pantallas
 *   estrechas sale además un aviso en el mapa con «Ver ficha». La dirección (#region-…) se puede compartir.
 * Con «reducir movimiento» no hay transiciones: el mapa salta. Sin este archivo, el mapa se ve entero y la lista lleva a
 * las fichas, todas a la vista.
 */
(function () {
	'use strict';
	var raiz = document.querySelector('[data-atlas]');
	if (!raiz) return;
	var vista = raiz.querySelector('.atlas-vista');
	var lienzo = raiz.querySelector('.atlas-lienzo');
	var panel = raiz.querySelector('.atlas-panel');
	var aviso = raiz.querySelector('[data-aviso]');
	var quieto = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
	var estrecho = window.matchMedia('(max-width: 959px)');
	var prop = (function () {
		var p = getComputedStyle(lienzo).getPropertyValue('--proporcion').split('/');
		return (parseFloat(p[0]) || 1) / (parseFloat(p[1]) || 1);
	})();
	var K_MAX = 4, PASO = 1.5;
	var k = 1, tx = 0, ty = 0, bw = 0, bh = 0, vw = 0, vh = 0;
	raiz.classList.add('con-vida');

	// --- Encaje y transformación -----------------------------------------------------------------------------------
	function medir() {
		vw = vista.clientWidth; vh = vista.clientHeight;
		if (vw / vh > prop) { bh = vh; bw = vh * prop; } else { bw = vw; bh = vw / prop; }
		lienzo.style.width = bw + 'px';
		lienzo.style.height = bh + 'px';
	}
	function limitar() {
		var w = bw * k, h = bh * k;
		tx = w <= vw ? (vw - w) / 2 : Math.min(0, Math.max(vw - w, tx));
		ty = h <= vh ? (vh - h) / 2 : Math.min(0, Math.max(vh - h, ty));
	}
	function aplicar(animar) {
		limitar();
		lienzo.classList.toggle('anima', !!animar && !quieto);
		lienzo.style.transform = 'translate(' + tx.toFixed(1) + 'px,' + ty.toFixed(1) + 'px) scale(' + k.toFixed(4) + ')';
		lienzo.style.setProperty('--k', k.toFixed(4));
		lienzo.classList.toggle('es-cerca', k >= 1.9);
		vista.style.touchAction = k > 1.02 ? 'none' : 'pan-y';
		vista.classList.toggle('con-zoom', k > 1.02);
	}
	function zoomEn(nk, cx, cy, animar) {
		nk = Math.min(K_MAX, Math.max(1, nk));
		tx = cx - (cx - tx) * (nk / k);
		ty = cy - (cy - ty) * (nk / k);
		k = nk;
		aplicar(animar);
	}
	function centrarEn(px, py, nk, animar) { // px, py en % del dibujo
		k = Math.min(K_MAX, Math.max(1, nk));
		tx = vw / 2 - (px / 100) * bw * k;
		ty = vh / 2 - (py / 100) * bh * k;
		aplicar(animar);
	}
	medir(); aplicar(false);
	window.addEventListener('resize', function () {
		var cx = (vw / 2 - tx) / (bw * k), cy = (vh / 2 - ty) / (bh * k);
		medir(); centrarEn(cx * 100, cy * 100, k, false);
	});

	// --- Punteros: arrastrar, pellizcar, tocar -------------------------------------------------------------------------
	var punteros = new Map(), inicio = null, movido = false, pellizco = null;
	function local(e) { var r = vista.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; }
	vista.addEventListener('pointerdown', function (e) {
		if (e.button !== 0 || e.target.closest('a, button')) return;
		punteros.set(e.pointerId, local(e));
		if (punteros.size === 1) { inicio = { p: local(e), tx: tx, ty: ty }; movido = false; }
		if (punteros.size === 2) {
			var ps = Array.from(punteros.values());
			pellizco = { d: Math.hypot(ps[0].x - ps[1].x, ps[0].y - ps[1].y) || 1, k: k };
			movido = true;
		}
		try { vista.setPointerCapture(e.pointerId); } catch (_) {}
	});
	vista.addEventListener('pointermove', function (e) {
		if (!punteros.has(e.pointerId)) { if (e.pointerType === 'mouse') sobre(e); return; }
		var p = local(e);
		punteros.set(e.pointerId, p);
		if (punteros.size >= 2 && pellizco) {
			var ps = Array.from(punteros.values());
			var d = Math.hypot(ps[0].x - ps[1].x, ps[0].y - ps[1].y);
			zoomEn(pellizco.k * d / pellizco.d, (ps[0].x + ps[1].x) / 2, (ps[0].y + ps[1].y) / 2, false);
			return;
		}
		if (!inicio) return;
		var dx = p.x - inicio.p.x, dy = p.y - inicio.p.y;
		if (!movido && Math.hypot(dx, dy) > 5) { movido = true; vista.classList.add('arrastrando'); }
		if (movido) { tx = inicio.tx + dx; ty = inicio.ty + dy; aplicar(false); }
	});
	function soltar(e) {
		if (!punteros.has(e.pointerId)) return;
		punteros.delete(e.pointerId);
		if (punteros.size < 2) pellizco = null;
		if (punteros.size === 1) { var q = Array.from(punteros.values())[0]; inicio = { p: q, tx: tx, ty: ty }; return; }
		if (punteros.size === 0) {
			vista.classList.remove('arrastrando');
			if (!movido && e.type === 'pointerup') tocar(e);
			inicio = null;
		}
	}
	vista.addEventListener('pointerup', soltar);
	vista.addEventListener('pointercancel', soltar);
	// La rueda acerca solo con el mapa entero a la vista (o con Ctrl): si no, la página sigue bajando con normalidad.
	var cabAlto = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--cab-alto')) || 64;
	vista.addEventListener('wheel', function (e) {
		var r = vista.getBoundingClientRect();
		if (!e.ctrlKey && (r.top < cabAlto - 4 || r.bottom > window.innerHeight + 4)) return;
		e.preventDefault();
		var p = local(e);
		zoomEn(k * Math.pow(1.0018, -e.deltaY * (e.deltaMode === 1 ? 32 : 1)), p.x, p.y, false);
	}, { passive: false });
	vista.addEventListener('dblclick', function (e) { var p = local(e); zoomEn(k * PASO, p.x, p.y, true); });
	vista.addEventListener('keydown', function (e) {
		var m = 64, hecho = true;
		if (e.key === 'ArrowLeft') { tx += m; aplicar(true); }
		else if (e.key === 'ArrowRight') { tx -= m; aplicar(true); }
		else if (e.key === 'ArrowUp') { ty += m; aplicar(true); }
		else if (e.key === 'ArrowDown') { ty -= m; aplicar(true); }
		else if (e.key === '+' || e.key === '=') zoomEn(k * PASO, vw / 2, vh / 2, true);
		else if (e.key === '-' || e.key === '_') zoomEn(k / PASO, vw / 2, vh / 2, true);
		else if (e.key === '0') { k = 1; aplicar(true); }
		else if (e.key === 'Escape' && elegida) soltarEleccion();
		else hecho = false;
		if (hecho) e.preventDefault();
	});
	raiz.querySelectorAll('[data-zoom]').forEach(function (b) {
		b.addEventListener('click', function () {
			var z = +b.getAttribute('data-zoom');
			if (z === 0) { k = 1; aplicar(true); } else zoomEn(z > 0 ? k * PASO : k / PASO, vw / 2, vh / 2, true);
		});
	});

	// --- Regiones -----------------------------------------------------------------------------------------------------
	var regionSobre = null, elegida = null;
	function regionEn(e) {
		var el = document.elementFromPoint(e.clientX, e.clientY);
		var g = el && el.closest('[data-region]');
		return g && lienzo.contains(g) ? g.getAttribute('data-region') : null;
	}
	function marcarSobre(id) {
		if (id === regionSobre) return;
		raiz.querySelectorAll('.es-sobre').forEach(function (el) { el.classList.remove('es-sobre'); });
		regionSobre = id;
		if (id) raiz.querySelectorAll('.zona[data-region="' + id + '"], .rotulo[data-region="' + id + '"], .atlas-lista a[data-region="' + id + '"]').forEach(function (el) { el.classList.add('es-sobre'); });
		vista.classList.toggle('sobre-region', !!id);
	}
	function sobre(e) { marcarSobre(regionEn(e)); }
	vista.addEventListener('pointerleave', function () { marcarSobre(null); });
	function tocar(e) { var id = regionEn(e); if (id) elegir(id, { desdeMapa: true }); }

	function elegir(id, op) {
		op = op || {};
		var ficha = panel.querySelector('[data-ficha="' + id + '"]');
		if (!ficha) return;
		elegida = id;
		raiz.classList.add('con-eleccion');
		panel.classList.add('con-ficha');
		raiz.querySelectorAll('.es-elegida').forEach(function (el) { el.classList.remove('es-elegida'); });
		raiz.querySelectorAll('[data-region="' + id + '"]').forEach(function (el) { if (lienzo.contains(el)) el.classList.add('es-elegida'); });
		panel.querySelectorAll('[data-ficha]').forEach(function (f) { f.classList.toggle('es-activa', f === ficha); });
		try { history.replaceState(null, '', '#region-' + id); } catch (_) {}
		var et = raiz.querySelector('.rotulo[data-region="' + id + '"]');
		if (et && !op.sinZoom) {
			var x = parseFloat(et.style.getPropertyValue('--x')), y = parseFloat(et.style.getPropertyValue('--y'));
			centrarEn(x, y, Math.max(k, 2.2), true);
		}
		if (aviso) {
			var t = aviso.querySelector('[data-aviso-texto]'), niv = document.createElement('span');
			niv.className = 'cifra'; niv.textContent = et ? et.querySelector('.rotulo-nivel').textContent : '';
			t.textContent = ficha.querySelector('h2').textContent + ' '; t.appendChild(niv);
			var cl = panel.querySelector('.atlas-lista a[data-region="' + id + '"] .atlas-clima'); // clima ahora (otmmo_clima)
			if (cl) { var c = document.createElement('span'); c.className = 'tenue'; c.textContent = ' · ' + cl.textContent; t.appendChild(c); }
			aviso.hidden = !estrecho.matches;
		}
		if (op.enfocar) ficha.focus({ preventScroll: estrecho.matches ? false : true });
	}
	function soltarEleccion() {
		var antes = elegida;
		elegida = null;
		raiz.classList.remove('con-eleccion');
		panel.classList.remove('con-ficha');
		raiz.querySelectorAll('.es-elegida').forEach(function (el) { el.classList.remove('es-elegida'); });
		panel.querySelectorAll('[data-ficha]').forEach(function (f) { f.classList.remove('es-activa'); });
		if (aviso) aviso.hidden = true;
		try { history.replaceState(null, '', location.pathname + location.search); } catch (_) {}
		var l = antes && panel.querySelector('.atlas-lista a[data-region="' + antes + '"]');
		if (l) l.focus({ preventScroll: true });
	}
	panel.addEventListener('click', function (e) {
		var a = e.target.closest('a[data-region]');
		if (a) { e.preventDefault(); elegir(a.getAttribute('data-region'), { enfocar: true }); return; }
		if (e.target.closest('[data-volver]')) { e.preventDefault(); soltarEleccion(); }
	});
	panel.addEventListener('mouseover', function (e) {
		var a = e.target.closest('.atlas-lista a[data-region]');
		marcarSobre(a ? a.getAttribute('data-region') : null);
	});
	panel.addEventListener('keydown', function (e) { if (e.key === 'Escape' && elegida) soltarEleccion(); });
	if (aviso) aviso.querySelector('a').addEventListener('click', function (e) {
		e.preventDefault();
		var f = panel.querySelector('.ficha-region.es-activa');
		if (f) { f.scrollIntoView({ behavior: quieto ? 'auto' : 'smooth', block: 'start' }); f.focus({ preventScroll: true }); }
	});
	estrecho.addEventListener && estrecho.addEventListener('change', function () { if (aviso) aviso.hidden = !elegida || !estrecho.matches; });

	// --- Capas --------------------------------------------------------------------------------------------------------
	var guardadas = {};
	try { guardadas = JSON.parse(localStorage.getItem('otmmo-atlas-capas') || '{}') || {}; } catch (_) {}
	raiz.querySelectorAll('.capa').forEach(function (b) {
		var c = b.getAttribute('data-capa');
		function poner(on) {
			b.setAttribute('aria-pressed', on ? 'true' : 'false');
			raiz.classList.toggle('sin-' + c, !on);
		}
		poner(c in guardadas ? guardadas[c] !== false : !b.hasAttribute('data-apagada'));
		b.addEventListener('click', function () {
			var on = b.getAttribute('aria-pressed') !== 'true';
			poner(on);
			guardadas[c] = on;
			try { localStorage.setItem('otmmo-atlas-capas', JSON.stringify(guardadas)); } catch (_) {}
		});
	});

	// Dirección compartida: #region-…
	var m = /^#region-([a-z0-9-]+)$/.exec(location.hash);
	if (m) elegir(m[1], {});
})();
