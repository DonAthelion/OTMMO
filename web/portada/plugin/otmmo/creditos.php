<?php
/**
 * Créditos (ruta creditos): arte de terceros que usa el juego. Los sprites del OpenTibia Sprite Pack (CC-BY 4.0) salen
 * de creditos.json, que genera scripts/importar-otsp.py junto con CREDITOS.md: no editar la lista a mano.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Créditos';
$datos = json_decode((string)@file_get_contents(__DIR__ . '/creditos.json'), true) ?: ['sprites' => [], 'pack' => []];
$pack = $datos['pack'] + ['fuente' => 'https://github.com/peonso/opentibia_sprite_pack', 'licencia' => 'CC BY 4.0',
	'licencia_url' => 'https://creativecommons.org/licenses/by/4.0/'];
$comunidad = $datos['comunidad'] ?? 'la comunidad OpenTibia';
$porAutor = [];
foreach ($datos['sprites'] as $s) {
	foreach ($s['autores'] ?: [$comunidad] as $a) {
		$porAutor[$a][] = $s;
	}
}
uksort($porAutor, 'strcasecmp');
?>
<header class="cab-pagina">
	<h1>Créditos</h1>
	<p class="bajada">Arte de terceros con licencia libre que usa <?= oe(config('otmmo_nombre') ?: 'VALDREN') ?>, con su autor y su licencia.</p>
</header>

<section class="bloque" aria-labelledby="t-otsp">
	<header class="bloque-cab"><h2 id="t-otsp">OpenTibia Sprite Pack</h2><span class="bloque-nota"><?= oe($pack['licencia']) ?></span></header>
	<div class="prosa" style="margin-top: 12px">
		<p>Parte de los objetos, criaturas, efectos de hechizo y proyectiles del juego son sprites del
			<a href="<?= oe($pack['fuente']) ?>" rel="noopener">OpenTibia Sprite Pack</a>, hecho por la comunidad OpenTibia y
			publicado con licencia <a href="<?= oe($pack['licencia_url']) ?>" rel="noopener license"><?= oe($pack['licencia']) ?></a>.
			Sus autores no respaldan este juego.</p>
		<p>El autor de cada sprite se dedujo comparando sus píxeles con las láminas por autor del propio pack. Cuando no se
			encontró, el crédito es para <?= oe($comunidad) ?>.</p>
	</div>
</section>

<?php if (!$datos['sprites']): ?>
<p class="vacio">Todavía no se usa ningún sprite del pack.</p>
<?php else: ?>
<section class="bloque" aria-labelledby="t-autores">
	<header class="bloque-cab"><h2 id="t-autores">Autores</h2><span class="bloque-nota"><span class="cifra"><?= count($porAutor) ?></span></span></header>
	<ul class="prosa" style="margin-top: 12px">
		<?php foreach ($porAutor as $autor => $lista): ?>
		<li><span class="fuerte"><?= oe($autor) ?></span>: <?= oe(implode(', ', array_map(fn($s) => $s['nombre'], $lista))) ?></li>
		<?php endforeach; ?>
	</ul>
</section>

<section class="bloque" aria-labelledby="t-sprites">
	<header class="bloque-cab"><h2 id="t-sprites">Sprites usados</h2><span class="bloque-nota"><span class="cifra"><?= count($datos['sprites']) ?></span></span></header>
	<div style="overflow-x: auto">
	<table class="tabla">
		<thead><tr><th scope="col"><span class="tenue">Sprite</span></th><th scope="col">Nombre</th><th scope="col">Tipo</th><th scope="col">Autor</th><th scope="col">Modificado</th><th scope="col" class="num">Id en el pack</th></tr></thead>
		<tbody>
		<?php foreach ($datos['sprites'] as $s): ?>
			<tr>
				<td><img src="data:image/png;base64,<?= oe($s['png']) ?>" alt="" loading="lazy" style="image-rendering: pixelated; max-height: 64px; vertical-align: middle"></td>
				<td class="fuerte"><?= oe($s['nombre']) ?></td>
				<td class="tenue"><?= oe($s['tipo']) ?></td>
				<td><?= oe(implode(', ', $s['autores']) ?: $comunidad) ?></td>
				<td class="tenue"><?= oe($s['modificado'] ?: 'No') ?></td>
				<td class="num cifra"><?= (int)$s['otsp'] ?></td>
			</tr>
		<?php endforeach; ?>
		</tbody>
	</table>
	</div>
	<p class="tenue" style="margin-top: 12px">Conversión técnica sin cambios en el dibujo: los cuadros pasan del formato del pack
		al del cliente, con duraciones de cuadro fijas. Los cambios en el arte (recoloreado, cuadros de caminar repartidos
		para el cliente moderno) se indican en la columna «Modificado».</p>
</section>
<?php endif; ?>

<section class="bloque" aria-labelledby="t-musica">
	<header class="bloque-cab"><h2 id="t-musica">Música</h2></header>
	<ul class="prosa" style="margin-top: 12px">
		<li>Pantalla de título: <span class="fuerte">Leap Into Eternity (Live Orchestra)</span> de Matthew Pablo,
			<a href="https://opengameart.org/content/leap-into-eternity-live-orchestra" rel="noopener">OpenGameArt</a>, licencia
			<a href="https://creativecommons.org/licenses/by/3.0/" rel="noopener license">CC BY 3.0</a>, con
			<span class="fuerte">Horny</span> de Of Far Different Nature (<a href="https://fardifferent.carrd.co/" rel="noopener">fardifferent.carrd.co</a>),
			<a href="https://opengameart.org/content/horny" rel="noopener">OpenGameArt</a>, licencia
			<a href="https://creativecommons.org/licenses/by/4.0/" rel="noopener license">CC BY 4.0</a>.
			Mezcla y bucle: <a href="https://opengameart.org/content/leap-into-eternity-matthew-pablo-of-far-different-nature" rel="noopener">OpenGameArt</a>.
			Cambios para el juego: volumen más bajo y recodificación.</li>
		<li>Música de cada región:
			<span class="fuerte">Medieval: Market Day</span> de RandomMind (Vigilia, <a href="https://opengameart.org/content/medieval-market-day" rel="noopener">OpenGameArt</a>),
			<span class="fuerte">Dark Forest Theme</span> de cynicmusic (Bosque del Tuerto, <a href="https://opengameart.org/content/dark-forest-theme" rel="noopener">OpenGameArt</a>),
			<span class="fuerte">Ice Village</span> de KarateStudios (Tierras Altas, <a href="https://opengameart.org/content/ice-village" rel="noopener">OpenGameArt</a>) y
			<span class="fuerte">Cathedral in the forest</span> de congusbongus (Marismas de Cenagal, <a href="https://opengameart.org/content/cathedral-in-the-forest-ambient-loop" rel="noopener">OpenGameArt</a>),
			las cuatro <a href="https://creativecommons.org/publicdomain/zero/1.0/" rel="noopener license">CC0</a>;
			y <span class="fuerte">Forest Exploration</span> de Tsorthan Grove (Calzada Vieja, <a href="https://opengameart.org/content/forest-exploration" rel="noopener">OpenGameArt</a>),
			licencia <a href="https://creativecommons.org/licenses/by/4.0/" rel="noopener license">CC BY 4.0</a>.
			Cambios para el juego: volumen igualado, recodificación y fundidos de entrada y salida.</li>
		<li>Sonidos de los avisos del servidor, todos <a href="https://creativecommons.org/publicdomain/zero/1.0/" rel="noopener license">CC0</a> en OpenGameArt:
			<a href="https://opengameart.org/content/classic-fanfare-lick" rel="noopener">Classic fanfare lick</a> (fvcalderan),
			<a href="https://opengameart.org/content/bell-dingschimes" rel="noopener">Bell dings/chimes</a> (PWL),
			<a href="https://opengameart.org/content/correct-bell" rel="noopener">Correct Bell</a> (Fupi),
			<a href="https://opengameart.org/content/alertnotification-sound" rel="noopener">Alert/Notification Sound</a> (frosty ham) y
			<a href="https://opengameart.org/content/their-coming-generic-horn-sound" rel="noopener">Their Coming</a> (StumpyStrust).</li>
		<li>Sonidos del clima, todos <a href="https://creativecommons.org/publicdomain/zero/1.0/" rel="noopener license">CC0</a> en OpenGameArt:
			<a href="https://opengameart.org/content/amb-rain-loop-1" rel="noopener">AMB Rain Loop 1</a> (kresiek-the-furry),
			<a href="https://opengameart.org/content/wind-whoosh-loop" rel="noopener">wind whoosh loop</a> (sketchman3),
			<a href="https://opengameart.org/content/mild-wind-background-noise" rel="noopener">Mild Wind Background Noise</a> (bashar3a) y
			<a href="https://opengameart.org/content/rain-long-thunder" rel="noopener">Rain + Long Thunder</a> (wuxiascrub).
			Cambios para el juego: bucles con fundido y volumen igualado.</li>
	</ul>
</section>

<section class="bloque" aria-labelledby="t-otros">
	<header class="bloque-cab"><h2 id="t-otros">Otros</h2></header>
	<ul class="prosa" style="margin-top: 12px">
		<li>Ilustraciones de esta web (el faro, los retratos de las clases, los paisajes de las regiones y el mapa del Atlas): generadas con
			<a href="https://pixellab.ai" rel="noopener">PixelLab</a> para <?= oe(config('otmmo_nombre') ?: 'VALDREN') ?>. No usan arte de Tibia.</li>
		<li>Tipografía <span class="fuerte">Cinzel</span> (Natanael Gama), licencia
			<a href="https://openfontlicense.org/" rel="noopener license">SIL Open Font License 1.1</a>.</li>
		<li>Tipografía <span class="fuerte">Geist</span> (Vercel), licencia
			<a href="https://openfontlicense.org/" rel="noopener license">SIL Open Font License 1.1</a>.</li>
	</ul>
</section>
