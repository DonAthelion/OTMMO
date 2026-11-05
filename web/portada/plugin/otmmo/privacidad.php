<?php
/**
 * Política de privacidad (ruta privacidad). Texto llano; la pide TikTok for Developers (y Meta y Google) para las apps
 * de publicación de /redes del panel. Debe coincidir con lo que el código guarda de verdad.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';
$title = 'Política de privacidad';
otmmo_cabecera('Política de privacidad', 'Qué datos guardamos, para qué y cómo pedir que se borren. Última actualización: 5 de noviembre de 2026.');
?>
<div class="prosa">
	<h2>Qué guardamos</h2>
	<ul>
		<li><strong>De tu cuenta:</strong> el email, la contraseña cifrada (nunca en texto plano) y la fecha de creación.</li>
		<li><strong>De Discord:</strong> tu identificador y nombre de usuario, y nada más. Pedimos solo el permiso «identify»: no vemos tus mensajes ni tus servidores.</li>
		<li><strong>Del juego:</strong> tus personajes, su progreso, objetos, mensajes del chat y del correo del juego, y registros de actividad para resolver fallos y detectar trampas.</li>
		<li><strong>Técnicos:</strong> la dirección IP de las conexiones al juego y a la web, para seguridad y para aplicar suspensiones. La web usa una cookie de sesión para mantenerte conectado.</li>
	</ul>
	<h2>Para qué</h2>
	<p>Solo para que el juego funcione, mantenerlo seguro y justo, y mostrar datos públicos del juego en la web (clasificación, personajes, gremios). No vendemos ni cedemos tus datos a nadie y no hay publicidad.</p>
	<h2>Terceros</h2>
	<ul>
		<li><strong>Discord</strong>, para crear la cuenta y ligarla.</li>
		<li>Si apoyas el proyecto en <strong>Ko-fi o Patreon</strong>, el pago lo procesan ellos; nosotros no vemos ni guardamos datos de pago.</li>
		<li><strong>YouTube, TikTok e Instagram:</strong> las usamos solo para publicar contenido del juego en las cuentas oficiales de Valdren. No recogemos datos de quienes ven o comentan esas publicaciones.</li>
	</ul>
	<h2>Cuánto tiempo y cómo borrarlos</h2>
	<p>Guardamos los datos mientras la cuenta exista. Para ver qué tenemos de ti o pedir que borremos tu cuenta y tus datos, escríbenos en nuestro <a href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Discord</a>; lo hacemos en un plazo de 30 días. Los registros de seguridad pueden conservarse hasta 90 días más.</p>
	<h2>Cambios</h2>
	<p>Si cambia algo importante, lo anunciamos en <a href="<?= oe(getLink('novedades')) ?>">Noticias</a>. Lee también los <a href="<?= oe(getLink('terminos')) ?>">términos del servicio</a>.</p>
</div>
