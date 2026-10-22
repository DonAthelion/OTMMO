<?php
/** Campos del personaje (nombre, sexo, clase), compartidos por crear-cuenta.php y crear-personaje.php. */
defined('MYAAC') or die('Direct access not allowed!');
?>
<fieldset>
	<legend>Personaje</legend>
	<div class="campo">
		<label for="nombre">Nombre</label>
		<input id="nombre" name="nombre" type="text" autocomplete="off" autocapitalize="words" spellcheck="false" required minlength="3" maxlength="25" value="<?= oe($v['nombre']) ?>"<?= $describe('nombre', 'ayuda-nombre') ?>>
		<p class="ayuda" id="ayuda-nombre">Hasta 3 palabras con mayúscula inicial, solo letras sin acentos. Por ejemplo «Seren Ceniza».</p>
		<?= $campoError('nombre') ?>
	</div>
	<div class="campo" role="radiogroup" aria-labelledby="t-sexo">
		<span class="etiqueta" id="t-sexo">Sexo</span>
		<div class="segmentos">
			<?php foreach (['mujer' => 'Mujer', 'hombre' => 'Hombre'] as $valor => $texto): ?>
			<label class="segmento"><input type="radio" name="sexo" value="<?= $valor ?>" required<?= $v['sexo'] === $valor ? ' checked' : '' ?>><span><?= $texto ?></span></label>
			<?php endforeach; ?>
		</div>
		<?= $campoError('sexo') ?>
	</div>
	<div class="campo" role="radiogroup" aria-labelledby="t-clase">
		<span class="etiqueta" id="t-clase">Clase</span>
		<div class="lista-clases">
			<?php foreach (otmmo_clases() as $valor => $c): ?>
			<label class="opcion-clase">
				<input type="radio" name="clase" value="<?= $valor ?>" required<?= $v['clase'] === $valor ? ' checked' : '' ?>>
				<span class="opcion-clase-nombre"><?= oe($c['nombre']) ?><span class="sub"><?= oe($c['rol']) ?></span></span>
				<span class="opcion-clase-texto"><?= oe($c['texto']) ?></span>
				<span class="opcion-clase-cifras cifra"><span class="vida"><?= $c['vida'] ?></span> <span class="mana"><?= $c['mana'] ?></span></span>
			</label>
			<?php endforeach; ?>
		</div>
		<p class="ayuda">Las cifras son vida y maná a nivel 1. Todos empiezan en Vigilia.</p>
		<?= $campoError('clase') ?>
	</div>
</fieldset>
