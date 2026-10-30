<?php
/**
 * Arnés de pruebas de la web de gremios (web/portada/plugin/otmmo/gremios.php y la ficha de personaje) sin MyAAC:
 * ejecuta las páginas reales contra MariaDB con el esquema de Canary y simula de MyAAC solo lo que usan (getLink,
 * CSRF, sesión). Cada petición va en un proceso aparte, porque las páginas terminan con exit tras redirigir.
 *
 *     php scripts/probar-gremios-web.php --esquema server/canary/schema.sql [--usuario root --clave ...]
 *
 * Necesita permiso para crear y borrar la base de datos de pruebas `otmmo_pruebas_web`.
 */

const BASE_PRUEBAS = 'otmmo_pruebas_web';
$PLUGIN = dirname(__DIR__) . '/web/portada/plugin/otmmo/';

/** El $db de MyAAC es un PDO con hasTable y hasColumn. */
class BaseMyaac extends PDO
{
	public function hasTable(string $t): bool { return (bool)$this->query('SHOW TABLES LIKE ' . $this->quote($t))->fetch(); }
	public function hasColumn(string $t, string $c): bool { return (bool)$this->query("SHOW COLUMNS FROM `$t` LIKE " . $this->quote($c))->fetch(); }
}

function conectar(array $o, ?string $base = BASE_PRUEBAS): PDO
{
	$dsn = 'mysql:host=' . $o['host'] . ';charset=utf8mb4' . ($base ? ';dbname=' . $base : '');
	return new BaseMyaac($dsn, $o['usuario'], $o['clave'], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
}

// --- Una petición (proceso hijo) ------------------------------------------------------------------------------------
if (($argv[1] ?? '') === 'peticion') {
	$p = json_decode(stream_get_contents(STDIN), true);
	define('MYAAC', true);
	define('TEMPLATES', '/no-existe/');
	define('BASE_URL', '/');
	define('CACHE', sys_get_temp_dir() . '/');
	function getLink(string $r): string { return '/' . $r; }
	function isRequestMethod(string $m): bool { return strtoupper($m) === $_SERVER['REQUEST_METHOD']; }
	function csrfToken(): string { return 'token'; }
	function csrfProtect(): void { if (($_POST['csrf_token'] ?? '') !== 'token') { echo 'CSRF-RECHAZADO'; exit; } }
	function config(string $k) { return ['otmmo_zona_reinicio' => 'America/Mexico_City'][$k] ?? null; }
	$_SERVER['REQUEST_METHOD'] = $p['post'] === null ? 'GET' : 'POST';
	$_POST = $p['post'] ?? [];
	$_GET = $p['get'] ?? [];
	$db = conectar($p['conexion']);
	$logged = $p['cuenta'] !== null;
	$account_logged = $logged ? new class($p['cuenta']) { function __construct(public int $id) {} function getId(): int { return $this->id; } } : null;
	if (isset($p['guild'])) $guild = $p['guild'];
	if (isset($p['name'])) $name = $p['name'];
	register_shutdown_function(function () { echo "\n<<FIN>>"; });
	include $PLUGIN . $p['pagina'];
	exit;
}

// --- Preparación y casos --------------------------------------------------------------------------------------------
$o = ['host' => 'localhost', 'usuario' => 'root', 'clave' => '', 'esquema' => dirname(__DIR__) . '/server/canary/schema.sql'];
for ($i = 1; $i < count($argv) - 1; $i++) {
	if (str_starts_with($argv[$i], '--')) $o[substr($argv[$i], 2)] = $argv[++$i];
}

$raiz = conectar($o, null);
$raiz->exec('DROP DATABASE IF EXISTS `' . BASE_PRUEBAS . '`');
$raiz->exec('CREATE DATABASE `' . BASE_PRUEBAS . '` CHARACTER SET utf8mb4');
$db = conectar($o);
$delim = ';';
$actual = '';
foreach (explode("\n", file_get_contents($o['esquema'])) as $linea) {
	if (str_starts_with(trim($linea), 'DELIMITER')) { $delim = trim(substr(trim($linea), 9)); continue; }
	$actual .= $linea . "\n";
	if (str_ends_with(rtrim($linea), $delim)) {
		$sql = substr(rtrim($actual), 0, -strlen($delim));
		if (trim($sql) !== '') $db->exec($sql);
		$actual = '';
	}
}
// columnas que añade web/portada/instalar.php
$db->exec("ALTER TABLE `players` ADD `created` INT(11) NOT NULL DEFAULT 0, ADD `hide` TINYINT(1) NOT NULL DEFAULT 0");

// Un gremio como lo deja server/scripts/gremios/gremios.lua al fundar (con un rango renombrado a «Capitán»).
foreach ([11, 12, 13, 14] as $c) $db->exec("INSERT INTO accounts (id, name, password, email) VALUES ($c, 'c$c', '', 'c$c@x')");
$pj = [];
foreach ([['Ana', 11, 25], ['Bruno', 12, 30], ['Carla', 13, 22], ['Dario', 14, 10]] as [$n, $c, $l]) {
	$db->exec("INSERT INTO players (name, account_id, level, vocation, conditions) VALUES ('$n', $c, $l, 4, '')");
	$pj[$n] = (int)$db->lastInsertId();
}
$db->exec("INSERT INTO guilds (name, ownerid, creationdata) VALUES ('Los Faroleros', {$pj['Ana']}, " . time() . ')');
$gid = (int)$db->lastInsertId();
$rangos = [3 => ['Lider', 'Líder', 15], 2 => ['Capitan', 'Capitán', 11], 1 => ['Miembro', 'Miembro', 0]];
$db->exec("INSERT INTO guild_ranks (guild_id, name, level) VALUES ($gid, 'Recluta', 0)");
$rangos[0] = ['Recluta', 'Recluta', 0];
$db->exec("CREATE TABLE otmmo_gremio_rangos (rank_id INT NOT NULL PRIMARY KEY, permisos INT NOT NULL DEFAULT 0)"); // como antes del 28-oct
$id = [];
foreach ($rangos as $nivel => [$motor, $bonito, $per]) {
	$id[$nivel] = (int)$db->query("SELECT id FROM guild_ranks WHERE guild_id = $gid AND level = $nivel")->fetchColumn();
	$db->exec("UPDATE guild_ranks SET name = " . $db->quote($motor) . " WHERE id = {$id[$nivel]}");
}
foreach ([['Ana', 3], ['Bruno', 2], ['Carla', 0]] as [$n, $nivel]) {
	$db->exec("INSERT INTO guild_membership (player_id, guild_id, rank_id) VALUES ({$pj[$n]}, $gid, {$id[$nivel]})");
}

$fallos = 0;
function comprobar(string $nombre, bool $ok, string $extra = ''): void
{
	global $fallos;
	echo ($ok ? '  ok   ' : '  MAL  ') . $nombre . (!$ok && $extra !== '' ? "  ($extra)" : '') . "\n";
	if (!$ok) $fallos++;
}

function pedir(string $pagina, array $extra = []): string
{
	global $o;
	$p = $extra + ['pagina' => $pagina, 'post' => null, 'get' => [], 'cuenta' => null, 'conexion' => $o];
	$proc = proc_open([PHP_BINARY, __FILE__, 'peticion'], [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $tubos);
	fwrite($tubos[0], json_encode($p));
	fclose($tubos[0]);
	$salida = stream_get_contents($tubos[1]);
	$err = stream_get_contents($tubos[2]);
	proc_close($proc);
	if (trim($err) !== '' || str_contains($salida, 'Fatal error') || str_contains($salida, 'Warning:')) {
		echo "  !! PHP: " . trim($err . ' ' . substr($salida, 0, 600)) . "\n";
		$GLOBALS['fallos']++;
	}
	return $salida;
}

echo "1. La tabla de rangos de antes se amplía sola y los nombres con tildes se ven\n";
$s = pedir('gremios.php', ['guild' => 'Los Faroleros']);
$cols = $db->query("SHOW COLUMNS FROM otmmo_gremio_rangos LIKE 'nombre'")->fetch();
comprobar('otmmo_gremio_rangos gana la columna nombre', (bool)$cols);
comprobar('sin nombre propio se ve el de Canary («Lider»)', str_contains($s, '>Lider<'), substr($s, 0, 200));
foreach ($rangos as $nivel => [$motor, $bonito, $per]) {
	$db->exec("REPLACE INTO otmmo_gremio_rangos (rank_id, permisos, nombre) VALUES ({$id[$nivel]}, $per, " . $db->quote($bonito) . ')');
}
$s = pedir('gremios.php', ['guild' => 'Los Faroleros']);
comprobar('la ficha muestra «Líder» y «Capitán»', str_contains($s, '>Líder<') && str_contains($s, '>Capitán<'));
comprobar('sin sesión no hay gestión', !str_contains($s, 'Gestionar el gremio'));
$s = pedir('personaje.php', ['name' => 'Ana']);
comprobar('la ficha de Ana dice «Líder de Los Faroleros»', (bool)preg_match('/Líder<\/?\w*>? de <a [^>]*>Los Faroleros/u', $s) || str_contains($s, 'Líder de <a'), substr(strstr($s, 'Gremio') ?: $s, 0, 200));

echo "2. Gestión: permisos por rango\n";
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 11]);
comprobar('la líder ve la gestión', str_contains($s, 'Gestionar el gremio') && str_contains($s, 'como Ana'));
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 13]);
comprobar('una Recluta no ve la gestión', !str_contains($s, 'Gestionar el gremio'));
pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 13, 'post' => ['csrf_token' => 'token', 'accion' => 'invitar', 'nombre' => 'Dario']]);
comprobar('y si manda el formulario a mano, no invita', !$db->query("SELECT 1 FROM guild_invites")->fetch());
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 11, 'post' => ['accion' => 'invitar', 'nombre' => 'Dario']]);
comprobar('sin token CSRF se rechaza', str_contains($s, 'CSRF-RECHAZADO') && !$db->query("SELECT 1 FROM guild_invites")->fetch());

echo "3. Invitar y retirar\n";
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'invitar', 'nombre' => 'dario']]);
$inv = $db->query("SELECT player_id FROM guild_invites WHERE guild_id = $gid")->fetchColumn();
comprobar('el Capitán invita a Dario (sin importar mayúsculas)', (int)$inv === $pj['Dario'], $s);
comprobar('y redirige (no pinta la página)', trim(str_replace('<<FIN>>', '', $s)) === '');
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'invitar', 'nombre' => 'Carla']]);
comprobar('no se invita a quien ya tiene gremio', str_contains($s, 'Carla ya pertenece a un gremio.'));
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'invitar', 'nombre' => 'Nadie']]);
comprobar('ni a un nombre que no existe', str_contains($s, 'No hay ningún personaje llamado «Nadie».'));
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'get' => ['invitado' => 'Dario']]);
comprobar('la lista de invitados sale en la gestión', str_contains($s, 'Retirar') && str_contains($s, '>Dario<'));
pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'retirar', 'nombre' => 'Dario']]);
comprobar('retirar la invitación', !$db->query("SELECT 1 FROM guild_invites")->fetch());

echo "4. Carta y reclutamiento\n";
pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'carta', 'carta' => "Reunión el sábado\n en la ^Ciudad Alta"]]);
$motd = $db->query("SELECT motd FROM guilds WHERE id = $gid")->fetchColumn();
comprobar('carta en una línea, sin ^ y con tildes', $motd === 'Reunión el sábado en la Ciudad Alta', $motd);
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'carta', 'carta' => str_repeat('á', 200)]]);
comprobar('carta demasiado larga (las tildes cuentan doble)', str_contains($s, 'como máximo'));
pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 12, 'post' => ['csrf_token' => 'token', 'accion' => 'reclutamiento', 'reclutamiento' => "Buscamos sanadores.\r\nJugamos de noche.", 'reclutando' => '1']]);
$r = $db->query("SELECT reclutamiento, reclutando FROM otmmo_gremios WHERE guild_id = $gid")->fetch(PDO::FETCH_ASSOC);
comprobar('reclutamiento guardado', $r && $r['reclutando'] == 1 && $r['reclutamiento'] === "Buscamos sanadores.\nJugamos de noche.", json_encode($r));
$s = pedir('gremios.php');
comprobar('la lista marca «recluta»', str_contains($s, 'Los Faroleros</a><span class="gr-recluta">recluta</span>'));
$s = pedir('gremios.php', ['guild' => 'Los Faroleros']);
comprobar('la ficha pública muestra el reclutamiento y no la carta', str_contains($s, 'Buscamos sanadores.') && !str_contains($s, 'Reunión el sábado'));
$s = pedir('gremios.php', ['guild' => 'Los Faroleros', 'cuenta' => 13]);
comprobar('un miembro ve la carta', str_contains($s, 'Reunión el sábado'));

echo "\n";
$raiz->exec('DROP DATABASE `' . BASE_PRUEBAS . '`');
echo $fallos ? "$fallos comprobaciones fallan\n" : "Todo bien.\n";
exit($fallos ? 1 : 0);
