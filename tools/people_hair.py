#!/usr/bin/env python3
"""Hairstyles as separate meshes, combed over the shared head.

python tools/people_hair.py <work folder> <out.bin>
godot --headless --path client -s ../tools/build_hair.gd -- <out.bin>
A lock grows from the scalp, follows the comb and gravity, and slides over head
and shoulders; every lock becomes a curved, tapering ribbon. Braids and locs are
round. All styles are combed on the woman's head and carried over to the man's.
UV: u across a lock (one of LANES pictures side by side), v from root to tip.
UV2: distance from the root (for light movement and root shade), lock number.
"""
import json, struct, sys
from pathlib import Path
import numpy as np, trimesh
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import nearest
from people_paint import scalp, vertex_normals, ease

LANES = 4
UP = np.array([0, 1.0, 0])
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

class Comb:
    def __init__(s, work):
        h = dict(np.load(work / "heads_uv.npz")); b = np.load(work / "body_uv.npz"); s.v, s.f = h["v_asi"], h["f"]; nb = len(b["female"]); s.head = trimesh.Trimesh(s.v, s.f, process=False); s.body = trimesh.Trimesh(b["female"] + vertex_normals(b["female"], b["f"]) * .010 * ease((.835 - b["female"][:, 1:2]) / .015), b["f"], process=False)
        eyes = np.mean([h["v_asi"][h["r_eye" + e][1]][:, 1].mean() for e in "RL"]); mouth = h["v_asi"][h["r_lips"][3]][:, 1].mean(); s.line = lambda p: scalp(p, mouth, eyes); s.eye = eyes
        # Dense even points on the scalp with their distance inside the hairline.
        rng = np.random.default_rng(11); area = s.head.area_faces; k = rng.choice(len(s.f), 60000, p=area / area.sum()); a = rng.random((60000, 2)); a[a.sum(1) > 1] = 1 - a[a.sum(1) > 1]; t = s.head.triangles[k]; p = t[:, 0] + a[:, :1] * (t[:, 1] - t[:, 0]) + a[:, 1:] * (t[:, 2] - t[:, 0]); d = s.line(p); ear = (np.abs(p[:, 2]) > .046) & (p[:, 1] < .912); s.p, s.n, s.d = p[(d > 0) & ~ear], s.head.face_normals[k][(d > 0) & ~ear], d[(d > 0) & ~ear]
        s.crown = np.array([-.030, .966, 0])

    def roots(s, count, keep=None, seed=1, edge=.0015):
        """Evenly spread roots, first those along the hairline."""
        on = s.d > edge
        if keep is not None: on &= keep(s.p)
        p, n = s.p[on], s.n[on]; rng = np.random.default_rng(seed); first = rng.integers(len(p)); pick = [first]; far = np.linalg.norm(p - p[first], axis=1)
        for _ in range(count - 1): i = int(far.argmax()); pick.append(i); far = np.minimum(far, np.linalg.norm(p - p[i], axis=1))
        return p[pick], n[pick]

    def grow(s, p, n, d, length, steps=12, fall=.25, lift=.004, body=.0, hold=0.0, wave=None, stiff=0.0):
        """Paths of locks: (count, steps + 1, 3) and their outward normals."""
        count = len(p); length = np.broadcast_to(length, count); lift = np.broadcast_to(lift, count); step = (length / steps)[:, None]; x = p + n * .0012; d = unit(d - n * (d * n).sum(1, keepdims=True) * (1 - hold)); X, N = [x], [n]; normal = n
        for k in range(steps):
            t = (k + 1) / steps; pull = fall * (.4 + .6 * t); d = unit(d + pull * -UP * (1 - stiff)); y = x + d * step
            for solid, gap in ((s.head, lift * min(1, .35 + 1.6 * t)), (s.body, np.full(count, .004) + lift * .5)):
                q, dist, tri = nearest(solid, y, 12); m = solid.face_normals[tri]; side = np.einsum("ij,ij->i", y - q, m); need = gap - side; push = (need > 0) & (dist < .04); y = np.where(push[:, None], y + m * need[:, None], y)
                if solid is s.head: near = np.exp(-np.maximum(side, 0) / .02)[:, None]; normal = unit(m * near + unit(normal + .3 * m) * (1 - near))
                else: close = np.exp(-np.maximum(side, 0) / .02)[:, None] * (dist < .05)[:, None]; normal = unit(normal * (1 - close) + m * close)
            d = unit(.55 * d + .45 * unit(y - x)); x = y; X.append(x); N.append(normal)
        X, N = np.stack(X, 1), np.stack(N, 1); X[:, 1:-1] = (X[:, :-2] + 2 * X[:, 1:-1] + X[:, 2:]) / 4; return X, N

def ribbons(X, N, width, seed=0, bulge=.32, taper=.35, tip=.75, root=.7, wave=0, turns=3.0, twist=0.0):
    """Ribbons three points wide, bent outwards in the middle."""
    c, n = X.shape[:2]; rng = np.random.default_rng(seed); t = np.linspace(0, 1, n); T = unit(np.gradient(X, axis=1)); S = unit(np.cross(T, N)); M = unit(np.cross(S, T)); width = np.broadcast_to(width, c)[:, None]; w = width * np.interp(t, (0, .22, tip, 1), (root, 1, .92, taper))
    if wave: phase = rng.uniform(0, 6.28, c)[:, None]; k = 2 * np.pi * turns * t; amount = wave * np.interp(t, (0, .25, 1), (0, .6, 1)); X = X + (S * np.sin(k + phase)[..., None] + M * np.cos(k + phase)[..., None] * .55) * amount[:, None]; T = unit(np.gradient(X, axis=1)); S = unit(np.cross(T, M)); M = unit(np.cross(S, T))
    if twist: a = twist * np.sin(t * 5 + rng.uniform(0, 6.28, c)[:, None]); S, M = S * np.cos(a)[..., None] + M * np.sin(a)[..., None], M * np.cos(a)[..., None] - S * np.sin(a)[..., None]
    P = np.stack([X - S * w[..., None] / 2, X + M * (w * bulge)[..., None], X + S * w[..., None] / 2], 2); Q = np.stack([unit(M - S * .75), M, unit(M + S * .75)], 2); lane = rng.integers(0, LANES, c)[:, None, None]; flip = rng.integers(0, 2, c)[:, None, None]; across = np.array([.03, .5, .97])[None, None]; across = np.where(flip, 1 - across, across); U = (lane + across) / LANES * np.ones((c, n, 3)); V = (t[None, :, None] * np.ones((c, n, 3)))
    i = np.arange(c * n * 3).reshape(c, n, 3); a, b, e, d = i[:, :-1, :-1], i[:, :-1, 1:], i[:, 1:, 1:], i[:, 1:, :-1]; f = np.concatenate([np.stack([a, b, e], -1).reshape(-1, 3), np.stack([a, e, d], -1).reshape(-1, 3)]); uv2 = np.stack([V, np.broadcast_to(rng.random(c)[:, None, None], V.shape)], -1)
    return dict(v=P.reshape(-1, 3), n=Q.reshape(-1, 3), uv=np.stack([U, V], -1).reshape(-1, 2), uv2=uv2.reshape(-1, 2), f=f)

def ropes(X, N, radius, sides=5, kind=0, seed=0, taper=.6, repeat=.034, wiggle=0):
    """Round strands for braids and locs; u >= 2 tells the shader which."""
    c, n = X.shape[:2]; rng = np.random.default_rng(seed); t = np.linspace(0, 1, n)
    if wiggle: X = X + rng.normal(0, wiggle, X.shape) * np.interp(t, (0, .2, 1), (0, 1, 1))[None, :, None]
    T = unit(np.gradient(X, axis=1)); S = unit(np.cross(T, N)); M = unit(np.cross(S, T)); r = np.broadcast_to(radius, c)[:, None] * np.interp(t, (0, .12, .9, 1), (.75, 1, taper + .15, taper * .55)); a = np.linspace(0, 2 * np.pi, sides + 1); D = np.cos(a)[None, None, :, None] * M[:, :, None] + np.sin(a)[None, None, :, None] * S[:, :, None]; P = X[:, :, None] + D * r[..., None, None]; seg = np.linalg.norm(np.diff(X, axis=1), axis=2); run = np.concatenate([np.zeros((c, 1)), np.cumsum(seg, 1)], 1) / repeat; k = sides + 1
    U = 2 + kind + np.broadcast_to(np.linspace(0, 1, k)[None, None], (c, n, k)) * .98; V = np.broadcast_to(run[..., None], (c, n, k)); i = np.arange(c * n * k).reshape(c, n, k); a_, b_, e_, d_ = i[:, :-1, :-1], i[:, :-1, 1:], i[:, 1:, 1:], i[:, 1:, :-1]; f = np.concatenate([np.stack([a_, b_, e_], -1).reshape(-1, 3), np.stack([a_, e_, d_], -1).reshape(-1, 3)]); uv2 = np.stack([np.broadcast_to(t[None, :, None], V.shape), np.broadcast_to(rng.random(c)[:, None, None], V.shape)], -1)
    return dict(v=P.reshape(-1, 3), n=D.reshape(-1, 3), uv=np.stack([U, V], -1).reshape(-1, 2), uv2=uv2.reshape(-1, 2), f=f)

def join(*parts):
    out = {k: np.vstack([p[k] for p in parts]) for k in ("v", "n", "uv", "uv2")}; o = np.cumsum([0] + [len(p["v"]) for p in parts[:-1]]); out["f"] = np.vstack([p["f"] + i for p, i in zip(parts, o)])
    g = np.cross(out["v"][out["f"][:, 1]] - out["v"][out["f"][:, 0]], out["v"][out["f"][:, 2]] - out["v"][out["f"][:, 0]]); back = np.einsum("ij,ij->i", g, out["n"][out["f"]].mean(1)) < 0; out["f"][back] = out["f"][back][:, ::-1]; return out

def away(p, part=0.0, back=.55, down=.35):
    """Comb direction from a parting at z = part."""
    side = np.where(p[:, 2] >= part, 1.0, -1.0); front = ease((p[:, 0] + .01) / .05); return unit(np.column_stack([-back + .25 * front, np.full(len(p), -down), side * (.95 + .2 * front)]))

def styles(s):
    """name -> mesh. Lengths are in model units (1 = 1.8 m)."""
    out = {}; rng = np.random.default_rng(4); jit = lambda n, a=.12: 1 + rng.uniform(-a, a, n)
    under = lambda count, **k: s.roots(count, **k)
    def fall_style(count, length, part, width, lift, fall, seed, steps=11, front=1.0, **ribbon):
        parts = []
        for layer, (share, up, long_, wide) in enumerate(((.42, .35, .92, 1.25), (.58, 1.0, 1.0, 1.0))):
            n_ = int(count * share); p, n = s.roots(n_, seed=seed + layer, keep=(lambda q: q[:, 1] < .955) if layer == 0 else None); d = away(p, part); reach = np.array(length(p) if callable(length) else np.full(n_, length)) * long_ * jit(n_); X, N = s.grow(p, n, d, reach, steps, fall, lift * up * jit(n_, .3)); parts.append(ribbons(X, N, width * wide * jit(n_, .2), seed + layer, **ribbon))
        return parts
    # Curtain along the parting, so no bare line shows wider than a parting is.
    def parting(part, length, width, lift, fall, seed, steps=11, **ribbon):
        x = np.linspace(.036, -.045, 11); q = np.column_stack([x, np.full(11, 1.2), np.full(11, part)]); loc, ray, tri = s.head.ray.intersects_location(q, np.tile([0, -1.0, 0], (11, 1)), multiple_hits=False); n = s.head.face_normals[tri]; P, M, D, L = [], [], [], []
        for side in (1, -1): P.append(loc + [0, 0, side * .0006]); M.append(n); d = away(loc + [0, 0, side * .01], 0.0); D.append(d); L.append(np.array(length(loc + [0, 0, side * .02]) if callable(length) else np.full(len(loc), length)))
        p, n, d, l = map(np.concatenate, (P, M, D, L)); X, N = s.grow(p, n, d, l * jit(len(p), .06), steps, fall, lift); return ribbons(X, N, width, seed, **ribbon)
    chin = lambda p: np.interp(p[:, 1] - s.eye, (-.05, 0, .06), (.045, .085, .150)) + .012 * (p[:, 0] > 0)
    out["bob"] = join(*fall_style(74, chin, .012, .0165, .0085, .30, 21, 10, taper=.55, tip=.9), parting(.012, .158, .0175, .0095, .30, 22, 10, taper=.55, tip=.9))
    out["long"] = join(*fall_style(80, lambda p: np.interp(p[:, 1] - s.eye, (-.05, 0, .06), (.20, .255, .325)) - .02 * (p[:, 0] > .0), 0.0, .0175, .0085, .34, 31, 14, taper=.25, tip=.72), parting(0.0, .325, .0185, .0100, .34, 32, 14, taper=.25, tip=.72))
    out["waves"] = join(*fall_style(80, lambda p: np.interp(p[:, 1] - s.eye, (-.05, 0, .06), (.12, .17, .235)), -.013, .0185, .0110, .30, 41, 14, wave=.0042, turns=2.6, taper=.3, tip=.8, twist=.25), parting(-.013, .235, .019, .0120, .30, 42, 14, wave=.0036, turns=2.6, taper=.3, tip=.8))
    # Curls: short springs standing off the head in a round shape.
    p, n = s.roots(118, seed=51, edge=.0005); c = np.array([-.022, .925, 0]); d = unit(p - c + rng.normal(0, .012, p.shape)); X, N = s.grow(p, n, d, .040 * jit(len(p), .18), 9, .05, .001, hold=1.0, stiff=.6); a = ribbons(X, N, .0165 * jit(len(p), .2), 51, wave=.0052, turns=2.1, taper=.75, tip=.95, bulge=.45, twist=.9); p, n = s.roots(70, seed=52, edge=.002); d = unit(p - c + rng.normal(0, .02, p.shape)); X, N = s.grow(p, n, d, .022 * jit(len(p)), 6, .05, .001, hold=1.0, stiff=.6); out["curls"] = join(a, ribbons(X, N, .020, 53, wave=.004, turns=1.4, taper=.9, tip=.95, bulge=.5, twist=.8))
    # Box braids and locs.
    p, n = s.roots(44, seed=61, edge=.002); X, N = s.grow(p, n, away(p, 0.0, .6, .2), np.interp(p[:, 1] - s.eye, (-.05, 0, .06), (.19, .24, .30)) * jit(len(p), .06), 13, .34, np.where(p[:, 1] > .945, .0085, .0045)); out["braids"] = ropes(X, N, .0037 * jit(len(p), .1), 4, 0, 61, taper=.8)
    p, n = s.roots(46, seed=71, edge=.002); X, N = s.grow(p, n, unit(away(p, 0.0, .5, 0) + n * .5), np.interp(p[:, 1] - s.eye, (-.05, 0, .06), (.055, .085, .125)) * jit(len(p), .12), 8, .22, np.where(p[:, 1] > .94, .009, .005), hold=.6); out["locs"] = ropes(X, N, .0046 * jit(len(p), .15), 4, 1, 71, taper=.85, wiggle=.0008)
    # Bun: everything combed to one point, and a coil of ropes there.
    knot = np.array([-.066, .958, 0]); p, n = s.roots(74, seed=81, edge=.0002); X = []; N = []; t = np.linspace(0, 1, 9)
    for q in p:
        line = q + np.outer(t, knot + unit(q - knot) * .010 - q); near, _, tri = nearest(s.head, line, 12); m = s.head.face_normals[tri]; X.append(near + m * (.0012 + .0045 * np.sin(np.pi * t[:, None] * .5))); N.append(m)
    X, N = np.stack(X), np.stack(N); pulled = ribbons(X, N, .0170 * jit(len(p), .15), 81, taper=.55, tip=.8, bulge=.16, root=.8)
    coil = []; axis = unit(knot - np.array([-.022, .925, 0])); a1 = unit(np.cross(axis, UP)); a2 = np.cross(axis, a1); T = np.linspace(0, 1, 15)
    for k in range(7):
        ph = k * 2 * np.pi / 7; ang = ph + T * 3.6; r = .0165 * np.sin(np.pi * (.10 + .84 * T)) ** .7; hgt = -.004 + .026 * T; coil.append(knot + np.outer(np.cos(ang) * r, a1) + np.outer(np.sin(ang) * r, a2) + np.outer(hgt, axis))
    C = np.stack(coil); m = unit(C - (knot + axis * .009)); out["bun"] = join(pulled, ribbons(C, m, .0185, 82, taper=.8, tip=.95, bulge=.42, root=.9))
    # Short cuts.
    def short(count, seed, length, d_of, lift, width, fall=.06, steps=6, keep=None, hold=.55, **r):
        p, n = s.roots(count, seed=seed, keep=keep); L = length(p) * jit(len(p), .15); X, N = s.grow(p, n, d_of(p, n), L, steps, fall, lift, hold=hold); return ribbons(X, N, width * jit(len(p), .2), seed, **r)
    height = lambda p: ease((p[:, 1] - s.eye - .012) / .035)
    forward = lambda p, n: unit(np.column_stack([np.full(len(p), .9), np.full(len(p), -.15), p[:, 2] * 6]) + n * .55 * height(p)[:, None] + rng.normal(0, .18, p.shape))
    down = lambda p, n: unit(np.column_stack([np.where(p[:, 0] > 0, .15, -.35), np.full(len(p), -1.0), p[:, 2] * 4]) + rng.normal(0, .10, p.shape))
    mix_ = lambda p, n: unit(forward(p, n) * height(p)[:, None] + down(p, n) * (1 - height(p))[:, None])
    out["crop"] = join(short(88, 91, lambda p: .016 + .020 * height(p), mix_, .0032, .0135, taper=.3, tip=.6, bulge=.3), short(46, 92, lambda p: .026 + .012 * height(p), mix_, .0060, .0125, keep=lambda q: q[:, 1] > s.eye + .030, taper=.2, tip=.5, bulge=.34))
    swept = lambda p, n: unit(np.column_stack([np.where(p[:, 0] > 0, -.35, -.7), np.full(len(p), .25), np.where(p[:, 2] > .018, .9, -.75)]) + n * .8 * ease((p[:, 0] - .0) / .03)[:, None] + rng.normal(0, .08, p.shape))
    top = lambda q: q[:, 1] > s.eye + .034
    out["fade"] = join(short(64, 101, lambda p: .040 + .016 * ease(p[:, 0] / .03), swept, .0065, .0150, fall=.10, steps=8, keep=top, taper=.35, tip=.7, bulge=.3), short(34, 102, lambda p: np.full(len(p), .044), swept, .0100, .0140, fall=.12, steps=8, keep=lambda q: q[:, 1] > s.eye + .042, taper=.3, tip=.6, bulge=.34))
    flow = lambda p, n: unit(np.column_stack([np.where(p[:, 0] > .01, -.55, -.8), np.where(p[:, 0] > .015, .35, -.25), np.where(p[:, 2] > -.012, .75, -.75)]) + n * .9 * ease((p[:, 0] - .005) / .03)[:, None] + rng.normal(0, .07, p.shape))
    out["swept"] = join(short(76, 111, lambda p: .050 + .040 * height(p), flow, .0070, .0170, fall=.16, steps=10, hold=.6, taper=.35, tip=.75, wave=.0022, turns=1.4), short(40, 112, lambda p: .078 + .012 * height(p), flow, .0125, .0165, fall=.15, steps=10, keep=lambda q: q[:, 1] > s.eye + .032, hold=.7, taper=.3, tip=.7, wave=.0026, turns=1.4))
    return out

def main(work, out_path):
    work = Path(work); s = Comb(work); h = np.load(work / "heads_uv.npz"); made = styles(s); on = np.arange(0, len(h["v_asi"]), 4); a, b = h["v_asi"][on], h["v_base"][on]; body = np.load(work / "body_uv.npz"); k = np.flatnonzero((body["female"][:, 1] > .62) & (np.abs(body["female"][:, 2]) < .15))[::9]; a, b = np.vstack([a, body["female"][k]]), np.vstack([b, body["male"][k]]); him = RBFInterpolator(a, b - a, kernel="linear", smoothing=3e-3, neighbors=60)
    blob, head = bytearray(), {}
    def put(x, t): x = np.ascontiguousarray(x, t); o = len(blob); blob.extend(x.tobytes()); return [o, x.size, t]
    for name, m in made.items():
        v = {"female": m["v"], "male": m["v"] + him(m["v"])}; row = dict(uv=put(m["uv"], "f4"), uv2=put(m["uv2"], "f4"), f=put(m["f"], "i4"))
        for who, neck, hd, chest in (("female", .828, .870, .74), ("male", .772, .820, .69)):
            y = v[who][:, 1]; far = ease((hd - .012 - y) / .05); low = ease((neck + .005 - y) / .05); w = np.stack([1 - far, far * (1 - low), far * low], 1); row[who] = dict(v=put(v[who], "f4"), n=put(m["n"], "f4"), w=put(w, "f4"))  # head, neck, chest
        row["low"] = float(m["v"][:, 1].min()); head[name] = row; print(name, len(m["v"]), "points", len(m["f"]), "triangles, down to %.2f" % row["low"])
    j = json.dumps(head).encode(); Path(out_path).write_bytes(struct.pack("<I", len(j)) + j + bytes(blob))

if __name__ == "__main__": main(*sys.argv[1:3])
