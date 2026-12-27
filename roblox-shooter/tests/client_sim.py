"""Fuehrt die echten Client-Skripte aus. Jede Eigenschaft wird gegen die Roblox-Schnittstelle geprueft.
Start: python3 tests/client_sim.py <Pfad zu luau>"""
import json, pathlib, re, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
q = json.dumps
ARGS = "script, game, workspace, Instance, Enum, task, os, typeof, require, warn, " \
       "Vector3, Vector2, CFrame, Color3, UDim, UDim2, NumberSequence, NumberSequenceKeypoint, NumberRange, ColorSequence, RaycastParams"
world = (ROOT / "tests/client_world.luau").read_text().split("--@SKRIPTE")
out = ["local API = (function()", (ROOT / "tests/roblox_api.luau").read_text(), "end)()", world[0]]
for d in ("shared", "client"):
    for f in sorted((ROOT / "src" / d).glob("*.luau")):
        s = re.sub(r"^export type", "type", f.read_text(), flags=re.M)
        out.append(f"SOURCES[{q(f.name.split('.')[0])}] = {{ {q(d)}, function({ARGS})\n{s}\nend }}")
for f in sorted((ROOT / "maps").glob("*.json")):
    rows = []
    for c in json.loads(f.read_text())["children"]:
        p, cf = c["properties"], c["properties"]["CFrame"]["CFrame"]
        nums = cf["position"] + [v for r in cf["orientation"] for v in r] + p["Size"]
        rows.append(f"{{{q(c['name'])},{q(c['className'])},{q(p['Material'])},{p.get('Transparency', 0)},{','.join(map(str, nums))}}}")
    # In kleine Funktionen teilen, sonst wird der Block zu gross fuer Luau
    out.append(f"MAPS[{q(f.name.split('.')[0])}] = {{}}")
    for i in range(0, len(rows), 200):
        out.append(f"(function(t) for _, r in {{{','.join(rows[i:i + 200])}}} do table.insert(t, r) end end)(MAPS[{q(f.name.split('.')[0])}]);")
raw = (ROOT / "modelle/Waffen.glb").read_bytes()
gltf = json.loads(raw[20:20 + int.from_bytes(raw[12:16], "little")])
for n in gltf["nodes"]:  # Mitte und Groesse jedes Netzes, wie Roblox sie nach dem Import zeigt
    if "mesh" in n:
        a = gltf["accessors"][gltf["meshes"][n["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
        t = n.get("translation", [0, 0, 0])
        out.append(f"MESHES[{q(n['name'])}] = {{{','.join(str((l + h) / 2 + o) for l, h, o in zip(a['min'], a['max'], t))},{','.join(str(h - l) for l, h in zip(a['min'], a['max']))}}}")
out.append(world[1])
with tempfile.TemporaryDirectory() as d:
    p = pathlib.Path(d) / "client.luau"
    p.write_text("\n".join(out))
    sys.exit(max(subprocess.run([sys.argv[1], str(p), "-a", mode]).returncode for mode in (sys.argv[2:] or ("pc", "handy"))))
