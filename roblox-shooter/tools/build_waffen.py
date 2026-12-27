"""Baut modelle/Waffen.glb: fuenf Waffen, Aufsaetze und die Arme der Ich-Ansicht, dazu src/shared/GunRest.luau."""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
from backen import *
from makehuman import glb
import waffen_formen as W
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
c = lambda r, g, b: np.array([r, g, b]) / 255
#          Farbe               rau  metall abgerieben          Staerke
LOOK = {'steel': (c(44, 46, 50), .42, .85, c(120, 120, 122), .55), 'poly': (c(33, 34, 36), .62, 0, c(70, 70, 70), .35), 'dark': (c(13, 13, 14), .8, 0, c(20, 20, 20), 0),
        'magazine': (c(52, 54, 57), .5, .7, c(128, 128, 128), .5), 'mag_steel': (c(40, 41, 44), .45, .85, c(125, 122, 118), .6), 'bare': (c(168, 168, 166), .28, 1, c(215, 215, 212), .5),
        'bare_dark': (c(92, 92, 94), .38, 1, c(170, 170, 168), .6), 'rubber': (c(22, 22, 23), .9, 0, c(40, 40, 40), .2), 'wood': (c(94, 47, 22), .42, 0, c(168, 108, 62), .35), 'olive': (c(66, 75, 47), .68, 0, c(128, 132, 100), .3),
        'silver': (c(186, 187, 190), .27, 1, c(232, 232, 232), .5), 'silver_dark': (c(96, 97, 100), .4, 1, c(180, 180, 180), .4), 'grip': (c(27, 27, 28), .75, 0, c(52, 52, 52), .3), 'scope': (c(24, 25, 27), .48, .4, c(80, 80, 82), .4),
        'glass': (c(26, 30, 48), .06, .5, c(26, 30, 48), 0), 'shell': (c(150, 30, 24), .45, 0, c(190, 80, 70), .2), 'brass': (c(190, 146, 66), .3, 1, c(230, 200, 130), .4), 'bead': (c(220, 90, 40), .4, 0, c(220, 90, 40), 0), 'strap': (c(150, 128, 92), .9, 0, c(180, 160, 120), .3)}
def paint(s, seed=0):
    S = s.size; col = np.zeros((S, S, 3)); rough = np.zeros((S, S)); metal = np.zeros((S, S)); h = np.zeros((S, S)); fine = np.random.default_rng(seed).random((S, S)); big, mid, tiny = s.noise(14, 1 + seed, 4), s.noise(60, 2 + seed, 3), s.noise(260, 3 + seed, 2)
    grain = s.noise(26, 5, 4, (.12, 1, 1)); warp = s.noise(9, 7, 3, (.25, 1, 1)); rings = .5 + .5 * np.sin(s.pos[..., 1] * 260 + s.pos[..., 2] * 200 + s.pos[..., 0] * 14 + warp * 34); fibre = s.noise(300, 8, 2, (.03, 1, 1)); stroke = s.noise(420, 6, 2, (.05, 1, 1))
    for n in s.mats:
        m = s.on(n); base, r, me, worn, amount = LOOK[n]; a = np.ones((S, S, 3)) * base; rr = np.full((S, S), r)
        if n == 'wood': a = a * (.5 + .3 * rings + .34 * grain + .42 * fibre)[..., None]; rr = rr + .12 * (1 - rings); h[m] = (fibre * 1.2 + rings * .3)[m]
        elif n in ('poly', 'grip', 'olive', 'rubber'): a = a * (.93 + .14 * tiny)[..., None]; h[m] = gaussian_filter(fine, .8)[m] * (3.2 if n == 'grip' else 2.2)
        elif n in ('silver', 'silver_dark', 'bare'): a = a * (.9 + .2 * stroke)[..., None]; rr = rr + .16 * (stroke - .5); h[m] = stroke[m] * .35
        else: a = a * (.96 + .08 * mid)[..., None]; rr = rr + .14 * (mid - .5); h[m] = tiny[m] * .5
        if n == 'grip': k = .5 + .5 * np.sign(np.sin(s.pos[..., 0] * 2600 + s.pos[..., 1] * 2600) * np.sin(s.pos[..., 0] * 2600 - s.pos[..., 1] * 2600)); a = a * (.8 + .35 * k)[..., None]; h[m] += gaussian_filter(k, 1)[m] * 1.5
        e = np.clip(s.edge * 1.5 - .15, 0, 1) * np.clip((mid * .55 + big * .75 - .52) * 5, 0, 1) * amount; scratch = np.clip((stroke * mid - .5) * 6, 0, 1) * amount * .16; e = np.clip(e + scratch, 0, 1)[..., None]
        a = a * (1 - e) + worn * e; dust = (np.clip((big - .45) * 2, 0, 1) * (1 - s.ao) * .5 + np.clip((big - .62) * 1.2, 0, .1))[..., None] * (0 if n in ('glass', 'dark') else .3 if me else .6); a = a * (1 - dust) + c(118, 104, 82) * dust; rr = rr + .35 * dust[..., 0]
        col[m] = a[m]; rough[m] = rr[m]; metal[m] = (me * (1 - .8 * dust[..., 0]))[m]
    col *= np.clip(.3 + .78 * s.ao ** .8, 0, 1.03)[..., None]
    return dict(img=jpg(col), mr=jpg(np.stack([np.ones((S, S)), np.clip(rough, .05, 1), np.clip(metal, 0, 1)], -1), 88), nimg=jpg(bumps(h, .9), 90))
def bake(gun, size):
    q = cull(gun.pieces); s = Sheet(q, size); maps = paint(s); parts = sorted({x.part for x in q}); out = {p: s.mesh(p, **maps) for p in parts}; print(gun.name, {p: len(m['t']) for p, m in out.items()}, 'Pixel/m', round(s.density)); return out

# ---- Haende: x vorn, y hoch, z rechts ----
def grasps(g):
    P = g.points; grip, fore = P['Grip'], P['Fore']; n = g.name; down = {'M4': (-.42, -.9, 0), 'AK': (-.3, -.95, 0), 'Sniper': (-.33, -.94, 0), 'Shotgun': (-.12, -.99, 0), 'Deagle': (.14, -.99, 0)}[n]; d = np.array(down) / np.linalg.norm(down); f = np.array([-d[1], d[0], 0])
    right = dict(at=grip + f * (-.012) + [0, 0, .016] - d * .012, fwd=f * .9 + np.array([0, 0, .42]), palm=np.array([0, 0, -.9]) + f * .42, elbow=(-.8, -.52, .3), oppose=38, fingers={2: (28, 42, 22)})
    if n == 'Shotgun': right['at'] = right['at'] - [0, .04, 0]; right['elbow'] = (-.55, -.8, .3)  # Aermel bleibt unter der Visierlinie
    if n == 'Deagle':
        left = dict(at=grip + f * .012 + [0, 0, -.03] + d * .012, fwd=f * .86 + np.array([0, 0, -.35]) + d * .3, palm=np.array([0, 0, .92]) + f * .3, elbow=(-.6, -.68, -.56), oppose=10); right['elbow'] = (-.62, -.68, .5)
    else: left = dict(at=fore + [0, -.03, -.004], fwd=(.5, .12, .84), palm=(0, 1, 0), elbow=(-.66, -.62, -.42), oppose=20)
    return right, left
def job(i):
    if i == 5: return 'Extra', bake(W.extras(), 1024), None, None
    g = W.ALL[i](); out = bake(g, 2048)
    if g.name == 'Shotgun': out['Mag']['p'] = out['Mag']['p'] + [0, 42 / g.k, 0]
    return g.name, out, g.points, g.slide
def arms_job(_):
    from waffen_arme import Arms, solids, half
    A = Arms(); res = {}
    for f in W.ALL:
        g = f(); right, left = grasps(g); r = A.pose('R', solids(g.pieces, right['at']), right)
        if g.name == 'Deagle': body = trimesh.Trimesh(r['p'], r['t'], process=False); gun = solids(g.pieces, left['at']); from scipy.spatial import cKDTree; tree = cKDTree(r['p']); solid = lambda p: gun(p) | ((tree.query(p)[0] < .004))
        else: solid = solids(g.pieces, left['at'])
        res[g.name] = (r, A.pose('L', solid, left))
    return res, A.textures()
def shrink(m):
    from PIL import Image as I
    for k in ('mr', 'nimg'):
        if len(m[k]) and I.open(io.BytesIO(m[k])).size[0] > 1024: b = io.BytesIO(); I.open(io.BytesIO(m[k])).resize((1024, 1024), I.LANCZOS).save(b, 'JPEG', quality=90, subsampling=0); m[k] = b.getvalue()
    return m
ROW = dict(M4=0, AK=1, Sniper=2, Shotgun=3, Deagle=4, Extra=5)
RBX = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])  # (vorn, hoch, rechts) -> Roblox (rechts, hoch, hinten)
def main():
    if '--uniformen' in sys.argv:  # nur die Aermel der Shop-Uniformen
        import uniformen; from waffen_arme import Arms
        out, soft = Arms().textures(True); uniformen.TMP.mkdir(exist_ok=True); shrunk = shrink(dict(soft))
        for k, b in out.items(): (uniformen.TMP / f'Aermel_{k}.jpg').write_bytes(b)
        (uniformen.TMP / 'Aermel_normal.jpg').write_bytes(shrunk['nimg']); (uniformen.TMP / 'Aermel_mr.jpg').write_bytes(shrunk['mr']); return
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as pool: arms = pool.submit(arms_job, 0); guns = list(pool.map(job, range(6))); arms, (cloth, soft) = arms.result()
    meshes = []; K = 3.5; vec = lambda p: 'v(%.4f, %.4f, %.4f)' % tuple(RBX @ np.asarray(p) * K); lua = []
    def put(name, m, row, maps): meshes.append(dict(m, **maps, name=name, p=m['p'] @ RBX.T, n=m['n'] @ RBX.T, at=[0, 0, row * .6]))
    for name, parts, pts, slide in guns:
        maps = shrink({k: next(iter(parts.values()))[k] for k in ('img', 'mr', 'nimg')})
        for p, m in parts.items(): put(name + '_' + p, m, ROW[name], maps)
        if pts:
            for side, a in zip(('RightHand', 'LeftHand'), arms[name]): put(name + '_' + side, a, ROW[name], dict(img=cloth['Rot'], **soft))
            m = parts['Mag']['p']; low = m[m[:, 1] < m[:, 1].min() + .012].mean(0); lua.append('\t%s = {\n\t\tRow = %d,\n\t\tSlide = %.3f,\n%s\t},\n' % (name, ROW[name], slide * K, ''.join('\t\t%s = %s,\n' % (k, vec(p)) for k, p in {**pts, 'MagazineEnd': low}.items())))
    from trimesh.creation import box
    b = box((.02, .02, .02)); cube = dict(p=np.array(b.vertices), n=np.array(b.vertex_normals), uv=np.zeros((8, 2)), t=np.array(b.faces))
    for n, o in (('Mass_Null', (0, 0, 0)), ('Mass_Rechts', (1, 0, 0)), ('Mass_Hoch', (0, 1, 0))): meshes.append(dict(cube, name=n, at=[*o[:2], -.6], color=[.5, .5, .5, 1]))
    meshes.append(dict(cube, name='Stoff_Blau', at=[0, 0, -.9], img=cloth['Blau'], **soft))
    glb(ROOT + '/modelle/Waffen.glb', meshes); print('Waffen.glb', os.path.getsize(ROOT + '/modelle/Waffen.glb') // 1024, 'KB', len(meshes), 'Netze'); big = [(m['name'], len(m['t'])) for m in meshes if len(m['t']) >= 20000]; assert not big, big
    open(ROOT + '/src/shared/GunRest.luau', 'w').write('-- Masse der Waffenmodelle in Studs, vorne ist -Z. Erzeugt von tools/build_waffen.py.\nlocal v = Vector3.new\nreturn {\n' + ''.join(lua) + '}\n')
if __name__ == '__main__': main()
