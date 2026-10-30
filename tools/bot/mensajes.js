// Mensajes fijos que publica construir.js (y cuyos botones atiende bot.js).
const { EmbedBuilder, ActionRowBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
const { CLASES, AVISOS, REGLAS } = require('./plantilla');

const DORADO = 0xc7a86b;
const ID = {
  acepto: 'faro:acepto',
  clase: (n) => `faro:clase:${n}`,
  aviso: (n) => `faro:aviso:${n}`,
  abrirTicket: 'faro:ticket:abrir',
  cerrarTicket: 'faro:ticket:cerrar',
  reporteAbrir: 'faro:reporte:abrir',
  reporteEnviar: 'faro:reporte:enviar',
};

const fila = (...b) => new ActionRowBuilder().addComponents(...b);
const boton = (id, texto, estilo = ButtonStyle.Secondary, emoji) => {
  const b = new ButtonBuilder().setCustomId(id).setLabel(texto).setStyle(estilo);
  if (emoji) b.setEmoji(emoji);
  return b;
};

// c(nombre) devuelve la mención del canal, o #nombre si aún no existe (modo --plan).
function mensajesFijos(c) {
  return [
    { clave: 'bienvenida', canal: 'bienvenida', payload: {
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Bienvenido a Valdren : El Ultimo Faro')
        .setDescription([
          'Este es el hogar de la comunidad de **Valdren**.',
          '',
          `1. Lee las reglas en ${c('reglas')} y pulsa **Acepto** para ver el resto del servidor.`,
          `2. Elige tu clase y tus avisos en ${c('elige-tus-roles')}.`,
          `3. Preséntate en ${c('general')}. Si necesitas ayuda, abre un ticket en ${c('abrir-ticket')}.`,
        ].join('\n'))],
      components: [],
    } },
    { clave: 'reglas', canal: 'reglas', payload: {
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Reglas de Valdren')
        .setDescription(REGLAS.join('\n\n') + '\n\nAl pulsar **Acepto** confirmas que las leíste y las cumplirás.')],
      components: [fila(boton(ID.acepto, 'Acepto', ButtonStyle.Success, '✅'))],
    } },
    { clave: 'roles', canal: 'elige-tus-roles', payload: {
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Elige tus roles')
        .setDescription([
          '**Clase** (una a la vez): pulsa la tuya; pulsarla de nuevo la quita.',
          '**Avisos** (los que quieras): te mencionaremos cuando haya novedades, eventos o jefes de mundo.',
        ].join('\n'))],
      components: [
        fila(...CLASES.slice(0, 4).map((k) => boton(ID.clase(k.nombre), k.nombre, ButtonStyle.Primary, k.emoji))),
        fila(...CLASES.slice(4).map((k) => boton(ID.clase(k.nombre), k.nombre, ButtonStyle.Primary, k.emoji))),
        fila(...AVISOS.map((a) => boton(ID.aviso(a), a.replace('Avisos: ', ''), ButtonStyle.Secondary, '🔔'))),
      ],
    } },
    { clave: 'ticket', canal: 'abrir-ticket', payload: {
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Soporte de Valdren')
        .setDescription('¿Necesitas ayuda del staff? Pulsa **Abrir ticket** y se creará un canal privado solo para ti y el staff.')],
      components: [fila(boton(ID.abrirTicket, 'Abrir ticket', ButtonStyle.Primary, '🎫'))],
    } },
    { clave: 'reportes', canal: 'reportes', payload: {
      embeds: [new EmbedBuilder().setColor(DORADO).setTitle('Reportar a un jugador')
        .setDescription([
          '¿Alguien rompe las reglas en el juego o aquí? Pulsa **Reportar a un jugador** y rellena el formulario.',
          'Se abrirá un canal privado solo para ti y el staff: nadie más lo ve.',
          '',
          `Para fallos del juego o dudas, abre un ticket en ${c('abrir-ticket')}.`,
        ].join('\n'))],
      components: [fila(boton(ID.reporteAbrir, 'Reportar a un jugador', ButtonStyle.Danger, '🚩'))],
    } },
  ];
}

const cerrarTicketFila = () => fila(boton(ID.cerrarTicket, 'Cerrar ticket', ButtonStyle.Danger, '🔒'));

module.exports = { ID, DORADO, mensajesFijos, cerrarTicketFila };
