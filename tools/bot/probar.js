// Arnés de prueba de los comandos y botones SIN abrir sesión con Discord (solo REST): se puede usar con el bot de
// producción en marcha. Construye una interacción falsa (quién, en qué canal, opciones) y la pasa por el mismo enrutado
// que bot.js; lo que el módulo haga en Discord (mensajes, roles, canales, AutoMod...) es DE VERDAD. Las respuestas que
// en Discord serían efímeras se imprimen aquí; las públicas se publican en el canal de la interacción.
//
//   node probar.js miembros
//   node probar.js comando NOMBRE [--como ID_USUARIO] [--canal NOMBRE_CANAL] [clave=valor ...]
//   node probar.js boton CUSTOM_ID --mensaje ID_MENSAJE [--como ID] [--canal NOMBRE]
//   node probar.js autocompletar NOMBRE foco=TEXTO
//   node probar.js modal CUSTOM_ID [--como ID] [--canal NOMBRE] [campo=valor ...]
//   node probar.js borrar --canal NOMBRE ID_MENSAJE ...     (limpieza de mensajes de prueba)
//   node probar.js tarea NOMBRE_MODULO.FUNCION              (llama a una función exportada en «pruebas» del módulo)
// Opciones de usuario: el id. --simulacro: /silenciar, /expulsar y /banear no llegan a aplicar la sanción.
// Por defecto actúa como el dueño del servidor y en #registro-bot.
const { conectar, leerEstado } = require('./comun');
const { crearContexto, cargarModulos, enrutar } = require('./nucleo');

const args = process.argv.slice(2);
const bandera = (n) => { const k = args.indexOf(n); if (k < 0) return null; const v = args[k + 1]; args.splice(k, 2); return v; };
const simulacro = args.includes('--simulacro') && (args.splice(args.indexOf('--simulacro'), 1), true);

(async () => {
  const como = bandera('--como');
  const canalNombre = bandera('--canal') || 'registro-bot';
  const idMensaje = bandera('--mensaje');
  const [accion, nombre, ...resto] = args;
  const { client, guild } = await conectar({ soloRest: true });
  const ctx = crearContexto({ client, guild, estado: leerEstado() });
  ctx.simulacro = simulacro;
  const modulos = cargarModulos(ctx);

  if (accion === 'miembros') {
    const ms = await guild.members.list({ limit: 1000 });
    for (const m of ms.values()) console.log(`${m.id}  ${m.user.username}${m.user.bot ? ' (bot)' : ''}  [${m.roles.cache.filter((r) => r.id !== guild.id).map((r) => r.name).join(', ')}]`);
    return salir(client);
  }
  const canal = ctx.canal(canalNombre) || guild.channels.cache.get(canalNombre);
  if (!canal) throw new Error(`No existe el canal ${canalNombre}`);
  if (accion === 'borrar') {
    for (const id of [nombre, ...resto]) await canal.messages.delete(id).then(() => console.log(`borrado ${id}`), (e) => console.log(`${id}: ${e.message}`));
    return salir(client);
  }
  if (accion === 'tarea') {
    const [mod, fn] = nombre.split('.');
    const m = modulos.find((x) => x.nombre === mod);
    console.log(await m.pruebas[fn](...resto));
    return salir(client);
  }

  const member = await guild.members.fetch(como || guild.ownerId);
  const valores = Object.fromEntries(resto.map((kv) => { const k = kv.indexOf('='); return [kv.slice(0, k), kv.slice(k + 1)]; }));
  const i = await interaccion({ client, guild, member, canal, accion, nombre, valores, idMensaje });
  await enrutar(ctx, modulos, i);
  // los módulos pueden dejar trabajo en segundo plano (registro, ediciones): un respiro antes de cerrar
  await new Promise((ok) => setTimeout(ok, 1500));
  salir(client);
})().catch((e) => { console.error('ERROR:', e); process.exit(1); });

function salir(client) { client.destroy(); process.exit(0); }

async function interaccion({ client, guild, member, canal, accion, nombre, valores, idMensaje }) {
  const mostrar = (que, p) => {
    const t = typeof p === 'string' ? p : [p.content, ...(p.embeds || []).map((e) => {
      const j = e.toJSON ? e.toJSON() : e;
      return `[embed] ${j.title || ''}\n${j.description || ''}\n${(j.fields || []).map((f) => `  ${f.name}: ${f.value}`).join('\n')}`;
    }), ...(p.components || []).map((c) => `[botones] ${(c.toJSON ? c.toJSON() : c).components.map((b) => b.label || b.custom_id || b.type).join(' | ')}`)].filter(Boolean).join('\n');
    console.log(`── ${que} ──\n${t}\n`);
  };
  const efimera = (p) => typeof p === 'object' && (p.flags === 64 || (p.flags && Number(p.flags) & 64) || p.ephemeral);
  const publicar = async (que, p) => {
    if (typeof p === 'string') p = { content: p };
    mostrar(que + (efimera(p) ? ' (efímera)' : ''), p);
    if (efimera(p)) return null;
    const { flags, ...resto } = p;
    return canal.send(resto);
  };
  let respuesta = null;
  const mensaje = idMensaje ? await canal.messages.fetch(idMensaje) : null;
  const i = {
    client, guild, guildId: guild.id, member, user: member.user, channel: canal, channelId: canal.id,
    commandName: nombre, customId: nombre, message: mensaje, deferred: false, replied: false, createdTimestamp: Date.now(),
    isChatInputCommand: () => accion === 'comando', isAutocomplete: () => accion === 'autocompletar',
    async respond(l) { console.log(`── sugerencias ──\n${l.map((x) => `  ${x.name} → ${x.value}`).join('\n')}\n`); },
    isButton: () => accion === 'boton', isModalSubmit: () => accion === 'modal',
    async reply(p) { this.replied = true; respuesta = await publicar('respuesta', p); return respuesta; },
    async deferReply(p) { this.deferred = true; if (p && efimera(p)) this._efimera = true; },
    async deferUpdate() { this.deferred = true; },
    async editReply(p) { if (typeof p === 'string') p = { content: p }; return publicar('respuesta', this._efimera ? { ...p, flags: 64 } : p); },
    async followUp(p) { return publicar('seguimiento', p); },
    async update(p) { this.replied = true; mostrar('actualiza el mensaje', p); return mensaje.edit(p); },
    async showModal(m) { const j = m.toJSON(); console.log(`── formulario «${j.title}» (${j.custom_id}) ──\n${j.components.map((c) => '  ' + (c.components?.[0]?.custom_id || c.component?.custom_id) + ': ' + (c.components?.[0]?.label || c.label)).join('\n')}\n`); },
    fields: { getTextInputValue: (k) => valores[k] ?? '' },
    options: {
      getString: (k, req) => { const v = valores[k]; if (v == null && req) throw new Error(`falta ${k}`); return v ?? null; },
      getInteger: (k, req) => { const v = valores[k]; if (v == null && req) throw new Error(`falta ${k}`); return v == null ? null : Number(v); },
      getNumber: (k) => (valores[k] == null ? null : Number(valores[k])),
      getBoolean: (k) => (valores[k] == null ? null : valores[k] === 'si' || valores[k] === 'true'),
      getUser: (k) => (valores[k] ? client.users.cache.get(valores[k]) : null),
      getMember: (k) => (valores[k] ? guild.members.cache.get(valores[k]) : null),
      getSubcommand: () => valores._sub || null,
      getFocused: () => valores.foco ?? '',
    },
  };
  for (const [k, v] of Object.entries(valores)) {
    if (/^\d{17,20}$/.test(v)) {
      await client.users.fetch(v).catch(() => null);
      await guild.members.fetch(v).catch(() => null);
    }
  }
  return i;
}
