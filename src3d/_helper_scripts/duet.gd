extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var D=load("res://actor/duets.gd"); var P=load("res://actor/person.gd")
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color(.62,.65,.70); env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_energy=.7; root.add_child(env)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,30,0); root.add_child(sun)
	var cam=Camera3D.new(); cam.fov=32; root.add_child(cam); cam.current=true
	root.size=Vector2i(400,400); var out=Image.create(1600,400,false,Image.FORMAT_RGB8); var k=0
	for id in ["hug","dance_slow","pose_back","pose_friends"]:
		var made=[]
		for role in 2:
			var a=load("res://actor/local_avatar.gd").new(); root.add_child(a)
			var p=P.DEFAULT[["female","male"][role]].duplicate(true); p.shape="plus"; a.person=p; a.set_model(["female","male"][role]); a.dress_studio({"top":"polo_shirt","bottom":"straight_jeans","shoes":"runners"}); a.transform=D.stand(id,role,"plus"); made.append(a)
			for i in 5: await process_frame
			D.pose(a,id,role,["male","female"][role],1.8)
		cam.position=Vector3(3.4,1.3,1.2) if D.ITEMS[id].way!="side" else Vector3(0,1.3,-3.6); cam.look_at(Vector3(0,.95,0))
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); out.blit_rect(im,Rect2i(0,0,400,400),Vector2i(k*400,0)); k+=1
		for a in made: a.free()
	out.save_png("/tmp/heads/duet.png"); print("shot"); quit()
