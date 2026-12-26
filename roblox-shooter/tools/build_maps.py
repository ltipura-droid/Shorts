"""Erzeugt die Maps als Rojo-Modelle. Start: python3 tools/build_maps.py

Gebaut wird nur die rote Haelfte (z < 0). Die blaue entsteht durch Drehung um 180 Grad,
damit beide Teams genau gleiche Chancen haben. y ist immer die Unterkante eines Teils.
"""
import json, math, pathlib

RED, BLUE = (0.72, 0.2, 0.17), (0.19, 0.38, 0.65)
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "maps"
# Roblox-Material -> eigene Textur aus texturen/. Aktiv, sobald texturen/ids.json die hochgeladenen IDs enthaelt.
TEXTURES = {"Concrete": "Beton", "CorrodedMetal": "Lackmetall", "Metal": "Metall", "Asphalt": "Asphalt", "Fabric": "Stoff"}
IDS = json.loads((ROOT / "texturen/ids.json").read_text())


def noise(x, z, seed=0):
    """Glattes Zufallsrauschen (Value Noise, 3 Oktaven) zwischen 0 und 1."""
    def corner(i, j):
        n = math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        return n - math.floor(n)
    total, weight = 0, 0
    for octave in range(3):
        f, w = 2 ** octave, 0.5 ** octave
        px, pz = x * f, z * f
        i, j = math.floor(px), math.floor(pz)
        u, v = (t * t * (3 - 2 * t) for t in (px - i, pz - j))
        top = corner(i, j) * (1 - u) + corner(i + 1, j) * u
        low = corner(i, j + 1) * (1 - u) + corner(i + 1, j + 1) * u
        total, weight = total + w * (top * (1 - v) + low * v), weight + w
    return total / weight


class Map:
    def __init__(self, name, muted=0.0):
        self.name, self.parts, self.muted = name, [], muted

    def grade(self, p):
        """Nimmt den alten Maps die Bonbonfarben."""
        if not self.muted or p["material"] == "Neon":
            return p["color"]
        grey = sum(p["color"]) / 3
        keep = self.muted * (0.4 if p.get("team") else 1)
        return tuple((c + (grey * t - c) * keep) * (1 - 0.3 * keep) for c, t in zip(p["color"], (1.03, 1, 0.95)))

    def add(self, name, x, y, z, w, h, d, color, yaw=0, cls="Part", material="SmoothPlastic", both=True, **extra):
        def put(px, pz, a, col, n, ex):
            self.parts.append(dict(name=n, cls=cls, pos=(px, y + h / 2, pz), size=(w, h, d), yaw=a % 360,
                                   color=col, material=material, **ex))
        extra["team"] = color == "team"
        put(x, z, yaw, RED if color == "team" else color, name.replace("Team", "Red"), extra)
        if both:
            put(-x, -z, yaw + 180, BLUE if color == "team" else color, name.replace("Team", "Blue"), extra)

    def detail(self, name, *a, **k):
        """Zierteil: kein Hindernis fuer Spieler oder Kugeln, wird nicht gespiegelt."""
        self.add("Detail" + name, *a, detail=True, **k)

    def group(self, x, z, yaw):
        """Baut in eigenen Koordinaten um (x, z), gedreht um yaw."""
        a = math.radians(yaw)

        def place(name, dx, y, dz, w, h, d, color, turn=0, detail=False, **k):
            f = self.detail if detail else self.add
            f(name, x + dx * math.cos(a) + dz * math.sin(a), y, z - dx * math.sin(a) + dz * math.cos(a),
              w, h, d, color, yaw=yaw + turn, **k)
        return place

    def center(self, *a, **k):
        self.add(*a, both=False, **k)

    def ground(self, w, d, tile, color, material, pools):
        """Unsichtbare feste Platte, darauf duenne Platten mit Rauschen in der Helligkeit.
        pools: Platten der roten Haelfte, die zu spiegelndem Wasser werden."""
        self.center("Slab", 0, -4, 0, w, 4, d, color, slab=True)
        water = {p for x, z in pools for p in ((x, z), (-x, -z))}
        nx, nz = w // tile, d // tile
        for i in range(nx):
            for j in range(nz):
                x, z = (i - (nx - 1) / 2) * tile, (j - (nz - 1) / 2) * tile
                if (x, z) in water:
                    water.remove((x, z))
                    self.center("Pool", x, -0.2, z, tile, 0.2, tile, (0.16, 0.27, 0.36), material="Glass", pool=True)
                else:
                    shade = 0.8 + 0.35 * noise(x / 45, z / 45, seed=len(self.name))
                    self.center("Floor", x, -0.2, z, tile, 0.2, tile, tuple(round(min(1, c * shade), 3) for c in color),
                                material=material, flat=True)
        assert not water, "Wasserbecken passt nicht ins Raster"

    def lamp(self, x, z):
        self.add("LampPost", x, 0, z, 0.6, 11, 0.6, (0.2, 0.2, 0.25), material="Metal")
        self.add("Lamp", x, 11, z, 1.8, 1.2, 1.8, (1, 0.8, 0.45), material="Neon")

    def base(self, x, z, spawns):
        self.add("TeamFlag", x, 0, z, 10, 0.4, 10, "team", material="Neon")
        for i, (sx, sz) in enumerate(spawns, 1):
            # yaw 180: Blick Richtung +z, also zur Mitte
            self.add(f"TeamSpawn{i}", sx, 0, sz, 4, 0.2, 4, "team", yaw=180, cls="SpawnLocation", spawn=True)

    def model(self):
        kids = []
        for p in self.parts:
            c, s = round(math.cos(math.radians(p["yaw"])), 6), round(math.sin(math.radians(p["yaw"])), 6)
            size, m = list(p["size"]), [[c, 0, s], [0, 1, 0], [-s, 0, c]]
            axis = p.get("axis")  # Zylinder: Roblox legt die Achse auf X
            if axis == "y":
                size, m = [size[1], size[0], size[2]], [[0, -c, s], [1, 0, 0], [0, s, c]]
            elif axis == "z":
                size, m = [size[2], size[1], size[0]], [[s, 0, -c], [0, 1, 0], [c, 0, s]]
            props = {"Anchored": True, "Size": size, "Color": [round(v, 3) for v in self.grade(p)], "Material": p["material"],
                     "TopSurface": "Smooth", "BottomSurface": "Smooth",
                     "CFrame": {"CFrame": {"position": list(p["pos"]), "orientation": m}}}
            if axis:
                props["Shape"] = "Cylinder"
            if p.get("detail"):
                props.update(CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False)
            if p.get("alpha"):
                props["Transparency"] = p["alpha"]
            texture = TEXTURES.get(p["material"])
            if texture in IDS:
                props["MaterialVariant"] = texture
            if p.get("ghost"):
                props.update(Transparency=1, CanCollide=True, CanQuery=False)
            if p.get("slab"):
                props.update(Transparency=1, CastShadow=False)
            if p.get("flat") or p.get("pool"):
                props.update(CastShadow=False, CanCollide=False)
            if p.get("pool"):
                props.update(Transparency=0.55, Reflectance=0.15)
            if p["material"] == "Glass" and not p.get("pool"):
                props.update(Reflectance=0.25)
            if p.get("spawn"):
                props.update(Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, Neutral=False, Duration=0,
                             TeamColor={"BrickColor": 21 if p["name"].startswith("Red") else 23})
            kid = {"name": p["name"], "className": p["cls"], "properties": props}
            if p.get("text"):  # aufgemalte Schrift, braucht kein hochgeladenes Bild
                kid["children"] = [{"name": "Paint", "className": "SurfaceGui", "properties": {
                    "Face": "Front", "SizingMode": "PixelsPerStud", "PixelsPerStud": 30, "LightInfluence": 1}, "children": [
                    {"name": "Text", "className": "TextLabel", "properties": {
                        "Size": {"UDim2": [[1, 0], [1, 0]]}, "BackgroundTransparency": 1, "Text": p["text"],
                        "TextScaled": True, "Font": "RobotoCondensed", "TextColor3": [0.86, 0.86, 0.82]}}]}]
            kids.append(kid)
        return {"className": "Model", "children": kids}

    def border(self, w, d, h, color, material):
        for x, z, a, b in ((w / 2 + 1, 0, 2, d + 4), (0, -d / 2 - 1, w, 2)):
            self.add("Wall", x, 0, z, a, h, b, color, material=material)
            self.add("Barrier", x, h, z, a, 60, b, color, ghost=True)

    def tree(self, x, z):
        self.add("Trunk", x, 0, z, 2, 7, 2, (0.5, 0.33, 0.2), material="Wood")
        self.add("Leaves", x, 7, z, 8, 7, 8, (0.35, 0.75, 0.35), material="LeafyGrass")


def arena():
    m = Map("Arena", muted=0.6)
    sand, orange, purple, cream = (0.96, 0.85, 0.62), (0.82, 0.42, 0.2), (0.45, 0.52, 0.6), (0.98, 0.95, 0.88)
    m.ground(110, 170, 10, sand, "Sandstone", [(0, -30), (10, -30), (0, -40), (-40, -40)])
    m.border(110, 170, 16, purple, "Brick")
    m.base(0, -66, [(-40, -78), (-28, -78), (-16, -78), (16, -78), (28, -78), (40, -78)])
    m.add("BaseWall", 0, 0, -50, 26, 8, 3, "team")
    m.add("BaseWall", -30, 0, -58, 3, 8, 20, "team")
    m.add("BaseWall", 30, 0, -58, 3, 8, 20, "team")
    # Podest in der Mitte mit zwei Rampen
    m.center("Platform", 0, 0, 0, 30, 6, 20, cream, material="Limestone")
    m.add("Ramp", 0, 0, -17, 14, 6, 14, orange, cls="WedgePart", material="Limestone")
    m.center("Cover", 0, 6, 0, 12, 4, 2, purple, material="Brick")
    for x, z, w, h, d, c in ((-36, -28, 10, 10, 10, orange), (36, -30, 10, 5, 10, orange), (36, -24, 5, 9, 5, purple),
                             (-16, -34, 8, 5, 4, purple), (18, -38, 4, 5, 10, cream), (-46, -8, 8, 7, 14, cream),
                             (34, -8, 14, 5, 3, purple), (-26, -8, 4, 9, 4, purple)):
        m.add("Box", x, 0, z, w, h, d, c, material={orange: "CorrodedMetal", purple: "Brick", cream: "Concrete"}[c])
        if c == orange:  # Leuchtband
            m.add("Glow", x, h - 1.5, z, w + 0.2, 0.4, d + 0.2, (1, 0.62, 0.25), material="Neon")
    for x, z in ((-50, -40), (50, -52), (50, -14)):
        m.lamp(x, z)
    return m


def stadt():
    m = Map("Stadt", muted=0.55)
    road, walk, line = (0.33, 0.35, 0.4), (0.78, 0.78, 0.8), (1, 0.9, 0.4)
    pal = [(0.98, 0.72, 0.45), (0.55, 0.8, 0.9), (0.95, 0.6, 0.68), (0.72, 0.85, 0.55), (0.98, 0.88, 0.6)]
    m.ground(220, 340, 20, road, "Asphalt", [(0, -100), (0, -40), (100, -80), (-20, -120)])
    m.border(220, 340, 24, (0.6, 0.45, 0.4), "Brick")
    m.base(0, -146, [(-50, -158), (-38, -158), (-26, -158), (26, -158), (38, -158), (50, -158)])
    m.add("BaseWall", 0, 0, -128, 30, 8, 3, "team")
    m.add("BaseWall", -36, 0, -138, 3, 8, 16, "team")
    m.add("BaseWall", 36, 0, -138, 3, 8, 16, "team")
    for i, z in enumerate(range(-110, 0, 20)):
        m.add("Line", 0, 0, z, 1.5, 0.05, 9, line)

    def house(x, z, w, h, d, c):
        m.add("Sidewalk", x, 0, z, w + 10, 0.5, d + 10, walk, material="Pavement")
        m.add("House", x, 0.5, z, w, h, d, c, material="Plaster" if h < 30 else "Brick")
        m.add("Roof", x, h + 0.5, z, w + 2, 1, d + 2, (0.45, 0.35, 0.4), material="RoofShingles")
        for fy in range(4, int(h) - 4, 9):
            for fx in range(-int(w / 2) + 6, int(w / 2) - 3, 9):
                m.add("Window", x + fx, fy, z, 4, 5, d + 0.4, (0.75, 0.92, 1), material="Glass")

    house(-70, -100, 44, 30, 34, pal[0])
    house(70, -100, 44, 22, 34, pal[1])
    house(-82, -44, 30, 40, 40, pal[2])
    house(36, -48, 34, 18, 30, pal[3])
    # begehbares Dach mit Rampe: guter Platz fuer Scharfschuetzen
    m.add("Terrace", -34, 0, -48, 28, 12, 28, pal[4], material="Limestone")
    m.add("TerraceRail", -34, 12, -35, 28, 3, 1, walk, material="Concrete")
    m.add("Ramp", -34, 0, -76, 10, 12, 28, walk, cls="WedgePart", material="Concrete")
    # Platz in der Mitte
    m.center("Plaza", 0, 0, 0, 70, 0.5, 40, walk, material="Cobblestone")
    m.center("Fountain", 0, 0.5, 0, 16, 3, 16, (0.85, 0.85, 0.9), material="Marble")
    m.center("Water", 0, 3.5, 0, 13, 0.3, 13, (0.35, 0.7, 1), material="Glass")
    m.center("Column", 0, 3.5, 0, 4, 10, 4, (0.85, 0.85, 0.9), material="Marble")
    for x, z, yaw, c in ((10, -112, 90, 0), (-12, -84, 90, 1), (90, -60, 90, 2), (62, -18, 0, 3), (-50, -14, 0, 4), (12, -28, 0, 0)):
        turn = lambda a, b: (a, b) if yaw == 0 else (b, a)
        w, d = turn(12, 6)
        m.add("Car", x, 0.6, z, w, 3, d, pal[c], material="CorrodedMetal")
        w, d = turn(6, 5.4)
        m.add("CarTop", x, 3.6, z, w, 2.4, d, (0.75, 0.92, 1), material="Glass")
    for x, z in ((-18, -100), (18, -76), (14, -14), (-44, -122), (94, -122), (-62, -14)):
        m.lamp(x, z)
    for x, z in ((-28, -112), (30, -112), (-24, -16), (26, -14), (98, -30), (-100, -12)):
        m.tree(x, z)
    for x, z in ((0, -62), (80, -8), (-80, -8)):
        m.add("Crate", x, 0, z, 7, 5, 7, (0.72, 0.5, 0.3), material="WoodPlanks")
    return m


# ---- Militaergelaende ----
CONCRETE, STEEL, DARK = (0.62, 0.61, 0.58), (0.45, 0.47, 0.48), (0.17, 0.18, 0.18)
OLIVE, TAN, BAG = (0.36, 0.39, 0.27), (0.62, 0.54, 0.4), (0.62, 0.55, 0.42)
RUST, NAVY, GREY = (0.55, 0.27, 0.17), (0.22, 0.33, 0.42), (0.5, 0.52, 0.5)


def container(m, x, z, yaw, color, number, y=0):
    g = m.group(x, z, yaw)
    g("Container", 0, y + 0.3, 0, 20, 8.2, 7.6, color, material="CorrodedMetal")
    for side in (-1, 1):
        for i in range(10):
            g("Rib", -8.55 + i * 1.9, y + 0.9, side * 3.88, 0.95, 7, 0.24, color, material="CorrodedMetal", detail=True)
        for end in (-1, 1):
            g("Post", end * 9.8, y, side * 3.8, 0.6, 8.7, 0.6, color, material="CorrodedMetal", detail=True)
        for h in (0, 8.3):
            g("Rail", 0, y + h, side * 3.9, 20, 0.45, 0.4, color, material="CorrodedMetal", detail=True)
        g("Bar", 10.1, y + 0.7, side * 0.7, 0.18, 7.4, 0.18, STEEL, material="Metal", detail=True)
        g("Bar", 10.1, y + 0.7, side * 2.4, 0.18, 7.4, 0.18, STEEL, material="Metal", detail=True)
    g("Sign", -10.03, y + 5.2, 0, 5.5, 1.8, 0.06, color, turn=90, material="CorrodedMetal", detail=True, text=number)


def sandbags(m, x, z, length, yaw=0, rows=4):
    g = m.group(x, z, yaw)
    g("Sandbags", 0, 0, 0, length - 0.4, rows * 0.95 - 0.1, 1.3, BAG, material="Fabric")
    for row in range(rows):
        n = int(length / 2.3)
        for i in range(n - row % 2):
            shade = 0.88 + 0.24 * noise(i * 0.9 + x, row * 0.9 + z)
            g("Bag", (i - (n - 1) / 2 + (row % 2) / 2) * 2.3, row * 0.95 - 0.05, 0, 2.35, 1.15, 1.9,
              tuple(c * shade for c in BAG), material="Fabric", detail=True)


def barrier(m, x, z, yaw=0):
    g = m.group(x, z, yaw)
    g("Jersey", 0, 0, 0, 8, 1.2, 2.4, CONCRETE, material="Concrete")
    g("Jersey", 0, 1.2, 0, 8, 3, 1.2, CONCRETE, material="Concrete")
    g("Stripe", 0, 3.3, 0, 8.04, 0.5, 1.26, (0.75, 0.6, 0.15), detail=True)


def barrels(m, x, z):
    for dx, dz, c in ((0, 0, RUST), (2.7, 0.4, NAVY), (1.2, 2.5, OLIVE)):
        m.add("Barrel", x + dx, 0, z + dz, 2.4, 3.6, 2.4, c, material="CorrodedMetal", axis="y")
        for y in (1.1, 2.4):
            m.detail("Hoop", x + dx, y, z + dz, 2.52, 0.14, 2.52, c, material="CorrodedMetal", axis="y")


def crates(m, x, z, yaw=0):
    g = m.group(x, z, yaw)
    for dx, y, dz, s in ((0, 0, 0, 4.4), (4.8, 0, 0.6, 3.6), (0.5, 4.4, 0, 3.2)):
        g("Crate", dx, y, dz, s, s, s, (0.42, 0.4, 0.28), material="WoodPlanks")
        for k in (0.05, s - 0.45):
            g("Batten", dx, y + k, dz, s + 0.2, 0.4, s + 0.2, (0.3, 0.27, 0.18), material="Wood", detail=True)


def floodlight(m, x, z, yaw):
    g = m.group(x, z, yaw)
    g("LampPost", 0, 0, 0, 0.7, 16, 0.7, DARK, material="Metal")
    g("Foot", 0, 0, 0, 2.2, 0.8, 2.2, CONCRETE, material="Concrete", detail=True)
    g("Arm", 0, 15.6, 0, 5, 0.4, 0.4, DARK, material="Metal", detail=True)
    for dx in (-1.5, 1.5):
        g("Housing", dx, 14.6, 0.2, 2.2, 1.5, 0.9, DARK, material="Metal", detail=True)
        g("Face", dx, 14.75, 0.7, 1.9, 1.2, 0.12, (1, 0.93, 0.78), material="Neon", detail=True)
    g("Lamp", 0, 14.9, 0.8, 0.4, 0.4, 0.2, (1, 0.93, 0.78), material="Neon")


def truck(m, x, z, yaw):
    g = m.group(x, z, yaw)
    g("Truck", 0, 1.6, 0, 7, 1, 21, DARK, material="Metal")
    g("Truck", 0, 2.6, -7.5, 7, 3, 5.6, OLIVE, material="Metal")
    g("Truck", 0, 5.6, -6.6, 6.6, 2.8, 3.8, OLIVE, material="Metal")
    g("Glass", 0, 6, -8.52, 5.8, 1.8, 0.1, (0.12, 0.16, 0.18), material="Glass", detail=True)
    for s in (-1, 1):
        g("Glass", s * 3.32, 6, -6.6, 0.1, 1.7, 2.6, (0.12, 0.16, 0.18), material="Glass", detail=True)
        g("Beam", s * 2.5, 3.4, -10.34, 1, 1, 0.12, (1, 0.93, 0.78), material="Neon", detail=True)
        g("Mirror", s * 3.9, 6, -8.2, 0.7, 1.2, 0.2, DARK, material="Metal", detail=True)
        for dz in (-7, 3, 8):
            g("Wheel", s * 3.1, 0, dz, 1.5, 3.8, 3.8, (0.09, 0.09, 0.09), material="Rubber", detail=True, axis="x")
            g("Hub", s * 3.72, 1.1, dz, 0.4, 1.6, 1.6, OLIVE, material="Metal", detail=True, axis="x")
    g("Truck", 0, 2.6, 3, 7.4, 6.8, 14.4, (0.4, 0.42, 0.3), material="Fabric")
    for dz in range(-4, 11, 2):
        g("Bow", 0, 2.6, dz, 7.6, 6.95, 0.25, (0.32, 0.34, 0.24), material="Fabric", detail=True)
    g("Bumper", 0, 1.8, -10.6, 7.4, 1, 0.6, DARK, material="Metal", detail=True)


def tower(m, x, z):
    g = m.group(x, z, 0)
    for a in (-1, 1):
        for b in (-1, 1):
            g("Leg", a * 4, 0, b * 4, 0.9, 22, 0.9, STEEL, material="Metal")
        for y in (4, 9):
            g("Brace", 0, y, a * 4, 8, 0.4, 0.4, STEEL, material="Metal", detail=True)
            g("Brace", a * 4, y, 0, 0.4, 0.4, 8, STEEL, material="Metal", detail=True)
        g("Rail", a * 5.2, 14, 0, 0.5, 3, 11, OLIVE, material="CorrodedMetal")
    g("Deck", 0, 13, 0, 11, 1, 11, STEEL, material="DiamondPlate")
    g("Rail", 0, 14, 5.2, 11, 3, 0.5, OLIVE, material="CorrodedMetal")
    g("Rail", -3.6, 14, -5.2, 3.8, 3, 0.5, OLIVE, material="CorrodedMetal")
    g("Rail", 3.6, 14, -5.2, 3.8, 3, 0.5, OLIVE, material="CorrodedMetal")
    g("Roof", 0, 22, 0, 12.5, 0.6, 12.5, OLIVE, material="CorrodedMetal")
    g("Ladder", 0, 0, -6.5, 2, 14, 2, STEEL, material="Metal", cls="TrussPart")


def hangar(m, x, z):
    g = m.group(x, z, 0)
    w, h, d = 44, 17, 38
    kw = dict(material="CorrodedMetal")
    g("Wall", 0, 0, -d / 2, w, h, 1, GREY, **kw)
    g("Wall", -w / 2, 0, 0, 1, h, d, GREY, **kw)
    g("Wall", w / 2, 0, -9, 1, h, 20, GREY, **kw)
    g("Wall", w / 2, 0, 14.5, 1, h, 9, GREY, **kw)
    g("Wall", w / 2, 9, 5.5, 1, h - 9, 9, GREY, **kw)
    for s in (-1, 1):
        g("Wall", s * 17.5, 0, d / 2, 10, h, 1, GREY, **kw)
        g("Door", s * 16.5, 0.3, d / 2 + 0.9, 11, 13, 0.5, NAVY, **kw)
        for i in range(5):
            g("Rib", s * 16.5 - 4.4 + i * 2.2, 0.4, d / 2 + 1.2, 0.4, 12.8, 0.2, NAVY, detail=True, **kw)
    g("Wall", 0, 13.5, d / 2, w, h - 13.5, 1, GREY, **kw)
    g("Roof", 0, h, 0, w + 2, 1, d + 3, (0.4, 0.42, 0.42), **kw)
    for i in range(16):
        g("Rib", -w / 2 + 1.5 + i * 2.73, h + 1, 0, 0.5, 0.3, d + 3, (0.4, 0.42, 0.42), detail=True, **kw)
        g("Rib", -w / 2 + 1.5 + i * 2.73, 0, -d / 2 - 0.6, 0.6, h, 0.25, GREY, detail=True, **kw)
    for dz in (-12, 0, 12):
        g("Girder", 0, h - 1.4, dz, w - 1, 1.2, 0.6, RUST, detail=True, material="Metal")
        g("Tube", 0, h - 2, dz, 9, 0.35, 0.5, (1, 0.93, 0.78), detail=True, material="Neon")
    g("Lamp", 0, h - 2.2, 0, 0.5, 0.3, 0.5, (1, 0.93, 0.78), material="Neon")
    g("Sign", 0, 14, d / 2 + 0.56, 12, 2.6, 0.06, GREY, turn=180, detail=True, text="HANGAR 04", **kw)


def bunker(m):
    """Mitte: Betonbunker zum Durchlaufen, Dach ueber zwei Rampen erreichbar."""
    c = dict(material="Concrete")
    for s in (-1, 1):
        m.add("Bunker", s * 12.5, 0, -12.5, 15, 10, 1.5, CONCRETE, **c)
    m.add("Bunker", 0, 8, -12.5, 10, 2, 1.5, CONCRETE, **c)
    m.add("Bunker", -19.25, 0, 0, 1.5, 10, 23.5, CONCRETE, **c)
    m.center("BunkerRoof", 0, 10, 0, 42, 1, 27.5, CONCRETE, **c)
    m.add("Landing", 26, 0, 0, 10, 11, 27.5, CONCRETE, **c)
    m.add("Ramp", 26, 0, -28.75, 10, 11, 30, CONCRETE, cls="WedgePart", **c)
    m.center("Pillar", 0, 0, 0, 3, 10, 3, CONCRETE, **c)
    m.add("Parapet", -8, 11, -13.2, 24, 3, 1, CONCRETE, **c)
    m.add("Parapet", 30.5, 11, 0, 1, 3, 27.5, CONCRETE, **c)
    m.detail("Slit", -12.5, 5.2, -13.28, 7, 1.1, 0.1, (0.05, 0.05, 0.05))
    m.detail("Tube", -9, 9.6, 0, 6, 0.3, 0.5, (1, 0.86, 0.62), material="Neon")
    m.add("Lamp", -9, 9.4, 0, 0.5, 0.2, 0.5, (1, 0.86, 0.62), material="Neon")
    m.detail("Sign", 12.5, 6.6, -13.29, 8, 2, 0.06, CONCRETE, text="SEKTOR B", **c)
    m.detail("Mast", -14, 11, 4, 0.4, 14, 0.4, DARK, material="Metal")
    m.detail("Vent", 8, 11, 5, 4, 2.4, 4, STEEL, material="DiamondPlate")


def depot():
    m = Map("Depot")
    m.ground(200, 300, 20, (0.47, 0.46, 0.43), "Asphalt", [(10, -100), (-30, -60), (50, -40)])
    # Unregelmaessige Raender, damit die Pfuetzen nicht quadratisch wirken
    for px, pz in ((10, -100), (-30, -60), (50, -40)):
        for i in range(12):
            a = i * math.pi / 6
            r = 10.2 + 2.4 * noise(i * 1.7 + px, pz)
            m.add("Rim", px + r * math.cos(a), -0.15 + i * 0.002, pz + r * math.sin(a), 8.5, 0.17, 5, (0.44, 0.43, 0.4),
                  yaw=90 - math.degrees(a) + 30 * (noise(i, px) - 0.5), material="Asphalt", flat=True)
    m.border(200, 300, 13, CONCRETE, "Concrete")
    for i in range(15):
        z = -140 + i * 20
        m.detail("Pilaster", 99.8, 0, z, 1, 13.4, 1.6, CONCRETE, material="Concrete")
    for i in range(10):
        m.detail("Pilaster", -90 + i * 20, 0, -149.8, 1.6, 13.4, 1, CONCRETE, material="Concrete")
    for h in (13.7, 14.5, 15.3):  # Stacheldraht
        m.detail("Wire", 101, h, 0, 0.12, 0.12, 300, DARK, material="Metal")
        m.detail("Wire", 0, h, -151, 200, 0.12, 0.12, DARK, material="Metal")

    m.base(0, -130, [(-44, -143), (-32, -143), (-20, -143), (20, -143), (32, -143), (44, -143)])
    sandbags(m, 0, -115, 23)
    sandbags(m, -17, -124, 13.8, 90)
    sandbags(m, 17, -124, 13.8, 90)
    m.detail("Banner", 0, 5, -149.2, 26, 5, 0.1, "team", material="Fabric")

    hangar(m, -68, -96)
    crates(m, -80, -106, 10)
    crates(m, -56, -100, 80)
    tower(m, 82, -122)
    container(m, 48, -92, 0, RUST, "MXU 4471")
    container(m, 48, -92, 0, NAVY, "TRL 0932", y=8.7)
    container(m, 76, -84, 90, OLIVE, "DPT 2208")
    container(m, 44, -66, 90, GREY, "MXU 1187")
    container(m, 80, -52, 0, RUST, "HLG 7740")
    container(m, 80, -52, 0, TAN, "HLG 3315", y=8.7)
    container(m, -84, -22, 90, NAVY, "TRL 5526")
    truck(m, 14, -74, 20)
    truck(m, -64, -60, 95)
    bunker(m)
    for x, z, yaw in ((-14, -92, 0), (-5, -92, 0), (-46, -40, 0), (-37, -40, 8), (2, -46, 0), (68, -26, 90), (-60, -14, 90)):
        barrier(m, x, z, yaw)
    sandbags(m, -16, -34, 13.8)
    sandbags(m, 52, -14, 11.5, 90)
    sandbags(m, -38, -78, 13.8, 90)
    for x, z in ((36, -108), (-34, -112), (60, -66), (-92, -46), (8, -28)):
        barrels(m, x, z)
    crates(m, 90, -28, 5)
    crates(m, -30, -18, 40)
    for x, z, yaw in ((30, -112, 30), (-40, -70, 60), (92, -70, -90), (-94, -72, 90), (62, -34, -30)):
        floodlight(m, x, z, yaw)
    # Tank auf Stuetzen
    m.add("Tank", 88, 1.5, -8, 11, 11, 20, (0.6, 0.6, 0.56), material="CorrodedMetal", axis="z")
    for dz in (-7, 7):
        m.add("Saddle", 88, 0, -8 + dz, 9, 3, 1.5, CONCRETE, material="Concrete")
        m.detail("Band", 88, 1.4, -8 + dz, 11.2, 11.2, 0.5, DARK, material="Metal", axis="z")
    # Markierungen
    for i, z in enumerate(range(-112, -40, 12)):
        m.detail("Line", -2, 0, z, 0.8, 0.04, 6, (0.62, 0.55, 0.28))
    return m


MAPS = [depot, arena, stadt]
if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for build in MAPS:
        m = build()
        model = m.model()
        kids = ",\n".join(json.dumps(k, separators=(",", ":")) for k in model["children"])
        (OUT / f"{m.name}.model.json").write_text(f'{{"className":"Model","children":[\n{kids}\n]}}\n')
        print(m.name, len(m.parts), "Teile")
    folder = ROOT / "materials"
    folder.mkdir(exist_ok=True)
    for old in folder.glob("*.json"):
        old.unlink()
    base = {v: k for k, v in TEXTURES.items()}
    for name, ids in IDS.items():
        props = {"BaseMaterial": base[name], "StudsPerTile": 10}
        for prop, key in (("ColorMap", "color"), ("NormalMap", "normal"), ("RoughnessMap", "roughness"), ("MetalnessMap", "metalness")):
            props[prop] = f"rbxassetid://{int(ids[key])}"
        (folder / f"{name}.model.json").write_text(json.dumps({"className": "MaterialVariant", "properties": props}, indent=1) + "\n")
    print(len(IDS), "eigene Texturen aktiv")
