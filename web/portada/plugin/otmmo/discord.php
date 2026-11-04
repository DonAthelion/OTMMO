<?php
/**
 * Entrar con Discord (OAuth2, solo «identify»). Rutas /discord/entrar?para=ligar|crear y /discord/vuelta.
 *  - ligar: con la sesión de la web abierta, guarda cuenta ↔ Discord en otmmo_discord_vinculos (la misma tabla que
 *    usan el bot El Faro y server/scripts/discord/discord.lua) y vuelve a Mi cuenta.
 *  - crear: guarda el Discord en la sesión; crear-cuenta.php lo exige y lo liga al crear la cuenta.
 * Aplicación de Discord: la del panel. Variables DISCORD_CLIENT_ID / DISCORD_CLIENT_SECRET (deploy/.env, fuera de git).
 * Redirect a registrar en el portal de Discord: https://valdren-online.com/discord/vuelta
 * Acceso cerrado a testers: server/scripts/acceso.lua.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

$title = 'Discord';
$clienteId = (string)getenv('DISCORD_CLIENT_ID');
$secreto = (string)getenv('DISCORD_CLIENT_SECRET');
$vuelta = BASE_URL . 'discord/vuelta';

$fallo = function (string $donde, string $que): void {
	header('Location: ' . getLink($donde) . '?discord=' . $que);
	exit;
};

if ($clienteId === '' || $secreto === '') {
	error_log('discord: faltan DISCORD_CLIENT_ID / DISCORD_CLIENT_SECRET');
	$fallo('account/manage', 'apagado');
}

// --- Ida: a Discord con un «state» de un solo uso ---------------------------------------------------------------
if (str_ends_with(parse_url($_SERVER['REQUEST_URI'] ?? '', PHP_URL_PATH) ?: '', '/entrar')) {
	$para = ($_GET['para'] ?? '') === 'crear' ? 'crear' : 'ligar';
	if ($para === 'ligar' && !$logged) $fallo('account/manage', 'sesion');
	$estado = bin2hex(random_bytes(16));
	setSession('discord_estado', $estado . '|' . $para . '|' . time());
	header('Location: https://discord.com/oauth2/authorize?' . http_build_query([
		'client_id' => $clienteId, 'redirect_uri' => $vuelta, 'response_type' => 'code', 'scope' => 'identify',
		'state' => $estado, 'prompt' => 'none',
	]));
	exit;
}

// --- Vuelta ------------------------------------------------------------------------------------------------------
[$estado, $para, $cuando] = array_pad(explode('|', (string)getSession('discord_estado')), 3, '');
unsetSession('discord_estado');
$destino = $para === 'crear' ? 'account/create' : 'account/manage';
if ($estado === '' || !hash_equals($estado, (string)($_GET['state'] ?? '')) || time() - (int)$cuando > 600) $fallo($destino, 'caducado');
if (empty($_GET['code'])) $fallo($destino, 'cancelado');

function otmmo_discord_http(string $url, ?array $form = null, ?string $token = null): ?array
{
	$c = curl_init($url);
	curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 10, CURLOPT_USERAGENT => 'ValdrenWeb (valdren-online.com, 1.0)']);
	if ($form !== null) curl_setopt_array($c, [CURLOPT_POST => true, CURLOPT_POSTFIELDS => http_build_query($form)]);
	if ($token !== null) curl_setopt($c, CURLOPT_HTTPHEADER, ['Authorization: Bearer ' . $token]);
	$r = curl_exec($c);
	$codigo = curl_getinfo($c, CURLINFO_HTTP_CODE);
	curl_close($c);
	return $r !== false && $codigo === 200 ? json_decode($r, true) : null;
}

$tok = otmmo_discord_http('https://discord.com/api/oauth2/token', [
	'client_id' => $clienteId, 'client_secret' => $secreto, 'grant_type' => 'authorization_code',
	'code' => (string)$_GET['code'], 'redirect_uri' => $vuelta,
]);
$yo = $tok && !empty($tok['access_token']) ? otmmo_discord_http('https://discord.com/api/users/@me', null, $tok['access_token']) : null;
if (!$yo || empty($yo['id'])) $fallo($destino, 'error');
$discordId = (string)$yo['id'];
$nombre = mb_substr((string)($yo['global_name'] ?? $yo['username'] ?? ''), 0, 64);

$st = $db->prepare('SELECT `account_id` FROM `otmmo_discord_vinculos` WHERE `discord_id` = ?');
$st->execute([$discordId]);
$deOtra = $st->fetchColumn();

if ($para === 'crear') {
	if ($deOtra !== false) $fallo('account/create', 'usado');
	setSession('discord_nuevo', json_encode(['id' => $discordId, 'nombre' => $nombre, 't' => time()]));
	header('Location: ' . getLink('account/create'));
	exit;
}

if (!$logged) $fallo('account/manage', 'sesion');
$cuentaId = (int)$account_logged->getId();
if ($deOtra !== false && (int)$deOtra !== $cuentaId) $fallo('account/manage', 'usado');
$db->prepare('INSERT INTO `otmmo_discord_vinculos` (`account_id`, `discord_id`, `fecha`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `discord_id` = VALUES(`discord_id`), `fecha` = VALUES(`fecha`)')
	->execute([$cuentaId, $discordId, time()]);
setSession('discord_nombre', $nombre);
header('Location: ' . getLink('account/manage') . '?discord=ok');
exit;
