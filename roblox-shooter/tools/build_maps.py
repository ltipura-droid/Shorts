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
    def __init__(self, name):
        self.name, self.parts = name, []

    def add(self, name, x, y, z, w, h, d, color, yaw=0, cls="Part", material="SmoothPlastic", both=True, **extra):
        def put(px, pz, a, col, n, ex):
            self.parts.append(dict(name=n, cls=cls, pos=(px, y + h / 2, pz), size=(w, h, d), yaw=a % 360,
                                   color=col, material=material, **ex))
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
                if p.get("tilt"):  # Ry(yaw) * Rx(tilt) * Rz(90)
                    ct, st = math.cos(math.radians(p["tilt"])), math.sin(math.radians(p["tilt"]))
                    m = [[round(v, 6) for v in row] for row in ([s * st, -c, s * ct], [ct, 0, -st], [c * st, s, c * ct])]
            elif axis == "z":
                size, m = [size[2], size[1], size[0]], [[s, 0, -c], [0, 1, 0], [c, 0, s]]
            props = {"Anchored": True, "Size": size, "Color": [round(v, 3) for v in p["color"]], "Material": p["material"],
                     "TopSurface": "Smooth", "BottomSurface": "Smooth",
                     "CFrame": {"CFrame": {"position": list(p["pos"]), "orientation": m}}}
            if axis:
                props["Shape"] = "Ball" if axis == "ball" else "Cylinder"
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


def puddle_rims(m, spots, tile, color, material="Asphalt"):
    """Unregelmaessige Raender, damit die Pfuetzen nicht quadratisch wirken."""
    k = tile / 20
    for px, pz in spots:
        for i in range(12):
            a = i * math.pi / 6
            r = (10.2 + 2.4 * noise(i * 1.7 + px, pz)) * k
            m.add("Rim", px + r * math.cos(a), -0.15 + i * 0.002, pz + r * math.sin(a), 8.5 * k, 0.17, 5 * k, color,
                  yaw=90 - math.degrees(a) + 30 * (noise(i, px) - 0.5), material=material, flat=True)


def rand(i, seed=0):
    n = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
    return n - math.floor(n)


def rubble(m, x, z, size=1.0, color=CONCRETE, material="Concrete"):
    """Schutthaufen: ein fester Kern, darum lose Brocken."""
    m.add("Rubble", x, 0, z, 4 * size, 1.6 * size, 3.4 * size, color, yaw=rand(x, z) * 90, material=material)
    for i in range(11):
        a, d, k = rand(i, x + z) * 6.28, (1 + 3.2 * rand(i + 50, x)) * size, (0.4 + 1.5 * rand(i + 9, z)) * size
        cls = "WedgePart" if i % 3 == 0 else "Part"
        shade = 0.75 + 0.35 * rand(i, 3)
        m.detail("Chunk", x + d * math.cos(a), -0.1 + max(0, 1.1 * size - 0.4 * d) * rand(i, 5), z + d * math.sin(a), k, k * 0.65, k * 0.9,
                 tuple(min(1, c * shade) for c in color), yaw=rand(i, 7) * 360, cls=cls, material=material)
    m.detail("Rebar", x + 0.8 * size, 0.8, z, 0.12, 2.6 * size, 0.12, RUST, material="Metal")


def dirt(m, w, d, count):
    """Oelflecken, Flicken, Kiesel und Unkraut an zufaelligen, aber festen Stellen."""
    def free(x, z, r):
        for p in m.parts:
            if p["name"] in ("Floor", "Slab", "Barrier", "Rim") or p.get("detail") or p["pos"][1] - p["size"][1] / 2 > 1:
                continue
            reach = math.hypot(p["size"][0], p["size"][2]) / 2 if max(p["size"][0], p["size"][2]) < 60 else 0
            if math.hypot(x - p["pos"][0], z - p["pos"][2]) < r + reach * 0.75:
                return False
        return True
    for i in range(count):
        x, z = (rand(i, 1) - 0.5) * (w - 12), -rand(i, 2) * (d / 2 - 8) - 2
        r = 1.5 + 3.5 * rand(i, 3)
        if free(x, z, r):
            m.detail("Stain", x, 0.005 + i * 0.0005, z, r * 2, 0.03, r * 1.5, (0.1, 0.095, 0.09), yaw=rand(i, 4) * 180, axis="y", alpha=0.55 + 0.25 * rand(i, 5))
        for j in range(3):
            px, pz, k = x + 6 * (rand(i * 3 + j, 6) - 0.5), z + 6 * (rand(i * 3 + j, 7) - 0.5), 0.15 + 0.35 * rand(i + j, 8)
            m.detail("Pebble", px, 0, pz, k, k * 0.6, k * 0.8, (0.4, 0.39, 0.36), yaw=rand(j, i) * 360, material="Slate")
    for i in range(count):  # Unkraut an der Mauer
        side = i % 3
        x = (w / 2 - 0.6) * (1 if side == 0 else -1) if side < 2 else (rand(i, 11) - 0.5) * (w - 10)
        z = -rand(i, 12) * (d / 2 - 4) if side < 2 else -d / 2 + 0.6
        for j in range(3):
            tall = 0.7 + 1.3 * rand(i * 3 + j, 13)
            m.detail("Weed", x + 0.5 * (rand(j, i) - 0.5), 0, z + 0.7 * (rand(j, i + 9) - 0.5), 0.9 * tall, tall, 0.06,
                     (0.3 + 0.1 * rand(i, 14), 0.34, 0.18), yaw=60 * j + 40 * rand(i, 15), cls="WedgePart", material="LeafyGrass")


def skyline(m, w, d, wall):
    """Silhouetten hinter der Mauer: Hallen, Schornsteine, Kraene. Der Dunst laesst sie verblassen."""
    for i in range(9):
        a = i / 9 * math.pi + 0.2
        far = 45 + 60 * rand(i, 21)
        x, z = math.cos(a) * (w / 2 + far), -math.sin(a) * (d / 2 + far)
        wide, high = 28 + 34 * rand(i, 22), wall + 10 + 38 * rand(i, 23)
        shade = 0.36 + 0.12 * rand(i, 24)
        m.detail("Far", x, -4, z, wide, high, wide * 0.7, (shade, shade, shade * 1.03), yaw=rand(i, 25) * 40, material="Concrete")
        m.detail("Far", x + wide * 0.2, high - 4, z, wide * 0.35, 6, wide * 0.3, (shade * 0.85,) * 3, material="Concrete")
        for f in range(1, int(high / 9)):
            m.detail("Far", x, f * 9, z, wide * 1.005, 2.6, wide * 0.705, (0.16, 0.17, 0.19), yaw=rand(i, 25) * 40, material="Glass")
    for i, (x, z) in enumerate(((w / 2 + 40, -d * 0.22), (-w / 2 - 55, -d * 0.4))):
        m.detail("Chimney", x, -4, z, 9, 88 - i * 16, 9, (0.5, 0.42, 0.38), material="Brick", axis="y")
        m.detail("Smoke", x, 84 - i * 16, z, 4, 1, 4, (0.3, 0.3, 0.3), alpha=0.99)
    x, z = -w / 2 - 38, -d * 0.12  # Turmkran
    m.detail("Crane", x, 0, z, 3, 74, 3, (0.62, 0.5, 0.2), material="Metal")
    m.detail("Crane", x + 14, 71, z, 62, 2, 2, (0.62, 0.5, 0.2), material="Metal")
    m.detail("Crane", x - 13, 66, z, 6, 6, 4, CONCRETE, material="Concrete")
    m.detail("Wire", x + 36, 40, z, 0.3, 31, 0.3, DARK, material="Metal")


def plywood(m, x, z, w, h=8, yaw=0, d=0.8):
    g = m.group(x, z, yaw)
    g("Plywood", 0, 0, 0, w, h, d, (0.56, 0.45, 0.3), material="WoodPlanks")
    for i in range(int(w / 4) + 1):
        for s in (-1, 1):
            g("Stud", -w / 2 + 0.2 + i * (w - 0.4) / int(w / 4), 0, s * (d / 2 + 0.12), 0.4, h, 0.25, (0.42, 0.33, 0.22), material="Wood", detail=True)
    g("Cap", 0, h, 0, w + 0.2, 0.3, d + 0.5, (0.42, 0.33, 0.22), material="Wood", detail=True)


def tyres(m, x, z, high=4):
    for dx, dz in ((0, 0), (3.1, 0.3), (1.4, 2.8)):
        n = high - int(2 * rand(x + dx, z))
        m.add("Tyres", x + dx, 0, z + dz, 2.6, n * 0.95, 2.6, (0.07, 0.07, 0.07), material="Rubber", axis="y")
        for i in range(n):
            m.detail("Tyre", x + dx + 0.12 * (rand(i, dx) - 0.5), i * 0.95, z + dz, 3.1, 0.82, 3.1, (0.1, 0.1, 0.1), material="Rubber", axis="y")


def car(m, x, z, yaw, color, wreck=False):
    g = m.group(x, z, yaw)
    paint, glass = dict(material="CorrodedMetal"), dict(material="Glass", detail=True)
    c = (0.2, 0.15, 0.12) if wreck else color
    g("Car", 0, 0.9, 0, 6, 1.5, 14.4, c, **paint)
    g("Car", 0, 2.4, 0.9, 5.7, 0.7, 12, c, **paint)
    g("CarHood", 0, 2.4, -6, 5.7, 0.7, 1.9, c, cls="WedgePart", **paint)
    g("CarRoof", 0, 3.1, 1.2, 5.2, 1.75, 4.4, (0.06, 0.07, 0.08) if not wreck else (0.05, 0.04, 0.04), material="Glass" if not wreck else "Slate")
    g("Shield", 0, 3.1, -2.2, 5.2, 1.75, 2.4, (0.06, 0.07, 0.08), cls="WedgePart", **glass)
    g("Shield", 0, 3.1, 4.5, 5.2, 1.75, 2.2, (0.06, 0.07, 0.08), cls="WedgePart", turn=180, **glass)
    g("Top", 0, 4.8, 1.2, 5.3, 0.18, 4.8, c, detail=True, **paint)
    for s in (-1, 1):
        for dz in (-1, 1.2, 3.3):
            g("Frame", s * 2.62, 3.1, dz, 0.14, 1.75, 0.3, c, detail=True, **paint)
        for dz in (-4.5, 4.4):
            g("Arch", s * 2.72, 0.55, dz, 0.7, 2.7, 2.7, (0.04, 0.04, 0.04), axis="x", detail=True)
            g("Wheel", s * 2.8, 0, dz, 0.8, 2.3 if not wreck else 1.7, 2.3 if not wreck else 1.7, (0.07, 0.07, 0.07), axis="x", material="Rubber", detail=True)
            g("Rim_", s * 3.02, 0.55, dz, 0.42, 1.2, 1.2, (0.5, 0.5, 0.5), axis="x", material="Metal", detail=True)
        g("Lamp_", s * 2.1, 1.7, -7.18, 1.1, 0.5, 0.15, (0.8, 0.8, 0.76) if not wreck else DARK, material="Glass", detail=True)
        g("Tail", s * 2.2, 1.8, 7.18, 1, 0.5, 0.15, (0.45, 0.05, 0.04), material="Glass", detail=True)
        g("Handle", s * 3.02, 2.1, 1.4, 0.08, 0.14, 0.6, DARK, detail=True)
        g("Side", s * 3.02, 1.1, 0, 0.1, 0.25, 6, DARK, detail=True)
        g("Mirror", s * 3.05, 3, -1.9, 0.6, 0.45, 0.3, c, detail=True, **paint)
    for end in (-1, 1):
        g("Bumper", 0, 0.8, end * 7.3, 5.9, 0.75, 0.5, DARK, detail=True)
    g("Plate", 0, 1.2, 7.6, 1.6, 0.5, 0.05, (0.75, 0.75, 0.7), detail=True)
    g("Grille", 0, 1.6, -7.2, 2.8, 0.6, 0.1, (0.05, 0.05, 0.05), detail=True)


def streetlight(m, x, z, yaw=0):
    g = m.group(x, z, yaw)
    g("LampPost", 0, 0, 0, 0.7, 17, 0.7, DARK, material="Metal", axis="y")
    g("Foot", 0, 0, 0, 1.5, 1.6, 1.5, DARK, material="Metal", axis="y", detail=True)
    g("Arm", 0, 16.6, 2.2, 0.35, 0.35, 5, DARK, material="Metal", detail=True)
    g("Head", 0, 16.3, 4.8, 1.2, 0.5, 2.6, DARK, material="Metal", detail=True)
    g("Lamp", 0, 16.1, 4.8, 0.9, 0.2, 2, (1, 0.84, 0.6), material="Neon")


def tree(m, x, z):
    """Kahler Baum: Stamm, Aeste und Zweige als geneigte Zylinder."""
    bark = (0.21, 0.17, 0.14)
    m.add("TreeBox", x, 0, z, 4.6, 0.5, 4.6, (0.4, 0.39, 0.37), material="Concrete")
    m.add("Trunk", x, 0, z, 1.3, 9, 1.3, bark, material="Wood", axis="y")

    def limb(px, py, pz, yaw, tilt, length, thick, depth):
        a, t = math.radians(yaw), math.radians(tilt)
        # Ry(yaw) * Rx(tilt) angewendet auf die Hochachse
        dx, dy, dz = math.sin(t) * math.sin(a), math.cos(t), math.sin(t) * math.cos(a)
        m.detail("Branch", px + dx * length / 2, py + dy * length / 2 - length / 2, pz + dz * length / 2, thick, length, thick, bark,
                 yaw=yaw, tilt=tilt, material="Wood", axis="y")
        if depth:
            for i in range(3):
                n = px * 3 + pz + yaw + i * 17 + depth
                along = 0.45 + 0.27 * i
                limb(px + dx * length * along, py + dy * length * along, pz + dz * length * along,
                     yaw + (i - 1) * 65 + 40 * (rand(n, 1) - 0.5), min(80, tilt + 24 * (rand(n, 2) - 0.25)), length * (0.62 - 0.08 * i), thick * 0.5, depth - 1)
    for i in range(5):
        limb(x, 5.5 + i * 0.8, z, i * 137 + 50 * rand(x, i), 30 + 22 * rand(z, i), 7.5 - i * 0.6, 0.55, 2 if i % 2 else 1)
    limb(x, 8.6, z, 40, 8, 6.5, 0.8, 2)


def house(m, x, z, w, h, d, color, seed, material="Brick"):
    """Haus mit Sockel, Fenstern, Balkonen, Klimageraeten, Regenrinnen und Dachaufbauten."""
    trim = (0.5, 0.49, 0.46)
    m.add("Sidewalk", x, 0, z, w + 12, 0.5, d + 12, (0.55, 0.54, 0.52), material="Pavement")
    m.add("House", x, 0.5, z, w, h, d, color, material=material)
    m.add("Plinth", x, 0.5, z, w + 0.6, 2.6, d + 0.6, trim, material="Concrete")
    for y in range(12, int(h), 11):
        m.detail("Band", x, y, z, w + 0.5, 0.6, d + 0.5, trim, material="Concrete")
    m.add("Cornice", x, h + 0.5, z, w + 1.6, 1.1, d + 1.6, trim, material="Concrete")
    m.detail("RoofTop", x, h + 1.6, z, w - 1, 0.1, d - 1, (0.2, 0.2, 0.2), material="Asphalt")
    m.detail("RoofBox", x + w * 0.2, h + 1.6, z, 7, 5, 6, trim, material="Concrete")
    for i in range(3):
        m.detail("Vent", x - w * 0.3 + i * 5, h + 1.6, z + d * 0.25, 2.2, 2.4, 2.2, STEEL, material="Metal")
    m.detail("Antenna", x - w * 0.35, h + 1.6, z - d * 0.3, 0.2, 9, 0.2, DARK, material="Metal")
    for sx in (-1, 1):
        m.detail("Pipe", x + sx * (w / 2 - 0.8), 3, z - d / 2 - 0.35, 0.5, h - 2, 0.5, STEEL, material="Metal", axis="y")
        m.detail("Pipe", x + sx * (w / 2 - 0.8), 3, z + d / 2 + 0.35, 0.5, h - 2, 0.5, STEEL, material="Metal", axis="y")
    n = 0
    for face, (length, depth, yaw) in enumerate(((w, d, 0), (d, w, 90), (w, d, 180), (d, w, 270))):
        g = m.group(x, z, yaw)
        front = -depth / 2
        count = max(2, int((length - 5) / 8))
        gap = (length - 5) / count
        door = int(rand(face, seed) * count)
        for col in range(count):
            dx = -length / 2 + 2.5 + gap * (col + 0.5)
            for floor in range(int((h - 3) / 11)):
                n += 1
                y, k = 4.4 + floor * 11, rand(n, seed)
                if floor == 0 and col == door:
                    g("Step", dx, 0.5, front - 1.1, 5, 0.4, 1.8, trim, material="Concrete", detail=True)
                    g("DoorFrame", dx, 0.5, front - 0.3, 4.6, 8.4, 0.5, trim, material="Concrete", detail=True)
                    g("Door", dx, 0.6, front - 0.5, 3.6, 7.6, 0.3, (0.24, 0.17, 0.12), material="Wood", detail=True)
                    g("Awning", dx, 9.2, front - 1.3, 5.6, 0.3, 2.6, DARK, material="Metal", detail=True)
                    continue
                g("Frame", dx, y, front - 0.12, 4.4, 5.6, 0.35, trim, material="Concrete", detail=True)
                if k < 0.16:  # vernagelt
                    for b in range(4):
                        g("Board", dx, y + 0.5 + b * 1.25, front - 0.35, 4.1, 0.95, 0.15, (0.4, 0.31, 0.21), material="WoodPlanks", detail=True)
                else:
                    lit = k > 0.93
                    g("Window", dx, y + 0.4, front - 0.24, 3.7, 4.8, 0.2, (0.75, 0.6, 0.38) if lit else (0.07, 0.085, 0.1),
                      material="Neon" if lit else "Glass", detail=True)
                    g("Bar", dx, y + 0.4, front - 0.36, 0.2, 4.8, 0.12, (0.62, 0.61, 0.57), detail=True)
                    g("Bar", dx, y + 3.3, front - 0.36, 3.7, 0.18, 0.12, (0.62, 0.61, 0.57), detail=True)
                if 0.7 < k < 0.8:
                    g("Aircon", dx + 0.6, y - 1.6, front - 0.9, 2.6, 1.5, 1.4, (0.58, 0.58, 0.55), material="Metal", detail=True)
                elif 0.4 < k < 0.52 and floor > 0:
                    g("Balcony", dx, y - 1, front - 1.8, 6.4, 0.5, 3.6, trim, material="Concrete", detail=True)
                    g("BalconyRail", dx, y + 1.9, front - 3.5, 6.4, 0.2, 0.2, DARK, material="Metal", detail=True)
                    for b in range(7):
                        g("BalconyBar", dx - 3 + b, y - 0.5, front - 3.5, 0.12, 2.5, 0.12, DARK, material="Metal", detail=True)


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
    puddle_rims(m, [(10, -100), (-30, -60), (50, -40)], 20, (0.44, 0.43, 0.4))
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
    skyline(m, 200, 300, 13)
    dirt(m, 200, 300, 34)
    # Markierungen
    for i, z in enumerate(range(-112, -40, 12)):
        m.detail("Line", -2, 0, z, 0.8, 0.04, 6, (0.62, 0.55, 0.28))
    return m


def arena():
    """Uebungsplatz: kleine Map mit Sperrholzwaenden, Containern und erhoehter Mitte."""
    m = Map("Arena")
    m.ground(110, 170, 10, (0.5, 0.46, 0.38), "Concrete", [(0, -30), (10, -30), (-40, -40)])
    puddle_rims(m, [(0, -30), (10, -30), (-40, -40)], 10, (0.47, 0.43, 0.36), "Concrete")
    m.border(110, 170, 12, CONCRETE, "Concrete")
    for i in range(9):
        m.detail("Pilaster", 54.8, 0, -80 + i * 20, 1, 12.4, 1.6, CONCRETE, material="Concrete")
    for h in (12.6, 13.4):
        m.detail("Wire", 56, h, 0, 0.12, 0.12, 170, DARK, material="Metal")
        m.detail("Wire", 0, h, -86, 110, 0.12, 0.12, DARK, material="Metal")
    m.base(0, -66, [(-40, -78), (-28, -78), (-16, -78), (16, -78), (28, -78), (40, -78)])
    m.detail("Banner", 0, 4.5, -84.2, 20, 4.5, 0.1, "team", material="Fabric")
    sandbags(m, 0, -52, 23)
    plywood(m, -29, -60, 18, yaw=90)
    plywood(m, 29, -60, 18, yaw=90)
    # erhoehte Mitte
    m.center("Platform", 0, 0, 0, 30, 6, 20, CONCRETE, material="Concrete")
    m.add("Ramp", 0, 0, -17, 14, 6, 14, CONCRETE, cls="WedgePart", material="Concrete")
    for x in range(-14, 15, 4):
        m.detail("Edge", x, 5.7, -10.05, 2, 0.35, 0.12, (0.7, 0.56, 0.14))
    m.center("Plywood", 0, 6, 0, 12, 4, 0.8, (0.56, 0.45, 0.3), material="WoodPlanks")
    for x in (-13, -9):
        m.add("Bags", x, 6, -9, 3.6, 2, 1.6, BAG, material="Fabric")
    container(m, -38, -20, 90, OLIVE, "RNG 0114")
    container(m, 41, -34, 90, RUST, "RNG 2087")
    crates(m, 28, -28, 12)
    plywood(m, -16, -36, 10, 7)
    plywood(m, 18, -40, 8, 7, 90)
    plywood(m, 32, -10, 12, 7)
    plywood(m, -24, -9, 8, 7, 90)
    barrier(m, 14, -22, 0)
    tyres(m, -48, -46)
    tyres(m, 22, -14, 3)
    barrels(m, 48, -58)
    barrels(m, -20, -46)
    for x, z, yaw in ((-51, -62, 45), (51, -18, -90)):
        floodlight(m, x, z, yaw)
    # Zielscheiben an der Seitenwand
    for z in (-50, -42, -34):
        m.detail("Target", -54.2, 2, z, 0.2, 5, 3, (0.7, 0.66, 0.56), material="Wood")
        m.detail("Ring", -54.05, 4.2, z, 0.2, 1.8, 1.8, (0.12, 0.12, 0.12), axis="x")
        m.detail("Ring", -53.98, 4.7, z, 0.2, 0.8, 0.8, (0.6, 0.12, 0.1), axis="x")
    skyline(m, 110, 170, 12)
    dirt(m, 110, 170, 22)
    return m


def stadt():
    """Verlassene Innenstadt mit Kreuzung, Autowracks und Platz."""
    m = Map("Stadt")
    m.ground(220, 340, 20, (0.34, 0.34, 0.345), "Asphalt", [(0, -100), (0, -40), (100, -80), (-20, -120)])
    puddle_rims(m, [(0, -100), (0, -40), (100, -80), (-20, -120)], 20, (0.31, 0.31, 0.315))
    m.border(220, 340, 12, (0.45, 0.33, 0.28), "Brick")
    m.base(0, -146, [(-50, -158), (-38, -158), (-26, -158), (26, -158), (38, -158), (50, -158)])
    m.detail("Banner", 0, 4.5, -169.2, 26, 5, 0.1, "team", material="Fabric")
    sandbags(m, 0, -128, 27.6)
    sandbags(m, -34, -138, 16.1, 90)
    sandbags(m, 34, -138, 16.1, 90)
    for z in range(-115, -20, 12):
        m.detail("Line", 0, 0, z, 0.8, 0.05, 6, (0.66, 0.64, 0.58))
    for i in range(8):  # Zebrastreifen
        m.detail("Line", -12.5 + i * 3.6, 0, -24.5, 1.8, 0.05, 6, (0.66, 0.64, 0.58))
    house(m, -70, -100, 44, 36, 34, (0.5, 0.34, 0.27), 1)
    house(m, 70, -100, 44, 26, 34, (0.56, 0.53, 0.47), 2, "Plaster")
    house(m, -82, -44, 30, 47, 40, (0.45, 0.44, 0.42), 3, "Concrete")
    house(m, 36, -48, 34, 25, 30, (0.52, 0.4, 0.31), 4)
    # begehbares Parkdeck mit Rampe
    m.add("Terrace", -34, 0, -48, 28, 12, 28, CONCRETE, material="Concrete")
    for x in range(-44, -20, 7):
        m.detail("Slot", x, 4, -33.98, 5, 5, 0.1, (0.06, 0.06, 0.065))
        m.detail("Slot", x, 4, -62.02, 5, 5, 0.1, (0.06, 0.06, 0.065))
    m.add("TerraceRail", -34, 12, -34.6, 28, 3, 0.8, CONCRETE, material="Concrete")
    m.add("TerraceRail", -20.4, 12, -48, 0.8, 3, 26, CONCRETE, material="Concrete")
    m.add("Ramp", -34, 0, -76, 10, 12, 28, CONCRETE, cls="WedgePart", material="Concrete")
    # Platz mit trockenem Brunnen
    m.center("Plaza", 0, 0, 0, 70, 0.5, 40, (0.5, 0.49, 0.46), material="Cobblestone")
    m.center("Fountain", 0, 0.5, 0, 16, 2.6, 16, (0.56, 0.55, 0.52), material="Concrete", axis="y")
    m.center("DetailWater", 0, 2.7, 0, 14, 0.5, 14, (0.13, 0.14, 0.12), material="Slate", axis="y", detail=True)
    m.center("Column", 0, 3, 0, 3, 11, 3, (0.56, 0.55, 0.52), material="Concrete", axis="y")
    m.center("DetailColumn", 0, 14, 0, 4.4, 0.8, 4.4, (0.56, 0.55, 0.52), material="Concrete", detail=True)
    white, blue, sand, green = (0.6, 0.6, 0.58), (0.2, 0.28, 0.36), (0.5, 0.43, 0.32), (0.24, 0.29, 0.23)
    for x, z, yaw, c, wreck in ((11, -112, 5, white, False), (-13, -84, 172, blue, True), (98, -56, 0, sand, False),
                                (66, -22, 94, green, True), (-52, -14, 80, white, True), (13, -76, -14, blue, False), (10, -58, 38, sand, True)):
        car(m, x, z, yaw, c, wreck)
    for x, z, yaw in ((-18, -100, 90), (17, -90, -90), (-40, -124, 0), (96, -122, -90), (-60, -16, 0), (30, -24, 180)):
        streetlight(m, x, z, yaw)
    for x, z in ((-30, -114), (33, -114), (-26, -13), (28, -13), (102, -28), (-103, -14)):
        tree(m, x, z)
    for x, z, k in ((-42, -80, 1.3), (17, -44, 1), (50, -78, 1.5), (-95, -72, 1.2), (84, -76, 1)):
        rubble(m, x, z, k, (0.48, 0.4, 0.35), "Brick" if k > 1.1 else "Concrete")
    for x, z, yaw in ((-6, -62, 0), (3, -62, 6), (84, -12, 90), (-84, -12, 0), (24, -122, 90)):
        barrier(m, x, z, yaw)
    sandbags(m, 58, -8, 13.8)
    barrels(m, -56, -76)
    crates(m, 64, -62, 20)
    # Muelltonnen, Hydranten, Schilder
    for x, z in ((-46, -92), (47, -92), (56, -44)):
        m.add("Bin", x, 0.5, z, 2.6, 4, 2.6, (0.17, 0.24, 0.19), material="Metal")
        m.detail("BinLid", x, 4.5, z, 2.8, 0.4, 2.8, DARK, material="Metal")
        m.detail("Hydrant", x, 0.5, z + 5, 0.9, 2.4, 0.9, (0.45, 0.13, 0.1), material="CorrodedMetal", axis="y")
    for x, z, t in ((19, -30, "ALTSTADT"), (-19, -70, "SPERRZONE")):
        m.add("SignPost", x, 0, z, 0.4, 10, 0.4, STEEL, material="Metal")
        m.detail("Sign", x, 7.6, z - 0.3, 6, 1.8, 0.12, (0.13, 0.24, 0.32), material="Metal", text=t)
    skyline(m, 220, 340, 12)
    dirt(m, 220, 340, 40)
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
