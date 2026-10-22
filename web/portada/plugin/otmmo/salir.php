<?php
/** Cerrar sesión (ruta account/logout) y volver a la portada. */
defined('MYAAC') or die('Direct access not allowed!');
if ($logged) {
	require SYSTEM . 'logout.php';
}
header('Location: ' . BASE_URL);
exit;
