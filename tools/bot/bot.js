// El Faro en marcha: botones, formularios y comandos de barra de todos los módulos, #novedades → web (noticias.js),
// estado del servidor, crónicas y vínculos con el juego (juego.js), y registro en #registro-bot.
// Lo que usa la BD (noticias, sanciones, juego, sorteos y grupos) solo funciona si hay DB_HOST; sin ella el bot sigue con lo demás.
//   node bot.js
const { conectar, leerEstado } = require('./comun');
const { enchufarAlBot } = require('./noticias');
const { crearContexto, cargarModulos, enrutar } = require('./nucleo');

(async () => {
  const conBd = !!process.env.DB_HOST;
  const { client, guild } = await conectar({ mensajes: true, miembros: true });
  const ctx = crearContexto({ client, guild, estado: leerEstado() });
  const modulos = cargarModulos(ctx);

  // Comandos de barra del servidor (guild commands): se sobrescriben enteros con los de los módulos en cada arranque.
  const defs = modulos.flatMap((m) => m.comandos || []).map((c) => c.toJSON());
  await guild.commands.set(defs);
  console.log(`Comandos registrados: ${defs.map((d) => '/' + d.name).join(' ')}`);

  client.on('interactionCreate', (i) => { if (i.guildId === guild.id) enrutar(ctx, modulos, i); });
  for (const m of modulos) {
    for (const [evento, fn] of Object.entries(m.eventos || {})) {
      client.on(evento, (...a) => Promise.resolve(fn(...a)).catch((e) => console.error(`[${m.nombre}] ${evento}:`, e.message)));
    }
  }

  if (conBd) {
    await enchufarAlBot({ client, guild, estado: ctx.estado, registrar: ctx.registrar }).catch(async (e) => {
      console.error('[noticias] no arrancaron:', e.message);
      await ctx.registrar(`⚠️ Las noticias de #novedades no se pasan a la web: ${e.message}`);
    });
  }
  for (const m of modulos) {
    if (m.arrancar) await Promise.resolve(m.arrancar()).catch((e) => console.error(`[${m.nombre}] no arrancó:`, e.message));
  }

  const parar = async () => { for (const m of modulos) m.parar?.(); await client.destroy(); process.exit(0); };
  process.on('SIGINT', parar);
  process.on('SIGTERM', parar);
  console.log(`El Faro en marcha como ${client.user.tag} en «${guild.name}».`);
})().catch((e) => { console.error('ERROR:', e.message); process.exit(1); });
