#!/usr/bin/env python3
"""Paint patterns onto the cloth of a garment, by its real shape instead of its UVs.

python tools/print_cloth.py [garment ...]
Stripes run round the body and round the sleeves, checks meet at the seams, flowers
lie where they fall. Folds, buttons and other materials of the original picture stay.
Writes client/assets/garments/<garment>_print_<file>.jpg; garments.gd names it in
"prints", so one mesh has plain colours and patterns. PRINTS below lists them.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import OUT, load, pad
from people_paint import texels, spread, ease

rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
TALL = 1.75  # metres per model unit, so sizes below are centimetres on a person

class Cloth:
    """Every texel's place on the body: along the limb or trunk and round it, in centimetres."""
    def __init__(self, name, size=1024):
        path = next(p for p in (OUT / f"female_{name}.glb", OUT / f"male_{name}.glb") if p.exists()); q = load(path); base = q["base"].convert("RGB").resize((size, size), Image.LANCZOS); self.q, self.size = q, size
        uv = q["uv"][q["f"]] % 1.00001; T, B = texels(np.stack([uv[..., 0], 1 - uv[..., 1]], -1), q["f"], size); self.on = on = T >= 0; v, f = q["v"], q["f"]
        self.p = p = np.einsum("ij,ijk->ik", B[on], v[f[T[on]]]) * TALL * 100; self.n = np.einsum("ij,ijk->ik", B[on], q["n"][f[T[on]]]); self.raw = np.asarray(base).astype(float)[on]
        z = np.abs(p[:, 2]); sleeve = (z > .135 * TALL * 100) & (p[:, 1] > .66 * TALL * 100); self.arm = sleeve
        mid = np.array([p[sleeve][:, 0].mean(), p[sleeve][:, 1].mean()]) if sleeve.any() else np.zeros(2)
        self.along = np.minimum(p[:, 1], (.80 - (z / TALL / 100 - .07)) * TALL * 100); a = np.arctan2(p[:, 2], p[:, 0] + 2.0); leg = p[:, 1] < .44 * TALL * 100; self.around = np.where(sleeve, np.arctan2(p[:, 1] - mid[1], p[:, 0] - mid[0]) * 7.0, a * 15.0)
    def cover(self, cloth, keep=(.45, .8), dark=.0):
        """1 where the garment's own cloth is, 0 on buttons, zips and other materials."""
        c = rgb(cloth); light = self.raw.mean(1); hue = np.linalg.norm(self.raw / np.maximum(light, 5)[:, None] - c / c.mean(), axis=1); m = 1 - ease((hue - keep[0]) / (keep[1] - keep[0])); return m * ease((light / c.mean() - dark) / .12) if dark else m
    def paint(self, name, file, colour, cloth, depth=.75, **k):
        light = self.raw.mean(1); m = self.cover(cloth, **k)[:, None]; fold = (np.maximum(light, 4) / rgb(cloth).mean()) ** depth; new = np.where(fold[:, None] <= 1, colour * fold[:, None], colour + (255 - colour) * np.clip((fold[:, None] - 1) * .35, 0, .6))
        out = np.zeros((self.size, self.size, 3)); out[self.on] = self.raw * (1 - m) + new * m; img = spread(out, self.on) if False else out; img = pad(Image.fromarray(img.clip(0, 255).astype(np.uint8)), self.q["uv"], self.q["f"]); img.save(OUT / f"{name}_print_{file}.jpg", "JPEG", quality=88)
        avg = np.median(colour, 0) if colour.ndim > 1 else colour; print(name, file, "average %02x%02x%02x" % tuple(np.mean(colour, 0).clip(0, 255).astype(int)))

def soft(x, edge=.12): return np.clip(x / edge + .5, 0, 1)

def stripes(c, colours, widths, along=None):
    """Bands round body and sleeves; widths in centimetres, repeated."""
    s = (c.along if along is None else along) % sum(widths); out = np.zeros((len(s), 3)); at = 0; out[:] = rgb(colours[-1])
    for col, w in zip(colours, widths):
        k = (soft(s - at) * soft(at + w - s))[:, None]; out = out * (1 - k) + rgb(col) * k; at += w
    return out

def check(c, ground, bands):
    """A woven check: (colour, start, width, strength) bands in both directions over a repeat."""
    rep = bands[0]; out = np.tile(rgb(ground), (len(c.along), 1)); way = [c.along, np.where(c.arm, c.around, np.arctan2(c.p[:, 2], c.p[:, 0] + 2) * 15.0)]
    way[1] = np.where(c.arm, way[1], np.sign(c.p[:, 2]) * 0 + c.p[:, 2] * (np.abs(c.n[:, 0]) > .55) + (c.p[:, 0] + 40) * (np.abs(c.n[:, 0]) <= .55))
    for w in way:
        s = w % rep
        for col, a, b, k in bands[1]: m = (soft(s - a) * soft(a + b - s) * k)[:, None]; out = out * (1 - m) + rgb(col) * m
    twill = .985 + .03 * (np.sin((c.along + way[1]) * 2 * np.pi / .55) > 0); return out * twill[:, None]

def tartan_shirt(c):
    """The flannel shirt had flat unpainted patches at the pockets: its own check, woven anew over the whole cloth."""
    out = check(c, "8a2326", (12.0, [("541c22", 0.0, 4.6, .75), ("e9dccb", 6.2, 1.7, .86), ("b5282b", 8.3, 1.5, .7), ("e9dccb", 10.6, .35, .8)]))
    deep = .90 + .10 * np.clip(c.n[:, 1] + .6, 0, 1) - .06 * (np.abs(np.sin(c.p[:, 1] * .23 + c.p[:, 2] * .11)) < .12)
    img = np.zeros((c.size, c.size, 3)); img[c.on] = out * deep[:, None]; img = pad(Image.fromarray(img.clip(0, 255).astype(np.uint8)), c.q["uv"], c.q["f"]); img.save(OUT / "flannel_shirt_basecolor.jpg", "JPEG", quality=90); print("flannel shirt woven anew, middle colour %02x%02x%02x" % tuple(np.median(out, 0).astype(int)))

def scatter(c, gap, seed=3):
    """Points spread evenly over the cloth, and for every texel its nearest one: distance and angle on the surface."""
    from scipy.spatial import cKDTree
    rng = np.random.default_rng(seed); order = rng.permutation(len(c.p))[:60000]; tree, picked = None, []
    grid = {}
    for i in order:
        p = c.p[i]; key = tuple((p // gap).astype(int)); near = [j for a in (-1, 0, 1) for b in (-1, 0, 1) for d in (-1, 0, 1) for j in grid.get((key[0] + a, key[1] + b, key[2] + d), ())]
        if all(((c.p[j] - p) ** 2).sum() > gap * gap for j in near): grid.setdefault(key, []).append(i); picked.append(i)
    q = np.array(picked); d, k = cKDTree(c.p[q]).query(c.p); off = c.p - c.p[q][k]; n = c.n[q][k]; up = np.array([0, 1., 0]) - n * n[:, 1:2]; up = np.where(np.linalg.norm(up, axis=1, keepdims=True) > .2, up, np.array([1., 0, 0])); up /= np.linalg.norm(up, axis=1, keepdims=True) + 1e-9; side = np.cross(up, n); x, y = (off * side).sum(1), (off * up).sum(1); return np.hypot(x, y), np.arctan2(y, x), k, len(q), rng

def flowers(c, ground, petals, heart, leaf, size=1.5, gap=4.2, seed=3, number=5):
    r, a, k, n, rng = scatter(c, gap, seed); out = np.tile(rgb(ground), (len(r), 1)); s = rng.uniform(.75, 1.15, n)[k] * size; turn = rng.uniform(0, 6.28, n)[k]; col = np.array([rgb(p) for p in petals])[rng.integers(0, len(petals), n)][k]
    la = np.minimum(np.abs((a - turn + np.pi) % (2 * np.pi) - np.pi), np.abs((a - turn - 2.3 + np.pi) % (2 * np.pi) - np.pi)); m = (soft(.30 - la * (r / s) * .9 + .0, .25) * soft(r - .5 * s) * soft(s * 1.55 - r))[:, None]; out = out * (1 - m) + rgb(leaf) * m
    edge = s * (.66 + .34 * np.abs(np.cos((a - turn) * number / 2))); m = soft(edge - r)[:, None]; shade = (.80 + .20 * np.clip(r / s, 0, 1))[:, None]; out = out * (1 - m) + col * shade * m; m = soft(.24 * s - r)[:, None]; return out * (1 - m) + rgb(heart) * m

def dots(c, ground, colour, size=.45, gap=2.2, seed=4):
    r, a, k, n, rng = scatter(c, gap, seed); m = soft(size - r)[:, None]; return rgb(ground) * (1 - m) + rgb(colour) * m

def chest(c, ground, draw, height=121.0):
    """A picture on the chest. draw(x, y, out) paints on points given in centimetres from its middle (x to the wearer's left)."""
    out = np.tile(rgb(ground), (len(c.p), 1)); on = (c.n[:, 0] > .05) & ~c.arm & (c.p[:, 0] > 0); out[on] = draw(-c.p[on][:, 2], c.p[on][:, 1] - height, out[on]); return out

def lay(out, mask, colour): m = np.clip(mask, 0, 1)[:, None]; return out * (1 - m) + (rgb(colour) if isinstance(colour, str) else colour) * m

def sunset(x, y, out):
    """A low sun behind five bars of sea."""
    d = np.hypot(x, y); t = np.clip((y + 9) / 18, 0, 1)[:, None]; sun = rgb("d8436a") * (1 - t) + rgb("f6b64a") * t; bars = sum(soft(.35 + .22 * k - np.abs(y + 1.6 + 1.9 * k), .1) for k in range(5)); return lay(out, soft(9 - d, .15) * (1 - np.clip(bars, 0, 1)), sun)

def orbit(x, y, out):
    """A ringed planet with three moons."""
    a = np.radians(24); u, w = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a); d = np.hypot(x, y); e = np.hypot(u / 10.5, w / 3.0); ring = soft(.13 - np.abs(e - 1), .04); planet = soft(5.4 - d, .12)
    out = lay(out, ring * (w > 0), "e8b24a"); out = lay(out, planet, "3a5a9a"); out = lay(out, planet * soft(.9 - np.abs(w - 1.6 - .1 * u), .2), "6f9ad0"); out = lay(out, planet * soft(.6 - np.abs(w + 2.2), .2), "27407a"); out = lay(out, ring * (w <= 0), "e8b24a")
    for px, py, r in ((-8.5, 6.5, .9), (8.0, 7.2, .6), (6.8, -7.4, 1.1)): out = lay(out, soft(r - np.hypot(x - px, y - py), .12), "d9694a")
    return out

def swirl(c, colours, turns=2.4, height=118.0):
    """Tie-dye: arms of colour winding out from the chest, all round the shirt."""
    x, y = np.where(c.p[:, 0] > 0, c.p[:, 2], 40 - np.abs(c.p[:, 2])), c.p[:, 1] - height; r = np.hypot(x, y); a = np.arctan2(y, x) / (2 * np.pi) + r / 26 * turns * .5 + .02 * np.sin(r * 1.7) + .015 * np.sin(np.arctan2(y, x) * 9); n = len(colours); t = (a * 2 % 1) * n; k = t.astype(int) % n; f = ease((t % 1 - .55) / .45)[:, None]
    p = np.array([rgb(h) for h in colours]); return (p[k] * (1 - f) + p[(k + 1) % n] * f) * (.94 + .06 * np.sin(r * 2.1 + a * 40))[:, None]

def blocks(c, colours, heights):
    """Broad fields of colour from the hem up; heights in centimetres above the floor."""
    out = np.tile(rgb(colours[0]), (len(c.along), 1))
    for col, h in zip(colours[1:], heights): m = soft(c.p[:, 1] - h, .3)[:, None]; out = out * (1 - m) + rgb(col) * m
    return out

def nordic(c, ground, one, two):
    """A knitted yoke: rows of small stitches, diamonds and firs in bands over the chest, cuffs and hem."""
    row, col = np.floor(c.along / .62), np.where(c.arm, c.around, np.arctan2(c.p[:, 2], c.p[:, 0] + 2) * 15.0) / .62; k = np.floor(col); top = np.floor(134 / .62); r = top - row; out = np.tile(rgb(ground), (len(row), 1)); m = np.zeros(len(row)); n = np.zeros(len(row))
    t = r % 34; d = np.abs((k + 8) % 16 - 8)
    m = np.where((t >= 4) & (t < 17), np.abs(d - np.abs(t - 10)) < 1.2, m); m = np.where((t >= 7) & (t <= 13) & (d + np.abs(t - 10) >= 10), 1, m); n = np.where((t >= 8) & (t <= 12) & (d + np.abs(t - 10) < 3), 1, n)
    m = np.where((t == 1) | (t == 19), (k % 2) == 0, m); n = np.where((t == 2) | (t == 18), 1, n); m = np.where((t >= 22) & (t < 33), (k % 6 == 0) & (t % 6 == 0) | (k % 6 == 3) & (t % 6 == 3), m); show = (r > 6)
    for mask, colour in ((m, one), (n, two)): w = (mask.astype(bool) & show)[:, None]; out = np.where(w, rgb(colour), out)
    return out

TARTAN = lambda a, b, line, rep=11.0: (rep, ((a, 0, rep * .36, .62), (b, rep * .46, rep * .16, .55), (line, rep * .80, .55, .75), (line, rep * .17, .35, .5)))
PRINTS = {
    "knit_sweater": ("cab799", {}, {"nordic": lambda c: nordic(c, "2f3f58", "e9e2d2", "b2413a")}),
    "pleated_skirt": ("3a4a5c", {}, {"tartan_red": lambda c: check(c, "9a2a2c", TARTAN("2a2430", "23402f", "e6cf8a", 9.0)), "tartan_grey": lambda c: check(c, "8f9094", TARTAN("55575e", "3c3e45", "d9b35a", 9.0))}),
    "camp_shirt": ("d9cfbd", {}, {
        "hibiscus": lambda c: flowers(c, "1f5a66", ("e8694a", "f0b04a", "f2e4cf"), "f6d873", "3f9a78", 3.0, 7.2, 5),
        "daisies": lambda c: flowers(c, "d9785a", ("f7f0e0",), "e8b13c", "8c3f36", 1.5, 4.6, 8, 8),
        "resort": lambda c: stripes(c, ("e9dcc0", "2f7f8c", "e9dcc0", "d98a4a"), (3.2, 1.4, 3.2, 1.4), np.where(c.arm, c.around, np.where(np.abs(c.n[:, 0]) > .5, c.p[:, 2], c.p[:, 0] + 40)))}),
    "swim_shorts": ("1c9cc8", {}, {
        "palms": lambda c: flowers(c, "163c4c", ("4fa588", "8cc07a"), "e8d27a", "2f7a68", 3.2, 6.4, 21, 9),
        "surf": lambda c: stripes(c, ("f0e6d0", "e07a4a", "f0c25a", "2f7f8c"), (6.0, 1.6, 1.6, 1.6))}),
    "big_tee": ("dcd2c0", {}, {
        "sunset": lambda c: chest(c, "25304c", sunset),
        "orbit": lambda c: chest(c, "ece4d4", orbit),
        "tiedye": lambda c: swirl(c, ("e9e2d4", "e2789a", "f0b45a", "5fb0b8", "7a6ac0")),
        "breton": lambda c: stripes(c, ("2b3a5c", "ece6da"), (1.2, 2.6))}),
    "wrap_skirt": ("e2504e", {}, {
        "lagoon": lambda c: flowers(c, "f0e6d4", ("2f7f8c", "e07a4a"), "f0c25a", "5f9a80", 2.6, 6.2, 31),
        "dots": lambda c: dots(c, "2c3a5c", "f0e8d8", .55, 2.6)}),
    "sun_dress": ("ddd3c2", {}, {
        "poppies": lambda c: flowers(c, "f1e8d8", ("cf4a36", "d9694a"), "3a2a28", "7d9a5e", 1.7, 5.4, 11),
        "meadow": lambda c: flowers(c, "35507c", ("f3ecdc", "f0c25a", "e59aa0"), "d98a3a", "86a878", 1.3, 4.2, 12, 6)}),
    "polo_shirt": ("e6d9bd", {}, {
        "stripe_navy": lambda c: stripes(c, ("28375c", "ece4d2"), (1.6, 2.6)),
        "retro": lambda c: stripes(c, ("2f6d66", "ecdcb8", "c8743c", "ecdcb8", "5c3a2c", "ecdcb8"), (3.0, 1.0, 3.0, 1.0, 3.0, 6.0))}),
}

def main(only):
    if not only or "flannel_shirt" in only: tartan_shirt(Cloth("flannel_shirt"))
    for name, (cloth, kept, rows) in PRINTS.items():
        if only and name not in only: continue
        c = Cloth(name)
        for file, make in rows.items(): c.paint(name, file, make(c), cloth, **kept)

if __name__ == "__main__": main(sys.argv[1:])
