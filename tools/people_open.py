#!/usr/bin/env python3
"""The painted base layer again without straps, for clothes with a bare neckline.

python tools/people_open.py   (folder: PEOPLE_SOURCE, see people_fit.py)
Writes client/assets/people/body_open_regions.png: the same picture as body_regions.png,
its first channel ending in a straight edge above the bust. garments.gd items with
"open": true use it (person.gd body_material).
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import folders
from people_paint import OUT, base_layer, texels, spread, ease

def main(work, size=1024):
    b = dict(np.load(Path(work) / "body_uv.npz")); T, B = texels(b["uv"], b["f"], size); on = T >= 0; p = np.zeros((*T.shape, 3)); p[on] = np.einsum("ij,ijk->ik", B[on], b["female"][b["f"][T[on]]])
    q = p[on]; inside = np.full(T.shape, -.05); front = ease((q[:, 0] + .02) / .03); inside[on] = np.minimum(base_layer(q), np.minimum(.740 * front + .700 * (1 - front) - .030 * ease((np.abs(q[:, 2]) - .045) / .035) - q[:, 1], .095 - np.abs(q[:, 2]) + .1 * (q[:, 1] < .62)))
    old = np.asarray(Image.open(OUT / "body_regions.png").convert("RGB")).copy(); new = spread(np.dstack([np.clip(.5 + inside * 12, 0, 1)] * 3), on)[..., 0]
    old[..., 0] = np.asarray(Image.fromarray((new * 255).astype(np.uint8)).resize(old.shape[1::-1], Image.LANCZOS)); Image.fromarray(old).save(OUT / "body_open_regions.png")

if __name__ == "__main__": main(*folders("build")[:1])
