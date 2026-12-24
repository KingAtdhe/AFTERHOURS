#!/usr/bin/env python3
"""A skeleton for the animals: python tools/rig_pets.py <folder of dec_*.glb> [name ...]

The generated animals stand a little crooked, each in its own way. This puts a skeleton
into them, straightens them into an even stand and writes client/assets/pets/<name>.glb:
one mesh, one material, 25 bones whose rest has no rotation, so that client/world/pet_body.gd
can move all of them with the same arithmetic. Weights are the heat that every bone gives
to the skin around it (Baran and Popovic 2007). Shapes, UVs and pictures stay as they came.
"""
import json, struct, sys
from pathlib import Path
import numpy as np, scipy.sparse as sp
from scipy.sparse.linalg import splu
sys.path.insert(0, str(Path(__file__).parent)); from build_paint import glb

OUT = Path(__file__).resolve().parent.parent / "client/assets/pets"
SPINE = ["hips", "spine", "waist", "chest", "neck", "head", "nose"]; TAIL = ["tail1", "tail2", "tail3", "tail4", "tailtip"]
LEG = ["upper", "lower", "foot", "toe"]
# turn: degrees to face +Z; size: metres for one unit of the model; joints as they are in the model, left is +X.
PETS = {
    "cat": dict(turn=0, size=.50, spine=[(-.09, .47, -.20), (-.06, .47, -.05), (-.03, .46, .08), (0, .46, .18), (.03, .50, .25), (.08, .55, .31), (.24, .535, .39)],
        eyes=[(.183, .580, .433), (.208, .580, .349)], iris=.0165, coat=lambda c: 1 - np.clip((c.mean(-1) - 178) / 34, 0, 1), skin=(150, 146, 146),
        tail=[(-.07, .52, -.26), (-.08, .62, -.31), (-.06, .71, -.36), (-.04, .79, -.41), (-.02, .87, -.47)],
        fl=[(.07, .40, .22), (.08, .25, .22), (.095, .09, .25), (.12, .02, .31)], fr=[(-.06, .40, .27), (-.06, .25, .29), (-.045, .09, .32), (-.03, .02, .38)],
        hl=[(-.02, .42, -.17), (.01, .26, -.14), (0, .13, -.28), (.02, .02, -.21)], hr=[(-.16, .42, -.15), (-.19, .26, -.06), (-.20, .14, -.20), (-.20, .02, -.07)]),
    "dog": dict(turn=-90, size=.80, spine=[(.02, .55, -.28), (0, .55, -.12), (-.04, .53, .04), (-.07, .52, .17), (-.07, .58, .27), (0, .68, .36), (.10, .60, .49)],
        eyes=[(.009, .660, .447), (.077, .660, .396)], iris=.021, coat=lambda c: np.clip((c[..., 0] - c[..., 2] - 45) / 30, 0, 1), skin=(196, 128, 66), smooth=(-.03, .43, -.17, .085),
        tail=[(.05, .60, -.37), (.10, .62, -.43), (.14, .68, -.48), (.165, .75, -.46), (.17, .83, -.44)],
        fl=[(.01, .44, .20), (.01, .30, .19), (.01, .10, .205), (.02, .02, .28)], fr=[(-.155, .44, .20), (-.16, .30, .20), (-.16, .10, .21), (-.16, .02, .29)],
        hl=[(.09, .50, -.27), (.12, .33, -.24), (.145, .19, -.40), (.16, .02, -.29)], hr=[(-.06, .50, -.30), (-.08, .33, -.28), (-.06, .19, -.44), (-.09, .02, -.33)]),
    # Came upright, the way ferrets look around; "stand" lays it down on all fours.
    "ferret": dict(turn=-90, size=.44, heat=5.0, spine=[(.07, .22, -.05), (.07, .36, -.02), (.07, .50, 0), (.07, .64, .01), (.07, .77, .02), (.07, .89, .07), (.076, .875, .215)],
        eyes=[(.118, .913, .172), (.034, .912, .172)], iris=.015, coat=lambda c: np.ones(c.shape[:2]), skin=(120, 98, 84),
        tail=[(.04, .17, -.10), (-.01, .11, -.14), (-.07, .06, -.17), (-.13, .04, -.19), (-.19, .03, -.20)],
        fl=[(.145, .76, .02), (.15, .66, .08), (.13, .59, .125), (.12, .555, .14)], fr=[(-.005, .76, .02), (-.01, .66, .08), (.01, .59, .125), (.02, .555, .14)],
        hl=[(.12, .22, -.02), (.14, .14, .04), (.145, .05, 0), (.165, .015, .09)], hr=[(.02, .22, -.02), (0, .14, .04), (-.01, .05, 0), (-.03, .015, .09)],
        stand={"hips": (0, .16, 1), "spine": (0, .10, 1), "waist": (0, .02, 1), "chest": (0, .10, 1), "neck": (0, .42, 1), "head": (0, -.12, 1), "tail1": (0, -.45, -1), "tail2": (0, -.35, -1), "tail3": (0, -.2, -1), "tail4": (0, -.1, -1)}
            | {f"f{s}_{b}": v for s in "lr" for b, v in (("upper", (0, -1, -.12)), ("lower", (0, -1, .10)), ("foot", (0, -.7, 1)))} | {f"h{s}_{b}": v for s in "lr" for b, v in (("upper", (0, -.8, .55)), ("lower", (0, -.85, -.6)), ("foot", (0, -.40, 1)))}),
    "rabbit": dict(turn=180, size=.40, spine=[(0, .28, -.28), (0, .33, -.14), (0, .34, 0), (0, .32, .13), (-.01, .38, .22), (-.03, .47, .30), (-.10, .42, .47)],
        eyes=[(-.112, .508, .352), (.022, .512, .406)], iris=.024, coat=lambda c: 1 - np.clip((c.mean(-1) - 165) / 40, 0, 1), skin=(120, 84, 58),
        tail=[(-.01, .09, -.33), (-.01, .105, -.38), (-.01, .12, -.42), (-.01, .14, -.46), (-.01, .16, -.495)],
        fl=[(.075, .25, .16), (.09, .15, .16), (.09, .06, .22), (.10, .02, .31)], fr=[(-.075, .25, .15), (-.09, .15, .15), (-.085, .06, .20), (-.09, .02, .30)],
        hl=[(.09, .27, -.20), (.15, .16, -.03), (.13, .045, -.23), (.13, .02, .01)], hr=[(-.09, .27, -.22), (-.15, .16, -.05), (-.13, .045, -.24), (-.13, .02, -.01)]),
    "tortoise": dict(turn=-90, size=.32, shell=True, spine=[(0, .25, -.28), (0, .25, -.12), (0, .25, 0), (0, .25, .18), (0, .29, .32), (0, .50, .385), (0, .53, .49)],
        eyes=[(.029, .543, .457), (-.037, .541, .459)], iris=.013, coat=None, skin=(150, 112, 66), tail=[(.02, .20, -.36), (.03, .15, -.40), (.03, .11, -.44), (.03, .07, -.47), (.03, .04, -.50)],
        fl=[(.14, .22, .24), (.17, .15, .27), (.18, .07, .30), (.19, .02, .34)], fr=[(-.14, .22, .24), (-.17, .15, .27), (-.18, .07, .30), (-.19, .02, .34)],
        hl=[(.15, .20, -.30), (.17, .14, -.33), (.19, .07, -.35), (.20, .02, -.31)], hr=[(-.15, .20, -.30), (-.17, .14, -.33), (-.19, .07, -.35), (-.20, .02, -.31)]),
}

def turned(v, degrees):
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees)); return np.column_stack([c * v[:, 0] + s * v[:, 2], v[:, 1], -s * v[:, 0] + c * v[:, 2]])
def between(a, b):
    """Rotation that brings direction a to direction b the shortest way."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v, c = np.cross(a, b), a @ b
    if c < -.9999: k = np.cross(a, (1, 0, 0)); k /= np.linalg.norm(k); return 2 * np.outer(k, k) - np.eye(3)
    m = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + m + m @ m / (1 + c)

def bones(p):
    """[(name, parent, joint, end)] in the model as it came."""
    rows = [(SPINE[i], SPINE[i - 1] if i else None, p["spine"][i], p["spine"][i + 1]) for i in range(6)]
    rows += [(TAIL[i], TAIL[i - 1] if i else "hips", p["tail"][i], p["tail"][i + 1]) for i in range(4)]
    for leg in ("fl", "fr", "hl", "hr"): rows += [(f"{leg}_{LEG[i]}", f"{leg}_{LEG[i - 1]}" if i else ("chest" if leg[0] == "f" else "hips"), p[leg][i], p[leg][i + 1]) for i in range(3)]
    return [(n, q, np.array(a, float), np.array(b, float)) for n, q, a, b in rows]

def even(p, rows):
    """Where every joint goes: straight spine, legs alike on both sides, all feet on the ground."""
    if "stand" in p: aim = {k: np.array(v, float) for k, v in p["stand"].items()}
    else:
        aim = {}
        for n, _, a, b in rows:
            d = b - a
            if n in SPINE or n in TAIL: aim[n] = np.array((0, d[1], np.hypot(d[0], d[2]) * (1 if n in SPINE else -1)))
        side = {n: b - a for n, _, a, b in rows}
        for k in "fh":
            for part in LEG[:3]:
                m = (side[f"{k}l_{part}"] + side[f"{k}r_{part}"] * (-1, 1, 1)) / 2; m[0] *= .3; aim[f"{k}l_{part}"], aim[f"{k}r_{part}"] = m, m * (-1, 1, 1)
    at, turn, place = {}, {}, {n: a for n, _, a, _ in rows}
    for n, q, a, b in rows:
        turn[n] = between(b - a, aim[n]) if n in aim else np.eye(3)
        if q is None: at[n] = np.array((0, a[1], a[2]))
        elif n.endswith("_upper"):
            k = n[:2]; other = k[0] + ("r" if k[1] == "l" else "l") + "_upper"; o = (place[n] - place[q] + (place[other] - place[q]) * (-1, 1, 1)) / 2
            wide = abs(place[n][0] - place[other][0]) / 2; o[0] = wide * (1 if k[1] == "l" else -1); at[n] = at[q] + (turn[q] @ (o * (0, 1, 1)) if "stand" in p else o * (0, 1, 1)) + (o[0], 0, 0)
        else: at[n] = at[q] + turn[q] @ (a - place[q]) * ((0, 1, 1) if n in SPINE or n in TAIL else 1)
    return at, turn

def heat(v, f, rows, force):
    _, first, weld = np.unique(np.round(v, 5), axis=0, return_index=True, return_inverse=True); weld = weld.ravel(); p = v[first]; t = weld[f]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; n = len(p)
    i, j, w = [], [], []
    for a, b, c in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        x, y = p[t[:, a]] - p[t[:, c]], p[t[:, b]] - p[t[:, c]]; cot = (x * y).sum(1) / (np.linalg.norm(np.cross(x, y), axis=1) + 1e-9); cot = np.clip(cot, .05, 8) / 2; i += [t[:, a], t[:, b]]; j += [t[:, b], t[:, a]]; w += [cot, cot]
    i, j, w = map(np.concatenate, (i, j, w)); W = sp.csr_matrix((w, (i, j)), (n, n)); L = sp.diags(np.asarray(W.sum(1)).ravel()) - W
    area = np.zeros(n); q = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1) / 6
    for k in range(3): np.add.at(area, t[:, k], q)
    area += area[area > 0].min(); dist = []
    for _, _, a, b in rows:
        d = b - a; s = np.clip(((p - a) @ d) / (d @ d), 0, 1); dist.append(np.linalg.norm(p - a - s[:, None] * d, axis=1))
    dist = np.array(dist); near = dist.argmin(0); H = area / np.maximum(dist.min(0), .01) ** 2 * force
    lu = splu((L + sp.diags(H)).tocsc()); out = np.stack([lu.solve(H * (near == k)) for k in range(len(rows))], 1); out = np.clip(out, 0, None)
    top = np.argsort(-out, 1)[:, :4]; w = np.take_along_axis(out, top, 1); w[w < .02] = 0; w /= w.sum(1, keepdims=True); return top[weld], w[weld]

def make(name, source):
    p = PETS[name]; path = source / f"dec_{name}.glb"; j, prim, read = glb(path); att = prim["attributes"]
    v, nor, uv = turned(read(att["POSITION"]).astype(float), p["turn"]), turned(read(att["NORMAL"]).astype(float), p["turn"]), read(att["TEXCOORD_0"]).astype(np.float32); f = read(prim["indices"]).reshape(-1, 3).astype(np.uint32)
    if "smooth" in p: # a quiet belly
        x, y, z, r = p["smooth"]; d = np.linalg.norm(v[:, [0, 2]] - (x, z), axis=1); low_ = (d < r) & (v[:, 1] < y); v[low_, 1] = y - (y - v[low_, 1]) * .12
    rows = bones(p); names = [r[0] for r in rows]; joint, weight = heat(v, f, rows, p.get("heat", 1.0)); at, turn = even(p, rows)
    if p.get("shell"): # nothing bends inside a shell
        trunk = np.isin(joint, [names.index(b) for b in ("hips", "spine", "waist", "chest")]); inside = (v[:, 1] > .10) & (np.abs(v[:, 2]) < .40) & ((v[:, 1] > .27) | ((np.abs(v[:, 0]) < .125) & (np.abs(v[:, 2]) < .31)) | ((weight * trunk).sum(1) > .35)) & ~((v[:, 2] > .28) & (np.abs(v[:, 0]) < .06)); joint[trunk] = names.index("waist"); joint[inside] = names.index("waist"); weight[inside] = (1, 0, 0, 0)
    picture(name, p, j, path, prim, v, uv, f)
    was = np.array([r[2] for r in rows]); now = np.array([at[n] for n in names]); rot = np.array([turn[n] for n in names]); new, nn = np.zeros_like(v), np.zeros_like(v)
    for k in range(4):
        b = joint[:, k]; new += weight[:, k, None] * (np.einsum("nij,nj->ni", rot[b], v - was[b]) + now[b]); nn += weight[:, k, None] * np.einsum("nij,nj->ni", rot[b], nor)
    low = np.percentile(new[:, 1], .3); new[:, 1] -= low; now[:, 1] -= low; new *= p["size"]; now *= p["size"]; nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
    # Ends without skin: nose, tip of the tail, toes.
    parents = [r[1] for r in rows]
    for i, n in enumerate(list(names)):
        if n in ("head", "tail4") or n.endswith("_foot"): names.append({"head": "nose", "tail4": "tailtip"}.get(n, n[:2] + "_toe")); parents.append(n); now = np.vstack([now, now[i] + rot[i] @ (rows[i][3] - rows[i][2]) * p["size"]])
    save(OUT / f"{name}.glb", name, j, path, prim, new, nn, uv, f, joint, weight, names, parents, now)
    print(name, len(f), "triangles, size", np.ptp(new, 0).round(3), "moved most", np.linalg.norm(new / p["size"] - v, axis=1).max().round(2))

def picture(name, p, j, path, prim, v, uv, f, S=512):
    """<name>_mask.png for pet.gdshader: red coat, blue eyes from lower to upper lid, alpha usual lightness."""
    import io
    from PIL import Image
    from scipy import ndimage
    d = path.read_bytes(); head = struct.unpack_from("<I", d, 12)[0]; raw = d[28 + head:]; t = j["materials"][prim.get("material", 0)]["pbrMetallicRoughness"]["baseColorTexture"]; i = j["images"][j["textures"][t["index"]]["source"]]; b = j["bufferViews"][i["bufferView"]]; o = b.get("byteOffset", 0)
    a = np.asarray(Image.open(io.BytesIO(raw[o:o + b["byteLength"]])).convert("RGB").resize((S, S), Image.BOX)).astype(float); pos = np.full((S, S, 3), np.nan)
    for t in f:
        q = (uv[t] % 1.0001) * S; lo = np.floor(q.min(0)).astype(int); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 1, S); xx, yy = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); A = np.array([[*q[:, 0]], [*q[:, 1]], [1, 1, 1]])
        if abs(np.linalg.det(A)) < 1e-9: continue
        w = np.linalg.solve(A, np.stack([xx.ravel() + .5, yy.ravel() + .5, np.ones(xx.size)])); k = (w > -.15).all(0); pos[yy.ravel()[k], xx.ravel()[k]] = w[:, k].T @ v[t]
    on = np.isfinite(pos[..., 0]); near = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True); pos = pos[tuple(near)]
    if p["coat"]: coat = p["coat"](a)
    else: coat = ((pos[..., 1] > .19) & (np.abs(pos[..., 2]) < .42) & ~((pos[..., 2] > .27) & (np.abs(pos[..., 0]) < .08))).astype(float)
    eye = np.zeros((S, S)); r = p["iris"]
    for c in p["eyes"]:
        d = np.linalg.norm(pos - c, axis=-1); k = d < r * 1.15; eye[k] = np.clip((pos[k][:, 1] - c[1] + r) / (2 * r), 0, 1) * .9 + .1
    around = ndimage.binary_dilation(eye > 0, iterations=2); coat = ndimage.gaussian_filter(np.where(around, 0, coat), .8); light_ = ((a / 255) ** 2.2) @ (.3, .55, .15); usual = np.median(light_[(coat > .6) & on]) ** (1 / 2.2)
    out = np.dstack([coat * 255, np.zeros((S, S)), eye * 255, np.full((S, S), usual * 255)]).round().astype(np.uint8); OUT.mkdir(parents=True, exist_ok=True); Image.fromarray(out).save(OUT / f"{name}_mask.png", optimize=True); print(name, "eyes", int((eye > 0).sum()), "coat", round(float((coat > .5)[on].mean()), 2))

def save(out, name, j, path, prim, v, n, uv, f, joint, weight, names, parents, at):
    blob, views, acc = b"", [], []
    def put(a, kind, comp, target=None, box=False):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4); views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes) | (dict(target=target) if target else {})); e = dict(bufferView=len(views) - 1, componentType=comp, count=len(a) if kind != "SCALAR" else a.size, type=kind)
        if box: e |= dict(min=a.min(0).tolist(), max=a.max(0).tolist())
        blob += a.tobytes(); acc.append(e); return len(acc) - 1
    at_ = dict(POSITION=put(v.astype(np.float32), "VEC3", 5126, 34962, True), NORMAL=put(n.astype(np.float32), "VEC3", 5126, 34962), TEXCOORD_0=put(uv, "VEC2", 5126, 34962), JOINTS_0=put(joint.astype(np.uint8), "VEC4", 5121, 34962), WEIGHTS_0=put(weight.astype(np.float32), "VEC4", 5126, 34962))
    idx = put(f.ravel().astype(np.uint16), "SCALAR", 5123, 34963); ibm = np.tile(np.eye(4, dtype=np.float32), (len(names), 1, 1)); ibm[:, 3, :3] = -at; ib = put(ibm.reshape(len(names), 16), "MAT4", 5126)
    d = path.read_bytes(); head = struct.unpack_from("<I", d, 12)[0]; raw = d[28 + head:]; mat = json.loads(json.dumps(j["materials"][prim.get("material", 0)])); images, textures = [], []
    def tex(ref):
        if not ref: return
        i = j["images"][j["textures"][ref["index"]]["source"]]; b = j["bufferViews"][i["bufferView"]]; o = b.get("byteOffset", 0); nonlocal blob
        blob += b"\0" * (-len(blob) % 4); part = raw[o:o + b["byteLength"]]; views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(part))); blob += part; label = ["basecolor", "rm", "normal"][len(images)] if len(images) < 3 else str(len(images)); images.append(dict(bufferView=len(views) - 1, mimeType=i["mimeType"], name=label)); textures.append(dict(source=len(images) - 1, sampler=0)); ref["index"] = len(textures) - 1
    pbr = mat["pbrMetallicRoughness"]; tex(pbr.get("baseColorTexture")); tex(pbr.get("metallicRoughnessTexture")); tex(mat.get("normalTexture")); mat.pop("emissiveTexture", None); pbr["metallicFactor"] = 0.0; pbr["roughnessFactor"] = 1.0; mat["name"] = name; mat["doubleSided"] = False; mat.pop("extensions", None)
    nodes = [dict(name=name.capitalize(), mesh=0, skin=0)] + [dict(name=n, translation=(at[i] - (at[names.index(q)] if q else 0)).tolist()) for i, (n, q) in enumerate(zip(names, parents))]
    for i, q in enumerate(parents):
        if q: nodes[1 + names.index(q)].setdefault("children", []).append(1 + i)
    doc = dict(asset=dict(version="2.0", generator="rig_pets.py"), scene=0, scenes=[dict(nodes=[0, 1])], nodes=nodes, meshes=[dict(name=name, primitives=[dict(attributes=at_, indices=idx, material=0)])], skins=[dict(joints=list(range(1, len(names) + 1)), inverseBindMatrices=ib, skeleton=1)],
        materials=[mat], textures=textures, images=images, samplers=[dict(magFilter=9729, minFilter=9987)], bufferViews=views, accessors=acc, buffers=[dict(byteLength=len(blob))])
    head = json.dumps(doc, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4); blob += b"\0" * (-len(blob) % 4); out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(blob)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(blob), b"BIN\0") + blob)

if __name__ == "__main__":
    for name in sys.argv[2:] or PETS: make(name, Path(sys.argv[1]))
