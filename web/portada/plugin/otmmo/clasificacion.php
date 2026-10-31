<?php
/**
 * Clasificación completa (ruta clasificacion; highscores de MyAAC llega aquí). Por nivel (y experiencia para desempatar),
 * de todas las clases o de una (?clase=druida). Sin staff, ocultos ni personajes de prueba: otmmo_filtro_clasificacion().
 * La paginación va en ?pag= porque MyAAC reserva ?p= para su enrutado antiguo.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';
require_once __DIR__ . '/armeria-lib.php';

$title = 'Clasificación';
const OTMMO_POR_PAGINA = 50;

$clases = otmmo_clases();
$clase = (string)($_GET['clase'] ?? '');
if (!isset($clases[$clase])) {
	$clase = '';
}
$donde = otmmo_filtro_clasificacion();
if ($clase !== '') {
	$donde .= ' AND `p`.`vocation` IN (' . implode(', ', otmmo_vocaciones_de_clase($clase)) . ')';
}
$total = (int)$db->query("SELECT COUNT(*) FROM `players` `p` WHERE $donde")->fetchColumn();
$paginas = max(1, (int)ceil($total / OTMMO_POR_PAGINA));
$pagina = min($paginas, max(1, (int)($_GET['pag'] ?? 1)));
$desde = ($pagina - 1) * OTMMO_POR_PAGINA;
$filas = $db->query("SELECT `p`.`id`, `p`.`name`, `p`.`vocation`, `p`.`level`, `p`.`experience` FROM `players` `p` WHERE $donde"
	. ' ORDER BY `p`.`level` DESC, `p`.`experience` DESC, `p`.`name` LIMIT ' . OTMMO_POR_PAGINA . ' OFFSET ' . $desde)->fetchAll(PDO::FETCH_ASSOC);

$puntuaciones = otmmo_ar_puntuaciones(array_column($filas, null, 'id'));

$enlace = function (string $c, int $pag = 1): string {
	$q = array_filter(['clase' => $c, 'pag' => $pag > 1 ? $pag : null]);
	return getLink('clasificacion') . ($q ? '?' . http_build_query($q) : '');
};
?>
<header class="cab-pagina">
	<h1>Clasificación</h1>
	<p class="bajada"><?= $clase === '' ? 'Todas las clases' : oe($clases[$clase]['nombre']) ?>, por nivel. <span class="cifra"><?= otmmo_num($total) ?></span> personajes.</p>
</header>

<nav class="pestanas" aria-label="Filtrar por clase">
	<a href="<?= oe($enlace('')) ?>"<?= $clase === '' ? ' aria-current="page"' : '' ?>>Todas</a>
	<?php foreach ($clases as $clave => $c): ?>
	<a href="<?= oe($enlace($clave)) ?>"<?= $clase === $clave ? ' aria-current="page"' : '' ?>><?= oe($c['nombre']) ?></a>
	<?php endforeach; ?>
</nav>

<?php if (!$filas): ?>
<p class="vacio">Todavía no hay personajes de esta clase en la clasificación.</p>
<?php else: ?>
<table class="tabla tabla-clasificacion">
	<thead><tr><th scope="col" class="num">#</th><th scope="col">Personaje</th><th scope="col" class="col-clase">Clase</th><th scope="col" class="num">Nivel</th><th scope="col" class="num col-equipo"><abbr title="Puntuación de equipo: abre la ficha del personaje">Equipo</abbr></th><th scope="col" class="num col-exp">Experiencia</th></tr></thead>
	<tbody>
	<?php foreach ($filas as $i => $p): ?>
		<tr<?= $desde + $i < 3 ? ' class="es-podio"' : '' ?>>
			<td class="num cifra tenue col-puesto"><?= $desde + $i + 1 ?></td>
			<td><?= otmmo_enlace_personaje($p['name']) ?><span class="sub solo-movil"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></span></td>
			<td class="col-clase tenue"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></td>
			<td class="num cifra fuerte"><?= (int)$p['level'] ?></td>
			<td class="num col-equipo"><?= otmmo_ar_celda($p['name'], $puntuaciones[(int)$p['id']] ?? null) ?></td>
			<td class="num cifra tenue col-exp"><?= otmmo_num((int)$p['experience']) ?></td>
		</tr>
	<?php endforeach; ?>
	</tbody>
</table>
<?php if ($paginas > 1): ?>
<nav class="paginas" aria-label="Páginas">
	<?php if ($pagina > 1): ?><a class="boton boton-sec" href="<?= oe($enlace($clase, $pagina - 1)) ?>">Anterior</a><?php endif; ?>
	<span class="cifra tenue">Página <?= $pagina ?> de <?= $paginas ?></span>
	<?php if ($pagina < $paginas): ?><a class="boton boton-sec" href="<?= oe($enlace($clase, $pagina + 1)) ?>">Siguiente</a><?php endif; ?>
</nav>
<?php endif; ?>
<?php endif; ?>
