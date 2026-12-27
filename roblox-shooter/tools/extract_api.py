"""Zieht aus globalTypes.d.luau (Projekt luau-lsp) die Klassen heraus, die der Client-Test braucht.
Start: python3 tools/extract_api.py <globalTypes.d.luau>"""
import json, pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
text = open(sys.argv[1]).read()
code = "\n".join(p.read_text() for p in root.glob("src/**/*.luau"))
classes = {m[1]: (m[2], m[3]) for m in re.finditer(r"^declare extern type (\w+) extends (\w+) with\n(.*?)^end", text, re.M | re.S)}
classes |= {m[1]: (None, m[2]) for m in re.finditer(r"^declare extern type (\w+) with\n(.*?)^end", text, re.M | re.S)}
want = set(re.findall(r'Instance\.new\("(\w+)"', code)) | set(re.findall(r'Ui\.make\("(\w+)"', code)) | set(re.findall(r'GetService\("(\w+)"', code))
want |= {"Workspace", "Camera", "Player", "Humanoid", "Model", "Folder", "Configuration", "RemoteEvent", "PlayerGui", "Team", "WedgePart",
         "SpawnLocation", "TrussPart", "ModuleScript", "LocalScript", "RaycastParams", "InputObject", "Motor6D", "Decal", "Bone", "MeshPart", "SurfaceAppearance"}
out, todo = {}, list(want)
while todo:
    c = todo.pop()
    if c in out or c not in classes:
        continue
    parent, body = classes[c]
    props = {m[1]: m[2].strip() for m in re.finditer(r"^\t(?:read )?(\w+): (.+)$", body, re.M)}
    funcs = re.findall(r"^\tfunction (\w+)", body, re.M)
    out[c] = (parent, props, funcs)
    if parent:
        todo.append(parent)
enums = {}
for e in sorted(set(re.findall(r"Enum\.(\w+)\.", code))):
    m = re.search(rf"^declare extern type Enum{e}_INTERNAL extends Enum with\n(.*?)^end", text, re.M | re.S)
    enums[e] = re.findall(r"^\t(\w+): ", m[1], re.M) if m else []
q = json.dumps
lines = ["-- Erzeugt von tools/extract_api.py, nicht von Hand aendern.", "return { classes = {"]
for c, (parent, props, funcs) in sorted(out.items()):
    lines.append(f"{c} = {{ parent = {q(parent) if parent else 'nil'}, props = {{" + ",".join(f"[{q(k)}]={q(v)}" for k, v in props.items()) + "}, funcs = {" + ",".join(f"{f}=true" for f in funcs) + "} },")
lines.append("}, enums = {")
for e, items in enums.items():
    lines.append(f"{e} = {{" + ",".join(f"[{q(i)}]=true" for i in items) + "},")
lines.append("} }")
(root / "tests/roblox_api.luau").write_text("\n".join(lines) + "\n")
print(len(out), "Klassen,", len(enums), "Enums; fehlend:", sorted(want - set(out)))
