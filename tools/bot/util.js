// Utilidades pequeñas comunes a los módulos del bot.
const { EmbedBuilder, MessageFlags } = require('discord.js');
const { DORADO } = require('./mensajes');

const efimero = { flags: MessageFlags.Ephemeral };
const embed = () => new EmbedBuilder().setColor(DORADO);
const ahora = () => Math.floor(Date.now() / 1000);
const recortar = (t, n) => { t = String(t ?? ''); return t.length > n ? t.slice(0, n - 1) + '…' : t; };

// «10m», «2h», «1d», «1h30m», «90» (minutos) → segundos. null si no se entiende.
function leerDuracion(texto) {
  const t = String(texto || '').trim().toLowerCase().replace(/\s+/g, '');
  if (!t) return null;
  if (/^\d+$/.test(t)) return Number(t) * 60;
  const unidades = { s: 1, m: 60, min: 60, h: 3600, d: 86400, sem: 604800 };
  let total = 0;
  let resto = t;
  const re = /^(\d+)(sem|min|s|m|h|d)/;
  while (resto) {
    const m = re.exec(resto);
    if (!m) return null;
    total += Number(m[1]) * unidades[m[2]];
    resto = resto.slice(m[0].length);
  }
  return total;
}

// segundos → «1 d 2 h», «30 min»
function verDuracion(s) {
  if (s == null) return '';
  const d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60);
  const partes = [];
  if (d) partes.push(`${d} d`);
  if (h) partes.push(`${h} h`);
  if (m || !partes.length) partes.push(`${m} min`);
  return partes.join(' ');
}

// Cola en serie por clave (evita carreras al editar un mismo sorteo o grupo con dos clics a la vez).
const colas = new Map();
function enSerie(clave, fn) {
  const previa = colas.get(clave) || Promise.resolve();
  const siguiente = previa.then(fn, fn);
  colas.set(clave, siguiente.catch(() => {}));
  return siguiente;
}

module.exports = { efimero, embed, ahora, recortar, leerDuracion, verDuracion, enSerie };
