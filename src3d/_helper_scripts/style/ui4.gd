extends SceneTree
func _initialize(): go.call_deferred()
func snap(n,f=22):
	for i in f: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/style/ui_%s.jpg"%n,.9)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); g.profile.low=true; g._quality()
	for i in 10: await process_frame
	g.profile.life.xp=4000; g.profile.life.credits=9000
	g.command("wardrobe"); var c=g.closet
	for t in ["top","bottom","shoes","eyes","head","neck","wrist","back","hair"]:
		c.open_tab(t); await snap("w_"+t,45 if t=="top" else 26)
	var rail=c._tabs.get_parent(); print("rail ",rail.size.y," tabs ",c._tabs.size.y)
	g.command("model"+""); c.model_wanted.emit("male"); await snap("x",5); c.refresh()
	for t in ["top","bottom","shoes","hair"]:
		c.open_tab(t); await snap("m_"+t,45 if t=="top" else 26)
	quit()
