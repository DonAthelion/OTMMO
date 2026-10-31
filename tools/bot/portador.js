// Portador de Luz (31-oct, vault OT-MMO/premium/plan-portador-y-casas.md). Nunca «Premium» en lo que ve el jugador.
// La FUENTE DE VERDAD es accounts.lastday de Canary (días premium nativos); otmmo_portador registra cada pago, canje o
// ajuste (UNIQUE origen+referencia: nada se suma dos veces). Lo mismo hacen server/cuentas/cuentas.py (Ko-fi) y la web
// (canje de códigos, plugin/otmmo/lib.php): si se cambia la regla de días, cambiarla en los tres.
//
//   · Patreon: la integración oficial Patreon ↔ Discord da un rol (ids en ajustes.PORTADOR.rolesPatreon). Cada repaso,
//     a quien tenga ese rol y la cuenta vinculada (/vincular) se le suman 30 días si hace 30 o más desde su último
//     abono de Patreon (el primero, en cuanto se detecta). Al perder el rol no se quita nada: los días vencen solos.
//     Sin cuenta vinculada: un DM con cómo vincularla (como mucho uno por semana).
//   · Rol «Portador de Luz»: lo tiene quien tenga la cuenta vinculada con días; se quita a quien no (sincronizarRol).
//   · Ko-fi: el webhook (cuentas.py) registra el pago; aquí se anuncia al staff en #registro-bot, con el código si el
//     email no era de ninguna cuenta (no hay correo propio: el staff se lo manda desde Ko-fi o su correo).
//   · /portador estado (cualquiera: el suyo) · codigo, dar, quitar, pendientes (solo Fundador y Equipo de Valdren).
const crypto = require('node:crypto');
const { SlashCommandBuilder } = require('discord.js');
const ajustes = require('./ajustes');
const { kv } = require('./bd');
const { efimero, embed, ahora, recortar } = require('./util');

const DIAS_PAGO = 30;
const DIA = 86400;
const ALFABETO = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // sin 0/O ni 1/I
const ROL = 'Portador de Luz';
const STAFF_PORTADOR = ['Fundador', 'Equipo de Valdren'];

// Misma regla que cuentas.py (SQL_SUMAR_DIAS) y lib.php (otmmo_portador_sumar).
const BASE = 'IF(lastday = 0 AND premdays > 0, UNIX_TIMESTAMP() + premdays * 86400, GREATEST(lastday, UNIX_TIMESTAMP()))';
const SQL_SUMAR = `UPDATE accounts SET lastday = IF(${BASE} + ? * 86400 > UNIX_TIMESTAMP(), ${BASE} + ? * 86400, 0),
  premdays = IF(lastday > UNIX_TIMESTAMP(), FLOOR((lastday - UNIX_TIMESTAMP()) / 86400), 0),
  premdays_purchased = premdays_purchased + GREATEST(?, 0) WHERE id = ?`;
const ES_PORTADOR = (a = 'a') => `(${a}.lastday > UNIX_TIMESTAMP() OR (${a}.lastday = 0 AND ${a}.premdays > 0))`;
const HASTA = (a = 'a') => `IF(${a}.lastday = 0 AND ${a}.premdays > 0, UNIX_TIMESTAMP() + ${a}.premdays * 86400, ${a}.lastday)`;

const nuevoCodigo = () => {
  const parte = () => Array.from({ length: 4 }, () => ALFABETO[crypto.randomInt(ALFABETO.length)]).join('');
  return `LUZ-${parte()}-${parte()}`;
};
const yyyymmdd = (t) => new Date(t * 1000).toISOString().slice(0, 10).replace(/-/g, '');

/** Suma (o resta) días a una cuenta y lo registra. false si esa referencia ya estaba registrada. */
async function sumarDias(pool, cuenta, dias, origen, referencia, detalle = '') {
  const c = await pool.getConnection();
  try {
    await c.beginTransaction();
    const [r] = await c.query('INSERT IGNORE INTO otmmo_portador (account_id, origen, referencia, dias, fecha, detalle) VALUES (?, ?, ?, ?, ?, ?)',
      [cuenta, origen, String(referencia).slice(0, 100), dias, ahora(), String(detalle).slice(0, 255)]);
    if (!r.affectedRows) { await c.rollback(); return false; }
    const [u] = await c.query(SQL_SUMAR, [dias, dias, dias, cuenta]);
    if (!u.affectedRows) throw new Error(`la cuenta ${cuenta} no existe`);
    await c.commit();
    return true;
  } catch (e) {
    await c.rollback().catch(() => {});
    throw e;
  } finally {
    c.release();
  }
}

const COMANDOS = [
  new SlashCommandBuilder().setName('portador').setDescription('Portador de Luz: tu estado y, para el staff, códigos y días')
    .addSubcommand((s) => s.setName('estado').setDescription('Hasta cuándo eres Portador de Luz')
      .addStringOption((o) => o.setName('personaje').setDescription('Solo staff: el de otra cuenta').setMaxLength(40)))
    .addSubcommand((s) => s.setName('codigo').setDescription('Staff: genera un código de canje de un solo uso')
      .addIntegerOption((o) => o.setName('dias').setDescription('Días que da').setRequired(true).setMinValue(1).setMaxValue(360))
      .addIntegerOption((o) => o.setName('caduca').setDescription('Días para canjearlo (180 por defecto)').setMinValue(1).setMaxValue(730))
      .addStringOption((o) => o.setName('nota').setDescription('Para quién o por qué (queda en el registro)').setMaxLength(120)))
    .addSubcommand((s) => s.setName('dar').setDescription('Staff: suma días a la cuenta de un personaje')
      .addStringOption((o) => o.setName('personaje').setDescription('Nombre del personaje').setRequired(true).setMaxLength(40))
      .addIntegerOption((o) => o.setName('dias').setDescription('Días').setRequired(true).setMinValue(1).setMaxValue(360))
      .addStringOption((o) => o.setName('motivo').setDescription('Queda en el registro').setMaxLength(120)))
    .addSubcommand((s) => s.setName('quitar').setDescription('Staff: quita días a la cuenta de un personaje')
      .addStringOption((o) => o.setName('personaje').setDescription('Nombre del personaje').setRequired(true).setMaxLength(40))
      .addIntegerOption((o) => o.setName('dias').setDescription('Días').setRequired(true).setMinValue(1).setMaxValue(3650))
      .addStringOption((o) => o.setName('motivo').setDescription('Queda en el registro').setMaxLength(120)))
    .addSubcommand((s) => s.setName('pendientes').setDescription('Staff: códigos de Ko-fi sin canjear (pagos sin cuenta)')),
];

module.exports = function portador(ctx) {
  const { guild, rol, registrar } = ctx;
  const P = ajustes.PORTADOR;
  const temporizadores = [];
  const cada = (ms, fn) => { const t = setInterval(() => fn().catch((e) => console.error('[portador]', e.message)), ms); temporizadores.push(t); };

  async function bdONada() { return ctx.bd().catch((e) => { console.error('[portador] BD:', e.message); return null; }); }
  async function bd() {
    const b = await bdONada();
    if (!b) throw Object.assign(new Error('sin BD'), { aviso: 'Ahora mismo no puedo leer los datos del juego. Inténtalo en un rato.' });
    return b;
  }
  const esStaffPortador = (m) => !!m && (m.id === guild.ownerId || STAFF_PORTADOR.some((n) => m.roles.cache.has(rol(n)?.id)));
  const aviso = (texto) => Object.assign(new Error(texto), { aviso: texto });

  async function cuentaDePersonaje(b, nombre) {
    const [[p]] = await b.query('SELECT p.account_id, p.name FROM players p WHERE p.name = ? AND p.deletion = 0 LIMIT 1', [nombre]);
    if (!p) throw aviso(`No hay ningún personaje que se llame «${recortar(nombre, 40)}».`);
    return p;
  }
  async function estadoCuenta(b, cuenta) {
    const [[a]] = await b.query(`SELECT ${ES_PORTADOR('a')} AS es, ${HASTA('a')} AS hasta FROM accounts a WHERE a.id = ?`, [cuenta]);
    return { es: !!a?.es, hasta: Number(a?.hasta || 0) };
  }
  const comoConseguirlo = () => [
    P.PATREON_URL ? `· **Patreon** (${P.PATREON_URL}): con tu cuenta vinculada (/vincular) los días llegan solos cada mes.` : '· **Patreon**: con tu cuenta vinculada (/vincular) los días llegan solos cada mes.',
    P.KOFI_URL ? `· **Ko-fi** (${P.KOFI_URL}): paga con el mismo email de tu cuenta del juego.` : '· **Ko-fi**: paga con el mismo email de tu cuenta del juego.',
    `· **Código**: canjéalo en «Mi cuenta» de la web (${ajustes.WEB}/account/manage).`,
  ].join('\n');

  // ── /portador ───────────────────────────────────────────────────────────────────────────────────────────────
  async function comando(i) {
    const sub = i.options.getSubcommand();
    if (sub !== 'estado' && !esStaffPortador(i.member)) {
      return i.reply({ content: 'Solo el Fundador y el Equipo de Valdren pueden usar esto.', ...efimero });
    }
    const b = await bd();
    if (sub === 'estado') return estado(i, b);
    if (sub === 'codigo') return codigo(i, b);
    if (sub === 'dar' || sub === 'quitar') return dar(i, b, sub === 'quitar' ? -1 : 1);
    if (sub === 'pendientes') return pendientes(i, b);
    return null;
  }

  async function estado(i, b) {
    const nombre = i.options.getString('personaje');
    let cuenta;
    let quien = 'Tu cuenta';
    if (nombre) {
      if (!esStaffPortador(i.member) && !ctx.esStaff(i.member)) return i.reply({ content: 'Solo el staff puede mirar otras cuentas.', ...efimero });
      const p = await cuentaDePersonaje(b, nombre);
      cuenta = p.account_id;
      quien = `La cuenta de ${p.name}`;
    } else {
      const [[v]] = await b.query('SELECT account_id FROM otmmo_discord_vinculos WHERE discord_id = ?', [i.user.id]);
      if (!v) return i.reply({ content: `No tienes la cuenta del juego vinculada. Usa /vincular y vuelve a mirar.\n\nCómo ser Portador de Luz:\n${comoConseguirlo()}`, ...efimero });
      cuenta = v.account_id;
    }
    const e = await estadoCuenta(b, cuenta);
    const [hist] = await b.query('SELECT origen, dias, fecha FROM otmmo_portador WHERE account_id = ? ORDER BY id DESC LIMIT 5', [cuenta]);
    const lineas = [e.es ? `${quien} es **Portador de Luz** hasta <t:${e.hasta}:D> (<t:${e.hasta}:R>).` : `${quien} no es Portador de Luz.`];
    if (!e.es && !nombre) lineas.push('', comoConseguirlo());
    if (hist.length) lineas.push('', '**Últimos movimientos**', ...hist.map((h) => `· <t:${h.fecha}:d> ${h.origen}: ${h.dias > 0 ? '+' : ''}${h.dias} días`));
    return i.reply({ embeds: [embed().setTitle('Portador de Luz').setDescription(lineas.join('\n'))], ...efimero });
  }

  async function codigo(i, b) {
    const dias = i.options.getInteger('dias', true);
    const caduca = ahora() + (i.options.getInteger('caduca') || 180) * DIA;
    const nota = i.options.getString('nota') || '';
    let c = null;
    for (let n = 0; n < 5 && !c; n++) {
      const x = nuevoCodigo();
      const [r] = await b.query('INSERT IGNORE INTO otmmo_portador_codigos (codigo, dias, creado, caduca, origen, referencia, nota, avisado) VALUES (?, ?, ?, ?, ?, ?, ?, 1)',
        [x, dias, ahora(), caduca, 'staff', i.user.id, recortar(`${i.user.username}: ${nota}`, 255)]);
      if (r.affectedRows) c = x;
    }
    if (!c) throw new Error('no se pudo generar un código único');
    await registrar(`🎟️ ${i.user.username} generó un código de Portador de Luz de ${dias} días (caduca <t:${caduca}:d>)${nota ? `: ${recortar(nota, 120)}` : ''}`);
    return i.reply({ embeds: [embed().setTitle('Código de Portador de Luz').setDescription([
      `## \`${c}\``, `**${dias} días**, un solo uso. Caduca <t:${caduca}:D>.`,
      `Se canjea en «Mi cuenta» de la web: ${ajustes.WEB}/account/manage`,
    ].join('\n'))], ...efimero });
  }

  async function dar(i, b, signo) {
    const p = await cuentaDePersonaje(b, i.options.getString('personaje', true));
    const dias = signo * i.options.getInteger('dias', true);
    const motivo = i.options.getString('motivo') || '';
    const ref = `${i.user.id}:${i.id || Date.now()}`;
    await sumarDias(b, p.account_id, dias, 'staff', ref, `${i.user.username} · ${p.name}${motivo ? ` · ${motivo}` : ''}`);
    const e = await estadoCuenta(b, p.account_id);
    await registrar(`✨ ${i.user.username} ${signo > 0 ? 'dio' : 'quitó'} ${Math.abs(dias)} días de Portador de Luz a la cuenta de ${p.name}${motivo ? ` (${recortar(motivo, 120)})` : ''}`);
    return i.reply({ content: `${signo > 0 ? 'Sumados' : 'Quitados'} ${Math.abs(dias)} días a la cuenta de **${p.name}**. ${e.es ? `Portador de Luz hasta <t:${e.hasta}:D>.` : 'Ya no es Portador de Luz.'}\nSi está en el juego, lo nota al momento (bono y casas); Canary lo ve completo al volver a entrar.`, ...efimero });
  }

  async function pendientes(i, b) {
    const [filas] = await b.query("SELECT codigo, dias, caduca, nota FROM otmmo_portador_codigos WHERE origen = 'kofi' AND canjeado_por IS NULL AND caduca > ? ORDER BY creado LIMIT 20", [ahora()]);
    if (!filas.length) return i.reply({ content: 'No hay códigos de Ko-fi sin canjear.', ...efimero });
    return i.reply({ embeds: [embed().setTitle('Códigos de Ko-fi sin canjear').setDescription(
      filas.map((f) => `\`${f.codigo}\` · ${f.dias} días · ${recortar(f.nota, 80)} · caduca <t:${f.caduca}:d>`).join('\n'))], ...efimero });
  }

  // ── Repasos ─────────────────────────────────────────────────────────────────────────────────────────────────
  let miembros = null;
  // Todos los miembros por REST (de 1000 en 1000): vale también en probar.js, que no abre sesión con Discord.
  async function todos() {
    const lista = new Map();
    let despues;
    for (;;) {
      const tanda = await guild.members.list({ limit: 1000, ...(despues ? { after: despues } : {}) });
      for (const [id, m] of tanda) lista.set(id, m);
      if (tanda.size < 1000) break;
      despues = tanda.lastKey();
    }
    miembros = lista;
    return lista;
  }

  async function avisarSinVinculo(b, m) {
    const clave = `portador_dm:${m.id}`;
    const ya = Number(await kv(b, clave).catch(() => 0)) || 0;
    if (ahora() - ya < 7 * DIA) return;
    await kv(b, clave, ahora());
    const enviado = await m.send({ embeds: [embed().setTitle('Portador de Luz: falta vincular tu cuenta').setDescription([
      'Gracias por apoyar a Valdren en Patreon. Para que los días de **Portador de Luz** lleguen a tu cuenta del juego, vincúlala:',
      '1. Escribe **/vincular** en el servidor de Discord de Valdren.',
      '2. Entra al juego y escribe en el chat el `!discord CÓDIGO` que te da.',
      'En unos minutos tendrás los días y el rol. Si tienes dudas, abre un ticket en #abrir-ticket.',
    ].join('\n'))] }).then(() => true, (e) => { console.error('[portador] DM', m.id, e.message); return false; });
    await registrar(`💡 ${m.user.username} tiene el rol de Patreon pero no ha vinculado su cuenta: ${enviado ? 'le escribí cómo hacerlo' : 'NO pude escribirle (DM cerrados); avísale tú'}.`);
  }

  async function repasoPatreon() {
    const roles = (P.rolesPatreon || []).filter(Boolean);
    if (!roles.length) return;
    const b = await bdONada();
    if (!b) return;
    for (const m of (await todos()).values()) {
      if (m.user.bot || !roles.some((r) => m.roles.cache.has(r))) continue;
      const [[v]] = await b.query('SELECT account_id FROM otmmo_discord_vinculos WHERE discord_id = ?', [m.id]);
      if (!v) { await avisarSinVinculo(b, m); continue; }
      const [[u]] = await b.query("SELECT MAX(fecha) f FROM otmmo_portador WHERE origen = 'patreon' AND referencia LIKE ?", [`${m.id}:%`]);
      // Un abono cada 30 días mientras tenga el rol (1 h de margen: se encadena sin hueco sobre el lastday anterior).
      if (u.f && ahora() - u.f < DIAS_PAGO * DIA - 3600) continue;
      if (await sumarDias(b, v.account_id, DIAS_PAGO, 'patreon', `${m.id}:${yyyymmdd(ahora())}`, `Patreon · ${m.user.username}`)) {
        await registrar(`✨ Patreon: +${DIAS_PAGO} días de Portador de Luz a la cuenta vinculada de ${m.user.username}`);
      }
    }
  }

  async function repasoRol() {
    const r = rol(ROL);
    if (!P.sincronizarRol || !r) return;
    const b = await bdONada();
    if (!b) return;
    const [filas] = await b.query(`SELECT v.discord_id FROM otmmo_discord_vinculos v JOIN accounts a ON a.id = v.account_id WHERE ${ES_PORTADOR('a')}`);
    const deben = new Set(filas.map((f) => f.discord_id));
    for (const m of (miembros || await todos()).values()) {
      const tiene = m.roles.cache.has(r.id);
      if (deben.has(m.id) && !tiene) {
        await m.roles.add(r, 'Portador de Luz en el juego');
        await m.send({ embeds: [embed().setTitle('Ya eres Portador de Luz').setDescription('Gracias por apoyar a Valdren. Tu cuenta ya tiene sus ventajas: 5 personajes y +10 % de experiencia las 2 primeras horas de cada día para ti y tu grupo.')] }).catch(() => {});
      } else if (!deben.has(m.id) && tiene && !m.user.bot) {
        await m.roles.remove(r, 'Sin Portador de Luz en el juego');
      }
    }
  }

  // Pagos de Ko-fi registrados por cuentas.py → aviso al staff (el código, si no había cuenta con ese email).
  async function avisosKofi() {
    const b = await bdONada();
    if (!b) return;
    const ultimo = await kv(b, 'portador_kofi_ultimo');
    if (ultimo === null) { const [[m]] = await b.query("SELECT COALESCE(MAX(id), 0) id FROM otmmo_portador WHERE origen = 'kofi'"); await kv(b, 'portador_kofi_ultimo', m.id); return; }
    const [filas] = await b.query("SELECT id, account_id, referencia, dias, detalle FROM otmmo_portador WHERE origen = 'kofi' AND id > ? ORDER BY id LIMIT 20", [Number(ultimo)]);
    for (const f of filas) {
      const [[c]] = await b.query("SELECT codigo, dias, caduca FROM otmmo_portador_codigos WHERE origen = 'kofi' AND referencia = ?", [f.referencia]);
      let texto;
      if (c) {
        texto = `☕ **Ko-fi sin cuenta**: ${recortar(f.detalle, 160)}\nCódigo **\`${c.codigo}\`** (${c.dias} días, caduca <t:${c.caduca}:d>). Mándaselo al email del pago; se canjea en «Mi cuenta» de la web. /portador pendientes los lista.`;
        await b.query('UPDATE otmmo_portador_codigos SET avisado = 1 WHERE codigo = ?', [c.codigo]);
      } else if (f.account_id) {
        const [[p]] = await b.query('SELECT name FROM players WHERE account_id = ? AND deletion = 0 ORDER BY level DESC LIMIT 1', [f.account_id]);
        texto = `☕ Ko-fi: +${f.dias} días de Portador de Luz a la cuenta ${f.account_id}${p ? ` (${p.name})` : ''}.`;
      } else {
        texto = `⚠️ **Ko-fi para revisar** (no sumó días): ${recortar(f.detalle, 200)}. Si corresponde, dale los días con /portador dar.`;
      }
      await registrar(texto);
      await kv(b, 'portador_kofi_ultimo', f.id);
    }
  }

  return {
    nombre: 'portador',
    comandos: COMANDOS,
    comando: { portador: comando },
    exporta: { sumarDiasPortador: async (...a) => sumarDias(await bd(), ...a) },
    async arrancar() {
      cada(P.CADA_MS, async () => { await repasoPatreon(); await repasoRol(); miembros = null; });
      cada(60_000, avisosKofi);
      await avisosKofi().catch(() => {});
    },
    parar() { temporizadores.forEach(clearInterval); },
    pruebas: {
      patreon: async () => { await repasoPatreon(); miembros = null; return 'ok'; },
      rol: async () => { await repasoRol(); miembros = null; return 'ok'; },
      kofi: async () => { await avisosKofi(); return 'ok'; },
      sumar: async (cuenta, dias, ref) => sumarDias(await bd(), Number(cuenta), Number(dias), 'staff', ref || `prueba:${Date.now()}`, 'prueba'),
    },
  };
};
module.exports.sumarDias = sumarDias;
