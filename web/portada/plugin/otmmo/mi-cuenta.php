<?php
/** Mi cuenta (rutas account/manage, account y account/login): inicio de sesión con email y resumen de la cuenta. */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Mi cuenta';
// Inicio de sesión: si la contraseña es correcta (argon2id o SHA1 vieja, que se migra aquí) se abre la sesión y se
// recarga. Si no, sigue MyAAC (CSRF, límite de intentos y su mensaje de error, que aquí se traduce).
if (!$logged && isRequestMethod('post') && isset($_POST['account_login'], $_POST['password_login'])) {
	csrfProtect();
	$st = $db->prepare('SELECT `id`, `password` FROM `accounts` WHERE `email` = ? LIMIT 1');
	$st->execute([trim((string)$_POST['account_login'])]);
	$f = $st->fetch(PDO::FETCH_ASSOC);
	$clave = (string)$_POST['password_login'];
	if ($f && $clave !== '' && otmmo_clave_correcta($clave, (string)$f['password'])) {
		$hash = (string)$f['password'];
		if (!str_starts_with($hash, '$argon2') || password_needs_rehash($hash, PASSWORD_ARGON2ID)) {
			$hash = otmmo_hash_clave($clave);
			$db->prepare('UPDATE `accounts` SET `password` = ? WHERE `id` = ?')->execute([$hash, (int)$f['id']]);
		}
		otmmo_iniciar_sesion((int)$f['id'], $hash);
		if (!empty($_POST['remember_me'])) setSession('remember_me', true);
		setSession('last_visit', time());
		header('Location: ' . getLink('account/manage'));
		exit;
	}
}
require PAGES . 'account/login.php';

if (!$logged) {
	$mensajes = [];
	foreach ($errors as $e) {
		$e = strip_tags((string)$e);
		if (str_contains($e, 'times in a row')) $mensajes[] = 'Demasiados intentos fallidos. Espera unos minutos y vuelve a intentarlo.';
		elseif (str_contains($e, 'not correct')) $mensajes[] = 'El email o la contraseña no son correctos.';
		elseif (str_contains($e, 'Please enter')) $mensajes[] = 'Escribe tu email y tu contraseña.';
		else $mensajes[] = 'No se pudo iniciar sesión. Intenta de nuevo.';
	}
	?>
<div class="formulario-pagina formulario-angosto">
	<header class="cab-pagina">
		<h1>Iniciar sesión</h1>
		<p class="bajada">Con el email y la contraseña que usas en el juego.</p>
	</header>
	<?php foreach ($mensajes as $m): ?>
	<p class="aviso aviso-error" role="alert"><?= oe($m) ?></p>
	<?php endforeach; ?>
	<form method="post" action="<?= oe(getLink('account/manage')) ?>" class="formulario">
		<?= otmmo_csrf() ?>
		<div class="campo">
			<label for="account_login">Email</label>
			<input id="account_login" name="account_login" type="email" autocomplete="email" required value="<?= oe($_POST['account_login'] ?? '') ?>">
		</div>
		<div class="campo">
			<label for="password_login">Contraseña</label>
			<input id="password_login" name="password_login" type="password" autocomplete="current-password" required>
		</div>
		<label class="casilla"><input type="checkbox" name="remember_me" value="1"> Mantener la sesión iniciada</label>
		<div class="acciones">
			<button type="submit" class="boton boton-pri">Entrar</button>
		</div>
		<p class="nota">¿No tienes cuenta? <a href="<?= oe(getLink('account/create')) ?>">Crea una</a>.</p>
	</form>
</div>
	<?php
	return;
}

$cuentaId = (int)$account_logged->getId();
// --- Portador de Luz: canje de códigos (bloque propio, 31-oct; funciones otmmo_portador_* al final de lib.php) ---
$portadorAviso = null;
if (isRequestMethod('post') && isset($_POST['portador_codigo'])) {
	csrfProtect();
	[$portadorOk, $portadorR] = otmmo_portador_canjear($cuentaId, (string)$_POST['portador_codigo'], otmmo_ip_cliente());
	if ($portadorOk) {
		header('Location: ' . getLink('account/manage') . '?portador=' . (int)$portadorR);
		exit;
	}
	$portadorAviso = $portadorR;
}
$portadorHasta = otmmo_portador_hasta($cuentaId);
// --- fin del bloque Portador de Luz ---
$st = $db->prepare('SELECT `p`.`name`, `p`.`level`, `p`.`vocation`, (`o`.`player_id` IS NOT NULL) AS `en_linea` FROM `players` `p`'
	. ' LEFT JOIN `players_online` `o` ON `o`.`player_id` = `p`.`id` WHERE `p`.`account_id` = ? AND `p`.`deletion` = 0 ORDER BY `p`.`id`');
$st->execute([$cuentaId]);
$personajes = $st->fetchAll(PDO::FETCH_ASSOC);
$limite = otmmo_limite_personajes($cuentaId);
$premiumHasta = (int)$db->query('SELECT `lastday` FROM `accounts` WHERE `id` = ' . $cuentaId)->fetchColumn();
$esPremium = otmmo_es_premium($cuentaId);
?>
<div class="formulario-pagina">
	<header class="cab-pagina">
		<h1>Mi cuenta</h1>
		<p class="bajada"><?= oe($account_logged->getEMail()) ?></p>
	</header>

	<?php if (isset($_GET['creada'])): ?>
	<p class="aviso aviso-exito" role="status">Cuenta creada. Ya puedes entrar al juego con tu email y tu contraseña.</p>
	<?php elseif (isset($_GET['personaje'])): ?>
	<p class="aviso aviso-exito" role="status">Personaje creado. Lo verás en la lista al entrar al juego.</p>
	<?php elseif (isset($_GET['contrasena'])): ?>
	<p class="aviso aviso-exito" role="status">Contraseña cambiada. Úsala la próxima vez que entres al juego.</p>
	<?php elseif (isset($_GET['portador'])): ?>
	<p class="aviso aviso-exito" role="status">Código canjeado: <?= (int)$_GET['portador'] ?> días más de Portador de Luz. Si estás en el juego, vuelve a entrar para verlo todo.</p>
	<?php endif; ?>

	<dl class="datos">
		<div><dt>Tipo de cuenta</dt><dd><?php if ($esPremium): ?><?= oe(config('otmmo_premium_nombre')) ?><?php if ($premiumHasta > time()): ?> hasta el <?= otmmo_fecha($premiumHasta) ?><?php endif; ?><?php else: ?>Normal<?php endif; ?></dd></div>
		<div><dt>Personajes</dt><dd><span class="cifra"><?= count($personajes) ?></span> de <span class="cifra"><?= $limite ?></span></dd></div>
	</dl>

	<?php [$discordId, $esTester] = otmmo_discord_estado($cuentaId); $discordAviso = otmmo_discord_aviso($_GET['discord'] ?? null); ?>
	<section class="bloque" aria-labelledby="t-discord">
		<header class="bloque-cab">
			<h2 id="t-discord">Discord</h2>
		</header>
		<?php if ($discordAviso): ?>
		<p class="aviso <?= ($_GET['discord'] ?? '') === 'ok' ? 'aviso-exito' : 'aviso-error' ?>" role="status"><?= oe($discordAviso) ?></p>
		<?php endif; ?>
		<?php if ($discordId): ?>
		<p>Tu cuenta está ligada<?= getSession('discord_nombre') ? ' a <strong>' . oe(getSession('discord_nombre')) . '</strong>' : '' ?>.
			<?= $esTester ? 'Tienes acceso de tester.' : 'Todavía no tienes acceso de tester: pídelo en nuestro Discord.' ?></p>
		<?php else: ?>
		<p class="tenue">Valdren está en pruebas cerradas: para entrar al juego, liga tu cuenta con Discord y pide acceso de tester.</p>
		<div class="acciones">
			<a class="boton boton-pri" href="<?= oe(getLink('discord/entrar') . '?para=ligar') ?>">Ligar con Discord</a>
		</div>
		<?php endif; ?>
	</section>

	<?php /* --- Portador de Luz (bloque propio, 31-oct) --- */ ?>
	<section class="bloque" aria-labelledby="t-portador">
		<header class="bloque-cab">
			<h2 id="t-portador">Portador de Luz</h2>
		</header>
		<?php if ($portadorHasta): ?>
		<p>Eres Portador de Luz hasta el <strong><?= otmmo_fecha($portadorHasta) ?></strong>.</p>
		<?php else: ?>
		<p class="tenue">Con Portador de Luz tu cuenta tiene hasta <?= (int)config('otmmo_limite_personajes_premium') ?> personajes y +10 % de experiencia las 2 primeras horas de juego de cada día, para ti y tu grupo.</p>
		<?php endif; ?>
		<?php if ($portadorAviso): ?>
		<p class="aviso aviso-error" role="alert"><?= oe($portadorAviso) ?></p>
		<?php endif; ?>
		<form method="post" action="<?= oe(getLink('account/manage')) ?>" class="formulario">
			<?= otmmo_csrf() ?>
			<div class="campo">
				<label for="portador_codigo">Canjear un código</label>
				<input id="portador_codigo" name="portador_codigo" type="text" required maxlength="20" autocomplete="off" spellcheck="false" placeholder="LUZ-XXXX-XXXX" aria-describedby="ayuda-portador">
				<p class="ayuda" id="ayuda-portador">Lo recibes al pagar en Ko-fi con un email que no es el de tu cuenta, o del Equipo de Valdren. Suma los días a lo que ya tengas.</p>
			</div>
			<div class="acciones">
				<button type="submit" class="boton boton-sec">Canjear</button>
			</div>
		</form>
	</section>
	<?php /* --- fin Portador de Luz --- */ ?>

	<section class="bloque" aria-labelledby="t-personajes">
		<header class="bloque-cab">
			<h2 id="t-personajes">Personajes</h2>
			<?php if (count($personajes) < $limite): ?>
			<a class="bloque-mas" href="<?= oe(getLink('account/character/create')) ?>">Crear personaje</a>
			<?php endif; ?>
		</header>
		<?php if (!$personajes): ?>
		<p class="vacio">Esta cuenta aún no tiene personajes. <a href="<?= oe(getLink('account/character/create')) ?>">Crea el primero</a>.</p>
		<?php else: ?>
		<table class="tabla">
			<thead><tr><th scope="col">Personaje</th><th scope="col">Clase</th><th scope="col" class="num">Nivel</th></tr></thead>
			<tbody>
			<?php foreach ($personajes as $p): ?>
				<tr>
					<td><?= otmmo_enlace_personaje($p['name']) ?><?php if ($p['en_linea']): ?> <span class="marca-linea">en línea</span><?php endif; ?></td>
					<td class="tenue"><?= oe(otmmo_nombre_vocacion((int)$p['vocation'])) ?></td>
					<td class="num cifra fuerte"><?= (int)$p['level'] ?></td>
				</tr>
			<?php endforeach; ?>
			</tbody>
		</table>
		<?php endif; ?>
		<?php if (count($personajes) >= $limite && !$esPremium): ?>
		<p class="nota">Tienes el máximo de una cuenta normal. Las cuentas <?= oe(config('otmmo_premium_nombre')) ?> pueden tener hasta <?= (int)config('otmmo_limite_personajes_premium') ?>.</p>
		<?php endif; ?>
	</section>

	<?php // Armería pública por personaje (bloque propio: armeria-lib.php)
	require_once __DIR__ . '/armeria-lib.php';
	otmmo_ar_bloque_cuenta($cuentaId); ?>

	<div class="acciones">
		<a class="boton boton-pri" href="<?= oe(config('otmmo_url_cliente')) ?>">Jugar ahora</a>
		<a class="boton boton-sec" href="<?= oe(getLink('account/password')) ?>">Cambiar contraseña</a>
		<a class="boton boton-texto" href="<?= oe(getLink('account/logout')) ?>">Cerrar sesión</a>
	</div>
</div>
