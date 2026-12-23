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
	c._pick("turtleneck"); await snap("tops2",40)
	c.open_tab("shoes"); c._pick("suede_sneakers"); await snap("shoes",30)
	c.open_tab("neck"); c._pick("necklace"); await snap("neck",20)
	quit()
