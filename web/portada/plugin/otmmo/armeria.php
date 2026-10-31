<?php
/**
 * La Armería ya no es página aparte: vive dentro de la ficha del personaje (personaje.php). Las direcciones antiguas
 * /armeria/NOMBRE se redirigen (301) a la ficha unida; si no hay personaje, la ficha da su 404 de siempre.
 */
defined('MYAAC') or die('Direct access not allowed!');

$nombre = isset($name) ? str_replace('+', ' ', rawurldecode((string)$name)) : '';
header('Location: ' . getLink('personajes' . ($nombre !== '' ? '/' . rawurlencode($nombre) : '')), true, 301);
exit;
