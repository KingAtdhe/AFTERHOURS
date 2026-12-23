extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	var out=OS.get_environment("OUT")
	for i in 12: await process_frame
	for v in [["menu",""],["downtown",""],["coast",""],["home",""]]:
		if v[0]!="menu": g._travel(v[0])
		for i in 25: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+v[0]+".png")
		print(v[0]," texmem MB ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1e6," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
