// Lee el servidor por la API y muestra el árbol de roles, canales y permisos (solo lectura).
//   node arbol.js
const { PermissionsBitField, ChannelType: T } = require('discord.js');
const { conectar } = require('./comun');

const TIPO = { [T.GuildText]: '#', [T.GuildAnnouncement]: '📢#', [T.GuildForum]: '🗂#', [T.GuildVoice]: '🔊 ' };
const lista = (b) => new PermissionsBitField(b).toArray().map((p) => p.replace('ViewChannel', 'Ver').replace('SendMessages', 'Escribir')).join(',');

(async () => {
  const { client, guild } = await conectar({ soloRest: true });
  const dueno = await guild.fetchOwner();
  const nombre = (id) => guild.roles.cache.get(id)?.name ?? `usuario ${id}`;
  console.log(`${guild.name}  (Comunidad: ${guild.features.includes('COMMUNITY') ? 'sí' : 'no'}; dueño: ${dueno.user.username}, roles: ${dueno.roles.cache.filter((r) => r.name !== '@everyone').map((r) => r.name).join(', ')})\n\nRoles (de mayor a menor):`);
  for (const r of guild.roles.cache.sort((a, b) => b.position - a.position).values()) {
    const p = r.permissions.has('Administrator') ? 'Administrador' : r.name === '@everyone' ? 'base' : lista(r.permissions.bitfield) || 'sin permisos';
    console.log(`  ${r.name}  ${r.hexColor}  [${p}]`);
  }
  const perms = (c) => c.permissionOverwrites.cache.map((o) => `${nombre(o.id)}${o.allow.bitfield ? ' +' + lista(o.allow.bitfield) : ''}${o.deny.bitfield ? ' -' + lista(o.deny.bitfield) : ''}`).join(' | ');
  console.log('\nCanales:');
  const cats = guild.channels.cache.filter((c) => c.type === T.GuildCategory).sort((a, b) => a.position - b.position);
  for (const cat of cats.values()) {
    console.log(`▸ ${cat.name}   {${perms(cat)}}`);
    const hijos = guild.channels.cache.filter((c) => c.parentId === cat.id).sort((a, b) => (a.type === T.GuildVoice) - (b.type === T.GuildVoice) || a.position - b.position);
    for (const c of hijos.values()) console.log(`    ${TIPO[c.type] ?? '?'}${c.name}${c.availableTags?.length ? '  etiquetas: ' + c.availableTags.map((t) => t.name).join(', ') : ''}   {${perms(c)}}`);
  }
  await client.destroy();
})().catch((e) => { console.error('ERROR:', e.message); process.exit(1); });
