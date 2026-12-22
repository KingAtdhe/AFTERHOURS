#!/usr/bin/env python3
"""Turn the source images in art/surfaces into tileable game textures.

Writes client/assets/surfaces/<name>.jpg and <name>_n.png (tangent-space relief).
Paving is relaid slab by slab so the pattern does not visibly repeat.
"""
from pathlib import Path
import numpy as np
from PIL import Image

SRC, OUT = Path("art/surfaces"), Path("client/assets/surfaces")
SIZE = 1024
RELIEF = {"paving": 2.2, "brick": 3.0, "plaster": 2.5, "wood": 1.6, "sand": 2.4}

def load(name):
    return np.asarray(Image.open(SRC / f"{name}.jpg").convert("RGB")).astype(np.float32)

def paving():
    src = load("paving")
    dark = src.mean(2)
    # Whole slabs in the source, found from its joint grid (pixels).
    slabs = [(292, 141, 636, 296), (644, 141, 989, 296), (468, 141, 812, 296)]
    rows = [(141, 296), (305, 461), (470, 625)]
    cols = {0: [(119, 460), (470, 812), (822, 1164)], 1: [(292, 636), (645, 988)]}
    pieces = []
    for r, (y0, y1) in enumerate(rows):
        for x0, x1 in cols[r % 2]:
            pieces.append(src[y0:y1, x0:x1])
    w, h, gap = 256, 128, 2
    rng = np.random.default_rng(7)
    out = np.full((SIZE, SIZE, 3), 62, np.float32) + rng.normal(0, 6, (SIZE, SIZE, 1))
    last = -1
    for row in range(8):
        for col in range(4):
            pick = int(rng.integers(len(pieces)))
            pick = (pick + 1) % len(pieces) if pick == last else pick
            last = pick
            img = Image.fromarray(pieces[pick].astype(np.uint8)).resize((w - 2 * gap, h - 2 * gap), Image.LANCZOS)
            tile = np.asarray(img).astype(np.float32)
            if rng.random() < .5: tile = tile[:, ::-1]
            if rng.random() < .5: tile = tile[::-1]
            tile = tile * rng.uniform(.93, 1.06)
            xs = (np.arange(w - 2 * gap) + col * w + (row % 2) * w // 2 + gap) % SIZE
            y = row * h + gap
            out[y:y + h - 2 * gap, xs] = tile
    return out

def seamless(img, band=48):
    """Cross-fade a narrow border with the opposite edge when it does not match."""
    for axis in (0, 1):
        img = np.moveaxis(img, axis, 0)
        step = np.abs(img[0] - img[-1]).mean()
        inside = np.abs(img[1:] - img[:-1]).mean()
        if step > 2.2 * inside:
            n = img.shape[0]
            t = np.linspace(.5, 0, band)[:, None, None]
            a, b = img[:band].copy(), img[-band:][::-1].copy()
            img = img.copy()
            img[:band] = a * (1 - t) + b * t
            img[-band:] = (b * (1 - t) + a * t)[::-1]
        img = np.moveaxis(img, 0, axis)
    return img

def relief(img, strength):
    height = img.mean(2) / 255
    height = (height + np.roll(height, 1, 0) + np.roll(height, -1, 0) + np.roll(height, 1, 1) + np.roll(height, -1, 1)) / 5
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(np.round((n * .5 + .5) * 255).astype(np.uint8))

OUT.mkdir(parents=True, exist_ok=True)
for name in ["paving", "brick", "plaster", "wood", "sand", "facade"]:
    img = paving() if name == "paving" else load(name) if name in ("brick", "facade") else seamless(load(name))
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(OUT / f"{name}.jpg", quality=92)
    if name in RELIEF:
        relief(img, RELIEF[name]).resize((512, 512), Image.LANCZOS).save(OUT / f"{name}_n.png")
posters = Image.open(SRC / "posters.jpg")
w = posters.width // 3
for i, name in enumerate(["cafe", "luma", "club"]):
    posters.crop((i * w + 3, 0, (i + 1) * w - 3, posters.height)).resize((512, 864), Image.LANCZOS).save(OUT / f"poster_{name}.jpg", quality=92)
