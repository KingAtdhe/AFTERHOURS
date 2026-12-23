#!/usr/bin/env python3
"""What may lie on the skin of a person: vitiligo, freckles, beauty spots, painted
nails and tattoos, as masks on the shared body and head.

python tools/people_skin.py   (folder: PEOPLE_SOURCE, see people_fit.py)
body_marks.png: r field of the patches, g finger nails, b freckles.
head_marks.png: r field of the patches, g beauty spots.
ink_a.png, ink_b.png: three tattoos each, one per channel (INK in person.gd names them).
All positions are the woman's; both bodies and all heads share points and UV map.
The designs are drawn here, unrolled: across a limb, and along it.
"""
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import SOURCE
from people_paint import OUT, texels, spread, vertex_normals, ease
from glb import Glb

K = 6000  # pixels of a design per unit of the body

def field(p, scale, seed, terms=70):
    """Smooth noise in space, about -1 to 1."""
    r = np.random.default_rng(seed); w = r.normal(size=(terms, 3)) / scale; f = r.random(terms) * 2 * np.pi; return (np.cos(p @ w.T + f) @ r.normal(size=terms)) / math.sqrt(terms / 2)

def patches(p, sites):
    """Vitiligo is roughly the same on both sides and begins round eyes, mouth, hands and joints."""
    q = p * [1, 1, 0]; q[:, 2] = np.abs(p[:, 2]); n = .62 * field(q, .030, 5) + .30 * field(p, .017, 8) + .16 * field(p, .007, 9); near = np.zeros(len(p))
    for at, r, much in sites: near = np.maximum(near, much * np.exp(-(((q - at) / r) ** 2).sum(1)))
    return np.clip(.5 + .22 * n + .30 * near, 0, 1)

class Sheet:
    def __init__(s, wide, high): s.w, s.h = int(wide * K), int(high * K); s.im = Image.new("L", (s.w, s.h)); s.d = ImageDraw.Draw(s.im)
    def line(s, pts, w): s.d.line([tuple(p) for p in pts], fill=255, width=int(w), joint="curve"); [s.d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255) for x, y in (pts[0], pts[-1])]
    def disc(s, x, y, r, fill=255): s.d.ellipse([x - r, y - r, x + r, y + r], fill=fill)
    def ring(s, x, y, r, w): s.d.ellipse([x - r, y - r, x + r, y + r], outline=255, width=int(w))
    def leaf(s, x, y, a, size, slim=.34, veins=True):
        t = np.linspace(0, 1, 18); side = slim * size * np.sin(np.pi * t) ** .8 * (1 - .35 * t); c, k = math.cos(a), math.sin(a); at = lambda u, v: (x + u * c - v * k, y + u * k + v * c)
        s.d.polygon([at(size * u, v) for u, v in zip(t, side)] + [at(size * u, -v) for u, v in zip(t[::-1], side[::-1])], fill=255)
        if veins:
            s.d.line([at(size * .06, 0), at(size * .90, 0)], fill=0, width=max(3, int(size * .045)))
            for u in (.28, .46, .64): [s.d.line([at(size * u, 0), at(size * (u + .15), v * slim * size * .62)], fill=0, width=max(3, int(size * .035))) for v in (-1, 1)]

def vines():
    s = Sheet(.150, .250); r = np.random.default_rng(3); y = np.linspace(20, s.h - 20, 260)
    for phase, amp in ((0, .20), (math.pi, .20)):
        x = s.w * (.5 + amp * np.sin(y / s.h * 4.2 * math.pi + phase)); s.line(list(zip(x, y)), 11)
        for i in range(6, 254, 11):
            d = math.atan2(y[i + 1] - y[i], x[i + 1] - x[i]); side = 1 if i // 11 % 2 else -1; s.leaf(x[i], y[i], d + side * (.9 + .25 * r.random()), 92 + 38 * r.random())
    for fx, fy in ((.50, .13), (.28, .40), (.72, .62), (.45, .87)):
        X, Y = s.w * fx, s.h * fy; s.disc(X, Y, 92, 0)
        for k in range(7): s.leaf(X, Y, k * 2 * math.pi / 7, 86, .42, False)
        for k in range(7): s.d.line([(X, Y), (X + 60 * math.cos(k * 2 * math.pi / 7), Y + 60 * math.sin(k * 2 * math.pi / 7))], fill=0, width=5)
        s.disc(X, Y, 24, 0); s.disc(X, Y, 15)
    return s.im
def bands():
    s = Sheet(.150, .250); s.d.rectangle([0, 1130, s.w, 1235], fill=255)
    for y, h in ((1085, 14), (1268, 14), (1010, 6)): s.d.rectangle([0, y, s.w, y + h], fill=255)
    n = 15
    for i in range(n): x = (i + .5) * s.w / n; s.d.polygon([(x - 24, 1050), (x, 1024), (x + 24, 1050), (x, 1076)], fill=255)
    for i in range(n * 2): s.disc((i + .5) * s.w / n / 2, 1306, 8)
    return s.im
def moons():
    s = Sheet(.150, .250); X = s.w * .5
    for i, (y, f) in enumerate(zip(np.linspace(860, 1390, 7), (.15, .45, .75, 1, .75, .45, .15))):
        r = 27 + 13 * f; t = np.linspace(-math.pi / 2, math.pi / 2, 24); side = 1 if i < 3 else -1; s.ring(X, y, r, 4)
        if f == 1: s.disc(X, y, r); [s.disc(X + a, y + b, c, 0) for a, b, c in ((-12, -9, 7), (10, 6, 9), (-3, 16, 5))]
        else: s.d.polygon([(X + side * r * math.cos(a), y + r * math.sin(a)) for a in t] + [(X + side * r * (1 - 2 * f) * math.cos(a), y + r * math.sin(a)) for a in t[::-1]], fill=255)
    r = np.random.default_rng(6)
    for _ in range(26):
        x, y, z = X + r.choice([-1, 1]) * r.uniform(62, 128), r.uniform(840, 1410), r.uniform(4, 13)
        if z > 9: s.d.polygon([(x, y - 1.7 * z), (x + .3 * z, y - .3 * z), (x + 1.7 * z, y), (x + .3 * z, y + .3 * z), (x, y + 1.7 * z), (x - .3 * z, y + .3 * z), (x - 1.7 * z, y), (x - .3 * z, y - .3 * z)], fill=255)
        else: s.disc(x, y, z * .6)
    return s.im
def waves():
    s = Sheet(.150, .250); n = 6; W = s.w / n
    for row, (y, w) in enumerate(((330, 15), (372, 10), (408, 6))): x = np.linspace(0, s.w, 300); s.line(list(zip(x, y + 17 * np.sin(x / W * 2 * math.pi + row * .9))), w)
    ridge = [(0, 285), (.07, 215), (.12, 245), (.20, 150), (.28, 235), (.33, 205), (.42, 120), (.52, 225), (.58, 190), (.66, 250), (.75, 165), (.84, 240), (.91, 205), (1, 285)]; s.line([(a * s.w, b) for a, b in ridge], 11)
    for a, b in ((.20, 150), (.42, 120), (.75, 165)): X = a * s.w; s.d.polygon([(X, b), (X - 32, b + 42), (X - 13, b + 34), (X, b + 54), (X + 13, b + 34), (X + 32, b + 42)], fill=255)
    s.ring(s.w * .56, 105, 34, 9); return s.im
def fern():
    s = Sheet(.260, .230); y = np.linspace(s.h - 60, 90, 200); x = s.w * .5 + 60 * np.sin(np.linspace(0, 2.2, 200)); s.line(list(zip(x, y)), 11)
    for i in range(12, 196, 9):
        size = 230 * math.sin(math.pi * (.18 + .80 * i / 200)) ** .9; d = math.atan2(y[i + 1] - y[i], x[i + 1] - x[i])
        for side in (-1, 1):
            a = d + side * 1.05; n = max(3, int(size / 26))
            for k in range(1, n): u = size * k / n; [s.leaf(x[i] + u * math.cos(a), y[i] + u * math.sin(a), a + v * .95, 34 * (1.15 - k / n), .36, False) for v in (-1, 1)]
            s.line([(x[i], y[i]), (x[i] + size * math.cos(a), y[i] + size * math.sin(a))], 5)
    return s.im
def sun():
    s = Sheet(.150, .130); X, Y = s.w / 2, s.h / 2; s.ring(X, Y, 128, 11); s.ring(X, Y, 100, 5); s.disc(X, Y, 46); s.disc(X, Y, 34, 0); s.disc(X, Y, 13)
    for k in range(12): a = k * math.pi / 6; s.leaf(X + 146 * math.cos(a), Y + 146 * math.sin(a), a, 150 if k % 2 == 0 else 96, .22, k % 2 == 0); s.disc(X + 73 * math.cos(a + .26), Y + 73 * math.sin(a + .26), 9)
    for k in range(24): a = (k + .5) * math.pi / 12; s.disc(X + (262 if k % 2 else 250) * math.cos(a), Y + (262 if k % 2 else 250) * math.sin(a), 7)
    return s.im

def look(im, x, y):
    """Value of a design at places in pixels; nothing outside of it."""
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(2.2)), float) / 255; ok = (x >= 0) & (y >= 0) & (x < a.shape[1] - 1) & (y < a.shape[0] - 1); out = np.zeros(len(x)); out[ok] = a[y[ok].astype(int), x[ok].astype(int)]; return out

def limb(p, body, along, side, lo, hi):
    """Angle round a limb (0 on its outer or back side) times its radius, and the place along it."""
    other = [k for k in range(3) if k != along]; t = p[:, along] * side; me = body[(body[:, along] * side > lo - .02) & (body[:, along] * side < hi + .02)]; me = me[me[:, 2] * side > .02] if along == 1 else me; ts = np.linspace(lo, hi, 24); s = me[:, along] * side
    mid = np.array([[(me[np.abs(s - k) < .014][:, o].min() + me[np.abs(s - k) < .014][:, o].max()) / 2 for o in other] for k in ts]); d = np.column_stack([p[:, o] - np.interp(t, ts, mid[:, i]) for i, o in enumerate(other)]); return d, t

def main():
    body(1024, False); body(2048, True); head()

def body(size, inked):
    work = SOURCE / "build"; b = dict(np.load(work / "body_uv.npz")); v, f = b["female"], b["f"]; T, B = texels(b["uv"], f, size); on = T >= 0; n = vertex_normals(v, f); P = np.einsum("ij,ijk->ik", B[on], v[f[T[on]]]); N = np.einsum("ij,ijk->ik", B[on], n[f[T[on]]]); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    put = lambda *c: spread(np.stack([_fill(on, x) for x in c], -1), on); save = lambda a, name: (Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(OUT / name), print(name))
    g = Glb("client/assets/avatars/female-avatar-mobile.glb"); s = g.j["skins"][0]; J = {g.j["nodes"][k]["name"].split(":")[-1]: m for k, m in zip(s["joints"], np.linalg.inv(g.acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3])}
    hands = [((-.035, .778, .47), (.05, .03, .06), 1.0), ((-.036, .778, .254), (.05, .05, .035), .35), ((-.01, .308, .078), (.05, .04, .05), .5), ((.02, .03, .09), (.08, .03, .05), .6), ((-.01, .62, .0), (.08, .05, .08), .2)]
    nail = np.zeros(len(P))
    for S in () if inked else ("Left", "Right"):
        for F in ("Thumb", "Index", "Middle", "Ring", "Pinky"):
            a, z = J[f"{S}Hand{F}3"], J[f"{S}Hand{F}4"]; d = (z - a) / np.linalg.norm(z - a); mine = np.linalg.norm(np.cross(P - a, d), axis=1) < .0085; u = (P - a) @ d; end = u[mine & (u > 0) & (u < .05)].max(); up = np.array([.0, 1, 0]) if F != "Thumb" else np.array([.45, .85, 0.]); up = up - d * (up @ d); up /= np.linalg.norm(up); across = np.cross(d, up); w = np.abs((P - a) @ across - np.median(((P - a) @ across)[mine & (u > end - .008)]))
            long, wide = (.0078, .0038) if F != "Pinky" else (.0062, .0030); wide *= 1.25 if F == "Thumb" else 1; e = ((u - (end - long * .55)) / (long * .62)) ** 2 + (w / wide) ** 2; nail = np.maximum(nail, mine * ease((1.15 - e) / .35) * ease((N @ up - .15) / .25))
    cell = np.floor(P / .0062); h = np.abs(np.sin(cell @ [127.1, 311.7, 74.7]) * 43758.5) % 1; h2 = np.abs(np.sin(cell @ [269.5, 183.3, 246.1]) * 24634.6) % 1; at = (cell + .3 + .4 * np.column_stack([h, h2, (h * 7.3) % 1])) * .0062; sun_ = np.clip(ease((P[:, 1] - .70) / .05) + .35 * (np.abs(P[:, 2]) > .12), 0, 1); spots = ease((.0008 + .0010 * h2 - np.linalg.norm(P - at, axis=1)) / .0006) * (h > .45) * sun_
    if not inked: return save(put(patches(P, hands), nail, spots), "body_marks.png")
    arm, t = limb(P, v, 2, 1, .10, .375); R = .150 / (2 * math.pi); ax, ay = (np.arctan2(arm[:, 0], arm[:, 1]) / (2 * math.pi) + .5) * .150 * K, (t - .125) * K; right = (t > .125) & (P[:, 1] > .70)
    arm2, t2 = limb(P, v, 2, -1, .10, .375); bx, by = (np.arctan2(arm2[:, 0], arm2[:, 1]) / (2 * math.pi) + .5) * .150 * K, (t2 - .125) * K; left = (t2 > .125) & (P[:, 1] > .70)
    leg, q = limb(P, v, 1, 1, .06, .30); calf = (P[:, 2] > .02) & (P[:, 1] > .07) & (P[:, 1] < .30) & (np.abs(P[:, 2]) < .17); lx, ly = (np.arctan2(leg[:, 0], leg[:, 1]) / (2 * math.pi) + .5) * .260 * K, (.300 - P[:, 1]) * K
    sx, sy = (np.arctan2(arm2[:, 0], arm2[:, 1]) / (2 * math.pi) + .5) * .150 * K, (t2 - .240) * K
    save(put(look(vines(), ax, ay) * right, look(bands(), ax, ay) * right, look(moons(), ax, ay) * right), "ink_a.png"); save(put(look(waves(), bx, by) * left, look(fern(), lx, ly) * calf, look(sun(), sx, sy) * left), "ink_b.png")

def head():
    h = dict(np.load(SOURCE / "build" / "heads_uv.npz")); save = lambda a, name: (Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(OUT / name), print(name)); f = h["f"]; T, B = texels(h["uv"], f, 512); on = T >= 0; V = h["v_asi"]; P = np.einsum("ij,ijk->ik", B[on], V[f[T[on]]]); eye = V[h["r_eyeR"][1]].mean(0) * [1, 1, 1]; eye[2] = abs(eye[2]); mouth = V[h["r_lips"][3]].mean(0) * [1, 1, 0]
    mole = np.zeros(len(P))
    for y, z, size in ((mouth[1] + .009, .0165, .0011), (eye[1] - .014, -.0215, .0009), (mouth[1] - .012, -.013, .0008)): mole = np.maximum(mole, ease((size * 1.3 - np.hypot(P[:, 1] - y, P[:, 2] - z)) / (size * .5)) * (P[:, 0] > .01))
    put = lambda *c: spread(np.stack([_fill(on, x) for x in c], -1), on); save(put(patches(P, [(eye, (.03, .019, .021), 1.25), (mouth, (.03, .017, .026), 1.15), ((.02, .945, .02), (.03, .012, .02), .3)]), mole, np.zeros(len(P))), "head_marks.png")

def _fill(on, x): a = np.zeros(on.shape); a[on] = x; return a

if __name__ == "__main__": main()
