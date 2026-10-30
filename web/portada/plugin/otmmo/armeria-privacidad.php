<?php
/** Guarda qué personajes de la cuenta muestran su armería (ruta account/armeria, desde el bloque de Mi cuenta). */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/armeria-lib.php';

if (!$logged || !isRequestMethod('post')) {
	header('Location: ' . getLink('account/manage'));
	exit;
}
csrfProtect();
$cuentaId = (int)$account_logged->getId();
$visibles = array_fill_keys(array_map('intval', (array)($_POST['visible'] ?? [])), true);
if (!otmmo_ar_crear_tabla()) {
	$title = 'Mi cuenta';
	echo '<header class="cab-pagina"><h1>No se pudo guardar</h1><p class="bajada">Inténtalo de nuevo en unos minutos.</p></header>'
		. '<p><a class="boton boton-sec" href="' . oe(getLink('account/manage')) . '">Volver a Mi cuenta</a></p>';
	return;
}
$st = $db->prepare('INSERT INTO `otmmo_armeria_privacidad` (`player_id`, `oculta`, `fecha`) VALUES (?, ?, ?)'
	. ' ON DUPLICATE KEY UPDATE `oculta` = VALUES(`oculta`), `fecha` = VALUES(`fecha`)');
// Solo los personajes de esta cuenta: el formulario no decide de quién son.
// Los que no tienen armería pública (casilla desactivada, no llega) se quedan como estaban.
$pjs = otmmo_personajes($cuentaId);
$publicos = otmmo_ar_publicos(array_map(fn($p) => (int)$p['id'], $pjs));
foreach ($pjs as $p) {
	if (!isset($publicos[(int)$p['id']])) continue;
	$st->execute([(int)$p['id'], isset($visibles[(int)$p['id']]) ? 0 : 1, time()]);
}
header('Location: ' . getLink('account/manage') . '?armeria=1#t-armeria');
exit;
