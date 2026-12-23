extends SceneTree
# close-ups in soft studio light. SPEC=f:face:hair:tint:makeup,... 
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(600,700); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.93,.92,.92); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff6ee"); e.ambient_light_energy=.72; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-28,205,0); s.light_energy=.55; v.add_child(s)
	var c=Camera3D.new(); c.fov=16; v.add_child(c); c.make_current()
	var P=load("res://actor/person.gd"); var L=OS.get_environment("SPEC").split(","); var sheet=Image.create(600*L.size(),700,false,Image.FORMAT_RGB8); var n=0
	for t in L:
		var a=t.split(":"); var m="female" if a[0]=="f" else "male"
		var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":a[1],"hair":a[2],"tint":a[3],"makeup":a[4],"skin":int(a[5]),"beard":a[6] if a.size()>6 else ""},true); who.set_model(m); who.dress_studio({"top":"ribbed_top","bottom":"","shoes":""},{})
		for k in 10: who.animate(0,"",.05); await process_frame
		var rig=who._imported.find_children("*","Skeleton3D",true,false)[0]; var at=(rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_Head"))).origin+Vector3(0,.06,0)
		c.position=at+Vector3(-.12,.03,-1).normalized()*1.5; c.look_at(at)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,600,700),Vector2i(n*600,0)); n+=1; who.free()
	sheet.save_png("/tmp/glam/faces.png"); quit()
