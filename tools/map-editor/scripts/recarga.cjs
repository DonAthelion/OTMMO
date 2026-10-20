// E1: recargar desde el servidor y comprobar que el cambio persiste; zoom, panorámica y cambio de piso.
const { abrir, cerrar, pos, sleep, OUT } = require('./lib.cjs');
const scr = (x, y) => [689 + (x - 996) * 32, 364 + (y - 996) * 32];
(async () => {
  const s = await abrir(); const p = s.p;
  const guard = setTimeout(async () => { console.log('TIEMPO AGOTADO'); await cerrar(s).catch(() => {}); process.exit(1); }, 300000);
  try {
    await p.screenshot({ path: OUT + '04-recargado.png' });
    // Inspeccionar las dos casillas editadas con la herramienta de selección.
    for (const [tx, ty, n] of [[998, 998, '05a'], [1002, 998, '05b']]) {
      const [x, y] = scr(tx, ty); await p.mouse.click(x, y); await sleep(700);
      console.log(`(${tx},${ty}) pos=${await pos(p)} | inspector:`, (await p.evaluate(() => document.body.innerText)).match(/(wooden floor|barrel|black marble floor)[^\n]*/g));
      await p.screenshot({ path: OUT + n + '-inspector.png' });
    }
    // Zoom (rueda) y panorámica (botón central).
    await p.mouse.move(817, 492);
    for (let i = 0; i < 3; i++) { await p.keyboard.down('Control'); await p.keyboard.press('='); await p.keyboard.up('Control'); await sleep(300); }
    await sleep(500);
    console.log('zoom:', (await p.evaluate(() => document.body.innerText)).match(/ZOOM\s*\n?\s*([^\n]+)/)?.[1]);
    await p.screenshot({ path: OUT + '06-zoom.png' });
    await p.mouse.move(817, 492); await p.mouse.down({ button: 'middle' });
    await p.mouse.move(500, 300, { steps: 10 }); await p.mouse.up({ button: 'middle' }); await sleep(500);
    await p.mouse.move(817, 492); await sleep(200);
    console.log('tras panorámica, casilla bajo (817,492):', await pos(p));
    await p.screenshot({ path: OUT + '07-panoramica.png' });
    // Ir a la Cripta (piso 8) con Ctrl+G y bajar con PageDown.
    await p.keyboard.down('Control'); await p.keyboard.press('0'); await p.keyboard.up('Control'); await sleep(300);
    await p.keyboard.down('Control'); await p.keyboard.press('g'); await p.keyboard.up('Control'); await sleep(500);
    const ins = await p.$$('input[type=number]');
    for (const [i, v] of [[0, 1135], [1, 911], [2, 7]]) { await ins[i].click({ clickCount: 3 }); await ins[i].type(String(v)); }
    await p.keyboard.press('Enter'); await sleep(1000);
    await p.keyboard.press('PageDown'); await sleep(1500);
    const piso = await p.evaluate(() => document.body.innerText.match(/\n(\d{1,2})\n/)?.[1]);
    await p.mouse.move(800, 475); await sleep(300);
    console.log('piso:', piso, 'pos centro:', await pos(p));
    await p.screenshot({ path: OUT + '08-piso8-cripta.png' });
  } finally { console.log(p.logs.filter(l => !l.includes('Unknown monster') && !l.includes('Loader]')).slice(-12).join('\n')); await cerrar(s); clearTimeout(guard); }
})();
