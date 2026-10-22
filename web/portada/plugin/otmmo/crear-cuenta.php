<?php
/**
 * Crear cuenta + primer personaje (ruta account/create). Sustituye al registro de MyAAC: la cuenta y el personaje
 * quedan EXACTAMENTE como los crea server/cuentas/cuentas.py (accounts.name derivado del email, SHA1, clase y ciudad).
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Crear cuenta';
const OTMMO_CUENTAS_POR_HORA = 3; // como CREATE_LIMIT_PER_HOUR de cuentas.py

if ($logged) {
	header('Location: ' . getLink('account/manage'));
	exit;
}

$v = ['email' => '', 'nombre' => '', 'sexo' => '', 'clase' => ''];
$err = [];
if (isRequestMethod('post')) {
	csrfProtect();
	$v['email'] = strtolower(trim((string)($_POST['email'] ?? '')));
	$v['nombre'] = trim((string)($_POST['nombre'] ?? ''));
	$v['sexo'] = (string)($_POST['sexo'] ?? '');
	$v['clase'] = (string)($_POST['clase'] ?? '');
	$pw = (string)($_POST['contrasena'] ?? '');
	$pw2 = (string)($_POST['contrasena2'] ?? '');
	$ip = otmmo_ip_cliente();

	if (otmmo_registros_ip($ip, false) >= OTMMO_CUENTAS_POR_HORA) {
		$err['general'] = 'Demasiadas cuentas creadas desde tu conexión. Intenta más tarde.';
	} else {
		if ($e = otmmo_error_email($v['email'])) $err['email'] = $e;
		if ($faltas = otmmo_faltas_contrasena($pw)) $err['contrasena'] = 'A la contraseña le falta: ' . implode(', ', $faltas) . '.';
		elseif ($pw !== $pw2) $err['contrasena2'] = 'Las contraseñas no coinciden.';
		$err += otmmo_errores_personaje($v['nombre'], $v['sexo'], $v['clase']);
	}

	if (!$err) {
		try {
			$db->beginTransaction();
			$st = $db->prepare('INSERT INTO `accounts` (`name`, `email`, `password`, `type`, `creation`, `created`) VALUES (?, ?, ?, 1, ?, ?)');
			$st->execute([otmmo_nombre_cuenta($v['email']), $v['email'], sha1($pw), time(), time()]);
			$cuentaId = (int)$db->lastInsertId();
			otmmo_insertar_personaje($cuentaId, $v['nombre'], $v['sexo'], $v['clase']);
			$db->commit();
			otmmo_registros_ip($ip, true);
			otmmo_iniciar_sesion($cuentaId, $pw);
			header('Location: ' . getLink('account/manage') . '?creada=1');
			exit;
		} catch (PDOException $ex) {
			$db->rollBack();
			// Carrera: otro registro tomó el email o el nombre entre la validación y el INSERT.
			$err['general'] = $ex->getCode() === '23000'
				? 'Ese email o nombre acaba de ser registrado. Prueba con otro.'
				: 'Error del servidor. Intenta de nuevo.';
			if ($ex->getCode() !== '23000') error_log('crear-cuenta: ' . $ex->getMessage());
		}
	}
}

$campoError = function (string $campo) use ($err): string {
	return isset($err[$campo]) ? '<p class="campo-error" id="error-' . $campo . '">' . oe($err[$campo]) . '</p>' : '';
};
$describe = fn(string $campo, string $ayuda = '') => ' aria-describedby="' . trim($ayuda . (isset($err[$campo]) ? ' error-' . $campo : '')) . '"'
	. (isset($err[$campo]) ? ' aria-invalid="true"' : '');
?>
<div class="formulario-pagina">
	<header class="cab-pagina">
		<h1>Crear cuenta</h1>
		<p class="bajada">Tu cuenta y tu primer personaje. Entras al juego con este email y esta contraseña.</p>
	</header>

	<?php if (isset($err['general'])): ?>
	<p class="aviso aviso-error" role="alert"><?= oe($err['general']) ?></p>
	<?php endif; ?>

	<form method="post" action="<?= oe(getLink('account/create')) ?>" class="formulario" novalidate>
		<?= otmmo_csrf() ?>
		<fieldset>
			<legend>Cuenta</legend>
			<div class="campo">
				<label for="email">Email</label>
				<input id="email" name="email" type="email" autocomplete="email" required maxlength="254" value="<?= oe($v['email']) ?>"<?= $describe('email') ?>>
				<?= $campoError('email') ?>
			</div>
			<div class="campo">
				<label for="contrasena">Contraseña</label>
				<input id="contrasena" name="contrasena" type="password" autocomplete="new-password" required minlength="8" maxlength="64"<?= $describe('contrasena', 'ayuda-contrasena') ?>>
				<p class="ayuda" id="ayuda-contrasena">8 a 64 caracteres, con mayúscula, minúscula y número. Sin espacios ni acentos.</p>
				<?= $campoError('contrasena') ?>
			</div>
			<div class="campo">
				<label for="contrasena2">Repite la contraseña</label>
				<input id="contrasena2" name="contrasena2" type="password" autocomplete="new-password" required maxlength="64"<?= $describe('contrasena2') ?>>
				<?= $campoError('contrasena2') ?>
			</div>
		</fieldset>

		<?php require __DIR__ . '/campos-personaje.php'; ?>

		<div class="acciones">
			<button type="submit" class="boton boton-pri">Crear cuenta y personaje</button>
		</div>
		<p class="nota">¿Ya tienes cuenta? <a href="<?= oe(getLink('account/manage')) ?>">Inicia sesión</a>.</p>
	</form>
</div>
