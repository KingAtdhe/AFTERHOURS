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
# Games (client/play).
PROPS |= {"training_glove": ("z", .27, 0, .5), "bar_table": ("z", 1.04, None, .35), "trophy": ("z", .42, .30, .28), "treasure_chest": ("x", .56, None, .4), "fish_bucket": ("z", .34, None, .4), "peony": ("z", .40, 0, .5)}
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
TURN = {"record_console": -90, "snow_bench": -90, "fair_bench": -90, "swan_boat": 90, "sleigh": 90, "carousel_horse": 90, "duck": -90, "sled": 90, "telescope": -90, "bathtub": 90, "gaming_chair": 90, "ball_chair": 90}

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

# ---- furniture for homes (block 3) ------------------------------------------
PROPS |= {
    "chesterfield": ("x", 2.35, None, .45), "peacock_chair": ("z", 1.42, 0, .7), "piano": ("x", 1.42, None, .3), "bathtub": ("x", 1.72, None, .28),
    "gaming_desk": ("x", 1.6, None, .4), "gaming_chair": ("z", 1.3, None, .5), "fridge": ("z", 1.82, None, .25), "stove": ("x", 1.0, None, .3),
    "ladder_shelf": ("z", 2.0, None, .5), "washstand": ("x", 1.1, None, .3), "shell_chair": ("x", .94, 0, .6), "fireplace": ("x", 1.5, 0, .6), "glam_bed": ("x", 1.9, 0, .6),
    "snow_fir": ("z", 6.5, 0, .7), "xmas_tree": ("z", 2.1, None, .35), "orange_sofa": ("x", 2.4, 0, .75), "drum_kit": ("x", 1.6, None, .3), "ball_chair": ("x", 1.0, 0, .3), "sleeping_dog": ("x", .62, 0, .8), "sleeping_cat": ("x", .42, 0, .8), "egg_chair": ("z", 1.95, 0, .6), "hammock": ("x", 2.6, 0, .7), "guitar": ("z", 1.12, None, .3), "monstera": ("z", 1.28, 0, .5), "bonsai": ("z", .46, 0, .6)}
# ---- new places (round four): winter village, funfair, park. These arrive as finished low-poly meshes.
PROPS |= {
    "chalet_a": ("z", 7.6, 0, .55), "chalet_b": ("x", 10.2, 0, .55), "town_tree": ("z", 8.6, 0, .5), "clock_tower": ("z", 11.5, 0, .5),
    "winter_stall": ("x", 2.9, 0, .5), "sleigh": ("y", 2.35, 0, .35), "snowman": ("z", 1.75, 0, .6), "village_lamp": ("z", 3.15, 0, .4),
    "snow_bench": ("x", 1.75, 0, .6), "light_deer": ("z", 1.95, 0, .6), "gift_pile": ("x", 1.25, 0, .4), "telescope": ("z", 1.55, None, .3),
    "sled": ("y", 1.35, 0, .5), "firewood": ("x", 1.7, 0, .6),
    "wheel_cabin": ("z", 2.3, 0, .45), "carousel_horse": ("y", 1.55, 0, .35), "carousel_top": ("x", 7.6, None, .35), "ticket_booth": ("z", 3.3, 0, .4),
    "popcorn_cart": ("z", 2.3, None, .35), "prize_stall": ("x", 3.4, 0, .45), "moon_seat": ("x", 3.0, 0, .4), "fair_lamp": ("z", 3.5, 0, .4), "fair_bench": ("x", 1.7, 0, .45), "candy_stall": ("x", 3.2, 0, .45),
    "swan_boat": ("y", 2.6, 0, .4), "balloons": ("z", 2.6, 0, .3), "fish_gear": ("x", 1.5, 0, .55), "lighthouse": ("z", 13, 0, .6), "plush_bear": ("z", 1.5, 0, .85),
    "pavilion": ("x", 5.4, 0, .5), "willow": ("z", 7.2, 0, .7), "park_oak": ("z", 7.4, 0, .75), "blossom_tree": ("z", 5.2, 0, .7), "rowing_boat": ("y", 3.3, 0, .45),
    "picnic_set": ("x", .95, 0, .4), "flower_bed": ("x", 1.9, 0, .65), "duck": ("y", .52, 0, .5), "running_dog": ("y", .92, 0, .75), "spar_dummy": ("z", 1.75, 0, .5),
    "punch_bag": ("z", 2.2, None, .4), "water_lilies": ("x", 1.7, 0, .45), "reeds": ("z", 1.5, 0, .65), "rose_arch": ("z", 2.7, 0, .55), "swan": ("y", 1.15, 0, .5),
    "park_figure": ("z", 2.6, None, .35), "park_kiosk": ("z", 3.3, 0, .5),
    "ice_foxes": ("z", 2.2, 0, .18), "winter_arch": ("z", 3.6, 0, .5), "punch_cart": ("z", 2.2, 0, .5),
    "giant_fern": ("z", 3.4, 0, .6), "glow_shrooms": ("z", 1.1, 0, .45), "bell_flower": ("z", 2.3, 0, .45), "lily_throne": ("x", 2.4, 0, .5), "moss_rocks": ("x", 1.8, 0, .85),
    "lantern_vine": ("z", 2.6, 0, .5), "high_striker": ("z", 3.6, 0, .4), "teacup": ("x", 1.95, 0, .3), "claw_machine": ("z", 2.0, 0, .35), "husky": ("z", .82, 0, .8),
    "winter_table": ("x", 1.9, 0, .5), "chess_table": ("x", .95, 0, .55), "park_bicycle": ("y", 1.75, 0, .4), "moon_owl": ("z", .72, 0, .8)}
# Lamps, windows and fairy lights painted on a model really shine: the picture parts that are
# this bright and this warm go into a second picture, which the places turn up at dusk.
SHINE = {"chalet_a": (.72, .22), "chalet_b": (.72, .22), "town_tree": (.80, .30), "clock_tower": (.72, .25), "village_lamp": (.72, .22), "light_deer": (.86, .30), "fair_lamp": (.86, .30), "lighthouse": (.86, .35), "winter_arch": (.84, .32), "punch_cart": (.9, .4), "winter_table": (.93, .45), "lantern_vine": (.86, .35), "glow_shrooms": (0, 0), "bell_flower": (0, 0)}
# ---- round four --------------------------------------------------------------
PROPS |= {"nordic_sofa": ("x", 1.62, 0, .6), "wood_stove": ("z", 2.25, 0, .5), "buffet": ("x", 1.85, 0, .35), "raised_bed": ("x", 1.5, 0, .75), "garden_bench": ("x", 1.36, 0, .55), "easel": ("z", 1.78, 0, .5), "dinner_two": ("z", .95, 0, .3),
    "treadmill": ("y", 1.62, 0, .4), "aquascape": ("x", 1.16, 0, .6), "apple_tree": ("z", 4.6, 0, .75), "tomato": ("z", .62, 0, .5), "sunflower": ("z", .95, 0, .6), "strawberry": ("x", .34, 0, .5), "pumpkin": ("x", .44, 0, .5),
    "sewing_table": ("x", .98, None, .4), "workbench": ("x", 1.5, None, .45), "dumbbell_rack": ("x", 1.1, None, .4), "punching_bag": ("z", 2.30, 0, .45), "yoga_set": ("y", 1.72, 0, .8),
    "terrarium": ("x", .42, 0, .3), "fiddle_leaf": ("z", 1.75, 0, .45), "cactus_trio": ("z", .36, 0, .6), "orchid": ("z", .52, 0, .45), "champagne": ("z", .36, .45, .30), "roses": ("z", .42, 0, .5),
    "candelabra": ("z", .46, .4, .32), "barbecue": ("z", 1.12, None, .4), "bird_bath": ("z", .92, 0, .7), "potting_bench": ("x", 1.62, 0, .7), "reindeer": ("z", 1.25, 0, .7), "rocking_chair": ("x", .66, 0, .5), "wreath": ("z", .62, 0, .7), "party_cake": ("z", .30, 0, .5), "gramophone": ("z", .58, .4, .32)}
TURN |= {"buffet": 90, "raised_bed": 90, "barbecue": -90, "rocking_chair": -90}
DEPTH |= {"aquascape": .62, "terrarium": .95}
# Invented lettering and emblems go: boxes (x0, x1, y0, y1, z0, z1) in finished metres, y < 0 is the front.
PLAIN = {"piano": ((-.30, .30, -1, .30, .02, .14),)}
# Woven panels with holes get a sheet between their two faces, seen from these sides.
FILL = {"peacock_chair": ("front", "side"), "egg_chair": ("front", "side")}

def picture_of(obj, socket="Base Color"):
    node = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs[socket].links[0].from_node
    while node.type != "TEX_IMAGE": node = next(l.from_node for i in node.inputs for l in i.links)
    return node.image

def plain(obj, boxes):
    """Every face inside a box takes the usual colour of that area; the relief goes flat with it."""
    from PIL import Image, ImageDraw
    me = obj.data; me.calc_loop_triangles(); uv = np.array([d.uv for d in me.uv_layers.active.data]); co = np.array([v.co for v in me.vertices]); f = np.array([t.vertices for t in me.loop_triangles]); lp = np.array([t.loops for t in me.loop_triangles]); mid = co[f].mean(1)
    for x0, x1, y0, y1, z0, z1, *hue in boxes:
        on = (mid > (x0, y0, z0)).all(1) & (mid < (x1, y1, z1)).all(1); image = picture_of(obj); w, h = image.size; px = np.array(image.pixels[:], np.float32).reshape(h, w, 4); m = Image.new("L", (w, h)); d = ImageDraw.Draw(m)
        for t in uv[lp[on]] % 1: d.polygon([tuple(p) for p in t * (w, h)], fill=255, outline=255)
        m = np.asarray(m) > 0; main = np.array(hue[0]) if hue else np.median(px[m, :3], 0); near = np.linalg.norm(px[..., :3] - main, axis=-1) < .10; k = 23
        # A calm copy of the area's own shades, not a flat patch.
        soft = np.array(Image.fromarray((np.where((m & near)[..., None], px[..., :3], main) * 255).astype(np.uint8)).resize((w // k, h // k), Image.BOX).resize((w, h), Image.BICUBIC)) / 255
        px[m, :3] = soft[m]; image.pixels[:] = px.ravel(); image.update(); image.pack(); print("  plain", int(on.sum()), "faces", main.round(2))

def fill_panels(obj, sides):
    """A closed sheet halfway between the two faces of every woven panel."""
    from scipy import ndimage
    import trimesh
    me = obj.data; me.calc_loop_triangles(); uv = np.array([d.uv for d in me.uv_layers.active.data]); co = np.array([v.co for v in me.vertices]); f = np.array([t.vertices for t in me.loop_triangles]); lp = np.array([t.loops for t in me.loop_triangles]); m = trimesh.Trimesh(co, f, process=False)
    bm = bmesh.new(); bm.from_mesh(me); layer = bm.loops.layers.uv.active; step = .05 if obj.name.startswith("egg") or len(me.loop_triangles) > 4000 else .036
    for side in sides:
        a, b = (0, 1) if side == "front" else (1, 0); lo, hi = co.min(0) - .03, co.max(0) + .03; A, Z = np.arange(lo[a], hi[a], step), np.arange(lo[2], hi[2], step); g = np.stack(np.meshgrid(A, Z, indexing="ij"), -1).reshape(-1, 2)
        for half in ((0,) if side == "front" else (-1, 1)):  # the two arms are looked at one by one
            o = np.zeros((len(g), 3)); o[:, a], o[:, 2], o[:, b] = g[:, 0], g[:, 1], (hi[b] + 1 if half >= 0 else lo[b] - 1); ray = np.zeros(3); ray[b] = -1 if half >= 0 else 1
            hit, k, tri = m.ray.intersects_location(o, np.tile(ray, (len(o), 1)), multiple_hits=True); depth = np.full(len(g), np.nan); face = np.zeros(len(g), int); order = np.argsort(np.abs(hit[:, b] - o[k, b])); first = {}
            for i in order: first.setdefault(k[i], []).append(i)
            for r, i in first.items():
                d = hit[i, b]
                if half and abs(d[0]) < .12: continue
                back = d[1] if len(d) > 1 and abs(d[1] - d[0]) < .10 else d[0] + ray[b] * .012; depth[r] = (d[0] + back) / 2; face[r] = tri[i[0]]
            D = depth.reshape(len(A), len(Z)); have = ~np.isnan(D); closed = ndimage.binary_erosion(ndimage.binary_closing(have, np.ones((3, 3)), iterations=5), np.ones((3, 3)), iterations=1); near = ndimage.distance_transform_edt(~have, return_indices=True)[1]; D = ndimage.median_filter(D[tuple(near)], 5); F = face.reshape(D.shape)[tuple(near)]; made = {}; n = 0
            def corner(i, j):
                if (i, j) not in made: c = [0, 0, 0]; c[a], c[2], c[b] = A[i], Z[j], D[i, j]; made[i, j] = bm.verts.new(c)
                return made[i, j]
            for i in range(len(A) - 1):
                for j in range(len(Z) - 1):
                    q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; d = [D[c] for c in q]
                    if not all(closed[c] for c in q) or max(d) - min(d) > .05 or Z[j] < .5: continue
                    for turn in (1, -1):
                        face_ = bm.faces.new([corner(*c) if turn > 0 else bm.verts.new(corner(*c).co) for c in q[::turn]]); t = uv[lp[F[i, j]]]
                        for l, w in zip(face_.loops, t[[0, 1, 2, 2]]): l[layer].uv = w
                        face_.smooth = True; n += 1
            print("  sheet", side, half, n)
    bm.to_mesh(me); bm.free(); me.update()
    if me.attributes.get("custom_normal"): me.attributes.remove(me.attributes["custom_normal"])

def tube(obj, points, radius, like, n=8):
    """A round pipe through these points, coloured like the model at the place `like`."""
    me = obj.data; uv = me.uv_layers.active.data; spot = min(me.polygons, key=lambda p: (Vector(p.center) - Vector(like)).length); t = np.mean([uv[l].uv for l in spot.loop_indices], 0)
    bm = bmesh.new(); bm.from_mesh(me); layer = bm.loops.layers.uv.active; P = [Vector(p) for p in points]; rings = []
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); s = d.orthogonal().normalized(); u = d.cross(s); rings.append([bm.verts.new(p + radius * (s * np.cos(a) + u * np.sin(a))) for a in np.arange(n) * 2 * np.pi / n])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])); f.smooth = True
            for l in f.loops: l[layer].uv = t
    bm.to_mesh(me); bm.free(); me.update()

def star(obj):
    """The generated star was a bent plate: a real five-pointed one takes its place."""
    me = obj.data; bm = bmesh.new(); bm.from_mesh(me); layer = bm.loops.layers.uv.active; top = max(v.co.z for v in bm.verts); image = picture_of(obj); w, h = image.size; px = np.array(image.pixels[:], np.float32).reshape(h, w, 4)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > top * .925], context="FACES"); z = top * .955
    # One quiet corner of the picture becomes gold for it.
    cells = [(px[y:y + 16, x:x + 16, 3].min(), -px[y:y + 16, x:x + 16, :3].sum(), x, y) for y in range(0, h - 16, 16) for x in range(0, w - 16, 16)]; used = {(int(l[layer].uv[0] % 1 * w) // 16, int(l[layer].uv[1] % 1 * h) // 16) for f in bm.faces for l in f.loops}; free = [c for c in cells if (c[2] // 16, c[3] // 16) not in used]; x, y = max(free)[2:] if free else (0, 0); px[y:y + 16, x:x + 16, :3] = (.98, .72, .26); image.pixels[:] = px.ravel(); image.update(); image.pack(); t = ((x + 8) / w, (y + 8) / h)
    ring = [bm.verts.new((r * np.sin(a), 0, z + r * np.cos(a))) for a, r in ((k * np.pi / 5, .105 if k % 2 == 0 else .045) for k in range(10))]
    for s in (-1, 1):
        c = bm.verts.new((0, s * .028, z))
        for k in range(10):
            f = bm.faces.new((c, ring[k], ring[(k + 1) % 10])[::-s])
            for l in f.loops: l[layer].uv = t
    bm.to_mesh(me); bm.free(); me.update()
    if me.attributes.get("custom_normal"): me.attributes.remove(me.attributes["custom_normal"])

# Lowered or raised without changing the width.
HIGH = {"orange_sofa": .66}

def round_rug(obj, radius):
    """The generated rug was torn at the edge: a clean round one takes its place."""
    me = obj.data; bm = bmesh.new(); bm.from_mesh(me); layer = bm.loops.layers.uv.active; flat = [f for f in bm.faces if max(v.co.z for v in f.verts) < .055 and abs(f.normal.z) > .8]; big = max(flat, key=lambda f: f.calc_area()); t = big.loops[0][layer].uv.copy(); c = sum((f.calc_center_median() * f.calc_area() for f in flat), Vector()) / sum(f.calc_area() for f in flat); bmesh.ops.delete(bm, geom=flat, context="FACES"); rings = []
    for r, z in ((radius, 0), (radius, .010), (radius - .012, .014)): rings.append([bm.verts.new((r * np.cos(a), r * np.sin(a), z)) for a in np.arange(40) * np.pi / 20])
    new = [bm.faces.new((a[k], a[(k + 1) % 40], b[(k + 1) % 40], b[k])) for a, b in zip(rings, rings[1:]) for k in range(40)] + [bm.faces.new(rings[-1])]
    for f in new:
        for l in f.loops: l[layer].uv = t
    bmesh.ops.triangulate(bm, faces=[new[-1]]); bm.to_mesh(me); bm.free(); me.update(); print("  rug", len(flat))
    if me.attributes.get("custom_normal"): me.attributes.remove(me.attributes["custom_normal"])

def mahogany(obj):
    """Sides and back of the guitar arrived blue: the same light and dark in red-brown wood."""
    image = picture_of(obj); w, h = image.size; px = np.array(image.pixels[:], np.float32).reshape(h, w, 4); blue = px[..., 2] - px[..., 0]; k = np.clip((blue + .10) / .12, 0, 1)[..., None]; light = px[..., :3].max(-1, keepdims=True); yy, xx = np.mgrid[0:h, 0:w]; grain = .9 + .1 * np.sin(xx * .55 + 2.2 * np.sin(yy * .021) + np.sin(yy * .007) * 5)[..., None]
    px[..., :3] = px[..., :3] * (1 - k) + np.array([.42, .19, .10]) * (.62 + .45 * light) * grain * k; image.pixels[:] = px.ravel(); image.update(); image.pack()

# Plants that glow in colours of their own: which picture parts, and how strongly.
GLOW = {"glow_shrooms": (lambda p: (p[..., 2] > .72) & (p[..., 1] > .6) & (p[..., 0] < .62), .75), "bell_flower": (lambda p: (p[..., 0] > .55) & (p[..., 0] - p[..., 1] > .12) & ((p[..., 2] > .45) | (p[..., 1] > .45)), .70)}
def shine(obj, name, bright, warm):
    """A small emission picture of the warm bright spots in the colour picture."""
    from PIL import Image, ImageFilter
    image = picture_of(obj); w, h = image.size; px = np.array(image.pixels[:], np.float32).reshape(h, w, 4)[..., :3]
    lit = GLOW[name][0](px) if name in GLOW else (px[..., 0] > bright) & (px[..., 0] - px[..., 2] > warm) & (px[..., 1] > px[..., 0] * .55); side = 512
    if name not in ("light_deer",) and name not in GLOW:  # pure yellow panes become lamplight
        value = px.max(-1, keepdims=True); full = np.array(image.pixels[:], np.float32).reshape(h, w, 4); full[..., :3] = np.where(lit[..., None], value * np.array((1., .80, .50)), px); px = full[..., :3]; image.pixels[:] = full.ravel(); image.update(); image.pack()
    glow = Image.fromarray((np.where(lit[..., None], px * (GLOW[name][1] if name in GLOW else 1), 0) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).resize((side, side), Image.LANCZOS)
    out = bpy.data.images.new(obj.name + "_glow", side, side); data = np.ones((side, side, 4), np.float32); data[..., :3] = np.asarray(glow) / 255; out.pixels[:] = data.ravel(); out.update(); out.pack()
    nodes = obj.data.materials[0].node_tree; node = nodes.nodes.new("ShaderNodeTexImage"); node.image = out; bsdf = next(n for n in nodes.nodes if n.type == "BSDF_PRINCIPLED")
    nodes.links.new(node.outputs["Color"], bsdf.inputs["Emission Color"]); bsdf.inputs["Emission Strength"].default_value = 1.0; print("  shines", round(float(lit.mean()) * 100, 1), "% of the picture")

# Holes in a snowy roof get a drift of snow on top: middle, size, degrees of the slope.
DRIFT = {"chalet_b": (((-2.25, -1.0, 5.93), (1.9, 1.15, .40), 33),)}
def drift(obj, places):
    me = obj.data; uv = np.array([d.uv for d in me.uv_layers.active.data]); bm = bmesh.new(); bm.from_mesh(me); layer = bm.loops.layers.uv.active
    for c, size, slope in places:
        like = min((p for p in me.polygons if p.normal.z > .6 and (Vector(p.center) - Vector(c)).length > .9), key=lambda p: (Vector(p.center) - Vector(c)).length); t = uv[like.loop_start]
        turn = Matrix.Translation(c) @ Matrix.Rotation(np.radians(slope), 4, "X") @ Matrix.Diagonal((*size, 1)); new = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=.5)["verts"]
        for v in new: v.co = turn @ v.co
        for face in {f for v in new for f in v.link_faces}:
            face.smooth = True
            for l in face.loops: l[layer].uv = t
    bm.to_mesh(me); bm.free(); me.update()

# Loose bits the generator left beside a model: everything with its middle in this box goes.
LOOSE = {"punch_cart": (.72, 9, -9, 9, -1, 1.0)}
def drop_loose(obj, box):
    bm = bmesh.new(); bm.from_mesh(obj.data); at = {}; near = {}
    for v in bm.verts: near.setdefault(tuple(round(c, 3) for c in v.co), []).append(v)
    root = {v: v for v in bm.verts}
    def find(v):
        while root[v] is not v: root[v] = root[root[v]]; v = root[v]
        return v
    for group in near.values():
        for v in group[1:]: root[find(v)] = find(group[0])
    for e in bm.edges: root[find(e.verts[0])] = find(e.verts[1])
    for f in bm.faces: at.setdefault(find(f.verts[0]), []).append(f)
    x0, x1, y0, y1, z0, z1 = box; gone = []
    for faces in at.values():
        c = sum((f.calc_center_median() for f in faces), Vector()) / len(faces)
        if x0 < c.x < x1 and y0 < c.y < y1 and z0 < c.z < z1 and len(faces) < len(bm.faces) / 4: gone += faces
    bmesh.ops.delete(bm, geom=gone, context="FACES"); bm.to_mesh(obj.data); bm.free(); obj.data.update(); co = np.array([v.co for v in obj.data.vertices]); mid = (co.min(0) + co.max(0)) / 2
    obj.data.transform(Matrix.Translation((-mid[0], -mid[1], 0))); print("  plain: dropped", len(gone), "loose faces")

# The petals in front of the seat go, so that there is room for legs: faces wholly in this box.
OPEN = {"lily_throne": (-.80, .80, -9, -.50, .13, 9)}
def open_front(obj, box):
    x0, x1, y0, y1, z0, z1 = box; bm = bmesh.new(); bm.from_mesh(obj.data)
    gone = [f for f in bm.faces if all(x0 < v.co.x < x1 and y0 < v.co.y < y1 and z0 < v.co.z < z1 for v in f.verts) and not (f.normal.z > .85 and f.calc_center_median().z < .27)]
    bmesh.ops.delete(bm, geom=gone, context="FACES"); bm.to_mesh(obj.data); bm.free(); obj.data.update(); print("  plain: opened", len(gone), "faces")

def finish_places(name, obj):
    if name in OPEN: open_front(obj, OPEN[name])
    if name in LOOSE: drop_loose(obj, LOOSE[name])
    if name in DRIFT and "--gaps" not in sys.argv: drift(obj, DRIFT[name])
    if name in SHINE: shine(obj, name, *SHINE[name])

def no_pot(obj):
    """The plant came in a white pot nobody asked for: its pale grey faces go, what is left stands on its lowest leaves."""
    image = picture_of(obj); w, h = image.size; px = np.array(image.pixels[:], np.float32).reshape(h, w, 4)
    bm = bmesh.new(); bm.from_mesh(obj.data); layer = bm.loops.layers.uv.active; drop = []
    for f in bm.faces:
        u = np.mean([l[layer].uv for l in f.loops], 0) % 1; c = px[int(u[1] * h) % h, int(u[0] * w) % w, :3]
        if c.max() - c.min() < .22 and c.max() > .3: drop.append(f)
    bmesh.ops.delete(bm, geom=drop, context="FACES"); print("  pot", len(drop), "faces"); z = sorted(v.co.z for v in bm.verts)[len(bm.verts) // 12]
    for v in bm.verts: v.co.z -= z
    bm.to_mesh(obj.data); bm.free()

def greener(obj):
    """Leaves that came almost black turn green again; veins and shade stay, trunk and pot too."""
    from PIL import Image, ImageDraw
    me = obj.data; image = picture_of(obj); w, h = image.size; m = Image.new("L", (w, h)); d = ImageDraw.Draw(m); layer = me.uv_layers.active.data
    for f in me.polygons:
        c = f.center
        if c.z > .40 * max(v.co.z for v in me.vertices) and max(abs(c.x), abs(c.y)) > .05: d.polygon([(layer[i].uv[0] * w, layer[i].uv[1] * h) for i in f.loop_indices], fill=255, outline=255)
    px = np.array(image.pixels[:], np.float32).reshape(h, w, 4); c = px[..., :3]; light = c.mean(-1, keepdims=True); k = np.clip((.62 - light) / .15, 0, 1) * (np.asarray(m)[..., None] > 0)
    px[..., :3] = np.clip(c * (1 - k) + np.array([.80, 1.20, .50]) * (light * 1.15 + .03) * k, 0, 1); image.pixels[:] = px.ravel(); image.update(); image.pack()

# Share of the triangles that stays, for dense little things.
FEWER = {"roses": .62, "aquascape": .62}

def finish_furniture(name, obj):
    finish_places(name, obj)
    if name in FEWER:
        fewer = obj.modifiers.new("fewer", "DECIMATE"); fewer.ratio = FEWER[name]
        bpy.context.view_layer.objects.active = obj; bpy.ops.object.modifier_apply(modifier="fewer")
    if name == "strawberry": no_pot(obj)
    if name == "fiddle_leaf": greener(obj)
    if name == "wreath":  # a wall piece: its middle, and the back on the wall
        co = np.array([v.co for v in obj.data.vertices]); obj.data.transform(Matrix.Translation((0, -np.percentile(co[:, 1], 96), -co[:, 2].max() / 2)))
    if name == "punching_bag":  # it stands on its foot: the chain that hangs from nothing goes
        bm = bmesh.new(); bm.from_mesh(obj.data); top = max(v.co.z for v in bm.verts); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > .765 * top], context="VERTS"); bm.to_mesh(obj.data); bm.free()
    if name == "guitar": mahogany(obj)
    if name in HIGH: obj.data.transform(Matrix.Diagonal((1, 1, HIGH[name], 1)))
    if name == "drum_kit": round_rug(obj, .74)
    if name == "xmas_tree": star(obj)
    if name in PLAIN: plain(obj, PLAIN[name])
    if name in FILL: fill_panels(obj, FILL[name])
    if name == "bathtub":  # the tap arrived without its foot
        co = np.array([v.co for v in obj.data.vertices]); pole = co[(co[:, 2] < co[:, 2].max() - .06) & (co[:, 2] > .72 * co[:, 2].max())]; x, y = np.median(pole[:, 0]), np.median(pole[:, 1]); tube(obj, [(x, y, .0), (x, y, .72 * co[:, 2].max())], .016, (x, y, .85 * co[:, 2].max())); print("  tap at", x.round(3), y.round(3))

def main(source, out, only):
    out.mkdir(parents=True, exist_ok=True)
    for name, (axis, metres, metal, rough) in PROPS.items():
        if not (source / f"dec_{name}.glb").exists() or only and name not in only: continue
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
        finish_furniture(name, obj)
        obj.name = obj.data.name = name
        bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90)
        print(name, "doubled faces removed", removed, "size", np.round((hi - lo) * k, 3))

if __name__ == "__main__": main(Path(sys.argv[1]), Path("client/assets/props"), sys.argv[2:])
