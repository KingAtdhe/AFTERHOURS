extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(500,1000); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.86,.86,.87); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff8f2"); e.ambient_light_energy=.75; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-30,-65,0); s.light_energy=.7; s.shadow_enabled=true; v.add_child(s)
	var c=Camera3D.new(); v.add_child(c); c.make_current(); var sheet=Image.create(2500,1000,false,Image.FORMAT_RGB8); var n=0
	for who in ["w","m"]:
		var d=GLTFDocument.new(); var st=GLTFState.new(); d.append_from_file("/tmp/glam/whole_%s.glb"%who,st); var m=d.generate_scene(st); v.add_child(m); m.scale=Vector3.ONE*1.8
		for shot in [[14.5,Vector3(7,1.0,0),Vector3(0,.88,0)],[7.0,Vector3(4,1.62,-.5),Vector3(0,1.56,0)]]+([[14.5,Vector3(-7,1.0,-1.5),Vector3(0,.88,0)]] if who=="w" else []):
			c.fov=shot[0]; c.position=shot[1]; c.look_at(shot[2])
			for k in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,500,1000),Vector2i(n*500,0)); n+=1
		m.free()
	sheet.save_png("/tmp/glam/whole3d.png"); quit()
