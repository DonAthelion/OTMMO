// Construye el servidor según plantilla.js.
//   node construir.js --plan     muestra lo que haría, sin tocar nada
//   node construir.js --aplicar  lo aplica (idempotente; nunca borra canales, roles ni mensajes)
const crypto = require('node:crypto');
const { GuildVerificationLevel, GuildExplicitContentFilter } = require('discord.js');
const { conectar, leerEstado, guardarEstado } = require('./comun');
const { P, T, STAFF, ROLES, CATEGORIAS } = require('./plantilla');
const { mensajesFijos } = require('./mensajes');
const automod = require('./automod');

const modo = process.argv.includes('--aplicar') ? 'aplicar' : process.argv.includes('--plan') ? 'plan' : null;
if (!modo) { console.log('Uso: node construir.js --plan | --aplicar'); process.exit(2); }
const APLICAR = modo === 'aplicar';

let cambios = 0;
const accion = (t) => { cambios++; console.log(`  ${APLICAR ? '✔' : '+'} ${t}`); };
const ok = (t) => console.log(`  · ${t}`);
const color = (hex) => (hex ? parseInt(hex.slice(1), 16) : 0);
const bits = (lista) => lista.reduce((a, b) => a | b, 0n);
const NOMBRE_TIPO = { [T.GuildText]: 'texto', [T.GuildAnnouncement]: 'anuncios', [T.GuildForum]: 'foro', [T.GuildVoice]: 'voz', [T.GuildCategory]: 'categoría' };
const NECESITA_COMUNIDAD = new Set([T.GuildAnnouncement, T.GuildForum]);

let estado = null;
(async () => {
  const { client, guild } = await conectar({ soloRest: true });
  estado = leerEstado();
  console.log(`Servidor: ${guild.name} — modo ${modo.toUpperCase()}\n`);

  // ---------- Roles ----------
  console.log('Roles');
  const rol = {};
  for (const def of ROLES) {
    let r = guild.roles.cache.get(estado.roles[def.nombre]) || guild.roles.cache.find((x) => x.name === def.nombre && !x.managed);
    const datos = { name: def.nombre, colors: { primaryColor: color(def.color) }, hoist: def.hoist, permissions: bits(def.permisos), mentionable: false };
    if (!r) {
      accion(`crear rol «${def.nombre}»`);
      if (APLICAR) r = await guild.roles.create({ ...datos, reason: 'El Faro: plantilla' });
    } else {
      const dif = [];
      if (r.colors.primaryColor !== datos.colors.primaryColor) dif.push('color');
      if (r.hoist !== datos.hoist) dif.push('separado');
      if (r.permissions.bitfield !== datos.permissions) dif.push('permisos');
      if (dif.length) { accion(`ajustar rol «${def.nombre}» (${dif.join(', ')})`); if (APLICAR) await r.edit({ ...datos, reason: 'El Faro: plantilla' }); }
      else ok(`rol «${def.nombre}» ya está`);
    }
    if (r) { rol[def.nombre] = r; estado.roles[def.nombre] = r.id; }
  }

  // Orden: como en la plantilla, debajo del rol del bot.
  const tope = guild.members.me.roles.highest;
  const existentes = ROLES.map((d) => rol[d.nombre]).filter(Boolean);
  const ordenado = existentes.every((r, i) => i === 0 || existentes[i - 1].position > r.position);
  if (existentes.some((r) => r.position >= tope.position)) console.log(`  ! hay roles por encima de «${tope.name}»: el bot no puede ordenarlos`);
  else if (!ordenado || existentes.length < ROLES.length) {
    accion('ordenar roles según la plantilla');
    if (APLICAR) await guild.roles.setPositions(ROLES.map((d, i) => ({ role: rol[d.nombre].id, position: ROLES.length - i })));
  } else ok('orden de roles correcto');

  // Fundador al dueño del servidor.
  const dueno = await guild.fetchOwner();
  if (!rol.Fundador || !dueno.roles.cache.has(rol.Fundador.id)) {
    accion(`dar «Fundador» al dueño (${dueno.user.username})`);
    if (APLICAR) await dueno.roles.add(rol.Fundador, 'El Faro: dueño del servidor');
  } else ok(`el dueño (${dueno.user.username}) ya es Fundador`);

  // ---------- Permisos ----------
  const VER = P.ViewChannel;
  const ESCRIBIR = bits([P.SendMessages, P.SendMessagesInThreads, P.CreatePublicThreads, P.CreatePrivateThreads]);
  function permisos(cat, canal) {
    const m = new Map();
    const pon = (id, allow = 0n, deny = 0n) => { if (!id) return; const o = m.get(id) || { allow: 0n, deny: 0n }; m.set(id, { allow: (o.allow | allow) & ~deny, deny: (o.deny | deny) & ~allow }); };
    const todos = guild.roles.everyone.id;
    if (canal?.todos) pon(todos, VER); else pon(todos, 0n, VER);
    if (cat.acceso === 'publico') pon(rol.Viajero?.id, VER);
    for (const s of STAFF) pon(rol[s]?.id, VER);
    if (canal?.soloLectura) { pon(todos, 0n, ESCRIBIR); for (const s of STAFF) pon(rol[s]?.id, ESCRIBIR); }
    return m;
  }
  const clavePerm = (m) => [...m].map(([id, o]) => `${id}:${o.allow}:${o.deny}`).sort().join('|');
  const actuales = (ch) => new Map(ch.permissionOverwrites.cache.map((o) => [o.id, { allow: o.allow.bitfield, deny: o.deny.bitfield }]));
  const comoLista = (m) => [...m].map(([id, o]) => ({ id, allow: o.allow, deny: o.deny, type: 0 }));
  async function revisarPermisos(ch, deseado, etiqueta) {
    if (!ch) return;
    if (clavePerm(actuales(ch)) === clavePerm(deseado)) return;
    accion(`ajustar permisos de ${etiqueta}`);
    if (APLICAR) await ch.permissionOverwrites.set(comoLista(deseado), 'El Faro: plantilla');
  }

  // ---------- Categorías y canales ----------
  const canal = {}; // nombre -> canal
  const pendientesComunidad = [];
  const tieneComunidad = () => guild.features.includes('COMMUNITY');

  async function asegurarCanal(cat, catCh, def) {
    const porId = guild.channels.cache.get(estado.canales[def.nombre]);
    let ch = porId || guild.channels.cache.find((c) => c.name === def.nombre && c.type === def.tipo);
    if (!ch && def.tipo === T.GuildAnnouncement) ch = guild.channels.cache.find((c) => c.name === def.nombre && c.type === T.GuildText);
    if (!ch && def.reutilizarVoz) {
      ch = guild.channels.cache.find((c) => c.name === def.reutilizarVoz && c.type === T.GuildVoice);
      if (ch) { accion(`renombrar voz «${def.reutilizarVoz}» → «${def.nombre}»`); if (APLICAR) ch = await ch.setName(def.nombre, 'El Faro: plantilla'); }
    }
    const etiqueta = `${NOMBRE_TIPO[def.tipo]} ${def.tipo === T.GuildVoice ? def.nombre : '#' + def.nombre}`;
    if (!ch) {
      if (NECESITA_COMUNIDAD.has(def.tipo) && !tieneComunidad()) {
        if (!APLICAR) accion(`crear ${etiqueta} en ${cat.nombre} (tras activar Comunidad)`);
        pendientesComunidad.push([cat, catCh, def]);
        return;
      }
      accion(`crear ${etiqueta} en ${cat.nombre}`);
      if (APLICAR) {
        ch = await guild.channels.create({
          name: def.nombre, type: def.tipo, parent: catCh?.id, topic: def.tema || undefined,
          availableTags: def.etiquetas?.map((name) => ({ name })),
          permissionOverwrites: comoLista(permisos(cat, def)), reason: 'El Faro: plantilla',
        });
      }
    } else {
      if (ch.type === T.GuildText && def.tipo === T.GuildAnnouncement) {
        if (tieneComunidad()) { accion(`convertir #${def.nombre} en canal de anuncios`); if (APLICAR) ch = await ch.setType(T.GuildAnnouncement); }
        else { pendientesComunidad.push([cat, catCh, def]); if (!APLICAR) accion(`convertir #${def.nombre} en canal de anuncios (tras activar Comunidad)`); }
      }
      if (ch.parentId !== catCh?.id || !catCh) {
        accion(`mover ${etiqueta} a ${cat.nombre}${def.reutilizar || def.reutilizarVoz ? ' (reutilizado)' : ''}`);
        if (APLICAR && catCh) ch = await ch.setParent(catCh.id, { lockPermissions: false, reason: 'El Faro: plantilla' });
      }
      if (def.tema && 'topic' in ch && (ch.topic || '') !== def.tema) { accion(`poner tema de ${etiqueta}`); if (APLICAR) await ch.setTopic(def.tema); }
      if (def.etiquetas && ch.type === T.GuildForum) {
        const faltan = def.etiquetas.filter((n) => !ch.availableTags.some((t) => t.name === n));
        if (faltan.length) { accion(`añadir etiquetas a ${etiqueta}: ${faltan.join(', ')}`); if (APLICAR) await ch.setAvailableTags([...ch.availableTags, ...faltan.map((name) => ({ name }))]); }
      }
      await revisarPermisos(ch, permisos(cat, def), etiqueta);
      if (!(def.reutilizar || def.reutilizarVoz) || porId) ok(`${etiqueta} existe`);
    }
    if (ch) { canal[def.nombre] = ch; estado.canales[def.nombre] = ch.id; }
  }

  const cats = [];
  for (const cat of CATEGORIAS) {
    console.log(`\nCategoría ${cat.nombre}`);
    let catCh = guild.channels.cache.get(estado.canales['cat:' + cat.nombre])
      || guild.channels.cache.find((c) => c.type === T.GuildCategory && c.name === cat.nombre);
    if (!catCh) {
      accion(`crear categoría ${cat.nombre}`);
      if (APLICAR) catCh = await guild.channels.create({ name: cat.nombre, type: T.GuildCategory, permissionOverwrites: comoLista(permisos(cat)), reason: 'El Faro: plantilla' });
    } else await revisarPermisos(catCh, permisos(cat), `categoría ${cat.nombre}`);
    if (catCh) { estado.canales['cat:' + cat.nombre] = catCh.id; cats.push(catCh); }
    for (const def of cat.canales) await asegurarCanal(cat, catCh, def);
  }

  // ---------- Comunidad (necesaria para #anuncios y los foros) ----------
  if (pendientesComunidad.length) {
    console.log('\nComunidad');
    if (!tieneComunidad()) {
      accion('activar «Comunidad» en el servidor (verificación: correo verificado; filtro de contenido: todos; reglas: #reglas; avisos de Discord: #staff)');
      if (APLICAR) {
        await guild.edit({
          features: [...guild.features, 'COMMUNITY'],
          verificationLevel: Math.max(guild.verificationLevel, GuildVerificationLevel.Low),
          explicitContentFilter: GuildExplicitContentFilter.AllMembers,
          rulesChannel: canal.reglas.id,
          publicUpdatesChannel: canal.staff.id,
          reason: 'El Faro: canal de anuncios y foros',
        });
        await guild.fetch();
      }
    }
    if (APLICAR) for (const [cat, catCh, def] of pendientesComunidad) await asegurarCanal(cat, catCh, def);
  }

  // ---------- Orden de categorías y canales ----------
  if (APLICAR) {
    await guild.channels.fetch();
    const pos = [];
    CATEGORIAS.forEach((cat, i) => {
      const c = guild.channels.cache.get(estado.canales['cat:' + cat.nombre]);
      if (c && c.position !== i) pos.push({ channel: c.id, position: i });
      cat.canales.forEach((d, j) => { const ch = guild.channels.cache.get(estado.canales[d.nombre]); if (ch && ch.position !== j) pos.push({ channel: ch.id, position: j }); });
    });
    const propias = new Set(CATEGORIAS.map((c) => estado.canales['cat:' + c.nombre]));
    guild.channels.cache.filter((c) => c.type === T.GuildCategory && !propias.has(c.id)).sort((a, b) => a.position - b.position)
      .forEach((c) => { const i = CATEGORIAS.length + pos.length; if (c.position < CATEGORIAS.length) pos.push({ channel: c.id, position: i }); });
    if (pos.length) { accion(`ordenar categorías y canales (${pos.length})`); await guild.channels.setPositions(pos); }
  }

  // ---------- Mensajes fijos ----------
  console.log('\nMensajes');
  const mencion = (n) => (canal[n] ? `<#${canal[n].id}>` : `#${n}`);
  for (const m of mensajesFijos(mencion)) {
    const ch = canal[m.canal];
    const json = JSON.stringify({ e: m.payload.embeds.map((e) => e.toJSON()), c: m.payload.components.map((c) => c.toJSON()) });
    const hash = crypto.createHash('sha1').update(json).digest('hex');
    const guardado = estado.mensajes[m.clave] || {};
    let msj = null;
    if (ch) {
      if (guardado.id) msj = await ch.messages.fetch(guardado.id).catch(() => null);
      if (!msj) {
        const ultimos = await ch.messages.fetch({ limit: 50 }).catch(() => null);
        msj = ultimos?.find((x) => x.author.id === client.user.id && x.embeds[0]?.title === m.payload.embeds[0].data.title) || null;
      }
    }
    if (!msj) {
      accion(`publicar mensaje «${m.clave}» en #${m.canal}`);
      if (APLICAR) { msj = await ch.send(m.payload); }
    } else if (guardado.hash !== hash) {
      accion(`actualizar mensaje «${m.clave}» en #${m.canal}`);
      if (APLICAR) await msj.edit(m.payload);
    } else ok(`mensaje «${m.clave}» al día`);
    if (APLICAR && msj) estado.mensajes[m.clave] = { id: msj.id, canal: ch.id, hash };
  }

  // ---------- AutoMod (reglas nativas de Discord: automod.js y palabras-graves.txt) ----------
  console.log('\nAutoMod');
  estado.automod = estado.automod || {};
  const existentesAm = await guild.autoModerationRules.fetch();
  const propias = [...(await guild.invites.fetch().catch(() => new Map())).keys()];
  if (guild.vanityURLCode) propias.push(guild.vanityURLCode);
  const deseadas = automod.reglas({
    alerta: canal['registro-moderación']?.id,
    exentos: STAFF.map((n) => rol[n]?.id).filter(Boolean),
    propias,
  });
  for (const def of deseadas) {
    const hash = crypto.createHash('sha1').update(JSON.stringify(def)).digest('hex');
    // La «Block Mention Spam» que enseña Discord al activar Comunidad es virtual (no se puede editar: 404) y desaparece
    // al crear una propia de menciones (solo cabe una por servidor): por eso aquí no se reutiliza.
    let regla = existentesAm.get(estado.automod[def.name]?.id) || existentesAm.find((r) => r.name === def.name);
    if (!regla) {
      accion(`crear regla «${def.name}»`);
      if (APLICAR) regla = await guild.autoModerationRules.create({ ...def, reason: 'El Faro: plantilla' });
    } else if (estado.automod[def.name]?.hash !== hash || regla.name !== def.name) {
      accion(`ajustar regla «${def.name}»${regla.name !== def.name ? ` (era «${regla.name}»)` : ''}`);
      if (APLICAR) { const { triggerType, ...cambios } = def; regla = await regla.edit({ ...cambios, reason: 'El Faro: plantilla' }); }
    } else ok(`regla «${def.name}» al día`);
    if (APLICAR && regla) estado.automod[def.name] = { id: regla.id, hash };
  }

  // ---------- Categorías antiguas ----------
  console.log('\nCategorías que no son de la plantilla');
  await guild.channels.fetch();
  const nuestras = new Set(Object.entries(estado.canales).filter(([k]) => k.startsWith('cat:')).map(([, v]) => v));
  for (const c of guild.channels.cache.filter((c) => c.type === T.GuildCategory && !nuestras.has(c.id)).values()) {
    const hijos = guild.channels.cache.filter((x) => x.parentId === c.id).size;
    console.log(`  · «${c.name}»: ${hijos} canal(es)${hijos ? '' : ' (vacía; no se borra)'}`);
  }

  if (APLICAR) guardarEstado(estado);
  console.log(`\n${cambios} ${APLICAR ? 'cambio(s) aplicados' : 'cambio(s) pendientes'}.`);
  await client.destroy();
})().catch((e) => {
  console.error('ERROR:', e.message);
  if (APLICAR && estado) { guardarEstado(estado); console.error('(estado.json guardado con lo hecho hasta el error)'); }
  process.exit(1);
});
