#!/usr/bin/env python3
"""Clothes for the shared body.

python tools/people_clothes.py   (folders: PEOPLE_SOURCE, see people_fit.py)
1. What the Studio characters came with (shirt, jeans, trainers), cut out of
   their meshes with a small atlas of their own.
2. The first clothes that need bare arms and legs. They are cut from the body's
   own surface, or lofted round the hips, so they fit and bend like it: ribbed
   top, denim shorts, pleated skirt, summer dress. Pictures are painted here.
Writes the same files as tools/fit_garment.py; run people_covers.py afterwards.
"""
import sys
from pathlib import Path
import bpy
import numpy as np, trimesh
from PIL import Image
from scipy.ndimage import gaussian_filter
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import AVATARS, OUT, HIS_Y, load, nearest, save, seated, hang
from people_fit import SOURCE, laplacian
from people_head import blender_mesh, loops_of
from people_thin import thin
from people_paint import texels, spread, vertex_normals, ease, base_layer, tangents

y_ = lambda v: v[:, 1]
RECIPES = {n: dict(slot=s, **k) for n, s, k in (
    ("white_tee", "top", dict(hide=lambda v: (y_(v) > .61) & (y_(v) < .775) & (abs(v[:, 2]) < .15))), ("teal_tee", "top", dict(hide=lambda v: (y_(v) > .585) & (y_(v) < .775) & (abs(v[:, 2]) < .15))),
    ("black_jeans", "bottom", dict(hide=lambda v: (y_(v) > .072) & (y_(v) < .600) & (abs(v[:, 2]) < .17))), ("indigo_jeans", "bottom", dict(hide=lambda v: (y_(v) > .072) & (y_(v) < .565) & (abs(v[:, 2]) < .17))),
    ("white_sneakers", "shoes", dict(top=.10)), ("court_sneakers", "shoes", dict(top=.10)),
    ("ribbed_top", "top", dict(hide=lambda v: (y_(v) > .600) & (base_layer(v) > .006))), ("denim_shorts", "bottom", dict(hide=lambda v: (y_(v) > .470) & (y_(v) < .600) & (abs(v[:, 2]) < .17))), ("chino_shorts", "bottom", dict(hide=lambda v: (y_(v) > .445) & (y_(v) < .600) & (abs(v[:, 2]) < .17))),
    ("leggings", "bottom", dict(hide=lambda v: (y_(v) > .092) & (y_(v) < .612) & (abs(v[:, 2]) < .17))), ("sports_top", "top", dict(hide=lambda v: (y_(v) > .668) & (base_layer(v) > .006))),
    ("pleated_skirt", "bottom", dict(hide=lambda v: (y_(v) > .515) & (y_(v) < .612) & (abs(v[:, 2]) < .17))), ("summer_dress", "top", dict(hide=lambda v: (y_(v) > .515) & (base_layer(v) > .008))))}

def finish(who, name, m, colour, relief, rough, body, sit=None, metal=0):
    """Save a garment dict (v, n, uv, f, j, w) with its pictures."""
    q = dict(m); size = colour.shape[0]; q["base"] = Image.fromarray(colour.clip(0, 255).astype(np.uint8)); q["nm"] = Image.fromarray(((relief * .5 + .5) * 255).clip(0, 255).astype(np.uint8)); rm = np.zeros((size, size, 3), np.uint8); rm[..., 1] = np.clip(rough * 255, 0, 255) if np.ndim(rough) else int(rough * 255); rm[..., 2] = metal; q["rm"] = Image.fromarray(rm)
    q["f"] = thin(q["v"], q["f"], {"black_jeans": 3000, "indigo_jeans": 2800, "white_tee": 2300, "teal_tee": 2400, "ribbed_top": 2100}.get(name, len(q["f"])), None, .0018)
    if sit is not None: seated(q, body, sit[0], sit[1], sit[2])
    save(q, body, OUT / f"{who}_{name}.glb"); print(who, name, len(q["v"]), "points", len(q["f"]), "triangles")

def pack(v, f, uv):
    """Same islands, laid closely together."""
    me = blender_mesh(v, f); o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; me.uv_layers.new(name="uv"); me.uv_layers[0].data.foreach_set("uv", uv.ravel().astype(np.float32)); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.006, rotate=True); bpy.ops.object.mode_set(mode="OBJECT"); out = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", out); return out.reshape(-1, 3, 2)

def studio(who, name, slot):
    """Cut one piece of the original outfit out of the Studio character."""
    s = load(AVATARS / f"{who}-avatar-mobile.glb"); v, f, uv = s["v"], s["f"], s["uv"]; reg = np.asarray(Image.open(AVATARS / f"{who}_regions.png")).astype(float) / 255; c = uv[f].mean(1) % 1; P = np.array([[1/3]*3, [.8, .1, .1], [.1, .8, .1], [.1, .1, .8]]); q = np.einsum("bk,tkx->tbx", P, uv[f]) % 1; k = (q * reg.shape[0]).astype(int).clip(0, reg.shape[0] - 1); m = reg[k[..., 1], k[..., 0]].mean(1); mid = v[f].mean(1); him = who == "male"; y, z = mid[:, 1], np.abs(mid[:, 2]); col = np.asarray(s["base"]).astype(float); kk = (q * col.shape[0]).astype(int).clip(0, col.shape[0] - 1); lum = col[kk[..., 1], kk[..., 0]].mean((1, 2))
    if slot == "top": on = m[:, 0] > .5; on &= (y > (.40 if him else .55)) & (y < (.80 if him else .835)) & (z < .26)
    elif slot == "bottom": on = (y < (.57 if him else .66)) & (y > .045) & (m[:, 0] < .5) & (z < .20) & ~((y < .085) & (lum > 95)); on |= m[:, 1] > .6
    else: on = (y < (.075 if him else .095)) & (lum > 78) | (y < .030)
    w, inv = np.unique(v.round(5), axis=0, return_inverse=True); g = trimesh.Trimesh(w, inv.ravel()[f], process=False); adj = g.face_adjacency
    for _ in range(6): n = np.bincount(adj.ravel(), on[adj[:, ::-1].ravel()], len(f)); on = np.where(n >= 1.9, True, np.where(n <= 1.1, False, on)) if _ else on
    lab = trimesh.graph.connected_components(adj[on[adj].all(1)], nodes=np.flatnonzero(on)); keep = np.zeros(len(f), bool)
    for part in lab:
        if len(part) > 60: keep[part] = True
    F = f[keep]; used, at = np.unique(F, return_inverse=True); F = at.reshape(-1, 3); new = pack(v[used], F, np.column_stack([uv[used][:, 0] % 1, 1 - uv[used][:, 1] % 1])[F]); size = 1024; T, B = texels(new, F, size); on_ = T >= 0; old = np.einsum("ij,ijk->ik", B[on_], (uv[used] % 1)[F[T[on_]]]); out = []
    from fit_garment import pad
    for key in ("base",):
        a = np.asarray(pad(s[key].resize((2048, 2048), Image.LANCZOS), uv % 1, f[keep])).astype(float); im = np.zeros((size, size, 3)); p = old * 2048 - .5; x0 = np.floor(p).astype(int); fr = p - x0; g_ = lambda dx, dy: a[(x0[:, 1] + dy).clip(0, 2047), (x0[:, 0] + dx).clip(0, 2047)]; im[on_] = g_(0, 0) * ((1 - fr[:, :1]) * (1 - fr[:, 1:])) + g_(1, 0) * (fr[:, :1] * (1 - fr[:, 1:])) + g_(0, 1) * ((1 - fr[:, :1]) * fr[:, 1:]) + g_(1, 1) * (fr[:, :1] * fr[:, 1:]); out.append(spread(im, on_))
    key_, first, back = np.unique(np.column_stack([F.ravel(), np.round(new.reshape(-1, 2) * 8192)]).astype(int), axis=0, return_index=True, return_inverse=True); src = used[F.ravel()[first]]; w4 = s["w"][src] / s["w"][src].sum(1, keepdims=True); vv = v[src] + s["n"][src] * .0012
    if slot != "shoes" and not (slot == "top" and not him): pass
    rm = np.asarray(s["rm"].resize((256, 256))).astype(float)[..., 1].mean() / 255; m = dict(v=vv, n=s["n"][src], uv=np.column_stack([new.reshape(-1, 2)[first][:, 0], 1 - new.reshape(-1, 2)[first][:, 1]]), f=back.ravel().reshape(-1, 3), j=s["j"][src], w=w4)
    # Islands turned while packing would light the old relief wrongly: keep only its broad folds away.
    flat = np.zeros((size, size, 3)); flat[..., 2] = 1; finish(who, name, m, out[0], flat, {"top": .85, "bottom": .82, "shoes": .6}[slot], s, (h_(who)(.52), h_(who)(.30), .008) if slot == "bottom" else None); return m

def h_(who): return (lambda y: float(np.interp(y, *HIS_Y))) if who == "male" else (lambda y: y)

def cut(v, f, field, extra):
    """Keep where field > 0, with a clean new edge; extra: arrays carried along."""
    inside = field > 0; count = inside[f].sum(1); F = [f[count == 3]]; V, E = list(v), [list(e) for e in extra]; made = {}
    def edge(a, b):
        k = (min(a, b), max(a, b))
        if k not in made: t = field[a] / (field[a] - field[b]); made[k] = len(V); V.append(v[a] + t * (v[b] - v[a])); [e.append(x[a] + t * (x[b] - x[a])) for e, x in zip(E, extra)]
        return made[k]
    for t in f[(count == 1) | (count == 2)]:
        one = inside[t].sum() == 1; r = int(np.flatnonzero(inside[t] == one)[0]); a, b, c = t[r], t[(r + 1) % 3], t[(r + 2) % 3]; p, q = edge(a, b), edge(a, c)
        F.append([[a, p, q]] if one else [[p, b, c], [p, c, q]])
    F = np.vstack(F); used, at = np.unique(F, return_inverse=True); return np.array(V)[used], at.reshape(-1, 3), [np.array(e)[used] for e in E]

def person(work, who):
    """The welded body in both spaces: his own, and the woman's for the patterns."""
    b = np.load(Path(work) / f"body_{who}.npz"); d = np.load(Path(work) / "body_uv.npz"); v, f = d[who], d["f"]; W = np.zeros((len(v), 70)); at = b["at"]; np.add.at(W, (np.repeat(at, 4), b["j"].ravel()), b["w"].ravel()); W /= W.sum(1, keepdims=True); g = load(AVATARS / f"{who}-avatar-mobile.glb")["g"]; return dict(v=v, her=d["female"], f=f, W=W, g=g, body=dict(v=b["v"], f=b["f"], j=b["j"], w=b["w"], g=g, uv=b["uv"]))

def top4(W): j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); return j, w / w.sum(1, keepdims=True)

def surface(p, field, offset, smooth=8, hem=.0022):
    """A layer of cloth over part of the body; field in the woman's space."""
    F = field(p["her"]); v, f, (W, her, n) = cut(p["v"], p["f"], F, [p["W"], p["her"], vertex_normals(p["v"], p["f"])]); n = np.nan_to_num(n); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; solid = trimesh.Trimesh(p["v"], p["f"], process=False); off = offset(her)[:, None]; x = v + n * off; L = laplacian(len(x), f); rim = np.zeros(len(x), bool); e = loops_of(f); rim[np.concatenate(e)] = True
    for _ in range(smooth):
        x = x - .5 * np.where(rim, 0, 1)[:, None] * (L @ x); q, d, t = nearest(solid, x); m = solid.face_normals[t]; s = ((x - q) * m).sum(1); need = np.maximum(off[:, 0] * .8 - s, 0); x = x + m * need[:, None]
    # Rims: even along the edge, and turned inwards so cloth has a thickness.
    parts_v, parts_f, parts_W, parts_h, edge = [x], [f], [W], [her], [np.zeros(len(x))]
    for loop in e:
        for _ in range(6): x[loop] = (np.roll(x[loop], 1, 0) + 2 * x[loop] + np.roll(x[loop], -1, 0)) / 4
        o = sum(map(len, parts_v)); r = x[loop] - n[loop] * hem; k = np.arange(len(loop)); nx = (k + 1) % len(loop); parts_v.append(r); parts_W.append(W[loop]); parts_h.append(her[loop]); parts_f.append(np.vstack([np.column_stack([loop[nx], loop[k], o + k]), np.column_stack([loop[nx], o + k, o + nx])])); edge.append(np.ones(len(loop)))
    return np.vstack(parts_v), np.vstack(parts_f), np.vstack(parts_W), np.vstack(parts_h), np.concatenate(edge)

def wrap_uv(her, f, centre=-.012, tile=1.0):
    """Round the trunk (or each leg): u by angle from the back seam, v by height. Corners at the seam are duplicated."""
    a = np.arctan2(her[:, 2], her[:, 0] - centre) / (2 * np.pi) + .5; u = a[f]; wide = np.ptp(u, axis=1) > .5; u[wide] = np.where(u[wide] < .5, u[wide] + 1, u[wide]); return u * tile

def corners(v, n, f, uv, W):
    key, first, back = np.unique(np.column_stack([f.ravel(), np.round(uv.reshape(-1, 2) * 4096)]).astype(int), axis=0, return_index=True, return_inverse=True); at = f.ravel()[first]; j, w = top4(W[at]); return dict(v=v[at], n=n[at], uv=uv.reshape(-1, 2)[first], j=j, w=w, f=back.ravel().reshape(-1, 3))

def relief_of(height, power):
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1); gy = np.roll(height, -1, 0) - np.roll(height, 1, 0); n = np.dstack([-gx * power, gy * power, np.ones_like(height)]); return n / np.linalg.norm(n, axis=2, keepdims=True)

def noise(size, scale, seed):
    r = gaussian_filter(np.random.default_rng(seed).normal(size=(size, size)), scale, mode="wrap"); return (r - r.mean()) / r.std()

def ribbed(size=1024):
    y, x = np.mgrid[0:size, 0:size] / size; rib = .5 + .5 * np.cos(x * 2 * np.pi * 110); hem = np.maximum(ease((y - .955) / .004), ease((.045 - y) / .004)); height = rib * (1 - hem) + hem * (.8 + .2 * np.cos(y * 2 * np.pi * 160)); c = np.array([212, 196, 178.]) * (.84 + .16 * height + .02 * noise(size, 40, 1) + .015 * noise(size, .8, 2))[..., None]; return c, relief_of(gaussian_filter(height, .8), .9), .9

def denim(size=1024):
    y, x = np.mgrid[0:size, 0:size] / size; twill = np.sin((x * 1.0 + y * .5) * 2 * np.pi * 190); fade = noise(size, 50, 3) * .05 + noise(size, 1.0, 4) * .05; c = np.array([92, 126, 164.]) * (1 + .05 * twill + fade)[..., None]; worn = np.exp(-((((x * 2) % 1 - .5) / .16) ** 2) - ((y - .62) / .25) ** 2)[..., None]; c = c + worn * [26, 26, 22]; height = .15 * twill
    def seam(d, half=.0016, stitch=True):
        nonlocal c, height
        c = c * (1 - .30 * np.exp(-(d / half) ** 2))[..., None]; height = height - .9 * np.exp(-(d / half) ** 2)
        if stitch:
            for s in (-1, 1): m = np.exp(-((d - s * half * 2.6) / (half * .55)) ** 2)[..., None]; c = c * (1 - m * .8) + np.array([205, 158, 92.]) * m * .8
    seam(np.abs(y - .115)); seam(np.abs(y - .955)); seam(np.where(y > .115, np.minimum(np.abs(x - .25), np.abs(x - .75)), 1)); fly = np.where((y > .115) & (y < .42), np.abs(x - .5), 1); seam(fly)
    for s in (-1, 1):  # front pockets, back pockets
        d = np.hypot((x - .5 - s * .155) / .085, (y - .115) / .16) - 1; seam(np.where(y > .115, np.abs(d) * .09, 1)); bx, by = np.abs(((x - s * .125) + .5) % 1 - .5) - .062, np.abs(y - .33) - .105; seam(np.abs(np.maximum(bx, by)))
    button = np.hypot((x - .5) * 1.0, (y - .058)) < .011; c[button] = [176, 140, 84]; return c, relief_of(gaussian_filter(height, .7), 1.1), np.where(button, .4, .85)

def cotton(size=512, colour=(196, 178, 142)):
    y, x = np.mgrid[0:size, 0:size] / size; w = np.sin(x * 2 * np.pi * 170) * np.sin(y * 2 * np.pi * 170); c = np.array(colour, float) * (1 + .03 * w + .03 * noise(size, 30, 5) + .02 * noise(size, .8, 6))[..., None]; height = .1 * w
    for d in (np.abs(y - .115), np.abs(y - .955), np.where(y > .115, np.minimum(np.abs(x - .25), np.abs(x - .75)), 1), np.where((y > .115) & (y < .42), np.abs(x - .5), 1)): m = np.exp(-(d / .002) ** 2); c = c * (1 - .28 * m)[..., None]; height = height - .8 * m
    for s in (-1, 1): d = np.where((y > .115) & (y < .36), np.abs((x - .5 - s * .20) - s * (y - .115) * .16), 1); m = np.exp(-(d / .002) ** 2); c = c * (1 - .28 * m)[..., None]; height = height - .8 * m
    return c, relief_of(gaussian_filter(height, .6), 1.0), .9

def stretch(size=1024, colour=(44, 46, 54), panel=(122, 126, 136), top=.05, side=.035):
    """Sports fabric: a waistband, flat seams and a lighter panel down each side."""
    y, x = np.mgrid[0:size, 0:size] / size; knit = np.sin(x * 2 * np.pi * 260) * .5 + np.sin(y * 2 * np.pi * 300) * .5; c = np.ones((size, size, 3)) * np.array(colour, float); d = np.minimum(np.abs(x - .25), np.abs(x - .75)); m = (ease((side - d) / .003) * ease((y - top) / .003))[..., None]; c = c * (1 - m) + np.array(panel, float) * m; c = c * (1 + .025 * knit + .02 * noise(size, 30, 31))[..., None]; height = .05 * knit
    for e in (np.abs(d - side), np.abs(y - top), np.abs(y - .985)): k = np.exp(-(e / .0016) ** 2); c = c * (1 - .22 * k)[..., None]; height = height - .6 * k
    return c, relief_of(gaussian_filter(height, .6), .9), .72

def pleats(size=1024, count=26):
    y, x = np.mgrid[0:size, 0:size] / size; t = (x * count) % 1; fold = np.where(t < .82, t / .82, (1 - t) / .18); band = ease((.075 - y) / .003); c = np.array([58, 74, 92.]) * ((.72 + .30 * fold) * (1 - band) + band * .92 + .02 * noise(size, 1.0, 7))[..., None]; height = fold * 5 * (1 - band); m = np.exp(-(np.abs(y - .078) / .0022) ** 2); c = c * (1 - .35 * m)[..., None]; m = np.exp(-(np.abs(y - .978) / .0015) ** 2); c = c * (1 - .25 * m)[..., None]; return c, relief_of(gaussian_filter(height, 1.0), .6), .82

def floral(size=1024):
    y, x = np.mgrid[0:size, 0:size]; c = np.ones((size, size, 3)) * [196, 84, 72] * (1 + .02 * noise(size, 40, 8) + .02 * noise(size, .8, 9))[..., None]; rng = np.random.default_rng(12); spots = []
    for _ in range(4000):
        p = rng.random(2) * size; r = rng.uniform(13, 21)
        if all(np.hypot(*((p - q + size / 2) % size - size / 2)) > (r + s) * 1.55 for q, s in spots): spots.append((p, r))
        if len(spots) > 230: break
    for (px, py), r in spots:
        gx, gy = np.arange(int(px - r * 1.7), int(px + r * 1.7)), np.arange(int(py - r * 1.7), int(py + r * 1.7)); X, Y = np.meshgrid(gx, gy); dx, dy = X - px, Y - py; d, a = np.hypot(dx, dy), np.arctan2(dy, dx); ph = rng.random() * 6.28; petal = r * (.62 + .38 * np.abs(np.cos(2.5 * a + ph))); leaf = np.exp(-(((dx * np.cos(ph) + dy * np.sin(ph)) - r * 1.12) / (r * .30)) ** 2 - ((-dx * np.sin(ph) + dy * np.cos(ph)) / (r * .16)) ** 2); ix = np.ix_(gy % size, gx % size); im = c[ix]
        m = ease((leaf - .25) / .2)[..., None]; im = im * (1 - m) + np.array([86, 112, 84.]) * m; m = ease((petal - d) / 1.6)[..., None]; im = im * (1 - m) + (np.array([250, 236, 214.]) * (.86 + .14 * np.clip(d / r, 0, 1))[..., None]) * m; m = ease((r * .24 - d) / 1.4)[..., None]; im = im * (1 - m) + np.array([232, 172, 70.]) * m; c[ix] = im
    return c, relief_of(noise(size, 2, 10) * .06 + noise(size, 18, 11) * .5, .8), .88

def loft(p, who, top, bottom, flare, rows=15, sides=52, wave=0, count=0, waist_gap=.004, start=None):
    """A skirt: rings round the hips that fall straight from the widest point and flare."""
    h = h_(who); v = p["v"]; ys = np.linspace(h(top), h(bottom), rows); ang = np.linspace(-np.pi, np.pi, sides, endpoint=False); c = np.array([-.012, 0]); R = []
    from scipy.spatial import ConvexHull
    for y in ys:
        q = v[(np.abs(v[:, 1] - max(y, h(.40))) < .009) & (np.abs(v[:, 2]) < .16)][:, [0, 2]] - c; q = q[ConvexHull(q).vertices]; d = np.column_stack([np.cos(ang), np.sin(ang)]); nx = np.roll(q, -1, 0); r = np.zeros(sides)
        for a, b in zip(q, nx): e = b - a; den = d[:, 0] * e[1] - d[:, 1] * e[0]; t = (a[0] * e[1] - a[1] * e[0]) / np.where(np.abs(den) < 1e-9, 1e-9, den); s = (a[0] * d[:, 1] - a[1] * d[:, 0]) / np.where(np.abs(den) < 1e-9, 1e-9, den); r = np.where((s >= 0) & (s <= 1) & (t > 0), np.maximum(r, t), r)
        R.append(r)
    R = np.array(R); R = np.maximum.accumulate(R, 0) + waist_gap; t = (ys[0] - ys) / (ys[0] - ys[-1]); R = R + (flare * t[:, None] ** 1.25) * (1 + (.10 * np.cos(ang * 7 + 1.0) * t[:, None] if wave else 0)); R = (np.roll(R, 1, 1) + 2 * R + np.roll(R, -1, 1)) / 4; R = R + wave * t[:, None] * np.cos(ang * count)[None]
    if start is not None: k = np.exp(-(np.arange(rows) / 1.6) ** 2)[:, None]; R = R * (1 - k) + start(ang)[None] * k
    V = np.stack([c[0] + R * np.cos(ang), np.repeat(ys[:, None], sides, 1), c[1] + R * np.sin(ang)], -1).reshape(-1, 3); i = np.arange(rows * sides).reshape(rows, sides); a, b = i[:-1], i[1:]; n = np.roll(i, -1, 1); f = np.concatenate([np.stack([a, n[:-1], b], -1).reshape(-1, 3), np.stack([n[:-1], n[1:], b], -1).reshape(-1, 3)]); u = np.arange(sides) / sides; U = np.repeat(u[None], rows, 0).reshape(-1); T = np.repeat(t[:, None], sides, 1).reshape(-1); uv = np.stack([U[f], T[f]], -1); w = np.ptp(uv[..., 0], axis=1) > .5; uv[w, :, 0] = np.where(uv[w][..., 0] < .5, uv[w][..., 0] + 1, uv[w][..., 0])
    g = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]); m = V[f].mean(1) - [c[0], 0, c[1]]
    if (g[:, [0, 2]] * m[:, [0, 2]]).sum() < 0: f, uv = f[:, ::-1], uv[:, ::-1]
    return V, f, uv, ys

def skirt_weights(p, who, V, top):
    names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; G = np.zeros((len(V), 70)); solid = trimesh.Trimesh(p["v"], p["f"], process=False); q, _, t = nearest(solid, V); b = np.nan_to_num(trimesh.triangles.points_to_barycentric(solid.triangles[t], q), nan=1/3); G = np.einsum("ij,ijk->ik", b, p["W"][p["f"][t]]); bones = tuple(names.index(f"mixamorig:{n}") for n in ("Hips", "RightUpLeg", "LeftUpLeg")); return hang(dict(v=V), bones, G, h_(who)(top))

def jersey(size=1024, colour=(231, 229, 227)):
    c = np.array(colour, float) * (1 + .025 * noise(size, 45, 21) + .015 * noise(size, .8, 22))[..., None]; y, x = np.mgrid[0:size, 0:size] / size; return c, relief_of(noise(size, 26, 23) * 1.5 + noise(size, .9, 24) * .05, .5), .9

def lap(m, p, who, top):
    """The seated shape of a skirt: the front lies across both thighs, the back stays under them."""
    from fit_garment import pose
    h = h_(who); S = pose(p["g"], "sit"); skin = lambda j, w: np.einsum("nk,nkij->nij", w, S[j]); app = lambda M, v: np.einsum("nij,nj->ni", M[:, :3, :3], v) + M[:, :3, 3]; b = p["body"]; B = app(skin(b["j"], b["w"] / b["w"].sum(1, keepdims=True)), b["v"]); M = skin(m["j"], m["w"]); X = app(M, m["v"]); names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; J = np.linalg.inv(p["g"].acc(p["g"].j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :, 3]; at = lambda n: (S[names.index("mixamorig:" + n)] @ J[names.index("mixamorig:" + n)])[:3]; hip, knee = (at("LeftUpLeg") + at("RightUpLeg")) / 2, (at("LeftLeg") + at("RightLeg")) / 2; t = ((h(top) - m["v"][:, 1]) / (h(top) - m["v"][:, 1].min())).clip(0, 1); front = ease((m["v"][:, 0] + .012) / .05); leg = b["v"][:, 1] < h(.50); thigh = B[leg & (b["v"][:, 1] > h(.30))]
    long_ = np.linalg.norm(knee - hip); d = (knee - hip) / long_; goal = X.copy(); ang = np.arctan2(m["v"][:, 2], m["v"][:, 0] + .012); reach = 1.17
    wide = np.abs(thigh[:, 2]).max() + .008; tt = t * reach; spine = hip + np.outer(tt * long_, d); z = np.sin(ang) * wide * np.interp(tt, (0, .35, 1), (.86, 1, 1.02)); above = np.zeros(len(z))
    for i in range(len(z)):
        near = np.hypot((thigh - spine[i]) @ d, (thigh[:, 2] - z[i]) * .55) < .020; above[i] = (thigh[near, 1].max() if near.any() else spine[i, 1] + .035)
    above -= .062 * np.clip((tt - 1.0) / .17, 0, 1) ** 1.3; spine[:, 0] -= .020 * np.clip((tt - 1.0) / .17, 0, 1); k = ease(t / .18)[:, None]; lapped = np.column_stack([spine[:, 0], above + .007 - .010 * ease((np.abs(z) - wide * .80) / (wide * .2)), z]); spine = hip + np.outer(np.minimum(tt, .80) * long_, d); under = np.column_stack([spine[:, 0], np.full(len(z), 0.0), z]); low = np.array([(thigh[np.hypot((thigh - q) @ d, 0 * thigh[:, 2]) < .02, 1].min() if (np.abs((thigh - q) @ d) < .02).any() else q[1] - .05) for q in spine]); under[:, 1] = low - .003; mix = ease((np.cos(ang) + .15) / .5)[:, None]; goal = X * (1 - k) + (lapped * mix + under * (1 - mix)) * k
    e = np.vstack([m["f"][:, [0, 1]], m["f"][:, [1, 2]], m["f"][:, [2, 0]]]); _, w_ = np.unique(m["v"].round(5), axis=0, return_inverse=True); w_ = w_.ravel(); n = w_.max() + 1; L = laplacian(n, w_[m["f"]]); g = np.zeros((n, 3)); c = np.bincount(w_, minlength=n)[:, None]; np.add.at(g, w_, goal); g /= c; q = np.zeros((n, 3)); np.add.at(q, w_, X); q /= c; keep = np.zeros(n); np.maximum.at(keep, w_, k[:, 0])
    for _ in range(5): g = g - .5 * keep[:, None] * (L @ g)
    back = np.linalg.inv(M[:, :3, :3]); m["sit"] = np.einsum("nij,nj->ni", back, g[w_] - X); print("  lap moves up to %.3f" % np.linalg.norm(m["sit"], axis=1).max()); return m

def make(work, name, who):
    p = person(work, who); h = h_(who); her = who == "female"
    if name == "ribbed_top":
        x = lambda v: np.minimum(base_layer(v) + .002, (v[:, 1] - .553)); V, F, W, H, edge = surface(p, x, lambda v: .0030 + .0095 * ease((.665 - v[:, 1]) / .045), 10); lo, hi = .553, .84; u = wrap_uv(H, F); uv = np.stack([u, ((hi - H[:, 1]) / (hi - lo))[F]], -1); lines = ribbed(); m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, m, *lines, p["body"])
    if name in ("white_tee", "teal_tee"):
        hem = .562 if name == "white_tee" else .545
        def x(v):
            z = np.abs(v[:, 2]); front = ease((v[:, 0] + .030) / .02); neck = (.790 * front + .808 * (1 - front)) + .040 * np.clip(z / .046, 0, 1.5) ** 4 - v[:, 1]; return np.minimum(np.minimum(np.where(z < .060, neck / 1.2, .05), .172 - z), v[:, 1] - hem)
        V, F, W, H, edge = surface(p, x, lambda v: .0032 + .0098 * ease((.665 - v[:, 1]) / .045) + .0028 * ease((np.abs(v[:, 2]) - .10) / .06), 14); arm = ease((np.abs(H[:, 2]) - .10) / .02); u = wrap_uv(H, F); uv = np.stack([u, ((.84 - H[:, 1]) / .30 + np.abs(H[:, 2]) * 1.5)[F]], -1); m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, m, *jersey(colour=(231, 229, 227) if name == "white_tee" else (75, 107, 120)), p["body"])
    if name in ("denim_shorts", "chino_shorts"):
        low = .432 if her and name == "denim_shorts" else .395; hi = .618; leg = lambda v: ease((.50 - v[:, 1]) / (.50 - low)); x = lambda v: np.where(np.abs(v[:, 2]) < .17, np.minimum(v[:, 1] - low, hi - v[:, 1]), -1); V, F, W, H, edge = surface(p, x, lambda v: .0042 + (.009 if name == "denim_shorts" else .0075) * leg(v) + .002 * ease((v[:, 1] - .57) / .03), 16, .0026); u = wrap_uv(H, F); uv = np.stack([u, ((hi - H[:, 1]) / (hi - low))[F]], -1); pic = denim() if name == "denim_shorts" else cotton(1024)
        m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, m, *pic, p["body"], (h(.56), h(low - .02), .006))
    if name == "leggings":
        low, hi = .076, .630; x = lambda v: np.where(np.abs(v[:, 2]) < .17, np.minimum(v[:, 1] - low, hi - v[:, 1]), -1); V, F, W, H, edge = surface(p, x, lambda v: .0026 + .0010 * ease((v[:, 1] - .60) / .01), 10, .0016); u = wrap_uv(H, F); uv = np.stack([u, ((hi - H[:, 1]) / (hi - low))[F]], -1); m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, m, *stretch(side=-1), p["body"], (h(.52), h(.30), .004))
    if name == "sports_top":
        x = lambda v: np.minimum(base_layer(v) + .002, v[:, 1] - .652); V, F, W, H, edge = surface(p, x, lambda v: .0030 + .0012 * ease((.668 - v[:, 1]) / .008), 10); lo, hi = .652, .84; u = wrap_uv(H, F); uv = np.stack([u, ((hi - H[:, 1]) / (hi - lo))[F]], -1); m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, m, *stretch(top=.90, side=-1), p["body"])
    if name == "pleated_skirt":
        V, F, uv, ys = loft(p, who, .625, .335, .040, 13, 78, .0026, 26, .0045); W = skirt_weights(p, who, V, .545); m = corners(V, vertex_normals(V, F), F, uv, W); return finish(who, name, lap(m, p, who, .575), *pleats(), p["body"])
    if name == "summer_dress":
        x = lambda v: np.minimum(base_layer(v) - .001, v[:, 1] - .622); V, F, W, H, edge = surface(p, x, lambda v: .0034 + .0010 * ease((.68 - v[:, 1]) / .04), 10); hip = V[np.abs(V[:, 1] - h(.622)) < .003]; at = np.arctan2(hip[:, 2], hip[:, 0] + .012); r = np.hypot(hip[:, 2], hip[:, 0] + .012); o = np.argsort(at); start = lambda a: np.interp(a, at[o], r[o], period=2 * np.pi) + .0008
        S, G, suv, ys = loft(p, who, .631, .340, .056, 13, 64, .0030, 11, .0050, start); sw = skirt_weights(p, who, S, .545); u = wrap_uv(H, F); uv = np.stack([u * 2.0, ((.84 - H[:, 1]) * 4.0)[F]], -1); suv = np.stack([suv[..., 0] * 2.0, (.84 - .631) * 4.0 + suv[..., 1] * .291 * 4.0], -1); V2, F2, W2 = np.vstack([V, S]), np.vstack([F, G + len(V)]), np.vstack([W, sw]); n = np.vstack([vertex_normals(V, F), vertex_normals(S, G)])
        m = corners(V2, n, F2, np.vstack([uv, suv]), W2); return finish(who, name, lap(m, p, who, .575), *floral(), p["body"])

OWN = {"white_tee": ("female",), "teal_tee": ("male",), "ribbed_top": ("female", "male"), "denim_shorts": ("female", "male"), "chino_shorts": ("male", "female"), "pleated_skirt": ("female",), "summer_dress": ("female",), "leggings": ("female", "male"), "sports_top": ("female",)}
CAME = {"black_jeans": ("female", "bottom"), "white_sneakers": ("female", "shoes"), "indigo_jeans": ("male", "bottom"), "court_sneakers": ("male", "shoes")}

if __name__ == "__main__":
    work, only = SOURCE / "build", sys.argv[1:]
    for n, (who, slot) in CAME.items():
        if not only or n in only: studio(who, n, slot)
    for n, both in OWN.items():
        if not only or n in only:
            for who in both: make(work, n, who)
