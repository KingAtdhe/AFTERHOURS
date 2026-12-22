#!/usr/bin/env python3
"""Model the small wearables that need clean edges: round glasses, wristwatch,
chain necklace and hoop earrings. python tools/model_accessories.py [name...]

Needs Blender's Python module (pip install bpy). Every piece is one mesh with one
material; colour, metal and roughness come from a small swatch atlas so it draws
in one call. Metres, facing glTF +Z, pivot where accessories.gd places it.
"""
import math, sys
from pathlib import Path
import bpy  # must load before bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT = Path("client/assets/props")
# swatch: (sRGB, metal, roughness)
SWATCH = {"gold": ((214, 170, 98), 1, .24), "steel": ((196, 199, 204), 1, .22), "dark": ((26, 26, 29), 0, .42), "leather": ((62, 38, 26), 0, .62), "dial": ((22, 34, 58), .2, .30),
          "ivory": ((236, 231, 218), 0, .40), "lens": ((188, 204, 212), .55, .06), "stitch": ((150, 118, 84), 0, .7), "pearl": ((235, 226, 214), 0, .22)}
KEYS = list(SWATCH); N = 4; CELL = 32

class Shape:
    def __init__(s): s.v, s.f, s.m = [], [], []
    def add(s, v, f, mat):
        o = len(s.v); s.v += [tuple(p) for p in v]; s.f += [tuple(i + o for i in q) for q in f]; s.m += [mat] * len(f)

    def tube(s, path, r, mat, sides=8, closed=False, flat=1.0, up=None):
        """Sweep an ellipse along points; flat squeezes it along the second axis."""
        P = [Vector(p) for p in path]; n = len(P); v = []; side = None
        for i, p in enumerate(P):
            d = ((P[(i + 1) % n] - P[i - 1]) if closed else (P[min(i + 1, n - 1)] - P[max(i - 1, 0)])).normalized()
            if up is not None: a = d.cross(Vector(up)).normalized()
            else:
                a = side - d * side.dot(d) if side else d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))); a.normalize()
            side = a; b = d.cross(a)
            for k in range(sides):
                t = 2 * math.pi * k / sides; v.append(p + a * (math.cos(t) * r) + b * (math.sin(t) * r * flat))
        f = [(i * sides + k, i * sides + (k + 1) % sides, ((i + 1) % n) * sides + (k + 1) % sides, ((i + 1) % n) * sides + k) for i in range(n if closed else n - 1) for k in range(sides)]
        if not closed: f += [tuple(range(sides))[::-1], tuple((n - 1) * sides + k for k in range(sides))]
        s.add(v, f, mat)

    def lathe(s, profile, mat, at, frame, seg=36):
        """Turn (radius, height) pairs round an axis; frame's columns are x, y, axis."""
        v = [Vector(at) + frame @ Vector((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), h)) for r, h in profile for k in range(seg)]
        f = [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for i in range(len(profile) - 1) for k in range(seg)]
        f += [tuple(range(seg))[::-1], tuple((len(profile) - 1) * seg + k for k in range(seg))]; s.add(v, f, mat)

    def box(s, at, size, frame, mat):
        v = [Vector(at) + frame @ Vector((x * size[0] / 2, y * size[1] / 2, z * size[2] / 2)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        s.add(v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], mat)

def circle(c, r, n, a=(1, 0, 0), b=(0, 0, 1), rb=None):
    return [Vector(c) + Vector(a) * (r * math.cos(2 * math.pi * i / n)) + Vector(b) * ((rb or r) * math.sin(2 * math.pi * i / n)) for i in range(n)]

# Blender space: +X is the wearer's side, -Y the front, +Z up; glTF turns -Y into +Z.
def round_glasses():
    s = Shape()
    for x in (-1, 1):
        # Rims follow the face a little; lens is a thin glossy disc just inside.
        turn = Matrix.Rotation(x * math.radians(-6), 3, "Z"); c = Vector((x * .0325, 0, 0))
        ring = [c + turn @ (p - c) for p in circle(c, .0232, 40)]; s.tube(ring, .00115, "gold", 8, True)
        s.lathe([(.0002, -.0002), (.0228, -.0002), (.0228, .0002), (.0002, .0002)], "lens", c, turn @ Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))), 32)
        hinge = c + turn @ Vector((x * .0232, 0, .004)); s.tube([hinge, hinge + Vector((x * .008, .001, 0)), hinge + Vector((x * .0125, .006, 0))], .0011, "gold")
        a = hinge + Vector((x * .0125, .006, 0)); s.box(a, (.0022, .004, .0034), Matrix.Identity(3), "gold")
        s.tube([a, a + Vector((x * .001, .045, .000)), a + Vector((x * .000, .088, -.001))], .00095, "gold")
        e = a + Vector((0, .080, -.001)); s.tube([e, e + Vector((0, .014, -.001)), e + Vector((-x * .001, .026, -.008)), e + Vector((-x * .003, .034, -.020)), e + Vector((-x * .004, .037, -.030))], .0019, "dark", 8)
        s.tube([c + Vector((-x * .0215, .001, -.004)), c + Vector((-x * .0212, .006, -.006)), c + Vector((-x * .0205, .009, -.009))], .0006, "gold", 6); s.lathe([(.0004, -.0008), (.0026, -.0005), (.0026, .0005), (.0004, .0008)], "pearl", c + Vector((-x * .0202, .0095, -.0095)), Matrix.Rotation(math.pi / 2, 3, "Y"), 12)
    s.tube([(-.0098, 0, .004), (-.006, -.0015, .0072), (0, -.0022, .0084), (.006, -.0015, .0072), (.0098, 0, .004)], .0011, "gold"); return s

def watch():
    """Loop round the wrist: Z is the arm, -Y the back of the hand where the dial sits."""
    s = Shape(); rx, ry = .0290, .0245; w = .0095; n = 44; v, f = [], []
    # Leather band: a soft rectangular section swept round the wrist, narrower at the buckle.
    for i in range(n):
        t = 2 * math.pi * i / n - math.pi / 2; d = Vector((math.cos(t), math.sin(t), 0)); narrow = 1 - .16 * max(0, math.sin(t)); p = Vector((rx * d.x, ry * d.y, 0)); half = w * narrow
        for r, z in ((0, -half), (.0016, -half), (.0024, -half * .8), (.0024, half * .8), (.0016, half), (0, half)): v.append(p + d * r + Vector((0, 0, z)))
    for i in range(n):
        for k in range(6): f.append((i * 6 + k, i * 6 + (k + 1) % 6, ((i + 1) % n) * 6 + (k + 1) % 6, ((i + 1) % n) * 6 + k))
    s.add(v, f, "leather")
    for z in (-1, 1): s.tube([Vector(((rx + .0025) * math.cos(t), (ry + .0025) * math.sin(t), z * w * .80 * (1 - .16 * max(0, math.sin(t))))) for t in np.linspace(-math.pi / 2, 1.5 * math.pi, 45)[:-1]], .00032, "stitch", 4, True)
    face = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))); c = Vector((0, -ry - .0010, 0))  # third column looks along -Y
    s.lathe([(.0150, -.001), (.0174, .0006), (.0178, .0030), (.0176, .0056), (.0166, .0070), (.0152, .0072), (.0149, .0062)], "steel", c, face, 48)
    s.lathe([(.0002, .0060), (.0150, .0060), (.0150, .0063), (.0002, .0063)], "dial", c, face, 40)
    at = lambda r, a, h: c + face @ Vector((r * math.sin(a), r * math.cos(a), h))
    for h in range(12):
        a = h * math.pi / 6; m = face @ Matrix.Rotation(-a, 3, "Z"); s.box(at(.0124, a, .00645), (.0008 if h % 3 else .0014, .0030 if h % 3 else .0038, .0003), m, "ivory")
    for a, l, wide in ((math.radians(-52), .0078, .0011), (math.radians(58), .0114, .0008)): s.box(at(l / 2 - .001, a, .0068), (wide, l, .0003), face @ Matrix.Rotation(-a, 3, "Z"), "ivory")
    s.lathe([(.0002, .0066), (.0011, .0066), (.0011, .0073), (.0002, .0074)], "steel", c, face, 14)
    s.lathe([(.0016, 0), (.0019, .0004), (.0019, .0024), (.0014, .0029)], "steel", c + Vector((.0176, -.0030, 0)), Matrix.Rotation(math.pi / 2, 3, "Y"), 14)
    for z in (-1, 1):
        for x in (-1, 1): s.tube([c + Vector((x * .0125, -.0030, z * .0098)), c + Vector((x * .0165, .0002, z * .0100)), c + Vector((x * .0196, .0042, z * .0098))], .0016, "steel", 8, flat=1.2)
    s.tube([Vector((x, ry + .0032, z)) for x, z in ((-.0050, -.0095), (.0050, -.0095), (.0050, .0095), (-.0050, .0095))], .0009, "steel", 6, True)
    s.tube([(0, ry + .0034, 0), (.0055, ry + .0036, 0)], .0007, "steel", 6); return s

def necklace():
    """Chain lying on a tilted oval; accessories.gd scales it to each neck."""
    s = Shape(); a, b, drop = .066, .072, .062; n = 74
    path = lambda t: Vector((a * math.sin(t), -b * math.cos(t), -drop * (.5 + .5 * math.cos(t)) ** 1.6))
    # Interlocked links, each turned a quarter from the last.
    for i in range(n):
        t = 2 * math.pi * i / n; p = path(t); d = (path(t + .02) - path(t - .02)).normalized(); out = Vector((math.sin(t), -math.cos(t), 0)); out = (out - d * out.dot(d)).normalized(); up = d.cross(out)
        side = out if i % 2 else up; s.tube([p + d * (.0040 * math.cos(q)) + side * (.0019 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 9)[:-1]], .00062, "gold", 5, True)
    p = path(0); s.tube(circle(p + Vector((0, -.0008, -.0022)), .0020, 10, (1, 0, 0), (0, 0, 1)), .0005, "gold", 5, True)
    face = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))); s.lathe([(.0002, -.0004), (.0078, -.0004), (.0086, 0), (.0086, .0009), (.0078, .0014), (.0066, .0011), (.0064, .0008), (.0002, .0009)], "gold", p + Vector((0, -.0010, -.0126)), face, 32)
    s.lathe([(.0022, .0008), (.0020, .0018), (.0012, .0025), (.0002, .0027)], "pearl", p + Vector((0, -.0010, -.0126)), face, 16); return s

def hoop_earrings():
    s = Shape()
    for x in (-1, 1):
        # Pivot is the middle of the head at lobe height; .5 either side, scaled per head.
        c = Vector((x * .0680, 0, -.0145)); s.tube(circle(c, .0135, 36, (0, 1, 0), (0, 0, 1)), .0012, "gold", 8, True); s.lathe([(.0004, -.0010), (.0018, -.0008), (.0018, .0008), (.0004, .0012)], "gold", c + Vector((0, 0, .0140)), Matrix.Rotation(math.pi / 2, 3, "Y"), 12)
    return s

def images(name):
    base = np.zeros((N * CELL, N * CELL, 4), np.float32); rm = np.zeros_like(base); nm = np.zeros_like(base); base[..., 3] = rm[..., 3] = nm[..., 3] = 1; nm[..., :3] = (.5, .5, 1)
    for i, k in enumerate(KEYS):
        y, x = divmod(i, N); at = np.s_[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL]; c, metal, rough = SWATCH[k]; base[at][..., :3] = np.array(c) / 255; rm[at][..., 1] = rough; rm[at][..., 2] = metal
    out = []
    for tag, px, data in (("basecolor", base, False), ("rm", rm, True), ("normal", nm, True)):
        im = bpy.data.images.new(f"{name}_{tag}", N * CELL, N * CELL, is_data=data); im.pixels[:] = px.ravel(); im.update(); im.pack(); out.append(im)
    return out

def write(name, s):
    bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); obj = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj; obj.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    uv = me.uv_layers.new(name="UVMap"); rng = np.random.default_rng(1)
    for p in me.polygons:
        y, x = divmod(KEYS.index(s.m[p.index]), N); n = len(p.loop_indices)
        for j, l in enumerate(p.loop_indices): uv.data[l].uv = ((x + .5 + .3 * math.cos(2 * math.pi * j / n)) / N, (y + .5 + .3 * math.sin(2 * math.pi * j / n)) / N)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38)); mat = bpy.data.materials.new(name); mat.use_nodes = True; nt = mat.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); base, rm, nm = images(name)
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = base; nt.links.new(t.outputs[0], bsdf.inputs["Base Color"]); t = nt.nodes.new("ShaderNodeTexImage"); t.image = rm; sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(t.outputs[0], sep.inputs[0]); nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"]); nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = nm; nn = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(t.outputs[0], nn.inputs[1]); nt.links.new(nn.outputs[0], bsdf.inputs["Normal"]); me.materials.append(mat)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_image_format="AUTO"); me.calc_loop_triangles(); print("MODEL", name, len(me.loop_triangles), "triangles", [round(x, 3) for x in obj.dimensions])

if __name__ == "__main__":
    for name in sys.argv[1:] or ["round_glasses", "watch", "necklace", "hoop_earrings"]: write(name, globals()[name]())
