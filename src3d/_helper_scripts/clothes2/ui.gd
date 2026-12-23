extends SceneTree
func _initialize(): go.call_deferred()
func snap(n):
	for i in 50: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/style/ui_%s.jpg"%n,.9)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g.command("wardrobe"); await snap("tops")
	var c=g.closet
	c._pick("hoodie"); await snap("hoodie")
	print(g.profile.clothes," ",c.unpaid())
	c._buy(); c._dye("hoodie","Rust"); print(g.profile.clothes,g.profile.dyes,g.profile.life.credits)
	c.open_tab("bottom"); await snap("bottom")
	c.open_tab("hair"); c._dye("hair","Copper"); await snap("hair")
	c.open_tab("back"); c._pick("crossbody_bag"); await snap("bags")
	c.open_tab("looks"); c._save_look(); await snap("looks1")
	c.revert(); c._save_look(); await snap("looks")
	c.model_wanted.emit("male"); await snap("male")
	c.model_wanted.emit("street"); c.open_tab("head"); c._pick("beanie"); await snap("street")
	c.model_wanted.emit(""); await snap("custom")
	g._open_closet(); await snap("custom2")
	g._play(); await snap("game")
	print(g.profile.worn, g.avatar.worn)
	quit()
