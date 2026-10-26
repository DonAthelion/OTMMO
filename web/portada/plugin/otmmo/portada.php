<?php
/**
 * Portada (ruta «/»). La ilustración del faro y la llamada a jugar las pinta el tema ($otmmoPortada = true); aquí van
 * las noticias, las clases, el camino de las regiones y los últimos logros. Cifras de wiki.json (datos del servidor).
 * El estado del mundo, la cuenta y el top van en la columna lateral del tema, igual en todas las páginas.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = '';
$otmmoPortada = true;
$w = otmmo_wiki();

$novedades = $db->query('SELECT `id`, `title`, `body`, `date` FROM `myaac_news` WHERE `type` = 1 AND `hide` = 0 ORDER BY `date` DESC LIMIT 3')
	->fetchAll(PDO::FETCH_ASSOC);

$logrosInfo = otmmo_logros_info();
$logros = [];
if ($logrosInfo && $db->hasTable('otmmo_logros')) {
	$logros = $db->query('SELECT `l`.`logro`, `l`.`fecha`, `p`.`name` FROM `otmmo_logros` `l` JOIN `players` `p` ON `p`.`id` = `l`.`player_id`'
		. ' WHERE ' . otmmo_filtro_clasificacion() . ' ORDER BY `l`.`fecha` DESC LIMIT 6')->fetchAll(PDO::FETCH_ASSOC);
}
$clases = otmmo_clases();
$ramas = [];
foreach ($w['clases'] as $c) {
	$ramas[$c['clave']] = $c['ramas'];
}
$nDungeons = count($w['dungeons']);
$nHeroicas = count(array_filter($w['dungeons'], fn($d) => $d['heroica']));
?>
<section class="pilares" aria-labelledby="t-pilares">
	<h2 id="t-pilares" class="titulo-seccion">Un MMORPG de grupo, en el navegador</h2>
	<div class="pilares-fila">
		<p class="pilares-lema">Cinco clases que se necesitan entre sí. Forma grupo con un tanque, un sanador y dos de daño, y baja a sitios donde un error se paga caro.</p>
		<dl class="pilares-datos">
			<div><dt class="cifra"><?= count($w['regiones']) ?></dt><dd>regiones del nivel 1 al 100, de los bosques de Vigilia al Umbral de Brasa</dd></div>
			<div><dt class="cifra"><?= $nDungeons ?></dt><dd>dungeons para grupos de 4, con buscador de grupo y botín a dados<?= $nHeroicas ? '; las ' . $nHeroicas . ' tienen versión heroica' : '' ?></dd></div>
			<div><dt class="cifra">0</dt><dd>pagos: sin tienda, sin puntos y sin ventajas de pago</dd></div>
		</dl>
	</div>
</section>

<section class="bloque" aria-labelledby="t-novedades">
	<header class="bloque-cab">
		<h2 id="t-novedades">Noticias</h2>
		<a class="bloque-mas" href="<?= oe(getLink('novedades')) ?>">Todas</a>
	</header>
	<?php if (!$novedades): ?>
	<p class="vacio">Todavía no hay noticias publicadas.</p>
	<?php else: ?>
	<ol class="lista-novedades">
		<?php foreach ($novedades as $k => $n): ?>
		<li class="novedad<?= $k === 0 ? ' novedad-destacada' : '' ?>">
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
		<a class="bloque-mas" href="<?= oe(getLink('wiki/clases')) ?>">Ver en la wiki</a>
	</header>
	<div class="selector-clases">
		<?php $primera = true; foreach ($clases as $clave => $c): ?>
		<input class="oculto-visual" type="radio" name="clase-portada" id="cp-<?= oe($clave) ?>"<?= $primera ? ' checked' : '' ?>>
		<?php $primera = false; endforeach; ?>
		<div class="selector-pestanas" role="presentation">
			<?php foreach ($clases as $clave => $c): ?>
			<label for="cp-<?= oe($clave) ?>" class="selector-pestana" data-clase="<?= oe($clave) ?>">
				<?php if ($r = otmmo_arte('clase-' . $clave . '.png')): ?><img src="<?= oe($r) ?>" alt="" width="48" height="48" loading="lazy"><?php endif; ?>
				<span><?= oe($c['nombre']) ?></span>
			</label>
			<?php endforeach; ?>
		</div>
		<?php foreach ($clases as $clave => $c): ?>
		<article class="selector-panel" data-clase="<?= oe($clave) ?>">
			<?php if ($r = otmmo_arte('clase-' . $clave . '.png')): ?><img class="retrato retrato-grande" src="<?= oe($r) ?>" alt="Retrato de <?= oe($c['nombre']) ?>" width="160" height="160" loading="lazy"><?php endif; ?>
			<div>
				<h3><?= oe($c['nombre']) ?></h3>
				<p class="tenue"><?= oe($c['rol']) ?></p>
				<p class="selector-texto"><?= oe($c['texto']) ?></p>
				<?php if (!empty($ramas[$clave])): ?>
				<p class="selector-ramas"><span class="tenue">Ramas:</span> <?= oe(implode(' · ', array_map(fn($r) => $r['nombre'], $ramas[$clave]))) ?></p>
				<?php endif; ?>
				<p class="selector-cifras"><span class="cifra vida"><?= (int)$c['vida'] ?></span> vida <span class="cifra mana"><?= (int)$c['mana'] ?></span> maná <span class="tenue">a nivel 1</span></p>
				<p><a href="<?= oe(getLink('wiki/clases/' . $clave)) ?>">Hechizos y talentos del <?= oe($c['nombre']) ?></a></p>
			</div>
		</article>
		<?php endforeach; ?>
	</div>
</section>

<section class="bloque" aria-labelledby="t-camino">
	<header class="bloque-cab">
		<h2 id="t-camino">El camino al Umbral</h2>
		<a class="bloque-mas" href="<?= oe(getLink('wiki/regiones')) ?>">Todas las regiones</a>
	</header>
	<ol class="camino">
		<?php foreach ($w['regiones'] as $n => $r): $arte = otmmo_arte('region-' . otmmo_slug($r['nombre']) . '.png'); ?>
		<li>
			<a href="<?= oe(getLink('wiki/regiones') . '#' . otmmo_slug($r['nombre'])) ?>">
				<?php if ($arte): ?><img src="<?= oe($arte) ?>" alt="" width="160" height="90" loading="lazy"><?php endif; ?>
				<span class="camino-nivel cifra"><?= oe(otmmo_rango_nivel($r['nivel'])) ?></span>
				<span class="camino-nombre"><?= oe($r['nombre']) ?></span>
			</a>
		</li>
		<?php endforeach; ?>
	</ol>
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
