extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var C=load("res://world/resident_cast.gd"); var all=C.DOWNTOWN+C.COAST+C.ROOF
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color(.62,.65,.70); env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy=.75; root.add_child(env)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-35,-20,0); root.add_child(sun)
	var cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=4.3; root.add_child(cam); cam.position=Vector3(0,.05,6); cam.current=true
	var i=0
	for d in all:
		var r=load("res://world/resident.gd").new(); root.add_child(r); r.setup(d); r.position=Vector3((i%10-4.5)*.82,.10 if i<10 else -2.05,0); r.rotation.y=PI-.25+PI*0; r.rotation.y=PI+.2; i+=1
		for q in 6: r.animate(.05)
	for q in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/heads/cast.png"); print("shot"); quit()
