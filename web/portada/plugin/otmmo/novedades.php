<?php
/**
 * Noticias (rutas novedades, novedades/{id} y las de MyAAC news, news/archive). Fuente: myaac_news. Las publica el bot de
 * Discord desde #novedades (tools/bot/noticias.js: título, cuerpo, extracto e imágenes servidas desde /images/noticias/);
 * las dos primeras, de antes del bot, vienen del panel de MyAAC.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$id = isset($id) ? (int)$id : 0;
if ($id > 0) {
	$st = $db->prepare('SELECT `id`, `title`, `body`, `date`, `article_text`, `article_image` FROM `myaac_news` WHERE `id` = ? AND `type` = 1 AND `hide` = 0');
	$st->execute([$id]);
	$n = $st->fetch(PDO::FETCH_ASSOC);
	if (!$n) {
		otmmo_no_encontrado('Esa noticia no existe o ya no está publicada.');
		return;
	}
	$title = $n['title'];
	$img = otmmo_noticia_imagen($n);
	?>
<article class="novedad-sola">
	<header class="cab-pagina">
		<p class="miga"><a href="<?= oe(getLink('novedades')) ?>">Noticias</a></p>
		<h1><?= oe($n['title']) ?></h1>
		<p class="bajada"><time datetime="<?= date('c', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time></p>
	</header>
	<?php if ($img): ?>
	<figure class="novedad-imagen novedad-imagen-pri"><img src="<?= oe($img) ?>" alt="<?= oe($n['title']) ?>"></figure>
	<?php endif; ?>
	<div class="prosa prosa-noticia"><?= $n['body'] /* HTML del bot (escapado allí) o del staff desde el panel de MyAAC */ ?></div>
	<p class="novedad-volver"><a class="enlace-flecha enlace-atras" href="<?= oe(getLink('novedades')) ?>">Todas las noticias</a></p>
</article>
	<?php
	return;
}

$title = 'Noticias';
$lista = $db->query('SELECT `id`, `title`, `body`, `date`, `article_text`, `article_image` FROM `myaac_news` WHERE `type` = 1 AND `hide` = 0 ORDER BY `date` DESC, `id` DESC LIMIT 100')
	->fetchAll(PDO::FETCH_ASSOC);
?>
<?php otmmo_cabecera('Noticias', 'Lo nuevo en el juego, de lo más reciente a lo más antiguo. Se publican a la vez aquí y en el Discord.', otmmo_arte('faro-vigilia.png')); ?>
<p class="nota"><a class="boton boton-sec" href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Únete al Discord</a> para recibirlas al momento y hablar con el equipo.</p>
<nav class="pestanas" aria-label="Noticias">
	<a href="<?= oe(getLink('novedades')) ?>" aria-current="page">Noticias</a>
	<a href="<?= oe(getLink('cambios')) ?>">Registro de cambios</a>
</nav>
<?php if (!$lista): ?>
<p class="vacio">Todavía no hay noticias publicadas.</p>
<?php else: ?>
<ol class="lista-novedades">
	<?php foreach ($lista as $n): $img = otmmo_noticia_miniatura($n); $url = getLink('novedades/' . (int)$n['id']); ?>
	<li class="novedad<?= $img ? ' con-imagen' : '' ?>">
		<?php if ($img): ?><a class="novedad-miniatura" href="<?= oe($url) ?>" tabindex="-1" aria-hidden="true"><img src="<?= oe($img) ?>" alt="" loading="lazy"></a><?php endif; ?>
		<div class="novedad-texto">
			<time class="novedad-fecha" datetime="<?= date('Y-m-d', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time>
			<h2 class="novedad-titulo"><a href="<?= oe($url) ?>"><?= oe($n['title']) ?></a></h2>
			<p class="novedad-extracto"><?= oe(otmmo_noticia_extracto($n)) ?></p>
		</div>
	</li>
	<?php endforeach; ?>
</ol>
<?php endif; ?>
