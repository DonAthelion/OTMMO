<?php
/**
 * Atlas (ruta atlas): el mapa ilustrado de Valdren (PixelLab, ver CREDITOS.md) con capas que se encienden y apagan
 * (regiones y niveles, ciudades y pueblos, viaje de la Liga del Puerto y faros, dungeons y cuevas, raids), zoom y
 * arrastre (tema/otmmo/atlas.js, sin dependencias) y una ficha por región enlazada a la Wiki.
 *
 * Los datos salen de atlas.json, GENERADO por scripts/generar-atlas.py desde maps/atlas/isla.json, server/scripts/viaje.lua
 * y wiki.json: no se escribe nada del mapa a mano. Solo lo público: nada de jefes, tesoros, coordenadas del juego,
 * portales ni requisitos de los tramos.
 *
 * Sin JavaScript: el mapa se ve entero y la lista de regiones lleva a cada ficha (todas visibles, una tras otra).
 *
 * Clima (5-nov): el juego escribe el clima vigente de cada región en otmmo_clima (server/scripts/clima.lua); aquí se
 * enseña con un icono y la palabra en la lista y en la ficha. Si la tabla no existe o el dato está viejo (servidor caído),
 * no se enseña nada.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Atlas';
$otmmoAncho = true;
$a = json_decode((string)@file_get_contents(__DIR__ . '/atlas.json'), true) ?: [];
$w = otmmo_wiki();
$arteMapa = otmmo_arte('atlas-valdren.png');

otmmo_cabecera('Atlas de Valdren', 'Diez regiones, del nivel 1 al 100. Toca una región para ver su ficha.');

if (!$a || !$arteMapa) {
	echo '<p class="vacio">El atlas no está disponible en este momento.</p>';
	return;
}

$dungeonsWiki = [];
foreach ($w['dungeons'] as $d) {
	$dungeonsWiki[$d['id']] = $d;
}
$dungeonsPorId = array_column($a['dungeons'], null, 'id');
$raidsPorId = array_column($a['raids'], null, 'id');
$paradasPorNombre = array_column($a['paradas'], null, 'nombre');

$climaNombre = ['despejado' => 'Despejado', 'lluvia' => 'Lluvia', 'tormenta' => 'Tormenta', 'temporal' => 'Temporal',
	'niebla' => 'Niebla', 'niebla_espesa' => 'Niebla espesa', 'nieve' => 'Nieve', 'ventisca' => 'Ventisca', 'ceniza' => 'Lluvia de ceniza'];
$clima = [];
try {
	if ($db->hasTable('otmmo_clima')) {
		foreach ($db->query('SELECT `region`, `tipo` FROM `otmmo_clima` WHERE `hasta` > UNIX_TIMESTAMP() - 600')->fetchAll(PDO::FETCH_ASSOC) as $f) {
			if (isset($climaNombre[$f['tipo']])) {
				$clima[$f['region']] = $f['tipo'];
			}
		}
	}
} catch (Throwable $e) {
	$clima = [];
}

/** Icono pixel art de 9×9 (SVG con rectángulos, nítido a cualquier zoom). */
function otmmo_atlas_icono(string $tipo): string
{
	static $dibujos = [
		'ciudad' => ['k.k...k.k', 'kgk...kgk', 'kgkkkkkgk', 'kgggggggk', 'kglgggglk', 'kgggggggk', 'kggkkkggk', 'kggkdkggk', 'kkkkkkkkk'],
		'pueblo' => ['....k....', '...kgk...', '..kgggk..', '.kgggggk.', 'kkkkkkkkk', '.kglgggk.', '.kgggkgk.', '.kgggkdk.', '.kkkkkkk.'],
		'faro' => ['...kkk...', '..kyyyk..', '...kkk...', '...klk...', '...kgk...', '...klk...', '..kgggk..', '..klllk..', '.kkkkkkk.'],
		'dungeon' => ['..kkkkk..', '.krrrrrk.', 'krrkkkrrk', 'krkdddkrk', 'krkdddkrk', 'krkdddkrk', 'krkdddkrk', 'krkdddkrk', 'kkkkkkkkk'],
		'cueva' => ['.........', '...kkk...', '..kcccck.', '.kcckkcck', '.kckddkck', 'kcckddkcc', 'kckdddkck', 'kckdddkck', 'kkkkkkkkk'],
		'raid' => ['k...k...k', 'kr.krk.rk', 'krkrrrkrk', 'krrrrrrrk', 'kryrrryrk', 'krrrrrrrk', '.krrrrrk.', '.kyyyyyk.', '.kkkkkkk.'],
		'barco' => ['....k....', '...kgk...', '...kggk..', '...kgggk.', '...k.....', 'kkkkkkkkk', 'kbbbbbbbk', '.kbbbbbk.', '..kkkkk..'],
		'lugar' => ['..kkkk...', '..kgggk..', '..kggggk.', '..kgggk..', '..kkkk...', '..k......', '..k......', '.kdk.....', 'kkkkk....'],
		'camino' => ['.........', '.........', 'kkkkkkkk.', 'kgggggggk', 'kgggggggk', 'kkkkkkkkk', '.kdk.kdk.', '.kkk.kkk.', '.........'],
	];
	static $color = ['k' => '#1A130C', 'g' => '#C7A86B', 'l' => '#EDE4CF', 'd' => '#3A2E22', 'y' => '#F2C66B', 'r' => '#B8553A', 'c' => '#8A7A66', 'b' => '#6F8E93'];
	$filas = $dibujos[$tipo] ?? $dibujos['pueblo'];
	$r = '';
	foreach ($filas as $y => $fila) {
		for ($x = 0; $x < 9; $x++) {
			$c = $fila[$x] ?? '.';
			if ($c !== '.') {
				$r .= '<rect x="' . $x . '" y="' . $y . '" width="1" height="1" fill="' . $color[$c] . '"/>';
			}
		}
	}
	return '<svg class="icono-px" viewBox="0 0 9 9" aria-hidden="true" focusable="false" shape-rendering="crispEdges">' . $r . '</svg>';
}

/** Icono de clima, pixel art de 9×9 como los del atlas. */
function otmmo_atlas_clima(string $tipo): string
{
	static $dibujos = [
		'despejado' => ['....y....', '.y.....y.', '...yyy...', '..yyyyy..', 'y.yyyyy.y', '..yyyyy..', '...yyy...', '.y.....y.', '....y....'],
		'lluvia' => ['...lll...', '.lllllll.', 'lllllllll', '.lllllll.', '.........', '.b..b..b.', 'b..b..b..', '.........', '.b..b..b.'],
		'tormenta' => ['..ccc....', '.ccccccc.', 'ccccccccc', '.ccccccc.', '....yy...', '...yy....', '..yyyy...', '....y....', '...y.....'],
		'temporal' => ['..ccc....', '.ccccccc.', 'ccccccccc', '.ccccccc.', '..b..b..b', '.b..b..b.', 'b..b..b..', '..b..b..b', '.b..b..b.'],
		'niebla' => ['.........', 'lllllll..', '.........', '..lllllll', '.........', 'lllllll..', '.........', '..lllllll', '.........'],
		'niebla_espesa' => ['lllllll..', '..lllllll', 'lllllll..', '.........', '..lllllll', 'lllllll..', '..lllllll', '.........', 'lllllll..'],
		'nieve' => ['....l....', '.l..l..l.', '..l.l.l..', '...lll...', 'lllllllll', '...lll...', '..l.l.l..', '.l..l..l.', '....l....'],
		'ventisca' => ['.........', 'lllll..l.', '.........', '..lllllll', '.l.......', 'lllll....', '.....l...', '..llllll.', '.........'],
		'ceniza' => ['..ccc....', '.ccccccc.', 'ccccccccc', '.ccccccc.', '.........', '.o...c...', '....o..c.', '..c......', '......o..'],
	];
	static $color = ['y' => '#F2C66B', 'l' => '#EDE4CF', 'b' => '#8FB3C9', 'c' => '#8A7A66', 'o' => '#E07832'];
	$r = '';
	foreach ($dibujos[$tipo] ?? $dibujos['despejado'] as $y => $fila) {
		for ($x = 0; $x < 9; $x++) {
			$c = $fila[$x] ?? '.';
			if ($c !== '.') {
				$r .= '<rect x="' . $x . '" y="' . $y . '" width="1" height="1" fill="' . $color[$c] . '"/>';
			}
		}
	}
	return '<svg class="icono-px" width="14" height="14" viewBox="0 0 9 9" aria-hidden="true" focusable="false" shape-rendering="crispEdges">' . $r . '</svg>';
}

$capas = [
	'regiones' => ['Regiones y niveles', 'ciudad'],
	'ciudades' => ['Ciudades y pueblos', 'pueblo'],
	'viaje' => ['Viaje y faros', 'barco'], // apagada al entrar (las paradas casi coinciden con los pueblos)
	'lugares' => ['Lugares', 'lugar'],
	'dungeons' => ['Dungeons y cuevas', 'dungeon'],
	'raids' => ['Raids', 'raid'],
];
[$fw, $fh] = $a['lienzo']['rejilla'];

$marca = function (array $m, string $capa, string $tipo, string $etiqueta, string $extra = '') {
	return '<span class="punto punto-' . $tipo . '" data-capa="' . $capa . '" data-region="' . oe($m['region'] ?? '') . '" style="--x: ' . $m['p'][0] . '%; --y: ' . $m['p'][1] . '%">'
		. otmmo_atlas_icono($tipo) . '<span class="punto-etq">' . oe($etiqueta) . $extra . '</span></span>';
};
?>
<div class="atlas" data-atlas style="--proporcion: <?= (int)$a['lienzo']['ancho'] ?> / <?= (int)$a['lienzo']['alto'] ?>">
	<div class="atlas-mapa">
		<div class="atlas-capas" role="group" aria-label="Capas del mapa">
			<?php foreach ($capas as $k => [$texto, $icono]): ?>
			<button type="button" class="capa" data-capa="<?= $k ?>" aria-pressed="true"<?= $k === 'viaje' ? ' data-apagada' : '' ?>><?= otmmo_atlas_icono($icono) ?><span><?= oe($texto) ?></span></button>
			<?php endforeach; ?>
		</div>

		<div class="atlas-vista" tabindex="0" role="group" aria-roledescription="mapa" aria-label="Mapa ilustrado de Valdren. Arrastra para moverte; con la rueda, pellizcando o con los botones se acerca. Con el teclado: flechas para moverte, más y menos para el zoom, cero para verlo entero. La lista de regiones de al lado lleva a la misma información." aria-describedby="atlas-pista">
			<div class="atlas-lienzo">
				<img class="atlas-arte" src="<?= oe($arteMapa) ?>" alt="" width="462" height="512" draggable="false" decoding="async">
				<svg class="atlas-zonas" viewBox="0 0 <?= (int)$fw ?> <?= (int)$fh ?>" preserveAspectRatio="none" aria-hidden="true">
					<?php foreach ($a['regiones'] as $r): ?>
					<g class="zona" data-region="<?= oe($r['id']) ?>"><path class="zona-relleno" d="<?= oe($r['forma']['relleno']) ?>"/><path class="zona-contorno" d="<?= oe($r['forma']['contorno']) ?>"/></g>
					<?php endforeach; ?>
				</svg>
				<svg class="atlas-rutas" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true" data-capa="viaje">
					<?php foreach ($a['rutas'] as $ru): ?>
					<polyline points="<?= oe(implode(' ', array_map(fn($p) => $p[0] . ',' . $p[1], $ru['puntos']))) ?>"/>
					<?php endforeach; ?>
				</svg>
				<div class="atlas-marcas" aria-hidden="true">
					<?php foreach ($a['regiones'] as $r): ?>
					<span class="rotulo" data-capa="regiones" data-region="<?= oe($r['id']) ?>" style="--x: <?= $r['centro'][0] ?>%; --y: <?= $r['centro'][1] ?>%"><span class="rotulo-nombre"><?= oe($r['nombre']) ?></span><span class="rotulo-nivel cifra"><?= oe(otmmo_rango_nivel($r['nivel'])) ?></span></span>
					<?php endforeach; ?>
					<?php foreach ($a['asentamientos'] as $m) echo $marca($m, 'ciudades', $m['tipo'], $m['nombre']); ?>
					<?php foreach ($a['paradas'] as $m) echo $marca(['region' => otmmo_slug($m['region'])] + $m, 'viaje', $m['medio'] === 'barco' ? 'barco' : 'camino', 'Liga del Puerto: ' . $m['agente'], ''); ?>
					<?php foreach ($a['faros'] as $m) echo $marca($m, 'viaje', 'faro', $m['nombre']); ?>
					<?php foreach ($a['dungeons'] as $m) echo $marca($m, 'dungeons', 'dungeon', $m['nombre'], ' <span class="cifra">' . oe(otmmo_rango_nivel($m['nivel'])) . '</span>'); ?>
					<?php foreach ($a['cuevas'] as $m) echo $marca($m, 'dungeons', 'cueva', $m['nombre']); ?>
					<?php foreach ($a['sitios'] ?? [] as $m) echo $marca($m, 'lugares', 'lugar', $m['nombre']); ?>
					<?php foreach ($a['raids'] as $m) echo $marca($m, 'raids', 'raid', $m['nombre'], ' <span class="cifra">' . oe($m['nivel']) . '</span> · en diseño'); ?>
				</div>
			</div>
			<p class="atlas-aviso" data-aviso hidden><span data-aviso-texto></span> <a href="#atlas-panel" class="boton boton-sec">Ver ficha</a></p>
		</div>

		<div class="atlas-zoom" role="group" aria-label="Zoom">
			<button type="button" class="boton" data-zoom="1" aria-label="Acercar"><span aria-hidden="true">+</span></button>
			<button type="button" class="boton" data-zoom="-1" aria-label="Alejar"><span aria-hidden="true">−</span></button>
			<button type="button" class="boton" data-zoom="0" aria-label="Ver el mapa entero"><svg viewBox="0 0 16 16" aria-hidden="true" focusable="false"><path d="M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4" fill="none" stroke="currentColor" stroke-width="1.5"/></svg></button>
		</div>
		<p class="atlas-pista" id="atlas-pista">Arrastra para moverte · rueda o pellizca para acercar</p>
	</div>

	<div class="atlas-panel" id="atlas-panel">
		<nav class="atlas-lista" aria-labelledby="t-atlas-lista">
			<h2 id="t-atlas-lista" class="antetitulo">Las diez regiones</h2>
			<ol>
				<?php foreach ($a['regiones'] as $r): ?>
				<li><a href="#region-<?= oe($r['id']) ?>" data-region="<?= oe($r['id']) ?>"><span class="cifra atlas-lista-n"><?= str_pad((string)$r['n'], 2, '0', STR_PAD_LEFT) ?></span><span class="atlas-lista-nombre"><?= oe($r['nombre']) ?><?php if (isset($clima[$r['id']])): ?><span class="atlas-clima" title="Clima ahora"><?= otmmo_atlas_clima($clima[$r['id']]) ?><?= oe($climaNombre[$clima[$r['id']]]) ?></span><?php endif; ?></span><span class="cifra atlas-lista-nivel"><?= oe(otmmo_rango_nivel($r['nivel'])) ?></span></a></li>
				<?php endforeach; ?>
			</ol>
			<p class="nota">Las bandas de nivel orientan, no cierran el paso. Regiones 1 a 5 en la isla de Vigilia; 6 y 7, islas exteriores; 8 a 10, la costa del continente.</p>
		</nav>

		<?php foreach ($a['regiones'] as $i => $r):
			$c = $r['contiene'];
			$arte = otmmo_arte('region-' . $r['id'] . '.png');
			$ant = $a['regiones'][$i - 1] ?? null;
			$sig = $a['regiones'][$i + 1] ?? null;
		?>
		<article class="ficha-region" id="region-<?= oe($r['id']) ?>" data-ficha="<?= oe($r['id']) ?>" aria-labelledby="t-region-<?= oe($r['id']) ?>" tabindex="-1">
			<div class="ficha-barra">
				<a class="ficha-volver" href="#atlas-panel" data-volver>Todas las regiones</a>
				<span class="ficha-pasos">
					<?php if ($ant): ?><a href="#region-<?= oe($ant['id']) ?>" data-region="<?= oe($ant['id']) ?>" aria-label="Región anterior: <?= oe($ant['nombre']) ?>"><span aria-hidden="true">‹</span></a><?php endif; ?>
					<?php if ($sig): ?><a href="#region-<?= oe($sig['id']) ?>" data-region="<?= oe($sig['id']) ?>" aria-label="Región siguiente: <?= oe($sig['nombre']) ?>"><span aria-hidden="true">›</span></a><?php endif; ?>
				</span>
			</div>
			<?php if ($arte): ?><img class="ficha-arte" src="<?= oe($arte) ?>" alt="" width="320" height="180" loading="lazy"><?php endif; ?>
			<p class="ficha-nivel cifra">Región <?= (int)$r['n'] ?> · niveles <?= oe(otmmo_rango_nivel($r['nivel'])) ?></p>
			<h2 id="t-region-<?= oe($r['id']) ?>"><?= oe($r['nombre']) ?></h2>
			<?php if ($r['ambiente']): ?><p class="ficha-ambiente"><?= oe($r['ambiente']) ?>.</p><?php endif; ?>
			<?php if ($r['historia']): ?><p class="ficha-historia"><?= oe($r['historia']) ?></p><?php endif; ?>
			<dl class="ficha-datos">
				<?php if (isset($clima[$r['id']])): ?><div><dt><?= otmmo_atlas_clima($clima[$r['id']]) ?>Clima ahora</dt><dd><?= oe($climaNombre[$clima[$r['id']]]) ?> <span class="tenue">· cambia cada 20-40 min</span></dd></div><?php endif; ?>
				<?php if ($c['asentamientos']): ?><div><dt><?= otmmo_atlas_icono('pueblo') ?>Poblados</dt><dd><?= oe(implode(' · ', $c['asentamientos'])) ?></dd></div><?php endif; ?>
				<?php if ($c['paradas']): ?><div><dt><?= otmmo_atlas_icono('barco') ?>Liga del Puerto</dt><dd><?= implode(' · ', array_map(function ($n) use ($paradasPorNombre) {
					$p = $paradasPorNombre[$n] ?? null;
					return oe($n) . ($p ? ' <span class="tenue">(' . ($p['medio'] === 'barco' ? 'barco' : 'carreta') . ', ' . oe($p['agente']) . ')</span>' : '');
				}, $c['paradas'])) ?></dd></div><?php endif; ?>
				<?php if ($c['faros']): ?><div><dt><?= otmmo_atlas_icono('faro') ?>Faros</dt><dd><?= oe(implode(' · ', $c['faros'])) ?></dd></div><?php endif; ?>
				<?php if ($c['dungeons']): ?><div><dt><?= otmmo_atlas_icono('dungeon') ?>Dungeons</dt><dd><ul class="ficha-dungeons">
					<?php foreach ($c['dungeons'] as $id): $d = $dungeonsPorId[$id]; ?>
					<li><a href="<?= oe(getLink('wiki/dungeons') . '#' . $id) ?>"><?= oe($d['nombre']) ?></a> <span class="cifra tenue"><?= oe(otmmo_rango_nivel($d['nivel'])) ?></span><?php if ($d['heroica']): ?> <span class="tenue">· heroica a 100</span><?php endif; ?> <span class="tenue">·</span> <a class="tenue" href="<?= oe(getLink('wiki/bestiario/' . $id)) ?>">sus jefes</a></li>
					<?php endforeach; ?>
				</ul></dd></div><?php endif; ?>
				<?php $cuevasR = $c['cuevas'] ?? []; if ($cuevasR || $r['cueva']): ?><div><dt><?= otmmo_atlas_icono('cueva') ?>Cuevas</dt><dd><?= oe(implode(' · ', $cuevasR ?: [$r['cueva']])) ?></dd></div><?php endif; ?>
				<?php if (!empty($c['sitios'])): ?><div><dt><?= otmmo_atlas_icono('lugar') ?>Lugares</dt><dd><?= oe(implode(' · ', $c['sitios'])) ?></dd></div><?php endif; ?>
				<?php if ($c['raids']): ?><div><dt><?= otmmo_atlas_icono('raid') ?>Raid</dt><dd><?php foreach ($c['raids'] as $id): $x = $raidsPorId[$id]; ?><a href="<?= oe(getLink('wiki/bestiario/raids') . '#' . strtolower($id)) ?>"><?= oe($x['nombre']) ?></a> <span class="tenue">· nivel <?= oe($x['nivel']) ?>, <?= (int)$x['jugadores'] ?> jugadores, en diseño</span><?php endforeach; ?></dd></div><?php endif; ?>
			</dl>
			<p class="ficha-mas"><a href="<?= oe(getLink('wiki/regiones') . '#' . $r['id']) ?>">La región en la Wiki</a><a href="<?= oe(getLink('wiki/monstruos') . '?region=' . $r['id']) ?>">Monstruos de la región</a></p>
		</article>
		<?php endforeach; ?>
	</div>
</div>
<script src="<?= oe(BASE_URL) ?>templates/otmmo/atlas.js?v=2" defer></script>
