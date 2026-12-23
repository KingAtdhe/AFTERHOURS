import bpy,sys; sys.path.insert(0,'/tmp/people'); from look import *
bpy.ops.wm.read_factory_settings(use_empty=True); light(); bpy.ops.import_scene.gltf(filepath='/tmp/people/raw/dec_people_body_f_lp.glb')
o=[o for o in bpy.data.objects if o.type=='MESH'][0]; print(len(o.data.vertices),len(o.data.polygons))
import bmesh; bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); print('welded',len(bm.verts),len(bm.faces),'open edges',sum(e.is_boundary for e in bm.edges),'nonman',sum(not e.is_manifold for e in bm.edges)); bm.to_mesh(o.data)
w=o.copy(); w.data=o.data.copy(); bpy.context.collection.objects.link(w); m=w.modifiers.new('w','WIREFRAME'); m.thickness=.0012; k=bpy.data.materials.new('k'); k.use_nodes=True; k.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(0,0,0,1); w.data.materials.clear(); w.data.materials.append(k)
from PIL import Image
ims=[]
for i,(d,t,s) in enumerate([((1,0,0),(0,0,.28),.6),((1,0,0),(0,0,.75),.55),((1,-1,.3),(0,0,.05),.3)]): shot(None,d,t,s,f'/tmp/people/w{i}.png',(900,900),8); ims.append(Image.open(f'/tmp/people/w{i}.png').convert('RGB'))
c=Image.new('RGB',(2700,900)); [c.paste(x,(i*900,0)) for i,x in enumerate(ims)]; c.save('/tmp/people/w.png')
