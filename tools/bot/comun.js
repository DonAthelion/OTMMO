// Utilidades compartidas: lee .env.local (sin imprimirlo nunca) y abre el cliente de Discord.
const path = require('node:path');
const fs = require('node:fs');
const { Client, ClientUser, GatewayIntentBits, Partials, Routes } = require('discord.js');

const DIR = __dirname;
const ESTADO = path.join(DIR, 'estado.json');

function cargarEntorno() {
  const archivo = path.join(DIR, '.env.local');
  if (!process.env.DISCORD_BOT_TOKEN && fs.existsSync(archivo)) process.loadEnvFile(archivo);
  for (const k of ['DISCORD_BOT_TOKEN', 'DISCORD_GUILD_ID']) {
    if (!process.env[k]) throw new Error(`Falta ${k} (tools/bot/.env.local o variable de entorno)`);
  }
}

// mensajes = true: además lee los mensajes de los canales (para #novedades → web). Necesita el intent privilegiado
// «Message Content» activado en el portal de desarrolladores (lo está: ver discord/bot.md).
// miembros = true: avisos de entradas (anti-raid). Intent privilegiado «Server Members» (activado).
// soloRest = true: sin sesión con Discord (no recibe eventos ni botones), solo la API REST. Para construir.js, arbol.js y
// probar.js mientras el bot está en marcha: nunca dos sesiones abiertas con el mismo token.
async function conectar({ mensajes = false, miembros = false, soloRest = false } = {}) {
  cargarEntorno();
  const intents = [GatewayIntentBits.Guilds];
  if (mensajes) intents.push(GatewayIntentBits.GuildMessages, GatewayIntentBits.MessageContent);
  if (miembros) intents.push(GatewayIntentBits.GuildMembers);
  const client = new Client({ intents: soloRest ? [] : intents, partials: mensajes ? [Partials.Message, Partials.Channel] : [] });
  if (soloRest) {
    client.token = process.env.DISCORD_BOT_TOKEN;
    client.rest.setToken(client.token);
    client.user = new ClientUser(client, await client.rest.get(Routes.user()));
  } else {
    await client.login(process.env.DISCORD_BOT_TOKEN);
    await new Promise((ok) => (client.isReady() ? ok() : client.once('clientReady', ok)));
  }
  const guild = await client.guilds.fetch(process.env.DISCORD_GUILD_ID);
  await guild.channels.fetch();
  await guild.roles.fetch();
  if (soloRest) await guild.members.fetch(client.user.id);
  return { client, guild };
}

function leerEstado() {
  try { return JSON.parse(fs.readFileSync(ESTADO, 'utf8')); } catch { return { roles: {}, canales: {}, mensajes: {} }; }
}
function guardarEstado(e) { fs.writeFileSync(ESTADO, JSON.stringify(e, null, 2) + '\n'); }

module.exports = { conectar, leerEstado, guardarEstado };
