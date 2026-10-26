<?php
/** Archivo de novedades (rutas novedades, novedades/{id} y las de MyAAC news, news/archive): lo publicado desde el panel. */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$id = isset($id) ? (int)$id : 0;
if ($id > 0) {
	$st = $db->prepare('SELECT `id`, `title`, `body`, `date` FROM `myaac_news` WHERE `id` = ? AND `type` = 1 AND `hide` = 0');
	$st->execute([$id]);
	$n = $st->fetch(PDO::FETCH_ASSOC);
	if (!$n) {
		otmmo_no_encontrado('Esa novedad no existe o ya no está publicada.');
		return;
	}
	$title = $n['title'];
	?>
<article class="novedad novedad-sola">
	<header class="cab-pagina">
		<p class="miga"><a href="<?= oe(getLink('novedades')) ?>">Noticias</a></p>
		<h1><?= oe($n['title']) ?></h1>
		<p class="bajada"><time class="cifra" datetime="<?= date('c', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time></p>
	</header>
	<div class="prosa"><?= $n['body'] /* HTML escrito por el staff desde el panel de MyAAC */ ?></div>
</article>
	<?php
	return;
}

$title = 'Noticias';
$lista = $db->query('SELECT `id`, `title`, `body`, `date` FROM `myaac_news` WHERE `type` = 1 AND `hide` = 0 ORDER BY `date` DESC LIMIT 100')
	->fetchAll(PDO::FETCH_ASSOC);
?>
<?php otmmo_cabecera('Noticias', 'Lo nuevo en el juego, de lo más reciente a lo más antiguo.', otmmo_arte('faro-vigilia.png')); ?>
<nav class="pestanas" aria-label="Noticias">
	<a href="<?= oe(getLink('novedades')) ?>" aria-current="page">Noticias</a>
	<a href="<?= oe(getLink('cambios')) ?>">Registro de cambios</a>
</nav>
<?php if (!$lista): ?>
<p class="vacio">Todavía no hay noticias publicadas.</p>
<?php else: ?>
<ol class="lista-novedades">
	<?php foreach ($lista as $n): ?>
	<li class="novedad">
		<time class="novedad-fecha cifra" datetime="<?= date('Y-m-d', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time>
		<div>
			<h2 class="novedad-titulo"><a href="<?= oe(getLink('novedades/' . (int)$n['id'])) ?>"><?= oe($n['title']) ?></a></h2>
			<div class="prosa"><?= $n['body'] ?></div>
		</div>
	</li>
	<?php endforeach; ?>
</ol>
<?php endif; ?>
