#!/usr/bin/env python3
"""Floors, wallpaper, rugs, pictures and the shared furniture atlas for homes.

Reads art/surfaces, writes client/assets/surfaces and client/assets/home.
Everything except the painted sources is laid out here, so it can be rebuilt.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT, HOME = Path("art/surfaces"), Path("client/assets/surfaces"), Path("client/assets/home")
HOME.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(11)

def load(name): return np.asarray(Image.open(SRC / f"{name}.jpg").convert("RGB")).astype(np.float32)
def size(a, w, h): return np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)).astype(np.float32)
def write(a, path, q=91): Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(path, quality=q)

def relief(img, strength, wrap=True):
    h = img.mean(2) / 255
    h = (h + sum(np.roll(h, s, a) for s in (1, -1) for a in (0, 1))) / 5
    dx, dy = ((np.roll(h, -1, a) - np.roll(h, 1, a)) * strength for a in (1, 0))
    n = np.dstack([-dx, dy, np.ones_like(dx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * .5 + .5) * 255

def mirror(img):
    """Tile a natural stone by mirroring: book-matched, like real slabs."""
    top = np.concatenate([img, img[:, ::-1]], 1)
    return np.concatenate([top, top[::-1]], 0)

def tint(img, rgb): return img * np.array(rgb, np.float32)

wood = load("wood")
P = wood.shape[1] / 8
planks = [wood[:, int(i * P) + 6:int((i + 1) * P) - 5] for i in range(8)]      # whole boards, joints removed
half = load("home_marble_linen"); cut = half.shape[1] // 2
marble, linen = half[8:-8, 8:cut - 8], half[8:-8, cut + 8:-8]

# Herringbone: cell (x, y) belongs to a lying block when (x - y) mod 2L < L.
def herringbone(n=16, L=4):
    S, u = 1024, 1024 // n
    out = np.zeros((S, S, 3), np.float32); out[:] = (58, 38, 24)
    for x in range(n):
        for y in range(n):
            lying = (x - y) % (2 * L) == 0
            if not lying and (x - y) % (2 * L) != 2 * L - 1: continue
            board = planks[rng.integers(8)]; at = rng.integers(0, board.shape[0] - 400)
            piece = size(board[at:at + 400], u - 3, L * u - 3) * rng.uniform(.84, 1.08)
            if lying: piece = np.rot90(piece)
            h, w = piece.shape[:2]
            out[np.ix_((np.arange(h) + y * u + 1) % S, (np.arange(w) + x * u + 1) % S)] = piece
    return out

def terrazzo():
    S = 1024; ss = 1
    im = Image.new("RGB", (S, S), (226, 219, 207)); d = ImageDraw.Draw(im)
    tones = [(178, 98, 72), (92, 104, 96), (208, 170, 112), (244, 240, 232), (120, 110, 106), (196, 142, 122), (70, 78, 86)]
    for radius, count in ((26, 120), (15, 420), (7, 1500), (3, 3200)):
        for _ in range(count):
            c, r = rng.uniform(0, S, 2), radius * rng.uniform(.55, 1.25)
            a = np.sort(rng.uniform(0, 2 * np.pi, rng.integers(5, 9))); q = r * rng.uniform(.6, 1.1, len(a))
            pts = np.stack([c[0] + q * np.cos(a), c[1] + q * np.sin(a) * rng.uniform(.6, 1)], 1)
            tone = tuple(int(v * rng.uniform(.88, 1.08)) for v in tones[rng.integers(len(tones))]); tone = tuple(min(255, t) for t in tone)
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    if (pts[:, 0] + ox).max() > 0 and (pts[:, 0] + ox).min() < S and (pts[:, 1] + oy).max() > 0 and (pts[:, 1] + oy).min() < S:
                        d.polygon([(x + ox, y + oy) for x, y in pts], fill=tone)
    return np.asarray(im).astype(np.float32) + rng.normal(0, 2.5, (S, S, 1))

def marble_tiles():
    S, n = 1024, 4; out = np.full((S, S, 3), 168, np.float32); u = S // n
    for r in range(n):
        for c in range(n):
            y, x = rng.integers(0, marble.shape[0] - 300), rng.integers(0, marble.shape[1] - 300)
            t = size(marble[y:y + 300, x:x + 300], u - 3, u - 3)
            t = np.rot90(t, rng.integers(4)) * rng.uniform(.95, 1.03)
            out[r * u + 1:r * u + u - 2, c * u + 1:c * u + u - 2] = t
    return out

def panelling():
    """Upright boards with a shadow gap, 1.2 m repeat."""
    S, n = 1024, 8; out = np.zeros((S, S, 3), np.float32); u = S // n
    for i in range(n):
        b = size(planks[(i * 3) % 8], u - 10, S) * rng.uniform(.9, 1.06)
        x = np.linspace(-1, 1, u - 10)[None, :, None]
        out[:, i * u + 5:i * u + u - 5] = b * (1 - .28 * np.abs(x) ** 9)
    out[out.sum(2) == 0] = (30, 20, 14)
    return out

def paper():
    src = load("home_paper"); h, w = src.shape[:2]
    band = 70
    for axis in (0, 1):
        a = np.moveaxis(src, axis, 0); n = a.shape[0] - band
        t = np.linspace(0, 1, band)[:, None, None]
        joined = a[:n].copy(); joined[:band] = a[n:] * (1 - t) + a[:band] * t
        src = np.moveaxis(joined, 0, axis)
    return size(src, 1024, 576)

surfaces = {"terrazzo": (terrazzo(), .5), "marble": (marble_tiles(), .6), "panel": (panelling(), 3.0)}
surfaces["herringbone"] = (herringbone(), 1.8)
if (SRC / "home_paper.jpg").exists(): surfaces["paper"] = (paper(), .6)
for name, (img, strength) in surfaces.items():
    write(img, OUT / f"{name}.jpg")
    write(size(relief(img, strength), 512, 512 * img.shape[0] // img.shape[1]), OUT / f"{name}_n.png")

# Rugs and pictures
rugs = load("home_rugs"); w = rugs.shape[1] // 2
write(rugs[:, 3:w - 3], HOME / "rug_berber.jpg"); write(rugs[:, w + 3:-3], HOME / "rug_arcs.jpg")
W, H = 1024, 832
base = np.zeros((H, W, 3), np.float32); cream, rust, sand, oak = (236, 214, 184), (176, 72, 50), (214, 166, 120), (92, 52, 42)
yy, xx = np.mgrid[0:H, 0:W]; edge = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy))
base[:] = cream
for lo, hi, col in ((0, 26, (112, 44, 48)), (26, 40, cream), (40, 78, rust), (78, 88, oak), (112, 118, sand), (124, 130, sand)): base[(edge >= lo) & (edge < hi)] = col
step = 8; gx, gy = (xx - (W // 2 - 320)) // step, (yy - (H // 2 - 240)) // step   # stepped motifs, as on a real flat weave
inner = (gx >= 0) & (gx < 80) & (gy >= 0) & (gy < 60); dist = np.abs(gx % 20 - 9.5) + np.abs(gy % 20 - 9.5)
for lo, hi, col in ((8, 10, rust), (4, 7, sand), (0, 3, oak)): base[inner & (dist >= lo) & (dist < hi)] = col
band = (edge >= 44) & (edge < 74); base[band & ((gx + gy) % 6 < 2)] = cream
thread = size(mirror(linen), W, H).mean(2, keepdims=True); thread = thread / thread.mean()
write(base * (.35 + .65 * thread) * (1 + rng.normal(0, .035, (H, 1, 1))) * (1 + .05 * np.sin(yy[..., None] * np.pi / 2)), HOME / "rug_loom.jpg")
art = load("home_paintings"); w = art.shape[1] / 3
for i, name in enumerate(["bay", "citrus", "paper"]): write(size(art[4:-4, int(i * w) + 4:int((i + 1) * w) - 4], 512, 864), HOME / f"art_{name}.jpg")

# One atlas for every Blender-made piece: one material, one draw call each.
A = 2048; colour = np.full((A, A, 3), 128, np.float32); rm = np.zeros((A, A, 3), np.float32); glow = np.zeros((A, A, 3), np.float32); bump = np.zeros((A, A), np.float32)
tiles, PPM = {}, 850                                           # pixels per metre
def put(name, img, x, y, rough, metal=0., emit=0., relief_by=0.):
    h, w = img.shape[:2]; colour[y:y + h, x:x + w] = img; rm[y:y + h, x:x + w] = (0, rough * 255, metal * 255)
    glow[y:y + h, x:x + w] = img * emit; bump[y:y + h, x:x + w] = relief_by
    m = 6; tiles[name] = [(x + m) / A, (y + m) / A, (w - 2 * m) / A, (h - 2 * m) / A, (w - 2 * m) / PPM, (h - 2 * m) / PPM]
def board(order):
    strip = np.concatenate([planks[i] * (wood.mean() / planks[i].mean()) for i in order], 1)      # glued-up panel
    return size(np.rot90(strip), A, 400)
put("oak", tint(board([1, 5, 3]), (1.02, 1.0, .98)), 0, 0, .55, relief_by=1.2)
walnut = board([5, 7, 1]); g = walnut.mean(2, keepdims=True) / walnut.mean()
put("walnut", np.array((112, 72, 50)) * g ** 1.25, 0, 400, .5, relief_by=1.2)
cloth = mirror(size(linen[:600, :600], 256, 256)); weave = cloth.mean(2, keepdims=True) / cloth.mean()
for i, (name, rgb) in enumerate({"linen": (214, 200, 180), "charcoal": (62, 64, 72), "sage": (122, 138, 116), "rust": (178, 88, 60)}.items()):
    put(name, np.array(rgb) * weave ** (1 if name == "linen" else 1.3), i * 512, 800, .93, relief_by=2.2)
slab = size(marble[:460, :690], 768, 512); put("marble", slab, 0, 1312, .24)
trav = load("plaster")[:512, :768]; k = trav.mean(2, keepdims=True); streak = size(np.repeat(rng.normal(0, 1, (64, 6, 1)), 3, 2) * 20 + 128, 768, 512).mean(2, keepdims=True) / 128
put("travertine", np.array((222, 202, 176)) * (k / k.mean()) ** 2.2 * streak ** .45, 768, 1312, .5, relief_by=1.4)
put("ceramic", np.clip(np.full((512, 512, 3), (238, 230, 218)) * (1 + rng.normal(0, .006, (512, 512, 1))), 0, 255), 1536, 1312, .38)
swatches = {"black": ((34, 35, 40), .45, .5, 0), "brass": ((204, 160, 92), .3, .35, 0), "steel": ((184, 186, 190), .28, .35, 0), "white": ((236, 233, 226), .4, 0, 0),
    "glass": ((14, 15, 20), .08, 0, 0), "shade": ((255, 214, 158), .8, 0, .95), "pink": ((255, 96, 132), .5, 0, 1), "lime": ((213, 255, 97), .5, 0, 1),
    "terracotta": ((188, 104, 74), .85, 0, 0), "soil": ((52, 38, 30), .95, 0, 0), "leather": ((138, 82, 50), .5, 0, 0), "navy": ((44, 58, 92), .6, 0, 0),
    "leaf": ((74, 112, 70), .55, 0, 0), "page": ((232, 222, 200), .9, 0, 0), "bulb": ((255, 240, 214), .5, 0, 1), "ink": ((36, 34, 57), .6, 0, 0)}
for i, (name, (rgb, rough, metal, emit)) in enumerate(swatches.items()): put(name, np.full((224, 128, 3), rgb, np.float32) * (1 + rng.normal(0, .012, (224, 128, 1))), i * 128, 1824, rough, metal, emit)
write(colour, HOME / "atlas.jpg", 93)
n = relief(colour, 1.0); flat = np.array((127.5, 127.5, 255.)); n = flat + (n - flat) * bump[..., None]
write(size(n, 1024, 1024), HOME / "atlas_n.png"); write(size(rm, 512, 512), HOME / "atlas_rm.png"); write(size(glow, 512, 512), HOME / "atlas_glow.png")
(Path("tools") / "home_atlas.json").write_text(json.dumps(tiles))
