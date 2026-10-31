<?php
/**
 * Galería de fotos del juego (plan Portador de Luz, parte 4): datos y votos. Páginas galeria.php (lista y ficha),
 * galeria-votar.php (votar) y galeria-imagen.php (sirve la imagen). La foto la hace el jugador en el juego y la sube al
 * servicio de fotos (server/fotos/fotos.py); el staff la aprueba en el panel (/ot-admin/fotos). Aquí solo salen las
 * APROBADAS (estado 1). Tablas: server/sql/20261031_fotos.sql.
 *
 * Votos: uno por cuenta y foto (otmmo_fotos_votos, clave primaria foto+cuenta), nunca la propia; otmmo_fotos.votos lleva
 * la cuenta para ordenar sin contar cada vez. «De la semana» y «del mes» = publicadas (aprobadas) en los últimos 7 o
 * 30 días, ordenadas por votos. «Foto de la semana» (portada) = la más votada de las publicadas en los últimos 7 días.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

const OTMMO_FOTOS_DIR = '/srv/fotos'; // volumen /var/lib/otmmo-fotos en solo lectura (deploy/docker-compose.yml)
const OTMMO_FOTOS_POR_PAGINA = 24;
const OTMMO_FOTOS_VOTOS_HORA = 60;
const OTMMO_FOTOS_ORDENES = [
	'semana' => 'Más votadas de la semana',
	'mes' => 'Más votadas del mes',
	'siempre' => 'Más votadas de siempre',
	'recientes' => 'Recientes',
];

/** ¿Hay galería? (tabla creada por el servicio de fotos o por el juego). */
function otmmo_fotos_hay(): bool
{
	global $db;
	static $hay = null;
	if ($hay === null) {
		try {
			$db->query('SELECT 1 FROM `otmmo_fotos` LIMIT 1');
			$hay = true;
		} catch (PDOException $e) {
			$hay = false;
		}
	}
	return $hay;
}

function otmmo_fotos_columnas(): string
{
	return '`f`.`id`, `f`.`clave`, `f`.`titulo`, `f`.`creado`, `f`.`moderado`, `f`.`ancho`, `f`.`alto`, `f`.`votos`, `f`.`account_id`,'
		. ' `p`.`name` AS `autor`, (' . otmmo_filtro_publico() . ') AS `autor_publico`';
}

/** [filas, total] de las aprobadas en ese orden y página. */
function otmmo_fotos_lista(string $orden, int $pagina = 1): array
{
	global $db;
	$desde = ['semana' => time() - 7 * 86400, 'mes' => time() - 30 * 86400][$orden] ?? 0;
	$donde = '`f`.`estado` = 1' . ($desde ? ' AND `f`.`moderado` >= ' . (int)$desde : '');
	$por = $orden === 'recientes' ? '`f`.`moderado` DESC, `f`.`id` DESC' : '`f`.`votos` DESC, `f`.`moderado` DESC, `f`.`id` DESC';
	$total = (int)$db->query("SELECT COUNT(*) FROM `otmmo_fotos` `f` WHERE $donde")->fetchColumn();
	$off = max(0, ($pagina - 1) * OTMMO_FOTOS_POR_PAGINA);
	$filas = $db->query('SELECT ' . otmmo_fotos_columnas() . ' FROM `otmmo_fotos` `f` JOIN `players` `p` ON `p`.`id` = `f`.`player_id`'
		. " WHERE $donde ORDER BY $por LIMIT " . OTMMO_FOTOS_POR_PAGINA . " OFFSET $off")->fetchAll(PDO::FETCH_ASSOC);
	return [$filas, $total];
}

/** Una aprobada o null. */
function otmmo_foto(int $id): ?array
{
	global $db;
	$st = $db->prepare('SELECT ' . otmmo_fotos_columnas() . ' FROM `otmmo_fotos` `f` JOIN `players` `p` ON `p`.`id` = `f`.`player_id` WHERE `f`.`id` = ? AND `f`.`estado` = 1');
	$st->execute([$id]);
	return $st->fetch(PDO::FETCH_ASSOC) ?: null;
}

/** Foto de la semana: la más votada de las publicadas en 7 días (con al menos un voto); si no hay, null. */
function otmmo_foto_semana(): ?array
{
	global $db;
	if (!otmmo_fotos_hay()) return null;
	try {
		$f = $db->query('SELECT ' . otmmo_fotos_columnas() . ' FROM `otmmo_fotos` `f` JOIN `players` `p` ON `p`.`id` = `f`.`player_id`'
			. ' WHERE `f`.`estado` = 1 AND `f`.`moderado` >= ' . (time() - 7 * 86400) . ' AND `f`.`votos` > 0 ORDER BY `f`.`votos` DESC, `f`.`moderado` DESC LIMIT 1')
			->fetch(PDO::FETCH_ASSOC);
		return $f ?: null;
	} catch (PDOException $e) {
		return null;
	}
}

/** Más fotos del mismo autor (para la ficha). */
function otmmo_fotos_del_autor(array $f, int $n = 4): array
{
	global $db;
	$st = $db->prepare('SELECT ' . otmmo_fotos_columnas() . ' FROM `otmmo_fotos` `f` JOIN `players` `p` ON `p`.`id` = `f`.`player_id`'
		. ' WHERE `f`.`estado` = 1 AND `p`.`name` = ? AND `f`.`id` <> ? ORDER BY `f`.`votos` DESC, `f`.`id` DESC LIMIT ' . (int)$n);
	$st->execute([$f['autor'], (int)$f['id']]);
	return $st->fetchAll(PDO::FETCH_ASSOC);
}

/** Ids votados por la cuenta (de entre los que se pasan). */
function otmmo_fotos_votadas(int $cuentaId, array $ids): array
{
	global $db;
	$ids = array_values(array_filter(array_map('intval', $ids)));
	if (!$cuentaId || !$ids) return [];
	$st = $db->prepare('SELECT `foto_id` FROM `otmmo_fotos_votos` WHERE `account_id` = ? AND `foto_id` IN (' . implode(',', $ids) . ')');
	$st->execute([$cuentaId]);
	return array_map('intval', $st->fetchAll(PDO::FETCH_COLUMN));
}

/**
 * Vota (o quita el voto: $quitar). [true, votos] o [false, mensaje para el jugador]. Un voto por cuenta y foto (la clave
 * primaria lo asegura aunque lleguen dos a la vez), nunca la propia, y como mucho OTMMO_FOTOS_VOTOS_HORA a la hora.
 */
function otmmo_fotos_votar(int $cuentaId, int $fotoId, bool $quitar): array
{
	global $db;
	try {
		$f = otmmo_foto($fotoId);
		if (!$f) return [false, 'Esa foto no está en la galería.'];
		if ((int)$f['account_id'] === $cuentaId) return [false, 'No puedes votar tus propias fotos.'];
		$db->beginTransaction();
		if ($quitar) {
			$st = $db->prepare('DELETE FROM `otmmo_fotos_votos` WHERE `foto_id` = ? AND `account_id` = ?');
			$st->execute([$fotoId, $cuentaId]);
			if ($st->rowCount() === 1) $db->prepare('UPDATE `otmmo_fotos` SET `votos` = GREATEST(0, `votos` - 1) WHERE `id` = ?')->execute([$fotoId]);
		} else {
			$st = $db->prepare('SELECT COUNT(*) FROM `otmmo_fotos_votos` WHERE `account_id` = ? AND `fecha` > ?');
			$st->execute([$cuentaId, time() - 3600]);
			if ((int)$st->fetchColumn() >= OTMMO_FOTOS_VOTOS_HORA) {
				$db->rollBack();
				return [false, 'Demasiados votos en una hora. Espera un poco.'];
			}
			$st = $db->prepare('INSERT IGNORE INTO `otmmo_fotos_votos` (`foto_id`, `account_id`, `fecha`) VALUES (?, ?, ?)');
			$st->execute([$fotoId, $cuentaId, time()]);
			if ($st->rowCount() === 1) $db->prepare('UPDATE `otmmo_fotos` SET `votos` = `votos` + 1 WHERE `id` = ?')->execute([$fotoId]);
		}
		$db->commit();
		$st = $db->prepare('SELECT `votos` FROM `otmmo_fotos` WHERE `id` = ?');
		$st->execute([$fotoId]);
		return [true, (int)$st->fetchColumn()];
	} catch (PDOException $e) {
		if ($db->inTransaction()) $db->rollBack();
		error_log('galeria: voto fallido: ' . $e->getMessage());
		return [false, 'Ahora mismo no se puede votar. Inténtalo más tarde.'];
	}
}

/** URL de la imagen (la sirve galeria-imagen.php solo si está aprobada). $t = miniatura de 480 px. */
function otmmo_foto_url(array $f, bool $t = false): string
{
	return getLink('galeria/imagen/' . (int)$f['id'] . ($t ? '-t' : '') . '.webp');
}

/** Autor enlazado a su ficha, o «Un aventurero» si el personaje no es público (staff, oculto, borrado). */
function otmmo_foto_autor(array $f): string
{
	return (int)$f['autor_publico'] ? otmmo_enlace_personaje($f['autor']) : '<span class="tenue">Un aventurero</span>';
}

function otmmo_foto_titulo(array $f): string
{
	return trim((string)$f['titulo']) !== '' ? (string)$f['titulo'] : 'Sin título';
}

function otmmo_votos_texto(int $n): string
{
	return otmmo_num($n) . ($n === 1 ? ' voto' : ' votos');
}
