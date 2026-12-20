import bpy, sys, math
from pathlib import Path
from mathutils import Vector
asset, output = sys.argv[sys.argv.index("--")+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path(asset).resolve()))
scene = bpy.context.scene
points = [o.matrix_world @ Vector(v) for o in scene.objects if o.type == "MESH" for v in o.bound_box]
if not points:
    raise RuntimeError("No character geometry")
lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
center = (lo + hi) / 2
size = max(hi-lo)
if size <= 0:
    raise RuntimeError("Invalid bounds")
scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.cycles.use_denoising = False
for layer in scene.view_layers:
    layer.cycles.use_denoising = False
scene.render.resolution_x = 900
scene.render.resolution_y = 1200
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Studio")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.16,.16,.16,1)
def aim(obj, target):
    obj.rotation_euler = (target-obj.location).to_track_quat("-Z","Y").to_euler()
for offset, power in [((3,-4,4),900),((-3,-2,2),450),((0,3,4),1100)]:
    bpy.ops.object.light_add(type="AREA", location=center+Vector(offset)*size/2)
    light=bpy.context.object
    light.data.energy=power*(size/2)**2
    light.data.shape="DISK"
    light.data.size=size
    aim(light,center)
bpy.ops.object.camera_add()
cam=bpy.context.object
scene.camera=cam
cam.data.type="ORTHO"
cam.data.ortho_scale=size*1.35
Path(output).mkdir(parents=True,exist_ok=True)
for label, angle in [("front",0),("quarter",45),("back",180)]:
    a=math.radians(angle)
    cam.location=center+Vector((math.sin(a)*3,-math.cos(a)*3,.15))*size
    aim(cam,center)
    scene.render.filepath=str(Path(output).resolve()/(Path(asset).stem+"_"+label+".png"))
    bpy.ops.render.render(write_still=True)
