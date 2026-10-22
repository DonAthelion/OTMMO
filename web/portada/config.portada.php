<?php
/**
 * Config de la portada (MyAAC). Versionada y SIN secretos: las credenciales de la BD llegan por variables de entorno
 * (deploy/docker-compose.yml las toma de deploy/.env). El config.local.php de la imagen solo hace require de este archivo.
 */

// --- Juego (lo que muestra el tema) ---------------------------------------------------------------------------------
// Nombre visible del juego: provisional. Cambiarlo AQUÍ cambia la cabecera, los títulos y los textos del tema.
$config['otmmo_nombre'] = 'VALDREN';

// Enlace de «Jugar en el navegador». Hoy el cliente vive en la raíz del dominio público.
$config['otmmo_url_cliente'] = getenv('PORTADA_URL_CLIENTE') ?: 'https://cacas.duckhosting.com.mx/';

// Etiqueta de temporada junto al nombre del juego en la cabecera.
$config['otmmo_temporada'] = 'Temporada 0';

// Zona horaria en la que se muestra la hora del reinicio diario (el servidor corre en UTC).
$config['otmmo_zona_reinicio'] = 'America/Mexico_City';

// Nombre provisional del estado de cuenta que permite más personajes (premdays > 0, lastday futuro o staff: plugins/otmmo/lib.php).
$config['otmmo_premium_nombre'] = 'Premium';
$config['otmmo_limite_personajes'] = 2;
$config['otmmo_limite_personajes_premium'] = 5;

// Personajes de prueba fuera de la clasificación (y del top y los logros de la portada). Además de esto siempre se excluyen
// el staff (group_id > 1), los ocultos (players.hide), los borrados y la cuenta 1 de Canary.
// Patrones: * = cualquier texto, sin distinguir mayúsculas. Nombres: exactos.
$config['otmmo_clasificacion_excluir_patrones'] = ['Kit*', 'Prueba*'];
$config['otmmo_clasificacion_excluir_nombres'] = [];

// --- MyAAC -------------------------------------------------------------------------------------------------------------
$config['installed'] = true;
$config['env'] = 'prod';
// MyAAC lee config.lua (nombre del servidor, puertos, hora de guardado) de aquí: deploy/server/config.lua montado :ro.
$config['server_path'] = '/srv/servidor/';
if (getenv('PORTADA_URL')) {
	$config['site_url'] = getenv('PORTADA_URL');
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
