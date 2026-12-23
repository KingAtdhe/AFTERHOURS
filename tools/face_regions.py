#!/usr/bin/env python3
"""Paints lips, cheeks and eyelids of client/assets/people/head_regions.png again.

The first version was shrunk as one RGBA picture, which wiped the three colours
wherever the fourth channel (the beard) is empty: only the outline of the mouth
was left. Needs a dump of the head (head.json: v, corner_uv, tri, at, edges, blink,
ball; see docs/asset_pipeline.md, batch 13). python tools/face_regions.py head.json
"""
import json, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
PATH, N = "client/assets/people/head_regions.png", 1024
ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
d = json.load(open(sys.argv[1])); v, uv, at, tri = np.array(d["v"]), np.array(d["corner_uv"]), np.array(d["at"], int), np.array(d["tri"], int).reshape(-1, 3); P = np.zeros((N, N, 3)); on = np.zeros((N, N), bool)
for t in tri:  # where on the head every texel lies
    a = uv[t] * N; lo, hi = np.floor(a.min(0)).astype(int).clip(0, N - 1), np.ceil(a.max(0)).astype(int).clip(0, N - 1); x, y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); m = np.array([a[0] - a[2], a[1] - a[2]]).T
    if abs(np.linalg.det(m)) < 1e-9: continue
    b = np.linalg.solve(m, np.stack([x.ravel() + .5 - a[2][0], y.ravel() + .5 - a[2][1]])); b = np.vstack([b, 1 - b.sum(0)]).T; k = (b > -.01).all(1); P[y.ravel()[k], x.ravel()[k]] = b[k] @ v[at[t]]; on[y.ravel()[k], x.ravel()[k]] = True
front = on & (P[..., 0] > .010); yz = P[..., 1:]; ball, blink, edges = np.array(d["ball"]).reshape(-1, 4), np.array(d["blink"]), np.array(d["edges"], int); cheek, lid = np.zeros((N, N)), np.zeros((N, N))
for b in ball:
    s = np.sign(b[2]); near = edges[(np.linalg.norm(v[edges].mean(1) - b[:3], axis=1) < b[3] * 1.6)]; ring = v[near].reshape(-1, 3); up = v[near[(blink[near].sum(1) < -.0012)]]; line = np.vstack([p + (q - p) * k for p, q in up for k in np.linspace(0, 1, 8)])[:, 1:]
    c = np.array([ring[:, 1].min() - .013, ring[:, 2].mean() + s * .0055]); q = (yz - c) @ np.array([[np.cos(.5 * s), -np.sin(.5 * s)], [np.sin(.5 * s), np.cos(.5 * s)]]); cheek = np.maximum(cheek, np.exp(-(q[..., 0] / .0085) ** 2 - (q[..., 1] / .0135) ** 2))
    far, i = cKDTree(line).query(yz); above = yz[..., 0] - line[i][..., 0]; outer = (yz[..., 1] * s - ring[:, 2].min() if s > 0 else yz[..., 1] * s + ring[:, 2].max()) / np.ptp(ring[:, 2]); lid = np.maximum(lid, ease(1.25 - far / .0066) * ease(above / .0008 + .6) * ease(outer * 3 + .3) * ease((1.32 - outer) / .25)); print("eye", b.round(3), "edge points", len(line))
old = np.asarray(Image.open(PATH)); ring = np.asarray(Image.fromarray(old[..., 0]).resize((N, N), Image.BICUBIC)) > 40; lip = ndimage.gaussian_filter(ndimage.binary_fill_holes(ndimage.binary_closing(ring, iterations=2)).astype(float), 1.6); print("lips", int((lip > .5).sum()), "texels")
small = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((512, 512), Image.BOX))  # one channel at a time
Image.fromarray(np.dstack([small(lip), small(cheek * ease((P[..., 0] - .012) / .020) * front), small(lid * front), old[..., 3]]), "RGBA").save(PATH)
