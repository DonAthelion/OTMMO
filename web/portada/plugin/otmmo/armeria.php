<?php
/**
 * Armería de un personaje (ruta armeria/{nombre}; enlazada desde la ficha, la clasificación y los gremios), como la de
 * World of Warcraft: muñeco con lo que lleva puesto (calidad, índice de objeto y ficha de cada pieza), puntuación de
 * equipo, atributos, rama y talentos, profesión, logros y título. Cálculos y datos: armeria-lib.php.
 * Sin armería pública: staff, ocultos, de prueba (404) y quien la ocultó en Mi cuenta (aviso discreto).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/armeria-lib.php';

$otmmoAncho = true;
$nombre = isset($name) ? str_replace('+', ' ', rawurldecode((string)$name)) : '';
$st = $db->prepare('SELECT `p`.`id`, `p`.`name`, `p`.`vocation`, `p`.`level`, `p`.`healthmax`, `p`.`manamax`, `p`.`maglevel`, `p`.`skill_fist`,'
	. ' `p`.`skill_club`, `p`.`skill_sword`, `p`.`skill_axe`, `p`.`skill_dist`, `p`.`skill_shielding`, (`o`.`player_id` IS NOT NULL) AS `en_linea`'
	. ' FROM `players` `p` LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id` WHERE ' . otmmo_filtro_clasificacion() . ' AND `p`.`name` = ?');
$st->execute([$nombre]);
$pj = $st->fetch(PDO::FETCH_ASSOC);
if (!$pj) {
	otmmo_no_encontrado('No hay ninguna armería pública de «' . $nombre . '».');
	return;
}
$pid = (int)$pj['id'];
$title = 'Armería de ' . $pj['name'];
$enlaceFicha = getLink('personajes/' . rawurlencode($pj['name']));
$clase = otmmo_nombre_vocacion((int)$pj['vocation']);
$claveClase = OTMMO_AR_CLAVE_CLASE[OTMMO_AR_CLASE_BASE[(int)$pj['vocation']] ?? 0] ?? '';

if (otmmo_ar_oculta($pid)) {
	?>
<div class="ar-pagina">
<header class="cab-pagina">
	<p class="miga"><a href="<?= oe(getLink('personajes')) ?>">Personajes</a> · <a href="<?= oe($enlaceFicha) ?>"><?= oe($pj['name']) ?></a></p>
	<h1><?= oe($pj['name']) ?></h1>
	<p class="bajada"><?= oe($clase) ?> de nivel <span class="cifra"><?= (int)$pj['level'] ?></span></p>
</header>
<p class="ar-privada">Este personaje mantiene su armería en privado.</p>
<p><a class="boton boton-sec" href="<?= oe($enlaceFicha) ?>">Ver su ficha</a></p>
</div>
	<?php
	return;
}

$eq = otmmo_ar_equipo([$pid => $pj])[$pid];
$bonus = $eq['bonus'];
$rama = otmmo_ar_talentos($pid);
$oficios = otmmo_ar_profesiones($pid);
$logros = otmmo_ar_logros($pid);
$cal = otmmo_ar_calidades();
$grTablas = otmmo_gr_tablas($db);
$st = $db->prepare('SELECT `g`.`name` AS `gremio`, ' . otmmo_gr_nombre_rango($grTablas) . ' AS `rango` FROM `guild_membership` `m` JOIN `guilds` `g` ON `g`.`id` = `m`.`guild_id`'
	. ' JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id`'
	. ($grTablas ? ' LEFT JOIN `otmmo_gremio_rangos` `x` ON `x`.`rank_id` = `r`.`id`' : '') . ' WHERE `m`.`player_id` = ?');
$st->execute([$pid]);
$gremio = $st->fetch(PDO::FETCH_ASSOC);

$totalPieza = ['armadura' => 0, 'ataque' => 0, 'defensa' => 0];
foreach ($eq['ranuras'] as $p) {
	foreach ($p['valores'] as $col => $v) $totalPieza[$col] += $v;
}
$nombreCalidad = fn(int $q): string => $q ? $cal[$q]['nombre'] : 'común';
$signo = fn(int $v): string => ($v > 0 ? '+' : '') . $v;

/** Una ranura del muñeco: icono con el marco de su calidad, nombre, índice y la ficha de la pieza (al pasar o enfocar). */
$ranura = function (int $slot) use ($eq, $nombreCalidad, $signo): void {
	$r = OTMMO_AR_RANURAS[$slot];
	$p = $eq['ranuras'][$slot] ?? null;
	if (!$p) {
		echo '<li class="ar-ranura es-vacia"><span class="ar-icono" aria-hidden="true"></span><span class="ar-texto">'
			. '<span class="ar-nombre">' . oe($r['nombre']) . '</span><span class="ar-linea">Vacía</span></span></li>';
		return;
	}
	$id = 'tip-' . $r['clave'];
	$icono = otmmo_ar_icono($p['id']);
	$linea = array_filter([$p['indice'] !== null ? 'Nivel de objeto ' . $p['indice'] : '', $p['tipo'] ?: $r['nombre']]);
	?>
	<li class="ar-ranura q<?= $p['calidad'] ?><?= $p['puede'] ? '' : ' no-cuenta' ?>" tabindex="0" aria-describedby="<?= $id ?>">
		<span class="ar-icono"><?php if ($icono): ?><img src="<?= oe($icono) ?>" alt="" width="64" height="64" loading="lazy" decoding="async"><?php endif; ?><?php if ($p['cantidad'] > 1): ?><span class="ar-cantidad cifra"><?= (int)$p['cantidad'] ?></span><?php endif; ?></span>
		<span class="ar-texto">
			<span class="ar-nombre"><?= oe($p['nombre']) ?></span>
			<span class="ar-linea"><?= oe(implode(' · ', $linea)) ?></span>
		</span>
		<div class="ar-tip" role="tooltip" id="<?= $id ?>">
			<p class="ar-tip-nombre"><?= oe($p['nombre']) ?></p>
			<p class="ar-tip-calidad"><?= oe(mb_strtoupper(mb_substr($nombreCalidad($p['calidad']), 0, 1)) . mb_substr($nombreCalidad($p['calidad']), 1)) ?></p>
			<?php if ($p['indice'] !== null): ?><p class="ar-tip-indice">Nivel de objeto <span class="cifra"><?= (int)$p['indice'] ?></span></p><?php endif; ?>
			<p class="ar-tip-fila"><span><?= oe($r['nombre']) ?></span><span><?= oe($p['tipo']) ?></span></p>
			<?php foreach ($p['valores'] as $col => $v): ?><p class="ar-tip-valor"><span class="cifra"><?= (int)$v ?></span> de <?= oe($col) ?></p><?php endforeach; ?>
			<?php if ($p['bonus'] || $p['pvp']): ?>
			<ul class="ar-tip-bonus">
				<?php foreach ($p['bonus'] as $col => $v): ?><li class="<?= $v < 0 ? 'es-castigo' : '' ?>"><span class="cifra"><?= $signo($v) ?></span> <?= oe(OTMMO_AR_STATS[$col]) ?></li><?php endforeach; ?>
				<?php foreach ($p['pvp'] as $col => $v): ?><li class="es-pvp"><span class="cifra"><?= $signo($v) ?> %</span> <?= oe(OTMMO_AR_PVP[$col]) ?> <span class="tenue">(contra jugadores)</span></li><?php endforeach; ?>
			</ul>
			<?php endif; ?>
			<?php if ($p['nivel'] > 0 || $p['clases'] !== 'Todas las clases'): ?>
			<p class="ar-tip-requisito"><?= oe($p['clases']) ?><?= $p['nivel'] > 0 ? ' · nivel ' . (int)$p['nivel'] : '' ?></p>
			<?php endif; ?>
			<?php if (!$p['puede']): ?><p class="ar-tip-aviso"><?= oe($p['motivo']) ?> No suma a sus estadísticas.</p><?php endif; ?>
			<?php if ($p['desc']): ?><p class="ar-tip-desc"><?= oe($p['desc']) ?></p><?php endif; ?>
		</div>
	</li>
	<?php
};

$cuerpo = max((int)$pj['skill_sword'], (int)$pj['skill_axe'], (int)$pj['skill_club'], (int)$pj['skill_fist']);
$atributos = [
	['Vida', (int)$pj['healthmax'], $bonus['vida'] ?? 0, 'es-vida'],
	['Maná', (int)$pj['manamax'], $bonus['mana'] ?? 0, 'es-mana'],
	['Nivel mágico', (int)$pj['maglevel'], $bonus['nivel_magico'] ?? 0, ''],
	['Cuerpo a cuerpo', $cuerpo, $bonus['cuerpo'] ?? 0, ''],
	['Distancia', (int)$pj['skill_dist'], $bonus['distancia'] ?? 0, ''],
	['Escudo', (int)$pj['skill_shielding'], $bonus['escudo'] ?? 0, ''],
];
$region = otmmo_ar_region((int)$pj['level']);
$retrato = $claveClase ? otmmo_arte('clase-' . $claveClase . '.png') : null;
$color = $rama['color'] ?? '';
?>
<div class="ar-pagina">
<header class="cab-pagina ar-cab">
	<div class="ar-cab-texto">
		<p class="miga"><a href="<?= oe(getLink('personajes')) ?>">Personajes</a> · <a href="<?= oe($enlaceFicha) ?>"><?= oe($pj['name']) ?></a></p>
		<h1><?= oe($pj['name']) ?><?php if ($logros['titulo'] !== ''): ?> <span class="ar-titulo"><?= oe($logros['titulo']) ?></span><?php endif; ?></h1>
		<p class="bajada">
			<?= oe($clase) ?><?php if ($rama): ?> · <?= oe($rama['nombre']) ?><?php endif; ?> de nivel <span class="cifra"><?= (int)$pj['level'] ?></span><?php if ($gremio): ?> · <?= oe(otmmo_rango($gremio['rango'])) ?> de <a href="<?= oe(getLink('gremios/' . rawurlencode($gremio['gremio']))) ?>"><?= oe($gremio['gremio']) ?></a><?php endif; ?>
			<?php if ($pj['en_linea']): ?><span class="ar-linea-ahora"><span class="luz es-arriba" aria-hidden="true"></span>En línea</span><?php endif; ?>
		</p>
	</div>
	<p class="ar-puntos"><span class="ar-puntos-cifra cifra"><?= (int)$eq['puntuacion'] ?></span><span class="ar-puntos-texto">Puntuación de equipo</span></p>
</header>

<section class="ar-muneco" aria-labelledby="t-equipo"<?= $color ? ' style="--rama: ' . oe($color) . '"' : '' ?>>
	<h2 id="t-equipo" class="oculto-visual">Equipo</h2>
	<ul class="ar-col ar-col-izq">
		<?php foreach ([1, 2, 4, 7, 8] as $s) $ranura($s); ?>
	</ul>
	<figure class="ar-escena">
		<?php if ($region): ?><img class="ar-escena-fondo" src="<?= oe($region) ?>" alt="" width="320" height="180" decoding="async"><?php endif; ?>
		<?php if ($retrato): ?><img class="ar-escena-retrato" src="<?= oe($retrato) ?>" alt="Retrato de <?= oe($clase) ?>" width="128" height="128" decoding="async"><?php endif; ?>
		<figcaption class="ar-escena-pie">
			<?php if ($rama): ?>
			<span class="ar-rama"><span class="ar-rama-marca" aria-hidden="true"></span><?= oe($rama['nombre']) ?></span>
			<span class="tenue"><?= oe($rama['rol']) ?></span>
			<?php else: ?>
			<span class="ar-rama"><?= oe($clase) ?></span>
			<span class="tenue"><?= (int)$pj['level'] < 10 ? 'Elige su rama a nivel 10' : 'Sin rama elegida' ?></span>
			<?php endif; ?>
		</figcaption>
	</figure>
	<ul class="ar-col ar-col-der">
		<?php foreach ([5, 6, 9, 10, 3] as $s) $ranura($s); ?>
	</ul>
</section>
<?php if (!$eq['ranuras'] || array_keys($eq['ranuras']) === [3]): ?>
<p class="nota">Todavía no lleva nada puesto que se pueda mirar.</p>
<?php endif; ?>

<div class="ar-paneles">
	<section class="ar-panel" aria-labelledby="t-atributos">
		<h2 id="t-atributos" class="ar-panel-titulo">Atributos</h2>
		<dl class="ar-atributos">
			<?php foreach ($atributos as [$etq, $base, $extra, $clase_]): ?>
			<div class="<?= $clase_ ?>">
				<dt><?= oe($etq) ?></dt>
				<dd><span class="cifra"><?= otmmo_num($base + $extra) ?></span><?php if ($extra): ?> <span class="ar-del-equipo cifra"><?= $signo($extra) ?></span><?php endif; ?></dd>
			</div>
			<?php endforeach; ?>
		</dl>
		<dl class="ar-atributos ar-atributos-equipo">
			<?php foreach (['armadura' => 'Armadura', 'ataque' => 'Ataque', 'defensa' => 'Defensa'] as $col => $etq): ?>
			<div><dt><?= $etq ?></dt><dd class="cifra"><?= (int)$totalPieza[$col] ?></dd></div>
			<?php endforeach; ?>
			<?php if (!empty($bonus['velocidad'])): ?><div><dt>Velocidad</dt><dd class="cifra"><?= $signo((int)$bonus['velocidad']) ?></dd></div><?php endif; ?>
			<?php foreach (OTMMO_AR_PVP as $col => $etq): if (empty($bonus[$col])) continue; ?>
			<div><dt><?= oe(ucfirst($etq)) ?></dt><dd class="cifra"><?= $signo((int)$bonus[$col]) ?> %</dd></div>
			<?php endforeach; ?>
		</dl>
		<p class="ar-nota-chica">Las cifras en dorado son lo que suma el equipo. Los talentos y los efectos del momento no están incluidos.</p>
	</section>

	<section class="ar-panel ar-panel-talentos" aria-labelledby="t-talentos"<?= $color ? ' style="--rama: ' . oe($color) . '"' : '' ?>>
		<h2 id="t-talentos" class="ar-panel-titulo">Talentos<?php if ($rama): ?> <span class="ar-panel-nota cifra"><?= (int)$rama['gastados'] ?> <?= (int)$rama['gastados'] === 1 ? 'punto' : 'puntos' ?></span><?php endif; ?></h2>
		<?php if (!$rama): ?>
		<p class="vacio"><?= (int)$pj['level'] < 10 ? 'Elegirá su rama al llegar a nivel 10.' : 'Todavía no ha elegido rama.' ?></p>
		<?php else: ?>
		<p class="ar-rama-lema"><span class="ar-rama-nombre"><?= oe($rama['nombre']) ?></span> <?= oe($rama['lema']) ?></p>
		<p class="ar-firma">Habilidad propia: <strong><?= oe($rama['firma']['nombre']) ?></strong></p>
		<ol class="ar-arbol" aria-label="Árbol de <?= oe($rama['nombre']) ?>">
			<?php foreach ($rama['talentos'] as $t): $n = (int)($rama['rangos'][$t['id']] ?? 0); ?>
			<li class="ar-talento<?= $n > 0 ? ' es-elegido' : '' ?><?= $t['tipo'] === 'activa' ? ' es-activa' : '' ?>" style="grid-row: <?= (int)$t['fila'] ?>; grid-column: <?= (int)$t['col'] ?>" tabindex="0" aria-describedby="tal-<?= oe($t['id']) ?>">
				<span class="ar-talento-rango cifra"><?= $n ?>/<?= (int)$t['rangos'] ?></span>
				<span class="ar-talento-nombre"><?= oe($t['nombre']) ?></span>
				<span class="ar-tip ar-tip-talento" role="tooltip" id="tal-<?= oe($t['id']) ?>">
					<span class="ar-tip-nombre"><?= oe($t['nombre']) ?></span>
					<span class="ar-tip-calidad">Rango <?= $n ?> de <?= (int)$t['rangos'] ?><?= $t['tipo'] === 'activa' ? ' · habilidad activa' : '' ?></span>
					<span class="ar-tip-desc"><?= oe(otmmo_ar_efecto($t['efecto'], $n)) ?></span>
				</span>
			</li>
			<?php endforeach; ?>
		</ol>
		<?php endif; ?>
	</section>

	<section class="ar-panel" aria-labelledby="t-logros-ar">
		<h2 id="t-logros-ar" class="ar-panel-titulo">Logros</h2>
		<p class="ar-logros-cifras"><span class="cifra ar-grande"><?= (int)$logros['conseguidos'] ?></span> de <span class="cifra"><?= (int)$logros['total'] ?></span> · <span class="cifra"><?= (int)$logros['puntos'] ?></span> puntos</p>
		<?php if ($logros['titulos']): ?>
		<p class="ar-sub">Títulos</p>
		<ul class="ar-titulos">
			<?php foreach ($logros['titulos'] as $t): ?><li class="<?= $t === $logros['titulo'] ? 'es-actual' : '' ?>"><?= oe($t) ?></li><?php endforeach; ?>
		</ul>
		<?php endif; ?>
		<?php if ($logros['recientes']): ?>
		<p class="ar-sub">Recientes</p>
		<ul class="ar-recientes">
			<?php foreach ($logros['recientes'] as $l): ?>
			<li><span><?= oe($l['nombre']) ?></span><time class="tenue cifra" datetime="<?= date('c', $l['fecha']) ?>"><?= otmmo_fecha($l['fecha']) ?></time></li>
			<?php endforeach; ?>
		</ul>
		<?php else: ?>
		<p class="vacio">Todavía no tiene logros.</p>
		<?php endif; ?>

		<h2 class="ar-panel-titulo ar-panel-titulo-2">Profesión</h2>
		<?php if (!$oficios): ?>
		<p class="vacio">Sin profesión.</p>
		<?php else: ?>
		<ul class="ar-oficios">
			<?php foreach ($oficios as $o): ?>
			<li><span><?= oe($o['nombre']) ?><?php if (!$o['principal']): ?> <span class="tenue">(libre)</span><?php endif; ?></span><span class="ar-oficio-nivel"><span class="cifra"><?= (int)$o['nivel'] ?></span> <span class="tenue">de <?= OTMMO_AR_NIVEL_OFICIO_MAX ?></span></span>
				<span class="ar-barra" aria-hidden="true"><span style="width: <?= round(100 * $o['nivel'] / OTMMO_AR_NIVEL_OFICIO_MAX) ?>%"></span></span></li>
			<?php endforeach; ?>
		</ul>
		<?php endif; ?>
	</section>
</div>
</div>
