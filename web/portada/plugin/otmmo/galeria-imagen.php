<?php
/**
 * Imagen de la galería (ruta galeria/imagen/{archivo}: «ID.webp» la foto, «ID-t.webp» la miniatura). Solo de fotos
 * APROBADAS: el archivo está fuera de la raíz web (volumen del servicio de fotos en /srv/fotos, solo lectura) y se busca
 * por la clave aleatoria de la BD, nunca por un nombre que mande el navegador. Siempre image/webp y nosniff.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/galeria-lib.php';

$m = [];
if (!preg_match('/^(\d{1,10})(-t)?\.webp$/', (string)($archivo ?? ''), $m) || !otmmo_fotos_hay()) {
	http_response_code(404);
	exit;
}
$st = $db->prepare('SELECT `clave` FROM `otmmo_fotos` WHERE `id` = ? AND `estado` = 1');
$st->execute([(int)$m[1]]);
$clave = (string)$st->fetchColumn();
$ruta = OTMMO_FOTOS_DIR . '/' . $clave . (($m[2] ?? '') === '-t' ? '-t' : '') . '.webp';
if (!preg_match('/^[0-9a-f]{32}$/', $clave) || !is_file($ruta)) {
	http_response_code(404);
	exit;
}
while (ob_get_level() > 0) {
	ob_end_clean();
}
$etag = '"' . $clave . (($m[2] ?? '') === '-t' ? 't' : '') . '"';
header('Content-Type: image/webp');
header('X-Content-Type-Options: nosniff');
header('Content-Security-Policy: default-src \'none\'');
header('Cache-Control: public, max-age=3600'); // una retirada deja de verse en una hora como mucho
header('ETag: ' . $etag);
if (trim((string)($_SERVER['HTTP_IF_NONE_MATCH'] ?? '')) === $etag) {
	http_response_code(304);
	exit;
}
header('Content-Length: ' . filesize($ruta));
readfile($ruta);
exit;
