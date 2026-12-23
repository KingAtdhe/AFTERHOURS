extends SceneTree
const Cast=preload("res://world/resident_cast.gd")
func _initialize(): go.call_deferred()
func go():
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=1; e.background_color=Color(.62,.65,.7); e.ambient_light_source=2; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,-30,0); root.add_child(s)
	var cam=Camera3D.new(); root.add_child(cam); cam.projection=1; cam.size=2.0*5; cam.make_current(); cam.position=Vector3(0,0,8)
	var all=[]
	for place in Cast.PLACES: 
		var p=Cast.PLACES[place]; all.append_array(p if p is Array else p.values())
	print(all.size()," ",all[0].keys())
	var poses=[["idle",.4,.35],["walk",.4,1.75],["sit",.4,.6],["dance_two_step",.4,3.4],["wave",.5,-.35]]
	for page in ceili(all.size()/10.0):
		var made=[]
		for i in mini(10,all.size()-page*10):
			for k in 5:
				var r=load("res://world/resident.gd").new(); root.add_child(r); r.setup(all[page*10+i]); r.set_process(false)
				r.position=Vector3((i-4.5)*1.55,(2-k)*2.0-.95,0); r.rotation.y=PI-poses[k][2]; made.append(r)
				var m=r.avatar._imported; r.avatar.animate({"walk":1.2}.get(poses[k][0],0.0),"" if poses[k][0] in ["idle","walk"] else poses[k][0],1.0)
				m._player.play(m._clips[poses[k][0]],0.0); m._player.seek(poses[k][1]*m._player.current_animation_length,true); m._player.pause()
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/style/clip/res%d.png"%page)
		for r in made: r.free()
	quit()
