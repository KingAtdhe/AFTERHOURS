extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var r=load("res://world/home.gd").new(); root.add_child(r)
	for i in 10: await process_frame
	var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model("female"); a.dress_studio({"top":"knit_sweater","bottom":"wide_trousers"})
	a.global_transform=r.global_transform*r.seat_transform()
	var cam=Camera3D.new(); root.add_child(cam); cam.fov=49; cam.global_transform=r.global_transform*r.seat_camera(); cam.make_current()
	for f in 85:
		a.animate(0,"sit",1.0/30); await process_frame; await RenderingServer.frame_post_draw
		var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.save_jpg("/tmp/film2/%04d.jpg"%f,.9)
	quit()
