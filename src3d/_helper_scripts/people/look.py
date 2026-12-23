# render GLB(s) from several sides, Cycles-free (Eevee may need GL) -> use workbench-like via cycles cpu low samples
import bpy,sys,math
from mathutils import Vector
def shot(objs,cam_from,target,scale,path,res=(700,900),samples=12):
    s=bpy.context.scene
    cam=bpy.data.objects.get('C') or bpy.data.objects.new('C',bpy.data.cameras.new('C'))
    if cam.name not in s.collection.objects: s.collection.objects.link(cam)
    cam.data.type='ORTHO'; cam.data.ortho_scale=scale; t=Vector(target); d=Vector(cam_from).normalized()
    cam.location=t+d*5; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); s.camera=cam
    s.render.engine='CYCLES'; s.cycles.samples=samples; s.cycles.use_denoising=True; s.cycles.max_bounces=2
    s.render.resolution_x,s.render.resolution_y=res; s.render.filepath=path; bpy.ops.render.render(write_still=True)
def light():
    s=bpy.context.scene; w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.75,.78,.85,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
    l=bpy.data.objects.new('L',bpy.data.lights.new('L','SUN')); l.data.energy=2.2; l.rotation_euler=(math.radians(50),0,math.radians(50)); s.collection.objects.link(l)
    s.view_settings.view_transform='Standard'
