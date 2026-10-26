<?php
/**
 * Registro de cambios (rutas cambios, changelog, change-log): la tabla myaac_changelog que el equipo rellena desde el
 * panel de MyAAC (/admin → Changelog). Tipos de MyAAC: 1 añadido, 2 quitado, 3 cambiado, 4 arreglado; dónde: 1 servidor,
 * 2 web.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Cambios';
$tipos = [1 => 'Nuevo', 2 => 'Quitado', 3 => 'Cambiado', 4 => 'Arreglado'];
$donde = [1 => 'Juego', 2 => 'Web'];
$filas = $db->hasTable('myaac_changelog')
	? $db->query('SELECT `body`, `type`, `where`, `date` FROM `myaac_changelog` WHERE `hide` = 0 ORDER BY `date` DESC, `id` DESC LIMIT 300')->fetchAll(PDO::FETCH_ASSOC)
	: [];
$porDia = [];
foreach ($filas as $f) {
	$porDia[otmmo_fecha((int)$f['date'])][] = $f;
}
otmmo_cabecera('Cambios', 'Lo que cambia en el juego y en la web, día a día. Las explicaciones largas van en las noticias.', otmmo_arte('region-costa-de-las-campanas.png'),
	'<a href="' . oe(getLink('novedades')) . '">Noticias</a>');
?>
<nav class="pestanas" aria-label="Noticias">
	<a href="<?= oe(getLink('novedades')) ?>">Noticias</a>
	<a href="<?= oe(getLink('cambios')) ?>" aria-current="page">Registro de cambios</a>
</nav>
<?php if (!$porDia): ?>
<p class="vacio">Todavía no hay cambios publicados. Mientras tanto, mira las <a href="<?= oe(getLink('novedades')) ?>">noticias</a>.</p>
<?php else: ?>
<ol class="cambios">
	<?php foreach ($porDia as $dia => $lista): ?>
	<li class="cambios-dia">
		<h2 class="cifra"><?= oe($dia) ?></h2>
		<ul>
			<?php foreach ($lista as $f): $t = (int)$f['type']; ?>
			<li><span class="marca-cambio marca-cambio-<?= $t ?>"><?= oe($tipos[$t] ?? 'Cambio') ?></span><span class="tenue cambio-donde"><?= oe($donde[(int)$f['where']] ?? '') ?></span> <?= oe($f['body']) ?></li>
			<?php endforeach; ?>
		</ul>
	</li>
	<?php endforeach; ?>
</ol>
<?php endif; ?>
