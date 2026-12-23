extends SceneTree
# same place, light and distance as the creator: men in flannel / tee / tank / hoodie; front, turned, back; plus chest close-up
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 40: await process_frame
	g.hud.hide(); g.sheet.root.hide(); if is_instance_valid(g.locals.residents): g.locals.residents.free()
	g.locals.residents=null; g.player.visible=false
	for r in g.locals.get_children(): if r is Node3D: r.visible=false
	var P=load("res://actor/person.gd"); var cam=Camera3D.new(); g.add_child(cam); cam.fov=28
	var M=OS.get_environment("WHO"); var tops=OS.get_environment("TOPS").split(","); var sheet=Image.create(tops.size()*500,1000,false,Image.FORMAT_RGB8)
	for k in tops.size():
		var who=load("res://actor/local_avatar.gd").new(); g.room.add_child(who); who.global_position=Vector3(1.5,0,4); who.person=P.DEFAULT[M].merged({"hair":"crop" if M=="male" else "bun"},true); who.set_model(M)
		var c=P.first_clothes(M,who.person); c.top=tops[k]; who.dress_studio(c,{})
		for r in 2:
			for i in 30: who.animate(0.0,"",.03); await process_frame
			var a=[.1,2.7][r]; var aim=who.global_position+Vector3(0,[1.22,1.22][r],0); var far=[1.5,1.5][r]
			cam.global_position=aim+Vector3(-sin(a),.05,-cos(a))*far; cam.look_at(aim); cam.make_current(); if OS.has_environment("SUN"): cam.global_position.y+=.1
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im=im.get_region(Rect2i(424,0,432,720)); im.resize(500,833);im=im.get_region(Rect2i(0,170,500,500)); sheet.blit_rect(im,Rect2i(0,0,500,500),Vector2i(k*500,r*500))
		who.free()
	sheet.save_png("/tmp/heads/%s.png"%OS.get_environment("OUT")); quit()
