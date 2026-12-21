import bpy, math
from pathlib import Path
from mathutils import Vector

asset = Path("client/actor/street.glb").resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(asset))
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
# Smooth only the upper-arm/forearm weight transition; preserve other influences.
changed = 0
for obj in meshes:
    groups = {g.name: g.index for g in obj.vertex_groups}
    neighbors = [[] for _ in obj.data.vertices]
    for e in obj.data.edges:
        a,b = e.vertices
        neighbors[a].append(b); neighbors[b].append(a)
    for side in (".L", ".R"):
        names = ["UpperArm"+side, "Forearm"+side]
        if not all(n in groups for n in names): continue
        a,b = [groups[n] for n in names]
        weights = [{g.group:g.weight for g in v.groups} for v in obj.data.vertices]
        total = [w.get(a,0)+w.get(b,0) for w in weights]
        ratio = [w.get(b,0)/t if t>0 else 0 for w,t in zip(weights,total)]
        mask = [i for i,t in enumerate(total) if t>.85 and .02<ratio[i]<.98]
        for _ in range(3):
            new = ratio.copy()
            for i in mask:
                ns = [j for j in neighbors[i] if total[j]>.85]
                if ns: new[i] = .55*ratio[i]+.45*sum(ratio[j] for j in ns)/len(ns)
            ratio = new
        for i in mask:
            obj.vertex_groups[a].add([i],total[i]*(1-ratio[i]),"REPLACE")
            obj.vertex_groups[b].add([i],total[i]*ratio[i],"REPLACE")
            changed += 1
print("Elbow transition vertices refined:",changed)
if not changed: raise RuntimeError("No elbow transition vertices found")
# Report jewelry geometry for anatomically grounded placement rather than guessing offsets.
for obj in meshes:
    for m in obj.data.materials:
        if m: print("MATERIAL",obj.name,m.name)
    print("MESH",obj.name,len(obj.data.vertices))
tmp = asset.with_name("street_refined.glb")
bpy.ops.export_scene.gltf(filepath=str(tmp),export_format="GLB",export_animations=False)
assert tmp.stat().st_size>0
tmp.replace(asset)
