extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g.profile.person={"face":"f2","skin":7,"eyes":"brown","hair":"curls","tint":"Jet","makeup":"soft","beard":"","shape":"average","height":0,"tune":[0,0,0,0,0,0]}
	g.profile.clothes={"top":"aviator_jacket","bottom":"pleated_skirt","shoes":"ankle_boots"}; g.profile.dyes={"pleated_skirt":"Red tartan"};
	for o in ["aviator_jacket","pleated_skirt","ankle_boots"]: g.profile.life.owned[o]=true
	g.avatar.person=g.profile.person; g.avatar.set_model("female"); g.avatar.dress_studio(g.profile.clothes,g.profile.dyes)
	g._wardrobe()
	for i in 40: await process_frame
	var w=g.find_children("*","CanvasLayer",true,false).filter(func(n): return n.has_method("open_tab"))[0]
	w._scroll.scroll_vertical=int(OS.get_environment("SCROLL"))
	for i in 45: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/style/game.png"); print("shot"); quit()
