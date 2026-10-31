<?php
/**
 * Casas (rutas casas y casas/{id}): lista por ciudad con filtros y ficha con foto, planta y subasta en vivo (la página
 * sondea casas/estado cada 5 s). Las reglas y el banco son del juego (server/scripts/casas/casas.lua); ver casas-lib.php.
 * Fotos: tema/otmmo/casas/<id>-fachada.webp y <id>-planta-<z>.webp (tools/map-editor/scripts/fotos_casas.mts).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/casas-lib.php';

$casaId = isset($id) ? (int)$id : 0;
$title = 'Casas';

if (!otmmo_casas_hay()) {
	otmmo_cabecera('Casas', 'Casas de alquiler en Vigilia y en los pueblos, por subasta con el oro del banco. Abren con una próxima actualización.');
	echo '<p class="vacio">Todavía no hay casas en alquiler.</p>';
	return;
}

$enMarcha = otmmo_casas_en_marcha();
$todas = otmmo_casas_lista();
$ESTADOS = ['libre' => 'Libre', 'subasta' => 'En subasta', 'ocupada' => 'Ocupada'];
$oro = fn(int $n) => '<span class="cifra">' . otmmo_num($n) . '</span> de oro';

// ── Lista ───────────────────────────────────────────────────────────────────────────────────────────────────────────
if ($casaId === 0) {
	$ciudades = array_values(array_unique(array_column($todas, 'ciudad')));
	$fCiudad = in_array($_GET['ciudad'] ?? '', $ciudades, true) ? $_GET['ciudad'] : '';
	$fEstado = isset($ESTADOS[$_GET['estado'] ?? '']) ? $_GET['estado'] : '';
	$fAcceso = in_array($_GET['acceso'] ?? '', ['todos', 'portador'], true) ? $_GET['acceso'] : '';
	$visibles = array_filter($todas, fn($c) => ($fCiudad === '' || $c['ciudad'] === $fCiudad)
		&& ($fEstado === '' || otmmo_casas_estado($c) === $fEstado)
		&& ($fAcceso === '' || ($fAcceso === 'portador') === (bool)(int)$c['solo_portador']));
	$porCiudad = [];
	foreach ($visibles as $c) $porCiudad[$c['ciudad']][] = $c;
	$libres = count(array_filter($todas, fn($c) => otmmo_casas_estado($c) !== 'ocupada'));
	otmmo_cabecera('Casas', count($todas) . ' casas en alquiler, ' . $libres . ' sin dueño. Alquiler semanal con el oro del banco y una casa por cuenta; las más grandes y mejor situadas, para Portadores de Luz.');
	?>
<form class="ca-filtros" method="get" action="<?= oe(getLink('casas')) ?>">
	<div class="campo"><label for="f-ciudad">Ciudad</label>
		<select id="f-ciudad" name="ciudad"><option value="">Todas</option>
		<?php foreach ($ciudades as $ci): ?><option<?= $ci === $fCiudad ? ' selected' : '' ?>><?= oe($ci) ?></option><?php endforeach; ?>
		</select></div>
	<div class="campo"><label for="f-estado">Estado</label>
		<select id="f-estado" name="estado"><option value="">Todos</option>
		<?php foreach ($ESTADOS as $k => $t): ?><option value="<?= $k ?>"<?= $k === $fEstado ? ' selected' : '' ?>><?= $t ?></option><?php endforeach; ?>
		</select></div>
	<div class="campo"><label for="f-acceso">Quién puede pujar</label>
		<select id="f-acceso" name="acceso"><option value="">Todas las casas</option>
			<option value="todos"<?= $fAcceso === 'todos' ? ' selected' : '' ?>>Cualquier jugador</option>
			<option value="portador"<?= $fAcceso === 'portador' ? ' selected' : '' ?>>Solo Portadores de Luz</option>
		</select></div>
	<button type="submit" class="boton boton-sec ca-filtrar">Filtrar</button>
</form>
<?php if (!$enMarcha): ?><p class="aviso" role="status">El servidor del juego no está en línea: lo que ves es el último estado conocido y las pujas esperan a que vuelva.</p><?php endif; ?>
<?php if (!$porCiudad): ?>
<p class="vacio">Ninguna casa cumple esos filtros. <a href="<?= oe(getLink('casas')) ?>">Ver todas</a>.</p>
<?php endif; ?>
<?php foreach ($porCiudad as $ciudad => $lista): ?>
<section class="ca-ciudad" aria-labelledby="ci-<?= oe(otmmo_slug($ciudad)) ?>">
	<h2 id="ci-<?= oe(otmmo_slug($ciudad)) ?>"><?= oe($ciudad) ?> <span class="tenue cifra"><?= count($lista) ?></span></h2>
	<ul class="ca-lista">
	<?php foreach ($lista as $c): $e = otmmo_casas_estado($c); $f = otmmo_casas_fotos((int)$c['id']); ?>
		<li class="ca-fila es-<?= $e ?>" data-casa="<?= (int)$c['id'] ?>">
			<a class="ca-foto" href="<?= oe(getLink('casas/' . (int)$c['id'])) ?>" tabindex="-1" aria-hidden="true">
				<?php if ($f['fachada']): ?><img src="<?= oe($f['fachada']) ?>" alt="" loading="lazy" width="120" height="96"><?php endif; ?>
			</a>
			<div class="ca-nombre">
				<a class="fuerte" href="<?= oe(getLink('casas/' . (int)$c['id'])) ?>"><?= oe(otmmo_casas_corto($c)) ?></a>
				<span class="sub"><?= oe($c['barrio']) ?> · <span class="cifra"><?= (int)$c['tamano'] ?></span> casillas<?php if ((int)$c['solo_portador']): ?> · <span class="ca-portador">Portador de Luz</span><?php endif; ?></span>
			</div>
			<div class="ca-alquiler"><?= $oro((int)$c['alquiler']) ?><span class="sub">a la semana</span></div>
			<div class="ca-estado" data-estado>
				<?php if ($e === 'ocupada'): ?>
					<span class="ca-marca">Ocupada</span><span class="sub">por <?= oe($c['dueno_nombre'] ?? '') ?></span>
				<?php elseif ($e === 'subasta'): ?>
					<span class="ca-marca">En subasta</span><span class="sub"><?= $oro((int)$c['puja']) ?> · quedan <span data-fin="<?= (int)$c['fin'] ?>"><?= otmmo_casas_quedan((int)$c['fin']) ?></span></span>
				<?php else: ?>
					<span class="ca-marca">Libre</span><span class="sub">desde <?= $oro(otmmo_casas_minimo($c)) ?></span>
				<?php endif; ?>
			</div>
		</li>
	<?php endforeach; ?>
	</ul>
</section>
<?php endforeach; ?>
<p class="nota">La primera puja abre una subasta de 3 días; cada puja nueva sube al menos un 5 %. El oro de la puja que va ganando sale de tu banco y vuelve entero si alguien te supera. Hace falta un personaje de nivel <?= OTMMO_CASAS_NIVEL ?> o más.</p>
<?php
	otmmo_casas_estilos();
	otmmo_casas_script(null);
	return;
}

// ── Ficha ───────────────────────────────────────────────────────────────────────────────────────────────────────────
$c = null;
foreach ($todas as $x) if ((int)$x['id'] === $casaId) $c = $x;
if (!$c) {
	otmmo_no_encontrado('Esa casa no existe o no se alquila.');
	return;
}
$title = $c['nombre'];
$e = otmmo_casas_estado($c);
$f = otmmo_casas_fotos($casaId);
$zBase = $f['plantas'] ? max(array_keys($f['plantas'])) : 7;
$entrada = array_map('intval', explode(',', (string)$c['entrada'] . ',,'));
$aviso = null;
if ($logged && ($s = getSession('casas_aviso'))) {
	$aviso = json_decode($s, true);
	unsetSession('casas_aviso');
}
otmmo_cabecera($c['nombre'], $c['barrio'] . ', ' . $c['ciudad'] . '.', null,
	'<a href="' . oe(getLink('casas')) . '">Casas</a> › <a href="' . oe(getLink('casas') . '?ciudad=' . rawurlencode($c['ciudad'])) . '">' . oe($c['ciudad']) . '</a>');
?>
<div class="ca-ficha" data-casa="<?= $casaId ?>">
	<figure class="ca-visor">
		<div class="ca-vistas" role="tablist" aria-label="Vistas de la casa">
			<?php $i = 0; if ($f['fachada']): ?><button type="button" role="tab" aria-selected="true" data-vista="v-fachada">Fachada</button><?php $i++; endif; ?>
			<?php foreach ($f['plantas'] as $z => $u): ?><button type="button" role="tab" aria-selected="<?= $i++ === 0 ? 'true' : 'false' ?>" data-vista="v-<?= $z ?>"><?= otmmo_casas_piso($z, $zBase) ?></button><?php endforeach; ?>
		</div>
		<div class="ca-lienzo">
			<?php $i = 0; if ($f['fachada']): ?><img id="v-fachada" src="<?= oe($f['fachada']) ?>" alt="La casa por fuera, con su tejado y la calle" data-v><?php $i++; endif; ?>
			<?php foreach ($f['plantas'] as $z => $u): ?><img id="v-<?= $z ?>" src="<?= oe($u) ?>" alt="<?= oe(otmmo_casas_piso($z, $zBase)) ?> por dentro: la casa marcada con un borde dorado" data-v<?= $i++ > 0 ? ' hidden' : '' ?> loading="lazy"><?php endforeach; ?>
		</div>
		<figcaption class="sub">Vista del mapa del juego. Las casas se entregan vacías: los muebles los pones tú.</figcaption>
	</figure>

	<div class="ca-panel">
		<dl class="ca-datos">
			<div><dt>Alquiler</dt><dd><?= $oro((int)$c['alquiler']) ?> a la semana</dd></div>
			<div><dt>Tamaño</dt><dd><span class="cifra"><?= (int)$c['tamano'] ?></span> casillas<?= count($f['plantas']) > 1 ? ', ' . count($f['plantas']) . ' pisos' : '' ?></dd></div>
			<div><dt>Dirección</dt><dd><?= oe($c['barrio']) ?>, <?= oe($c['ciudad']) ?><?php if ($entrada[0]): ?><span class="sub">Puerta en <span class="cifra"><?= $entrada[0] ?>, <?= $entrada[1] ?>, <?= $entrada[2] ?></span></span><?php endif; ?></dd></div>
			<div><dt>Quién puede pujar</dt><dd><?= (int)$c['solo_portador'] ? '<span class="ca-portador">Solo Portadores de Luz</span>' : 'Cualquier jugador de nivel ' . OTMMO_CASAS_NIVEL . ' o más' ?></dd></div>
		</dl>

		<section class="ca-subasta es-<?= $e ?>" aria-labelledby="t-subasta" aria-live="polite" data-estado>
			<h2 id="t-subasta" data-titulo><?= $e === 'ocupada' ? 'Ocupada' : ($e === 'subasta' ? 'En subasta' : 'Libre') ?></h2>
			<div data-cuerpo>
			<?php if ($e === 'ocupada'): ?>
				<p>Vive aquí <?= otmmo_enlace_personaje((string)$c['dueno_nombre']) ?> desde el <?= otmmo_fecha((int)$c['dueno_desde']) ?>.</p>
			<?php elseif ($e === 'subasta'): ?>
				<p class="ca-puja"><?= $oro((int)$c['puja']) ?></p>
				<p>Va ganando <?= oe($c['pujador_nombre']) ?> · <span class="cifra"><?= (int)$c['pujas'] ?></span> <?= (int)$c['pujas'] === 1 ? 'puja' : 'pujas' ?> · quedan <span data-fin="<?= (int)$c['fin'] ?>"><?= otmmo_casas_quedan((int)$c['fin']) ?></span></p>
			<?php else: ?>
				<p>Nadie ha pujado todavía. La primera puja abre una subasta de 3 días.</p>
			<?php endif; ?>
			</div>
		</section>

		<?php if ($e !== 'ocupada'): ?>
		<section class="ca-pujar" id="pujar" aria-labelledby="t-pujar">
			<h2 id="t-pujar">Pujar</h2>
			<?php if ($aviso): ?><p class="aviso <?= $aviso[0] ? 'aviso-exito' : 'aviso-error' ?>" role="status"><?= oe($aviso[1]) ?></p><?php endif; ?>
			<?php if (!$enMarcha): ?>
				<p class="tenue">El servidor del juego no está en línea ahora. Las pujas se confirman en el juego: vuelve en unos minutos.</p>
			<?php elseif (!$logged): ?>
				<p><a class="boton boton-pri" href="<?= oe(getLink('account/manage')) ?>">Entrar para pujar</a></p>
			<?php else:
				$cuentaId = (int)$account_logged->getId();
				$mia = otmmo_casas_de_cuenta($cuentaId);
				$pjs = array_values(array_filter(otmmo_casas_mis_personajes($cuentaId), fn($p) => (int)$p['level'] >= OTMMO_CASAS_NIVEL));
				$motivo = null;
				if ($mia['duena']) $motivo = 'Tu cuenta ya tiene una casa: ' . $mia['duena']['nombre'] . '. Solo se puede tener una.';
				elseif ($mia['ganando'] && (int)$mia['ganando']['id'] !== $casaId) $motivo = 'Ya vas ganando la subasta de «' . $mia['ganando']['nombre'] . '»: solo una puja ganadora por cuenta.';
				elseif ((int)$c['solo_portador'] && !otmmo_portador_hasta($cuentaId)) $motivo = 'Esta casa es solo para Portadores de Luz. Mira cómo serlo en Mi cuenta.';
				elseif (!$pjs) $motivo = 'Hace falta un personaje de nivel ' . OTMMO_CASAS_NIVEL . ' o más.';
				if ($motivo): ?>
				<p class="tenue"><?= oe($motivo) ?></p>
			<?php else: $min = otmmo_casas_minimo($c); ?>
				<form class="formulario ca-form" method="post" action="<?= oe(getLink('casas/' . $casaId . '/pujar')) ?>" data-pujar>
					<?= otmmo_csrf() ?>
					<div class="campo"><label for="p-personaje">Personaje</label>
						<select id="p-personaje" name="personaje" required>
						<?php foreach ($pjs as $p): ?>
							<option value="<?= (int)$p['id'] ?>"<?= $e === 'subasta' && (int)$c['pujador'] === (int)$p['id'] ? ' selected' : '' ?>><?= oe($p['name']) ?> · nivel <?= (int)$p['level'] ?> · banco <?= otmmo_num((int)$p['balance']) ?></option>
						<?php endforeach; ?>
						</select></div>
					<div class="campo"><label for="p-cantidad">Tu puja, en oro</label>
						<input id="p-cantidad" name="cantidad" type="number" inputmode="numeric" min="<?= $min ?>" step="1" value="<?= $min ?>" required aria-describedby="p-minimo">
						<p class="sub" id="p-minimo" data-minimo>Mínimo ahora: <?= otmmo_num($min) ?> de oro.</p></div>
					<button type="submit" class="boton boton-pri">Pujar</button>
					<p class="ca-respuesta" role="status" data-respuesta></p>
				</form>
				<p class="nota">El oro sale del banco del personaje y queda reservado; si alguien te supera, vuelve entero a ese banco. Al ganar pagas tu puja y la primera semana de alquiler.</p>
			<?php endif; endif; ?>
		</section>
		<?php endif; ?>

		<section class="ca-historial" aria-labelledby="t-pujas" <?= $e === 'subasta' ? '' : 'hidden' ?> data-historial>
			<h2 id="t-pujas">Últimas pujas</h2>
			<ol class="filas-simples" data-pujas>
			<?php foreach ($c['inicio'] !== null ? otmmo_casas_pujas($casaId, (int)$c['inicio']) : [] as $b): ?>
				<li><span><?= oe($b['name']) ?></span><span class="cifra"><?= otmmo_num((int)$b['cantidad']) ?></span><span class="tenue"><?= oe(otmmo_hace((int)$b['procesado'])) ?></span></li>
			<?php endforeach; ?>
			</ol>
		</section>
	</div>
</div>

<details class="ca-reglas">
	<summary>Cómo funcionan las casas</summary>
	<ul>
		<li>Una casa por cuenta y una sola puja ganadora a la vez. Hace falta un personaje de nivel <?= OTMMO_CASAS_NIVEL ?> o más; la casa queda a su nombre.</li>
		<li>La primera puja abre la subasta: dura 3 días. Cada puja nueva sube al menos un 5 % (10 de oro como mínimo). Una puja en los últimos 5 minutos alarga el final 5 minutos.</li>
		<li>El alquiler se cobra cada 7 días del banco del dueño. Si no llega, avisamos por carta y en el juego; a los 3 días sin pagar, la casa vuelve a subasta.</li>
		<li>Casas de Portador de Luz: si el tuyo vence, tienes 7 días para renovarlo antes de que la casa vuelva a subasta.</li>
		<li>Al dejar la casa o perderla, todo lo que había dentro te llega por correo de la Liga del Puerto.</li>
		<li>Dentro de la casa: «!casa invitados», «!casa subinquilinos», «!casa puerta», «!casa echar NOMBRE» y «!casa dejar».</li>
	</ul>
</details>
<?php
otmmo_casas_estilos();
otmmo_casas_script($casaId);

function otmmo_casas_estilos(): void
{
	?>
<style>
	.ca-filtros select, .ca-form select, .ca-form input[type="number"] {
		width: 100%; height: 36px; padding: 0 12px; background: color-mix(in oklab, var(--bg-2) 55%, var(--surface)); color: var(--text);
		border: 1px solid color-mix(in oklab, var(--border) 80%, var(--text-2)); border-radius: var(--r-2); font: 400 14px/1 var(--sans);
		transition: border-color 120ms var(--salida);
	}
	.ca-filtros select:hover, .ca-form select:hover, .ca-form input:hover { border-color: color-mix(in oklab, var(--border) 70%, var(--text-2)); }
	.ca-filtros select:focus, .ca-form select:focus, .ca-form input:focus { outline: none; border-color: var(--accent); }
	.ca-form input[type="number"] { font-family: var(--sans); font-variant-numeric: tabular-nums; }
	.ca-filtros .boton { height: 36px; }
	.ca-filtros { display: flex; flex-wrap: wrap; gap: 12px 16px; align-items: end; margin-bottom: 32px; }
	.ca-filtros .campo { margin: 0; min-width: 180px; }
	.ca-ciudad + .ca-ciudad { margin-top: 40px; }
	.ca-ciudad h2 { font: 600 18px/1.3 var(--sans); color: var(--titulo); margin-bottom: 8px; }
	.ca-ciudad h2 .tenue { font-weight: 400; font-size: 14px; margin-left: 6px; }
	.ca-fila { display: grid; grid-template-columns: 120px minmax(0, 1fr) 150px 220px; gap: 16px; align-items: center; padding: 12px 0; border-bottom: 1px solid var(--divider); }
	.ca-foto { display: block; width: 120px; height: 96px; background: var(--bg-2); border-radius: var(--r-2); overflow: hidden; }
	.ca-foto img { width: 100%; height: 100%; object-fit: cover; image-rendering: pixelated; transition: transform 400ms var(--salida); }
	.ca-fila:hover .ca-foto img { transform: scale(1.04); }
	.ca-nombre a { font-size: 16px; text-decoration: none; }
	.ca-nombre a:hover { color: var(--accent); }
	.ca-marca { font-weight: 600; }
	[data-fin] { white-space: nowrap; }
	.es-libre .ca-marca { color: var(--ok-text); }
	.es-subasta .ca-marca { color: var(--accent); }
	.es-ocupada .ca-marca { color: var(--text-2); }
	.ca-portador { color: var(--accent); }
	.ca-ficha { display: grid; grid-template-columns: minmax(0, 7fr) minmax(300px, 5fr); gap: 40px; align-items: start; }
	.ca-visor { margin: 0; }
	.ca-vistas { display: flex; gap: 4px; margin-bottom: 8px; flex-wrap: wrap; }
	.ca-vistas button { font: 500 13px/1 var(--sans); color: var(--text-2); background: transparent; border: 1px solid var(--border); border-radius: var(--r-2); padding: 8px 12px; cursor: pointer; }
	.ca-vistas button[aria-selected="true"] { color: var(--text); border-color: var(--accent); background: var(--accent-tenue); }
	.ca-lienzo { background: var(--bg-2); border-radius: var(--r-3); display: grid; place-items: center; aspect-ratio: 4 / 3; overflow: hidden; }
	.ca-lienzo img { max-width: 100%; max-height: 100%; width: auto; height: auto; image-rendering: pixelated; }
	.ca-lienzo img[hidden] { display: none; }
	.ca-visor figcaption { margin-top: 8px; }
	.ca-panel > * + * { margin-top: 28px; }
	.ca-datos { display: grid; grid-template-columns: 1fr 1fr; gap: 12px 24px; }
	.ca-datos dt { font-size: 12px; color: var(--text-2); }
	.ca-datos dd { margin: 2px 0 0; }
	.ca-panel h2 { font: 600 16px/1.3 var(--sans); color: var(--titulo); margin-bottom: 8px; }
	.ca-subasta { padding: 16px; background: var(--bg-2); border-radius: var(--r-3); border: 1px solid var(--border); }
	.ca-subasta.es-subasta { border-color: color-mix(in oklab, var(--accent) 50%, var(--border)); }
	.ca-subasta.es-libre h2 { color: var(--ok-text); }
	.ca-subasta.es-subasta h2 { color: var(--accent); }
	.ca-puja { font-size: 28px; font-weight: 600; line-height: 1.2; margin-bottom: 4px; }
	.ca-form { display: grid; gap: 12px; }
	.ca-form .campo { margin: 0; }
	.ca-form .boton { justify-self: start; }
	.ca-respuesta:empty { display: none; }
	.ca-respuesta.es-ok { color: var(--ok-text); }
	.ca-respuesta.es-error { color: var(--error-text); }
	.ca-historial li { display: grid; grid-template-columns: 1fr auto 90px; gap: 12px; padding: 6px 0; border-bottom: 1px solid var(--divider); }
	.ca-historial li > :last-child { text-align: right; font-size: 13px; }
	.ca-reglas { margin-top: 48px; max-width: 72ch; }
	.ca-reglas summary { cursor: pointer; font-weight: 600; }
	.ca-reglas ul { list-style: disc; padding-left: 20px; margin-top: 12px; color: var(--text-2); }
	.ca-reglas li + li { margin-top: 6px; }
	@media (max-width: 900px) {
		.ca-ficha { grid-template-columns: 1fr; gap: 28px; }
		.ca-fila { grid-template-columns: 96px minmax(0, 1fr); grid-template-areas: "foto nombre" "foto alquiler" "foto estado"; gap: 2px 14px; }
		.ca-foto { grid-area: foto; width: 96px; height: 80px; align-self: start; }
		.ca-nombre { grid-area: nombre; } .ca-alquiler { grid-area: alquiler; } .ca-estado { grid-area: estado; }
		.ca-alquiler .sub, .ca-estado .sub { display: inline; margin-left: 4px; }
		.ca-filtros .campo { min-width: 0; flex: 1 1 140px; }
	}
	@media (prefers-reduced-motion: reduce) { .ca-foto img { transition: none; } }
</style>
	<?php
}

/** Sondeo cada 5 s (ficha) o 15 s (lista) y cuenta atrás; la puja por fetch. Sin JavaScript todo funciona igual (recargando). */
function otmmo_casas_script(?int $casa): void
{
	$url = getLink('casas/estado') . ($casa ? '?casa=' . $casa : '');
	?>
<script>
(() => {
	const URL_ESTADO = <?= json_encode($url) ?>, FICHA = <?= $casa ? 'true' : 'false' ?>;
	const num = (n) => Number(n).toLocaleString('es-ES').replace(/\./g, ',');
	const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
	let desfase = 0;
	const quedan = (fin) => {
		const s = Math.max(0, fin - (Date.now() / 1000 + desfase));
		if (s <= 0) return 'cerrando';
		const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60), sg = Math.floor(s % 60);
		return d > 0 ? `${d} d ${h} h` : h > 0 ? `${h} h ${m} min` : `${m} min ${String(sg).padStart(2, '0')} s`;
	};
	const tic = () => document.querySelectorAll('[data-fin]').forEach((e) => { e.textContent = quedan(+e.dataset.fin); });
	setInterval(tic, 1000);

	// vistas de la ficha
	document.querySelectorAll('.ca-vistas [data-vista]').forEach((b) => b.addEventListener('click', () => {
		document.querySelectorAll('.ca-vistas [data-vista]').forEach((x) => x.setAttribute('aria-selected', x === b ? 'true' : 'false'));
		document.querySelectorAll('.ca-lienzo [data-v]').forEach((i) => { i.hidden = i.id !== b.dataset.vista; });
	}));

	const pintarFila = (c) => {
		const fila = document.querySelector(`.ca-fila[data-casa="${c.id}"]`);
		if (!fila) return;
		fila.className = `ca-fila es-${c.estado}`;
		const e = fila.querySelector('[data-estado]');
		e.innerHTML = c.estado === 'ocupada' ? `<span class="ca-marca">Ocupada</span><span class="sub">por ${esc(c.dueno)}</span>`
			: c.estado === 'subasta' ? `<span class="ca-marca">En subasta</span><span class="sub"><span class="cifra">${num(c.puja)}</span> de oro · quedan <span data-fin="${c.fin}">${quedan(c.fin)}</span></span>`
			: `<span class="ca-marca">Libre</span><span class="sub">desde <span class="cifra">${num(c.minimo)}</span> de oro</span>`;
	};
	let ultimaMia = null;
	const pintarFicha = (d) => {
		const c = d.casas[0];
		if (!c) return;
		const caja = document.querySelector('[data-estado]');
		caja.className = `ca-subasta es-${c.estado}`;
		caja.querySelector('[data-titulo]').textContent = c.estado === 'ocupada' ? 'Ocupada' : c.estado === 'subasta' ? 'En subasta' : 'Libre';
		const cuerpo = caja.querySelector('[data-cuerpo]');
		if (c.estado === 'subasta') {
			cuerpo.innerHTML = `<p class="ca-puja"><span class="cifra">${num(c.puja)}</span> de oro</p><p>Va ganando ${esc(c.pujador)} · <span class="cifra">${c.pujas}</span> ${c.pujas === 1 ? 'puja' : 'pujas'} · quedan <span data-fin="${c.fin}">${quedan(c.fin)}</span></p>`;
		} else if (c.estado === 'ocupada') {
			cuerpo.innerHTML = `<p>Vive aquí ${esc(c.dueno)}.</p>`;
			document.querySelector('#pujar')?.setAttribute('hidden', '');
		}
		const min = document.querySelector('[data-minimo]'), campo = document.querySelector('#p-cantidad');
		if (min && campo) {
			min.textContent = `Mínimo ahora: ${num(c.minimo)} de oro.`;
			campo.min = c.minimo;
			if (+campo.value < c.minimo && document.activeElement !== campo) campo.value = c.minimo;
		}
		const h = document.querySelector('[data-historial]');
		if (h && d.pujas) {
			h.hidden = !d.pujas.length;
			h.querySelector('[data-pujas]').innerHTML = d.pujas.map((b) => `<li><span>${esc(b.nombre)}</span><span class="cifra">${num(b.cantidad)}</span><span class="tenue">${esc(b.cuando)}</span></li>`).join('');
		}
		const r = document.querySelector('[data-respuesta]');
		if (r && d.mia && d.mia.id === ultimaMia) {
			if (d.mia.estado === 0) { r.textContent = 'Puja enviada. Esperando al juego…'; r.className = 'ca-respuesta'; }
			else if (d.mia.estado === 1) { r.textContent = `Confirmada: vas ganando con ${num(d.mia.cantidad)} de oro.`; r.className = 'ca-respuesta es-ok'; ultimaMia = null; }
			else if (d.mia.estado === 2) { r.textContent = `No se aceptó: ${d.mia.motivo}`; r.className = 'ca-respuesta es-error'; ultimaMia = null; }
		}
	};
	let espera = FICHA ? 5000 : 15000;
	const sondear = async () => {
		try {
			const d = await (await fetch(URL_ESTADO, { headers: { Accept: 'application/json' }, cache: 'no-store' })).json();
			desfase = d.ahora - Date.now() / 1000;
			FICHA ? pintarFicha(d) : d.casas.forEach(pintarFila);
		} catch (e) { /* sin conexión: se reintenta */ }
		setTimeout(sondear, document.hidden ? espera * 4 : (ultimaMia ? 1500 : espera));
	};
	setTimeout(sondear, ultimaMia ? 1500 : espera);

	const form = document.querySelector('[data-pujar]');
	form?.addEventListener('submit', async (ev) => {
		ev.preventDefault();
		const r = form.querySelector('[data-respuesta]'), b = form.querySelector('button[type=submit]');
		b.disabled = true;
		try {
			const res = await fetch(form.action, { method: 'POST', body: new FormData(form), headers: { Accept: 'application/json' } });
			const d = (res.headers.get('content-type') || '').includes('json') ? await res.json() : { ok: false, mensaje: 'La sesión caducó: recarga la página.' };
			r.textContent = d.mensaje; r.className = `ca-respuesta ${d.ok ? '' : 'es-error'}`;
			if (d.ok) ultimaMia = d.puja;
		} catch (e) { r.textContent = 'No se pudo enviar. Revisa tu conexión.'; r.className = 'ca-respuesta es-error'; }
		b.disabled = false;
	});
})();
</script>
	<?php
}
