// Conexión con el juego (fase 3):
//   · #estado-del-servidor: UN mensaje que se edita cada minuto (en línea o caído, jugadores por el protocolo de estado
//     del puerto 7173, récord, versión del cliente del manifiesto, enlaces para jugar y descargar).
//   · /jugador: ficha pública de un personaje (solo lectura, con el filtro de la web).
//   · /vincular y /desvincular: código de un solo uso que el jugador canjea en el juego con «!discord CÓDIGO»
//     (server/scripts/discord/discord.lua). Con la cuenta vinculada, rol de la clase de su personaje de más nivel.
//   · #crónicas: lee la cola otmmo_discord_cronicas que llena el juego (primer nivel 100 de cada clase, jefes de mundo,
//     primera vez que se completa cada dungeon o heroica).
//   · #capturas: las fotos del juego que el staff aprueba en el panel (cola otmmo_discord_cronicas, tipo «foto»).
//   · #avisos: los anuncios del servidor (banner del juego) que emite server/scripts/anuncios.lua (cola
//     otmmo_discord_anuncios), con quién lo mandó y a qué hora.
// Lo que necesita BD lo dice y no hace nada sin ella. Interruptores en ajustes.js.
const net = require('node:net');
const { SlashCommandBuilder, ActionRowBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
const ajustes = require('./ajustes');
const { filtroPublico, filtroClasificacion, kv } = require('./bd');
const { CLASES } = require('./plantilla');
const { efimero, embed, ahora, recortar, verDuracion } = require('./util');

const CLASE = { 1: 'Hechicero', 2: 'Druida', 3: 'Cazador', 4: 'Guardián', 5: 'Hechicero', 6: 'Druida', 7: 'Cazador',
  8: 'Guardián', 11: 'Brujo', 12: 'Bardo', 13: 'Gunslinger' };
const VOCACIONES_DE = (clase) => Object.entries(CLASE).filter(([, c]) => c === clase).map(([v]) => Number(v));
const TITULO_ESTADO = 'Estado de Valdren';
const ALFABETO = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // sin 0/O ni 1/I

const COMANDOS = [
  new SlashCommandBuilder().setName('jugador').setDescription('Ficha pública de un personaje de Valdren')
    .addStringOption((o) => o.setName('nombre').setDescription('Nombre del personaje').setRequired(true).setMaxLength(40).setAutocomplete(true)),
  new SlashCommandBuilder().setName('vincular').setDescription('Vincula tu cuenta del juego con Discord (te da el rol de tu clase)'),
  new SlashCommandBuilder().setName('desvincular').setDescription('Quita el vínculo entre tu cuenta del juego y Discord'),
];

// «info» del protocolo de estado de Canary (como scripts/jugadores-en-linea.sh). null si no responde.
function consultarJuego(host = ajustes.JUEGO_HOST, puerto = ajustes.JUEGO_PUERTO_ESTADO) {
  return new Promise((ok) => {
    let datos = Buffer.alloc(0);
    let hecho = false;
    const fin = (v) => { if (!hecho) { hecho = true; s.destroy(); ok(v); } };
    const s = net.connect({ host, port: puerto });
    s.setTimeout(5000, () => fin(null));
    s.on('connect', () => s.write(Buffer.from([0x06, 0x00, 0xff, 0xff, ...Buffer.from('info')])));
    s.on('data', (c) => { datos = Buffer.concat([datos, c]); });
    s.on('error', () => fin(null));
    s.on('close', () => {
      const t = datos.toString('latin1');
      const m = /<players\b[^>]*\bonline="(\d+)"/.exec(t);
      if (!m) return fin(null);
      const up = /<serverinfo\b[^>]*\buptime="(\d+)"/.exec(t);
      const pico = /<players\b[^>]*\bpeak="(\d+)"/.exec(t);
      fin({ jugadores: Number(m[1]), pico: pico ? Number(pico[1]) : 0, uptime: up ? Number(up[1]) : null });
    });
  });
}

module.exports = function juego(ctx) {
  const { guild, rol, canal, registrar } = ctx;
  const temporizadores = [];
  const cada = (ms, fn) => { const t = setInterval(() => fn().catch((e) => console.error('[juego]', e.message)), ms); temporizadores.push(t); };

  async function bdONada() { return ctx.bd().catch((e) => { console.error('[juego] BD:', e.message); return null; }); }
  async function bd() {
    const b = await bdONada();
    if (!b) throw Object.assign(new Error('sin BD'), { aviso: 'Ahora mismo no puedo leer los datos del juego. Inténtalo en un rato.' });
    return b;
  }

  // ── Estado del servidor ─────────────────────────────────────────────────────────────────────────────────────
  const est = { fallos: 0, caidoDesde: null, enLinea: null, manifiesto: null, manifiestoEn: 0, record: null, mensaje: null };

  async function leerManifiesto() {
    if (Date.now() - est.manifiestoEn < ajustes.MANIFIESTO_CADA_MS && est.manifiesto) return est.manifiesto;
    try {
      const r = await fetch(ajustes.MANIFIESTO, { signal: AbortSignal.timeout(8000) });
      const j = await r.json();
      if (j.client_version) est.manifiesto = { version: j.client_version, fecha: j.released_at ? Math.floor(Date.parse(j.released_at) / 1000) : null };
      est.manifiestoEn = Date.now();
    } catch (e) { console.error('[juego] manifiesto:', e.message); }
    return est.manifiesto;
  }

  async function leerRecord(b) {
    if (est.record) return est.record;
    const v = b ? await kv(b, 'record_jugadores').catch(() => null) : null;
    est.record = v ? JSON.parse(v) : { n: 0, fecha: 0 };
    return est.record;
  }

  function vistaEstado(info, record, manifiesto) {
    const e = embed().setTitle(TITULO_ESTADO).setTimestamp();
    if (info) {
      e.setDescription('🟢 **En línea**');
      e.addFields(
        { name: 'Jugadores conectados', value: String(info.jugadores), inline: true },
        { name: 'Récord', value: record.n ? `${record.n} (<t:${record.fecha}:d>)` : String(info.jugadores), inline: true },
      );
      if (info.uptime != null) e.addFields({ name: 'Encendido desde hace', value: verDuracion(info.uptime), inline: true });
    } else {
      e.setDescription(`🔴 **Sin conexión**${est.caidoDesde ? ` desde <t:${est.caidoDesde}:R>` : ''}\nVuelve a mirar en unos minutos.`);
      if (record.n) e.addFields({ name: 'Récord', value: `${record.n} (<t:${record.fecha}:d>)`, inline: true });
    }
    if (manifiesto) e.addFields({ name: 'Versión del cliente', value: `${manifiesto.version}${manifiesto.fecha ? ` (<t:${manifiesto.fecha}:d>)` : ''}`, inline: true });
    e.setFooter({ text: 'Se actualiza cada minuto' });
    const botones = new ActionRowBuilder().addComponents(
      new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Jugar en el navegador').setEmoji('🎮').setURL(ajustes.JUGAR),
      new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Descargar para Windows').setEmoji('⬇️').setURL(ajustes.DESCARGAR),
      new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Web').setURL(ajustes.WEB),
    );
    return { embeds: [e], components: [botones], allowedMentions: { parse: [] } };
  }

  async function mensajeEstado(ch, b) {
    if (est.mensaje) return est.mensaje;
    const id = b ? await kv(b, 'estado_mensaje').catch(() => null) : null;
    let m = id ? await ch.messages.fetch(id).catch(() => null) : null;
    if (!m) {
      const ultimos = await ch.messages.fetch({ limit: 20 });
      m = ultimos.find((x) => x.author.id === ctx.client.user.id && x.embeds[0]?.title === TITULO_ESTADO) || null;
    }
    est.mensaje = m;
    return m;
  }

  async function actualizarEstado() {
    const ch = canal('estado-del-servidor');
    if (!ch) return;
    const b = await bdONada();
    const info = await consultarJuego();
    // Una consulta fallida suelta no lo da por caído: hacen falta dos seguidas.
    if (info) est.fallos = 0; else est.fallos++;
    const enLinea = info ? true : est.fallos >= 2 ? false : est.enLinea;
    if (enLinea === false && !est.caidoDesde) est.caidoDesde = ahora() - 60;
    if (enLinea) est.caidoDesde = null;
    if (est.enLinea !== null && enLinea !== null && enLinea !== est.enLinea) {
      await registrar(enLinea ? '🟢 El servidor del juego vuelve a responder.' : '🔴 El servidor del juego no responde (dos consultas seguidas).');
    }
    if (enLinea !== null) est.enLinea = enLinea;
    const record = await leerRecord(b);
    // el pico es el máximo desde que arrancó el servidor (el bot pudo estar apagado en ese momento)
    const maximo = info ? Math.max(info.jugadores, info.pico) : 0;
    if (maximo > record.n) {
      Object.assign(record, { n: maximo, fecha: ahora() });
      if (b) await kv(b, 'record_jugadores', JSON.stringify(record)).catch(() => {});
    }
    if (est.enLinea === null) return; // primer fallo tras arrancar: se espera a la siguiente
    const vista = vistaEstado(est.enLinea ? info : null, record, await leerManifiesto());
    let m = await mensajeEstado(ch, b);
    if (m) m = await m.edit(vista).catch((e) => { if (e.code === 10008) return null; throw e; });
    if (!m) {
      m = await ch.send(vista);
      if (b) await kv(b, 'estado_mensaje', m.id).catch(() => {});
    }
    est.mensaje = m;
  }

  // ── /jugador ────────────────────────────────────────────────────────────────────────────────────────────────
  async function jugador(i) {
    const nombre = i.options.getString('nombre', true).trim();
    const b = await bd();
    await i.deferReply();
    const [[p]] = await b.query(
      `SELECT p.id, p.name, p.level, p.vocation, p.lastlogin, p.created, (o.player_id IS NOT NULL) AS en_linea
         FROM players p LEFT JOIN players_online o ON o.player_id = p.id
        WHERE ${filtroPublico('p')} AND p.name = ? LIMIT 1`, [nombre]);
    if (!p) return i.editReply({ content: `No hay ningún personaje público que se llame «${recortar(nombre, 40)}».`, allowedMentions: { parse: [] } });
    const [[g]] = await b.query(
      `SELECT g.name AS gremio, COALESCE(NULLIF(x.nombre, ''), r.name) AS rango FROM guild_membership m
         JOIN guilds g ON g.id = m.guild_id JOIN guild_ranks r ON r.id = m.rank_id
         LEFT JOIN otmmo_gremio_rangos x ON x.rank_id = r.id WHERE m.player_id = ?`, [p.id]).catch(() =>
      b.query('SELECT g.name AS gremio, r.name AS rango FROM guild_membership m JOIN guilds g ON g.id = m.guild_id JOIN guild_ranks r ON r.id = m.rank_id WHERE m.player_id = ?', [p.id]));
    const web = `${ajustes.WEB}/personajes/${encodeURIComponent(p.name)}`;
    const e = embed().setTitle(p.name).setURL(web)
      .setDescription(`${CLASE[p.vocation] || 'Sin clase'} de nivel **${p.level}**`)
      .addFields(
        { name: 'Gremio', value: g ? `${g.rango} de [${g.gremio}](${ajustes.WEB}/gremios/${encodeURIComponent(g.gremio)})` : 'Ninguno', inline: true },
        { name: 'Última conexión', value: p.en_linea ? '🟢 En línea ahora' : p.lastlogin ? `<t:${p.lastlogin}:R>` : 'Nunca', inline: true },
      )
      .setFooter({ text: 'Ficha completa en la web' });
    await i.editReply({ embeds: [e], allowedMentions: { parse: [] } });
  }

  async function autocompletarJugador(i) {
    const b = await bdONada();
    if (!b) return i.respond([]);
    const t = String(i.options.getFocused() || '').replace(/[\\%_]/g, (c) => '\\' + c);
    const [filas] = await b.query(`SELECT p.name, p.level FROM players p WHERE ${filtroPublico('p')} AND p.name LIKE ? ORDER BY p.level DESC, p.name LIMIT 25`, [`${t}%`]);
    await i.respond(filas.map((f) => ({ name: `${f.name} (nivel ${f.level})`, value: f.name })));
  }

  // ── Vincular ────────────────────────────────────────────────────────────────────────────────────────────────
  // Encendido: FARO_VINCULAR=1 lo fuerza, =0 lo apaga; sin la variable, lo enciende el juego al arrancar con
  // Discord.ACTIVO (deja «juego_discord» en otmmo_discord_kv).
  async function vincularActivo(b) {
    if (ajustes.VINCULAR === true) return true;
    if (ajustes.VINCULAR === false) return false;
    return !!(b && await kv(b, 'juego_discord').catch(() => null));
  }

  // Personaje principal (el de más nivel, público) de la cuenta vinculada a este usuario. null si no hay vínculo.
  async function principal(b, discordId) {
    const [[v]] = await b.query('SELECT account_id FROM otmmo_discord_vinculos WHERE discord_id = ?', [discordId]);
    if (!v) return null;
    const [[p]] = await b.query(`SELECT p.id, p.name, p.level, p.vocation FROM players p WHERE p.account_id = ? AND ${filtroPublico('p')}
      ORDER BY p.level DESC, p.experience DESC LIMIT 1`, [v.account_id]);
    return { cuenta: v.account_id, pj: p || null };
  }

  async function vincular(i) {
    const b = await bd();
    if (!(await vincularActivo(b))) {
      return i.reply({ content: 'La vinculación con el juego llega con la próxima actualización del servidor. ¡Muy pronto!', ...efimero });
    }
    const ya = await principal(b, i.user.id);
    const codigo = Array.from({ length: 6 }, () => ALFABETO[Math.floor(Math.random() * ALFABETO.length)]).join('');
    const expira = ahora() + ajustes.CODIGO_MINUTOS * 60;
    await b.query('DELETE FROM otmmo_discord_codigos WHERE discord_id = ? OR expira < ?', [i.user.id, ahora()]);
    await b.query('INSERT INTO otmmo_discord_codigos (codigo, discord_id, expira) VALUES (?, ?, ?)', [codigo, i.user.id, expira]);
    const e = embed().setTitle('Vincular tu cuenta de Valdren')
      .setDescription([
        `Entra al juego con el personaje que quieras y escribe en el chat:`,
        `## \`!discord ${codigo}\``,
        `El código sirve una sola vez y caduca <t:${expira}:R>.`,
        '',
        'Al vincular recibirás el rol de la clase de tu personaje de más nivel. Puedes quitarlo cuando quieras con /desvincular.',
        ...(ya ? ['', `Ahora mismo ya tienes una cuenta vinculada${ya.pj ? ` (personaje principal: **${ya.pj.name}**)` : ''}: si usas el código, se cambia por la nueva.`] : []),
      ].join('\n'));
    await i.reply({ embeds: [e], ...efimero });
  }

  async function desvincular(i) {
    const b = await bd();
    const [r] = await b.query('DELETE FROM otmmo_discord_vinculos WHERE discord_id = ?', [i.user.id]);
    await b.query('DELETE FROM otmmo_discord_codigos WHERE discord_id = ?', [i.user.id]);
    if (!r.affectedRows) return i.reply({ content: 'No tienes ninguna cuenta del juego vinculada.', ...efimero });
    vistos.delete(i.user.id);
    await i.reply({ content: 'Listo: tu cuenta del juego ya no está vinculada. Tu rol de clase se queda; puedes cambiarlo en #elige-tus-roles.', ...efimero });
    await registrar(`🔗 ${i.user.username} desvinculó su cuenta del juego`);
  }

  // Roles de las cuentas vinculadas: clase del personaje de más nivel (y, si se encienden, nivel y gremio).
  const vistos = new Map(); // discord_id → última clase puesta (no tocar roles en cada repaso si no cambió nada)
  async function rolesDe(b, discordId, avisar) {
    const member = await guild.members.fetch(discordId).catch(() => null);
    if (!member) return;
    const pri = await principal(b, discordId);
    if (!pri?.pj) return;
    const clase = CLASE[pri.pj.vocation];
    const r = clase && rol(clase);
    if (r && vistos.get(discordId) !== clase) {
      const otras = CLASES.map((c) => rol(c.nombre)).filter((x) => x && x.id !== r.id && member.roles.cache.has(x.id));
      if (otras.length) await member.roles.remove(otras, 'Cuenta vinculada: clase del personaje principal');
      if (!member.roles.cache.has(r.id)) await member.roles.add(r, 'Cuenta vinculada: clase del personaje principal');
      vistos.set(discordId, clase);
    }
    if (ajustes.ROLES_POR_NIVEL.activo) {
      for (const t of ajustes.ROLES_POR_NIVEL.tramos) {
        const rt = rol(t.rol);
        if (rt && pri.pj.level >= t.nivel && !member.roles.cache.has(rt.id)) await member.roles.add(rt, `Nivel ${t.nivel} en el juego`);
      }
    }
    if (ajustes.ROLES_POR_GREMIO.activo) {
      const [[g]] = await b.query('SELECT g.name FROM guild_membership m JOIN guilds g ON g.id = m.guild_id WHERE m.player_id = ?', [pri.pj.id]);
      const pref = ajustes.ROLES_POR_GREMIO.prefijo;
      const quiero = g ? rol(pref + g.name) : null;
      const sobran = member.roles.cache.filter((x) => x.name.startsWith(pref) && x.id !== quiero?.id);
      if (sobran.size) await member.roles.remove([...sobran.values()], 'Ya no está en ese gremio');
      if (quiero && !member.roles.cache.has(quiero.id)) await member.roles.add(quiero, 'Gremio del juego');
    }
    if (avisar) {
      await registrar(`🔗 ${member.user.username} vinculó su cuenta del juego (principal: ${pri.pj.name}, ${clase || 'sin clase'} ${pri.pj.level})`);
      await member.send({ embeds: [embed().setTitle('Cuenta vinculada')
        .setDescription(`Tu cuenta de Valdren ya está unida a Discord. Personaje principal: **${pri.pj.name}**${clase ? `, ${clase} de nivel ${pri.pj.level}: tienes el rol **${clase}**` : ''}.`)] }).catch(() => {});
    }
  }

  let ultimoVinculo = null;
  async function vinculosNuevos() {
    const b = await bdONada();
    if (!b) return;
    if (ultimoVinculo === null) { const [[m]] = await b.query('SELECT COALESCE(MAX(fecha), 0) f FROM otmmo_discord_vinculos'); ultimoVinculo = m.f; return; }
    const [filas] = await b.query('SELECT discord_id, fecha FROM otmmo_discord_vinculos WHERE fecha > ? ORDER BY fecha', [ultimoVinculo]);
    for (const f of filas) { ultimoVinculo = Math.max(ultimoVinculo, f.fecha); vistos.delete(f.discord_id); await rolesDe(b, f.discord_id, true); }
  }

  // Rol Tester → otmmo_testers (origen «rol»). Las altas del panel (origen «panel») no se tocan.
  async function repasoTesters() {
    const b = await bdONada();
    const r = b && guild.roles.cache.get(ajustes.ROL_TESTER);
    if (!r) return;
    await guild.members.fetch();
    const ahora = Math.floor(Date.now() / 1000);
    const ids = [...r.members.keys()];
    for (const [id, m] of r.members) {
      await b.query("INSERT INTO otmmo_testers (discord_id, origen, nombre, alta) VALUES (?, 'rol', ?, ?) ON DUPLICATE KEY UPDATE nombre = VALUES(nombre)", [id, m.user.username.slice(0, 64), ahora]);
    }
    if (ids.length) await b.query("DELETE FROM otmmo_testers WHERE origen = 'rol' AND discord_id NOT IN (?)", [ids]);
    else await b.query("DELETE FROM otmmo_testers WHERE origen = 'rol'");
  }

  async function repasoRoles() {
    const b = await bdONada();
    if (!b) return;
    const [filas] = await b.query('SELECT discord_id FROM otmmo_discord_vinculos');
    for (const f of filas) await rolesDe(b, f.discord_id, false).catch((e) => console.error('[juego] roles', f.discord_id, e.message));
  }

  async function claseVinculada(discordId) {
    const b = await bdONada();
    if (!b) return null;
    const pri = await principal(b, discordId);
    return pri?.pj ? CLASE[pri.pj.vocation] || null : null;
  }

  // ── Crónicas ────────────────────────────────────────────────────────────────────────────────────────────────
  const esPrueba = (n) => ajustes.EXCLUIR_NOMBRES.includes(n)
    || ajustes.EXCLUIR_PATRONES.some((p) => new RegExp('^' + p.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*') + '$', 'i').test(n));
  // Además de los nombres de prueba, fuera los personajes que no son públicos (staff, ocultos, borrados).
  async function publicos(b, nombres) {
    const lista = nombres.filter((n) => n && !esPrueba(n));
    if (!lista.length) return [];
    const [filas] = await b.query(`SELECT p.name FROM players p WHERE ${filtroClasificacion('p')} AND p.name IN (?)`, [lista]);
    const si = new Set(filas.map((f) => f.name));
    return lista.filter((n) => si.has(n));
  }

  // La primera vez que se encienden, lo que ya había pasado cuenta como «ya anunciado».
  async function sembrar(b) {
    if (await kv(b, 'cronicas_sembrado')) return;
    for (const c of CLASES) {
      const [[x]] = await b.query(`SELECT COUNT(*) n FROM players p WHERE ${filtroClasificacion('p')} AND p.level >= 100 AND p.vocation IN (?)`, [VOCACIONES_DE(c.nombre)]);
      if (x.n) await b.query('INSERT IGNORE INTO otmmo_discord_primeros (clave, fecha) VALUES (?, ?)', [`nivel100:${c.nombre}`, ahora()]);
    }
    const [ds] = await b.query('SELECT DISTINCT dungeon FROM otmmo_dungeon_partidas').catch(() => [[]]);
    for (const d of ds) await b.query('INSERT IGNORE INTO otmmo_discord_primeros (clave, fecha) VALUES (?, ?)', [`dungeon:${d.dungeon}`, ahora()]);
    await kv(b, 'cronicas_sembrado', ahora());
    console.log(`[juego] crónicas: sembrados los «primeros» que ya existían (${ds.length} dungeons)`);
  }

  async function primero(b, clave) {
    const [r] = await b.query('INSERT IGNORE INTO otmmo_discord_primeros (clave, fecha) VALUES (?, ?)', [clave, ahora()]);
    return r.affectedRows === 1;
  }

  // Casas (server/scripts/casas/casas.lua): subasta abierta (primera puja), casa ganada y casa que vuelve a estar libre.
  async function cronicaCasa(b, f) {
    const [[c]] = await b.query('SELECT nombre, ciudad, alquiler, solo_portador FROM otmmo_casas WHERE id = ?', [Number(f.clave)]).catch(() => [[null]]);
    const nombre = c?.nombre || f.nombre || `casa ${f.clave}`;
    const url = `${ajustes.WEB}/casas/${encodeURIComponent(f.clave)}`;
    const datos = c ? ` · ${c.ciudad} · ${c.alquiler} de oro a la semana${c.solo_portador ? ' · solo Portadores de Luz' : ''}` : '';
    const e = embed().setURL(url).setThumbnail(`${ajustes.WEB}/templates/otmmo/casas/${encodeURIComponent(f.clave)}-fachada.webp`);
    if (f.tipo === 'casa_subasta') return e.setTitle(`Casa en subasta: ${nombre}`).setDescription(`Ya hay una primera puja: la subasta dura 3 días.${datos}`);
    if (f.tipo === 'casa_libre') return e.setTitle(`Casa libre: ${nombre}`).setDescription(`Vuelve a estar en alquiler: la primera puja abre la subasta.${datos}`);
    const gente = await publicos(b, [String(f.jugadores || '').trim()]);
    return e.setTitle(`Casa ganada: ${nombre}`).setDescription(`${gente.length ? `**${gente[0]}** se queda la casa` : 'La casa ya tiene dueño'}.${datos}`);
  }

  async function cronica(b, f) {
    if (String(f.tipo).startsWith('casa_')) return cronicaCasa(b, f);
    const gente = await publicos(b, String(f.jugadores || '').split(',').map((s) => s.trim()));
    if (!gente.length) return null; // solo personajes de prueba o del staff
    const nombres = gente.map((n) => `**${n}**`);
    const lista = nombres.length > 1 ? `${nombres.slice(0, -1).join(', ')} y ${nombres.at(-1)}` : nombres[0];
    if (f.tipo === 'nivel100') {
      if (!(await primero(b, `nivel100:${f.clave}`))) return null;
      return embed().setTitle(`Primer ${f.clave} de nivel 100`).setDescription(`${lista} es el primer ${f.clave} en llegar al nivel 100 en Valdren.`)
        .setURL(`${ajustes.WEB}/personajes/${encodeURIComponent(gente[0])}`);
    }
    if (f.tipo === 'jefe') {
      return embed().setTitle(`${f.nombre} ha caído`).setDescription(`El jefe de mundo **${f.nombre}** cae ante ${lista}.`);
    }
    if (f.tipo === 'dungeon') {
      if (!(await primero(b, `dungeon:${f.clave}`))) return null;
      const [[d]] = await b.query('SELECT nombre FROM otmmo_dungeon_estado WHERE id = ?', [f.clave]).catch(() => [[null]]);
      const nombre = d?.nombre || f.nombre || f.clave;
      const heroica = f.clave.endsWith('_heroica');
      return embed().setTitle(`Primera victoria: ${nombre}`)
        .setDescription(`${lista} ${gente.length > 1 ? 'son los primeros' : 'es el primero'} en completar ${heroica ? 'la heroica de ' : ''}**${nombre.replace(/ \(heroica\)$/, '')}**.`);
    }
    return null;
  }

  // Fotos (31-oct): el panel encola «foto» al aprobarla (tools/panel/lib/fotos.ts); se publica en #capturas con la imagen de
  // la galería de la web (galeria/imagen/ID.webp, solo sirve aprobadas). Si la foto se retiró entre medias, se descarta.
  async function cronicaFoto(b, f) {
    const [[x]] = await b.query('SELECT f.id, f.titulo, f.estado, p.name FROM otmmo_fotos f JOIN players p ON p.id = f.player_id WHERE f.id = ?', [Number(f.clave)])
      .catch(() => [[null]]);
    if (!x || x.estado !== 1) return null;
    const [publico] = await publicos(b, [x.name]);
    const url = `${ajustes.WEB}/galeria/${x.id}`;
    return embed().setTitle(x.titulo || 'Foto sin título').setURL(url)
      .setDescription(`Foto de ${publico ? `**${publico}**` : 'un aventurero'} en Valdren. [Vótala en la galería](${url}).`)
      .setImage(`${ajustes.WEB}/galeria/imagen/${x.id}.webp`)
      .setFooter({ text: 'Galería de Valdren · hecha en el juego con Ctrl+Mayús+S' });
  }

  async function leerFotos(b) {
    const ch = canal('capturas');
    if (!ch) return;
    const [filas] = await b.query("SELECT * FROM otmmo_discord_cronicas WHERE enviado = 0 AND tipo = 'foto' ORDER BY id LIMIT 10");
    for (const f of filas) {
      const e = await cronicaFoto(b, f);
      if (e) await ch.send({ embeds: [e.setTimestamp(f.fecha * 1000)], allowedMentions: { parse: [] } });
      await b.query('UPDATE otmmo_discord_cronicas SET enviado = ? WHERE id = ?', [e ? 1 : 2, f.id]);
    }
  }

  let sembrado = false;
  async function leerCronicas() {
    if (!ajustes.CRONICAS) return;
    const b = await bdONada();
    if (!b) return;
    await leerFotos(b).catch((e) => console.error('[juego] fotos:', e.message));
    const ch = canal('crónicas');
    if (!ch) return;
    if (!sembrado) { await sembrar(b); sembrado = true; }
    const [filas] = await b.query("SELECT * FROM otmmo_discord_cronicas WHERE enviado = 0 AND tipo <> 'foto' ORDER BY id LIMIT 20");
    for (const f of filas) {
      const e = await cronica(b, f);
      if (e) await ch.send({ embeds: [e.setTimestamp(f.fecha * 1000)], allowedMentions: { parse: [] } });
      await b.query('UPDATE otmmo_discord_cronicas SET enviado = ? WHERE id = ?', [e ? 1 : 2, f.id]); // 2 = descartada
    }
  }

  // Anuncios del servidor -> #avisos. Color por tipo (los del banner del juego: mantenimiento rojo, evento y celebración
  // oro, aviso gris). Pie: «Enviado por X · 21:02 (hora de Mazatlán)».
  const ANUNCIO = { aviso: ['Aviso', 0x9aa7ae], evento: ['Evento', 0xc1a16b], mantenimiento: ['Mantenimiento', 0xc94242],
    celebracion: ['Celebración', 0xc1a16b] };
  const horaMx = (seg, conDia = false) => new Date(seg * 1000).toLocaleString('es-MX', { timeZone: ajustes.ANUNCIOS.zona,
    ...(conDia ? { day: 'numeric', month: 'long' } : {}), hour: '2-digit', minute: '2-digit', hourCycle: 'h23' });
  async function leerAnuncios() {
    if (!ajustes.ANUNCIOS?.activo) return;
    const b = await bdONada();
    if (!b) return;
    const ch = canal(ajustes.ANUNCIOS.canal);
    if (!ch) {
      await b.query('UPDATE otmmo_discord_anuncios SET enviado = 2 WHERE enviado = 0 AND fecha < ?', [ahora() - 3600]).catch(() => {});
      return;
    }
    const [filas] = await b.query('SELECT * FROM otmmo_discord_anuncios WHERE enviado = 0 ORDER BY id LIMIT 10');
    for (const f of filas) {
      const [etiqueta, color] = ANUNCIO[f.tipo] || ANUNCIO.aviso;
      const viejo = f.fecha < ahora() - 3600;
      if (!viejo) {
        const lineas = [f.texto].filter(Boolean);
        if (f.fin) lineas.push(`**Reinicio a las ${horaMx(f.fin)}** (hora de Mazatlán).`);
        const extra = [f.destino, f.repite].filter(Boolean).join(' · ');
        if (extra) lineas.push(`-# ${extra}`);
        const e = embed().setColor(color).setAuthor({ name: etiqueta }).setTitle(recortar(f.titulo, 256))
          .setDescription(lineas.join('\n') || null)
          .setFooter({ text: `Enviado por ${recortar(f.por || 'el equipo', 80)} · ${horaMx(f.fecha, true)} (hora de Mazatlán)` })
          .setTimestamp(f.fecha * 1000);
        await ch.send({ embeds: [e], allowedMentions: { parse: [] } });
      }
      await b.query('UPDATE otmmo_discord_anuncios SET enviado = ? WHERE id = ?', [viejo ? 2 : 1, f.id]);
    }
  }

  return {
    nombre: 'juego',
    comandos: COMANDOS,
    comando: { jugador, vincular, desvincular },
    autocompletar: { jugador: autocompletarJugador },
    exporta: { claseVinculada },
    async arrancar() {
      await actualizarEstado().catch((e) => console.error('[juego] estado:', e.message));
      cada(ajustes.ESTADO_CADA_MS, actualizarEstado);
      cada(ajustes.CRONICAS_CADA_MS, leerCronicas);
      cada(ajustes.ANUNCIOS.CADA_MS, leerAnuncios);
      cada(ajustes.VINCULOS_CADA_MS, vinculosNuevos);
      cada(ajustes.ROLES_CADA_MS, repasoRoles);
      cada(ajustes.ROLES_CADA_MS, repasoTesters);
      // Al dar o quitar el rol Tester en Discord, la lista se pone al día al momento (antes esperaba al repaso de 5 min).
      ctx.client.on('guildMemberUpdate', (antes, ahora) => {
        if (antes.roles.cache.has(ajustes.ROL_TESTER) !== ahora.roles.cache.has(ajustes.ROL_TESTER)) repasoTesters().catch((e) => console.error('[juego] testers', e.message));
      });
      await repasoTesters().catch((e) => console.error('[juego] testers', e.message));
      await vinculosNuevos().catch(() => {});
    },
    parar() { temporizadores.forEach(clearInterval); },
    pruebas: { vinculo: async (id) => { await rolesDe(await bd(), id, true); return claseVinculada(id); }, estado: actualizarEstado, estadoDosVeces: async () => { await actualizarEstado(); await actualizarEstado(); }, consultar: () => consultarJuego().then(JSON.stringify), cronicas: leerCronicas, anuncios: leerAnuncios, fotos: async () => leerFotos(await bd()), vinculos: vinculosNuevos, roles: repasoRoles },
  };
};
module.exports.consultarJuego = consultarJuego;
