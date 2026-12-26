"""Laesst die echten Server-Skripte in einem kleinen Roblox-Nachbau laufen.
Start: python3 tests/sim.py <Pfad zu luau>"""
import json, pathlib, re, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
mods = {}
for f in list((ROOT / "src/shared").glob("*.luau")) + list((ROOT / "src/server").glob("*.luau")):
    mods[f.name.split(".")[0]] = re.sub(r"^export type", "type", f.read_text(), flags=re.M)
maps = []
for f in sorted((ROOT / "maps").glob("*.json")):
    pads = [(c["name"], c["properties"]["CFrame"]["CFrame"]["position"], c["properties"]["Size"])
            for c in json.loads(f.read_text())["children"] if c["name"].endswith("Flag")]
    maps.append((f.name.split(".")[0], pads))
src = (ROOT / "tests/sim_world.luau").read_text()
out = [src.split("--@MODULES")[0]]
for n, s in mods.items():
    out.append(f"SOURCES[{json.dumps(n)}] = function(script, game, workspace, Instance, Vector3, CFrame, Color3, Enum, UDim2, RaycastParams, task, os, typeof, require, warn)\n{s}\nend")
for n, pads in maps:
    out.append(f"addMap({json.dumps(n)}, {{" + ",".join(
        f"{{{json.dumps(p[0])},{','.join(map(str, p[1]))},{','.join(map(str, p[2]))}}}" for p in pads) + "})")
out.append(src.split("--@MODULES")[1])
with tempfile.TemporaryDirectory() as d:
    p = pathlib.Path(d) / "sim.luau"
    p.write_text("\n".join(out))
    sys.exit(subprocess.run([sys.argv[1], str(p)]).returncode)
