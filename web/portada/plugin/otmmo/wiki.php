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
	'clases' => ['Clases', 'Cinco clases, tres ramas de talento cada una.'],
	'hechizos' => ['Hechizos', 'Los que tiene cada clase al empezar y los que enseña su maestro.'],
	'regiones' => ['Regiones', 'Diez regiones, del nivel 1 al 100.'],
	'dungeons' => ['Dungeons', 'Once dungeons para grupos de 4, todas con versión heroica.'],
	'raids' => ['Raids', 'Incursiones de nivel 100: todavía en diseño.'],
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
		'dungeons' => count($w['dungeons']) . ' dungeons y ' . count(array_filter($w['dungeons'], fn($d) => $d['heroica'])) . ' heroicas',
		'raids' => count($w['raids']['lista']) . ' en diseño',
		'monstruos' => count($w['monstruos']) . ' criaturas',
	];
	// La misma ilustración que la cabecera de cada sección.
	$artes = ['clases' => 'region-isla-de-la-raiz-antigua.png', 'hechizos' => 'region-bovedas-de-micelio.png', 'regiones' => 'region-tierras-altas.png',
		'dungeons' => 'region-marismas-de-cenagal.png', 'raids' => 'region-umbral-de-brasa.png', 'monstruos' => 'region-bosque-del-tuerto.png'];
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
				<li><span class="cifra tenue">nv <?= (int)$a['nivel'] ?></span> <span class="fuerte"><?= oe($a['nombre']) ?></span> <span class="tenue">— <?= oe($a['texto']) ?></span></li>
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
		<?php if ($d['jefe']): ?><p class="dungeon-jefe"><span class="fuerte"><?= oe($d['jefe']) ?></span><?php if ($d['mecanicas']): ?> <span class="tenue">— <?= oe($d['mecanicas']) ?></span><?php endif; ?></p><?php endif; ?>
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
<p class="aviso">Estado: <span class="fuerte">en diseño</span>. Nada de esto está en el juego todavía; los números pueden cambiar.</p>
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
