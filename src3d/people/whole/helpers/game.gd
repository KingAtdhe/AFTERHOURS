extends SceneTree
func _initialize(): go.call_deferred()
func shot(n):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/glam/g_%s.png"%n)
func go():
	load("res://world/mind.gd")._loaded=true
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	if g.creator: g._close_creator()
	g._be(OS.get_environment("LOOK") if OS.has_environment("LOOK") else "w_bella")
	for i in 100: await process_frame
	await shot("closet")
	g._play()
	for i in 240: await process_frame
	if not g.locals.residents or g.locals.residents.people.is_empty(): g.command("city"); for i in 300: await process_frame
	var r=g.locals.residents; print(r.people.size()," people, ",g.screen)
	var one=r.people[0]
	for p in r.people: if p.state=="stay" and p.spot.get("tag","")!="club": one=p
	g.player.position=one.global_position-one.global_basis.z*1.3
	for i in 60: await process_frame
	await shot("street")
	g.locals._near=r.resident_near(g.player.position); print(g.locals.start(one.person.id)," ",one.person.id)
	for i in 30: await process_frame
	await shot("talk0")
	g.locals.say("my name is Saba and I love cats")
	for i in 30: await process_frame
	await shot("talk1")
	g.locals.say("come with me")
	for i in 20: await process_frame
	g.locals._leave_talk()
	for i in 90: await process_frame
	await shot("after")
	quit()
