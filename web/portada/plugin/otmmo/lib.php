<?php
/**
 * Reglas de cuentas y personajes de OT-MMO para la portada. Son las MISMAS que server/cuentas/cuentas.py (la ventana
 * «Crear cuenta» del cliente): si cambia una, cambiar la otra. La autoridad es el servidor: el formulario solo propone.
 */
defined('MYAAC') or die('Direct access not allowed!');

// Invitación al servidor de Discord de Valdren (botón «Únete al Discord» de la cabecera, /jugar y /novedades).
const OTMMO_DISCORD = 'https://discord.gg/ZmJDdDZsn';

// Personaje inicial: ciudad 1 («Vigilia») del mapa propio.
const OTMMO_TOWN_ID = 1;
const OTMMO_LOOKTYPE = ['hombre' => 128, 'mujer' => 136];
const OTMMO_SEXO = ['hombre' => 1, 'mujer' => 0];
const OTMMO_RESERVADOS = ['gm', 'god', 'admin', 'cm', 'tutor', 'staff', 'soporte', 'moderador'];

/** Clases de la Fase 1 (vida/maná/capacidad = CLASES de cuentas.py y de server/scripts/talkactions/clase.lua). */
function otmmo_clases(): array
{
	return [
		'guardian' => ['vocation' => 4, 'vida' => 300, 'mana' => 40, 'cap' => 470, 'nombre' => 'Guardián',
			'rol' => 'Tanque · Cuerpo a cuerpo', 'texto' => 'Atrae los golpes y los aguanta para que nadie del grupo caiga.'],
		'druida' => ['vocation' => 2, 'vida' => 200, 'mana' => 160, 'cap' => 420, 'nombre' => 'Druida',
			'rol' => 'Sanador · Apoyo · Daño', 'texto' => 'Mantiene vivo al grupo o hace caer la tormenta.'],
		'hechicero' => ['vocation' => 1, 'vida' => 180, 'mana' => 180, 'cap' => 400, 'nombre' => 'Hechicero',
			'rol' => 'Daño mágico', 'texto' => 'Fuego, hielo o maná puro: frágil de cerca, devastador de lejos.'],
		'cazador' => ['vocation' => 3, 'vida' => 210, 'mana' => 120, 'cap' => 440, 'nombre' => 'Cazador',
			'rol' => 'Distancia · Mascota', 'texto' => 'Arco, flechas y un lobo fiel. La clase más amable para empezar.'],
		'brujo' => ['vocation' => 11, 'vida' => 180, 'mana' => 180, 'cap' => 400, 'nombre' => 'Brujo',
			'rol' => 'Daño en el tiempo · Invocaciones', 'texto' => 'Roba vida, la guarda como ceniza y la gasta en manifestaciones del Pozo.'],
		'bardo' => ['vocation' => 12, 'vida' => 200, 'mana' => 140, 'cap' => 420, 'nombre' => 'Bardo',
			'rol' => 'Cuerpo a cuerpo · Distancia · Sanador', 'texto' => 'Sus hechizos son canciones: Ctrl y flechas al pulso. Golpea, hiere a distancia o cura.'],
		'gunslinger' => ['vocation' => 13, 'vida' => 220, 'mana' => 100, 'cap' => 440, 'nombre' => 'Gunslinger',
			'rol' => 'Distancia · Pólvora de ceniza', 'texto' => 'Pistolas, rifle o metralleta. Cuenta las balas y recarga a tiempo: en la franja dorada, pega más.'],
	];
}

/** Nombre de clase por id de vocación (las promociones 5-8 y el Monje por si aparecen en la BD). */
function otmmo_nombre_vocacion(int $id): string
{
	static $nombres = [0 => 'Sin clase', 1 => 'Hechicero', 2 => 'Druida', 3 => 'Cazador', 4 => 'Guardián', 5 => 'Hechicero',
		6 => 'Druida', 7 => 'Cazador', 8 => 'Guardián', 9 => 'Monje', 10 => 'Monje', 11 => 'Brujo', 12 => 'Bardo', 13 => 'Gunslinger'];
	return $nombres[$id] ?? 'Sin clase';
}

function oe($texto): string
{
	return htmlspecialchars((string)$texto, ENT_QUOTES, 'UTF-8');
}

/** accounts.name (varchar 32, UNIQUE) derivado del email: la BD misma impide dos cuentas con el mismo email. */
function otmmo_nombre_cuenta(string $email): string
{
	return 'e' . substr(sha1(strtolower($email)), 0, 31);
}

function otmmo_error_email(string $email): ?string
{
	global $db;
	if ($email === '' || strlen($email) > 254
		|| !preg_match('/^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9.-]{1,190}\.[A-Za-z]{2,24}$/', $email)) {
		return 'El email no tiene un formato válido.';
	}
	$st = $db->prepare('SELECT 1 FROM `accounts` WHERE `email` = ? OR `name` = ?');
	$st->execute([$email, otmmo_nombre_cuenta($email)]);
	return $st->fetch() ? 'Ya existe una cuenta con ese email.' : null;
}

/** Mismos requisitos que checkpassword de cuentas.py; devuelve la lista de lo que falta. */
function otmmo_faltas_contrasena(string $pw): array
{
	$faltas = [];
	if (strlen($pw) < 8 || strlen($pw) > 64) $faltas[] = 'entre 8 y 64 caracteres';
	if (!preg_match('/[a-z]/', $pw)) $faltas[] = 'una minúscula';
	if (!preg_match('/[A-Z]/', $pw)) $faltas[] = 'una mayúscula';
	if (!preg_match('/[0-9]/', $pw)) $faltas[] = 'un número';
	if ($pw !== '' && !preg_match('/^[\x21-\x7E]+$/', $pw)) $faltas[] = 'solo letras, números y símbolos sin espacios ni acentos';
	return $faltas;
}

function otmmo_error_nombre(string $nombre): ?string
{
	global $db;
	$len = strlen($nombre);
	if ($len < 3 || $len > 25) {
		return 'El nombre debe tener entre 3 y 25 letras.';
	}
	$palabras = explode(' ', $nombre);
	if (count($palabras) > 3) {
		return 'Usa como máximo 3 palabras.';
	}
	foreach ($palabras as $p) {
		// Solo A-Z: el cliente pinta cp1252 y Canary manda el nombre tal cual (UTF-8); «Muñoz» saldría roto en el juego.
		if (!preg_match("/^[A-Z][a-z']{1,13}$/", $p)) {
			return 'Usa solo letras sin acentos; cada palabra empieza con mayúscula.';
		}
		if (in_array(strtolower($p), OTMMO_RESERVADOS, true)) {
			return 'Ese nombre está reservado.';
		}
	}
	$st = $db->prepare('SELECT 1 FROM `players` WHERE `name` = ?');
	$st->execute([$nombre]);
	return $st->fetch() ? 'Ese nombre ya está en uso.' : null;
}

/**
 * «Premium»: premdays > 0 o cuenta de staff (type >= 3), igual que server/cuentas/cuentas.py (cambio del 22-oct en
 * curso), y además accounts.lastday en el futuro, que es como lo calcula Canary.
 */
function otmmo_es_premium(int $cuentaId): bool
{
	global $db;
	$st = $db->prepare('SELECT `premdays`, `lastday`, `type` FROM `accounts` WHERE `id` = ?');
	$st->execute([$cuentaId]);
	$c = $st->fetch(PDO::FETCH_ASSOC);
	return $c && ((int)$c['premdays'] > 0 || (int)$c['lastday'] > time() || (int)$c['type'] >= 3);
}

function otmmo_limite_personajes(int $cuentaId): int
{
	return otmmo_es_premium($cuentaId) ? (int)config('otmmo_limite_personajes_premium') : (int)config('otmmo_limite_personajes');
}

function otmmo_personajes(int $cuentaId): array
{
	global $db;
	$st = $db->prepare('SELECT `id`, `name`, `level`, `vocation`, `sex` FROM `players` WHERE `account_id` = ? AND `deletion` = 0 ORDER BY `id`');
	$st->execute([$cuentaId]);
	return $st->fetchAll(PDO::FETCH_ASSOC);
}

/** Valida sexo, clase y nombre. Devuelve [campo => mensaje]. */
function otmmo_errores_personaje(string $nombre, string $sexo, string $clase): array
{
	$err = [];
	if (!isset(OTMMO_SEXO[$sexo])) $err['sexo'] = 'Elige el sexo del personaje.';
	if (!isset(otmmo_clases()[$clase])) $err['clase'] = 'Elige la clase del personaje.';
	if ($e = otmmo_error_nombre($nombre)) $err['nombre'] = $e;
	return $err;
}

/** INSERT del personaje: mismas columnas y valores que cuentas.py (más `created`, que lee MyAAC). Dentro de la transacción de quien llama. */
function otmmo_insertar_personaje(int $cuentaId, string $nombre, string $sexo, string $clase): void
{
	global $db;
	$c = otmmo_clases()[$clase];
	$st = $db->prepare('INSERT INTO `players` (`name`, `group_id`, `account_id`, `level`, `vocation`, `health`, `healthmax`,'
		. ' `experience`, `looktype`, `lookhead`, `lookbody`, `looklegs`, `lookfeet`, `mana`, `manamax`, `town_id`, `conditions`,'
		. ' `cap`, `sex`, `created`) VALUES (?, 1, ?, 1, ?, ?, ?, 0, ?, 78, 106, 116, 95, ?, ?, ?, \'\', ?, ?, ?)');
	$st->execute([$nombre, $cuentaId, $c['vocation'], $c['vida'], $c['vida'], OTMMO_LOOKTYPE[$sexo], $c['mana'], $c['mana'],
		OTMMO_TOWN_ID, $c['cap'], OTMMO_SEXO[$sexo], time()]);
}

/**
 * Límite de cuentas creadas por IP y hora (como CREATE_LIMIT de cuentas.py), en un archivo de la cache de MyAAC.
 * ponytail: un solo contenedor; si hay réplicas, mover a la BD.
 */
function otmmo_registros_ip(string $ip, bool $registrar): int
{
	$ruta = CACHE . 'otmmo-registros.json';
	$f = fopen($ruta, 'c+');
	if (!$f) {
		return 0;
	}
	flock($f, LOCK_EX);
	$datos = json_decode(stream_get_contents($f) ?: '{}', true) ?: [];
	$ahora = time();
	foreach ($datos as $k => $veces) {
		$datos[$k] = array_values(array_filter($veces, fn($t) => $ahora - $t < 3600));
		if (!$datos[$k]) unset($datos[$k]);
	}
	if ($registrar) {
		$datos[$ip][] = $ahora;
	}
	ftruncate($f, 0);
	rewind($f);
	fwrite($f, json_encode($datos));
	flock($f, LOCK_UN);
	fclose($f);
	return count($datos[$ip] ?? []);
}

/** Inicia sesión en MyAAC con la cuenta recién creada (lo mismo que hace system/pages/account/login.php). */
/**
 * Abre la sesión de MyAAC. system/login.php la da por buena si accounts.password == getSession('password'): se guarda el
 * HASH tal cual está en la BD (argon2id desde el 4-nov), no la contraseña.
 */
function otmmo_iniciar_sesion(int $cuentaId, string $hashGuardado): void
{
	session_regenerate_id();
	setSession('account', $cuentaId);
	setSession('password', $hashGuardado);
}

/** Hash de contraseña (argon2id, formato PHC: lo leen server/login/login.py y server/cuentas/cuentas.py). */
function otmmo_hash_clave(string $clave): string
{
	return password_hash($clave, PASSWORD_ARGON2ID);
}

/** ¿Es la contraseña? Acepta argon2id y las SHA1 sin sal de antes del 4-nov. */
function otmmo_clave_correcta(string $clave, string $guardada): bool
{
	return str_starts_with($guardada, '$argon2') ? password_verify($clave, $guardada) : hash_equals(strtolower($guardada), sha1($clave));
}

/** Campo oculto con el token CSRF de MyAAC. */
function otmmo_csrf(): string
{
	return '<input type="hidden" name="csrf_token" value="' . oe(csrfToken()) . '">';
}

// --- IP del jugador -------------------------------------------------------------------------------------------------

/** Privada, de loopback o reservada: la de un proxy propio (Caddy, red de Docker), nunca la de un jugador. */
function otmmo_ip_de_confianza(string $ip): bool
{
	return filter_var($ip, FILTER_VALIDATE_IP) !== false
		&& filter_var($ip, FILTER_VALIDATE_IP, FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE) === false;
}

/**
 * IP real del jugador detrás de los Caddy (como server/cuentas/cuentas.py, que lee X-Forwarded-For). Solo se hace caso a
 * X-Forwarded-For si quien conecta es un proxy de confianza (red privada), y se recorre de derecha a izquierda saltando
 * proxies privados: la primera IP pública es la que vio nuestro primer proxy. Así un jugador no puede inventarse la IP
 * escribiendo su propia cabecera (lo que él ponga queda a la izquierda y no se lee).
 */
function otmmo_ip_cliente(): string
{
	$ip = (string)($_SERVER['REMOTE_ADDR'] ?? '');
	if (!otmmo_ip_de_confianza($ip)) {
		return $ip;
	}
	$saltos = array_reverse(array_filter(array_map('trim', explode(',', (string)($_SERVER['HTTP_X_FORWARDED_FOR'] ?? '')))));
	foreach ($saltos as $salto) {
		if (filter_var($salto, FILTER_VALIDATE_IP) === false) {
			break;
		}
		$ip = $salto;
		if (!otmmo_ip_de_confianza($salto)) {
			break;
		}
	}
	return $ip;
}

// --- Listas públicas ------------------------------------------------------------------------------------------------

/**
 * Personajes que nunca salen en listas públicas: cuenta 1 («Sample» de Canary y GOD), staff (group_id > 1), borrados y
 * ocultos (players.hide). $a es el alias de la tabla players en la consulta.
 */
function otmmo_filtro_publico(string $a = 'p'): string
{
	return "`$a`.`group_id` = 1 AND `$a`.`account_id` <> 1 AND `$a`.`deletion` = 0 AND `$a`.`hide` = 0";
}

/** Además de lo anterior, fuera los personajes de prueba (config.portada.php: patrones con * y lista de nombres). */
function otmmo_filtro_clasificacion(string $a = 'p'): string
{
	global $db;
	$sql = otmmo_filtro_publico($a);
	foreach ((array)config('otmmo_clasificacion_excluir_patrones') as $patron) {
		$like = strtr((string)$patron, ['\\' => '\\\\', '%' => '\\%', '_' => '\\_', '*' => '%']);
		$sql .= " AND `$a`.`name` NOT LIKE " . $db->quote($like);
	}
	$nombres = array_filter(array_map('strval', (array)config('otmmo_clasificacion_excluir_nombres')));
	if ($nombres) {
		$sql .= " AND `$a`.`name` NOT IN (" . implode(', ', array_map([$db, 'quote'], $nombres)) . ')';
	}
	return $sql;
}

/** Ids de vocación de cada clase (base y promoción). */
function otmmo_vocaciones_de_clase(string $clave): array
{
	return ['guardian' => [4, 8], 'druida' => [2, 6], 'hechicero' => [1, 5], 'cazador' => [3, 7], 'brujo' => [11], 'bardo' => [12], 'gunslinger' => [13]][$clave] ?? [];
}

// --- Formato --------------------------------------------------------------------------------------------------------

function otmmo_zona(): DateTimeZone
{
	return new DateTimeZone(config('otmmo_zona_reinicio'));
}

/** «22 oct 2026» (con hora si $hora). */
function otmmo_fecha(int $t, bool $hora = false): string
{
	static $meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
	$d = (new DateTime('@' . $t))->setTimezone(otmmo_zona());
	return $d->format('j') . ' ' . $meses[(int)$d->format('n') - 1] . ' ' . $d->format('Y') . ($hora ? ', ' . $d->format('H:i') : '');
}

function otmmo_hace(int $t): string
{
	$s = max(0, time() - $t);
	if ($s < 3600) return 'hace ' . max(1, intdiv($s, 60)) . ' min';
	if ($s < 86400) return 'hace ' . intdiv($s, 3600) . ' h';
	$d = intdiv($s, 86400);
	if ($d === 1) return 'ayer';
	return $d < 30 ? "hace $d días" : otmmo_fecha($t);
}

function otmmo_num(int $n): string
{
	return number_format($n, 0, '.', ',');
}

function otmmo_enlace_personaje(string $nombre): string
{
	return '<a href="' . oe(getLink('personajes/' . rawurlencode($nombre))) . '">' . oe($nombre) . '</a>';
}

/** Nombres y títulos de los logros, de la lista del propio juego (server/scripts/logros/logros.lua, montado :ro). */
function otmmo_logros_info(): array
{
	static $info = null;
	if ($info !== null) {
		return $info;
	}
	$info = [];
	$lua = @file_get_contents('/srv/servidor/logros.lua');
	if ($lua && preg_match_all('/\{\s*"([a-z0-9_]+)",\s*"([^"]+)",\s*"([^"]*)",\s*"[^"]*",\s*\d+(?:,\s*"([^"]+)")?/u', $lua, $mm, PREG_SET_ORDER)) {
		foreach ($mm as $l) {
			$info[$l[1]] = ['nombre' => $l[2], 'texto' => $l[3], 'titulo' => $l[4] ?? ''];
		}
	}
	return $info;
}

/** Hora del reinicio diario en la zona del juego (globalServerSaveTime de config.lua está en UTC), o null. */
function otmmo_hora_reinicio(): ?string
{
	global $config;
	$guardado = trim((string)($config['lua']['globalServerSaveTime'] ?? ''), "\"' ");
	if (!preg_match('/^(\d{1,2}):(\d{2})/', $guardado, $m)) {
		return null;
	}
	$hora = new DateTime('today ' . $m[1] . ':' . $m[2], new DateTimeZone('UTC'));
	return $hora->setTimezone(otmmo_zona())->format('H:i');
}

/** Página no encontrada dentro del tema (la de MyAAC está en inglés). */
function otmmo_no_encontrado(string $texto = 'Esa página no existe o ya no está disponible.'): void
{
	global $title;
	http_response_code(404);
	$title = 'No encontrado';
	echo '<header class="cab-pagina"><h1>No encontrado</h1><p class="bajada">' . oe($texto) . '</p></header>'
		. '<p><a class="boton boton-sec" href="' . oe(BASE_URL) . '">Volver a la portada</a></p>';
}

/**
 * Tablas propias de los gremios (las crea también server/scripts/gremios/gremios.lua al arrancar). false si no se
 * pudieron crear: entonces las páginas leen solo las tablas de Canary.
 */
function otmmo_gr_tablas(PDO $db): bool
{
	static $ok = null;
	if ($ok === null) {
		try {
			$db->exec('CREATE TABLE IF NOT EXISTS `otmmo_gremio_rangos` (`rank_id` INT NOT NULL, `permisos` INT NOT NULL DEFAULT 0,'
				. ' `nombre` VARCHAR(40) NOT NULL DEFAULT \'\','
				. ' PRIMARY KEY (`rank_id`), CONSTRAINT `otmmo_gremio_rangos_fk` FOREIGN KEY (`rank_id`) REFERENCES `guild_ranks` (`id`) ON DELETE CASCADE)');
			$db->exec('ALTER TABLE `otmmo_gremio_rangos` ADD COLUMN IF NOT EXISTS `nombre` VARCHAR(40) NOT NULL DEFAULT \'\'');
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

/**
 * Nombre de rango para mostrar: el de otmmo_gremio_rangos (alias `x`, con tildes) o, si no hay, guild_ranks.name
 * (alias `r`, sin tildes: es el que usa el motor). Va en el SELECT; con $tablas = false solo el de Canary.
 */
function otmmo_gr_nombre_rango(bool $tablas): string
{
	return $tablas ? "COALESCE(NULLIF(`x`.`nombre`, ''), `r`.`name`)" : '`r`.`name`';
}

/** Los rangos que crea Canary al fundar un gremio vienen en inglés; los que pongan los jugadores se dejan tal cual. */
function otmmo_rango(string $rango): string
{
	return ['The Leader' => 'Líder', 'Vice-Leader' => 'Segundo al mando', 'Member' => 'Miembro'][$rango] ?? $rango;
}

// --- Wiki y arte ----------------------------------------------------------------------------------------------------

/** Datos de la wiki (wiki.json, GENERADO por scripts/generar-wiki.py desde server/scripts y el vault). */
function otmmo_wiki(): array
{
	static $w = null;
	if ($w === null) {
		$w = json_decode((string)@file_get_contents(__DIR__ . '/wiki.json'), true) ?: [];
		$w += ['clases' => [], 'dungeons' => [], 'monstruos' => [], 'regiones' => [], 'raids' => ['lista' => []], 'heroica' => [], 'prisa' => []];
	}
	return $w;
}

/** «Isla de la Raíz Antigua» → «isla-de-la-raiz-antigua» (rutas y nombres de las ilustraciones). */
function otmmo_slug(string $t): string
{
	$t = strtr(mb_strtolower($t, 'UTF-8'), ['á' => 'a', 'é' => 'e', 'í' => 'i', 'ó' => 'o', 'ú' => 'u', 'ü' => 'u', 'ñ' => 'n']);
	return trim(preg_replace('/[^a-z0-9]+/', '-', $t), '-');
}

/** URL de una ilustración del tema (templates/otmmo/arte/, PixelLab; ver CREDITOS.md). null si no existe. */
function otmmo_arte(string $archivo): ?string
{
	return is_file(TEMPLATES . 'otmmo/arte/' . $archivo) ? BASE_URL . 'templates/otmmo/arte/' . rawurlencode($archivo) : null;
}

function otmmo_rango_nivel(?array $n): string
{
	return $n ? ($n[0] === $n[1] ? (string)$n[0] : $n[0] . '–' . $n[1]) : '—';
}

/** Cabecera de página con ilustración de fondo (la primera de cada página; el tema la pinta como banda). */
function otmmo_cabecera(string $titulo, string $bajada = '', ?string $arte = null, string $miga = ''): void
{
	$estilo = $arte ? ' style="--arte: url(\'' . oe($arte) . '\')"' : '';
	echo '<header class="cab-pagina' . ($arte ? ' con-arte' : '') . '"' . $estilo . '>'
		. ($miga !== '' ? '<p class="miga">' . $miga . '</p>' : '')
		. '<h1>' . oe($titulo) . '</h1>'
		. ($bajada !== '' ? '<p class="bajada">' . oe($bajada) . '</p>' : '')
		. '</header>';
}

// --- Launcher de Windows y noticias ---------------------------------------------------------------------------------

/**
 * ValdrenLauncher: versión, tamaño, fecha y URL del instalador, leídos del mismo latest.json con el que el launcher se
 * actualiza solo (así la web nunca se queda vieja). Primero de la carpeta de descargas montada en /srv/descargas/launcher
 * (deploy/docker-compose.yml); si no está, de la URL pública. Cache de 10 min en la cache de MyAAC (1 min si falla).
 * Sin datos, devuelve al menos la URL fija del instalador.
 */
function otmmo_launcher(): array
{
	static $info = null;
	if ($info !== null) {
		return $info;
	}
	$base = rtrim((string)(config('otmmo_url_descargas') ?: 'https://valdren-online.com/descargas/launcher'), '/');
	$info = ['url' => $base . '/ValdrenLauncher-setup.exe', 'version' => null, 'tamano' => null, 'fecha' => null];
	$cache = CACHE . 'otmmo-launcher.json';
	if (is_file($cache)) {
		$d = json_decode((string)file_get_contents($cache), true);
		if (is_array($d) && filemtime($cache) > time() - (!empty($d['version']) ? 600 : 60)) {
			return $info = $d + $info;
		}
	}
	$dir = '/srv/descargas/launcher/';
	$ctx = stream_context_create(['http' => ['timeout' => 3, 'user_agent' => 'valdren-portada']]);
	$json = is_file($dir . 'latest.json') ? file_get_contents($dir . 'latest.json') : @file_get_contents($base . '/latest.json', false, $ctx);
	$latest = $json ? json_decode($json, true) : null;
	if (is_array($latest) && !empty($latest['version'])) {
		$info['version'] = (string)$latest['version'];
		$info['fecha'] = !empty($latest['pub_date']) ? (strtotime($latest['pub_date']) ?: null) : null;
		$url = (string)($latest['platforms']['windows-x86_64']['url'] ?? '');
		if (preg_match('#^https://#', $url)) {
			$info['url'] = $url;
		}
		$archivo = basename((string)parse_url($info['url'], PHP_URL_PATH));
		if (is_file($dir . $archivo)) {
			$info['tamano'] = filesize($dir . $archivo);
		} else {
			$h = @get_headers($info['url'], true, stream_context_create(['http' => ['method' => 'HEAD', 'timeout' => 3]]));
			$largo = is_array($h) ? ($h['Content-Length'] ?? $h['content-length'] ?? null) : null;
			$info['tamano'] = is_array($largo) ? (int)end($largo) : ($largo !== null ? (int)$largo : null);
		}
	}
	@file_put_contents($cache, json_encode($info));
	return $info;
}

/** «6,5 MB». */
function otmmo_megas(?int $bytes): string
{
	return $bytes ? number_format($bytes / 1048576, 1, ',', '.') . ' MB' : '';
}

/** Datos del launcher en una línea: «Windows 10 y 11 · versión 0.2.0 · 6,5 MB». */
function otmmo_launcher_linea(): string
{
	$l = otmmo_launcher();
	return implode(' · ', array_filter(['Windows 10 y 11', $l['version'] ? 'versión ' . $l['version'] : '', otmmo_megas($l['tamano'])]));
}

/**
 * Imagen y extracto de una noticia. Las que llegan de Discord (tools/bot/noticias.js) traen article_image (ruta de la
 * primera imagen, servida desde la web) y article_text (extracto); las antiguas, solo el cuerpo.
 */
function otmmo_noticia_imagen(array $n): ?string
{
	$img = (string)($n['article_image'] ?? '');
	return preg_match('#^/images/noticias/[A-Za-z0-9._-]+$#', $img) ? $img : null;
}

/** Miniatura de 720 px que el bot guarda junto a cada imagen («-m.webp»); si no está, la imagen entera. */
function otmmo_noticia_miniatura(array $n): ?string
{
	$img = otmmo_noticia_imagen($n);
	if (!$img) {
		return null;
	}
	$mini = preg_replace('/\.[a-z]+$/', '-m.webp', $img);
	return is_file(BASE . ltrim($mini, '/')) ? $mini : $img;
}

function otmmo_noticia_extracto(array $n, int $max = 240): string
{
	$t = trim((string)($n['article_text'] ?? ''));
	if ($t === '') {
		$t = trim(preg_replace('/\s+/u', ' ', html_entity_decode(strip_tags((string)$n['body']), ENT_QUOTES | ENT_HTML5, 'UTF-8')));
	}
	if (mb_strlen($t) > $max) {
		$t = mb_substr($t, 0, $max - 1);
		$t = preg_replace('/\s+\S*$/u', '', $t) . '…';
	}
	return $t;
}

// --- Portador de Luz (31-oct) -----------------------------------------------------------------------------------------
// Fuente de verdad: accounts.lastday de Canary (días premium nativos). Misma regla de días que server/cuentas/cuentas.py
// (SQL_SUMAR_DIAS) y tools/bot/portador.js; cada canje queda en otmmo_portador (UNIQUE origen+referencia).

const OTMMO_PORTADOR_SQL_BASE = 'IF(`lastday` = 0 AND `premdays` > 0, UNIX_TIMESTAMP() + `premdays` * 86400, GREATEST(`lastday`, UNIX_TIMESTAMP()))';
const OTMMO_PORTADOR_INTENTOS = 10; // canjes fallidos por cuenta (y por IP) y hora

/** Fin del Portador de Luz de la cuenta (segundos UNIX; 0 = no lo es). Los días viejos puestos solo en premdays cuentan. */
function otmmo_portador_hasta(int $cuentaId): int
{
	global $db;
	$st = $db->prepare('SELECT `lastday`, `premdays` FROM `accounts` WHERE `id` = ?');
	$st->execute([$cuentaId]);
	$c = $st->fetch(PDO::FETCH_ASSOC);
	if (!$c) return 0;
	$hasta = (int)$c['lastday'];
	if ($hasta === 0 && (int)$c['premdays'] > 0) $hasta = time() + (int)$c['premdays'] * 86400;
	return $hasta > time() ? $hasta : 0;
}

/** «LUZ-ABCD-EFGH» tal como lo escriba el jugador (minúsculas, espacios, sin guiones). */
function otmmo_portador_normalizar(string $codigo): string
{
	$c = strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $codigo));
	if (str_starts_with($c, 'LUZ')) $c = substr($c, 3);
	return strlen($c) === 8 ? 'LUZ-' . substr($c, 0, 4) . '-' . substr($c, 4) : '';
}

/**
 * Canjea un código de un solo uso. Devuelve [true, días] o [false, mensaje para el jugador].
 * Límite: OTMMO_PORTADOR_INTENTOS fallos por hora por cuenta y por IP (otmmo_portador_intentos).
 */
function otmmo_portador_canjear(int $cuentaId, string $codigo, string $ip): array
{
	global $db;
	try {
		// Tabla propia de la web (las de pagos y códigos las crean cuentas.py y el bot; server/sql/20261031_portador.sql)
		$db->exec('CREATE TABLE IF NOT EXISTS `otmmo_portador_intentos` (`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,'
			. ' `account_id` INT NOT NULL, `ip` VARCHAR(45) NOT NULL DEFAULT \'\', `fecha` INT NOT NULL,'
			. ' KEY `account_id` (`account_id`, `fecha`), KEY `ip` (`ip`, `fecha`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');
		$st = $db->prepare('SELECT COUNT(*) FROM `otmmo_portador_intentos` WHERE (`account_id` = ? OR `ip` = ?) AND `fecha` > ?');
		$st->execute([$cuentaId, $ip, time() - 3600]);
		if ((int)$st->fetchColumn() >= OTMMO_PORTADOR_INTENTOS) {
			return [false, 'Demasiados intentos fallidos. Espera una hora y vuelve a intentarlo.'];
		}
		$fallo = function (string $msg) use ($db, $cuentaId, $ip): array {
			if ($db->inTransaction()) $db->rollBack();
			$db->prepare('INSERT INTO `otmmo_portador_intentos` (`account_id`, `ip`, `fecha`) VALUES (?, ?, ?)')->execute([$cuentaId, substr($ip, 0, 45), time()]);
			return [false, $msg];
		};
		$codigo = otmmo_portador_normalizar($codigo);
		if ($codigo === '') return $fallo('Ese código no es válido. Tiene la forma LUZ-XXXX-XXXX.');
		$db->beginTransaction();
		$st = $db->prepare('SELECT `dias`, `caduca`, `canjeado_por` FROM `otmmo_portador_codigos` WHERE `codigo` = ? FOR UPDATE');
		$st->execute([$codigo]);
		$c = $st->fetch(PDO::FETCH_ASSOC);
		if (!$c) return $fallo('Ese código no existe. Revisa que esté bien escrito.');
		if ($c['canjeado_por'] !== null) return $fallo('Ese código ya se usó.');
		if ((int)$c['caduca'] <= time()) return $fallo('Ese código caducó. Abre un ticket en Discord si crees que es un error.');
		$dias = (int)$c['dias'];
		$db->prepare('UPDATE `otmmo_portador_codigos` SET `canjeado_por` = ?, `canjeado_en` = ? WHERE `codigo` = ?')->execute([$cuentaId, time(), $codigo]);
		$db->prepare('INSERT INTO `otmmo_portador` (`account_id`, `origen`, `referencia`, `dias`, `fecha`, `detalle`) VALUES (?, \'codigo\', ?, ?, ?, ?)')
			->execute([$cuentaId, $codigo, $dias, time(), 'web']);
		$b = OTMMO_PORTADOR_SQL_BASE;
		$db->prepare("UPDATE `accounts` SET `lastday` = IF($b + ? * 86400 > UNIX_TIMESTAMP(), $b + ? * 86400, 0),"
			. ' `premdays` = IF(`lastday` > UNIX_TIMESTAMP(), FLOOR((`lastday` - UNIX_TIMESTAMP()) / 86400), 0),'
			. ' `premdays_purchased` = `premdays_purchased` + GREATEST(?, 0) WHERE `id` = ?')->execute([$dias, $dias, $dias, $cuentaId]);
		$db->commit();
		return [true, $dias];
	} catch (PDOException $e) {
		if ($db->inTransaction()) $db->rollBack();
		error_log('portador: canje fallido: ' . $e->getMessage());
		return [false, 'Ahora mismo no se pueden canjear códigos. Inténtalo más tarde.'];
	}
}

// --- Discord (discord.php): textos de ?discord=… y estado del vínculo ---------------------------------------------
function otmmo_discord_aviso(?string $codigo): ?string
{
	return [
		'ok' => 'Listo: tu cuenta quedó ligada a tu Discord.',
		'usado' => 'Ese Discord ya está ligado a otra cuenta de Valdren. Inicia sesión con esa cuenta.',
		'cancelado' => 'Cancelaste el acceso con Discord.',
		'caducado' => 'El enlace caducó. Vuelve a intentarlo.',
		'sesion' => 'Inicia sesión primero.',
		'error' => 'Discord no respondió. Vuelve a intentarlo en un momento.',
		'apagado' => 'El acceso con Discord no está disponible ahora mismo.',
	][$codigo ?? ''] ?? null;
}

/** [discord_id|null, es_tester] de una cuenta. */
function otmmo_discord_estado(int $cuentaId): array
{
	global $db;
	$st = $db->prepare('SELECT v.`discord_id`, (t.`discord_id` IS NOT NULL) AS `tester` FROM `otmmo_discord_vinculos` v'
		. ' LEFT JOIN `otmmo_testers` t ON t.`discord_id` = v.`discord_id` WHERE v.`account_id` = ?');
	try {
		$st->execute([$cuentaId]);
		$f = $st->fetch(PDO::FETCH_ASSOC);
	} catch (PDOException $e) {
		$f = false; // otmmo_testers aún no existe (la crean el bot o el juego)
	}
	return $f ? [$f['discord_id'], (bool)$f['tester']] : [null, false];
}

