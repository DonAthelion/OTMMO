<?php
/**
 * Config de la portada (MyAAC). Versionada y SIN secretos: las credenciales de la BD llegan por variables de entorno
 * (deploy/docker-compose.yml las toma de deploy/.env). El config.local.php de la imagen solo hace require de este archivo.
 */

// --- Juego (lo que muestra el tema) ---------------------------------------------------------------------------------
// Nombre visible del juego: provisional. Cambiarlo AQUÍ cambia la cabecera, los títulos y los textos del tema.
$config['otmmo_nombre'] = 'VALDREN';

// Enlace de «Jugar en el navegador». Hoy el cliente vive en /ot/otclient.html. Con la opción A de publicación pasa a
// /jugar/ (deploy/web/caddy-compartido-portada.txt): se cambia con PORTADA_URL_CLIENTE en deploy/.env, no aquí.
$config['otmmo_url_cliente'] = getenv('PORTADA_URL_CLIENTE') ?: 'https://play.valdren-online.com/';

// Carpeta pública del launcher de Windows (latest.json + instalador). La web lee de ahí versión y tamaño (otmmo_launcher en
// plugin/otmmo/lib.php; primero de /srv/descargas/launcher si está montada).
$config['otmmo_url_descargas'] = 'https://valdren-online.com/descargas/launcher';

// Etiqueta de temporada junto al nombre del juego en la cabecera.
$config['otmmo_temporada'] = 'Temporada 0';

// Zona horaria en la que se muestra la hora del reinicio diario (el servidor corre en UTC).
$config['otmmo_zona_reinicio'] = 'America/Mexico_City';

// Nombre del estado de cuenta que permite más personajes (premdays > 0, lastday futuro o staff: plugins/otmmo/lib.php).
// 31-oct: «Portador de Luz». Nunca «Premium» en lo que ve el jugador.
$config['otmmo_premium_nombre'] = 'Portador de Luz';
$config['otmmo_limite_personajes'] = 2;
$config['otmmo_limite_personajes_premium'] = 5;

// Personajes de prueba fuera de la clasificación (y del top y los logros de la portada). Además de esto siempre se excluyen
// el staff (group_id > 1), los ocultos (players.hide), los borrados y la cuenta 1 de Canary.
// Patrones: * = cualquier texto, sin distinguir mayúsculas. Nombres: exactos.
// Apertura (23-oct): nombres exactos en vez de «Kit*»/«Prueba*», que también habrían sacado a un jugador real llamado
// «Kitty» o «Pruebas». Patrones solo para el equipo que tiene varios personajes con el mismo prefijo.
$config['otmmo_clasificacion_excluir_patrones'] = [
	'Athelion*',     // equipo: Athelion, Athelion Cazador, Athelion Druida, Athelion Hechicero...
];
$config['otmmo_clasificacion_excluir_nombres'] = [
	// Personajes de prueba (cuentas dev1/dev2 y kit-*@prueba.local)
	'Prueba Uno', 'Prueba Dos',
	'Kitguardian', 'Kitdruida', 'Kithechicero', 'Kitcazador', 'Kitcazadora', 'Kitbrujo',
	// Equipo
	'Juanerix', 'Cacas',
	'Popo',          // equipo (decisión 5-nov)
	'Cronista Ulric', // grabador de los clips de Ulric
	'Kaisyl',        // configurable: quitar esta línea si Kaisyl debe salir en la clasificación
];

// --- MyAAC -------------------------------------------------------------------------------------------------------------
$config['installed'] = true;
$config['env'] = 'prod';
// MyAAC lee config.lua (nombre del servidor, puertos, hora de guardado) de aquí: deploy/server/config.lua montado :ro.
$config['server_path'] = '/srv/servidor/';
if (getenv('PORTADA_URL')) {
	$config['site_url'] = getenv('PORTADA_URL');
	// Publicada detrás de HTTPS: la cookie de sesión solo viaja cifrada (en 127.0.0.1:8096, sin PORTADA_URL, no se pide).
	if (str_starts_with(getenv('PORTADA_URL'), 'https://')) {
		ini_set('session.cookie_secure', '1');
	}
}

// Credenciales SOLO por entorno. Canary guarda SHA1 sin sal (deuda D-SEC-1, igual que server/cuentas/cuentas.py).
$config['database_overwrite'] = true;
$config['database_host'] = getenv('DB_HOST') ?: 'db';
$config['database_port'] = 3306;
$config['database_user'] = getenv('DB_USER') ?: 'otmmo';
$config['database_password'] = getenv('DB_PASSWORD') ?: '';
$config['database_name'] = getenv('DB_NAME') ?: 'otmmo';
$config['database_encryption'] = 'sha1';
// Las migraciones de MyAAC pueden alterar tablas del juego: nunca solas al arrancar. Se aplican a mano y con respaldo.
$config['database_auto_migrate'] = false;
