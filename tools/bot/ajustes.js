// Ajustes e interruptores de El Faro. Cambiar aquí y reiniciar SOLO el contenedor del bot.
module.exports = {
  WEB: 'https://valdren-online.com',
  JUGAR: 'https://play.valdren-online.com',
  DESCARGAR: 'https://valdren-online.com/jugar#windows',
  MANIFIESTO: 'https://valdren-online.com/descargas/manifest.json',

  // Estado del servidor (#estado-del-servidor): protocolo de estado de Canary («info» por el puerto 7173 del contenedor
  // «server», como scripts/jugadores-en-linea.sh).
  JUEGO_HOST: process.env.JUEGO_HOST || 'server',
  JUEGO_PUERTO_ESTADO: 7173,
  ESTADO_CADA_MS: 60_000,
  MANIFIESTO_CADA_MS: 10 * 60_000,

  // ⚠ INTERRUPTOR: /vincular solo da códigos cuando el juego ya tiene «!discord» (server/scripts/discord/discord.lua con
  // Discord.ACTIVO = true, tras reiniciar el servidor). Por defecto ('auto') lo detecta solo: el juego deja «juego_discord»
  // en otmmo_discord_kv al arrancar. FARO_VINCULAR=1 lo fuerza y FARO_VINCULAR=0 lo apaga. Apagado, /vincular avisa de que
  // llega con la próxima actualización.
  VINCULAR: process.env.FARO_VINCULAR === '1' ? true : process.env.FARO_VINCULAR === '0' ? false : 'auto',
  CODIGO_MINUTOS: 10,
  ROL_TESTER: '1567632266400899202', // rol «Tester»: quien lo tiene entra al mundo con el acceso cerrado (otmmo_testers)
  ROLES_CADA_MS: 5 * 60_000, // repaso de roles de clase de las cuentas vinculadas
  VINCULOS_CADA_MS: 15_000, // vínculos nuevos hechos en el juego

  // Roles automáticos por nivel y por gremio para cuentas vinculadas: estructura lista, APAGADO. Para encender: crear los
  // roles en plantilla.js (construir.js --aplicar), poner activo: true y reiniciar el bot. Si un rol no existe, se salta.
  ROLES_POR_NIVEL: { activo: false, tramos: [/* { nivel: 50, rol: 'Veterano' }, { nivel: 100, rol: 'Leyenda' } */] },
  ROLES_POR_GREMIO: { activo: false, prefijo: 'Gremio: ' }, // rol «Gremio: <nombre>» si existe

  // Crónicas (#crónicas): lee la cola otmmo_discord_cronicas que escribe el juego. Sin filas no hace nada.
  CRONICAS: true,
  CRONICAS_CADA_MS: 5_000,

  // Anuncios del servidor (#avisos): lee la cola otmmo_discord_anuncios que escribe el juego (server/scripts/anuncios.lua)
  // con lo que se manda desde el panel (/ot-admin/anuncios), el Admin Panel del juego y los reinicios programados.
  // Hora en el pie: la del panel (Mazatlán). Si el canal no existe, las filas esperan; las de más de 1 h se descartan.
  ANUNCIOS: { activo: true, canal: 'avisos', zona: 'America/Mazatlan', CADA_MS: 5_000 },

  // Portador de Luz (portador.js). rolesPatreon: ids de los roles que da la integración oficial Patreon ↔ Discord (uno
  // por nivel; con uno basta). Vacío = sin Patreon (no suma días ni escribe DMs). sincronizarRol: el rol «Portador de
  // Luz» lo tiene quien tenga la cuenta vinculada con días, y se quita a quien no. Enlaces para /portador estado.
  PORTADOR: {
    rolesPatreon: (process.env.FARO_PATREON_ROLES || '').split(',').map((x) => x.trim()).filter(Boolean),
    sincronizarRol: true,
    CADA_MS: 10 * 60_000,
    PATREON_URL: '',
    KOFI_URL: '',
  },

  // Anti-raid: aviso al staff si entran ENTRADAS cuentas en SEGUNDOS. Un aviso como mucho cada PAUSA_MIN minutos.
  ANTIRAID: { entradas: 8, segundos: 60, pausaMin: 10, cuentaNuevaDias: 7 },

  // Personajes de prueba fuera de /jugador y de las crónicas. COPIA de web/portada/config.portada.php
  // (otmmo_clasificacion_excluir_patrones / _nombres): si se cambia allí, cambiarlo aquí.
  EXCLUIR_PATRONES: ['Athelion*'],
  EXCLUIR_NOMBRES: ['Prueba Uno', 'Prueba Dos', 'Kitguardian', 'Kitdruida', 'Kithechicero', 'Kitcazador', 'Kitcazadora',
    'Kitbrujo', 'Juanerix', 'Cacas', 'Kaisyl'],
};
