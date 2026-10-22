<?php
/**
 * Portada (ruta «/»): novedades como contenido principal, las clases y los últimos logros. El estado del mundo, la cuenta
 * y el top van en la columna lateral del tema (tema/otmmo/index.php), igual en todas las páginas.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = '';

$novedades = $db->query('SELECT `id`, `title`, `body`, `date` FROM `myaac_news` WHERE `type` = 1 AND `hide` = 0 ORDER BY `date` DESC LIMIT 4')
	->fetchAll(PDO::FETCH_ASSOC);

$logrosInfo = otmmo_logros_info();
$logros = [];
if ($logrosInfo && $db->hasTable('otmmo_logros')) {
	$logros = $db->query('SELECT `l`.`logro`, `l`.`fecha`, `p`.`name` FROM `otmmo_logros` `l` JOIN `players` `p` ON `p`.`id` = `l`.`player_id`'
		. ' WHERE ' . otmmo_filtro_clasificacion() . ' ORDER BY `l`.`fecha` DESC LIMIT 6')->fetchAll(PDO::FETCH_ASSOC);
}
?>
<section class="intro" aria-labelledby="t-intro">
	<div class="intro-texto">
		<h1 id="t-intro">Fantasía oscura por clases, en el navegador</h1>
		<p>Forma grupo con tanque, sanador y daño, y baja a cuevas donde un error se paga caro. Sin descargas y sin pagos.</p>
	</div>
	<div class="intro-acciones">
		<a class="boton boton-pri" href="<?= oe(config('otmmo_url_cliente')) ?>">Jugar ahora</a>
		<?php if (!$logged): ?>
		<a class="boton boton-sec" href="<?= oe(getLink('account/create')) ?>">Crear cuenta</a>
		<?php endif; ?>
	</div>
</section>

<section class="bloque" aria-labelledby="t-novedades">
	<header class="bloque-cab">
		<h2 id="t-novedades">Novedades</h2>
		<a class="bloque-mas" href="<?= oe(getLink('novedades')) ?>">Archivo</a>
	</header>
	<?php if (!$novedades): ?>
	<p class="vacio">Todavía no hay novedades publicadas.</p>
	<?php else: ?>
	<ol class="lista-novedades">
		<?php foreach ($novedades as $n): ?>
		<li class="novedad">
			<time class="novedad-fecha cifra" datetime="<?= date('Y-m-d', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time>
			<div>
				<h3 class="novedad-titulo"><a href="<?= oe(getLink('novedades/' . (int)$n['id'])) ?>"><?= oe($n['title']) ?></a></h3>
				<div class="prosa"><?= $n['body'] /* HTML escrito por el staff desde el panel de MyAAC */ ?></div>
			</div>
		</li>
		<?php endforeach; ?>
	</ol>
	<?php endif; ?>
</section>

<section class="bloque" aria-labelledby="t-clases">
	<header class="bloque-cab">
		<h2 id="t-clases">Clases</h2>
		<span class="bloque-nota">Vida y maná a nivel 1</span>
	</header>
	<table class="tabla tabla-clases">
		<thead><tr><th scope="col">Clase</th><th scope="col" class="col-texto">Cómo juega</th><th scope="col" class="num">Vida</th><th scope="col" class="num">Maná</th></tr></thead>
		<tbody>
		<?php foreach (otmmo_clases() as $clave => $c): ?>
			<tr>
				<th scope="row"><a href="<?= oe(getLink('clasificacion') . '?clase=' . $clave) ?>"><?= oe($c['nombre']) ?></a><span class="sub"><?= oe($c['rol']) ?></span></th>
				<td class="col-texto tenue"><?= oe($c['texto']) ?></td>
				<td class="num cifra vida"><?= $c['vida'] ?></td>
				<td class="num cifra mana"><?= $c['mana'] ?></td>
			</tr>
		<?php endforeach; ?>
		</tbody>
	</table>
</section>

<section class="bloque" aria-labelledby="t-logros">
	<header class="bloque-cab">
		<h2 id="t-logros">Últimos logros</h2>
	</header>
	<?php if (!$logros): ?>
	<p class="vacio">Nadie ha conseguido un logro todavía.</p>
	<?php else: ?>
	<ol class="filas">
		<?php foreach ($logros as $l): $info = $logrosInfo[$l['logro']] ?? ['nombre' => $l['logro'], 'titulo' => '']; ?>
		<li class="fila-logro">
			<span class="fila-quien"><?= otmmo_enlace_personaje($l['name']) ?></span>
			<span class="fila-que"><?= oe($info['nombre']) ?><?php if ($info['titulo'] !== ''): ?> <span class="tenue">· título «<?= oe($info['titulo']) ?>»</span><?php endif; ?></span>
			<time class="fila-cuando cifra" datetime="<?= date('c', (int)$l['fecha']) ?>"><?= otmmo_hace((int)$l['fecha']) ?></time>
		</li>
		<?php endforeach; ?>
	</ol>
	<?php endif; ?>
</section>
