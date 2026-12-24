#!/usr/bin/env python3
"""Coarse copies of plants for hedges and distant woods, where dozens stand together.

python tools/far_props.py     then import the project in Godot
Each copy <name>_far.glb keeps the look of its original and shows the same picture
files, so it adds only its few triangles to the size of the game.
"""
import json, sys
from pathlib import Path
import bpy
sys.path.insert(0, str(Path(__file__).parent)); from optimise_assets import read, write
PROPS = Path(__file__).resolve().parent.parent / "client/assets/props"
FAR = {"shrub": 760, "park_oak": 900, "blossom_tree": 800}

for name, wanted in FAR.items():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=str(PROPS / f"{name}.glb"))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH"); obj.data.transform(obj.matrix_world); obj.parent = None; obj.matrix_world.identity()
    for other in [o for o in bpy.context.scene.objects if o is not obj]: bpy.data.objects.remove(other)
    if obj.data.attributes.get("custom_normal"): obj.data.attributes.remove(obj.data.attributes["custom_normal"])
    bpy.context.view_layer.objects.active = obj; obj.select_set(True); count = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    # Corners split along the seams of the picture are joined first, or the crown would fall apart.
    weld = obj.modifiers.new("weld", "WELD"); weld.merge_threshold = .0005; bpy.ops.object.modifier_apply(modifier="weld")
    thin = obj.modifiers.new("thin", "DECIMATE"); thin.ratio = wanted / count; bpy.ops.object.modifier_apply(modifier="thin")
    for p in obj.data.polygons: p.use_smooth = True
    obj.name = obj.data.name = name + "_far"; out = PROPS / f"{name}_far.glb"
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_image_format="NONE")
    j, blob = read(out); first, _ = read(PROPS / f"{name}.glb")
    for key in ("materials", "textures", "images", "samplers"):
        if key in first: j[key] = first[key]
        else: j.pop(key, None)
    write(out, j, blob); print(name, count, "->", sum(len(p.vertices) - 2 for p in obj.data.polygons))
