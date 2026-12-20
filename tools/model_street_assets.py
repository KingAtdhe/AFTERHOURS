import bpy, math
from pathlib import Path
from mathutils import Vector
out=Path("client/assets/generated").resolve()
out.mkdir(parents=True,exist_ok=True)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(name,color,metal=0,rough=.5):
    m=bpy.data.materials.new(name); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metal
    p.inputs["Roughness"].default_value=rough
    return m
def finish(o,name,m,bevel):
    o.name=name; o.data.materials.append(m)
    if bevel:
        b=o.modifiers.new("Machined edges","BEVEL"); b.width=bevel; b.segments=3
        if hasattr(o.data, "use_auto_smooth"):
            o.data.use_auto_smooth = True
        o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return o
def box(name,loc,dim,m,b=.015):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.dimensions=dim
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,m,b)
def rod(name,a,b,r,m):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=d.length,location=(a+b)/2)
    o=bpy.context.object; o.rotation_euler=d.to_track_quat("Z","Y").to_euler()
    return finish(o,name,m,.004)
def export(name):
    bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),export_format="GLB",export_apply=True)
reset()
wood=mat("Warm teak",(.34,.16,.065),0,.38)
metal=mat("Powder coated graphite",(.045,.05,.055),.65,.32)
for x in [-.76,.76]:
    for y in [-.22,.22]:
        box("Steel leg",(x,y,.22),(.07,.07,.44),metal)
    box("Seat support",(x,0,.43),(.09,.58,.07),metal)
    rod("Back support",(x,.24,.39),(x,.34,.96),.028,metal)
for i in range(6):
    box("Teak seat slat",(0,-.25+i*.1,.49),(1.85,.085,.055),wood,.012)
for i in range(4):
    box("Teak back slat",(0,.29+i*.012,.64+i*.085),(1.85,.055,.07),wood,.012)
for x in [-.83,.83]:
    rod("Armrest upright",(x,-.18,.5),(x,-.18,.72),.025,metal)
    box("Armrest",(x,.035,.74),(.08,.47,.045),wood)
export("teak_bench")
reset()
metal=mat("Brushed dark aluminum",(.09,.11,.13),.8,.29)
light=mat("Warm diffuser",(.9,.76,.49),0,.22)
p=light.node_tree.nodes.get("Principled BSDF")
p.inputs["Emission Color"].default_value=(1,.72,.35,1)
p.inputs["Emission Strength"].default_value=3
rod("Anchor flange",(0,0,.02),(0,0,.07),.19,metal)
rod("Base",(0,0,.07),(0,0,.5),.09,metal)
rod("Tapered pole",(0,0,.5),(0,0,3.2),.045,metal)
rod("Cantilever",(0,0,3.2),(0,.7,3.2),.035,metal)
box("Luminaire",(0,.72,3.19),(.24,.52,.09),metal,.04)
box("Diffuser",(0,.72,3.135),(.19,.44,.025),light,.01)
export("modern_streetlamp")
