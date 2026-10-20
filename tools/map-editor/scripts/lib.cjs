// Prueba E2E del editor. Requiere puppeteer (PUPPETEER_PATH) y un Chrome con depuración remota (CHROME_URL).
// Abre SU PROPIA pestaña y la cierra; no toca las demás.
const puppeteer = require(process.env.PUPPETEER_PATH || '/root/.npm/_npx/f84840e95bd045a9/node_modules/puppeteer');
const OUT = (process.env.SALIDA_CAPTURAS || '/tmp/map-editor-capturas') + '/';
require('fs').mkdirSync(OUT, { recursive: true });
const EDITOR = process.env.EDITOR_URL || 'http://127.0.0.1:5180/';
const sleep = ms => new Promise(r => setTimeout(r, ms));
async function abrir() {
  const b = await puppeteer.connect({ browserURL: process.env.CHROME_URL || 'http://127.0.0.1:9333', defaultViewport: null, protocolTimeout: 240000 });
  const p = await b.newPage();
  abiertas.add(p);
  await p.setViewport({ width: 1600, height: 950 });
  p.logs = [];
  p.on('console', m => p.logs.push(m.type() + ': ' + m.text()));
  p.on('pageerror', e => p.logs.push('PAGEERROR ' + e.message));
  p.on('dialog', d => { p.logs.push('DIALOG ' + d.message()); d.dismiss(); });
  await p.goto(EDITOR, { waitUntil: 'networkidle2', timeout: 120000 });
  await p.waitForFunction(() => /TILES\s*[\d,]+/.test(document.body.innerText), { timeout: 120000 });
  await sleep(3000);
  return { b, p };
}
async function pos(p) { return p.evaluate(() => (document.body.innerText.match(/POS\s*\n?\s*([^\n]+)/) || [])[1]); }
async function cerrar({ b, p }) { abiertas.delete(p); await p.close().catch(() => {}); b.disconnect(); }
// Si el script revienta, cerrar igualmente las pestañas propias (nunca las de otros).
const abiertas = new Set();
process.on('unhandledRejection', async e => { console.error('ERROR', e && e.message); for (const p of abiertas) await p.close().catch(() => {}); process.exit(1); });
module.exports = { abrir, cerrar, pos, sleep, OUT };
