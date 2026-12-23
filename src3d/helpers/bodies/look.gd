extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(700,760); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.6; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,30,0); s.light_energy=.8; v.add_child(s)
	var c=Camera3D.new(); c.projection=Camera3D.PROJECTION_ORTHOGONAL; c.size=1.12; c.position=Vector3(0,.5,5); v.add_child(c); c.make_current()
	var sheet=Image.create(2100,1520,false,Image.FORMAT_RGB8)
	for r in 2:
		var d=GLTFDocument.new(); var st=GLTFState.new(); d.append_from_file("/tmp/bodies/view_%s.glb"%OS.get_environment("NAMES").split(",")[r],st); var m=d.generate_scene(st); var p=Node3D.new(); v.add_child(p); p.add_child(m); var mi=m.find_children("*","MeshInstance3D",true,false)[0]; var bb=mi.global_transform*mi.get_aabb(); print(bb); m.position-=Vector3(bb.get_center().x,bb.position.y,bb.get_center().z)
		for k in 3:
			p.rotation.y=[-PI/2,0.0,PI/2][k]
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,700,760),Vector2i(k*700,r*760))
		p.free()
	sheet.resize(1400,1013); sheet.save_png("/tmp/bodies/look.png"); quit()
