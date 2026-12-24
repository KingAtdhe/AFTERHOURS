#!/usr/bin/env python3
"""Wallpapers, tiles, carpet and other finishes for homes, drawn from scratch.

python tools/build_room_surfaces.py    writes client/assets/surfaces/<name>.jpg and _n.png
Every picture repeats without a seam. Colours are kept light so that they can be painted.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = Path("client/assets/surfaces"); rng = np.random.default_rng(24)

def smooth(S, sigma, seed):  # seamless noise, 0 mean, about -1..1
    n = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=(S, S)), sigma, mode="wrap"); return n / (np.abs(n).max() + 1e-9)
def save(name, img, height, strength, n=512, q=88):
    img = np.clip(img, 0, 255).astype(np.uint8); Image.fromarray(img).save(OUT / f"{name}.jpg", quality=q)
    h = np.asarray(Image.fromarray(height.astype(np.float32)).resize((n, n * img.shape[0] // img.shape[1]), Image.BOX))
    dx, dy = ((np.roll(h, -1, a) - np.roll(h, 1, a)) * strength for a in (1, 0)); v = np.dstack([-dx, dy, np.ones_like(dx)]); v /= np.linalg.norm(v, axis=2, keepdims=True)
    Image.fromarray(((v * .5 + .5) * 255).astype(np.uint8)).save(OUT / f"{name}_n.png", optimize=True); print(name, img.mean((0, 1)).round())
def big(S, draw, k=3):  # antialiased mask, drawn on a 3 x 3 field so that it repeats
    im = Image.new("L", (S * k, S * k)); d = ImageDraw.Draw(im); draw(d, S * k); return np.asarray(im.resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
def layer(base, m, colour): return base * (1 - m[..., None]) + colour * m[..., None]

def fibre(S, a=5, seed=1):
    return 1 + .035 * smooth(S, 1.2, seed)[..., None] * a / 5 + .02 * smooth(S, 30, seed + 1)[..., None]

def stripe():
    S = 512; x = np.arange(S) / S * 8; t = x % 1; m = np.clip((.25 - np.abs(t - .5)) * 60, 0, 1); pin = np.clip(1 - np.abs(np.abs(t - .5) - .32) * 90, 0, 1)
    m, pin = np.tile(m, (S, 1)), np.tile(pin, (S, 1)); img = np.full((S, S, 3), rgb("f4eee2")); img = layer(img, m, rgb("dcd2c0")); img = layer(img, pin * .7, rgb("cbbb9e"))
    save("stripe", img * fibre(S, 5, 3), .2 * m + .1 * smooth(S, 1, 4), 1.2)

def fans():
    S, n = 1024, 4; r = S / n / 2; img = np.full((S, S, 3), rgb("ece3d2")); yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); line = np.zeros((S, S), np.float32); done = np.zeros((S, S), bool)
    for row in range(-1, 2 * n + 2):
        for col in range(-1, n + 2):       # overlapping scales, the lower row in front
            cx, cy = (col + (row % 2) * .5) * 2 * r, row * r; d = np.hypot(xx - cx, yy - cy); here = (d < r) & (yy <= cy); fresh = here
            k = d / r; ring = sum(np.clip(1 - np.abs(k - q) * r / 1.7, 0, 1) for q in (.98, .80, .62)); ray = np.clip(1 - np.abs(((np.degrees(np.arctan2(cy - yy, xx - cx)) + 9) % 18) - 9) * np.pi / 180 * d / 1.3, 0, 1) * (k < .62) * (k > .16)
            line[fresh] = np.maximum(ring, ray)[fresh]
    img = layer(img, line * .95, rgb("b9985c")); save("fans", img * fibre(S, 4, 9), line * .5 + .1 * smooth(S, 1, 5), 1.5)

def meadow():
    S = 1024; img = np.full((S, S, 3), rgb("eef0e6")); height = np.zeros((S, S)); g = np.random.default_rng(8)
    def stamp(shape, colour, amount=1.):
        nonlocal img
        m = big(S, shape, 2); img = layer(img, m * amount, rgb(colour)); height[:] = np.maximum(height, m * .3)
    def many(d, Z, make):
        for ox in (-Z, 0, Z):
            for oy in (-Z, 0, Z): make(d, ox, oy)
    spots = [];
    while len(spots) < 26:
        p = g.uniform(0, 1, 2)
        if all(np.hypot(*((p - q + .5) % 1 - .5)) > .155 for q in spots): spots.append(p)
    plans = [(p, g.uniform(-.5, .5), g.uniform(.085, .13), g.integers(3)) for p in spots]
    def stems(d, Z):
        def make(d, ox, oy):
            for p, lean, tall, kind in plans:
                pts = [(p[0] * Z + ox + np.sin(t * lean * 2) * tall * Z * t * .5, p[1] * Z + oy - t * tall * Z) for t in np.linspace(0, 1, 14)]; d.line(pts, fill=255, width=int(Z * .0022))
                for t, side in ((.25, 1), (.38, -1), (.52, 1), (.64, -1)):
                    x, y = pts[int(t * 13)]; a = -1.1 * side - np.pi / 2 + (0 if side > 0 else 0) ; L = tall * Z * .26 * (1.1 - t * .6)
                    tip = (x + side * L * .9, y - L * .55); mid = ((x + tip[0]) / 2, (y + tip[1]) / 2); w = L * .16; d.polygon([(x, y), (mid[0] - w * .5, mid[1] - w), tip, (mid[0] + w * .5, mid[1] + w)], fill=255)
        many(d, Z, make)
    def heads(which):
        def shape(d, Z):
            def make(d, ox, oy):
                for p, lean, tall, kind in plans:
                    x, y = p[0] * Z + ox + np.sin(lean * 2) * tall * Z * .5, p[1] * Z + oy - tall * Z
                    if kind == 0 and which == 0:
                        for a in np.arange(8) * np.pi / 4: d.ellipse([x + np.cos(a) * Z * .013 - Z * .0075, y + np.sin(a) * Z * .013 - Z * .0075, x + np.cos(a) * Z * .013 + Z * .0075, y + np.sin(a) * Z * .013 + Z * .0075], fill=255)
                    if kind == 0 and which == 3: d.ellipse([x - Z * .007, y - Z * .007, x + Z * .007, y + Z * .007], fill=255)
                    if kind == 1 and which == 1: d.pieslice([x - Z * .020, y - Z * .022, x + Z * .020, y + Z * .022], 180, 360, fill=255); d.ellipse([x - Z * .02, y - Z * .006, x + Z * .02, y + Z * .006], fill=255)
                    if kind == 2 and which == 2:
                        for i in range(9): r = Z * .0065 * (1 - i * .07); q = (x + np.sin(i * 2.4) * Z * .006, y + Z * .030 - i * Z * .0068); d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=255)
            many(d, Z, make)
        return shape
    stamp(stems, "8fa184"); stamp(heads(0), "f7f3ea"); stamp(heads(3), "dba24c"); stamp(heads(1), "d98f7c"); stamp(heads(2), "9d97c4"); save("meadow", img * fibre(S, 4, 12), height + .1 * smooth(S, 1, 6), 1.2)

def subway():
    S = 512; yy, xx = np.mgrid[0:S, 0:S]; h, w = S // 4, S // 2; row = yy // h; x = (xx + (row % 2) * w // 2) % w; y = yy % h; e = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(np.float32); tile = np.clip((e - 3) / 2, 0, 1)
    tone = np.random.default_rng(4).uniform(.955, 1.02, (4, 3)); idx = ((xx + (row % 2) * w // 2) // w) % 2; img = np.where(tile[..., None] > 0, 1, 0) * 0 + rgb("cfc8bb"); img = layer(img, tile, rgb("f3efe6")) * tone[row % 4, idx][..., None]
    save("subway", img * (1 + .02 * smooth(S, 12, 8)[..., None]), np.clip((e - 2) / 9, 0, 1) + .12 * smooth(S, 14, 3), 5.)

def hexes():
    S = 1024; W = S / 8; H = W * 2 / np.sqrt(3) * .75; rows = round(S / H); rows += rows % 2; H = S / rows; yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); near = np.full((S, S), 1e9); second = near.copy(); who = np.zeros((S, S), int)
    for r in range(-1, rows + 1):
        for c in range(-1, 9):
            d = np.hypot(xx - (c + (r % 2) * .5) * W, (yy - r * H) * (W * .866 / H)); k = d < near; second = np.where(k, near, np.minimum(second, d)); near = np.where(k, d, near); who = np.where(k, (r % rows) * 8 + (c % 8), who)
    e = (second - near) / 2; tile = np.clip((e - 2.2) / 1.6, 0, 1); g = np.random.default_rng(5); tones = g.uniform(.94, 1.03, rows * 8); dark = np.isin(who, g.choice(rows * 8, rows * 8 // 9, replace=False)); img = np.full((S, S, 3), rgb("b7b0a5")); face = np.where(dark[..., None], rgb("8f9c98"), rgb("ece7dc")) * tones[who][..., None]
    img = img * (1 - tile[..., None]) + face * tile[..., None]; save("hexes", img * (1 + .02 * smooth(S, 14, 7)[..., None]), np.clip((e - 1.5) / 8, 0, 1), 3.)

def checker():
    S, n = 1024, 4; u = S // n; yy, xx = np.mgrid[0:S, 0:S]; x, y = xx % u, yy % u; e = np.minimum(np.minimum(x, u - 1 - x), np.minimum(y, u - 1 - y)).astype(np.float32); dark = (xx // u + yy // u) % 2; veins = np.clip(1 - np.abs(smooth(S, 26, 3) + .35 * smooth(S, 7, 5)) * 26, 0, 1) ** 2; tile = np.clip((e - 1.2) / 1.2, 0, 1)
    img = np.where(dark[..., None], rgb("565a60") + veins[..., None] * 44, rgb("efebe2") - veins[..., None] * 34) * (1 + .03 * smooth(S, 40, 9)[..., None]); img = img * tile[..., None] + rgb("a8a297") * (1 - tile[..., None]); save("checker", img, np.clip(e / 5, 0, 1), 2.5)

def terracotta():
    S, n = 1024, 5; u = S / n; yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); x, y = xx % u, yy % u; wob = 2.5 * smooth(S, 18, 2); e = np.minimum(np.minimum(x, u - x), np.minimum(y, u - y)) + wob; tile = np.clip((e - 5) / 3, 0, 1); g = np.random.default_rng(2); t = g.uniform(0, 1, (n, n)); k = t[(yy // u).astype(int), (xx // u).astype(int)][..., None]
    face = rgb("c07a55") * (1 - k) + rgb("d39a70") * k; face = face * (1 + .10 * smooth(S, 22, 6)[..., None] + .05 * smooth(S, 3, 7)[..., None]); img = face * tile[..., None] + rgb("cbbba3") * (1 - tile[..., None]); save("terracotta", img, np.clip((e - 3) / 14, 0, 1) + .12 * smooth(S, 4, 8), 3.)

def carpet():
    S = 512; g = np.random.default_rng(6); h = np.zeros((S, S), np.float32); yy, xx = np.mgrid[-5:6, -5:6]; bump = np.clip(1 - np.hypot(xx, yy) / 5.2, 0, 1) ** .6     # loops of wool, in slightly uneven rows
    for r in range(S // 8):
        for c in range(S // 8):
            y, x = int(r * 8 + g.integers(-1, 2)), int(c * 8 + (r % 2) * 4 + g.integers(-1, 2)); iy, ix = np.ix_((np.arange(11) + y - 5) % S, (np.arange(11) + x - 5) % S); h[iy, ix] = np.maximum(h[iy, ix], bump * g.uniform(.75, 1))
    img = np.full((S, S, 3), rgb("ece6da")) * (.62 + .40 * h[..., None]) * (1 + .05 * smooth(S, 18, 5)[..., None]); save("carpet", img, h, 3.2)

def grasscloth():
    S = 512; g = np.random.default_rng(3); lines = ndimage.gaussian_filter(g.normal(size=(S, S)), (.7, 26), mode="wrap"); lines /= np.abs(lines).max(); knots = np.clip(ndimage.gaussian_filter(g.normal(size=(S, S)), (1, 5), mode="wrap") * 9 - 1.4, 0, 1); up = ndimage.gaussian_filter(g.normal(size=(S, S)), (30, .6), mode="wrap"); up /= np.abs(up).max()
    k = 1 + .26 * lines + .06 * up - .10 * knots; save("grasscloth", rgb("e2d6bd") * k[..., None], lines + .3 * up, 1.6)

def slate():
    S = 1024; g = np.random.default_rng(9); img = np.full((S, S, 3), rgb("77746e")); height = np.zeros((S, S)); y = 0
    for h, cuts in ((256, (0, 384, 768)), (128, (0, 256, 640)), (256, (128, 512, 896)), (128, (64, 448, 768)), (256, (0, 320, 704))):
        for i, a in enumerate(cuts):
            b = cuts[(i + 1) % len(cuts)] + (S if i == len(cuts) - 1 else 0); cols = np.arange(a + 3, b - 3) % S; rows = np.arange(y + 3, y + h - 3); tone = rgb(["8d9096", "7e838b", "9a978f", "868c8c"][g.integers(4)]) * g.uniform(.94, 1.06); img[np.ix_(rows, cols)] = tone; height[np.ix_(rows, cols)] = 1
        y += h
    cleft = smooth(S, 10, 11) + .5 * smooth(S, 3, 12) + .8 * smooth(S, 40, 13); save("slate", img * (1 + .13 * cleft[..., None]), ndimage.gaussian_filter(height, 1.5, mode="wrap") + .35 * cleft, 2.6)

def mural():
    """Hills in mist, one long picture that repeats sideways: 4.8 by 2.4 metres."""
    W, H = 2048, 1024; yy = np.arange(H)[:, None] / H; x = np.arange(W) / W * 2 * np.pi; img = rgb("f3e9dc") * (1 - yy[..., None]) + rgb("efd9c6") * yy[..., None]; img = np.repeat(img, W, 1); g = np.random.default_rng(14)
    for i, (level, tone) in enumerate((( .40, "d9d3d0"), (.50, "bcc6c6"), (.60, "95aaa9"), (.71, "6d8a86"), (.83, "49685f"))):
        ridge = sum(g.uniform(.4, 1) / k ** 1.25 * np.sin(k * x + g.uniform(0, 6.28)) for k in range(1, 26 + i * 12)); ridge = level - .045 * ridge / 1.2
        m = np.clip((yy - ridge) * H / 2, 0, 1); mist = np.clip((yy - ridge) / .17, 0, 1); tone = rgb(tone); col = tone * (1 - mist[..., None] * .55) + rgb("f0e2d4") * mist[..., None] * .55; img = img * (1 - m[..., None]) + col * m[..., None]
    save("mural", img * (1 + .012 * np.random.default_rng(1).normal(size=(H, W, 1))), np.zeros((H, W)), 1.)

def lawn():
    S = 512; g = np.random.default_rng(21); im = Image.new("L", (S, S), 70); d = ImageDraw.Draw(im)      # short blades, each a stroke
    for tone in range(6):
        for _ in range(5200):
            x, y = g.uniform(0, S, 2); a = g.normal(-1.57, .5); L = g.uniform(6, 15)
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    if -20 < x + ox < S + 20 and -20 < y + oy < S + 20: d.line([(x + ox, y + oy), (x + ox + np.cos(a) * L, y + oy + np.sin(a) * L)], fill=int(80 + tone * 26 + g.uniform(-12, 12)), width=1 + (tone > 3))
    h = np.asarray(im).astype(np.float32) / 255; img = (rgb("6d8a45") * (1 - h[..., None]) + rgb("a8c070") * h[..., None]) * (.72 + .5 * h[..., None]) * (1 + .08 * smooth(S, 40, 5)[..., None]); save("lawn", img, h, 2.2)

for make in (lawn, stripe, fans, meadow, subway, hexes, checker, terracotta, carpet, grasscloth, slate, mural): make()
