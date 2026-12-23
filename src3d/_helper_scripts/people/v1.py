import bpy,sys; sys.path.insert(0,'/tmp/people'); from look import *
src,out=sys.argv[1:3]
bpy.ops.wm.read_factory_settings(use_empty=True); light(); bpy.ops.import_scene.gltf(filepath=src)
import numpy as np
for o in bpy.data.objects:
    if o.type=='MESH':
        n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get('co',v); v=v.reshape(-1,3); print(o.name,n,len(o.data.polygons),v.min(0),v.max(0),o.matrix_world)
views=[((1,0,0),(0,0,.5),1.1),((-1,0,0),(0,0,.5),1.1),((1,-1,.2),(0,0,.9),.35),((0,-1,0),(0,0,.5),1.1)] if len(sys.argv)<4 else eval(sys.argv[3])
from PIL import Image
ims=[]
for i,(d,t,s) in enumerate(views): shot(None,d,t,s,f'{out}_{i}.png',(700,700),8); ims.append(Image.open(f'{out}_{i}.png').convert('RGB'))
o=Image.new('RGB',(700*len(ims),700)); [o.paste(x,(i*700,0)) for i,x in enumerate(ims)]; o.save(out+'.png')
