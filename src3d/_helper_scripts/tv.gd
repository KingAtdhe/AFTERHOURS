extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var F=load("res://world/furniture.gd"); var sheet=Image.create(1500,300,false,Image.FORMAT_RGB8)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.3,.3,.35); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.6; var w=WorldEnvironment.new(); w.environment=e; root.add_child(w)
	var c=Camera3D.new(); root.add_child(c); c.position=Vector3(0,.95,1.9); c.look_at(Vector3(0,.9,0)); c.make_current(); c.fov=30
	for k in 5:
		var p=F.build("media_tv"); root.add_child(p); F.show_state(p,"screen",k)
		for i in 40: await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im=im.get_region(Rect2i(180,60,920,600)); im.resize(300,196); sheet.blit_rect(im,Rect2i(0,0,300,196),Vector2i(k*300,0)); p.free()
	sheet.save_png("/tmp/heads/tv.png"); print("shot"); quit()
