#!/usr/bin/env python3
"""Fit a decoded Tripo garment to a Studio character and write a wearable GLB.

python tools/fit_garment.py <garment> <decoded.glb> [female|male]
Recipes are written in the woman's space. For the man the placed garment is
carried over by HIS below (matching joints, wider chest, thicker arms) and then
pushed off his own body, so one recipe serves both; MALE holds what differs.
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
# sx: depth when it differs from the width; ymap: (garment heights, body heights).
# sleeves: thickness; straightens drooping sleeves onto the arm.
# legs: height where the legs start; moves splayed legs onto the body's.
# skirt: height where cloth stops following one leg and hangs from both.
# reach: (garment armpit, body armpit, garment cuff, body cuff) along the arm.
OUTSIDE = ["wide_trousers", "cargo_trousers", "leather_trousers"]  # the thickest trousers; fit them before any top
SHIRTLESS = ["oxford_shirt", "hoodie", "knit_sweater", "varsity_jacket", "puffer_jacket", "turtleneck", "trench_coat", "blazer", "velvet_jacket", "sequin_bomber"]  # closed, or with a shirt of their own
trouser_area = lambda v: (v[:, 1] > .068) & (v[:, 1] < .615) & (abs(v[:, 2]) < .17)
pullover_area = lambda v: (v[:, 1] > .52) & (v[:, 1] < .815) & (abs(v[:, 2]) < .370)
# Under a closed jacket: sleeves, waist, chest and back. The neckline stays, with whatever shows there.
jacket_area = lambda v: (v[:, 1] > .60) & (v[:, 1] < .778) & (abs(v[:, 2]) < .17) | (abs(v[:, 2]) > .112) & (abs(v[:, 2]) < .370) & (v[:, 1] > .70) | (v[:, 1] > .60) & (v[:, 1] < .70) & (abs(v[:, 2]) < .17) | (v[:, 0] < -.005) & (v[:, 1] > .60) & (v[:, 1] < .825) & (abs(v[:, 2]) < .370)
RECIPES = {
    "wide_trousers": dict(slot="bottom", sit=.52, y0=.045, sy=.592, s=.66, x=-.010, gap=.004, one_layer=True, flatten=.35, hide=lambda v: (v[:, 1] > .068) & (v[:, 1] < .615) & (abs(v[:, 2]) < .17)),
    "biker_jacket": dict(slot="top", y0=.583, sy=.80, s=.84, x=0.0, gap=.007, over=["wide_trousers"],
                         reach=(.125, .105, .499, .376), back_panel=True, panel_top=(.028, .042), unseen=.10, fine=1, bare=.625, rough=.42, under_hair=True,
                         hide=lambda v: (abs(v[:, 2]) > .112) & (abs(v[:, 2]) < .370) & (v[:, 1] > .70) | (v[:, 1] > .60) & (v[:, 1] < .68) & (abs(v[:, 2]) < .17)
                         | (v[:, 0] < -.005) & (v[:, 1] > .62) & (v[:, 1] < .835) & (abs(v[:, 2]) < .370)),
    "cargo_trousers": dict(slot="bottom", sit=.52, y0=.045, sy=.6, s=.52, sx=.70, x=-.010, gap=.004, one_layer=True, legs=.455, leg_width=.82,
                           ymap=((0, .64, .998), (.045, .452, .637)), rough=.8, hide=trouser_area),
    "hoodie": dict(slot="top", y0=.475, sy=.74, s=.74, sx=.70, x=-.018, gap=.006, one_layer=True, over=OUTSIDE, flatten=.75,
                   reach=(.155, .114, .499, .376), sleeves=.72, rough=.85, fine=3, bare=.535, hair_inside=.815, hide=pullover_area),
    "knit_sweater": dict(slot="top", neck=2, relief=.55, y0=.488, sy=.655, s=.66, sx=.60, x=-.018, gap=.006, over=OUTSIDE,
                         reach=(.185, .120, .499, .376), sleeves=.68, smooth=22, rough=.9, fine=4, unseen=.14, bare=.545, under_hair=True, hide=pullover_area),
    "long_coat": dict(slot="top", y0=.300, sy=.619, s=.80, x=-.018, gap=.007, one_layer=True, over=OUTSIDE, flatten=.9, tint=(66, 67, 71),
                      reach=(.150, .120, .499, .376), sleeves=1.0, rough=.85, under_hair=True, skirt=.50, flare=.18, fine=2, sit=.54, tight=True,
                      hide=lambda v: (v[:, 1] > .325) & (v[:, 1] < .70) & (abs(v[:, 2]) < .17) | (abs(v[:, 2]) > .112) & (abs(v[:, 2]) < .370) & (v[:, 1] > .70)
                      | (v[:, 0] < -.005) & (v[:, 1] > .60) & (v[:, 1] < .835) & (abs(v[:, 2]) < .370)),
    "denim_jacket": dict(slot="top", unseen=.14, y0=.535, sy=.478, s=.62, sx=.60, x=-.012, gap=.007, over=OUTSIDE, fine=3, bare=.57,
                         reach=(.225, .130, .499, .376), sleeves=.85, rough=.75, under_hair=True, hide=jacket_area),
    "varsity_jacket": dict(slot="top", unseen=.14, y0=.545, sy=.60, s=.66, sx=.63, x=-.012, gap=.007, over=OUTSIDE, fine=3, bare=.58,
                           reach=(.185, .125, .499, .376), sleeves=.95, rough=.7, under_hair=True, hide=jacket_area),
    "blazer": dict(slot="top", inner=175, unseen=.14, y0=.500, sy=.42, s=.50, sx=.48, x=-.012, gap=.007, over=OUTSIDE, fine=3, bare=.545,
                   reach=(.275, .130, .499, .376), sleeves=.80, rough=.85, under_hair=True, hide=jacket_area),
    "velvet_jacket": dict(slot="top", metal=0, unseen=.10, y0=.510, sy=.66, s=.72, sx=.64, x=-.012, gap=.007, over=OUTSIDE, fine=3, bare=.55,
                          reach=(.185, .125, .499, .376), sleeves=.85, rough=.80, under_hair=True, hide=jacket_area),
    "oxford_shirt": dict(slot="top", unseen=.14, y0=.508, sy=.585, s=.72, sx=.67, x=-.012, gap=.006, over=OUTSIDE, fine=3, bare=.55,
                         reach=(.175, .118, .499, .376), sleeves=.80, rough=.8, flatten=.5, tint=(243, 242, 239), under_hair=True, hide=jacket_area),
    "joggers": dict(slot="bottom", sit=.52, unseen=.04, y0=.045, sy=.6, s=.60, sx=.62, x=-.006, gap=.004, legs=.455, fine=2,
                    ymap=((0, .67, .998), (.050, .452, .637)), rough=.9, hide=trouser_area),
    "ankle_boots": dict(slot="shoes", shaft=.045, inside=.092, length=.166, wide=1.0, tall=.92, top=.112, bare=.088, rough=.45),
    "suede_sneakers": dict(slot="shoes", length=.166, wide=1.0, tall=1.0, top=.112, bare=.088, rough=.7),
    "puffer_jacket": dict(slot="top", unseen=.06, y0=.535, sy=.485, s=.64, sx=.62, x=-.012, gap=.012, over=OUTSIDE, fine=1, bare=.57,
                          reach=(.190, .128, .499, .376), sleeves=.95, rough=.66, flatten=.85, tint=(46, 78, 158), under_hair=True, hide=jacket_area),
    "trench_coat": dict(slot="top", lighten=lambda c: (c[:, 1] > .775) & (np.abs(c[:, 2]) > .075) & (np.abs(c[:, 2]) < .21), unseen=.14, y0=.300, sy=.655, s=.84, sx=.80, x=-.018, gap=.007, over=OUTSIDE, fine=3,
                        reach=(.185, .122, .499, .376), sleeves=.85, rough=.8, flatten=.75, tint=(168, 148, 116), tight=True, under_hair=True, skirt=.50, flare=.05, sit=.54,
                        hide=lambda v: (v[:, 1] > .325) & (v[:, 1] < .70) & (abs(v[:, 2]) < .17) | jacket_area(v)),
    "turtleneck": dict(slot="top", neck=2, collar=(-.018, .806, (.036, .046), .846), unseen=.10, cut=.418, y0=.545, sy=.755, s=.86, sx=.86, x=-.012, gap=.005, over=OUTSIDE, fine=2, bare=.575,
                       reach=(.150, .118, .415, .376), sleeves=.80, rough=.85, under_hair=True, hide=pullover_area),
    "leather_trousers": dict(slot="bottom", sit=.52, unseen=.04, y0=.045, sy=.6, s=.60, sx=.64, x=-.006, gap=.004, legs=.455, fine=2,
                             ymap=((0, .70, .998), (.045, .452, .637)), rough=.42, hide=trouser_area),
    "straight_jeans": dict(slot="bottom", sit=.52, unseen=.04, y0=.045, sy=.6, s=.62, sx=.66, x=-.006, gap=.004, legs=.455, fine=2,
                           ymap=((0, .70, .998), (.045, .452, .637)), rough=.8, hide=trouser_area)}

# Heights on the woman and the same anatomy on the man; likewise along the arm.
HIS_Y = ((-.1, 0, .078, .308, .455, .545, .606, .70, .777, .83, .87, .98), (-.075, 0, .057, .256, .385, .470, .547, .650, .728, .772, .818, .93))
HIS_Z = ((0, .080, .108, .252, .392, .49), (0, .096, .119, .247, .384, .49))
# Recipe keys that differ on the man: "wide"/"deep" scale the trunk, "arm" the
# sleeves, "lift" moves heights (trousers sit lower on him, tops end higher).
# "fine" relaxes folds and smooths shading, "bare" keeps the body above the hem.
low_waist = lambda v: (v[:, 1] > .068) & (v[:, 1] < .562) & (abs(v[:, 2]) < .17)
WAIST = ((0, .42, .575, 1), (0, .42, .527, 1))
closed_top = lambda v: jacket_area(v) | (v[:, 1] > .60) & (v[:, 1] < .823) & (abs(v[:, 2]) < .17)  # his T-shirt reaches the neck
MALE = {"velvet_jacket": dict(hide=closed_top, neck_room=True), "sequin_bomber": dict(hide=closed_top, neck_room=True), "varsity_jacket": dict(hide=closed_top), "puffer_jacket": dict(hide=closed_top), "turtleneck": dict(hide=closed_top), "leather_trousers": dict(lift=WAIST, hide=low_waist), "oxford_shirt": dict(hide=closed_top), "joggers": dict(lift=WAIST, hide=low_waist), "straight_jeans": dict(lift=WAIST, hide=low_waist), "wide_trousers": dict(lift=WAIST, hide=low_waist), "cargo_trousers": dict(lift=WAIST, hide=low_waist),
        "biker_jacket": dict(panel_top=(.015, .025), bare=.612),
        "hoodie": dict(lift=((0, .38, .60, 1), (.05, .43, .60, 1))), "knit_sweater": dict(lift=((0, .38, .60, 1), (.05, .43, .60, 1)))}

def to_him(v, r):
    """Carry a garment fitted in the woman's space over to the man."""
    y, z = v[:, 1], np.abs(v[:, 2]); ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    up = ease((y - .50) / .12); arm = ease((z - .10) / .05) * ease((y - .62) / .05); trunk = up * (1 - arm)
    Y = np.interp(y, *HIS_Y); Z = z + up * (np.interp(z, *HIS_Z) - z)
    X = v[:, 0] - .012 * trunk; Y += arm * (y - .777) * (r.get("arm", 1.2) - 1); X += arm * (v[:, 0] + .035) * (r.get("arm", 1.2) - 1)
    X = X + trunk * (X + .015) * (r.get("deep", 1.08) - 1); Z = Z * (1 + trunk * (r.get("wide", 1.0) - 1))
    return np.column_stack([X, Y, np.sign(v[:, 2]) * Z])

def neck_room(q, body, low, gap=.007):
    """A collar made for her throat goes round his thicker one as a whole, instead of being torn open by it."""
    v = q["v"]; b = body["v"]; ys = np.arange(low, v[np.abs(v[:, 2]) < .10][:, 1].max() + .008, .006); sect = np.linspace(-np.pi, np.pi, 24, endpoint=False); mid, k = [], []
    for y in ys:
        p = b[(np.abs(b[:, 1] - y) < .008) & (np.abs(b[:, 2]) < .10)][:, [0, 2]]; near = np.abs(v[:, 1] - y) < .010; c = np.array([(p[:, 0].min() + p[:, 0].max()) / 2 if len(p) else -.02, 0]); mid.append(c[0]); d = v[near & (np.abs(v[:, 2]) < .10)][:, [0, 2]] - c
        if len(p) < 6 or len(d) < 12: k.append([np.nan] * 2); continue
        o = p - c; a, r = np.arctan2(o[:, 1], o[:, 0]), np.hypot(*o.T); e, s = np.arctan2(d[:, 1], d[:, 0]), np.hypot(*d.T); need = []
        for t in sect:
            on, at = np.abs((a - t + np.pi) % (2 * np.pi) - np.pi) < .35, np.abs((e - t + np.pi) % (2 * np.pi) - np.pi) < .2
            if on.any() and at.any(): need.append((r[on].max() + gap) / max(s[at].min(), .012))
        k.append([np.clip(np.percentile(need, 85), 1, 1.6), np.clip(np.percentile(need, 50), 1, 1.28)] if need else [np.nan] * 2)
    from scipy.ndimage import gaussian_filter1d
    k = np.array(k); ok = ~np.isnan(k[:, 0]); deep, wide = (np.interp(v[:, 1], ys, gaussian_filter1d(np.interp(ys, ys[ok], k[ok, i]), 2, mode="nearest")) for i in (0, 1)); c = np.interp(v[:, 1], ys, mid); r = np.hypot(v[:, 0] - c, v[:, 2]); t = np.clip((v[:, 1] - low) / .02, 0, 1) * np.clip((.115 - r) / .045, 0, 1)
    v[:, 0] += t * (deep - 1) * (v[:, 0] - c); v[:, 2] *= 1 + t * (wide - 1); print("  neck deeper, wider by up to %.2f %.2f" % (deep.max(), wide.max()))

def from_him(v):
    """The man's points in the woman's space, for the areas written there."""
    z = np.abs(v[:, 2]); up = np.clip((v[:, 1] - .42) / .1, 0, 1)
    return np.column_stack([v[:, 0], np.interp(v[:, 1], HIS_Y[1], HIS_Y[0]), np.sign(v[:, 2]) * (z + up * (np.interp(z, HIS_Z[1], HIS_Z[0]) - z))])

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

def add_back_panel(q, top=(.055, .075)):
    """Close a missing upper back with a smooth sheet through its rim."""
    v, f = q["v"], q["f"]; mesh = trimesh.Trimesh(v, f, process=False)
    lo, hi = v.min(0), v.max(0); ys = np.linspace(lo[1] + .04, hi[1] - top[0], 26); zs = np.linspace(-.13, .13, 30)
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
    hole &= binary_dilation(left & right & (Y < hi[1] - top[1]), iterations=1)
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
    print("  back panel:", len(faces), "triangles"); return len(v), len(q["v"])

def centreline(v, along, at, step=.02):
    """Middle of the cloth or limb in the two other directions, along one axis."""
    other = [k for k in range(3) if k != along]; mids = []
    for a in at:
        near = v[np.abs(v[:, along] - a) < step]
        mids.append([(near[:, k].min() + near[:, k].max()) / 2 if len(near) else np.nan for k in other])
    mids = np.array(mids); ok = ~np.isnan(mids[:, 0])
    return np.column_stack([np.interp(at, np.array(at)[ok], mids[ok, i]) for i in range(2)])

def onto_limbs(q, r, body):
    v = q["v"]; ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    b = body["v"].copy(); b[:, 2] = np.abs(b[:, 2]); side = np.where(v[:, 2] < 0, -1, 1); m = v.copy(); m[:, 2] = np.abs(m[:, 2])
    if "sleeves" in r:
        pit, cuff = r["reach"][1], r["reach"][3]; at = np.linspace(pit + .03, cuff - .012, 12)
        have = centreline(m[m[:, 1] > .64], 2, at, .012); want = centreline(b[b[:, 1] > .72], 2, at, .012); t = ease((m[:, 2] - pit + .015) / .06) * ease((m[:, 1] - .61) / .04)
        for k in range(2):
            mid = np.interp(m[:, 2], at, have[:, k]); goal = np.interp(m[:, 2], at, want[:, k])
            v[:, k] += t * (goal + (m[:, k] - mid) * r["sleeves"] - m[:, k])
    if "legs" in r:
        top = r["legs"]; at = np.linspace(.06, top - .03, 12)
        have = centreline(m, 1, at); want = centreline(b[(b[:, 1] < top) & (b[:, 2] < .17)], 1, at); t = ease((top + .05 - m[:, 1]) / .10)
        shift = np.interp(m[:, 1], at, want[:, 1] - have[:, 1])
        mid = np.interp(m[:, 1], at, have[:, 1]); t2 = t * (r["leg_width"] - 1) if "leg_width" in r else 0
        v[:, 2] = side * np.maximum(m[:, 2] + t * shift + t2 * (m[:, 2] - mid), np.minimum(m[:, 2], .002)); v[:, 0] += t * np.interp(m[:, 1], at, want[:, 0] - have[:, 0])

def hang(q, W_names, G, top):
    """Below the hips a skirt is shared by both thighs, without a seam between them."""
    y, z = q["v"][:, 1], q["v"][:, 2]; t = np.clip((top - y) / .10, 0, 1); t = t * t * (3 - 2 * t)
    front = q["v"][:, 0] > 0; left = 1 / (1 + np.exp(-z / np.where(front, .014, .022))); hips, one, two = W_names; S = np.zeros_like(G); k = np.where(front, 1, .92) * t  # the open front goes with its own leg
    S[:, one] = k * left; S[:, two] = k * (1 - left); S[:, hips] = 1 - k
    return G * (1 - t)[:, None] + S * t[:, None]

def place(q, r):
    v = q["v"].copy(); z = np.abs(v[:, 2]); s = r["s"]
    out = np.column_stack([v[:, 0] * r.get("sx", s) + r["x"], v[:, 1] * r["sy"] + r["y0"], v[:, 2] * s])
    if "reach" in r:
        ga, ba, gc, bc = r["reach"]
        out[:, 2] = np.sign(v[:, 2]) * np.interp(z, [0, ga, gc], [0, ba, bc])
    if "ymap" in r: out[:, 1] = np.interp(v[:, 1], *r["ymap"])
    if "flare" in r:
        t = np.clip((r["skirt"] - out[:, 1]) / (r["skirt"] - r["y0"]), 0, 1)
        out[:, 0] = r["x"] + (out[:, 0] - r["x"]) * (1 + r["flare"] * t); out[:, 2] *= 1 + .3 * r["flare"] * t
    q["v"] = out

def nearest(solid, points, tries=16):
    """Closest point on a mesh among the triangles around it; many times faster than
    the full search. Large triangles are found through several points spread over them."""
    if "tree" not in solid.metadata:
        size = np.linalg.norm(solid.triangles - np.roll(solid.triangles, 1, 1), axis=2).max(1); P, T = [], []
        for n in range(1, 25):
            t = np.flatnonzero(np.clip(np.ceil(size / .012), 1, 24) == n)
            if len(t):
                b = np.array([(i + 1 / 3, j + 1 / 3, n - i - j - 2 / 3) for i in range(n) for j in range(n - i)]) / n
                P.append(np.einsum("bk,tkx->tbx", b, solid.triangles[t]).reshape(-1, 3)); T.append(np.repeat(t, len(b)))
        solid.metadata["tree"] = cKDTree(np.vstack(P)); solid.metadata["owner"] = np.concatenate(T)
    idx = solid.metadata["owner"][solid.metadata["tree"].query(points, tries)[1]]; p = trimesh.triangles.closest_point(solid.triangles[idx.ravel()], np.repeat(points, tries, 0)).reshape(-1, tries, 3)
    d = np.linalg.norm(p - points[:, None], axis=2); k = d.argmin(1); at = np.arange(len(points)); return p[at, k], d[at, k], idx[at, k]

def push_out(q, solid, gap, rounds=40, free=None, find=trimesh.proximity.closest_point):
    """Move the cloth outside the body; nearby cloth, lining included, follows.
    Points beside an open edge (a waistband) are not over the surface and stay."""
    v = q["v"]; welded, inv = np.unique(v.round(5), axis=0, return_inverse=True); inv = inv.ravel()
    sm = solid.vertex_normals; e = np.sort(solid.faces[:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2), 1); u, n = np.unique(e, axis=0, return_counts=True); open_edge = np.isin(solid.faces, u[n == 1]).any(1)
    for k in range(rounds):
        p, _, t = find(solid, welded)
        bary = trimesh.triangles.points_to_barycentric(solid.triangles[t], p)
        n = np.einsum("ij,ijk->ik", np.nan_to_num(bary, nan=1 / 3), sm[solid.faces[t]]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        d = np.einsum("ij,ij->i", welded - p, n); near = (np.linalg.norm(welded - p, axis=1) < .06) & (~open_edge[t] | (np.linalg.norm(np.cross(welded - p, solid.face_normals[t]), axis=1) < .003))
        need = np.where((d < gap) & near, gap - d, 0)
        if free: need = need * np.clip((welded[:, 1] - free) / .05, 0, 1)
        if (need > .0008).sum() == 0: break
        tree = cKDTree(welded); dist, idx = tree.query(welded, 24)
        w = np.exp(-(dist / .012) ** 2); mv = need[:, None] * n
        soft = (w[..., None] * mv[idx]).sum(1) / w.sum(1, keepdims=True)
        welded = welded + np.where((need > 0)[:, None], np.maximum(.75, 0) * mv, soft)
    q["v"] = welded[inv]; print("  push rounds", k + 1, "still inside", int((need > .002).sum()))

def push_faces(q, solid, gap, above, rounds=6):
    """The points can be clear of the body while a wide triangle between them is not."""
    e = np.sort(solid.faces[:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2), 1); u, n = np.unique(e, axis=0, return_counts=True); edge = np.isin(solid.faces, u[n == 1]).any(1)
    at = np.array([[1/3, 1/3, 1/3], [.5, .5, 0], [0, .5, .5], [.5, 0, .5], [.6, .2, .2], [.2, .6, .2], [.2, .2, .6]])
    for k in range(rounds):
        w, inv, f = welded(q); p = np.einsum("bk,tkx->tbx", at, w[f]).reshape(-1, 3); c, dist, t = nearest(solid, p); n = solid.face_normals[t]
        d = np.einsum("ij,ij->i", p - c, n); need = np.where((d < gap) & (dist < .014) & ~edge[t] & (p[:, 1] > above) & (np.abs(p[:, 2]) < .30), gap - d, 0); push = np.zeros((len(w), 3)); most = np.zeros(len(w))
        if (need > .001).sum() < 3: break
        for i in range(3):
            v = np.repeat(f[:, i], len(at)); order = np.argsort(need); v, a, b = v[order], need[order], n[order]; on = a > most[v]; most[v[on]] = a[on]; push[v[on]] = a[on, None] * b[on]
        w += .8 * push; q["v"] = w[inv]
    print("  faces cleared in", k + 1)

def drop_lining(q, solid, keep_above=.80, crease=60):
    """Generated clothes have an inside layer that would push through the outside
    one when fitted. The material is double sided, so the outside layer is enough."""
    m = trimesh.Trimesh(q["v"], q["f"], process=False); c = m.triangles_center; n = m.face_normals
    _, _, t = trimesh.proximity.closest_point(solid, c)
    inward = np.einsum("ij,ij->i", n, solid.face_normals[t]) < -.2
    loc, ray, _ = m.ray.intersects_location(c - n * .0004, -n, multiple_hits=False)
    near = np.zeros(len(c), bool); near[ray] = np.linalg.norm(loc - c[ray], axis=1) < .04
    drop = inward & near & (c[:, 1] < keep_above)
    # Small patches are the backs of creases, not lining; removing them would leave holes.
    _, weld = np.unique(q["v"].round(5), axis=0, return_inverse=True); w = trimesh.Trimesh(np.zeros((weld.max() + 1, 3)), weld.ravel()[q["f"]], process=False)
    adj = w.face_adjacency; adj = adj[drop[adj].all(1)]; keep = ~drop
    for part in trimesh.graph.connected_components(adj, nodes=np.flatnonzero(drop)):
        if len(part) < crease: keep[part] = True
    f = q["f"][keep]; used, inv = np.unique(f, return_inverse=True)
    print("  lining removed:", len(q["f"]) - len(f), "triangles")
    q["f"] = inv.reshape(-1, 3); q["v"], q["n"], q["uv"] = q["v"][used], q["n"][used], q["uv"][used]

def drop_unseen(q, least=.14, rays=48, patch=6):
    """Remove what nobody can see from outside: the lining, judged before fitting by
    how much open space lies in front of each triangle."""
    m = trimesh.Trimesh(q["v"], q["f"], process=False); n, c = m.face_normals, m.triangles_center; rng = np.random.default_rng(3)
    a = np.cross(n, np.where(np.abs(n[:, :1]) > .8, [0, 1., 0], [1., 0, 0])); a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9; b = np.cross(n, a); seen = np.zeros(len(c))
    for k in range(rays):
        r, t = np.sqrt((k + .5) / rays), k * 2.39996 + rng.random(); d = a * r * np.cos(t) + b * r * np.sin(t) + n * np.sqrt(1 - r * r); seen += ~m.ray.intersects_any(c + n * .0006, d)
    drop = seen / rays < least; w, inv, _ = welded(q); mesh = trimesh.Trimesh(w, inv[q["f"]], process=False); adj = mesh.face_adjacency
    for side in (True, False):  # single stray triangles follow their surroundings
        for part in trimesh.graph.connected_components(adj[(drop[adj] == side).all(1)], nodes=np.flatnonzero(drop == side)):
            if len(part) < patch: drop[part] = not side
    f = q["f"][~drop]; used, at = np.unique(f, return_inverse=True); print("  unseen removed:", int(drop.sum()), "triangles")
    q["f"] = at.reshape(-1, 3); q["v"], q["n"], q["uv"] = q["v"][used], q["n"][used], q["uv"][used]

def welded(q):
    w, inv = np.unique(q["v"].round(5), axis=0, return_inverse=True); inv = inv.ravel(); f = inv[q["f"]]
    return w, inv, f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]

def close_gaps(q, longest=.35, within=(0, 1)):
    """Fill small holes the low-poly step or the lining left, never the neck, cuffs or hem."""
    w, inv, f = welded(q); e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, n = np.unique(e, axis=0, return_counts=True); rim = u[n == 1]
    first = np.full(len(w), -1); first[inv[::-1]] = np.arange(len(inv))[::-1]; made = 0; low, top = w[:, 1].min() + .04, w[:, 1].max() - .07
    for loop in trimesh.graph.connected_components(rim, min_len=3):
        own = rim[np.isin(rim, loop).all(1)]; size = np.linalg.norm(w[own[:, 0]] - w[own[:, 1]], axis=1).sum()
        z, y = abs(w[loop].mean(0)[2]), w[loop].mean(0)[1]
        if size > longest or z > .33 or z < .06 and size > .16 and (y > top or y < low) or not within[0] < y < within[1]: continue
        mid = len(q["v"]); a = first[own[0, 0]]; at = np.arange(len(loop)) + mid + 1; where = dict(zip(loop, at)); src = first[loop]
        q["v"] = np.vstack([q["v"], w[loop].mean(0), w[loop]]); q["n"] = np.vstack([q["n"], q["n"][src].mean(0), q["n"][src]]); q["uv"] = np.vstack([q["uv"], np.tile(q["uv"][a], (len(loop) + 1, 1))])
        tri = np.array([[mid, where[i], where[j]] for i, j in own]); m = np.cross(q["v"][tri[:, 1]] - q["v"][tri[:, 0]], q["v"][tri[:, 2]] - q["v"][tri[:, 0]])
        back = m @ q["n"][mid] < 0; tri[back] = tri[back][:, ::-1]; q["f"] = np.vstack([q["f"], tri]); made += 1
    print("  gaps closed:", made)

def ease_folds(q, push, rounds):
    """Fitting folds the cloth over itself; those folds catch the light as specks.
    Relax the surface, keep the rims in place, then clear the body again."""
    for k in range(rounds):
        w, inv, f = welded(q); e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, n = np.unique(e, axis=0, return_counts=True)
        both = np.vstack([u, u[:, ::-1]]); deg = np.bincount(both[:, 0], minlength=len(w)); mean = lambda a: np.column_stack([np.bincount(both[:, 0], a[both[:, 1], c], len(w)) for c in range(3)]) / np.maximum(deg, 1)[:, None]
        still = deg == 0; still[u[n == 1]] = True; x = w.copy()
        for _ in range(3):
            for by in (.5, -.47): d = mean(x) - x; d[still] = 0; x = x + by * d
        # Hems and cuffs: even out single points along the edge itself.
        edge = u[n == 1]; edge = np.vstack([edge, edge[:, ::-1]]); num = np.bincount(edge[:, 0], minlength=len(w)); on = num == 2
        along = np.column_stack([np.bincount(edge[:, 0], x[edge[:, 1], c], len(w)) for c in range(3)]) / np.maximum(num, 1)[:, None]; x[on] = .6 * x[on] + .4 * along[on]
        q["v"] = x[inv]; push()

def calm_collar(q, above, reach=.009):
    """Single points thrown out by the neck, the bust or a cuff go back to their neighbours."""
    for _ in range(12):
        w, inv, f = welded(q); e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.unique(np.vstack([e, e[:, ::-1]]), axis=0); deg = np.bincount(e[:, 0], minlength=len(w))
        d = np.column_stack([np.bincount(e[:, 0], w[e[:, 1], c], len(w)) for c in range(3)]) / np.maximum(deg, 1)[:, None] - w; far = np.linalg.norm(d, axis=1)
        on = (deg > 0) & (far > reach) & ((w[:, 1] > above) & (np.abs(w[:, 2]) < .10) | (np.abs(w[:, 2]) > .33)); w[on] += (d * (1 - reach / np.maximum(far, 1e-9))[:, None])[on]; q["v"] = w[inv]

def round_cuffs(q, body, cuff, reach=.030):
    """No corner of a cuff stands further from the arm than its neighbours do."""
    v = q["v"]; arm = body["v"][np.abs(np.abs(body["v"][:, 2]) - cuff) < .02]
    for s in (1, -1):
        mid = arm[arm[:, 2] * s > 0][:, :2]; mid = (mid.min(0) + mid.max(0)) / 2; on = np.flatnonzero(v[:, 2] * s > cuff - reach); d = v[on][:, :2] - mid; r = np.linalg.norm(d, axis=1); most = np.percentile(r, 60) * 1.03
        v[on, :2] = mid + d * np.minimum(1, most / np.maximum(r, 1e-9))[:, None]; far = v[:, 2] * s > cuff + .004; v[far, 2] = s * (cuff + .004)

def rims(q):
    """Open edges of the cloth as loops: welded points, their rows, and for every loop its points in order."""
    w, inv, f = welded(q); e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, n = np.unique(e, axis=0, return_counts=True); rim = u[n == 1]
    near = {}
    for a, b in rim: near.setdefault(a, []).append(b); near.setdefault(b, []).append(a)
    loops = []; left = {a for a in near if len(near[a]) == 2}
    while left:
        a = left.pop(); loop = [a]
        while True:
            nxt = [b for b in near[loop[-1]] if b in left]
            if not nxt: break
            left.discard(nxt[0]); loop.append(nxt[0])
        loops.append((loop, loop[0] in near[loop[-1]] and len(loop) > 2))
    return w, inv, loops

def carry(q, w, inv, moved, step, reach):
    """Move some points; the cloth around them follows and fades out."""
    d, i = cKDTree(w[moved]).query(w, min(6, len(moved))); d, i = d.reshape(len(w), -1), i.reshape(len(w), -1); k = np.exp(-((d - d[:, :1]) / .010) ** 2); m = (k[..., None] * step[i]).sum(1) / k.sum(1, keepdims=True)
    q["v"] = (w + m * np.exp(-(d[:, :1] / reach) ** 2))[inv]

def even_rims(q, rounds=24, reach=.012):
    """Hems, cuffs and fronts without teeth: smooth along the edge, without shrinking it."""
    w, inv, loops = rims(q); x = w.copy(); marked = np.bincount(inv, q["uv"][:, 0] > 5, len(w)) > 0
    for loop, ring in loops:
        if len(loop) < 8 or marked[loop].any(): continue  # a panel's edge has to stay on its neighbour
        p = w[loop].copy()
        for _ in range(rounds):
            for by in (.5, -.52):
                m = (np.roll(p, 1, 0) + np.roll(p, -1, 0)) / 2 - p
                if not ring: m[[0, -1]] = 0
                p = p + by * m
        x[loop] = p
    on = np.flatnonzero(np.abs(x - w).max(1) > 1e-6); carry(q, w, inv, on, (x - w)[on], reach); print("  rims evened by up to %.3f" % np.abs(x - w).max())

def round_neck(q, above, order=2, reach=.030):
    """The collar's edge as one calm curve: no corners at the jaw, no flap."""
    w, inv, loops = rims(q); found = [np.array(l) for l, _ in loops if len(l) > 7 and w[l][:, 1].mean() > above and np.abs(w[l][:, 2]).max() < .13]
    if not found: return print("  no collar edge")
    on = np.concatenate(found); p = w[on]; mid = (p.min(0) + p.max(0)) / 2; a = np.arctan2(p[:, 2] - mid[2], p[:, 0] - mid[0]); r = np.hypot(p[:, 0] - mid[0], p[:, 2] - mid[2])
    A = np.column_stack([np.ones(len(a))] + [g(k * a) for k in range(1, order + 1) for g in (np.cos, np.sin)]); fit = []
    for t in (r, p[:, 1]):
        k = np.ones(len(a))
        for _ in range(12): c = np.linalg.solve(A.T @ (A * k[:, None]) + 1e-3 * np.eye(A.shape[1]), A.T @ (k * t)); k = 1 / np.maximum(np.abs(A @ c - t), .002)
        fit.append(A @ c)
    to = np.column_stack([mid[0] + fit[0] * np.cos(a), fit[1], mid[2] + fit[0] * np.sin(a)]); carry(q, w, inv, on, to - p, reach); print("  collar edge moved up to %.3f" % np.linalg.norm(to - p, axis=1).max())

def calm(q, where, rounds=8):
    """Relax a region given by weights per point: ridges and spurs go, its shape stays."""
    w, inv, f = welded(q); e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.unique(np.vstack([e, e[:, ::-1]]), axis=0); deg = np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1); k = where(w)[:, None]; x = w.copy()
    for _ in range(rounds):
        for by in (.6, -.5): x = x + by * k * (np.column_stack([np.bincount(e[:, 0], x[e[:, 1], c], len(w)) for c in range(3)]) / deg[:, None] - x) * (deg > 1)[:, None]
    q["v"] = x[inv]

def close_collar(q, x0, low, wide, top):
    """A turtleneck stands straight up beside the throat and ends below the jaw.
    wide: radius around the neck in front and at the sides; the back stays."""
    v = q["v"]; a = np.arctan2(v[:, 2], v[:, 0] - x0); r = np.hypot(v[:, 0] - x0, v[:, 2]); t = np.clip((v[:, 1] - low) / .014, 0, 1) * np.clip((2.2 - np.abs(a)) / .5, 0, 1) * (np.abs(v[:, 2]) < .12)
    most = wide[0] + (wide[1] - wide[0]) * np.sin(np.minimum(np.abs(a), np.pi / 2)) ** 2; to = np.where(r > most, most + (r - most) * .12, r); k = 1 + t * (to / np.maximum(r, 1e-6) - 1)
    v[:, 0] = x0 + (v[:, 0] - x0) * k; v[:, 2] *= k; high = v[:, 1] > top - .012; v[high, 1] -= (t * (v[:, 1] - top + .012) * (1 - .25))[high]

def level(q, along, which, angle, sectors=72, soft=3.0, reach=.030):
    """An outline seen from the side: the end of a sleeve or a hem gets no single teeth."""
    from scipy.ndimage import gaussian_filter1d
    v = q["v"]; i = np.flatnonzero(which); s = ((angle[i] / (2 * np.pi)) % 1 * sectors).astype(int) % sectors; end = np.full(sectors, np.nan); y = along[i]
    for k in range(sectors):
        on = np.isin(s, [(k - 1) % sectors, k, (k + 1) % sectors]); end[k] = y[on].max() if on.any() else np.nan
    ok = ~np.isnan(end)
    if ok.sum() < sectors / 2: return np.zeros(len(v))
    end = np.interp(np.arange(sectors), np.flatnonzero(ok), end[ok], period=sectors); goal = gaussian_filter1d(end, soft, mode="wrap"); out = np.zeros(len(v)); near = np.clip(1 - (end[s] - y) / reach, 0, 1); out[i] = near * (goal - end)[s]; own = y + out[i]; out[i] += np.minimum(0, goal[s] - own); return out

def without_sleeve(v):
    """His arm as if the short sleeve were not there: its edge would press a crease into the cloth."""
    v = v.copy(); z = np.abs(v[:, 2]); at = np.arange(.12, .236, .01)
    for s in (1, -1):
        arm = (v[:, 2] * s > .115) & (z < .235) & (v[:, 1] > .66); near = [v[arm & (np.abs(z - a) < .009)][:, :2] for a in at]; mid = np.array([(p.min(0) + p.max(0)) / 2 for p in near]); r = np.array([np.ptp(p, axis=0) / 2 for p in near])
        for k in range(2):
            goal = np.interp(at, [at[0], at[-1]], [r[0, k], r[-1, k] * 1.04])
            v[arm, k] = (np.interp(z, at, mid[:, k]) + (v[:, k] - np.interp(z, at, mid[:, k])) * np.interp(z, at, goal / r[:, k]))[arm]
    return v

def lift_shadows(q, where, least=.86):
    """Baked shadow on parts that now lie in the light (epaulettes). In the woman's space, so both fits write one picture."""
    from PIL import ImageDraw, ImageFilter
    a = np.asarray(q["base"]).astype(float); h, w = a.shape[:2]; m = Image.new("L", (w, h)); d = ImageDraw.Draw(m)
    for t in (q["uv"] % 1)[q["f"][where(q["v"][q["f"]].mean(1))]] * [w, h]: d.polygon([tuple(p) for p in t], fill=255)
    on = np.asarray(m.filter(ImageFilter.GaussianBlur(3))).astype(float)[..., None] / 255; lum = a.mean(2, keepdims=True); usual = np.median(lum[lum > 25]); k = np.maximum(1, (usual * least / np.maximum(lum, 8))) ** .85
    q["base"] = Image.fromarray(np.clip(a * (1 + on * (k - 1)), 0, 255).astype(np.uint8))

def even_sleeves(q, start=.135, end=.33):
    """A baked T-shirt sleeve under the cloth leaves a ledge on the upper arm: let the width change slowly."""
    v = q["v"]; z = np.abs(v[:, 2])
    for s in (1, -1):
        arm = (v[:, 2] * s > .105) & (v[:, 1] > .64); at = np.arange(.11, .375, .005); mid, size = [], []
        for a in at:
            p = v[arm & (np.abs(z - a) < .008)][:, :2]; c = (p.min(0) + p.max(0)) / 2; mid.append(c); size.append(np.ptp(p, axis=0) / 2)
        from scipy.ndimage import gaussian_filter1d as soft
        mid, size = np.array(mid), np.array(size); goal = soft(size, 7, axis=0, mode="nearest"); m2 = soft(mid, 7, axis=0, mode="nearest"); t = np.clip((z - start) / .03, 0, 1) * np.clip((end - z) / .03, 0, 1) * arm
        for k in range(2): v[:, k] += t * (np.interp(z, at, m2[:, k]) + (v[:, k] - np.interp(z, at, mid[:, k])) * np.interp(z, at, np.clip(goal[:, k] / np.maximum(size[:, k], 1e-4), .75, 1.25)) - v[:, k])

def drop_scraps(q, below, least=10):
    """Loose bits of lining hanging out under a hem."""
    w, inv, _ = welded(q); m = trimesh.Trimesh(w, inv[q["f"]], process=False); keep = np.ones(len(q["f"]), bool)
    for part in trimesh.graph.connected_components(m.face_adjacency, nodes=np.arange(len(q["f"]))):
        if len(part) < least and m.triangles_center[part, 1].mean() < below: keep[part] = False
    print("  scraps removed:", int((~keep).sum())); q["f"] = q["f"][keep]

def smooth_normals(q):
    """One normal per point, also across texture seams, so cuffs do not look blocky."""
    w, inv, f = welded(q); a = np.cross(w[f[:, 1]] - w[f[:, 0]], w[f[:, 2]] - w[f[:, 0]]); n = np.zeros_like(w)
    for k in range(3): np.add.at(n, f[:, k], a)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; q["n"] = n[inv]

def join_panel(q, mark):
    """The rim beside the back panel takes the panel's direction, or it glitters."""
    a = trimesh.Trimesh(q["v"], q["f"], process=False); mine = mark[q["f"]].all(1); f = q["f"][mine]; on = np.unique(f); n = np.zeros_like(q["v"]); np.add.at(n, f.ravel(), np.repeat(a.face_normals[mine], 3, 0)); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    d, i = cKDTree(q["v"][on]).query(q["v"]); w = np.clip(1.6 - d / .008, 0, 1)[:, None]; m = q["n"] * (1 - w) + n[on][i] * w; q["n"] = m / (np.linalg.norm(m, axis=1, keepdims=True) + 1e-9)

def sew_panel(q, mark, reach=.022):
    """Edge points of the panel sit exactly on the jacket's, so no pose opens the seam."""
    w, inv, loops = rims(q); mine = np.bincount(inv, mark, len(w)) > 0; edge = np.concatenate([np.array(l) for l, _ in loops]); a, b = edge[mine[edge]], edge[~mine[edge]]
    if not len(b): b = np.flatnonzero(~mine)
    d, i = cKDTree(w[b]).query(w[a]); on = d < reach; w[a[on]] = w[b[i[on]]]; q["v"] = w[inv]; print("  sewn", int(on.sum()), "of", len(a))

def pad(img, uv, f):
    """Spread colour past the edge of every texture island, or seams show dark lines."""
    from PIL import ImageDraw
    from scipy.ndimage import distance_transform_edt
    a = np.asarray(img); h, w = a.shape[:2]; u = Image.new("L", (w, h)); d = ImageDraw.Draw(u)
    for t in uv[f] % 1.0001 * [w, h]: d.polygon([tuple(p) for p in t], fill=255)
    on = (np.asarray(u) > 0) & (a.max(2) > 6); i = distance_transform_edt(~on, return_distances=False, return_indices=True); return Image.fromarray(a[i[0], i[1]])

def tuck_under(q, hair, depth=.013, top=.835):
    """Long hair is one skin with the back; the cloth goes just inside it."""
    v = q["v"]; back = np.flatnonzero((v[:, 0] < -.02) & (np.abs(v[:, 2]) < .12) & (v[:, 1] < top))
    o = v[back].copy(); o[:, 0] = -.3
    loc, ray, _ = hair.ray.intersects_location(o, np.tile([1., 0, 0], (len(o), 1)), multiple_hits=False)
    need = np.zeros(len(v)); need[back[ray]] = np.maximum(0, loc[:, 0] + depth - v[back[ray], 0])
    need = np.minimum(need, .05); dist, idx = cKDTree(v).query(v, 40); w = np.exp(-(dist / .014) ** 2)
    soft = (w * need[idx]).sum(1) / w.sum(1); v[:, 0] += np.maximum(need, soft)
    print("  tucked", int((need > 0).sum()))

def flatten(img, amount, tint=None):
    """Remove baked light and colour casts from a one-colour cloth."""
    a = np.asarray(img).astype(float); lum = a.mean(2); on = lum > 25; mid = np.median(a[on], 0)
    if tint: a *= np.mean(tint) / mid.mean(); lum = a.mean(2); on = lum > 12; mid = np.array(tint, float)
    k = (np.maximum(lum, 1) / mid.mean()) ** amount
    a[on] = np.clip(mid * k[on][:, None], 0, 255); return Image.fromarray(a.astype(np.uint8))

def weights(q, body, faces, joints, skirt=None, h=lambda y: y, sleeves=False):
    mesh = trimesh.Trimesh(body["v"], body["f"][faces], process=False)
    W = np.zeros((len(body["v"]), joints)); np.add.at(W, (np.arange(len(W))[:, None], body["j"]), body["w"])
    p, _, t = trimesh.proximity.closest_point(mesh, q["v"])
    bary = np.clip(np.nan_to_num(trimesh.triangles.points_to_barycentric(mesh.triangles[t], p), nan=1 / 3), 0, 1)
    G = np.einsum("ij,ijk->ik", bary, W[mesh.faces[t]])
    dist, idx = cKDTree(q["v"]).query(q["v"], 32); same = np.sign(q["v"][idx][..., 2]) == np.sign(q["v"][:, None, 2])
    leg = q["v"][:, 1:2] < h(.44)  # never blend one trouser leg into the other
    w = np.exp(-(dist / .02) ** 2) * np.where(leg, same, True)
    for _ in range(3): G = (w[..., None] * G[idx]).sum(1) / w.sum(1, keepdims=True)
    if sleeves:  # a sleeve bends in whole rings; the hand never pulls at the cuff
        names = [body["g"].j["nodes"][n].get("name", "") for n in body["g"].j["skins"][0]["joints"]]; v = q["v"]; z = np.abs(v[:, 2])
        for S in ("Left", "Right"):
            fore = names.index(f"mixamorig:{S}ForeArm"); hand = [i for i, n in enumerate(names) if n.startswith(f"mixamorig:{S}Hand")]; G[:, fore] += G[:, hand].sum(1); G[:, hand] = 0
        arm = (z > .10) & (v[:, 1] > h(.70)); H = G.copy()
        for i in np.flatnonzero(arm):
            near = arm & (np.sign(v[:, 2]) == np.sign(v[i, 2])); w = near * np.exp(-((z - z[i]) / .014) ** 2); H[i] = w @ G / w.sum()
        t = np.clip((z - .125) / .04, 0, 1)[:, None] * arm[:, None]; G = G * (1 - t) + H * t
    if skirt:
        g = body["g"]; names = [g.j["nodes"][n].get("name", "") for n in g.j["skins"][0]["joints"]]
        at = lambda y, z: int(W[np.argmin(np.linalg.norm((body["v"] - [0, y, z])[:, 1:], axis=1))].argmax())
        bones = at(h(.57), .0), at(h(.36), .07), at(h(.36), -.07); print("  skirt bones", [names[b] for b in bones]); G = hang(q, bones, G, skirt)
    j = np.argsort(-G, 1)[:, :4]; g = np.take_along_axis(G, j, 1)
    q["j"], q["w"] = j, g / g.sum(1, keepdims=True)

def pose(g, clip, share=.5):
    """Skin matrices of the character's skeleton somewhere in a clip."""
    from scipy.spatial.transform import Rotation as R
    nodes = g.j["nodes"]; T = [dict(translation=np.array(n.get("translation", [0, 0, 0]), float), rotation=np.array(n.get("rotation", [0, 0, 0, 1]), float), scale=np.array(n.get("scale", [1, 1, 1]), float)) for n in nodes]
    a = next(x for x in g.j["animations"] if x["name"].lower().split(".")[0] == clip)
    for c in a["channels"]:
        if c["target"]["path"] in ("translation", "rotation", "scale"):
            s = a["samplers"][c["sampler"]]; t = g.acc(s["input"]); v = g.acc(s["output"]); T[c["target"]["node"]][c["target"]["path"]] = v[min(int(len(t) * share), len(t) - 1)].astype(float)
    M = {}
    def walk(i, up):
        m = np.eye(4); m[:3, :3] = R.from_quat(T[i]["rotation"]).as_matrix() * T[i]["scale"]; m[:3, 3] = T[i]["translation"]
        if "matrix" in nodes[i]: m = np.array(nodes[i]["matrix"]).reshape(4, 4).T
        M[i] = up @ m
        for c in nodes[i].get("children", []): walk(c, M[i])
    for i in g.j["scenes"][g.j.get("scene", 0)]["nodes"]: walk(i, np.eye(4))
    ibm = g.acc(g.j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1); return np.array([M[n] @ b for n, b in zip(g.j["skins"][0]["joints"], ibm)])

def seated(q, body, top, low=0, near=.008, slack=.2):
    """Offsets that lay the cloth on the legs when the character sits. The game blends them in."""
    S = pose(body["g"], "sit"); w, inv, f = welded(q); first = np.zeros(len(w), int); first[inv[::-1]] = np.arange(len(inv))[::-1]
    skin = lambda d, at: np.einsum("nk,nkij->nij", d["w"][at] / d["w"][at].sum(1, keepdims=True), S[d["j"][at]])
    apply = lambda m, v: np.einsum("nij,nj->ni", m[:, :3, :3], v) + m[:, :3, 3]
    m = skin(q, first); start = apply(m, w); x = start.copy(); legs = trimesh.Trimesh(apply(skin(body, np.arange(len(body["v"]))), body["v"]), body["f"][(body["v"][body["f"]][..., 1] < top + .06).all(1) & (np.abs(body["v"][body["f"]][..., 2]) < .17).all(1)], process=True)
    share = np.clip((top - w[:, 1]) / .07, 0, 1) * np.clip((w[:, 1] - low) / .06, 0, 1); share = share * share * (3 - 2 * share)
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); deg = np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1)
    mean = lambda a: np.column_stack([np.bincount(e[:, 0], a[e[:, 1], k], len(w)) for k in range(3)]) / deg[:, None]
    for k in range(30):
        p, d, t = nearest(legs, x); out = np.einsum("ij,ij->i", x - p, legs.face_normals[t]) < 0; way = (x - p) / (d[:, None] + 1e-9)
        goal = np.maximum(d - near, 0) * (1 - slack) * .35; mv = -way * goal[:, None]; mv[out] = -way[out] * (d[out] + near)[:, None]
        x = x + share[:, None] * (.3 * mv + .7 * mean(mv)); x = x + share[:, None] * .25 * (mean(x) - x)
    back = np.linalg.inv(m[:, :3, :3]); d = np.einsum("nij,nj->ni", back, x - start); d *= np.minimum(1, .12 / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9)); print("  seated shape moves up to %.3f" % np.linalg.norm(d, axis=1).max())
    q["sit"] = d[inv]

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
    prim = {}
    if "sit" in q: prim["targets"] = [dict(POSITION=arr(f32(q["sit"]), 5126, "VEC3", 34962, True))]
    ind = arr(q["f"].astype(np.uint16).ravel(), 5123, "SCALAR", 34963)
    ibm = arr(f32(g.acc(j["skins"][0]["inverseBindMatrices"])), 5126, "MAT4")
    images = []
    for name, img in (("basecolor", q["base"]), ("normal", q["nm"]), ("rm", q["rm"])):
        file = path.with_name(f"{path.stem.split('_', 1)[1]}_{name}.jpg"); img.save(file, "JPEG", quality=91); images.append(dict(name=name, uri=file.name))  # shared by both fits
    j["skins"][0]["inverseBindMatrices"] = ibm
    j |= dict(accessors=acc, bufferViews=views, images=images, samplers=[{}], textures=[dict(source=i, sampler=0) for i in range(3)],
              materials=[dict(name=path.stem, doubleSided=True, normalTexture=dict(index=1), pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicRoughnessTexture=dict(index=2)))],
              meshes=[dict(name=path.stem, primitives=[dict(attributes=at, indices=ind, material=0, **prim)], **(dict(extras=dict(targetNames=["sit"]), weights=[0.0]) if prim else {}))], buffers=[dict(byteLength=sum(map(len, blobs)))])
    for k in ("extensionsUsed", "extensionsRequired"): j.pop(k, None)
    for n in j["nodes"]:
        if "mesh" in n: n["name"] = path.stem
    head = json.dumps(j, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4); body_ = b"".join(blobs)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body_)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(body_), b"BIN\0") + body_)

def shoes(name, r, q, body, who):
    """One generated shoe becomes a pair on the character's own feet."""
    v, col = body["v"], sample(body["base"], body["uv"]); W = np.zeros((len(v), len(body["g"].j["skins"][0]["joints"]))); np.add.at(W, (np.arange(len(v))[:, None], body["j"]), body["w"])
    drop_unseen(q, .06); a = q["v"].copy(); long = int(np.ptp(a[:, 2]) > np.ptp(a[:, 0])) * 2; end = lambda s: a[a[:, long] * s > .8 * np.abs(a[:, long]).max(), 1].max()
    sign = 1 if end(1) < end(-1) else -1; ahead = a[:, long] * sign; side = a[:, 2 - long] * (sign if long == 0 else -sign)  # ahead, up, right of the wearer: no mirroring
    ahead -= (ahead.min() + ahead.max()) / 2; side -= (side.min() + side.max()) / 2; k = r["length"] / np.ptp(ahead); parts = []
    for right in (True, False):
        s = 1 if right else -1; foot = v[(v[:, 1] < .035) & (v[:, 2] * s > 0)]; toe = foot[foot[:, 0] > np.percentile(foot[:, 0], 85)]; heel = foot[foot[:, 0] < np.percentile(foot[:, 0], 15)]
        d = (toe.mean(0) - heel.mean(0))[[0, 2]]; d /= np.linalg.norm(d); mid = (foot.min(0) + foot.max(0))[[0, 2]] / 2; x, z = ahead * k, side * k * r["wide"] * (1 if right else -1)
        p = np.column_stack([mid[0] + x * d[0] - z * d[1], a[:, 1] * k * r["tall"], mid[1] + x * d[1] + z * d[0]]); p[:, 0] += r.get("x", 0)
        # A shaft stands over the foot it was made for; carry it over to where this leg is.
        for lo in (r.get("shaft", 9),):
            on = p[:, 1] > lo; shin = v[(np.abs(v[:, 2]) < .17) & (v[:, 2] * s > 0)]
            if on.any():
                ys = np.arange(lo, p[on, 1].max() + .01, .01); mids = lambda a: np.array([(a[np.abs(a[:, 1] - y) < .009][:, [0, 2]].min(0) + a[np.abs(a[:, 1] - y) < .009][:, [0, 2]].max(0)) / 2 if (np.abs(a[:, 1] - y) < .009).any() else [np.nan] * 2 for y in ys]); have, want = mids(p), mids(shin); ok = ~np.isnan(have[:, 0]) & ~np.isnan(want[:, 0]); t = np.clip((p[:, 1] - lo) / .03, 0, 1); t = t * t * (3 - 2 * t)
                for k, c in ((0, 0), (1, 2)): p[:, c] += t * np.interp(p[:, 1], ys[ok], (want - have)[ok, k])
        keep = p[:, 1] < r["top"]
        m = np.column_stack([q["n"][:, long] * sign, q["n"][:, 1], q["n"][:, 2 - long] * (sign if long == 0 else -sign) * (1 if right else -1)]); n = np.column_stack([m[:, 0] * d[0] - m[:, 2] * d[1], m[:, 1], m[:, 0] * d[1] + m[:, 2] * d[0]])
        parts.append((p, n, q["uv"], q["f"][keep[q["f"]].all(1)] if right else q["f"][keep[q["f"]].all(1)][:, ::-1]))
    n0 = len(a); q["v"] = np.vstack([parts[0][0], parts[1][0]]); q["n"] = np.vstack([parts[0][1], parts[1][1]]); q["uv"] = np.vstack([q["uv"], q["uv"]]); q["f"] = np.vstack([parts[0][3], parts[1][3] + n0]); used, at = np.unique(q["f"], return_inverse=True)
    q["f"] = at.reshape(-1, 3); q["v"], q["n"], q["uv"] = q["v"][used], q["n"][used], q["uv"][used]
    # Foot and toe bend it; the shaft goes with the shin.
    names = [body["g"].j["nodes"][i]["name"] for i in body["g"].j["skins"][0]["joints"]]; J = np.linalg.inv(body["g"].acc(body["g"].j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]; G = np.zeros((len(q["v"]), len(names))); ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    for S, s in (("Right", 1), ("Left", -1)):
        leg, foot, toe = (names.index(f"mixamorig:{S}{b}") for b in ("Leg", "Foot", "ToeBase")); on = q["v"][:, 2] * s > 0; up = ease((q["v"][:, 1] - J[foot, 1] + .012) / .035); fore = ease((q["v"][:, 0] - J[toe, 0] + .012) / .024) * (1 - up)
        G[on, leg] = up[on]; G[on, toe] = fore[on]; G[on, foot] = (1 - up - fore)[on]
    j = np.argsort(-G, 1)[:, :4]; q["j"], q["w"] = j, np.take_along_axis(G, j, 1); lum = col.mean(1); tri = v[body["f"]]
    ankle = sum(W[:, names.index(f"mixamorig:{S}{b}")] for S in ("Left", "Right") for b in ("Leg", "Foot", "ToeBase", "Toe_End"))
    return (tri[..., 1] < r["bare"]).all(1) & (ankle[body["f"]] > .5).all(1) & (((lum[body["f"]] > 72).sum(1) >= 2) | (tri[..., 1].mean(1) < .036))

def main(name, source, who="female"):
    him = who == "male"; r = RECIPES[name] | (MALE.get(name, {}) if him else {}); h = (lambda y: float(np.interp(y, *HIS_Y))) if him else (lambda y: y)
    body = load(AVATARS / f"{who}-avatar-mobile.glb"); q = load(source); whole = q["uv"], q["f"]; print(name)
    if r["slot"] == "shoes":
        hide = shoes(name, r, q, body, who); q["base"] = pad(q["base"], *whole); return finish(name, r, q, body, who, hide)
    panel = add_back_panel(q, r.get("panel_top", (.055, .075))) if r.get("back_panel") else None
    if "smooth" in r:  # knit relief stays in the normal map; folded geometry does not survive fitting
        w, inv = np.unique(q["v"].round(5), axis=0, return_inverse=True); m = trimesh.Trimesh(w, inv.ravel()[q["f"]], process=False)
        trimesh.smoothing.filter_taubin(m, lamb=.5, nu=.51, iterations=r["smooth"]); q["v"] = np.asarray(m.vertices)[inv.ravel()]
        q["n"] = np.asarray(m.vertex_normals)[inv.ravel()]
    if "cut" in r:  # a generated hand or anything else past the cuff
        q["f"] = q["f"][(np.abs(q["v"][q["f"]][..., 2]) < r["cut"]).all(1)]
    if panel: q["uv"][panel[0]:, 0] += 10  # its mark: whole numbers do not change where a texture is read
    if "unseen" in r: drop_unseen(q, r["unseen"])  # less between the legs, where little is seen but all is needed
    her = load(AVATARS / "female-avatar-mobile.glb") if him else body
    place(q, r); onto_limbs(q, r, her)
    if "lighten" in r: lift_shadows(q, r["lighten"])
    if "unseen" in r and r.get("under_hair") and not him:
        # Small collars start inside her neck; carry their back half behind it, or it is pushed out at the throat.
        x, t = q["v"][:, 0], np.clip((q["v"][:, 1] - .795) / .025, 0, 1) * (np.abs(q["v"][:, 2]) < .07); q["v"][:, 0] = np.where(x < -.012, -.012 + (x + .012) * (1 + .75 * t), x)
    if "unseen" in r: drop_lining(q, trimesh.Trimesh(her["v"], her["f"], process=True), .77, 20)  # what is left of it, seen through the hem
    if him: q["v"] = to_him(q["v"], r)
    if him and r.get("neck_room"): neck_room(q, body, h(.79))
    if him and "lift" in r: q["v"][:, 1] = np.where(np.abs(q["v"][:, 2]) < .5, np.interp(q["v"][:, 1], *r["lift"]), q["v"][:, 1])
    col = sample(body["base"], body["uv"]); v = body["v"]
    hair = (col.sum(1) < 200) & (v[:, 1] > (.80 if him else .655)) & (np.abs(v[:, 2]) < .2)  # not the shadows between the fingers
    if "unseen" in r and not him:  # her throat stays solid, so collars stay outside it
        x, y, z = v[:, 0], v[:, 1], np.abs(v[:, 2]); hair = (col.mean(1) < 81) & (y > .655) & (z < .13) & ~((x > .030) & (z < .052) & (y < .92)) & ~((y < .80) & (x > -.03) & (z < .05))
    faces = ~hair[body["f"]].any(1)
    inside = None if him else r.get("hair_inside")  # hair is worn under a pullover, over a jacket
    solid = trimesh.Trimesh(without_sleeve(v) if him and "reach" in r else v, body["f"] if inside else body["f"][faces], process=True)
    if him and "reach" in r:  # nor the edge of that sleeve itself, which faces along the arm
        c, n = solid.triangles_center, trimesh.Trimesh(v, body["f"], process=False); own = n.face_normals[nearest(n, c, 4)[2]]; z = np.abs(c[:, 2])
        solid = trimesh.Trimesh(solid.vertices, solid.faces[~((z > .165) & (z < .236) & (np.abs(own[:, 2]) > .45))], process=True)
    if r.get("one_layer"): drop_lining(q, solid, h(.77))
    layers = []
    for under in r.get("over", []):
        u = load(OUT / f"{who}_{under}.glb"); lift = trimesh.Trimesh(u["v"], u["f"], process=False); lift.vertices = lift.vertices + lift.vertex_normals * .012
        lift = trimesh.Trimesh(lift.vertices, u["f"], process=True); layers.append(lift)
    free = h(r["skirt"] - .08) if "skirt" in r and "tight" not in r else None
    def push():
        push_out(q, solid, r["gap"], 25, free, find)
        for lift in layers: push_out(q, lift, .002, 25, free, find)
    fine = r.get("fine", 3 if him else 0); find = nearest if fine else trimesh.proximity.closest_point
    if fine: close_gaps(q, within=(h(.10), h(.58)) if r["slot"] == "bottom" else (0, 1))
    for _ in range(2): push()  # one layer at a time: inside the trousers can still be outside the body
    if fine: ease_folds(q, push, fine)
    if "unseen" in r and r["slot"] == "top": calm_collar(q, h(.68))
    if fine and "reach" in r: round_cuffs(q, body, .3685 if him else .376)
    if fine: drop_scraps(q, h(r["y0"] + .06)) if r["slot"] == "top" else drop_scraps(q, 1, 25)
    if fine and r["slot"] == "top": close_gaps(q, .30, (h(.60), h(.775)))  # holes that pushing opened again
    if him and "reach" in r: even_sleeves(q)
    if fine and r["slot"] != "shoes": even_rims(q)
    if "collar" in r and not him: close_collar(q, *r["collar"])
    if "neck" in r and r["slot"] == "top": calm(q, lambda w: np.clip((w[:, 1] - h(.77)) / .015, 0, 1) * (np.abs(w[:, 2]) < .13), 10)
    if fine and r["slot"] == "top":
        p = q["v"]; trunk = np.abs(p[:, 2]) < .165; low = trunk & (p[:, 1] < p[trunk, 1].min() + .10); p[:, 1] -= level(q, -p[:, 1], low, np.arctan2(p[:, 2], p[:, 0]))
        for s in (1, -1) if "reach" in r else ():
            end = p[:, 2] * s > .335; mid = (p[end][:, :2].min(0) + p[end][:, :2].max(0)) / 2; p[:, 2] += s * level(q, p[:, 2] * s, end, np.arctan2(p[:, 1] - mid[1], p[:, 0] - mid[0]), 48, 4, .022)
    if "neck" in r: round_neck(q, h(.785), r["neck"])
    if "inner" in r:  # the modelled-in T-shirt must not come through the chest of the jacket
        lum = sample(q["base"], q["uv"]).mean(1)[q["f"]].min(1); c = q["v"][q["f"]].mean(1); q["f"] = q["f"][~((lum > r["inner"]) & (np.abs(c[:, 2]) > .040) & (c[:, 1] < h(.775)))]
    if "unseen" in r: push_faces(q, solid, .003, h(.785))
    if r.get("under_hair") and not him: tuck_under(q, trimesh.Trimesh(v, body["f"][hair[body["f"]].all(1)], process=False), top=.875 if "unseen" in r else .835)
    if "relief" in r:  # a coarse knit drawn at full depth glitters
        a = np.asarray(q["nm"]).astype(float); a[..., :2] = 127.5 + (a[..., :2] - 127.5) * r["relief"]; a[..., 2] = 127.5 + 127.5 * np.sqrt(np.clip(1 - ((a[..., :2] / 127.5 - 1) ** 2).sum(-1), 0, 1)); q["nm"] = Image.fromarray(a.astype(np.uint8))
    if panel: sew_panel(q, q["uv"][:, 0] > 5)
    if "flatten" in r: q["base"] = flatten(q["base"], r["flatten"], r.get("tint"))
    m = trimesh.Trimesh(q["v"], q["f"], process=False); fixed = m.vertex_normals
    flip = np.einsum("ij,ij->i", fixed, q["n"]) < 0; q["n"] = np.where(flip[:, None], q["n"], fixed)
    if fine: smooth_normals(q)
    if panel:
        mark = q["uv"][:, 0] > 5
        if fine: join_panel(q, mark)
        q["uv"][mark, 0] -= 10
    q["base"] = pad(q["base"], *whole)
    weights(q, body, faces, len(body["g"].j["skins"][0]["joints"]), h(r["skirt"]) if "skirt" in r else None, h, bool(fine) and r["slot"] == "top")
    if "sit" in r: seated(q, body, h(r["sit"]), h(.30) if r["slot"] == "bottom" else -1, .008 if r["slot"] == "bottom" else .020)
    hide = (covered(body, q) | r["hide"](from_him(v) if him else v)[body["f"]].all(1)) & faces
    if "unseen" in r and r["slot"] == "top":  # nothing of her or his own shirt through a buttonhole
        m = trimesh.Trimesh(v.round(5), body["f"], process=False); m.merge_vertices(merge_tex=True, merge_norm=True); adj = m.face_adjacency; low = (v[body["f"]][..., 1] < h(.79)).all(1)
        for _ in range(4): hide |= low & faces & (np.bincount(adj.ravel(), np.repeat(0, 2 * len(adj)) + hide[adj[:, ::-1].ravel()], len(hide)) >= 2)
    if "bare" in r: hide &= (v[body["f"]][..., 1] > h(r["bare"])).all(1)  # seen from below when sitting
    if r["slot"] == "top":  # nothing of the shirt that belongs to the body, not even at the neckline or behind an open collar
        c = sample(body["base"], (body["uv"][body["f"]]).mean(1)); shirt = (c[:, 2] > c[:, 0] - 4) if him else (c.min(1) > 150) & (np.ptp(c, axis=1) < 40); hide |= shirt & ((name in SHIRTLESS) | (v[body["f"]][..., 0] < (-.05 if him else -.025)).all(1)) & (v[body["f"]][..., 1] > h(.62)).all(1) & (v[body["f"]][..., 1] < h(.86)).all(1) & faces
        if not him: hide |= (v[body["f"]][..., 0] < -.028).all(1) & (v[body["f"]][..., 1] > .62).all(1) & (v[body["f"]][..., 1] < .84).all(1) & faces  # her hair falls over it
    pale = r["slot"] == "top" and not him and (v[body["f"]][..., 0] < -.028).all(1) & (v[body["f"]][..., 1] < .84).all(1) & (v[body["f"]][..., 1] > .62).all(1) & (sample(body["base"], body["uv"][body["f"]].mean(1)).mean(1) > 105)  # shirt between the strands
    if r["slot"] == "top" and faces.any():  # skin left out beside a collar ends in teeth, so the throat stays whole
        c = sample(body["base"], body["uv"][body["f"]].mean(1)); t = v[body["f"]].mean(1); hide &= ~((t[:, 0] > (np.where(t[:, 1] < h(.818), -.075, -1) if him and name == "biker_jacket" else -1 if him else -.03)) & ((c[:, 0] > c[:, 2] + 24) & (c.mean(1) > 60) | (name not in SHIRTLESS) & (c.mean(1) > 70) & (t[:, 0] > (-.045 if him else -.02))) & (t[:, 1] > h(.79)) & (np.abs(t[:, 2]) < .085))
    hide = hide | pale
    if name == "biker_jacket" and not him:  # its collar stands away from the back
        t = v[body["f"]]; hide |= (t[..., 0] < .006).all(1) & (t[..., 1] > .76).all(1) & (t[..., 1] < .845).all(1) & (np.abs(t[..., 2]) > .040).all(1) & (sample(body["base"], body["uv"][body["f"]].mean(1)).mean(1) > 105)
    hide &= (np.abs(v[body["f"]][..., 2]) < (.366 if him else .374)).all(1)  # hands are always bare
    if inside: hide |= ~faces & ((v[body["f"]][..., 1] < inside).all(1) | covered(body, q, .12) & (v[body["f"]][..., 1] < .832).all(1))
    finish(name, r, q, body, who, hide)

def finish(name, r, q, body, who, hide):
    """Write the garment and the mask of the body it covers."""
    rm = np.asarray(q["rm"]).copy(); lo = int(255 * r.get("rough", .7)); rm[..., 1] = np.maximum(rm[..., 1], lo)
    if "metal" in r: rm[..., 2] = np.minimum(rm[..., 2], int(255 * r["metal"]))
    q["rm"] = Image.fromarray(rm)
    OUT.mkdir(parents=True, exist_ok=True); save(q, body, OUT / f"{who}_{name}.glb")
    # The game drops a body triangle when its centre falls on a white pixel here.
    from PIL import ImageDraw
    mask = Image.new("L", (2048, 2048)); d = ImageDraw.Draw(mask)
    for t in (body["uv"] % 1)[body["f"][hide]] * 2048: d.polygon([tuple(x) for x in t], fill=255)
    # Slivers can spill onto a neighbouring island: settle every centre pixel.
    c = ((body["uv"] % 1)[body["f"]].mean(1) * 2048).astype(int).clip(0, 2047); px = np.asarray(mask).copy()
    for dy in (-1, 0, 1):  # the game's packed coordinates can land one pixel beside
        for dx in (-1, 0, 1): px[(c[hide][:, 1] + dy).clip(0, 2047), (c[hide][:, 0] + dx).clip(0, 2047)] = 255
    px[c[~hide][:, 1], c[~hide][:, 0]] = 0; mask = Image.fromarray(px)
    got = px[c[:, 1], c[:, 0]] > 0; print("  mask mismatches", int((got != hide).sum()))
    mask.save(OUT / f"{who}_{name}_mask.png")
    print("  triangles", len(q["f"]), "body faces hidden", int(hide.sum()))

if __name__ == "__main__": main(*sys.argv[1:4])
