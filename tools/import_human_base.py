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
# Preserve a portable skin texture using the source UV layout when available.
# Bake a subtle deterministic tonal variation into an embedded image.
if o.data.uv_layers:
    import numpy as np
    rng=np.random.default_rng(42)
    size=512
    noise=rng.normal(0,.009,(size,size,1)).astype(np.float32)
    y,x=np.mgrid[0:size,0:size]
    tone=(.012*np.sin(x*.043)*np.sin(y*.037))[...,None]
    pixels=np.ones((size,size,4),dtype=np.float32)
    pixels[:,:,:3]=np.clip(np.array([.70,.48,.37],dtype=np.float32)+noise+tone,0,1)
    img=bpy.data.images.new("Skin tonal base",width=size,height=size,alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.pack()
    nodes=m.node_tree.nodes
    tex=nodes.new("ShaderNodeTexImage"); tex.image=img
    m.node_tree.links.new(tex.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])

# Assign a fitted prototype outfit directly to the deforming body surface.
# This is a material-based outfit, not separate garment geometry.
def fabric(name,color,roughness):
    mat=bpy.data.materials.new(name); mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*color,1)
    shader.inputs["Roughness"].default_value=roughness
    o.data.materials.append(mat)
    return len(o.data.materials)-1
shirt=fabric("Charcoal fitted shirt",(.035,.045,.06),.82)
pants=fabric("Indigo denim",(.025,.065,.13),.86)
shoes=fabric("Ivory sneakers",(.72,.72,.68),.65)
for face in o.data.polygons:
    c=face.center
    x,z=abs(c.x),c.z
    if z<.095: face.material_index=shoes
    elif z<.99 and x<.24: face.material_index=pants
    elif .99<=z<1.40 and x<.30: face.material_index=shirt

# Preserve source face-group semantics for eye and lip materials.
# OBJ group membership is read directly because Blender import may discard it.
source_faces=[]
active=[]
for line in src.read_text(errors="replace").splitlines():
    fields=line.split()
    if not fields: continue
    if fields[0]=="g": active=fields[1:]
    elif fields[0]=="f": source_faces.append((tuple(active),[int(t.split("/")[0])-1 for t in fields[1:]]))
def face_material(name,color,roughness):
    mat=bpy.data.materials.new(name); mat.use_nodes=True
    p=mat.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Roughness"].default_value=roughness
    o.data.materials.append(mat)
    return len(o.data.materials)-1
eye=face_material("Eye sclera",(.76,.72,.68),.24)
lip=face_material("Natural lips",(.38,.115,.095),.48)
lash=face_material("Lash and brow",(.045,.024,.016),.66)
# Match by original vertex indices only when topology remains unchanged.
if len(source_faces)==len(o.data.polygons):
    counts={"eyes":0,"lips":0,"lashes":0}
    for p,(names,indices) in zip(o.data.polygons,source_faces):
        if set(p.vertices)!=set(indices): continue
        label=" ".join(names).lower()
        if "eyelash" in label or "eyebrow" in label:
            p.material_index=lash; counts["lashes"]+=1
        elif "eyeball" in label or "eye-ball" in label:
            p.material_index=eye; counts["eyes"]+=1
        elif "lip" in label:
            p.material_index=lip; counts["lips"]+=1
    print("Source facial material assignments:",counts)
else:
    print("Facial group assignment skipped: topology changed")

# Prototype skeleton: normalized anatomical landmarks; inspect deformation before production.
arm=bpy.data.armatures.new("HumanSkeleton")
rig=bpy.data.objects.new("HumanRig",arm)
bpy.context.collection.objects.link(rig)
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True); bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode="EDIT")
def bone(name,head,tail,parent=None):
    b=arm.edit_bones.new(name); b.head=head; b.tail=tail
    if parent: b.parent=arm.edit_bones[parent]
    return b
bone("Hips",(0,0,.84),(0,0,.99))
bone("Spine",(0,0,.99),(0,0,1.19),"Hips")
bone("Chest",(0,0,1.19),(0,0,1.40),"Spine")
bone("Neck",(0,0,1.40),(0,0,1.51),"Chest")
bone("Head",(0,0,1.51),(0,0,1.70),"Neck")
for s,label in [(1,"L"),(-1,"R")]:
    bone("Clavicle."+label,(0,0,1.38),(s*.18,0,1.39),"Chest")
    bone("UpperArm."+label,(s*.18,0,1.39),(s*.40,0,1.23),"Clavicle."+label)
    bone("Forearm."+label,(s*.40,0,1.23),(s*.59,0,1.09),"UpperArm."+label)
    bone("Hand."+label,(s*.59,0,1.09),(s*.69,0,1.02),"Forearm."+label)
    bone("Thigh."+label,(s*.09,0,.88),(s*.10,0,.46),"Hips")
    bone("Shin."+label,(s*.10,0,.46),(s*.10,0,.09),"Thigh."+label)
    bone("Foot."+label,(s*.10,0,.09),(s*.10,-.13,.04),"Shin."+label)
bpy.ops.object.mode_set(mode="OBJECT")
# Deterministic distance-based initial weights; no heat-solver dependency.
from mathutils.geometry import intersect_point_line
bones=list(arm.bones)
o.vertex_groups.clear()
vg=[o.vertex_groups.new(name=b.name) for b in bones]
for v in o.data.vertices:
    distances=[]
    for i,b in enumerate(bones):
        a,c=b.head_local,b.tail_local
        q,t=intersect_point_line(v.co,a,c)
        q=a+(c-a)*max(0,min(1,t))
        distances.append(((v.co-q).length,i))
    nearest=sorted(distances)[:4]
    weights=[1/(d+.025)**4 for d,i in nearest]
    total=sum(weights)
    for (d,i),w in zip(nearest,weights): vg[i].add([v.index],w/total,"REPLACE")
mod=o.modifiers.new("Human skin","ARMATURE"); mod.object=rig
o.parent=rig
assert len(arm.bones)==19

# Prototype scalp shell derived from the actual head surface.
# Retain the upper scalp only; the hairline is a height-based approximation.
import bmesh
hairmesh=o.data.copy()
hair=bpy.data.objects.new("Short scalp hairstyle",hairmesh)
bpy.context.collection.objects.link(hair)
bm=bmesh.new(); bm.from_mesh(hairmesh)
bm.verts.ensure_lookup_table()
remove=[v for v in bm.verts if v.co.z<1.625 or abs(v.co.x)>.145]
bmesh.ops.delete(bm,geom=remove,context="VERTS")
for v in bm.verts:
    v.co += v.normal*.009
bm.to_mesh(hairmesh); bm.free()
if len(hairmesh.polygons):
    hm=bpy.data.materials.new("Dark brown hair"); hm.use_nodes=True
    shader=hm.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(.045,.022,.012,1)
    shader.inputs["Roughness"].default_value=.58
    hairmesh.materials.clear(); hairmesh.materials.append(hm)
    for p in hairmesh.polygons: p.material_index=0; p.use_smooth=True
    hair.vertex_groups.clear()
    group=hair.vertex_groups.new(name="Head")
    group.add(list(range(len(hairmesh.vertices))),1.0,"REPLACE")
    hair.parent=rig
    hmod=hair.modifiers.new("Hair skin","ARMATURE"); hmod.object=rig
else:
    bpy.data.objects.remove(hair,do_unlink=True)

# Prototype looping locomotion actions, exported as separate glTF animations.
import math
scene=bpy.context.scene
scene.render.fps=30
for name,frames,leg,arm_swing in [("Idle",90,.025,.02),("Walk",30,.42,.30),("Run",20,.75,.55)]:
    action=bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action=action
    for frame in range(1,frames+2, max(1,frames//10)):
        phase=2*math.pi*(frame-1)/frames
        for side,sign in [("L",1),("R",-1)]:
            wave=math.sin(phase)*sign
            for part,angle in [("Thigh",leg*wave),("Shin",max(0,-wave)*leg*.85),("UpperArm",-arm_swing*wave),("Forearm",.08+max(0,wave)*arm_swing*.5)]:
                p=rig.pose.bones[part+"."+side]
                p.rotation_mode="XYZ"; p.rotation_euler=(angle,0,0)
                p.keyframe_insert(data_path="rotation_euler",frame=frame,group=p.name)
        p=rig.pose.bones["Chest"]; p.rotation_mode="XYZ"
        p.rotation_euler=(.012*math.sin(phase),0,.025*math.sin(phase))
        p.keyframe_insert(data_path="rotation_euler",frame=frame,group=p.name)
    track=rig.animation_data.nla_tracks.new(); track.name=name
    track.strips.new(name,1,action)
    track.mute=True
    rig.animation_data.action=None
for p in rig.pose.bones: p.rotation_euler=(0,0,0)
scene.frame_set(1)

bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_animation_mode="NLA_TRACKS")
assert out.stat().st_size>0
print("Human prototype:",len(o.data.vertices),"vertices",len(o.data.polygons),"faces")
