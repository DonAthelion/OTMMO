<?php
/**
 * Casas: datos y reglas de la web (página casas.php, puja casas-pujar.php, sondeo casas-estado.php).
 * El juego manda: server/scripts/casas/casas.lua crea el catálogo (otmmo_casas, desde Casas.LISTA), procesa la cola de
 * pujas cada 3 s (el banco solo lo toca el servidor del juego), cierra subastas y cobra alquileres. La web solo LEE y
 * deja pujas en la cola (otmmo_casas_pujas, estado 0) tras comprobar lo mismo que comprobará el juego, para avisar
 * antes. Las tablas: server/sql/20261031_casas.sql (misma definición que casas.lua).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

// Mismos valores que server/scripts/casas/casas.lua (Casas.NIVEL, Casas.DURACION, Casas.subida).
const OTMMO_CASAS_NIVEL = 15;
const OTMMO_CASAS_DURACION_H = 72;
const OTMMO_CASAS_PUJAS_HORA = 20;
const OTMMO_CASAS_LATIDO = 300; // sin repaso del juego en 5 min = «el servidor no está procesando pujas»

function otmmo_casas_subida(int $puja): int
{
	return max(10, (int)ceil($puja * 0.05));
}

/** ¿Hay sistema de casas? (tabla creada por el juego con Casas.ACTIVAS). */
function otmmo_casas_hay(): bool
{
	global $db;
	static $hay = null;
	if ($hay === null) {
		try {
			$hay = (int)$db->query('SELECT COUNT(*) FROM `otmmo_casas` WHERE `abierta` = 1')->fetchColumn() > 0;
		} catch (PDOException $e) {
			$hay = false;
		}
	}
	return $hay;
}

/** El juego repasa las casas cada minuto (otmmo_casas.actualizado): si no, las pujas se quedan en cola. */
function otmmo_casas_en_marcha(): bool
{
	global $db;
	try {
		return (int)$db->query('SELECT MAX(`actualizado`) FROM `otmmo_casas` WHERE `abierta` = 1')->fetchColumn() > time() - OTMMO_CASAS_LATIDO;
	} catch (PDOException $e) {
		return false;
	}
}

/** Todas las casas abiertas con su estado (dueño, subasta). */
function otmmo_casas_lista(?int $id = null): array
{
	global $db;
	$sql = 'SELECT `c`.*, `o`.`name` AS `dueno_nombre`, `s`.`inicio`, `s`.`fin`, `s`.`puja`, `s`.`pujador`, `s`.`pujador_cuenta`, `s`.`pujador_nombre`, `s`.`pujas`'
		. ' FROM `otmmo_casas` `c` LEFT JOIN `players` `o` ON `o`.`id` = `c`.`dueno` AND `c`.`dueno` > 0'
		. ' LEFT JOIN `otmmo_casas_subastas` `s` ON `s`.`casa_id` = `c`.`id` WHERE `c`.`abierta` = 1'
		. ($id !== null ? ' AND `c`.`id` = ' . (int)$id : '') . ' ORDER BY `c`.`orden`, `c`.`id`';
	return $db->query($sql)->fetchAll(PDO::FETCH_ASSOC);
}

/** Nombre sin la ciudad delante en la lista agrupada («Juncobruma, casa de los Juncos» → «Casa de los Juncos»). */
function otmmo_casas_corto(array $c): string
{
	$pre = $c['ciudad'] . ', ';
	return str_starts_with($c['nombre'], $pre) ? mb_strtoupper(mb_substr($c['nombre'], mb_strlen($pre), 1)) . mb_substr($c['nombre'], mb_strlen($pre) + 1) : $c['nombre'];
}

/** 'ocupada' | 'subasta' | 'libre' */
function otmmo_casas_estado(array $c): string
{
	if ((int)$c['dueno'] > 0) return 'ocupada';
	return $c['pujador'] !== null ? 'subasta' : 'libre';
}

function otmmo_casas_minimo(array $c): int
{
	return $c['pujador'] !== null ? (int)$c['puja'] + otmmo_casas_subida((int)$c['puja']) : (int)$c['alquiler'];
}

/** Fotos de tema/otmmo/casas: fachada y plantas (de la más baja a la más alta). */
function otmmo_casas_fotos(int $id): array
{
	$dir = TEMPLATES . 'otmmo/casas/';
	$url = BASE_URL . 'templates/otmmo/casas/';
	$f = ['fachada' => is_file($dir . "$id-fachada.webp") ? $url . "$id-fachada.webp" : null, 'plantas' => []];
	foreach (glob($dir . "$id-planta-*.webp") ?: [] as $p) {
		if (preg_match('/-planta-(\d+)\.webp$/', $p, $m)) $f['plantas'][(int)$m[1]] = $url . basename($p);
	}
	krsort($f['plantas']); // z 7 (planta baja) primero
	return $f;
}

function otmmo_casas_piso(int $z, int $zBase): string
{
	$n = $zBase - $z;
	return $n === 0 ? 'Planta baja' : ($n === 1 ? 'Primer piso' : "Piso $n");
}

/** Estado público para el sondeo (lista o una casa). Nombres de jugadores solo públicos (filtro de la clasificación). */
function otmmo_casas_json(array $c): array
{
	$e = otmmo_casas_estado($c);
	return [
		'id' => (int)$c['id'], 'estado' => $e, 'minimo' => otmmo_casas_minimo($c),
		'puja' => $e === 'subasta' ? (int)$c['puja'] : null, 'pujador' => $e === 'subasta' ? $c['pujador_nombre'] : null,
		'fin' => $e === 'subasta' ? (int)$c['fin'] : null, 'pujas' => $e === 'subasta' ? (int)$c['pujas'] : 0,
		'dueno' => $e === 'ocupada' ? $c['dueno_nombre'] : null,
	];
}

/** Últimas pujas aceptadas de una casa (en la subasta abierta). */
function otmmo_casas_pujas(int $id, int $desde, int $n = 12): array
{
	global $db;
	$st = $db->prepare('SELECT `b`.`cantidad`, `b`.`procesado`, `b`.`estado`, `p`.`name` FROM `otmmo_casas_pujas` `b` JOIN `players` `p` ON `p`.`id` = `b`.`player_id`'
		. ' WHERE `b`.`casa_id` = ? AND `b`.`estado` IN (1, 3, 4) AND `b`.`creado` >= ? ORDER BY `b`.`id` DESC LIMIT ' . (int)$n);
	$st->execute([$id, $desde]);
	return $st->fetchAll(PDO::FETCH_ASSOC);
}

/** Personajes de la cuenta que pueden pujar (nivel) con su banco. */
function otmmo_casas_mis_personajes(int $cuentaId): array
{
	global $db;
	$st = $db->prepare('SELECT `p`.`id`, `p`.`name`, `p`.`level`, `p`.`balance`, (`o`.`player_id` IS NOT NULL) AS `en_linea` FROM `players` `p`'
		. ' LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id` WHERE `p`.`account_id` = ? AND `p`.`deletion` = 0 ORDER BY `p`.`level` DESC, `p`.`id`');
	$st->execute([$cuentaId]);
	return $st->fetchAll(PDO::FETCH_ASSOC);
}

/** Casa de la cuenta (dueño) o subasta que va ganando, para avisar en la ficha. */
function otmmo_casas_de_cuenta(int $cuentaId): array
{
	global $db;
	$st = $db->prepare('SELECT `c`.`id`, `c`.`nombre` FROM `otmmo_casas` `c` JOIN `players` `p` ON `p`.`id` = `c`.`dueno` WHERE `p`.`account_id` = ? LIMIT 1');
	$st->execute([$cuentaId]);
	$duena = $st->fetch(PDO::FETCH_ASSOC) ?: null;
	if (!$duena) {
		$st = $db->prepare('SELECT `h`.`id`, `h`.`name` AS `nombre` FROM `houses` `h` JOIN `players` `p` ON `p`.`id` = `h`.`owner` WHERE `p`.`account_id` = ? LIMIT 1');
		$st->execute([$cuentaId]);
		$duena = $st->fetch(PDO::FETCH_ASSOC) ?: null;
	}
	$st = $db->prepare('SELECT `s`.`casa_id` AS `id`, `c`.`nombre`, `s`.`puja`, `s`.`pujador_nombre` FROM `otmmo_casas_subastas` `s` JOIN `otmmo_casas` `c` ON `c`.`id` = `s`.`casa_id` WHERE `s`.`pujador_cuenta` = ? LIMIT 1');
	$st->execute([$cuentaId]);
	$ganando = $st->fetch(PDO::FETCH_ASSOC) ?: null;
	$st = $db->prepare('SELECT `b`.`id`, `b`.`casa_id`, `b`.`cantidad`, `b`.`estado`, `b`.`motivo`, `b`.`creado` FROM `otmmo_casas_pujas` `b` WHERE `b`.`account_id` = ? ORDER BY `b`.`id` DESC LIMIT 1');
	$st->execute([$cuentaId]);
	$ultima = $st->fetch(PDO::FETCH_ASSOC) ?: null;
	return ['duena' => $duena, 'ganando' => $ganando, 'ultima' => $ultima];
}

/**
 * Deja una puja en la cola tras comprobarla (el juego la vuelve a comprobar). Devuelve [true, id de la puja] o
 * [false, mensaje para el jugador].
 */
function otmmo_casas_pujar(int $cuentaId, int $casaId, int $playerId, int $cantidad): array
{
	global $db;
	try {
		$c = otmmo_casas_lista($casaId)[0] ?? null;
		if (!$c) return [false, 'Esa casa no se alquila.'];
		if (!otmmo_casas_en_marcha()) return [false, 'El servidor del juego no está en línea ahora: las pujas se procesan en el juego. Inténtalo en unos minutos.'];
		$e = otmmo_casas_estado($c);
		if ($e === 'ocupada') return [false, 'Esa casa ya tiene dueño.'];
		$p = null;
		foreach (otmmo_casas_mis_personajes($cuentaId) as $x) if ((int)$x['id'] === $playerId) $p = $x;
		if (!$p) return [false, 'Elige uno de tus personajes.'];
		if ((int)$p['level'] < OTMMO_CASAS_NIVEL) return [false, 'Hace falta un personaje de nivel ' . OTMMO_CASAS_NIVEL . ' o más.'];
		if ((int)$c['solo_portador'] && otmmo_portador_hasta($cuentaId) === 0) return [false, 'Esta casa es solo para Portadores de Luz.'];
		$mia = otmmo_casas_de_cuenta($cuentaId);
		if ($mia['duena']) return [false, 'Tu cuenta ya tiene una casa (una por cuenta).'];
		if ($mia['ganando'] && (int)$mia['ganando']['id'] !== $casaId) return [false, 'Ya vas ganando la subasta de «' . $mia['ganando']['nombre'] . '»: solo una puja ganadora por cuenta.'];
		if ($e === 'subasta' && (int)$c['pujador_cuenta'] === $cuentaId && (int)$c['pujador'] !== $playerId)
			return [false, 'Ya vas ganando esta subasta con ' . $c['pujador_nombre'] . ': sube la puja con ese mismo personaje.'];
		$minimo = otmmo_casas_minimo($c);
		if ($cantidad < $minimo || $cantidad > 2000000000) return [false, 'La puja mínima ahora es ' . otmmo_num($minimo) . ' de oro.'];
		$falta = ($e === 'subasta' && (int)$c['pujador'] === $playerId) ? $cantidad - (int)$c['puja'] : $cantidad;
		// con el personaje conectado el saldo de la BD puede ir por detrás: lo decide el juego
		if (!(int)$p['en_linea'] && (int)$p['balance'] < $falta) return [false, 'No tienes ' . otmmo_num($falta) . ' de oro en el banco con ' . $p['name'] . '.'];
		$st = $db->prepare('SELECT SUM(`estado` = 0) AS `pendientes`, SUM(`creado` > ?) AS `hora` FROM `otmmo_casas_pujas` WHERE `account_id` = ?');
		$st->execute([time() - 3600, $cuentaId]);
		$r = $st->fetch(PDO::FETCH_ASSOC);
		if ((int)$r['pendientes'] > 0) return [false, 'Tienes una puja esperando confirmación: espera unos segundos.'];
		if ((int)$r['hora'] >= OTMMO_CASAS_PUJAS_HORA) return [false, 'Demasiadas pujas en una hora. Espera un poco.'];
		$db->prepare('INSERT INTO `otmmo_casas_pujas` (`casa_id`, `player_id`, `account_id`, `cantidad`, `creado`, `origen`) VALUES (?, ?, ?, ?, ?, \'web\')')
			->execute([$casaId, $playerId, $cuentaId, $cantidad, time()]);
		return [true, (int)$db->lastInsertId()];
	} catch (PDOException $e) {
		error_log('casas: puja fallida: ' . $e->getMessage());
		return [false, 'Ahora mismo no se puede pujar. Inténtalo más tarde.'];
	}
}

function otmmo_casas_quedan(int $fin): string
{
	$s = max(0, $fin - time());
	if ($s === 0) return 'cerrando';
	$d = intdiv($s, 86400); $h = intdiv($s % 86400, 3600); $m = intdiv($s % 3600, 60);
	return $d > 0 ? "{$d} d {$h} h" : ($h > 0 ? "{$h} h {$m} min" : max(1, $m) . ' min');
}
