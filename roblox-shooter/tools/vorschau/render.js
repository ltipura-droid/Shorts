// node render.js <Waffenliste oder -> <Zielordner>   (vorher: npm i three@0.170 esbuild)
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const root = path.join(__dirname, '../..'), [, , guns, out] = process.argv;
const [R, B] = ['MenschSoldatRot', 'MenschSoldatBlau'];
const POS = [[22, 5.2, -104], [23.4, 4.4, -92]], FOE = [[B, 24.3, -92, 11]];
const VIEWS = [
  // Jede Waffe aus der Huefte und beim Zielen
  ...[['M4|None', 52], ['AK', 50], ['Shotgun', 60], ['Deagle|None', 58]].flatMap(([id, fov]) => [[`Waffe-${id.split('|')[0]}-Huefte`, 'Depot', ...POS, id, FOE, 75, 'kreuz'], [`Waffe-${id.split('|')[0]}-Zielen`, 'Depot', POS[0], [24.3, 4.6, -92], 'ZIEL-' + id, FOE, fov]]),
  ['Waffe-Sniper-Huefte', 'Depot', ...POS, 'Sniper', FOE, 75, 'kreuz'],
  ['Waffe-Deagle-Visier', 'Depot', POS[0], [24.3, 4.6, -92], 'ZIEL-Deagle|Silencer', FOE, 35],
  ['Depot-Spieler', 'Depot', [22, 5.2, -104], [2, 5.2, -40], 'AK', [[B, 16, -84, 200], [R, 10, -98, -10]]],
  ['Depot-Container', 'Depot', [62, 5.2, -72], [70, 6, -40], 'Shotgun', [[B, 70, -58, 165]]],
  ['Soldaten', 'Depot', [16.5, 5.4, -56], [6, 3.6, -62], null, [[R, 9, -60, -115], [B, 6.5, -65, -135]]],
  ['Depot-oben', 'Depot', [125, 85, -190], [0, -8, -25], null, []],
  ['Stadt-Spieler', 'Stadt', [6, 5.2, -122], [-3, 6, -70], 'AK', [[B, -5, -98, 175]]],
  ['Stadt-Strasse', 'Stadt', [-14, 7, -58], [40, 11, -108], null, [[R, 3, -72, -60]]],
  ['Arena-Spieler', 'Arena', [24, 5.2, -52], [-6, 3, 0], 'M4|None', [[B, 8, -26, 160]]],
  // letzter Wert: Sichtfeld (75 aus der Huefte, sonst AimFov der Waffe) und Anzeige darueber
  ['Gegner-Huefte', 'Depot', [22, 5.2, -104], [23.4, 4.4, -92], 'AK', [[B, 24.3, -92, 11]], 75, 'kreuz'],
  ['Gegner-Zielen', 'Depot', [22, 5.2, -104], [24.3, 4.6, -92], 'ZIEL-AK', [[B, 24.3, -92, 11]], 50],
  ['Gegner-Visier', 'Depot', [22, 5.2, -104], [25.2, 4.5, -87], 'ZIEL-M4|Silencer', [[B, 25.2, -87, 11]], 33],
  ['Gegner-Scharfschuetze', 'Depot', [22, 5.2, -104], [31, 4.4, -55], null, [[B, 31, -55, 10.4]], 25, 'fernrohr'],
  ...['M4|None', 'AK', 'Shotgun', 'Sniper', 'Deagle|None'].map((id, i) => [`Halten-${id.split('|')[0]}`, 'Depot', [21.6, 5, -95.5], [23, 3.4, -90], null, [[i % 2 ? R : B, 23, -90, 40, 0, id]], 38]),
  ['Mensch-vorn', 'Depot', [23.6, 5, -96.5], [24.3, 3.1, -88], null, [[B, 23, -90, 6], [R, 26, -90, -14]], 45],
  ['Mensch-ruecken', 'Depot', [23.6, 5, -96.5], [24.3, 3.1, -88], null, [[B, 23, -90, 140], [R, 26, -90, 200]], 45],
  ['Mensch-nah', 'Depot', [23.4, 5.3, -92.6], [23, 4.75, -90], null, [[B, 23, -90, 30]], 45],
  ['Arme-links', 'Depot', [21, 5.45, -103], [22.4, 4.75, -106.4], null, [['AK|None|None|None', 22, -104, 0, 5.5]]],
  ['Arme-rechts', 'Depot', [24.6, 6, -104.2], [22.5, 4.7, -105.4], null, [['AK|None|None|None', 22, -104, 0, 5.5]]]];
(async () => {
  const tex = {};
  for (const f of fs.readdirSync(root + '/texturen')) if (f.endsWith('.png')) tex[f.slice(0, -4)] = 'data:image/png;base64,' + fs.readFileSync(`${root}/texturen/${f}`, 'base64');
  const parts = guns === '-' ? [] : fs.readFileSync(guns, 'utf8').split('\n').filter(l => l.startsWith('TEIL')).map(l => { const a = l.split(' '), n = a.slice(4).map(Number); return { id: a[1], shape: a[2], material: a[3], color: n.slice(0, 3), size: n.slice(3, 6), c: n.slice(6, 18) }; });
  const bones = {}, glb = {};
  if (guns !== '-') for (const l of fs.readFileSync(guns, 'utf8').split('\n').filter(l => l.startsWith('KNOCHEN'))) { const a = l.split(' '); const [who, w] = a[1].split('-'); ((bones['Mensch' + who] ??= {})[w] ??= {})[a[2]] = a.slice(3).map(Number); }
  for (const id of Object.keys(bones)) glb[id] = fs.readFileSync(`${root}/modelle/${id.slice(6)}.glb`, 'base64');
  const waffen = fs.readFileSync(`${root}/modelle/Waffen.glb`, 'base64');
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  await Promise.all(VIEWS.filter(v => !process.env.NUR || v[0].includes(process.env.NUR)).map(async ([name, map, pos, look, gun, men, fov, hud]) => {
    const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
    page.on('pageerror', e => console.log('FEHLER', e.message)); page.setDefaultTimeout(400000);
    await page.setContent('<body style="margin:0;overflow:hidden"></body>'); await page.addScriptTag({ path: process.env.BUNDLE });
    const kids = JSON.parse(fs.readFileSync(`${root}/maps/${map}.model.json`)).children;
    await page.evaluate(a => window.draw(a), { waffen, kids, tex, pos, look, fov, W: 1600, H: 900, people: men.map(([id, x, z, yaw, y = 0, holds = 'AK']) => ({ x, y: glb[id] ? y + 1.5 : y, z, yaw, glb: glb[id], bones: bones[id]?.[holds.split('|')[0]], parts: parts.filter(p => p.id === (glb[id] ? id + '-' + holds.split('|')[0] : id)) })), gun: gun && parts.filter(p => p.id.startsWith(gun)) });
    if (hud) await page.evaluate(kind => { // Nachbau aus Hud.luau
      const box = (x, y, w, h, c) => { const d = document.createElement('div'); d.style = `position:fixed;left:${800 + x}px;top:${450 + y}px;width:${w}px;height:${h}px;background:${c}`; document.body.append(d); return d; };
      if (kind === 'kreuz') for (const [x, y, w, h] of [[-22, -1, 9, 2], [13, -1, 9, 2], [-1, -22, 2, 9], [-1, 13, 2, 9]]) box(x, y, w, h, 'rgba(255,255,255,.85)');
      else {
        box(-300, -300, 600, 600, 'none').style.cssText += 'border-radius:50%;box-shadow:0 0 0 1200px #000';
        for (const [x, y, w, h] of [[0, 299, 270, 2], [330, 299, 270, 2], [299, 0, 2, 270], [299, 330, 2, 270], [285, 300, 30, 1], [300, 285, 1, 30]]) box(x - 300, y - 300, w, h, '#000');
      }
    }, hud);
    await page.screenshot({ path: `${out}/${name}.png`, timeout: 400000 }); await page.close(); console.log(name);
  }));
  await browser.close();
})();
