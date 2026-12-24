#!/usr/bin/env python3
"""Where a piece of furniture may take another colour, one small picture per model.

python tools/build_paint.py [name ...]   after adding a model or changing COLOURS

Red is fabric, green wood, blue metal; black with a value in alpha is paint and
lacquer; alpha is the usual lightness there, so that a new colour keeps light, shade
and grain. Pieces from tools/model_home.py share one picture made from the atlas.
Writes <model>_mask.png beside the model and client/world/paint_parts.gd.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

CLIENT = Path(__file__).resolve().parent.parent / "client"; ASSETS = CLIENT / "assets"; S = 256
# model: {part: [colour (red, green, blue[, lowest, highest metre])]}. "-" stays as it is.
# Every point of the picture goes to the nearest of these colours.
COLOURS = {
    "loveseat": {"f": [(29, 91, 76), (18, 69, 57), (69, 145, 126)], "m": [(247, 194, 106, 0, .22), (160, 120, 60, 0, .22)]},
    "armchair": {"f": [(179, 84, 42, .15, 9), (149, 63, 33, .15, 9)], "w": [(152, 92, 60, 0, .15), (170, 100, 60, 0, .15)]},
    "dining_chair": {"w": [(176, 123, 76), (162, 109, 64), (185, 134, 86, 0, .43), (185, 134, 86, .52, 1)], "f": [(195, 152, 101, .44, .52), (210, 168, 115, .44, .52)]},
    "cafe_chair": {"w": [(111, 64, 38, .52, 1), (89, 48, 26, .52, 1)], "f": [(178, 98, 64, .42, .52), (120, 62, 40, .42, .52)], "m": [(69, 62, 51), (45, 35, 26)]},
    "chesterfield": {"f": [(153, 101, 60), (123, 74, 39), (170, 119, 77)], "m": [(31, 30, 28)]},
    "peacock_chair": {"w": [(173, 128, 76), (155, 105, 56)], "f": [(201, 186, 162, .3, .46), (186, 167, 142, .3, .46)]},
    "gaming_chair": {"f": [(130, 83, 182), (101, 66, 139)], "p": [(225, 216, 226), (179, 161, 190)], "-": [(30, 25, 30), (45, 36, 53)]},
    "shell_chair": {"f": [(209, 140, 143), (175, 102, 107)], "m": [(226, 180, 99, 0, .13)]},
    "orange_sofa": {"f": [(150, 63, 26), (109, 42, 15), (171, 85, 42)], "-": [(59, 36, 22)]},
    "terrace_sofa": {"f": [(113, 104, 97), (88, 78, 70, .3, .9)], "-": [(35, 33, 31), (128, 64, 38)]},
    "sun_lounger": {"w": [(149, 84, 41), (95, 51, 24)], "f": [(230, 207, 166), (194, 157, 114, .4, 2)]},
    "ball_chair": {"p": [(250, 245, 239)], "f": [(180, 110, 25), (197, 154, 96)]},
    "egg_chair": {"m": [(33, 34, 36), (64, 65, 62)], "f": [(214, 199, 173), (185, 172, 151), (151, 143, 127)]},
    "hammock": {"f": [(208, 182, 150), (200, 172, 139)], "w": [(155, 107, 67), (93, 55, 31)]},
    "bed_platform": {"w": [(140, 81, 46), (153, 102, 65)], "f": [(32, 62, 32)], "p": [(219, 204, 177), (172, 154, 122)], "-": [(150, 62, 30, .55, .9)]},
    "glam_bed": {"f": [(148, 74, 71), (120, 62, 58), (165, 123, 117)], "p": [(223, 214, 204), (196, 179, 168)], "-": [(52, 38, 32)]},
    "cafe_table": {"m": [(42, 35, 23), (13, 11, 9)], "p": [(205, 204, 197)], "-": [(92, 69, 33, .68, .76)]},
    "vanity": {"p": [(220, 203, 173)], "m": [(216, 186, 115)], "-": [(45, 43, 36), (171, 162, 151, .82, 2), (106, 93, 80)]},
    "lounge_table": {"p": [(212, 196, 181, .3, .42), (184, 165, 150, .3, .42)], "m": [(33, 31, 39), (19, 18, 23)], "-": [(99, 93, 83, .42, 1), (138, 64, 51)]},
    "record_console": {"w": [(106, 59, 38), (122, 74, 51)], "-": [(183, 169, 157), (34, 30, 26), (144, 127, 113)]},
    "bookshelf": {"w": [(161, 119, 76), (142, 100, 60)], "m": [(52, 44, 34)], "-": [(115, 107, 87), (180, 165, 145), (90, 85, 80)]},
    "ladder_shelf": {"w": [(123, 83, 55), (145, 112, 79)], "m": [(48, 44, 36)], "-": [(90, 85, 40), (195, 174, 141), (171, 147, 114)]},
    "clothes_rail": {"w": [(142, 90, 61, 0, .5)], "m": [(48, 46, 41, .1, 3)], "-": [(90, 104, 111), (201, 186, 163), (210, 88, 63), (29, 27, 24, .7, 1.7)]},
    "fireplace": {"p": [(224, 224, 222)], "w": [(125, 96, 68, 1.0, 1.3), (90, 68, 50, 1.0, 1.3)], "-": [(39, 35, 29), (94, 92, 90), (125, 96, 68, 0, .9)]},
    "bar_counter": {"w": [(185, 135, 89), (162, 112, 71)], "p": [(200, 201, 194)], "-": [(63, 67, 49), (243, 220, 135), (43, 56, 45)]},
    "mannequin": {"f": [(193, 154, 116, .55, 1.6), (108, 69, 40, .55, 1.4), (139, 105, 75, .55, 1.4)], "-": [(11, 8, 7), (229, 216, 187), (139, 105, 75, 0, .3)]},
    "drum_kit": {"p": [(120, 8, 13), (127, 83, 80)], "-": [(216, 193, 162), (212, 194, 182), (165, 147, 141), (59, 52, 49)]},
    "piano": {"w": [(63, 26, 7), (80, 35, 13)], "-": [(248, 247, 246), (223, 188, 123), (133, 110, 86)]},
    "parasol": {"f": [(217, 96, 72)], "w": [(84, 55, 32), (126, 84, 50)], "-": [(235, 224, 207), (170, 161, 151, 0, .3)]},
    "cocktail_bar": {"w": [(89, 56, 38), (115, 77, 51)], "-": [(25, 24, 31), (24, 15, 24), (45, 27, 31, .1, .95), (199, 135, 90)]},
    "scooter": {"p": [(224, 210, 179), (186, 176, 153)], "f": [(150, 95, 55)], "-": [(36, 34, 31), (135, 131, 123), (200, 199, 196)]},
    "fridge": {"p": [(103, 205, 174), (54, 127, 107)], "-": [(16, 27, 23), (191, 199, 196)]},
    "stove": {"p": [(224, 209, 171), (214, 197, 154)], "m": [(207, 176, 85)], "-": [(205, 200, 187, .62, 1), (36, 35, 32), (147, 145, 139)]},
    "bathtub": {"p": [(222, 207, 188), (230, 216, 198)], "m": [(204, 161, 81)]},
    "washstand": {"w": [(147, 93, 42), (159, 105, 52)], "m": [(205, 165, 100)], "-": [(221, 220, 217)]},
    "guitar": {}, "gaming_desk": {},
    "nordic_sofa": {"f": [(154, 155, 157), (140, 141, 143), (127, 127, 127)], "w": [(178, 122, 76), (187, 131, 84)], "-": [(151, 123, 99)]},
    "wood_stove": {"m": [(54, 55, 55), (42, 43, 43)], "-": [(94, 76, 59), (120, 95, 71), (151, 120, 91)]},
    "garden_bench": {"w": [(148, 61, 19), (165, 71, 27), (185, 89, 40)], "f": [(113, 110, 53)], "p": [(225, 204, 172), (200, 176, 143)]},
    "easel": {"w": [(152, 90, 52, 0, .74), (169, 106, 62, 0, .74), (169, 106, 62, 1.42, 1.8)], "-": [(155, 138, 109), (78, 57, 39), (95, 89, 85), (152, 90, 52, .74, 1.42)]},
    "raised_bed": {"w": [(138, 94, 60), (151, 106, 70), (166, 121, 83), (122, 80, 49)], "-": [(22, 16, 14)]},
    "buffet": {"f": [(207, 188, 149, 0, .885)], "-": [(207, 188, 149, .885, 2), (227, 223, 211), (164, 132, 93, .885, 2), (217, 154, 43), (163, 56, 30), (87, 32, 37)]},
    "sewing_table": {"w": [(155, 109, 65), (113, 74, 44)], "p": [(203, 193, 173)], "-": [(31, 31, 30), (18, 44, 115), (39, 106, 194)]},
    "workbench": {"w": [(166, 113, 60, 0, 1.16), (181, 127, 70, 0, 1.16), (200, 149, 89, 0, 1.16), (146, 96, 48, 0, 1.16)], "p": [(38, 49, 37)], "-": [(92, 79, 58), (181, 127, 70, 1.16, 2)]},
    "barbecue": {"p": [(45, 67, 46, .4, 1.2), (34, 48, 34, .4, 1.2)], "-": [(34, 48, 34, 0, .4), (119, 90, 68), (197, 194, 191), (147, 138, 130), (227, 154, 19)]},
    "punching_bag": {"f": [(164, 99, 57), (154, 88, 47), (174, 111, 69), (141, 75, 37), (117, 57, 24)], "-": [(31, 31, 29)]},
    "yoga_set": {"f": [(136, 77, 42)], "p": [(77, 78, 77), (93, 94, 92)], "-": [(206, 193, 168), (161, 119, 76)]},
    "rocking_chair": {"w": [(188, 132, 80), (180, 123, 73), (195, 142, 89)], "f": [(217, 180, 131, .42, .95), (226, 192, 145, .42, .95), (204, 163, 113, .42, .95)]},
    "dumbbell_rack": {"w": [(198, 143, 90)], "p": [(110, 128, 92)], "-": [(42, 41, 38), (153, 155, 153), (142, 101, 64)]},
    "potting_bench": {"w": [(88, 90, 67), (104, 105, 81)], "-": [(108, 163, 16), (187, 84, 36), (152, 124, 81), (44, 33, 14)]},
    "gramophone": {"w": [(92, 36, 16), (109, 45, 22)], "m": [(203, 171, 81), (180, 153, 74)], "-": [(29, 24, 18), (112, 91, 64)]},
    "roses": {"f": [(83, 15, 25), (105, 16, 35)], "p": [(240, 214, 182), (224, 197, 168)], "-": [(79, 86, 29)]},
    "candelabra": {"m": [(196, 155, 77), (181, 139, 68), (125, 89, 45)], "-": [(222, 207, 179), (185, 166, 131), (255, 253, 240)]},
    "champagne": {"m": [(210, 164, 67), (146, 101, 31)], "-": [(57, 24, 9), (159, 156, 148), (122, 120, 114), (24, 37, 9)]},
    "fiddle_leaf": {"p": [(211, 210, 209, 0, .35)], "-": [(56, 81, 35), (46, 68, 29), (45, 49, 30), (62, 64, 40)]},
}
SOFA = {"f": [(1, 1, 1)]}
# Atlas tiles of tools/build_home_surfaces.py. Linen counts as fabric only where a
# piece has no other (alpha says how light, half red says linen).
TILES = {"oak": "w", "walnut": "w", "linen": "l", "charcoal": "f", "sage": "f", "rust": "f", "leather": "f", "navy": "f", "black": "m", "brass": "m", "steel": "m", "white": "p", "ceramic": "p", "marble": "p", "travertine": "p", "terracotta": "p"}
CHANNEL = {"f": (255, 0, 0), "l": (128, 0, 0), "w": (0, 255, 0), "m": (0, 0, 255), "p": (0, 0, 0)}

def glb(path):
    d = path.read_bytes(); n = struct.unpack_from("<I", d, 12)[0]; j = json.loads(d[20:20 + n]); b = d[28 + n:]
    kinds = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}; wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = kinds[a["componentType"]]; k = wide[a["type"]]; at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride") or k * t().nbytes
        return np.stack([np.frombuffer(b, t, a["count"], at + c * t().nbytes) if step == t().nbytes else np.ndarray((a["count"],), t, b, at + c * t().nbytes, (step,)) for c in range(k)], 1)
    p = j["meshes"][0]["primitives"][0]
    return j, p, read
def light(rgb):  # linear lightness, as in dye.gdshader
    x = (np.asarray(rgb, float) / 255) ** 2.2; return x @ np.array([.3, .55, .15])
def lab(rgb):
    x = (np.asarray(rgb, float) / 255) ** 2.2; m = np.array([[.4124, .3576, .1805], [.2126, .7152, .0722], [.0193, .1192, .9505]]); q = np.cbrt(np.clip(x @ m.T / (.9505, 1, 1.089), 1e-4, None))
    return np.stack([(116 * q[..., 1] - 16) * .55, 500 * (q[..., 0] - q[..., 1]), 200 * (q[..., 1] - q[..., 2])], -1)

def props(name, table, path=None, colour=None):
    j, p, read = glb(path or ASSETS / f"props/{name}.glb"); at = path.parent if path else ASSETS / "props"
    v, uv, f = read(p["attributes"]["POSITION"]), read(p["attributes"]["TEXCOORD_0"]), read(p["indices"]).reshape(-1, 3)
    if colour is None:
        m = j["materials"][p.get("material", 0)]["pbrMetallicRoughness"]; colour = at / j["images"][j["textures"][m["baseColorTexture"]["index"]]["source"]]["uri"]
    a = np.asarray(Image.open(colour).convert("RGB").resize((S, S), Image.BOX)).astype(float)
    ids = Image.new("I", (S, S)); draw = ImageDraw.Draw(ids)
    for i, t in enumerate(f): draw.polygon([tuple(q) for q in (uv[t] % 1.0001) * S], fill=i + 1)
    ids = np.asarray(ids); on = ids > 0; high = np.zeros((S, S)); high[on] = v[f, 1].mean(1)[ids[on] - 1]
    parts = [(part, c) for part, list_ in table.items() for c in list_]; seen = lab(a); cost = []
    for part, c in parts:
        d = np.linalg.norm(seen - lab(c[:3]), axis=-1)
        if len(c) > 3: d = d + 400 * ((high < c[3]) | (high > c[4]))
        cost.append(d)
    kinds = sorted(table); best = np.argmin(cost, 0); part_of = np.array([kinds.index(part) for part, _ in parts])[best]
    # The commonest part around a point wins, so that no speckles are left.
    near = np.stack([ndimage.gaussian_filter(((part_of == k) & on).astype(float), 1.6) for k in range(len(kinds))]); part_of = near.argmax(0)
    spread = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True); part_of = part_of[tuple(spread)]
    out = np.zeros((S, S, 4), np.uint8); used = ""
    for k, part in enumerate(kinds):
        here = part_of == k
        if part == "-" or not (here & on).any(): continue
        out[here, :3] = CHANNEL[part]; out[here, 3] = max(4, round(255 * float(np.median(light(a)[here & on])) ** (1 / 2.2))); used += part
    Image.fromarray(out).save(at / f"{name}_mask.png", optimize=True); return used

def atlas():
    tiles = json.loads(Path(__file__).with_name("home_atlas.json").read_text()); n = 512; out = np.zeros((n, n, 4), np.uint8)
    a = np.asarray(Image.open(ASSETS / "home/atlas.jpg").convert("RGB").resize((n, n), Image.BOX))
    for tile, part in TILES.items():
        u, w, tw, th = tiles[tile][:4]; box = (slice(int(w * n) - 1, int((w + th) * n) + 2), slice(max(0, int(u * n) - 1), int((u + tw) * n) + 2))
        out[box][..., :3] = CHANNEL[part]; out[box][..., 3] = max(4, round(255 * float(np.mean(light(a[box]))) ** (1 / 2.2)))
    Image.fromarray(out).save(ASSETS / "home/atlas_mask.png", optimize=True); found = {}
    for path in sorted((ASSETS / "home").glob("*.glb")):
        _, p, read = glb(path); uv = read(p["attributes"]["TEXCOORD_0"]); f = read(p["indices"]).reshape(-1, 3); v = read(p["attributes"]["POSITION"]); mid = uv[f].mean(1); area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1); used = {}
        for tile, part in TILES.items():
            u, w, tw, th = tiles[tile][:4]; here = (mid[:, 0] > u) & (mid[:, 0] < u + tw) & (mid[:, 1] > w) & (mid[:, 1] < w + th)
            if area[here].sum() > area.sum() * .015: used[part] = used.get(part, 0) + area[here].sum()
        if "f" in used and "l" in used: used.pop("l")          # linen beside another cloth keeps its colour
        found["home/" + path.stem] = "".join(sorted(used))
    return found

if __name__ == "__main__":
    found = atlas(); only = sys.argv[1:]
    for name, table in COLOURS.items():
        if table:
            found["props/" + name] = props(name, table)
            print(name, found["props/" + name])
    sofa = ASSETS / "furniture/cloud-sofa-mobile.glb"
    found["sofa"] = props("cloud-sofa-mobile", {"f": [(200, 190, 175)]}, sofa, sofa.with_name("cloud-sofa-mobile_afterhours-cloud-sofa-mobile_basecolor.jpg"))
    lines = "\n".join(f'\t"{k}":"{v}",' for k, v in sorted(found.items()) if v)
    (CLIENT / "world/paint_parts.gd").write_text("extends RefCounted\n## Written by tools/build_paint.py: what can take a colour on each model.\n## f fabric, l linen (as fabric), w wood, m metal, p paint and lacquer.\nconst PARTS := {\n" + lines + "\n}\n")
