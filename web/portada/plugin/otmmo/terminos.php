<?php
/**
 * Términos del servicio (ruta terminos). Texto llano; los pide TikTok for Developers para la app de publicación de
 * /redes del panel. Revisar con el equipo antes de cambiarlo.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';
$title = 'Términos del servicio';
otmmo_cabecera('Términos del servicio', 'Lo que aceptas al crear una cuenta y jugar a Valdren. Última actualización: 5 de noviembre de 2026.');
?>
<div class="prosa">
	<h2>El servicio</h2>
	<p>Valdren es un juego en línea gratuito, en fase de pruebas cerradas. Puede tener errores, reinicios, cambios de equilibrio y borrados de progreso mientras dure la fase de pruebas. Se ofrece tal cual, sin garantía de disponibilidad.</p>
	<h2>Tu cuenta</h2>
	<p>Para jugar necesitas una cuenta ligada a Discord. Eres responsable de lo que pase con tu cuenta: no la compartas ni la vendas. Una persona puede tener una cuenta.</p>
	<h2>Normas de juego</h2>
	<ul>
		<li>Nada de programas de terceros que jueguen por ti (bots, macros) ni que modifiquen el cliente para sacar ventaja.</li>
		<li>Si encuentras un fallo que da ventaja, avísanos en Discord en vez de aprovecharlo.</li>
		<li>Trata a los demás con respeto: sin acoso, amenazas, discriminación ni contenido sexual o violento fuera de lugar en el chat, nombres o gremios.</li>
		<li>Nada de vender ni comprar personajes, oro u objetos del juego por dinero real.</li>
		<li>No te hagas pasar por el equipo de Valdren.</li>
	</ul>
	<p>Si incumples estas normas podemos avisarte, suspender o cerrar la cuenta, según la gravedad.</p>
	<h2>Contenido</h2>
	<p>El juego, su mundo, su arte y su código son del equipo de Valdren, salvo el arte de terceros con licencia libre que se detalla en <a href="<?= oe(getLink('creditos')) ?>">Créditos</a>. Las capturas y vídeos que hagas del juego puedes compartirlos libremente.</p>
	<h2>Redes sociales</h2>
	<p>Valdren publica vídeos y noticias en sus propias cuentas de YouTube, TikTok e Instagram mediante sus herramientas oficiales. Esas publicaciones solo usan contenido del propio juego.</p>
	<h2>Cambios y contacto</h2>
	<p>Podemos cambiar estos términos; los cambios se anuncian en <a href="<?= oe(getLink('novedades')) ?>">Noticias</a> y en nuestro <a href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Discord</a>, que también es el canal de contacto.</p>
	<p>Lee también la <a href="<?= oe(getLink('privacidad')) ?>">política de privacidad</a>.</p>
</div>
