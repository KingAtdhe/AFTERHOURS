#!/usr/bin/env python3
"""Textures of the shared head and body, without any fixed skin colour.

python tools/people_paint.py   (folders: PEOPLE_SOURCE, see people_fit.py)
Skin is stored as its difference from REF, a mean skin tone, so the shader can lay
it over any tone. Per face: colour (brows taken out), relief, and brow density.
Shared by all faces: head_regions.png (lips, cheeks, lids, beard). Shared by both
bodies: body_regions.png (base layer as a distance, palms and soles, nails).
"""
import sys
from pathlib import Path
import numpy as np, trimesh
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import nearest, load
from people_fit import folders, bend
from people_head import Face, LANDMARKS

KEEP = {}
OLD = ("rashid", "samuel", "ingrid")  # their lines stay; younger skin is calmed
REF = np.array([196, 148, 122.])
OUT = Path("client/assets/people")

def texels(uv, f, size):
    """Triangle and barycentric weights of every texel (v upwards in uv)."""
    T = np.full((size, size), -1, np.int32); B = np.zeros((size, size, 3), np.float32); px = np.stack([uv[..., 0], 1 - uv[..., 1]], -1) * size
    for i, t in enumerate(px):
        lo = np.floor(t.min(0) - .6).astype(int).clip(0, size - 1); hi = np.ceil(t.max(0) + .6).astype(int).clip(0, size - 1); X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        d = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
        if abs(d) < 1e-9: continue
        a = ((t[1, 1] - t[2, 1]) * (X + .5 - t[2, 0]) + (t[2, 0] - t[1, 0]) * (Y + .5 - t[2, 1])) / d; b = ((t[2, 1] - t[0, 1]) * (X + .5 - t[2, 0]) + (t[0, 0] - t[2, 0]) * (Y + .5 - t[2, 1])) / d; c = 1 - a - b
        on = np.minimum(np.minimum(a, b), c) >= -.02; free = on & ((T[Y, X] < 0) | (np.minimum(np.minimum(a, b), c) > 0)); T[Y[free], X[free]] = i; B[Y[free], X[free]] = np.stack([a, b, c], -1)[free]
    return T, B.clip(0, 1)

def spread(img, on):
    """Carry values past the edges of the islands."""
    i = distance_transform_edt(~on, return_distances=False, return_indices=True); return img[i[0], i[1]]

def vertex_normals(v, f): return np.nan_to_num(np.array(trimesh.Trimesh(v, f, process=False).vertex_normals))

def tangents(v, f, uv, n):
    """Per corner, smoothed over each point; relief is stored against exactly these."""
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]; d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det[:, None]; b = (e2 * d1[:, :1] - e1 * d2[:, :1]) / det[:, None]; t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12; b /= np.linalg.norm(b, axis=1, keepdims=True) + 1e-12
    key = np.column_stack([f.ravel(), np.round(uv.reshape(-1, 2) * 4096)]); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel(); T = np.zeros((inv.max() + 1, 3)); B = np.zeros_like(T); np.add.at(T, inv, np.repeat(t, 3, 0)); np.add.at(B, inv, np.repeat(b, 3, 0)); T, B = T[inv], B[inv]; N = n[f.ravel()]
    T -= N * (T * N).sum(1, keepdims=True); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-12; w = np.where((np.cross(N, T) * B).sum(1) < 0, -1.0, 1.0); return np.column_stack([T, w]).reshape(-1, 3, 4)

def pull(v, f, uv, T, B, src_v, src_f, src_uv, img, src_n, relief=True, reach=.006, front=None):
    """Colour and tangent relief of the closest source surface for every texel."""
    on = T >= 0; t, b = T[on], B[on]; p = np.einsum("ij,ijk->ik", b, v[f[t]]); n = vertex_normals(v, f); N = np.einsum("ij,ijk->ik", b, n[f[t]]); N /= np.linalg.norm(N, axis=1, keepdims=True); solid = trimesh.Trimesh(src_v, src_f, process=False); q, d, k = [], [], []
    for i in range(0, len(p), 60000): a = nearest(solid, p[i:i + 60000], 10); q.append(a[0]); d.append(a[1]); k.append(a[2])
    q, d, k = np.vstack(q), np.concatenate(d), np.concatenate(k); bc = np.nan_to_num(trimesh.triangles.points_to_barycentric(solid.triangles[k], q), nan=1 / 3); u = np.einsum("ij,ijk->ik", bc, src_uv[src_f[k]]) % 1; a = np.asarray(img).astype(np.float32); h, w = a.shape[:2]
    x, y = u[:, 0] * w - .5, u[:, 1] * h - .5; x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = (x - x0)[:, None], (y - y0)[:, None]; g = lambda i, j: a[np.clip(j, 0, h - 1), np.clip(i, 0, w - 1)]
    c = g(x0, y0) * (1 - fx) * (1 - fy) + g(x0 + 1, y0) * fx * (1 - fy) + g(x0, y0 + 1) * (1 - fx) * fy + g(x0 + 1, y0 + 1) * fx * fy
    col = np.zeros((*T.shape, 3), np.float32); col[on] = c; dist = np.full(T.shape, 9.0); dist[on] = d; nm = None
    if relief:
        S = np.einsum("ij,ijk->ik", bc, src_n[src_f[k]]); S /= np.linalg.norm(S, axis=1, keepdims=True) + 1e-9; tg = tangents(v, f, uv, n); G = np.einsum("ij,ijk->ik", b, tg[t][..., :3]); sg = tg[t][:, 0, 3]; G -= N * (G * N).sum(1, keepdims=True); G /= np.linalg.norm(G, axis=1, keepdims=True) + 1e-9; Bt = np.cross(N, G) * sg[:, None]
        r = np.column_stack([(S * G).sum(1), (S * Bt).sum(1), (S * N).sum(1)]); r[(d > reach) | (r[:, 2] < .3)] = [0, 0, 1]; nm = np.zeros((*T.shape, 3), np.float32); nm[..., 2] = 1; nm[on] = r
    return col, nm, dist, on

def lum(c): return c @ np.array([.299, .587, .114])

def ease(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)

def poly_mask(P, loop, soft):
    """1 inside a closed outline given in (y, z), fading over `soft` outside."""
    from matplotlib.path import Path as MP
    from scipy.spatial import cKDTree
    n = 200; seg = np.linspace(0, 1, 12, endpoint=False)[:, None]; dense = np.vstack([a + (b - a) * seg for a, b in zip(loop, np.roll(loop, -1, 0))]); inside = MP(loop).contains_points(P); d = cKDTree(dense).query(P)[0]; return np.where(inside, 1, ease(1 - d / soft)), np.where(inside, d, -d)

def head_regions(h, T, B, face_v):
    """Lips, cheeks, eyelids and beard area, painted once on the shared head."""
    v, f = face_v, h["f"]; on = T >= 0; p = np.einsum("ij,ijk->ik", B[on], v[f[T[on]]]); yz = p[:, 1:]; R = np.zeros((*T.shape, 4), np.float32); front = p[:, 0] > .010; eye = {e: v[h["r_eye" + e]] for e in "RL"}; lips = v[h["r_lips"]]
    lip, _ = poly_mask(yz, np.vstack([lips[1], lips[5][-2:0:-1]])[:, 1:], .0010); cheek = np.zeros(len(p)); lid = np.zeros(len(p)); w = np.linalg.norm(eye["R"][1][0] - eye["R"][1][10])
    for e, s in (("R", 1), ("L", -1)):
        r = eye[e]; c = np.array([r[1][:, 1].min() - .013, r[1][:, 2].mean() + s * .0055]); q = (yz - c) @ np.array([[np.cos(.5 * s), -np.sin(.5 * s)], [np.sin(.5 * s), np.cos(.5 * s)]]); cheek = np.maximum(cheek, np.exp(-(q[:, 0] / .0075) ** 2 - (q[:, 1] / .0125) ** 2))
        up = np.vstack([r[4][:11], r[1][1:10][::-1]])[:, 1:]; m, d = poly_mask(yz, up, .0022); lid = np.maximum(lid, m * ease((yz[:, 0] - r[1][:, 1].min()) / .002))
    # Beard: jaw, chin, moustache; free round the lips and on the cheeks.
    mouth, _ = poly_mask(yz, np.vstack([lips[1], lips[5][-2:0:-1]])[:, 1:], .0016); y, z = yz[:, 0], np.abs(yz[:, 1]); my = lips[3][:, 1].mean(); nose = lips[1][:, 1].max() + .0085; top = np.interp(z, (0, .012, .020, .030, .038, .046, .052), (nose, nose - .001, my + .004, my + .009, my + .022, my + .040, my + .046)); jaw = np.interp(p[:, 0], (-.012, .0, .02, .04), (my - .012, my - .020, my - .028, my - .030))
    beard = ease((top - y) / .005) * ease((y - jaw) / .006) * (1 - mouth) * ease((p[:, 0] + .012) / .008) * ease((.052 - z) / .003)
    R[on] = np.column_stack([lip * front, cheek * front, lid * front, beard]); return spread(R, on)

def age_lines(h, T, B, v):
    """Forehead, crow's feet, under-eye and smile lines, for the faces that have lived a little."""
    f = h["f"]; on = T >= 0; p = np.einsum("ij,ijk->ik", B[on], v[f[T[on]]]); y, z = p[:, 1], np.abs(p[:, 2]); eye = v[h["r_eyeR"]][1]; lips = v[h["r_lips"]]; nose = h["v_asi"][h["r_lips"][1]][:, 1].max() + .0085; out = np.zeros(len(p)); q = np.column_stack([y, z])
    def stroke(points, width, power):
        pts = np.array(points); best = np.full(len(q), 9.0); fade = np.zeros(len(q)); n = len(pts) - 1
        for i in range(n): a, b = pts[i], pts[i + 1]; t = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); d = np.linalg.norm(q - a - t[:, None] * (b - a), axis=1); on_ = d < best; best[on_] = d[on_]; fade[on_] = np.sin(np.pi * np.clip((i + t[on_]) / n, .04, .96)) ** .6
        return np.exp(-(best / width) ** 2) * fade * power
    outer, my = eye[0], lips[3][:, 1].mean(); corner = np.abs(lips[3][0][2]); lines = [([(nose + .003, .0095), (nose - .003, .0125), (my + .004, .0165), (my - .003, corner + .0035)], .0011, 1.0), ([(eye[:, 1].min() - .0035, .0125), (eye[:, 1].min() - .0052, .018), (eye[:, 1].min() - .0040, .0255)], .0009, .7)]
    lines += [([(outer[1] + a, abs(outer[2]) + .003), (outer[1] + a * 1.9, abs(outer[2]) + .0085)], .0006, .75) for a in (.0022, .0002, -.0024)] + [([(brow_y, 0), (brow_y + .0008, .010), (brow_y - .0006, .021)], .0008, .55) for brow_y in (outer[1] + .0205, outer[1] + .0255, outer[1] + .0305)] + [([(outer[1] + .0095, .0026), (outer[1] + .0145, .0030)], .0007, .6)]
    for a in lines: out = np.maximum(out, stroke(*a))
    R = np.zeros(T.shape); R[on] = out * (p[:, 0] > .004); return R

# start, peak and end of a brow: distance from the nose, height over the lid; thickness, and how wild it grows
BROWS = {"female": ((.0085, .0062), (.0245, .0098), (.0310, .0066), .0019, .8), "base": ((.0080, .0048), (.0235, .0072), (.0290, .0050), .0024, 1.0), "male": ((.0070, .0040), (.0230, .0066), (.0288, .0044), .0022, .9)}

def painted_brow(p, eyes, style, size):
    """Single hairs laid along a clean arch, for faces whose own brows were hidden or torn."""
    a, b, c, thick, wild = style; rng = np.random.default_rng(5); out = np.zeros(p.shape[0])
    for r in eyes:
        side = np.sign(r[1][:, 2].mean()); top = r[1][:, 1].max(); arc = lambda t: np.array([[a[0], a[1]], [2 * b[0] - (a[0] + c[0]) / 2, 2 * b[1] - (a[1] + c[1]) / 2], [c[0], c[1]]]).T @ np.array([(1 - t) ** 2, 2 * t * (1 - t), t ** 2])
        q = np.column_stack([p[:, 2] * side, p[:, 1] - top]); near = (np.abs(q[:, 0] - .021) < .02) & (np.abs(q[:, 1] - .006) < .012) & (p[:, 0] > .005); k = np.flatnonzero(near)
        for n in range(230):
            t = rng.random() ** .9; w = thick * np.interp(t, (0, .12, .55, 1), (.75, 1, .85, .22)); m = arc(t); d = arc(min(t + .02, 1)) - arc(max(t - .02, 0)); d /= np.linalg.norm(d); up = np.array([-d[1], d[0]]); u = rng.uniform(-1, 1); s = m + up * u * w; lift = np.interp(t, (0, .25, 1), (1.25, .55, .12)) * wild * (1 - .5 * (u > 0)); e = s + (d + up * lift * (1 if u < .4 else .3)) * rng.uniform(.0026, .0042); v = e - s; tt = np.clip(((q[k] - s) @ v) / (v @ v), 0, 1); far = np.linalg.norm(q[k] - s - tt[:, None] * v, axis=1); out[k] = np.maximum(out[k], np.clip(1.25 - far / .00030, 0, 1) * (1 - .55 * tt) * rng.uniform(.65, 1))
        t = np.linspace(0, 1, 40); mid = arc(t).T; d2 = np.linalg.norm(q[k][:, None] - mid[None], axis=2); j = d2.argmin(1); w = thick * np.interp(t[j], (0, .12, .55, 1), (.6, 1, .85, .2)); out[k] = np.maximum(out[k], .55 * ease(1.25 - d2[np.arange(len(k)), j] / w) * np.interp(t[j], (0, .1), (.35, 1)))
    return out

def scalp(p, my, ey):
    """Where hair grows, as a distance inside the hairline."""
    a = np.degrees(np.arctan2(np.abs(p[:, 2]), p[:, 0] + .012)); s = (ey - my) / .0395; line = np.interp(a, (0, 25, 40, 52, 62, 72, 80, 90, 104, 118, 132, 150, 180), np.array((.0395, .0385, .0355, .028, .019, .006, .000, .010, .0125, .002, -.018, -.036, -.044))); return p[:, 1] - (ey + line * s)

def base_layer(p):
    """How far inside the plain top and shorts a point lies (woman's space, model units)."""
    x, y, z = p[:, 0], p[:, 1], np.abs(p[:, 2]); front = ease((x + .034) / .02); low = .772 * front + .797 * (1 - front); neck = (low + .052 * np.clip(z / .0385, 0, 1.6) ** 4 - y) / 1.3
    arm = np.interp(y, (.70, .728, .745, .765, .79, .815, .84), (.112, .100, .078, .067, .063, .0615, .060)) - z; top = np.minimum(np.where(z < .046, neck, .05), arm); return np.minimum(np.where(y > .69, top, .05), (y - .432) / 1.0)

GLAM = ("vega", "dario")  # drawn first, then generated from the picture: their painted light is wanted whole
def main(raw, work, quick=False, only=None):
    raw, work = Path(raw), Path(work); OUT.mkdir(parents=True, exist_ok=True); size = 512 if quick else 1024; h = dict(np.load(work / "heads_uv.npz")); f, uv = h["f"], h["uv"]; T, B = texels(uv, f, size); on = T >= 0
    if not only:
        Image.fromarray((head_regions(h, T, B, h["v_asi"]) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT / "head_regions.png"); q = np.einsum("ij,ijk->ik", B[on], h["v_asi"][f[T[on]]]); g = np.zeros(T.shape); g[on] = np.clip(.5 + scalp(q, h["v_asi"][h["r_lips"][3]][:, 1].mean(), np.mean([h["v_asi"][h["r_eye" + e][1]][:, 1].mean() for e in "RL"])) * 30, 0, 1)
        Image.fromarray((np.dstack([age_lines(h, T, B, h["v_asi"]), spread(g, on), np.zeros(T.shape)]) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT / "head_lines.png")
    from people_head import CUT
    for name in only or ("asi", "afr", "female", "base", "male"):
        who = only[name] if only else "male" if name in ("base", "male") else "female"; F = Face(name, raw, work); v = h["v_" + name]; solid_n = vertex_normals(F.v, F.f); col, nm, dist, _ = pull(v, f, uv, T, B, F.v, F.f, F.uv, F.base, solid_n); p = np.zeros((*T.shape, 3)); p[on] = np.einsum("ij,ijk->ik", B[on], v[f[T[on]]])
        reg = np.asarray(Image.open(OUT / "head_regions.png").resize((size, size), Image.BICUBIC)).astype(float) / 255; eyes = [v[h["r_eye" + e]] for e in "RL"]; my = v[h["r_lips"][3]][:, 1].mean(); plain = on & (reg[..., 0] < .02) & (dist < .003) & (p[..., 0] > .012) & (p[..., 1] > my - .01) & (p[..., 1] < eyes[0][4][:, 1].max() + .03)
        L = lum(col); mean = np.median(col[plain & (L > np.percentile(L[plain], 35))], 0); d = np.log(np.maximum(col, 2) / mean); print(name, "mean skin", mean.round())
        lips = on & (reg[..., 0] > .8); lipmean = np.median(col[lips], 0) if lips.any() else mean; k = reg[..., :1]; d = d * (1 - k) + np.log(np.maximum(col, 2) / lipmean) * k
        # Brows: dark strokes in the band above each eye, stored apart.
        band = np.zeros(T.shape, bool)
        for r in eyes: band |= on & (p[..., 1] > r[3][:, 1].max() + .0008) & (p[..., 1] < r[4][:, 1].max() + .0165) & (np.abs(p[..., 2] - r[4][:, 2].mean()) < .0235) & (p[..., 0] > .010)
        Ld = d.mean(-1); around = gaussian_filter(np.where(on & ~band, Ld, 0), 14 * size / 1024) / np.maximum(gaussian_filter((on & ~band).astype(float), 14 * size / 1024), .02); depth = -np.percentile(Ld[band], 3) + np.median(Ld[band]); brow = np.where(band, np.clip((np.median(Ld[band]) - .10 - Ld) / max(depth - .10, .15), 0, 1), 0); brow = gaussian_filter(brow, .6 * size / 1024)
        hole = np.clip(gaussian_filter((brow > .10).astype(float), 3 * size / 1024) * 2.5, 0, 1)[..., None]; w = (on & (brow < .06) & (Ld > -.45)).astype(float); fill = np.dstack([gaussian_filter(d[..., c] * w, 9 * size / 1024) for c in range(3)]) / np.maximum(gaussian_filter(w, 9 * size / 1024), .01)[..., None]; d = d * (1 - hole) + fill * hole
        # Where the source shows no skin (hair, far from the surface) and at the neck seam: plain skin.
        good = ease((.0035 - dist) / .002) * ease((p[..., 1] - CUT[who] - .006) / .020)
        if name in ("female", "male"): good *= ease((np.interp(p[..., 1], (CUT[who], my, eyes[0][1][:, 1].mean(), eyes[0][4][:, 1].max() + .02), (.022, .033, .034, .024)) + .002 - np.abs(p[..., 2])) / .008) * ease((eyes[0][4][:, 1].max() + .019 - p[..., 1]) / .008)
        if name in ("female", "male"):  # painted shade under the jaw, and his stubble, which is now a choice of its own
            chin = eyes[0][1][:, 1].mean() - (eyes[0][1][:, 1].mean() - my) * 1.52; good *= ease((p[..., 1] - chin - .002) / .009)
            if name == "male": good *= 1 - .92 * np.clip(reg[..., 3] * 1.4, 0, 1) * (1 - reg[..., 0])
        if name in BROWS:
            clean = painted_brow(p[on], eyes, BROWS[name], size); brow = np.zeros(T.shape); brow[on] = clean
            if name != "base": good *= 1 - ease((p[..., 1] - eyes[0][3][:, 1].max() - .001) / .003)  # above the lids only plain skin: hair hung there
        KEEP[name] = d.copy()
        if name in ("male", "female"):  # mouth and jaw of the Studio pictures are low and stained: take those of the clean heads
            w = ease((eyes[0][1][:, 1].mean() - (eyes[0][1][:, 1].mean() - my) * (.60 if name == "male" else 1.30) - p[..., 1]) / .006); w = np.where(on, w, 0)[..., None]; d = d * (1 - w) + KEEP["base" if name == "male" else "asi"] * w / {"female": .50, "male": .55}[name]; good = np.maximum(good, w[..., 0] * ease((p[..., 1] - CUT[who] - .006) / .020))
        if name == "female": good *= 1 - ease((np.abs(p[..., 2]) - .020) / .007) * ease((my + .007 - p[..., 1]) / .006)  # a line her hair left along the jaw
        calm = {"afr": .75, "female": .50, "male": .55, "asi": 1.0, "base": 1.0, "nilda": .38}.get(name, .68 if name in OLD else .55); calm = 1.0 if name in GLAM else calm; fine = .9 if name in GLAM else 1 if not only else {"marco": .25, "anton": .3, "nilda": .25}.get(name, .8 if name in OLD else .5); scale = .0 + good[..., None];
        for r in eyes:  # the lid edge is lashes and lid, never the white of the painted eye
            near = on & (np.abs(p[..., 2] - r[1][:, 2].mean()) < .016) & (np.abs(p[..., 1] - r[1][:, 1].mean()) < .012) & (p[..., 0] > .008); m, _ = poly_mask(p[near][:, 1:], r[1][:, 1:], .0012); d[near] = np.minimum(d[near], .03 * (1 - m[:, None]) + 9 * (m[:, None] <= 0)); lash = np.clip(m * 1.5 - .5, 0, 1)[:, None] * .85; d[near] = d[near] * (1 - lash) - .95 * lash
        if name in GLAM: m = d.mean(-1, keepdims=True); d = np.where(m > 0, d - m * .42, d * .96) * [1, 1, .94] ; d[..., 2] += .02 * (d.mean(-1) > 0)
        d = np.clip(d * calm, -1.6, .45) * scale; d = spread(d, on); rgb = np.clip(REF * np.exp(d), 0, 255); alpha = spread(brow * ((good > .3) | (name in BROWS)), on) * 255
        out = np.dstack([rgb, alpha]).astype(np.uint8); Image.fromarray(out, "RGBA").save(OUT / f"face_{name}.png")
        crown = 1 if name == "afr" or only else ease((eyes[0][4][:, 1].max() + .022 - p[..., 1]) / .012); nm[..., :2] *= fine * (good * crown * (1 - .6 * hole[..., 0]))[..., None]; nm = np.dstack([gaussian_filter(nm[..., c], .7) for c in range(3)]); nm /= np.linalg.norm(nm, axis=2, keepdims=True) + 1e-9; Image.fromarray(((spread(nm, on) * [1, 1, 1] * .5 + .5) * 255).astype(np.uint8)).save(OUT / f"face_{name}_n.png")
    if only: return
    b = dict(np.load(work / "body_uv.npz")); f, uv = b["f"], b["uv"]; T, B = texels(uv, f, size); on = T >= 0; p = np.zeros((*T.shape, 3)); p[on] = np.einsum("ij,ijk->ik", B[on], b["female"][f[T[on]]]); inside = np.full(T.shape, -.05); inside[on] = base_layer(p[on]); n = np.zeros_like(p); vn = vertex_normals(b["female"], f); n[on] = np.einsum("ij,ijk->ik", B[on], vn[f[T[on]]])
    palm = np.zeros(T.shape); z = np.abs(p[..., 2]); palm[on] = np.maximum(ease((z - .372) / .02) * ease((-n[..., 1] - .05) / .55), ease((.030 - p[..., 1]) / .012) * ease((-n[..., 1] - .1) / .5))[on]; R = np.dstack([np.clip(.5 + inside * 12, 0, 1), palm, np.clip(.5 + (.578 - p[..., 1]) * 12, 0, 1)]); Image.fromarray((spread(R, on) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT / "body_regions.png")
    for who in ("female", "male"):
        hi = np.load(work / f"{who}_hi.npz"); v = b[who]; img = Image.open(work / f"{who}_hi.png").convert("RGB"); src_n = vertex_normals(hi["v"], hi["f"]); col, nm, dist, _ = pull(v, f, uv, T, B, hi["v"], hi["f"], hi["uv"], img, src_n); c = col; sat = (c[..., 0] - c[..., 2]) / np.maximum(c.max(-1), 1); skin = on & (sat > .22) & (dist < .006) & (inside < .004)
        skin &= ~(gaussian_filter((on & ~skin).astype(float), 3 * size / 1024) > .12); mean = np.median(c[skin], 0); print(who, "body skin", mean.round()); d = np.log(np.maximum(c, 2) / mean); w = skin.astype(float); s = 7 * size / 1024; fill = np.dstack([gaussian_filter(d[..., k] * w, s) for k in range(3)]) / np.maximum(gaussian_filter(w, s), .004)[..., None]
        seam = ease((v[b["neck"]][:, 1].min() - .003 - (np.where(on, np.einsum("...k,...k->...", B, v[f[np.maximum(T, 0)]][..., 1]), 0))) / .016) if True else 1; d = np.where(skin[..., None], d, fill) * np.where(on, seam, 1)[..., None]; d = np.clip(d, -1.2, .4); Image.fromarray(np.clip(REF * np.exp(spread(d, on)), 0, 255).astype(np.uint8)).save(OUT / f"body_{who}.png")
        k = ease((.0 - inside) / .006) * ease((.008 - dist) / .004); nm[..., :2] *= (k * seam)[..., None]; nm /= np.linalg.norm(nm, axis=2, keepdims=True) + 1e-9; Image.fromarray(((spread(nm, on) * .5 + .5) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT / f"body_{who}_n.png")

if __name__ == "__main__": main(*folders("raw", "build")[:2], len(sys.argv) > 3)
