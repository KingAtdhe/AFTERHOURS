"""Run with blender -b --python tools/validate_character.py -- model.glb"""
import bpy
import sys
import json
from pathlib import Path

args = sys.argv[sys.argv.index("--")+1:]
path = Path(args[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(path))
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
rigs = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
triangles = 0
for obj in meshes:
    obj.data.calc_loop_triangles()
    triangles += len(obj.data.loop_triangles)
report = {
    "asset": str(path),
    "triangles": triangles,
    "meshes": len(meshes),
    "armatures": len(rigs),
    "bones": sum(len(o.data.bones) for o in rigs),
    "materials": len(bpy.data.materials),
    "uv_meshes": sum(bool(o.data.uv_layers) for o in meshes),
    "skinned_meshes": sum(any(m.type == "ARMATURE" for m in o.modifiers) for o in meshes),
}
print(json.dumps(report, indent=2))
if not meshes or not rigs or not report["skinned_meshes"] or triangles > 35000:
    raise RuntimeError("Character failed initial geometry or rig budget checks")
