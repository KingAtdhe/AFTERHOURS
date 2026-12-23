extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g._wardrobe(); g._next_garment("top"); g._next_garment("top"); g._next_garment("top"); g._next_garment("top"); g._next_garment("bottom")
	for i in 60: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots/ward.png"); quit()
