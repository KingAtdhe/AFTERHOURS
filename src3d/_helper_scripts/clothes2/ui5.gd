extends SceneTree
func _initialize(): go.call_deferred()
func snap(n,f=30):
	for i in f: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/style/ui_%s.jpg"%n,.9)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); g.profile.low=true; g._quality()
	for i in 10: await process_frame
	g.profile.life.xp=4000; g.profile.life.credits=9000
	var shop=load("res://ui/shop.gd").new(); shop.setup(g.profile,"female"); root.add_child(shop)
	for i in 60: await process_frame
	shop.select("trench_coat"); await snap("s_top",20)
	shop._scroll.scroll_vertical=900; shop.select("puffer_jacket"); await snap("s_top2",20)
	shop.select("ankle_boots"); await snap("s_shoes",20)
	shop.open_tab("Accessories"); shop.select("shield_sunglasses"); await snap("s_acc",60)
	shop.select("crossbody_bag"); await snap("s_bag",20)
	shop.select("watch"); await snap("s_watch",20)
	quit()
