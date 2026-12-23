import bpy,sys; sys.path.insert(0,'/tmp/people'); from look import *
for who in ('female','male'):
    bpy.ops.wm.read_factory_settings(use_empty=True); light()
    bpy.ops.import_scene.gltf(filepath=f'/home/claude/wt/people/client/assets/avatars/{who}-avatar-mobile.glb')
    for a in bpy.data.armatures: a.pose_position='REST'
    shot(None,(1,0,0.05),(0,0,.5),1.05,f'/tmp/people/{who}_f.png',(900,900)); shot(None,(1,-.6,0.1),(0,0,.88),.3,f'/tmp/people/{who}_h.png',(800,800)); shot(None,(-1,0,0.05),(0,0,.5),1.05,f'/tmp/people/{who}_b.png',(900,900))
