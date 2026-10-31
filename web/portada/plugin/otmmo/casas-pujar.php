<?php
/** Pujar desde la ficha (ruta casas/{id}/pujar, POST con CSRF y sesión). Con fetch responde JSON; sin JavaScript
 * vuelve a la ficha con el aviso. La puja queda en cola y la confirma el juego en unos segundos. */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/casas-lib.php';

$casaId = (int)($id ?? 0);
$json = str_contains((string)($_SERVER['HTTP_ACCEPT'] ?? ''), 'application/json');
$responder = function (bool $ok, string $msg, int $puja = 0) use ($json, $casaId) {
	if ($json) {
		header('Content-Type: application/json; charset=utf-8');
		echo json_encode(['ok' => $ok, 'mensaje' => $msg, 'puja' => $puja], JSON_UNESCAPED_UNICODE);
	} else {
		setSession('casas_aviso', json_encode([$ok, $msg]));
		header('Location: ' . getLink('casas/' . $casaId) . '#pujar');
	}
	exit;
};
if (!$logged) {
	$responder(false, 'Entra con tu cuenta para pujar.');
}
if (!isRequestMethod('post')) {
	header('Location: ' . getLink('casas/' . $casaId));
	exit;
}
csrfProtect();
[$ok, $r] = otmmo_casas_pujar((int)$account_logged->getId(), $casaId, (int)($_POST['personaje'] ?? 0), (int)preg_replace('/\D/', '', (string)($_POST['cantidad'] ?? '0')));
$ok ? $responder(true, 'Puja enviada. El juego la confirma en unos segundos.', (int)$r) : $responder(false, (string)$r);
