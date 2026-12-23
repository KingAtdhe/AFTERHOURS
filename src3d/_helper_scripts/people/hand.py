import bpy,sys; sys.path.insert(0,'/tmp/people'); from look import *
from PIL import Image,ImageDraw
def grid(p,h0,v0,size,fl,R=1000):
    im=Image.open(p).convert('RGB'); d=ImageDraw.Draw(im); st=size/10
    for i in range(11):
        k=i*R/10; d.line([(k,0),(k,R)],fill=(150,150,150)); d.line([(0,k),(R,k)],fill=(150,150,150)); d.text((k+2,2),'%.3f'%(h0+(-size/2+i*st)),fill=(0,0,200)); d.text((2,k+2),'%.3f'%(v0+(size/2-i*st)),fill=(0,0,200))
    im.save(p); return im
ims=[]
for n,src,x0,z0 in (('gen','raw/dec_body_f.glb',0,.41),('lp','raw/dec_people_body_f_lp.glb',0,.41),('m','raw/dec_people_body_m.glb',0,.42),('st','/home/claude/wt/people/client/assets/avatars/female-avatar-mobile.glb',-.03,.41)):
    bpy.ops.wm.read_factory_settings(use_empty=True); light(); bpy.ops.import_scene.gltf(filepath=src)
    for a in bpy.data.armatures: a.pose_position='REST'
    if n=='lp':
        o=[o for o in bpy.data.objects if o.type=='MESH'][0]; w=o.copy(); w.data=o.data.copy(); bpy.context.collection.objects.link(w); m=w.modifiers.new('w','WIREFRAME'); m.thickness=.0006; k=bpy.data.materials.new('k'); k.use_nodes=True; k.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(0,0,0,1); w.data.materials.clear(); w.data.materials.append(k)
    s=bpy.context.scene; cam=bpy.data.objects.new('C',bpy.data.cameras.new('C')); s.collection.objects.link(cam); cam.data.type='ORTHO'; cam.data.ortho_scale=.2
    # from above: picture right = +x(gltf), picture up = blender +y = -z(gltf). look at z=+z0 -> y=-z0
    cam.location=(x0,-z0,3); cam.rotation_euler=(0,0,0); s.camera=cam; s.render.engine='CYCLES'; s.cycles.samples=8; s.cycles.use_denoising=True; s.render.resolution_x=s.render.resolution_y=1000; s.render.filepath=f'/tmp/people/hand_{n}.png'; bpy.ops.render.render(write_still=True)
    ims.append(grid(f'/tmp/people/hand_{n}.png',x0,-z0,.2,1))
c=Image.new('RGB',(4000,1000)); [c.paste(i,(k*1000,0)) for k,i in enumerate(ims)]; c.crop((0,0,2000,1000)).save('hand1.png'); c.crop((2000,0,4000,1000)).save('hand2.png')
