<?php
/** Sondeo de las casas (ruta casas/estado, GET; la página lo pide cada pocos segundos): JSON con el estado de todas o de
 * una (?casa=ID: también sus últimas pujas y, con sesión, la última puja de la cuenta). */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/casas-lib.php';

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
$salida = ['ahora' => time(), 'en_marcha' => false, 'casas' => []];
if (otmmo_casas_hay()) {
	$id = isset($_GET['casa']) ? (int)$_GET['casa'] : null;
	$salida['en_marcha'] = otmmo_casas_en_marcha();
	$lista = otmmo_casas_lista($id);
	$salida['casas'] = array_map('otmmo_casas_json', $lista);
	if ($id !== null && $lista) {
		$c = $lista[0];
		$salida['pujas'] = array_map(fn($b) => ['nombre' => $b['name'], 'cantidad' => (int)$b['cantidad'], 'cuando' => otmmo_hace((int)$b['procesado'])],
			$c['inicio'] !== null ? otmmo_casas_pujas($id, (int)$c['inicio']) : []);
		if ($logged) {
			$u = otmmo_casas_de_cuenta((int)$account_logged->getId())['ultima'];
			if ($u && (int)$u['casa_id'] === $id) {
				$salida['mia'] = ['id' => (int)$u['id'], 'estado' => (int)$u['estado'], 'cantidad' => (int)$u['cantidad'], 'motivo' => $u['motivo']];
			}
		}
	}
}
echo json_encode($salida, JSON_UNESCAPED_UNICODE);
exit;
