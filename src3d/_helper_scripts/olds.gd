extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	for c in g.get_children(): if c is CanvasLayer: c.visible=false
	var cam:=Camera3D.new(); g.add_child(cam); cam.fov=26
	var sun:=DirectionalLight3D.new(); g.add_child(sun); sun.light_energy=.9
	var sheet:=Image.create(1500,1000,false,Image.FORMAT_RGB8)
	var sets=[["head","sun_hat"],["head","sun_hat"],["head","beret"],["head","beret"]]
	var row=0
	for m in ["street",""]:
		g.avatar.set_model(m)
		for i in sets.size():
			var w=load("res://actor/accessories.gd").EMPTY.duplicate(); w[sets[i][0]]=sets[i][1]; g.avatar.wear(w)
			for k in 12: await process_frame
			var f:Vector3=g.avatar.global_position+Vector3(0,1.58,0); var a:float=g.avatar.global_rotation.y+(.9 if i%2==0 else -.5)
			if g.avatar.get("body"): pass
			var off:=Vector3(sin(a),0.02,cos(a))*(-1.35 if OS.get_environment("BACK")=="" else 1.35)
			cam.global_position=f+off; cam.look_at(f); cam.make_current(); sun.global_transform=cam.global_transform
			for k in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im=im.get_region(Rect2i(280,0,720,720)); im.resize(300,300)
			sheet.blit_rect(im,Rect2i(0,0,300,250),Vector2i(i%5*300,row*500+i/5*250))
		row+=1
	sheet.save_png("/tmp/heads/olds.png"); print("shot"); quit()
