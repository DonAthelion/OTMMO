/*
 * Movimiento de la web de VALDREN (26-oct-2026). Sin dependencias.
 * - Cabecera: se vuelve sólida al bajar (.es-desplazada).
 * - Portada: paralaje del faro (--py en el lienzo) y la cabecera del héroe se desvanece al bajar (--sal).
 * - Apariciones al hacer scroll: añade .revela a los bloques de contenido y .es-visible al entrar en pantalla, con un
 *   pequeño escalonado entre hermanos (--i).
 * Con «reducir movimiento» solo queda el cambio de la cabecera. Si este archivo no llega, el aviso de index.php
 * (.sin-vida) deja todo visible.
 */
(function () {
	'use strict';
	clearTimeout(window.__otmmoVida);
	var raiz = document.documentElement;
	var quieto = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

	var cab = document.querySelector('.cab');
	var heroe = document.querySelector('.heroe');
	var lienzo = heroe && heroe.querySelector('[data-paralaje]');
	var factor = lienzo ? parseFloat(lienzo.getAttribute('data-paralaje')) || 0 : 0;
	var pendiente = false;

	function marco() {
		pendiente = false;
		var y = window.scrollY || 0;
		if (cab) cab.classList.toggle('es-desplazada', y > 24);
		if (heroe && !quieto) {
			var alto = heroe.offsetHeight || 1;
			if (y <= alto * 1.2) {
				if (lienzo) lienzo.style.setProperty('--py', (y * factor).toFixed(1) + 'px');
				heroe.style.setProperty('--sal', Math.min(1, y / alto).toFixed(3));
			}
		}
	}
	window.addEventListener('scroll', function () {
		if (!pendiente) { pendiente = true; window.requestAnimationFrame(marco); }
	}, { passive: true });
	marco();

	if (quieto || !('IntersectionObserver' in window)) {
		raiz.classList.add('sin-vida');
		return;
	}

	// Lo que aparece al hacer scroll en las páginas interiores (la portada ya lo trae marcado en el HTML).
	var selector = [
		'.es-interior .contenido > *', '.lateral .caja',
		'.indice-wiki li', '.clase-fila', '.region', '.dungeon', '.rama', '.lore-parte', '.lore-lista > div', '.ruta-lore li',
		'.lista-novedades .novedad', '.camino li', '.jugar-opcion', '.pasos li', '.tabla tbody tr', '.fila-logro',
		'.fila-muerte', '.cambios-dia', '.rumbos li', '.top-portada li'
	].join(',');
	var vistos = [];
	document.querySelectorAll(selector).forEach(function (el) {
		if (el.closest('.heroe')) return;
		el.classList.add('revela');
	});
	document.querySelectorAll('.revela').forEach(function (el) {
		// Escalonado entre hermanos que también aparecen; tope para que una tabla larga no tarde.
		var i = 0, h = el.previousElementSibling;
		while (h && i < 8) { if (h.classList.contains('revela')) i++; h = h.previousElementSibling; }
		el.style.setProperty('--i', String(i));
		vistos.push(el);
	});

	var obs = new IntersectionObserver(function (entradas) {
		entradas.forEach(function (e) {
			if (e.isIntersecting) { e.target.classList.add('es-visible'); obs.unobserve(e.target); }
		});
	}, { rootMargin: '0px 0px -6% 0px', threshold: 0 });
	vistos.forEach(function (el) { obs.observe(el); });
})();

// Menús desplegables de la cabecera (Jugar y Menú): se cierran al pulsar fuera, al elegir o con Esc.
(function () {
	'use strict';
	var menus = document.querySelectorAll('.jugar-menu, .menu-movil');
	if (!menus.length) return;
	function cerrar(salvo) { menus.forEach(function (m) { if (m !== salvo && m.open) m.open = false; }); }
	document.addEventListener('click', function (e) {
		var dentro = e.target.closest && e.target.closest('.jugar-menu, .menu-movil');
		cerrar(dentro);
		if (dentro && e.target.closest('a')) dentro.open = false;
	});
	document.addEventListener('keydown', function (e) {
		if (e.key !== 'Escape') return;
		menus.forEach(function (m) { if (m.open) { m.open = false; var s = m.querySelector('summary'); if (s) s.focus(); } });
	});
})();
