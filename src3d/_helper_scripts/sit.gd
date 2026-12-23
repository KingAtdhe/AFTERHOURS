extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,150,0); root.add_child(s)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=1.7; cam.position=Vector3(0,1.6,5); cam.look_at(Vector3(0,.75,0))
	var im=Image.create(2400,1200,false,Image.FORMAT_RGB8)
	for m in 2:
		var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model(["female","male"][m])
		for i in 2:
			for q in 50: a.animate(0,["sit","wave"][i],1/60.0); await process_frame
			for v in 2:
				a.rotation.y=PI-[.4,1.4][v]; 
				await process_frame; await RenderingServer.frame_post_draw
				var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(600,600); im.blit_rect(g,Rect2i(0,0,600,600),Vector2i((i*2+v)*600,m*600))
		a.queue_free()
	im.save_png("/tmp/shots/sit.png"); quit()
