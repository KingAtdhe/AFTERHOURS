#!/usr/bin/env python3
"""Model and texture the simpler world props in Blender.

Usage: python tools/model_world_props.py [name ...]   (needs pip install bpy)
Every prop is modelled at real size, front to -Y in Blender (+Z in glTF), pivot at
the bottom centre. Procedural materials and ambient occlusion are baked into one
colour, normal and roughness/metal set, so a prop is one mesh with one material.
"""
import math, random, sys
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise

OUT = Path(__file__).resolve().parent.parent / "client/assets/props"
TAU = math.tau

# ------------------------------------------------------------------ materials
def material(name, color, rough=.7, metal=0., grain=None, scale=1., second=None, bump=.0, glow=0.):
    """grain: wood (streaks along Z/X), weave (fabric), speckle (stone), None."""
    mat = bpy.data.materials.get(name)
    if mat: return mat
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    t = mat.node_tree; n = t.nodes; bsdf = n["Principled BSDF"]
    rgb = [int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [c ** 2.2 for c in rgb]
    dark = [c ** 2.2 for c in ([int(second[i:i + 2], 16) / 255 for i in (0, 2, 4)] if second else [v * .72 for v in rgb])]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    mat["metal"], mat["glow"] = metal, glow
    if not grain:
        bsdf.inputs["Base Color"].default_value = (*lin, 1)
        return mat
    co = n.new("ShaderNodeTexCoord"); mp = n.new("ShaderNodeMapping"); t.links.new(co.outputs["Object"], mp.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB"); ramp.color_ramp.elements[0].color = (*dark, 1); ramp.color_ramp.elements[1].color = (*lin, 1)
    if grain.startswith("wood"):
        stretch = {"woodx": (1.2, 16, 16), "woody": (16, 1.2, 16), "woodz": (16, 16, 1.2)}[grain]
        mp.inputs["Scale"].default_value = [s * scale for s in stretch]
        tex = n.new("ShaderNodeTexNoise"); tex.inputs["Scale"].default_value = 2.4; tex.inputs["Detail"].default_value = 6
        ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = .34, .64
    elif grain == "weave":
        mp.inputs["Scale"].default_value = [scale] * 3
        tex = n.new("ShaderNodeTexMagic"); tex.inputs["Scale"].default_value = 60; tex.turbulence_depth = 1
        ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = .1, .7
    else:
        mp.inputs["Scale"].default_value = [scale] * 3
        tex = n.new("ShaderNodeTexNoise"); tex.inputs["Scale"].default_value = 26; tex.inputs["Detail"].default_value = 8
        ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = .32, .62
    t.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
    out = tex.outputs["Fac"] if "Fac" in tex.outputs else tex.outputs["Color"]
    t.links.new(out, ramp.inputs["Fac"]); t.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    if bump:
        b = n.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump; b.inputs["Distance"].default_value = .004
        t.links.new(out, b.inputs["Height"]); t.links.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    return mat

WOOD = lambda axis="z": material("teak_" + axis, "b07a4c", .55, grain="wood" + axis, second="7d4c2b", bump=.35)
WALNUT = lambda axis="z": material("walnut_" + axis, "6d4631", .42, grain="wood" + axis, second="432a1f", bump=.3)
DARK = lambda: material("dark_metal", "2b2a33", .42, .85)
BRASS = lambda: material("brass", "c99657", .3, .9)
STEEL = lambda: material("steel", "aeb2ba", .3, .9)
IVORY = lambda: material("ivory_cloth", "f3e9d8", .9, grain="weave", second="d8cbb5", bump=.3)
CORAL = lambda: material("coral_cloth", "e2674f", .9, grain="weave", second="c24f3b", bump=.3)
TEAL = lambda: material("teal_cloth", "1f7f86", .9, grain="weave", second="14616a", bump=.3)
STONE = lambda: material("stone", "b9b1a8", .85, grain="speckle", second="948b83", bump=.4)
LEATHER = lambda: material("leather", "8a4a35", .5, grain="speckle", scale=3, second="6d3526", bump=.25)

# ------------------------------------------------------------------- geometry
parts = []
def keep(obj, mat, smooth=40):
    obj.data.materials.clear(); obj.data.materials.append(mat)
    for poly in obj.data.polygons: poly.use_smooth = True
    obj["angle"] = smooth; parts.append(obj); return obj

def from_bm(bm, mat, smooth=40):
    me = bpy.data.meshes.new("part"); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("part", me); bpy.context.collection.objects.link(obj); return keep(obj, mat, smooth)

def box(at, size, mat, bevel=.008, seg=2, rot=(0, 0, 0)):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .45), segments=seg, profile=.5, affect="EDGES")
    bm.transform(Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X"))
    return from_bm(bm, mat)

def lathe(profile, mat, at=(0, 0, 0), sides=24, smooth=40, squash=(1, 1), matrix=None):
    """profile: (radius, height) from bottom to top. Zero radius closes the end."""
    bm = bmesh.new(); rings = []
    for r, z in profile:
        rings.append([bm.verts.new((0, 0, z))] if r < 1e-5 else
            [bm.verts.new((r * squash[0] * math.cos(TAU * i / sides), r * squash[1] * math.sin(TAU * i / sides), z)) for i in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            if len(a) == 1 and len(b) == 1: continue
            if len(a) == 1: bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1: bm.faces.new((a[i], a[j], b[0]))
            else: bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.transform(Matrix.Translation(at) @ (matrix or Matrix()))
    return from_bm(bm, mat, smooth)

def tube(points, radius, mat, sides=8, closed=False):
    pts = [Vector(p) for p in points]; bm = bmesh.new(); rings = []; n = len(pts)
    side = None
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if closed or i else p; b = pts[(i + 1) % n] if closed or i < n - 1 else p
        d = (b - a).normalized()
        side = (side - d * side.dot(d)).normalized() if side else d.orthogonal().normalized()
        up = d.cross(side); r = radius[i] if isinstance(radius, (list, tuple)) else radius
        rings.append([bm.verts.new(p + (side * math.cos(TAU * k / sides) + up * math.sin(TAU * k / sides)) * r) for k in range(sides)])
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides): bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if not closed: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return from_bm(bm, mat)

def ring(radius, thick, z, mat, at=(0, 0), sides=32):
    return tube([(at[0] + radius * math.cos(TAU * i / sides), at[1] + radius * math.sin(TAU * i / sides), z) for i in range(sides)], thick, mat, 6, True)

def sheet(nu, nv, fn, mat, thick=0.):
    """A smooth surface from fn(u, v) in 0..1, optionally with thickness."""
    bm = bmesh.new(); g = [[bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    if thick:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
    return from_bm(bm, mat, 60)

def cushion(at, size, mat, puff=.25, rot=(0, 0, 0), cuts=5):
    """Rounded cushion: a subdivided box pulled towards a superellipsoid."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        c = v.co; p = 5.
        k = (abs(c.x) ** p + abs(c.y) ** p + abs(c.z) ** p) ** (1 / p); s = c / k
        s.z *= 1 - puff * (max(abs(s.x), abs(s.y)) ** 3)
        v.co = Vector((s.x * size[0] / 2, s.y * size[1] / 2, s.z * size[2] / 2))
    bm.transform(Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X"))
    return from_bm(bm, mat, 180)

# ---------------------------------------------------------------------- props
def parasol():
    lathe([(0, 0), (.30, 0), (.30, .035), (.27, .06), (.05, .075), (.05, .26), (0, .26)], STONE(), sides=28)
    tube([(0, 0, .2), (0, 0, 2.66)], .024, WOOD(), 12)
    lathe([(0, 2.66), (.03, 2.66), (.036, 2.70), (.018, 2.75), (0, 2.77)], WOOD(), sides=12)
    lathe([(.03, 1.55), (.045, 1.56), (.045, 1.62), (.03, 1.63)], BRASS(), sides=12)
    n = 8; R = 1.62
    def canopy(kind):
        def fn(u, v):
            a = TAU * (u + kind) / n; r = R * v
            # Panels sag between the ribs and the edge scallops.
            sag = math.sin(math.pi * u) ** 2
            rr = r * (math.cos(math.pi / n) / math.cos((u - .5) * TAU / n)) * (1 - .03 * sag * v)
            return (rr * math.cos(a), rr * math.sin(a), 2.62 - .50 * v ** 1.35 - .055 * sag * v * v)
        return fn
    def valance(kind):
        top = canopy(kind)
        def fn(u, v):
            x, y, z = top(u, 1); s = 1 + .012 * v
            return (x * s, y * s, z - v * (.11 + .05 * math.sin(math.pi * u)))
        return fn
    for k in range(n):
        m = IVORY() if k % 2 else CORAL()
        sheet(6, 6, canopy(k), m); sheet(6, 2, valance(k), m)
        a = TAU * k / n
        tube([(.03 * math.cos(a), .03 * math.sin(a), 1.60), (.80 * math.cos(a), .80 * math.sin(a), 2.40)], .009, WOOD(), 5)
        tube([(r * math.cos(a), r * math.sin(a), 2.605 - .50 * (r / R) ** 1.35) for r in (.03, .5, 1., 1.6)], .010, WOOD(), 5)

def bar_stool():
    lathe([(0, 0), (.22, 0), (.22, .012), (.20, .025), (.035, .045), (.027, .08), (.027, .60), (.05, .66), (0, .66)], BRASS(), sides=24)
    ring(.165, .010, .27, BRASS(), sides=24)
    for i in range(3):
        a = TAU * i / 3; tube([(.02 * math.cos(a), .02 * math.sin(a), .27), (.165 * math.cos(a), .165 * math.sin(a), .27)], .008, BRASS(), 6)
    lathe([(0, .655), (.17, .655), (.19, .67), (.19, .685), (0, .685)], WALNUT("x"), sides=28)
    lathe([(0, .68), (.18, .68), (.198, .70), (.20, .725), (.185, .752), (.10, .768), (0, .77)], LEATHER(), sides=28, smooth=80)
    # Low curved back.
    def back(u, v):
        a = math.radians(210 + 120 * u) + math.pi; r = .195 + .02 * v
        return (r * math.cos(a), r * math.sin(a), .80 + .13 * v)
    s = sheet(12, 3, back, LEATHER(), .022)
    for u in (.18, .82):
        a = math.radians(210 + 120 * u) + math.pi; tube([(.17 * math.cos(a), .17 * math.sin(a), .67), (.205 * math.cos(a), .205 * math.sin(a), .75), (.212 * math.cos(a), .212 * math.sin(a), .86)], .008, BRASS(), 6)

def club_speaker():
    shell = material("speaker_shell", "24212b", .62, grain="speckle", scale=6, second="17151c", bump=.35)
    grille = material("speaker_grille", "3a3743", .5, .5); cone = material("speaker_cone", "121117", .55); glow = material("speaker_glow", "ff3f80", .4, glow=1.0)
    for z0, h in ((.05, .92), (.99, .92)):
        box((0, 0, z0 + h / 2), (.62, .52, h), shell, .025, 3)
        box((0, -.262, z0 + h / 2), (.55, .016, h - .08), grille, .012)
        for x in (-.285, .285):
            for z in (z0 + .06, z0 + h - .06): lathe([(0, 0), (.012, 0), (.012, .008), (0, .010)], STEEL(), sides=8, at=(x, -.262, z), matrix=Matrix.Rotation(math.pi / 2, 4, "X"))
    face = Matrix.Rotation(math.pi / 2, 4, "X")
    def woofer(z, r):
        lathe([(r * 1.10, 0), (r * 1.10, .018), (r, .026), (r * .93, .016), (r * .86, .024), (r * .80, .012), (r * .32, -.045), (r * .30, -.03), (r * .16, -.014), (0, -.010)], cone, at=(0, -.272, z), matrix=face, sides=32)
        lathe([(r * 1.10, .010), (r * 1.145, .012), (r * 1.145, .024), (r * 1.10, .026)], glow, at=(0, -.272, z), matrix=face, sides=32)
    woofer(.36, .205); woofer(.76, .10); woofer(1.28, .205)
    # Wave guide horn.
    def horn(u, v):
        w, h = .075 + .15 * v ** 1.7, .035 + .075 * v ** 1.5; a = TAU * u
        c, s = math.cos(a), math.sin(a); k = (abs(c) ** 6 + abs(s) ** 6) ** (-1 / 6)
        return (w * c * k, -.215 - .065 * v, 1.70 + h * s * k)
    sheet(24, 5, horn, cone)
    box((0, -.22, 1.70), (.16, .01, .09), grille, 0)
    for side in (-1, 1): box((side * .315, 0, 1.45), (.02, .20, .05), DARK(), .008)
    for x in (-.24, .24):
        for y in (-.19, .19): lathe([(0, 0), (.032, 0), (.030, .05), (0, .05)], DARK(), sides=10, at=(x, y, 0))

def fire_pit():
    con = material("concrete", "8f8a86", .88, grain="speckle", scale=3, second="827d79", bump=.35)
    lathe([(0, 0), (.42, 0), (.45, .03), (.60, .30), (.625, .38), (.615, .405), (.53, .405), (.50, .37), (.44, .31), (0, .31)], con, sides=40)
    lathe([(.500, .368), (.515, .378), (.49, .392), (.47, .376)], BRASS(), sides=40)
    lava = material("lava", "2e2a2c", .95, grain="speckle", scale=2, second="191718", bump=.6); ember = material("ember", "ff5a14", .8, glow=1.0, grain="speckle", scale=2, second="c93a10")
    rnd = random.Random(4)
    for i in range(46):
        a, r = rnd.uniform(0, TAU), .43 * math.sqrt(rnd.random()); s = rnd.uniform(.045, .085)
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=s)
        for v in bm.verts: v.co *= 1 + .35 * noise.noise(v.co * 14 + Vector((i, 0, 0)))
        bm.transform(Matrix.Translation((r * math.cos(a), r * math.sin(a), .325 + rnd.uniform(0, .03))))
        from_bm(bm, ember if i % 5 == 0 else lava, 20)

def lounge_table():
    lathe([(0, 0), (.24, 0), (.25, .02), (.10, .05), (.06, .12), (.06, .30), (.16, .355), (0, .355)], DARK(), sides=28)
    lathe([(0, .355), (.41, .355), (.42, .365), (.42, .385), (.41, .395), (0, .395)], material("terrazzo", "e9e0d4", .35, grain="speckle", scale=2.2, second="b98f77"), sides=36)
    glass = material("amber_drink", "e58a3c", .12); clear = material("tumbler", "cfe1e2", .1); lime = material("lime", "a9c653", .5)
    for x, y, m in ((-.16, .10, glass), (.17, -.08, material("berry_drink", "c23a63", .12))):
        lathe([(0, .396), (.028, .396), (.034, .47), (.031, .47), (0, .468)], m, at=(x, y, 0), sides=14)
        lathe([(.0345, .468), (.037, .505), (.034, .505), (.031, .468)], clear, at=(x, y, 0), sides=14)
        lathe([(0, 0), (.022, 0), (.022, .005), (0, .005)], lime, at=(x + .034, y, .50), sides=10, matrix=Matrix.Rotation(1.3, 4, "Y"))
    lathe([(0, .396), (.05, .396), (.058, .43), (.05, .43), (.045, .405), (0, .405)], DARK(), sides=16, at=(.02, .20, 0))
    lathe([(0, .404), (.032, .404), (.032, .455), (0, .46)], material("candle", "ffd9a0", .6, glow=1.0), sides=12, at=(.02, .20, 0))

def lantern():
    d = DARK(); warm = material("lantern_glow", "ffb45c", .6, glow=1.0)
    box((0, 0, .02), (.27, .27, .04), d, .008); box((0, 0, .50), (.27, .27, .03), d, .008)
    for x in (-.118, .118):
        for y in (-.118, .118): box((x, y, .26), (.018, .018, .46), d, .003, 1)
    for z in (.17, .34):
        for s in (-.118, .118): box((s, 0, z), (.010, .23, .010), d, 0); box((0, s, z), (.23, .010, .010), d, 0)
    box((0, 0, .26), (.205, .205, .44), warm, .01)
    lathe([(.19, .515), (.10, .575), (.05, .60), (.05, .62), (0, .625)], d, sides=4, smooth=20, matrix=Matrix.Rotation(math.pi / 4, 4, "Z"))
    tube([(-.05, 0, .60), (-.055, 0, .67), (0, 0, .715), (.055, 0, .67), (.05, 0, .60)], .007, BRASS(), 6)

def rattan_lamp():
    rat = material("rattan", "c99b62", .75, grain="woodx", second="94683a", bump=.4); shade = []
    for i in range(18):
        a = TAU * i / 18; tube([(r * math.cos(a), r * math.sin(a), z) for r, z in ((.05, .36), (.16, .33), (.25, .22), (.28, .10), (.25, 0))], .006, rat, 4)
    for r, z in ((.05, .36), (.165, .325), (.225, .26), (.265, .17), (.279, .09), (.25, 0)): ring(r, .008, z, rat, sides=24)
    lathe([(0, .10), (.05, .12), (.065, .17), (.045, .23), (.02, .26), (0, .26)], material("bulb", "ffc06a", .5, glow=1.0), sides=14)
    tube([(0, 0, .25), (0, 0, 1.05)], .006, DARK(), 6)

def beach_rocks():
    rock = material("rock", "a08f80", .93, grain="speckle", scale=.35, second="6f6259", bump=.9)
    for at, size, seed in (((0, .05, .16), (.95, .70, .60), 1), ((.62, -.20, .06), (.60, .52, .38), 5), ((-.58, -.22, .03), (.50, .42, .28), 9), ((.20, -.52, .0), (.34, .30, .20), 13)):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
        for v in bm.verts:
            d = v.co.copy(); k = 1 + .34 * noise.noise(d * 1.1 + Vector((seed, 0, 0))) + .13 * noise.noise(d * 3.1 + Vector((0, seed, 0)))
            # Flatten along a few planes for broken faces.
            for q in range(5):
                nrm = Vector((math.sin(seed + q * 2.1), math.cos(seed * 1.7 + q * 1.3), .5 * math.sin(q * 3.3 + seed))).normalized()
                over = d.dot(nrm) * k - .72
                if over > 0: k -= over * .75
            v.co = Vector((d.x * k * size[0] / 1.6, d.y * k * size[1] / 1.6, d.z * k * size[2] / 1.3))
        bm.transform(Matrix.Translation(at)); 
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -.04), plane_no=(0, 0, 1), clear_inner=True)
        from_bm(bm, rock, 55)

def surfboard():
    white = material("board", "f4efe4", .25); stripe = material("board_stripe", "17808a", .25); red = material("board_red", "e2674f", .25)
    L, W = 2.1, .27
    def half(top):
        def fn(u, v):
            t = 2 * u - 1; w = W * max(0, 1 - abs(t) ** 2.6) ** .62 * (1 - .10 * t); s = 2 * v - 1
            rocker = .10 * max(0, t) ** 3 + .03 * max(0, -t) ** 3
            thick = .034 * max(0, 1 - abs(t) ** 3) ** .5 * max(0, 1 - s * s) ** .5
            return (s * w, -rocker - (thick if top else -thick), L * (t + 1) / 2)
        return fn
    for top in (True, False):
        o = sheet(28, 12, half(top), white)
        o.data.materials.append(stripe); o.data.materials.append(red)
        for p in o.data.polygons:
            c = p.center
            if abs(c.x) < .045: p.material_index = 1
            elif 1.45 < c.z < 1.62 or 1.68 < c.z < 1.72: p.material_index = 2
    if True:
        tube([(0, .03, .16), (0, .10, .10), (0, .13, .06)], [.02, .012, .003], stripe, 6)

def beach_towel():
    def fn(u, v):
        x, y = (u - .5) * .92, (v - .5) * 1.85
        fold = .008 * math.sin(x * 23 + y * 3) * (.4 + abs(u - .5)) + .010 * noise.noise(Vector((x * 3, y * 3, 1)))
        corner = .10 * max(0, u + v - 1.72)
        return (x + .012 * math.sin(y * 9), y + .01 * math.sin(x * 8), .014 + abs(fold) + corner)
    o = sheet(18, 34, fn, IVORY(), .008); o.data.materials.append(CORAL()); o.data.materials.append(TEAL())
    for p in o.data.polygons:
        k = abs(p.index % 34 - 16.5)
        p.material_index = 1 if 5 < k < 9 or k > 14 else 2 if 10 < k < 12 else 0
    for i in range(24):
        for s in (-1, 1): x = -.44 + i * .0383; tube([(x, s * .925, .018), (x + .004, s * .97, .008)], .004, IVORY(), 3)
    for i, m in enumerate((TEAL(), IVORY())): lathe([(0, -.21), (.05, -.21), (.062, -.19), (.064, 0), (.062, .19), (.05, .21), (0, .21)], m, at=(-.12 + i * .02, .70, .075 + i * .10), sides=16, matrix=Matrix.Rotation(math.pi / 2, 4, "Y"))

def sail_boat():
    hull = material("hull", "f6f2ea", .3); trim = material("hull_trim", "1f7f86", .35); sail = material("sail", "fbf6ea", .85, grain="weave", scale=.1, second="efe6d3"); red = material("sail_red", "e2674f", .85)
    def side(s):
        def fn(u, v):
            t = 2 * u - 1; beam = .95 * (1 - max(0, t) ** 2.4) ** .8 * (1 - .25 * max(0, -t) ** 2); d = v ** .7
            return (t * 3.0 + .25 * v * max(0, t), s * beam * d, -.35 + .95 * v + .12 * max(0, t) ** 2 * v)
        return fn
    for s in (-1, 1):
        o = sheet(18, 6, side(s), hull); o.data.materials.append(trim)
        for p in o.data.polygons:
            if p.center.z > .38: p.material_index = 1
    def deck(u, v):
        a, b = side(-1)(u, 1), side(1)(u, 1); return (a[0], a[1] + (b[1] - a[1]) * v, a[2] - .05)
    sheet(16, 4, deck, WOOD("x")); box((-.5, 0, .68), (1.7, .95, .30), hull, .08, 3)
    tube([(.5, 0, .5), (.5, 0, 6.6)], .05, WOOD(), 8); tube([(.5, 0, 1.25), (-2.3, 0, 1.20)], .04, WOOD("x"), 8)
    def main(u, v): x = 1 - v; return (.42 - 2.6 * u * x ** .9, .30 * math.sin(math.pi * u) * x * .9, 1.35 + 5.0 * v)
    def jib(u, v): x = 1 - v; return (.62 + 2.15 * (1 - u) * x + 0 * v, .28 * math.sin(math.pi * u) * x, .95 + 4.6 * v)
    for fn in (main, jib):
        o = sheet(8, 18, fn, sail); o.data.materials.append(red)
        for p in o.data.polygons:
            if 2.6 < p.center.z < 3.0 or 3.2 < p.center.z < 3.5: p.material_index = 1

def grass_planter():
    con = material("planter", "57525c", .8, grain="speckle", scale=3, second="4c4751", bump=.3); soil = material("soil", "2c211c", 1., grain="speckle", second="1c1411", bump=.6)
    for s in (-1, 1): box((s * .775, 0, .25), (.05, .5, .5), con, .012); box((0, s * .225, .25), (1.6, .05, .5), con, .012)
    box((0, 0, .22), (1.5, .4, .40), soil, 0)
    greens = [material("blade%d" % i, c, .7, grain="woodz", second=d, scale=.5) for i, (c, d) in enumerate((("8fa85a", "4c6b38"), ("a9b266", "6a7a3f"), ("6f9455", "3b5a34")))]; plume = material("plume", "e3cfae", .95, grain="woodz", second="c3a57e")
    rnd = random.Random(8)
    for i in range(210):
        x, y = rnd.uniform(-.70, .70), rnd.uniform(-.16, .16); a = rnd.uniform(0, TAU); h = rnd.uniform(.38, .74); bend = rnd.uniform(.10, .34); w = rnd.uniform(.007, .012); d = Vector((math.cos(a), math.sin(a), 0)); q = Vector((-d.y, d.x, 0))
        def blade(u, v): p = Vector((x, y, .42)) + d * bend * v ** 2 + Vector((0, 0, h * (v - .22 * v ** 3))) + q * (u - .5) * 2 * w * (1 - v * .9); return p
        sheet(1, 4, blade, greens[i % 3])
    for i in range(16):
        x, y = rnd.uniform(-.62, .62), rnd.uniform(-.12, .12); a = rnd.uniform(0, TAU); h = rnd.uniform(.72, .95); d = Vector((math.cos(a), math.sin(a), 0))
        pts = [Vector((x, y, .42)) + d * .16 * t * t + Vector((0, 0, h * t)) for t in (0, .35, .68, .78, .9, 1)]
        tube(pts, [.004, .003, .003, .020, .022, .004], plume if False else greens[1], 5); tube([p + Vector((0, 0, .002)) for p in pts[2:]], [.006, .022, .024, .004], plume, 6)

def luma_desk():
    flu = material("fluted", "d9c6b0", .5, grain="woodz", second="bfa68b", bump=.2); top = material("marble", "f2eee9", .18, grain="speckle", scale=.12, second="b9b3b4")
    W, D, H = 2.7, .78, 1.02
    box((0, .02, H / 2 - .02), (W - .10, D - .12, H - .10), DARK(), .01)
    for i in range(54): lathe([(.026, .07), (.026, H - .05)], flu, at=(-W / 2 + .06 + i * (W - .12) / 53, -D / 2 + .05, 0), sides=8, smooth=60)
    for s in (-1, 1):
        for i in range(13): lathe([(.026, .07), (.026, H - .05)], flu, at=(s * (W / 2 - .05), -D / 2 + .08 + i * .052, 0), sides=8, smooth=60)
    box((0, 0, .035), (W, D, .07), BRASS(), .006); box((0, 0, H - .02), (W + .08, D + .08, .06), top, .015, 3)
    # Till screen, folded shirts and a small vase.
    box((.78, .05, H + .02), (.20, .16, .015), DARK(), .004); box((.78, .08, H + .10), (.03, .03, .16), DARK(), .004); box((.78, .02, H + .20), (.34, .02, .22), DARK(), .008, rot=(-.25, 0, 0))
    for i, m in enumerate((TEAL(), IVORY(), CORAL())): cushion((-.80, .0, H + .035 + i * .045), (.34, .27, .055), m, .35, rot=(0, 0, (i - 1) * .06), cuts=4)
    lathe([(0, H + .01), (.05, H + .01), (.075, H + .08), (.05, H + .17), (.028, H + .21), (.034, H + .23), (.022, H + .23), (0, H + .2)], TEAL(), at=(-.32, .10, 0), sides=18)
    rnd = random.Random(2)
    for i in range(7): a = TAU * i / 7; tube([(-.32, .10, H + .2), (-.32 + .05 * math.cos(a), .10 + .05 * math.sin(a), H + .36), (-.32 + .12 * math.cos(a), .10 + .12 * math.sin(a), H + .42 + .05 * rnd.random())], [.003, .003, .013], CORAL() if i % 2 else IVORY(), 5)

def beach_bar(): cocktail_bar(True)

def cocktail_bar(beach=False):
    """Curved-front club and rooftop bar counter, 3 m wide."""
    W, D, H = 3.0, .72, 1.08; panel = material("bar_panel", "3a2740", .38, grain="speckle", scale=.4, second="2a1c30")
    if beach: panel = WOOD("z")
    box((0, .04, H / 2), (W - .12, D - .16, H - .08), DARK(), .01)
    if beach:
        for i in range(29): box((-W / 2 + .12 + i * (W - .24) / 28, -D / 2 + .09, .56), (.075, .035, .82), WOOD("z") if i % 7 else TEAL(), .008, 2)
    for i in range(0 if beach else 9):
        x = -W / 2 + .20 + i * (W - .40) / 8
        cushion((x, -D / 2 + .10, .56), (.315, .12, .78), panel, .12, cuts=5)
        if i < 8: box((x + (W - .40) / 16, -D / 2 + .06, .56), (.012, .05, .80), BRASS(), .003, 1)
    box((0, -.02, .06), (W - .06, D - .10, .12), WALNUT("x"), .01); box((0, 0, H - .015), (W, D, .05), WALNUT("x"), .018, 3); box((0, -D / 2 + .01, H - .075), (W - .02, .02, .03), BRASS(), .005)
    tube([(-W / 2 + .12, -D / 2 - .07, .20), (W / 2 - .12, -D / 2 - .07, .20)], .020, BRASS(), 10)
    for x in (-1.2, 0, 1.2): tube([(x, -D / 2 + .06, .20), (x, -D / 2 - .07, .20)], .012, BRASS(), 6)
    glow = material("bar_glow", "ff7a45", .5, glow=1.0); box((0, -D / 2 + .055, .985), (W - .16, .02, .018), glow, 0)
    amber = material("syrup", "d9772e", .15); clear = material("tumbler", "cfe1e2", .1)
    for i, x in enumerate((-1.18, -1.06, -.94)): lathe([(0, H + .01), (.035, H + .01), (.037, H + .15), (.014, H + .20), (.014, H + .27), (0, H + .27)], (amber, material("mint", "3d8f6f", .15), material("rose", "b8385c", .15))[i], at=(x, .12, 0), sides=14)
    for i in range(4): lathe([(0, H + .01), (.030, H + .01), (.036, H + .10), (.033, H + .10), (.028, H + .02), (0, H + .02)], clear, at=(.75 + i * .10, .14, 0), sides=14)
    lathe([(0, H + .01), (.045, H + .01), (.055, H + .16), (.045, H + .20), (.02, H + .24), (0, H + .24)], STEEL(), at=(.45, .10, 0), sides=18)

PROPS = {f.__name__: f for f in (parasol, bar_stool, club_speaker, fire_pit, lounge_table, lantern, rattan_lamp, beach_rocks, surfboard, beach_towel, sail_boat, grass_planter, luma_desk, cocktail_bar, beach_bar)}
SIZE = {"grass_planter": 700, "beach_bar": 700, "luma_desk": 768, "cocktail_bar": 700, "lantern": 512, "bar_stool": 512, "rattan_lamp": 512, "beach_towel": 512, "surfboard": 512, "sail_boat": 512}
DOUBLE = {"parasol", "sail_boat", "grass_planter", "club_speaker"}

# --------------------------------------------------------------------- baking
def bake(obj, name, px):
    scene = bpy.context.scene; scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.render.bake.margin = 6; scene.render.bake.margin_type = "EXTEND"
    if not scene.world: scene.world = bpy.data.worlds.new("w")
    images = {}
    def target(key, data):
        img = bpy.data.images.new(f"{name}_{key}", px, px, float_buffer=False); img.colorspace_settings.name = "Non-Color" if data else "sRGB"
        for mat in obj.data.materials:
            n = mat.node_tree.nodes; node = n.get("bake") or n.new("ShaderNodeTexImage"); node.name = "bake"; node.image = img; n.active = node
        images[key] = img; return img
    def run(kind, samples, **kw):
        scene.cycles.samples = samples; bpy.ops.object.bake(type=kind, use_clear=True, **kw)
    # Metal reflects no diffuse light, so every map is taken before metalness is on.
    for mat in obj.data.materials: mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0
    target("basecolor", False); run("DIFFUSE", 1, pass_filter={"COLOR"})
    target("ao", True); run("AO", 24)
    target("normal", True); run("NORMAL", 1)
    target("rough", True); run("ROUGHNESS", 1)
    for key in ("metal", "glow"):
        target(key, True)
        for mat in obj.data.materials:
            b = mat.node_tree.nodes["Principled BSDF"]
            b.inputs["Emission Color"].default_value = (1, 1, 1, 1); b.inputs["Emission Strength"].default_value = 1.0 if (mat[key] > 0 if key == "glow" else False) else (mat[key] if key == "metal" else 0)
        run("EMIT", 1)
    get = lambda k: np.array(images[k].pixels[:], np.float32).reshape(-1, 4)
    color, ao = get("basecolor"), get("ao")[:, :1]; glow = get("glow")[:, :1]
    lit = color.copy(); color[:, :3] *= np.where(glow > .5, 1, .45 + .55 * ao); images["basecolor"].pixels[:] = color.ravel(); images["basecolor"].update()
    rm = np.ones_like(color); rm[:, 1] = get("rough")[:, 0]; rm[:, 2] = get("metal")[:, 0]
    images["rm"] = bpy.data.images.new(f"{name}_rm", px, px); images["rm"].colorspace_settings.name = "Non-Color"; images["rm"].pixels[:] = rm.ravel(); images["rm"].update()
    strength = max(m["glow"] for m in obj.data.materials)
    out = bpy.data.materials.new(name); out.use_nodes = True; t = out.node_tree; b = t.nodes["Principled BSDF"]
    def tex(key): images[key].pack(); node = t.nodes.new("ShaderNodeTexImage"); node.image = images[key]; return node
    t.links.new(tex("basecolor").outputs["Color"], b.inputs["Base Color"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(tex("normal").outputs["Color"], nm.inputs["Color"]); t.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    sep = t.nodes.new("ShaderNodeSeparateColor"); t.links.new(tex("rm").outputs["Color"], sep.inputs["Color"]); t.links.new(sep.outputs["Green"], b.inputs["Roughness"]); t.links.new(sep.outputs["Blue"], b.inputs["Metallic"])
    if strength:
        lit[:, :3] *= glow > .5; lit[:, 3] = 1; images["lit"] = bpy.data.images.new(f"{name}_glow", px, px); images["lit"].pixels[:] = lit.ravel(); images["lit"].update()
        t.links.new(tex("lit").outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = strength
    out.use_backface_culling = name not in DOUBLE
    obj.data.materials.clear(); obj.data.materials.append(out)
    for p in obj.data.polygons: p.material_index = 0

def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear(); PROPS[name]()
    for o in parts:
        o.select_set(True); bpy.context.view_layer.objects.active = o
    for o in parts:
        # Hard edges by angle, kept through the join as sharp edges.
        bm = bmesh.new(); bm.from_mesh(o.data); lim = math.radians(o["angle"])
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > lim: e.smooth = False
        bm.to_mesh(o.data); bm.free()
    bpy.ops.object.join(); obj = bpy.context.object; obj.name = obj.data.name = name
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.003); bpy.ops.object.mode_set(mode="OBJECT")
    bake(obj, name, SIZE.get(name, 1024))
    lo = [min(v.co[i] for v in obj.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in obj.data.vertices) for i in range(3)]
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90)
    print("BUILT", name, len(obj.data.polygons), "triangles", [round(b - a, 2) for a, b in zip(lo, hi)], flush=True)

for item in sys.argv[1:] or PROPS: build(item)
