// node render.js <Waffenliste oder -> <Zielordner>   (vorher: npm i three@0.170 esbuild)
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const root = path.join(__dirname, '../..'), [, , guns, out] = process.argv;
const VIEWS = [['Depot-Spieler', 'Depot', [22, 5.2, -104], [2, 5.2, -40], 'Rifle'], ['Depot-Container', 'Depot', [62, 5.2, -72], [70, 6, -40], 'Shotgun'],
  ['Depot-Hangar', 'Depot', [-52, 5.2, -52], [-72, 7, -100], 'SMG'], ['Depot-Turm', 'Depot', [82, 19.5, -121], [20, 0, -20], 'Sniper'],
  ['Depot-oben', 'Depot', [125, 105, -190], [0, -8, -25], null], ['Stadt-Spieler', 'Stadt', [4, 5.2, -122], [-3, 4, -70], 'Rifle'], ['Arena-Spieler', 'Arena', [26, 5.2, -50], [-6, 3, 0], 'SMG']];
(async () => {
  const tex = {};
  for (const f of fs.readdirSync(root + '/texturen')) if (f.endsWith('.png')) tex[f.slice(0, -4)] = 'data:image/png;base64,' + fs.readFileSync(`${root}/texturen/${f}`, 'base64');
  const parts = guns === '-' ? [] : fs.readFileSync(guns, 'utf8').split('\n').filter(l => l.startsWith('TEIL')).map(l => { const a = l.split(' '), n = a.slice(4).map(Number); return { id: a[1], shape: a[2], material: a[3], color: n.slice(0, 3), size: n.slice(3, 6), c: n.slice(6, 18) }; });
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  await Promise.all(VIEWS.filter(v => !process.env.NUR || v[0].includes(process.env.NUR)).map(async ([name, map, pos, look, gun]) => {
    const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
    page.on('pageerror', e => console.log('FEHLER', e.message)); page.setDefaultTimeout(400000);
    await page.setContent('<body style="margin:0;overflow:hidden"></body>'); await page.addScriptTag({ path: process.env.BUNDLE });
    const kids = JSON.parse(fs.readFileSync(`${root}/maps/${map}.model.json`)).children;
    await page.evaluate(a => window.draw(a), { kids, tex, pos, look, W: 1600, H: 900, gun: gun && parts.filter(p => p.id.startsWith(gun)) });
    await page.screenshot({ path: `${out}/${name}.png`, timeout: 400000 }); await page.close(); console.log(name);
  }));
  await browser.close();
})();
