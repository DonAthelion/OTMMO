<?php
/**
 * Portada (ruta «/»). La ilustración del faro y la llamada a jugar las pinta el tema ($otmmoPortada = true); aquí van
 * las noticias, las clases, el camino de las regiones y los últimos logros. Cifras de wiki.json (datos del servidor).
 * La portada va a todo el ancho (sin la columna lateral del tema): el top de niveles sale aquí, en «Crónica».
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = '';
$otmmoPortada = true;
$w = otmmo_wiki();

$novedades = $db->query('SELECT `id`, `title`, `body`, `date`, `article_text`, `article_image` FROM `myaac_news` WHERE `type` = 1 AND `hide` = 0 ORDER BY `date` DESC, `id` DESC LIMIT 4')
	->fetchAll(PDO::FETCH_ASSOC);

// La destacada es la más reciente que tiene imagen (las que no tienen quedan en la columna, en su orden).
foreach ($novedades as $k => $n) {
	if (otmmo_noticia_imagen($n)) {
		array_unshift($novedades, ...array_splice($novedades, $k, 1));
		break;
	}
}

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
$top = $db->query('SELECT `p`.`name`, `p`.`level`, `p`.`vocation` FROM `players` `p` WHERE ' . otmmo_filtro_clasificacion()
	. ' ORDER BY `p`.`level` DESC, `p`.`experience` DESC LIMIT 5')->fetchAll(PDO::FETCH_ASSOC);
$cliente = (string)config('otmmo_url_cliente');
$launcher = otmmo_launcher();
// Foto de la semana (galeria-lib.php): la más votada de las publicadas en 7 días; si no hay, la última publicada.
require_once __DIR__ . '/galeria-lib.php';
$fotoSemana = otmmo_foto_semana();
$fotoRotulo = 'Foto de la semana';
if (!$fotoSemana && otmmo_fotos_hay()) {
	$fotoSemana = otmmo_fotos_lista('recientes')[0][0] ?? null;
	$fotoRotulo = 'Última foto de la galería';
}
?>
<section class="pilares revela" aria-labelledby="t-pilares">
	<div class="pilares-texto">
		<p class="antetitulo">Cooperativo por clases y roles</p>
		<h2 id="t-pilares" class="titulo-seccion">Un MMORPG para jugar en grupo</h2>
		<p class="pilares-lema">Siete clases que se necesitan entre sí. Forma grupo con un tanque, un sanador y dos de daño, y baja a sitios donde un error se paga caro. En el navegador o en Windows, con la misma cuenta.</p>
	</div>
	<ul class="rumbos">
		<li><a href="<?= oe(getLink('wiki/regiones')) ?>"><span class="rumbo-cifra cifra"><?= count($w['regiones']) ?></span><span class="rumbo-nombre">Regiones</span><span class="rumbo-texto">Del nivel 1 al 100, de los bosques de Vigilia al Umbral de Brasa.</span></a></li>
		<li><a href="<?= oe(getLink('wiki/dungeons')) ?>"><span class="rumbo-cifra cifra"><?= $nDungeons ?></span><span class="rumbo-nombre">Dungeons</span><span class="rumbo-texto">Para grupos de 4, con buscador de grupo y botín a dados<?= $nHeroicas ? '; ' . ($nHeroicas === $nDungeons ? 'todas' : $nHeroicas) . ' con versión heroica' : '' ?>.</span></a></li>
		<li><a href="<?= oe(getLink('wiki/clases')) ?>"><span class="rumbo-cifra cifra"><?= count($clases) ?></span><span class="rumbo-nombre">Clases</span><span class="rumbo-texto">Guardián, Druida, Hechicero, Cazador, Brujo, Bardo y Gunslinger, con ramas de talento en cada una.</span></a></li>
	</ul>
</section>

<section class="bloque bloque-clases revela" aria-labelledby="t-clases">
	<header class="bloque-cab">
		<div><p class="antetitulo">Elige tu papel</p><h2 id="t-clases">Clases</h2></div>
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
			<div class="selector-retrato">
				<?php if ($r = otmmo_arte('clase-' . $clave . '.png')): ?><img class="retrato retrato-grande" src="<?= oe($r) ?>" alt="Retrato de <?= oe($c['nombre']) ?>" width="224" height="224" loading="lazy"><?php endif; ?>
			</div>
			<div class="selector-info">
				<p class="selector-rol"><?= oe($c['rol']) ?></p>
				<h3><?= oe($c['nombre']) ?></h3>
				<p class="selector-texto"><?= oe($c['texto']) ?></p>
				<dl class="selector-datos">
					<div><dt>Vida a nivel 1</dt><dd class="cifra vida"><?= (int)$c['vida'] ?></dd></div>
					<div><dt>Maná a nivel 1</dt><dd class="cifra mana"><?= (int)$c['mana'] ?></dd></div>
					<?php if (!empty($ramas[$clave])): ?>
					<div class="selector-ramas"><dt>Ramas de talento</dt><dd><?= oe(implode(' · ', array_map(fn($r) => $r['nombre'], $ramas[$clave]))) ?></dd></div>
					<?php endif; ?>
				</dl>
				<p><a class="enlace-flecha" href="<?= oe(getLink('wiki/clases/' . $clave)) ?>">Hechizos y talentos del <?= oe($c['nombre']) ?></a></p>
			</div>
		</article>
		<?php endforeach; ?>
	</div>
</section>

<section class="bloque bloque-camino revela" aria-labelledby="t-camino">
	<header class="bloque-cab">
		<div><p class="antetitulo">Del nivel 1 al 100</p><h2 id="t-camino">El camino al Umbral</h2></div>
		<a class="bloque-mas" href="<?= oe(getLink('wiki/regiones')) ?>">Todas las regiones</a>
	</header>
	<ol class="camino">
		<?php foreach ($w['regiones'] as $n => $r): $arte = otmmo_arte('region-' . otmmo_slug($r['nombre']) . '.png'); ?>
		<li style="--i: <?= $n % 5 ?>">
			<a href="<?= oe(getLink('wiki/regiones') . '#' . otmmo_slug($r['nombre'])) ?>">
				<span class="camino-marco"><?php if ($arte): ?><img src="<?= oe($arte) ?>" alt="" width="320" height="180" loading="lazy"><?php endif; ?></span>
				<span class="camino-pie">
					<span class="camino-paso cifra"><?= str_pad((string)($n + 1), 2, '0', STR_PAD_LEFT) ?></span>
					<span class="camino-nombre"><?= oe($r['nombre']) ?></span>
					<span class="camino-nivel cifra">Nivel <?= oe(otmmo_rango_nivel($r['nivel'])) ?></span>
				</span>
			</a>
		</li>
		<?php endforeach; ?>
	</ol>
</section>

<section class="bloque bloque-novedades revela" aria-labelledby="t-novedades">
	<header class="bloque-cab">
		<div><p class="antetitulo">Desde Vigilia</p><h2 id="t-novedades">Noticias</h2></div>
		<a class="bloque-mas" href="<?= oe(getLink('novedades')) ?>">Todas las noticias</a>
	</header>
	<?php if (!$novedades): ?>
	<p class="vacio">Todavía no hay noticias publicadas.</p>
	<?php else: ?>
	<ol class="lista-novedades lista-novedades-portada">
		<?php foreach ($novedades as $k => $n): $img = otmmo_noticia_miniatura($n); $url = getLink('novedades/' . (int)$n['id']); ?>
		<li class="novedad<?= $k === 0 ? ' novedad-destacada' : '' ?><?= $img ? ' con-imagen' : '' ?>">
			<?php if ($img): ?><a class="novedad-miniatura" href="<?= oe($url) ?>" tabindex="-1" aria-hidden="true"><img src="<?= oe($img) ?>" alt="" loading="lazy"></a><?php endif; ?>
			<div class="novedad-texto">
				<time class="novedad-fecha" datetime="<?= date('Y-m-d', (int)$n['date']) ?>"><?= otmmo_fecha((int)$n['date']) ?></time>
				<h3 class="novedad-titulo"><a href="<?= oe($url) ?>"><?= oe($n['title']) ?></a></h3>
				<p class="novedad-extracto"><?= oe(otmmo_noticia_extracto($n, $k === 0 ? 240 : 120)) ?></p>
			</div>
		</li>
		<?php endforeach; ?>
	</ol>
	<?php endif; ?>
</section>

<?php if ($fotoSemana): $urlFoto = getLink('galeria/' . (int)$fotoSemana['id']); ?>
<section class="bloque bloque-foto revela" aria-labelledby="t-foto">
	<header class="bloque-cab">
		<div><p class="antetitulo">Galería</p><h2 id="t-foto"><?= oe($fotoRotulo) ?></h2></div>
		<a class="bloque-mas" href="<?= oe(getLink('galeria')) ?>">Toda la galería</a>
	</header>
	<div class="foto-semana">
		<a class="foto-semana-img" href="<?= oe($urlFoto) ?>" tabindex="-1" aria-hidden="true"><img src="<?= oe(otmmo_foto_url($fotoSemana)) ?>" alt="" loading="lazy" width="<?= (int)$fotoSemana['ancho'] ?>" height="<?= (int)$fotoSemana['alto'] ?>"></a>
		<div class="foto-semana-texto">
			<h3><a href="<?= oe($urlFoto) ?>"><?= oe(otmmo_foto_titulo($fotoSemana)) ?></a></h3>
			<p class="ga-autor">Foto de <?= otmmo_foto_autor($fotoSemana) ?></p>
			<p class="foto-semana-votos cifra"><?= otmmo_votos_texto((int)$fotoSemana['votos']) ?></p>
			<p class="tenue">Hecha en el juego y colgada en su casa. Haz la tuya con <kbd>Ctrl</kbd> + <kbd>Mayús</kbd> + <kbd>S</kbd> y vota las de los demás.</p>
			<a class="boton boton-sec" href="<?= oe($urlFoto) ?>">Ver y votar</a>
		</div>
	</div>
</section>
<?php endif; ?>

<section class="bloque bloque-cronica revela" aria-labelledby="t-cronica">
	<header class="bloque-cab">
		<div><p class="antetitulo">Lo que pasa en el mundo</p><h2 id="t-cronica">Crónica</h2></div>
		<a class="bloque-mas" href="<?= oe(getLink('en-linea')) ?>">Quién está en línea</a>
	</header>
	<div class="cronica">
		<section aria-labelledby="t-logros">
			<h3 id="t-logros" class="cronica-titulo">Últimos logros</h3>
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
		<section aria-labelledby="t-top">
			<h3 id="t-top" class="cronica-titulo">Mejores niveles <a class="bloque-mas" href="<?= oe(getLink('clasificacion')) ?>">Clasificación</a></h3>
			<?php if (!$top): ?>
			<p class="vacio">Aún no hay nadie en la clasificación.</p>
			<?php else: ?>
			<ol class="top top-portada">
				<?php foreach ($top as $i => $p): ?>
				<li<?= $i < 3 ? ' class="es-podio"' : '' ?>>
					<span class="cifra top-puesto"><?= $i + 1 ?></span>
					<span class="top-nombre"><?= otmmo_enlace_personaje($p['name']) ?><span class="sub"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></span></span>
					<span class="cifra fuerte"><?= (int)$p['level'] ?></span>
				</li>
				<?php endforeach; ?>
			</ol>
			<?php endif; ?>
		</section>
	</div>
</section>

<section class="cierre revela" aria-labelledby="t-cierre"<?= ($f = otmmo_arte('faro-vigilia.png')) ? ' style="--arte: url(\'' . oe($f) . '\')"' : '' ?>>
	<div class="cierre-texto">
		<h2 id="t-cierre">El faro sigue encendido. Por ahora.</h2>
		<p>Crea tu cuenta, elige una clase y entra en Vigilia: desde el navegador o con el launcher de Windows.<?php if (!$logged): ?> <a href="<?= oe(getLink('account/create')) ?>">Crear cuenta</a><?php endif; ?></p>
	</div>
	<div class="cierre-acciones">
		<a class="boton boton-pri boton-grande" href="<?= oe($cliente) ?>">Jugar en el navegador</a>
		<a class="boton boton-sec boton-grande" href="<?= oe($launcher['url']) ?>" download>Descargar para Windows</a>
		<p class="cierre-nota"><?= oe(otmmo_launcher_linea()) ?> · <a href="<?= oe(getLink('jugar')) ?>#windows">Cómo instalar</a></p>
	</div>
</section>
