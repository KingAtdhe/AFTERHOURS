import bpy, sys, pathlib
from mathutils import Vector
src=pathlib.Path(sys.argv[sys.argv.index("--")+1])
out=pathlib.Path("art/characters/human_prototype.glb").resolve()
out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.ops.wm.obj_import(filepath=str(src))
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
assert meshes,"No human mesh imported"
bpy.ops.object.select_all(action="DESELECT")
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active=meshes[0]
bpy.ops.object.join()
o=bpy.context.object
o.name="Human anatomical prototype"
# Remove MakeHuman helper geometry by retaining the human body vertex groups when present.
groups=[g.index for g in o.vertex_groups if g.name.startswith("body")]
if groups:
    import bmesh
    bm=bmesh.new(); bm.from_mesh(o.data)
    layer=bm.verts.layers.deform.active
    if layer:
        remove=[v for v in bm.verts if not any(i in groups for i in v[layer].keys())]
        if remove and len(remove)<len(bm.verts):
            bmesh.ops.delete(bm,geom=remove,context="VERTS")
    bm.to_mesh(o.data); bm.free()
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
pts=[v.co.copy() for v in o.data.vertices]
lo=Vector(tuple(min(v[i] for v in pts) for i in range(3)))
hi=Vector(tuple(max(v[i] for v in pts) for i in range(3)))
assert hi.z-lo.z>0
factor=1.72/(hi.z-lo.z)
origin=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
for v in o.data.vertices: v.co=(v.co-origin)*factor
o.location=(0,0,0)
for p in o.data.polygons: p.use_smooth=True
m=bpy.data.materials.new("Skin prototype")
m.use_nodes=True
p=m.node_tree.nodes.get("Principled BSDF")
p.inputs["Base Color"].default_value=(.48,.27,.18,1)
p.inputs["Roughness"].default_value=.48
p.inputs["Subsurface Weight"].default_value=.08
o.data.materials.clear(); o.data.materials.append(m)
for p in o.data.polygons: p.material_index=0
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB")
assert out.stat().st_size>0
print("Human prototype:",len(o.data.vertices),"vertices",len(o.data.polygons),"faces")
