extends SceneTree
func _initialize(): go.call_deferred()
func snap(n,f=30):
	for i in f: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/clothes/ui_%s.jpg"%n,.9)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 10: await process_frame
	var P=load("res://actor/person.gd"); g.profile.set("person",P.DEFAULT.female.duplicate(true)); g.profile.life.xp=9000; g.profile.life.credits=9000
	var shop=load("res://ui/shop.gd").new(); shop.setup(g.profile,"female"); root.add_child(shop)
	for i in 20: await process_frame
	shop.select("evening_gown"); shop._scroll.scroll_vertical=1500; await snap("shop",40)
	shop.queue_free(); await process_frame
	g._wardrobe(); await snap("ward",60)
	quit()
