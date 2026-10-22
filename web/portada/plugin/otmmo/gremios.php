<?php
/**
 * Gremios: lista (ruta gremios) y ficha (gremios/{nombre}); guilds de MyAAC llega aquí. Solo lectura: fundar y gestionar
 * gremios desde la web todavía no está (las páginas de MyAAC para eso están en inglés y con su propio estilo).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$nombre = isset($guild) ? str_replace('+', ' ', rawurldecode((string)$guild)) : '';

if ($nombre === '') {
	$title = 'Gremios';
	$lista = $db->query('SELECT `g`.`name`, `g`.`creationdata`, COUNT(`p`.`id`) AS `miembros`, COALESCE(ROUND(AVG(`p`.`level`)), 0) AS `nivel`'
		. ' FROM `guilds` `g` LEFT JOIN `guild_membership` `m` ON `m`.`guild_id` = `g`.`id`'
		. ' LEFT JOIN `players` `p` ON `p`.`id` = `m`.`player_id` AND ' . otmmo_filtro_publico()
		. ' GROUP BY `g`.`id` ORDER BY `miembros` DESC, `g`.`name`')->fetchAll(PDO::FETCH_ASSOC);
	?>
<header class="cab-pagina">
	<h1>Gremios</h1>
	<p class="bajada"><?= $lista ? '<span class="cifra">' . count($lista) . '</span> ' . (count($lista) === 1 ? 'gremio' : 'gremios') . ', por número de miembros.' : 'Grupos estables de jugadores, con rangos y su propio canal.' ?></p>
</header>
<?php if (!$lista): ?>
<p class="vacio">Todavía no hay ningún gremio. Fundarlos desde la web llegará más adelante.</p>
<?php else: ?>
<table class="tabla">
	<thead><tr><th scope="col">Gremio</th><th scope="col" class="num">Miembros</th><th scope="col" class="num col-exp">Nivel medio</th><th scope="col" class="num col-clase">Fundado</th></tr></thead>
	<tbody>
	<?php foreach ($lista as $g): ?>
		<tr>
			<td><a href="<?= oe(getLink('gremios/' . rawurlencode($g['name']))) ?>"><?= oe($g['name']) ?></a></td>
			<td class="num cifra fuerte"><?= (int)$g['miembros'] ?></td>
			<td class="num cifra tenue col-exp"><?= (int)$g['nivel'] ?></td>
			<td class="num cifra tenue col-clase"><?= otmmo_fecha((int)$g['creationdata']) ?></td>
		</tr>
	<?php endforeach; ?>
	</tbody>
</table>
<?php endif; ?>
	<?php
	return;
}

$st = $db->prepare('SELECT `g`.`id`, `g`.`name`, `g`.`creationdata`, `g`.`description`, `g`.`motd`, `l`.`name` AS `lider`'
	. ' FROM `guilds` `g` LEFT JOIN `players` `l` ON `l`.`id` = `g`.`ownerid` WHERE `g`.`name` = ?');
$st->execute([$nombre]);
$g = $st->fetch(PDO::FETCH_ASSOC);
if (!$g) {
	otmmo_no_encontrado('No hay ningún gremio que se llame «' . $nombre . '».');
	return;
}
$title = $g['name'];
$st = $db->prepare('SELECT `p`.`name`, `p`.`vocation`, `p`.`level`, `r`.`name` AS `rango`, `r`.`level` AS `rango_nivel`, `m`.`nick`,'
	. ' (`o`.`player_id` IS NOT NULL) AS `en_linea` FROM `guild_membership` `m` JOIN `players` `p` ON `p`.`id` = `m`.`player_id`'
	. ' JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id` LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id`'
	. ' WHERE `m`.`guild_id` = ? AND ' . otmmo_filtro_publico() . ' ORDER BY `r`.`level` DESC, `p`.`level` DESC, `p`.`name`');
$st->execute([(int)$g['id']]);
$miembros = $st->fetchAll(PDO::FETCH_ASSOC);
$enLinea = count(array_filter($miembros, fn($m) => $m['en_linea']));
?>
<header class="cab-pagina">
	<p class="miga"><a href="<?= oe(getLink('gremios')) ?>">Gremios</a></p>
	<h1><?= oe($g['name']) ?></h1>
	<p class="bajada">Fundado el <?= otmmo_fecha((int)$g['creationdata']) ?><?php if ($g['lider']): ?> por <?= otmmo_enlace_personaje($g['lider']) ?><?php endif; ?>.</p>
</header>
<?php if (trim((string)$g['description']) !== ''): ?>
<p class="prosa"><?= nl2br(oe($g['description'])) ?></p>
<?php endif; ?>

<section class="bloque" aria-labelledby="t-miembros">
	<header class="bloque-cab">
		<h2 id="t-miembros">Miembros</h2>
		<span class="bloque-nota"><span class="cifra"><?= count($miembros) ?></span> · <span class="cifra"><?= $enLinea ?></span> en línea</span>
	</header>
	<?php if (!$miembros): ?>
	<p class="vacio">Este gremio no tiene miembros visibles.</p>
	<?php else: ?>
	<table class="tabla">
		<thead><tr><th scope="col">Rango</th><th scope="col">Personaje</th><th scope="col" class="col-clase">Clase</th><th scope="col" class="num">Nivel</th></tr></thead>
		<tbody>
		<?php $rangoAnterior = null; foreach ($miembros as $m): ?>
			<tr>
				<td class="tenue"><?= $m['rango'] !== $rangoAnterior ? oe(otmmo_rango($m['rango'])) : '' ?></td>
				<td><?= otmmo_enlace_personaje($m['name']) ?><?php if ($m['nick'] !== ''): ?> <span class="tenue">(<?= oe($m['nick']) ?>)</span><?php endif; ?><?php if ($m['en_linea']): ?> <span class="marca-linea">en línea</span><?php endif; ?></td>
				<td class="col-clase tenue"><?= oe(otmmo_nombre_vocacion((int)$m['vocation'])) ?></td>
				<td class="num cifra fuerte"><?= (int)$m['level'] ?></td>
			</tr>
		<?php $rangoAnterior = $m['rango']; endforeach; ?>
		</tbody>
	</table>
	<?php endif; ?>
</section>
