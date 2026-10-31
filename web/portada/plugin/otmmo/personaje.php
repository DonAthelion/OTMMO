<?php
/**
 * Buscar personaje (ruta personajes, ?nombre=) y ficha (personajes/{nombre}; characters de MyAAC llega aquí).
 * Staff, ocultos, borrados y la cuenta 1 no tienen ficha pública. Los de prueba sí (solo salen de la clasificación).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';
require_once __DIR__ . '/armeria-lib.php';

$busqueda = trim((string)($_REQUEST['nombre'] ?? ($_POST['name'] ?? '')));
$nombre = isset($name) ? str_replace('+', ' ', rawurldecode((string)$name)) : '';

$buscador = function (string $valor) {
	?>
<form class="buscador" method="get" action="<?= oe(getLink('personajes')) ?>" role="search">
	<label for="buscar-nombre" class="oculto-visual">Nombre del personaje</label>
	<input id="buscar-nombre" name="nombre" type="search" placeholder="Nombre del personaje" autocomplete="off" spellcheck="false" maxlength="25" value="<?= oe($valor) ?>">
	<button type="submit" class="boton boton-sec">Buscar</button>
</form>
	<?php
};

if ($nombre === '') {
	$title = 'Personajes';
	$parecidos = [];
	if ($busqueda !== '') {
		$st = $db->prepare('SELECT `p`.`name` FROM `players` `p` WHERE ' . otmmo_filtro_publico() . ' AND `p`.`name` = ?');
		$st->execute([$busqueda]);
		if ($exacto = $st->fetchColumn()) {
			header('Location: ' . getLink('personajes/' . rawurlencode($exacto)));
			exit;
		}
		$st = $db->prepare('SELECT `p`.`name`, `p`.`vocation`, `p`.`level` FROM `players` `p` WHERE ' . otmmo_filtro_publico()
			. ' AND `p`.`name` LIKE ? ORDER BY `p`.`level` DESC LIMIT 20');
		$st->execute(['%' . strtr($busqueda, ['\\' => '\\\\', '%' => '\\%', '_' => '\\_']) . '%']);
		$parecidos = $st->fetchAll(PDO::FETCH_ASSOC);
	}
	?>
<header class="cab-pagina">
	<h1>Personajes</h1>
	<p class="bajada">Busca a cualquier jugador por su nombre.</p>
</header>
<?php $buscador($busqueda); ?>
<?php if ($busqueda !== ''): ?>
	<?php if (!$parecidos): ?>
	<p class="vacio">No hay ningún personaje que se llame «<?= oe($busqueda) ?>».</p>
	<?php else: ?>
	<p class="tenue">Ninguno se llama exactamente «<?= oe($busqueda) ?>». Parecidos:</p>
	<table class="tabla">
		<thead><tr><th scope="col">Personaje</th><th scope="col">Clase</th><th scope="col" class="num">Nivel</th></tr></thead>
		<tbody>
		<?php foreach ($parecidos as $p): ?>
			<tr><td><?= otmmo_enlace_personaje($p['name']) ?></td><td class="tenue"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></td><td class="num cifra fuerte"><?= (int)$p['level'] ?></td></tr>
		<?php endforeach; ?>
		</tbody>
	</table>
	<?php endif; ?>
<?php endif; ?>
	<?php
	return;
}

$st = $db->prepare('SELECT `p`.`id`, `p`.`name`, `p`.`vocation`, `p`.`level`, `p`.`experience`, `p`.`sex`, `p`.`town_id`, `p`.`created`,'
	. ' `p`.`lastlogin`, `p`.`healthmax`, `p`.`manamax`, `p`.`maglevel`, `p`.`skill_fist`, `p`.`skill_club`, `p`.`skill_sword`, `p`.`skill_axe`, `p`.`skill_dist`, `p`.`skill_shielding`, `t`.`name` AS `ciudad`, (`o`.`player_id` IS NOT NULL) AS `en_linea`'
	. ' FROM `players` `p` LEFT JOIN `towns` `t` ON `t`.`id` = `p`.`town_id` LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id`'
	. ' WHERE ' . otmmo_filtro_publico() . ' AND `p`.`name` = ?');
$st->execute([$nombre]);
$pj = $st->fetch(PDO::FETCH_ASSOC);
if (!$pj) {
	otmmo_no_encontrado('No hay ningún personaje que se llame «' . $nombre . '».');
	$buscador($nombre);
	return;
}
$otmmoAncho = true; // ficha a todo el ancho (muñeco de equipo), sin columna lateral
$title = $pj['name'];
$pid = (int)$pj['id'];
$clase = otmmo_nombre_vocacion((int)$pj['vocation']);
$claveClase = OTMMO_AR_CLAVE_CLASE[OTMMO_AR_CLASE_BASE[(int)$pj['vocation']] ?? 0] ?? '';

$grTablas = otmmo_gr_tablas($db);
$st = $db->prepare('SELECT `g`.`name` AS `gremio`, ' . otmmo_gr_nombre_rango($grTablas) . ' AS `rango` FROM `guild_membership` `m` JOIN `guilds` `g` ON `g`.`id` = `m`.`guild_id`'
	. ' JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id`'
	. ($grTablas ? ' LEFT JOIN `otmmo_gremio_rangos` `x` ON `x`.`rank_id` = `r`.`id`' : '') . ' WHERE `m`.`player_id` = ?');
$st->execute([$pid]);
$gremio = $st->fetch(PDO::FETCH_ASSOC);

$logrosInfo = otmmo_logros_info();
$resumenLogros = otmmo_ar_logros($pid);
$logros = [];
if ($db->hasTable('otmmo_logros')) {
	$st = $db->prepare('SELECT `logro`, `fecha` FROM `otmmo_logros` WHERE `player_id` = ? ORDER BY `fecha` DESC');
	$st->execute([$pid]);
	$logros = $st->fetchAll(PDO::FETCH_ASSOC);
}

// Equipo (antes Armería): solo si es público por reglas (no de prueba) y no lo ocultó en Mi cuenta.
$eqPublico = isset(otmmo_ar_publicos([$pid])[$pid]);
$eqOculto = $eqPublico && otmmo_ar_oculta($pid);
$eq = $eqPublico && !$eqOculto ? otmmo_ar_equipo([$pid => $pj])[$pid] : null;
if ($eq) {
	$bonus = $eq['bonus'];
	$rama = otmmo_ar_talentos($pid);
	$oficios = otmmo_ar_profesiones($pid);
	$cal = otmmo_ar_calidades();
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
}

$st = $db->prepare('SELECT `time`, `level`, `killed_by`, `is_player`, `mostdamage_by`, `mostdamage_is_player` FROM `player_deaths` WHERE `player_id` = ? ORDER BY `time` DESC LIMIT 10');
$st->execute([$pid]);
$muertes = $st->fetchAll(PDO::FETCH_ASSOC);
$asesino = function (string $quien, bool $esJugador): string {
	return $esJugador ? otmmo_enlace_personaje($quien) : oe($quien);
};
?>
<div class="ar-pagina">
<header class="cab-pagina ar-cab">
	<div class="ar-cab-texto">
		<p class="miga"><a href="<?= oe(getLink('personajes')) ?>">Personajes</a></p>
		<h1><?= oe($pj['name']) ?><?php if ($resumenLogros['titulo'] !== ''): ?> <span class="ar-titulo"><?= oe($resumenLogros['titulo']) ?></span><?php endif; ?></h1>
		<p class="bajada">
			<?= oe($clase) ?><?php if (!empty($rama)): ?> · <?= oe($rama['nombre']) ?><?php endif; ?> de nivel <span class="cifra"><?= (int)$pj['level'] ?></span><?php if ($gremio): ?> · <?= oe(otmmo_rango($gremio['rango'])) ?> de <a href="<?= oe(getLink('gremios/' . rawurlencode($gremio['gremio']))) ?>"><?= oe($gremio['gremio']) ?></a><?php endif; ?>
		</p>
		<p class="ficha-estado<?= $pj['en_linea'] ? ' es-arriba' : '' ?>"><span class="luz<?= $pj['en_linea'] ? ' es-arriba' : '' ?>" aria-hidden="true"></span><?php if ($pj['en_linea']): ?>En línea ahora<?php else: ?>Desconectado<?= (int)$pj['lastlogin'] > 0 ? ' · última conexión ' . oe(otmmo_hace((int)$pj['lastlogin'])) : '' ?><?php endif; ?></p>
	</div>
	<?php if ($eq): ?>
	<p class="ar-puntos"><span class="ar-puntos-cifra cifra"><?= (int)$eq['puntuacion'] ?></span><span class="ar-puntos-texto">Puntuación de equipo</span></p>
	<?php endif; ?>
</header>

<dl class="datos datos-4">
	<div><dt>Experiencia</dt><dd class="cifra"><?= otmmo_num((int)$pj['experience']) ?></dd></div>
	<div><dt>Ciudad</dt><dd><?= oe($pj['ciudad'] ?? 'Sin ciudad') ?></dd></div>
	<div><dt>Sexo</dt><dd><?= (int)$pj['sex'] === 1 ? 'Hombre' : 'Mujer' ?></dd></div>
	<div><dt>Creado</dt><dd><?= (int)$pj['created'] > 0 ? otmmo_fecha((int)$pj['created']) : '<span class="tenue">Antes de la web</span>' ?></dd></div>
</dl>

<?php if ($eq): ?>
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
	<div class="ar-columna">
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

		<section class="ar-panel" aria-labelledby="t-profesion">
			<h2 id="t-profesion" class="ar-panel-titulo">Profesión</h2>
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
</div>
<?php elseif ($eqOculto): ?>
<p class="ar-privada">Este personaje mantiene su equipo, sus atributos y sus talentos en privado.</p>
<?php endif; ?>

<section class="bloque ar-logros" aria-labelledby="t-logros">
	<header class="bloque-cab">
		<h2 id="t-logros">Logros</h2>
		<span class="bloque-nota"><span class="cifra"><?= count($logros) ?></span> de <span class="cifra"><?= (int)$resumenLogros['total'] ?></span> · <span class="cifra"><?= (int)$resumenLogros['puntos'] ?></span> puntos</span>
	</header>
	<?php if ($resumenLogros['titulos']): ?>
	<ul class="ar-titulos" aria-label="Títulos">
		<?php foreach ($resumenLogros['titulos'] as $t): ?><li class="<?= $t === $resumenLogros['titulo'] ? 'es-actual' : '' ?>"><?= oe($t) ?></li><?php endforeach; ?>
	</ul>
	<?php endif; ?>
	<?php if (!$logros): ?>
	<p class="vacio">Todavía no tiene logros.</p>
	<?php else: ?>
	<ol class="filas">
		<?php foreach ($logros as $l): $info = $logrosInfo[$l['logro']] ?? ['nombre' => $l['logro'], 'texto' => '', 'titulo' => '']; ?>
		<li class="fila-logro">
			<span class="fila-quien"><?= oe($info['nombre']) ?></span>
			<span class="fila-que tenue"><?= oe($info['texto']) ?><?php if ($info['titulo'] !== ''): ?> Título «<?= oe($info['titulo']) ?>».<?php endif; ?></span>
			<time class="fila-cuando cifra" datetime="<?= date('c', (int)$l['fecha']) ?>"><?= otmmo_fecha((int)$l['fecha']) ?></time>
		</li>
		<?php endforeach; ?>
	</ol>
	<?php endif; ?>
</section>

<section class="bloque" aria-labelledby="t-muertes">
	<header class="bloque-cab">
		<h2 id="t-muertes">Muertes recientes</h2>
	</header>
	<?php if (!$muertes): ?>
	<p class="vacio">No ha muerto nunca. Por ahora.</p>
	<?php else: ?>
	<ol class="filas">
		<?php foreach ($muertes as $m): ?>
		<li class="fila-muerte">
			<span class="fila-quien">Nivel <span class="cifra"><?= (int)$m['level'] ?></span></span>
			<span class="fila-que">Por <?= $asesino($m['killed_by'], (bool)$m['is_player']) ?><?php if ($m['mostdamage_by'] !== '' && $m['mostdamage_by'] !== $m['killed_by']): ?> y <?= $asesino($m['mostdamage_by'], (bool)$m['mostdamage_is_player']) ?><?php endif; ?></span>
			<time class="fila-cuando cifra" datetime="<?= date('c', (int)$m['time']) ?>"><?= otmmo_fecha((int)$m['time'], true) ?></time>
		</li>
		<?php endforeach; ?>
	</ol>
	<?php endif; ?>
</section>
</div>
