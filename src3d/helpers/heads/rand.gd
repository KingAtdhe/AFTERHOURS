extends SceneTree
# 5 random people as the creator hands them out: whole, face, walking (own camera, game light)
func _initialize(): go.call_deferred()
func go():
	seed(int(OS.get_environment("SEED")))
	OS.set_environment("X","1"); var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 40: await process_frame
	g.profile.fresh=false
	g.hud.hide(); g.sheet.root.hide()
	var P=load("res://actor/person.gd"); var cam=Camera3D.new(); g.add_child(cam); cam.fov=28
	var sheet=Image.create(6*260,3*400,false,Image.FORMAT_RGB8)
	for k in 6:
		var m="female" if k%2==0 else "male"
		var who=load("res://actor/local_avatar.gd").new(); g.room.add_child(who); who.global_position=Vector3(1.5,0,4)
		who.person=P.random(m).merged({"shape":["average","average","slim","athletic","curvy","plus"][k]},true) if OS.get_environment("KIND")!="default" else P.DEFAULT[m]; who.set_model(m); who.dress_studio(P.first_clothes(m,who.person),{})
		if OS.get_environment("KIND")!="default": print(who.person)
		g.player.visible=false
		for r in 3:
			for i in 40:
				who.animate(1.5 if r==2 else 0.0,"",.03); await process_frame
			var a=[.35,.3,1.0][r]; var aim=who.global_position+Vector3(0,[.93,1.6,.93][r],0); var far=[4.6,1.35,4.6][r]
			cam.global_position=aim+Vector3(-sin(a),.05,-cos(a))*far; cam.look_at(aim); cam.make_current()
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im=im.get_region(Rect2i(406,0,468,720)); im.resize(260,400); sheet.blit_rect(im,Rect2i(0,0,260,400),Vector2i(k*260,r*400))
		who.free()
	sheet.save_png("/tmp/heads/%s.png"%OS.get_environment("OUT")); print("shot"); quit()
