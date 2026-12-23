extends SceneTree
const G=preload("res://actor/garments.gd")
func _initialize(): go.call_deferred()
func go():
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,150,0); root.add_child(s)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=2.0; cam.position=Vector3(0,.93,5)
	var im=Image.create(2400,1800,false,Image.FORMAT_RGB8)
	var a=preload("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model("female")
	var acts=[[0.0,""],[2.15,""],[4.65,""],[0.0,"dance"],[0.0,"wave"],[0.0,"sit"]]
	a.dress_studio({"top":"biker_jacket","bottom":"wide_trousers"})
	for i in acts.size():
		for q in 50:
			a.animate(acts[i][0],acts[i][1],.016); await process_frame
		for k in 3:
			a.rotation.y=PI-[.3,1.9,3.4][k]
			for q in 2: await process_frame
			await RenderingServer.frame_post_draw
			var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8)
			im.blit_rect(_c(g),Rect2i(0,0,400,600),Vector2i((i%2)*1200+k*400,(i/2)*600))
	im.save_png("/tmp/shots/cl.png"); quit()
func _c(g):
	var r=g.get_region(Rect2i(200,75,500,750)); r.resize(400,600); return r
