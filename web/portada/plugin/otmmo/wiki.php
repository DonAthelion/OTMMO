<?php
/**
 * Wiki del juego (rutas wiki, wiki/{seccion}, wiki/{seccion}/{clave}). TODO sale de wiki.json, que genera
 * scripts/generar-wiki.py desde server/scripts (clases, hechizos, talentos, dungeons, heroicas, monstruos, zonas) y el
 * vault (tabla de regiones de la Biblia, plan de raids). Aquí no se escribe ningún dato del juego a mano: si algo no
 * sale en wiki.json, no sale en la wiki. Lo que no está construido (raids) se marca «en diseño».
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$w = otmmo_wiki();
$seccion = isset($seccion) ? (string)$seccion : '';
$clave = isset($clave) ? (string)$clave : '';
$secciones = [
	'clases' => ['Clases', 'Siete clases con sus ramas de talento.'],
	'hechizos' => ['Hechizos', 'Los que tiene cada clase al empezar y los que enseña su maestro.'],
	'regiones' => ['Regiones', 'Diez regiones, del nivel 1 al 100.'],
	'oficios' => ['Oficios', 'Fabricar, recolectar por el mundo y lo que cambia con el clima.'],
	'dungeons' => ['Dungeons', 'Once dungeons para grupos de 4, todas con versión heroica.'],
	'raids' => ['Raids', 'Incursiones de nivel 100 para grupos de 10 y 20.'],
	'bestiario' => ['Bestiario', 'Élites, jefes y sus habilidades, dungeon por dungeon. Algunas páginas siguen en blanco.'],
	'monstruos' => ['Monstruos', 'Lo que te vas a encontrar en cada región y en cada dungeon.'],
];
$miga = '<a href="' . oe(getLink('wiki')) . '">Wiki</a>';
$clasesPorClave = [];
foreach ($w['clases'] as $c) {
	$clasesPorClave[$c['clave']] = $c;
}
$infoClase = otmmo_clases();

/** Celda de espera: «8 s», «2 min». */
$espera = function (?int $s): string {
	if (!$s) return '—';
	return $s >= 60 && $s % 60 === 0 ? ($s / 60) . ' min' : $s . ' s';
};

if ($seccion !== '' && !isset($secciones[$seccion])) {
	otmmo_no_encontrado('Esa sección de la wiki no existe.');
	return;
}

// --- Índice ---------------------------------------------------------------------------------------------------------
if ($seccion === '') {
	$title = 'Wiki';
	otmmo_cabecera('Wiki de ' . config('otmmo_nombre'), 'Clases, hechizos, regiones, dungeons y monstruos, sacados directamente de los datos del servidor.', otmmo_arte('faro-vigilia.png'));
	$cuentas = [
		'clases' => count($w['clases']) . ' clases',
		'hechizos' => array_sum(array_map(fn($c) => count($c['hechizos']), $w['clases'])) . ' hechizos y ' . array_sum(array_map(fn($c) => count($c['ramas']), $w['clases'])) . ' ramas',
		'regiones' => count($w['regiones']) . ' regiones',
		'oficios' => count($w['oficios']['oficios'] ?? []) . ' oficios y ' . array_sum($w['oficios']['recoleccion']['nodos'] ?? []) . ' nodos',
		'dungeons' => count($w['dungeons']) . ' dungeons y ' . count(array_filter($w['dungeons'], fn($d) => $d['heroica'])) . ' heroicas',
		'raids' => count($w['raids']['lista']) . ' raids',
		'monstruos' => count($w['monstruos']) . ' criaturas',
		'bestiario' => array_sum(array_map(fn($d) => count($d['jefes']), $w['bestiario']['dungeons'] ?? [])) . ' jefes',
	];
	// La misma ilustración que la cabecera de cada sección.
	$artes = ['clases' => 'region-isla-de-la-raiz-antigua.png', 'hechizos' => 'region-bovedas-de-micelio.png', 'regiones' => 'region-tierras-altas.png', 'oficios' => 'gremio-salon.png',
		'dungeons' => 'region-marismas-de-cenagal.png', 'raids' => 'region-umbral-de-brasa.png', 'monstruos' => 'region-bosque-del-tuerto.png',
		'bestiario' => 'region-ruinas-de-ardamar.png'];
	?>
<ol class="indice-wiki">
	<?php foreach ($secciones as $k => [$nombre, $texto]): ?>
	<li>
		<a class="indice-fila" href="<?= oe(getLink('wiki/' . $k)) ?>">
			<span class="indice-arte"><?php if ($a = otmmo_arte($artes[$k] ?? '')): ?><img src="<?= oe($a) ?>" alt="" width="160" height="90" loading="lazy"><?php endif; ?></span>
			<span class="indice-nombre"><?= oe($nombre) ?></span>
			<span class="indice-texto"><?= oe($texto) ?></span>
			<span class="indice-cifra cifra"><?= oe($cuentas[$k]) ?></span>
		</a>
	</li>
	<?php endforeach; ?>
</ol>
<p class="nota">Los datos se generan desde los scripts del servidor; cambian cuando cambia el juego. Si ves algo que no cuadra con lo que pasa dentro, avísanos.</p>
	<?php
	return;
}

[$nombreSeccion, $textoSeccion] = $secciones[$seccion];

// --- Clases ---------------------------------------------------------------------------------------------------------
if ($seccion === 'clases') {
	if ($clave !== '') {
		$c = $clasesPorClave[$clave] ?? null;
		if (!$c) {
			otmmo_no_encontrado('Esa clase no existe.');
			return;
		}
		$i = $infoClase[$clave] ?? [];
		$title = $c['nombre'];
		$miga .= ' / <a href="' . oe(getLink('wiki/clases')) . '">Clases</a>';
		?>
<header class="cab-pagina cab-clase">
	<p class="miga"><?= $miga ?></p>
	<div class="cab-clase-fila">
		<?php if ($retrato = otmmo_arte('clase-' . $clave . '.png')): ?><img class="retrato retrato-grande" src="<?= oe($retrato) ?>" alt="" width="128" height="128"><?php endif; ?>
		<div>
			<h1><?= oe($c['nombre']) ?></h1>
			<p class="bajada"><?= oe($i['rol'] ?? '') ?></p>
			<p class="cab-clase-texto"><?= oe($i['texto'] ?? '') ?></p>
			<dl class="datos datos-linea">
				<div><dt>Vida a nivel 1</dt><dd class="cifra vida"><?= (int)($i['vida'] ?? 0) ?></dd></div>
				<div><dt>Maná a nivel 1</dt><dd class="cifra mana"><?= (int)($i['mana'] ?? 0) ?></dd></div>
				<div><dt>Capacidad</dt><dd class="cifra"><?= (int)($i['cap'] ?? 0) ?></dd></div>
			</dl>
		</div>
	</div>
</header>

<section class="bloque" aria-labelledby="t-ramas">
	<header class="bloque-cab"><h2 id="t-ramas">Ramas de talento</h2><span class="bloque-nota">Se elige una a nivel <?= (int)$c['nivel_rama'] ?></span></header>
	<div class="ramas">
		<?php foreach ($c['ramas'] as $r): ?>
		<article class="rama">
			<h3><?= oe($r['nombre']) ?> <span class="rama-rol"><?= oe($r['rol']) ?></span></h3>
			<p class="rama-lema">«<?= oe($r['lema']) ?>»</p>
			<p class="rama-firma"><span class="fuerte"><?= oe($r['firma']['nombre']) ?></span> <span class="tenue">· habilidad propia · <span class="cifra"><?= (int)$r['firma']['mana'] ?></span> maná · <span class="cifra"><?= $espera($r['firma']['espera']) ?></span></span><br><?= oe($r['firma']['texto']) ?></p>
			<?php if ($r['activas']): ?>
			<ul class="rama-activas">
				<?php foreach ($r['activas'] as $a): ?>
				<li><span class="cifra tenue">nv <?= (int)$a['nivel'] ?></span> <span class="fuerte"><?= oe($a['nombre']) ?>:</span> <span class="tenue"><?= oe($a['texto']) ?></span></li>
				<?php endforeach; ?>
			</ul>
			<?php endif; ?>
			<p class="tenue rama-pie"><span class="cifra"><?= (int)$r['talentos'] ?></span> talentos en el árbol</p>
		</article>
		<?php endforeach; ?>
	</div>
	<p class="nota">Las activas de la rama se abren con los puntos del árbol: 1 punto a nivel <?= (int)$c['nivel_rama'] ?> y otro cada 2 niveles; cada fila pide 5 puntos en las anteriores. El nivel que se indica es el primero en que puede tenerse.</p>
</section>

<section class="bloque" aria-labelledby="t-hechizos">
	<header class="bloque-cab"><h2 id="t-hechizos">Hechizos</h2><span class="bloque-nota"><span class="cifra"><?= count($c['hechizos']) ?></span> de clase</span></header>
	<?php otmmo_tabla_hechizos($c['hechizos'], $espera); ?>
</section>
		<?php
		return;
	}
	$title = 'Clases';
	otmmo_cabecera('Clases', 'Cualquier pueblo puede ser cualquier clase. A nivel ' . (int)($w['clases'][0]['nivel_rama'] ?? 10) . ' cada personaje elige una rama de su clase.', otmmo_arte('region-isla-de-la-raiz-antigua.png'), $miga);
	?>
<ol class="lista-clases-wiki">
	<?php foreach ($w['clases'] as $c): $i = $infoClase[$c['clave']] ?? []; ?>
	<li class="clase-fila">
		<?php if ($retrato = otmmo_arte('clase-' . $c['clave'] . '.png')): ?><img class="retrato" src="<?= oe($retrato) ?>" alt="" width="96" height="96" loading="lazy"><?php endif; ?>
		<div class="clase-fila-texto">
			<h2><a href="<?= oe(getLink('wiki/clases/' . $c['clave'])) ?>"><?= oe($c['nombre']) ?></a></h2>
			<p class="tenue"><?= oe($i['rol'] ?? '') ?></p>
			<p><?= oe($i['texto'] ?? '') ?></p>
			<p class="clase-ramas"><?php foreach ($c['ramas'] as $k => $r): ?><?= $k ? '<span aria-hidden="true"> · </span>' : '' ?><span><?= oe($r['nombre']) ?> <span class="tenue">(<?= oe(mb_strtolower($r['rol'])) ?>)</span></span><?php endforeach; ?></p>
		</div>
		<dl class="clase-fila-cifras">
			<div><dt>Vida</dt><dd class="cifra vida"><?= (int)($i['vida'] ?? 0) ?></dd></div>
			<div><dt>Maná</dt><dd class="cifra mana"><?= (int)($i['mana'] ?? 0) ?></dd></div>
			<div><dt>Hechizos</dt><dd class="cifra"><?= count($c['hechizos']) ?></dd></div>
		</dl>
	</li>
	<?php endforeach; ?>
</ol>
	<?php
	return;
}

// --- Hechizos -------------------------------------------------------------------------------------------------------
if ($seccion === 'hechizos') {
	$title = 'Hechizos';
	$elegida = isset($_GET['clase'], $clasesPorClave[$_GET['clase']]) ? (string)$_GET['clase'] : ($w['clases'][0]['clave'] ?? '');
	otmmo_cabecera('Hechizos', 'Cada clase empieza con sus hechizos básicos; el resto los enseña el maestro de clase en Vigilia a partir del nivel indicado, por oro y, los marcados, tras una misión.', otmmo_arte('region-bovedas-de-micelio.png'), $miga);
	?>
<nav class="pestanas" aria-label="Clase">
	<?php foreach ($w['clases'] as $c): ?>
	<a href="<?= oe(getLink('wiki/hechizos') . '?clase=' . $c['clave']) ?>"<?= $c['clave'] === $elegida ? ' aria-current="page"' : '' ?>><?= oe($c['nombre']) ?></a>
	<?php endforeach; ?>
</nav>
	<?php
	if ($c = $clasesPorClave[$elegida] ?? null) {
		otmmo_tabla_hechizos($c['hechizos'], $espera);
		echo '<p class="nota">Las habilidades de las ramas de talento están en la ficha de la clase: <a href="' . oe(getLink('wiki/clases/' . $c['clave'])) . '">' . oe($c['nombre']) . '</a>.</p>';
	}
	if ($w['prisa']) {
		echo '<section class="bloque"><header class="bloque-cab"><h2>Para todas las clases</h2><span class="bloque-nota">desde nivel 20</span></header><ul class="filas-simples">';
		foreach ($w['prisa'] as $p) {
			$quien = implode(', ', array_map(fn($k) => $clasesPorClave[$k]['nombre'] ?? $k, $p['clases']));
			echo '<li><span class="fuerte">' . oe($p['nombre']) . '</span> <span class="tenue">«' . oe($p['palabras']) . '» · velocidad 30 s · ' . oe($quien) . '</span></li>';
		}
		echo '</ul></section>';
	}
	return;
}

// --- Regiones -------------------------------------------------------------------------------------------------------
if ($seccion === 'regiones') {
	$title = 'Regiones';
	otmmo_cabecera('Regiones', 'Las bandas de nivel orientan, no cierran el paso: se puede llegar antes, con riesgo. Vigilia es la capital durante todo el juego.', otmmo_arte('region-tierras-altas.png'), $miga);
	$dgPorRegion = [];
	foreach ($w['dungeons'] as $d) {
		$dgPorRegion[$d['region']] = $d;
	}
	?>
<ol class="regiones">
	<?php foreach ($w['regiones'] as $n => $r): $slug = otmmo_slug($r['nombre']); $arte = otmmo_arte('region-' . $slug . '.png'); $d = $dgPorRegion[$r['nombre']] ?? null; ?>
	<li class="region" id="<?= oe($slug) ?>">
		<?php if ($arte): ?><img class="region-arte" src="<?= oe($arte) ?>" alt="" width="320" height="180" loading="lazy"><?php endif; ?>
		<div class="region-texto">
			<p class="region-nivel cifra">Región <?= $n + 1 ?> · niveles <?= oe(otmmo_rango_nivel($r['nivel'])) ?></p>
			<h2><?= oe($r['nombre']) ?></h2>
			<p><?= oe($r['ambiente']) ?>.</p>
			<p class="tenue region-historia">En la historia: <?= oe(mb_strtolower(mb_substr($r['proposito'], 0, 1)) . mb_substr($r['proposito'], 1)) ?></p>
			<dl class="region-datos">
				<?php if ($r['poblados']): ?><div><dt>Poblados</dt><dd><?= oe($r['poblados']) ?></dd></div><?php endif; ?>
				<div><dt>Cueva</dt><dd><?= oe($r['cueva']) ?></dd></div>
				<div><dt>Dungeon</dt><dd><?php if ($d): ?><a href="<?= oe(getLink('wiki/dungeons') . '#' . $d['id']) ?>"><?= oe($d['nombre']) ?></a> <span class="tenue">· <?= oe($d['jefe']) ?></span><?php else: ?><?= oe($r['dungeon']) ?><?php endif; ?></dd></div>
				<?php if ($r['lugares']): ?><div><dt>Lugares</dt><dd class="tenue"><?= oe(implode(' · ', $r['lugares'])) ?></dd></div><?php endif; ?>
			</dl>
			<?php if (!$r['en_mapa']): ?><p class="etiqueta-estado">Aún no está en el mapa</p><?php endif; ?>
			<p class="region-mas"><a href="<?= oe(getLink('wiki/monstruos') . '?region=' . $slug) ?>">Monstruos de la región</a></p>
		</div>
	</li>
	<?php endforeach; ?>
</ol>
	<?php
	return;
}

// --- Oficios (y clima) -----------------------------------------------------------------------------------------------
if ($seccion === 'oficios') {
	$title = 'Oficios';
	$o = $w['oficios'];
	$rc = $o['recoleccion'];
	$mayus = fn(string $t) => mb_strtoupper(mb_substr($t, 0, 1)) . mb_substr($t, 1);
	otmmo_cabecera('Oficios', 'Cada personaje elige un oficio de fabricación; la Cocina es para todos. Lo que no fabricas lo consigues comerciando.', otmmo_arte('gremio-salon.png'), $miga);
	?>
<section class="bloque" aria-labelledby="t-oficios">
	<header class="bloque-cab"><h2 id="t-oficios">Los cinco oficios</h2><span class="bloque-nota">Talleres en el Barrio de los Oficios de Vigilia</span></header>
	<div class="tabla-desliza">
		<table class="tabla">
			<thead><tr><th scope="col">Oficio</th><th scope="col">Minijuego</th><th scope="col">Cómo se juega</th></tr></thead>
			<tbody>
				<?php foreach ($o['oficios'] as $f): ?>
				<tr>
					<th scope="row"><?= oe($f['nombre']) ?><?php if ($f['libre']): ?> <span class="tenue">· libre para todos</span><?php endif; ?></th>
					<td><?= $f['minijuego'] ? '«' . oe($f['minijuego']) . '»' : '—' ?></td>
					<td class="tenue"><?= oe($mayus($f['como'] ?? '')) ?></td>
				</tr>
				<?php endforeach; ?>
			</tbody>
		</table>
	</div>
	<p class="nota">Los minijuegos son opcionales. Cuanto mejor lo haces, mejor calidad sale; una partida perfecta firma la pieza como «Obra maestra». Si lo saltas, se fabrica como siempre.</p>
</section>

<section class="bloque" aria-labelledby="t-calidad">
	<header class="bloque-cab"><h2 id="t-calidad">Calidad</h2><span class="bloque-nota">El oficio llega a nivel <span class="cifra"><?= (int)$o['nivel_max'] ?></span></span></header>
	<div class="tabla-desliza">
		<table class="tabla">
			<thead><tr><th scope="col">Calidad</th><th scope="col">Con oficio 1</th><th scope="col">Con oficio <?= (int)$o['nivel_max'] ?></th></tr></thead>
			<tbody>
				<?php foreach ($o['calidades'] as $c): ?>
				<tr><th scope="row"><?= oe($mayus($c['nombre'])) ?></th><td class="cifra"><?= (int)$c['nivel1'] ?> %</td><td class="cifra"><?= (int)$c['nivel_max'] ?> %</td></tr>
				<?php endforeach; ?>
			</tbody>
		</table>
	</div>
	<p class="nota">Probabilidad de cada calidad al fabricar equipo, sin minijuego. Cada calidad sube un punto el atributo de la pieza.</p>
</section>

<section class="bloque" aria-labelledby="t-recoleccion">
	<header class="bloque-cab"><h2 id="t-recoleccion">Recolección</h2><span class="bloque-nota"><span class="cifra"><?= array_sum($rc['nodos']) ?></span> nodos en <?= count($rc['nodos']) ?> regiones</span></header>
	<ul class="filas-simples">
		<?php foreach ($rc['tipos'] as $t): ?>
		<li><span class="fuerte"><?= oe($mayus($t['clave'])) ?></span> <span class="tenue">da <?= oe($t['material']) ?>, y uno más si tu oficio es <?= oe($t['oficio']) ?></span></li>
		<?php endforeach; ?>
	</ul>
	<p>Un clic en el nodo y <span class="cifra"><?= (int)$rc['carga_s'] ?></span> s quieto. Cada nodo vuelve a servirte a los <span class="cifra"><?= (int)$rc['espera_min'] ?></span> min, y los demás jugadores no te lo gastan. El botón «Buscar recursos» del minimapa marca los nodos de tu oficio.</p>
	<dl class="datos datos-linea">
		<?php foreach ($rc['extra'] as $region => $mas): ?>
		<div><dt><?= oe($region) ?></dt><dd class="cifra"><?= $mas ? '+' . (int)$mas . ' por nodo' : 'base' ?></dd></div>
		<?php endforeach; ?>
	</dl>
	<p class="nota">Cuanto más lejos de Vigilia, más da cada nodo.<?php foreach ($rc['regional'] as $region => $mats): ?> En <?= oe($region) ?> además sale material propio de la región: <?= oe(implode(', ', array_map(fn($m) => $m['material'] . ' (' . $m['nodo'] . ')', $mats))) ?>.<?php endforeach; ?></p>
</section>

<section class="bloque" aria-labelledby="t-clima">
	<header class="bloque-cab"><h2 id="t-clima">Clima</h2><span class="bloque-nota">Cambia solo cada <span class="cifra"><?= (int)$w['clima']['minutos'][0] ?>-<?= (int)$w['clima']['minutos'][1] ?></span> min en cada región</span></header>
	<p><?= oe(implode(', ', $w['clima']['tipos'])) ?>. Cada región tiene el suyo, y el de ahora se ve en el <a href="<?= oe(getLink('atlas')) ?>">Atlas</a>.</p>
	<ul class="filas-simples">
		<?php foreach ($w['clima']['efectos'] as $e): [$quien, $que] = array_pad(explode(':', $e, 2), 2, ''); ?>
		<li><span class="fuerte"><?= oe($mayus($quien)) ?>:</span> <span class="tenue"><?= oe(trim($que)) ?></span></li>
		<?php endforeach; ?>
	</ul>
</section>
	<?php
	return;
}

// --- Dungeons -------------------------------------------------------------------------------------------------------
if ($seccion === 'dungeons') {
	$title = 'Dungeons';
	$h = $w['heroica'];
	otmmo_cabecera('Dungeons', 'Instancias para grupos de 2 a 4 (un tanque, un sanador y dos de daño) que se forman con el buscador de grupo. Cada una tiene su propia copia: nadie te quita los jefes.', otmmo_arte('region-marismas-de-cenagal.png'), $miga);
	?>
<aside class="recuadro" aria-labelledby="t-heroicas">
	<h2 id="t-heroicas">Heroicas</h2>
	<p>Las <?= count(array_filter($w['dungeons'], fn($d) => $d['heroica'])) ?> dungeons tienen versión heroica: el mismo recorrido, solo a nivel <span class="cifra"><?= (int)($h['nivel'] ?? 100) ?></span>,
		una vez cada <span class="cifra"><?= (int)($h['bloqueo_horas'] ?? 24) ?></span> h por personaje y dungeon. Los monstruos y jefes se reescalan al nivel <?= (int)($h['nivel'] ?? 100) ?>
		y sueltan equipo de índice <span class="cifra"><?= (int)($h['indice_equipo'] ?? 110) ?></span>. Cada jefe heroico da <span class="cifra"><?= (int)($h['emblemas_jefe'] ?? 1) ?></span> Emblema del Faro
		(<span class="cifra"><?= (int)($h['emblemas_final'] ?? 2) ?></span> el último) a todo el grupo<?php if (!empty($h['vendedor'])): ?>; con ellos <?= oe($h['vendedor']) ?> vende ese mismo equipo en Vigilia<?php endif; ?>.
		Se elige en el buscador («Heroica») o en el portal de entrada.</p>
</aside>
<ol class="dungeons">
	<?php foreach ($w['dungeons'] as $d): ?>
	<li class="dungeon" id="<?= oe($d['id']) ?>">
		<div class="dungeon-cab">
			<p class="cifra dungeon-nivel">Niveles <?= oe(otmmo_rango_nivel($d['nivel'])) ?></p>
			<h2><?= oe($d['nombre']) ?></h2>
			<p class="tenue"><?= oe($d['region']) ?> · hasta <?= (int)$d['jugadores'] ?> jugadores<?php if ($d['heroica']): ?> · <span class="marca-heroica">Heroica a nivel <?= (int)($h['nivel'] ?? 100) ?></span><?php endif; ?></p>
		</div>
		<?php if ($d['lema']): ?><p class="dungeon-lema">«<?= oe($d['lema']) ?>»</p><?php endif; ?>
		<?php if ($d['encuentros']): ?>
		<ol class="encuentros">
			<?php foreach ($d['encuentros'] as $k => $e): ?>
			<li><span class="cifra tenue"><?= $k + 1 ?></span> <?= oe($e) ?></li>
			<?php endforeach; ?>
		</ol>
		<?php endif; ?>
		<?php if ($d['jefe']): ?><p class="dungeon-jefe"><span class="fuerte"><?= oe($d['jefe']) ?></span><?php if ($d['mecanicas']): ?><span class="fuerte">:</span> <span class="tenue"><?= oe($d['mecanicas']) ?></span><?php endif; ?></p><?php endif; ?>
		<?php if (isset($w['bestiario']['dungeons'])): ?><p class="dungeon-mas"><a href="<?= oe(getLink('wiki/bestiario/' . $d['id'])) ?>">Élites y jefes en el Bestiario</a></p><?php endif; ?>
	</li>
	<?php endforeach; ?>
</ol>
	<?php
	return;
}

// --- Raids ----------------------------------------------------------------------------------------------------------
if ($seccion === 'raids') {
	$title = 'Raids';
	otmmo_cabecera('Raids', 'Incursiones de nivel 100 para grupos grandes. Están en diseño: todavía no se pueden jugar.', otmmo_arte('region-umbral-de-brasa.png'), $miga);
	?>
<p class="aviso">Estado: <span class="fuerte"><?= oe($w['raids']['estado']) ?></span>. Todavía no están abiertas a todos los jugadores; los números pueden cambiar. Lo poco que se sabe de sus jefes está en el <a href="<?= oe(getLink('wiki/bestiario/raids')) ?>">Bestiario</a>.</p>
<ol class="dungeons">
	<?php foreach ($w['raids']['lista'] as $r): ?>
	<li class="dungeon">
		<div class="dungeon-cab">
			<p class="cifra dungeon-nivel">Nivel <?= oe($r['nivel']) ?> · <?= (int)$r['jugadores'] ?> jugadores · <?= (int)$r['jefes'] ?> jefes</p>
			<h2><?= oe($r['nombre']) ?></h2>
		</div>
		<p class="tenue"><?= oe($r['donde']) ?></p>
	</li>
	<?php endforeach; ?>
</ol>
	<?php
	return;
}

// --- Bestiario ------------------------------------------------------------------------------------------------------
// Todo sale de wiki.json → bestiario. Lo que se guarda en secreto lo decide SECRETOS en scripts/generar-wiki.py: aquí
// solo llega la marca («secreto»), nunca el texto, así que esta página no puede destapar nada por error.
if ($seccion === 'bestiario') {
	$b = $w['bestiario'] ?? [];
	$bdg = $b['dungeons'] ?? [];
	$porId = array_column($w['dungeons'], null, 'id');
	$elegida = $clave !== '' ? $clave : ($bdg[0]['id'] ?? '');
	$vista = null;
	foreach ($bdg as $x) {
		if ($x['id'] === $elegida) $vista = $x;
	}
	if ($elegida !== 'raids' && !$vista) {
		otmmo_no_encontrado('Esa página del bestiario no existe.');
		return;
	}
	$title = 'Bestiario';
	otmmo_cabecera('Bestiario', 'Lo que guarda cada dungeon y cómo sobrevivirle. Hay páginas en blanco a propósito: nadie volvió para escribirlas.', otmmo_arte('region-ruinas-de-ardamar.png'), $miga);

	$hab = $b['elite_habilidades'] ?? [];
	$tipoNombre = ['cuerpo' => 'Cuerpo a cuerpo', 'distancia' => 'A distancia', 'sanador' => 'Sanador', 'bestia' => 'Bestia', 'ninguna' => 'Propia'];
	$romano = [1 => 'I', 2 => 'II', 3 => 'III', 4 => 'IV', 5 => 'V'];
	$epitafios = ['Nadie ha vuelto para contarlo.', 'Las páginas de esta parte están quemadas.', 'Quien lo vio no supo escribirlo.', 'Aquí la tinta se corre.', 'El cronista dejó de escribir en esta línea.'];
	$epitafio = fn(string $semilla): string => $epitafios[crc32($semilla) % count($epitafios)];
	$mult = fn(float $x): string => '×' . rtrim(rtrim(number_format($x, 1, ',', ''), '0'), ',');
	/** «Andanada» y los avisos en mayúsculas se leen como lo que verás en pantalla. */
	$rico = function (string $t): string {
		$h = oe($t);
		$h = preg_replace('/«([^»]+)»/u', '<b class="bst-hab">$1</b>', $h);
		return preg_replace('/(¡[A-ZÁÉÍÓÚÑ ]{3,}!|\b[A-ZÁÉÍÓÚÑ]{4,}(?: [A-ZÁÉÍÓÚÑ]{2,})?\b)/u', '<span class="bst-grito">$1</span>', $h);
	};
	/** Silueta de lo que no se conoce (pixel art dibujado aquí, sin imagen: a = cuerpo, e = brasa de los ojos). */
	$silueta = function (string $clase = ''): string {
		static $px = ['....aaa....', '...aaaaa...', '..aaaaaaa..', '..aa...aa..', '..a.e.e.a..', '..aa...aa..', '.aaaa.aaaa.',
			'aaaaaaaaaaa', 'aaaaaaaaaaa', 'aaaaaaaaaaa', '.aaaaaaaaa.', '.aaaaaaaaa.', '..aaaaaaa..'];
		$r = '';
		foreach ($px as $y => $fila) {
			for ($x = 0; $x < strlen($fila); $x++) {
				if ($fila[$x] !== '.') $r .= '<rect x="' . $x . '" y="' . $y . '" width="1" height="1"' . ($fila[$x] === 'e' ? ' class="ojo"' : '') . '/>';
			}
		}
		return '<svg class="bst-silueta ' . $clase . '" viewBox="0 0 11 13" aria-hidden="true" shape-rendering="crispEdges">' . $r . '</svg>';
	};
	?>
<nav class="pestanas bst-pestanas" aria-label="Dungeon">
	<?php foreach ($bdg as $x): $d = $porId[$x['id']] ?? null; ?>
	<a href="<?= oe(getLink('wiki/bestiario/' . $x['id'])) ?>"<?= $x['id'] === $elegida ? ' aria-current="page"' : '' ?>><?= oe($d['nombre'] ?? $x['id']) ?> <span class="cifra tenue"><?= oe(otmmo_rango_nivel($d['nivel'] ?? null)) ?></span></a>
	<?php endforeach; ?>
	<a class="bst-pestana-raids" href="<?= oe(getLink('wiki/bestiario/raids')) ?>"<?= $elegida === 'raids' ? ' aria-current="page"' : '' ?>>Raids</a>
</nav>
	<?php
	if ($vista) {
		$d = $porId[$vista['id']];
		?>
<header class="bst-cab">
	<p class="cifra dungeon-nivel">Niveles <?= oe(otmmo_rango_nivel($d['nivel'])) ?> · <?= oe($d['region']) ?> · hasta <?= (int)$d['jugadores'] ?> jugadores</p>
	<h2><?= oe($d['nombre']) ?></h2>
	<?php if ($d['lema']): ?><p class="dungeon-lema"><?= oe(preg_replace('/\s*(Tres secciones|Si caes)[^.]*\./u', '', $d['lema'])) ?></p><?php endif; ?>
</header>

<section class="bloque bst-pasillos" aria-labelledby="t-elites">
	<header class="bloque-cab"><h2 id="t-elites">En los pasillos</h2><span class="bloque-nota">todos élite · vida <span class="cifra"><?= $mult($vista['elite']['vida']) ?></span> · daño <span class="cifra"><?= $mult($vista['elite']['danio']) ?></span></span></header>
	<p class="bst-intro">Dentro de una dungeon cada enemigo de los pasillos es <span class="bst-elite">élite</span>: marco dorado en su barra, más vida, golpes que atraviesan mejor la armadura y una habilidad según cómo pelea.</p>
	<div class="tabla-desliza">
	<table class="tabla bst-tabla">
		<thead><tr><th scope="col">Enemigo</th><th scope="col">Pelea</th><th scope="col" class="col-texto">Su habilidad</th><th scope="col" class="num">Vida</th></tr></thead>
		<tbody>
		<?php foreach ($vista['elites'] as $e): $h = $hab[$e['tipo']] ?? null; ?>
			<tr>
				<th scope="row"><?= oe($e['nombre']) ?></th>
				<td class="bst-col-tipo"><span class="bst-tipo bst-tipo-<?= oe($e['tipo']) ?>"><?= oe($tipoNombre[$e['tipo']] ?? $e['tipo']) ?></span></td>
				<td class="col-texto bst-col-hab">
					<?php if ($e['propia'] && $e['tipo'] === 'ninguna'): ?><span class="fuerte">Su propio ritual</span> <span class="tenue">· <?= $rico($e['propia']) ?></span>
					<?php elseif ($h): ?><span class="fuerte"><?= oe($h['nombre']) ?></span> <span class="tenue">· <?= $rico($h['texto']) ?></span><?php endif; ?>
					<?php if ($e['propia'] && $e['tipo'] !== 'ninguna'): ?><span class="sub">Además, <?= !empty($e['aviso']) ? '<span class="bst-grito">' . oe($e['aviso']) . '</span> ' : '' ?><?= oe($e['propia']) ?></span><?php endif; ?>
				</td>
				<td class="num cifra bst-col-vida"><?= $e['vida'] ? otmmo_num((int)$e['vida']) : '—' ?><span class="bst-vida-rotulo"> de vida</span></td>
			</tr>
		<?php endforeach; ?>
		</tbody>
	</table>
	</div>
	<?php if ($vista['camino']): ?>
	<ul class="bst-camino">
		<?php foreach ($vista['camino'] as $a): ?><li><span class="bst-aviso"><?= oe($a['titulo']) ?></span> <span class="fuerte"><?= oe($a['habilidad'] ?? '') ?></span> <span class="tenue"><?= oe($a['consejo'] ?? '') ?></span></li><?php endforeach; ?>
	</ul>
	<?php endif; ?>
</section>

<section class="bloque" aria-labelledby="t-jefes">
	<header class="bloque-cab"><h2 id="t-jefes">Jefes</h2><span class="bloque-nota">duermen hasta el primer golpe</span></header>
	<ol class="bst-jefes">
	<?php foreach ($vista['jefes'] as $j): ?>
		<li class="bst-jefe<?= $j['final'] ? ' es-final' : '' ?><?= $j['secreto'] ? ' es-secreto' : '' ?>" id="<?= oe(otmmo_slug($j['nombre'])) ?>">
			<div class="bst-jefe-cab">
				<span class="bst-num" aria-hidden="true"><?= $romano[$j['orden']] ?? $j['orden'] ?></span>
				<div>
					<p class="bst-jefe-rol"><?= $j['final'] ? 'Jefe final' : ($j['orden'] === 1 ? 'Primer jefe' : 'Segundo jefe') ?><?= $j['lugar'] ? ' · ' . oe($j['lugar']) : '' ?></p>
					<h3><?= oe($j['nombre']) ?></h3>
					<?php if ($j['vida']): ?><p class="bst-jefe-vida tenue">Vida de ficha <span class="cifra"><?= otmmo_num((int)$j['vida']) ?></span><span class="bst-sep"> · </span>se ajusta al grupo</p><?php endif; ?>
				</div>
				<?php if ($j['secreto']): ?><?= $silueta('bst-silueta-jefe') ?><?php endif; ?>
			</div>
			<div class="bst-jefe-cuerpo">
				<?php if ($j['fases']): ?>
				<dl class="bst-fases">
					<?php foreach ($j['fases'] as $f): ?>
					<div class="bst-fase<?= !empty($f['secreto']) ? ' es-secreta' : '' ?>">
						<dt><?= !empty($f['secreto']) && $j['secreto'] ? '???' : oe($f['titulo']) ?></dt>
						<dd><?php if (!empty($f['secreto'])): ?><span class="bst-niebla" aria-hidden="true">??? </span><?= oe($epitafio($j['nombre'] . $f['titulo'])) ?><?php else: ?><?= $rico($f['texto']) ?><?php endif; ?></dd>
					</div>
					<?php endforeach; ?>
				</dl>
				<?php endif; ?>
				<?php if ($j['habilidades']): ?>
				<ul class="bst-habilidades">
					<?php foreach ($j['habilidades'] as $hh): ?><li><span class="fuerte"><?= oe($hh['nombre']) ?></span> <span class="tenue"><?= $rico($hh['texto']) ?></span></li><?php endforeach; ?>
				</ul>
				<?php endif; ?>
				<?php if ($j['avisos']): ?>
				<div class="bst-pantalla">
					<p class="bst-rotulo">Lo que verás en pantalla</p>
					<ul>
						<?php foreach ($j['avisos'] as $a): ?>
						<li><span class="bst-aviso bst-aviso-<?= oe(strtolower((string)$a['tipo'])) ?>"><?= oe($a['titulo']) ?></span><span class="bst-aviso-texto"><?php if ($a['habilidad']): ?><span class="fuerte"><?= oe($a['habilidad']) ?></span><?php endif; ?><?php if ($a['habilidad'] && $a['consejo']): ?><span class="bst-sep"> · </span><?php endif; ?><?php if ($a['consejo']): ?><span class="tenue"><?= oe($a['consejo']) ?></span><?php endif; ?></span></li>
						<?php endforeach; ?>
					</ul>
				</div>
				<?php endif; ?>
				<?php if ($j['heroica']): ?>
				<p class="bst-heroica"><span class="marca-heroica">Heroica</span>
					<?php if ($j['secreto']): ?><span class="tenue"><?= count($j['heroica']) ?> mecánicas más. <?= oe($epitafio($j['nombre'])) ?></span>
					<?php else: ?><span><?= implode('<span class="bst-sep" aria-hidden="true"> · </span>', array_map(fn($m) => '<span class="fuerte">' . oe($m['nombre']) . '</span>' . (!empty($m['texto']) ? ' <span class="tenue">' . oe($m['texto']) . '</span>' : ''), $j['heroica'])) ?></span><?php if (!empty($b['heroica_secreta'])): ?><span class="bst-heroica-nota tenue">Lo que hacen se aprende dentro.</span><?php endif; ?><?php endif; ?>
				</p>
				<?php endif; ?>
			</div>
		</li>
	<?php endforeach; ?>
	</ol>
	<p class="nota">Los nombres de las habilidades son los que salen en el aviso grande del juego. Los porcentajes son de tu vida máxima. En heroica todo se reescala a nivel <?= (int)($w['heroica']['nivel'] ?? 100) ?> y cada jefe suma mecánicas nuevas, siempre avisadas en pantalla. <a href="<?= oe(getLink('wiki/dungeons') . '#' . $vista['id']) ?>">La dungeon en la Wiki</a> · <a href="<?= oe(getLink('wiki/monstruos') . '?region=' . otmmo_slug($d['region'])) ?>">Vida y experiencia de cada criatura</a></p>
</section>
		<?php
		return;
	}

	// Raids: casi todo en blanco, a propósito.
	?>
<p class="bst-intro bst-intro-raids">Más allá del nivel <span class="cifra">100</span> esperan incursiones para grupos grandes. Todavía no están abiertas a todos, y de lo que hay dentro se sabe muy poco.</p>
<ol class="bst-raids">
	<?php foreach ($b['raids'] ?? [] as $r): ?>
	<li class="bst-raid" id="<?= oe($r['id']) ?>">
		<div class="bst-raid-cab">
			<p class="cifra dungeon-nivel">Nivel <?= oe($r['nivel']) ?><?= $r['jugadores'] ? ' · ' . oe((string)$r['jugadores']) . ' jugadores' : '' ?><?= $r['duracion'] ? ' · ' . oe($r['duracion']) . ' min' : '' ?></p>
			<h2><?= oe($r['nombre']) ?></h2>
			<p class="tenue"><?= oe($r['donde']) ?></p>
			<?php if ($r['tema']): ?><p class="bst-raid-tema">Dicen que allí se pelea con <span class="fuerte"><?= oe($r['tema']) ?></span>.</p><?php endif; ?>
			<p class="etiqueta-estado">En preparación</p>
		</div>
		<?php $grupos = !empty($r['alas']) ? $r['alas'] : [['nombre' => null, 'jefes' => $r['jefes']]]; ?>
		<div class="bst-raid-alas">
		<?php foreach ($grupos as $g): ?>
			<div class="bst-ala">
				<?php if ($g['nombre']): ?><p class="bst-rotulo"><?= oe($g['nombre']) ?></p><?php endif; ?>
				<ol class="bst-sellos">
					<?php foreach ($g['jefes'] as $j): ?>
					<li class="bst-sello<?= !empty($j['secreto']) ? ' es-secreto' : '' ?><?= !empty($j['final']) ? ' es-final' : '' ?>">
						<?php if (!empty($j['secreto'])): ?><?= $silueta() ?><span class="bst-sello-nombre">???</span>
						<?php else: ?><span class="bst-sello-nombre fuerte"><?= oe($j['nombre']) ?></span><?php if (!empty($j['pista'])): ?><span class="tenue">«<?= oe($j['pista']) ?>»</span><?php endif; ?><?php endif; ?>
					</li>
					<?php endforeach; ?>
				</ol>
			</div>
		<?php endforeach; ?>
		</div>
		<p class="bst-raid-pie tenue"><?= oe($epitafio($r['nombre'])) ?></p>
	</li>
	<?php endforeach; ?>
</ol>
	<?php
	return;
}

// --- Monstruos ------------------------------------------------------------------------------------------------------
if ($seccion === 'monstruos') {
	$title = 'Monstruos';
	$grupos = [];
	foreach ($w['monstruos'] as $m) {
		$grupos[$m['region']][] = $m;
	}
	$slugs = [];
	foreach (array_keys($grupos) as $r) {
		$slugs[otmmo_slug($r)] = $r;
	}
	$elegida = isset($_GET['region'], $slugs[$_GET['region']]) ? $slugs[$_GET['region']] : array_key_first($grupos);
	$dgNombres = [];
	foreach ($w['dungeons'] as $d) {
		$dgNombres[$d['id']] = $d['nombre'];
	}
	otmmo_cabecera('Monstruos', 'Vida y experiencia de ficha. La experiencia que te llega depende del tramo de nivel: en este juego la mayor parte sale de las misiones.', otmmo_arte('region-bosque-del-tuerto.png'), $miga);
	?>
<nav class="pestanas" aria-label="Región">
	<?php foreach ($slugs as $s => $r): ?>
	<a href="<?= oe(getLink('wiki/monstruos') . '?region=' . $s) ?>"<?= $r === $elegida ? ' aria-current="page"' : '' ?>><?= oe($r) ?></a>
	<?php endforeach; ?>
</nav>
	<?php
	$porLugar = [];
	foreach ($grupos[$elegida] ?? [] as $m) {
		$lugar = $m['dungeon'] ? ($dgNombres[$m['dungeon']] ?? $m['dungeon']) : 'En el mundo';
		$porLugar[$lugar][] = $m;
	}
	foreach ($porLugar as $lugar => $lista): ?>
<section class="bloque">
	<header class="bloque-cab"><h2><?= oe($lugar) ?></h2><span class="bloque-nota"><span class="cifra"><?= count($lista) ?></span></span></header>
	<div class="tabla-desliza">
	<table class="tabla">
		<thead><tr><th scope="col">Nombre</th><th scope="col">Zona</th><th scope="col" class="num">Vida</th><th scope="col" class="num">Experiencia</th></tr></thead>
		<tbody>
		<?php foreach ($lista as $m): ?>
			<tr>
				<th scope="row"><?= oe($m['nombre']) ?><?php if ($m['jefe']): ?> <span class="marca-jefe">Jefe</span><?php endif; ?></th>
				<td class="tenue"><?= oe($m['zona'] ?? '') ?></td>
				<td class="num cifra"><?= otmmo_num((int)$m['vida']) ?></td>
				<td class="num cifra"><?= otmmo_num((int)$m['experiencia']) ?></td>
			</tr>
		<?php endforeach; ?>
		</tbody>
	</table>
	</div>
</section>
	<?php endforeach;
	echo '<p class="nota">Los jefes de dungeon se ajustan además al tamaño del grupo; en heroica, al nivel ' . (int)($w['heroica']['nivel'] ?? 100) . '.</p>';
	return;
}

/** Tabla de hechizos de una clase (también la usa la ficha de clase). */
function otmmo_tabla_hechizos(array $hechizos, callable $espera): void
{
	?>
<div class="tabla-desliza">
<table class="tabla tabla-hechizos">
	<thead><tr><th scope="col" class="num">Nivel</th><th scope="col">Hechizo</th><th scope="col" class="col-texto">Qué hace</th><th scope="col" class="num">Maná</th><th scope="col" class="num">Espera</th></tr></thead>
	<tbody>
	<?php foreach ($hechizos as $h): ?>
		<tr>
			<td class="num cifra"><?= $h['nivel'] ? (int)$h['nivel'] : '—' ?></td>
			<th scope="row"><?= oe($h['nombre']) ?><span class="sub">«<?= oe($h['palabras']) ?>»<?php if ($h['fuente'] === 'inicial'): ?> · de inicio<?php elseif ($h['mision']): ?> · con misión<?php endif; ?></span></th>
			<td class="col-texto tenue"><?= oe($h['texto']) ?></td>
			<td class="num cifra"><?= (int)$h['mana'] ?></td>
			<td class="num cifra"><?= $espera($h['espera']) ?></td>
		</tr>
	<?php endforeach; ?>
	</tbody>
</table>
</div>
	<?php
}
