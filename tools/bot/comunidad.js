// Comunidad (fase 4):
//   · /encuesta (staff): encuesta NATIVA de Discord en el canal donde se escribe.
//   · /sorteo (staff): mensaje con botón «Participar»; al acabar el plazo, ganadores al azar entre los participantes.
//   · /grupo: anuncio en #buscar-grupo con botones «Me apunto» por rol; se cierra al completarse, al caducar o a mano.
//   · /reclutar: plantilla de reclutamiento (formulario) que abre un hilo en el foro #gremios, con enlace a la ficha del
//     gremio en la web si existe en el juego.
// Sorteos y grupos guardan su estado en otmmo_discord_eventos (sobreviven a un reinicio del bot) y se cierran solos.
const crypto = require('node:crypto');
const { SlashCommandBuilder, PermissionFlagsBits: P, ActionRowBuilder, ButtonBuilder, ButtonStyle, ModalBuilder, TextInputBuilder, TextInputStyle } = require('discord.js');
const ajustes = require('./ajustes');
const { kv } = require('./bd');
const { efimero, embed, ahora, recortar, leerDuracion, verDuracion, enSerie } = require('./util');

const ROLES = {
  P: { nombre: 'Protector', emoji: '🛡️' },
  S: { nombre: 'Sanador', emoji: '💚' },
  D: { nombre: 'Daño', emoji: '⚔️' },
};
// Plazas por rol: dungeon como el buscador del juego (1/1/2); raid de 10 (el tamaño de la raid del Farero).
const PLAZAS = { dungeon: { P: 1, S: 1, D: 2 }, raid: { P: 2, S: 3, D: 5 } };
const CADA_MS = 30_000;

const COMANDOS = [
  new SlashCommandBuilder().setName('encuesta').setDescription('Encuesta de Discord en este canal (staff)')
    .setDefaultMemberPermissions(P.ModerateMembers) // la ve solo el staff (y se revisa al usarlo)
    .addStringOption((o) => o.setName('pregunta').setDescription('La pregunta').setRequired(true).setMaxLength(300))
    .addStringOption((o) => o.setName('opciones').setDescription('De 2 a 10 respuestas separadas por ; (ej.: Sí; No; Me da igual)').setRequired(true).setMaxLength(600))
    .addIntegerOption((o) => o.setName('horas').setDescription('Cuánto dura (1 a 768 horas; por defecto 24)').setMinValue(1).setMaxValue(768))
    .addBooleanOption((o) => o.setName('varias').setDescription('Permitir elegir varias respuestas')),
  new SlashCommandBuilder().setName('sorteo').setDescription('Sorteo con botón para participar (staff)')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addStringOption((o) => o.setName('premio').setDescription('Qué se sortea').setRequired(true).setMaxLength(200))
    .addStringOption((o) => o.setName('duracion').setDescription('Cuánto dura: 30m, 2h, 1d… (máx. 30d)').setRequired(true).setMaxLength(12))
    .addIntegerOption((o) => o.setName('ganadores').setDescription('Cuántos ganan (por defecto 1)').setMinValue(1).setMaxValue(20))
    .addStringOption((o) => o.setName('detalles').setDescription('Condiciones o detalles').setMaxLength(500)),
  new SlashCommandBuilder().setName('grupo').setDescription('Busca grupo para una dungeon o raid en #buscar-grupo')
    .addStringOption((o) => o.setName('tipo').setDescription('Dungeon (4) o raid (10)').setRequired(true)
      .addChoices({ name: 'Dungeon (4: 1 Protector, 1 Sanador, 2 Daño)', value: 'dungeon' }, { name: 'Raid (10: 2 Protectores, 3 Sanadores, 5 Daño)', value: 'raid' }))
    .addStringOption((o) => o.setName('destino').setDescription('Qué dungeon o raid').setRequired(true).setMaxLength(80).setAutocomplete(true))
    .addStringOption((o) => o.setName('mi_rol').setDescription('Tu rol en el grupo').setRequired(true)
      .addChoices(...Object.entries(ROLES).map(([v, r]) => ({ name: r.nombre, value: v }))))
    .addIntegerOption((o) => o.setName('nivel').setDescription('Nivel mínimo').setMinValue(1).setMaxValue(200))
    .addStringOption((o) => o.setName('caduca').setDescription('Cuánto tiempo sigue abierto: 30m, 2h… (por defecto 2h, máx. 24h)').setMaxLength(12))
    .addStringOption((o) => o.setName('nota').setDescription('Hora de salida, requisitos, voz…').setMaxLength(300)),
  new SlashCommandBuilder().setName('reclutar').setDescription('Publica el reclutamiento de tu gremio en #gremios')
    .addStringOption((o) => o.setName('gremio').setDescription('Nombre del gremio en el juego').setRequired(true).setMaxLength(40).setAutocomplete(true)),
];

module.exports = function comunidad(ctx) {
  const { guild, rol, canal, registrar, esStaff } = ctx;
  let temporizador = null;

  async function bd() {
    const b = await ctx.bd().catch(() => null);
    if (!b) throw Object.assign(new Error('sin BD'), { aviso: 'Ahora mismo no está disponible (sin base de datos). Inténtalo en un rato.' });
    return b;
  }
  const soloStaff = async (i) => { if (esStaff(i.member)) return true; await i.reply({ content: 'Este comando es solo para el staff.', ...efimero }); return false; };
  const esViajero = (m) => esStaff(m) || m.roles.cache.has(rol('Viajero')?.id);

  async function guardar(b, ev) {
    await b.query('UPDATE otmmo_discord_eventos SET datos = ?, cerrado = ? WHERE id = ?', [JSON.stringify(ev.datos), ev.cerrado ? 1 : 0, ev.id]);
  }
  async function leer(b, id) {
    const [[f]] = await b.query('SELECT * FROM otmmo_discord_eventos WHERE id = ?', [id]);
    return f ? { ...f, datos: JSON.parse(f.datos), cerrado: !!f.cerrado } : null;
  }
  async function mensajeDe(ev) {
    const ch = guild.channels.cache.get(ev.canal_id) || await guild.channels.fetch(ev.canal_id).catch(() => null);
    return ch ? ch.messages.fetch(ev.mensaje_id).catch(() => null) : null;
  }

  // ── /encuesta ───────────────────────────────────────────────────────────────────────────────────────────────
  async function encuesta(i) {
    if (!(await soloStaff(i))) return;
    const opciones = i.options.getString('opciones', true).split(/[;|]/).map((s) => s.trim()).filter(Boolean);
    if (opciones.length < 2 || opciones.length > 10) return i.reply({ content: 'Pon entre 2 y 10 respuestas separadas por punto y coma (;).', ...efimero });
    const larga = opciones.find((o) => o.length > 55);
    if (larga) return i.reply({ content: `Cada respuesta puede tener 55 caracteres como mucho («${recortar(larga, 30)}» es más larga).`, ...efimero });
    const m = await i.channel.send({
      poll: {
        question: { text: i.options.getString('pregunta', true) },
        answers: opciones.map((text) => ({ text })),
        duration: i.options.getInteger('horas') || 24,
        allowMultiselect: !!i.options.getBoolean('varias'),
      },
      allowedMentions: { parse: [] },
    });
    await i.reply({ content: `Encuesta publicada: ${m.url}`, ...efimero });
    await registrar(`📊 ${i.user.username} publicó una encuesta en ${i.channel}`);
  }

  // ── /sorteo ─────────────────────────────────────────────────────────────────────────────────────────────────
  function vistaSorteo(ev) {
    const d = ev.datos;
    const e = embed().setTitle(`🎉 Sorteo: ${d.premio}`);
    const lineas = [];
    if (d.detalles) lineas.push(d.detalles, '');
    if (!ev.cerrado) {
      lineas.push(`Pulsa **Participar** para entrar. ${d.ganadores > 1 ? `Habrá **${d.ganadores}** ganadores.` : 'Habrá **un** ganador.'}`, `Termina <t:${ev.cierra}:R> (<t:${ev.cierra}:f>).`);
    } else if (d.resultado?.length) {
      lineas.push(`**${d.resultado.length > 1 ? 'Ganadores' : 'Ganador'}:** ${d.resultado.map((u) => `<@${u}>`).join(', ')}`, `Terminó <t:${ev.cierra}:f>.`);
    } else lineas.push('Terminó sin participantes.');
    e.setDescription(lineas.join('\n')).addFields({ name: 'Participantes', value: String(d.participantes.length), inline: true })
      .setFooter({ text: `Organiza: ${d.autor}` });
    const fila = new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId(`faro:sorteo:${ev.id}`).setLabel('Participar')
      .setEmoji('🎉').setStyle(ButtonStyle.Success).setDisabled(ev.cerrado));
    return { embeds: [e], components: ev.cerrado ? [] : [fila], allowedMentions: { parse: [] } };
  }

  async function sorteo(i) {
    if (!(await soloStaff(i))) return;
    const dur = leerDuracion(i.options.getString('duracion', true));
    if (!dur || dur < 60 || dur > 30 * 86400) return i.reply({ content: 'Duración no válida: entre 1 minuto y 30 días (ej.: 30m, 2h, 1d).', ...efimero });
    const b = await bd();
    const datos = { premio: i.options.getString('premio', true), ganadores: i.options.getInteger('ganadores') || 1,
      detalles: i.options.getString('detalles') || '', autor: i.user.username, participantes: [] };
    const cierra = ahora() + dur;
    const [r] = await b.query('INSERT INTO otmmo_discord_eventos (tipo, canal_id, autor_id, datos, cierra) VALUES (?, ?, ?, ?, ?)',
      ['sorteo', i.channel.id, i.user.id, JSON.stringify(datos), cierra]);
    const ev = { id: r.insertId, canal_id: i.channel.id, datos, cierra, cerrado: false };
    const m = await i.channel.send(vistaSorteo(ev)).catch(async (e) => { await b.query('DELETE FROM otmmo_discord_eventos WHERE id = ?', [ev.id]); throw e; });
    await b.query('UPDATE otmmo_discord_eventos SET mensaje_id = ? WHERE id = ?', [m.id, ev.id]);
    await i.reply({ content: `Sorteo #${ev.id} publicado: ${m.url}. Termina <t:${cierra}:R>.`, ...efimero });
    await registrar(`🎉 ${i.user.username} abrió el sorteo #${ev.id} «${recortar(datos.premio, 80)}» (${verDuracion(dur)})`);
  }

  async function participar(i) {
    const id = Number(i.customId.split(':')[2]);
    return enSerie(`ev:${id}`, async () => {
      const b = await bd();
      const ev = await leer(b, id);
      if (!ev || ev.cerrado || ev.cierra <= ahora()) return i.reply({ content: 'Este sorteo ya terminó.', ...efimero });
      if (!esViajero(i.member)) return i.reply({ content: 'Para participar, acepta antes las reglas en #reglas.', ...efimero });
      const p = ev.datos.participantes;
      const k = p.indexOf(i.user.id);
      if (k >= 0) p.splice(k, 1); else p.push(i.user.id);
      await guardar(b, ev);
      await i.update(vistaSorteo(ev));
      await i.followUp({ content: k >= 0 ? 'Ya no participas en el sorteo.' : '¡Estás dentro! Suerte. (Pulsa otra vez para salir.)', ...efimero });
    });
  }

  async function cerrarSorteo(b, ev) {
    const vivos = [];
    for (const u of ev.datos.participantes) if (await guild.members.fetch(u).catch(() => null)) vivos.push(u);
    const resultado = [];
    while (resultado.length < ev.datos.ganadores && vivos.length) resultado.push(vivos.splice(crypto.randomInt(vivos.length), 1)[0]);
    ev.datos.resultado = resultado;
    ev.cerrado = true;
    await guardar(b, ev);
    const m = await mensajeDe(ev);
    if (m) {
      await m.edit(vistaSorteo(ev));
      if (resultado.length) {
        await m.reply({ content: `🎉 ¡Felicidades ${resultado.map((u) => `<@${u}>`).join(', ')}! ${resultado.length > 1 ? 'Ganan' : 'Ganas'} **${ev.datos.premio}**. El staff se pondrá en contacto.`,
          allowedMentions: { users: resultado } });
      }
    }
    await registrar(`🎉 Sorteo #${ev.id} terminado: ${resultado.length ? resultado.map((u) => `<@${u}>`).join(', ') : 'sin participantes'} (${ev.datos.participantes.length} ${ev.datos.participantes.length === 1 ? "participante" : "participantes"})`);
  }

  // ── /grupo ──────────────────────────────────────────────────────────────────────────────────────────────────
  const plazas = (ev) => PLAZAS[ev.datos.tipo];
  const completo = (ev) => Object.entries(plazas(ev)).every(([r, n]) => ev.datos.miembros[r].length >= n);

  function vistaGrupo(ev) {
    const d = ev.datos;
    const estado = ev.cerrado ? (d.motivo === 'completo' ? '✅ Grupo completo' : d.motivo === 'caducado' ? '⌛ Caducado' : '🔒 Cerrado') : null;
    const e = embed().setTitle(`${estado ? estado + ': ' : 'Busco grupo: '}${d.destino}`)
      .setDescription([
        `<@${ev.autor_id}> busca grupo para **${d.destino}** (${d.tipo === 'raid' ? 'raid' : 'dungeon'}).`,
        d.nivel ? `Nivel mínimo: **${d.nivel}**.` : null,
        d.nota ? `> ${d.nota}` : null,
        ev.cerrado ? null : `\nPulsa tu rol para apuntarte. Se cierra <t:${ev.cierra}:R> o al completarse.`,
      ].filter(Boolean).join('\n'));
    for (const [r, n] of Object.entries(plazas(ev))) {
      const lista = d.miembros[r];
      e.addFields({ name: `${ROLES[r].emoji} ${ROLES[r].nombre} (${lista.length}/${n})`, value: lista.length ? lista.map((u) => `<@${u}>`).join('\n') : 'Libre', inline: true });
    }
    if (ev.cerrado) return { embeds: [e], components: [], allowedMentions: { parse: [] } };
    const fila = new ActionRowBuilder().addComponents(
      ...Object.entries(ROLES).map(([r, x]) => new ButtonBuilder().setCustomId(`faro:grupo:${ev.id}:${r}`).setLabel(x.nombre).setEmoji(x.emoji)
        .setStyle(ButtonStyle.Primary).setDisabled(d.miembros[r].length >= plazas(ev)[r])),
      new ButtonBuilder().setCustomId(`faro:grupo:${ev.id}:salir`).setLabel('Salir').setStyle(ButtonStyle.Secondary),
      new ButtonBuilder().setCustomId(`faro:grupo:${ev.id}:cerrar`).setLabel('Cerrar').setStyle(ButtonStyle.Danger),
    );
    return { embeds: [e], components: [fila], allowedMentions: { parse: [] } };
  }

  async function grupo(i) {
    const ch = canal('buscar-grupo');
    if (!ch) return i.reply({ content: 'No encuentro #buscar-grupo.', ...efimero });
    const tipo = i.options.getString('tipo', true);
    const miRol = i.options.getString('mi_rol', true);
    const caduca = i.options.getString('caduca') ? leerDuracion(i.options.getString('caduca')) : 2 * 3600;
    if (!caduca || caduca < 5 * 60 || caduca > 24 * 3600) return i.reply({ content: 'Caducidad no válida: entre 5 minutos y 24 horas (ej.: 30m, 2h).', ...efimero });
    const b = await bd();
    const [[abierto]] = await b.query("SELECT id, canal_id, mensaje_id FROM otmmo_discord_eventos WHERE tipo = 'grupo' AND autor_id = ? AND cerrado = 0 AND cierra > ?", [i.user.id, ahora()]);
    if (abierto) return i.reply({ content: `Ya tienes un grupo abierto: https://discord.com/channels/${guild.id}/${abierto.canal_id}/${abierto.mensaje_id}. Ciérralo antes de abrir otro.`, ...efimero });
    const datos = { tipo, destino: i.options.getString('destino', true), nivel: i.options.getInteger('nivel') || null,
      nota: i.options.getString('nota') || '', miembros: { P: [], S: [], D: [] } };
    datos.miembros[miRol].push(i.user.id);
    const cierra = ahora() + caduca;
    const [r] = await b.query('INSERT INTO otmmo_discord_eventos (tipo, canal_id, autor_id, datos, cierra) VALUES (?, ?, ?, ?, ?)',
      ['grupo', ch.id, i.user.id, JSON.stringify(datos), cierra]);
    const ev = { id: r.insertId, canal_id: ch.id, autor_id: i.user.id, datos, cierra, cerrado: false };
    const m = await ch.send(vistaGrupo(ev)).catch(async (e) => { await b.query('DELETE FROM otmmo_discord_eventos WHERE id = ?', [ev.id]); throw e; });
    await b.query('UPDATE otmmo_discord_eventos SET mensaje_id = ? WHERE id = ?', [m.id, ev.id]);
    await i.reply({ content: `Grupo publicado en ${ch}: ${m.url}`, ...efimero });
  }

  async function cerrarGrupo(b, ev, motivo, m) {
    ev.cerrado = true;
    ev.datos.motivo = motivo;
    await guardar(b, ev);
    m = m || await mensajeDe(ev);
    if (m) await m.edit(vistaGrupo(ev));
    if (motivo === 'completo' && m) {
      const todos = Object.values(ev.datos.miembros).flat();
      await m.reply({ content: `✅ ¡Grupo completo para **${ev.datos.destino}**! ${todos.map((u) => `<@${u}>`).join(' ')}: a jugar.`, allowedMentions: { users: todos } });
    }
  }

  async function botonGrupo(i) {
    const [, , idTxt, accion] = i.customId.split(':');
    const id = Number(idTxt);
    return enSerie(`ev:${id}`, async () => {
      const b = await bd();
      const ev = await leer(b, id);
      if (!ev || ev.cerrado || ev.cierra <= ahora()) return i.reply({ content: 'Este grupo ya está cerrado.', ...efimero });
      const mm = ev.datos.miembros;
      const dondeEstoy = Object.keys(mm).find((r) => mm[r].includes(i.user.id));
      if (accion === 'cerrar') {
        if (i.user.id !== ev.autor_id && !esStaff(i.member)) return i.reply({ content: 'Solo quien abrió el grupo o el staff pueden cerrarlo.', ...efimero });
        await i.deferUpdate();
        return cerrarGrupo(b, ev, 'cerrado', i.message);
      }
      if (accion === 'salir') {
        if (!dondeEstoy) return i.reply({ content: 'No estás en este grupo.', ...efimero });
        if (i.user.id === ev.autor_id) return i.reply({ content: 'Abriste tú el grupo: usa **Cerrar** si ya no lo buscas.', ...efimero });
        mm[dondeEstoy].splice(mm[dondeEstoy].indexOf(i.user.id), 1);
        await guardar(b, ev);
        return i.update(vistaGrupo(ev));
      }
      if (!ROLES[accion]) return;
      if (!esViajero(i.member)) return i.reply({ content: 'Para apuntarte, acepta antes las reglas en #reglas.', ...efimero });
      if (dondeEstoy === accion) return i.reply({ content: `Ya estás apuntado como ${ROLES[accion].nombre}.`, ...efimero });
      if (mm[accion].length >= plazas(ev)[accion]) return i.reply({ content: `No quedan plazas de ${ROLES[accion].nombre}.`, ...efimero });
      if (dondeEstoy) mm[dondeEstoy].splice(mm[dondeEstoy].indexOf(i.user.id), 1);
      mm[accion].push(i.user.id);
      if (completo(ev)) { await i.deferUpdate(); return cerrarGrupo(b, ev, 'completo', i.message); }
      await guardar(b, ev);
      await i.update(vistaGrupo(ev));
    });
  }

  async function autocompletarDestino(i) {
    const b = await ctx.bd().catch(() => null);
    const t = String(i.options.getFocused() || '').toLowerCase();
    let nombres = [];
    if (b) {
      const [filas] = await b.query('SELECT nombre FROM otmmo_dungeon_estado WHERE habilitada = 1 ORDER BY nombre').catch(() => [[]]);
      nombres = filas.map((f) => f.nombre);
    }
    await i.respond(nombres.filter((n) => n.toLowerCase().includes(t)).slice(0, 25).map((n) => ({ name: n, value: n })));
  }

  // ── /reclutar ───────────────────────────────────────────────────────────────────────────────────────────────
  const PAUSA_RECLUTAR = 12 * 3600;
  const campo = (id, texto, estilo, req, max, ph) => new ActionRowBuilder().addComponents(new TextInputBuilder()
    .setCustomId(id).setLabel(texto).setStyle(estilo).setRequired(req).setMaxLength(max).setPlaceholder(ph));

  async function reclutar(i) {
    const gremio = i.options.getString('gremio', true).trim();
    // Los datos de la plantilla llegan en el formulario; el nombre del gremio viaja en el id (máx. 100 caracteres).
    await i.showModal(new ModalBuilder().setCustomId(`faro:reclutar:${recortar(gremio, 40)}`).setTitle(recortar(`Reclutamiento: ${gremio}`, 45)).addComponents(
      campo('sobre', 'Sobre el gremio', TextInputStyle.Paragraph, true, 800, 'Quiénes son y qué les gusta hacer (dungeons, raids, PvP, rol…)'),
      campo('buscamos', 'A quién buscan', TextInputStyle.Paragraph, true, 400, 'Clases, roles, nivel mínimo…'),
      campo('horario', 'Horario', TextInputStyle.Short, false, 100, 'Ej.: noches de 21 a 24 (hora de México)'),
      campo('contacto', 'Cómo unirse', TextInputStyle.Short, false, 150, 'Ej.: escribe a Fulano en el juego o en Discord'),
    ));
  }

  async function enviarReclutamiento(i) {
    const gremioTexto = i.customId.slice('faro:reclutar:'.length);
    const v = (k) => (i.fields.getTextInputValue(k) || '').trim();
    const foro = canal('gremios');
    if (!foro) return i.reply({ content: 'No encuentro el foro #gremios.', ...efimero });
    await i.deferReply(efimero);
    const b = await ctx.bd().catch(() => null);
    if (b && !esStaff(i.member)) {
      const ultima = Number(await kv(b, `reclutar:${i.user.id}`).catch(() => 0)) || 0;
      if (ahora() - ultima < PAUSA_RECLUTAR) return i.editReply({ content: `Ya publicaste un reclutamiento hace poco. Puedes volver a hacerlo <t:${ultima + PAUSA_RECLUTAR}:R>; mientras, responde en tu hilo.` });
    }
    let gremio = null;
    if (b) { const [[g]] = await b.query('SELECT name FROM guilds WHERE name = ?', [gremioTexto]).catch(() => [[null]]); gremio = g?.name || null; }
    const nombre = gremio || gremioTexto;
    const e = embed().setTitle(`${nombre} recluta`)
      .setDescription(v('sobre'))
      .addFields(
        { name: 'Buscamos', value: recortar(v('buscamos'), 1000) },
        ...(v('horario') ? [{ name: 'Horario', value: recortar(v('horario'), 1000), inline: true }] : []),
        { name: 'Cómo unirse', value: recortar(v('contacto') || `Escribe a <@${i.user.id}> en Discord.`, 1000), inline: true },
      )
      .setFooter({ text: `Publica: ${i.user.username}` });
    const componentes = [];
    if (gremio) {
      const url = `${ajustes.WEB}/gremios/${encodeURIComponent(gremio)}`;
      e.setURL(url);
      componentes.push(new ActionRowBuilder().addComponents(new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Ficha del gremio').setURL(url)));
    } else {
      e.addFields({ name: 'Aviso', value: 'No hay ningún gremio con ese nombre en el juego (todavía).' });
    }
    const etiqueta = foro.availableTags?.find((t) => t.name === 'Recluta');
    const hilo = await foro.threads.create({
      name: recortar(`${nombre} · Recluta`, 100),
      message: { content: `Reclutamiento publicado por <@${i.user.id}>.`, embeds: [e], components: componentes, allowedMentions: { users: [] } },
      appliedTags: etiqueta ? [etiqueta.id] : [],
      reason: `Reclutamiento de ${i.user.username}`,
    });
    if (b) await kv(b, `reclutar:${i.user.id}`, ahora()).catch(() => {});
    await i.editReply({ content: `Reclutamiento publicado: ${hilo}${gremio ? '' : ' (sin enlace: ese gremio no existe en el juego)'}.` });
    await registrar(`🏰 ${i.user.username} publicó el reclutamiento de «${recortar(nombre, 40)}» en ${hilo}`);
  }

  async function autocompletarGremio(i) {
    const b = await ctx.bd().catch(() => null);
    if (!b) return i.respond([]);
    const t = String(i.options.getFocused() || '').replace(/[\\%_]/g, (c) => '\\' + c);
    const [filas] = await b.query('SELECT name FROM guilds WHERE name LIKE ? ORDER BY name LIMIT 25', [`%${t}%`]).catch(() => [[]]);
    await i.respond(filas.map((f) => ({ name: f.name, value: f.name })));
  }

  // ── Cierre automático (sorteos y grupos vencidos) ───────────────────────────────────────────────────────────
  async function vencidos() {
    const b = await ctx.bd().catch(() => null);
    if (!b) return;
    const [filas] = await b.query('SELECT id FROM otmmo_discord_eventos WHERE cerrado = 0 AND cierra <= ? LIMIT 20', [ahora()]);
    for (const { id } of filas) {
      await enSerie(`ev:${id}`, async () => {
        const ev = await leer(b, id);
        if (!ev || ev.cerrado) return;
        if (ev.tipo === 'sorteo') await cerrarSorteo(b, ev);
        else if (ev.tipo === 'grupo') await cerrarGrupo(b, ev, 'caducado');
        else { ev.cerrado = true; await guardar(b, ev); }
      }).catch((e) => console.error('[comunidad] cierre', id, e.message));
    }
  }

  return {
    nombre: 'comunidad',
    comandos: COMANDOS,
    comando: { encuesta, sorteo, grupo, reclutar },
    autocompletar: { grupo: autocompletarDestino, reclutar: autocompletarGremio },
    botones: [['faro:sorteo:', participar], ['faro:grupo:', botonGrupo]],
    modales: [['faro:reclutar:', enviarReclutamiento]],
    arrancar() { temporizador = setInterval(() => vencidos().catch((e) => console.error('[comunidad]', e.message)), CADA_MS); return vencidos(); },
    parar() { clearInterval(temporizador); },
    pruebas: { vencidos },
  };
};
