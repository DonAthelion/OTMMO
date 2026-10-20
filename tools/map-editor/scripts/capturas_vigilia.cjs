// Capturas de Vigilia en el editor: CAPTURAS="nombre:x,y,z;..." (o la lista por defecto de E3). Sin paleta.
const { abrir, cerrar, sleep, OUT } = require('./lib.cjs');
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);
const LISTA = process.env.CAPTURAS || 'e3-templo:1400,1377,7;e3-mercado:1381,1412,7;e3-casa-interior:1407,1360,7;e3-depot-banco:1419,1383,7;e3-taberna-planta-baja:1418,1414,7;e3-taberna-planta-alta:1418,1414,6;e3-talleres:1350,1410,7;e3-puerto-bahia:1400,1476,7;e3-gremio:1450,1408,7';
(async () => {
  const s = await abrir(); const p = s.p; log('abierto');
  try {
    const cambio = await p.evaluate(() => { const v = JSON.parse(localStorage.getItem('tibia-editor-settings') || '{}'); const c = v.showPalette !== false; v.showPalette = false; localStorage.setItem('tibia-editor-settings', JSON.stringify(v)); return c })
    if (cambio) { await p.reload({ waitUntil: 'networkidle2', timeout: 120000 }); await p.waitForFunction(() => /TILES\s*[\d,]+/.test(document.body.innerText), { timeout: 120000 }); await sleep(3000) }
    for (const item of LISTA.split(';')) {
      const [nombre, coords] = item.split(':'); const [x, y, z] = coords.split(',').map(Number)
      await p.keyboard.down('Control'); await p.keyboard.press('g'); await p.keyboard.up('Control'); await sleep(600)
      for (const [i, v] of [[0, x], [1, y], [2, z]]) { const el = (await p.$$('input[type=number]'))[i]; await el.click({ clickCount: 3 }); await p.keyboard.type(String(v)); await sleep(150) }
      await p.keyboard.press('Enter'); await sleep(+(process.env.ESPERA || 3500))
      await p.screenshot({ path: OUT + `vigilia-${nombre}.png` }); log('captura', nombre)
    }
  } finally {
    await p.evaluate(() => { const v = JSON.parse(localStorage.getItem('tibia-editor-settings') || '{}'); v.showPalette = true; localStorage.setItem('tibia-editor-settings', JSON.stringify(v)) }).catch(() => {})
    await cerrar(s)
  }
})();
