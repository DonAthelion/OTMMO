// El Faro en marcha: atiende los botones (reglas, roles, tickets), pasa #novedades a la web (noticias.js) y registra en
// #registro-bot. Las noticias solo se activan si hay BD (DB_HOST): sin ella el bot sigue con lo demás.
//   node bot.js
const { MessageFlags, ChannelType, PermissionFlagsBits: P, EmbedBuilder } = require('discord.js');
const { conectar, leerEstado } = require('./comun');
const { STAFF, CLASES, AVISOS } = require('./plantilla');
const { ID, DORADO, cerrarTicketFila } = require('./mensajes');
const { enchufarAlBot } = require('./noticias');

const efimero = { flags: MessageFlags.Ephemeral };

(async () => {
  const conNoticias = !!process.env.DB_HOST;
  const { client, guild } = await conectar({ mensajes: conNoticias });
  const estado = leerEstado();
  const rol = (n) => guild.roles.cache.get(estado.roles[n]) || guild.roles.cache.find((r) => r.name === n);
  const canal = (n) => guild.channels.cache.get(estado.canales[n]) || guild.channels.cache.find((c) => c.name === n);

  async function registrar(texto) {
    console.log(`[registro] ${texto}`);
    await canal('registro-bot')?.send({ content: texto, allowedMentions: { parse: [] } }).catch((e) => console.error('registro:', e.message));
  }

  const esStaff = (m) => STAFF.some((n) => m.roles.cache.has(rol(n)?.id));

  async function acepto(i) {
    const v = rol('Viajero');
    if (i.member.roles.cache.has(v.id)) return i.reply({ content: 'Ya aceptaste las reglas. ¡Bienvenido!', ...efimero });
    await i.member.roles.add(v, 'Aceptó las reglas');
    await i.reply({ content: `Gracias. Ya puedes ver todo el servidor; elige tus roles en ${canal('elige-tus-roles')}.`, ...efimero });
    await registrar(`✅ ${i.user} (${i.user.username}) aceptó las reglas → Viajero`);
  }

  async function clase(i, nombre) {
    const r = rol(nombre);
    if (i.member.roles.cache.has(r.id)) {
      await i.member.roles.remove(r, 'Quitó su clase');
      await registrar(`🎭 ${i.user.username} quitó la clase ${nombre}`);
      return i.reply({ content: `Quitaste la clase **${nombre}**.`, ...efimero });
    }
    const otras = CLASES.map((c) => rol(c.nombre)).filter((x) => x && x.id !== r.id && i.member.roles.cache.has(x.id));
    if (otras.length) await i.member.roles.remove(otras, 'Cambió de clase');
    await i.member.roles.add(r, 'Eligió clase');
    await registrar(`🎭 ${i.user.username} eligió la clase ${nombre}`);
    await i.reply({ content: `Ahora eres **${nombre}**.`, ...efimero });
  }

  async function aviso(i, nombre) {
    if (!AVISOS.includes(nombre)) return;
    const r = rol(nombre);
    const tiene = i.member.roles.cache.has(r.id);
    await (tiene ? i.member.roles.remove(r, 'Quitó aviso') : i.member.roles.add(r, 'Activó aviso'));
    await registrar(`🔔 ${i.user.username} ${tiene ? 'desactivó' : 'activó'} ${nombre}`);
    await i.reply({ content: `${tiene ? 'Desactivaste' : 'Activaste'} **${nombre}**.`, ...efimero });
  }

  async function abrirTicket(i) {
    await guild.channels.fetch();
    const abierto = guild.channels.cache.find((c) => c.topic === `ticket:${i.user.id}`);
    if (abierto) return i.reply({ content: `Ya tienes un ticket abierto: ${abierto}`, ...efimero });
    await i.deferReply(efimero);
    const ver = [P.ViewChannel, P.SendMessages, P.ReadMessageHistory, P.AttachFiles, P.EmbedLinks];
    const nombre = `ticket-${i.user.username}`.toLowerCase().replace(/[^a-z0-9_-]/g, '').slice(0, 90);
    const ch = await guild.channels.create({
      name: nombre, type: ChannelType.GuildText, parent: estado.canales['cat:SOPORTE'], topic: `ticket:${i.user.id}`,
      permissionOverwrites: [
        { id: guild.roles.everyone.id, deny: [P.ViewChannel] },
        { id: i.user.id, allow: ver },
        ...STAFF.map((n) => rol(n)).filter(Boolean).map((r) => ({ id: r.id, allow: ver })),
      ],
      reason: `Ticket de ${i.user.username}`,
    });
    const gf = rol('Guardián del Faro');
    await ch.send({
      content: `${i.user} ${gf ?? ''}`,
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Ticket abierto')
        .setDescription('Cuéntanos qué pasa con el mayor detalle posible. Alguien del staff te atenderá pronto.\nCuando esté resuelto, pulsa **Cerrar ticket**.')],
      components: [cerrarTicketFila()],
      allowedMentions: { users: [i.user.id], roles: gf ? [gf.id] : [] },
    });
    await i.editReply({ content: `Ticket abierto: ${ch}` });
    await registrar(`🎫 ${i.user.username} abrió ${ch}`);
  }

  async function cerrarTicket(i) {
    const ch = i.channel;
    const m = /^ticket:(\d+)$/.exec(ch.topic || '');
    if (!m) return i.reply({ content: 'Este ticket ya está cerrado.', ...efimero });
    if (i.user.id !== m[1] && !esStaff(i.member)) return i.reply({ content: 'Solo quien abrió el ticket o el staff pueden cerrarlo.', ...efimero });
    await i.reply({ content: `🔒 Ticket cerrado por ${i.user}. El staff puede seguir leyéndolo.`, allowedMentions: { parse: [] } });
    // No se borra: se quita el acceso al jugador y queda archivado para el staff.
    await ch.permissionOverwrites.edit(m[1], { ViewChannel: false }, { reason: 'Ticket cerrado' });
    await ch.edit({ name: `cerrado-${ch.name.replace(/^ticket-/, '')}`, topic: `ticket-cerrado:${m[1]}` });
    await registrar(`🔒 ${i.user.username} cerró ${ch} (de <@${m[1]}>)`);
  }

  client.on('interactionCreate', async (i) => {
    if (!i.isButton() || i.guildId !== guild.id) return;
    try {
      const id = i.customId;
      if (id === ID.acepto) await acepto(i);
      else if (id.startsWith('faro:clase:')) await clase(i, id.slice('faro:clase:'.length));
      else if (id.startsWith('faro:aviso:')) await aviso(i, id.slice('faro:aviso:'.length));
      else if (id === ID.abrirTicket) await abrirTicket(i);
      else if (id === ID.cerrarTicket) await cerrarTicket(i);
    } catch (e) {
      console.error(`Error en ${i.customId}:`, e.message);
      const r = { content: 'Algo falló; avisa al staff.', ...efimero };
      await (i.deferred || i.replied ? i.followUp(r) : i.reply(r)).catch(() => {});
      await registrar(`⚠️ Error en ${i.customId} (${i.user.username}): ${e.message}`);
    }
  });

  if (conNoticias) {
    await enchufarAlBot({ client, guild, estado, registrar }).catch(async (e) => {
      console.error('[noticias] no arrancaron:', e.message);
      await registrar(`⚠️ Las noticias de #novedades no se pasan a la web: ${e.message}`);
    });
  }

  const parar = async () => { await client.destroy(); process.exit(0); };
  process.on('SIGINT', parar);
  process.on('SIGTERM', parar);
  console.log(`El Faro en marcha como ${client.user.tag} en «${guild.name}».`);
})().catch((e) => { console.error('ERROR:', e.message); process.exit(1); });
