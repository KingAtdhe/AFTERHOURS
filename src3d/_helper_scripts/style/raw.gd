extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,30,0); root.add_child(s)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=1.25; cam.position=Vector3(0,.5,5)
	for n in OS.get_environment("RAW").split(","):
		var hold=[]
		for k in 3:
			var d=GLTFDocument.new(); var st=GLTFState.new(); d.append_from_file("/tmp/style/view_%s.glb"%n,st); var m=d.generate_scene(st); root.add_child(m)
			var mi=m.find_children("*","MeshInstance3D",true,false)[0]; var c=(mi.global_transform*mi.get_aabb()).get_center()
			var p=Node3D.new(); root.add_child(p); root.remove_child(m); p.add_child(m); m.position-=c; p.position=Vector3((k-1)*1.15,.5,0); p.rotation.y=[-PI/2,0.35,PI/2][k]; hold.append(p)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/style/raw_%s.png"%n)
		for h in hold: h.queue_free()
	quit()
