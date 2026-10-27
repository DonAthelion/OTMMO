<?php
/**
 * Lore (ruta lore): la parte PÚBLICA de la Biblia del mundo (vault OT-MMO/lore/biblia-del-mundo-valdren.md, §2, §6-8 y
 * §11). A propósito NO se cuenta la «verdad secreta» (§3: qué es el Pozo, quién fue el Rey Hueco, qué pasó la Noche de
 * las Cenizas) ni el final del capítulo: eso lo descubre el jugador con las misiones de nivel 20 en adelante.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Lore';
$w = otmmo_wiki();
otmmo_cabecera('El Último Faro', 'Primera campaña de ' . config('otmmo_nombre') . ', del nivel 1 al 100.', otmmo_arte('region-ruinas-de-ardamar.png'));
?>
<div class="lore">
	<blockquote class="cita-lore">«El último faro sigue encendido. Por ahora.»</blockquote>

	<section class="lore-parte" aria-labelledby="t-premisa">
		<h2 id="t-premisa">Vigilia</h2>
		<div class="prosa">
			<p>Vigilia es un puerto construido alrededor de una bahía, al este de una isla. Su último faro sigue encendido
				mientras el recuerdo de un reino caído, Valdren, se convierte poco a poco en mito. Nadie está del todo de
				acuerdo sobre qué destruyó el reino. Los pescadores temen la niebla, los mercaderes desconfían de las rutas de
				montaña y los más viejos cuentan que una noche se apagaron ocho fuegos más allá del mar.</p>
			<p>La vida sigue: se vende pescado, se levantan casas, se forjan armas, los caminantes duermen en las posadas y la
				Guardia intenta mantener abiertos los caminos. Pero llegan cargamentos con marcas de nueve rayos, crece el
				contrabando de mineral y el faro necesita un mantenimiento que ni sus propios operarios entienden del todo.</p>
			<p class="pregunta-lore">¿Por qué importa tanto mantener encendido ese faro?</p>
		</div>
	</section>

	<section class="lore-parte" aria-labelledby="t-ceniza">
		<h2 id="t-ceniza">La ceniza gris</h2>
		<div class="prosa">
			<p>Hay una ceniza que no es hollín. Aparece donde se rompió un juramento, en caminos que nadie recuerda haber
				abandonado, en las ruinas de las Tierras Grises. A veces está quieta. A veces repite ecos de gente que ya no
				está. Los brujos de Valdren hacen tratos con lo que la produce; dicen que no son malvados por ello, y no
				siempre mienten.</p>
		</div>
	</section>

	<section class="lore-parte" aria-labelledby="t-pueblos">
		<h2 id="t-pueblos">Los pueblos</h2>
		<dl class="lore-lista">
			<div><dt>Humanos de Vigilia</dt><dd>Descendientes de quienes reconstruyeron alrededor del último faro. Gente de puerto y de oficio: nadie conoce tan bien la ciudad ni le teme tanto a la niebla.</dd></div>
			<div><dt>Orcos, los Libres de Hondahierro</dt><dd>Fueron mano de obra esclava en la mina de Hondahierro. No son la horda de las Tierras Altas: son mineros que rompieron sus cadenas y bajan a Vigilia buscando trabajo y papeles, mirados todavía con desconfianza por la Guardia.</dd></div>
			<div><dt>Elfos de la Raíz Antigua</dt><dd>De una isla al oeste, guardianes de un pacto que nadie en Vigilia entiende. Cuando se apagaron los ocho faros, la Raíz mandó a sus jóvenes a averiguar por qué el suyo seguía en pie.</dd></div>
			<div><dt>Enanos de las minas altas</dt><dd>Clanes que cerraron sus puertas bajo las montañas la Noche de las Cenizas. Los más jóvenes salen ahora por primera vez en generaciones, a comerciar y a buscar a los suyos que acabaron en las cadenas de Hondahierro.</dd></div>
		</dl>
	</section>

	<section class="lore-parte" aria-labelledby="t-facciones">
		<h2 id="t-facciones">Quién manda y quién conspira</h2>
		<dl class="lore-lista">
			<div><dt>Concejo del Faro</dt><dd>Gobierna Vigilia y administra la luz. Guarda secretos incómodos.</dd></div>
			<div><dt>Guardia de la Brasa</dt><dd>Protege caminos y asentamientos. La capitana Ilse es la referencia de Fuerte Brasa.</dd></div>
			<div><dt>Liga del Puerto</dt><dd>Transporte, contratos de carga y comercio.</dd></div>
			<div><dt>Cartógrafos de la Última Ruta</dt><dd>Buscan caminos, rutas por mar y faros apagados.</dd></div>
			<div><dt>Contrabandistas del Hollín</dt><dd>Compran lo robado y trabajan con la gente de Varg el Tuerto.</dd></div>
			<div><dt>Libres de Hondahierro</dt><dd>Liberados y disidentes de la mina, orcos incluidos.</dd></div>
			<div><dt>Cónclave del Faro Muerto</dt><dd>De ellos se habla poco y en voz baja.</dd></div>
		</dl>
	</section>

	<section class="lore-parte" aria-labelledby="t-mapa">
		<h2 id="t-mapa">Hacia dónde lleva el camino</h2>
		<ol class="ruta-lore">
			<?php foreach ($w['regiones'] as $r): ?>
			<li><span class="cifra tenue"><?= oe(otmmo_rango_nivel($r['nivel'])) ?></span><a href="<?= oe(getLink('wiki/regiones') . '#' . otmmo_slug($r['nombre'])) ?>"><?= oe($r['nombre']) ?></a><span class="tenue"><?= oe($r['ambiente']) ?></span></li>
			<?php endforeach; ?>
		</ol>
		<p class="nota">Las cinco primeras regiones están en la isla; la sexta y la séptima, en islas exteriores; las tres últimas, en la costa del continente. <a href="<?= oe(getLink('atlas')) ?>">Verlas en el atlas</a>.</p>
	</section>
</div>
