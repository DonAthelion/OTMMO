// Moderación (fase 2): /aviso, /silenciar, /expulsar, /banear, /historial y el aviso anti-raid.
// Cada acción queda en otmmo_discord_moderacion y en #registro-moderación (embed: quién, a quién, motivo, duración);
// al afectado se le manda un DM cuando se puede (antes de expulsar o banear, que después ya no comparte servidor).
// Las reglas de AutoMod son nativas de Discord (automod.js, las aplica construir.js) y alertan solas en #registro-moderación.
const { SlashCommandBuilder, PermissionFlagsBits: P } = require('discord.js');
const ajustes = require('./ajustes');
const { efimero, embed, ahora, recortar, leerDuracion, verDuracion } = require('./util');

const MAX_SILENCIO = 28 * 86400; // tope de Discord para un timeout
const TIPOS = {
  aviso: { titulo: 'Advertencia', emoji: '⚠️', dm: 'Has recibido una **advertencia**' },
  silencio: { titulo: 'Silencio', emoji: '🔇', dm: 'Te han **silenciado**' },
  fin_silencio: { titulo: 'Fin del silencio', emoji: '🔈', dm: 'Ya puedes volver a escribir' },
  expulsion: { titulo: 'Expulsión', emoji: '👢', dm: 'Te han **expulsado**' },
  baneo: { titulo: 'Baneo', emoji: '⛔', dm: 'Te han **baneado**' },
};

const motivo = (o) => o.setName('motivo').setDescription('Por qué (lo verá el afectado)').setRequired(true).setMaxLength(400);
const usuario = (o) => o.setName('usuario').setDescription('A quién').setRequired(true);
// Solo staff: se ocultan a quien no tenga «Aislar temporalmente» (Guardián del Faro y superiores) y se revisa al usarlos.
const deStaff = (b) => b.setDefaultMemberPermissions(P.ModerateMembers);

const COMANDOS = [
  deStaff(new SlashCommandBuilder().setName('aviso').setDescription('Advertencia registrada (con DM al usuario)')
    .addUserOption(usuario).addStringOption(motivo)),
  deStaff(new SlashCommandBuilder().setName('silenciar').setDescription('Silencia (timeout) a un usuario un tiempo')
    .addUserOption(usuario)
    .addStringOption((o) => o.setName('duracion').setDescription('10m, 2h, 1d, 1h30m… (máx. 28d). 0 quita el silencio').setRequired(true).setMaxLength(12))
    .addStringOption(motivo)),
  deStaff(new SlashCommandBuilder().setName('expulsar').setDescription('Expulsa a un usuario del servidor (puede volver a entrar)')
    .addUserOption(usuario).addStringOption(motivo)),
  deStaff(new SlashCommandBuilder().setName('banear').setDescription('Banea a un usuario del servidor')
    .addUserOption(usuario).addStringOption(motivo)
    .addIntegerOption((o) => o.setName('borrar_mensajes').setDescription('Borrar sus mensajes recientes')
      .addChoices({ name: 'No borrar', value: 0 }, { name: 'Última hora', value: 3600 }, { name: 'Último día', value: 86400 }, { name: 'Últimos 7 días', value: 604800 }))),
  deStaff(new SlashCommandBuilder().setName('historial').setDescription('Sanciones registradas de un usuario')
    .addUserOption(usuario)),
];

module.exports = function moderacion(ctx) {
  const { guild, rol, canal, registrar, esStaff } = ctx;

  async function bd() {
    const b = await ctx.bd();
    if (!b) throw Object.assign(new Error('sin BD'), { aviso: 'El registro de sanciones no está disponible (sin base de datos).' });
    return b;
  }

  // ¿Puede el staff «actor» sancionar a «objetivo»? Devuelve el texto del problema o null.
  function problema(actor, objetivo, accion) {
    if (!objetivo) return 'Ese usuario no está en el servidor.';
    if (ctx.simulacro) return null; // probar.js --simulacro: el servidor casi no tiene miembros que no sean staff
    if (objetivo.id === actor.id) return 'No puedes sancionarte a ti mismo.';
    if (objetivo.user.bot) return 'No se sanciona a los bots.';
    if (objetivo.id === guild.ownerId) return 'No se puede sancionar al dueño del servidor.';
    if (esStaff(objetivo)) return 'No se sanciona a miembros del staff con el bot: háblalo en #staff.';
    if (actor.id !== guild.ownerId && objetivo.roles.highest.comparePositionTo(actor.roles.highest) >= 0) return 'Tiene un rol igual o superior al tuyo.';
    if (accion === 'silencio' && !objetivo.moderatable) return 'El bot no puede silenciar a ese usuario (jerarquía de roles).';
    if (accion === 'expulsion' && !objetivo.kickable) return 'El bot no puede expulsar a ese usuario (jerarquía de roles).';
    if (accion === 'baneo' && !objetivo.bannable) return 'El bot no puede banear a ese usuario (jerarquía de roles).';
    return null;
  }

  async function dm(user, tipo, texto, duracion) {
    const t = TIPOS[tipo];
    const e = embed().setTitle(`${ctx.simulacro ? '(Prueba, no es real) ' : ''}${t.emoji} ${t.titulo} en ${guild.name}`)
      .setDescription(`${t.dm}${duracion ? ` durante **${verDuracion(duracion)}**` : ''}.`)
      .addFields({ name: 'Motivo', value: recortar(texto, 1000) })
      .setTimestamp();
    if (tipo !== 'baneo') e.setFooter({ text: 'Si no estás de acuerdo, abre un ticket en #abrir-ticket.' });
    try { await user.send({ embeds: [e] }); return true; } catch { return false; }
  }

  // Guarda en BD, publica en #registro-moderación y devuelve el número de caso.
  async function anotar({ tipo, objetivo, actor, texto, duracion = null, dmOk }) {
    const b = await bd();
    const [r] = await b.query(
      'INSERT INTO otmmo_discord_moderacion (tipo, usuario_id, usuario, staff_id, staff, motivo, duracion, dm, fecha) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [tipo, objetivo.id, objetivo.username, actor.id, actor.username, recortar(texto, 512), duracion, dmOk ? 1 : 0, ahora()]);
    const t = TIPOS[tipo];
    const e = embed().setTitle(`${t.emoji} ${t.titulo} · caso #${r.insertId}`)
      .addFields(
        { name: 'Usuario', value: `${objetivo} · ${objetivo.username} (${objetivo.id})`, inline: false },
        { name: 'Staff', value: `${actor} · ${actor.username}`, inline: true },
        ...(duracion ? [{ name: 'Duración', value: verDuracion(duracion), inline: true }] : []),
        { name: 'DM al usuario', value: dmOk ? 'Enviado' : 'No se pudo', inline: true },
        { name: 'Motivo', value: recortar(texto, 1000) },
      )
      .setThumbnail(objetivo.displayAvatarURL())
      .setTimestamp();
    await canal('registro-moderación')?.send({ embeds: [e], allowedMentions: { parse: [] } });
    return r.insertId;
  }

  // Simulacro (solo probar.js): todo de verdad salvo la llamada que silencia, expulsa o banea.
  const hacer = (fn) => (ctx.simulacro ? Promise.resolve() : fn());

  async function soloStaff(i) {
    if (esStaff(i.member)) return true;
    await i.reply({ content: 'Este comando es solo para el staff.', ...efimero });
    return false;
  }

  async function sancion(i, tipo) {
    if (!(await soloStaff(i))) return;
    const user = i.options.getUser('usuario', true);
    const texto = i.options.getString('motivo', true).trim();
    const objetivo = i.options.getMember('usuario') || await guild.members.fetch(user.id).catch(() => null);
    let duracion = null;
    let tipoReal = tipo;
    if (tipo === 'silencio') {
      duracion = leerDuracion(i.options.getString('duracion', true));
      if (duracion == null) return i.reply({ content: 'Duración no válida. Ejemplos: 10m, 2h, 1d, 1h30m. 0 quita el silencio.', ...efimero });
      if (duracion > MAX_SILENCIO) return i.reply({ content: 'Discord permite como mucho 28 días de silencio.', ...efimero });
      if (duracion === 0) { tipoReal = 'fin_silencio'; duracion = null; }
    }
    // Banear a quien ya no está en el servidor se puede (por id); lo demás necesita al miembro.
    if (!(tipo === 'baneo' && !objetivo)) {
      const p = problema(i.member, objetivo, tipo);
      if (p) return i.reply({ content: p, ...efimero });
    }
    if (tipoReal === 'fin_silencio' && !objetivo.isCommunicationDisabled()) return i.reply({ content: 'Ese usuario no está silenciado.', ...efimero });
    await i.deferReply(efimero);
    const dmOk = (objetivo || tipo !== 'baneo') ? await dm(user, tipoReal, texto, duracion) : false;
    const razon = recortar(`${i.user.username}: ${texto}`, 500);
    if (tipoReal === 'silencio') await hacer(() => objetivo.timeout(duracion * 1000, razon));
    else if (tipoReal === 'fin_silencio') await hacer(() => objetivo.timeout(null, razon));
    else if (tipo === 'expulsion') await hacer(() => objetivo.kick(razon));
    else if (tipo === 'baneo') await hacer(() => guild.bans.create(user.id, { reason: razon, deleteMessageSeconds: i.options.getInteger('borrar_mensajes') || 0 }));
    const caso = await anotar({ tipo: tipoReal, objetivo: user, actor: i.user, texto, duracion, dmOk });
    const que = { aviso: 'Advertencia registrada', silencio: `Silenciado ${verDuracion(duracion)}`, fin_silencio: 'Silencio quitado', expulsion: 'Expulsado', baneo: 'Baneado' }[tipoReal];
    await i.editReply({ content: `${TIPOS[tipoReal].emoji} ${que}: ${user} · caso #${caso}. DM ${dmOk ? 'enviado' : 'no entregado (tiene los DM cerrados)'}.${ctx.simulacro ? ' (simulacro)' : ''}` });
  }

  async function historial(i) {
    if (!(await soloStaff(i))) return;
    const user = i.options.getUser('usuario', true);
    const b = await bd();
    const [filas] = await b.query('SELECT * FROM otmmo_discord_moderacion WHERE usuario_id = ? ORDER BY id DESC LIMIT 15', [user.id]);
    const [[cuenta]] = await b.query("SELECT COUNT(*) total, SUM(tipo = 'aviso') avisos, SUM(tipo = 'silencio') silencios, SUM(tipo IN ('expulsion', 'baneo')) graves FROM otmmo_discord_moderacion WHERE usuario_id = ?", [user.id]);
    const e = embed().setTitle(`Historial de ${user.username}`).setThumbnail(user.displayAvatarURL());
    if (!filas.length) e.setDescription('Sin sanciones registradas.');
    else {
      e.setDescription(`${cuenta.total} en total · ${Number(cuenta.avisos) || 0} advertencias · ${Number(cuenta.silencios) || 0} silencios · ${Number(cuenta.graves) || 0} expulsiones o baneos`
        + (cuenta.total > filas.length ? `\nSe muestran las ${filas.length} últimas.` : ''));
      for (const f of filas) {
        const t = TIPOS[f.tipo] || { emoji: '•', titulo: f.tipo };
        e.addFields({
          name: `${t.emoji} #${f.id} · ${t.titulo}${f.duracion ? ` (${verDuracion(f.duracion)})` : ''}`,
          value: `<t:${f.fecha}:d> por ${f.staff}: ${recortar(f.motivo, 180)}`,
        });
      }
    }
    await i.reply({ embeds: [e], ...efimero });
  }

  // ── Anti-raid: muchas entradas en poco tiempo → aviso en #staff ─────────────────────────────────────────────────
  const entradas = []; // { t, member }
  let ultimoAviso = 0;
  async function alEntrar(member) {
    if (member.guild.id !== guild.id || member.user.bot) return;
    const { entradas: umbral, segundos, pausaMin, cuentaNuevaDias } = ajustes.ANTIRAID;
    const t = Date.now();
    entradas.push({ t, member });
    while (entradas.length && t - entradas[0].t > segundos * 1000) entradas.shift();
    if (entradas.length < umbral || t - ultimoAviso < pausaMin * 60_000) return;
    ultimoAviso = t;
    const nueva = (m) => t - m.user.createdTimestamp < cuentaNuevaDias * 86400_000;
    const nuevas = entradas.filter((x) => nueva(x.member)).length;
    const lista = entradas.slice(-15).map((x) => `${x.member} · ${x.member.user.username} · cuenta de <t:${Math.floor(x.member.user.createdTimestamp / 1000)}:R>${nueva(x.member) ? ' ⚠️' : ''}`);
    const avisar = ['Equipo de Valdren', 'Guardián del Faro'].map(rol).filter(Boolean);
    await canal(ctx.simulacro ? 'registro-bot' : 'staff')?.send({
      content: `🚨 ${avisar.join(' ')} posible raid`,
      embeds: [embed().setTitle(`Posible raid: ${entradas.length} entradas en ${segundos} s`)
        .setDescription(`${nuevas} de ellas son cuentas de menos de ${cuentaNuevaDias} días.\n\n${lista.join('\n')}`
          + '\n\nSi es un ataque: sube el nivel de verificación (Ajustes del servidor › Seguridad) o pausa las invitaciones, y usa /banear.')
        .setTimestamp()],
      allowedMentions: { roles: ctx.simulacro ? [] : avisar.map((r) => r.id) },
    });
    await registrar(`🚨 Aviso anti-raid: ${entradas.length} entradas en ${segundos} s (${nuevas} cuentas nuevas)`);
  }

  return {
    nombre: 'moderacion',
    comandos: COMANDOS,
    comando: {
      aviso: (i) => sancion(i, 'aviso'),
      silenciar: (i) => sancion(i, 'silencio'),
      expulsar: (i) => sancion(i, 'expulsion'),
      banear: (i) => sancion(i, 'baneo'),
      historial,
    },
    eventos: { guildMemberAdd: alEntrar },
    // probar.js tarea moderacion.antiraid: simula una oleada de entradas (con --simulacro el aviso va a #registro-bot)
    pruebas: {
      async antiraid() {
        const yo = guild.members.me;
        for (let k = 0; k < ajustes.ANTIRAID.entradas; k++) await alEntrar(Object.create(yo, { user: { value: Object.create(yo.user, { bot: { value: false } }) } }));
        return `${entradas.length} entradas simuladas`;
      },
    },
  };
};

