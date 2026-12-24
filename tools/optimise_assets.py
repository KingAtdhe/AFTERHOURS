#!/usr/bin/env python3
"""Keep every texture once and small enough for a phone. Run it after adding a model.

python tools/optimise_assets.py          then import the project in Godot
python tools/optimise_assets.py --check  only reports, exit 1 if something is off
python tools/optimise_assets.py --measure  finds colour pictures that are larger than what
                                         they show (needs numpy and Pillow), then run it plain

1. GLBs carry no pictures. They name the picture file beside them, so nothing is
   stored twice, and the woman's and the man's fit of a garment share one set.
2. Pictures seen in 3D are compressed for the graphics chip (ETC2 on phones). A
   1024 texture then takes 0.7 instead of 5.6 MB of memory.
3. Relief goes down to 256, metal and roughness to 256, on garments to 128: beside
   the painted colour nobody sees the difference. The Studio characters keep 1024
   relief for their faces, the sofa 512.
4. Colour gets the size in tools/picture_sizes.json. --measure writes it: a picture
   shrinks where it has more than 800 pixels on a metre of the model (a phone shows
   less, even close by), or where the smaller one looks the same, because the
   generator had only blown it up. What is not in the list stays at full size.
5. Whole people import at 1536: the 2048 of the generator holds nothing more.
6. Pictures in the shop and the decorating list are stored lossy (WebP).
"""
import json, re, struct, sys
from pathlib import Path

CLIENT = Path(__file__).resolve().parent.parent / "client"
SOLID = re.compile(r"assets/(props|pets|garments|avatars|people|furniture|home|surfaces|generated)/|actor/street_")
# Data read by scripts, interface pictures and masks keep their exact pixels.
EXACT = re.compile(r"/icons/|-hair\.png|_regions\.png|_mask\.png|assets/ui/")

SIZES = Path(__file__).with_name("picture_sizes.json")
# Pixels on a metre that are enough, and the sameness (PSNR, dB) that counts as equal.
ENOUGH, EQUAL, LEAST = 800, 39, 512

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
    if "assets/home/icons/" in name or "assets/ui/places/" in name: return {"compress/mode": 1, "compress/lossy_quality": 0.85}
    if not SOLID.search(name) or EXACT.search(name): return None
    size = longest(path)
    if size < 256: return None
    if kind is None: kind = "relief" if re.search(r"(_n|normal|relief)\.\w+$", path.name) else "rough" if re.search(r"_rm\.\w+$", path.name) else "colour"
    if "assets/people/whole" in name: limit = {"colour": 1536, "relief": 256, "rough": 256}[kind]
    elif re.search("assets/(garments|props|pets)/", name): limit = {"colour": SMALLER.get(name, 0), "relief": 256, "rough": 128 if "garments" in name else 256}[kind]
    elif "people/wig_" in name: limit = {"colour": 1024, "relief": 256, "rough": 256}[kind]
    else: limit = {"colour": SMALLER.get(name, 0), "relief": 1024 if "assets/avatars" in name else 256 if "assets/people" in name else 512, "rough": 512}[kind]
    if "assets/surfaces" in name: limit = 0  # tiled over whole streets
    return {"compress/mode": 2, "compress/normal_map": 1 if kind == "relief" else 2, "process/size_limit": limit if limit and size > limit else 0, "detect_3d/compress_to": 0, "mipmaps/generate": "true"}

def measure():
    """Write the sizes of colour pictures that hold less than their pixels promise."""
    import numpy as np
    from PIL import Image
    sys.path.insert(0, str(Path(__file__).parent)); from glb import Glb
    dense = {}
    for path in CLIENT.rglob("*.glb"):
        if ".godot" in path.parts: continue
        g = Glb(path); held = {n["mesh"]: n for n in g.j["nodes"] if "mesh" in n}
        for number, mesh in enumerate(g.j["meshes"]):
            for part in mesh["primitives"]:
                tex = g.j["materials"][part["material"]].get("pbrMetallicRoughness", {}).get("baseColorTexture") if "material" in part else None
                if not tex or "TEXCOORD_0" not in part["attributes"] or "indices" not in part: continue
                uri = g.j["images"][g.j["textures"][tex["index"]]["source"]].get("uri")
                if not uri: continue
                node = held.get(number, {}); scale = 1.0 if "skin" in node else float(np.mean(node.get("scale", [1, 1, 1])))
                at = g.acc(part["attributes"]["POSITION"])[:, :3].astype(float) * scale; uv = g.acc(part["attributes"]["TEXCOORD_0"]).astype(float); tri = g.acc(part["indices"]).reshape(-1, 3)
                a, b = at[tri[:, 1]] - at[tri[:, 0]], at[tri[:, 2]] - at[tri[:, 0]]; c, d = uv[tri[:, 1]] - uv[tri[:, 0]], uv[tri[:, 2]] - uv[tri[:, 0]]
                sums = dense.setdefault(path.parent / uri, [0.0, 0.0]); sums[0] += np.linalg.norm(np.cross(a, b), axis=1).sum(); sums[1] += np.abs(c[:, 0] * d[:, 1] - c[:, 1] * d[:, 0]).sum()
    use, found = kinds(), {}
    for meta in sorted(CLIENT.rglob("*.import")):
        path = meta.with_suffix(""); name = path.relative_to(CLIENT).as_posix()
        if ".godot" in meta.parts or not re.search("assets/(garments|props|pets|furniture)/", name) or path.suffix not in (".jpg", ".png") or EXACT.search(name) or use.get(path, "colour") != "colour": continue
        big = Image.open(path).convert("RGB"); size = max(big.size)
        if size <= LEAST: continue
        base = path.with_name(re.sub(r"_print_\w+", "_basecolor", path.stem) + path.suffix)  # patterns lie on the same garment
        area, share = dense.get(path) or dense.get(base) or (0, 0); metre = size * (share / area) ** .5 if area else 0
        full = np.asarray(big).astype(float)
        for limit in (n for n in (512, 768, 1024, 1536) if LEAST <= n < size):
            small = big.resize([round(n * limit / size) for n in big.size], Image.LANCZOS).resize(big.size, Image.BICUBIC)
            same = 10 * np.log10(65025 / max(((np.asarray(small) - full) ** 2).mean(), 1e-3)); left = metre * limit / size
            if left >= ENOUGH or same >= EQUAL and (not metre or left >= ENOUGH * .35): found[name] = limit; break
    SIZES.write_text(json.dumps(found, indent=0, sort_keys=True) + "\n"); print(len(found), "colour pictures can be smaller")

SMALLER = json.loads(SIZES.read_text()) if SIZES.exists() else {}
# The plants, stalls and toys of round four are painted in broad soft strokes: these sizes were
# chosen by eye and win over --measure. What is not named here follows the measured list.
SOFT = {512: "balloons blossom_tree duck giant_fern gift_pile husky ice_foxes lighthouse moon_owl park_oak plush_bear reeds running_dog sled snowman spar_dummy swan_boat telescope water_lilies willow light_deer firewood",
        768: "bell_flower candy_stall carousel_horse chess_table claw_machine fair_bench fair_lamp fish_gear flower_bed glow_shrooms high_striker lantern_vine lily_throne moon_seat moss_rocks park_bicycle park_figure park_kiosk picnic_set popcorn_cart potting_bench prize_stall punch_bag punch_cart rose_arch rowing_boat sleigh snow_bench teacup ticket_booth village_lamp winter_arch winter_stall winter_table"}
for size, names in SOFT.items(): SMALLER |= {f"assets/props/{n}_{n}_basecolor.jpg": size for n in names.split()}
for path in (CLIENT / "assets/props").glob("*_glow.*g"): SMALLER[path.relative_to(CLIENT).as_posix()] = 256

def main():
    if "--measure" in sys.argv: return measure()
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
