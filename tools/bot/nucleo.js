// Lo común a bot.js (sesión con Discord) y probar.js (solo REST): el contexto que reciben los módulos y el enrutado
// de comandos, botones, formularios y autocompletado.
//
// Un módulo es function(ctx) → { nombre, comandos: [SlashCommandBuilder], comando: { nombre: fn(i) },
//   botones: [[idOPrefijo, fn(i)]], modales: [[idOPrefijo, fn(i)]], autocompletar: { nombre: fn(i) },
//   eventos: { eventoDelCliente: fn }, arrancar(), parar() }
// Un id que termina en «:» es un prefijo (faro:clase:Druida → «faro:clase:»).
const { STAFF } = require('./plantilla');
const bd = require('./bd');
const ajustes = require('./ajustes');
const { efimero } = require('./util');

const MODULOS = ['./soporte', './moderacion', './juego', './comunidad', './portador'];

function crearContexto({ client, guild, estado, registrarEn = 'registro-bot' }) {
  const rol = (n) => guild.roles.cache.get(estado.roles[n]) || guild.roles.cache.find((r) => r.name === n);
  const canal = (n) => guild.channels.cache.get(estado.canales[n]) || guild.channels.cache.find((c) => c.name === n);
  const ctx = {
    client, guild, estado, ajustes, rol, canal,
    bd: () => bd.abrir(),
    esStaff: (m) => !!m && (m.id === guild.ownerId || STAFF.some((n) => m.roles.cache.has(rol(n)?.id))),
    async registrar(texto) {
      console.log(`[registro] ${texto}`);
      await canal(registrarEn)?.send({ content: texto, allowedMentions: { parse: [] } }).catch((e) => console.error('registro:', e.message));
    },
  };
  return ctx;
}

function cargarModulos(ctx) {
  const modulos = [];
  for (const ruta of MODULOS) {
    let fabrica;
    try { fabrica = require(ruta); } catch (e) { if (e.code === 'MODULE_NOT_FOUND' && e.message.includes(ruta.slice(2))) continue; throw e; }
    const m = fabrica(ctx);
    modulos.push(m);
    Object.assign(ctx, m.exporta || {}); // p. ej. juego.js da ctx.claseVinculada a soporte.js
  }
  return modulos;
}

const casa = (lista, id) => (lista || []).find(([k]) => (k.endsWith(':') ? id.startsWith(k) : id === k))?.[1];

async function enrutar(ctx, modulos, i) {
  let fn = null;
  let que = '';
  try {
    if (i.isChatInputCommand()) { que = '/' + i.commandName; fn = modulos.find((m) => m.comando?.[i.commandName])?.comando[i.commandName]; }
    else if (i.isAutocomplete()) { que = 'autocompletar ' + i.commandName; fn = modulos.find((m) => m.autocompletar?.[i.commandName])?.autocompletar[i.commandName]; }
    else if (i.isButton()) { que = i.customId; for (const m of modulos) fn = fn || casa(m.botones, i.customId); }
    else if (i.isModalSubmit()) { que = i.customId; for (const m of modulos) fn = fn || casa(m.modales, i.customId); }
    if (fn) await fn(i);
  } catch (e) {
    console.error(`Error en ${que}:`, e);
    if (i.isAutocomplete()) return i.respond([]).catch(() => {});
    const r = { content: e.aviso || 'Algo falló; avisa al staff.', ...efimero };
    await (i.deferred || i.replied ? i.followUp(r) : i.reply(r)).catch(() => {});
    if (!e.aviso) await ctx.registrar(`⚠️ Error en ${que} (${i.user.username}): ${e.message}`);
  }
}

module.exports = { crearContexto, cargarModulos, enrutar, MODULOS };
