// Botones de la fase 1 (reglas, roles, tickets) y el formulario de #reportes, que abre un ticket de reporte.
const { ChannelType, PermissionFlagsBits: P, ModalBuilder, TextInputBuilder, TextInputStyle, ActionRowBuilder } = require('discord.js');
const { STAFF, CLASES, AVISOS } = require('./plantilla');
const { ID, cerrarTicketFila } = require('./mensajes');
const { efimero, embed, recortar } = require('./util');

module.exports = function soporte(ctx) {
  const { guild, estado, rol, canal, registrar, esStaff } = ctx;

  async function acepto(i) {
    const v = rol('Viajero');
    if (i.member.roles.cache.has(v.id)) return i.reply({ content: 'Ya aceptaste las reglas. ¡Bienvenido!', ...efimero });
    await i.member.roles.add(v, 'Aceptó las reglas');
    await i.reply({ content: `Gracias. Ya puedes ver todo el servidor; elige tus roles en ${canal('elige-tus-roles')}.`, ...efimero });
    await registrar(`✅ ${i.user} (${i.user.username}) aceptó las reglas → Viajero`);
  }

  async function clase(i, nombre) {
    // Cuenta vinculada: la clase la pone el juego (juego.js), no el botón.
    const delJuego = ctx.claseVinculada ? await ctx.claseVinculada(i.user.id).catch(() => null) : null;
    if (delJuego) {
      return i.reply({ content: `Tu cuenta está vinculada: tu clase es la de tu personaje principal (**${delJuego}**). Para elegirla a mano, usa /desvincular.`, ...efimero });
    }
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

  // Ticket privado (jugador + staff). tipo «ticket» o «reporte»: uno abierto de cada tipo por jugador.
  // El tema del canal («ticket:<id>» / «reporte:<id>») dice de quién es; al cerrarlo pasa a «…-cerrado:<id>».
  async function crearTicket(usuario, tipo, cabecera) {
    await guild.channels.fetch();
    const abierto = guild.channels.cache.find((c) => c.topic === `${tipo}:${usuario.id}`);
    if (abierto) return { abierto };
    const ver = [P.ViewChannel, P.SendMessages, P.ReadMessageHistory, P.AttachFiles, P.EmbedLinks];
    const nombre = `${tipo}-${usuario.username}`.toLowerCase().replace(/[^a-z0-9_-]/g, '').slice(0, 90);
    const ch = await guild.channels.create({
      name: nombre, type: ChannelType.GuildText, parent: estado.canales['cat:SOPORTE'], topic: `${tipo}:${usuario.id}`,
      permissionOverwrites: [
        { id: guild.roles.everyone.id, deny: [P.ViewChannel] },
        { id: usuario.id, allow: ver },
        ...STAFF.map((n) => rol(n)).filter(Boolean).map((r) => ({ id: r.id, allow: ver })),
      ],
      reason: `${tipo === 'reporte' ? 'Reporte' : 'Ticket'} de ${usuario.username}`,
    });
    const gf = rol('Guardián del Faro');
    await ch.send({
      content: `${usuario} ${gf ?? ''}`,
      embeds: [cabecera],
      components: [cerrarTicketFila()],
      allowedMentions: { users: [usuario.id], roles: gf ? [gf.id] : [] },
    });
    return { ch };
  }

  async function abrirTicket(i) {
    await i.deferReply(efimero);
    const r = await crearTicket(i.user, 'ticket', embed().setTitle('Ticket abierto')
      .setDescription('Cuéntanos qué pasa con el mayor detalle posible. Alguien del staff te atenderá pronto.\nCuando esté resuelto, pulsa **Cerrar ticket**.'));
    if (r.abierto) return i.editReply({ content: `Ya tienes un ticket abierto: ${r.abierto}` });
    await i.editReply({ content: `Ticket abierto: ${r.ch}` });
    await registrar(`🎫 ${i.user.username} abrió ${r.ch}`);
  }

  const campo = (id, texto, estilo, req, max, ph) => new ActionRowBuilder().addComponents(new TextInputBuilder()
    .setCustomId(id).setLabel(texto).setStyle(estilo).setRequired(req).setMaxLength(max).setPlaceholder(ph));

  async function abrirReporte(i) {
    await i.showModal(new ModalBuilder().setCustomId(ID.reporteEnviar).setTitle('Reportar a un jugador').addComponents(
      campo('jugador', 'Jugador reportado', TextInputStyle.Short, true, 80, 'Nombre en el juego o en Discord'),
      campo('que', 'Qué pasó', TextInputStyle.Paragraph, true, 1500, 'Cuéntalo con detalle'),
      campo('cuando', 'Cuándo y dónde', TextInputStyle.Short, false, 150, 'Ej.: hoy 21:30, Mina de Hondahierro'),
      campo('pruebas', 'Pruebas', TextInputStyle.Paragraph, false, 500, 'Enlaces a capturas o vídeos (puedes subirlas luego al ticket)'),
    ));
  }

  async function enviarReporte(i) {
    const v = (k) => (i.fields.getTextInputValue(k) || '').trim();
    await i.deferReply(efimero);
    const e = embed().setTitle('Reporte de jugador')
      .setDescription('Gracias por avisar. El staff revisará el caso; si necesitamos más datos te preguntaremos aquí.\nPuedes subir capturas en este canal.')
      .addFields(
        { name: 'Jugador reportado', value: recortar(v('jugador'), 1000) },
        { name: 'Qué pasó', value: recortar(v('que'), 1000) },
        ...(v('cuando') ? [{ name: 'Cuándo y dónde', value: recortar(v('cuando'), 1000) }] : []),
        ...(v('pruebas') ? [{ name: 'Pruebas', value: recortar(v('pruebas'), 1000) }] : []),
      )
      .setFooter({ text: `Reporta: ${i.user.username}` });
    const r = await crearTicket(i.user, 'reporte', e);
    if (r.abierto) return i.editReply({ content: `Ya tienes un reporte abierto: ${r.abierto}. Añade ahí lo nuevo.` });
    await i.editReply({ content: `Reporte enviado: ${r.ch}` });
    await registrar(`🚩 ${i.user.username} reportó a «${recortar(v('jugador'), 80)}» → ${r.ch}`);
  }

  async function cerrarTicket(i) {
    const ch = i.channel;
    const m = /^(ticket|reporte):(\d+)$/.exec(ch.topic || '');
    if (!m) return i.reply({ content: 'Este ticket ya está cerrado.', ...efimero });
    const [, tipo, uid] = m;
    if (i.user.id !== uid && !esStaff(i.member)) return i.reply({ content: 'Solo quien lo abrió o el staff pueden cerrarlo.', ...efimero });
    await i.reply({ content: `🔒 Cerrado por ${i.user}. El staff puede seguir leyéndolo.`, allowedMentions: { parse: [] } });
    // No se borra: se quita el acceso al jugador y queda archivado para el staff.
    await ch.permissionOverwrites.edit(uid, { ViewChannel: false }, { reason: 'Ticket cerrado' });
    await ch.edit({ name: `cerrado-${ch.name.replace(/^(ticket|reporte)-/, tipo === 'reporte' ? 'reporte-' : '')}`, topic: `${tipo}-cerrado:${uid}` });
    await registrar(`🔒 ${i.user.username} cerró ${ch} (de <@${uid}>)`);
  }

  return {
    nombre: 'soporte',
    botones: [
      [ID.acepto, acepto],
      ['faro:clase:', (i) => clase(i, i.customId.slice('faro:clase:'.length))],
      ['faro:aviso:', (i) => aviso(i, i.customId.slice('faro:aviso:'.length))],
      [ID.abrirTicket, abrirTicket],
      [ID.cerrarTicket, cerrarTicket],
      [ID.reporteAbrir, abrirReporte],
    ],
    modales: [[ID.reporteEnviar, enviarReporte]],
    crearTicket,
  };
};
