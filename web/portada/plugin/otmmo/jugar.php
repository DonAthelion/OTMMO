<?php
/**
 * Jugar / Descargas (rutas jugar, descargas, downloads): el launcher de Windows (ValdrenLauncher) y el cliente web.
 * Versión, tamaño y URL del instalador salen del latest.json del launcher (otmmo_launcher en lib.php).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Jugar';
$cliente = (string)config('otmmo_url_cliente');
$l = otmmo_launcher();
otmmo_cabecera('Jugar', 'Dos puertas al mismo mundo, con la misma cuenta: el launcher de Windows o el navegador.', otmmo_arte('faro-vigilia.png'));
?>
<div class="jugar">
	<section id="windows" class="jugar-opcion jugar-opcion-pri" aria-labelledby="t-win">
		<div class="jugar-cab">
			<h2 id="t-win">Windows</h2>
			<p>ValdrenLauncher instala el juego y lo mantiene al día solo: lo abres, se actualiza y entras.</p>
		</div>
		<p class="jugar-accion">
			<a class="boton boton-pri boton-grande" href="<?= oe($l['url']) ?>" download>Descargar para Windows</a>
			<?php if ($l['tamano']): ?><span class="tenue"><?= oe(otmmo_megas($l['tamano'])) ?></span><?php endif; ?>
		</p>
		<dl class="jugar-datos">
			<div><dt>Requisitos</dt><dd>Windows 10 u 11 de 64 bits</dd></div>
			<?php if ($l['version']): ?><div><dt>Versión</dt><dd><span class="cifra"><?= oe($l['version']) ?></span><?php if ($l['fecha']): ?> <span class="tenue">del <?= otmmo_fecha((int)$l['fecha']) ?></span><?php endif; ?></dd></div><?php endif; ?>
			<?php if ($l['tamano']): ?><div><dt>Tamaño</dt><dd><?= oe(otmmo_megas($l['tamano'])) ?></dd></div><?php endif; ?>
		</dl>
		<div class="aviso-smartscreen">
			<h3>Si Windows avisa al abrirlo</h3>
			<p>El instalador todavía no lleva firma digital, así que Windows SmartScreen puede decir que protegió tu equipo. Para seguir:</p>
			<ol>
				<li>Pulsa <strong>Más información</strong>.</li>
				<li>Pulsa <strong>Ejecutar de todas formas</strong>.</li>
			</ol>
		</div>
	</section>
	<section class="jugar-opcion" aria-labelledby="t-web">
		<div class="jugar-cab">
			<h2 id="t-web">En el navegador</h2>
			<p>Sin instalar nada. Chrome, Edge o Firefox recientes, en una computadora con teclado y ratón.</p>
		</div>
		<p class="jugar-accion"><a class="boton boton-sec boton-grande" href="<?= oe($cliente) ?>">Abrir el juego</a></p>
		<p class="tenue recorte"><?= oe(preg_replace('#^https?://#', '', rtrim($cliente, '/'))) ?></p>
	</section>
</div>

<section class="bloque" aria-labelledby="t-pasos">
	<header class="bloque-cab"><h2 id="t-pasos">Primeros pasos</h2></header>
	<ol class="pasos">
		<li><span class="paso-num">1</span><div><span class="fuerte">Crea tu cuenta:</span> primero conectas tu Discord y después eliges email, contraseña y personaje. Sirve igual en Windows y en el navegador. <?php if (!$logged): ?><a href="<?= oe(getLink('account/create')) ?>">Crear cuenta</a><?php endif; ?></div></li>
		<li><span class="paso-num">2</span><div><span class="fuerte">Pide acceso de tester.</span> Valdren está en pruebas cerradas: entra a nuestro Discord y pídelo allí. <a href="<?= oe(OTMMO_DISCORD) ?>" rel="noopener">Únete al Discord</a></div></li>
		<li><span class="paso-num">3</span><div><span class="fuerte">Elige tu clase.</span> La rama de talento se elige más tarde, a nivel 10. <a href="<?= oe(getLink('wiki/clases')) ?>">Ver las clases</a></div></li>
		<li><span class="paso-num">4</span><div><span class="fuerte">Entra en Vigilia,</span> la ciudad del Último Faro. Las primeras misiones están en la ciudad y en el Bosque del Tuerto.</div></li>
		<li><span class="paso-num">5</span><div><span class="fuerte">Busca grupo</span> para las dungeons: tanque, sanador y dos de daño. <a href="<?= oe(getLink('wiki/dungeons')) ?>">Ver las dungeons</a></div></li>
	</ol>
</section>
