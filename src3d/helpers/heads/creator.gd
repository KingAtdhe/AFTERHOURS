extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g.profile.me={"model":OS.get_environment("WHO"),"person":load("res://actor/person.gd").DEFAULT[OS.get_environment("WHO")].merged({"face":OS.get_environment("FACE"),"beard":"stubble" if OS.get_environment("WHO")=="male" else ""},true)}; g.profile.person={"face":OS.get_environment("FACE"),"skin":4,"eyes":"brown","hair":"waves","tint":"Chestnut","makeup":"","beard":"","shape":"average","height":0,"tune":[0,0,0,0,0,0]}
	g.avatar.person=g.profile.person; g.avatar.set_model(OS.get_environment("WHO")); g.avatar.dress_studio(g.profile.clothes,g.profile.dyes)
	var c=load("res://ui/creator.gd").new(); c.setup(g.profile,g.avatar,g.get_viewport().get_camera_3d()); g.add_child(c)
	for i in 20: await process_frame
	c.open_tab(OS.get_environment("TAB"))
	for i in 150: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/heads/%s.png"%OS.get_environment("OUT")); print("shot"); quit()
