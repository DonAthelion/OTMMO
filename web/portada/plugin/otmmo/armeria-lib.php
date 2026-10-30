<?php
/**
 * Armería (31-oct-2026): lo que lleva puesto cada personaje, con las MISMAS cuentas que el juego.
 * - Calidad: atributo propio «calidad» de la pieza (Equipo.marcarCalidad), leído del blob de player_items.attributes
 *   (serialización de Canary: Item::serializeAttr). 1 poco común, 2 rara, 3 épica; sin calidad, común.
 * - Bonus: bonusDe de server/scripts/equipo/equipo.lua (multiplicador de la calidad en %, redondeo al más cercano, la
 *   calidad no agranda un castigo). Solo cuentan las piezas que puede usar (Equipo.permite: clase y nivel) y en su ranura.
 * - Puntuación de equipo: Equipo.puntuacion (media de índice × calidad; índice = EquipoIndice de semilla.lua, heroicas
 *   110 y raid 120, o el nivel de la pieza).
 * - Datos de la tabla de equipo y de las calidades: otmmo_equipo / otmmo_calidades (las edita el panel). Nombres en
 *   español, índices y talentos: armeria.json (scripts/generar-armeria.py). Iconos: tema/otmmo/objetos/<id>.png.
 * - Privacidad: tabla propia otmmo_armeria_privacidad (por personaje; sin fila = visible). Staff, ocultos y personajes de
 *   prueba no tienen armería pública (otmmo_filtro_clasificacion).
 * Solo lectura sobre las tablas del juego; lo único que escribe es la preferencia de privacidad.
 */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/lib.php';

// Ranuras de Canary (CONST_SLOT_*) = player_items.pid de lo que lleva puesto.
const OTMMO_AR_RANURAS = [
	1 => ['clave' => 'cabeza', 'nombre' => 'Cabeza', 'tabla' => 'cabeza'],
	2 => ['clave' => 'collar', 'nombre' => 'Collar', 'tabla' => 'collar'],
	3 => ['clave' => 'mochila', 'nombre' => 'Mochila', 'tabla' => ''],
	4 => ['clave' => 'cuerpo', 'nombre' => 'Cuerpo', 'tabla' => 'cuerpo'],
	5 => ['clave' => 'derecha', 'nombre' => 'Mano derecha', 'tabla' => 'mano'],
	6 => ['clave' => 'izquierda', 'nombre' => 'Mano izquierda', 'tabla' => 'mano'],
	7 => ['clave' => 'piernas', 'nombre' => 'Piernas', 'tabla' => 'piernas'],
	8 => ['clave' => 'pies', 'nombre' => 'Pies', 'tabla' => 'pies'],
	9 => ['clave' => 'anillo', 'nombre' => 'Anillo', 'tabla' => 'anillo'],
	10 => ['clave' => 'municion', 'nombre' => 'Munición', 'tabla' => 'municion'],
];
// Bonus de las condiciones (STATS de equipo.lua) y PvP (PVP), en el orden del juego.
const OTMMO_AR_STATS = ['nivel_magico' => 'nivel mágico', 'distancia' => 'distancia', 'cuerpo' => 'cuerpo a cuerpo', 'escudo' => 'escudo',
	'vida' => 'vida', 'mana' => 'maná', 'velocidad' => 'velocidad'];
const OTMMO_AR_PVP = ['templanza' => 'templanza', 'ferocidad' => 'ferocidad'];
const OTMMO_AR_TIPOS = ['tela' => 'Tela', 'cuero' => 'Cuero', 'placas' => 'Placas', 'arma' => 'Arma', 'escudo' => 'Escudo', 'libro' => 'Libro', 'accesorio' => 'Accesorio'];
const OTMMO_AR_CLASE_BASE = [1 => 1, 2 => 2, 3 => 3, 4 => 4, 5 => 1, 6 => 2, 7 => 3, 8 => 4, 11 => 11, 12 => 12, 13 => 13];
const OTMMO_AR_CLAVE_CLASE = [1 => 'hechicero', 2 => 'druida', 3 => 'cazador', 4 => 'guardian', 11 => 'brujo', 12 => 'bardo', 13 => 'gunslinger'];
// Profesión: storage 47106 = índice en OFICIOS de crafteo.lua; experiencia en el storage de cada una; Cocina, libre.
const OTMMO_AR_OFICIOS = [1 => 'herreria', 2 => 'alquimia', 3 => 'carpinteria', 4 => 'sastreria'];
const OTMMO_AR_PROFESIONES = ['herreria' => ['Herrería', 47100], 'alquimia' => ['Alquimia', 47101], 'carpinteria' => ['Carpintería', 47102],
	'sastreria' => ['Sastrería', 47103], 'cocina' => ['Cocina', 47104]];
const OTMMO_AR_PROFESION_ELEGIDA = 47106;
const OTMMO_AR_NIVEL_OFICIO_MAX = 20;
// Región del tramo de nivel (orden del Camino al Umbral): fondo del retrato.
const OTMMO_AR_REGIONES = ['bosque-del-tuerto', 'tierras-altas', 'marismas-de-cenagal', 'costa-de-las-campanas', 'cicatriz-de-vidrio',
	'isla-de-la-raiz-antigua', 'bovedas-de-micelio', 'mesetas-del-viento-roto', 'ruinas-de-ardamar', 'umbral-de-brasa'];

function otmmo_ar_json(): array
{
	static $d = null;
	if ($d === null) {
		$d = json_decode((string)@file_get_contents(__DIR__ . '/armeria.json'), true) ?: [];
		$d += ['indice' => [], 'nombres' => [], 'ramas' => []];
	}
	return $d;
}

// --- Privacidad ----------------------------------------------------------------------------------------------------

/** Crea la tabla de preferencias (solo al guardar: leer nunca escribe). */
function otmmo_ar_crear_tabla(): bool
{
	global $db;
	try {
		$db->exec('CREATE TABLE IF NOT EXISTS `otmmo_armeria_privacidad` (`player_id` INT NOT NULL, `oculta` TINYINT NOT NULL DEFAULT 0,'
			. ' `fecha` INT NOT NULL DEFAULT 0, PRIMARY KEY (`player_id`),'
			. ' CONSTRAINT `otmmo_armeria_privacidad_fk` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE)');
		return true;
	} catch (PDOException $e) {
		return false;
	}
}

/** Ids (de los dados) con la armería oculta. Sin tabla todavía: ninguno (por defecto, visible). */
function otmmo_ar_ocultas(array $ids): array
{
	global $db;
	$ids = array_values(array_unique(array_map('intval', $ids)));
	if (!$ids) {
		return [];
	}
	try {
		$st = $db->query('SELECT `player_id` FROM `otmmo_armeria_privacidad` WHERE `oculta` = 1 AND `player_id` IN (' . implode(',', $ids) . ')');
		return array_fill_keys(array_map('intval', $st->fetchAll(PDO::FETCH_COLUMN)), true);
	} catch (PDOException $e) {
		return [];
	}
}

function otmmo_ar_oculta(int $pid): bool
{
	return isset(otmmo_ar_ocultas([$pid])[$pid]);
}

/** ¿Tiene armería pública por reglas (no staff, no oculto, no de prueba)? Lo decide la misma consulta que la clasificación. */
function otmmo_ar_publicos(array $ids): array
{
	global $db;
	$ids = array_values(array_unique(array_map('intval', $ids)));
	if (!$ids) {
		return [];
	}
	$st = $db->query('SELECT `p`.`id` FROM `players` `p` WHERE ' . otmmo_filtro_clasificacion() . ' AND `p`.`id` IN (' . implode(',', $ids) . ')');
	return array_fill_keys(array_map('intval', $st->fetchAll(PDO::FETCH_COLUMN)), true);
}

function otmmo_ar_enlace(string $nombre): string
{
	return getLink('armeria/' . rawurlencode($nombre));
}

// --- Atributos de la pieza (blob de Canary) ------------------------------------------------------------------------

/** Texto de la BD (cp1252, como lo escribe el juego) a UTF-8. */
function otmmo_ar_texto(string $s): string
{
	return mb_check_encoding($s, 'UTF-8') ? $s : mb_convert_encoding($s, 'UTF-8', 'Windows-1252');
}

/**
 * Lee lo que interesa de player_items.attributes en el orden de Item::serializeAttr (items/item.cpp). Se para en el
 * primer atributo desconocido: lo leído hasta ahí vale.
 */
function otmmo_ar_atributos(string $b): array
{
	$r = ['nombre' => null, 'desc' => null, 'armadura' => null, 'ataque' => null, 'defensa' => null, 'tier' => 0, 'custom' => []];
	$n = strlen($b);
	$i = 0;
	$fijo = [1 => 8, 15 => 1, 22 => 2, 4 => 2, 18 => 8, 16 => 4, 17 => 1, 27 => 4, 30 => 4, 45 => 4, 35 => 4, 36 => 1, 32 => 1, 33 => 1,
		38 => 4, 39 => 2, 43 => 4, 44 => 4];
	$cadena = function () use ($b, $n, &$i): ?string {
		if ($i + 2 > $n) return null;
		$len = unpack('v', $b, $i)[1];
		$i += 2;
		if ($i + $len > $n) return null;
		$s = substr($b, $i, $len);
		$i += $len;
		return $s;
	};
	while ($i < $n) {
		$attr = ord($b[$i++]);
		if (isset($fijo[$attr])) {
			$i += $fijo[$attr];
		} elseif (in_array($attr, [6, 7, 19, 24, 25, 26, 34, 42], true)) {
			$s = $cadena();
			if ($s === null) break;
			if ($attr === 24) $r['nombre'] = otmmo_ar_texto($s);
			if ($attr === 7) $r['desc'] = otmmo_ar_texto($s);
		} elseif (in_array($attr, [28, 29, 31], true)) {
			if ($i + 4 > $n) break;
			$v = unpack('l', $b, $i)[1];
			$i += 4;
			$r[[28 => 'ataque', 29 => 'defensa', 31 => 'armadura'][$attr]] = $v;
		} elseif ($attr === 40) {
			if ($i >= $n) break;
			$r['tier'] = ord($b[$i++]);
		} elseif ($attr === 41) {
			if ($i + 8 > $n) break;
			$cuantos = unpack('P', $b, $i)[1];
			$i += 8;
			for ($k = 0; $k < $cuantos && $i < $n; $k++) {
				$clave = $cadena();
				if ($clave === null || $i >= $n) break 2;
				$tipo = ord($b[$i++]);
				if ($tipo === 1) {
					$v = $cadena();
					if ($v === null) break 2;
				} elseif ($tipo === 2) {
					if ($i + 8 > $n) break 2;
					$v = unpack('q', $b, $i)[1];
					$i += 8;
				} elseif ($tipo === 3) {
					if ($i + 8 > $n) break 2;
					$v = unpack('e', $b, $i)[1];
					$i += 8;
				} elseif ($tipo === 4) {
					$v = ord($b[$i++] ?? "\0") !== 0;
				} else {
					break 2;
				}
				$r['custom'][$clave] = $v;
			}
		} else {
			break;
		}
	}
	return $r;
}

// --- Equipo de un personaje ----------------------------------------------------------------------------------------

function otmmo_ar_calidades(): array
{
	global $db;
	static $c = null;
	if ($c === null) {
		$c = [];
		try {
			foreach ($db->query('SELECT `id`, `nombre`, `multiplicador`, `extra` FROM `otmmo_calidades`') as $f) {
				$c[(int)$f['id']] = ['nombre' => (string)$f['nombre'], 'mult' => (int)$f['multiplicador'], 'extra' => (int)$f['extra']];
			}
		} catch (PDOException $e) {
		}
		$c += [1 => ['nombre' => 'poco común', 'mult' => 100, 'extra' => 1], 2 => ['nombre' => 'rara', 'mult' => 125, 'extra' => 2],
			3 => ['nombre' => 'épica', 'mult' => 150, 'extra' => 3]];
	}
	return $c;
}

/** bonusDe de equipo.lua: positivo × multiplicador % con redondeo al más cercano; un castigo no crece. */
function otmmo_ar_bonus(int $v, int $mult): int
{
	return $v > 0 ? intdiv($v * $mult + 50, 100) : $v;
}

/** «Hechicero, Druida y Brujo» (listaClases de equipo.lua). */
function otmmo_ar_lista_clases(array $ids): string
{
	$t = [];
	foreach ([1, 2, 3, 4, 11, 12, 13] as $id) {
		if (in_array($id, $ids, true)) $t[] = otmmo_nombre_vocacion($id);
	}
	if (count($t) <= 1) return $t[0] ?? '';
	$ultimo = array_pop($t);
	return implode(', ', $t) . ' y ' . $ultimo;
}

/**
 * Lo que llevan puesto los personajes dados: [pid => ['ranuras' => [slot => pieza], 'bonus' => [col => total],
 * 'puntuacion' => int]]. Cada pieza: id, nombre, calidad (0-3), ranura, tipo, nivel, indice, valores, bonus, pvp, puede.
 * $pjs: [pid => ['level' => n, 'vocation' => n]].
 */
function otmmo_ar_equipo(array $pjs): array
{
	global $db;
	$out = [];
	if (!$pjs) {
		return $out;
	}
	$ids = implode(',', array_map('intval', array_keys($pjs)));
	$filas = $db->query("SELECT `player_id`, `pid`, `itemtype`, `count`, `attributes` FROM `player_items` WHERE `player_id` IN ($ids) AND `pid` BETWEEN 1 AND 10")
		->fetchAll(PDO::FETCH_ASSOC);
	$tipos = array_values(array_unique(array_map(fn($f) => (int)$f['itemtype'], $filas)));
	$tabla = [];
	if ($tipos) {
		try {
			foreach ($db->query('SELECT * FROM `otmmo_equipo` WHERE `item_id` IN (' . implode(',', $tipos) . ')') as $f) {
				$tabla[(int)$f['item_id']] = $f;
			}
		} catch (PDOException $e) {
		}
	}
	$cal = otmmo_ar_calidades();
	$json = otmmo_ar_json();
	foreach ($pjs as $pid => $pj) {
		$out[(int)$pid] = ['ranuras' => [], 'bonus' => [], 'puntuacion' => 0];
	}
	$suma = $cuantas = [];
	foreach ($filas as $f) {
		$pid = (int)$f['player_id'];
		$slot = (int)$f['pid'];
		$iid = (int)$f['itemtype'];
		$pj = $pjs[$pid];
		$a = otmmo_ar_atributos((string)$f['attributes']);
		$q = (int)($a['custom']['calidad'] ?? 0);
		$q = isset($cal[$q]) ? $q : 0;
		$e = $tabla[$iid] ?? null;
		// El que le puso el juego a la pieza; si no, el español de las fuentes; si no, el de items.xml.
		$nombre = $a['nombre'] ?? ($json['nombres'][(string)$iid] ?? ($e['nombre'] ?? ($json['tibia'][(string)$iid] ?? OTMMO_AR_RANURAS[$slot]['nombre'])));
		$nombre = trim(preg_replace('/\s*\((?:común|poco común|rara|épica|calidad \d+)\)$/u', '', $nombre));
		$nombre = mb_strtoupper(mb_substr($nombre, 0, 1)) . mb_substr($nombre, 1);
		$pieza = ['id' => $iid, 'nombre' => $nombre, 'calidad' => $q, 'cantidad' => (int)$f['count'], 'desc' => $a['desc'],
			'tipo' => '', 'clases' => 'Todas las clases', 'nivel' => 0, 'indice' => null, 'valores' => [], 'bonus' => [], 'pvp' => [],
			'puede' => true, 'motivo' => '', 'cuenta' => false];
		if ($e) {
			$clases = array_map('intval', array_filter(explode(',', (string)$e['clases']), 'strlen'));
			$base = OTMMO_AR_CLASE_BASE[(int)$pj['vocation']] ?? 0;
			$pieza['tipo'] = OTMMO_AR_TIPOS[$e['tipo']] ?? '';
			$pieza['clases'] = $clases ? otmmo_ar_lista_clases($clases) : 'Todas las clases';
			$pieza['nivel'] = (int)$e['nivel'];
			$pieza['indice'] = (int)($json['indice'][(string)$iid] ?? $e['nivel']);
			if ($clases && !in_array($base, $clases, true)) {
				$pieza['puede'] = false;
				$pieza['motivo'] = 'Solo ' . $pieza['clases'] . (count($clases) > 1 ? ' pueden' : ' puede') . ' usar esto.';
			} elseif ((int)$pj['level'] < $pieza['nivel']) {
				$pieza['puede'] = false;
				$pieza['motivo'] = 'Necesita nivel ' . $pieza['nivel'] . ' para usar esto.';
			}
			$mult = $q ? $cal[$q]['mult'] : 100;
			foreach (OTMMO_AR_STATS as $col => $txt) {
				$v = otmmo_ar_bonus((int)$e[$col], $mult);
				if ($v !== 0) $pieza['bonus'][$col] = $v;
			}
			foreach (OTMMO_AR_PVP as $col => $txt) {
				$v = otmmo_ar_bonus((int)($e[$col] ?? 0), $mult);
				if ($v !== 0) $pieza['pvp'][$col] = $v;
			}
			// Valor de la pieza tal como la lleva: el que escribió ajustarPieza o, si aún no, base + panel + extra de calidad.
			$principal = $e['tipo'] === 'escudo' ? 'defensa' : ((int)$e['base_ataque'] > 0 || $e['tipo'] === 'arma' ? 'ataque' : ((int)$e['base_armadura'] > 0 ? 'armadura' : ''));
			foreach (['armadura', 'ataque', 'defensa'] as $col) {
				$v = $a[$col] ?? max(0, (int)$e['base_' . $col] + (int)$e[$col] + ($q && $col === $principal ? $cal[$q]['extra'] : 0));
				if ($v > 0) $pieza['valores'][$col] = $v;
			}
			$enRanura = OTMMO_AR_RANURAS[$slot]['tabla'] === $e['ranura'];
			if ($enRanura && $pieza['puede']) {
				$pieza['cuenta'] = true;
				foreach ($pieza['bonus'] + $pieza['pvp'] as $col => $v) {
					$out[$pid]['bonus'][$col] = ($out[$pid]['bonus'][$col] ?? 0) + $v;
				}
				$suma[$pid] = ($suma[$pid] ?? 0) + $pieza['indice'] * $mult / 100;
				$cuantas[$pid] = ($cuantas[$pid] ?? 0) + 1;
			}
		} else {
			foreach (['armadura', 'ataque', 'defensa'] as $col) {
				if (($a[$col] ?? 0) > 0) $pieza['valores'][$col] = $a[$col];
			}
		}
		$out[$pid]['ranuras'][$slot] = $pieza;
	}
	foreach ($cuantas as $pid => $n) {
		$out[$pid]['puntuacion'] = (int)floor($suma[$pid] / $n + 0.5);
	}
	return $out;
}

/** Puntuación de equipo de varios personajes para las listas: [pid => int|null]; null = armería privada o no pública. */
function otmmo_ar_puntuaciones(array $pjs): array
{
	$publicos = otmmo_ar_publicos(array_keys($pjs));
	$ocultas = otmmo_ar_ocultas(array_keys($publicos));
	$ver = array_filter($pjs, fn($pid) => isset($publicos[$pid]) && !isset($ocultas[$pid]), ARRAY_FILTER_USE_KEY);
	$eq = otmmo_ar_equipo($ver);
	$r = [];
	foreach ($pjs as $pid => $pj) {
		$r[$pid] = isset($eq[$pid]) ? $eq[$pid]['puntuacion'] : null;
	}
	return $r;
}

/** Celda de la puntuación en una tabla pública (clasificación, gremio). */
function otmmo_ar_celda(string $nombre, ?int $puntos): string
{
	if ($puntos === null) {
		return '<span class="tenue" title="Armería privada">·</span>';
	}
	return '<a class="ar-celda cifra" href="' . oe(otmmo_ar_enlace($nombre)) . '" title="Armería de ' . oe($nombre) . '">'
		. ($puntos > 0 ? $puntos : '<span class="tenue">0</span>') . '</a>';
}

// --- Talentos, profesión, logros -----------------------------------------------------------------------------------

/** Rama y rangos (otmmo_talentos) con los datos de la rama: null si no eligió. */
function otmmo_ar_talentos(int $pid): ?array
{
	global $db;
	try {
		$st = $db->prepare('SELECT `espec`, `rangos` FROM `otmmo_talentos` WHERE `player_id` = ?');
		$st->execute([$pid]);
		$f = $st->fetch(PDO::FETCH_ASSOC);
	} catch (PDOException $e) {
		return null;
	}
	$rama = $f ? (otmmo_ar_json()['ramas'][$f['espec']] ?? null) : null;
	if (!$rama) {
		return null;
	}
	$rangos = [];
	foreach (explode(',', (string)$f['rangos']) as $par) {
		if (preg_match('/^([a-z0-9_]+):(\d+)$/', trim($par), $m)) $rangos[$m[1]] = (int)$m[2];
	}
	$rama['rangos'] = $rangos;
	$rama['gastados'] = array_sum($rangos);
	return $rama;
}

/** «Tu armadura sube {1/2/3/4/5}.» en el rango dado (en 0, el primero). */
function otmmo_ar_efecto(string $efecto, int $rango): string
{
	return preg_replace_callback('/\{([^}]+)\}/', function ($m) use ($rango) {
		$v = explode('/', $m[1]);
		return $v[max(0, min(count($v), max(1, $rango)) - 1)];
	}, $efecto);
}

function otmmo_ar_nivel_oficio(int $xp): int
{
	$n = 1;
	while ($n < OTMMO_AR_NIVEL_OFICIO_MAX && $xp >= 25 * ($n + 1) * $n / 2) {
		$n++;
	}
	return $n;
}

/** Profesión elegida y Cocina: [['nombre', 'nivel', 'principal']]. */
function otmmo_ar_profesiones(int $pid): array
{
	global $db;
	$st = $db->prepare('SELECT `key`, `value` FROM `player_storage` WHERE `player_id` = ? AND `key` BETWEEN 47100 AND 47106');
	$st->execute([$pid]);
	$s = $st->fetchAll(PDO::FETCH_KEY_PAIR);
	$r = [];
	$elegida = OTMMO_AR_OFICIOS[(int)($s[OTMMO_AR_PROFESION_ELEGIDA] ?? 0)] ?? null;
	foreach (OTMMO_AR_PROFESIONES as $clave => [$nombre, $storage]) {
		$xp = max(0, (int)($s[$storage] ?? 0));
		if ($clave === $elegida || ($clave === 'cocina' && $xp > 0)) {
			$r[] = ['nombre' => $nombre, 'nivel' => $xp > 0 ? otmmo_ar_nivel_oficio($xp) : 1, 'principal' => $clave === $elegida];
		}
	}
	return $r;
}

/** Lista de logros del juego con puntos y título (server/scripts/logros/logros.lua, montado :ro). */
function otmmo_ar_logros_lista(): array
{
	static $l = null;
	if ($l === null) {
		$l = [];
		$lua = (string)@file_get_contents('/srv/servidor/logros.lua');
		if (preg_match_all('/\{\s*"([a-z0-9_]+)",\s*"([^"]+)",\s*"([^"]*)",\s*"([^"]*)",\s*(\d+)(?:,\s*(?:"([^"]*)"|nil))?/u', $lua, $mm, PREG_SET_ORDER)) {
			foreach ($mm as $m) {
				$l[$m[1]] = ['nombre' => $m[2], 'texto' => $m[3], 'cat' => $m[4], 'puntos' => (int)$m[5], 'titulo' => $m[6] ?? ''];
			}
		}
	}
	return $l;
}

/** Logros conseguidos, puntos, títulos y el título que lleva (kv_store: otmmo-logros.titulo, ValueWrapper de Canary). */
function otmmo_ar_logros(int $pid): array
{
	global $db;
	$lista = otmmo_ar_logros_lista();
	$r = ['conseguidos' => 0, 'total' => count($lista), 'puntos' => 0, 'titulos' => [], 'titulo' => '', 'recientes' => []];
	try {
		$st = $db->prepare('SELECT `logro`, `fecha` FROM `otmmo_logros` WHERE `player_id` = ? ORDER BY `fecha` DESC');
		$st->execute([$pid]);
		foreach ($st->fetchAll(PDO::FETCH_ASSOC) as $f) {
			$d = $lista[$f['logro']] ?? null;
			if (!$d) continue;
			$r['conseguidos']++;
			$r['puntos'] += $d['puntos'];
			if ($d['titulo'] !== '') $r['titulos'][$f['logro']] = $d['titulo'];
			if (count($r['recientes']) < 4) $r['recientes'][] = $d + ['fecha' => (int)$f['fecha']];
		}
		$st = $db->prepare('SELECT `value` FROM `kv_store` WHERE `key_name` = ?');
		$st->execute(['player.' . $pid . '.otmmo-logros.titulo']);
		$v = (string)$st->fetchColumn();
		// ValueWrapper.str_value: campo 1, tipo 2 → 0x0A, largo (varint de un byte para ids cortos), texto
		if (strlen($v) > 2 && $v[0] === "\x0A") {
			$id = substr($v, 2, ord($v[1]));
			$r['titulo'] = $r['titulos'][$id] ?? '';
		}
	} catch (PDOException $e) {
	}
	return $r;
}

function otmmo_ar_region(int $nivel): ?string
{
	$i = min(count(OTMMO_AR_REGIONES), max(1, (int)ceil($nivel / 10))) - 1;
	return otmmo_arte('region-' . OTMMO_AR_REGIONES[$i] . '.png');
}

function otmmo_ar_icono(int $id): ?string
{
	return is_file(TEMPLATES . 'otmmo/objetos/' . $id . '.png') ? BASE_URL . 'templates/otmmo/objetos/' . $id . '.png' : null;
}

// --- Mi cuenta -----------------------------------------------------------------------------------------------------

/** Bloque «Armería pública» de Mi cuenta: una casilla por personaje; se guarda en account/armeria. */
function otmmo_ar_bloque_cuenta(int $cuentaId): void
{
	$pjs = otmmo_personajes($cuentaId);
	if (!$pjs) {
		return;
	}
	$ids = array_map(fn($p) => (int)$p['id'], $pjs);
	$ocultas = otmmo_ar_ocultas($ids);
	$publicos = otmmo_ar_publicos($ids);
	?>
	<section class="bloque" aria-labelledby="t-armeria">
		<header class="bloque-cab">
			<h2 id="t-armeria">Armería</h2>
		</header>
		<?php if (isset($_GET['armeria'])): ?>
		<p class="aviso aviso-exito" role="status">Preferencias de la armería guardadas.</p>
		<?php endif; ?>
		<form method="post" action="<?= oe(getLink('account/armeria')) ?>" class="ar-privacidad">
			<?= otmmo_csrf() ?>
			<p class="ar-privacidad-texto">Cualquiera puede ver en la web el equipo, los talentos y los logros de tus personajes. Quita la marca para mantener la armería de un personaje en privado; la ficha seguirá mostrando su nivel, su gremio y sus muertes.</p>
			<ul class="ar-privacidad-lista">
				<?php foreach ($pjs as $p): $pid = (int)$p['id']; $publico = isset($publicos[$pid]); ?>
				<li>
					<label class="casilla">
						<input type="checkbox" name="visible[]" value="<?= $pid ?>"<?= !isset($ocultas[$pid]) ? ' checked' : '' ?><?= $publico ? '' : ' disabled' ?>>
						<span><?= oe($p['name']) ?></span>
					</label>
					<?php if (!$publico): ?>
					<span class="tenue ar-privacidad-nota">Sin armería pública: es un personaje del equipo o de prueba.</span>
					<?php elseif (!isset($ocultas[$pid])): ?>
					<a class="ar-privacidad-nota" href="<?= oe(otmmo_ar_enlace($p['name'])) ?>">Ver su armería</a>
					<?php endif; ?>
				</li>
				<?php endforeach; ?>
			</ul>
			<div class="acciones">
				<button type="submit" class="boton boton-sec">Guardar</button>
			</div>
		</form>
	</section>
	<?php
}
