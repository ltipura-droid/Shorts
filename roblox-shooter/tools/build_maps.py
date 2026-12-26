"""Erzeugt die Maps als Rojo-Modelle. Start: python3 tools/build_maps.py

Gebaut wird nur die rote Haelfte (z < 0). Die blaue entsteht durch Drehung um 180 Grad,
damit beide Teams genau gleiche Chancen haben. y ist immer die Unterkante eines Teils.
"""
import json, math, pathlib

RED, BLUE = (0.90, 0.25, 0.25), (0.22, 0.48, 0.95)
OUT = pathlib.Path(__file__).resolve().parent.parent / "maps"


class Map:
    def __init__(self, name):
        self.name, self.parts = name, []

    def add(self, name, x, y, z, w, h, d, color, yaw=0, cls="Part", material="SmoothPlastic", both=True, **extra):
        def put(px, pz, a, col, n, ex):
            self.parts.append(dict(name=n, cls=cls, pos=(px, y + h / 2, pz), size=(w, h, d), yaw=a % 360,
                                   color=col, material=material, **ex))
        put(x, z, yaw, RED if color == "team" else color, name.replace("Team", "Red"), extra)
        if both:
            put(-x, -z, yaw + 180, BLUE if color == "team" else color, name.replace("Team", "Blue"), extra)

    def center(self, *a, **k):
        self.add(*a, both=False, **k)

    def base(self, x, z, spawns):
        self.add("TeamFlag", x, 0, z, 10, 0.4, 10, "team", material="Neon")
        for i, (sx, sz) in enumerate(spawns, 1):
            # yaw 180: Blick Richtung +z, also zur Mitte
            self.add(f"TeamSpawn{i}", sx, 0, sz, 4, 0.2, 4, "team", yaw=180, cls="SpawnLocation", spawn=True)

    def model(self):
        kids = []
        for p in self.parts:
            c, s = round(math.cos(math.radians(p["yaw"])), 6), round(math.sin(math.radians(p["yaw"])), 6)
            props = {"Anchored": True, "Size": list(p["size"]), "Color": list(p["color"]), "Material": p["material"],
                     "TopSurface": "Smooth", "BottomSurface": "Smooth",
                     "CFrame": {"CFrame": {"position": list(p["pos"]), "orientation": [[c, 0, s], [0, 1, 0], [-s, 0, c]]}}}
            if p.get("ghost"):
                props.update(Transparency=1, CanCollide=True, CanQuery=False)
            if p.get("spawn"):
                props.update(Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, Neutral=False, Duration=0,
                             TeamColor={"BrickColor": 21 if p["name"].startswith("Red") else 23})
            kids.append({"name": p["name"], "className": p["cls"], "properties": props})
        return {"className": "Model", "children": kids}

    def border(self, w, d, h, color):
        for x, z, a, b in ((w / 2 + 1, 0, 2, d + 4), (0, -d / 2 - 1, w, 2)):
            self.add("Wall", x, 0, z, a, h, b, color)
            self.add("Barrier", x, h, z, a, 60, b, color, ghost=True)

    def tree(self, x, z):
        self.add("Trunk", x, 0, z, 2, 7, 2, (0.5, 0.33, 0.2), material="Wood")
        self.add("Leaves", x, 7, z, 8, 7, 8, (0.35, 0.75, 0.35), material="Grass")


def arena():
    m = Map("Arena")
    sand, orange, purple, cream = (0.96, 0.85, 0.62), (1, 0.62, 0.25), (0.55, 0.4, 0.85), (0.98, 0.95, 0.88)
    m.center("Floor", 0, -4, 0, 110, 4, 170, sand)
    m.border(110, 170, 16, purple)
    m.base(0, -66, [(-40, -78), (-28, -78), (-16, -78), (16, -78), (28, -78), (40, -78)])
    m.add("BaseWall", 0, 0, -50, 26, 8, 3, "team")
    m.add("BaseWall", -30, 0, -58, 3, 8, 20, "team")
    m.add("BaseWall", 30, 0, -58, 3, 8, 20, "team")
    # Podest in der Mitte mit zwei Rampen
    m.center("Platform", 0, 0, 0, 30, 6, 20, cream)
    m.add("Ramp", 0, 0, -17, 14, 6, 14, orange, cls="WedgePart")
    m.center("Cover", 0, 6, 0, 12, 4, 2, purple)
    for x, z, w, h, d, c in ((-36, -28, 10, 10, 10, orange), (36, -30, 10, 5, 10, orange), (36, -24, 5, 9, 5, purple),
                             (-16, -34, 8, 5, 4, purple), (18, -38, 4, 5, 10, cream), (-46, -8, 8, 7, 14, cream),
                             (34, -8, 14, 5, 3, purple), (-26, -8, 4, 9, 4, purple)):
        m.add("Box", x, 0, z, w, h, d, c)
    return m


def stadt():
    m = Map("Stadt")
    road, walk, line = (0.33, 0.35, 0.4), (0.78, 0.78, 0.8), (1, 0.9, 0.4)
    pal = [(0.98, 0.72, 0.45), (0.55, 0.8, 0.9), (0.95, 0.6, 0.68), (0.72, 0.85, 0.55), (0.98, 0.88, 0.6)]
    m.center("Floor", 0, -4, 0, 220, 4, 340, road, material="Asphalt")
    m.border(220, 340, 24, (0.6, 0.45, 0.4))
    m.base(0, -146, [(-50, -158), (-38, -158), (-26, -158), (26, -158), (38, -158), (50, -158)])
    m.add("BaseWall", 0, 0, -128, 30, 8, 3, "team")
    m.add("BaseWall", -36, 0, -138, 3, 8, 16, "team")
    m.add("BaseWall", 36, 0, -138, 3, 8, 16, "team")
    for i, z in enumerate(range(-110, 0, 20)):
        m.add("Line", 0, 0, z, 1.5, 0.05, 9, line)

    def house(x, z, w, h, d, c):
        m.add("Sidewalk", x, 0, z, w + 10, 0.5, d + 10, walk, material="Concrete")
        m.add("House", x, 0.5, z, w, h, d, c)
        m.add("Roof", x, h + 0.5, z, w + 2, 1, d + 2, (0.45, 0.35, 0.4))
        for fy in range(4, int(h) - 4, 9):
            for fx in range(-int(w / 2) + 6, int(w / 2) - 3, 9):
                m.add("Window", x + fx, fy, z, 4, 5, d + 0.4, (0.75, 0.92, 1), material="Glass")

    house(-70, -100, 44, 30, 34, pal[0])
    house(70, -100, 44, 22, 34, pal[1])
    house(-82, -44, 30, 40, 40, pal[2])
    house(36, -48, 34, 18, 30, pal[3])
    # begehbares Dach mit Rampe: guter Platz fuer Scharfschuetzen
    m.add("Terrace", -34, 0, -48, 28, 12, 28, pal[4])
    m.add("TerraceRail", -34, 12, -35, 28, 3, 1, walk)
    m.add("Ramp", -34, 0, -76, 10, 12, 28, walk, cls="WedgePart", material="Concrete")
    # Platz in der Mitte
    m.center("Plaza", 0, 0, 0, 70, 0.5, 40, walk, material="Concrete")
    m.center("Fountain", 0, 0.5, 0, 16, 3, 16, (0.85, 0.85, 0.9), material="Marble")
    m.center("Water", 0, 3.5, 0, 13, 0.3, 13, (0.35, 0.7, 1), material="Glass")
    m.center("Column", 0, 3.5, 0, 4, 10, 4, (0.85, 0.85, 0.9), material="Marble")
    for x, z, yaw, c in ((10, -112, 90, 0), (-12, -84, 90, 1), (90, -60, 90, 2), (62, -18, 0, 3), (-50, -14, 0, 4), (12, -28, 0, 0)):
        turn = lambda a, b: (a, b) if yaw == 0 else (b, a)
        w, d = turn(12, 6)
        m.add("Car", x, 0.6, z, w, 3, d, pal[c])
        w, d = turn(6, 5.4)
        m.add("CarTop", x, 3.6, z, w, 2.4, d, (0.75, 0.92, 1), material="Glass")
    for x, z in ((-28, -112), (30, -112), (-24, -16), (26, -14), (98, -30), (-100, -12)):
        m.tree(x, z)
    for x, z in ((0, -62), (80, -8), (-80, -8)):
        m.add("Crate", x, 0, z, 7, 5, 7, (0.72, 0.5, 0.3), material="WoodPlanks")
    return m


MAPS = [arena, stadt]
if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for build in MAPS:
        m = build()
        (OUT / f"{m.name}.model.json").write_text(json.dumps(m.model(), indent=1) + "\n")
        print(m.name, len(m.parts), "Teile")
