"""Baut die Soldaten als ein glattes 3D-Modell mit Skelett (modelle/*.glb) und src/shared/SoldierRig.luau-Daten.
Koerper, Haut, Jacke, Hose und Stiefel: MakeHuman (CC0). Weste, Helm und Taschen entstehen hier.
Aufruf: MH_DATA=<ordner>/ara3d-data/package/assets python3 tools/build_soldat.py"""
import io, json, math, os, sys
import numpy as np, trimesh, xatlas
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, distance_transform_edt
from scipy.spatial import cKDTree
from makehuman import *
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = ROOT + '/modelle'; os.makedirs(OUT, exist_ok=True)
import uniformen
SIZE = 2048; rng = np.random.default_rng(4)
LIMBS = ['LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
         'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot']
PARENT = [-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13]
T_ = lambda p: 'macrodetails/' + p
B = Base()
raw = B.morph({T_('caucasian-male-young'): 0.75, T_('caucasian-male-old'): 0.0, T_('asian-male-young'): 0.0, T_('african-male-young'): 0.25,
               T_('universal-male-young-averagemuscle-averageweight'): 0.4, T_('universal-male-young-maxmuscle-averageweight'): 0.6,
               T_('proportions/male-young-maxmuscle-averageweight-idealproportions'): 0.5})
BW = B.weights(); bone = {b['name']: i for i, b in enumerate(B.meta['bones'])}

# ---- Finger greifen lassen ----
def curl(p):
    J = B.joints(p); p = p.copy()
    for s in 'LR':
        wrist, idx, pinky = J[f'wrist.{s}____head'], J[f'finger2-1.{s}____head'], J[f'finger5-1.{s}____head']
        palm = np.cross(idx - wrist, pinky - wrist); palm /= np.linalg.norm(palm)
        tip = J[f'finger1-3.{s}____head']; palm *= np.sign(np.dot(tip - wrist, palm)) or 1  # Daumen liegt auf der Handflaechenseite
        for f in range(1, 6):
            M = np.eye(4); mats = []
            for k, deg in enumerate(((10, 18, 22) if f == 1 else (62, 62, 38))):
                h, t = J[f'finger{f}-{k + 1}.{s}____head'], J[f'finger{f}-{k + 1}.{s}____tail']
                axis = np.cross(t - h, palm if f > 1 else (pinky - idx)); axis /= np.linalg.norm(axis)
                M = M @ trimesh.transformations.rotation_matrix(math.radians(deg), axis, h); mats.append((bone[f'finger{f}-{k + 1}.{s}'], M.copy()))
            q = np.c_[raw_h(p)]; total = sum(BW[:, b] for b, _ in mats); d = sum(BW[:, b, None] * ((q @ m.T)[:, :3] - q[:, :3]) for b, m in mats); p = p + d
    return p
def raw_h(p): return np.c_[p, np.ones(len(p))]
posed = curl(raw)
y0 = None
J = {k: v for k, v in B.joints(raw).items()}

# ---- Teile aus MakeHuman anziehen ----
group = np.zeros((len(bone), len(LIMBS)))
def to(name, **k):
    for l, w in k.items(): group[bone[name], LIMBS.index(l)] = w
for n in bone:
    side = 'Left' if n.endswith('.L') else 'Right'; s = n.split('.')[0]
    if s in ('root', 'pelvis', 'spine05'): to(n, LowerTorso=1)
    elif s.startswith('spine') or s in ('clavicle', 'breast', 'neck01'): to(n, UpperTorso=1)
    elif s == 'shoulder01': to(n, **{'UpperTorso': 0.5, side + 'UpperArm': 0.5})
    elif s == 'neck02': to(n, UpperTorso=0.5, Head=0.5)
    elif s.startswith('upperarm'): to(n, **{side + 'UpperArm': 1})
    elif s.startswith('lowerarm'): to(n, **{side + 'LowerArm': 1})
    elif s == 'wrist' or s.startswith('finger') or s.startswith('metacarpal'): to(n, **{side + 'Hand': 1})
    elif s.startswith('upperleg'): to(n, **{side + 'UpperLeg': 1})
    elif s.startswith('lowerleg'): to(n, **{side + 'LowerLeg': 1})
    elif s == 'foot' or s.startswith('toe'): to(n, **{side + 'Foot': 1})
    else: to(n, Head=1)
LW = BW @ group; LW /= LW.sum(1, keepdims=True)
jacket, shoes, eyes, brows = Proxy('outfit_male_casualsuit05'), Proxy('shoes_shoes02'), Proxy('eyes_low-poly'), Proxy('eyebrows_eyebrow006')
shoe_p = shoes.fit(raw); y0 = shoe_p[:, 1].min(); S = lambda p: (p - [0, y0, 0]) / 10
raw_m, posed_m = S(raw), S(posed); J = {k: S(v) for k, v in J.items()}
parts = []  # dict(name, p, t, uv, tuv, w)
def rim(p, t):  # kleiner Abstand entlang der Normalen
    return normals(p, t)
bodyF = (B.faces < 13380).all(1); q = B.faces
head_w, hand_w = LW[:, 2], LW[:, 5] + LW[:, 8]
neck_y = J['neck01____head'][1]
head_f = bodyF & (raw_m[q][..., 1].min(1) > neck_y - 0.03) & (hand_w[q].max(1) < .1) & (np.abs(raw_m[q][..., 0]).max(1) < 0.13)
hand_f = bodyF & (hand_w[q].max(1) > 0.02)
parts.append(dict(name='kopf', p=raw_m, t=quads(q[head_f]), uv=B.uv, tuv=quads(B.fuv[head_f]), w=LW))
ht = quads(q[hand_f]); hp = posed_m + 0.0035 * normals(posed_m, quads(q[bodyF]))
parts.append(dict(name='hand', p=hp, t=ht, uv=B.uv, tuv=quads(B.fuv[hand_f]), w=LW))
for n, x in (('jacke', jacket), ('schuh', shoes), ('auge', eyes)): parts.append(dict(name=n, p=S(x.fit(raw)), t=x.tris, uv=x.uv, tuv=x.tuv, w=x.skin(LW)))
jp = parts[2]
# Die offene Jacke liegt spaeter unter der Weste; die Falten bleiben an Armen und Beinen sichtbar.
jw = jp['w']; torso_t = jp['t'][(jw[jp['t']][:, :, [0, 1]].sum(2) > 0.55).all(1)]
torso = trimesh.Trimesh(jp['p'], torso_t, process=False); full = trimesh.Trimesh(jp['p'], jp['t'], process=False)
headm = trimesh.Trimesh(raw_m, parts[0]['t'], process=False)
def cast(mesh, o, d):
    """Naechster Treffer von aussen; Luecken werden aus den Nachbarn gefuellt."""
    sh = o.shape[:-1]; o, d = o.reshape(-1, 3), d.reshape(-1, 3); dist = np.full(len(o), np.nan)
    loc, ray, _ = mesh.ray.intersects_location(o, d, multiple_hits=False); dist[ray] = np.linalg.norm(loc - o[ray], axis=1); dist = dist.reshape(sh)
    if np.isnan(dist).any(): i = distance_transform_edt(np.isnan(dist), return_distances=False, return_indices=True); dist = dist[tuple(i)]
    return dist
gear = []  # (punkte, dreiecke, material, gewichte)
def rigid(limb, n): w = np.zeros((n, len(LIMBS))); w[:, LIMBS.index(limb)] = 1; return w
def grid_tris(a, b, wrap=False):
    i, k = np.meshgrid(np.arange(a - 1), np.arange(b if wrap else b - 1), indexing='ij'); k2 = (k + 1) % b
    A, B_, C, D = i * b + k, i * b + k2, (i + 1) * b + k2, (i + 1) * b + k
    return np.concatenate([np.stack([A, B_, C], -1).reshape(-1, 3), np.stack([A, C, D], -1).reshape(-1, 3)])
def put(p, t, mat, limb=None, w=None, out=None):
    """out: Punkt im Inneren, damit die Flaechen nach aussen zeigen."""
    p = np.asarray(p, float).reshape(-1, 3)
    if out is not None:
        c = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); m = p[t].mean(1) - np.asarray(out)
        if (c * m).sum() < 0: t = t[:, ::-1]
    gear.append((p, t, mat, w if w is not None else rigid(limb, len(p))))
def edge(n, power=0.35, width=0.12):
    """1 in der Mitte, rund auf 0 am Rand."""
    u = np.linspace(0, 1, n); d = np.minimum(u, 1 - u) / width; return np.clip(1 - (1 - np.clip(d, 0, 1)) ** 2, 0, 1) ** power
def box(center, size, mat, limb, axes=None, r=0.35, n=3, squash=None):
    """Runder Kasten: weiche Kanten statt Klotz. axes: Spalten = Breite, Hoehe, Tiefe (nach aussen)."""
    if n == 3 and sorted(size)[1] < .06: n = 2  # Kleinteile brauchen weniger
    g = np.linspace(-1, 1, n + 1); P, Tt = [], []; o = 0
    for ax in range(3):
        for s in (-1, 1):
            a, b = np.meshgrid(g, g, indexing='ij'); f = np.zeros((n + 1, n + 1, 3)); f[..., ax] = s; f[..., (ax + 1) % 3] = a; f[..., (ax + 2) % 3] = b
            t = grid_tris(n + 1, n + 1); P.append(f.reshape(-1, 3)); Tt.append((t if s < 0 else t[:, ::-1]) + o); o += (n + 1) ** 2
    P, Tt = np.concatenate(P), np.concatenate(Tt); P = np.sign(P) * np.abs(P) ** 0.8
    half = np.asarray(size) / 2; rad = r * half.min(); inner = np.maximum(half - rad, 1e-4); X = P * half
    core = np.clip(X, -inner, inner); d = X - core; d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); X = core + d * rad
    if squash is not None: X = squash(X, half)
    axes = np.eye(3) if axes is None else np.asarray(axes).T
    u, inv = np.unique(np.round(X, 6), axis=0, return_inverse=True); X, Tt = u, inv.reshape(-1)[Tt]; Tt = Tt[(Tt[:, 0] != Tt[:, 1]) & (Tt[:, 1] != Tt[:, 2]) & (Tt[:, 0] != Tt[:, 2])]
    put(X @ axes.T + np.asarray(center), Tt, mat, limb, out=np.asarray(center))
sh_y = J['upperarm01.L____head'][1]; waist = J['spine04____head'][1]; hip = J['upperleg01.L____head'][1]
cz = J['spine02____head'][2]
print('Schulter %.3f Taille %.3f Huefte %.3f Hals %.3f' % (sh_y, waist, hip, neck_y))
# Plattentraeger: vorne und hinten
top_f, top_b, low = sh_y - 0.025, sh_y + 0.01, waist - 0.005
def panel(sign, top, lift):
    nu, nv = 17, 17; u = np.linspace(-1, 1, nu); v = np.linspace(0, 1, nv); y = low + (top - low) * v
    half = np.interp(v, [0, .58, .8, 1], [.158, .162, .128, .1]); X = u[:, None] * half[None]; Y = np.broadcast_to(y, X.shape)
    o = np.stack([X, Y, np.full(X.shape, cz + sign * 1.0)], -1); d = np.zeros_like(o); d[..., 2] = -sign
    z = 1.0 - cast(torso, o, d); z = gaussian_filter(maximum_filter(z, 5), 2.2, mode='nearest')
    e = np.outer(edge(nu, .45, .14), edge(nv, .45, .1)); return np.stack([X, Y, cz + sign * (z - 0.012 + (lift + 0.012) * e)], -1)
front, back = panel(1, top_f, .034), panel(-1, top_b, .03)
for P in (front, back): put(P, grid_tris(17, 17), 'weste', 'UpperTorso', out=[0, waist + .2, cz])
fz = lambda x, y: front[np.unravel_index(np.argmin((front[..., 0] - x) ** 2 + (front[..., 1] - y) ** 2), front.shape[:2])][2]
bz = lambda x, y: back[np.unravel_index(np.argmin((back[..., 0] - x) ** 2 + (back[..., 1] - y) ** 2), back.shape[:2])][2]
def ring(ya, yb, lift, mat, limb=None, nv=6, nu=28, src=None):
    th = np.linspace(0, 2 * math.pi, nu, endpoint=False); y = np.linspace(ya, yb, nv); Tq, Y = np.meshgrid(th, y, indexing='ij')
    d = np.stack([np.sin(Tq), 0 * Tq, np.cos(Tq)], -1); o = np.stack([0 * Tq, Y, 0 * Tq + cz], -1) + d
    r = 1 - cast(src or torso, o, -d); r = gaussian_filter(maximum_filter(r, (3, 5)), (1.2, 2), mode=('wrap', 'nearest'))
    P = np.stack([0 * Tq, Y, 0 * Tq + cz], -1) + d * (r - .006 + (lift + .006) * edge(nv, .5, .2)[None])[..., None]
    t = np.concatenate([grid_tris(nu, nv), np.array([[a, b, c] for k in range(nv - 1) for a, b, c in (((nu - 1) * nv + k, (nu - 1) * nv + k + 1, k + 1), ((nu - 1) * nv + k, k + 1, k))])])
    w = None
    if limb is None: _, i = cKDTree(jp['p']).query(P.reshape(-1, 3)); w = jw[i]
    put(P, t, mat, limb, w, out=[0, (ya + yb) / 2, cz]); return P
ring(low + .03, low + .175, .02, 'weste', 'UpperTorso')
belt = ring(hip + .075, hip + .125, .018, 'gurt', 'LowerTorso', nv=5)
# Schultergurte
for s in (-1, 1):
    x0 = s * .082; phi = np.linspace(-.42, math.pi + .35, 22); w = np.linspace(-.03, .03, 7); c = np.array([x0, sh_y - .055, cz])
    P = np.zeros((22, 7, 3)); base = np.zeros((22, 7))
    for a, f in enumerate(phi):
        d = np.array([0, math.sin(f), math.cos(f)]); o = np.stack([x0 + w * (1 + 0 * f), np.full(7, c[1]), np.full(7, c[2])], -1) + d; base[a] = 1 - cast(torso, o, np.broadcast_to(-d, (7, 3)).copy()); P[a] = d
    base = gaussian_filter(maximum_filter(base, 3), (1.6, 1), mode='nearest')
    P = P * (base - .004 + .024 * edge(7, .5, .25)[None])[..., None] + c; P[..., 0] += w[None]
    put(P, grid_tris(22, 7), 'gurt', 'UpperTorso', out=c)
I3 = np.eye(3)
def front_box(x, y, size, mat, sink=.35, r=.3, tilt=0):
    n = np.array([(fz(x - .03, y) - fz(x + .03, y)) / .06, 0.06, 1.0]); n /= np.linalg.norm(n); up = np.array([0, 1, 0.]) - n * n[1]; up /= np.linalg.norm(up)
    c = np.array([x, y, fz(x, y)]) + n * size[2] * (.5 - sink); box(c, size, mat, 'UpperTorso', [np.cross(up, n), up, n], r); return c, np.stack([np.cross(up, n), up, n])
for i in (-1, 0, 1):  # Magazintaschen mit Klappen
    front_box(i * .083, low + .085, (.074, .135, .045), 'tasche'); front_box(i * .083, low + .14, (.078, .05, .058), 'klappe', sink=.3)
    front_box(i * .083, low + .118, (.018, .03, .066), 'plastik', sink=.3)
front_box(.055, low + .235, (.1, .085, .034), 'tasche'); front_box(.055, low + .27, (.104, .03, .042), 'klappe')
front_box(-.07, low + .235, (.052, .12, .04), 'plastik'); box([-.07, low + .36, fz(-.07, low + .27) + .012], (.009, .17, .009), 'plastik', 'UpperTorso', n=2)  # Funkgeraet
front_box(0, low + .318, (.085, .05, .012), 'abzeichen', sink=.3, r=.2)
for s in (-1, 1):  # Seitentaschen
    P = belt; k = np.argmin(np.abs(P[:, 2, 0] - s * .3) + np.abs(P[:, 2, 2] - cz)); e = P[k, 3]
    box([e[0] + s * .022, e[1] - .035, e[2] - .01], (.055, .13, .12), 'tasche', 'LowerTorso', [[0, 0, -s], [0, 1, 0], [s, 0, 0]] if False else I3, .35)
    box([e[0] + s * .024, e[1] + .015, e[2] - .01], (.062, .045, .126), 'klappe', 'LowerTorso', I3, .35)
    k = np.argmin(np.abs(P[:, 2, 0] - s * .09) + 5 * (P[:, 2, 2] > cz)); e = P[k, 3]
    box([e[0], e[1] - .02, e[2] - .025], (.095, .1, .06), 'tasche', 'LowerTorso', I3, .35)
# Rucksack
c = np.array([0, low + .2, bz(0, low + .2) - .055]); box(c, (.27, .36, .15), 'rucksack', 'UpperTorso', I3, .55, 4)
box(c + [0, -.06, -.085], (.2, .19, .07), 'tasche', 'UpperTorso', I3, .5); box(c + [0, .13, -.012], (.275, .12, .165), 'klappe', 'UpperTorso', I3, .55, 4)
for s in (-1, 1): box(c + [s * .06, -.01, -.0835], (.022, .3, .085), 'gurt', 'UpperTorso', I3, .3, 3)
# Halstuch: umschliesst den Hals in Falten
th = np.linspace(0, 2 * math.pi, 30, endpoint=False); vv = np.linspace(0, 1, 10); Tq, V = np.meshgrid(th, vv, indexing='ij'); nc = J['neck02____head']
Y = neck_y - .035 + V * .1 + .012 * np.cos(Tq) * -1; r = np.interp(V, [0, .3, .8, 1], [.118, .094, .078, .062]) + .006 * np.sin(Tq * 2 + V * 14) + .005 * np.sin(V * 26 + 2 * np.sin(Tq))
P = np.stack([r * 1.0 * np.sin(Tq), Y, nc[2] - .004 + r * 1.06 * np.cos(Tq)], -1); w = np.zeros((30, 10, len(LIMBS))); w[..., 2] = V * .75; w[..., 1] = 1 - V * .75
t = np.concatenate([grid_tris(30, 10), np.array([x for k in range(9) for x in ((29 * 10 + k, 29 * 10 + k + 1, k + 1), (29 * 10 + k, k + 1, k))])]); put(P, t, 'tuch', w=w.reshape(-1, len(LIMBS)), out=[0, neck_y, nc[2]])
# Helm
hv = raw_m[np.unique(parts[0]['t'])]; hv = hv[hv[:, 1] > J['head____head'][1] + .05]; crown = hv[:, 1].max(); eye_y = parts[4]['p'][:, 1].mean(); lens = parts[4]['p'][:, 2].max()
sc = hv[hv[:, 1] > eye_y + .045]; hc = np.array([0, eye_y + .035, (sc[:, 2].max() + sc[:, 2].min()) / 2]); rx, rz, ry = np.abs(sc[:, 0]).max() + .021, (sc[:, 2].max() - sc[:, 2].min()) / 2 + .02, crown - hc[1] + .023
nu, nv = 28, 9; th = np.linspace(0, 2 * math.pi, nu, endpoint=False)
rimy = np.interp(np.degrees(th), [0, 40, 62, 80, 100, 118, 140, 180, 220, 242, 260, 280, 298, 320, 360], [.005, .0, -.022, -.03, -.03, -.045, -.07, -.075, -.07, -.045, -.03, -.03, -.022, .0, .005])
def dome(grow, close=False):
    P = np.zeros((nu, nv, 3))
    for i, a in enumerate(th):
        ph = np.linspace(.0, 1, nv); ymin = rimy[i] / ry; ph0 = math.acos(max(-.6, ymin)) * ph
        sn = np.sin(np.minimum(ph0, math.pi / 2)) ** .9; P[i] = np.stack([sn * math.sin(a) * (rx + grow), np.cos(ph0) * (ry + grow), sn * math.cos(a) * (rz + grow)], -1)
    return P + hc
wrap = lambda nu, nv: np.concatenate([grid_tris(nu, nv), np.array([x for k in range(nv - 1) for x in (((nu - 1) * nv + k, (nu - 1) * nv + k + 1, k + 1), ((nu - 1) * nv + k, k + 1, k))])])
outer, inner = dome(0), dome(-.011); lip = np.stack([outer[:, -1], outer[:, -1] + (outer[:, -1] - hc) * [.03, 0, .03] - [0, .004, 0], inner[:, -1] - [0, .003, 0], inner[:, -4]], 1)
put(outer, wrap(nu, nv), 'helm', 'Head', out=hc); put(lip, wrap(nu, 4), 'helmrand', 'Head', out=hc - [0, .0, 0])
hsurf = lambda a, h: hc + np.array([math.sin(a) * rx, 0, math.cos(a) * rz]) * math.sqrt(max(0, 1 - (h / ry) ** 2)) + [0, h, 0]
box(hsurf(0, .062) + [0, 0, .002], (.042, .05, .02), 'plastik', 'Head', [[1, 0, 0], [0, .87, -.5], [0, .5, .87]], .25)  # Halterung
for s in (-1, 1):
    a = s * math.pi / 2; e = hsurf(a, .012); box(e - [s * .004, 0, 0], (.012, .02, .1), 'plastik', 'Head', I3, .3)  # Schiene
    ear = np.array([s * (np.abs(hv[(np.abs(hv[:, 1] - eye_y) < .02), 0]).max() - .004), eye_y - .022, J['head____head'][2] * .3 + hc[2] * .7]); box(ear, (.044, .078, .062), 'plastik', 'Head', I3, .7, 4); box(ear + [s * .02, 0, 0], (.012, .05, .038), 'gurt', 'Head', I3, .6, 3)  # Gehoerschutz
    box(hsurf(s * 2.3, .05), (.05, .035, .05), 'klett', 'Head', I3, .5, 3)
# Kinnriemen: Band ueber die Wange
pts = []; chin = raw_m[np.unique(parts[0]['t'])]; chin = chin[(np.abs(chin[:, 0]) < .012) & (chin[:, 1] < eye_y - .07) & (chin[:, 1] > eye_y - .13)]; ctop = chin[np.argmax(chin[:, 2])]
for f in np.linspace(-1, 1, 25):
    s = np.sign(f) or 1; a = abs(f); y = ctop[1] - .022 + (eye_y - .005 - ctop[1] + .022) * a ** 1.5; ang = a * 1.45; o = np.array([math.sin(ang) * s * .3, y, hc[2] - .02 + math.cos(ang) * .3]); d = np.array([-math.sin(ang) * s, 0, -math.cos(ang)])
    dist = float(cast(headm, o[None], d[None])[0]); pts.append(o + d * (dist - .007))
pts = gaussian_filter(np.array(pts), (1.2, 0), mode='nearest'); wd = np.array([-.008, 0, .008]); P = pts[:, None] + np.stack([0 * wd, wd, 0 * wd], -1)[None]; ce = np.array([0, eye_y - .04, hc[2]])
nn = P - [0, 0, hc[2] - .02]; nn[..., 1] = 0; nn /= np.linalg.norm(nn, axis=2, keepdims=True); P = P + nn * np.array([-.003, .002, -.003])[None, :, None]; put(P, grid_tris(25, 3), 'gurt', 'Head', out=ce)
# Knieschoner
for s, n in ((1, 'L'), (-1, 'R')):
    k = J[f'lowerleg01.{n}____head']; u = np.linspace(-1, 1, 13); X, Y = np.meshgrid(u, u, indexing='ij'); ang = X * 1.0; d = np.stack([np.sin(ang), 0 * ang, np.cos(ang)], -1); ax = np.stack([0 * X + k[0], k[1] + .005 + Y * .085 * (1 - .18 * X ** 2), 0 * X + k[2]], -1)
    leg = trimesh.Trimesh(jp['p'], jp['t'][(np.sign(jp['p'][jp['t']][..., 0]) == s).all(1)], process=False); r = .5 - cast(leg, ax + d * .5, -d); r = gaussian_filter(maximum_filter(r, 3), 1.5, mode='nearest')
    P = ax + d * (r - .008 + .026 * np.outer(edge(13, .5, .25), edge(13, .5, .25)))[..., None]; limb = ('Left' if s > 0 else 'Right'); w = np.zeros((169, len(LIMBS))); f = np.clip((Y.ravel() + .6) / 1.2, 0, 1); w[:, LIMBS.index(limb + 'UpperLeg')] = f * .5; w[:, LIMBS.index(limb + 'LowerLeg')] = 1 - f * .5
    put(P, grid_tris(13, 13), 'schoner', w=w, out=k)
# Holster rechts
k = J['upperleg01.R____head']; e = np.array([k[0] - .1, k[1] - .13, k[2] + .01]); box(e, (.045, .17, .085), 'plastik', 'RightUpperLeg', I3, .4); box(e + [-.004, .1, -.012], (.034, .06, .04), 'plastik', 'RightUpperLeg', I3, .4, 3)

# ---- Verdeckte Dreiecke weglassen ----
def drop_hidden():
    global gear  # Rueckseiten von Taschen und Weste sieht niemand
    P = np.concatenate([g[0] for g in gear]); T = np.concatenate([g[1] + o for g, o in zip(gear, np.cumsum([0] + [len(g[0]) for g in gear]))]); o = len(P); PP, TT = [P], [T]
    for x in parts: PP.append(x['p']); TT.append(x['t'] + o); o += len(x['p'])
    m = trimesh.Trimesh(np.concatenate(PP), np.concatenate(TT), process=False); out = []
    for p, t, mat_, w in gear:
        c = p[t].mean(1); n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); seen = np.zeros(len(t), bool)
        for k in range(4):  # Mitte und Ecken pruefen, sonst entstehen Zacken an den Kanten
            q_ = c if k == 3 else c * .12 + p[t[:, k]] * .88
            for d in sphere(90): i = np.nonzero((n @ d > .05) & ~seen)[0]; seen[i] |= ~m.ray.intersects_any(q_[i] + n[i] * .0012, np.broadcast_to(d, (len(i), 3)))
        t = t if mat_ == 'helmrand' else t[seen]
        if len(t): u, inv = np.unique(t, return_inverse=True); out.append((p[u], inv.reshape(-1, 3), mat_, w[u]))
    gear = out
def sphere(n): i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); a = math.pi * (1 + 5 ** .5) * i; return np.stack([np.cos(a) * np.sin(ph), np.cos(ph), np.sin(a) * np.sin(ph)], -1)
drop_hidden()
gp = np.concatenate([g[0] for g in gear]); go = np.cumsum([0] + [len(g[0]) for g in gear]); gt = np.concatenate([g[1] + o for g, o in zip(gear, go)]); gw = np.concatenate([g[3] for g in gear]); gm = np.concatenate([[g[2]] * len(g[1]) for g in gear])
def scene_mesh():
    P, Tt, o = [gp], [gt], len(gp)
    for x in parts: P.append(x['p']); Tt.append(x['t'] + o); o += len(x['p'])
    return trimesh.Trimesh(np.concatenate(P), np.concatenate(Tt), process=False)
def sphere(n): i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); a = math.pi * (1 + 5 ** .5) * i; return np.stack([np.cos(a) * np.sin(ph), np.cos(ph), np.sin(a) * np.sin(ph)], -1)
scn = scene_mesh(); D = sphere(160)
def openness(p, n, eps=.0012, far=None):
    r = np.zeros(len(p)); tot = np.zeros(len(p))
    for d in D:
        c = n @ d; i = np.nonzero(c > .05)[0]
        hit = scn.ray.intersects_any(p[i] + n[i] * eps, np.broadcast_to(d, (len(i), 3))) if far is None else None
        r[i] += (~hit) * c[i]; tot[i] += c[i]
    return r / np.maximum(tot, 1e-9)
def tri_visible(p, t):
    c = p[t].mean(1); n = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); return np.max([openness(c * .15 + p[t[:, k]] * .85, n) for k in range(3)], 0)
for x in parts:
    v = tri_visible(x['p'], x['t']); keep = v > {'kopf': .03, 'hand': .24, 'schuh': .26, 'auge': .001}.get(x['name'], .12)
    if x['name'] == 'kopf': keep |= ((x['p'][x['t']][:, :, 1] > eye_y + .02) & (x['p'][x['t']][:, :, 1] < eye_y + .06) & (x['p'][x['t']][:, :, 2] > hc[2] + .03)).all(1)  # Stirn bis unter den Helm
    if x['name'] == 'jacke': nb = np.zeros(len(x['p']), bool); nb[x['t'][keep]] = 1; keep |= nb[x['t']].any(1)  # ein Ring Reserve fuer Bewegungen
    x['t'], x['tuv'] = x['t'][keep], x['tuv'][keep]; print(x['name'], len(x['t']))
print('ausruestung', len(gt))

# ---- Texturatlas ----
# Bereich je Teil: Ausschnitt der Quell-UV (u0, v0 von oben, u1, v1) -> Pixel (x, y, breite, hoehe)
AREA = {'jacke': ((0, 0, 1, 1), (0, 0, 1280, 1280)), 'kopf': ((.63, .165, 1, .865), (1288, 0, 760, 1280)), 'hand': ((.36, .795, .775, .965), (0, 1288, 700, 287)),
        'schuh': ((0, 0, 1, 1), (0, 1582, 466, 466)), 'auge': ((0, 0, 1, 1), (470, 1582, 230, 230)), 'gear': ((0, 0, 1, 1), (708, 1288, 1340, 760))}
def place(name, uv):
    (u0, v0, u1, v1), (x, y, w, h) = AREA[name]; U = (uv[:, 0] - u0) / (u1 - u0); V = (1 - uv[:, 1] - v0) / (v1 - v0); return np.stack([x + U * w, y + V * h], 1)
atlas = xatlas.Atlas(); 
for k in range(len(gear)): atlas.add_mesh(gear[k][0].astype('f4'), gear[k][1].astype('u4'))
po = xatlas.PackOptions(); po.padding = 3; po.resolution = 0; po.bilinear = True; best = None
for den in np.geomspace(1400, 500, 24):  # Pixel je Meter, bis alles in den Bereich passt
    po.texels_per_unit = float(den); atlas.generate(pack_options=po); W_, H_ = atlas.width, atlas.height
    if W_ * H_ <= 1340 * 760 * .97: break
gx, gy, gw_, gh_ = AREA['gear'][1]; GP, GT, GU, GW, GM = [], [], [], [], []; o = 0
maps = [atlas[k] for k in range(len(gear))]
uvall = np.concatenate([m[2] for m in maps]) * [W_, H_]; fit = min(gw_ / W_, gh_ / H_); fitx, fity = gw_ / W_, gh_ / H_
print('Ausruestung-Atlas', W_, H_, 'Pixel/m', round(den))
for k, (vm, ix, uv) in enumerate(maps): GP.append(gear[k][0][vm]); GT.append(ix.astype(int) + o); GU.append(uv * [W_, H_] * [fitx, fity] + [gx, gy]); GW.append(gear[k][3][vm]); GM += [gear[k][2]] * len(ix); o += len(vm)
P, N, U, F, W, TAG = [], [], [], [], [], []; o = 0
for x in parts:
    nrm = normals(x['p'], x['t']); key = np.stack([x['t'].ravel(), x['tuv'].ravel()], 1); u, inv = np.unique(key, axis=0, return_inverse=True)
    P.append(x['p'][u[:, 0]]); N.append(nrm[u[:, 0]]); U.append(place(x['name'], x['uv'][u[:, 1]])); W.append(x['w'][u[:, 0]]); F.append(inv.reshape(-1, 3) + o); TAG += [x['name']] * len(x['t']); o += len(u)
gn = [normals(g[0], g[1]) for g in gear]
P.append(np.concatenate(GP)); N.append(np.concatenate([gn[k][maps[k][0]] for k in range(len(gear))])); U.append(np.concatenate(GU)); W.append(np.concatenate(GW)); F.append(np.concatenate(GT) + o); TAG += GM
P, N, U, F, W, TAG = np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(F), np.concatenate(W), np.array(TAG)
print('Dreiecke gesamt', len(F), 'Punkte', len(P))
if len(F) >= 20000: sys.exit('Roblox erlaubt hoechstens 20.000 Dreiecke je Mesh')
AO = openness(P, N); AO = np.clip(AO, 0, 1)
MATS = sorted(set(TAG)); mid = np.array([MATS.index(t) for t in TAG])
pos = np.zeros((SIZE, SIZE, 3), 'f4'); nor = np.zeros((SIZE, SIZE, 3), 'f4'); ao = np.ones((SIZE, SIZE), 'f4'); mat = np.full((SIZE, SIZE), -1)
for f, m in zip(F, mid):
    a, b, c = U[f]; x0, y0_ = np.floor(np.minimum(np.minimum(a, b), c) - 1).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c) + 1).astype(int); x0, y0_ = max(x0, 0), max(y0_, 0); x1, y1 = min(x1, SIZE - 1), min(y1, SIZE - 1)
    det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
    if abs(det) < 1e-9 or x1 < x0 or y1 < y0_: continue
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0_, y1 + 1) + .5); w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det; w0 = 1 - w1 - w2
    ins = (w0 > -.02) & (w1 > -.02) & (w2 > -.02); yy, xx = (Y[ins] - .5).astype(int), (X[ins] - .5).astype(int); ww = np.stack([w0[ins], w1[ins], w2[ins]], 1)
    pos[yy, xx] = ww @ P[f]; nor[yy, xx] = ww @ N[f]; ao[yy, xx] = ww @ AO[f]; mat[yy, xx] = m
ao = np.clip(ao, 0, 1); hole = mat < 0; idx = distance_transform_edt(hole, return_distances=False, return_indices=True); idx = tuple(idx); mat, pos, nor, ao = mat[idx], pos[idx], nor[idx], ao[idx]
M = lambda *n: np.isin(mat, [MATS.index(x) for x in n if x in MATS])
def noise(scale, seed, octaves=1, warp=None):
    r = np.random.default_rng(seed); q = pos if warp is None else pos + warp; out = 0; amp = 1; tot = 0
    for k in range(octaves):
        vol = r.random((48, 48, 48)); c = (q * scale * 2 ** k + 100) % 48; out = out + amp * map_coordinates(vol, np.moveaxis(c, -1, 0).astype('f4'), order=1, mode='grid-wrap'); tot += amp; amp *= .55
    return out / tot
def lum(name, area, size=None):
    im = Image.open(DATA + 'textures/' + name).convert('RGB'); (u0, v0, u1, v1), (x, y, w, h) = AREA[area]; s = im.size
    im = im.crop((int(u0 * s[0]), int(v0 * s[1]), int(u1 * s[0]), int(v1 * s[1]))).resize((w, h), Image.LANCZOS); full_ = np.zeros((SIZE, SIZE, 3), 'f4'); full_[y:y + h, x:x + w] = np.asarray(im) / 255; return full_
src = {'jacke': lum('outfit_male_casualsuit05.jpg', 'jacke'), 'n': lum('outfit_male_casualsuit05_normal.jpg', 'jacke'), 'kopf': lum('skin_middleage_caucasian_male.jpg', 'kopf'), 'schuh': lum('outfit_shoes02.jpg', 'schuh'), 'auge': lum('eyes_brown.png', 'auge')}
if Image.open(DATA + 'textures/eyes_brown.png').mode == 'P': pass
G = src['jacke'].mean(2); striped = src['jacke'][..., 0] > src['jacke'][..., 1] * 1.25
det = np.clip(G / np.maximum(gaussian_filter(G, 14), .02), .55, 1.35); det[gaussian_filter(striped.astype(float), 9) > .12] = 1
nx, ny = src['n'][..., 0] * 2 - 1, src['n'][..., 1] * 2 - 1; flat = src['n'].sum(2) < .5; nx[flat] = 0; ny[flat] = 0; crease = np.clip(1 + .55 * (ny * .8 - nx * .5), .6, 1.4)
warp = np.stack([noise(9, 91), noise(9, 92), noise(9, 93)], -1) * .05
SQ = np.array([1, 1.7, 1])  # Tarnflecken sind breiter als hoch
def blobs(scale, seed, art='flecken'):
    at, sq_ = uniformen.raster(pos, warp, art); sq = SQ if sq_ is None else sq_
    r = np.random.default_rng(seed); vol = r.random((48, 48, 48)); c = (at * sq * scale + 60) % 48; a = map_coordinates(vol, np.moveaxis(c, -1, 0).astype('f4'), order=3, mode='grid-wrap')
    vol2 = r.random((48, 48, 48)); c = (at * sq * scale * 2.3 + 60) % 48; return a * .72 + .28 * map_coordinates(vol2, np.moveaxis(c, -1, 0).astype('f4'), order=1, mode='grid-wrap')
rgb = lambda *c: np.array(c) / 255
def camo(pal, art='flecken'):
    c = np.ones(pos.shape) * pal[0]
    for col, scale, seed, cut in ((pal[1], 7, 11, .56), (pal[2], 9, 12, .61), (pal[3], 12, 13, .655), (pal[4], 17, 14, .7)): k = np.clip((blobs(scale, seed, art) - cut) * 45, 0, 1)[..., None]; c = c * (1 - k) + col * k
    return c
TEAMS = {'Rot': dict(dark=.86, camo=[rgb(178, 157, 124), rgb(148, 122, 90), rgb(120, 112, 80), rgb(201, 184, 152), rgb(92, 70, 50)], gear=rgb(140, 119, 88), scarf=rgb(150, 62, 48), badge=rgb(146, 34, 28)),
         'Blau': dict(dark=.78, camo=[rgb(134, 142, 140), rgb(104, 114, 112), rgb(84, 92, 84), rgb(166, 172, 168), rgb(58, 64, 66)], gear=rgb(92, 98, 92), scarf=rgb(52, 84, 122), badge=rgb(34, 78, 142))}
# Augenbrauen auf die Haut uebertragen
bp = S(brows.fit(raw)); im = Image.open(DATA + 'textures/eyebrows_eyebrow006.png').convert('RGBA'); bim = np.asarray(im) / 255.
s_ = rng.random((60000, 2)); s_[s_.sum(1) > 1] = 1 - s_[s_.sum(1) > 1]; ti = rng.integers(0, len(brows.tris), 60000); bw = np.stack([1 - s_.sum(1), s_[:, 0], s_[:, 1]], 1)
bpt = (bp[brows.tris[ti]] * bw[..., None]).sum(1); buv = (brows.uv[brows.tuv[ti]] * bw[..., None]).sum(1); ba = bim[np.clip(((1 - buv[:, 1]) * bim.shape[0]).astype(int), 0, bim.shape[0] - 1), np.clip((buv[:, 0] * bim.shape[1]).astype(int), 0, bim.shape[1] - 1), 3]
hm = M('kopf'); dd, ii = cKDTree(bpt).query(pos[hm]); brow = np.zeros((SIZE, SIZE)); brow[hm] = np.where(dd < .006, ba[ii], 0); brow = gaussian_filter(brow, .7)
def save(a, q=93): b = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255).astype('u1')).save(b, 'JPEG', quality=q, subsampling=0); return b.getvalue()
fine = rng.random((SIZE, SIZE)); weave = 1 + .07 * (fine - .5) + .035 * np.sin(np.arange(SIZE) * 2.1)[None] * np.sin(np.arange(SIZE) * 2.1)[:, None]
dirt = np.clip((noise(6, 31, 4) - .47) * 3.2, 0, 1); low_dirt = np.clip((.55 - pos[..., 1]) / .55, 0, 1); shade = np.clip(.34 + .8 * ao ** .75, 0, 1.06)
edgew = np.clip((noise(38, 41, 2) - .5) * 1.6, 0, 1)
def texture(team):
    c = np.ones(pos.shape) * team['gear']; cm = camo(team['camo'], team.get('art', 'flecken'))
    cl = M('jacke'); c[cl] = (cm * team['dark'] * (det * crease)[..., None])[cl]
    bands = .5 + .5 * np.cos(pos[..., 1] * 2 * math.pi / .038); molle = np.where(bands > .35, 1.0, .74); ticks = np.where((np.abs(np.sin(pos[..., 0] * math.pi / .038)) < .1) & (bands > .35), .8, 1)
    c[M('weste')] = (np.ones(pos.shape) * team['gear'] * (molle * ticks)[..., None])[M('weste')]
    c[M('tasche', 'rucksack')] *= .97; c[M('klappe')] *= 1.08; c[M('gurt')] *= .72
    c[M('plastik')] = rgb(58, 58, 55); c[M('klett')] = rgb(76, 72, 60); c[M('helmrand')] = team['gear'] * .55; c[M('schoner')] = team['gear'] * .7
    h = M('helm'); c[h] = cm[h] * team['dark']; c[M('tuch')] = (np.ones(pos.shape) * team['scarf'] * (.8 + .4 * (np.sin(pos[..., 1] * 900) * np.sin(np.arctan2(pos[..., 0], pos[..., 2]) * 90) > 0))[..., None])[M('tuch')]
    b = M('abzeichen'); c[b] = team['badge']; g = M('hand'); c[g] = (np.ones(pos.shape) * rgb(104, 92, 72))[g]
    kn = M('hand') & (noise(60, 61) > .62); c[kn] *= .82
    soft = M('jacke', 'weste', 'tasche', 'klappe', 'rucksack', 'gurt', 'tuch', 'helm', 'hand', 'abzeichen', 'schoner', 'klett')
    c[soft] = (c * weave[..., None])[soft]
    k = (np.clip(dirt * .38 + dirt * low_dirt * .5 + low_dirt * .16, 0, .7) * soft)[..., None]; c = c * (1 - k) + rgb(112, 92, 66) * k
    f = (edgew * .22 * M('weste', 'tasche', 'klappe', 'gurt', 'helm', 'rucksack', 'helmrand', 'plastik', 'schoner'))[..., None]; c = c * (1 - f) + (c * 1.35 + .05) * f
    s = M('schuh'); c[s] = np.clip(src['schuh'][s] * 1.35 + .03, 0, 1) * rgb(255, 236, 206); e = M('auge'); c[e] = src['auge'][e]
    sk = src['kopf'] ** .95 * rgb(255, 246, 238); sm = np.clip((noise(14, 71, 3) - .56) * 4, 0, 1)[..., None] * .22; sk = sk * (1 - sm) + rgb(110, 84, 62) * sm; sk = sk * (1 - .85 * brow[..., None]) + rgb(60, 42, 30) * .85 * brow[..., None]; c[hm] = sk[hm]
    sh = np.where(hm, np.clip(.5 + .62 * ao ** .7, 0, 1.04), shade); sh = np.where(M('auge'), np.clip(.45 + .6 * ao, 0, 1), sh); return np.clip(c * sh[..., None], 0, 1)
nrm = np.zeros((SIZE, SIZE, 3)); nrm[..., 2] = 1; cl = M('jacke'); nrm[..., 0][cl] = nx[cl]; nrm[..., 1][cl] = ny[cl]
hgt = gaussian_filter(fine, .9) * 1.6; gyf, gxf = np.gradient(hgt); sf = ~M('kopf', 'auge', 'plastik'); nrm[..., 0] += -gxf * .5 * sf; nrm[..., 1] += gyf * .5 * sf
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True); nimg = save(nrm * .5 + .5, 90)

# ---- Skelett und Dateien ----
g = lambda n: J[n + '____head']; jl = {'LowerTorso': (g('upperleg01.L') + g('upperleg01.R')) / 2, 'UpperTorso': g('spine04'), 'Head': g('neck02')}
for n, s in (('Left', 'L'), ('Right', 'R')):
    jl.update({n + 'UpperArm': g('upperarm01.' + s), n + 'LowerArm': g('lowerarm01.' + s), n + 'Hand': g('wrist.' + s), n + 'UpperLeg': g('upperleg01.' + s), n + 'LowerLeg': g('lowerleg01.' + s), n + 'Foot': g('foot.' + s)})
bones = [('Soldat_' + n, PARENT[i], jl[n]) for i, n in enumerate(LIMBS)]
top4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, top4, 1); w4[w4 < .02] = 0; w4 /= w4.sum(1, keepdims=True); top4[w4 == 0] = 0
grip = {}
for n, s in (('Left', 'L'), ('Right', 'R')):
    wr, i, p5 = g('wrist.' + s), g('finger2-1.' + s), g('finger5-1.' + s); fwd = (i + g('finger4-1.' + s)) / 2 - wr; fwd /= np.linalg.norm(fwd); across = i - p5; across -= fwd * across.dot(fwd); across /= np.linalg.norm(across)
    pal = np.cross(fwd, across); th_ = g('finger1-3.' + s) - wr; pal *= np.sign(pal.dot(S(B.joints(posed)[f'finger3-2.{s}____tail']) - wr)); grip[n] = dict(fwd=fwd, across=across, palm=pal, center=wr + fwd * np.linalg.norm(i - wr) * .92 + pal * .035)
if '--uniformen' in sys.argv:  # nur die Shop-Muster, die Modelle bleiben wie sie sind
    uniformen.TMP.mkdir(exist_ok=True); (uniformen.TMP / 'Soldat_normal.jpg').write_bytes(nimg)
    for look, d in uniformen.LOOKS.items():
        for team, base in TEAMS.items(): (uniformen.TMP / f'Soldat_{look}_{team}.jpg').write_bytes(save(texture({**base, **d}), 88))
    sys.exit()
for team, d in TEAMS.items():
    img = save(texture(d)); Image.open(io.BytesIO(img)).save(f'{OUT}/Soldat{team}.jpg', quality=90) if '--bild' in sys.argv else None
    for name, tri in (('Soldat', F),):
        used, inv = np.unique(tri, return_inverse=True)
        glb(f'{OUT}/{name}{team}.glb', [dict(name=name + team, p=P[used], n=N[used], uv=U[used] / SIZE, t=inv.reshape(-1, 3), img=img, nimg=nimg, rough=.88, joints=top4[used], weights=w4[used])], bones); print(name + team, len(tri), 'Dreiecke', os.path.getsize(f'{OUT}/{name}{team}.glb') // 1024, 'KB')
vec = lambda v: 'v(%.4f, %.4f, %.4f)' % (-v[0], v[1], -v[2])
with open(ROOT + '/src/shared/SoldierRest.luau', 'w') as f:
    f.write('-- Ruhelage des Soldatenmodells in Metern, vorne ist -Z, rechts ist +X, Boden bei 0. Erzeugt von tools/build_soldat.py.\nlocal v = Vector3.new\nreturn {\n\tHeight = %.4f,\n\tJoints = {\n' % P[:, 1].max())
    for n in LIMBS: f.write('\t\t%s = %s,\n' % (n, vec(jl[n])))
    f.write('\t},\n\tHands = {\n')
    for n in grip: f.write('\t\t%s = { Forward = %s, Palm = %s, Grip = %s },\n' % (n, *(vec(grip[n][k]) for k in ('fwd', 'palm', 'center'))))
    f.write('\t},\n}\n')
