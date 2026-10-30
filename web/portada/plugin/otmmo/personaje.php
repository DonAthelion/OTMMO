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
	. ' `p`.`lastlogin`, `t`.`name` AS `ciudad`, (`o`.`player_id` IS NOT NULL) AS `en_linea`'
	. ' FROM `players` `p` LEFT JOIN `towns` `t` ON `t`.`id` = `p`.`town_id` LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id`'
	. ' WHERE ' . otmmo_filtro_publico() . ' AND `p`.`name` = ?');
$st->execute([$nombre]);
$pj = $st->fetch(PDO::FETCH_ASSOC);
if (!$pj) {
	otmmo_no_encontrado('No hay ningún personaje que se llame «' . $nombre . '».');
	$buscador($nombre);
	return;
}
$title = $pj['name'];
$pid = (int)$pj['id'];

$grTablas = otmmo_gr_tablas($db);
$st = $db->prepare('SELECT `g`.`name` AS `gremio`, ' . otmmo_gr_nombre_rango($grTablas) . ' AS `rango` FROM `guild_membership` `m` JOIN `guilds` `g` ON `g`.`id` = `m`.`guild_id`'
	. ' JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id`'
	. ($grTablas ? ' LEFT JOIN `otmmo_gremio_rangos` `x` ON `x`.`rank_id` = `r`.`id`' : '') . ' WHERE `m`.`player_id` = ?');
$st->execute([$pid]);
$gremio = $st->fetch(PDO::FETCH_ASSOC);

$logrosInfo = otmmo_logros_info();
$logros = [];
if ($db->hasTable('otmmo_logros')) {
	$st = $db->prepare('SELECT `logro`, `fecha` FROM `otmmo_logros` WHERE `player_id` = ? ORDER BY `fecha` DESC');
	$st->execute([$pid]);
	$logros = $st->fetchAll(PDO::FETCH_ASSOC);
}

// Armería: solo si es pública por reglas (no de prueba) y no la ocultó en Mi cuenta.
$arPublica = isset(otmmo_ar_publicos([$pid])[$pid]);
$arOculta = $arPublica && otmmo_ar_oculta($pid);
$arEquipo = $arPublica && !$arOculta ? otmmo_ar_equipo([$pid => $pj])[$pid] : null;

$st = $db->prepare('SELECT `time`, `level`, `killed_by`, `is_player`, `mostdamage_by`, `mostdamage_is_player` FROM `player_deaths` WHERE `player_id` = ? ORDER BY `time` DESC LIMIT 10');
$st->execute([$pid]);
$muertes = $st->fetchAll(PDO::FETCH_ASSOC);
$asesino = function (string $quien, bool $esJugador): string {
	return $esJugador ? otmmo_enlace_personaje($quien) : oe($quien);
};
?>
<header class="cab-pagina cab-ficha">
	<div>
		<p class="miga"><a href="<?= oe(getLink('personajes')) ?>">Personajes</a></p>
		<h1><?= oe($pj['name']) ?></h1>
		<p class="bajada"><?= oe(otmmo_nombre_vocacion((int)$pj['vocation'])) ?> de nivel <span class="cifra"><?= (int)$pj['level'] ?></span></p>
	</div>
	<p class="estado-pj <?= $pj['en_linea'] ? 'es-arriba' : '' ?>"><span class="luz" aria-hidden="true"></span><?= $pj['en_linea'] ? 'En línea' : 'Desconectado' ?></p>
</header>

<dl class="datos">
	<div><dt>Experiencia</dt><dd class="cifra"><?= otmmo_num((int)$pj['experience']) ?></dd></div>
	<div><dt>Sexo</dt><dd><?= (int)$pj['sex'] === 1 ? 'Hombre' : 'Mujer' ?></dd></div>
	<div><dt>Ciudad</dt><dd><?= oe($pj['ciudad'] ?? 'Sin ciudad') ?></dd></div>
	<div><dt>Gremio</dt><dd><?php if ($gremio): ?><?= oe(otmmo_rango($gremio['rango'])) ?> de <a href="<?= oe(getLink('gremios/' . rawurlencode($gremio['gremio']))) ?>"><?= oe($gremio['gremio']) ?></a><?php else: ?><span class="tenue">Ninguno</span><?php endif; ?></dd></div>
	<div><dt>Creado</dt><dd><?= (int)$pj['created'] > 0 ? otmmo_fecha((int)$pj['created']) : '<span class="tenue">Antes de la web</span>' ?></dd></div>
	<div><dt>Última conexión</dt><dd><?= $pj['en_linea'] ? 'Ahora' : ((int)$pj['lastlogin'] > 0 ? otmmo_hace((int)$pj['lastlogin']) : '<span class="tenue">Nunca</span>') ?></dd></div>
</dl>

<?php if ($arEquipo): ?>
<section class="bloque ar-resumen" aria-labelledby="t-armeria">
	<header class="bloque-cab">
		<h2 id="t-armeria">Armería</h2>
		<a class="bloque-mas" href="<?= oe(otmmo_ar_enlace($pj['name'])) ?>">Ver la armería completa</a>
	</header>
	<a class="ar-resumen-cuerpo" href="<?= oe(otmmo_ar_enlace($pj['name'])) ?>">
		<span class="ar-resumen-puntos"><span class="ar-puntos-cifra cifra"><?= (int)$arEquipo['puntuacion'] ?></span><span class="ar-puntos-texto">Puntuación de equipo</span></span>
		<span class="ar-resumen-piezas">
			<?php foreach ([1, 2, 4, 7, 8, 5, 6, 9, 10] as $s): $p = $arEquipo['ranuras'][$s] ?? null; $ic = $p ? otmmo_ar_icono($p['id']) : null; ?>
			<span class="ar-mini q<?= $p ? (int)$p['calidad'] : 0 ?><?= $p ? '' : ' es-vacia' ?>"<?= $p ? ' title="' . oe($p['nombre']) . '"' : '' ?>><?php if ($ic): ?><img src="<?= oe($ic) ?>" alt="" width="32" height="32" loading="lazy"><?php endif; ?></span>
			<?php endforeach; ?>
		</span>
	</a>
</section>
<?php elseif ($arOculta): ?>
<p class="ar-privada">Este personaje mantiene su armería en privado.</p>
<?php endif; ?>

<section class="bloque" aria-labelledby="t-logros">
	<header class="bloque-cab">
		<h2 id="t-logros">Logros</h2>
		<span class="bloque-nota cifra"><?= count($logros) ?></span>
	</header>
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
