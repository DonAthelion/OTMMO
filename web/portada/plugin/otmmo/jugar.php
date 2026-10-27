<?php
/** Jugar / Descargas (rutas jugar, descargas, downloads): el cliente web y la descarga para Windows (ValdrenLauncher). */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Jugar';
$cliente = (string)config('otmmo_url_cliente');
otmmo_cabecera('Jugar', 'El juego se abre en el navegador, sin instalar nada. Solo necesitas una cuenta.', otmmo_arte('faro-vigilia.png'));
?>
<div class="jugar">
	<section class="jugar-opcion jugar-opcion-pri" aria-labelledby="t-web">
		<h2 id="t-web">En el navegador</h2>
		<p>Chrome, Edge o Firefox recientes, en una computadora con teclado y ratón. Entra con el email y la contraseña de tu cuenta.</p>
		<p><a class="boton boton-pri boton-grande" href="<?= oe($cliente) ?>">Abrir el juego</a></p>
		<p class="tenue recorte"><?= oe(preg_replace('#^https?://#', '', $cliente)) ?></p>
	</section>
	<section class="jugar-opcion" aria-labelledby="t-win">
		<h2 id="t-win">Windows</h2>
		<p>ValdrenLauncher instala el cliente y lo mantiene al día solo. Windows puede avisar de que es una aplicación desconocida: pulsa «Más información» y «Ejecutar de todas formas».</p>
		<p><a class="boton" href="https://cacas.duckhosting.com.mx/skymp/valdren/launcher/ValdrenLauncher-setup.exe" download>Descargar para Windows</a></p>
	</section>
</div>

<section class="bloque" aria-labelledby="t-pasos">
	<header class="bloque-cab"><h2 id="t-pasos">Primeros pasos</h2></header>
	<ol class="pasos">
		<li><span class="paso-num cifra">1</span><div><span class="fuerte">Crea tu cuenta</span> con un email y una contraseña. <?php if (!$logged): ?><a href="<?= oe(getLink('account/create')) ?>">Crear cuenta</a><?php endif; ?></div></li>
		<li><span class="paso-num cifra">2</span><div><span class="fuerte">Elige tu clase.</span> La rama de talento se elige más tarde, a nivel 10. <a href="<?= oe(getLink('wiki/clases')) ?>">Ver las clases</a></div></li>
		<li><span class="paso-num cifra">3</span><div><span class="fuerte">Abre el juego</span> y entra en Vigilia, la ciudad del Último Faro. Las primeras misiones están en la ciudad y en el Bosque del Tuerto.</div></li>
		<li><span class="paso-num cifra">4</span><div><span class="fuerte">Busca grupo</span> para las dungeons: tanque, sanador y dos de daño. <a href="<?= oe(getLink('wiki/dungeons')) ?>">Ver las dungeons</a></div></li>
	</ol>
</section>
