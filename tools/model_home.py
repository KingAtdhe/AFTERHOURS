#!/usr/bin/env python3
"""Hard-surface home furniture, bevelled and mapped to one shared atlas.

Run after tools/build_home_surfaces.py: python tools/model_home.py [name ...]
Metres, front faces -Y here (+Z in the game), pivot on the floor at the centre
(wall pieces: centre of the back). Every piece is one mesh with one material.
"""
import json, math, sys
from pathlib import Path
import bpy  # must load before bmesh
import bmesh
import numpy as np
from mathutils import Matrix, Vector

TILES = json.loads(Path("tools/home_atlas.json").read_text())
OUT = Path("client/assets/home").resolve()
parts, rng = [], np.random.default_rng(3)

def place(bm, tile, at=(0, 0, 0), rot=(0, 0, 0), smooth=40):
    """UV by box projection at true scale inside one atlas tile, then keep the part."""
    u0, v0, tw, th, mw, mh = TILES[tile]
    uv = bm.loops.layers.uv.verify(); bm.normal_update()
    co = np.array([v.co for v in bm.verts]); lo, span = co.min(0), np.ptp(co, axis=0) + 1e-6
    grain = int(np.argmax(span)); faces = {}
    for f in bm.faces:
        n = [abs(c) for c in f.normal]; k = n.index(max(n)); axes = [a for a in range(3) if a != k]
        g = grain if grain in axes else axes[int(span[axes[1]] > span[axes[0]])]; c = axes[0] if axes[1] == g else axes[1]
        faces[f] = (g, c)
    fit = min(1, mw / span[grain], *(mh / span[c] for c in {c for _, c in faces.values()}), *(mw / span[g] for g, _ in faces.values()))
    slack = rng.random(2) * (max(0, mw - span.max() * fit), max(0, mh - span.max() * fit))
    for f, (g, c) in faces.items():
        f.smooth = True
        for l in f.loops:
            a = (l.vert.co[g] - lo[g]) * fit + slack[0]; b = (l.vert.co[c] - lo[c]) * fit + slack[1]
            l[uv].uv = (u0 + tw * min(a / mw, 1), 1 - (v0 + th * min(b / mh, 1)))
    me = bpy.data.meshes.new("part"); bm.to_mesh(me); bm.free()
    me.transform(Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X"))
    ob = bpy.data.objects.new("part", me); bpy.context.scene.collection.objects.link(ob); parts.append(ob); return ob

def soften(bm, width, seg=2, angle=.6):
    edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > angle]
    if width: bmesh.ops.bevel(bm, geom=edges, offset=width, segments=seg, profile=.6, affect="EDGES", clamp_overlap=True)

def box(tile, size, at, b=.006, rot=(0, 0, 0), seg=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    soften(bm, min(b, min(size) * .45), seg); return place(bm, tile, at, rot)

def lathe(tile, profile, at=(0, 0, 0), seg=28, squash=(1, 1), rot=(0, 0, 0), wave=None):
    """Revolve (radius, height) points; wave(i) scales the radius for flutes."""
    bm = bmesh.new(); rings = []
    for r, z in profile:
        if r < 1e-5: rings.append([bm.verts.new((0, 0, z))]); continue
        rings.append([bm.verts.new((r * (wave(i) if wave else 1) * math.cos(math.tau * i / seg) * squash[0], r * (wave(i) if wave else 1) * math.sin(math.tau * i / seg) * squash[1], z)) for i in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            q = [a[i % len(a)], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i % len(b)]]; q = list(dict.fromkeys(q))
            if len(q) > 2: bm.faces.new(q)
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        if len(ring) > 1: bm.faces.new(ring[::-1] if flip else ring)
    return place(bm, tile, at, rot)

def disc(tile, r, h, at, e=.006, seg=32, squash=(1, 1), rot=(0, 0, 0)):
    return lathe(tile, [(r - e, 0), (r, e), (r, h - e), (r - e, h)], at, seg, squash, rot)

def tube(tile, points, r, seg=10, r2=None):
    P = [Vector(p) for p in points]; bm = bmesh.new(); rings = []; up = None
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        side = up if up is not None else (Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0)))
        a = (side - d * side.dot(d)).normalized(); up = a; b = d.cross(a); rad = r + ((r2 - r) * i / (len(P) - 1) if r2 is not None else 0)
        rings.append([bm.verts.new(p + (a * math.cos(math.tau * k / seg) + b * math.sin(math.tau * k / seg)) * rad) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); return place(bm, tile)

def cushion(tile, size, at, rot=(0, 0, 0), puff=.35, n=8, corner=5.):
    """Upholstered block: rounded corners, crowned faces."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n - 1, use_grid_fill=True)
    s = Vector(size) / 2
    for v in bm.verts:
        x, y, z = v.co; k = (abs(x) ** corner + abs(y) ** corner) ** (1 / corner) or 1; m = max(abs(x), abs(y))
        if m > 0: x, y = x * m / k, y * m / k
        crown = (1 - x * x) * (1 - y * y); edge = max(abs(x), abs(y))
        z *= 1 - puff * .5 * edge ** 6 + 0 * crown
        z = z * (1 - puff * .5 * (1 - crown) ** 2)
        shrink = 1 - .06 * abs(v.co.z) ** 4
        v.co = Vector((x * shrink * s.x, y * shrink * s.y, z * s.z))
    return place(bm, tile, at, rot)

def leaf(tile, at, length, width, rot):
    bm = bmesh.new(); pts = [(0, 0, 0), (.35, .5, .05), (1, 0, 0), (.35, -.5, .05), (.4, 0, .11), (.4, 0, -.02)]
    v = [bm.verts.new((x * length, y * width, z * length)) for x, y, z in pts]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): bm.faces.new((v[b], v[4], v[a])); bm.faces.new((v[a], v[5], v[b]))
    return place(bm, tile, at, rot)

def legs(tile, x, y, h, top=.028, foot=.016, splay=.05):
    for a in (-1, 1):
        for b in (-1, 1): tube(tile, [(a * x, b * y, h), (a * (x + splay), b * (y + splay * .6), 0)], top, 12, foot)

def book(at, w, d, h, tile, rot=0.):
    """Lying book: cover boards, rounded spine and pages."""
    m = Matrix.Rotation(rot, 4, "Z")
    for t, s, o, b in ((tile, (w, d, .004), (0, 0, .002), .001), (tile, (w, d, .004), (0, 0, h - .002), .001), ("page", (w - .008, d - .008, h - .008), (.002, 0, h / 2), 0), (tile, (.006, d, h), (-w / 2, 0, h / 2), .002)):
        p = m @ Vector(o); box(t, s, (at[0] + p.x, at[1] + p.y, at[2] + p.z), b, (0, 0, rot), 1)

def books_upright(x, y, z, count, depth=.17):
    for _ in range(count):
        t, h = rng.uniform(.018, .045), rng.uniform(.19, .27); tone = ["navy", "rust", "ink", "terracotta", "sage", "linen", "leather", "page"][rng.integers(8)]
        box(tone, (t, depth * rng.uniform(.85, 1), h), (x + t / 2, y, z + h / 2), .004, seg=1); x += t + .0015
    return x

# ---- pieces ---------------------------------------------------------------

def table_coffee():
    lathe("travertine", [(.775, .335), (.80, .345), (.80, .385), (.785, .40)], seg=56, squash=(1, .56))
    flute = lambda i: 1 - .055 * (i % 4 in (0, 1))
    for s in (-1, 1): lathe("travertine", [(.175, 0), (.18, .01), (.18, .335)], (s * .40, 0, 0), 64, wave=flute)

def lamp_reading():
    lathe("black", [(.165, 0), (.17, .006), (.17, .02), (.15, .028), (.014, .034)], (0, 0, 0), 36)
    tube("brass", [(0, .02, .03), (0, .02, 1.40)], .011, 12)
    disc("brass", .02, .05, (0, .02, 1.38), .005, 16)
    tube("brass", [(0, .13, 1.32), (0, .02, 1.40), (0, -.16, 1.52)], .009, 10)
    lathe("brass", [(.02, 0), (.022, .01), (.022, .05), (.012, .058)], (0, -.16, 1.50), 16)
    lathe("linen", [(.155, 1.27), (.158, 1.27), (.105, 1.51), (.102, 1.51)], (0, -.16, 0), 36)
    lathe("shade", [(.150, 1.275), (.100, 1.505)], (0, -.16, 0), 36)
    lathe("bulb", [(0, 1.33), (.03, 1.345), (.034, 1.38), (.014, 1.44), (.0, 1.45)], (0, -.16, 0), 14)

def lamp_arc():
    lathe("marble", [(.18, 0), (.19, .008), (.19, .06), (.18, .068)], (-.42, 0, 0), 36)
    pts = [(-.42, 0, .06), (-.42, 0, .6), (-.42, 0, 1.1)] + [(-.42 + .46 * (1 - math.cos(t)), 0, 1.1 + .74 * math.sin(t)) for t in np.linspace(.12, 2.30, 18)]
    tube("brass", pts, .012, 10); x, z = pts[-1][0], pts[-1][2]
    tube("black", [(x, 0, z), (x, 0, z - .10)], .003, 6)
    lathe("black", [(.012, .245), (.03, .24), (.10, .20), (.165, .12), (.185, .0), (.180, .0), (.158, .118), (.095, .193), (.0, .22)], (x, 0, z - .34), 36)
    lathe("shade", [(.177, .004), (.155, .115), (.092, .188), (0, .214)], (x, 0, z - .342), 30)
    lathe("bulb", [(0, .03), (.05, .055), (.062, .095), (.05, .135), (0, .16)], (x, 0, z - .34), 18)

def lamp_table():
    lathe("ceramic", [(.05, 0), (.07, .01), (.085, .05), (.075, .11), (.035, .165), (.018, .185), (.018, .20)], seg=28)
    disc("brass", .012, .05, (0, 0, .195), .002, 12)
    lathe("shade", [(.128, .225), (.130, .225), (.095, .40), (.092, .40)], seg=30)
    lathe("linen", [(.131, .222), (.131, .232)], seg=30); lathe("linen", [(.0955, .393), (.0955, .403)], seg=30)

def table_dining():
    for i in range(5): box("oak", (1.78, .172, .034), (0, (i - 2) * .1735, .723), .004)
    for s in (-1, 1): box("oak", (1.52, .022, .075), (0, s * .36, .668), .004); box("oak", (.022, .70, .075), (s * .76, 0, .668), .004)
    legs("oak", .76, .36, .706, .034, .019, .05)

def table_side():
    lathe("marble", [(.225, .482), (.235, .488), (.235, .506), (.228, .512)], seg=40)
    lathe("brass", [(.022, .02), (.016, .06), (.016, .46), (.07, .482)], seg=20)
    lathe("brass", [(.150, 0), (.155, .006), (.150, .014), (.022, .024)], seg=36)

def nightstand():
    box("walnut", (.48, .42, .30), (0, 0, .33), .008)
    for z in (.262, .398): box("walnut", (.44, .018, .125), (0, -.213, z), .004); box("brass", (.09, .014, .010), (0, -.229, z), .003)
    legs("brass", .19, .16, .18, .010, .008, .015)

def media_tv():
    box("oak", (1.96, .42, .32), (0, 0, .30), .008); box("ink", (1.90, .02, .27), (0, -.205, .30), .002)
    for k in range(3):
        for i in range(17): box("oak", (.022, .022, .262), (-.94 + k * .627 + .018 + i * .0362, -.218, .30), .004, seg=1)
    legs("black", .84, .15, .15, .012, .010, .02)
    box("black", (.44, .20, .012), (0, .02, .467), .004); box("black", (.07, .03, .09), (0, .05, .51), .004)
    box("black", (1.32, .035, .765), (0, .04, .925), .008); box("glass", (1.30, .004, .742), (0, .0215, .927), .001)

def wardrobe():
    box("walnut", (1.50, .55, .05), (0, .01, .035), .004); box("oak", (1.50, .56, .035), (0, .01, 2.08), .005)
    for s in (-1, 1): box("oak", (.03, .56, 2.02), (s * .735, .01, 1.06), .005)
    box("oak", (1.44, .015, 2.01), (0, .27, 1.06), .002); box("ink", (1.44, .02, 2.01), (0, -.18, 1.06), 0)
    for k, y in ((0, -.215), (1, -.24)):
        cx = -.362 + k * .724; box("oak", (.735, .022, 1.985), (cx, y, 1.06), .005)
        for i in range(1, 4): box("walnut", (.735, .004, .012), (cx, y - .0115, .07 + i * .497), .001, seg=1)
        box("brass", (.014, .022, .42), (cx + (.32 if k == 0 else -.32), y - .02, 1.05), .004)

def daybed():
    for s in (-1, 1): box("oak", (1.98, .035, .15), (0, s * .425, .25), .006); box("oak", (.035, .85, .15), (s * .975, 0, .25), .006)
    box("oak", (1.92, .83, .02), (0, 0, .24), 0); legs("oak", .92, .37, .24, .03, .022, .015)
    box("oak", (1.98, .03, .10), (0, .42, .72), .008)
    for x in (-.93, 0, .93): box("oak", (.045, .03, .44), (x, .42, .52), .006)
    cushion("linen", (1.93, .82, .20), (0, -.005, .36), puff=.22, n=10, corner=12.)
    for i, tone in enumerate(["sage", "linen", "rust"]): cushion(tone, (.60, .17, .40), ((i - 1) * .625, .305, .63), (-.20, 0, 0), .55, 7, 6.)

def pouf():
    lathe("sage", [(.0, 0), (.22, .0), (.262, .02), (.285, .10), (.290, .20), (.285, .31), (.262, .385), (.20, .415), (.08, .425), (0, .424)], seg=36)
    for z in (.035, .375): lathe("sage", [(.268, z - .006), (.281, z), (.268, z + .006)], seg=36)
    for i in range(12):
        a = math.tau * i / 12; tube("sage", [(r * math.cos(a), r * math.sin(a), z) for r, z in ((.275, .04), (.291, .11), (.295, .20), (.291, .30), (.272, .375))], .0045, 5)
    disc("leather", .03, .010, (0, 0, .420), .004, 16)

def kitchen_island():
    box("black", (1.62, .56, .08), (0, .04, .04), .003); box("walnut", (1.70, .62, .79), (0, .04, .475), .006)
    for i in range(46): box("walnut", (.022, .018, .78), (-.829 + i * .0368, -.276, .475), .006, seg=1)
    for s in (-1, 1):
        for i in range(16): box("walnut", (.018, .022, .78), (s * .856, -.235 + i * .0365, .475), .006, seg=1)
    box("marble", (1.80, .80, .035), (0, 0, .8875), .006)

def shelf_wall():
    box("oak", (1.18, .20, .03), (0, -.10, 0), .005); box("oak", (1.18, .20, .03), (0, -.10, .36), .005)
    for s in (-.42, .42): box("black", (.012, .015, .44), (s, -.008, .17), .002); box("black", (.012, .20, .012), (s, -.10, -.02), .002); box("black", (.012, .20, .012), (s, -.10, .34), .002)
    x = books_upright(-.56, -.10, .015, 11); lathe("ceramic", [(.03, 0), (.055, .03), (.06, .08), (.035, .14), (.022, .17), (.026, .185)], (.08, -.10, .015), 24)
    lathe("terracotta", [(.04, 0), (.055, .09), (.06, .095), (.052, .085), (0, .085)], (.42, -.10, .015), 22)
    for i in range(16):
        a, t = i * 2.4, .3 + .5 * (i / 16); leaf("leaf", (.42, -.10, .10), .13 + .03 * (i % 3), .035, (0, -1.35 + t, a))
    books_upright(.08, -.10, .375, 13); lathe("brass", [(.04, 0), (.045, .012), (.012, .02), (.010, .11), (.02, .12), (.018, .13)], (-.40, -.10, .375), 18); lathe("page", [(.010, .12), (.010, .24), (.004, .245)], (-.40, -.10, .375), 12)
    book((-.12, -.10, .375), .22, .16, .035, "navy", .2); book((-.12, -.10, .410), .20, .15, .028, "terracotta", -.1)

def neon_moon():
    lathe("black", [(.36, 0), (.365, .004), (.365, .014), (.36, .018)], seg=48, rot=(math.pi / 2, 0, 0))
    outer = [(.27 * math.cos(t) - .04, -.05, .27 * math.sin(t)) for t in np.linspace(math.radians(50), math.radians(310), 36)]
    inner = [(.1085 + .2085 * math.cos(t), -.05, .2085 * math.sin(t)) for t in np.linspace(math.radians(277), math.radians(83), 28)]
    tube("lime", outer + inner[1:-1] + [outer[0]], .011, 8)
    star = [(.15 + (.085 if i % 2 == 0 else .036) * math.cos(math.pi / 2 + i * math.pi / 5), -.05, .02 + (.085 if i % 2 == 0 else .036) * math.sin(math.pi / 2 + i * math.pi / 5)) for i in range(11)]
    tube("pink", star, .009, 8)
    for x, z in ((-.31, 0), (-.04, .27), (-.04, -.27), (.15, .10)): tube("black", [(x, -.015, z), (x, -.05, z)], .005, 6)

def vase_olive():
    lathe("ceramic", [(.045, 0), (.06, .008), (.082, .06), (.078, .12), (.045, .185), (.030, .21), (.036, .23), (.028, .225), (.0, .20)], seg=28)
    for b in range(5):
        a = b * 1.3; lean = .10 + .05 * (b % 3); tall = .30 + .06 * ((b * 2) % 3); pts = [(lean * t * t * math.cos(a), lean * t * t * math.sin(a), .19 + tall * t) for t in np.linspace(0, 1, 6)]
        tube("leather", pts, .0028, 5, .0012)
        for i in range(9):
            t = .25 + .75 * i / 9; p = (lean * t * t * math.cos(a), lean * t * t * math.sin(a), .19 + tall * t); leaf("leaf" if i % 3 else "sage", p, .065, .018, (0, -.6, a + i * 2.4))

def palm_pot():
    lathe("ceramic", [(.17, 0), (.20, .01), (.235, .34), (.24, .36), (.225, .36), (.21, .32), (0, .32)], seg=36); disc("soil", .212, .02, (0, 0, .31), .004, 28)
    for f in range(15):
        a = f * 2.399; reach = .22 + .20 * (f / 15) ; tall = 2.15 - 1.05 * (f / 15); base = Vector((.05 * math.cos(a), .05 * math.sin(a), .32)); q = lambda t: base + Vector((math.cos(a) * reach * t ** 2.2, math.sin(a) * reach * t ** 2.2, (tall - .32) * (t - .22 * t ** 4)))
        tube("leaf", [q(t) for t in np.linspace(0, 1, 8)], .009, 5, .002)
        for i in range(24):
            t = .42 + .58 * i / 24; p = q(t); s = 1 if i % 2 else -1; long = .23 * math.sin(math.pi * (.18 + .78 * (i / 24))) + .05
            leaf("leaf" if (f + i) % 7 else "sage", p, long, .030, (0, .35 + .25 * rng.random() - .5 * t, a + s * (1.15 - .55 * i / 24)))

def books_stack():
    book((0, 0, 0), .26, .19, .034, "navy", .06); book((.004, .002, .034), .24, .18, .026, "rust", -.12); book((0, 0, .060), .21, .15, .030, "linen", .25)
    lathe("ceramic", [(.024, 0), (.034, .006), (.040, .06), (.042, .085), (.038, .083), (.034, .02), (0, .018)], (.01, 0, .090), 24)

def dj_stand():
    box("walnut", (1.62, .05, .74), (0, -.33, .39), .006)
    for i in range(44): box("walnut", (.022, .016, .72), (-.79 + i * .0368, -.362, .39), .005, seg=1)
    for s in (-1, 1): box("walnut", (.05, .70, .74), (s * .785, 0, .39), .006)
    box("walnut", (1.62, .74, .04), (0, 0, .75), .006); box("black", (1.56, .66, .03), (0, 0, .015), .004); box("lime", (1.50, .012, .012), (0, -.345, .025), .002, seg=1)
    box("black", (1.52, .60, .02), (0, .02, .32), .003)

def planter():
    lathe("ceramic", [(.22, 0), (.25, .01), (.31, .27), (.315, .29), (.29, .29), (.28, .26), (0, .26)], seg=40); disc("soil", .283, .02, (0, 0, .25), .004, 32)

def frame():
    """Picture frame, opening 0.93 by 1.57; the picture is a quad in the game."""
    for s in (-1, 1): box("oak", (.035, .035, 1.66), (s * .4975, -.0175, 0), .004); box("oak", (1.03, .035, .035), (0, -.0175, s * .8125), .004)
    box("page", (.97, .008, 1.61), (0, -.008, 0), 0)

def kitchen():
    """Fixed run, 5.3 m along the left wall. Local X runs along the wall."""
    W = 5.3; box("black", (W, .54, .10), (0, -.30, .05), .003); box("ink", (W - .02, .58, .76), (0, -.31, .49), .002)
    n = 8; w = W / n
    for i in range(n):
        x = -W / 2 + w * (i + .5)
        if i == 2:                                       # oven under the hob
            box("black", (w - .006, .022, .60), (x, -.61, .56), .004); box("glass", (w - .11, .006, .36), (x, -.623, .52), .002); box("steel", (w - .16, .018, .014), (x, -.645, .77), .005)
            for k in range(4): lathe("steel", [(.016, 0), (.016, .02), (.012, .024)], (x - .15 + k * .1, -.622, .83), 14, rot=(math.pi / 2, 0, 0))
            box("oak", (w - .006, .02, .13), (x, -.61, .19), .003)
        elif i in (4, 5):
            for z, h in ((.24, .24), (.485, .24), (.735, .245)): box("oak", (w - .006, .02, h - .006), (x, -.61, z), .003); box("brass", (.20, .016, .010), (x, -.628, z + h / 2 - .035), .004)
        else:
            box("oak", (w - .006, .02, .735), (x, -.61, .488), .003); box("brass", (.010, .016, .20), (x + (w / 2 - .05) * (1 if i % 2 == 0 else -1), -.628, .72), .004)
    sx = -W / 2 + w * 6.5                                     # sink opening: worktop is laid around it
    for x0, x1 in ((-W / 2 - .01, sx - .27), (sx + .27, W / 2 + .01)):
        while x1 - x0 > .01:
            step = min(1.0, x1 - x0); step = x1 - x0 if x1 - x0 - step < .25 else step
            box("marble", (step, .65, .035), (x0 + step / 2, -.325, .8925), .002); x0 += step
    box("marble", (.54, .11, .035), (sx, -.595, .8925), .002); box("marble", (.54, .13, .035), (sx, -.065, .8925), .002)
    box("steel", (.54, .41, .012), (sx, -.335, .70), .002)
    for s in (-1, 1): box("steel", (.008, .41, .20), (sx + s * .266, -.335, .80), .001); box("steel", (.54, .008, .20), (sx, -.335 + s * .204, .80), .001)
    lathe("brass", [(.024, 0), (.024, .01), (.014, .02)], (sx, -.075, .91), 18); tube("brass", [(sx, -.075, .92), (sx, -.075, 1.16), (sx, -.10, 1.215), (sx, -.15, 1.24), (sx, -.21, 1.225), (sx, -.235, 1.18), (sx, -.235, 1.15)], .010, 10); tube("brass", [(sx + .02, -.075, .96), (sx + .075, -.085, .985)], .006, 8)
    hx = -W / 2 + w * 2.5; box("glass", (.60, .50, .008), (hx, -.34, .914), .002)
    for dx, dy, r in ((-.15, -.12, .085), (.15, -.12, .07), (-.15, .12, .07), (.15, .12, .085)): lathe("steel", [(r, 0), (r - .003, .0008), (r - .006, 0)], (hx + dx, -.34 + dy, .9182), 28)
    for i in range(0, 8):                                     # tiled splashback panels, 0.9 to 1.45
        box("marble", (w - .003, .012, .55), (-W / 2 + w * (i + .5), -.007, 1.185), .001)
    for i in (0, 1, 3, 4):                                    # wall cupboards, chimney hood over the hob
        x = -W / 2 + w * (i + .5); box("oak", (w - .002, .33, .74), (x, -.166, 1.84), .003); box("oak", (w - .008, .02, .73), (x, -.34, 1.84), .003); box("brass", (.010, .014, .14), (x + (w / 2 - .05) * (1 if i in (0, 3) else -1), -.356, 1.57), .003)
    box("shade", (w * 2 - .06, .02, .008), (-W / 2 + w, -.20, 1.465), 0); box("shade", (w * 2 - .06, .02, .008), (-W / 2 + w * 4, -.20, 1.465), 0)
    box("black", (.60, .46, .05), (hx, -.235, 1.60), .006); box("black", (.26, .26, .62), (hx, -.135, 1.92), .006); box("shade", (.30, .03, .004), (hx, -.25, 1.573), 0)
    x0 = -W / 2 + w * 5
    for z in (1.50, 1.86): box("oak", (w * 3 - .03, .24, .032), (x0 + w * 1.5, -.122, z), .005)
    for k in range(5): lathe("ceramic", [(.024, 0), (.036, .006), (.043, .07), (.044, .085), (.040, .083), (.035, .02), (0, .018)], (x0 + .14 + k * .115, -.12, 1.516), 18)
    for k in range(4): lathe("ceramic" if k % 2 else "sage", [(.05, 0), (.09, .012), (.115, .024), (.110, .026), (0, .012)], (x0 + 1.02, -.12, 1.516 + k * .014), 26)
    for k, tone in enumerate(["terracotta", "ceramic", "sage"]): lathe(tone, [(.045, 0), (.058, .008), (.060, .12), (.052, .135)], (x0 + 1.32 + k * .155, -.12, 1.516), 22); lathe("oak", [(.054, .135), (.056, .15), (.052, .156)], (x0 + 1.32 + k * .155, -.12, 1.516), 22)
    books_upright(x0 + .10, -.12, 1.876, 10, .16); lathe("terracotta", [(.05, 0), (.068, .10), (.073, .11), (.062, .10), (0, .10)], (x0 + .98, -.12, 1.876), 22)
    for i in range(20): leaf("leaf", (x0 + .98, -.12, 1.985), .15 + .04 * (i % 3), .04, (0, -1.3 + .75 * i / 20, i * 2.4))
    lathe("ceramic", [(.04, 0), (.075, .03), (.08, .09), (.045, .15), (.03, .18), (.036, .19)], (x0 + 1.45, -.12, 1.876), 24)
    box("oak", (.42, .02, .28), (-W / 2 + .45, -.035, 1.05), .008, (-.10, 0, 0)); lathe("ceramic", [(.05, 0), (.12, .03), (.15, .075), (.145, .075), (.11, .035), (0, .02)], (-W / 2 + w * 4.4, -.30, .91), 30)
    for k, (dx, dy) in enumerate(((0, .02), (.06, -.03), (-.06, -.03), (0, -.07))): lathe(["terracotta", "rust", "lime", "terracotta"][k] if k != 2 else "leaf", [(0, 0), (.028, .01), (.036, .034), (.028, .06), (0, .066)], (-W / 2 + w * 4.4 + dx, -.28 + dy, .945), 14)

def curtain():
    """Linen drop, 1.1 m gathered, 4 m tall; mirrored for the other end."""
    bm = bmesh.new(); n, rows = 72, 6; grid = []
    for j in range(rows + 1):
        z = 4 * j / rows; line = []
        for i in range(n + 1):
            t = i / n; deep = .055 + .02 * math.sin(3 * t + 1); sway = .03 * (1 - j / rows) * math.sin(7 * t)
            line.append(bm.verts.new(((t - .5) * 1.1 + sway, deep * math.sin(t * math.tau * 9 + .5 * math.sin(9 * t)) , z)))
        grid.append(line)
    for a, b in zip(grid, grid[1:]):
        for i in range(n): bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.006); place(bm, "page")

def front_door():
    """Entrance: lining, architrave, panelled leaf and lever. Stands on the wall face."""
    box("oak", (1.02, .045, 2.16), (0, -.0225, 1.085), .003)
    for x in (-.235, .235):
        for z, h in ((.52, .72), (1.52, 1.12)): box("ink", (.35, .004, h), (x, -.0455, z), .001); box("oak", (.325, .012, h - .025), (x, -.047, z), .008)
    for s in (-1, 1): box("oak", (.09, .07, 2.27), (s * .565, -.035, 1.135), .006)
    box("oak", (1.22, .07, .09), (0, -.035, 2.215), .006); box("walnut", (1.04, .09, .02), (0, -.045, .01), .003)
    disc("brass", .026, .012, (.44, -.045, 1.03), .003, 20, rot=(math.pi / 2, 0, 0)); tube("brass", [(.44, -.05, 1.03), (.44, -.10, 1.03), (.43, -.108, 1.03), (.32, -.108, 1.03)], .009, 10); disc("brass", .018, .010, (.44, -.045, .92), .003, 16, rot=(math.pi / 2, 0, 0))
    disc("brass", .014, .012, (0, -.047, 1.58), .003, 16, rot=(math.pi / 2, 0, 0))

PIECES = [table_coffee, lamp_reading, lamp_arc, lamp_table, table_dining, table_side, nightstand, media_tv, wardrobe, daybed, pouf, kitchen_island, shelf_wall, neon_moon, vase_olive, palm_pot, books_stack, dj_stand, planter, frame, kitchen, curtain, front_door]
OUT.mkdir(parents=True, exist_ok=True)
for make in PIECES:
    if sys.argv[1:] and make.__name__ not in sys.argv[1:]: continue
    bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear(); make()
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = o.data.name = make.__name__
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    for e in bm.edges: e.smooth = not (e.is_manifold and e.calc_face_angle(0) > math.radians(50))
    bm.to_mesh(o.data); tris = sum(len(f.verts) - 2 for f in bm.faces); bm.free()
    o.data.materials.append(bpy.data.materials.new("home_atlas"))
    m = o.modifiers.new("w", "WEIGHTED_NORMAL"); m.keep_sharp = True; bpy.ops.object.modifier_apply(modifier="w")
    size = np.ptp(np.array([v.co for v in o.data.vertices]), axis=0)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{make.__name__}.glb"), export_format="GLB", export_materials="PLACEHOLDER", export_tangents=False)
    print("PIECE", make.__name__, tris, size.round(3))
