#!/usr/bin/env python3
"""One head topology for every face, with loops round the eyes and the mouth.

python tools/people_head.py   (folders: PEOPLE_SOURCE, see people_fit.py)

The template starts from a reduced generated head. Eyes and mouth are cut out and
rebuilt as rings (lid edge, lid, crease, socket; lip line, lip, outline, surround),
so lids can close and lips can move. LANDMARKS were picked on measured front
pictures: (picture x, picture y) pixels with `at` = (z of the left edge, y of the
top edge, units per pixel). Eye and lip outlines run from corner to corner.
The template is then laid on every other head, which gives all faces the same
vertices, UV map, paint masks and expressions.
"""
import sys
from pathlib import Path
import bpy, bmesh
import numpy as np, trimesh
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
from scipy.interpolate import RBFInterpolator
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import load, nearest, AVATARS
from people_fit import folders, wrap, weld, laplacian

N = 10      # points along one lid or lip between the corners
RINGS = (.11, .25, .43)  # lid, crease, socket: distance from the lid edge in eye widths
CUT = {"female": .824, "male": .781}  # neck seam between head and body
# scale and shift of a generated head: x = (X - ox) * s + tx and so on; z mirrored to the middle
LANDMARKS = {
 "afr": dict(src="heads", side=1, at=(.47, .66, .0004), frame=(.19, .517, .27, .2155, .037, .906),
    eyeR=[[(163, 352), (190, 333), (220, 322), (258, 318), (300, 325), (335, 345), (370, 374)], [(163, 352), (185, 370), (220, 384), (258, 388), (300, 386), (340, 380), (370, 374)]],
    eyeL=[[(843, 352), (820, 338), (790, 326), (745, 320), (700, 330), (670, 350), (643, 374)], [(843, 352), (825, 370), (790, 384), (745, 391), (700, 388), (670, 381), (643, 374)]],
    lips=[[(318, 818), (370, 772), (420, 732), (455, 720), (505, 730), (555, 720), (600, 733), (650, 772), (700, 820)], [(318, 818), (370, 815), (440, 805), (505, 818), (570, 812), (640, 818), (700, 820)], [(318, 818), (350, 838), (390, 870), (440, 890), (505, 898), (570, 892), (620, 870), (665, 838), (700, 820)]],
    nose=[(505, 330), (505, 585), (378, 600), (640, 600), (505, 665)]),
 "asi": dict(src="heads", side=-1, at=(-.07, .66, .0004), frame=(.19, .517, -.27, .2155, .037, .906),
    eyeR=[[(180, 352), (205, 330), (235, 318), (275, 313), (315, 320), (345, 340), (374, 372)], [(180, 352), (205, 366), (240, 378), (280, 382), (320, 382), (350, 377), (374, 372)]],
    eyeL=[[(850, 352), (825, 342), (800, 326), (765, 316), (725, 316), (690, 326), (665, 346), (645, 373)], [(850, 352), (825, 363), (800, 373), (770, 380), (735, 382), (700, 379), (670, 376), (645, 373)]],
    lips=[[(345, 810), (380, 785), (430, 755), (470, 738), (513, 743), (555, 735), (600, 755), (650, 790), (683, 812)], [(345, 810), (400, 806), (450, 802), (515, 806), (575, 802), (630, 806), (683, 812)], [(345, 810), (380, 830), (420, 865), (470, 888), (515, 893), (570, 885), (620, 862), (655, 835), (683, 812)]],
    nose=[(510, 350), (520, 580), (405, 610), (635, 600), (515, 672)]),
 "female": dict(src="studio", at=(.12, 1.0, .00024), frame=(0, 0, 0, 1, 0, 0),
    eyeR=[[(372, 392), (390, 377), (413, 372), (440, 383), (460, 405)], [(372, 392), (390, 408), (413, 415), (440, 412), (460, 405)]],
    eyeL=[[(632, 390), (612, 377), (587, 372), (560, 383), (542, 405)], [(632, 390), (612, 408), (587, 415), (560, 413), (542, 405)]],
    lips=[[(425, 552), (450, 540), (480, 523), (500, 527), (520, 523), (550, 540), (575, 552)], [(425, 552), (460, 553), (500, 556), (540, 553), (575, 552)], [(425, 552), (450, 572), (480, 583), (500, 585), (520, 583), (550, 572), (575, 552)]],
    nose=[(500, 395), (500, 478), (460, 490), (540, 490), (500, 503)]),
 "male": dict(src="studio", at=(.12, .96, .00024), frame=(0, 0, 0, 1, 0, 0),
    eyeR=[[(395, 430), (410, 418), (430, 414), (450, 418), (470, 427)], [(395, 430), (410, 437), (430, 440), (450, 437), (470, 427)]],
    eyeL=[[(617, 430), (598, 418), (578, 413), (560, 416), (545, 427)], [(617, 430), (598, 438), (578, 440), (560, 437), (545, 427)]],
    lips=[[(418, 575), (450, 563), (480, 558), (500, 562), (520, 558), (550, 563), (580, 575)], [(418, 575), (460, 576), (500, 578), (540, 576), (580, 575)], [(418, 575), (450, 590), (480, 602), (500, 604), (520, 602), (550, 590), (580, 575)]],
    nose=[(500, 420), (500, 500), (460, 525), (540, 525), (500, 542)]),
 "base": dict(src="male_hi", at=(.12, 1.02, .00024), frame=(0, 0, 0, 1, 0, 0), native=True,
    eyeR=[[(375, 370), (395, 354), (420, 348), (445, 353), (462, 365)], [(375, 370), (395, 377), (420, 378), (445, 374), (462, 365)]],
    eyeL=[[(625, 368), (603, 355), (578, 349), (558, 353), (542, 365)], [(625, 368), (603, 376), (578, 378), (558, 373), (542, 365)]],
    lips=[[(418, 545), (440, 527), (480, 513), (502, 517), (525, 513), (550, 525), (580, 543)], [(418, 545), (450, 541), (500, 540), (545, 540), (580, 543)], [(418, 545), (440, 556), (480, 563), (502, 564), (525, 562), (555, 555), (580, 543)]],
    nose=[(500, 365), (500, 455), (455, 470), (545, 470), (500, 493)])}

def along(line, n):
    """n+1 points at even steps along a polyline, corners included."""
    line = np.asarray(line, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]); t = np.linspace(0, d[-1], n + 1); return np.column_stack([np.interp(t, d, line[:, k]) for k in range(2)])

def soft(line, turns=1):
    line = line.copy()
    for _ in range(turns): line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
    return line

class Face:
    """A source head in Studio space with its picked outlines."""
    def __init__(s, name, raw, work):
        r = LANDMARKS[name]; s.name = name; z0, y0, k = r["at"]; ox, oy, oz, sc, tx, ty = r["frame"]
        yz = lambda pts: np.array([[(y0 - q * k - oy) * sc + ty * (sc != 1), (z0 - p * k - oz) * sc] for p, q in pts])
        if r["src"] == "heads":
            b = load(raw / "dec_people_heads_f1.glb"); keep = (b["v"][b["f"]][..., 2] * r["side"] > 0).all(1); v = np.column_stack([(b["v"][:, 0] - ox) * sc + tx, (b["v"][:, 1] - oy) * sc + ty, (b["v"][:, 2] - oz) * sc])
        elif r["src"] == "head":  # a head of its own, see people_more.py
            b = load(raw / f"dec_head_{name}.glb"); keep = np.ones(len(b["f"]), bool); v = (b["v"] - [ox, oy, oz]) * sc + [tx, ty, 0]
        elif r["src"] == "studio":
            b = load(AVATARS / f"{name}-avatar-mobile.glb"); v = b["v"]; col = np.asarray(b["base"]).astype(float); t = (b["uv"] % 1 * col.shape[0]).astype(int); lum = col[t[:, 1], t[:, 0]].mean(1); c = v[b["f"]].mean(1); lo = CUT[name] - .02
            keep = (c[:, 1] > lo) & (c[:, 0] > (-.002 if name == "female" else -.01)) & (np.abs(c[:, 2]) < np.interp(c[:, 1], *(((.80, .845, .86, .885, .915, .932), (.028, .028, .034, .036, .029, .022)) if name == "female" else ((.76, .80, .82, .86, .885), (.034, .034, .036, .036, .030))))) & (c[:, 1] < (.938 if name == "female" else .886)) & (trimesh.Trimesh(v, b["f"], process=False).face_normals[:, 0] > -.75)
            if name == "female": keep &= ~((lum[b["f"]].min(1) < 60) & (np.abs(c[:, 2]) > .034))
        else:
            from people_fit import bend
            b = load(raw / "dec_people_body_m.glb"); g = bend("male"); v = g(b["v"]); keep = v[b["f"]][..., 1].min(1) > CUT["male"] - .03; s.g = g
        s.v, s.f, s.uv, s.base, s.nm = v, b["f"][keep], b["uv"], b["base"], b["nm"]; s.solid = trimesh.Trimesh(v, s.f, process=False)
        native = trimesh.Trimesh(b["v"], s.f, process=False) if r.get("native") else None
        def place(p):  # pictures of a body that was bent afterwards: find the point there first
            if native is None: return p
            o = np.column_stack([np.full(len(p), 1.0), p]); loc, ray, _ = native.ray.intersects_location(o, np.tile([-1., 0, 0], (len(o), 1)), multiple_hits=False); q = np.zeros((len(p), 3)); q[ray] = loc; return s.g(q)[:, 1:]
        s.eyes = {e: [soft(along(place(yz(l)), N), 1) for l in r["eye" + e]] for e in "RL"}; s.lips = [soft(along(place(yz(l)), N + 2), 1 if i != 1 else 0) for i, l in enumerate(r["lips"])]; s.nose = place(yz(r["nose"]))
        for e in "RL":  # both lids share their corners
            s.eyes[e][1][[0, -1]] = s.eyes[e][0][[0, -1]]
        for l in s.lips: l[[0, -1]] = s.lips[1][[0, -1]]
        s.ball = {}
        for e in "RL":
            up, low = s.eyes[e]; w = np.linalg.norm(up[0] - up[-1]); mid = (up[N // 2] + low[N // 2]) / 2 * .5 + (up[0] + up[-1]) / 2 * .5; r_ = .53 * w
            q = np.vstack([mid + (up[2:-2] - mid) * k for k in (.2, .4, .6)] + [mid + (low[2:-2] - mid) * k for k in (.3, .6)]); x = s.cast(q); d = np.sqrt(r_ ** 2 - ((q - mid) ** 2).sum(1)); s.ball[e] = (np.array([np.nanmedian(x - d), *mid]), r_)

    def cast(s, yz, deepest=0.0):
        """Depth of the surface seen from the front; deepest looks round for the skin under lashes."""
        best = np.full(len(yz), np.inf)
        for dy, dz in ((0, 0),) if not deepest else ((0, 0), (deepest, 0), (-deepest, 0), (0, deepest), (0, -deepest), (2 * deepest, 0)):
            o = np.column_stack([np.full(len(yz), 1.0), yz + [dy, dz]]); loc, ray, _ = s.solid.ray.intersects_location(o, np.tile([-1., 0, 0], (len(o), 1)), multiple_hits=False); x = np.full(len(yz), np.nan); x[ray] = loc[:, 0]; best = np.fmin(best, x)
        best[~np.isfinite(best)] = np.nan; return best  # no surface there: the place stays open

    def eye_rings(s, e):
        """Inside, lid edge, lid, crease and socket: 5 x 2N points."""
        up, low = s.eyes[e]; loop = np.vstack([up, low[-2:0:-1]]); c, r = s.ball[e]; w = np.linalg.norm(up[0] - up[-1]); n = len(loop); t = np.roll(loop, -1, 0) - np.roll(loop, 1, 0); out = np.column_stack([t[:, 1], -t[:, 0]]); out *= np.sign((out * (loop - loop.mean(0))).sum(1))[:, None]; out /= np.linalg.norm(out, axis=1)[:, None]
        for _ in range(3): out = np.roll(out, 1, 0) + 2 * out + np.roll(out, -1, 0); out /= np.linalg.norm(out, axis=1)[:, None]
        on = lambda q, k: np.column_stack([c[0] + np.sqrt(np.maximum((r * k) ** 2 - ((q - c[1:]) ** 2).sum(1), (r * .25) ** 2)), q])
        corner = np.zeros(n); corner[[0, N]] = 1; corner[[1, n - 1, N - 1, N + 1]] = .4
        rim = on(loop, 1.035); x = s.cast(loop, .0004); rim[:, 0] = np.where(corner > .3, np.maximum(rim[:, 0], x + .0002), rim[:, 0]); inner = on(loop + (loop.mean(0) - loop) * .07, 1.0); inner[:, 0] -= .0003; rings = [inner, rim]
        for k in RINGS:
            q = loop + out * k * w; nose = np.abs(loop[N, 1]); limit = nose * (1 - .62 * k / RINGS[-1]); q[:, 1] = np.sign(loop[N, 1]) * np.maximum(np.abs(q[:, 1]), limit)  # the two sockets never meet on the nose
            rings.append(np.column_stack([s.cast(q, (.0016 if len(s.f) < 30000 else .0005) if k < .4 or len(s.f) < 30000 else 0), q]))
            off = rings[-1] - c; far = np.linalg.norm(off, axis=1); near = far < r * 1.05; rings[-1][near] = (c + off / far[:, None] * r * 1.05)[near]  # lids stay outside the ball
        rings[1][:, 0] = np.where(np.isfinite(rings[1][:, 0]), rings[1][:, 0], on(loop, 1.035)[:, 0]); return np.stack(rings)

    def lip_rows(s):
        """Surround, outline, middle, line, middle, outline, surround: 7 x N+3 points."""
        up, mid, low = s.lips; w = np.linalg.norm(mid[0] - mid[-1]); u, l = up * .5 + mid * .5, low * .5 + mid * .5; c = mid.mean(0); f = np.sin(np.linspace(0, np.pi, len(mid)))[:, None] ** .5; side = np.linspace(-1, 1, len(mid))[:, None] * np.sign(mid[-1, 1] - mid[0, 1])
        a = up + np.column_stack([np.full(len(up), .085 * w), np.zeros(len(up))]) * f + np.column_stack([np.zeros(len(up)), side[:, 0] * .11 * w]) * (1 - f * .6); b = low - np.column_stack([np.full(len(up), .10 * w), np.zeros(len(up))]) * f + np.column_stack([np.zeros(len(up)), side[:, 0] * .11 * w]) * (1 - f * .6); b[[0, -1]] = a[[0, -1]]
        rows = np.stack([np.column_stack([s.cast(q), q]) for q in (a, up, u, mid, l, low, b)])
        for k in (0, -1): rows[1:6, k, 0] = np.maximum(rows[3, k, 0], rows[0, k, 0] + .0004)
        for k, j in ((1, 2), (-2, -3)): rows[2:5, k, 0] = np.maximum(rows[2:5, k, 0], (rows[1, 0 if k > 0 else -1, 0] + rows[2:5, j, 0]) / 2 - .0004)
        return rows

    def chin(s):
        y = np.arange(s.lips[1][:, 0].min() - .008, s.lips[1][:, 0].min() - .05, -.0004); x = s.cast(np.column_stack([y, np.zeros(len(y)) + s.lips[1][:, 1].mean()])); k = int(np.argmax(np.diff(x) < -.004)) or len(y) - 1; return np.array([x[k] - .003, y[k], s.lips[1][:, 1].mean()])

    def marks(s):
        """The named points a rough fit is made from."""
        e = [s.eye_rings(k)[1][[0, N // 2, N, N + N // 2]] for k in "RL"]; l = s.lip_rows(); n = np.column_stack([s.cast(s.nose), s.nose])
        return np.vstack([*e, l[1][::2], l[3][[0, -1]], l[5][2:-2:2], n, s.chin()[None]])

def blender_mesh(v, f):
    me = bpy.data.meshes.new("m"); me.vertices.add(len(v)); me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel()); me.loops.add(f.size); me.loops.foreach_set("vertex_index", f.ravel().astype(np.int32)); me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3, dtype=np.int32)); me.update(calc_edges=True); return me

def arrays(me):
    me.calc_loop_triangles(); v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", v); f = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get("vertices", f); return v.reshape(-1, 3), f.reshape(-1, 3)

def reduce(v, f, target):
    o = bpy.data.objects.new("o", blender_mesh(v, f)); bpy.context.collection.objects.link(o); m = o.modifiers.new("d", "DECIMATE"); m.ratio = target / len(f); g = bpy.context.evaluated_depsgraph_get(); return arrays(o.evaluated_get(g).to_mesh())

def loops_of(f):
    """Open edges as ordered loops, in the direction of the faces."""
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); have = {tuple(x) for x in e}; nxt = {}
    for a, b in e:
        if (b, a) not in have: nxt.setdefault(a, []).append(b)
    out = []
    while nxt:
        a = next(iter(nxt)); loop = [a]
        while loop[-1] in nxt:
            b = nxt[loop[-1]].pop(); 
            if not nxt[loop[-1]]: del nxt[loop[-1]]
            if b == loop[0]: break
            loop.append(b)
        out.append(np.array(loop))
    return out

def fill(v, outer, inner):
    """Faces between two loops, seen from the front."""
    ids = [*outer, *inner]; pts = [Vector((v[i][2], v[i][1])) for i in ids]; a, b = len(outer), len(inner)
    ed = [(i, (i + 1) % a) for i in range(a)] + [(a + i, a + (i + 1) % b) for i in range(b)]
    p, _, tri, orig, *_ = delaunay_2d_cdt(pts, ed, [], 0, 1e-9); poly = lambda idx: np.array([[v[i][2], v[i][1]] for i in idx])
    if any(len(o) == 0 for o in orig):
        import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt; q = np.array([tuple(x) for x in pts]); plt.figure(figsize=(9, 9)); plt.plot(*q[[*range(a), 0]].T, ".-"); plt.plot(*q[[*range(a, a + b), a]].T, ".-"); [plt.text(*x, i, size=7) for i, x in enumerate(q)]; plt.plot(*np.array([tuple(p[i]) for i, o in enumerate(orig) if not o]).T, "rx"); plt.axis("equal"); plt.savefig("fill.png"); raise SystemExit("fill made new points")
    from matplotlib.path import Path as P
    big, small = P(poly(outer)), P(poly(inner)); f = []
    for t in tri:
        idx = [ids[orig[k][0]] for k in t]; c = np.mean([[v[i][2], v[i][1]] for i in idx], 0)
        if big.contains_point(c) and not small.contains_point(c):
            n = np.cross(v[idx[1]] - v[idx[0]], v[idx[2]] - v[idx[0]]); f.append(idx if n[0] > 0 else idx[::-1])
    return np.array(f)

def grid(rows, closed):
    f = []
    for a, b in zip(rows[:-1], rows[1:]):
        n = len(a)
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; q = [a[i], a[j], b[j], b[i]]
            for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                if len(set(t)) == 3: f.append(t)
    return f

def template(face, ring, cut, target=3500):
    """Reduced head with rebuilt eyes and mouth, zipped to the neck ring of the body."""
    v, f, _ = weld(face.v, face.f, 6); f = f[(v[f][..., 1] > cut + .0045).all(1)]; used, inv = np.unique(f, return_inverse=True); v, f = reduce(v[used], inv.reshape(-1, 3), target); print("reduced", len(f))
    from matplotlib.path import Path as P
    solid = trimesh.Trimesh(v, f, process=False); parts = [("eyeR", face.eye_rings("R")), ("eyeL", face.eye_rings("L"))]; lip = face.lip_rows(); regions = {}
    outer_lip = np.vstack([lip[0], lip[6][-2:0:-1]]); big = [(p[4], 1.03) for _, p in parts] + [(outer_lip, 1.04)]; drop = np.zeros(len(f), bool); spread = np.array([(i, j, 9 - i - j) for i in range(10) for j in range(10 - i)]) / 9
    for pts, grow in big:
        c = pts[:, 1:].mean(0); poly = P((c + (pts[:, 1:] - c) * grow)[:, ::-1]); inside = poly.contains_points(v[:, [2, 1]]) & (v[:, 0] > .012); near = poly.contains_points(np.einsum('bk,tkx->tbx', spread, v[f])[..., [2, 1]].reshape(-1, 2)).reshape(len(f), -1).any(1) & (v[f][..., 0].min(1) > .012); drop |= inside[f].any(1) | near
    f = f[~drop]; f = max(trimesh.graph.connected_components(trimesh.Trimesh(v, f, process=False).face_adjacency, nodes=np.arange(len(f))), key=len, default=None) if False else f
    m = trimesh.Trimesh(v, f, process=False); comp = trimesh.graph.connected_components(m.face_adjacency, nodes=np.arange(len(f))); f = f[np.sort(max(comp, key=len))]
    faces = [f]; v = list(v); holes = loops_of(f)
    def add(pts): v.extend(pts); return np.arange(len(v) - len(pts), len(v))
    for name, r in parts:
        ids = np.stack([add(x) for x in r]); regions[name] = ids; g = np.array(grid(ids, True)); V = np.array(v); flip = np.cross(V[g[:, 1]] - V[g[:, 0]], V[g[:, 2]] - V[g[:, 0]])[:, 0].sum() < 0; faces.append(g[:, ::-1] if flip else g)
        h = min(holes, key=lambda h: np.linalg.norm(V[h].mean(0) - r[4].mean(0))); faces.append(fill(V, h, ids[4]))
    corner = {}; rows = []
    for k, x in enumerate(lip):
        i = add(x); 
        if 1 <= k <= 5: i[0], i[-1] = corner.setdefault("a", i[0]), corner.setdefault("b", i[-1])
        if k == 6: i[0], i[-1] = rows[0][0], rows[0][-1]
        rows.append(i)
    regions["lips"] = np.stack(rows); g = np.array(grid(rows, False)); V = np.array(v); flip = np.cross(V[g[:, 1]] - V[g[:, 0]], V[g[:, 2]] - V[g[:, 0]])[:, 0].sum() < 0; faces.append(g[:, ::-1] if flip else g)
    h = min(holes, key=lambda h: np.linalg.norm(V[h].mean(0) - lip[3].mean(0))); faces.append(fill(V, h, np.concatenate([rows[0], rows[6][-2:0:-1]])))
    # Zip the open neck to the ring the body ends with.
    neck = max(holes, key=lambda h: -V[h][:, 1].mean()); b = add(ring); V = np.array(v); a = neck; ang = lambda i: np.unwrap(np.arctan2(V[i][:, 2], V[i][:, 0] + .024))
    turn = lambda i: i if ang(i)[-1] > ang(i)[0] else i[::-1]
    a, b = turn(a), turn(b); a = np.roll(a, -int(np.argmin(np.linalg.norm(V[a] - V[b[0]], axis=1)))); regions["neck"] = b; A, B = ang(a), ang(b); A = np.maximum.accumulate(A - 2 * np.pi * np.round((A[0] - B[0]) / 2 / np.pi)); B = np.maximum.accumulate(B); i = j = 0; z = []
    while i < len(a) or j < len(b):
        na, nb = A[i + 1 - len(a) * (i + 1 >= len(a))] + 2 * np.pi * (i + 1 >= len(a)), B[j + 1 - len(b) * (j + 1 >= len(b))] + 2 * np.pi * (j + 1 >= len(b)); p, q = a[i % len(a)], b[j % len(b)]
        if j >= len(b) or i < len(a) and na <= nb: z.append((p, a[(i + 1) % len(a)], q)); i += 1
        else: z.append((p, b[(j + 1) % len(b)], q)); j += 1
    z = np.array(z); c = V[z].mean(1); nn = np.cross(V[z[:, 1]] - V[z[:, 0]], V[z[:, 2]] - V[z[:, 0]]); faces.append(z if (nn[:, [0, 2]] * (c[:, [0, 2]] - [-.024, 0])).sum() > 0 else z[:, ::-1])
    f = np.vstack(faces); extra = [l[[0, 2, 1]] for l in loops_of(f) if len(l) == 3]; f = np.vstack([f, *extra]) if extra else f; used, inv = np.unique(f, return_inverse=True); at = np.full(len(V), -1); at[used] = np.arange(len(used)); regions = {k: at[i] for k, i in regions.items()}; V, f = V[used], inv.reshape(-1, 3)
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; m = trimesh.Trimesh(V, f, process=False); trimesh.repair.fix_winding(m); f = np.asarray(m.faces); f = f[:, ::-1] if np.einsum('ij,ij->', np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]), V[f].mean(1) - V.mean(0)) < 0 else f; return V, f, regions

def neck_ring(v, f, cut):
    """Cut a body at the neck. Returns the body below and its ring."""
    me = blender_mesh(v, f); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(0, cut, 0), plane_no=(0, 1, 0), clear_outer=False); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); return arrays(me)

def lay(T, t, face, ring, neck_solid, cut, only_front=False):
    """The template laid on another head: outlines first, then the surface."""
    v, f, reg = t; src, dst = T.marks(), face.marks(); good = np.isfinite(dst).all(1); src, dst = src[good], dst[good]; g = RBFInterpolator(src, dst - src, kernel="linear", smoothing=1e-5); x = v + g(v)
    ids = np.concatenate([reg["eyeR"].ravel(), reg["eyeL"].ravel(), reg["lips"].ravel()]); at = np.concatenate([face.eye_rings("R").reshape(-1, 3), face.eye_rings("L").reshape(-1, 3), face.lip_rows().reshape(-1, 3)]); ids, first = np.unique(ids, return_index=True); at = at[first]; good = np.isfinite(at).all(1); ids, at = ids[good], at[good]
    ids, at = np.concatenate([ids, reg["neck"]]), np.vstack([at, ring]); low = x[:, 1] < cut + .024; rim = np.isin(face.solid.faces, np.unique(np.concatenate(loops_of(face.f)))).any(1) if only_front else None
    solid = face.solid if rim is None else trimesh.Trimesh(face.v, face.f[~rim], process=False); far = nearest(solid, x, 24)[1] > .004 if only_front else np.zeros(len(x), bool)
    brow = np.zeros(len(x), bool)  # sculpted brows would double the painted ones: these points follow the forehead
    for e in "RL":
        lid = x[reg["eye" + e][4]]; brow |= (x[:, 1] > lid[:, 1].max() + .0005) & (x[:, 1] < lid[:, 1].max() + .013) & (np.abs(x[:, 2] - lid[:, 2].mean()) < .026) & (x[:, 0] > .012)
    x = wrap(x, f, solid, (ids, at), stiff=(40, 15, 6, 4) if only_front else (40, 15, 6, 2, .9) if face.name in ("asi", "afr") or LANDMARKS[face.name]["src"] == "head" else (40, 15, 6, 3), reach=.012, skip=low | far, loose=brow * .85)
    # Calm the plain skin: cheeks, brows, forehead and sockets, never lids, lips, nose or ears.
    L = laplacian(len(x), f); w = np.clip((face.lips[1][:, 0].mean() + .075 - x[:, 1]) / .01, 0, 1) * np.clip((x[:, 0] - .0) / .01, 0, 1); n = face.nose; tip = np.array([[np.nan_to_num(face.cast(n[1:2])[0]), *n[1]]]); w *= np.clip((np.linalg.norm(x - tip, axis=1) - .014) / .006, 0, 1); hold = np.concatenate([reg["eyeR"][:3].ravel(), reg["eyeL"][:3].ravel(), reg["lips"].ravel(), reg["neck"]]); w[hold] = 0
    for _ in range(5 if only_front or face.name == "base" else 2):
        for by in (.6, -.45): x = x - (by * w)[:, None] * (L @ x)
    return neck(x, f, reg, ring, neck_solid, cut)

def neck(x, f, reg, ring, neck_solid, cut):
    """The lower neck becomes that of the body, so the seam closes for every face."""
    t = np.clip((x[:, 1] - cut) / .030, 0, 1); keep = 6 * np.clip((x[:, 1] - cut - .012) / .012, 0, 1) ** 2; x = wrap(x, f, neck_solid, (reg["neck"], ring), stiff=(6, 2, .8), reach=.03, skip=(t > .45), keep=keep)
    L = laplacian(len(x), f); w = np.clip((cut + .026 - x[:, 1]) / .012, 0, 1); w[reg["neck"]] = 0
    for _ in range(12): x = x - (.5 * w)[:, None] * (L @ x)
    return x

def similar(a, b):
    """Scale and shift (no turn) that lay points a on points b."""
    ca, cb = a.mean(0), b.mean(0); s = ((a - ca) * (b - cb)).sum() / ((a - ca) ** 2).sum(); return lambda v: (v - ca) * s + cb

def main(raw, work):
    raw, work = Path(raw), Path(work); ring, necks, body = {}, {}, {}
    for who in CUT:
        d = np.load(work / f"{who}_lo.npz"); hi = np.load(work / f"{who}_hi.npz"); bv, bf = neck_ring(d["v"], d["f"], CUT["female"]) if who == "female" else (None, None)
        necks[who] = trimesh.Trimesh(hi["v"], hi["f"][(np.abs(hi["v"][hi["f"]][..., 1] - CUT[who]) < .05).all(1) & (np.abs(hi["v"][hi["f"]][..., 2]) < .1).all(1)], process=False)
    # The same cut on both bodies: new points of the cut get the same places on the man.
    a, b = np.load(work / "female_lo.npz"), np.load(work / "male_lo.npz"); bv, bf = neck_ring(a["v"], a["f"], CUT["female"]); keep = (bv[bf][..., 1] < CUT["female"] + 1e-6).all(1); on = max(loops_of(bf[keep]), key=len)
    s = trimesh.Trimesh(a["v"], a["f"], process=False); p, d, t = nearest(s, bv); bc = trimesh.triangles.points_to_barycentric(s.triangles[t], p); him = np.einsum("ij,ijk->ik", bc, b["v"][a["f"][t]])
    keep = (bv[bf][..., 1] < CUT["female"] + 1e-6).all(1); used, inv = np.unique(bf[keep], return_inverse=True); at = np.full(len(bv), -1); at[used] = np.arange(len(used)); np.savez(work / "body.npz", female=bv[used], male=him[used], f=inv.reshape(-1, 3), neck=at[on]); ring = {"female": bv[on], "male": him[on]}; print("body", len(used), int(keep.sum()), "ring", len(on), "man's ring height", him[on][:, 1].min().round(4), him[on][:, 1].max().round(4))
    T = Face("asi", raw, work); v, f, reg = template(T, ring["female"], CUT["female"]); order = np.array([int(np.argmin(np.linalg.norm(ring["female"] - q, axis=1))) for q in v[reg["neck"]]]); R = {w: ring[w][order] for w in ring}; t = (v, f, reg)
    F = {"asi": T}; out = {"asi": lay(T, t, T, R["female"], necks["female"], CUT["female"])}
    for n, who in (("afr", "female"), ("female", "female"), ("base", "male"), ("male", "male")):
        F[n] = Face(n, raw, work); out[n] = lay(T, t, F[n], R[who], necks[who], CUT[who], n in ("female", "male")); print(n, "laid, eyeballs", {k: (b[0].round(4), round(b[1], 5)) for k, b in F[n].ball.items()})
    np.savez(work / "heads.npz", f=f, neck=order, **{"v_" + k: x for k, x in out.items()}, **{"r_" + k: x for k, x in reg.items()}, **{f"ball_{n}_{e}": np.append(*F[n].ball[e]) for n in F for e in "RL"}); print("template", len(v), len(f), "open", [len(x) for x in loops_of(f)])

if __name__ == "__main__": main(*folders("raw", "build")[:2])
