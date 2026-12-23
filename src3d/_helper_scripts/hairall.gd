extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(230,260); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.55,.57,.62); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff4ea"); e.ambient_light_energy=.62; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-28,205,0); s.light_energy=.75; v.add_child(s)
	var c=Camera3D.new(); c.fov=19; v.add_child(c); c.make_current()
	var P=load("res://actor/person.gd"); var jobs=[]
	for h in P.HAIR:
		for m in P.HAIR[h]["for"]: jobs.append([h,m])
	var sheet=Image.create(230*9,260*ceili(jobs.size()/9.0),false,Image.FORMAT_RGB8); var n=0; var names=[]
	for j in jobs:
		var m=j[1]; var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":"f1" if m=="female" else "m8","hair":j[0],"tint":"Chestnut"},true); who.set_model(m); who.dress_studio({"top":"white_tee" if m=="female" else "teal_tee","bottom":"","shoes":""},{})
		for k in 8: who.animate(0,"",.05); await process_frame
		var rig=who._imported.find_children("*","Skeleton3D",true,false)[0]; var at=(rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_Head"))).origin+Vector3(0,.09,0)
		c.position=at+Vector3(-.30,.05,-1).normalized()*1.3; c.look_at(at)
		for k in 2: await process_frame
		await RenderingServer.frame_post_draw
		var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,230,260),Vector2i(n%9*230,n/9*260)); n+=1; names.append(j[0]+"/"+m[0]); who.free()
	print(names); sheet.save_png("/tmp/heads/hairall.png"); quit()
