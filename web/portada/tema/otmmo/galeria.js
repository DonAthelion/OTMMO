// Galería (plugin/otmmo/galeria.php): vota sin recargar. Sin JavaScript el formulario funciona igual (POST y vuelta a la
// ficha). La regla la pone el servidor (galeria-votar.php): aquí solo se pinta lo que responde.
document.addEventListener('submit', async (e) => {
	const f = e.target.closest('form[data-votar]');
	if (!f) return;
	e.preventDefault();
	const boton = f.querySelector('button');
	const msg = f.querySelector('.ga-voto-msg');
	boton.disabled = true;
	try {
		const r = await fetch(f.action, { method: 'POST', body: new FormData(f), headers: { Accept: 'application/json' }, credentials: 'same-origin' });
		const j = await r.json();
		if (j.ok) {
			f.querySelector('[data-votos]').textContent = j.votos_texto;
			f.querySelector('input[name=quitar]').value = j.votada ? '1' : '0';
			boton.textContent = j.votada ? 'Votada' : 'Votar';
			boton.classList.toggle('boton-sec', j.votada);
			boton.classList.toggle('boton-pri', !j.votada);
			boton.classList.toggle('es-votada', j.votada);
			boton.setAttribute('aria-pressed', j.votada ? 'true' : 'false');
		}
		if (msg) msg.textContent = j.ok ? '' : j.mensaje;
	} catch (_) {
		if (msg) msg.textContent = 'No se pudo votar. Recarga la página.';
	} finally {
		boton.disabled = false;
	}
});
