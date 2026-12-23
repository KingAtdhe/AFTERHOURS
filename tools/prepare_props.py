#!/usr/bin/env python3
"""Clean decoded Tripo phone models and write game props at real size.

Needs Blender's Python module (pip install bpy) and decoded GLBs, see
tools/tripo-assets/README.md. Usage: python tools/prepare_props.py <decoded dir>
Keeps shape and UVs: removes doubled faces, sets metres,
puts the pivot at the bottom centre and corrects wrong metal/roughness values.
"""
import sys
from pathlib import Path
import bpy  # must load before bmesh
import bmesh
import numpy as np
from mathutils import Matrix, Vector

# name: (axis, metres on that axis, metal override, minimum roughness)
# Models arrive facing +X; they leave facing glTF +Z, so x is width and y depth.
PROPS = {
    "cafe_chair": ("z", .84, None, .35), "cafe_table": ("z", .75, None, .22),
    "dj_console": ("x", 1.55, None, .3), "mannequin": ("z", 1.78, 0, .3),
    "palm": ("x", 3.6, 0, .55), "shrub": ("x", 1.75, 0, .5),
    "sunglasses": ("x", .150, 0, None), "cap": ("y", .275, 0, .7),
    "headphones": ("x", .185, None, .3), "backpack": ("z", .42, 0, .45),
    "coffee_machine": ("x", .66, .25, .34), "bar_counter": ("x", 4.1, 0, .4),
    "food_cart": ("z", 2.3, None, .45), "scooter": ("y", 1.85, None, .3),
    "fountain": ("x", 3.1, 0, .75), "arcade_machine": ("z", 1.82, None, .35),
    "bed_platform": ("x", 2.08, 0, .5), "armchair": ("x", .88, 0, .5), "loveseat": ("x", 1.7, None, .35), "bookshelf": ("z", 2.0, None, .4),
    "record_console": ("x", 2.0, 0, .35), "paradise": ("z", 1.5, 0, .4), "vanity": ("x", 1.05, None, .3), "dining_chair": ("z", .84, 0, .45),
    "sun_lounger": ("y", 2.0, 0, .55), "motor_boat": ("y", 5.2, None, .25),
    "terrace_sofa": ("x", 1.9, None, .5), "back_bar": ("x", 3.0, None, .25),
    "clothes_rail": ("x", 1.6, None, .5)}
PROPS |= {"beanie": ("y", .262, 0, .8), "crossbody_bag": ("x", .205, None, .34), "bucket_hat": ("x", .330, 0, .8), "shield_sunglasses": ("x", .150, None, .12)}
PROPS |= {"sun_hat": ("x", .400, 0, .8), "fedora": ("x", .300, 0, .85), "beret": ("x", .265, 0, .85), "moon_bag": ("x", .27, None, .4)}
# Degrees to bring a model that arrived leaning back upright.
LEAN = {"bucket_hat": 29}
# One-colour knits whose generated texture has baked black streaks: nothing
# darker than this share of the usual brightness.
LIFT = {"beanie": .84}
# Squeezed front to back to fit where it stands.
DEPTH = {"bar_counter": .62, "back_bar": .5, "clothes_rail": .7}
# The crown is kept as modelled; only the bare trunk below this share of the
# height is lengthened, so people and the camera fit underneath.
TRUNK = {"palm": (.20, 4.6)}
# Extra turn in degrees for models that did not arrive facing +X.
TURN = {"record_console": -90}

def clean(obj):
    bm = bmesh.new(); bm.from_mesh(obj.data)
    seen, doubled = set(), []
    for face in bm.faces:
        key = tuple(sorted(tuple(round(c, 5) for c in v.co) for v in face.verts))
        if key in seen: doubled.append(face)
        seen.add(key)
    bmesh.ops.delete(bm, geom=doubled, context="FACES")
    bm.to_mesh(obj.data); bm.free()
    return len(doubled)

def repair_rails(obj):
    """Low-poly step tied the seat rails to one foot: bring those corners back up the leg."""
    bm = bmesh.new(); bm.from_mesh(obj.data); uv = bm.loops.layers.uv.active; fixed = []
    for f in list(bm.faces):
        low = [l for l in f.loops if l.vert.co.z < .06]; high = [l for l in f.loops if l.vert.co.z > .34]
        if low and high and max((a.vert.co.xy - b.vert.co.xy).length for a in low for b in high) > .15:
            verts, uvs = [], []; near = min(high, key=lambda b: (b.vert.co.xy - low[0].vert.co.xy).length)
            for l in f.loops:
                up = l in low; c = l.vert.co
                verts.append(bm.verts.new((c.x * .86, c.y * .83, .405)) if up else l.vert)
                uvs.append((near if up else l)[uv].uv.copy())
            fixed.append((verts, uvs, f.material_index, f))
    for verts, uvs, mat, old in fixed:
        bm.faces.remove(old); new = bm.faces.new(verts); new.material_index = mat; new.smooth = True
        for l, c in zip(new.loops, uvs): l[uv].uv = c
    # The right half is sound: mirror it, so both back legs are whole.
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(1, 0, 0), clear_inner=True)
    copy = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])["geom"]
    for v in (g for g in copy if isinstance(g, bmesh.types.BMVert)): v.co.x *= -1
    bmesh.ops.reverse_faces(bm, faces=[g for g in copy if isinstance(g, bmesh.types.BMFace)])
    bm.to_mesh(obj.data); bm.free()
    if obj.data.attributes.get("custom_normal"): obj.data.attributes.remove(obj.data.attributes["custom_normal"])
    print("rails repaired", len(fixed))

def play_screen(obj):
    """Draw an original attract screen on the blank arcade display and let it glow."""
    import trimesh
    me = obj.data; me.calc_loop_triangles(); v = np.array([q.co for q in me.vertices]); f = np.array([t.vertices for t in me.loop_triangles]); lp = np.array([t.loops for t in me.loop_triangles])
    uvs = np.array([d.uv for d in me.uv_layers.active.data]); m = trimesh.Trimesh(v, f, process=False); w, h = np.ptp(v[:, 0]), v[:, 2].max()
    image = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_node
    while image.type != "TEX_IMAGE": image = next(l.from_node for i in image.inputs for l in i.links)
    tex = image.image; W, H = tex.size; px = np.array(tex.pixels[:], np.float32).reshape(H, W, 4); glow = np.zeros_like(px); glow[..., 3] = 1
    rng = np.random.default_rng(7); art = np.zeros((96, 112, 3)); yy, xx = np.mgrid[0:96, 0:112]
    art[..., 0], art[..., 1], art[..., 2] = .05 + .10 * yy / 96, .02, .14 + .12 * yy / 96
    d = np.hypot(xx - 56, yy - 44); sun = (d < 21) & ((yy % 5 > 1) | (yy < 40)); art[sun] = np.stack([np.full(sun.sum(), 1.), .35 + .5 * (62 - yy[sun]) / 40, np.full(sun.sum(), .45)], 1)
    for _ in range(46): art[rng.integers(2, 34), rng.integers(2, 110)] = (.9, .95, 1)
    road = yy > 62; art[road] = (.10, .02, .20); t = np.maximum(yy - 62, .1); art[road & (np.abs(((xx - 56) * 14 / t + 80) % 8) < .9)] = (.1, .9, .95); art[np.isin(yy, [62, 64, 67, 72, 79, 89])] = (.1, .9, .95)
    for y, row in enumerate(["..1111..", ".122221.", "11111111", "1.1111.1"]):
        for x, c in enumerate(row):
            if c != ".": art[80 + y * 3:83 + y * 3, 44 + x * 3:47 + x * 3] = (1, .25, .4) if c == "1" else (.6, .95, 1)
    def paint(x0, x1, z0, z1, draw, power, n=520):
        X, Z = np.meshgrid(np.linspace(x0, x1, n), np.linspace(z1, z0, n)); o = np.column_stack([X.ravel(), np.full(n * n, v[:, 1].min() - 1), Z.ravel()])
        loc, ray, tri = m.ray.intersects_location(o, np.tile([0, 1., 0], (n * n, 1)), multiple_hits=False)
        b = trimesh.triangles.points_to_barycentric(m.triangles[tri], loc); uv = (uvs[lp[tri]] * b[..., None]).sum(1); a = (uv[:, 0] % 1 * W).astype(int).clip(0, W - 1); c = (uv[:, 1] % 1 * H).astype(int).clip(0, H - 1)
        if draw is not None: px[c, a, :3] = draw[(ray // n * draw.shape[0] // n), (ray % n * draw.shape[1] // n)]
        glow[c, a, :3] = px[c, a, :3] * power
    paint(-.415 * w, .415 * w, .545 * h, .768 * h, art, 1.0); paint(-.45 * w, .45 * w, .895 * h, .968 * h, None, .9)
    tex.pixels[:] = px.ravel(); tex.update(); tex.pack()
    lit = bpy.data.images.new("arcade_glow", W, H); lit.pixels[:] = glow.ravel(); lit.update(); lit.pack()
    nodes = obj.data.materials[0].node_tree; node = nodes.nodes.new("ShaderNodeTexImage"); node.image = lit; bsdf = next(n for n in nodes.nodes if n.type == "BSDF_PRINCIPLED")
    nodes.links.new(node.outputs["Color"], bsdf.inputs["Emission Color"]); bsdf.inputs["Emission Strength"].default_value = 1.0

def fix_material(obj, metal, rough):
    for mat in obj.data.materials:
        nodes = mat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        link = bsdf.inputs["Roughness"].links[0].from_node
        image = next(l.from_node for i in link.inputs for l in i.links if l.from_node.type == "TEX_IMAGE").image
        px = np.array(image.pixels[:], np.float32).reshape(-1, 4)
        if metal is not None: px[:, 2] = metal
        if rough is not None: px[:, 1] = np.where(px[:, 1] > .02, np.clip(px[:, 1], rough, 1), px[:, 1])
        image.pixels[:] = px.ravel(); image.update(); image.pack()

def lift_dark(obj, floor):
    nodes = obj.data.materials[0].node_tree.nodes; node = next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_node
    while node.type != "TEX_IMAGE": node = next(l.from_node for i in node.inputs for l in i.links)
    px = np.array(node.image.pixels[:], np.float32).reshape(-1, 4); light = px[:, :3].mean(1); on = light > .02; mid = np.median(px[on, :3], 0); share = light / mid.mean(); low = share < floor + .15
    soft = floor + .15 * np.clip(share / (floor + .15), 0, 1); px[low, :3] = mid * soft[low, None]; node.image.pixels[:] = px.ravel(); node.image.update(); node.image.pack()

def level_beret(obj):
    """A second band had arrived below the beret; it goes, and the opening comes nearly level."""
    me = obj.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v.co.z for v in f.verts) < .195], context="FACES"); bm.to_mesh(me); bm.free()
    node = next(n for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.colorspace_settings.name == "sRGB"); w, h = node.image.size; px = np.array(node.image.pixels[:], np.float32).reshape(h, w, 4); uv = me.uv_layers.active.data; rim = []
    for p in me.polygons:
        t = np.mean([uv[l].uv for l in p.loop_indices], 0) % 1; c = px[min(int(t[1] * h), h - 1), min(int(t[0] * w), w - 1)]
        if c[0] < .30 and abs(c[0] - c[2]) < .10: rim.append(tuple(p.center))
    rim = np.array(rim); n = np.linalg.svd(rim - rim.mean(0))[2][2]; n = n * np.sign(n[2]); turn = Vector(n).rotation_difference(Vector((0, 0, 1))); me.transform(turn.to_matrix().to_4x4()); print("rim", len(rim), "leaned", round(float(np.degrees(turn.angle)), 1))

def turn_hat(obj):
    """The straw hat arrived with its crown hanging below the brim and the ribbon on
    top: the crown goes up, the ribbon to its foot, the open collar away."""
    me = obj.data; co = np.array([v.co for v in me.vertices]); co[:, 2] = co[:, 2].max() + co[:, 2].min() - co[:, 2]; r = np.hypot(co[:, 0], co[:, 1]); brim = np.median(co[r > .85 * r.max(), 2])
    node = next(n for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.colorspace_settings.name == "sRGB"); w, h = node.image.size; px = np.array(node.image.pixels[:], np.float32).reshape(h, w, 4); uv = me.uv_layers.active.data; bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); drop = []; navy = []
    for p in me.polygons:
        t = np.mean([uv[l].uv for l in p.loop_indices], 0) % 1; c = px[min(int(t[1] * h), h - 1), min(int(t[0] * w), w - 1)]; z = co[list(p.vertices), 2].mean()
        if c[2] > c[0] + .02: navy.append(t); drop.append(bm.faces[p.index])
        elif z < brim - .012 and np.hypot(*co[list(p.vertices), :2].mean(0)) < .30: drop.append(bm.faces[p.index])
    co[(r < .30) & (co[:, 2] < brim), 2] = brim
    for v in bm.verts: v.co = co[v.index]
    bmesh.ops.delete(bm, geom=drop, context="FACES"); layer = bm.loops.layers.uv.active; n = 48; at = np.median(navy, 0); rows = []
    for up, out in ((-.006, .010), (.012, .014), (.050, .012), (.066, .004), (.066, -.02)):  # a new ribbon round the foot of the crown
        ring = []
        for k in range(n):
            a = 2 * np.pi * k / n; near = np.abs(co[:, 2] - brim - max(up, .02)) < .02; near &= (r < .30) & (np.abs(np.angle(np.exp(1j * (np.arctan2(co[:, 1], co[:, 0]) - a)))) < .35); d = (np.percentile(r[near], 80) if near.any() else .22) + out; ring.append(bm.verts.new((d * np.cos(a), d * np.sin(a), brim + up)))
        rows.append(ring)
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])); f.smooth = True
            for l in f.loops: l[layer].uv = at
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.update(); print("old ribbon and collar", len(drop))

source, out = Path(sys.argv[1]), Path("client/assets/props")
out.mkdir(parents=True, exist_ok=True)
for name, (axis, metres, metal, rough) in PROPS.items():
    if not (source / f"dec_{name}.glb").exists(): continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source / f"dec_{name}.glb"))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    obj.data.transform(obj.matrix_world); obj.parent = None; obj.matrix_world = Matrix()
    for other in [o for o in bpy.context.scene.objects if o is not obj]: bpy.data.objects.remove(other)
    if name == "sun_hat": turn_hat(obj)
    if name == "beret": level_beret(obj)
    removed = clean(obj)
    obj.data.transform(Matrix.Rotation(-np.pi / 2 + np.radians(TURN.get(name, 0)), 4, "Z"))
    if name in LEAN: obj.data.transform(Matrix.Rotation(np.radians(LEAN[name]), 4, "X"))
    co = np.array([v.co for v in obj.data.vertices]); lo, hi = co.min(0), co.max(0)
    k = metres / (hi - lo)["xyz".index(axis)]
    pivot = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    obj.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-pivot))
    if name in DEPTH: obj.data.transform(Matrix.Diagonal((1, DEPTH[name], 1, 1)))
    if name in TRUNK:
        share, longer = TRUNK[name]
        neck = share * max(v.co.z for v in obj.data.vertices)
        for v in obj.data.vertices:
            v.co.z = v.co.z * longer if v.co.z < neck else v.co.z + neck * (longer - 1)
    if name in LIFT: lift_dark(obj, LIFT[name])
    fix_material(obj, metal, rough)
    if name == "arcade_machine": play_screen(obj)
    if name == "dining_chair": repair_rails(obj)
    obj.name = obj.data.name = name
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90)
    print(name, "doubled faces removed", removed, "size", np.round((hi - lo) * k, 3))
