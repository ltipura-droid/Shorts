"""Arme der Ich-Ansicht: echter Koerper aus MakeHuman, je Waffe so gebeugt, dass die Finger anliegen."""
import math
import numpy as np, trimesh
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from makehuman import Base, Proxy, quads, normals, DATA
from backen import *
R4 = trimesh.transformations.rotation_matrix
S = 2048
import uniformen
AREA = {'aermel': ((.03, .247, .907, .767), (0, 0, 2048, 1216)), 'hand': (None, (4, 1222, 2040, 822))}
MH = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])  # MakeHuman (links, hoch, vorn) -> Waffe (vorn, hoch, rechts)
def norm(v): v = np.asarray(v, float); return v / np.linalg.norm(v)
def frame(f, p): f = norm(f); p = np.asarray(p, float); p = norm(p - f * p.dot(f)); return np.stack([f, p, np.cross(f, p)], 1)
def swing(a, b):
    a, b = norm(a), norm(b); ax = np.cross(a, b); s = np.linalg.norm(ax); return np.eye(3) if s < 1e-6 else R4(math.atan2(s, a.dot(b)), ax / s)[:3, :3]
def move(M, p): return p @ M[:3, :3].T + M[:3, 3]
def about(rot, c): M = np.eye(4); M[:3, :3] = rot; M[:3, 3] = c - rot @ c; return M

class Arms:
    def __init__(self):
        B = Base(); t = lambda p: 'macrodetails/' + p
        raw = B.morph({t('caucasian-male-young'): .75, t('african-male-young'): .25, t('universal-male-young-averagemuscle-averageweight'): .4, t('universal-male-young-maxmuscle-averageweight'): .6, t('proportions/male-young-maxmuscle-averageweight-idealproportions'): .5})
        S_ = lambda p: (p / 10) @ MH.T; self.J = {k: S_(v) for k, v in B.joints(raw).items()}; self.bones = {b['name']: i for i, b in enumerate(B.meta['bones'])}; share = lambda w: w / np.maximum(w.sum(1, keepdims=True), 1e-9); W = share(B.weights()); jacket = Proxy('outfit_male_casualsuit05')
        body = S_(raw); q = B.faces[(B.faces < 13380).all(1)]; body = body + .003 * normals(body, quads(q)); jp, jw = S_(jacket.fit(raw)), share(jacket.skin(W)); self.pieces, self.own, self.W, self.side = [], [], [], []
        for s in 'RL':
            hand = [i for n, i in self.bones.items() if n.endswith('.' + s) and (n.startswith(('wrist', 'finger', 'metacarpal')))]; low = hand + [i for n, i in self.bones.items() if n.endswith('.' + s) and n.startswith('lowerarm')]; arm = low + [i for n, i in self.bones.items() if n.endswith('.' + s) and n.startswith('upperarm')]
            sel = (B.faces < 13380).all(1) & (W[:, hand][B.faces].sum(2).min(1) > .12); self._add(body, quads(B.faces[sel]), B.uv, quads(B.fuv[sel]), W, 'hand', s)
            k = jw[:, arm].sum(1)[jacket.tris].min(1) > .45; self._add(jp, jacket.tris[k], jacket.uv, jacket.tuv[k], jw, 'aermel', s)
        self._pack_hands(); self.sheet = Sheet(self.pieces, S, own=self.own); self.axes = {}
        for s in 'RL':
            J = lambda n: self.J[f'{n}.{s}____head']; w, i, p = J('wrist'), J('finger2-1'), J('finger5-1'); fwd = norm((i + J('finger4-1')) / 2 - w); pal = np.cross(i - w, p - w); pal *= np.sign(pal.dot(J('finger1-3') - w)); self.axes[s] = (w, frame(fwd, pal), w + fwd * np.linalg.norm(i - w) * .9)
    def _add(self, p, t, uv, tuv, W, area, side):
        if area == 'hand':  # Haende bekommen ein eigenes, dicht gepacktes Feld
            used, small = np.unique(t, return_inverse=True); x_ = Piece.__new__(Piece); x_.p, x_.t, x_.mat, x_.part, x_.edge = p[used], small.reshape(-1, 3), area, side, np.zeros(len(used)); self.pieces.append(x_); self.own.append(None); self.W.append(W[used]); self.side.append(side); return
        (u0, v0, u1, v1), (x, y, w, h) = AREA[area]; key = np.stack([t.ravel(), tuv.ravel()], 1); u, inv = np.unique(key, axis=0, return_inverse=True); q = uv[u[:, 1]]; px = np.stack([x + (q[:, 0] - u0) / (u1 - u0) * w, y + (1 - q[:, 1] - v0) / (v1 - v0) * h], 1)
        used, small = np.unique(t, return_inverse=True); look = np.searchsorted(used, u[:, 0]); x_ = Piece.__new__(Piece); x_.p, x_.t, x_.mat, x_.part, x_.edge = p[used], small.reshape(-1, 3), area, side, np.zeros(len(used)); self.pieces.append(x_); self.own.append((look, inv.reshape(-1, 3), px)); self.W.append(W[used]); self.side.append(side)
        if px.min() < -1 or px.max() > S + 1: print('UV ausserhalb', area, side, q.min(0), q.max(0), np.percentile(q, [1, 99], axis=0).round(3).tolist())
    def _pack_hands(self):
        import xatlas
        i = [k for k, o in enumerate(self.own) if o is None]; x0, y0, w, h = AREA['hand'][1]; at = xatlas.Atlas(); area = 0
        for k in i: x = self.pieces[k]; at.add_mesh(x.p.astype('f4'), x.t.astype('u4')); area += np.linalg.norm(np.cross(x.p[x.t[:, 1]] - x.p[x.t[:, 0]], x.p[x.t[:, 2]] - x.p[x.t[:, 0]]), axis=1).sum() / 2
        den = math.sqrt(w * h / area)
        while True:  # gepackt wird hochkant, danach liegt das Feld quer
            po = xatlas.PackOptions(); po.padding = 4; po.resolution = h; po.texels_per_unit = float(den); at.generate(pack_options=po); W_, H_ = at.width, at.height
            if min(W_, H_) <= h and max(W_, H_) <= w and at.atlas_count == 1: break
            den *= .95
        for j, k in enumerate(i): vm, ix, uv = at[j]; q = uv * [W_, H_]; q = q if W_ >= H_ else q[:, ::-1]; self.own[k] = (vm.astype(int), ix.astype(int), q + [x0, y0])
        print('Haende Pixel/m', round(den))
    def pose(self, s, solid, grasp):
        """grasp: at = Punkt auf der Waffe, fwd/palm = Richtungen der Hand, elbow = Richtung vom Handgelenk zum Ellbogen."""
        J = lambda n: self.J[f'{n}.{s}____head']; w, rest, mid = self.axes[s]; T = np.eye(4); T[:3, :3] = frame(grasp['fwd'], grasp['palm']) @ rest.T; pal = T[:3, :3] @ rest[:, 1]; T[:3, 3] = np.asarray(grasp['at']) - T[:3, :3] @ mid
        hp, hw = self.pieces[self.side.index(s)].p, self.W[self.side.index(s)]; ids = lambda *n: [self.bones[f'{x}.{s}'] for x in n]; palm = hw[:, ids('wrist', 'metacarpal1', 'metacarpal2', 'metacarpal3', 'metacarpal4')].sum(1) > .8
        inside = lambda p: solid(p)
        for d in np.arange(-.07, .05, .003):  # Hand an die Waffe schieben
            if inside(move(T, hp[palm]) + pal * d).sum() > 6: break
        T[:3, 3] += pal * (d + grasp.get('press', .002)); M = {}
        for f in range(1, 6):
            fixed = grasp.get('fingers', {}).get(f); chain = np.eye(4); own = [ids(f'finger{f}-{k}')[0] for k in (1, 2, 3)]; angles = [0, 0, 0]
            lim = [(0, 80), (0, 95), (0, 60)] if f > 1 else [(0, 45), (0, 40), (0, 45)]
            def chainof(an):
                C = np.eye(4); out = []
                for k in range(3):
                    h, t = J(f'finger{f}-{k + 1}'), self.J[f'finger{f}-{k + 1}.{s}____tail']; ax = norm(np.cross(t - h, rest[:, 1])) if f > 1 else norm(np.cross(t - h, norm(rest[:, 1] * .45 + (J('finger4-1') - J('finger2-1')) / np.linalg.norm(J('finger4-1') - J('finger2-1')))))
                    if f == 1 and k == 0: C = C @ R4(math.radians(grasp.get('oppose', 0)) * (1 if s == 'R' else -1), rest[:, 0], h)
                    C = C @ R4(math.radians(an[k]), ax, h); out.append(C)
                return out
            if fixed: angles = list(fixed)
            else:
                for k in range(3):
                    test = hw[:, own[k:k + 1]].sum(1) > .5 if k < 2 else hw[:, own[2]] > .5
                    for a in np.arange(lim[k][0], lim[k][1] + 1, 5):
                        angles[k] = a; C = chainof(angles)
                        if inside(move(T @ C[k], hp[test])).sum() > 1: angles[k] = max(lim[k][0], a - 4); break
                    if k == 2 and angles[2] >= lim[2][1]: angles[2] = 35
            for k, C in enumerate(chainof(angles)): M[own[k]] = T @ C
        dirs = norm(J('lowerarm01') - J('wrist')); el = norm(grasp['elbow']); low = swing(T[:3, :3] @ dirs, el) @ T[:3, :3]; wr = move(T, w[None])[0]; L = np.eye(4); L[:3, :3] = low; L[:3, 3] = wr - low @ w; e = move(L, J('lowerarm01')[None])[0]
        up = swing(low @ norm(J('upperarm01') - J('lowerarm01')), grasp.get('shoulder', el * .8 + [-.4, .25, 0])) @ low; U = np.eye(4); U[:3, :3] = up; U[:3, 3] = e - up @ J('lowerarm01')
        out = []
        for i, x in enumerate(self.pieces):
            if self.side[i] != s: continue
            Wt = self.W[i]; p = np.zeros_like(x.p); tot = np.zeros(len(p))
            for n, b in self.bones.items():
                c = Wt[:, b]
                if not c.any(): continue
                X = M.get(b) if n.endswith('.' + s) else None
                if X is None: X = L if n.startswith('lowerarm') else T if n.startswith(('wrist', 'metacarpal')) and n.endswith('.' + s) else U
                p += c[:, None] * move(X, x.p); tot += c
            p /= tot[:, None]; nr = normals(p, x.t); v = self.sheet.src[i]; out.append((p[v], nr[v], self.sheet.U[i], self.sheet.T[i]))
        o = np.cumsum([0] + [len(a[0]) for a in out]); return dict(p=np.concatenate([a[0] for a in out]), n=np.concatenate([a[1] for a in out]), uv=np.concatenate([a[2] for a in out]), t=np.concatenate([a[3] + k for a, k in zip(out, o)]))
    def textures(self, looks=False):
        s = self.sheet; src = {}
        for k, f in (('d', 'outfit_male_casualsuit05.jpg'), ('n', 'outfit_male_casualsuit05_normal.jpg')):
            im = Image.open(DATA + 'textures/' + f).convert('RGB'); z = im.size; (u0, v0, u1, v1), (x, y, w, h) = AREA['aermel']; a = np.zeros((S, S, 3)); a[y:y + h, x:x + w] = np.asarray(im.crop((int(u0 * z[0]), int(v0 * z[1]), int(u1 * z[0]), int(v1 * z[1]))).resize((w, h), Image.LANCZOS)) / 255; src[k] = a
        sl, hd = s.on('aermel'), s.on('hand'); G = src['d'].mean(2); det = np.clip(G / np.maximum(gaussian_filter(G, 30), .02), .6, 1.35); nx, ny = src['n'][..., 0] * 2 - 1, src['n'][..., 1] * 2 - 1; bad = src['n'].sum(2) < .5; nx[bad] = 0; ny[bad] = 0; nx[~sl] = 0; ny[~sl] = 0
        warp = np.stack([s.noise(9, 91), s.noise(9, 92), s.noise(9, 93)], -1) * .05; yy, xx = np.mgrid[0:S, 0:S]
        def blobs(scale, seed, art):
            at, sq = uniformen.raster(s.pos, warp, art); sq = 1 if sq is None else sq
            r = np.random.default_rng(seed); out = 0
            for a, m, o in ((.72, 1, 3), (.28, 2.3, 1)): vol = r.random((48, 48, 48)); out = out + a * map_coordinates(vol, np.moveaxis((at * sq * scale * m + 960) % 48, -1, 0), order=o, mode='grid-wrap')
            return out
        masks = lambda art: [np.clip((blobs(sc, sd, art) - cut) * 60, 0, 1)[..., None] for sc, sd, cut in ((8, 11, .55), (10, 12, .6), (13, 13, .64), (18, 14, .69))]
        weave = 1 + .1 * np.sin((xx + yy) * 1.15) * .6 + .05 * (np.random.default_rng(2).random((S, S)) - .5); big, mid, tiny = s.noise(11, 21, 4), s.noise(55, 22, 3), s.noise(300, 23, 2); fine = np.random.default_rng(5).random((S, S))
        rgb = lambda *c: np.array(c) / 255; pal = {'Rot': [rgb(168, 148, 116), rgb(138, 113, 83), rgb(108, 102, 72), rgb(190, 173, 142), rgb(84, 64, 46)], 'Blau': [rgb(118, 126, 125), rgb(88, 98, 97), rgb(70, 78, 72), rgb(148, 155, 151), rgb(48, 54, 56)]}
        if looks: pal = {k: v['camo'] for k, v in uniformen.LOOKS.items()}
        # Handschuh: Leder innen, Knoechelschutz aussen, Naehte an den Gelenken
        palm = np.zeros((S, S)); pad = np.zeros((S, S)); seam = np.zeros((S, S)); cuff = np.zeros((S, S)); strap = np.zeros((S, S)); left = s.pos[..., 2] < 0
        for sd in 'RL':
            on = hd & (left == (sd == 'L')); w, rest, _ = self.axes[sd]; palm[on] = np.clip(s.nor[on] @ rest[:, 1] * 3 + .3, 0, 1); along = (s.pos - w) @ rest[:, 0]; cuff[on] = np.clip((.012 - along[on]) * 300, 0, 1); strap[on] = ((along[on] > -.028) & (along[on] < -.004)) * 1.
            for f in range(2, 6):
                k = self.J[f'finger{f}-1.{sd}____head'] - rest[:, 1] * .012 + rest[:, 0] * .004; q = s.pos - k; d = np.sqrt((q @ rest[:, 0] / 1.35) ** 2 + (q @ rest[:, 2] / .78) ** 2 + (q @ rest[:, 1] / 1.2) ** 2); pad[on] = np.maximum(pad[on], np.clip((.0135 - d[on]) * 350, 0, 1))
                for j in (2, 3):
                    h, t = self.J[f'finger{f}-{j}.{sd}____head'], self.J[f'finger{f}-{j}.{sd}____tail']; q = s.pos - h; far = np.linalg.norm(q, axis=-1) < .016; seam[on & far] = np.maximum(seam[on & far], np.clip(1 - abs((q @ norm(t - h))[on & far]) / .0011, 0, 1))
        pad *= 1 - palm; crease = np.clip(1 + .6 * (ny * .8 - nx * .5), .55, 1.35); shade = np.clip(.42 + .65 * s.ao ** .8, 0, 1.03); dirt = np.clip((big - .46) * 3, 0, 1); out = {}
        glove = np.ones((S, S, 3)) * rgb(112, 98, 74); glove = glove * (1 - palm[..., None]) + rgb(74, 58, 42) * (.8 + .4 * mid)[..., None] * palm[..., None]; glove = glove * (1 - .5 * seam[..., None]); glove = glove * (1 - pad[..., None]) + rgb(84, 73, 55) * pad[..., None]; glove = glove * (1 - .75 * strap[..., None] * (1 - pad[..., None])) + rgb(38, 37, 34) * .75 * strap[..., None]
        glove = glove * (.88 + .24 * tiny)[..., None] * (1 - .28 * dirt)[..., None]
        for team, p in pal.items():
            c = np.ones((S, S, 3)) * p[0]
            for m, col in zip(masks(uniformen.LOOKS[team]['art'] if team in uniformen.LOOKS else 'flecken'), p[1:]): c = c * (1 - m) + col * m
            worn = np.clip((crease - 1.06) * 3, 0, .35)[..., None]; c = c * (det * crease * weave)[..., None] * .92; c = c * (1 - worn) + (c * 1.25 + .05) * worn; d = (dirt * .3 + np.clip((mid - .6) * 3, 0, 1) * .2)[..., None]; c = c * (1 - d) + rgb(92, 74, 52) * d; c[hd] = glove[hd]; out[team] = jpg(c * shade[..., None])
        h = gaussian_filter(fine, .8) * 1.6; h[hd] += (gaussian_filter(pad, 1.2) * 5 - gaussian_filter(seam, .8) * 4 + tiny * 1.5)[hd]; n = bumps(h, .8) * 2 - 1; n[..., 0] += nx * 1.1; n[..., 1] += ny * 1.1; mr = np.stack([np.ones((S, S)), np.where(hd, .82 - .3 * pad, .93), np.zeros((S, S))], -1)
        return out, dict(nimg=half(unit(n) * .5 + .5), mr=half(mr))
def half(a): return jpg((a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4, 90)

def solids(pieces, near, reach=.16):
    """Test, ob Punkte in der Waffe stecken: jedes geschlossene Teil einzeln."""
    ms = [m for m in (trimesh.Trimesh(x.p, x.t, process=True) for x in pieces) if m.is_watertight and np.linalg.norm(np.clip(near, *m.bounds) - near) < reach]
    def test(p):
        hit = np.zeros(len(p), bool)
        for m in ms:
            i = np.nonzero(((p > m.bounds[0]) & (p < m.bounds[1])).all(1) & ~hit)[0]
            if len(i): hit[i] = m.contains(p[i])
        return hit
    return test
