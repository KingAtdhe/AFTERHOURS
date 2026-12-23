extends SceneTree
func _initialize(): go.call_deferred()
func snap(n,f=14):
	for i in f: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/style/ui_%s.jpg"%n,.9)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); g.profile.low=true; g._quality()
	for i in 10: await process_frame
	g.profile.life.xp=2000; g.profile.life.credits=5000
	g.command("wardrobe"); var c=g.closet
	c.open_tab("hair"); c._dye("hair","Platinum"); await snap("hair",30)
	for i in ["varsity_jacket"]:
		c.open_tab("top"); c._pick(i); c._buy()
	c.open_tab("bottom"); c._pick("joggers"); c._buy(); c.open_tab("wrist"); c._pick("watch"); await snap("wrist")
	c.open_tab("wrist"); c._buy(); c.open_tab("looks"); c._save_look(); await snap("looks",20)
	c.model_wanted.emit("male"); print(g.closet.tab,g.closet._model); await snap("male",24)
	c.open_tab("hair"); c._dye("hair","Rose"); await snap("malehair",24)
	c.model_wanted.emit("street"); c.open_tab("head"); c._pick("beanie"); await snap("street",20)
	c.model_wanted.emit(""); await snap("custom")
	g._open_closet(); await snap("custom2",20)
	g._play(); await snap("game")
	print(g.profile.worn, g.avatar.worn, g.closet)
	quit()
