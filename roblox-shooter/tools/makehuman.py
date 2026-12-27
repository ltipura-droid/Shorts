"""Liest die CC0-Daten von MakeHuman (npm-Paket ara3d-data) und schreibt GLB-Dateien."""
import gzip, json, struct, io, os
import numpy as np
DATA = os.path.join(os.environ.get('MH_DATA', 'ara3d-data/package/assets'), '')  # Ordner aus: npm pack ara3d-data
def pack(name):
    b = gzip.decompress(open(DATA + name, 'rb').read()); n = struct.unpack('<I', b[4:8])[0]
    h = json.loads(b[8:8 + n]); o = 8 + n
    kinds = {'Float32Array': '<f4', 'Uint32Array': '<u4', 'Uint16Array': '<u2', 'Int16Array': '<i2', 'Uint8Array': 'u1'}
    return h['meta'], {a['name']: np.frombuffer(b, kinds[a['type']], a['length'], o + a['offset']) for a in h['arrays']}
class Base:
    def __init__(self):
        self.meta, a = pack('base.pack'); self.a = a
        self.pos = a['positions'].reshape(-1, 3).astype(float); self.faces = a['faceVerts'].reshape(-1, 4); self.fuv = a['faceUVs'].reshape(-1, 4); self.uv = a['uvs'].reshape(-1, 2)
        self.tm, self.t = pack('targets.pack')
    def morph(self, weights):
        p = self.pos.copy()
        for name, w in weights.items():
            s, n, q = self.tm['targets'][name]; i = np.cumsum(self.t['idx'][s:s + n].astype(int))
            for k, ax in enumerate('xyz'):
                d = self.t[ax + 'lo'][s:s + n].astype(np.uint16) | (self.t[ax + 'hi'][s:s + n].astype(np.uint16) << 8)
                np.add.at(p[:, k], i, np.cumsum(d, dtype=np.uint16).astype(np.int16) * q * w)
        return p
    def joints(self, p): return {k: p[v].mean(0) for k, v in self.meta['joints'].items()}
    def weights(self):
        off = self.a['wOff']; W = np.zeros((len(self.pos), len(self.meta['bones'])))
        for v in range(len(self.pos)): s = slice(off[v], off[v + 1]); W[v, self.a['wBone'][s]] += self.a['wVal'][s]
        return W
class Proxy:
    def __init__(self, name):
        self.meta, a = pack('proxies/' + name + '.pack'); self.refs = a['refs'].reshape(-1, 3); self.w = a['weights'].reshape(-1, 3); self.off = a['offsets'].reshape(-1, 3)
        self.uv = a['uvs'].reshape(-1, 2); self.dele = a.get('deleteVerts', np.zeros(0, int)); self.tris = []; self.tuv = []; i = 0
        for n in map(int, a['faceSizes']):
            v, u = a['faceVerts'][i:i + n], a['faceUVs'][i:i + n]; i += n
            for k in range(1, n - 1): self.tris.append([v[0], v[k], v[k + 1]]); self.tuv.append([u[0], u[k], u[k + 1]])
        self.tris, self.tuv = np.array(self.tris), np.array(self.tuv)
    def fit(self, p):
        s = np.array([abs(p[r[0], k] - p[r[1], k]) / r[2] if r else 1 for k, r in enumerate(self.meta['scale'])])
        return (p[self.refs] * self.w[..., None]).sum(1) + self.off * s
    def skin(self, W): return (W[self.refs] * self.w[..., None]).sum(1)
def quads(f): return np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
def normals(p, t):
    n = np.zeros_like(p); c = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    for k in range(3): np.add.at(n, t[:, k], c)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def unweld(p, t, uv, tuv, extra=()):
    """glTF braucht je Ecke genau eine UV: doppelte Punkte an Nahtstellen."""
    nr = normals(p, t); key = np.stack([t.ravel(), tuv.ravel()], 1); u, inv = np.unique(key, axis=0, return_inverse=True)
    return p[u[:, 0]], nr[u[:, 0]], uv[u[:, 1]], inv.reshape(-1, 3), [e[u[:, 0]] for e in extra]
def glb(path, meshes, bones=None):
    """meshes: Liste aus dict(p,n,uv,t,img|color,alpha,rough,joints,weights). bones: Liste (name, elternindex, position)."""
    buf = bytearray(); views = []; acc = []; g = {'asset': {'version': '2.0'}, 'scene': 0, 'nodes': [], 'meshes': [], 'materials': [], 'textures': [], 'images': [], 'samplers': [{}]}
    def view(b, target=None):
        while len(buf) % 4: buf.append(0)
        views.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(b), **({'target': target} if target else {})}); buf.extend(b); return len(views) - 1
    def add(a, ct, ty, target=34962, mm=False):
        d = {'bufferView': view(a.tobytes(), target), 'componentType': ct, 'count': len(a), 'type': ty}
        if mm: d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    seen = {}
    def img(b):
        if id(b) not in seen: seen[id(b)] = img_(b)
        return dict(seen[id(b)])
    def img_(b): g['images'].append({'bufferView': view(b), 'mimeType': 'image/png' if b[:4] == b'\x89PNG' else 'image/jpeg'}); g['textures'].append({'source': len(g['images']) - 1, 'sampler': 0}); return {'index': len(g['textures']) - 1}
    roots = []
    if bones:
        for name, par, pos in bones:
            q = np.array(pos) - (np.array(bones[par][2]) if par >= 0 else 0); g['nodes'].append({'name': name, 'translation': [float(x) for x in q]})
        for i, (_, par, _) in enumerate(bones):
            if par >= 0: g['nodes'][par].setdefault('children', []).append(i)
            else: roots.append(i)
        ib = np.tile(np.eye(4, dtype='<f4'), (len(bones), 1, 1)); ib[:, 3, :3] = -np.array([b[2] for b in bones])
        g['skins'] = [{'joints': list(range(len(bones))), 'inverseBindMatrices': add(ib.reshape(-1, 16), 5126, 'MAT4', None), 'skeleton': roots[0]}]
    for m in meshes:
        at = {'POSITION': add(m['p'].astype('<f4'), 5126, 'VEC3', mm=True), 'NORMAL': add(m['n'].astype('<f4'), 5126, 'VEC3'), 'TEXCOORD_0': add(m['uv'].astype('<f4'), 5126, 'VEC2')}
        if bones: at['JOINTS_0'] = add(m['joints'].astype('u1'), 5121, 'VEC4'); at['WEIGHTS_0'] = add(m['weights'].astype('<f4'), 5126, 'VEC4')
        pbr = {'metallicFactor': m.get('metal', 0), 'roughnessFactor': m.get('rough', 0.85), 'baseColorFactor': m.get('color', [1, 1, 1, 1])}
        if m.get('img'): pbr['baseColorTexture'] = img(m['img'])
        mat = {'name': m['name'], 'pbrMetallicRoughness': pbr, 'doubleSided': m.get('double', False)}
        if m.get('mr'): pbr['metallicRoughnessTexture'] = img(m['mr']); pbr['metallicFactor'] = pbr['roughnessFactor'] = 1
        if m.get('nimg'): mat['normalTexture'] = img(m['nimg'])
        if m.get('alpha'): mat['alphaMode'] = 'MASK'; mat['alphaCutoff'] = 0.4
        key = (id(m.get('img')), id(m.get('nimg')), id(m.get('mr')), str(m.get('color')))
        if key not in seen or not m.get('img'): g['materials'].append(mat); seen[key] = len(g['materials']) - 1
        g['meshes'].append({'name': m['name'], 'primitives': [{'attributes': at, 'indices': add(m['t'].astype('<u4').ravel(), 5125, 'SCALAR', 34963), 'material': seen[key]}]})
        g['nodes'].append({'name': m['name'], 'mesh': len(g['meshes']) - 1, **({'skin': 0} if bones else {}), **({'translation': [float(x) for x in m['at']]} if m.get('at') is not None else {})}); roots.append(len(g['nodes']) - 1)
    g['scenes'] = [{'nodes': roots}]; g['bufferViews'] = views; g['accessors'] = acc
    while len(buf) % 4: buf.append(0)
    g['buffers'] = [{'byteLength': len(buf)}]; g = {k: v for k, v in g.items() if v != []}
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(buf)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(buf), b'BIN\0') + bytes(buf))
