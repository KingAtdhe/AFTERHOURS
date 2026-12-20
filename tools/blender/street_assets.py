import bpy, math, os
from mathutils import Vector
from pathlib import Path
root = Path(__file__).resolve().parents[2]
out = root / "client" / "assets" / "authored"
out.mkdir(parents=True, exist_ok=True)
preview = root / "build" / "previews"
preview.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
def mat(name, color, roughness, metallic=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=roughness
    p.inputs['Metallic'].default_value=metallic
    return m
wood=mat('Warm walnut',(.29,.12,.045),.52)
metal=mat('Powder coated graphite',(.045,.055,.065),.38,.55)
def box(name,loc,dimensions,material,bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=dimensions
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(material)
    mod=o.modifiers.new('Rounded manufactured edges','BEVEL'); mod.width=bevel; mod.segments=3
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return o
for x in [-.82,.82]:
    for y in [-.23,.23]:
        box('Steel foot',(x,y,.22),(.075,.075,.44),metal)
    box('Seat support',(x,0,.43),(.09,.62,.08),metal)
    o=box('Back support',(x,.27,.68),(.07,.07,.58),metal)
    o.rotation_euler.x=-.13
    box('Armrest',(x,0,.68),(.09,.54,.065),metal)
    box('Arm support',(x,-.21,.56),(.065,.065,.24),metal)
for i in range(5):
    box('Seat slat %d'%i,(0,(i-2)*.12,.49),(2.05,.105,.065),wood,.015)
for i in range(3):
    o=box('Back slat %d'%i,(0,.29+i*.018,.66+i*.115),(2.05,.065,.10),wood,.015)
    o.rotation_euler.x=-.13
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(out/'walnut_bench.glb'),export_format='GLB',use_selection=True)
box('Studio floor',(0,0,-.08),(200,200,.1),mat('Studio',(.13,.15,.18),.8))
def aim(o,p): o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(3.1,-4.2,2.4))
cam=bpy.context.object; aim(cam,(0,0,.45)); cam.data.type='ORTHO'; cam.data.ortho_scale=3.3
scene=bpy.context.scene; scene.camera=cam
for loc,power,size in [((1,-3,4),650,4),((-3,-1,2),350,3),((1,3,3),850,3)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    l=bpy.context.object; l.data.energy=power; l.data.shape='DISK'; l.data.size=size; aim(l,(0,0,.5))
scene.render.engine='CYCLES'; scene.cycles.samples=32
scene.render.resolution_x=1200; scene.render.resolution_y=800; scene.render.resolution_percentage=100
scene.render.filepath=str(preview/'walnut_bench.png')
bpy.ops.render.render(write_still=True)
