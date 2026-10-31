<?php
/**
 * Galería (rutas galeria y galeria/{id}): fotos del juego aprobadas por el staff, con filtros (más votadas de la semana,
 * del mes, de siempre, recientes) y la ficha de cada foto con su voto. Datos y reglas en galeria-lib.php.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/galeria-lib.php';

$fotoId = isset($id) ? (int)$id : 0;
$title = 'Galería';
$otmmoAncho = true; // las fotos necesitan el ancho: sin la columna lateral (como el Atlas)
$cuenta = $logged ? (int)$account_logged->getId() : 0;

if (!otmmo_fotos_hay()) {
	otmmo_cabecera('Galería', 'Las fotos que los jugadores hacen en Valdren. Se abre con una próxima actualización.');
	echo '<p class="vacio">Todavía no hay fotos.</p>';
	return;
}

$aviso = null;
if ($logged && ($a = getSession('galeria_aviso'))) {
	$aviso = json_decode((string)$a, true);
	unsetSession('galeria_aviso');
}

/** Botón de voto (formulario POST con CSRF; galeria.js lo envía sin recargar). */
$votar = function (array $f, bool $votada, string $clase = '') use ($logged, $cuenta): string {
	$n = (int)$f['votos'];
	if (!$logged) {
		return '<p class="ga-voto ' . $clase . '"><span class="ga-votos cifra">' . otmmo_votos_texto($n) . '</span>'
			. '<a class="boton boton-sec" href="' . oe(getLink('account/manage')) . '">Entra para votar</a></p>';
	}
	if ((int)$f['account_id'] === $cuenta) {
		return '<p class="ga-voto ' . $clase . '"><span class="ga-votos cifra">' . otmmo_votos_texto($n) . '</span><span class="tenue">Es tu foto</span></p>';
	}
	return '<form class="ga-voto ' . $clase . '" method="post" action="' . oe(getLink('galeria/' . (int)$f['id'] . '/votar')) . '" data-votar>'
		. otmmo_csrf() . '<input type="hidden" name="quitar" value="' . ($votada ? '1' : '0') . '">'
		. '<span class="ga-votos cifra" data-votos>' . otmmo_votos_texto($n) . '</span>'
		. '<button type="submit" class="boton ' . ($votada ? 'boton-sec es-votada' : 'boton-pri') . '" aria-pressed="' . ($votada ? 'true' : 'false') . '">'
		. ($votada ? 'Votada' : 'Votar') . '</button>'
		. '<span class="ga-voto-msg" role="status" aria-live="polite"></span></form>';
};

// ── Ficha ─────────────────────────────────────────────────────────────────────────────────────────────────────────
if ($fotoId > 0) {
	$f = otmmo_foto($fotoId);
	if (!$f) {
		otmmo_no_encontrado('Esa foto no está en la galería (puede que la hayan retirado).');
		return;
	}
	$title = otmmo_foto_titulo($f) . ' · Galería';
	$votada = in_array((int)$f['id'], otmmo_fotos_votadas($cuenta, [(int)$f['id']]), true);
	$mas = otmmo_fotos_del_autor($f);
	?>
<p class="miga ga-miga"><a href="<?= oe(getLink('galeria')) ?>">Galería</a> / <?= oe(otmmo_foto_titulo($f)) ?></p>
<article class="ga-ficha">
	<figure class="ga-grande">
		<img src="<?= oe(otmmo_foto_url($f)) ?>" alt="<?= oe(otmmo_foto_titulo($f)) ?>, foto de <?= oe((int)$f['autor_publico'] ? $f['autor'] : 'un aventurero') ?> en Valdren" width="<?= (int)$f['ancho'] ?>" height="<?= (int)$f['alto'] ?>">
	</figure>
	<div class="ga-ficha-texto">
		<h1><?= oe(otmmo_foto_titulo($f)) ?></h1>
		<p class="ga-autor">Foto de <?= otmmo_foto_autor($f) ?> · <time datetime="<?= date('Y-m-d', (int)$f['creado']) ?>"><?= otmmo_fecha((int)$f['creado']) ?></time></p>
		<?php if ($aviso): ?><p class="aviso <?= $aviso[0] ? 'aviso-exito' : 'aviso-error' ?>" role="status"><?= oe($aviso[1]) ?></p><?php endif; ?>
		<?= $votar($f, $votada, 'ga-voto-ficha') ?>
		<p class="nota">Un voto por cuenta y foto. Las fotos se hacen en el juego (Ctrl+Mayús+S) y el staff las revisa antes de publicarlas aquí.</p>
	</div>
</article>
<?php if ($mas): ?>
<section class="bloque" aria-labelledby="t-mas">
	<header class="bloque-cab"><h2 id="t-mas">Más fotos de <?= oe((int)$f['autor_publico'] ? $f['autor'] : 'este aventurero') ?></h2></header>
	<ol class="ga-rejilla ga-rejilla-mini">
		<?php foreach ($mas as $m): ?>
		<li class="ga-item">
			<a class="ga-foto" href="<?= oe(getLink('galeria/' . (int)$m['id'])) ?>"><img src="<?= oe(otmmo_foto_url($m, true)) ?>" alt="<?= oe(otmmo_foto_titulo($m)) ?>" loading="lazy" width="480" height="270"></a>
			<p class="ga-pie"><a class="ga-titulo" href="<?= oe(getLink('galeria/' . (int)$m['id'])) ?>"><?= oe(otmmo_foto_titulo($m)) ?></a><span class="sub cifra"><?= otmmo_votos_texto((int)$m['votos']) ?></span></p>
		</li>
		<?php endforeach; ?>
	</ol>
</section>
<?php endif; ?>
<script src="<?= oe(BASE_URL . 'templates/otmmo/galeria.js') ?>" defer></script>
<?php
	return;
}

// ── Lista ─────────────────────────────────────────────────────────────────────────────────────────────────────────
$orden = isset(OTMMO_FOTOS_ORDENES[$_GET['orden'] ?? '']) ? $_GET['orden'] : 'semana';
$pagina = max(1, (int)($_GET['pagina'] ?? 1));
[$fotos, $total] = otmmo_fotos_lista($orden, $pagina);
$hayAlguna = $total > 0 || (int)$db->query('SELECT COUNT(*) FROM `otmmo_fotos` WHERE `estado` = 1')->fetchColumn() > 0;
$votadas = otmmo_fotos_votadas($cuenta, array_column($fotos, 'id'));
$paginas = (int)ceil($total / OTMMO_FOTOS_POR_PAGINA);
$enlace = fn(string $o, int $p = 1) => getLink('galeria') . '?orden=' . $o . ($p > 1 ? '&pagina=' . $p : '');

otmmo_cabecera('Galería', 'Fotos que los jugadores hacen en Valdren y cuelgan en las paredes de sus casas. Vota las que más te gusten.');
?>
<nav class="pestanas" aria-label="Ordenar la galería">
	<?php foreach (OTMMO_FOTOS_ORDENES as $k => $t): ?>
	<a href="<?= oe($enlace($k)) ?>"<?= $k === $orden ? ' aria-current="page"' : '' ?>><?= oe($t) ?></a>
	<?php endforeach; ?>
</nav>
<?php if (!$fotos): ?>
	<?php if (!$hayAlguna): ?>
	<div class="ga-vacio">
		<p class="fuerte">Todavía no hay fotos en la galería.</p>
		<p class="tenue">En el juego, pulsa <kbd>Ctrl</kbd> + <kbd>Mayús</kbd> + <kbd>S</kbd> donde quieras y guarda la foto. Cuando el staff la revise, saldrá aquí para que la voten.</p>
	</div>
	<?php else: ?>
	<p class="vacio"><?= $orden === 'semana' ? 'Esta semana aún no se ha publicado ninguna foto.' : 'Este mes aún no se ha publicado ninguna foto.' ?>
		<a href="<?= oe($enlace('siempre')) ?>">Ver las más votadas de siempre</a>.</p>
	<?php endif; ?>
<?php else: ?>
<ol class="ga-rejilla<?= $pagina === 1 && $orden !== 'recientes' ? ' con-lider' : '' ?>">
	<?php foreach ($fotos as $i => $f): $lider = $i === 0 && $pagina === 1 && $orden !== 'recientes'; $url = getLink('galeria/' . (int)$f['id']); ?>
	<li class="ga-item<?= $lider ? ' es-lider' : '' ?>">
		<a class="ga-foto" href="<?= oe($url) ?>"><img src="<?= oe(otmmo_foto_url($f, !$lider)) ?>" alt="<?= oe(otmmo_foto_titulo($f)) ?>" loading="<?= $i < 4 ? 'eager' : 'lazy' ?>" width="<?= $lider ? (int)$f['ancho'] : 480 ?>" height="<?= $lider ? (int)$f['alto'] : 270 ?>"></a>
		<div class="ga-pie">
			<a class="ga-titulo" href="<?= oe($url) ?>"><?= oe(otmmo_foto_titulo($f)) ?></a>
			<span class="sub">de <?= otmmo_foto_autor($f) ?></span>
			<?php if ($lider): ?>
			<?= $votar($f, in_array((int)$f['id'], $votadas, true)) ?>
			<?php else: ?>
			<?php if ((int)$f['votos'] > 0): ?><span class="ga-cifra cifra<?= in_array((int)$f['id'], $votadas, true) ? ' es-votada' : '' ?>"><?= otmmo_votos_texto((int)$f['votos']) ?></span><?php endif; ?>
			<?php endif; ?>
		</div>
	</li>
	<?php endforeach; ?>
</ol>
<?php if ($paginas > 1): ?>
<nav class="paginas" aria-label="Páginas">
	<?php if ($pagina > 1): ?><a href="<?= oe($enlace($orden, $pagina - 1)) ?>">Anteriores</a><?php endif; ?>
	<span class="tenue cifra"><?= $pagina ?> de <?= $paginas ?></span>
	<?php if ($pagina < $paginas): ?><a href="<?= oe($enlace($orden, $pagina + 1)) ?>">Siguientes</a><?php endif; ?>
</nav>
<?php endif; ?>
<?php endif; ?>
<p class="nota">Las fotos se hacen dentro del juego (<kbd>Ctrl</kbd> + <kbd>Mayús</kbd> + <kbd>S</kbd>) y se cuelgan en casa con un marco de fotografía de la Carpintería. El staff revisa cada una antes de publicarla aquí. Un voto por cuenta y foto; las tuyas no las puedes votar.</p>
<script src="<?= oe(BASE_URL . 'templates/otmmo/galeria.js') ?>" defer></script>
