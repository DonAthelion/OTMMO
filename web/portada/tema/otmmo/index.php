<?php
/**
 * Tema «otmmo» de la portada de VALDREN (26-oct-2026): fantasía oscura ilustrada. Cabecera con navegación principal,
 * portada con la ilustración del Último Faro a sangre (PixelLab, ver CREDITOS.md), títulos en Cinzel y texto en Geist.
 * Las páginas interiores van en dos columnas: contenido y una columna con el mundo, la cuenta y el top (en la wiki, el
 * índice de la wiki); la portada va a todo el ancho, sin columna. Una columna por debajo de 1100 px. Animaciones en
 * vida.js (entradas, paralaje del faro, apariciones al hacer scroll), todas apagadas con «reducir movimiento». Las páginas las pintan plugins/otmmo/*.php.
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
$otmmoTitulo = (isset($title) && $title !== '' ? $title . ' · ' : '') . $otmmoNombre . (isset($title) && $title !== '' ? '' : ' · El Último Faro');
$otmmoPagina = (string)PAGE;
$otmmoEsPortada = !empty($otmmoPortada);
$otmmoEsAncha = !$otmmoEsPortada && !empty($otmmoAncho); // página interior a todo el ancho, sin columna (el Atlas)
$otmmoEnCuenta = str_starts_with($otmmoPagina, 'account');
$otmmoEnWiki = str_starts_with($otmmoPagina, 'wiki');
$otmmoActual = function (string ...$prefijos) use ($otmmoPagina): string {
	foreach ($prefijos as $p) {
		if ($otmmoPagina === $p || str_starts_with($otmmoPagina, $p . '/')) {
			return ' aria-current="page"';
		}
	}
	return '';
};
$otmmoCliente = (string)config('otmmo_url_cliente');
$otmmoLauncher = otmmo_launcher();
$otmmoLauncherLinea = otmmo_launcher_linea();
$otmmoTema = BASE_URL . $template_path;

// Columna lateral: estado del mundo, cuenta y top 5 (mismos filtros que en-linea.php y clasificacion.php).
$otmmoEnLinea = (int)$db->query('SELECT COUNT(*) FROM `players_online` `o` JOIN `players` `p` ON `p`.`id` = `o`.`player_id` WHERE ' . otmmo_filtro_publico())->fetchColumn();
$otmmoRecord = max($otmmoEnLinea, (int)$db->query("SELECT `value` FROM `server_config` WHERE `config` = 'players_record'")->fetchColumn());
$otmmoArriba = !empty($status['online']) || $otmmoEnLinea > 0;
$otmmoReinicio = otmmo_hora_reinicio();
$otmmoTop = $db->query('SELECT `p`.`name`, `p`.`level`, `p`.`vocation` FROM `players` `p` WHERE ' . otmmo_filtro_clasificacion()
	. ' ORDER BY `p`.`level` DESC, `p`.`experience` DESC LIMIT 5')->fetchAll(PDO::FETCH_ASSOC);
$otmmoMisPersonajes = $logged ? otmmo_personajes((int)$account_logged->getId()) : [];
$otmmoReglas = (bool)$db->query("SELECT 1 FROM `myaac_pages` WHERE `name` = 'rules' AND `hide` = 0")->fetch();

$otmmoNav = [
	['novedades', 'Noticias', $otmmoEsPortada ? ['novedades', 'cambios'] : ['novedades', 'news', 'cambios']],
	['roadmap', 'Roadmap', ['roadmap']],
	['wiki', 'Wiki', ['wiki']],
	['lore', 'Lore', ['lore']],
	['atlas', 'Atlas', ['atlas']],
	['clasificacion', 'Clasificación', ['clasificacion', 'highscores']],
	['personajes', 'Personajes', ['personajes', 'characters']],
	['gremios', 'Gremios', ['gremios', 'guilds']],
	['casas', 'Casas', ['casas', 'houses']],
	['galeria', 'Galería', ['galeria', 'gallery']],
];
$otmmoEnlacesNav = function (bool $extra) use ($otmmoNav, $otmmoActual, $logged, $otmmoReglas): string {
	$h = '';
	foreach ($otmmoNav as [$ruta, $texto, $prefijos]) {
		$h .= '<li><a href="' . oe(getLink($ruta)) . '"' . $otmmoActual(...$prefijos) . '>' . oe($texto) . '</a></li>';
	}
	if ($extra) {
		$h .= '<li><a href="' . oe(getLink('en-linea')) . '"' . $otmmoActual('en-linea') . '>En línea</a></li>';
		$h .= '<li><a href="' . oe(getLink('jugar')) . '"' . $otmmoActual('jugar') . '>Jugar y descargar</a></li>';
		if ($otmmoReglas) {
			$h .= '<li><a href="' . oe(getLink('rules')) . '"' . $otmmoActual('rules') . '>Reglas</a></li>';
		}
		$h .= $logged
			? '<li><a href="' . oe(getLink('account/manage')) . '">Mi cuenta</a></li><li><a href="' . oe(getLink('account/logout')) . '">Salir</a></li>'
			: '<li><a href="' . oe(getLink('account/manage')) . '">Entrar</a></li><li><a href="' . oe(getLink('account/create')) . '">Crear cuenta</a></li>';
	}
	return $h;
};
$otmmoHeroe = otmmo_arte('faro-vigilia.png');
?>
<!doctype html>
<html lang="es">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<title><?= oe($otmmoTitulo) ?></title>
	<meta name="description" content="<?= oe(setting('core.meta_description')) ?>">
	<meta name="theme-color" content="#0E1216">
	<link rel="icon" type="image/png" sizes="16x16" href="<?= oe($otmmoTema) ?>/icono/favicon-16.png">
	<link rel="icon" type="image/png" sizes="32x32" href="<?= oe($otmmoTema) ?>/icono/favicon-32.png">
	<link rel="icon" href="<?= oe($otmmoTema) ?>/icono/favicon.ico" sizes="16x16 32x32 48x48">
	<link rel="apple-touch-icon" href="<?= oe($otmmoTema) ?>/icono/apple-touch-icon.png">
	<link rel="manifest" href="<?= oe($otmmoTema) ?>/icono/site.webmanifest">
	<meta property="og:site_name" content="<?= oe($otmmoNombre) ?>">
	<meta property="og:title" content="<?= oe($otmmoTitulo) ?>">
	<meta property="og:description" content="<?= oe(setting('core.meta_description')) ?>">
	<?php if ($otmmoHeroe): ?><meta property="og:image" content="<?= oe($otmmoHeroe) ?>"><?php endif; ?>
	<link rel="preconnect" href="https://fonts.googleapis.com">
	<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
	<link href="https://fonts.googleapis.com/css2?family=Cinzel:wght@500;600;700&amp;family=Geist:wght@400;500;600&amp;display=swap" rel="stylesheet">
	<link rel="stylesheet" href="<?= oe(BASE_URL . $template_path) ?>/style.css?v=10">
	<script>document.documentElement.classList.add('js');window.__otmmoVida=setTimeout(function(){document.documentElement.classList.add('sin-vida');},2500);</script>
	<script src="<?= oe(BASE_URL . $template_path) ?>/vida.js?v=2" defer></script>
	<?php if ($otmmoHeroe && $otmmoEsPortada): ?><link rel="preload" as="image" href="<?= oe($otmmoHeroe) ?>"><?php endif; ?>
	<?= template_place_holder('head_end') ?>
</head>
<body class="<?= $otmmoEsPortada ? 'es-portada' : 'es-interior' ?>">
	<a class="saltar" href="#contenido">Saltar al contenido</a>
	<header class="cab">
		<div class="cab-fila">
			<a class="marca" href="<?= oe(BASE_URL) ?>" aria-label="<?= oe($otmmoNombre) ?>, portada">
				<span class="marca-nombre"><?= oe($otmmoNombre) ?></span>
				<span class="marca-sub">El Último Faro</span>
			</a>
			<nav class="nav" aria-label="Principal"><ul><?= $otmmoEnlacesNav(false) ?></ul></nav>
			<div class="cab-der">
				<a class="cab-estado" href="<?= oe(getLink('en-linea')) ?>"><span class="luz<?= $otmmoArriba ? ' es-arriba' : '' ?>" aria-hidden="true"></span><?php if ($otmmoArriba): ?><span class="cifra"><?= $otmmoEnLinea ?></span> en línea<?php else: ?>Fuera de línea<?php endif; ?></a>
				<a class="cab-cuenta" href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Discord</a>
				<a class="cab-cuenta" href="<?= oe(getLink('account/manage')) ?>"><?= $logged ? 'Mi cuenta' : 'Entrar' ?></a>
				<details class="jugar-menu">
					<summary class="boton boton-pri">Jugar</summary>
					<div class="jugar-menu-panel">
						<a class="jugar-menu-op" href="<?= oe($otmmoCliente) ?>"><span class="fuerte">En el navegador</span><span class="sub">Sin instalar nada</span></a>
						<a class="jugar-menu-op" href="<?= oe($otmmoLauncher['url']) ?>" download><span class="fuerte">Descargar para Windows</span><span class="sub"><?= oe($otmmoLauncherLinea) ?></span></a>
						<a class="jugar-menu-pie" href="<?= oe(getLink('jugar')) ?>">Requisitos y cómo instalar</a>
					</div>
				</details>
				<details class="menu-movil">
					<summary><span class="oculto-visual">Abrir el </span>Menú</summary>
					<nav aria-label="Menú"><ul><?= $otmmoEnlacesNav(true) ?></ul></nav>
				</details>
			</div>
		</div>
	</header>

	<?php if ($otmmoEsPortada): ?>
	<section class="heroe" aria-labelledby="t-heroe">
		<div class="heroe-fondo" aria-hidden="true">
			<div class="heroe-lienzo" data-paralaje="0.28">
				<?php if ($otmmoHeroe): ?><img class="heroe-img" src="<?= oe($otmmoHeroe) ?>" alt="" width="688" height="384" fetchpriority="high"><?php endif; ?>
				<span class="faro-halo"></span>
				<span class="faro-haz"></span>
				<span class="faro-llama"></span>
			</div>
			<div class="heroe-velo"></div>
			<div class="ceniza">
				<?php for ($i = 0; $i < 18; $i++): // Ceniza gris que sube despacio; posiciones fijas, sin azar en cada carga. ?>
				<span style="--x: <?= ($i * 37 + 11) % 100 ?>%; --d: <?= 9 + ($i * 7) % 9 ?>s; --r: -<?= ($i * 13) % 17 ?>s; --s: <?= 1 + $i % 3 ?>; --o: <?= 0.25 + (($i * 5) % 6) / 10 ?>"></span>
				<?php endfor; ?>
			</div>
		</div>
		<div class="heroe-fila">
			<p class="heroe-sobre entra" style="--i: 0"><?= oe(config('otmmo_temporada')) ?><span class="sep" aria-hidden="true"></span>Campaña I<span class="sep" aria-hidden="true"></span>Niveles 1 a 100</p>
			<h1 id="t-heroe" class="heroe-titulo entra" style="--i: 1"><?= oe($otmmoNombre) ?></h1>
			<p class="heroe-sub entra" style="--i: 2">El Último Faro</p>
			<p class="heroe-texto entra" style="--i: 3">Ocho faros se apagaron una noche, más allá del mar. El de Vigilia sigue encendido. Nadie en el puerto sabe muy bien por qué importa tanto, pero todos han notado la ceniza gris.</p>
			<div class="heroe-acciones entra" style="--i: 4">
				<a class="boton boton-pri boton-grande" href="<?= oe($otmmoCliente) ?>">Jugar en el navegador</a>
				<a class="boton boton-sec boton-grande" href="<?= oe($otmmoLauncher['url']) ?>" download>Descargar para Windows</a>
			</div>
			<p class="heroe-nota entra" style="--i: 5"><?= oe($otmmoLauncherLinea) ?> · <a href="<?= oe(getLink('jugar')) ?>#windows">Cómo instalar</a> · <a href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Únete al Discord</a><?php if (!$logged): ?><span class="heroe-nota-cuenta">¿Primera vez? <a href="<?= oe(getLink('account/create')) ?>">Crea tu cuenta</a></span><?php endif; ?></p>
			<dl class="heroe-estado entra" style="--i: 6">
				<div><dt>Mundo</dt><dd class="<?= $otmmoArriba ? 'es-arriba' : '' ?>"><span class="luz" aria-hidden="true"></span><?= $otmmoArriba ? 'En línea' : 'Fuera de línea' ?></dd></div>
				<?php if ($otmmoArriba): ?><div><dt>Jugando ahora</dt><dd class="cifra"><?= $otmmoEnLinea ?></dd></div><?php endif; ?>
				<?php if ($otmmoReinicio): ?><div><dt>Reinicio diario</dt><dd><span class="cifra"><?= oe($otmmoReinicio) ?></span> <span class="tenue">centro de México</span></dd></div><?php endif; ?>
			</dl>
		</div>
		<a class="heroe-bajar" href="#contenido" aria-label="Ir al contenido"><span aria-hidden="true"></span></a>
	</section>
	<?php endif; ?>

	<?php if (!$otmmoEsPortada && $otmmoHeroe): ?><div class="ambiente" aria-hidden="true" style="--arte: url('<?= oe($otmmoHeroe) ?>')"></div><?php endif; ?>
	<div class="portal<?= $otmmoEsPortada ? ' portal-ancho' : ($otmmoEsAncha ? ' portal-pleno' : '') ?>">
		<main id="contenido" class="contenido">
			<?= $content ?>
		</main>

		<?php if (!$otmmoEsPortada && !$otmmoEsAncha): ?>
		<aside class="lateral" aria-label="<?= $otmmoEnWiki ? 'Wiki' : 'El mundo' ?>">
			<?php if ($otmmoEnWiki): ?>
			<nav class="caja" aria-labelledby="t-wiki">
				<header class="caja-cab"><h2 id="t-wiki"><a class="caja-titulo" href="<?= oe(getLink('wiki')) ?>">Wiki</a></h2></header>
				<ul class="caja-menu">
					<?php foreach (['clases' => 'Clases', 'hechizos' => 'Hechizos', 'regiones' => 'Regiones', 'oficios' => 'Oficios', 'dungeons' => 'Dungeons y heroicas', 'raids' => 'Raids', 'monstruos' => 'Monstruos', 'bestiario' => 'Bestiario'] as $k => $t): ?>
					<li><a href="<?= oe(getLink('wiki/' . $k)) ?>"<?= $otmmoActual('wiki/' . $k) ?>><?= oe($t) ?></a></li>
					<?php endforeach; ?>
					<li><a href="<?= oe(getLink('lore')) ?>">Lore</a></li>
					<li><a href="<?= oe(getLink('atlas')) ?>">Atlas</a></li>
				</ul>
			</nav>
			<?php endif; ?>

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

			<?php if (!$otmmoEnCuenta && !$otmmoEnWiki): ?>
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

			<?php if (!$otmmoEnWiki): ?>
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
			<?php endif; ?>
		</aside>
		<?php endif; ?>
	</div>

	<footer class="pie">
		<div class="pie-fila">
			<div class="pie-marca">
				<a class="marca" href="<?= oe(BASE_URL) ?>"><span class="marca-nombre"><?= oe($otmmoNombre) ?></span><span class="marca-sub">El Último Faro</span></a>
				<p class="tenue">Un MMORPG de grupo, en el navegador o en Windows. <?= oe(config('otmmo_temporada')) ?>, Campaña I.</p>
				<div class="pie-acciones">
					<a class="boton boton-pri" href="<?= oe($otmmoCliente) ?>">Jugar en el navegador</a>
					<a class="boton boton-sec" href="<?= oe($otmmoLauncher['url']) ?>" download>Descargar para Windows</a>
				</div>
			</div>
			<nav class="pie-columnas" aria-label="Pie">
				<div><h2>El juego</h2><ul>
					<li><a href="<?= oe(getLink('jugar')) ?>">Jugar y descargar</a></li>
					<li><a href="<?= oe($otmmoLauncher['url']) ?>" download>Descargar para Windows</a></li>
					<li><a href="<?= oe(getLink('wiki')) ?>">Wiki</a></li>
					<li><a href="<?= oe(getLink('lore')) ?>">Lore</a></li>
					<li><a href="<?= oe(getLink('atlas')) ?>">Atlas</a></li>
				</ul></div>
				<div><h2>Comunidad</h2><ul>
					<li><a href="<?= oe(getLink('clasificacion')) ?>">Clasificación</a></li>
					<li><a href="<?= oe(getLink('personajes')) ?>">Personajes</a></li>
					<li><a href="<?= oe(getLink('gremios')) ?>">Gremios</a></li>
					<li><a href="<?= oe(getLink('casas')) ?>">Casas</a></li>
					<li><a href="<?= oe(getLink('galeria')) ?>">Galería</a></li>
					<li><a href="<?= oe(getLink('en-linea')) ?>">En línea</a></li>
					<li><a href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Discord</a></li>
				</ul></div>
				<div><h2>Novedades</h2><ul>
					<li><a href="<?= oe(getLink('novedades')) ?>">Noticias</a></li>
					<li><a href="<?= oe(getLink('cambios')) ?>">Cambios</a></li>
					<li><a href="<?= oe(getLink('roadmap')) ?>">Roadmap</a></li>
					<li><a href="<?= oe(getLink('creditos')) ?>">Créditos</a></li>
					<li><a href="<?= oe(getLink('terminos')) ?>">Términos</a></li>
					<li><a href="<?= oe(getLink('privacidad')) ?>">Privacidad</a></li>
				</ul></div>
			</nav>
		</div>
	</footer>
	<?= template_place_holder('body_end') ?>
</body>
</html>
