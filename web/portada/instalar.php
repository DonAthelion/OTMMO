<?php
/**
 * Instalador de la portada por línea de comandos (sustituye al instalador web de MyAAC, que no se publica).
 *
 *   docker compose -p otmmo -f deploy/docker-compose.yml --env-file deploy/.env exec portada php /opt/portada/instalar.php
 *
 * Idempotente. ANTES de la primera vez: respaldo de la BD (mariadb-dump). Qué hace:
 *   1. Crea las tablas myaac_* (CREATE TABLE IF NOT EXISTS del schema.sql oficial de MyAAC 1.9.5).
 *   2. AÑADE (nunca borra ni cambia) las columnas que el código de MyAAC lee en accounts / players / guilds. Todas con
 *      valor por defecto: Canary, login-server y server/cuentas insertan con columnas explícitas y no se enteran.
 *   3. Escribe los ajustes de MyAAC que decide el proyecto (tema, español, sin tienda ni puntos, login por email...).
 *   4. Siembra las novedades iniciales si myaac_news está vacía.
 * No crea cuentas ni personajes (ni administrador ni «samples»). Para dar admin a una cuenta existente:
 *   php /var/www/html/aac give:admin <email>   (o UPDATE accounts SET web_flags = 3 WHERE email = ...).
 */
if (PHP_SAPI !== 'cli') {
	http_response_code(404);
	exit;
}

define('MYAAC_INSTALL', true);
require '/var/www/html/common.php';
require SYSTEM . 'functions.php';
require LIBS . 'pot/OTS.php';
$ots = POT::getInstance();
require SYSTEM . 'database.php';
if (!isset($db)) {
	fwrite(STDERR, "No hay conexión con la BD: " . ($error ?? '?') . "\n");
	exit(1);
}

function paso(string $texto): void { echo $texto, "\n"; }

// 1. Tablas propias de MyAAC.
$db->exec(file_get_contents('/opt/myaac-install/install/includes/schema.sql'));
paso('Tablas myaac_* listas.');

$version = $db->query("SELECT `value` FROM `myaac_config` WHERE `name` = 'database_version'")->fetchColumn();
if ($version === false) {
	$db->exec("INSERT INTO `myaac_config` (`name`, `value`) VALUES ('database_version', '" . DATABASE_VERSION . "')");
}

// 2. Columnas que MyAAC necesita (solo ADD si falta; subconjunto de install/tools/5-database.php sin los MODIFY/CHANGE).
$columnas = [
	'accounts' => [
		'key' => "VARCHAR(64) NOT NULL DEFAULT ''",
		'created' => 'INT(11) NOT NULL DEFAULT 0',
		'rlname' => "VARCHAR(255) NOT NULL DEFAULT ''",
		'location' => "VARCHAR(255) NOT NULL DEFAULT ''",
		'country' => "VARCHAR(3) NOT NULL DEFAULT ''",
		'web_lastlogin' => 'INT(11) NOT NULL DEFAULT 0',
		'web_flags' => 'INT(11) NOT NULL DEFAULT 0',
		'email_verified' => 'TINYINT(1) NOT NULL DEFAULT 0',
		'email_new' => "VARCHAR(255) NOT NULL DEFAULT ''",
		'email_new_time' => 'INT(11) NOT NULL DEFAULT 0',
		'email_code' => "VARCHAR(255) NOT NULL DEFAULT ''",
		'email_next' => 'INT(11) NOT NULL DEFAULT 0',
		'premium_points' => 'INT(11) NOT NULL DEFAULT 0',
	],
	'players' => [
		'created' => 'INT(11) NOT NULL DEFAULT 0',
		'hide' => 'TINYINT(1) NOT NULL DEFAULT 0',
	],
	'guilds' => [
		'description' => "VARCHAR(5000) NOT NULL DEFAULT ''",
		'logo_name' => "VARCHAR(255) NOT NULL DEFAULT 'default.gif'",
	],
];
foreach ($columnas as $tabla => $cols) {
	foreach ($cols as $col => $def) {
		if (!$db->hasColumn($tabla, $col)) {
			$db->exec("ALTER TABLE `$tabla` ADD `$col` $def");
			paso("Columna añadida: $tabla.$col");
		}
	}
}

// 3. Ajustes (tabla myaac_settings, «core»). Se reescriben solo estas claves; el resto queda con su valor por defecto.
$ajustes = [
	'template' => 'otmmo',
	'template_allow_change' => 'false',
	'date_timezone' => 'America/Mexico_City',
	'friendly_urls' => 'true',
	'anonymous_usage_statistics' => 'false',
	'meta_description' => 'MMORPG de fantasía oscura que se juega desde el navegador.',
	'footer_powered_by' => 'false',
	// Nombres en español; deben coincidir con server/xml/vocations.xml y con VOCATIONS del login-server.
	'vocations' => 'Sin clase, Hechicero, Druida, Cazador, Guardián, Hechicero, Druida, Cazador, Guardián, Monje, Monje, Brujo, Bardo, Gunslinger',
	'vocations_amount' => '13',
	'towns' => "0=Sin ciudad\n1=Vigilia",
	'genders' => 'Mujer, Hombre',
	'account_types' => 'Ninguno, Normal, Tutor, Tutor sénior, Moderador, Administrador de comunidad, Dios',
	// Cuentas: login con email (como el cliente), sin correo saliente todavía.
	'mail_enabled' => 'false',
	'account_mail_verify' => 'false',
	'account_login_by_email' => 'true',
	'account_login_by_email_fallback' => 'false',
	'account_create_auto_login' => 'true',
	'account_create_character_create' => 'true',
	'account_country' => 'false',
	'characters_per_account' => '5', // tope duro; el 2/5 real lo aplica plugins/otmmo/crear-personaje.php
	// Sin monetización: ni días ni puntos premium ni monedas al crear; sin tienda ni pagos por cambios.
	'account_premium_days' => '0',
	'account_premium_points' => '0',
	'account_coins' => '0',
	'account_coins_transferable' => '0',
	'gifts_system' => 'false',
	'account_generate_new_reckey' => 'false',
	'account_change_character_name' => 'false',
	'account_change_character_sex' => 'false',
	'account_mail_confirmed_reward' => 'false',
	'highscores_balance' => 'false',
	'characters_balance' => 'false',
	'guild_need_premium' => 'false',
	// Foro fuera por ahora (no hay moderación).
	'forum' => '',
	// Estado del mundo: protocolo de estado de Canary. El puerto sale de statusProtocolPort de deploy/server/config.lua
	// (ver entrypoint.sh); el ajuste status_port de MyAAC no sirve con números.
	'status_enabled' => 'true',
	'status_ip' => 'server',
	// Panel de admin sin instalar plugins ni páginas PHP desde la web.
	'admin_plugins_manage_enable' => 'false',
	'admin_pages_php_enable' => 'false',
];
$db->beginTransaction();
$borrar = $db->prepare("DELETE FROM `myaac_settings` WHERE `name` = 'core' AND `key` = ?");
$poner = $db->prepare("INSERT INTO `myaac_settings` (`name`, `key`, `value`) VALUES ('core', ?, ?)");
foreach ($ajustes as $clave => $valor) {
	$borrar->execute([$clave]);
	$poner->execute([$clave, $valor]);
}
$db->commit();
paso(count($ajustes) . ' ajustes escritos.');

// 4. Categorías de noticias (las usa la página de noticias de MyAAC) y novedades iniciales.
if ((int)$db->query('SELECT COUNT(*) FROM `myaac_news_categories`')->fetchColumn() === 0) {
	foreach ([0, 1, 2, 3, 4] as $icono) {
		$db->exec("INSERT INTO `myaac_news_categories` (`icon_id`) VALUES ($icono)");
	}
}
if ((int)$db->query('SELECT COUNT(*) FROM `myaac_news`')->fetchColumn() === 0) {
	$novedades = [
		['2026-10-21 12:00', 'Monturas y pociones con espera',
			'<p>Caballos en el establo de Gaspar desde nivel 10 y monturas raras de jefe desde nivel 30. Las pociones comparten una espera de 60 segundos en combate.</p>'],
		['2026-10-22 12:00', 'Llega el Brujo',
			'<p>Una clase nueva que roba vida, la guarda como Reserva de Ceniza y la gasta en manifestaciones del Pozo. También: aggro con medidor, intercambio entre jugadores, logros con títulos y el mapa pulido.</p>'],
	];
	$st = $db->prepare('INSERT INTO `myaac_news` (`title`, `body`, `type`, `date`, `category`, `player_id`) VALUES (?, ?, 1, ?, 1, 0)');
	foreach ($novedades as [$fecha, $titulo, $cuerpo]) {
		$st->execute([$titulo, $cuerpo, (new DateTime($fecha, new DateTimeZone('America/Mexico_City')))->getTimestamp()]);
	}
	paso('Novedades iniciales sembradas.');
}

// Cache de MyAAC (ajustes, rutas, plantillas) fuera, para que tome lo nuevo.
foreach (glob(CACHE . '{*,twig/*}', GLOB_BRACE) ?: [] as $f) {
	if (is_file($f) && !str_ends_with($f, 'index.html')) {
		@unlink($f);
	}
}
@unlink(CACHE . 'route.cache');
paso('Listo.');
