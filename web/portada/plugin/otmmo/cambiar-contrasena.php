<?php
/**
 * Cambiar contraseña (rutas account/password y account/change-password). Mismos requisitos que la creación de cuenta
 * (otmmo_faltas_contrasena = checkpassword de cuentas.py) y el mismo hash (SHA1 sin sal de Canary, deuda D-SEC-1).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Cambiar contraseña';
if (!$logged) {
	header('Location: ' . getLink('account/manage'));
	exit;
}
$cuentaId = (int)$account_logged->getId();
$err = [];
if (isRequestMethod('post')) {
	csrfProtect();
	$actual = (string)($_POST['actual'] ?? '');
	$nueva = (string)($_POST['nueva'] ?? '');
	$nueva2 = (string)($_POST['nueva2'] ?? '');
	$st = $db->prepare('SELECT `password` FROM `accounts` WHERE `id` = ?');
	$st->execute([$cuentaId]);
	if (!otmmo_clave_correcta($actual, (string)$st->fetchColumn())) {
		$err['actual'] = 'La contraseña actual no es correcta.';
	}
	if ($faltas = otmmo_faltas_contrasena($nueva)) $err['nueva'] = 'A la contraseña le falta: ' . implode(', ', $faltas) . '.';
	elseif ($nueva !== $nueva2) $err['nueva2'] = 'Las contraseñas no coinciden.';
	elseif ($nueva === $actual) $err['nueva'] = 'La nueva contraseña es igual a la actual.';
	if (!$err) {
		$hash = otmmo_hash_clave($nueva);
		$db->prepare('UPDATE `accounts` SET `password` = ? WHERE `id` = ?')->execute([$hash, $cuentaId]);
		otmmo_iniciar_sesion($cuentaId, $hash); // la sesión de MyAAC guarda el hash: sin esto, cerraría la sesión
		header('Location: ' . getLink('account/manage') . '?contrasena=1');
		exit;
	}
}
$campoError = function (string $campo) use ($err): string {
	return isset($err[$campo]) ? '<p class="campo-error" id="error-' . $campo . '">' . oe($err[$campo]) . '</p>' : '';
};
$describe = fn(string $campo, string $ayuda = '') => ' aria-describedby="' . trim($ayuda . (isset($err[$campo]) ? ' error-' . $campo : '')) . '"'
	. (isset($err[$campo]) ? ' aria-invalid="true"' : '');
?>
<div class="formulario-pagina formulario-angosto">
	<header class="cab-pagina">
		<p class="miga"><a href="<?= oe(getLink('account/manage')) ?>">Mi cuenta</a></p>
		<h1>Cambiar contraseña</h1>
		<p class="bajada">Vale también para entrar al juego.</p>
	</header>
	<form method="post" action="<?= oe(getLink('account/password')) ?>" class="formulario" novalidate>
		<?= otmmo_csrf() ?>
		<div class="campo">
			<label for="actual">Contraseña actual</label>
			<input id="actual" name="actual" type="password" autocomplete="current-password" required<?= $describe('actual') ?>>
			<?= $campoError('actual') ?>
		</div>
		<div class="campo">
			<label for="nueva">Contraseña nueva</label>
			<input id="nueva" name="nueva" type="password" autocomplete="new-password" required minlength="8" maxlength="64"<?= $describe('nueva', 'ayuda-nueva') ?>>
			<p class="ayuda" id="ayuda-nueva">8 a 64 caracteres, con mayúscula, minúscula y número. Sin espacios ni acentos.</p>
			<?= $campoError('nueva') ?>
		</div>
		<div class="campo">
			<label for="nueva2">Repite la contraseña nueva</label>
			<input id="nueva2" name="nueva2" type="password" autocomplete="new-password" required maxlength="64"<?= $describe('nueva2') ?>>
			<?= $campoError('nueva2') ?>
		</div>
		<div class="acciones">
			<button type="submit" class="boton boton-pri">Cambiar contraseña</button>
			<a class="boton boton-sec" href="<?= oe(getLink('account/manage')) ?>">Cancelar</a>
		</div>
	</form>
</div>
