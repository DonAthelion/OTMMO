<?php
/** Votar una foto de la galería (ruta galeria/{id}/votar, POST con sesión y CSRF). Con fetch (galeria.js) responde JSON;
 * sin JavaScript vuelve a la ficha con el aviso. quitar=1 retira el voto. Reglas en galeria-lib.php (otmmo_fotos_votar). */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/galeria-lib.php';

$fotoId = (int)($id ?? 0);
$json = str_contains((string)($_SERVER['HTTP_ACCEPT'] ?? ''), 'application/json');
$responder = function (bool $ok, string $msg, int $votos = 0, bool $votada = false) use ($json, $fotoId) {
	if ($json) {
		header('Content-Type: application/json; charset=utf-8');
		header('Cache-Control: no-store');
		echo json_encode(['ok' => $ok, 'mensaje' => $msg, 'votos' => $votos, 'votos_texto' => otmmo_votos_texto($votos), 'votada' => $votada], JSON_UNESCAPED_UNICODE);
	} else {
		setSession('galeria_aviso', json_encode([$ok, $msg]));
		header('Location: ' . getLink('galeria/' . $fotoId));
	}
	exit;
};
if (!$logged) {
	$responder(false, 'Entra con tu cuenta para votar.');
}
if (!isRequestMethod('post')) {
	header('Location: ' . getLink('galeria/' . $fotoId));
	exit;
}
csrfProtect();
$quitar = ($_POST['quitar'] ?? '0') === '1';
[$ok, $r] = otmmo_fotos_votar((int)$account_logged->getId(), $fotoId, $quitar);
$ok ? $responder(true, $quitar ? 'Voto retirado.' : '¡Gracias por tu voto!', (int)$r, !$quitar) : $responder(false, (string)$r);
