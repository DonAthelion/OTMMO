<?php
/** Quién está en línea (ruta en-linea; online de MyAAC redirige aquí). Sin staff ni ocultos; los de prueba sí salen. */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'En línea';
$filas = $db->query('SELECT `p`.`name`, `p`.`vocation`, `p`.`level` FROM `players_online` `o` JOIN `players` `p` ON `p`.`id` = `o`.`player_id`'
	. ' WHERE ' . otmmo_filtro_publico() . ' ORDER BY `p`.`level` DESC, `p`.`name`')->fetchAll(PDO::FETCH_ASSOC);
$record = (int)$db->query("SELECT `value` FROM `server_config` WHERE `config` = 'players_record'")->fetchColumn();
$mundoArriba = !empty($status['online']) || $filas;
?>
<header class="cab-pagina">
	<h1>En línea</h1>
	<p class="bajada">
		<?php if (!$mundoArriba): ?>El mundo está fuera de línea.
		<?php else: ?><span class="cifra"><?= count($filas) ?></span> <?= count($filas) === 1 ? 'jugador' : 'jugadores' ?> ahora mismo.<?php endif; ?>
		Récord: <span class="cifra"><?= max($record, count($filas)) ?></span>.
	</p>
</header>
<?php if (!$filas): ?>
<p class="vacio"><?= $mundoArriba ? 'Nadie está jugando en este momento.' : 'Vuelve cuando el mundo esté en línea.' ?> <a href="<?= oe(config('otmmo_url_cliente')) ?>">Entra a jugar</a>.</p>
<?php else: ?>
<table class="tabla">
	<thead><tr><th scope="col">Personaje</th><th scope="col">Clase</th><th scope="col" class="num">Nivel</th></tr></thead>
	<tbody>
	<?php foreach ($filas as $p): ?>
		<tr><td><?= otmmo_enlace_personaje($p['name']) ?></td><td class="tenue"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></td><td class="num cifra fuerte"><?= (int)$p['level'] ?></td></tr>
	<?php endforeach; ?>
	</tbody>
</table>
<?php endif; ?>
