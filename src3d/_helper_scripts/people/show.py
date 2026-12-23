# show.py out  item...   item = npz|glb[@r,g,b[,a]] ; views by env V
import bpy,sys,os,numpy as np; sys.path.insert(0,'/tmp/people'); sys.path.insert(0,'/home/claude/wt/people/tools'); from look import *
from PIL import Image
def add(v,f,col,name='m',smooth=True):
    me=bpy.data.meshes.new(name); w=np.column_stack([v[:,0],-v[:,2],v[:,1]]); me.vertices.add(len(w)); me.vertices.foreach_set('co',w.ravel()); me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.ravel().astype(np.int32)); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',np.arange(0,f.size,3)); me.update(calc_edges=True); me.validate()
    if smooth: me.shade_smooth()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    m=bpy.data.materials.new(name); b=m.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value=(*col[:3],1); b.inputs['Roughness'].default_value=.7
    if len(col)>3: b.inputs['Alpha'].default_value=col[3]
    me.materials.append(m); return o
def wire(o,t=.0004):
    w=o.copy(); w.data=o.data.copy(); bpy.context.collection.objects.link(w); m=w.modifiers.new('w','WIREFRAME'); m.thickness=t; k=bpy.data.materials.new('k'); k.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(0,0,0,1); w.data.materials.clear(); w.data.materials.append(k)
def views(out,vs,res=900,s=8):
    ims=[]
    for i,(d,t,z) in enumerate(vs): shot(None,d,(t[0],-t[2],t[1]),z,out+'_.png',(res,res),s); ims.append(Image.open(out+'_.png').convert('RGB'))
    c=Image.new('RGB',(res*len(ims),res)); [c.paste(x,(i*res,0)) for i,x in enumerate(ims)]; c.save(out+'.png')
def fresh(): bpy.ops.wm.read_factory_settings(use_empty=True); light()
F,B,S,Q,T=(1,0,0),(-1,0,0),(0,-1,0),(1,-.7,.15),(0,0.001,1)
