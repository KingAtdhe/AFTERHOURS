#!/usr/bin/env python3
"""Mask of what each texel of a Studio character shows, for residents.gdshader:
red = own top, green = own trousers, blue = hair, alpha = skin.

Usage: python tools/region_mask.py   (needs numpy, scipy, pillow)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb

ROOT = Path(__file__).resolve().parent.parent / "client/assets/avatars"
N = 1024

def heights(g):
    """Model height (0 feet, 1 top of head) of every texel that the mesh uses."""
    p = g.j["meshes"][0]["primitives"][0]; at = p["attributes"]
    pos, uv, tri = g.acc(at["POSITION"]), g.acc(at["TEXCOORD_0"]), g.acc(p["indices"]).reshape(-1, 3).astype(int)
    y = pos[:, 1]; y = (y - y.min()) / np.ptp(y); out = np.full((N, N), np.nan)
    for a, b, c in tri:
        q = uv[[a, b, c]] % 1 * N; lo = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 1, N - 1)
        if (hi - lo > 400).any(): continue
        gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); d = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
        if abs(d) < 1e-9: continue
        u = ((q[1, 1] - q[2, 1]) * (gx + .5 - q[2, 0]) + (q[2, 0] - q[1, 0]) * (gy + .5 - q[2, 1])) / d; v = ((q[2, 1] - q[0, 1]) * (gx + .5 - q[2, 0]) + (q[0, 0] - q[2, 0]) * (gy + .5 - q[2, 1])) / d
        ins = (u > -.08) & (v > -.08) & (u + v < 1.08); out[gy[ins], gx[ins]] = (u * y[a] + v * y[b] + (1 - u - v) * y[c])[ins]
    return out

for who in ("female", "male"):
    g = Glb(ROOT / f"{who}-avatar-mobile.glb"); mat = g.j["materials"][0]["pbrMetallicRoughness"]
    img = g.img(g.j["textures"][mat["baseColorTexture"]["index"]]["source"]).resize((N, N), Image.LANCZOS)
    hsv = np.asarray(img.convert("HSV"), float); h, s, v = hsv[..., 0] * 360 / 255, hsv[..., 1] / 255, hsv[..., 2] / 255; y = heights(g)
    warm = (h < 45) | (h > 340)
    skin = warm & (s > .30) & ((v > .42) | (s > .56) & (v > .22)) & (y > .15)
    if who == "female":
        top = (s < .22) & (v > .45) & (y > .5) & (y < .86); bottom = (s < .30) & (v < .45) & (y > .08) & (y < .66); hair = warm & (v < .42) & (y > .64) & ~skin
    else:
        top = (h > 165) & (h < 214) & (s > .20) & (v > .10) & (y > .40) & ~((h > 208) & (v < .30)); bottom = (h > 200) & (h < 285) & (v < .36) & (y > .06) & (y < .62) & ~top; hair = (v < .38) & (y > .86)
    layers = []
    for k, m in (("top", top), ("bottom", bottom), ("hair", hair), ("skin", skin)):
        if k in ("top", "bottom"): m = nd.binary_opening(nd.binary_closing(m, iterations=5), iterations=3)
        if k == "bottom": m &= ~layers[0].astype(bool)
        if k == "hair": m = nd.binary_opening(m, iterations=3)
        inside = m & np.isfinite(y); print(who, k, round(float(inside.mean()), 3), "mean luminance", round(float((np.asarray(img, float) / 255 @ [.299, .587, .114])[inside].mean()), 3))
        # Grow into the gutters so mipmaps do not bring the old colour back.
        idx = nd.distance_transform_edt(~np.isfinite(y), return_indices=True)[1]; filled = m[idx[0], idx[1]]
        layers.append(np.clip(nd.gaussian_filter(filled.astype(float), .8), 0, 1))
    # Alpha starts at .25: importers rewrite the colour of fully clear texels.
    layers[3] = .25 + .75 * layers[3]
    out = (np.stack(layers, -1) * 255).astype(np.uint8); Image.fromarray(out).resize((512, 512), Image.BOX).save(ROOT / f"{who}_regions.png")
    base = np.asarray(img, float)[..., :3]; show = base * .35 + 165 * (out[..., :3] / 255) + 80 * (out[..., 3:] / 255)
    Image.fromarray(show.clip(0, 255).astype(np.uint8)).save(f"/tmp/world/shots/reg_{who}.png") if "--show" in sys.argv else None
