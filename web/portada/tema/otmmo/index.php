<?php
/**
 * Tema «otmmo» de la portada (guía de diseño de OT-MMO, 22-oct-2026: pizarra, Geist, bordes de 1 px).
 * Estructura de portal clásico de OT (la de MyAAC/tibiacom): cabecera compacta, menú de secciones a la izquierda,
 * contenido en el centro y una columna con el estado del mundo, la cuenta y el top a la derecha. Colapsa a dos columnas
 * (menú en tira) y a una (≤ 760 px). Las páginas las pintan plugins/otmmo/*.php.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once PLUGINS . 'otmmo/lib.php';

// El 404 de MyAAC está en inglés: se sustituye por el propio.
if (PAGE === '404') {
	ob_start();
	otmmo_no_encontrado();
	$content = ob_get_clean();
}

$otmmoNombre = config('otmmo_nombre');
$otmmoTitulo = (isset($title) && $title !== '' ? $title . ' · ' : '') . $otmmoNombre;
$otmmoPagina = (string)PAGE;
$otmmoEnCuenta = str_starts_with($otmmoPagina, 'account');
$otmmoActual = function (string ...$prefijos) use ($otmmoPagina): string {
	foreach ($prefijos as $p) {
		if ($otmmoPagina === $p || str_starts_with($otmmoPagina, $p . '/')) {
			return ' aria-current="page"';
		}
	}
	return '';
};

// Columna lateral: estado del mundo, cuenta y top 5 (mismos filtros que en-linea.php y clasificacion.php).
$otmmoEnLinea = (int)$db->query('SELECT COUNT(*) FROM `players_online` `o` JOIN `players` `p` ON `p`.`id` = `o`.`player_id` WHERE ' . otmmo_filtro_publico())->fetchColumn();
$otmmoRecord = max($otmmoEnLinea, (int)$db->query("SELECT `value` FROM `server_config` WHERE `config` = 'players_record'")->fetchColumn());
$otmmoArriba = !empty($status['online']) || $otmmoEnLinea > 0;
$otmmoReinicio = otmmo_hora_reinicio();
$otmmoTop = $db->query('SELECT `p`.`name`, `p`.`level`, `p`.`vocation` FROM `players` `p` WHERE ' . otmmo_filtro_clasificacion()
	. ' ORDER BY `p`.`level` DESC, `p`.`experience` DESC LIMIT 5')->fetchAll(PDO::FETCH_ASSOC);
$otmmoMisPersonajes = $logged ? otmmo_personajes((int)$account_logged->getId()) : [];
$otmmoReglas = (bool)$db->query("SELECT 1 FROM `myaac_pages` WHERE `name` = 'rules' AND `hide` = 0")->fetch();
?>
<!doctype html>
<html lang="es">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<title><?= oe($otmmoTitulo) ?></title>
	<meta name="description" content="<?= oe(setting('core.meta_description')) ?>">
	<meta name="theme-color" content="#10161C">
	<link rel="preconnect" href="https://fonts.googleapis.com">
	<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
	<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&amp;family=Geist+Mono:wght@400;500&amp;display=swap" rel="stylesheet">
	<link rel="stylesheet" href="<?= oe(BASE_URL . $template_path) ?>/style.css?v=2">
	<?= template_place_holder('head_end') ?>
</head>
<body>
	<a class="saltar" href="#contenido">Saltar al contenido</a>
	<header class="barra">
		<div class="barra-fila">
			<a class="marca" href="<?= oe(BASE_URL) ?>"><?= oe($otmmoNombre) ?><span class="marca-temporada"><?= oe(config('otmmo_temporada')) ?></span></a>
			<div class="barra-der">
				<a class="barra-estado" href="<?= oe(getLink('en-linea')) ?>"><span class="luz<?= $otmmoArriba ? ' es-arriba' : '' ?>" aria-hidden="true"></span><?php if ($otmmoArriba): ?><span class="cifra"><?= $otmmoEnLinea ?></span> en línea<?php else: ?>Mundo fuera de línea<?php endif; ?></a>
				<a class="barra-cuenta" href="<?= oe(getLink('account/manage')) ?>"><?= $logged ? 'Mi cuenta' : 'Entrar' ?></a>
				<a class="boton boton-pri" href="<?= oe(config('otmmo_url_cliente')) ?>">Jugar</a>
			</div>
		</div>
	</header>

	<div class="portal">
		<nav class="menu" aria-label="Secciones">
			<div class="menu-grupo">
				<p class="menu-titulo">Noticias</p>
				<ul>
					<li><a href="<?= oe(BASE_URL) ?>"<?= $otmmoActual('news') ?>>Portada</a></li>
					<li><a href="<?= oe(getLink('novedades')) ?>"<?= $otmmoActual('novedades') ?>>Novedades</a></li>
				</ul>
			</div>
			<div class="menu-grupo">
				<p class="menu-titulo">Comunidad</p>
				<ul>
					<li><a href="<?= oe(getLink('clasificacion')) ?>"<?= $otmmoActual('clasificacion') ?>>Clasificación</a></li>
					<li><a href="<?= oe(getLink('en-linea')) ?>"<?= $otmmoActual('en-linea') ?>>En línea</a></li>
					<li><a href="<?= oe(getLink('personajes')) ?>"<?= $otmmoActual('personajes') ?>>Personajes</a></li>
					<li><a href="<?= oe(getLink('gremios')) ?>"<?= $otmmoActual('gremios') ?>>Gremios</a></li>
				</ul>
			</div>
			<div class="menu-grupo">
				<p class="menu-titulo">Cuenta</p>
				<ul>
					<?php if ($logged): ?>
					<li><a href="<?= oe(getLink('account/manage')) ?>"<?= $otmmoActual('account/manage', 'account/login', 'account/password') ?: ($otmmoPagina === 'account' ? ' aria-current="page"' : '') ?>>Mi cuenta</a></li>
					<li><a href="<?= oe(getLink('account/character/create')) ?>"<?= $otmmoActual('account/character', 'account/characters') ?>>Crear personaje</a></li>
					<?php else: ?>
					<li><a href="<?= oe(getLink('account/manage')) ?>"<?= $otmmoActual('account/manage', 'account/login') ?: ($otmmoPagina === 'account' ? ' aria-current="page"' : '') ?>>Entrar</a></li>
					<li><a href="<?= oe(getLink('account/create')) ?>"<?= $otmmoActual('account/create') ?>>Crear cuenta</a></li>
					<?php endif; ?>
					<?php if ($otmmoReglas): ?>
					<li><a href="<?= oe(getLink('rules')) ?>"<?= $otmmoActual('rules') ?>>Reglas</a></li>
					<?php endif; ?>
				</ul>
			</div>
		</nav>

		<main id="contenido" class="contenido">
			<?= $content ?>
		</main>

		<aside class="lateral" aria-label="El mundo">
			<section class="caja" aria-labelledby="t-mundo">
				<header class="caja-cab">
					<h2 id="t-mundo"><a class="caja-titulo" href="<?= oe(getLink('en-linea')) ?>">Mundo</a></h2>
					<span class="estado-mundo<?= $otmmoArriba ? ' es-arriba' : '' ?>"><span class="luz" aria-hidden="true"></span><?= $otmmoArriba ? 'En línea' : 'Fuera de línea' ?></span>
				</header>
				<dl class="cifras">
					<div><dt>Jugadores ahora</dt><dd class="cifra"><?= $otmmoEnLinea ?></dd></div>
					<div><dt>Récord</dt><dd class="cifra"><?= $otmmoRecord ?></dd></div>
					<?php if ($otmmoReinicio): ?>
					<div><dt>Reinicio diario</dt><dd class="cifra"><?= oe($otmmoReinicio) ?></dd></div>
					<?php endif; ?>
				</dl>
				<?php if ($otmmoReinicio): ?>
				<p class="caja-pie">Hora del centro de México.</p>
				<?php endif; ?>
			</section>

			<?php if (!$otmmoEnCuenta): ?>
			<section class="caja" aria-labelledby="t-cuenta">
				<header class="caja-cab">
					<h2 id="t-cuenta">Cuenta</h2>
					<?php if ($logged): ?><a href="<?= oe(getLink('account/logout')) ?>">Salir</a><?php endif; ?>
				</header>
				<?php if ($logged): ?>
				<div class="caja-cuerpo">
					<p class="tenue recorte"><?= oe($account_logged->getEMail()) ?></p>
					<?php if ($otmmoMisPersonajes): ?>
					<ul class="mini-lista">
						<?php foreach ($otmmoMisPersonajes as $p): ?>
						<li><?= otmmo_enlace_personaje($p['name']) ?><span class="cifra tenue"><?= (int)$p['level'] ?></span></li>
						<?php endforeach; ?>
					</ul>
					<?php endif; ?>
					<a class="boton boton-sec boton-ancho" href="<?= oe(getLink('account/manage')) ?>">Mi cuenta</a>
				</div>
				<?php else: ?>
				<form class="caja-cuerpo formulario-mini" method="post" action="<?= oe(getLink('account/manage')) ?>">
					<?= otmmo_csrf() ?>
					<label for="lat-email">Email</label>
					<input id="lat-email" name="account_login" type="email" autocomplete="email" required>
					<label for="lat-contrasena">Contraseña</label>
					<input id="lat-contrasena" name="password_login" type="password" autocomplete="current-password" required>
					<button type="submit" class="boton boton-sec boton-ancho">Entrar</button>
					<p class="caja-pie">¿Sin cuenta? <a href="<?= oe(getLink('account/create')) ?>">Crea una</a></p>
				</form>
				<?php endif; ?>
			</section>
			<?php endif; ?>

			<section class="caja" aria-labelledby="t-top">
				<header class="caja-cab">
					<h2 id="t-top">Mejores niveles</h2>
					<a href="<?= oe(getLink('clasificacion')) ?>">Todos</a>
				</header>
				<?php if (!$otmmoTop): ?>
				<p class="caja-cuerpo tenue">Aún no hay nadie en la clasificación.</p>
				<?php else: ?>
				<ol class="top">
					<?php foreach ($otmmoTop as $i => $p): ?>
					<li>
						<span class="cifra tenue"><?= $i + 1 ?></span>
						<span class="top-nombre"><?= otmmo_enlace_personaje($p['name']) ?><span class="sub"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></span></span>
						<span class="cifra fuerte"><?= (int)$p['level'] ?></span>
					</li>
					<?php endforeach; ?>
				</ol>
				<?php endif; ?>
			</section>
		</aside>
	</div>

	<footer class="pie">
		<div class="pie-fila">
			<span><?= oe($otmmoNombre) ?> está en desarrollo. Sin pagos ni ventajas de pago.</span>
			<span>Descarga para Windows: próximamente</span>
			<a href="<?= oe(getLink('creditos')) ?>">Créditos</a>
		</div>
	</footer>
	<script>
	// Menú en tira (pantallas estrechas): que la sección actual quede a la vista.
	(function () { var a = document.querySelector('.menu [aria-current="page"]'); if (a && a.scrollIntoView && window.innerWidth < 1100) a.scrollIntoView({ block: 'nearest', inline: 'center' }); })();
	</script>
	<?= template_place_holder('body_end') ?>
</body>
</html>
