// Reglas de AutoMod (nativas de Discord) que aplica construir.js. Se reconocen por el id guardado o por el nombre. La de
// menciones en masa es única por servidor: la que enseña Discord al activar Comunidad es virtual y se sustituye al crear esta.
// Todas bloquean el mensaje, alertan en #registro-moderación y no afectan al staff.
const fs = require('node:fs');
const path = require('node:path');
const { AutoModerationRuleTriggerType: TR, AutoModerationActionType: AC, AutoModerationRuleEventType: EV } = require('discord.js');

const PREFIJO = 'El Faro: ';

function palabras() {
  return fs.readFileSync(path.join(__dirname, 'palabras-graves.txt'), 'utf8').split('\n')
    .map((l) => l.trim()).filter((l) => l && !l.startsWith('#')).slice(0, 1000);
}

// alerta: id de #registro-moderación; exentos: ids de los roles de staff; propias: invitaciones de este servidor.
function reglas({ alerta, exentos, propias = [] }) {
  const acciones = (texto, silencio) => [
    { type: AC.BlockMessage, metadata: { customMessage: texto } },
    ...(alerta ? [{ type: AC.SendAlertMessage, metadata: { channel: alerta } }] : []),
    ...(silencio ? [{ type: AC.Timeout, metadata: { durationSeconds: silencio } }] : []),
  ];
  const base = { eventType: EV.MessageSend, enabled: true, exemptRoles: exentos };
  return [
    { ...base, name: PREFIJO + 'invitaciones', triggerType: TR.Keyword,
      triggerMetadata: {
        // discord.gg/xxx, discord.com/invite/xxx, discordapp.com/invite/xxx, dsc.gg/xxx… (las de este servidor, permitidas)
        regexPatterns: ['(?i)(discord(app)?\\.(com|gg)/invite|discord\\.gg|dsc\\.gg|discord\\.me|invite\\.gg)/[a-z0-9-]+'],
        allowList: propias.flatMap((c) => [`discord.gg/${c}`, `discord.com/invite/${c}`, `discordapp.com/invite/${c}`]).slice(0, 100),
      },
      actions: acciones('No se permiten invitaciones a otros servidores de Discord.') },
    { ...base, name: PREFIJO + 'palabras graves', triggerType: TR.Keyword,
      triggerMetadata: { keywordFilter: palabras() },
      actions: acciones('Tu mensaje contiene lenguaje que no permitimos en Valdren.') },
    { ...base, name: PREFIJO + 'enlaces sospechosos', triggerType: TR.Keyword,
      triggerMetadata: {
        regexPatterns: [
          // nitro y regalos falsos
          '(?i)(free|gratis|regalo)\\s*-?\\s*(de\\s+)?nitro',
          '(?i)nitro\\s+(free|gratis|de\\s+regalo)',
          // marcas imitadas con dominios de usar y tirar (discorcl.gift, steamcommunlty.ru, dlscord-app.xyz…)
          '(?i)(d[il1|]s[ckq][o0]r[dcl]{1,2}|disc[o0]rd|steam(c[o0]m{1,2}un[il1]ty)?|nitro|epicgames)[a-z0-9-]*\\.(gift|gifts|xyz|ru|top|click|info|link|shop|site|online|icu|cfd|sbs|store|live|fun|pw|biz|cc|tk|ml|ga|cf|gq)\\b',
          // acortadores y registradores de IP
          '(?i)\\b(bit\\.ly|tinyurl\\.com|cutt\\.ly|is\\.gd|t\\.ly|rb\\.gy|shorturl\\.at|grabify\\.link|iplogger\\.(org|com|ru|co)|2no\\.co|blasze\\.tk|yip\\.su)/',
          // enlaces a una IP
          '(?i)https?://\\d{1,3}(\\.\\d{1,3}){3}',
        ],
      },
      actions: acciones('Ese enlace parece sospechoso. Si es legítimo, pide a alguien del staff que lo comparta.') },
    { ...base, name: PREFIJO + 'menciones en masa', triggerType: TR.MentionSpam,
      triggerMetadata: { mentionTotalLimit: 6, mentionRaidProtectionEnabled: true },
      actions: acciones('Demasiadas menciones en un solo mensaje.', 600) },
  ];
}

module.exports = { reglas, palabras, PREFIJO };
