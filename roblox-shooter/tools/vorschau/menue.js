// node menue.js <Ausgabe von client_sim.py menue> <Zielordner> [Breite]   Bilder der Menueseiten. BUNDLE und UNIFORM_TMP wie in render.js / uniformen.py
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const root = path.join(__dirname, '../..'), [, , input, out, width = 1280] = process.argv, W = +width, H = 720;
const lines = fs.readFileSync(input, 'utf8').split('\n'), rows = k => lines.filter(l => l.startsWith(k + ' ') || l.startsWith(k + '\t')).map(l => l.split(k === 'GUI' || k === 'MUSTER' ? '\t' : ' '));
const url = (f, t) => `data:image/${t};base64,` + fs.readFileSync(f, 'base64');
(async () => {
  const tex = {}; for (const f of fs.readdirSync(root + '/texturen')) if (f.endsWith('.png')) tex[f.slice(0, -4)] = url(`${root}/texturen/${f}`, 'png');
  const waffen = fs.readFileSync(`${root}/modelle/Waffen.glb`, 'base64'), glb = fs.readFileSync(`${root}/modelle/SoldatRot.glb`, 'base64');
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const views = rows('KAMERA').filter(k => !process.env.NUR || process.env.NUR.split(',').includes(k[1]));
  for (const [, id, fov, ...c] of views) {
    const n = c.map(Number), look = rows('MUSTER').find(m => m[1] === id)[2];
    const page = await browser.newPage({ viewport: { width: W, height: H } }); page.on('pageerror', e => console.log('FEHLER', e.message)); page.setDefaultTimeout(100000);
    await page.setContent('<body style="margin:0;overflow:hidden"></body>'); await page.addScriptTag({ path: process.env.BUNDLE });
    const parts = rows('TEIL').filter(a => a[1] === id).map(a => { const v = a.slice(4).map(Number); return { shape: a[2], material: a[3], color: v.slice(0, 3), size: v.slice(3, 6), c: v.slice(6, 18) }; });
    const bones = {}; for (const a of rows('KNOCHEN')) if (a[1] === id) bones[a[2]] = a.slice(3).map(Number);
    await page.evaluate(a => window.draw(a), { waffen, tex, kids: [], room: rows('LICHT').filter(a => a[1] === id).map(a => a.slice(2).map(Number)), fov: +fov, W, H,
      pos: n.slice(0, 3), look: [n[0] - n[5] * 9, n[1] - n[8] * 9, n[2] - n[11] * 9],
      people: [{ x: 0, y: 0, z: 0, yaw: 0, glb, bones, parts, skin: look === 'Standard' ? null : url(`${process.env.UNIFORM_TMP}/Soldat_${look}_Rot.jpg`, 'jpeg') }] });
    await page.evaluate(list => { for (const [, , x, y, w, h, bg, bt, fg, size, align, round, fade, wrap, text] of list) {
      const d = document.createElement('div'), rgb = (s, a) => `rgba(${s.split(',').map(v => Math.round(v * 255)).join()},${a})`;
      d.style = `position:fixed;box-sizing:border-box;left:${x}px;top:${y}px;width:${w}px;height:${h}px;display:flex;align-items:center;justify-content:${{ Left: 'flex-start', Right: 'flex-end', Center: 'center' }[align]};text-align:${align};border-radius:${round}px;font:700 ${size * 0.86}px Montserrat,"DejaVu Sans","Liberation Sans",sans-serif;white-space:${+wrap ? 'normal' : 'nowrap'};line-height:1.15`;
      if (+fade) d.style.background = 'linear-gradient(rgba(0,0,0,.65),transparent)'; else if (bg !== '-') d.style.background = rgb(bg, 1 - bt);
      if (fg !== '-') d.style.color = rgb(fg, 1); d.textContent = text; document.body.append(d);
    } }, rows('GUI').filter(a => a[1] === id));
    await page.screenshot({ path: `${out}/Menue-${id}.png`, timeout: 100000 }); await page.close(); console.log(id);
  }
  await browser.close();
})();
