// Capturas de Vigilia en el editor + una edición de prueba (barril en la plaza) y guardado.
const { abrir, cerrar, pos, sleep, OUT } = require('./lib.cjs');
const ctrl = async (p, key, n = 1) => { for (let i = 0; i < n; i++) { await p.keyboard.down('Control'); await p.keyboard.press(key); await p.keyboard.up('Control'); await sleep(250); } };
async function ir(p, x, y, z) {
  await ctrl(p, 'g'); await sleep(400);
  await p.waitForSelector('input[type=number]', { timeout: 10000 });
  for (const [i, v] of [[0, x], [1, y], [2, z]]) {
    const el = (await p.$$('input[type=number]'))[i];   // volver a buscar: React re-renderiza el diálogo
    await el.click({ clickCount: 3 }); await p.keyboard.type(String(v)); await sleep(150);
  }
  await p.keyboard.press('Enter'); await sleep(1500);
}
(async () => {
  const s = await abrir(); const p = s.p;
  const guard = setTimeout(async () => { console.log('TIEMPO AGOTADO'); await cerrar(s).catch(() => {}); process.exit(1); }, 400000);
  try {
    // Cerrar la paleta para ver más mapa
    await p.evaluate(() => document.querySelector('button[title="Close (Esc)"]')?.click()); await sleep(500);
    if (!process.env.SIN_GENERAL) {   // a 0,25× el navegador va muy cargado: mejor en una ejecución aparte
      await ir(p, 1400, 1398, 7);
      await ctrl(p, '-', 6); await sleep(12000);
      console.log('zoom vista general:', (await p.evaluate(() => document.body.innerText)).match(/ZOOM\s*\n?\s*([^\n]+)/)?.[1]);
      await p.screenshot({ path: OUT + 'vigilia-01-general.png' });
      if (process.env.SOLO_GENERAL) return
      await ctrl(p, '0')
    }
    await ir(p, 1400, 1394, 7); await sleep(2500);
    await p.screenshot({ path: OUT + 'vigilia-02-plaza-templo.png' });
    await ir(p, 1400, 1474, 7); await sleep(2500);
    await p.screenshot({ path: OUT + 'vigilia-03-puerto.png' });
    await ir(p, 1470, 1398, 7); await sleep(2500);
    await p.screenshot({ path: OUT + 'vigilia-04-puerta-este-coliseo.png' });
    await ir(p, 1381, 1412, 7); await sleep(2500);
    await p.screenshot({ path: OUT + 'vigilia-05-mercado.png' });
    await ir(p, 1400, 1327, 7); await sleep(2500);
    await p.screenshot({ path: OUT + 'vigilia-06-parque-norte.png' });
  } finally { clearTimeout(guard); await cerrar(s); }
  if (process.env.SIN_EDICION) return
  // Edición en una pestaña nueva (con la paleta abierta): barril (2523) en la plaza (1404,1398,7) y guardar
  const s2 = await abrir(); const p2 = s2.p;
  const guard2 = setTimeout(async () => { console.log('TIEMPO AGOTADO'); await cerrar(s2).catch(() => {}); process.exit(1); }, 300000);
  try {
    const p = p2
    // La paleta pudo quedar cerrada (se recuerda en localStorage): reabrirla y recargar
    const reabrir = await p.evaluate(() => {
      for (let i = 0; i < localStorage.length; i++) {
        const k = localStorage.key(i)
        try { const v = JSON.parse(localStorage.getItem(k)); if (v && v.showPalette === false) { v.showPalette = true; localStorage.setItem(k, JSON.stringify(v)); return true } } catch {}
      }
      return false
    })
    if (reabrir) { await p.reload({ waitUntil: 'networkidle2', timeout: 120000 }); await p.waitForFunction(() => /TILES\s*[\d,]+/.test(document.body.innerText), { timeout: 120000 }); await sleep(3000) }
    await ir(p, 1404, 1398, 7);
    const hayPaleta = await p.$('input[placeholder="Search brushes..."]');
    console.log('paleta visible:', !!hayPaleta);
    if (hayPaleta) {
      await p.evaluate(() => [...document.querySelectorAll('button')].find(b => b.innerText.trim() === 'RAW').click());
      await hayPaleta.click({ clickCount: 3 }); await hayPaleta.type('2523'); await sleep(1200);
      await p.click('div.item-cell[title$="(ID: 2523)"]'); await sleep(400);
      // el centro del lienzo es la posición a la que se fue
      const c = await p.evaluate(() => { const r = document.querySelector('canvas').getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
      await p.mouse.move(c[0], c[1]); await sleep(300); console.log('bajo el cursor:', await pos(p));
      await p.mouse.click(c[0], c[1]); await sleep(600);
      const resp = p.waitForResponse(r => r.url().endsWith('/api/map') && r.request().method() === 'POST', { timeout: 90000 });
      await ctrl(p, 's');
      const r = await resp; console.log('guardado:', r.status(), await r.text()); await sleep(2000);
    }
  } finally { console.log(p2.logs.filter(l => /error|PAGEERROR|DIALOG|Creatures/i.test(l)).slice(-10).join('\n')); clearTimeout(guard2); await cerrar(s2); }
})();
