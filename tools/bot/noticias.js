// Noticias: #novedades de Discord es la fuente única; la web (tabla myaac_news de MyAAC) es un reflejo.
//
//   Publicar o editar en #novedades (staff: Fundador, Equipo de Valdren, o el propio bot) → crea o actualiza la noticia.
//   Borrar el mensaje → la noticia se oculta (hide = 1) y sus imágenes se borran de la web.
//   Al arrancar (y en cada sesión nueva con Discord) se repasa el canal entero: lo que cambió estando apagado se aplica.
//
// Las imágenes (adjuntos y la imagen de cada embed) se descargan a NOTICIAS_DIR, que la portada sirve en NOTICIAS_URL:
// nunca se enlaza el CDN de Discord, cuyos enlaces caducan. Relación mensaje → noticia: tabla otmmo_noticias_discord.
//
// Uso suelto (sin abrir sesión con Discord, solo la API REST; no responde botones):
//   node noticias.js --sincronizar          importa/actualiza todo el canal y oculta lo borrado
//   node noticias.js --sincronizar --seco   solo muestra qué publicaría, sin tocar la BD ni el disco
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');

const DIR_IMG = process.env.NOTICIAS_DIR || path.join(__dirname, 'noticias-img');
const URL_IMG = (process.env.NOTICIAS_URL || '/images/noticias/').replace(/\/?$/, '/');
const ROLES_AUTORES = ['Fundador', 'Equipo de Valdren'];
const TIPOS_IMG = { 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp', 'image/gif': 'gif' };
const MAX_IMG = 15 * 1024 * 1024;
const MAX_TITULO = 100; // myaac_news.title es varchar(100)
const MAX_EXTRACTO = 240; // myaac_news.article_text es varchar(300)

// --- Mensaje → forma común ------------------------------------------------------------------------------------------
// Dos orígenes: un Message de discord.js (bot en marcha) o el JSON crudo de la API (modo suelto).
function desdeDiscordJs(m) {
  return {
    id: m.id,
    autor: m.author?.id || null,
    webhook: !!m.webhookId,
    creado: m.createdTimestamp,
    editado: m.editedTimestamp || null,
    contenido: m.content || '',
    embeds: m.embeds.map((e) => e.data || e),
    adjuntos: [...m.attachments.values()].map((a) => ({ id: a.id, url: a.url, nombre: a.name, tipo: a.contentType, tam: a.size })),
  };
}
function desdeApi(m) {
  return {
    id: m.id,
    autor: m.author?.id || null,
    webhook: !!m.webhook_id,
    creado: Date.parse(m.timestamp),
    editado: m.edited_timestamp ? Date.parse(m.edited_timestamp) : null,
    contenido: m.content || '',
    embeds: m.embeds || [],
    adjuntos: (m.attachments || []).map((a) => ({ id: a.id, url: a.url, nombre: a.filename, tipo: a.content_type, tam: a.size })),
  };
}

// --- Markdown de Discord → HTML -------------------------------------------------------------------------------------
const esc = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const urlVisible = (u) => u.replace(/^https?:\/\//, '').replace(/\/$/, '');
const fechaCorta = (seg) => new Date(seg * 1000).toLocaleDateString('es-MX', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'America/Mexico_City' });

function enLinea(texto, ctx) {
  const guardado = [];
  const guardar = (html) => `\u0000${guardado.push(html) - 1}\u0000`;
  let s = esc(texto);
  s = s.replace(/`([^`\n]+)`/g, (_, c) => guardar(`<code>${c}</code>`));
  s = s.replace(/\[([^\]\n]+)\]\(&lt;?(https?:\/\/[^\s)]+?)(?:&gt;)?\)/g, (_, t, u) => guardar(`<a href="${u}">${t}</a>`));
  s = s.replace(/&lt;(https?:\/\/[^\s]+?)&gt;/g, '$1'); // <https://...> = enlace sin vista previa
  s = s.replace(/https?:\/\/[^\s<]*[^\s<.,;:!?)\]'"]/g, (u) => guardar(`<a href="${u}">${esc(urlVisible(u.replace(/&amp;/g, '&')))}</a>`));
  s = s.replace(/&lt;#(\d+)&gt;/g, (_, id) => '#' + esc(ctx.canal(id) || 'canal'));
  s = s.replace(/&lt;@&amp;(\d+)&gt;/g, (_, id) => '@' + esc(ctx.rol(id) || 'rol'));
  s = s.replace(/&lt;@!?(\d+)&gt;/g, (_, id) => '@' + esc(ctx.usuario(id) || 'alguien'));
  s = s.replace(/&lt;a?:\w+:\d+&gt;/g, '');
  s = s.replace(/&lt;t:(\d+)(?::[tTdDfFR])?&gt;/g, (_, t) => fechaCorta(Number(t)));
  s = s.replace(/@(everyone|here)\b/g, '');
  s = s.replace(/\*\*\*(.+?)\*\*\*/g, '<strong><em>$1</em></strong>')
    .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
    .replace(/__(.+?)__/g, '<u>$1</u>')
    .replace(/(^|[^\w*])\*(?!\s)(.+?)\*(?![\w*])/g, '$1<em>$2</em>')
    .replace(/(^|[^\w])_(?!\s)(.+?)_(?!\w)/g, '$1<em>$2</em>')
    .replace(/~~(.+?)~~/g, '<s>$1</s>')
    .replace(/\|\|(.+?)\|\|/g, '$1');
  while (/\u0000\d+\u0000/.test(s)) s = s.replace(/\u0000(\d+)\u0000/g, (_, i) => guardado[i]);
  return s.trim();
}

function marcadoAHtml(texto, ctx) {
  const out = [];
  let parrafo = [];
  let lista = null;
  let cita = [];
  let codigo = null;
  const cerrarParrafo = () => { if (parrafo.length) out.push(`<p>${parrafo.map((l) => enLinea(l, ctx)).join('<br>')}</p>`); parrafo = []; };
  const cerrarLista = () => { if (lista) out.push(`<${lista.tipo}>${lista.items.map((i) => `<li>${enLinea(i, ctx)}</li>`).join('')}</${lista.tipo}>`); lista = null; };
  const cerrarCita = () => { if (cita.length) out.push(`<blockquote>${marcadoAHtml(cita.join('\n'), ctx)}</blockquote>`); cita = []; };
  const cerrar = () => { cerrarParrafo(); cerrarLista(); cerrarCita(); };
  const item = (tipo, t) => { cerrarParrafo(); if (!lista || lista.tipo !== tipo) { cerrarLista(); lista = { tipo, items: [] }; } lista.items.push(t); };
  for (const l of String(texto).replace(/\r/g, '').split('\n')) {
    if (codigo) {
      if (/^\s*```/.test(l)) { out.push(`<pre><code>${esc(codigo.join('\n'))}</code></pre>`); codigo = null; } else codigo.push(l);
      continue;
    }
    if (/^\s*```/.test(l)) { cerrar(); codigo = []; continue; }
    if (!l.trim()) { cerrar(); continue; }
    let m = /^>>?>? ?(.*)$/.exec(l);
    if (m) { cerrarParrafo(); cerrarLista(); cita.push(m[1]); continue; }
    cerrarCita();
    if ((m = /^(#{1,3}) +(.+)$/.exec(l))) { cerrar(); const n = m[1].length + 1; out.push(`<h${n}>${enLinea(m[2], ctx)}</h${n}>`); continue; }
    if ((m = /^-# +(.+)$/.exec(l))) { cerrar(); out.push(`<p class="nota">${enLinea(m[1], ctx)}</p>`); continue; }
    if ((m = /^\s*[-*•] +(.+)$/.exec(l))) { item('ul', m[1]); continue; }
    if ((m = /^\s*\d+[.)] +(.+)$/.exec(l))) { item('ol', m[1]); continue; }
    cerrarLista();
    parrafo.push(l);
  }
  if (codigo) out.push(`<pre><code>${esc(codigo.join('\n'))}</code></pre>`);
  cerrar();
  return out.join('\n');
}

// Texto plano (para el título y el extracto).
function plano(texto) {
  return String(texto)
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/<(?:a?:\w+:\d+|[@#][!&]?\d+|t:\d+(?::\w)?)>/g, '')
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
    .replace(/<?https?:\/\/\S+>?/g, '')
    .replace(/^\s*(?:#{1,3}|-#|>{1,3}|[-*•]|\d+[.)])\s+/gm, '')
    .replace(/(\*\*\*|\*\*|__|~~|\|\||[*_`])/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}
function cortar(t, max) {
  if (t.length <= max) return t;
  const c = t.slice(0, max - 1);
  return c.slice(0, Math.max(c.lastIndexOf(' '), max * 0.6)).replace(/[\s,;:.]+$/, '') + '…';
}

// Mensaje (forma común) → noticia: título, cuerpo en HTML (sin imágenes), imágenes por orden, extracto.
function convertir(n, ctx) {
  const ricos = n.embeds.filter((e) => !e.type || e.type === 'rich');
  let titulo = '';
  const partes = [];
  let contenido = n.contenido.trim();
  const conTitulo = ricos.find((e) => e.title);
  if (conTitulo) {
    titulo = conTitulo.title;
  } else if (contenido) {
    const lineas = contenido.split('\n');
    const i = lineas.findIndex((l) => l.trim());
    titulo = plano(lineas[i]);
    contenido = lineas.slice(i + 1).join('\n').trim();
  }
  if (contenido) partes.push(contenido);
  for (const e of ricos) {
    if (e.title && e !== conTitulo) partes.push(`## ${e.title}`);
    if (e.description) partes.push(e.description);
    for (const f of e.fields || []) partes.push(`### ${f.name}\n${f.value}`);
  }
  const fuente = partes.join('\n\n');

  const imagenes = [];
  const vistas = new Set();
  const poner = (url, tipo) => {
    if (!url || !/^https:\/\//.test(url)) return;
    const clave = url.split('?')[0];
    if (vistas.has(clave)) return;
    vistas.add(clave);
    imagenes.push({ url, clave, tipo: tipo || null });
  };
  for (const a of n.adjuntos) if (a.tipo && TIPOS_IMG[a.tipo.split(';')[0]] && a.tam <= MAX_IMG) poner(a.url, a.tipo);
  for (const e of n.embeds) {
    if (!e.type || e.type === 'rich') poner(e.image?.url, e.image?.content_type);
    else if (e.type === 'image') poner(e.image?.url || e.thumbnail?.url || e.url);
  }

  titulo = cortar(plano(titulo) || 'Novedad', MAX_TITULO);
  return {
    titulo,
    cuerpo: marcadoAHtml(fuente, ctx),
    extracto: cortar(plano(fuente), MAX_EXTRACTO),
    imagenes,
    huella: crypto.createHash('sha1').update(JSON.stringify([titulo, fuente, imagenes.map((i) => i.clave)])).digest('hex'),
  };
}

// --- Imágenes -------------------------------------------------------------------------------------------------------
async function descargar(img) {
  const r = await fetch(img.url, { signal: AbortSignal.timeout(30000) });
  if (!r.ok) throw new Error(`imagen ${r.status}`);
  const tipo = (r.headers.get('content-type') || img.tipo || '').split(';')[0].trim();
  const ext = TIPOS_IMG[tipo];
  if (!ext) throw new Error(`tipo de imagen no admitido: ${tipo || '?'}`);
  const buf = Buffer.from(await r.arrayBuffer());
  if (buf.length > MAX_IMG) throw new Error('imagen demasiado grande');
  return { buf, ext };
}

async function guardarImagenes(mensajeId, imagenes) {
  fs.mkdirSync(DIR_IMG, { recursive: true });
  const archivos = [];
  const guardar = [];
  for (const img of imagenes) {
    try {
      const { buf, ext } = await descargar(img);
      const base = `${mensajeId}-${crypto.createHash('sha1').update(buf).digest('hex').slice(0, 10)}`;
      // Capturas de 1-2 MB en PNG: se sirven en WebP (máx. 1920 px) y con una miniatura de 720 px («-m.webp») para las
      // listas. El GIF se queda tal cual (puede ser animado). Si el WebP no ahorra, se sirve el original.
      let nombre = `${base}.${ext}`;
      let datos = buf;
      if (ext !== 'gif') {
        const webp = await sharp(buf).rotate().resize({ width: 1920, withoutEnlargement: true }).webp({ quality: 88, effort: 5 }).toBuffer();
        if (webp.length < buf.length) { nombre = `${base}.webp`; datos = webp; }
      }
      escribir(nombre, () => datos);
      const mini = `${base}-m.webp`;
      await escribirAsync(mini, () => sharp(buf, { animated: false }).resize({ width: 720, withoutEnlargement: true }).webp({ quality: 82, effort: 5 }).toBuffer());
      archivos.push(nombre);
      guardar.push(nombre, mini);
    } catch (e) {
      console.error(`[noticias] ${mensajeId}: no se pudo bajar una imagen (${e.message})`);
    }
  }
  borrarImagenes(mensajeId, guardar);
  return archivos;
}

function escribir(nombre, datos) {
  const destino = path.join(DIR_IMG, nombre);
  if (fs.existsSync(destino)) return;
  fs.writeFileSync(destino + '.tmp', datos());
  fs.renameSync(destino + '.tmp', destino);
}
async function escribirAsync(nombre, datos) {
  if (fs.existsSync(path.join(DIR_IMG, nombre))) return;
  const b = await datos();
  escribir(nombre, () => b);
}

function borrarImagenes(mensajeId, salvo = []) {
  if (!fs.existsSync(DIR_IMG)) return;
  for (const f of fs.readdirSync(DIR_IMG)) {
    if (f.startsWith(`${mensajeId}-`) && !salvo.includes(f)) fs.rmSync(path.join(DIR_IMG, f), { force: true });
  }
}

function htmlImagenes(archivos, titulo) {
  return archivos.map((f, i) => `<figure class="novedad-imagen"><img src="${esc(URL_IMG + f)}" alt="${esc(`${titulo}, imagen ${i + 2}`)}" loading="lazy"></figure>`).join('\n');
}

// --- Base de datos --------------------------------------------------------------------------------------------------
async function abrirBd() {
  const mysql = require('mysql2/promise');
  for (const k of ['DB_HOST', 'DB_USER', 'DB_PASSWORD', 'DB_NAME']) if (!process.env[k]) throw new Error(`Falta ${k} para las noticias`);
  const bd = mysql.createPool({
    host: process.env.DB_HOST, port: Number(process.env.DB_PORT || 3306), user: process.env.DB_USER,
    password: process.env.DB_PASSWORD, database: process.env.DB_NAME, charset: 'utf8mb4', connectionLimit: 2,
  });
  await bd.query(`CREATE TABLE IF NOT EXISTS otmmo_noticias_discord (
    mensaje_id VARCHAR(24) NOT NULL PRIMARY KEY,
    news_id INT NOT NULL,
    huella CHAR(40) NOT NULL,
    imagenes TEXT NOT NULL,
    borrado TINYINT(1) NOT NULL DEFAULT 0,
    actualizado INT NOT NULL DEFAULT 0,
    KEY news_id (news_id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  return bd;
}

// --- Sincronizador --------------------------------------------------------------------------------------------------
// ctx: { canal(id), rol(id), usuario(id) } para nombrar menciones; esAutor(idUsuario) → bool; registrar(texto).
function crearNoticias({ bd, ctx, esAutor, registrar = async () => {}, seco = false }) {
  let cola = Promise.resolve();
  const enCola = (fn) => (cola = cola.then(fn, fn).catch((e) => { console.error('[noticias]', e.message); }));

  async function fila(mensajeId) {
    if (!bd) return null;
    const [r] = await bd.query('SELECT * FROM otmmo_noticias_discord WHERE mensaje_id = ?', [mensajeId]);
    return r[0] || null;
  }

  async function publicarAhora(n) {
    if (n.webhook || !n.autor || !(await esAutor(n.autor))) return 'ignorado';
    const c = convertir(n, ctx);
    if (!c.cuerpo && !c.imagenes.length && c.titulo === 'Novedad') return 'vacío';
    if (seco) {
      console.log(`\n=== ${n.id} · ${new Date(n.creado).toISOString()} · ${c.titulo}\n${c.extracto}\n${c.imagenes.length} imagen(es)\n${c.cuerpo}`);
      return 'seco';
    }
    const f = await fila(n.id);
    const previas = f ? JSON.parse(f.imagenes || '[]') : [];
    if (f && !f.borrado && f.huella === c.huella && previas.every((a) => fs.existsSync(path.join(DIR_IMG, a)))) return 'igual';

    const archivos = await guardarImagenes(n.id, c.imagenes);
    const cuerpo = [c.cuerpo, htmlImagenes(archivos.slice(1), c.titulo)].filter(Boolean).join('\n');
    const portada = archivos[0] ? URL_IMG + archivos[0] : '';
    const ahora = Math.floor(Date.now() / 1000);
    const editado = Math.floor((n.editado || n.creado) / 1000);
    let newsId = f?.news_id;
    const [existe] = newsId ? await bd.query('SELECT id FROM myaac_news WHERE id = ?', [newsId]) : [[]];
    if (existe.length) {
      await bd.query('UPDATE myaac_news SET title = ?, body = ?, article_text = ?, article_image = ?, last_modified_date = ?, hide = 0 WHERE id = ?',
        [c.titulo, cuerpo, c.extracto, portada, editado, newsId]);
    } else {
      const [r] = await bd.query('INSERT INTO myaac_news (title, body, type, date, category, player_id, last_modified_date, article_text, article_image, hide) VALUES (?, ?, 1, ?, 1, 0, ?, ?, ?, 0)',
        [c.titulo, cuerpo, Math.floor(n.creado / 1000), editado, c.extracto, portada]);
      newsId = r.insertId;
    }
    await bd.query('REPLACE INTO otmmo_noticias_discord (mensaje_id, news_id, huella, imagenes, borrado, actualizado) VALUES (?, ?, ?, ?, 0, ?)',
      [n.id, newsId, c.huella, JSON.stringify(archivos), ahora]);
    const accion = f && existe.length ? 'actualizada' : 'publicada';
    await registrar(`📰 Noticia ${accion} en la web: «${c.titulo}» (${archivos.length} ${archivos.length === 1 ? 'imagen' : 'imágenes'})`);
    return accion;
  }

  async function ocultarAhora(mensajeId) {
    if (seco) return 'seco';
    const f = await fila(mensajeId);
    if (!f || f.borrado) return 'nada';
    await bd.query('UPDATE myaac_news SET hide = 1, last_modified_date = ? WHERE id = ?', [Math.floor(Date.now() / 1000), f.news_id]);
    await bd.query('UPDATE otmmo_noticias_discord SET borrado = 1, imagenes = ?, actualizado = ? WHERE mensaje_id = ?', ['[]', Math.floor(Date.now() / 1000), mensajeId]);
    borrarImagenes(mensajeId);
    const [t] = await bd.query('SELECT title FROM myaac_news WHERE id = ?', [f.news_id]);
    await registrar(`🗑️ Noticia retirada de la web: «${t[0]?.title || f.news_id}» (se borró en Discord)`);
    return 'oculta';
  }

  // mensajes: TODOS los del canal (forma común). Publica lo que falte o cambió y oculta lo que ya no está.
  async function sincronizarAhora(mensajes) {
    const cuenta = {};
    for (const n of [...mensajes].sort((a, b) => a.creado - b.creado)) {
      const r = await publicarAhora(n);
      cuenta[r] = (cuenta[r] || 0) + 1;
    }
    if (bd && !seco) {
      const presentes = new Set(mensajes.map((n) => n.id));
      const [vivas] = await bd.query('SELECT mensaje_id FROM otmmo_noticias_discord WHERE borrado = 0');
      for (const { mensaje_id: id } of vivas) {
        if (!presentes.has(id)) { const r = await ocultarAhora(id); cuenta[r] = (cuenta[r] || 0) + 1; }
      }
    }
    return cuenta;
  }

  return {
    publicar: (n) => enCola(() => publicarAhora(n)),
    ocultar: (id) => enCola(() => ocultarAhora(id)),
    sincronizar: (mensajes) => enCola(() => sincronizarAhora(mensajes)),
  };
}

// --- Bot en marcha (bot.js) -----------------------------------------------------------------------------------------
async function enchufarAlBot({ client, guild, estado, registrar }) {
  const canalId = estado.canales.novedades;
  if (!canalId) throw new Error('estado.json no tiene el canal novedades');
  const bd = await abrirBd();
  const idsAutores = new Set(ROLES_AUTORES.map((n) => estado.roles[n]).filter(Boolean));
  const noticias = crearNoticias({
    bd,
    registrar,
    ctx: {
      canal: (id) => guild.channels.cache.get(id)?.name,
      rol: (id) => guild.roles.cache.get(id)?.name,
      usuario: (id) => guild.members.cache.get(id)?.displayName || client.users.cache.get(id)?.username,
    },
    esAutor: async (id) => {
      if (id === client.user.id) return true;
      const m = await guild.members.fetch(id).catch(() => null);
      return !!m && m.roles.cache.some((r) => idsAutores.has(r.id) || ROLES_AUTORES.includes(r.name));
    },
  });

  async function todo() {
    const canal = await guild.channels.fetch(canalId);
    const mensajes = [];
    let antes;
    for (;;) {
      const lote = await canal.messages.fetch({ limit: 100, before: antes });
      mensajes.push(...lote.values());
      if (lote.size < 100) break;
      antes = lote.last().id;
    }
    const cuenta = await noticias.sincronizar(mensajes.map(desdeDiscordJs));
    console.log(`[noticias] canal repasado: ${mensajes.length} mensajes`, cuenta || {});
  }

  const delCanal = (m) => m.channelId === canalId;
  client.on('messageCreate', (m) => { if (delCanal(m)) noticias.publicar(desdeDiscordJs(m)); });
  client.on('messageUpdate', async (_viejo, m) => {
    if (!delCanal(m)) return;
    if (m.partial) m = await m.fetch().catch(() => null);
    if (m) noticias.publicar(desdeDiscordJs(m));
  });
  client.on('messageDelete', (m) => { if (delCanal(m)) noticias.ocultar(m.id); });
  client.on('messageDeleteBulk', (col, canal) => { if (canal.id === canalId) for (const id of col.keys()) noticias.ocultar(id); });
  // Sesión nueva con Discord (no una reanudación): pudo perderse algún evento, se repasa el canal.
  let primera = true;
  client.on('shardReady', () => { if (primera) { primera = false; return; } todo().catch((e) => console.error('[noticias]', e.message)); });
  await todo();
}

// --- Modo suelto: solo REST ---------------------------------------------------------------------------------------
async function modoSuelto() {
  const args = process.argv.slice(2);
  if (!args.includes('--sincronizar')) {
    console.log('Uso: node noticias.js --sincronizar [--seco]');
    process.exit(2);
  }
  const seco = args.includes('--seco');
  const archivo = path.join(__dirname, '.env.local');
  if (!process.env.DISCORD_BOT_TOKEN && fs.existsSync(archivo)) process.loadEnvFile(archivo);
  if (!process.env.DISCORD_BOT_TOKEN || !process.env.DISCORD_GUILD_ID) throw new Error('Falta DISCORD_BOT_TOKEN o DISCORD_GUILD_ID');
  const estado = JSON.parse(fs.readFileSync(path.join(__dirname, 'estado.json'), 'utf8'));
  const api = async (ruta) => {
    const r = await fetch(`https://discord.com/api/v10${ruta}`, { headers: { Authorization: `Bot ${process.env.DISCORD_BOT_TOKEN}` } });
    if (!r.ok) { const e = new Error(`API ${r.status} en ${ruta.replace(/\d{6,}/g, '…')}`); e.status = r.status; throw e; }
    return r.json();
  };
  const g = process.env.DISCORD_GUILD_ID;
  const yo = await api('/users/@me');
  const canales = new Map((await api(`/guilds/${g}/channels`)).map((c) => [c.id, c.name]));
  const roles = new Map((await api(`/guilds/${g}/roles`)).map((r) => [r.id, r.name]));
  const autores = new Map();
  const esAutor = async (id) => {
    if (id === yo.id) return true;
    if (!autores.has(id)) {
      const m = await api(`/guilds/${g}/members/${id}`).catch(() => null);
      autores.set(id, !!m && m.roles.some((r) => ROLES_AUTORES.includes(roles.get(r))));
    }
    return autores.get(id);
  };
  const crudos = [];
  let antes = '';
  for (;;) {
    const lote = await api(`/channels/${estado.canales.novedades}/messages?limit=100${antes ? `&before=${antes}` : ''}`);
    crudos.push(...lote);
    if (lote.length < 100) break;
    antes = lote[lote.length - 1].id;
  }
  const bd = seco ? null : await abrirBd();
  const noticias = crearNoticias({
    bd, seco,
    ctx: { canal: (id) => canales.get(id), rol: (id) => roles.get(id), usuario: () => null },
    esAutor,
    registrar: async (t) => console.log(t),
  });
  const cuenta = await noticias.sincronizar(crudos.map(desdeApi));
  console.log(`\n${crudos.length} mensajes en #novedades:`, cuenta);
  if (bd) await bd.end();
}

module.exports = { enchufarAlBot, crearNoticias, convertir, marcadoAHtml, desdeApi, desdeDiscordJs };

if (require.main === module) modoSuelto().catch((e) => { console.error('ERROR:', e.message); process.exit(1); });
