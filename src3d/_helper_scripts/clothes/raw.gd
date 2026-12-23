extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var view=SubViewport.new(); view.own_world_3d=true; view.msaa_3d=Viewport.MSAA_4X; view.size=Vector2i(1500,500); view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.7; w.environment=e; view.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,30,0); view.add_child(s)
	var cam=Camera3D.new(); view.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=1.1; cam.position=Vector3(0,0,5)
	for n in OS.get_environment("RAW").split(","):
		var hold=[]
		for k in 3:
			var d=GLTFDocument.new(); var st=GLTFState.new(); d.append_from_file("/tmp/clothes/view_%s.glb"%n,st); var m=d.generate_scene(st); view.add_child(m)
			var mi=m.find_children("*","MeshInstance3D",true,false)[0]; var c=(mi.global_transform*mi.get_aabb()).get_center()
			var p=Node3D.new(); view.add_child(p); view.remove_child(m); p.add_child(m); m.position-=c; p.position=Vector3((k-1)*1.1,0,0); p.rotation.y=[-PI/2,0.35-PI/2+1.2,PI/2][k]; hold.append(p)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_jpg("/tmp/clothes/raw_%s.jpg"%n,.9)
		for h in hold: h.queue_free()
	quit()
