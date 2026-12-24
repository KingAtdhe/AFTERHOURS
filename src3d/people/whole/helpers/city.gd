extends SceneTree
# all residents side by side in their district, in the game's own light, two of them talking
func _initialize(): go.call_deferred()
func go():
	load("res://world/mind.gd")._loaded=true
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g._be("w_scarlet"); for i in 60: await process_frame
	g._play()
	var n=0
	for place in ["downtown","coast","roof"]:
		if place!="downtown": g._travel(place)
		for i in 420: await process_frame
		var r=g.locals.residents; if not r or r.people.is_empty(): print("nobody ",place); continue
		g.hud.hide(); r.tags=false; r.set_physics_process(false); r.set_process(false)
		var base: Vector3=g.player.global_position; var cam=Camera3D.new(); g.add_child(cam); cam.fov=40
		var ahead: Vector3=-g.player.camera.global_basis.z; ahead.y=0; ahead=ahead.normalized(); var side=ahead.cross(Vector3.UP)
		for i in r.people.size():
			var one=r.people[i]; one.shown=true; one.visible=true; one.held=false; one.every=1; one.state="stay"; one.action=["","stance","","","wave","",""][i%7]; one.spot={}
			one.global_position=base+ahead*2.4+side*((i-(r.people.size()-1)/2.0)*.78); one.global_position.y=0; one.rotation.y=atan2(ahead.x,ahead.z); one.set_shadow(true)
		g.avatar.visible=false
		cam.global_position=base-ahead*3.0+Vector3.UP*1.5; cam.look_at(base+ahead*2.4+Vector3.UP*.95); cam.make_current()
		for i in 40:
			for one in r.people: one.visible=true; one.avatar.animate(0,one.action,.03); one._player.advance(.03)
			cam.make_current(); await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/glam/c_%s.png"%place); cam.free(); g.avatar.visible=true; g.hud.show()
	quit()
