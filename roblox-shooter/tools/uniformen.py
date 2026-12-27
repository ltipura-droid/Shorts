"""Farben und Muster der Shop-Uniformen und die Datei modelle/Uniformen.glb.
Ablauf: build_soldat.py --uniformen, build_waffen.py --uniformen (beide schreiben Bilder nach $UNIFORM_TMP), dann diese Datei starten."""
import os, pathlib, sys
import numpy as np
ROOT = pathlib.Path(__file__).resolve().parent.parent
TMP = pathlib.Path(os.environ.get('UNIFORM_TMP', '/tmp/uniformen'))
rgb = lambda *c: np.array(c) / 255
# Muster: flecken, digital (kleine Quadrate) oder tiger (lange Querstreifen)
LOOKS = {
    'Wald': dict(art='flecken', dark=.86, camo=[rgb(108, 116, 76), rgb(66, 82, 50), rgb(98, 76, 52), rgb(132, 136, 96), rgb(36, 40, 30)]),
    'Schnee': dict(art='flecken', dark=.95, camo=[rgb(226, 230, 232), rgb(190, 198, 204), rgb(206, 212, 214), rgb(150, 160, 168), rgb(98, 106, 112)]),
    'Nacht': dict(art='flecken', dark=1, camo=[rgb(62, 66, 74), rgb(44, 48, 58), rgb(84, 88, 94), rgb(54, 60, 72), rgb(26, 28, 32)]),
    'Digital': dict(art='digital', dark=.88, camo=[rgb(146, 150, 128), rgb(104, 112, 92), rgb(172, 172, 154), rgb(124, 122, 100), rgb(56, 62, 52)]),
    'Tiger': dict(art='tiger', dark=.88, camo=[rgb(156, 132, 84), rgb(96, 100, 60), rgb(120, 82, 48), rgb(172, 152, 104), rgb(28, 27, 24)]),
}
def raster(pos, warp, art):
    """Punkte, an denen das Muster abgelesen wird, und die Streckung je Achse."""
    if art == 'digital': return (np.floor(pos / .013) + .5) * .013, np.array([1, 1.5, 1])
    if art == 'tiger': return pos + warp * np.array([.6, 1.1, .6]), np.array([.55, 3.4, .55])
    return pos + warp, None
if __name__ == '__main__':
    sys.path.insert(0, str(ROOT / 'tools'))
    from makehuman import glb
    from trimesh.creation import box
    b = box((.1, .1, .1)); cube = dict(p=np.array(b.vertices), n=np.array(b.vertex_normals), uv=np.zeros((8, 2)), t=np.array(b.faces))
    read = lambda n: (TMP / n).read_bytes(); body, arm, rough = read('Soldat_normal.jpg'), read('Aermel_normal.jpg'), read('Aermel_mr.jpg'); meshes = []
    for i, look in enumerate(LOOKS):
        for j, team in enumerate(('Rot', 'Blau')): meshes.append(dict(cube, name=f'Soldat_{look}_{team}', at=[i * .2, 0, j * .2], img=read(f'Soldat_{look}_{team}.jpg'), nimg=body, rough=.88))
        meshes.append(dict(cube, name=f'Aermel_{look}', at=[i * .2, 0, .4], img=read(f'Aermel_{look}.jpg'), nimg=arm, mr=rough))
    out = ROOT / 'modelle/Uniformen.glb'; glb(str(out), meshes); print(out.name, out.stat().st_size // 1024, 'KB', len(meshes), 'Wuerfel')
