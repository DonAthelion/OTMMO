<?php
/**
 * Crear otro personaje en la cuenta (rutas account/character/create y account/characters/create). Límite: 2 por cuenta,
 * 5 si la cuenta es «Premium» (config.portada.php). El límite se vuelve a contar DENTRO de la transacción, con la fila de
 * la cuenta bloqueada, para que dos envíos simultáneos no lo salten.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Crear personaje';
if (!$logged) {
	header('Location: ' . getLink('account/manage'));
	exit;
}

$cuentaId = (int)$account_logged->getId();
$limite = otmmo_limite_personajes($cuentaId);
$v = ['nombre' => '', 'sexo' => '', 'clase' => ''];
$err = [];

if (isRequestMethod('post')) {
	csrfProtect();
	$v['nombre'] = trim((string)($_POST['nombre'] ?? ''));
	$v['sexo'] = (string)($_POST['sexo'] ?? '');
	$v['clase'] = (string)($_POST['clase'] ?? '');
	$err = otmmo_errores_personaje($v['nombre'], $v['sexo'], $v['clase']);
	if (!$err) {
		try {
			$db->beginTransaction();
			$db->prepare('SELECT `id` FROM `accounts` WHERE `id` = ? FOR UPDATE')->execute([$cuentaId]);
			$st = $db->prepare('SELECT COUNT(*) FROM `players` WHERE `account_id` = ? AND `deletion` = 0');
			$st->execute([$cuentaId]);
			if ((int)$st->fetchColumn() >= $limite) {
				$db->rollBack();
				$err['general'] = "Ya tienes $limite personajes, el máximo de tu cuenta.";
			} else {
				otmmo_insertar_personaje($cuentaId, $v['nombre'], $v['sexo'], $v['clase']);
				$db->commit();
				header('Location: ' . getLink('account/manage') . '?personaje=1');
				exit;
			}
		} catch (PDOException $ex) {
			if ($db->inTransaction()) $db->rollBack();
			$err['general'] = $ex->getCode() === '23000' ? 'Ese nombre acaba de ser registrado. Prueba con otro.' : 'Error del servidor. Intenta de nuevo.';
			if ($ex->getCode() !== '23000') error_log('crear-personaje: ' . $ex->getMessage());
		}
	}
}

$tiene = count(otmmo_personajes($cuentaId));
$campoError = function (string $campo) use ($err): string {
	return isset($err[$campo]) ? '<p class="campo-error" id="error-' . $campo . '">' . oe($err[$campo]) . '</p>' : '';
};
$describe = fn(string $campo, string $ayuda = '') => ' aria-describedby="' . trim($ayuda . (isset($err[$campo]) ? ' error-' . $campo : '')) . '"'
	. (isset($err[$campo]) ? ' aria-invalid="true"' : '');
?>
<div class="formulario-pagina">
	<header class="cab-pagina">
		<p class="miga"><a href="<?= oe(getLink('account/manage')) ?>">Mi cuenta</a></p>
		<h1>Crear personaje</h1>
		<p class="bajada">Tienes <span class="cifra"><?= $tiene ?></span> de <span class="cifra"><?= $limite ?></span> personajes.</p>
	</header>

	<?php if (isset($err['general'])): ?>
	<p class="aviso aviso-error" role="alert"><?= oe($err['general']) ?></p>
	<?php endif; ?>

	<?php if ($tiene >= $limite): ?>
	<p class="aviso">Tu cuenta ya tiene el máximo de personajes (<?= $limite ?>).<?php if (!otmmo_es_premium($cuentaId)): ?> Las cuentas <?= oe(config('otmmo_premium_nombre')) ?> pueden tener hasta <?= (int)config('otmmo_limite_personajes_premium') ?>.<?php endif; ?></p>
	<p><a class="boton boton-sec" href="<?= oe(getLink('account/manage')) ?>">Volver a mi cuenta</a></p>
	<?php else: ?>
	<form method="post" action="<?= oe(getLink('account/character/create')) ?>" class="formulario" novalidate>
		<?= otmmo_csrf() ?>
		<?php require __DIR__ . '/campos-personaje.php'; ?>
		<div class="acciones">
			<button type="submit" class="boton boton-pri">Crear personaje</button>
			<a class="boton boton-sec" href="<?= oe(getLink('account/manage')) ?>">Cancelar</a>
		</div>
	</form>
	<?php endif; ?>
</div>
