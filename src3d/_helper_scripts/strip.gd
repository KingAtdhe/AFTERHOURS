extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var who=OS.get_environment("WHO"); var out=OS.get_environment("OUT")
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,150,0); root.add_child(s)
	var fl=MeshInstance3D.new(); fl.mesh=BoxMesh.new(); fl.mesh.size=Vector3(3,.02,3); fl.position.y=-.01; root.add_child(fl)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=2.2; cam.position=Vector3(0,1.1,5); cam.look_at(Vector3(0,.95,0))
	var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model(who)
	var acts=[[0.0,""],[1.75,""],[4.65,""],[0.0,"wave"],[0.0,"dance"],[0.0,"sit"]]
	var im=Image.create(10*240,6*2*300,false,Image.FORMAT_RGB8)
	for i in 6:
		a.animate(0,"",0); 
		for q in [40,40,40,6,40,40][i]: a.animate(acts[i][0],acts[i][1],1/60.0); await process_frame
		var step=[90,5,4,13,60,30][i]
		for k in 10:
			for view in 2:
				a.rotation.y=PI-[.35,1.57][view]
				await process_frame; await RenderingServer.frame_post_draw
				var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g=g.get_region(Rect2i(90,0,720,900)); g.resize(240,300); im.blit_rect(g,Rect2i(0,0,240,300),Vector2i(k*240,(i*2+view)*300))
			for q in step: a.animate(acts[i][0],acts[i][1],1/60.0); await process_frame
	im.save_png(out); quit()
