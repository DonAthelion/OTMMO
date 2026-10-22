<?php
/**
 * Páginas de MyAAC que un jugador podría abrir por URL pero que no tienen versión propia (casas, monstruos, foro,
 * recuperar cuenta, cambiar email, borrar personaje...). Salen en inglés y con otro estilo: se cortan aquí con un 404 en
 * español en vez de enseñarlas. Lista de rutas en plugins/otmmo.json.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

otmmo_no_encontrado('Esta sección todavía no está disponible en la web.');
