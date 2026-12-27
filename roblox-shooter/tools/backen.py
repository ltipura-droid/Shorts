"""Gemeinsames Werkzeug: runde Formen bauen, verdeckte Flaechen entfernen, Texturen in einen Atlas backen."""
import io, math
import numpy as np, trimesh, xatlas, mapbox_earcut as earcut
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from shapely.geometry import Polygon

def sphere(n): i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); a = math.pi * (1 + 5 ** .5) * i; return np.stack([np.cos(a) * np.sin(ph), np.cos(ph), np.sin(a) * np.sin(ph)], -1)
def unit(a): return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
def facing(p, t): return unit(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]))

class Piece:
    """Ein geschlossenes Teil. edge: 1 an Kanten, dort scheuert die Farbe ab."""
    def __init__(self, p, t, mat, part, edge=None):
        self.p, self.t, self.mat, self.part = np.asarray(p, float), np.asarray(t, int), mat, part
        self.edge = np.zeros(len(self.p)) if edge is None else np.asarray(edge, float)
        a, b, c = (self.p[self.t[:, k]] for k in range(3))
        if (a * np.cross(b, c)).sum() < 0: self.t = self.t[:, ::-1]
        self.t = self.t[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-12]

def extrude(outline, width, bevel, mat, part, holes=(), x=0., soft=0., steps=2):
    """Seitenprofil (vor, hoch) mit gerundeten Kanten auf Breite ziehen."""
    P = Polygon(outline, holes).buffer(0)
    if soft: P = P.buffer(-soft).buffer(2 * soft, quad_segs=3).buffer(-soft, quad_segs=3)
    if P.geom_type != 'Polygon': P = max(P.geoms, key=lambda g: g.area)
    P = P.simplify(.00012); rings = []
    for k, r in enumerate([P.exterior, *P.interiors]):
        q = np.array(r.coords)[:-1]; area = (q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]).sum()
        rings.append(q[::-1] if (area > 0) == (k > 0) else q)
    levels = [(bevel * (1 - math.sin(a)), bevel * (1 - math.cos(a))) for a in np.linspace(0, math.pi / 2, steps + 1)]  # (Einzug, Tiefe ab Aussenflaeche)
    layers = [(i, width / 2 - z) for i, z in levels] + [(i, -width / 2 + z) for i, z in levels[::-1]]
    V, T, E, o = [], [], [], 0; caps = []
    for q in rings:
        n = len(q); e1, e2 = unit(q - np.roll(q, 1, 0)), unit(np.roll(q, -1, 0) - q); n1, n2 = np.stack([-e1[:, 1], e1[:, 0]], 1), np.stack([-e2[:, 1], e2[:, 0]], 1)
        m = (n1 + n2) / np.maximum(1 + (n1 * n2).sum(1, keepdims=True), .35)
        for j, (i, z) in enumerate(layers):
            r = q + m * i; V.append(np.stack([r[:, 0], r[:, 1], np.full(n, z)], 1)); E.append(np.full(n, 1. if j in (0, 1, 2, len(layers) - 1, len(layers) - 2, len(layers) - 3) else 0))
        for j in range(len(layers) - 1):
            a = np.arange(n); b = (a + 1) % n; A, B = o + j * n, o + (j + 1) * n; T += [np.stack([A + a, B + a, B + b], 1), np.stack([A + a, B + b, A + b], 1)]
        caps.append((o, n, (len(layers) - 1) * n)); o += n * len(layers)
    V, E = np.concatenate(V), np.concatenate(E); flat = np.concatenate(rings); ends = np.cumsum([n for _, n, _ in caps]).astype(np.uint32)
    tri = earcut.triangulate_float64(flat, ends).reshape(-1, 3).astype(int); front = np.concatenate([np.arange(c, c + n) for c, n, _ in caps]); back = np.concatenate([np.arange(c + d, c + d + n) for c, n, d in caps])
    f = front[tri]; c = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]])[:, 2].sum(); T += [f if c > 0 else f[:, ::-1], back[tri][:, ::-1] if c > 0 else back[tri]]
    # Umlaufsinn der Seitenwaende an die Deckel angleichen
    V = np.stack([V[:, 0], V[:, 1], V[:, 2] + x], 1); T = np.concatenate(T); m = trimesh.Trimesh(V, T, process=False); trimesh.repair.fix_normals(m, multibody=False)
    return Piece(V, m.faces, mat, part, E)

def tube(stations, mat, part, seg=20, power=2., cap=True, hollow=0.):
    """Runde Form entlang einer Linie. stations: (Punkt3, halbe Hoehe, halbe Breite[, Eckigkeit])."""
    C = np.array([s[0] for s in stations], float); d = unit(np.gradient(C, axis=0)); th = np.linspace(0, 2 * math.pi, seg, endpoint=False) + math.pi / seg; V, E = [], []
    for k, s in enumerate(stations):
        side = np.array([0, 0, 1.]) if abs(d[k][2]) < .9 else np.array([1., 0, 0]); up = unit(np.cross(side, d[k])); side = unit(np.cross(d[k], up)); e = 2 / (s[3] if len(s) > 3 else power)
        c, n = np.cos(th), np.sin(th); V.append(C[k] + np.outer(np.sign(n) * abs(n) ** e * s[1], up) + np.outer(np.sign(c) * abs(c) ** e * s[2], side))
        E.append(np.full(seg, 0.))
    for k in range(1, len(stations) - 1):
        a, b, c = (np.array(stations[k + j][1:3]) for j in (-1, 0, 1))
        if (b >= a - 1e-9).all() and (b >= c - 1e-9).all() and ((b - a).max() > 3e-4 or (b - c).max() > 3e-4): E[k][:] = 1
    n = len(stations); T = []; a = np.arange(seg); b = (a + 1) % seg
    for k in range(n - 1): T += [np.stack([k * seg + a, (k + 1) * seg + b, (k + 1) * seg + a], 1), np.stack([k * seg + a, k * seg + b, (k + 1) * seg + b], 1)]
    V = np.concatenate(V); E = np.concatenate(E)
    if cap:
        V = np.concatenate([V, [C[0], C[-1]]]); E = np.append(E, [0, 0]); T += [np.stack([np.full(seg, len(V) - 2), b, a], 1), np.stack([np.full(seg, len(V) - 1), (n - 1) * seg + a, (n - 1) * seg + b], 1)]
    m = trimesh.Trimesh(V, np.concatenate(T), process=False); trimesh.repair.fix_normals(m, multibody=False); return Piece(V, m.faces, mat, part, E)

def merged(pieces):
    o = np.cumsum([0] + [len(x.p) for x in pieces]); return trimesh.Trimesh(np.concatenate([x.p for x in pieces]), np.concatenate([x.t + k for x, k in zip(pieces, o)]), process=False)
def cull(pieces, rays=60):
    """Dreiecke weglassen, die von aussen nie zu sehen sind."""
    world = {k: merged([x for x in pieces if x.part == k]) for k in {x.part for x in pieces}}; D = sphere(rays); out = []
    for x in pieces:
        n = facing(x.p, x.t); c = x.p[x.t].mean(1); seen = np.zeros(len(x.t), bool); m = world[x.part]
        for k in range(4):
            q = c if k == 3 else c * .1 + x.p[x.t[:, k]] * .9
            for d in D:
                i = np.nonzero((n @ d > .04) & ~seen)[0]
                if len(i): seen[i] |= ~m.ray.intersects_any(q[i] + n[i] * .0001, np.broadcast_to(d, (len(i), 3)))
        if seen.any(): u, inv = np.unique(x.t[seen], return_inverse=True); y = Piece.__new__(Piece); y.p, y.t, y.mat, y.part, y.edge = x.p[u], inv.reshape(-1, 3), x.mat, x.part, x.edge[u]; out.append(y)
    return out
def crease(p, t, angle=38):
    """Glatte Normalen, aber an scharfen Kanten getrennt. Gibt je Dreiecksecke eine Normale."""
    n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); u = unit(n); lim = math.cos(math.radians(angle)); out = np.zeros((len(t), 3, 3)); by = [[] for _ in p]
    _, same = np.unique(np.round(p, 6), axis=0, return_inverse=True); same = same.reshape(-1)
    for f, c in enumerate(t):
        for v in c: by[same[v]].append(f)
    for f, c in enumerate(t):
        for k, v in enumerate(c): g = np.array(by[same[v]]); g = g[u[g] @ u[f] > lim]; out[f, k] = n[g].sum(0)
    return unit(out)

class Sheet:
    """Texturatlas fuer eine Gruppe von Teilen: liefert je Pixel Ort, Normale, Material, Kante und Schatten."""
    def __init__(self, pieces, size, ao_world=None, padding=4, own=None):
        self.size = S = size
        if own is None: at = self._pack(pieces, S, padding); size_ = np.array([at.width, at.height])
        self.P, self.N, self.U, self.T, self.part, self.src = [], [], [], [], [], []; mats = sorted({x.mat for x in pieces}); self.mats = mats
        self.pos = np.zeros((S, S, 3), 'f4'); self.nor = np.zeros((S, S, 3), 'f4'); self.edge = np.zeros((S, S), 'f4'); self.mat = np.full((S, S), -1)
        for k, x in enumerate(pieces):
            vm, ix, uv = at[k] if own is None else own[k]; ix = ix.astype(int); uv = uv * size_ if own is None else uv; cn = crease(x.p, x.t); P, T = x.p[vm], ix
            for f, c in enumerate(ix): self._paint(uv[c], P[c], cn[f], x.edge[vm[c]], mats.index(x.mat))
            key = np.concatenate([ix.reshape(-1, 1), np.round(cn.reshape(-1, 3) * 200)], 1); u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            self.P.append(P[ix.reshape(-1)[first]]); self.N.append(cn.reshape(-1, 3)[first]); self.U.append(uv[ix.reshape(-1)[first]] / S); self.T.append(inv.reshape(-1, 3)); self.part.append(x.part); self.src.append(vm[ix.reshape(-1)[first]])
        idx = tuple(distance_transform_edt(self.mat < 0, return_distances=False, return_indices=True)); self.pos, self.nor, self.edge, self.mat = self.pos[idx], unit(self.nor[idx]), self.edge[idx], self.mat[idx]
        q = S // 512 or 1; p, n = self.pos[q // 2::q, q // 2::q].reshape(-1, 3), self.nor[q // 2::q, q // 2::q].reshape(-1, 3); w = ao_world or merged(pieces); hit = np.zeros(len(p)); tot = np.zeros(len(p))
        for d in sphere(48):  # Umgebungsverdeckung je Pixel: nahe Flaechen dunkeln ab
            c = n @ d; i = np.nonzero(c > .08)[0]; tot[i] += c[i]; o = p[i] + n[i] * .0004; h = w.ray.intersects_first(o, np.broadcast_to(d, (len(i), 3))); hit[i] += (h < 0) * c[i]
        a = (hit / np.maximum(tot, 1e-6)).reshape(S // q, S // q); self.ao = np.asarray(Image.fromarray((gaussian_filter(a, .6) * 255).astype('u1')).resize((S, S), Image.BICUBIC)) / 255.
    def _pack(self, pieces, S, padding):
        at = xatlas.Atlas()
        for x in pieces: at.add_mesh(x.p.astype('f4'), x.t.astype('u4'))
        po = xatlas.PackOptions(); po.padding = padding; po.resolution = 0; po.bilinear = True; area = sum(np.linalg.norm(np.cross(x.p[x.t[:, 1]] - x.p[x.t[:, 0]], x.p[x.t[:, 2]] - x.p[x.t[:, 0]]), axis=1).sum() / 2 for x in pieces); den = S / math.sqrt(area)
        while True:
            po.texels_per_unit = float(den); at.generate(pack_options=po)
            if max(at.width, at.height) <= S: break
            den *= .96
        self.density = den; return at
    def _paint(self, uv, P, N, E, m):
        a, b, c = uv; S = self.size; x0, y0 = np.maximum(np.floor(uv.min(0) - 1.5).astype(int), 0); x1, y1 = np.minimum(np.ceil(uv.max(0) + 1.5).astype(int), S - 1); det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9 or x1 < x0 or y1 < y0: return
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det; w0 = 1 - w1 - w2
        long = max(np.linalg.norm(b - a), np.linalg.norm(c - b), np.linalg.norm(a - c)); e = min(.5, .8 * long / abs(det)); i = (w0 > -e) & (w1 > -e) & (w2 > -e); i &= (self.mat[y0:y1 + 1, x0:x1 + 1] < 0) | ((w0 >= 0) & (w1 >= 0) & (w2 >= 0))
        yy, xx = (Y[i] - .5).astype(int), (X[i] - .5).astype(int); w = np.clip(np.stack([w0[i], w1[i], w2[i]], 1), 0, 1); w /= w.sum(1, keepdims=True); self.pos[yy, xx] = w @ P; self.nor[yy, xx] = w @ N; self.edge[yy, xx] = w @ E; self.mat[yy, xx] = m
    def on(self, *names): return np.isin(self.mat, [self.mats.index(n) for n in names if n in self.mats])
    def noise(self, scale, seed, octaves=1, stretch=(1, 1, 1)):
        r = np.random.default_rng(seed); out = tot = 0; amp = 1
        for k in range(octaves): vol = r.random((48, 48, 48)).astype('f4'); c = (self.pos * scale * 2 ** k * np.array(stretch) + 960) % 48; out = out + amp * map_coordinates(vol, np.moveaxis(c, -1, 0), order=1, mode='grid-wrap'); tot += amp; amp *= .55
        return out / tot
    def mesh(self, part, **kw):
        i = [k for k, x in enumerate(self.part) if x == part]; o = np.cumsum([0] + [len(self.P[k]) for k in i]); return dict(name=part, p=np.concatenate([self.P[k] for k in i]), n=np.concatenate([self.N[k] for k in i]), uv=np.concatenate([self.U[k] for k in i]), t=np.concatenate([self.T[k] + a for k, a in zip(i, o)]), **kw)
def bumps(h, strength):
    gy, gx = np.gradient(h); n = np.stack([-gx * strength, gy * strength, np.ones_like(h)], -1); return unit(n) * .5 + .5
def jpg(a, q=92): b = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255).astype('u1')).save(b, 'JPEG', quality=q, subsampling=0); return b.getvalue()
