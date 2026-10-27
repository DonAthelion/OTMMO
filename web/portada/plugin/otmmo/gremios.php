<?php
/**
 * Gremios: lista (ruta gremios) y ficha (gremios/{nombre}); guilds de MyAAC llega aquí. Se fundan en el juego (Maese Ivo,
 * el Registrador de Gremios de la Ciudad Alta, server/scripts/gremios). Desde la web, el líder o un oficial con sesión
 * iniciada puede invitar, escribir la carta (mensaje del día del canal) y el texto de reclutamiento de la ficha pública.
 * Los permisos son los del juego: guild_ranks.level (3 Líder, 2 Oficial, 1 Miembro, 0 Recluta) y otmmo_gremio_rangos
 * (bits 1 invitar, 8 carta). El formulario se manda a guilds/{nombre} (la ruta de MyAAC admite POST; gremios/ solo GET).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

const OTMMO_GR_INVITAR = 1;
const OTMMO_GR_CARTA = 8;
const OTMMO_GR_MAX_CARTA = 255; // guilds.motd
const OTMMO_GR_MAX_RECLUTA = 600;

/** Tablas propias (las crea también server/scripts/gremios/gremios.lua al arrancar). */
function otmmo_gr_tablas(PDO $db): bool
{
	static $ok = null;
	if ($ok === null) {
		try {
			$db->exec('CREATE TABLE IF NOT EXISTS `otmmo_gremio_rangos` (`rank_id` INT NOT NULL, `permisos` INT NOT NULL DEFAULT 0,'
				. ' PRIMARY KEY (`rank_id`), CONSTRAINT `otmmo_gremio_rangos_fk` FOREIGN KEY (`rank_id`) REFERENCES `guild_ranks` (`id`) ON DELETE CASCADE)');
			$db->exec('CREATE TABLE IF NOT EXISTS `otmmo_gremios` (`guild_id` INT NOT NULL, `reclutamiento` VARCHAR(600) NOT NULL DEFAULT \'\','
				. ' `reclutando` TINYINT NOT NULL DEFAULT 0, PRIMARY KEY (`guild_id`),'
				. ' CONSTRAINT `otmmo_gremios_fk` FOREIGN KEY (`guild_id`) REFERENCES `guilds` (`id`) ON DELETE CASCADE)');
			$ok = true;
		} catch (PDOException $e) {
			$ok = false;
		}
	}
	return $ok;
}

/** Permisos por nivel de rango cuando el rango no tiene fila propia (los mismos que al fundar en el juego). */
function otmmo_gr_permisos_base(int $nivel): int
{
	return [3 => 15, 2 => 1 + 2 + 8][$nivel] ?? 0;
}

/** Texto en una línea, sin los separadores del protocolo del juego (^ ~ |), como lo guarda la ventana G. */
function otmmo_gr_limpio(string $t): string
{
	return trim(preg_replace('/\s+/u', ' ', strtr($t, ['^' => ' ', '~' => ' ', '|' => ' '])));
}

$tablas = otmmo_gr_tablas($db);
$nombre = isset($guild) ? str_replace('+', ' ', rawurldecode((string)$guild)) : '';

if ($nombre === '') {
	$title = 'Gremios';
	$lista = $db->query('SELECT `g`.`name`, `g`.`creationdata`, COUNT(`p`.`id`) AS `miembros`, COALESCE(ROUND(AVG(`p`.`level`)), 0) AS `nivel`'
		. ($tablas ? ', MAX(COALESCE(`o`.`reclutando`, 0)) AS `reclutando`' : ', 0 AS `reclutando`')
		. ' FROM `guilds` `g` LEFT JOIN `guild_membership` `m` ON `m`.`guild_id` = `g`.`id`'
		. ' LEFT JOIN `players` `p` ON `p`.`id` = `m`.`player_id` AND ' . otmmo_filtro_publico()
		. ($tablas ? ' LEFT JOIN `otmmo_gremios` `o` ON `o`.`guild_id` = `g`.`id`' : '')
		. ' GROUP BY `g`.`id` ORDER BY `miembros` DESC, `g`.`name`')->fetchAll(PDO::FETCH_ASSOC);
	otmmo_cabecera('Gremios', $lista
		? count($lista) . ' ' . (count($lista) === 1 ? 'gremio' : 'gremios') . ', por número de miembros. Se fundan en el juego, con Maese Ivo, en la Ciudad Alta de Vigilia.'
		: 'Grupos estables de jugadores, con rangos y su propio canal. Se fundan en el juego, con Maese Ivo, en la Ciudad Alta de Vigilia.',
		otmmo_arte('gremio-salon.png'));
	?>
<style>
	.gr-recluta { font-size: 11px; color: var(--accent); border: 1px solid color-mix(in oklab, var(--accent) 45%, var(--border)); border-radius: var(--r-1); padding: 0 5px; margin-left: 6px; white-space: nowrap; }
</style>
<?php if (!$lista): ?>
<p class="vacio">Todavía no hay ningún gremio. Para fundar uno hace falta un líder de nivel 20, 5 000 de oro y dos compañeros que firmen el acta.</p>
<?php else: ?>
<table class="tabla">
	<thead><tr><th scope="col">Gremio</th><th scope="col" class="num">Miembros</th><th scope="col" class="num col-exp">Nivel medio</th><th scope="col" class="num col-clase">Fundado</th></tr></thead>
	<tbody>
	<?php foreach ($lista as $g): ?>
		<tr>
			<td><a href="<?= oe(getLink('gremios/' . rawurlencode($g['name']))) ?>"><?= oe($g['name']) ?></a><?php if ((int)$g['reclutando']): ?><span class="gr-recluta">recluta</span><?php endif; ?></td>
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

$st = $db->prepare('SELECT `g`.`id`, `g`.`name`, `g`.`creationdata`, `g`.`motd`, `l`.`name` AS `lider`'
	. ' FROM `guilds` `g` LEFT JOIN `players` `l` ON `l`.`id` = `g`.`ownerid` WHERE `g`.`name` = ?');
$st->execute([$nombre]);
$g = $st->fetch(PDO::FETCH_ASSOC);
if (!$g) {
	otmmo_no_encontrado('No hay ningún gremio que se llame «' . $nombre . '».');
	return;
}
$gid = (int)$g['id'];
$title = $g['name'];
$enlace = getLink('gremios/' . rawurlencode($g['name']));
$destino = getLink('guilds/' . rawurlencode($g['name'])); // la ruta de MyAAC admite POST

$extra = ['reclutamiento' => '', 'reclutando' => 0];
if ($tablas) {
	$st = $db->prepare('SELECT `reclutamiento`, `reclutando` FROM `otmmo_gremios` WHERE `guild_id` = ?');
	$st->execute([$gid]);
	$extra = $st->fetch(PDO::FETCH_ASSOC) ?: $extra;
}

// ¿Quién gestiona? El personaje de la cuenta con sesión que tenga el rango más alto en este gremio.
$gestor = null;
if ($logged) {
	$st = $db->prepare('SELECT `p`.`id`, `p`.`name`, `r`.`level`, ' . ($tablas ? '`x`.`permisos`' : 'NULL AS `permisos`')
		. ' FROM `players` `p` JOIN `guild_membership` `m` ON `m`.`player_id` = `p`.`id` JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id`'
		. ($tablas ? ' LEFT JOIN `otmmo_gremio_rangos` `x` ON `x`.`rank_id` = `r`.`id`' : '')
		. ' WHERE `p`.`account_id` = ? AND `m`.`guild_id` = ? AND `p`.`deletion` = 0 ORDER BY `r`.`level` DESC LIMIT 1');
	$st->execute([(int)$account_logged->getId(), $gid]);
	if ($fila = $st->fetch(PDO::FETCH_ASSOC)) {
		$nivel = (int)$fila['level'];
		$gestor = ['nombre' => $fila['name'], 'nivel' => $nivel,
			'permisos' => $nivel >= 3 ? 15 : ($fila['permisos'] === null ? otmmo_gr_permisos_base($nivel) : (int)$fila['permisos'])];
	}
}
$puedeInvitar = $gestor && ($gestor['permisos'] & OTMMO_GR_INVITAR);
$puedeCarta = $gestor && ($gestor['permisos'] & OTMMO_GR_CARTA);

// Acciones (POST → redirección con el resultado)
$err = [];
$v = ['invitar' => ''];
if (isRequestMethod('post') && $gestor) {
	csrfProtect();
	$accion = (string)($_POST['accion'] ?? '');
	$hecho = null;
	if ($accion === 'invitar' && $puedeInvitar) {
		$v['invitar'] = otmmo_gr_limpio((string)($_POST['nombre'] ?? ''));
		$st = $db->prepare('SELECT `p`.`id`, `p`.`name`, `m`.`guild_id` FROM `players` `p` LEFT JOIN `guild_membership` `m` ON `m`.`player_id` = `p`.`id`'
			. ' WHERE `p`.`name` = ? AND `p`.`deletion` = 0');
		$st->execute([$v['invitar']]);
		$t = $st->fetch(PDO::FETCH_ASSOC);
		if ($v['invitar'] === '') {
			$err['invitar'] = 'Escribe el nombre del personaje.';
		} elseif (!$t) {
			$err['invitar'] = 'No hay ningún personaje llamado «' . $v['invitar'] . '».';
		} elseif ($t['guild_id'] !== null) {
			$err['invitar'] = $t['name'] . ' ya pertenece a un gremio.';
		} else {
			$db->prepare('INSERT IGNORE INTO `guild_invites` (`player_id`, `guild_id`, `date`) VALUES (?, ?, ?)')->execute([(int)$t['id'], $gid, time()]);
			$hecho = 'invitado=' . rawurlencode($t['name']);
		}
	} elseif ($accion === 'retirar' && $puedeInvitar) {
		$db->prepare('DELETE `i` FROM `guild_invites` `i` JOIN `players` `p` ON `p`.`id` = `i`.`player_id` WHERE `i`.`guild_id` = ? AND `p`.`name` = ?')
			->execute([$gid, (string)($_POST['nombre'] ?? '')]);
		$hecho = 'retirada=1';
	} elseif ($accion === 'carta' && $puedeCarta) {
		$carta = otmmo_gr_limpio((string)($_POST['carta'] ?? ''));
		if (strlen($carta) > OTMMO_GR_MAX_CARTA) {
			$err['carta'] = 'La carta admite ' . OTMMO_GR_MAX_CARTA . ' caracteres como máximo (las tildes cuentan doble).';
		} else {
			$db->prepare('UPDATE `guilds` SET `motd` = ? WHERE `id` = ?')->execute([$carta, $gid]);
			$hecho = 'carta=1';
		}
	} elseif ($accion === 'reclutamiento' && $puedeCarta && $tablas) {
		$texto = trim(preg_replace("/\r\n?/", "\n", (string)($_POST['reclutamiento'] ?? '')));
		$abierto = isset($_POST['reclutando']) ? 1 : 0;
		if (mb_strlen($texto) > OTMMO_GR_MAX_RECLUTA) {
			$err['reclutamiento'] = 'El texto de reclutamiento admite ' . OTMMO_GR_MAX_RECLUTA . ' caracteres como máximo.';
		} else {
			$db->prepare('INSERT INTO `otmmo_gremios` (`guild_id`, `reclutamiento`, `reclutando`) VALUES (?, ?, ?)'
				. ' ON DUPLICATE KEY UPDATE `reclutamiento` = VALUES(`reclutamiento`), `reclutando` = VALUES(`reclutando`)')->execute([$gid, $texto, $abierto]);
			$hecho = 'reclutamiento=1';
		}
	}
	if ($hecho !== null) {
		header('Location: ' . $enlace . '?' . $hecho . '#gestion');
		exit;
	}
}

$st = $db->prepare('SELECT `p`.`name`, `p`.`vocation`, `p`.`level`, `r`.`name` AS `rango`, `r`.`level` AS `rango_nivel`, `m`.`nick`,'
	. ' (`o`.`player_id` IS NOT NULL) AS `en_linea` FROM `guild_membership` `m` JOIN `players` `p` ON `p`.`id` = `m`.`player_id`'
	. ' JOIN `guild_ranks` `r` ON `r`.`id` = `m`.`rank_id` LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id`'
	. ' WHERE `m`.`guild_id` = ? AND ' . otmmo_filtro_publico() . ' ORDER BY `r`.`level` DESC, `p`.`level` DESC, `p`.`name`');
$st->execute([$gid]);
$miembros = $st->fetchAll(PDO::FETCH_ASSOC);
$enLinea = count(array_filter($miembros, fn($m) => $m['en_linea']));
$invitados = [];
if ($puedeInvitar) {
	$st = $db->prepare('SELECT `p`.`name`, `i`.`date` FROM `guild_invites` `i` JOIN `players` `p` ON `p`.`id` = `i`.`player_id` WHERE `i`.`guild_id` = ? ORDER BY `i`.`date`');
	$st->execute([$gid]);
	$invitados = $st->fetchAll(PDO::FETCH_ASSOC);
}
$reclutando = (int)$extra['reclutando'] && trim($extra['reclutamiento']) !== '';

otmmo_cabecera($g['name'], 'Fundado el ' . otmmo_fecha((int)$g['creationdata']) . ($g['lider'] ? ', con ' . $g['lider'] . ' de líder' : '') . '.',
	otmmo_arte('gremio-salon.png'), '<a href="' . oe(getLink('gremios')) . '">Gremios</a>');
?>
<style>
	/* Gremios (gestión): solo esta página. */
	.gr-recluta-bloque { max-width: 68ch; margin-top: 28px; padding: 16px 18px; border: 1px solid color-mix(in oklab, var(--accent) 40%, var(--border));
		border-radius: var(--r-2); background: color-mix(in oklab, var(--accent) 6%, var(--bg-2)); }
	.gr-recluta-bloque h2 { font: 600 15px/1.3 var(--sans); color: var(--accent); margin-bottom: 6px; }
	.gr-recluta-bloque p { color: var(--text); white-space: pre-line; }
	.gr-gestion { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 28px 36px; margin-top: 12px; }
	.gr-gestion h3 { font: 600 14px/1.3 var(--sans); color: var(--titulo); margin-bottom: 4px; }
	.gr-gestion .ayuda { margin: 0 0 10px; }
	.gr-gestion textarea { width: 100%; min-height: 96px; padding: 10px 12px; resize: vertical; background: var(--bg-2); color: var(--text);
		border: 1px solid var(--border); border-radius: var(--r-2); font: 400 14px/1.5 var(--sans); }
	.gr-gestion textarea:hover { border-color: color-mix(in oklab, var(--border) 70%, var(--text-2)); }
	.gr-gestion textarea:focus { outline: none; border-color: var(--accent); }
	.gr-gestion textarea[aria-invalid="true"] { border-color: var(--hp); }
	.gr-ancho { grid-column: 1 / -1; max-width: 68ch; }
	.gr-fila { display: flex; gap: 8px; }
	.gr-fila input { flex: 1; }
	.gr-cuenta { font: 400 12px/1 var(--mono); color: var(--text-2); }
	.gr-pie { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin-top: 10px; flex-wrap: wrap; }
	.gr-invitados { margin-top: 14px; }
	.gr-invitados li { display: flex; align-items: center; justify-content: space-between; gap: 8px; padding: 6px 0; border-top: 1px solid var(--border); font-size: 14px; }
	.gr-invitados form { margin: 0; }
	.gr-carta { max-width: 68ch; margin-top: 20px; padding-left: 0; color: var(--text); }
	.gr-carta-titulo { font-size: 12px; color: var(--text-2); margin-bottom: 4px; }
</style>

<?php if ($reclutando): ?>
<section class="gr-recluta-bloque" aria-labelledby="t-recluta">
	<h2 id="t-recluta">Reclutando</h2>
	<p><?= oe($extra['reclutamiento']) ?></p>
	<p class="nota">Para unirte, escribe en el juego a <?= oe($g['lider'] ?: 'un oficial') ?>: cuando te invite, lo verás en la ventana de gremio (G).</p>
</section>
<?php endif; ?>

<?php if ($gestor && trim((string)$g['motd']) !== ''): ?>
<div class="gr-carta">
	<p class="gr-carta-titulo">Carta del gremio (solo la ven los miembros)</p>
	<p><?= oe($g['motd']) ?></p>
</div>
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

<?php if ($gestor && ($puedeInvitar || $puedeCarta)): ?>
<section class="bloque" id="gestion" aria-labelledby="t-gestion">
	<header class="bloque-cab">
		<h2 id="t-gestion">Gestionar el gremio</h2>
		<span class="bloque-nota">como <?= oe($gestor['nombre']) ?></span>
	</header>
	<?php if (isset($_GET['invitado'])): ?>
	<p class="aviso aviso-exito" role="status">Invitación enviada a <?= oe((string)$_GET['invitado']) ?>. La verá en la ventana de gremio (G) del juego.</p>
	<?php elseif (isset($_GET['retirada'])): ?>
	<p class="aviso aviso-exito" role="status">Invitación retirada.</p>
	<?php elseif (isset($_GET['carta'])): ?>
	<p class="aviso aviso-exito" role="status">Carta guardada. En el canal del gremio se lee al volver a entrar al juego; en la ventana G, ya.</p>
	<?php elseif (isset($_GET['reclutamiento'])): ?>
	<p class="aviso aviso-exito" role="status">Reclutamiento guardado.</p>
	<?php endif; ?>
	<div class="gr-gestion">
		<?php if ($puedeInvitar): ?>
		<div>
			<h3>Invitar</h3>
			<p class="ayuda">El personaje acepta o rechaza en el juego, desde la ventana de gremio.</p>
			<form method="post" action="<?= oe($destino) ?>#gestion">
				<?= otmmo_csrf() ?>
				<input type="hidden" name="accion" value="invitar">
				<div class="gr-fila">
					<input type="text" name="nombre" maxlength="29" required aria-label="Nombre del personaje" placeholder="Nombre del personaje" value="<?= oe($v['invitar']) ?>"<?= isset($err['invitar']) ? ' aria-invalid="true" aria-describedby="e-invitar"' : '' ?>>
					<button type="submit" class="boton boton-sec">Invitar</button>
				</div>
				<?php if (isset($err['invitar'])): ?><p class="campo-error" id="e-invitar"><?= oe($err['invitar']) ?></p><?php endif; ?>
			</form>
			<?php if ($invitados): ?>
			<ul class="gr-invitados">
				<?php foreach ($invitados as $i): ?>
				<li>
					<span><?= otmmo_enlace_personaje($i['name']) ?> <span class="tenue">· desde el <?= otmmo_fecha((int)$i['date']) ?></span></span>
					<form method="post" action="<?= oe($destino) ?>#gestion">
						<?= otmmo_csrf() ?>
						<input type="hidden" name="accion" value="retirar">
						<input type="hidden" name="nombre" value="<?= oe($i['name']) ?>">
						<button type="submit" class="boton boton-texto">Retirar</button>
					</form>
				</li>
				<?php endforeach; ?>
			</ul>
			<?php endif; ?>
		</div>
		<?php endif; ?>
		<?php if ($puedeCarta): ?>
		<div>
			<h3>Carta del gremio</h3>
			<p class="ayuda">El mensaje del día del canal. Solo lo leen los miembros.</p>
			<form method="post" action="<?= oe($destino) ?>#gestion">
				<?= otmmo_csrf() ?>
				<input type="hidden" name="accion" value="carta">
				<textarea name="carta" maxlength="<?= OTMMO_GR_MAX_CARTA ?>" aria-label="Carta del gremio"<?= isset($err['carta']) ? ' aria-invalid="true"' : '' ?>><?= oe($_POST['carta'] ?? $g['motd']) ?></textarea>
				<?php if (isset($err['carta'])): ?><p class="campo-error"><?= oe($err['carta']) ?></p><?php endif; ?>
				<div class="gr-pie">
					<span class="gr-cuenta">hasta <?= OTMMO_GR_MAX_CARTA ?> caracteres, en una línea</span>
					<button type="submit" class="boton boton-sec">Guardar la carta</button>
				</div>
			</form>
		</div>
		<?php if ($tablas): ?>
		<div class="gr-ancho">
			<h3>Reclutamiento</h3>
			<p class="ayuda">Se ve en esta ficha y en la lista de gremios mientras esté abierto.</p>
			<form method="post" action="<?= oe($destino) ?>#gestion">
				<?= otmmo_csrf() ?>
				<input type="hidden" name="accion" value="reclutamiento">
				<textarea name="reclutamiento" maxlength="<?= OTMMO_GR_MAX_RECLUTA ?>" aria-label="Texto de reclutamiento" placeholder="A quién buscáis, qué hacéis y a qué hora jugáis."<?= isset($err['reclutamiento']) ? ' aria-invalid="true"' : '' ?>><?= oe($_POST['reclutamiento'] ?? $extra['reclutamiento']) ?></textarea>
				<?php if (isset($err['reclutamiento'])): ?><p class="campo-error"><?= oe($err['reclutamiento']) ?></p><?php endif; ?>
				<div class="gr-pie">
					<label class="casilla"><input type="checkbox" name="reclutando" value="1"<?= (int)$extra['reclutando'] ? ' checked' : '' ?>> Reclutando ahora</label>
					<button type="submit" class="boton boton-sec">Guardar</button>
				</div>
			</form>
		</div>
		<?php endif; ?>
		<?php endif; ?>
	</div>
	<p class="nota">Los rangos, expulsar y salir se gestionan en el juego, en la ventana de gremio (G).</p>
</section>
<?php endif; ?>
