#!/usr/bin/env python3
"""What another head or other clothes need to know about a whole person (client/actor/whole_mix.gd).

python tools/whole_parts.py measure name ...   -> build/parts_<name>.bin, packed by tools/pack_whole.gd
Neck table: round the neck, how far out its skin or collar lies, what it is and its colour.
Trunk table: seen from a point inside the chest, how far out the clothes are in every
direction, without hair. Long hair of somebody else is laid on that.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
sys.path.insert(0, str(Path(__file__).parent))
import whole_view as V
from whole_regions import NAMES, MARKS
SIDES, STEPS = 32, 28            # neck: round and up
LOW, HIGH = -.045, .075          # of the neck table, from the neck joint
ROUND, UP = 64, 40               # trunk table: round, and from straight down to straight up
L = {n: i for i, n in enumerate(NAMES)}

def points(name):
    h, d = V.load(name); r = np.load(V.BUILD / f"regions_{name}.npz")["r"]; size = len(r); hit, w = V.atlas(d, size); on = hit >= 0; f = d["f"][hit[on]]; b = np.column_stack([1 - w[on].sum(1), w[on]]); at = lambda x: (x[f] * b[..., None]).sum(1)
    W = np.zeros((len(d["v"]), len(h["names"]))); np.add.at(W, (np.arange(len(W))[:, None], d["j"]), d["w"]); arm = [i for i, x in enumerate(h["names"]) if ("Arm" in x or "Hand" in x)]
    return h, at(d["v"].astype(float)), at(d["n"].astype(float)), r[on], V.picture(name, size)[on] / 255., at(W[:, arm]).sum(1)

def flags(name):
    """For every point what its triangles show: 1 hair, 2 skin, 4 clothes, 8 other."""
    h, d = V.load(name); r = np.load(V.BUILD / f"regions_{name}.npz")["r"]; hit, _ = V.atlas(d, len(r)); on = hit >= 0; bit = np.array([2, 1, 4, 4, 4, 4, 8])[r[on]]; F = np.zeros((len(d["f"]), 4), int)
    for i, b in enumerate((1, 2, 4, 8)): np.add.at(F[:, i], hit[on][bit == b], 1)
    F = F > np.maximum(F.sum(1, keepdims=True) * .04, 1); none = ~F.any(1); q = np.floor(d["uv"][d["f"][none]].mean(1) % 1 * len(r)).astype(int); F[none, np.array([1, 0, 2, 2, 2, 2, 3])[r[q[:, 1], q[:, 0]]]] = True
    out = np.zeros((len(d["v"]), 4), bool)
    for k in range(3): np.logical_or.at(out, d["f"][:, k], F)
    return (out * [1, 2, 4, 8]).sum(1).astype("u1")

def middle(J, y):
    """The middle line of the neck: from the neck joint to the head joint and on."""
    a, b = J["Neck"], J["Head"]; t = (y - a[1]) / (b[1] - a[1]); return a[0] + np.clip(t, -1, 1.4) * (b[0] - a[0]), a[2] * 0

def fill(a, ok, wrap):
    """Empty cells take a smooth mean of the full ones round them."""
    a = np.where(ok[..., None] if a.ndim > 2 else ok, a, 0).astype(float); k = ok.astype(float); mode = ["nearest", "wrap"] if wrap else "nearest"; out = a.copy(); done = ok.copy()
    for s in (.7, 1.5, 3, 6, 12, 30):
        g = nd.gaussian_filter(k, s, mode=mode); v = np.stack([nd.gaussian_filter(a[..., i], s, mode=mode) for i in range(a.shape[-1])], -1) if a.ndim > 2 else nd.gaussian_filter(a, s, mode=mode)
        new = ~done & (g > .02); out[new] = (v[new] / g[new][:, None]) if a.ndim > 2 else v[new] / g[new]; done |= new
    return out

def measure(name):
    h, p, n, r, c, arm = points(name); J = {k: np.array(v) for k, v in h["joints"].items()}; y0 = J["Neck"][1]
    cx, cz = middle(J, p[:, 1]); q = np.column_stack([p[:, 0] - cx, p[:, 2] - cz]); far = np.hypot(*q.T); side = ((np.arctan2(q[:, 1], q[:, 0]) / (2 * np.pi)) % 1 * SIDES).astype(int) % SIDES; step = np.floor((p[:, 1] - y0 - LOW) / (HIGH - LOW) * STEPS).astype(int)
    near = (step >= 0) & (step < STEPS) & (arm < .3) & ((n[:, [0, 2]] * q).sum(1) > 0); R = np.zeros((STEPS, SIDES)); K = np.zeros((STEPS, SIDES), int); C = np.zeros((STEPS, SIDES, 3)); cell = step * SIDES + side
    cloth = near & np.isin(r, [L["top"], L["under"], L["bottom"], L["shoes"]]) & (far < .11); skin = near & (r == L["skin"]) & (far < .075)
    for k in np.unique(cell[cloth | skin]):
        a, b = (cell == k) & skin, (cell == k) & cloth; i, j = divmod(k, SIDES)
        if a.sum() > 5 and a.sum() >= b.sum() * .5: R[i, j] = np.percentile(far[a], 40); K[i, j] = 1; C[i, j] = np.median(c[a], 0)
        elif b.sum() > 5: R[i, j] = np.percentile(far[b], 25); K[i, j] = 2; C[i, j] = np.median(c[b], 0)
    # where the neck is: as far up as it does not widen to the chin
    slim = np.array([np.min(R[:, j][K[:, j] == 1]) if (K[:, j] == 1).any() else .045 for j in range(SIDES)]); slim = np.minimum(nd.percentile_filter(slim, 50, 7, mode="wrap") * 1.0, .06)
    for j in range(SIDES):
        on = np.nonzero(K[:, j] == 1)[0]; on = on[on >= (STEPS * .25)]; bad = [i for i in on if R[i, j] > slim[j] * 1.32 + .004]
        if bad and min(bad) > STEPS * .3: K[min(bad):, j][K[min(bad):, j] == 1] = 3   # chin, ears: not the neck any more
    ok = K > 0; Rf = fill(R, (K == 1) | (K == 2), True); Cf = fill(C, K == 1, True); Rf = nd.gaussian_filter(Rf, [.5, .6], mode=["nearest", "wrap"])
    mid = np.zeros(SIDES); lo, hi = int(STEPS * .28), int(STEPS * .72)   # the bare neck itself, whatever stands round it
    for j in range(SIDES):
        on = [i for i in range(lo, hi) if K[i, j] == 1]
        if on: mid[j] = np.median(R[on, j])
    usual = np.median(mid[mid > 0]) if (mid > 0).sum() > 4 else (.041 if h["who"] == "female" else .048); usual = float(np.clip(usual, .034, .062)); mid = np.where((mid > usual * .7) & (mid < usual * 1.25), mid, 0); neck = nd.gaussian_filter1d(fill(mid[None], mid[None] > 0, True)[0] if (mid > 0).any() else np.full(SIDES, usual), 1, mode="wrap")
    tone = np.median(C[K == 1], 0) if (K == 1).sum() > 30 else np.zeros(3)
    face = np.array(json.loads((Path(__file__).parent / "whole_colours.json").read_text())[name]["face"])
    if tone @ [.3, .59, .11] < face @ [.3, .59, .11] * .80: tone = face * [.86, .83, .81]   # only the shadow under the chin was seen
    dark = (C @ [.3, .59, .11] < .66 * (tone @ [.3, .59, .11])) & (K == 1) & (np.arange(STEPS)[:, None] > STEPS * .5); K[dark] = 3   # the edge of a beard, the shadow of the chin
    # lobes of the ears, if they are not under the hair
    F = np.array(MARKS[name]); ears = []
    for sg in (1, -1):
        near = (r == L["skin"]) & (p[:, 1] > F[13, 1] - .004) & (p[:, 1] < F[4, 1] + .008) & (np.abs(p[:, 0] - J["Head"][0] - .004) < .024) & (p[:, 2] * sg > .032) & (p[:, 2] * sg < .062) & (n[:, 2] * sg > .1)
        if near.sum() < 60: continue
        z = np.percentile(p[near, 2] * sg, 97); at = near & (p[:, 2] * sg > z - .004); e = np.median(p[at], 0); low = np.percentile(p[at, 1], 8); veil = (r == L["hair"]) & (np.abs(p[:, 0] - e[0]) < .010) & (np.abs(p[:, 1] - low) < .012) & (p[:, 2] * sg > z - .002)
        if veil.sum() < 40: ears.append([round(float(e[0]), 5), round(float(low), 5), round(float(z), 5)])
    # an even piece of skin in the picture, for the throat that is put in
    pic = V.picture(name, 1024) / 255.; reg = np.load(V.BUILD / f"regions_{name}.npz")["r"]; hit, _ = V.atlas(V.load(name)[1], 1024); calm = nd.uniform_filter((pic - nd.uniform_filter(pic, (9, 9, 1))) ** 2, (9, 9, 1)).sum(-1) + (nd.minimum_filter((reg == L["skin"]) & (hit >= 0), 11) == 0) * 9
    goal = tone if tone.any() else np.median(c[(r == L["skin"]) & (p[:, 1] > J["Neck"][1])], 0); calm = calm + .02 * ((nd.uniform_filter(pic, (9, 9, 1)) - goal) ** 2).sum(-1); at = np.unravel_index(calm.argmin(), calm.shape); swatch = [(at[1] + .5) / 1024, (at[0] + .5) / 1024] + pic[at[0] - 4:at[0] + 5, at[1] - 4:at[1] + 5].mean((0, 1)).tolist()
    # the trunk
    P = np.array([J["Spine2"][0] * .5 + J["Neck"][0] * .5, J["LeftArm"][1] - .085, 0]); u = p - P; m = np.linalg.norm(u, axis=1); a = (np.arctan2(u[:, 2], u[:, 0]) / (2 * np.pi)) % 1; e = np.arcsin(u[:, 1] / m) / np.pi + .5; ai = (a * ROUND).astype(int) % ROUND; ei = np.clip((e * UP).astype(int), 0, UP - 1); cell = ei * ROUND + ai
    body = (arm < .75) & (r != L["hair"]) & (p[:, 1] < J["Head"][1] - .012) & (p[:, 1] > J["Hips"][1] - .1); T = np.zeros((UP, ROUND)); 
    order = np.argsort(m); order = order[body[order]]; cells, counts = np.unique(cell[order], return_counts=True); s = np.argsort(cell[order], kind="stable"); at = 0
    for k, cnt in zip(cells, counts):
        got = m[order][s[at:at + cnt]]; at += cnt
        if cnt > 4: T[k // ROUND, k % ROUND] = np.percentile(got, 85)
    hair = np.zeros((UP, ROUND)); on = (r == L["hair"]) & (p[:, 1] < J["Head"][1]); np.add.at(hair, (ei[on], ai[on]), 1)
    Tf = nd.gaussian_filter(fill(T, T > 0, True), .7, mode=["nearest", "wrap"]); low = float(p[r == L["hair"], 1].min()) if (r == L["hair"]).any() else 1.0
    head = dict(sides=SIDES, steps=STEPS, low=LOW, high=HIGH, round=ROUND, up=UP, centre=P.tolist(), hair_low=low, tone=tone.round(3).tolist(), ears=ears if len(ears) == 2 else [], swatch=[round(float(x), 5) for x in swatch], throat=np.asarray(goal).round(3).tolist(), missing=int(((T == 0) & (hair > 20)).sum())); b = json.dumps(head).encode()
    np.savez(V.BUILD / f"parts_{name}.npz", R=R, K=K, C=C, Rf=Rf, Cf=Cf, T=T, Tf=Tf, hair=hair)
    (V.BUILD / f"parts_{name}.bin").write_bytes(struct.pack("<I", len(b)) + b + Rf.astype("<f4").tobytes() + neck.astype("<f4").tobytes() + K.astype("u1").tobytes() + np.clip(Cf * 255 + .5, 0, 255).astype("u1").tobytes() + Tf.astype("<f4").tobytes() + flags(name).tobytes())
    print(name, "neck skin cells", int((K == 1).sum()), "collar", int((K == 2).sum()), "hair down to %.3f, holes under it %d" % (low, head["missing"])); return K

if __name__ == "__main__":
    for x in [a for a in sys.argv[2:] if a[0] != "-"]:
        K = measure(x)
        if "--show" in sys.argv: print("\n".join("".join(" .#^"[k] for k in row) for row in K[::-1]))
