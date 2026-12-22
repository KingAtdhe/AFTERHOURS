#!/usr/bin/env python3
"""Measure the pictures of tools/check_clipping.gd.

python3 tools/check_clipping.py jobs.json scores.json
Counts, per view, the pixels of a lower layer that show inside the cloth lying
over it ("through"), and of hands that sank into clothes ("hand"). One pixel is
4.8 mm. A layer that merely comes out below a hem is not surrounded by cloth and
does not count, nor the head below a hat, which moves with it. Writes every view above 6 pixels, worst first.
Needs: numpy scipy pillow
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

W, H, SHARES, ANGLES = 384, 480, (.14, .38, .62, .86), (.35, 1.75, 3.4)
NAMES = ("body", "shoes", "trousers", "top", "worn")

def closed(cloth, reach=7):
    """The cloth with gaps up to twice the reach filled in."""
    if not cloth.any(): return cloth
    wide = np.pad(nd.distance_transform_edt(~np.pad(cloth, 8)) <= reach, 1); return (nd.distance_transform_edt(wide) > reach)[9:-9, 9:-9]

def worst_part(mask):
    """Pixels of the largest patch, and its middle."""
    lab, n = nd.label(mask, np.ones((3, 3)))
    if not n: return 0, (0, 0)
    size = nd.sum(mask, lab, range(1, n + 1)); k = int(np.argmax(size)); return int(size[k]), nd.center_of_mass(lab == k + 1)

def views(job):
    for file in sorted(Path(job["out"]).parent.glob(Path(job["out"]).name + "_*.png")):
        if file.stem.endswith("_h"): continue
        clip = file.stem[len(Path(job["out"]).name) + 1:]; a = np.asarray(Image.open(file).convert("RGB")).astype(int)
        other = file.with_name(file.stem + "_h.png"); b = np.asarray(Image.open(other).convert("RGB")).astype(int) if other.exists() else None
        for i in range(12):
            cut = np.s_[i // 3 * H:(i // 3 + 1) * H, i % 3 * W:(i % 3 + 1) * W]
            yield clip, i, a[cut], None if b is None else b[cut]

def measure(job):
    found = []
    for clip, i, a, b in views(job):
        layer = np.rint(a[..., 1] / 51).astype(int); under = a[..., 0] > 200
        look = [clip, SHARES[i // 3], ANGLES[i % 3] * (1 if i // 3 % 2 == 0 else -1)]
        def note(kind, mask):
            total = int(mask.sum())
            if total > 6:
                part, (y, x) = worst_part(mask); found.append(dict(name=job["name"], kind=kind, pixels=total, patch=part, look=look, at=[round(float(x - W / 2) * 2.3 / H, 3), round(2.3 - .08 - float(y) * 2.3 / H, 3)]))
        for low in range(4):
            mine = under & (layer == low)
            if mine.sum() > 6:
                over = (layer > low) & (layer < (4 if low == 0 else 5)); box = nd.find_objects(mine.astype(int))[0]; box = tuple(slice(max(0, q.start - 16), q.stop + 16) for q in box)
                inside = np.zeros_like(mine); inside[box] = closed(over[box]); note(NAMES[low], mine & inside)
        if b is not None:
            hand = abs(b[..., 0] - 128) < 40; sunk = hand & (layer > 0) & (layer < 5) & (a[..., 2] > b[..., 2]) & (a[..., 2] - b[..., 2] < 5); note("hand", nd.binary_opening(sunk, np.ones((2, 2))))
    return found

if __name__ == "__main__":
    from multiprocessing import Pool
    jobs = json.load(open(sys.argv[1]))
    with Pool(2) as pool: rows = sorted(sum(pool.map(measure, jobs), []), key=lambda r: -r["patch"])
    json.dump(rows, open(sys.argv[2], "w"))
    for r in rows[:int(sys.argv[3]) if len(sys.argv) > 3 else 25]: print(r["patch"], r["pixels"], r["kind"], r["name"], *r["look"], r["at"])
