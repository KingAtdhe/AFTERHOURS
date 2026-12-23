extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var c=load("res://world/city.gd").new(); root.add_child(c); c.cycling=false; c.set_hour(float(OS.get_environment("H")))
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.fov=60
	var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model("female"); a.dress_studio({"top":"knit_sweater","bottom":"cargo_trousers"})
	var V=[[Vector3(2.6,1.9,5.2),Vector3(-.3,1,-3),Vector3(1.4,0,1.6)],[Vector3(-9,1.7,-11.4),Vector3(-9.9,1,-16),Vector3(-11.6,0,-13.9)],[Vector3(7,1.8,4.6),Vector3(11,1.1,2.4),Vector3(9.2,0,2.2)],[Vector3(-7.8,1.7,3.6),Vector3(-11,.6,1.4),Vector3(-9.2,0,2.7)],[Vector3(.4,1.6,-13.9),Vector3(-4,1.0,-12.9),Vector3(-2.7,0,-12.8)],[Vector3(0,1.8,-1.2+7),Vector3(0,1.5,-12),Vector3(0,0,40)]]
	var im=Image.create(2400,900,false,Image.FORMAT_RGB8)
	for i in 6:
		cam.look_at_from_position(V[i][0],V[i][1]); a.position=V[i][2]; a.rotation.y=atan2(-(V[i][0]-V[i][2]).x,-(V[i][0]-V[i][2]).z)
		for q in 12: a.animate(0,"",.016); await process_frame
		await RenderingServer.frame_post_draw
		if i==0 or i==5: print("draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(800,450); im.blit_rect(g,Rect2i(0,0,800,450),Vector2i(i%3*800,i/3*450))
	im.save_png("/tmp/shots/map.png"); quit()
