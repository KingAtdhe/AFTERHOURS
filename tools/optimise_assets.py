#!/usr/bin/env python3
"""Keep every texture once and small enough for a phone. Run it after adding a model.

python tools/optimise_assets.py          then import the project in Godot
python tools/optimise_assets.py --check  only reports, exit 1 if something is off

1. GLBs carry no pictures. They name the picture file beside them, so nothing is
   stored twice, and the woman's and the man's fit of a garment share one set.
2. Pictures seen in 3D are compressed for the graphics chip (ETC2 on phones). A
   1024 texture then takes 0.7 instead of 5.6 MB of memory.
3. Colour stays at full size. Relief, metal and roughness go down to 512; the
   Studio characters keep 1024 relief for their faces.
"""
import json, re, struct, sys
from pathlib import Path

CLIENT = Path(__file__).resolve().parent.parent / "client"
SOLID = re.compile(r"assets/(props|garments|avatars|people|furniture|home|surfaces|generated)/|actor/street_")
# Data read by scripts, interface pictures and masks keep their exact pixels.
EXACT = re.compile(r"/icons/|-hair\.png|_regions\.png|_mask\.png|assets/ui/")

def read(path):
    d = path.read_bytes(); n = struct.unpack_from("<I", d, 12)[0]; return json.loads(d[20:20 + n]), d[28 + n:]

def write(path, j, blob):
    head = json.dumps(j, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4); blob += b"\0" * (-len(blob) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(blob)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(blob), b"BIN\0") + blob)

def longest(path):
    d = path.read_bytes()
    if d[:4] == b"\x89PNG": return max(struct.unpack_from(">II", d, 16))
    at = 2  # JPEG: walk the segments to the frame header
    while d[at + 1] not in (0xC0, 0xC1, 0xC2): at += 2 + struct.unpack_from(">H", d, at + 2)[0]
    return max(struct.unpack_from(">HH", d, at + 5))

def picture(path, name, kind):
    """File for one picture of a GLB, named the way Godot names extracted ones."""
    name = re.sub(r"\.\d{3}$", "", name)  # Blender numbers its copies
    if path.parent.name == "garments": return path.with_name(f"{path.stem.split('_', 1)[1]}_{name}.{kind}")
    return path.with_name(f"{path.stem}_{name}.{kind}")

def detach(path, check):
    j, blob = read(path); inside = [i for i in j.get("images", []) if "bufferView" in i]
    if not inside or check: return bool(inside)
    drop = set()
    for n, image in enumerate(j["images"]):
        if "bufferView" not in image: continue
        v = j["bufferViews"][image["bufferView"]]; o = v.get("byteOffset", 0); data = blob[o:o + v["byteLength"]]
        out = picture(path, image.get("name") or str(n), "png" if image["mimeType"] == "image/png" else "jpg")
        if not out.exists() or path.parent.name != "garments" and out.read_bytes() != data: out.write_bytes(data)
        drop.add(image.pop("bufferView")); image.pop("mimeType"); image["uri"] = out.name
    views, new, move = [], b"", {}
    for n, v in enumerate(j["bufferViews"]):
        if n in drop: continue
        o = v.get("byteOffset", 0); part = blob[o:o + v["byteLength"]]; new += b"\0" * (-len(new) % 4); move[n] = len(views); views.append(v | dict(byteOffset=len(new))); new += part
    def fix(node):
        if isinstance(node, dict):
            for k, x in node.items():
                if k == "bufferView": node[k] = move[x]
                else: fix(x)
        elif isinstance(node, list):
            for x in node: fix(x)
    fix({k: x for k, x in j.items() if k != "bufferViews"}); j["bufferViews"] = views; j["buffers"] = [dict(byteLength=len(new))]; write(path, j, new); return True

def kinds():
    """What each picture is used for, from the materials that use it."""
    use = {}
    for path in CLIENT.rglob("*.glb"):
        j, _ = read(path)
        def note(tex, kind):
            if tex: use[path.parent / j["images"][j["textures"][tex["index"]]["source"]].get("uri", "?")] = kind
        for m in j.get("materials", []):
            p = m.get("pbrMetallicRoughness", {}); note(p.get("baseColorTexture"), "colour"); note(p.get("metallicRoughnessTexture"), "rough"); note(m.get("normalTexture"), "relief"); note(m.get("emissiveTexture"), "colour")
    return use

def settings(path, kind):
    name = path.relative_to(CLIENT).as_posix()
    if not SOLID.search(name) or EXACT.search(name): return None
    size = longest(path)
    if size < 256: return None
    if kind is None: kind = "relief" if re.search(r"(_n|normal|relief)\.\w+$", path.name) else "rough" if re.search(r"_rm\.\w+$", path.name) else "colour"
    limit = {"colour": 0, "relief": 1024 if "assets/avatars" in name else 512, "rough": 512}[kind]
    if "assets/surfaces" in name: limit = 0  # tiled over whole streets
    return {"compress/mode": 2, "compress/normal_map": 1 if kind == "relief" else 2, "process/size_limit": limit if limit and size > limit else 0, "detect_3d/compress_to": 0, "mipmaps/generate": "true"}

def main():
    check = "--check" in sys.argv; bad = [p for p in sorted(CLIENT.rglob("*.glb"), key=lambda p: (not p.name.startswith("male_"), p)) if ".godot" not in p.parts and detach(p, check)]; use = kinds()
    for meta in sorted(CLIENT.rglob("*.import")):
        path = meta.with_suffix("")
        if ".godot" in meta.parts or path.suffix not in (".jpg", ".png"): continue
        if not path.exists():
            bad.append(path); check or meta.unlink(); continue
        text = meta.read_text(); want = settings(path, use.get(path))
        if 'importer="texture"' not in text or not want: continue
        new = text
        for k, v in want.items(): new = re.sub(rf"(?m)^{re.escape(k)}=.*$", f"{k}={v}", new)
        if new != text: bad.append(path); check or meta.write_text(new)
    waiting = [p for p in use if p.exists() and not Path(f"{p}.import").exists()]
    for p in bad: print("needs work:" if check else "done:", p.relative_to(CLIENT))
    if waiting: print(len(waiting), "new pictures: import the project, then run this again")
    if check and (bad or waiting): sys.exit("Run tools/optimise_assets.py and import the project")
    print("ASSETS PASS" if check else f"{len(bad)} files changed")

if __name__ == "__main__": main()
