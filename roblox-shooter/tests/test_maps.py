"""Start: python3 tests/test_maps.py"""
import collections, math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "tools"))
import build_maps

IGNORE = {"Floor", "Slab", "Pool", "Rim", "Sidewalk", "Plaza", "Line"}


def box(p):
    w, h, d = p["size"]
    a = math.radians(p["yaw"]); c, s = abs(math.cos(a)), abs(math.sin(a))
    w, d = w * c + d * s, w * s + d * c  # umschliessender Kasten bei schraegen Teilen
    x, y, z = p["pos"]
    return x - w / 2, x + w / 2, y - h / 2, y + h / 2, z - d / 2, z + d / 2


def blocked(solids, x, z, r=1.5):
    return any(a - r < x < b + r and e - r < z < f + r for a, b, _, _, e, f in solids)


for build in build_maps.MAPS:
    m = build()
    solids = [box(p) for p in m.parts if p["name"] not in IGNORE and not p.get("spawn") and not p.get("detail") and not p["name"].endswith("Flag")
              and box(p)[2] < 5 and box(p)[3] > 1]
    flags = {p["name"]: p["pos"] for p in m.parts if p["name"].endswith("Flag")}
    spawns = [p for p in m.parts if p.get("spawn")]
    assert set(flags) == {"RedFlag", "BlueFlag"}
    for t in ("Red", "Blue"):
        assert sum(s["name"].startswith(t) for s in spawns) == 6
    for s in spawns:
        assert not blocked(solids, s["pos"][0], s["pos"][2], 2), (m.name, s["name"], "steckt fest")
        # Start liegt nahe der eigenen Flagge und schaut zur Mitte
        own, other = (flags["RedFlag"], flags["BlueFlag"])[:: 1 if s["name"].startswith("Red") else -1]
        assert math.dist(s["pos"], own) < math.dist(s["pos"], other)
        look_z = -math.cos(math.radians(s["yaw"]))
        assert look_z * s["pos"][2] < 0, "schaut zur Wand"
    # Weg am Boden von Flagge zu Flagge (Raster 2 Studs)
    start, goal = [(round(f[0] / 2), round(f[2] / 2)) for f in (flags["RedFlag"], flags["BlueFlag"])]
    seen, q = {start}, collections.deque([start])
    while q:
        cx, cz = q.popleft()
        for n in ((cx + 1, cz), (cx - 1, cz), (cx, cz + 1), (cx, cz - 1)):
            if n not in seen and abs(n[0]) < 200 and abs(n[1]) < 200 and not blocked(solids, n[0] * 2, n[1] * 2):
                seen.add(n); q.append(n)
    if '--karte' in sys.argv:
        print(m.name)
        for cz in range(-76, 2, 2):
            print(''.join('#' if blocked(solids, cx * 2, cz * 2) else '.' if (cx, cz) in seen else '?' for cx in range(-56, 57)))
    assert goal in seen, (m.name, "kein Weg")
    assert all((round(s["pos"][0] / 2), round(s["pos"][2] / 2)) in seen for s in spawns)
    # Boden lueckenlos: Platten und Becken ergeben genau die Flaeche der Platte darunter
    area = lambda p: p["size"][0] * p["size"][2]
    slab = [p for p in m.parts if p["name"] == "Slab"]
    pools = [p for p in m.parts if p["name"] == "Pool"]
    assert len(slab) == 1 and pools
    assert area(slab[0]) == sum(area(p) for p in m.parts if p["name"] in ("Floor", "Pool"))
    # Rampen enden buendig an einem gleich hohen Teil
    for r in (p for p in m.parts if p["cls"] == "WedgePart"):
        a = math.radians(r["yaw"]); d = r["size"][2] / 2 + 0.5
        tx, tz, top = r["pos"][0] + math.sin(a) * d, r["pos"][2] + math.cos(a) * d, box(r)[3]
        assert any(b[0] < tx < b[1] and b[4] < tz < b[5] and abs(b[3] - top) < 0.1 for b in map(box, m.parts)), (m.name, "Rampe haengt")
    print(m.name, "ok")
