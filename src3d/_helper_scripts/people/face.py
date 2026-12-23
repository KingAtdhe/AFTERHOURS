# ortho pictures of heads with a coordinate grid (glTF axes: x forward, y up, z right of the wearer)
# usage: face.py src out ycentre zcentre size [side]
import bpy,sys; sys.path.insert(0,'/tmp/people'); from look import *
from PIL import Image,ImageDraw
src,out,yc,zc,size=sys.argv[1],sys.argv[2],*map(float,sys.argv[3:6]); xc=float(sys.argv[6]) if len(sys.argv)>6 else 0
bpy.ops.wm.read_factory_settings(use_empty=True); light()
bpy.context.scene.world.node_tree.nodes['Background'].inputs[1].default_value=1.1
bpy.ops.import_scene.gltf(filepath=src)
for a in bpy.data.armatures: a.pose_position='REST'
for m in bpy.data.materials:
    b=m.node_tree and m.node_tree.nodes.get('Principled BSDF')
    if b:
        for l in list(b.inputs['Roughness'].links): m.node_tree.links.remove(l)
        b.inputs['Roughness'].default_value=.9
R=1000
def grid(p,h0,v0,flip):
    im=Image.open(p).convert('RGB'); d=ImageDraw.Draw(im); st=size/10
    for i in range(11):
        k=i*R/10; h=h0+(-size/2+i*st)*flip; v=v0+size/2-i*st
        d.line([(k,0),(k,R)],fill=(255,255,0) if i%5==0 else (150,150,150)); d.line([(0,k),(R,k)],fill=(255,255,0) if i%5==0 else (150,150,150)); d.text((k+2,2),'%.3f'%h,fill=(0,0,200)); d.text((2,k+2),'%.3f'%v,fill=(0,0,200))
    im.save(p)
# front: camera at +x. right side of picture = glTF -z?  blender y=-z; camera at +x looking -x, up z: right = +y = -z(gltf)
shot(None,(1,0,0),(0,-zc,yc),size,out+'_f.png',(R,R),16); grid(out+'_f.png',zc,yc,-1)
shot(None,(0,-1,0),(xc,-zc,yc),size,out+'_s.png',(R,R),16); grid(out+'_s.png',xc,yc,1)
a,b=Image.open(out+'_f.png'),Image.open(out+'_s.png'); o=Image.new('RGB',(2000,1000)); o.paste(a,(0,0)); o.paste(b,(1000,0)); o.save(out+'.png')
