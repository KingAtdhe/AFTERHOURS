extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(260,360); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.6; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,215,0); s.light_energy=.8; v.add_child(s)
	var fl=MeshInstance3D.new(); fl.mesh=BoxMesh.new(); fl.mesh.size=Vector3(4,.02,4); fl.position.y=-.01; v.add_child(fl)
	var c=Camera3D.new(); c.fov=26; v.add_child(c); c.make_current(); var P=load("res://actor/person.gd"); var F=load("res://world/furniture.gd")
	var acts=["idle","sit","sit_ground","wave","selfie","facepalm","heart_hands","dance","clap","think","run"]; var sheet=Image.create(260*acts.size()/1,720,false,Image.FORMAT_RGB8)
	for r in 2:
		var m=["female","male"][r]; var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m]; who.set_model(m); who.dress_studio(P.first_clothes(m,who.person),{}); who.wear({"eyes":"square_glasses","ears":"hoops","head":"sun_hat" if r==0 else "cap","neck":"bold_chain","wrist":"watch","back":"crossbody_bag"})
		for k in acts.size():
			var chair=null
			if acts[k]=="sit": chair=F.build("chair_dining"); v.add_child(chair); chair.rotation.y=PI; who.position=Vector3(0,.485-.409,.08)
			else: who.position=Vector3.ZERO
			for i in 55: who.animate(4.0 if acts[k]=="run" else 0.0,"" if acts[k] in ["idle","run"] else acts[k],.04); await process_frame
			c.position=Vector3(-2.2,1.3,-3.9); c.look_at(Vector3(0,.9,0))
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,260,360),Vector2i(k*260,r*360))
			if chair: chair.free()
		who.free()
	sheet.resize(2000,504); sheet.save_png("/tmp/heads/poses.png"); quit()
