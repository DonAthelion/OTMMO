// Edición de prueba sobre Vigilia: barril (2523) en la plaza (1404,1398,7) → Ctrl+S. Usar sobre una COPIA.
const { abrir, cerrar, pos, sleep, OUT } = require('./lib.cjs');
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);
(async () => {
  const s = await abrir(); const p = s.p; log('abierto');
  try {
    const reabrir = await p.evaluate(() => {
      const v = JSON.parse(localStorage.getItem('tibia-editor-settings') || '{}')
      if (v.showPalette === false) { v.showPalette = true; localStorage.setItem('tibia-editor-settings', JSON.stringify(v)); return true }
      return false
    })
    if (reabrir) { log('reabriendo paleta'); await p.reload({ waitUntil: 'networkidle2', timeout: 120000 }); await p.waitForFunction(() => /TILES\s*[\d,]+/.test(document.body.innerText), { timeout: 120000 }); await sleep(3000) }
    // Ir a la plaza con Ctrl+G
    await p.keyboard.down('Control'); await p.keyboard.press('g'); await p.keyboard.up('Control'); await sleep(600)
    for (const [i, v] of [[0, 1404], [1, 1398], [2, 7]]) { const el = (await p.$$('input[type=number]'))[i]; await el.click({ clickCount: 3 }); await p.keyboard.type(String(v)); await sleep(150) }
    await p.keyboard.press('Enter'); await sleep(2500); log('en la plaza')
    await p.evaluate(() => [...document.querySelectorAll('button')].find(b => b.innerText.trim() === 'RAW').click())
    const inp = await p.$('input[placeholder="Search brushes..."]'); await inp.click({ clickCount: 3 }); await inp.type('2523'); await sleep(1500)
    await p.click('div.item-cell[title$="(ID: 2523)"]'); await sleep(500); log('pincel barril')
    const c = await p.evaluate(() => { const r = document.querySelector('canvas').getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2] })
    await p.mouse.move(c[0], c[1]); await sleep(400); log('bajo el cursor:', await pos(p))
    await p.mouse.click(c[0], c[1]); await sleep(800)
    await p.mouse.move(c[0] + 200, c[1] + 150); await sleep(800)
    await p.screenshot({ path: OUT + 'vigilia-07-edicion-barril.png' }); log('captura')
    if (process.env.NUEVA_CASILLA) {
      // Casilla NUEVA (no existía en el mapa leído): suelo 408 en el piso 6 sobre la plaza. Prueba el parche del
      // serializador (antes YATME perdía al guardar las casillas creadas después de leer el mapa).
      await p.keyboard.press('PageUp'); await sleep(1500)
      await inp.click({ clickCount: 3 }); await inp.type('408'); await sleep(1500)
      await p.click('div.item-cell[title$="(ID: 408)"]'); await sleep(500)
      await p.mouse.click(c[0], c[1]); await sleep(800); log('suelo nuevo en piso 6:', await pos(p))
    }
    const resp = p.waitForResponse(r => r.url().endsWith('/api/map') && r.request().method() === 'POST', { timeout: 120000 })
    await p.keyboard.down('Control'); await p.keyboard.press('s'); await p.keyboard.up('Control')
    const r = await resp; log('guardado:', r.status(), await r.text()); await sleep(3000)
  } finally { await cerrar(s) }
})();
