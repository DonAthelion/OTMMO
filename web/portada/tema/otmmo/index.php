<?php
/**
 * Tema «otmmo» de la portada de VALDREN (26-oct-2026): fantasía oscura ilustrada. Cabecera con navegación principal,
 * portada con la ilustración del Último Faro a sangre (PixelLab, ver CREDITOS.md), títulos en Cinzel y texto en Geist.
 * Las páginas interiores van en dos columnas: contenido y una columna con el mundo, la cuenta y el top (en la wiki, el
 * índice de la wiki). Una columna por debajo de 1100 px. Las páginas las pintan plugins/otmmo/*.php.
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
	['wiki', 'Wiki', ['wiki']],
	['lore', 'Lore', ['lore']],
	['clasificacion', 'Clasificación', ['clasificacion', 'highscores']],
	['personajes', 'Personajes', ['personajes', 'characters']],
	['gremios', 'Gremios', ['gremios', 'guilds']],
];
$otmmoEnlacesNav = function (bool $extra) use ($otmmoNav, $otmmoActual, $logged, $otmmoReglas): string {
	$h = '';
	foreach ($otmmoNav as [$ruta, $texto, $prefijos]) {
		$h .= '<li><a href="' . oe(getLink($ruta)) . '"' . $otmmoActual(...$prefijos) . '>' . oe($texto) . '</a></li>';
	}
	if ($extra) {
		$h .= '<li><a href="' . oe(getLink('en-linea')) . '"' . $otmmoActual('en-linea') . '>En línea</a></li>';
		$h .= '<li><a href="' . oe(getLink('jugar')) . '"' . $otmmoActual('jugar') . '>Jugar y descargas</a></li>';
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
	<link rel="preconnect" href="https://fonts.googleapis.com">
	<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
	<link href="https://fonts.googleapis.com/css2?family=Cinzel:wght@500;600;700&amp;family=Geist:wght@400;500;600&amp;family=Geist+Mono:wght@400;500&amp;display=swap" rel="stylesheet">
	<link rel="stylesheet" href="<?= oe(BASE_URL . $template_path) ?>/style.css?v=3">
	<?php if ($otmmoHeroe): ?><link rel="preload" as="image" href="<?= oe($otmmoHeroe) ?>"><?php endif; ?>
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
				<a class="cab-cuenta" href="<?= oe(getLink('account/manage')) ?>"><?= $logged ? 'Mi cuenta' : 'Entrar' ?></a>
				<a class="boton boton-pri" href="<?= oe($otmmoCliente) ?>">Jugar</a>
				<details class="menu-movil">
					<summary><span class="oculto-visual">Abrir el </span>Menú</summary>
					<nav aria-label="Menú"><ul><?= $otmmoEnlacesNav(true) ?></ul></nav>
				</details>
			</div>
		</div>
	</header>

	<?php if ($otmmoEsPortada): ?>
	<section class="heroe" aria-labelledby="t-heroe"<?= $otmmoHeroe ? ' style="--arte: url(\'' . oe($otmmoHeroe) . '\')"' : '' ?>>
		<div class="heroe-fila">
			<p class="heroe-sobre"><?= oe(config('otmmo_temporada')) ?> · Campaña I · niveles 1 a 100</p>
			<h1 id="t-heroe" class="heroe-titulo"><?= oe($otmmoNombre) ?></h1>
			<p class="heroe-sub">El Último Faro</p>
			<p class="heroe-texto">Ocho faros se apagaron una noche, más allá del mar. El de Vigilia sigue encendido. Nadie en el puerto sabe muy bien por qué importa tanto, pero todos han notado la ceniza gris.</p>
			<div class="heroe-acciones">
				<a class="boton boton-pri boton-grande" href="<?= oe($otmmoCliente) ?>">Jugar en el navegador</a>
				<?php if (!$logged): ?><a class="boton boton-sec boton-grande" href="<?= oe(getLink('account/create')) ?>">Crear cuenta</a><?php else: ?><a class="boton boton-sec boton-grande" href="<?= oe(getLink('account/manage')) ?>">Mi cuenta</a><?php endif; ?>
			</div>
			<p class="heroe-estado"><span class="luz<?= $otmmoArriba ? ' es-arriba' : '' ?>" aria-hidden="true"></span><?= $otmmoArriba ? 'Mundo en línea' : 'Mundo fuera de línea' ?><?php if ($otmmoArriba): ?> · <span class="cifra"><?= $otmmoEnLinea ?></span> jugando<?php endif; ?><?php if ($otmmoReinicio): ?> · reinicio diario <span class="cifra"><?= oe($otmmoReinicio) ?></span> (centro de México)<?php endif; ?> · gratis, sin tienda</p>
		</div>
	</section>
	<?php endif; ?>

	<div class="portal">
		<main id="contenido" class="contenido">
			<?= $content ?>
		</main>

		<aside class="lateral" aria-label="<?= $otmmoEnWiki ? 'Wiki' : 'El mundo' ?>">
			<?php if ($otmmoEnWiki): ?>
			<nav class="caja" aria-labelledby="t-wiki">
				<header class="caja-cab"><h2 id="t-wiki"><a class="caja-titulo" href="<?= oe(getLink('wiki')) ?>">Wiki</a></h2></header>
				<ul class="caja-menu">
					<?php foreach (['clases' => 'Clases', 'hechizos' => 'Hechizos', 'regiones' => 'Regiones', 'dungeons' => 'Dungeons y heroicas', 'raids' => 'Raids', 'monstruos' => 'Monstruos'] as $k => $t): ?>
					<li><a href="<?= oe(getLink('wiki/' . $k)) ?>"<?= $otmmoActual('wiki/' . $k) ?>><?= oe($t) ?></a></li>
					<?php endforeach; ?>
					<li><a href="<?= oe(getLink('lore')) ?>">Lore</a></li>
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
	</div>

	<footer class="pie">
		<div class="pie-fila">
			<div class="pie-marca">
				<span class="marca-nombre"><?= oe($otmmoNombre) ?></span>
				<p class="tenue">En desarrollo. Gratis: sin pagos, sin tienda y sin ventajas de pago.</p>
			</div>
			<ul class="pie-enlaces">
				<li><a href="<?= oe(getLink('jugar')) ?>">Jugar y descargas</a></li>
				<li><a href="<?= oe(getLink('cambios')) ?>">Cambios</a></li>
				<li><a href="<?= oe(getLink('en-linea')) ?>">En línea</a></li>
				<li><a href="<?= oe(getLink('creditos')) ?>">Créditos</a></li>
			</ul>
		</div>
	</footer>
	<?= template_place_holder('body_end') ?>
</body>
</html>
