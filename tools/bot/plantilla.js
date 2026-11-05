// Plantilla APROBADA del servidor «Valdren : El Ultimo Faro» (fase 1).
// construir.js la aplica de forma idempotente: reconoce por id guardado (estado.json) o por nombre.
const { PermissionFlagsBits: P, ChannelType: T } = require('discord.js');

const STAFF = ['Fundador', 'Equipo de Valdren', 'Guardián del Faro'];

const CLASES = [
  { nombre: 'Guardián', color: '#9fb3c8', emoji: '🛡️' },
  { nombre: 'Druida', color: '#5fae5a', emoji: '🌿' },
  { nombre: 'Hechicero', color: '#6b7fd7', emoji: '🔮' },
  { nombre: 'Cazador', color: '#a0784e', emoji: '🏹' },
  { nombre: 'Brujo', color: '#9b4dca', emoji: '💀' },
  { nombre: 'Bardo', color: '#e0707a', emoji: '🎻' },
  { nombre: 'Gunslinger', color: '#e8913a', emoji: '🔫' },
];
const AVISOS = ['Avisos: Novedades', 'Avisos: Eventos', 'Avisos: Jefes de mundo'];

const MOD = [P.ManageMessages, P.ModerateMembers, P.ManageThreads, P.MuteMembers, P.MoveMembers, P.DeafenMembers];

// De mayor a menor (así quedan ordenados bajo el rol del bot).
const ROLES = [
  { nombre: 'Fundador', color: '#f0d58c', hoist: true, permisos: [P.Administrator] },
  { nombre: 'Equipo de Valdren', color: '#6fa8dc', hoist: true,
    permisos: [...MOD, P.KickMembers, P.BanMembers, P.ManageNicknames, P.ViewAuditLog, P.MentionEveryone] },
  { nombre: 'Guardián del Faro', color: '#5fb38a', hoist: true, permisos: [...MOD, P.MentionEveryone] },
  { nombre: 'Portador de Luz', color: '#c7a86b', hoist: true, permisos: [] },
  { nombre: 'Viajero', color: '#a9b1ba', hoist: false, permisos: [] },
  ...CLASES.map((c) => ({ nombre: c.nombre, color: c.color, hoist: false, permisos: [] })),
  ...AVISOS.map((n) => ({ nombre: n, color: null, hoist: false, permisos: [] })),
];

// acceso: 'publico' (Viajero + staff), 'staff'. soloLectura: solo el staff escribe. todos: @everyone lo ve.
const CATEGORIAS = [
  { nombre: 'EL FARO', acceso: 'publico', canales: [
    { nombre: 'bienvenida', tipo: T.GuildText, soloLectura: true, todos: true, tema: 'Bienvenido a Valdren. Lee #reglas para entrar.' },
    { nombre: 'reglas', tipo: T.GuildText, soloLectura: true, todos: true, tema: 'Acepta las reglas para ver el resto del servidor.' },
    { nombre: 'elige-tus-roles', tipo: T.GuildText, soloLectura: true, tema: 'Elige tu clase y qué avisos quieres recibir.' },
    { nombre: 'anuncios', tipo: T.GuildAnnouncement, soloLectura: true, tema: 'Anuncios oficiales del Equipo de Valdren.' },
    { nombre: 'novedades', tipo: T.GuildText, soloLectura: true, tema: 'Novedades del juego (se publican desde la web).' },
    { nombre: 'estado-del-servidor', tipo: T.GuildText, soloLectura: true, tema: 'Estado del servidor de juego (se actualiza cada minuto).' },
    { nombre: 'crónicas', tipo: T.GuildText, soloLectura: true, tema: 'Hazañas del juego: primeros nivel 100 de cada clase, jefes de mundo y primeras victorias en dungeons.' },
    { nombre: 'avisos', tipo: T.GuildText, soloLectura: true, tema: 'Avisos del juego: eventos, mantenimientos y reinicios (los mismos que salen en pantalla).' },
  ] },
  { nombre: 'LA TABERNA', acceso: 'publico', canales: [
    { nombre: 'general', tipo: T.GuildText, reutilizar: true, tema: 'Charla general de Valdren.' },
    { nombre: 'capturas', tipo: T.GuildText, tema: 'Capturas y vídeos del juego.' },
    { nombre: 'sugerencias', tipo: T.GuildText, tema: 'Ideas para mejorar Valdren.' },
    { nombre: 'fuera-de-tema', tipo: T.GuildText, tema: 'De todo lo que no es Valdren.' },
  ] },
  { nombre: 'AVENTURA', acceso: 'publico', canales: [
    { nombre: 'guías', tipo: T.GuildForum, tema: 'Guías de la comunidad.' },
    { nombre: 'preguntas', tipo: T.GuildText, tema: 'Pregunta lo que necesites sobre el juego.' },
    { nombre: 'buscar-grupo', tipo: T.GuildText, tema: 'Busca compañeros para cazar, misiones o raids.' },
    { nombre: 'comercio', tipo: T.GuildForum, tema: 'Compra, venta e intercambio.', etiquetas: ['Compro', 'Vendo', 'Intercambio'] },
    { nombre: 'gremios', tipo: T.GuildForum, tema: 'Reclutamiento de gremios.', etiquetas: ['Recluta', 'Busco gremio'] },
    { nombre: 'clases', tipo: T.GuildForum, tema: 'Un hilo por tema; etiqueta tu clase.', etiquetas: CLASES.map((c) => c.nombre) },
  ] },
  { nombre: 'SOPORTE', acceso: 'publico', canales: [
    { nombre: 'abrir-ticket', tipo: T.GuildText, soloLectura: true, tema: 'Pulsa el botón para abrir un ticket privado con el staff.' },
    { nombre: 'reportes', tipo: T.GuildText, soloLectura: true, tema: 'Pulsa el botón para reportar a un jugador. Los fallos del juego, en #abrir-ticket.' },
  ] },
  { nombre: 'VOZ', acceso: 'publico', canales: [
    { nombre: 'Taberna', tipo: T.GuildVoice, reutilizarVoz: 'General' },
    { nombre: 'Grupo 1', tipo: T.GuildVoice },
    { nombre: 'Grupo 2', tipo: T.GuildVoice },
    { nombre: 'Raid', tipo: T.GuildVoice },
  ] },
  { nombre: 'STAFF', acceso: 'staff', canales: [
    { nombre: 'staff', tipo: T.GuildText, tema: 'Coordinación del staff.' },
    { nombre: 'registro-moderación', tipo: T.GuildText, tema: 'Registro de acciones de moderación.' },
    { nombre: 'registro-bot', tipo: T.GuildText, tema: 'Registro automático de El Faro.' },
  ] },
];

const REGLAS = [
  '**1. Respeto ante todo.** Nada de insultos, acoso, discriminación ni amenazas.',
  '**2. Sin spam ni publicidad.** No inundes canales ni anuncies otros servidores sin permiso.',
  '**3. Cada cosa en su canal.** Comercio en #comercio, grupos en #buscar-grupo, dudas en #preguntas.',
  '**4. Contenido apropiado.** Nada de contenido explícito, violento o ilegal.',
  '**5. Juego limpio.** Prohibido usar trampas, bots o fallos del juego; si encuentras uno, repórtalo.',
  '**6. Sin estafas.** Los tratos entre jugadores son responsabilidad de quienes los hacen; las estafas se sancionan.',
  '**7. Datos personales.** No compartas datos tuyos ni de otros.',
  '**8. El staff tiene la última palabra.** Si no estás de acuerdo con una decisión, abre un ticket en #abrir-ticket.',
];

module.exports = { P, T, STAFF, CLASES, AVISOS, ROLES, CATEGORIAS, REGLAS };
