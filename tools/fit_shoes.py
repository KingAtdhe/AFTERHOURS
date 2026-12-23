#!/usr/bin/env python3
"""One generated shoe becomes a pair on the bare feet of people of one's own.

python tools/fit_shoes.py <name> [female male]   (folders: PEOPLE_SOURCE, CLOTHES_SOURCE)
SHOES: long, wide: size against the foot; tall: height of the original's top;
shaft: from this height the shoe follows the shin; inside: below this height the
foot is always hidden; top: above it nothing is; turn: quarter turns for an
original whose toe the tool finds on the wrong end. Afterwards: people_covers.py,
optimise_assets.py, import, build_covers.gd.
"""
import sys
from pathlib import Path
import bpy  # must come before numpy
import numpy as np, trimesh
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).parent))
import fit_garment as G
from fit_garment import load, nearest, OUT, HIS_Y
from person_recipes import SOURCES, SHOES

ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))

def one(q, r):
    """ahead, up and side (to the wearer's right) of the single shoe, length 1."""
    if "half" in r:  # a pair arrived: one of the two is enough
        axis, keep = r["half"]; c = q["v"][:, axis]; m = (c.min() + c.max()) / 2; q["f"] = q["f"][((q["v"][q["f"]][..., axis] - m) * keep).mean(1) > 0]; used, at = np.unique(q["f"], return_inverse=True); q["f"] = at.reshape(-1, 3); [q.__setitem__(k, q[k][used]) for k in ("v", "n", "uv")]
    a, n = q["v"], q["n"]; k = int(np.ptp(a[:, 2]) > np.ptp(a[:, 0])) * 2; end = lambda s: a[(a[:, k] - (a[:, k].min() + a[:, k].max()) / 2) * s > .35 * np.ptp(a[:, k]), 1].max()
    sign = (1 if end(1) < end(-1) else -1) * (-1 if r.get("turn") else 1); other = 2 - k; flip = sign if k == 0 else -sign
    v = np.column_stack([a[:, k] * sign, a[:, 1] - a[:, 1].min(), a[:, other] * flip]); m = np.column_stack([n[:, k] * sign, n[:, 1], n[:, other] * flip]); size = np.ptp(v[:, 0])
    v[:, 0] -= (v[:, 0].min() + v[:, 0].max()) / 2; v[:, 2] -= (v[:, 2].min() + v[:, 2].max()) / 2
    if r.get("left"): v[:, 2] *= -1; m[:, 2] *= -1; q["f"] = q["f"][:, ::-1]
    v = v / size
    if "heel" in r:  # feet stay flat: the post of a heel goes and the arch comes down
        high, end = r["heel"]; lift = high * ease((end - v[:, 0]) / (end + .5)); c = v[q["f"]].mean(1); q["f"] = q["f"][c[:, 1] > high * ease((end - c[:, 0]) / (end + .5)) - .012]; v[:, 1] = np.maximum(v[:, 1] - lift, 0); used = np.unique(q["f"]); v[:, 1] -= v[used, 1].min()
    return v, m

def plain(q, a, boxes):
    """Invented emblems go: inside each box (ahead from, to, height from, to) the picture takes one calm colour."""
    from PIL import ImageDraw, ImageFilter
    for x0, x1, y0, y1, *hue in boxes:
        c = a[q["f"]].mean(1); on = (c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 1] > y0) & (c[:, 1] < y1); base = np.asarray(q["base"].convert("RGB")).astype(float); t = (q["uv"] % 1)[q["f"][on]]; k = t.mean(1); col = base[(k[:, 1] * base.shape[0]).astype(int).clip(0, base.shape[0] - 1), (k[:, 0] * base.shape[1]).astype(int).clip(0, base.shape[1] - 1)]
        main = np.array(hue[0], float) if hue else np.median(col, 0); near = np.linalg.norm(col - main, axis=1) < 90; use = t[near] if hue else t
        for key, tone in (("base", main), ("nm", (128, 128, 255))):
            im = q[key].convert("RGB"); m = G.Image.new("L", im.size); d = ImageDraw.Draw(m); [d.polygon([tuple(p) for p in u * im.size], fill=255, outline=255) for u in use]; m = m.filter(ImageFilter.MaxFilter(3)); soft = np.asarray(m) > 0; arr = np.asarray(im).astype(float); arr[soft] = tone; q[key] = G.Image.fromarray(arr.clip(0, 255).astype(np.uint8))
        print("  plain area: %d triangles, colour %s" % (len(use), main.round()))

def fit(name, who, P):
    r = dict(long=1.10, wide=1.12, tall=.10, shaft=.045, gap=.003, inside=.03, rough=.6, most=3000) | SHOES[name]; him = who == "male"; h = (lambda y: float(np.interp(y, *HIS_Y))) if him else (lambda y: y); p = P[who]; b = p["v"]; q = load(SOURCES / f"dec_{name}.glb"); whole = q["uv"], q["f"].copy()
    if r.get("unseen", .05): G.drop_unseen(q, r.get("unseen", .05))
    if r["tall"] > .2:  # a tall shaft needs points between its ends to follow the calf
        e, q["f"] = trimesh.remesh.subdivide(np.hstack([q["v"], q["n"], q["uv"]]), q["f"]); q["v"], q["n"], q["uv"] = e[:, :3], e[:, 3:6], e[:, 6:]
    a, n = one(q, r); plain(q, a, r.get("plain", ())); parts = []; feet = trimesh.Trimesh(b, p["f"][(b[p["f"]][..., 1] < h(r["tall"]) + .08).all(1) & (np.abs(b[p["f"]][..., 2]) < .2).all(1)], process=False)
    for s in (1, -1):
        foot = b[(b[:, 1] < h(.035)) & (b[:, 2] * s > 0) & (np.abs(b[:, 2]) < .2)]; toe = foot[foot[:, 0] > np.percentile(foot[:, 0], 85)]; heel = foot[foot[:, 0] < np.percentile(foot[:, 0], 15)]; d = (toe.mean(0) - heel.mean(0))[[0, 2]]; d /= np.linalg.norm(d); side = np.array([-d[1], d[0]])
        u, w = foot[:, [0, 2]] @ d, foot[:, [0, 2]] @ side; L, wide = np.ptp(u) * r["long"], np.ptp(w) * r["wide"]; mid = d * (u.min() + u.max()) / 2 + side * (w.min() + w.max()) / 2
        x, z = a[:, 0] * L + r.get("x", 0), a[:, 2] / np.ptp(a[:, 2][a[:, 1] < .35 * a[:, 1].max() + .02]) * wide * s; y = a[:, 1] / a[:, 1].max() * h(r["tall"]); v = np.column_stack([mid[0] + x * d[0] + z * side[0], y, mid[1] + x * d[1] + z * side[1]])
        m = np.column_stack([n[:, 0] * d[0] + n[:, 2] * s * side[0], n[:, 1], n[:, 0] * d[1] + n[:, 2] * s * side[1]])
        if r["tall"] > .085:  # the shaft goes round the shin
            low = h(r["shaft"]); leg = b[(b[:, 2] * s > 0) & (np.abs(b[:, 2]) < .17)]; ys = np.arange(low, v[:, 1].max() + .008, .006); box = lambda c, t: np.array([f(c[np.abs(c[:, 1] - t) < .009][:, [0, 2]], 0) for f in (np.min, np.max)]); dense = trimesh.Trimesh(v, q["f"], process=False).sample(20000, seed=1); have = np.array([box(dense, min(t, v[:, 1].max() - .012)) for t in ys]); want = np.array([box(leg, t) for t in ys]); t = ease((v[:, 1] - low) / .025)
            for i, c in enumerate((0, 2)): m0, m1 = have[..., i].mean(1), want[..., i].mean(1); grow = np.maximum(r.get("slim", .0), (np.ptp(want[..., i], axis=1) / 2 + r.get("room", .006)) / (np.ptp(have[..., i], axis=1) / 2)); at = lambda k: np.interp(v[:, 1], ys, k); v[:, c] += t * (at(m1) + (v[:, c] - at(m0)) * at(grow) - v[:, c])
        parts.append((v, m, q["uv"], q["f"] if s > 0 else q["f"][:, ::-1]))
    k = len(a); q["v"], q["n"], q["uv"], q["f"] = np.vstack([parts[0][0], parts[1][0]]), np.vstack([parts[0][1], parts[1][1]]), np.vstack([q["uv"]] * 2), np.vstack([parts[0][3], parts[1][3] + k])
    # What lies inside the foot above the insole comes out; the sole keeps its shape.
    w, inv, f = G.welded(q); held = w[:, 1] < h(r.get("sole", .016))
    for _ in range(12):
        c, dist, t = nearest(feet, w); nn = feet.face_normals[t]; out = np.einsum("ij,ij->i", w - c, nn); push = np.maximum(r["gap"] - out, 0) * (dist < .03) * ~held
        if push.max() < 1e-4: break
        # Lining and upper move together, or the lining comes through: everything takes the strongest push close by.
        far, near = cKDTree(w).query(w, 24); by = push[near] * ease(1 - far / .016); k = by.argmax(1); at = near[np.arange(len(w)), k]; w += nn[at] * by.max(1)[:, None] * (~held)[:, None]
    q["v"] = w[inv]; used, at = np.unique(q["f"], return_inverse=True); q["f"] = at.reshape(-1, 3); q["v"], q["n"], q["uv"] = q["v"][used], q["n"][used], q["uv"][used]; G.smooth_normals(q); q["base"] = G.pad(q["base"], *whole)
    if "dye" in r: from fit_person import dye; dye(q, *r["dye"])
    if "flatten" in r: q["base"] = G.flatten(q["base"], r["flatten"], None)
    names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; J = np.linalg.inv(p["g"].acc(p["g"].j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]; W = np.zeros((len(q["v"]), len(names))); y = q["v"][:, 1]
    c, _, t = nearest(feet, q["v"]); leg_w = p["W"][feet.faces[t]].mean(1)[:, :len(names)]
    for S, s in (("Right", 1), ("Left", -1)):
        leg, foot, toe = (names.index(f"mixamorig:{S}{x}") for x in ("Leg", "Foot", "ToeBase")); on = q["v"][:, 2] * s > 0; up = ease((y - J[foot, 1] + .012) / .035); fore = ease((q["v"][:, 0] - J[toe, 0] + .012) / .024) * (1 - up); X = np.zeros_like(W); X[:, leg], X[:, toe], X[:, foot] = up, fore, 1 - up - fore; hi = ease((y - J[foot, 1] - .06) / .05)[:, None]; W[on] = (X * (1 - hi) + leg_w * hi)[on]
    j = np.argsort(-W, 1)[:, :4]; g = np.take_along_axis(W, j, 1); q["j"], q["w"] = j, g / g.sum(1, keepdims=True)
    if len(q["f"]) > r["most"]: from people_thin import thin; q["f"] = thin(q["v"], q["f"], r["most"], None, r.get("rough_by", .003)); used, at = np.unique(q["f"], return_inverse=True); q["f"] = at.reshape(-1, 3); [q.__setitem__(k, q[k][used]) for k in ("v", "n", "uv", "j", "w")]
    rm = np.asarray(q["rm"]).copy(); rm[..., 1] = np.maximum(rm[..., 1], int(255 * r["rough"])); rm[..., 2] = np.minimum(rm[..., 2], int(255 * r.get("metal", .3))); q["rm"] = G.Image.fromarray(rm)
    G.save(q, p["body"], OUT / f"{who}_{name}.glb"); print(name, who, len(q["f"]), "triangles, top %.3f" % q["v"][:, 1].max())

if __name__ == "__main__":
    from fit_person import bodies
    P = bodies(); name, *who = sys.argv[1:]
    for w in who or SHOES[name].get("for", ("female", "male")): fit(name, w, P)
