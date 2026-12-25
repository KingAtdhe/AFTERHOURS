#!/usr/bin/env python3
"""What is hair, skin, top, bottom, shoes on the picture of a whole person.

python tools/whole_regions.py mark [--fast] name ...    -> client/assets/people/whole/<name>_m.png, build/regions_<name>.npz
python tools/whole_regions.py look sheet.jpg name ...   pictures of the result, to be looked at
The zones of tools/whole_zones.py say what may be where; inside them the colours decide,
and a cut through the surface puts the border where the colour changes (graph cut).
A region is one corner of the colour cube, so the map stays small and may be compressed.
"""
import sys, json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy import ndimage as nd
import maxflow
sys.path.insert(0, str(Path(__file__).parent))
import whole_view as V
from whole_zones import ZONES
HERE = Path(__file__).parent; NAMES = ["skin", "hair", "top", "bottom", "shoes", "under", "other"]
CODE = dict(skin=(0, 0, 0), hair=(1, 0, 0), top=(0, 1, 0), bottom=(0, 0, 1), shoes=(0, 1, 1), under=(1, 1, 0), other=(1, 0, 1))
SHOW = dict(skin=(255, 205, 170), hair=(120, 60, 200), top=(60, 170, 90), bottom=(50, 90, 210), shoes=(230, 140, 20), under=(230, 220, 60), other=(150, 150, 150))
L = {n: i for i, n in enumerate(NAMES)}
MARKS = json.loads((Path(__file__).parent / "whole_faces.json").read_text())
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]

def lab(rgb):
    x = np.asarray(rgb, float) / 255; x = np.where(x > .04045, ((x + .055) / 1.055) ** 2.4, x / 12.92) @ np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]]) / [.9505, 1, 1.089]
    f = np.where(x > .008856, np.cbrt(np.maximum(x, 1e-9)), 7.787 * x + 16 / 116); return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)

def texels(name, size):
    h, d = V.load(name); hit, w = V.atlas(d, size); on = hit >= 0; t = dict(h=h, d=d, on=on, hit=hit, w=w)
    f = d["f"][hit[on]]; b = np.column_stack([1 - w[on].sum(1), w[on]]); at = lambda x: (x[f] * b[..., None]).sum(1)
    t["p"] = at(d["v"].astype(float)); t["n"] = at(d["n"].astype(float)); W = np.zeros((len(d["v"]), len(h["names"]))); np.add.at(W, (np.arange(len(W))[:, None], d["j"]), d["w"]); t["W"] = at(W); t["c"] = lab(V.picture(name, size)[on]); return t

def inside(q, poly):
    x, y = q.T; r = np.zeros(len(q), bool)
    for (x0, y0), (x1, y1) in zip(poly, np.roll(poly, -1, 0)):
        k = (y0 > y) != (y1 > y); r[k] ^= x[k] < (x1 - x0) * (y[k] - y0) / (y1 - y0 + 1e-12) + x0
    return r

def allowed(name, t):
    """[texel, region]: may it be here; and the first guess of the colours of each region."""
    z = ZONES[name]; p, W, h = t["p"], t["W"], t["h"]; J = {k: np.array(v) for k, v in h["joints"].items()}; ids = {n: i for i, n in enumerate(h["names"])}; n = len(p); y = p[:, 1]; m = .012
    A = np.zeros((n, 7), bool); S = np.zeros((n, 7), bool); part = lambda *k: W[:, [i for x, i in ids.items() if any(s in x for s in k)]].sum(1)
    armed = part("Arm", "Hand") > .5; hand = part("Hand") > .6; head = (W[:, ids["Head"]] > .5) | (y > J["Head"][1] + .02); leg = ~armed & ~head
    side = np.where(p[:, 2] > 0, 1, -1); s = np.where(side > 0, np.linalg.norm(p - J["RightArm"], axis=1) / np.linalg.norm(J["RightHand"] - J["RightArm"]), np.linalg.norm(p - J["LeftArm"], axis=1) / np.linalg.norm(J["LeftHand"] - J["LeftArm"]))
    body = z.get("dress", False); low = "top" if body else "bottom"; waist = z.get("w", 0); ends, starts = waist if isinstance(waist, tuple) else (waist, waist); legs, shoe, sleeve, neck =  z["l"], z["s"], z["a"], z["n"]; nb = z.get("b", neck + .03); leg_is = z.get("tights", "skin")
    # trunk and legs
    k = leg; up = k & (y > ends - .02) if not body else k & (y > legs - .02); A[up, L["top"]] = 1; A[up & (np.abs(p[:, 2]) < .065) & ((t["n"][:, 0] > -.1) | (y > .78)), L["under"]] = "under" in z
    front = t["n"][:, 0] > -.1; bare = k & (y > np.where(front, neck, nb)); A[bare & ((np.abs(p[:, 2]) < .075) | (sleeve < .1) | ("a0" in z)), L["skin"]] = 1
    if not body: d = k & (y < starts + .02) & (y > legs - .02); A[d, L["bottom"]] = 1
    d = k & (y < legs + .02) & (y > shoe - .02); A[d, L[leg_is]] = 1
    d = k & (y < shoe + .02); A[d, L["shoes"]] = 1
    if z.get("sandal"): A[k & (y < shoe + .02), L["skin"]] = 1
    if z.get("midriff"): A[k & (np.abs(y - ends) < .03), L["skin"]] = 1
    # arms
    k = armed; cloth = L[z.get("sleeves", "top")]; A[k & (s < sleeve + .10) & ~hand, cloth] = 1; A[k & (s > sleeve - .10), L["skin"]] = 1; A[hand] = 0; A[hand, L["skin"]] = 1
    if "a0" in z: A[k & (s < z["a0"]), L["skin"]] = 1
    # head
    A[head] = 0; A[head, L["hair"]] = 1; A[head, L["skin"]] = 1
    A[head & (y < J["Head"][1] + .012), L["top"]] = z.get("high") == "top"; A[head & (y < J["Head"][1] + .012) & (np.abs(p[:, 2]) < .042), L["under"]] = z.get("high") == "under"
    if z.get("bald"): A[head, L["hair"]] = 0
    A[~armed & (y > z.get("h", .85)) & (y < .9) | armed & (y > z.get("h", .85)) & (s < .45) & bool(z.get("loose", False)), L["hair"]] = 1; A[(np.abs(p[:, 2]) < .02) & (p[:, 0] > 0) & (y < .815) & ~head, L["hair"]] = 0
    P = np.array(MARKS[name])[OVAL] if name in MARKS else None; face = head & inside(p[:, [2, 1]], P) & (t["n"][:, 0] > .25) & (p[:, 0] > J["Head"][0]); core = head & inside(p[:, [2, 1]], P.mean(0) + (P - P.mean(0)) * [.62, .55]) & (t["n"][:, 0] > .35) & (p[:, 0] > J["Head"][0] + .02)
    brows = np.array(MARKS[name])[[105, 334], 1].mean(); mouth = np.array(MARKS[name])[[13, 14], 1].mean(); core &= y < brows + .004; t["face"] = face & (y < brows + .02); A[core] = 0; A[core, L["skin"]] = 1
    if not z.get("beard"):  # the shadow under a chin is no hair
        jaw = (p[:, 0] > J["Head"][0] + .012) & (y < mouth + .012) & (y > J["Neck"][1] - .01) & (np.abs(p[:, 2] - P[:, 0].mean()) < np.ptp(P[:, 0]) * .36) & ~armed; A[jaw, L["hair"]] = 0; A[jaw & ~A.any(1), L["skin"]] = 1
    ears = head & (y > P[:, 1].max() + .012); A[ears, L["skin"]] = z.get("bald", False) or z.get("shaved", False)
    A[head & (p[:, 0] < J["Head"][0] - .035) & (y > J["Head"][1] + .035), L["skin"]] = z.get("bald", False) or z.get("shaved", False)
    if z.get("glasses"):
        eyes = np.array(MARKS[name])[[33, 263, 159, 386, 168]]; g = head & (p[:, 0] > J["Head"][0] + .005) & (np.abs(y - eyes[:, 1].mean()) < .022); f_ = g & (np.abs(p[:, 2] - eyes[:, 0].mean()) < abs(eyes[0, 0] - eyes[1, 0]) * .5 + .012); A[f_] = 0; A[f_, L["skin"]] = 1; dark = f_ & (t["c"][:, 0] < 27) & (np.hypot(t["c"][:, 1], t["c"][:, 2]) < 14); A[dark] = 0; A[dark, L["other"]] = 1
    def boxes(key):
        for region, f, y0, y1, z0, z1, *hard in z.get(key, []):   # f: front, back, all, arm (then y is the way along the arm)
            a = np.abs(p[:, 2]) if z0 >= 0 else p[:, 2]; q = armed & (s > y0) & (s < y1) if f == "arm" else (a > z0) & (a < z1) & (y > y0) & (y < y1) & (~armed | (region == "hair")) & ({"front": t["n"][:, 0] > -.05, "back": t["n"][:, 0] < .05, "all": True}[f])
            if hard and hard[0] == "maybe": A[q, L[region]] = 1
            elif hard and hard[0] == "not": A[q, L[region]] = 0
            else: A[q] = 0; A[q, L[region]] = 1
    boxes("boxes")
    chin = np.array(MARKS[name])[152, 1]; far = np.hypot(p[:, 0] - J["Neck"][0], p[:, 2]); throat = ~armed & ~head & (y > J["Neck"][1] + .004) & (far < .062); A[throat, L["skin"]] = 1
    if z.get("tall"): k = head & (y < J["Head"][1] + .05) & ((far > .046) | (p[:, 0] < J["Head"][0] - .03)) & (p[:, 0] < J["Head"][0] + .02); A[k, L["top"]] = 1; A[k, L["under"]] |= z.get("tall") == "under"
    if not z.get("hood"): f_ = (y > chin - .004) & (p[:, 0] > J["Head"][0]) & (np.abs(p[:, 2]) < .036) & ~armed; A[f_, L["skin"]] = 1; A[f_ & (y > chin), L["hair"]] |= bool(z.get("beard"))
    if not z.get("hood"): A[(y > chin + .001) & (p[:, 0] > J["Head"][0] - .005) & (np.abs(p[:, 2]) < .036) & ~armed, 2:6] = 0
    if z.get("beard") and z.get("bald"): A[head & (y > mouth + .022), L["hair"]] = 0   # a white beard, and the light on a bald head
    if z.get("scarf"): # a headscarf counts as hair, down to where it lies on the clothes
        q = ~armed & ~head & (y > z["h"] - .008) & (y < chin) & (far < .053); A[q, L["hair"]] = 1; A[q, L["skin"]] = 0; q &= (y > z["h"] + .012) & (far < .046); A[q] = 0; A[q, L["hair"]] = 1; q = head & (y < chin - .001) | head & ~face & (y < J["Head"][1] + .05); A[q] = 0; A[q, L["hair"]] = 1
    boxes("late")   # after the rules for face and throat: collars and chins that these get wrong
    A[~A.any(1), L["top"]] = 1; return A

def colours(c, on, k=5, seed=0):
    from sklearn.mixture import GaussianMixture
    x = c[on]; r = np.random.default_rng(seed); x = x[r.choice(len(x), min(len(x), 4000), replace=False)]
    if len(x) < 40: return None
    return GaussianMixture(min(k, len(x) // 20), covariance_type="full", reg_covar=6.0, random_state=0).fit(x)

def links(t, size):
    """Neighbours on the surface: next to each other in the picture, or across a seam."""
    index = np.full((size, size), -1); index[t["on"]] = np.arange(len(t["p"])); pairs = []
    for dy, dx in ((0, 1), (1, 0)):
        a, b = index[:size - dy, :size - dx].ravel(), index[dy:, dx:].ravel(); k = (a >= 0) & (b >= 0); pairs.append(np.column_stack([a[k], b[k]]))
    e = np.vstack(pairs); far = np.linalg.norm(t["p"][e[:, 0]] - t["p"][e[:, 1]], axis=1); step = np.median(far); e = e[far < step * 5]
    full = nd.binary_erosion(t["on"], iterations=1); rim = ~full[t["on"]]; deg = np.bincount(e.ravel(), minlength=len(t["p"])); rim |= deg < 4; r = np.nonzero(rim)[0]
    tree = cKDTree(t["p"][r]); d, i = tree.query(t["p"][r], k=6, distance_upper_bound=step * 2.5); a = np.repeat(r, 6).reshape(-1, 6); ok = np.isfinite(d) & (d >= 0); b = r[np.where(ok, i, 0)]; ok &= (a != b); s = np.column_stack([a[ok], b[ok]]); s = np.unique(np.sort(s, 1), axis=0)
    return np.vstack([e, s]), step

def cut(t, A, size, rounds=2, name=""):
    e, step = links(t, size); c = t["c"]; diff = ((c[e[:, 0]] - c[e[:, 1]]) ** 2).sum(1); np.random.seed(0); w = 1.2 + 14 * np.exp(-diff / (2 * max(np.mean(diff), 6)))
    lone = A.sum(1) == 1; lab_ = np.where(lone, A.argmax(1), -1); models = {}
    seeds = lambda k: lone & (lab_ == k)
    skin = t["face"] & (A[:, 0]) & lone; ref = np.median(c[skin], 0)
    now = None
    for turn in range(rounds + 1):
        cost = np.zeros((len(c), 7), np.float32)
        for k in range(7):
            on = seeds(k) if now is None else (now == k); on2 = on if on.sum() > 200 else (A[:, k] & (A.sum(1) <= 2))
            if A[:, k].any():
                g = colours(c, on2 if on2.sum() > 60 else A[:, k]); models[k] = g; cost[:, k] = np.clip(-g.score_samples(c) if g else 12, 4, 22) * 1.0
        cost[~A] = 400
        if now is None: now = cost.argmin(1)
        for sweep in range(2 if turn == rounds else 1):
            for k in range(7):
                if not A[:, k].any(): continue
                now = expand(now, k, cost, e, w)
    return now

def expand(now, k, cost, e, w):
    n = len(now); g = maxflow.Graph[float](n, len(e)); g.add_nodes(n); mine = cost[np.arange(n), now].astype(float); want = cost[:, k].astype(float); mine[now == k] = 1e6   # source side keeps
    a, b = e.T; la, lb = now[a], now[b]; keep = (la != lb) * w; ab = (la != k) * w; ba = (lb != k) * w  # V(la,lb) V(la,k) V(k,lb)
    # E(x): x=0 keep, 1 take k: E00=keep, E01=ab, E10=ba, E11=0
    t1, t0 = want.copy(), mine.copy(); np.add.at(t1, a, ba - keep); np.add.at(t1, b, 0 * keep); np.add.at(t1, b, -ba * 1.0)
    # standard split: E = E00 + (E10-E00) xa + (E11-E10) xb + (E01+E10-E00-E11) (1-xa) xb
    pair = np.maximum(ab + ba - keep, 0); g.add_edges(a, b, pair, np.zeros(len(a))); low = np.minimum(t0, t1); g.add_grid_tedges(np.arange(n), t1 - low, t0 - low); g.maxflow(); took = g.get_grid_segments(np.arange(n)); return np.where(took, k, now)

def clean(now, e, A, least):
    """Small islands join what is round them, where that is allowed."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    for _ in range(2):
        s = e[now[e[:, 0]] == now[e[:, 1]]]; n = len(now); _, piece = connected_components(coo_matrix((np.ones(len(s)), (s[:, 0], s[:, 1])), (n, n)), directed=False); big = np.bincount(piece)
        d = e[piece[e[:, 0]] != piece[e[:, 1]]]; d = np.vstack([d, d[:, ::-1]]); d = d[big[piece[d[:, 0]]] < least]; votes = np.zeros((len(big), 7)); np.add.at(votes, (piece[d[:, 0]], now[d[:, 1]]), 1); k = (big < least) & (votes.sum(1) > 0); new = votes.argmax(1); m = k[piece]; now = np.where(m, new[piece], now)
    return now

def mark(name, fast=False):
    size = 512 if fast else 1024; t = texels(name, size); A = allowed(name, t); now = cut(t, A, size, name=name); e, _ = links(t, size); now = clean(now, e, A, 60 * (size // 512) ** 2)
    J = t["h"]["joints"]; p = t["p"]; chin = np.array(MARKS[name])[152, 1]; near = (p[:, 1] > J["Neck"][1] - .01) & (p[:, 1] < chin - .002) & (np.hypot(p[:, 0] - J["Neck"][0], p[:, 2]) < .085)
    for _ in range(size // 1024):   # the last skin before a collar holds the collar's colour
        for a, b in (e.T, e.T[::-1]): k = (now[a] == 0) & near[a] & np.isin(now[b], (2, 3, 5)); now[a[k]] = now[b[k]]
    full = np.full((size, size), 0, np.uint8); full[t["on"]] = now; near = nd.distance_transform_edt(~t["on"], return_distances=False, return_indices=True); full = full[near[0], near[1]]  # past the edge of each piece
    np.savez_compressed(V.BUILD / f"regions_{name}.npz", r=full); Image.fromarray((np.array([CODE[x] for x in NAMES], np.uint8) * 255)[full]).quantize(8, method=0).convert("RGB").save(V.PICTURES / f"{name}_m.png", optimize=True)
    print(name, {x: round(float((now == i).mean()), 3) for i, x in enumerate(NAMES) if (now == i).any()}, flush=True)

def sums(names):
    """The usual colour of every region, for client/actor/whole_data.gd."""
    store = HERE / "whole_colours.json"; all_ = json.loads(store.read_text()) if store.exists() else {}
    for n in names:
        r = np.load(V.BUILD / f"regions_{n}.npz")["r"]; size = len(r); t = texels(n, size); allowed(n, t); x = V.picture(n, size)[t["on"]] / 255.; v = x; r = r[t["on"]]; y = t["p"][:, 1]; J = t["h"]["joints"]; row = {}
        face = t["face"]; row["face"] = np.median(v[face & (r == 0)], 0).round(3).tolist(); ids = t["h"]["names"]; limbs = (r == 0) & (y < J["Neck"][1])
        if limbs.sum() > 300: row["skin"] = np.median(v[limbs], 0).round(3).tolist()
        for i, k in enumerate(NAMES):
            on = r == i   # with a white shirt and black lapels in one region it is the shirt that takes the colour
            if k in ("skin", "other") or on.mean() < .004: continue
            g = v[on] @ [.3, .59, .11]; wide = np.percentile(g, 90) - np.percentile(g, 10) > .6; mid = (g > np.percentile(g, 60 if wide else 20)) & (g < np.percentile(g, 95 if wide else 85)); row[k] = v[on][mid].mean(0).round(3).tolist() + [round(float(np.percentile(g, 90) - np.percentile(g, 10)), 3)]
        P = np.array(Image.open(V.BUILD / f"paint_{n}.png")).astype(float) / 255; s = P.shape[0]; f = P[:, :s]; f = f @ [.3, .59, .11]
        row["face_light"] = [round(float((f * P[:, s:2 * s, c]).sum() / max(P[:, s:2 * s, c].sum(), 1e-6)), 3) for c in (0, 1)]; all_[n] = row; print(n, row)
    store.write_text("{" + ",\n".join(f'"{k}":' + json.dumps(all_[k], separators=(",", ":")) for k in sorted(all_)) + "}\n")
    (HERE.parent / "client/actor/whole_data.gd").write_text("extends RefCounted\n## Written by tools/whole_regions.py sums: the usual colour of every region of each whole\n## person (the fourth number is how much it varies).\nconst COLOURS := {\n" + ",\n".join(f'"{k}":' + json.dumps(all_[k], separators=(",", ":")) for k in sorted(all_)) + "}\n")

def look(out, names, high=640, turns=(0, 180), box=(0, .98), wide=250):
    rows = []
    for n in names:
        _, d = V.load(n); r = np.load(V.BUILD / f"regions_{n}.npz")["r"]; c = np.array([SHOW[x] for x in NAMES], np.uint8)[r]; pic = V.picture(n); rows.append(V.views(d, [c], turns, high, box, wide, .45)); 
        if "--both" in sys.argv: rows.append(V.views(d, [pic], turns, high, box, wide))
    Image.fromarray(np.hstack(rows)).save(out, quality=88)

if __name__ == "__main__":
    args = [a for a in sys.argv[2:] if not a.startswith("--")]
    if sys.argv[1] == "mark":
        for n in args: mark(n, "--fast" in sys.argv)
    elif sys.argv[1] == "sums": sums(args)
    else: look(args[0], args[1:])
