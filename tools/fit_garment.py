#!/usr/bin/env python3
"""Fit a decoded Tripo garment to a Studio character and write a wearable GLB.

python tools/fit_garment.py <garment> <decoded.glb>
Steps: place it with the recipe below, push it off the body and off anything
worn beneath it, copy skin weights from the body, find which body faces it
covers, and save it on the character's own skeleton.
Needs: numpy scipy pillow trimesh rtree embreex
"""
import io, json, struct, sys
from pathlib import Path
import numpy as np, trimesh
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb

AVATARS, OUT = Path("client/assets/avatars"), Path("client/assets/garments")
# y0/sy place the hem and height; s is width; x shifts forward (+X is the front).
# reach: (garment armpit, body armpit, garment cuff, body cuff) along the arm.
RECIPES = {
    "wide_trousers": dict(slot="bottom", y0=.045, sy=.592, s=.66, x=-.010, gap=.004, flatten=.35, hide=lambda v: (v[:, 1] > .068) & (v[:, 1] < .615) & (abs(v[:, 2]) < .17)),
    "biker_jacket": dict(slot="top", y0=.583, sy=.80, s=.84, x=0.0, gap=.007, over=["wide_trousers"],
                         reach=(.125, .105, .499, .392), back_panel=True, rough=.42, under_hair=True,
                         hide=lambda v: (abs(v[:, 2]) > .112) & (abs(v[:, 2]) < .389) & (v[:, 1] > .70) | (v[:, 0] < -.005) & (v[:, 1] > .62) & (v[:, 1] < .835) & (abs(v[:, 2]) < .389))}

def load(path):
    g = Glb(path); p = g.j["meshes"][0]["primitives"][0]; a = p["attributes"]
    out = dict(v=g.acc(a["POSITION"]).astype(float), n=g.acc(a["NORMAL"]).astype(float), uv=g.acc(a["TEXCOORD_0"]).astype(float), f=g.acc(p["indices"]).reshape(-1, 3).astype(int), g=g)
    if "JOINTS_0" in a: out |= dict(j=g.acc(a["JOINTS_0"]).astype(int), w=g.acc(a["WEIGHTS_0"]).astype(float))
    m = g.j["materials"][0]; tex = lambda t: g.img(g.j["textures"][t["index"]]["source"])
    out["base"], out["rm"], out["nm"] = tex(m["pbrMetallicRoughness"]["baseColorTexture"]), tex(m["pbrMetallicRoughness"]["metallicRoughnessTexture"]), tex(m["normalTexture"])
    return out

def sample(img, uv):
    a = np.asarray(img); h, w = a.shape[:2]
    return a[np.clip((uv[:, 1] % 1 * h).astype(int), 0, h - 1), np.clip((uv[:, 0] % 1 * w).astype(int), 0, w - 1)].astype(float)

def plain_patch(img, uv, f, target, size=90):
    """Centre (in UV) of the calmest square of material inside the atlas."""
    from PIL import ImageDraw
    a = np.asarray(img.convert("L")).astype(float); h, w = a.shape
    used = Image.new("L", (w, h)); d = ImageDraw.Draw(used)
    for t in uv[f] * [w, h]: d.polygon([tuple(q) for q in t], fill=255)
    used = np.asarray(used); best = (1e9, None)
    for y in range(0, h - size, 16):
        for x in range(0, w - size, 16):
            if used[y:y + size, x:x + size].min() > 0:
                q = a[y:y + size, x:x + size]; s = abs(q.mean() - target) + abs(q.std() - 7) * .7
                if s < best[0]: best = (s, ((x + size / 2) / w, (y + size / 2) / h))
    if best[1] is None: raise SystemExit("No plain patch in the atlas")
    return best[1], size * .8 / w

def add_back_panel(q):
    """Close a missing upper back with a smooth sheet through its rim."""
    v, f = q["v"], q["f"]; mesh = trimesh.Trimesh(v, f, process=False)
    lo, hi = v.min(0), v.max(0); ys = np.linspace(lo[1] + .04, hi[1] - .055, 26); zs = np.linspace(-.13, .13, 30)
    Z, Y = np.meshgrid(zs, ys); o = np.column_stack([np.full(Z.size, lo[0] - .1), Y.ravel(), Z.ravel()])
    loc, ray, _ = mesh.ray.intersects_location(o, np.tile([1., 0, 0], (len(o), 1)), multiple_hits=False)
    x = np.full(len(o), np.nan); x[ray] = loc[:, 0]
    solid = x < -.035
    keep = solid & (np.abs(o[:, 2]) < .115)
    fit = RBFInterpolator(o[keep][:, 1:], x[keep], smoothing=.002, kernel="thin_plate_spline")
    hole = (~solid).reshape(Z.shape)
    from scipy.ndimage import binary_dilation, label
    lab, n = label(hole); sizes = [(lab == i).sum() for i in range(1, n + 1)]
    hole = binary_dilation(lab == 1 + int(np.argmax(sizes)), iterations=2)
    # Only the gap itself: cells with jacket on both sides, below the collar.
    left = np.maximum.accumulate(~(~solid).reshape(Z.shape), 1); right = np.maximum.accumulate(~(~solid).reshape(Z.shape)[:, ::-1], 1)[:, ::-1]
    hole &= binary_dilation(left & right & (Y < hi[1] - .075), iterations=1)
    px = fit(o[:, 1:]) + .004
    idx = np.arange(Z.size).reshape(Z.shape); faces = []
    for r in range(Z.shape[0] - 1):
        for c in range(Z.shape[1] - 1):
            if hole[r:r + 2, c:c + 2].all():
                a, b, d, e = idx[r, c], idx[r, c + 1], idx[r + 1, c], idx[r + 1, c + 1]
                faces += [[a, d, b], [b, d, e]]
    faces = np.array(faces); used = np.unique(faces); remap = np.full(Z.size, -1); remap[used] = np.arange(len(used)) + len(v)
    pv = np.column_stack([px, o[:, 1], o[:, 2]])[used]
    pm = trimesh.Trimesh(np.column_stack([px, o[:, 1], o[:, 2]]), faces, process=False)
    if pm.face_normals[:, 0].mean() > 0: faces = faces[:, ::-1]
    n = trimesh.Trimesh(np.column_stack([px, o[:, 1], o[:, 2]]), faces, process=False).vertex_normals[used]
    back = (q["n"][:len(v), 0] < -.7) & (v[:, 0] < -.05)
    (cu, cv), span = plain_patch(q["base"], q["uv"], q["f"], np.median(sample(q["base"], q["uv"][:len(v)])[back].mean(1)))
    c = pv[:, 1:] - pv[:, 1:].mean(0); c = c / np.abs(c).max() * span / 2
    q["v"], q["n"] = np.vstack([v, pv]), np.vstack([q["n"], n])
    q["uv"] = np.vstack([q["uv"], np.column_stack([cu + c[:, 1], cv - c[:, 0]])])
    q["f"] = np.vstack([f, remap[faces]])
    print("  back panel:", len(faces), "triangles")

def place(q, r):
    v = q["v"].copy(); z = np.abs(v[:, 2]); s = r["s"]
    out = np.column_stack([v[:, 0] * s + r["x"], v[:, 1] * r["sy"] + r["y0"], v[:, 2] * s])
    if "reach" in r:
        ga, ba, gc, bc = r["reach"]
        out[:, 2] = np.sign(v[:, 2]) * np.interp(z, [0, ga, gc], [0, ba, bc])
    q["v"] = out

def push_out(q, solid, gap, rounds=40):
    """Move the cloth outside the body; nearby cloth, lining included, follows."""
    v = q["v"]; welded, inv = np.unique(v.round(5), axis=0, return_inverse=True); inv = inv.ravel()
    sm = solid.vertex_normals
    for k in range(rounds):
        p, _, t = trimesh.proximity.closest_point(solid, welded)
        bary = trimesh.triangles.points_to_barycentric(solid.triangles[t], p)
        n = np.einsum("ij,ijk->ik", np.nan_to_num(bary, nan=1 / 3), sm[solid.faces[t]]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        d = np.einsum("ij,ij->i", welded - p, n); near = np.linalg.norm(welded - p, axis=1) < .06
        need = np.where((d < gap) & near, gap - d, 0)
        if (need > .0008).sum() == 0: break
        tree = cKDTree(welded); dist, idx = tree.query(welded, 24)
        w = np.exp(-(dist / .012) ** 2); mv = need[:, None] * n
        soft = (w[..., None] * mv[idx]).sum(1) / w.sum(1, keepdims=True)
        welded = welded + np.where((need > 0)[:, None], np.maximum(.75, 0) * mv, soft)
    q["v"] = welded[inv]; print("  push rounds", k + 1, "still inside", int((need > .002).sum()))

def tuck_under(q, hair, depth=.013):
    """Long hair is one skin with the back; the cloth goes just inside it."""
    v = q["v"]; back = np.flatnonzero((v[:, 0] < -.02) & (np.abs(v[:, 2]) < .12) & (v[:, 1] < .835))
    o = v[back].copy(); o[:, 0] = -.3
    loc, ray, _ = hair.ray.intersects_location(o, np.tile([1., 0, 0], (len(o), 1)), multiple_hits=False)
    need = np.zeros(len(v)); need[back[ray]] = np.maximum(0, loc[:, 0] + depth - v[back[ray], 0])
    need = np.minimum(need, .05); dist, idx = cKDTree(v).query(v, 40); w = np.exp(-(dist / .014) ** 2)
    soft = (w * need[idx]).sum(1) / w.sum(1); v[:, 0] += np.maximum(need, soft)
    print("  tucked", int((need > 0).sum()))

def flatten(img, amount):
    """Remove baked light and colour casts from a one-colour cloth."""
    a = np.asarray(img).astype(float); lum = a.mean(2); on = lum > 25; mid = np.median(a[on], 0)
    k = (np.maximum(lum, 1) / mid.mean()) ** amount
    a[on] = np.clip(mid * k[on][:, None], 0, 255); return Image.fromarray(a.astype(np.uint8))

def weights(q, body, faces, joints):
    mesh = trimesh.Trimesh(body["v"], body["f"][faces], process=False)
    W = np.zeros((len(body["v"]), joints)); np.add.at(W, (np.arange(len(W))[:, None], body["j"]), body["w"])
    p, _, t = trimesh.proximity.closest_point(mesh, q["v"])
    bary = np.clip(np.nan_to_num(trimesh.triangles.points_to_barycentric(mesh.triangles[t], p), nan=1 / 3), 0, 1)
    G = np.einsum("ij,ijk->ik", bary, W[mesh.faces[t]])
    dist, idx = cKDTree(q["v"]).query(q["v"], 32); same = np.sign(q["v"][idx][..., 2]) == np.sign(q["v"][:, None, 2])
    leg = q["v"][:, 1:2] < .44  # never blend one trouser leg into the other
    w = np.exp(-(dist / .02) ** 2) * np.where(leg, same, True)
    for _ in range(3): G = (w[..., None] * G[idx]).sum(1) / w.sum(1, keepdims=True)
    j = np.argsort(-G, 1)[:, :4]; g = np.take_along_axis(G, j, 1)
    q["j"], q["w"] = j, g / g.sum(1, keepdims=True)

def covered(body, q, limit=.075):
    """Body faces with cloth in front of every corner and the centre."""
    cloth = trimesh.Trimesh(q["v"], q["f"], process=False); m = trimesh.Trimesh(body["v"], body["f"], process=False)
    hit = np.ones(len(m.faces), bool); n = m.face_normals
    for b in ([1/3, 1/3, 1/3], [.9, .05, .05], [.05, .9, .05], [.05, .05, .9]):
        o = np.einsum("j,ijk->ik", np.array(b), m.triangles) + n * .0005
        loc, ray, _ = cloth.ray.intersects_location(o, n, multiple_hits=False)
        ok = np.zeros(len(o), bool); ok[ray] = np.linalg.norm(loc - o[ray], axis=1) < limit; hit &= ok
    return hit

def save(q, body, path):
    g = body["g"]; j = json.loads(json.dumps(g.j)); j.pop("animations", None)
    blobs, views, acc = [], [], []
    def put(data, target=None):
        blobs.append(data + b"\0" * (-len(data) % 4)); views.append(dict(buffer=0, byteOffset=sum(map(len, blobs[:-1])), byteLength=len(data), **({"target": target} if target else {}))); return len(views) - 1
    def arr(a, ct, ty, target=None, mm=False):
        d = dict(bufferView=put(a.tobytes(), target), componentType=ct, count=len(a), type=ty)
        if mm: d |= dict(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(d); return len(acc) - 1
    f32 = lambda a: np.ascontiguousarray(a, np.float32)
    at = dict(POSITION=arr(f32(q["v"]), 5126, "VEC3", 34962, True), NORMAL=arr(f32(q["n"]), 5126, "VEC3", 34962), TEXCOORD_0=arr(f32(q["uv"]), 5126, "VEC2", 34962),
              JOINTS_0=arr(np.ascontiguousarray(q["j"], np.uint8), 5121, "VEC4", 34962), WEIGHTS_0=arr(f32(q["w"]), 5126, "VEC4", 34962))
    ind = arr(q["f"].astype(np.uint16).ravel(), 5123, "SCALAR", 34963)
    ibm = arr(f32(g.acc(j["skins"][0]["inverseBindMatrices"])), 5126, "MAT4")
    images = []
    for name, img in (("basecolor", q["base"]), ("normal", q["nm"]), ("rm", q["rm"])):
        b = io.BytesIO(); img.save(b, "JPEG", quality=91); images.append(dict(name=name, mimeType="image/jpeg", bufferView=put(b.getvalue())))
    j["skins"][0]["inverseBindMatrices"] = ibm
    j |= dict(accessors=acc, bufferViews=views, images=images, samplers=[{}], textures=[dict(source=i, sampler=0) for i in range(3)],
              materials=[dict(name=path.stem, doubleSided=True, normalTexture=dict(index=1), pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicRoughnessTexture=dict(index=2)))],
              meshes=[dict(name=path.stem, primitives=[dict(attributes=at, indices=ind, material=0)])], buffers=[dict(byteLength=sum(map(len, blobs)))])
    for k in ("extensionsUsed", "extensionsRequired"): j.pop(k, None)
    for n in j["nodes"]:
        if "mesh" in n: n["name"] = path.stem
    head = json.dumps(j, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4); body_ = b"".join(blobs)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body_)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(body_), b"BIN\0") + body_)

def main(name, source, who="female"):
    r = RECIPES[name]; body = load(AVATARS / f"{who}-avatar-mobile.glb"); q = load(source); print(name)
    if r.get("back_panel"): add_back_panel(q)
    place(q, r)
    col = sample(body["base"], body["uv"]); v = body["v"]
    hair = (col.sum(1) < 200) & (v[:, 1] > .655)
    faces = ~hair[body["f"]].any(1)
    solid = trimesh.Trimesh(v, body["f"][faces], process=True)
    for under in r.get("over", []):
        u = load(OUT / f"{who}_{under}.glb"); lift = trimesh.Trimesh(u["v"], u["f"], process=False); lift.vertices = lift.vertices + lift.vertex_normals * .012
        solid = trimesh.util.concatenate([solid, lift])
    push_out(q, solid, r["gap"])
    if r.get("under_hair"): tuck_under(q, trimesh.Trimesh(v, body["f"][hair[body["f"]].all(1)], process=False))
    if "flatten" in r: q["base"] = flatten(q["base"], r["flatten"])
    m = trimesh.Trimesh(q["v"], q["f"], process=False); fixed = m.vertex_normals
    flip = np.einsum("ij,ij->i", fixed, q["n"]) < 0; q["n"] = np.where(flip[:, None], q["n"], fixed)
    weights(q, body, faces, len(body["g"].j["skins"][0]["joints"]))
    hide = (covered(body, q) | r["hide"](v)[body["f"]].all(1)) & faces
    rm = np.asarray(q["rm"]).copy(); lo = int(255 * r.get("rough", .7)); rm[..., 1] = np.maximum(rm[..., 1], lo); q["rm"] = Image.fromarray(rm)
    OUT.mkdir(parents=True, exist_ok=True); save(q, body, OUT / f"{who}_{name}.glb")
    # The game drops a body triangle when its centre falls on a white pixel here.
    from PIL import ImageDraw
    mask = Image.new("L", (2048, 2048)); d = ImageDraw.Draw(mask)
    for t in (body["uv"] % 1)[body["f"][hide]] * 2048: d.polygon([tuple(x) for x in t], fill=255)
    # Slivers can spill onto a neighbouring island: settle every centre pixel.
    c = ((body["uv"] % 1)[body["f"]].mean(1) * 2048).astype(int).clip(0, 2047); px = np.asarray(mask).copy()
    px[c[hide][:, 1], c[hide][:, 0]] = 255; px[c[~hide][:, 1], c[~hide][:, 0]] = 0; mask = Image.fromarray(px)
    got = px[c[:, 1], c[:, 0]] > 0; print("  mask mismatches", int((got != hide).sum()))
    mask.save(OUT / f"{who}_{name}_mask.png")
    print("  triangles", len(q["f"]), "body faces hidden", int(hide.sum()))

if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
