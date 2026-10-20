// E1: seleccionar casilla, cambiar suelo, colocar objeto, guardar (Ctrl+S → POST /api/map).
const { abrir, cerrar, pos, sleep, OUT } = require('./lib.cjs');
const scr = (x, y) => [689 + (x - 996) * 32, 364 + (y - 996) * 32];
async function elegirRaw(p, id) {
  await p.evaluate(() => [...document.querySelectorAll('button')].find(b => b.innerText.trim() === 'RAW').click());
  const inp = await p.$('input[placeholder="Search brushes..."]');
  await inp.click({ clickCount: 3 }); await p.keyboard.press('Backspace');
  await inp.type(String(id)); await sleep(1200);
  const sel = `div.item-cell[title$="(ID: ${id})"]`;
  await p.waitForSelector(sel, { timeout: 10000 });
  const t = await p.$eval(sel, e => e.title); await p.click(sel); await sleep(400);
  return t;
}
(async () => {
  const s = await abrir(); const p = s.p;
  try {
    // 1. Seleccionar una casilla (herramienta de selección por defecto) y ver el inspector.
    let [x, y] = scr(998, 998); await p.mouse.click(x, y); await sleep(800);
    console.log('casilla seleccionada:', await pos(p));
    await p.screenshot({ path: OUT + '02-seleccion.png' });
    // 2. Cambiar el suelo de (998,998,7) a «wooden floor» (408).
    console.log('pincel:', await elegirRaw(p, 408));
    await p.mouse.click(x, y); await sleep(600);
    // 3. Colocar un objeto: barril (2523) en (1002,998,7).
    console.log('pincel:', await elegirRaw(p, 2523));
    [x, y] = scr(1002, 998); await p.mouse.click(x, y); await sleep(600);
    await p.mouse.move(1300, 800); await sleep(300);
    await p.screenshot({ path: OUT + '03-editado.png' });
    // 4. Guardar.
    const resp = p.waitForResponse(r => r.url().endsWith('/api/map') && r.request().method() === 'POST', { timeout: 60000 });
    await p.keyboard.down('Control'); await p.keyboard.press('s'); await p.keyboard.up('Control');
    const r = await resp; console.log('guardado:', r.status(), await r.text());
    await sleep(1500);
  } finally { console.log(p.logs.filter(l => !l.includes('Unknown monster')).slice(-12).join('\n')); await cerrar(s); }
})();
