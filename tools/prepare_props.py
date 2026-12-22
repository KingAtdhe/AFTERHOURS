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
    "headphones": ("x", .185, None, .3), "backpack": ("z", .42, 0, .45)}
# The crown is kept as modelled; only the bare trunk below this share of the
# height is lengthened, so people and the camera fit underneath.
TRUNK = {"palm": (.20, 4.6)}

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

source, out = Path(sys.argv[1]), Path("client/assets/props")
out.mkdir(parents=True, exist_ok=True)
for name, (axis, metres, metal, rough) in PROPS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source / f"dec_{name}.glb"))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    obj.data.transform(obj.matrix_world); obj.parent = None; obj.matrix_world = Matrix()
    for other in [o for o in bpy.context.scene.objects if o is not obj]: bpy.data.objects.remove(other)
    removed = clean(obj)
    obj.data.transform(Matrix.Rotation(-np.pi / 2, 4, "Z"))
    co = np.array([v.co for v in obj.data.vertices]); lo, hi = co.min(0), co.max(0)
    k = metres / (hi - lo)["xyz".index(axis)]
    pivot = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    obj.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-pivot))
    if name in TRUNK:
        share, longer = TRUNK[name]
        neck = share * max(v.co.z for v in obj.data.vertices)
        for v in obj.data.vertices:
            v.co.z = v.co.z * longer if v.co.z < neck else v.co.z + neck * (longer - 1)
    fix_material(obj, metal, rough)
    obj.name = obj.data.name = name
    bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), export_format="GLB", export_image_format="JPEG", export_jpeg_quality=90)
    print(name, "doubled faces removed", removed, "size", np.round((hi - lo) * k, 3))
