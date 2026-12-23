#!/usr/bin/env python3
"""The checked shirt, sewn anew (0.7.2): python tools/flannel_shirt.py

The generated shirt had crumpled pocket flaps and faces without a place in the picture,
which showed as torn dark spots. Here the chest is calmed, both fits get a clean layout
(hers on the left half of the picture, his on the right), the check is woven over the
whole cloth by its real shape and the folds of the old relief are carried over.
Reads the shirts as they were before (git show c3f2e0f), kept in src3d/clothes/flannel_was.
"""
import sys
from pathlib import Path
import numpy as np, xatlas
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import OUT, load, save, welded, smooth_normals, sample, nearest
from people_paint import texels, spread, tangents, ease
from print_cloth import Cloth, check
import trimesh

WAS = Path("/home/claude/src3d/clothes/flannel_was"); S = 1024
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
def settle(q, where, rounds):
    """Relax the cloth, but hold the open edges: pockets and button strip are pieces of their own."""
    w, inv, f = welded(q); e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, n = np.unique(e, axis=0, return_counts=True); both = np.vstack([u, u[:, ::-1]]); deg = np.maximum(np.bincount(both[:, 0], minlength=len(w)), 1); k = where(w); k[u[n == 1]] = 0; x = w.copy()
    for _ in range(rounds):
        for by in (.6, -.5): x = x + by * k[:, None] * (np.column_stack([np.bincount(both[:, 0], x[both[:, 1], c], len(w)) for c in range(3)]) / deg[:, None] - x)
    q["v"] = x[inv]
def even(q, rounds=3):
    """Tiny folded faces turn single points away and show as dark nicks: normals like the cloth around them."""
    w, inv, f = welded(q); e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.unique(np.vstack([e, e[:, ::-1]]), axis=0); n = np.zeros_like(w); n[inv] = q["n"]
    for _ in range(rounds): n = n + 1.2 * np.column_stack([np.bincount(e[:, 0], n[e[:, 1], c], len(w)) for c in range(3)]) / np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1)[:, None]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    q["n"] = n[inv]
sheets = {k: np.zeros((S, 2 * S, 3)) for k in ("base", "nm", "rm")}; made = []
for side, who in enumerate(("female", "male")):
    q = load(WAS / f"{who}_flannel_shirt.glb"); old = {k: q[k].copy() for k in ("v", "n", "uv", "f")}
    ends = lambda a, lo, hi, soft=.012: ease((a - lo) / soft) * ease((hi - a) / soft)
    top = .79 if who == "female" else .775
    settle(q, lambda w: ease((w[:, 0] - .0) / .02) * ends(w[:, 1], top - .15, top - .015) * ease((.125 - np.abs(w[:, 2])) / .02), 12); settle(q, lambda w: np.full(len(w), .5), 2); smooth_normals(q); even(q)
    c3 = q["v"][q["f"]]; turned = (np.cross(c3[:, 1] - c3[:, 0], c3[:, 2] - c3[:, 0]) * q["n"][q["f"]].sum(1)).sum(1) < 0; turned &= c3[..., 1].mean(1) < top; q["f"][turned] = q["f"][turned][:, ::-1]; print(who, "faces turned", int(turned.sum()))
    # A layout by real shape: charts as large as the cloth allows.
    a = xatlas.Atlas(); a.add_mesh(q["v"].astype(np.float32), q["f"].astype(np.uint32), q["n"].astype(np.float32)); c = xatlas.ChartOptions(); c.max_cost = 6.0; p = xatlas.PackOptions(); p.resolution = S; p.padding = 5; p.bruteForce = True; a.generate(c, p); m, f, uv = a[0]; f = f.astype(int); uv = np.clip(uv, 0, 1); print(who, "charts", a.chart_count, "use %.2f" % a.utilization)
    was = m[f]; old["f"] = was; up = uv.copy(); up[:, 1] = 1 - uv[:, 1]; T, B = texels(up[f], f, S); on = T >= 0; t, b = T[on], B[on]
    put = lambda x: np.einsum("ij,ijk->ik", b, x[was[t]])
    # The old folds, from the old picture's frame into the new one.
    ou = np.column_stack([old["uv"][:, 0], 1 - old["uv"][:, 1]])[old["f"]]; tan = tangents(old["v"], old["f"], ou, old["n"]); rel = sample(q["nm"], put(old["uv"])) / 127.5 - 1; TT = unit(np.einsum("ij,ijk->ik", b, tan[t][..., :3])); N0 = unit(put(old["n"])); N = unit(put(q["n"])); BB = np.cross(N0, TT) * tan[t][:, 0, 3:4]; full = unit(TT * rel[:, :1] + BB * rel[:, 1:2] + N0 * np.maximum(rel[:, 2:], .2))
    tri = q["v"][was]; flat = unit(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]))[t]; full = np.where(((flat * N).sum(1) > .6)[:, None], full, N0)
    pos = put(q["v"]); chest = ease((pos[:, 0] + .01) / .02) * ends(pos[:, 1], top - .16, top - .005) * ease((.135 - np.abs(pos[:, 2])) / .02); new = unit(N + (full - N0) * (.7 * (1 - chest))[:, None])
    nt = tangents(q["v"], was, up[f], q["n"]); T2 = unit(np.einsum("ij,ijk->ik", b, nt[t][..., :3])); T2 = unit(T2 - N * (T2 * N).sum(1, keepdims=True)); B2 = np.cross(N, T2) * nt[t][:, 0, 3:4]; enc = np.column_stack([(new * T2).sum(1), (new * B2).sum(1), (new * N).sum(1)])
    cl = Cloth.__new__(Cloth); cl.p = pos * 175; cl.n = N; z = np.abs(cl.p[:, 2]); cl.arm = (z > .135 * 175) & (cl.p[:, 1] > .66 * 175); mid = [cl.p[cl.arm][:, 0].mean(), cl.p[cl.arm][:, 1].mean()]; cl.along = np.where(cl.arm, .80 * 175 - (z - .07 * 175), cl.p[:, 1]); cl.around = np.arctan2(cl.p[:, 1] - mid[1], cl.p[:, 0] - mid[0]) * 7.0
    cloth = check(cl, "8a2326", (12.0, [("541c22", 0.0, 4.6, .75), ("e9dccb", 6.2, 1.7, .80), ("b5282b", 8.3, 1.5, .7), ("e9dccb", 10.6, .35, .75)])); fold = 1 - .22 * np.clip(1 - (full * N0).sum(1), 0, 1) * (1 - chest)
    band = ease((.55 - np.abs(np.abs(cl.p[:, 2]) - 1.7) / .12) / .5) * (cl.n[:, 0] > .3) * (cl.p[:, 1] < (top - .01) * 175); cloth = cloth * (fold * (1 - .30 * band))[:, None]  # the seams of the button strip
    neck = (ease((pos[:, 1] - top - .012) / .006) * ease((.085 - np.abs(pos[:, 2])) / .01))[:, None]; cloth = cloth * (1 - neck) + np.array([112., 27, 30]) * neck  # a plain collar
    for k, x in (("base", cloth), ("nm", enc * 127.5 + 127.5), ("rm", np.tile([255., 225, 0], (len(t), 1)))):
        img = np.zeros((S, S, 3)); img[on] = x; sheets[k][:, side * S:side * S + S] = spread(img, on)
    q["f"] = f; [q.__setitem__(k, q[k][m]) for k in ("v", "n", "j", "w")]; q["uv"] = np.column_stack([(uv[:, 0] + side) / 2, uv[:, 1]]); made.append((who, q))
for who, q in made:
    for k in sheets: q[k] = Image.fromarray(sheets[k].clip(0, 255).astype(np.uint8))
    save(q, q, OUT / f"{who}_flannel_shirt.glb"); print(who, len(q["v"]), "points", len(q["f"]), "faces")
