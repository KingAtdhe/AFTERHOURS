extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(300,360); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.6; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,215,0); s.light_energy=.8; v.add_child(s)
	var c=Camera3D.new(); c.fov=26; v.add_child(c); c.make_current(); var P=load("res://actor/person.gd"); var D=load("res://actor/duets.gd"); var who=[]
	for r in 2: var m=["female","male"][r]; var a=load("res://actor/local_avatar.gd").new(); v.add_child(a); a.person=P.DEFAULT[m]; a.set_model(m); a.dress_studio(P.first_clothes(m,a.person),{}); who.append(a)
	var acts=[["hug",2.0],["handshake",1.4],["high_five",.8],["dance_salsa",1.3],["dance_slow",1.5],["hold_hands",2.0]]; var sheet=Image.create(1800,360,false,Image.FORMAT_RGB8)
	for k in acts.size():
		for r in 2: who[r].transform=D.stand(acts[k][0],r,"average")
		for i in 20:
			for r in 2: D.pose(who[r],acts[k][0],r,["male","female"][r],acts[k][1])
			await process_frame
		c.position=Vector3(-4.6,1.3,-1.6); c.look_at(Vector3(0,.95,0)); await RenderingServer.frame_post_draw
		var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,300,360),Vector2i(k*300,0))
	sheet.save_png("/tmp/heads/hug.png"); quit()
