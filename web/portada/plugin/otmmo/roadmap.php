<?php
/**
 * Roadmap público (ruta /roadmap), vista por versiones al estilo del «release view» de Star Citizen.
 * Datos: roadmap.json. Se lee primero de la carpeta montada images/roadmap/ (host /var/lib/otmmo-roadmap, se actualiza
 * sin recompilar la imagen; ahí van también las capturas) y, si no está, del roadmap.json de este plugin.
 * Imágenes: "arte:archivo.png" = arte del tema; "rm:archivo.png" = images/roadmap/archivo.png.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Roadmap';
$otmmoAncho = true; // cinco versiones en columnas: sin la columna lateral (como el Atlas)
$montado = BASE . 'images/roadmap/roadmap.json';
$rm = json_decode((string)@file_get_contents(is_file($montado) ? $montado : __DIR__ . '/roadmap.json'), true) ?: [];

$ESTADOS = ['planeado' => 'Planeado', 'en-curso' => 'En curso', 'en-pruebas' => 'En pruebas', 'publicado' => 'Publicado'];

function rm_img(?string $ref): ?string
{
	if (!$ref) return null;
	[$tipo, $archivo] = array_pad(explode(':', $ref, 2), 2, '');
	return $tipo === 'arte' ? otmmo_arte($archivo) : BASE_URL . 'images/roadmap/' . rawurlencode($archivo);
}

function rm_fecha(string $iso): string
{
	$t = strtotime($iso);
	return $t ? otmmo_fecha($t) : $iso;
}

/** [hechas, total] de una lista de tarjetas. */
function rm_cuenta(array $tarjetas): array
{
	$h = $n = 0;
	foreach ($tarjetas as $t) {
		foreach ($t['tareas'] ?? [] as $x) { $n++; $h += $x[1] ? 1 : 0; }
	}
	return [$h, $n];
}

$porId = [];
foreach ($rm['tarjetas'] ?? [] as $t) $porId[$t['id']] = $t;

otmmo_cabecera('Roadmap', 'En qué estamos trabajando, qué se entrega y qué viene, versión a versión. Se actualiza con cada entrega.',
	otmmo_arte('faro-vigilia.png'), '<a href="' . oe(getLink('novedades')) . '">Noticias</a>');
?>
<section class="rm-ahora" aria-labelledby="rm-ahora-t">
	<h2 id="rm-ahora-t">Ahora mismo <span class="tenue rm-actualizado">Actualizado el <?= oe(rm_fecha($rm['actualizado'] ?? '')) ?></span></h2>
		<div>
			<h3 class="rm-eti"><span class="rm-pulso" aria-hidden="true"></span>En el taller</h3>
			<ul>
				<?php foreach ($rm['ahora']['trabajando'] ?? [] as $a): ?>
				<li><a href="#<?= oe($a['tarjeta'] ?? '') ?>"><?= oe($a['titulo']) ?></a><?php if (!empty($a['detalle'])): ?><span class="tenue"><?= oe($a['detalle']) ?></span><?php endif; ?></li>
				<?php endforeach; ?>
			</ul>
		</div>
		<div>
			<h3 class="rm-eti">Entregado hace poco</h3>
			<ul>
				<?php foreach ($rm['ahora']['entregado'] ?? [] as $a): ?>
				<li><a href="#<?= oe($a['tarjeta'] ?? '') ?>"><?= oe($a['titulo']) ?></a><span class="tenue cifra"><?= oe(rm_fecha($a['fecha'])) ?></span></li>
				<?php endforeach; ?>
			</ul>
		</div>
</section>

<div class="rm-pista" role="list" aria-label="Versiones">
	<?php foreach ($rm['versiones'] ?? [] as $v):
		$tarjetas = array_values(array_filter($rm['tarjetas'] ?? [], fn($t) => $t['version'] === $v['id']));
		[$h, $n] = rm_cuenta($tarjetas);
		$pct = $n ? round($h * 100 / $n) : 0;
	?>
	<section class="rm-version" role="listitem" aria-labelledby="rm-v-<?= oe($v['id']) ?>">
		<header class="rm-version-cab">
			<p class="rm-version-num cifra"><?= oe($v['id']) ?></p>
			<h2 id="rm-v-<?= oe($v['id']) ?>"><?= oe($v['nombre']) ?></h2>
			<p class="tenue"><?= oe($v['meta']) ?></p>
			<div class="rm-barra" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="<?= $pct ?>" aria-label="Progreso de la versión"><span style="width: <?= $pct ?>%"></span></div>
			<p class="rm-cuenta cifra"><?= $h ?> de <?= $n ?> tareas</p>
		</header>
		<?php foreach ($rm['categorias'] ?? [] as $cat):
			$deCat = array_filter($tarjetas, fn($t) => $t['categoria'] === $cat);
			if (!$deCat) continue; ?>
		<h3 class="rm-cat"><?= oe($cat) ?></h3>
		<?php foreach ($deCat as $t):
			[$th, $tn] = rm_cuenta([$t]);
			$img = rm_img($t['imagen'] ?? null); ?>
		<details class="rm-tarjeta rm-<?= oe($t['estado']) ?>" id="<?= oe($t['id']) ?>">
			<summary>
				<?php if ($img): ?><img src="<?= oe($img) ?>" alt="" loading="lazy" width="320" height="140"><?php endif; ?>
				<span class="rm-estado"><?= oe($ESTADOS[$t['estado']] ?? $t['estado']) ?></span>
				<strong class="rm-titulo"><?= oe($t['titulo']) ?></strong>
				<span class="rm-resumen"><?= oe($t['resumen']) ?></span>
				<?php if ($tn): ?>
				<span class="rm-barra rm-barra-fina" aria-hidden="true"><span style="width: <?= round($th * 100 / $tn) ?>%"></span></span>
				<span class="rm-cuenta cifra"><?= $th ?> de <?= $tn ?></span>
				<?php endif; ?>
			</summary>
			<div class="rm-detalle">
				<?php if (!empty($t['detalle'])): ?><p><?= oe($t['detalle']) ?></p><?php endif; ?>
				<?php if (!empty($t['tareas'])): ?>
				<ul class="rm-tareas">
					<?php foreach ($t['tareas'] as [$txt, $hecho]): ?>
					<li class="<?= $hecho ? 'hecha' : '' ?>"><span class="rm-check" aria-label="<?= $hecho ? 'Hecha' : 'Pendiente' ?>"></span><?= oe($txt) ?></li>
					<?php endforeach; ?>
				</ul>
				<?php endif; ?>
				<?php if (!empty($t['capturas'])): ?>
				<div class="rm-capturas">
					<?php foreach ($t['capturas'] as $c): ?><a href="<?= oe(rm_img($c)) ?>" target="_blank" rel="noopener"><img src="<?= oe(rm_img($c)) ?>" alt="Captura de <?= oe($t['titulo']) ?>" loading="lazy"></a><?php endforeach; ?>
				</div>
				<?php endif; ?>
				<?php if (!empty($t['entregado'])): ?><p class="tenue cifra">Publicado el <?= oe(rm_fecha($t['entregado'])) ?></p><?php endif; ?>
			</div>
		</details>
		<?php endforeach; endforeach; ?>
	</section>
	<?php endforeach; ?>
</div>
<script>
// Un enlace a #tarjeta abre esa tarjeta (desde «Ahora mismo» o compartido).
(function () {
	function abrir() { var d = location.hash && document.getElementById(location.hash.slice(1)); if (d && d.tagName === 'DETAILS') { d.open = true; d.scrollIntoView({ block: 'center', inline: 'center' }); } }
	window.addEventListener('hashchange', abrir); abrir();
})();
</script>
